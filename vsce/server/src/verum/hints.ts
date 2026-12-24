// Inlay hints for Verum (.verum), from the same token analysis as completion
// (./completion) and signature help (./signature):
//   * the type of a name that is bound without one, where the file writes the
//     type elsewhere: an API call's arguments, what `interact` gives, what a
//     constructor holds, the result of a function that declares it;
//   * the parameter that a literal argument is for.
//
// There is no type inference, so many names have no hint; a hint that could
// be wrong is worse than none. A refinement type is not shown either: whether
// a value keeps it is the compiler's to say.

import {
  Analysis, Binding, BUILTIN_TYPES, CLOSE, Completer, CompletionOptions, interactParticipants, isName, isSep, lex, OPEN, Span, Tok,
} from './completion';
import { bound, constructor, exported, flat, functionType, piped, shapeOf } from './signature';

export interface VerumHint {
  at: number;        // the offset it is shown at
  label: string;
  kind: 'type' | 'parameter';
  tooltip?: string;  // the type in full, if the label shortens it
}

const MAX_LABEL = 40;
const MAX_DEPTH = 16;

const isOpen = (t: Tok | undefined): boolean => t !== undefined && t.kind === 'sym' && OPEN.has(t.text);
const isClose = (t: Tok | undefined): boolean => t !== undefined && t.kind === 'sym' && CLOSE.has(t.text);
const isLiteral = (t: Tok): boolean => t.kind === 'number' || t.kind === 'string' || (t.kind === 'word' && (t.text === 'true' || t.text === 'false'));
const BUILTIN_NAMES = new Set(BUILTIN_TYPES.map(t => t[0]));
const COMPARE = new Set(['==', '!=', '<', '<=', '>', '>=', 'and', 'or', 'not']);
const ARITHMETIC = new Set(['+', '-', '*', '/', '%']);
// Between operands these make the type something this does not work out.
const OTHER = new Set(['if', 'match', 'fn', '|>', '=>']);

class Types {
  constructor(private readonly a: Analysis, private readonly opts: CompletionOptions) { }

  // The names in scope at token k.
  visible(k: number): Binding[] {
    const a = this.a;
    const scopes = new Set<number>();
    for (let s: number | undefined = a.scopeAt[k]; s !== undefined; s = a.scopeParent.get(s)) { scopes.add(s); }
    a.scopesAtCursor = scopes;
    return new Completer(a, a.T[k]?.start ?? a.src.length, this.opts).visible();
  }

  // The type on one line, if every type in it is built in or declared in the
  // file, and none is a refinement.
  shown(type: string | undefined, depth: number = 0): string | undefined {
    if (type === undefined || depth > MAX_DEPTH) { return undefined; }
    const T = lex(type);
    if (T.length === 0 || T.some(t => t.text === '|')) { return undefined; }
    for (let i = 0; i < T.length; i++) {
      const t = T[i];
      if (t.kind !== 'word' || T[i + 1]?.text === ':') { continue; }
      if (T[i - 1]?.text === '.' || T[i + 1]?.text === '.') { return undefined; }
      const def = this.a.types.get(t.text);
      if (def === undefined) {
        if (!BUILTIN_NAMES.has(t.text)) { return undefined; }
      } else if (![...this.a.ctors.values()].includes(t.text) && this.shown(def.slice(def.indexOf('=') + 1), depth + 1) === undefined) {
        return undefined;
      }
    }
    return flat(type);
  }

  // The elements of the bracketed group at o, as token ranges.
  private elements(o: number): [number, number][] {
    const a = this.a;
    const out: [number, number][] = [];
    const c = a.close(o);
    let from = o + 1;
    for (let j = o + 1; j <= c; j++) {
      if (j < c && isOpen(a.T[j])) { j = a.close(j); continue; }
      if (j === c || a.text(j) === ',') {
        if (j > from) { out.push([from, j]); }
        from = j + 1;
      }
    }
    return out;
  }

