// Semantic highlighting for Verum (.verum): what each name in a program is,
// which the pattern-based grammar (vsce/syntaxes/verum.tmLanguage.json)
// cannot tell. From the same token analysis as completion (./completion), so
// it works in a file that does not parse, and does not infer types.
//
// Reserved words, literals, comments and operators are left to the grammar,
// and so is a name nothing declares. A contextual word (Verum.g4's `ident`
// rule) always gets a token, since the grammar can take one for the other.

import {
  Analysis, BUILTIN_MEMBERS, builtinsOf, builtinTypesOf, Completer, CompletionKind, CompletionOptions,
  interactParticipants, isApiBy, isTypePosition, moduleExports, RESERVED, Span, STDLIB_INTERFACES, VerumCompletion,
} from './completion';
import { CALLERS, isKeyword, isRefinement } from './hover';
import { exported, functionType } from './signature';

// LSP's standard token types and modifiers, which themes know.
export const TOKEN_TYPES = [
  'namespace', 'type', 'enum', 'struct', 'interface', 'class', 'enumMember', 'parameter',
  'variable', 'property', 'method', 'event', 'function', 'keyword',
] as const;
export const TOKEN_MODIFIERS = ['declaration', 'defaultLibrary'] as const;
export type TokenType = typeof TOKEN_TYPES[number];
export type TokenModifier = typeof TOKEN_MODIFIERS[number];

export interface VerumToken extends Span { type: TokenType; modifiers: TokenModifier[] }

type Kind = Pick<VerumToken, 'type' | 'modifiers'>;
const kind = (type: TokenType, ...modifiers: TokenModifier[]): Kind => ({ type, modifiers });

// The contextual words that are names in some places (Verum.g4's `ident`).
export const CONTEXTUAL = new Set([
  'as', 'at', 'each', 'call', 'on', 'to', 'by', 'allowing', 'checking', 'paying', 'within', 'invariant', 'while',
  'delete', 'when', 'then', 'view', 'events', 'setOptions',
]);
// As keywords, these have colors of their own in the grammar, which finds them
// by what follows.
const LEFT_TO_GRAMMAR = new Set(['view', 'events', 'setOptions']);

const has = (o: object, key: string): boolean => Object.prototype.hasOwnProperty.call(o, key);

const BUILTIN_KIND: { [k in CompletionKind]?: TokenType } = {
  function: 'function', type: 'type', constructor: 'enumMember', value: 'variable', module: 'type',
};

class Classifier {
  private readonly a: Analysis;
  // The index of each type's name where it is declared, by offset.
  private readonly tokenAt = new Map<number, number>();
  private readonly byName = new Map<string, Analysis['bindings']>();
  private readonly chains = new Map<number, Set<number>>();
  private readonly modules = new Map<string, { exports: Map<string, VerumCompletion>; kinds?: Classifier } | undefined>();

  constructor(src: string, private readonly opts: CompletionOptions) {
    this.a = new Analysis(src, -1);
    this.a.T.forEach((t, i) => this.tokenAt.set(t.start, i));
    for (const b of this.a.bindings) {
      const same = this.byName.get(b.name);
      if (same) { same.push(b); } else { this.byName.set(b.name, [b]); }
    }
  }

  tokens(): VerumToken[] {
    const out: VerumToken[] = [];
    this.a.T.forEach((t, k) => {
      if (t.kind !== 'word' || t.text === '_') { return; }
      let c: Kind | undefined;
      if (isApiBy(this.a.T, k - 1) && CALLERS.has(t.text)) {
        c = kind('keyword');
      } else if (isKeyword(this.a.T, k)) {
        c = RESERVED.has(t.text) || LEFT_TO_GRAMMAR.has(t.text) ? undefined : kind('keyword');
      } else {
        c = this.name(k) || (CONTEXTUAL.has(t.text) ? kind(this.a.text(k + 1) === '(' ? 'function' : 'variable') : undefined);
      }
      if (c !== undefined) { out.push({ start: t.start, end: t.end, ...c }); }
    });
    return out;
  }

