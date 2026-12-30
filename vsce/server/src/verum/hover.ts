// Hover documentation for Verum (.verum), from the same token analysis as
// completion (./completion), so it works in a file that does not parse.
//
// It describes the word under the cursor: a keyword, a built-in, a type, or
// a name, with the source that declares it. It does not infer types: a
// member of a value (`xs.length`), whose meaning depends on the value's
// type, has no hover, and a `let` shows its definition rather than a type.

import KEYWORD_TO_DOCUMENTATION from '../keywordToDocumentation';
import {
  Analysis, Binding, BUILTIN_MEMBERS, builtinsOf, builtinTypesOf, CLOSE, Completer, CompletionOptions,
  isApiBy, isSep, isTypePosition, KEYWORD_DOCS, lex, members, moduleExports, OPEN, RESERVED, STDLIB_INTERFACES, Tok,
} from './completion';

export interface VerumHover {
  // 'keyword' only where the word acts as one: `to` can also be a name.
  kind: 'keyword' | 'name';
  signature?: string;       // Verum source
  documentation?: string;   // Markdown
  start: number;            // of the word, in UTF-16 code units
  end: number;
}

type Text = Pick<VerumHover, 'signature' | 'documentation'>;

// The contextual keywords (Verum.g4's `ident` rule): those that start an
// item, and those that follow a complete operand.
const ITEM_WORDS = new Set(['at', 'each', 'call', 'on', 'delete', 'setOptions', 'view', 'events']);
const CLAUSE_WORDS = new Set(['as', 'to', 'allowing', 'checking', 'paying', 'within', 'invariant', 'while', 'when', 'then']);

export function isKeyword(T: Tok[], k: number): boolean {
  const t = T[k];
  const prev = T[k - 1];
  const next = T[k + 1];
  if (t.kind !== 'word' || prev?.text === '.') { return false; }
  if (RESERVED.has(t.text)) { return true; }
  if (isApiBy(T, k)) { return true; }
  const itemStart = isSep(prev) || prev.text === '{';
  // What a keyword introduces: a name, a group or a literal, where a name
  // would be followed by an operator, a separator or the end of its group.
  const introduces = next !== undefined && (next.kind === 'word'
    ? ['and', 'or', 'publishes', 'pays'].indexOf(next.text) < 0
    : next.text === '[' || (next.text === '(' && t.text === 'setOptions'));
  if (ITEM_WORDS.has(t.text)) { return itemStart && introduces; }
  if (!CLAUSE_WORDS.has(t.text)) { return false; }
  // The time limit of a `fork` or `reduce` can come first in its block.
  if (itemStart) { return t.text === 'within' && introduces; }
  if (prev.kind === 'word') { return !isKeyword(T, k - 1) || prev.text === 'true' || prev.text === 'false'; }
  return prev.kind === 'string' || prev.kind === 'number' || CLOSE.has(prev.text);
}

// What can follow the `by` of an `api`, besides a participant.
export const CALLERS = new Map([
  ['anyone', 'Everyone may call the functions of this `api`.'],
  ['rule', 'Each function says who may call it, with `allowing`.'],
]);

const MAX_LINES = 12;

// Source text as shown in a hover: without the indentation of the line it
// starts on, and cut when long.
function excerpt(src: string, start: number, end: number): string {
  const line = src.slice(src.lastIndexOf('\n', start - 1) + 1, start);
  const indent = (/^[ \t]*/.exec(line) as RegExpExecArray)[0];
  const lines = src.slice(start, end).split(/\r?\n/)
    .map((l, i) => i > 0 && l.startsWith(indent) ? l.slice(indent.length) : l);
  return lines.length > MAX_LINES ? lines.slice(0, MAX_LINES).concat('...').join('\n') : lines.join('\n');
}

// The offset where the item or list element holding token i ends.
function elementEnd(a: Analysis, i: number, commas: boolean): number {
  let end = a.T[i].end;
  for (let j = i; j < a.T.length; j++) {
    const t = a.T[j];
    if (isSep(t) || (commas && t.text === ',') || (t.kind === 'sym' && CLOSE.has(t.text))) { break; }
    if (t.kind === 'sym' && OPEN.has(t.text)) { j = Math.min(a.close(j), a.T.length - 1); }
    end = a.T[j].end;
  }
  return end;
}

// `name: T`, from the name's token, when a type follows it.
function typed(a: Analysis, i: number): string {
  const j = a.text(i + 1) === ':' ? a.skipType(i + 2) : i + 1;
  return excerpt(a.src, a.T[i].start, a.T[Math.min(j, a.T.length) - 1].end);
}