  // The type of the expression in the tokens from s up to e.
  of(s: number, e: number, depth: number = 0): string | undefined {
    const a = this.a;
    if (s >= e || depth > MAX_DEPTH) { return undefined; }
    while (a.T[e - 1]?.kind === 'nl') { e--; }
    // The operators outside brackets.
    const ops: number[] = [];
    let compares = false;
    for (let j = s; j < e; j++) {
      const t = a.T[j];
      if (isOpen(t)) { j = a.close(j); continue; }
      if (t.kind === 'string' || a.text(j - 1) === '.') { continue; }
      if (OTHER.has(t.text) || isSep(t)) { return undefined; }
      if (COMPARE.has(t.text)) { compares = true; }
      if (ARITHMETIC.has(t.text)) { ops.push(j); }
    }
    if (compares) { return 'Bool'; }
    if (ops.length > 0) {
      // A number's type is that of the other operand.
      const parts = [s, ...ops.map(j => j + 1)].map((from, i) => [from, ops[i] ?? e]);
      return parts.every(([f, t]) => this.of(f, t, depth + 1) === 'UInt') && parts.some(([f, t]) => t !== f + 1 || a.T[f].kind !== 'number') ? 'UInt' : undefined;
    }
    const t = a.T[s];
    if (t.text === '(' && a.close(s) === e - 1) {
      const parts = this.elements(s);
      if (parts.length === 0) { return '()'; }
      const types = parts.map(([f, g]) => this.of(f, g, depth + 1));
      if (types.some(x => x === undefined)) { return undefined; }
      return types.length === 1 ? types[0] : `(${types.join(', ')})`;
    }
    if (t.kind === 'number') { return e === s + 1 ? 'UInt' : undefined; }
    if (t.kind !== 'word') { return undefined; }
    if (e === s + 1) {
      if (t.text === 'true' || t.text === 'false') { return 'Bool'; }
      const b = this.visible(s).filter(x => x.name === t.text).pop();
      if (b !== undefined) { return this.binding(b, depth + 1); }
      return t.text === 'this' ? 'Address' : a.ctors.get(t.text);
    }
    if (t.text === 'interact' && a.text(s + 1) === '.') {
      const call = a.text(s + 3) === '(' && a.close(s + 3) === e - 1;
      if (e !== s + 3 && !call) { return undefined; }
      // The participants of `each [P, Q]` can give different types.
      const types = interactParticipants(a, s + 1, a.stackAt[s]).map(p => {
        const c = new Completer(a, t.start, this.opts);
        c.interactFields(p);
        const type = c.result().filter(f => f.label === a.text(s + 2))[0]?.detail;
        return this.shown(type === undefined || !call ? type : functionType(a, type)?.result);
      });
      return types.every(x => x === types[0]) ? types[0] : undefined;
    }
    const o = a.text(s + 1) === '.' ? s + 3 : s + 1;
    if (!isOpen(a.T[o]) || a.close(o) !== e - 1) { return undefined; }
    const b = this.visible(s).filter(x => x.name === t.text).pop();
    if (o === s + 3) {
      return b?.what === 'module' && b.path !== undefined && a.text(o) === '('
        ? this.shown(exported(b.path, a.text(s + 2) as string, this.opts)?.shape.result) : undefined;
    }
    if (b !== undefined) { return a.text(o) === '(' ? this.shown(bound(a, b, this.opts)?.shape.result) : undefined; }
    if (a.ctors.has(t.text)) { return a.text(o) === '[' ? undefined : a.ctors.get(t.text); }
    if (a.text(o) !== '(') { return undefined; }
    const args = this.elements(o);
    if (t.text === 'reveal' && args.length === 1) { return this.of(args[0][0], args[0][1], depth + 1); }
    return t.text === 'balance' ? 'UInt' : t.text === 'digest' ? 'Digest' : undefined;
  }

  // The type of what the binding names.
  binding(b: Binding, depth: number = 0): string | undefined {
    const a = this.a;
    if (depth > MAX_DEPTH) { return undefined; }
    const i = a.T.findIndex(t => t.start === b.start);
    if (b.what === 'participant') { return 'Address'; }
    const stack = a.stackAt[i];
    const o = stack[stack.length - 1]?.idx;
    switch (b.detail) {
      case 'parameter': {
        if (a.text(i + 1) !== ':') { return undefined; }
        const end = Math.min(a.skipType(i + 2), a.T.length) - 1;
        return this.shown(a.src.slice(a.T[i + 1].end, a.T[end].end));
      }
      case 'API argument': {
        if (o === undefined) { return undefined; }
        const field = a.decls.get(a.text(o - 3) as string)?.fields.filter(f => f.name === a.text(o - 1))[0];
        const n = this.elements(o).findIndex(([f]) => f === i);
        return this.shown(field && functionType(a, field.detail)?.params[n]);
      }
      case 'match binding': return this.payload(i, o);
      case 'loop state':
      case 'reduce state': {
        const e = o === undefined ? undefined : this.elements(o).filter(([f]) => f === i)[0];
        return e === undefined || a.text(i + 1) !== '=' ? undefined : this.of(i + 2, e[1], depth + 1);
      }
      case 'let': return this.letType(i, depth);
    }
    return undefined;
  }

  // What the value of `let x = e` gives the name at token i; in a pattern of
  // names, `let (x, y) = (e, f)`, the element at its place.
  private letType(i: number, depth: number): string | undefined {
    const a = this.a;
    const inTuple = a.text(i - 1) !== 'let';
    let o = i;
    if (inTuple) {
      const stack = a.stackAt[i];
      o = stack[stack.length - 1].idx;
      if (a.text(o) !== '(' || a.text(o - 1) !== 'let') { return undefined; }
    }
    const eq = inTuple ? a.close(o) + 1 : i + 1;
    if (a.text(eq) !== '=') { return undefined; }
    let e = eq + 1;
    while (e < a.T.length && !isSep(a.T[e]) && !isClose(a.T[e]) && a.text(e) !== ',') { e = isOpen(a.T[e]) ? a.close(e) + 1 : e + 1; }
    if (e > a.T.length) { return undefined; }   // a bracket is not closed
    const type = this.of(eq + 1, e, depth + 1);
    if (!inTuple || type === undefined) { return type; }
    const n = this.elements(o).findIndex(([f, g]) => f === i && g === i + 1);
    const parts = this.tuple(type);
    return parts !== undefined && parts.length === this.elements(o).length ? parts[n] : undefined;
  }

