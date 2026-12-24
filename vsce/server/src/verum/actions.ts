// Code actions for Verum (.verum), from the text and without the compiler:
//   * quick fixes for spellings the compiler refuses and has one answer for,
//     mostly JavaScript's (`&&`, `===`, 'text', `c ? a : b`, `const`,
//     `assume`), and for a missing first line;
//   * the missing arms of a `match`, when its type is declared in the file
//     (or is a Bool, Maybe or Either, or its arms are numbers).
//
// A fix for a syntax error is offered only if the editor parser gets past
// the error with it. Fixes that would need a decision (what replaces a
// `commit()` in the wrong place, what type a parameter has) are not here.

import { Analysis, Completer, isSep, lex, OPEN, CLOSE, Span, Tok } from './completion';
import { canDeclare } from './rename';
import { verumSyntaxErrors } from './syntax';

export interface ActionEdit extends Span { text: string }

export interface VerumAction {
  title: string;
  edits: ActionEdit[];   // in order, not overlapping
  at: Span;              // the text it is about
  syntax: boolean;       // whether it fixes a syntax error there
  error?: number;        // where that error is, if not at the first edit
}

// More than this many in the range (as with everything selected) are not
// offered: each takes two parses.
const MAX_FIXES = 20;

export function applyEdits(src: string, edits: ActionEdit[]): string {
  let out = '';
  let at = 0;
  for (const e of edits) { out += src.slice(at, e.start) + e.text; at = e.end; }
  return out + src.slice(at);
}

// ------------------------------------------------- what the lexer rejects

interface Raw extends Span { what: 'op' | 'quote' | 'comment' }

// The operators and quotes that are not Verum's, outside strings and
// comments, and the block comments.
function foreign(src: string): Raw[] {
  const out: Raw[] = [];
  const re = /"(?:\\.|[^"\\\r\n])*"?|\/\/[^\r\n]*|\/\*[^]*?\*\/|'(?:\\.|[^'\\\r\n])*'|&&|\|\||===|!==|!=|!|\?/g;
  for (let m = re.exec(src); m !== null; m = re.exec(src)) {
    const t = m[0];
    if (t[0] === '"' || t.startsWith('//') || t === '!=') { continue; }
    out.push({ start: m.index, end: m.index + t.length, what: t[0] === '\'' ? 'quote' : t.startsWith('/*') ? 'comment' : 'op' });
  }
  return out;
}

const OPERATORS: { [op: string]: string } = { '&&': 'and', '||': 'or', '!': 'not', '===': '==', '!==': '!=' };

function operatorFix(src: string, r: Raw): VerumAction | undefined {
  const op = src.slice(r.start, r.end);
  const to = OPERATORS[op];
  if (to === undefined) { return undefined; }
  const word = /^[a-z]/.test(to);
  const before = word && op !== '!' && /\S/.test(src[r.start - 1] || ' ') ? ' ' : '';
  const after = word && /\S/.test(src[r.end] || ' ') ? ' ' : '';
  return { title: `Replace \`${op}\` with \`${to}\``, edits: [{ start: r.start, end: r.end, text: before + to + after }], at: r, syntax: true };
}