  // A declared type: a data type, a record or an alias.
  private typeKind(name: string): TokenType | undefined {
    const at = this.a.typeAt.get(name);
    if (at === undefined) { return undefined; }
    if ([...this.a.ctors.values()].includes(name)) { return 'enum'; }
    const body = (this.tokenAt.get(at.start) as number) + 2;
    return this.a.text(body) === '{' && !isRefinement(this.a, body) ? 'struct' : 'type';
  }

  // The scopes open at token k, whose names can be used there.
  private chain(k: number): Set<number> {
    const innermost = this.a.scopeAt[k];
    let c = this.chains.get(innermost);
    if (c === undefined) {
      c = new Set();
      for (let s: number | undefined = innermost; s !== undefined; s = this.a.scopeParent.get(s)) { c.add(s); }
      this.chains.set(innermost, c);
    }
    return c;
  }

  // The binding a name refers to, or declares, at token k.
  private binding(k: number): Analysis['bindings'][number] | undefined {
    const t = this.a.T[k];
    const same = this.byName.get(t.text) || [];
    const own = same.filter(b => b.start === t.start)[0];
    if (own !== undefined) { return own; }
    const open = this.chain(k);
    return same.filter(b => b.end <= t.start && open.has(b.scope)).pop();
  }

  private module(path: string): { exports: Map<string, VerumCompletion>; kinds?: Classifier } | undefined {
    if (!this.modules.has(path)) {
      const src = this.opts.readImport && this.opts.readImport(path);
      const exports = new Map<string, VerumCompletion>();
      if (src !== undefined) { moduleExports(path, src).forEach(e => { if (!exports.has(e.label)) { exports.set(e.label, e); } }); }
      this.modules.set(path, src === undefined ? undefined : { exports, kinds: path.endsWith('.verum') ? new Classifier(src, {}) : undefined });
    }
    return this.modules.get(path);
  }

  // What an imported file exports as `name`.
  private exported(path: string, name: string): Kind | undefined {
    const m = this.module(path);
    const e = m?.exports.get(name);
    if (m === undefined || e?.at === undefined) { return undefined; }
    if (m.kinds !== undefined) {
      const c = m.kinds.name(m.kinds.tokenAt.get(e.at.start) as number);
      return c && kind(c.type);
    }
    return kind(exported(path, name, this.opts) === undefined ? 'variable' : 'function');
  }

  private fieldKind(type: string): TokenType { return functionType(this.a, type) === undefined ? 'property' : 'method'; }

  // The member after the `.` at index dot.
  private member(dot: number): Kind {
    const { a } = this;
    const name = a.text(dot + 1) as string;
    const obj = a.text(dot - 1) as string;
    const other = kind(a.text(dot + 2) === '(' ? 'method' : 'property');
    if (obj === ')') {
      const head = a.text(a.open(dot - 1) - 1);
      const ctors = head === 'Maybe' ? ['Some', 'None'] : head === 'Either' ? ['Left', 'Right'] : [];
      return ctors.includes(name) ? kind('enumMember', 'defaultLibrary') : other;
    }
    if (a.T[dot - 1]?.kind !== 'word') { return other; }
    if (obj === 'interact') {
      const c = new Completer(a, 0, this.opts);
      for (const p of interactParticipants(a, dot, a.stackAt[dot])) { c.interactFields(p); }
      const f = c.result().filter(x => x.label === name)[0];
      return f === undefined ? other : kind(this.fieldKind(f.detail || ''));
    }
    if (a.text(dot - 2) === '.') { return other; }
    const d = a.decls.get(obj);
    if (d !== undefined) {
      if (d.what === 'participant') { return name === 'interact' ? kind('variable', 'defaultLibrary') : other; }
      const f = d.fields.filter(x => x.name === name)[0];
      return f === undefined ? other : kind(d.what === 'events' ? 'event' : this.fieldKind(f.detail));
    }
    const b = this.binding(dot - 1);
    if (b !== undefined) { return b.path !== undefined && this.exported(b.path, name) || other; }
    if (has(BUILTIN_MEMBERS, obj) && BUILTIN_MEMBERS[obj].includes(name)) {
      return kind(obj === 'UInt' || name === 'empty' ? 'property' : 'function', 'defaultLibrary');
    }
    return other;
  }