// Whether the `{` at index o opens a refinement, `{ x: T | c }`.
export function isRefinement(a: Analysis, o: number): boolean {
  return a.text(o) === '{' && a.text(o + 2) === ':' && a.text(a.skipType(o + 3)) === '|';
}

// The type of argument n of a function type, `(T, U) -> R`.
function argumentType(type: string, n: number): string | undefined {
  const T = lex(type);
  if (T[0]?.text !== '(') { return undefined; }
  let depth = 0;
  let start = T[0].end;
  for (const t of T) {
    if (t.kind === 'sym' && OPEN.has(t.text)) { depth++; }
    const closing = t.kind === 'sym' && CLOSE.has(t.text);
    if (depth === 1 && (t.text === ',' || closing)) {
      if (n-- === 0) { return type.slice(start, t.start).trim() || undefined; }
      start = t.end;
    }
    if (closing && --depth === 0) { break; }
  }
  return undefined;
}

function describeBinding(a: Analysis, b: Binding, opts: CompletionOptions): Text {
  const i = a.T.findIndex(t => t.start === b.start);
  const decl = a.decls.get(b.name);
  switch (b.what) {
    case 'participant':
    case 'api':
    case 'view':
    case 'events':
      return { signature: decl && excerpt(a.src, a.T[i - 1].start, a.T[i - 1].start + decl.source.length) };
    case 'module':
      return { signature: `${b.detail} as ${b.name}` };
  }
  switch (b.detail) {
    case 'let': {
      let j = i;
      while (j > 0 && a.text(j) !== 'let') { j--; }
      return { signature: excerpt(a.src, a.T[j].start, elementEnd(a, j, false)) };
    }
    case 'parameter': return { signature: typed(a, i), documentation: 'A parameter.' };
    case 'match binding': return { signature: b.name, documentation: 'Bound by a `match` pattern.' };
    case 'loop state':
    case 'reduce state':
      return { signature: excerpt(a.src, b.start, elementEnd(a, i, true)), documentation: `The state of a \`${b.detail.split(' ')[0]}\`, with its initial value.` };
    case 'returns the API call\'s result':
      return { signature: b.name, documentation: 'Returns the API call\'s result to the caller.' };
    case 'API argument': {
      const stack = a.stackAt[i];
      const o = stack[stack.length - 1].idx;
      const api = a.text(o - 3) as string;
      const f = a.text(o - 1) as string;
      const field = a.decls.get(api)?.fields.filter(x => x.name === f)[0];
      const n = a.T.slice(o, i).filter(t => t.text === ',').length;
      const type = field && argumentType(field.detail, n);
      return { signature: type ? `${b.name}: ${type}` : b.name, documentation: `An argument of \`${api}.${f}\`.` };
    }
  }
  const from = /^from "(.*)"$/.exec(b.detail || '');
  if (from) {
    const src = opts.readImport && opts.readImport(from[1]);
    const e = src === undefined ? undefined : moduleExports(from[1], src).filter(x => x.label === b.name)[0];
    return { signature: e && (e.kind === 'function' || e.kind === 'type' || e.kind === 'interface') && e.detail || b.name, documentation: `From \`${from[1]}\`.` };
  }
  return { signature: b.detail };
}

// The member after the `.` at index dot.
function describeMember(a: Analysis, c: Completer, dot: number, name: string): Text | undefined {
  const obj = a.text(dot - 1) as string;
  members(a, c, dot, a.stackAt[dot + 1]);
  const m = c.result().filter(x => x.label === name)[0];
  if (m === undefined) { return undefined; }
  if (obj === 'interact' || a.decls.has(obj)) {
    if (m.detail === undefined) { return { signature: `${obj}.${name}`, documentation: m.documentation }; }
    return { signature: m.kind === 'event' ? `${obj}.${m.detail}` : `${obj}.${name}: ${m.detail}` };
  }
  if (BUILTIN_MEMBERS[obj]) {
    const doc = KEYWORD_TO_DOCUMENTATION[`${obj}.${name}`];
    return { signature: `${obj}.${name}`, documentation: doc && `From the Reach reference, in Reach syntax:\n\n${doc.trim()}` };
  }
  if (m.kind === 'constructor' && obj !== ')') { return { signature: a.types.get(m.detail as string) || name, documentation: `A constructor of \`${m.detail}\`.` }; }
  return m.kind === 'value' ? { signature: `${obj}.${name}`, documentation: m.detail } : { signature: m.detail, documentation: m.documentation };
}