function quoteFix(src: string, r: Raw): VerumAction {
  const body = src.slice(r.start + 1, r.end - 1).replace(/\\.|"/g, m => m === '\\\'' ? '\'' : m === '"' ? '\\"' : m);
  return { title: 'Use double quotes', edits: [{ start: r.start, end: r.end, text: `"${body}"` }], at: r, syntax: true };
}

function commentFix(src: string, r: Raw): VerumAction | undefined {
  // Code after the comment would become part of it.
  if (!/^[ \t]*(\r?\n|$)/.test(src.slice(r.end))) { return undefined; }
  const lineStart = src.lastIndexOf('\n', r.start - 1) + 1;
  const indent = (/^[ \t]*/.exec(src.slice(lineStart, r.start)) as RegExpExecArray)[0];
  const lines = src.slice(r.start + 2, r.end - 2).replace(/^\*+/, '').split(/\r?\n/)
    .map((l, i) => (i === 0 ? l : l.replace(/^[ \t]*(\*+(?=[ \t]|$))?/, '')).replace(/^[ \t]/, '').replace(/[ \t]+$/, ''));
  while (lines.length > 1 && lines[0] === '') { lines.shift(); }
  while (lines.length > 1 && lines[lines.length - 1] === '') { lines.pop(); }
  const text = lines.map(l => l === '' ? '//' : `// ${l}`).join(`${eol(src)}${indent}`);
  return { title: 'Use `//` comments', edits: [{ start: r.start, end: r.end, text }], at: r, syntax: true };
}

// The source with these replaced, at the same length, by what the lexer reads
// (it would skip them, and with `!b` the `b`): operators by operators, the
// text of quotes and comments by nothing it takes for code.
const STAND_INS: { [op: string]: string } = { '&&': '==', '||': '==', '!': '-', '===': '== ', '!==': '!= ', '?': ' ' };
function readable(src: string, raw: Raw[]): string {
  let out = '';
  let at = 0;
  for (const r of raw) {
    const t = src.slice(r.start, r.end);
    out += src.slice(at, r.start) + (r.what === 'op' ? STAND_INS[t]
      : r.what === 'quote' ? `"${'x'.repeat(t.length - 2)}"` : t.replace(/[^\r\n]/g, ' '));
    at = r.end;
  }
  return out + src.slice(at);
}

const eol = (src: string): string => /\r\n/.test(src) ? '\r\n' : '\n';

// ------------------------------------------------------- fixes from tokens

// What an expression cannot go on through, to the left or the right.
const BOUNDARY = new Set([
  ',', '=', '=>', '->', '|>', ':', '|', ';', '..', 'let', 'if', 'else', 'match',
  'next', 'transfer', 'to', 'publishes', 'pays', 'paying', 'allowing', 'checking', 'within',
  'invariant', 'while', 'when', 'then', 'as', 'on', 'return',
]);
const isBoundary = (t: Tok): boolean => isSep(t) || (t.kind !== 'string' && BOUNDARY.has(t.text));
const isOpen = (t: Tok): boolean => t.kind === 'sym' && OPEN.has(t.text);
const isClose = (t: Tok): boolean => t.kind === 'sym' && CLOSE.has(t.text);

// The first token of the expression that ends before token k.
function exprStart(T: Tok[], k: number): number {
  let depth = 0;
  let j = k;
  for (; j > 0; j--) {
    const t = T[j - 1];
    if (isClose(t)) { depth++; } else if (isOpen(t)) { if (depth-- === 0) { break; } } else if (depth === 0 && isBoundary(t)) { break; }
  }
  return j;
}

// The token after the expression that starts at token k.
function exprEnd(T: Tok[], k: number): number {
  let depth = 0;
  let j = k;
  for (; j < T.length; j++) {
    const t = T[j];
    if (isOpen(t)) { depth++; } else if (isClose(t)) { if (depth-- === 0) { break; } } else if (depth === 0 && isBoundary(t)) { break; }
  }
  return j;
}

function ternaryFix(src: string, T: Tok[], r: Raw, all: Raw[]): VerumAction | undefined {
  const k = T.findIndex(t => t.start >= r.end);
  if (k <= 0) { return undefined; }
  const c = exprStart(T, k);
  const colon = exprEnd(T, k);
  if (c === k || colon === k || T[colon]?.text !== ':') { return undefined; }
  const end = exprEnd(T, colon + 1);
  if (end === colon + 1 || T[end]?.text === ':') { return undefined; }
  const at = { start: T[c].start, end: T[end - 1].end };
  // Nested ones, and records (which braces would make a block of), are left.
  if (all.some(o => o !== r && o.start >= at.start && o.end <= at.end && src[o.start] === '?')) { return undefined; }
  if (T[k].text === '{' || T[colon + 1].text === '{') { return undefined; }
  // `if S { ...` would read the braces as the constructor's fields.
  const [l, m] = c === k - 1 && /^[A-Z]/.test(T[c].text) ? ['(', ')'] : ['', ''];
  // Only what is between the operands changes, so that a fix inside one can
  // be tried together with this.
  const edits = [
    { start: at.start, end: at.start, text: `if ${l}` },
    { start: T[k - 1].end, end: T[k].start, text: `${m} { ` },
    { start: T[colon - 1].end, end: T[colon + 1].start, text: ' } else { ' },
    { start: at.end, end: at.end, text: ' }' },
  ];
  if (/\/\/|\n/.test(src.slice(at.start, at.end).replace(/"(?:\\.|[^"\\])*"/g, ''))) { return undefined; }
  return { title: 'Replace `c ? a : b` with `if c { a } else { b }`', edits, at, error: r.start, syntax: true };
}

const ORDER = new Set(['<', '<=', '>', '>=']);

// `a < b < c`, from the second operator, at token k.
function chainFix(src: string, T: Tok[], k: number): VerumAction | undefined {
  // Only an operand without a call or a block is written twice.
  let j = k - 1;
  while (j >= 0 && (T[j].kind === 'number' || (T[j].kind === 'word' && !isBoundary(T[j]) && !['and', 'or', 'not'].includes(T[j].text))
    || ['.', '+', '-', '*', '/', '%'].includes(T[j].text))) { j--; }
  if (j < 1 || j === k - 1 || !ORDER.has(T[j].text) || T[j].kind !== 'sym') { return undefined; }
  // `not a < b < c` negates the whole chain.
  for (let i = j - 1, s = exprStart(T, j); i >= s; i--) {
    if (T[i].text === 'not' && T[i - 1]?.text !== '.') { return undefined; }
    if (T[i].text === 'and' || T[i].text === 'or') { break; }
  }
  const mid = src.slice(T[j + 1].start, T[k - 1].end);
  if (/[\r\n]/.test(mid)) { return undefined; }
  return {
    title: `Compare with \`${mid}\` twice, joined by \`and\``,
    edits: [{ start: T[k].start, end: T[k].start, text: `and ${mid} ` }],
    at: { start: T[j].start, end: T[k].end }, syntax: true,
  };
}

const swap = (t: Tok, to: string, at: Span, syntax: boolean): VerumAction =>
  ({ title: `Replace \`${t.text}\` with \`${to}\``, edits: [{ start: t.start, end: t.end, text: to }], at, syntax });

function tokenFix(src: string, T: Tok[], k: number): VerumAction | undefined {
  const t = T[k];
  if (t.kind === 'sym') { return ORDER.has(t.text) ? chainFix(src, T, k) : undefined; }
  if (t.kind === 'number') {
    if (!/^[0-9_]+$/.test(t.text) || T[k - 1]?.text === 'verum') { return undefined; }
    const to = t.text.replace(/_+/g, '_').replace(/^[0_]+(?=[0-9])/, '').replace(/_$/, '');
    return to === t.text ? undefined : swap(t, to, t, true);
  }
  if (t.kind !== 'word' || T[k - 1]?.text === '.') { return undefined; }
  const next = T[k + 1];
  const starts = isSep(T[k - 1]) || T[k - 1].text === '{' || T[k - 1].text === 'pub';
  const upTo = (e: Tok): Span => ({ start: t.start, end: e.end });
  if ((t.text === 'const' || t.text === 'var') && starts && next && (next.kind === 'word' || next.text === '(' || next.text === '{')) {
    return swap(t, 'let', upTo(next), true);
  }
  if (t.text === 'function' && next && (next.text === '(' || (next.kind === 'word' && T[k + 2]?.text === '('))) {
    // `function (x) {` parses, as a call.
    return swap(t, 'fn', upTo(next), next.text !== '(');
  }
  if (next?.text !== '(' || next.kind !== 'sym') { return undefined; }
  if (t.text === 'assume') { return swap(t, 'check', t, false); }
  if (T[k + 2]?.text !== ')') { return undefined; }
  const call = upTo(T[k + 2]);
  if (t.text === 'fail') { return { title: 'Replace `fail()` with `check(false)`', edits: [{ ...call, text: 'check(false)' }], at: call, syntax: false }; }
  if ((t.text === 'commit' || t.text === 'exit') && starts && (isSep(T[k + 3]) || T[k + 3].text === '}')) {
    return { title: `Remove \`${t.text}()\`, which the compiler inserts`, edits: [{ ...removal(src, call), text: '' }], at: call, syntax: false };
  }
  return undefined;
}

// The whole line if there is nothing else on it.
function removal(src: string, s: Span): Span {
  const end = s.end + (/^[ \t]*;/.exec(src.slice(s.end)) || [''])[0].length;
  const from = src.lastIndexOf('\n', s.start - 1) + 1;
  const rest = /^[ \t]*(\r?\n|$)/.exec(src.slice(end));
  return rest !== null && /^[ \t]*$/.test(src.slice(from, s.start)) ? { start: from, end: end + rest[0].length } : { start: s.start, end };
}

function headerFix(src: string, T: Tok[]): VerumAction | undefined {
  const first = T.find(t => !isSep(t));
  if (first?.text === 'verum') { return undefined; }
  const start = src.charCodeAt(0) === 0xFEFF ? 1 : 0;
  const nl = eol(src);
  return {
    title: 'Add the first line, `verum 0.1`',
    edits: [{ start, end: start, text: `verum 0.1${nl}${first && !/^\s*\n/.test(src.slice(start)) ? nl : ''}` }],
    at: first ? { start: 0, end: first.end } : { start: 0, end: src.length }, syntax: true,
  };
}

// --------------------------------------------------------- the match's arms

interface Variant { name: string; fields?: string[]; payload?: boolean }

const BUILTIN_SUMS: Variant[][] = [
  [{ name: 'Some', payload: true }, { name: 'None' }],
  [{ name: 'Left', payload: true }, { name: 'Right', payload: true }],
  [{ name: 'true' }, { name: 'false' }],
];

// The constructors of a type declared in the file, in order.
function variantsOf(a: Analysis, type: string): Variant[] {
  const out: Variant[] = [];
  a.ctors.forEach((of, name) => {
    if (of !== type) { return; }
    const at = a.ctorAt.get(name) as Span;
    const o = a.T.findIndex(t => t.start === at.start) + 1;
    const v: Variant = { name };
    if (a.text(o) === '(') { v.payload = true; }
    if (a.text(o) === '{') {
      v.fields = [];
      for (let j = o + 1; j < a.close(o); j++) {
        if (isOpen(a.T[j])) { j = a.close(j); } else if (a.T[j].kind === 'word' && a.text(j + 1) === ':') { v.fields.push(a.T[j].text); }
      }
    }
    out.push(v);
  });
  return out;
}

// The variants that the arms from token o + 1 to c leave out, or undefined
// when the arms do not say, or leave nothing out.
function missing(a: Analysis, o: number, c: number): Variant[] | undefined {
  const seen = new Set<string>();
  let numbers = false;
  for (let j = o + 1; j < c; j++) {
    if (isSep(a.T[j]) || a.text(j) === ',') { continue; }
    const p = a.T[j];
    let guard = false;
    let k = j;
    for (; k < c && a.text(k) !== '=>'; k++) {
      if (isSep(a.T[k])) { return undefined; }
      if (a.T[k].text === 'if') { guard = true; }
      if (isOpen(a.T[k])) { k = a.close(k); }
    }
    if (k >= c) { return undefined; }
    if (p.kind === 'number') {
      numbers = true;
    } else if (p.kind !== 'word') {
      return undefined;
    } else if (/^[A-Z]/.test(p.text) || p.text === 'true' || p.text === 'false') {
      seen.add(p.text);
    } else if (!guard) {
      return undefined;   // `_` or a name: every other value
    }
    // To the end of the arm's body.
    for (j = k + 1; j < c && !isSep(a.T[j]) && a.text(j) !== ','; j++) {
      if (isOpen(a.T[j])) { j = a.close(j); }
    }
  }
  if (numbers) { return seen.size === 0 ? [{ name: '_' }] : undefined; }
  if (seen.size === 0) { return undefined; }
  const one = [...seen][0];
  const type = a.ctors.get(one);
  const all = type !== undefined ? variantsOf(a, type) : BUILTIN_SUMS.find(s => s.some(v => v.name === one)) || [];
  if ([...seen].some(s => !all.some(v => v.name === s))) { return undefined; }
  const left = all.filter(v => !seen.has(v.name));
  return left.length > 0 ? left : undefined;
}

// The type written for the parameter that is the whole subject of a match.
function subjectType(a: Analysis, k: number, o: number): string | undefined {
  if (o !== k + 2 || a.T[k + 1].kind !== 'word') { return undefined; }
  const b = new Completer(a, a.T[k].start, {}).visible().filter(x => x.name === a.text(k + 1)).pop();
  if (b === undefined) { return undefined; }
  const d = a.T.findIndex(t => t.start === b.start);
  return a.text(d + 1) === ':' && [',', ')'].includes(a.text(d + 3) as string) ? a.text(d + 2) : undefined;
}

function armsFix(src: string, clean: string, k: number): VerumAction | undefined {
  const a = new Analysis(clean, k);
  // The arms' brace: the first at the level of `match`.
  let o = k + 1;
  while (o < a.T.length && !(a.text(o) === '{' && a.stackAt[o + 1]?.slice(-1)[0]?.kind === 'arms')) {
    if (isSep(a.T[o]) || isClose(a.T[o])) { return undefined; }
    o = isOpen(a.T[o]) ? a.close(o) + 1 : o + 1;
  }
  const c = a.close(o);
  if (c >= a.T.length) { return undefined; }
  const inside = src.slice(a.T[o].end, a.T[c].start);
  const empty = /^\s*$/.test(inside);
  let left: Variant[] | undefined;
  if (empty) {
    const type = subjectType(a, k, o);
    left = type === undefined ? undefined : type === 'Bool' ? BUILTIN_SUMS[2] : variantsOf(a, type);
  } else {
    left = missing(a, o, c);
  }
  if (left === undefined || left.length === 0) { return undefined; }

  // Verum has no shadowing, so what an arm binds needs a name of its own.
  const taken = new Set<string>([...a.typeAt.keys(), ...a.ctors.keys(), ...a.decls.keys()]);
  const scopes = new Set<number>();
  for (let s: number | undefined = a.scopeAt[k]; s !== undefined; s = a.scopeParent.get(s)) { scopes.add(s); }
  a.bindings.forEach(b => { if (scopes.has(b.scope)) { taken.add(b.name); } });
  const fresh = (want: string, used: Set<string>): string => {
    let n = want;
    for (let i = 2; taken.has(n) || used.has(n) || !canDeclare(n) || !/^[a-z_]/.test(n); i++) { n = `${want.replace(/^[A-Z]/, x => x.toLowerCase())}${i}`; }
    used.add(n);
    return n;
  };
  const arms = left.map(v => {
    const used = new Set<string>();
    const fields = (v.fields || []).map(f => { const n = fresh(f, used); return n === f ? f : `${f}: ${n}`; });
    const p = v.payload ? `(${fresh('value', used)})` : v.fields === undefined ? '' : fields.length > 0 ? ` { ${fields.join(', ')} }` : ' { }';
    return `${v.name}${p} => TODO`;
  });

  const nl = eol(src);
  const indentAt = (at: number): string => (/^[ \t]*/.exec(src.slice(src.lastIndexOf('\n', at - 1) + 1)) as RegExpExecArray)[0];
  const closeLine = src.lastIndexOf('\n', a.T[c].start - 1) + 1;
  const alone = closeLine > a.T[o].start && /^[ \t]*$/.test(src.slice(closeLine, a.T[c].start));
  let edit: ActionEdit;
  if (empty) {
    const base = indentAt(a.T[k].start);
    edit = { start: a.T[o].end, end: a.T[c].start, text: `${nl}${arms.map(x => `${base}  ${x}${nl}`).join('')}${base}` };
  } else if (alone) {
    const first = a.T[o + 1].start;
    const own = /^[ \t]*$/.test(src.slice(src.lastIndexOf('\n', first - 1) + 1, first));
    const indent = own ? indentAt(first) : `${indentAt(a.T[c].start)}  `;
    edit = { start: closeLine, end: closeLine, text: arms.map(x => `${indent}${x}${nl}`).join('') };
  } else {
    const last = a.T[c - 1];
    edit = { start: last.end, end: last.end, text: `${last.text === ',' ? ' ' : ', '}${arms.join(', ')}` };
  }
  const what = left[0].name === '_' ? 'Add an arm for every other value'
    : left.length === 1 ? `Add the missing arm \`${left[0].name}\`` : `Add the ${left.length} missing arms`;
  // Without arms the syntax error is at the closing brace.
  return { title: what, edits: [edit], at: { start: a.T[k].start, end: empty ? a.T[c].end : a.T[o].end }, syntax: empty };
}

// ------------------------------------------------------------- all of them

const touches = (a: Span, b: Span): boolean => a.start <= b.end && b.start <= a.end;

// Where the first syntax error is in the source with these edits, as an
// offset in the source without them, or -1.
function errorAt(src: string, edits: ActionEdit[]): number {
  const text = applyEdits(src, edits);
  const e = verumSyntaxErrors(text)[0];
  if (e === undefined || e.warning) { return -1; }
  let at = 0;
  for (let l = 1; l < e.line; l++) { at = text.indexOf('\n', at) + 1; }
  at += e.column;
  let shift = 0;
  for (const x of edits) {
    const start = x.start + shift;
    if (at < start) { break; }
    if (at < start + x.text.length) { return x.start; }
    shift += x.text.length - (x.end - x.start);
  }
  return at - shift;
}

// Whether the parser gets further with the fix than without it. The fixes
// before it are applied first, or it would stop at what they fix.
function helps(src: string, f: VerumAction, before: VerumAction[]): boolean {
  const key = f.error === undefined ? f.edits[0].start : f.error;
  const done: ActionEdit[] = [];
  for (const b of before) {
    if (b.syntax && b.edits.every(e => e.end <= key) && (done.length === 0 || done[done.length - 1].end <= b.edits[0].start)) { done.push(...b.edits); }
  }
  const was = errorAt(src, done);
  if (was >= 0 && was < f.at.start) { return true; }   // stopped by something else, before it
  // An insertion goes before a replacement at the same place.
  const both = [...f.edits, ...done].sort((x, y) => x.start - y.start || x.end - y.end);
  const now = errorAt(src, both);
  if (!f.syntax) { return was >= 0 || now < 0; }
  if (was < 0) { return false; }
  if (now < 0) { return true; }
  return now > was;
}

// The code actions for a range (or a cursor, if it is empty), in UTF-16
// code units, by position.
export function verumActions(src: string, range: Span): VerumAction[] {
  const raw = foreign(src);
  const clean = readable(src, raw);
  const T = lex(clean);

  const fixes: (VerumAction | undefined)[] = [headerFix(src, T)];
  for (const r of raw) {
    fixes.push(r.what === 'quote' ? quoteFix(src, r) : r.what === 'comment' ? commentFix(src, r)
      : src[r.start] === '?' ? ternaryFix(src, T, r, raw) : operatorFix(src, r));
  }
  T.forEach((_, k) => fixes.push(tokenFix(src, T, k)));
  const all = (fixes.filter(f => f !== undefined) as VerumAction[]).sort((x, y) => x.edits[0].start - y.edits[0].start);
  let out = all.filter(f => touches(f.at, range));
  out = out.length > MAX_FIXES ? [] : out.filter(f => helps(src, f, all.filter(b => b !== f)));

  // The innermost `match` whose head (or empty braces) is in the range.
  const heads = T.map((t, k) => t.text === 'match' && T[k - 1]?.text !== '.' && t.start <= range.end ? k : -1).filter(k => k >= 0);
  for (const k of heads.slice(-MAX_FIXES).reverse()) {
    const f = armsFix(src, clean, k);
    if (f !== undefined && touches(f.at, range) && helps(src, f, all)) { out.push(f); break; }
  }
  return out;
}