  private name(k: number): Kind | undefined {
    const { a } = this;
    const { text, start } = a.T[k];
    const prev = a.text(k - 1);
    if (prev === '.') { return this.member(k - 1); }
    if (prev === 'protocol') { return kind('class', 'declaration'); }

    // The rest is in the order of hover's describeName.
    const stack = a.stackAt[k];
    const inner = stack[stack.length - 1];
    for (const s of stack.slice().reverse()) {
      if (a.text(s.idx + 1) !== text || !isRefinement(a, s.idx)) { continue; }
      if (s.idx === k - 1) { return kind('variable', 'declaration'); }
      if (a.text(k + 1) !== ':') { return kind('variable'); }
    }
    if (inner?.ch === '{') {
      if (a.isLabel(k)) {
        if (inner.kind !== 'fields' && inner.kind !== 'typefields') { return kind('property'); }
        const type = a.src.slice(a.T[a.fieldType(k) - 1].end, a.T[Math.min(a.skipType(a.fieldType(k)), a.T.length) - 1].end);
        return kind(this.fieldKind(type), 'declaration');
      }
      if (inner.kind === 'events' && a.text(k + 1) === '(') { return kind('event', 'declaration'); }
    }

    const type = this.typeKind(text);
    if (type !== undefined && a.typeAt.get(text)?.start === start) { return kind(type, 'declaration'); }
    if (a.ctorAt.get(text)?.start === start) { return kind('enumMember', 'declaration'); }
    const builtinType = builtinTypesOf(this.opts).some(t => t[0] === text) ? kind('type', 'defaultLibrary') : undefined;
    if (isTypePosition(a, k)) {
      if (type !== undefined) { return kind(type); }
      if (builtinType !== undefined) { return builtinType; }
    }

    const b = this.binding(k);
    if (b !== undefined) {
      const declared = b.start === start ? ['declaration' as TokenModifier] : [];
      const from = /^from "(.*)"$/.exec(b.detail || '');
      const c = from ? this.exported(from[1], text) : undefined;
      if (c !== undefined) { return kind(c.type, ...declared); }
      switch (b.what) {
        case 'module': return kind('namespace', ...declared);
        case 'participant':
        case 'api':
        case 'view':
        case 'events': return kind('class', ...declared);
        case 'function': return kind('function', ...declared);
      }
      return kind(b.detail === 'parameter' || b.detail === 'API argument' ? 'parameter' : 'variable', ...declared);
    }
    const decl = a.decls.get(text);
    if (decl !== undefined) { return kind(decl.what === 'interface' ? 'interface' : 'class', ...(decl.at.start === start ? ['declaration' as TokenModifier] : [])); }
    if (a.ctors.has(text)) { return kind('enumMember'); }
    if (type !== undefined) { return kind(type); }
    if (prev === '..' && has(STDLIB_INTERFACES, text)) { return kind('interface', 'defaultLibrary'); }
    const builtin = builtinsOf(this.opts).filter(x => x.name === text)[0];
    const bk = builtin && BUILTIN_KIND[builtin.kind];
    return bk ? kind(bk, 'defaultLibrary') : builtinType;
  }
}

// The names (and the contextual keywords) in the Verum source `src`, in
// order. Offsets are in UTF-16 code units.
export function verumTokens(src: string, opts: CompletionOptions = {}): VerumToken[] {
  return new Classifier(src, opts).tokens();
}