function describeType(a: Analysis, name: string, opts: CompletionOptions): Text | undefined {
  const own = a.types.get(name);
  if (own !== undefined) { return { signature: own }; }
  const builtin = builtinTypesOf(opts).filter(t => t[0] === name)[0];
  return builtin && { signature: name, documentation: builtin[1] };
}

function describeName(a: Analysis, c: Completer, k: number, opts: CompletionOptions): Text | undefined {
  const T = a.T;
  const t = T[k];
  const prev = a.text(k - 1);
  const stack = a.stackAt[k];
  const inner = stack[stack.length - 1];
  if (prev === '.') { return describeMember(a, c, k - 1, t.text); }

  // The variable of a refinement, in its declaration or its condition.
  for (const s of stack.slice().reverse()) {
    if (a.text(s.idx + 1) === t.text && a.text(k + 1) !== ':' && isRefinement(a, s.idx) || s.idx === k - 1 && isRefinement(a, s.idx)) {
      return { signature: typed(a, s.idx + 1), documentation: 'The value a refinement type constrains.' };
    }
  }

  // The names of fields and events where they are declared, and the labels
  // of a record, which are not the names in scope.
  if (inner?.ch === '{') {
    if (a.text(k + 1) === ':') {
      return inner.kind === 'fields' || inner.kind === 'typefields' ? { signature: typed(a, k), documentation: 'A field.' } : undefined;
    }
    if (inner.kind === 'events' && a.text(k + 1) === '(') {
      return { signature: excerpt(a.src, t.start, T[Math.min(a.close(k + 1), T.length - 1)].end), documentation: 'An event.' };
    }
  }
  if (isTypePosition(a, k)) {
    const type = describeType(a, t.text, opts);
    if (type !== undefined) { return type; }
  }

  // The name's own declaration, or else the latest one in scope.
  const visible = c.visible().filter(b => b.name === t.text);
  const b = a.bindings.filter(x => x.start === t.start)[0] || visible[visible.length - 1];
  if (b !== undefined) {
    const d = describeBinding(a, b, opts);
    if (!b.name.startsWith('_')) { return d; }
    return { ...d, documentation: [d.documentation, 'A participant\'s secret: usable only in its `at` blocks. Publish a copy made with `reveal`.'].filter(Boolean).join('\n\n') };
  }
  const decl = a.decls.get(t.text);
  if (decl !== undefined) { return { signature: decl.source }; }
  const ctor = a.ctors.get(t.text);
  if (ctor !== undefined) { return { signature: a.types.get(ctor), documentation: `A constructor of \`${ctor}\`.` }; }
  if (a.types.has(t.text)) { return describeType(a, t.text, opts); }
  if (prev === '..' && STDLIB_INTERFACES[t.text]) {
    const fields = STDLIB_INTERFACES[t.text].map(f => `${f.name}: ${f.detail}`).join(', ');
    return { signature: `interface ${t.text} { ${fields} }`, documentation: 'From Reach\'s standard library.' };
  }
  const builtin = builtinsOf(opts).filter(x => x.name === t.text)[0];
  if (builtin !== undefined) { return { signature: builtin.detail.startsWith(t.text) ? builtin.detail : t.text, documentation: builtin.doc }; }
  return describeType(a, t.text, opts);
}

// The index of the word at `offset`, or -1. Comments are not tokens, and a
// string is not a word.
export function wordAt(T: Tok[], offset: number): number {
  const at = (t: Tok): boolean => t.kind === 'word' && t.start <= offset;
  const k = T.findIndex(t => at(t) && offset < t.end);
  // With the cursor right after a word, as on a click at its end.
  return k >= 0 ? k : T.findIndex(t => at(t) && offset === t.end);
}

// The hover for the word at `offset` (in UTF-16 code units) in the Verum
// source `src`, or undefined if there is nothing to say about it.
export function verumHover(src: string, offset: number, opts: CompletionOptions = {}): VerumHover | undefined {
  const T = lex(src);
  const k = wordAt(T, offset);
  if (k < 0) { return undefined; }
  const { start, end, text } = T[k];

  if (isKeyword(T, k)) {
    const documentation = KEYWORD_DOCS[text === 'api' && T[k - 1]?.text === 'on' ? 'on' : text];
    return documentation === undefined ? undefined : { kind: 'keyword', documentation, start, end };
  }
  if (isApiBy(T, k - 1) && CALLERS.has(text)) { return { kind: 'keyword', documentation: CALLERS.get(text), start, end }; }
  const a = new Analysis(src, k);
  const d = describeName(a, new Completer(a, start, opts), k, opts);
  return d === undefined || (!d.signature && !d.documentation) ? undefined : { kind: 'name', ...d, start, end };
}