  // The elements of a tuple type, `(T, U)`, or of an alias of one.
  private tuple(type: string, depth: number = 0): string[] | undefined {
    const alias = this.a.types.get(type);
    if (alias !== undefined && depth < MAX_DEPTH) { return this.tuple(alias.slice(alias.indexOf('=') + 1).trim(), depth + 1); }
    const s = type.startsWith('(') ? shapeOf(type) : undefined;
    return s !== undefined && s.result === undefined && s.params.length > 1 ? s.params : undefined;
  }

  // What a pattern binds at token i, directly in the brackets of a
  // constructor at o: `C(x)`, `C { x }` or `C { f: x }`.
  private payload(i: number, o: number | undefined): string | undefined {
    const a = this.a;
    const name = o === undefined ? undefined : a.text(o - 1);
    if (o === undefined || name === undefined || !a.ctors.has(name)) { return undefined; }
    if (a.text(o) === '(') { return i === o + 1 ? this.shown(constructor(a, name)?.shape.params[0]) : undefined; }
    const field = a.text(i - 1) === ':' ? a.text(i - 2) : a.text(i);
    const at = a.ctorAt.get(name) as Span;
    const d = a.T.findIndex(t => t.start === at.start) + 1;
    if (a.text(d) !== '{') { return undefined; }
    for (let j = d + 1; j < a.close(d); j++) {
      if (isOpen(a.T[j])) { j = a.close(j); } else if (a.text(j) === field && a.text(j + 1) === ':') {
        return this.shown(a.src.slice(a.T[j + 1].end, a.T[a.skipType(j + 2) - 1].end));
      }
    }
    return undefined;
  }

  // The names of the parameters of the function called by the `(` at o, for
  // functions a program declares: a built-in's say little.
  parameters(o: number): string[] {
    const a = this.a;
    const h = o - 1;
    if (!isName(a.T[h]) || a.text(h - 1) === 'fn') { return []; }
    let shape;
    if (a.text(h - 1) === '.') {
      const m = a.text(h - 3) === '.' ? undefined : this.visible(h).filter(b => b.name === a.text(h - 2)).pop();
      shape = m?.what === 'module' && m.path !== undefined ? exported(m.path, a.text(h) as string, this.opts)?.shape : undefined;
    } else {
      const b = this.visible(h).filter(x => x.name === a.text(h)).pop();
      shape = b === undefined || b.detail === 'parameter' || b.what === 'participant' ? undefined : bound(a, b, this.opts)?.shape;
    }
    return (shape?.params || []).map(p => (/^([a-z_][A-Za-z0-9_]*)\s*(:|$)/.exec(p) || [])[1] || '');
  }
}

// The hints in a range of the source, in order.
export function verumHints(src: string, range: Span, opts: CompletionOptions = {}): VerumHint[] {
  const a = new Analysis(src, -1);
  const types = new Types(a, opts);
  const out: VerumHint[] = [];
  const inRange = (p: number): boolean => range.start <= p && p <= range.end;
  const seen = new Set<number>();
  for (const b of a.bindings) {
    if (!inRange(b.end) || seen.has(b.start) || b.name.length !== b.end - b.start) { continue; }
    seen.add(b.start);
    if (b.what === 'participant' || b.detail === 'parameter') { continue; }
    const i = a.T.findIndex(t => t.start === b.start);
    // The type of `x = 1` is plain.
    if (a.text(i + 1) === '=' && a.T[i + 2] && isLiteral(a.T[i + 2]) && (a.T[i + 3] === undefined || isSep(a.T[i + 3]) || a.text(i + 3) === ',' || isClose(a.T[i + 3]))) { continue; }
    const type = types.binding(b);
    if (type === undefined) { continue; }
    const short = type.length > MAX_LABEL ? `${type.slice(0, MAX_LABEL - 1)}…` : type;
    out.push({ at: b.end, label: `: ${short}`, kind: 'type', tooltip: short === type ? undefined : type });
  }
  a.T.forEach((t, o) => {
    if (t.kind !== 'sym' || t.text !== '(' || t.start > range.end || a.close(o) >= a.T.length || a.T[a.close(o)].end < range.start) { return; }
    let n = 0;
    let names: string[] | undefined;
    for (let j = o + 1; j < a.close(o); j++) {
      const x = a.T[j];
      if (isOpen(x)) { j = a.close(j); continue; }
      if (x.text === ',' && x.kind === 'sym') { n++; continue; }
      if (!isLiteral(x) || !(j === o + 1 || a.text(j - 1) === ',') || !(j + 1 === a.close(o) || a.text(j + 1) === ',') || !inRange(x.start)) { continue; }
      if (names === undefined) { names = piped(a, o) ? types.parameters(o).slice(1) : types.parameters(o); }
      const name = names[n];
      if (name && !name.startsWith('_')) { out.push({ at: x.start, label: `${name}:`, kind: 'parameter' }); }
    }
  });
  return out.sort((x, y) => x.at - y.at);
}
