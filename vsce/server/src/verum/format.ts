// The formatter for Verum (.verum), in the style of examples/verum.
//
// It only changes the whitespace between tokens and comments: indentation,
// spaces, trailing spaces and extra blank lines. It keeps every line break
// between code, since the author chose them and they separate items, so a
// program means the same after it. A file with a syntax error is left alone.

import { Analysis, BlockKind, CLOSE, isSep, OPEN, Span } from './completion';
import { isTimeLimit } from './folding';
import { isKeyword } from './hover';
import { verumSyntaxErrors } from './syntax';

export interface VerumEdit extends Span { text: string }
export interface FormatOptions { tabSize: number; insertSpaces: boolean }

// The blocks whose items a comma does not separate (`invariant c, "msg"`).
const CODE: Set<BlockKind> = new Set(['top', 'protocol', 'steps', 'cases', 'local', 'body']);
const CLAUSES = new Set(['publishes', 'pays', 'allowing', 'checking', 'paying', 'within', 'when', 'as', 'invariant', 'while']);

// A token or a comment, with the line breaks before it.
interface Atom extends Span {
  text: string;
  tok: number;       // its index in the tokens, or -1 for a comment
  breaks: number;
}

// The tokens and comments of a source without syntax errors, in order.
function atoms(a: Analysis): Atom[] {
  const out: Atom[] = [];
  let breaks = 0;
  const gap = (from: number, to: number): void => {
    for (const re = /\r?\n|\/\/[^\r\n]*/g, text = a.src.slice(from, to); ;) {
      const m = re.exec(text);
      if (m === null) { break; }
      if (!m[0].startsWith('//')) { breaks++; continue; }
      const comment = m[0].replace(/[ \t]+$/, '');
      out.push({ text: comment, tok: -1, breaks, start: from + m.index, end: from + m.index + comment.length });
      breaks = 0;
    }
  };
  let at = 0;
  a.T.forEach((t, i) => {
    if (t.kind === 'nl') { return; }
    gap(at, t.start);
    out.push({ text: t.text, tok: i, breaks, start: t.start, end: t.end });
    breaks = 0;
    at = t.end;
  });
  gap(at, a.src.length);
  return out;
}

// Whether a space goes between the tokens at i and j on one line.
function spaced(a: Analysis, i: number, j: number): boolean {
  const T = a.T;
  const [x, y] = [T[i].text, T[j].text];
  const [xs, ys] = [T[i].kind === 'sym', T[j].kind === 'sym'];
  if (xs && (x === '(' || x === '[' || x === '.' || x === '..')) { return false; }
  if (ys && [')', ']', ',', ';', '.', ':'].includes(y)) { return false; }
  if (ys && (y === '(' || y === '[')) {
    if (xs) { return x !== ')' && x !== ']'; }
    if (T[i].kind !== 'word') { return true; }
    // A call, a declaration or an index; after a keyword, a group.
    return x !== 'fn' && x !== 'setOptions' && isKeyword(T, i);
  }
  return true;
}

// The indentation of the lines, in levels, by the first token on each.
function levels(a: Analysis, first: (i: number) => boolean): Map<number, number> {
  const T = a.T;
  const out = new Map<number, number>();
  interface Frame {
    commas: boolean;       // whether a comma ends an item
    content: number;       // the level of its items
    close: number;         // the level of its closing bracket
    item: number;          // the token the current item starts with, or -1
    itemLevel: number;     // the level of the line that is on
    itemFirst: boolean;    // whether it is first on that line
    clause: boolean;       // whether a line of the item started with a clause
  }
  const frame = (commas: boolean, close: number, content: number): Frame =>
    ({ commas, content, close, item: -1, itemLevel: content, itemFirst: true, clause: false });
  const stack: Frame[] = [frame(false, 0, 0)];
  let level = 0;     // of the current line
  let head = -1;     // its first token

  // The level of a line starting with an `else`, if it is that of an `if`.
  const elseLevel = (i: number): number | undefined => {
    let ended = 0;   // the `if`s that have their `else` already
    let chain = -1;  // the `else` of an `else if` this one goes with
    for (const j of a.itemBack(i)) {
      if (!isKeyword(T, j) || j === chain) { continue; }
      if (T[j].text === 'else') { ended++; continue; }
      if (T[j].text !== 'if' && T[j].text !== 'within') { continue; }
      if (ended > 0) { ended--; continue; }
      if (T[j].text === 'within') { return undefined; }
      if (a.text(j - 1) !== 'else') { return out.get(j); }
      if (out.has(j - 1)) { return out.get(j - 1); }
      chain = j - 1;
    }
    return undefined;
  };
  // Whether the `{` at i is the block of what a participant or caller does,
  // which is indented from the step, not from its last clause.
  const isBody = (i: number, f: Frame): boolean => {
    if (f.commas || ['checking', 'else'].includes(a.text(i - 1) as string)) { return false; }
    const own = a.itemBack(i).filter(j => j >= f.item && isKeyword(T, j)).map(j => T[j].text);
    if (own.includes('if') || own.includes('match')) { return false; }
    return own.some(w => ['publishes', 'pays', 'call', 'then'].includes(w)) || (own.includes('on') && own.includes('as'));
  };

  for (let i = 0; i < T.length; i++) {
    const t = T[i];
    let f = stack[stack.length - 1];
    if (isSep(t)) { f.item = -1; continue; }
    const closing = t.kind === 'sym' && CLOSE.has(t.text);
    const starts = !closing && t.text !== ',' && (f.item < 0 || isTimeLimit(a, f.item, i));
    if (first(i)) {
      const continued = f.itemFirst || !f.commas ? f.itemLevel + 1 : f.content;
      if (closing) {
        level = f.close;
      } else if (starts) {
        level = f.content;
      } else if (t.text === '{' || (t.text === 'then' && isKeyword(T, i))) {
        level = f.itemLevel;
      } else if (CLAUSES.has(t.text) && isKeyword(T, i)) {
        level = continued;
        f.clause = true;
      } else if (t.text === 'else' && a.text(i - 1) === '}' && out.has(i - 1)) {
        level = out.get(i - 1) as number;
      } else {
        level = (t.text === 'else' ? elseLevel(i) : undefined) ?? continued + (f.clause ? 1 : 0);
      }
      out.set(i, level);
      head = i;
    }
    if (starts) {
      f.item = i;
      f.itemLevel = level;
      f.itemFirst = head === i;
      f.clause = false;
    }
    if (f.commas && t.text === ',') { f.item = -1; }
    if (closing) {
      if (stack.length > 1) { stack.pop(); }
      f = stack[stack.length - 1];
    } else if (t.kind === 'sym' && OPEN.has(t.text)) {
      const close = t.text === '{' && isBody(i, f) ? f.itemLevel : level;
      const inside = a.stackAt[i + 1];
      stack.push(frame(t.text !== '{' || !CODE.has(inside[inside.length - 1].kind), close, close + 1));
    }
  }
  return out;
}

// The edits that format the Verum source `src`, in order, each replacing
// whitespace; none if it has a syntax error. With `range`, only those that
// touch it. Offsets are in UTF-16 code units.
export function verumFormat(src: string, options: FormatOptions, range: Span = { start: 0, end: src.length }): VerumEdit[] {
  if (verumSyntaxErrors(src).length > 0) { return []; }
  const a = new Analysis(src, -1);
  const A = atoms(a);
  const eol = src.includes('\r\n') ? '\r\n' : '\n';
  const unit = options.insertSpaces ? ' '.repeat(Math.max(1, options.tabSize)) : '\t';
  const atomOf = new Map<number, number>();
  A.forEach((x, n) => { if (x.tok >= 0) { atomOf.set(x.tok, n); } });
  const isFirst = (n: number): boolean => n === 0 || A[n].breaks > 0;
  const level = levels(a, i => isFirst(atomOf.get(i) as number));
  const isCloser = (x: Atom | undefined): boolean => x !== undefined && x.tok >= 0 && a.T[x.tok].kind === 'sym' && CLOSE.has(x.text);

  // The whitespace before each atom, but for the comments that end a line.
  const before: string[] = [];
  A.forEach((x, n) => {
    const prev = A[n - 1];
    if (!isFirst(n)) {
      before.push(x.tok < 0 || !spaced(a, prev.tok, x.tok) ? '' : ' ');
      return;
    }
    let lv = 0;
    if (x.tok >= 0) {
      lv = level.get(x.tok) as number;
    } else {
      // A comment goes with the code after it, or ends its block.
      let m = n;
      while (m < A.length && A[m].tok < 0) { m++; }
      if (m < A.length) { lv = (level.get(A[m].tok) as number) + (isCloser(A[m]) ? 1 : 0); }
    }
    const opened = prev !== undefined && prev.tok >= 0 && a.T[prev.tok].kind === 'sym' && OPEN.has(prev.text);
    const blank = x.breaks > 1 && !opened && !isCloser(x);
    before.push((n === 0 ? '' : blank ? eol + eol : eol) + unit.repeat(lv));
  });

  // Comments that end lines in a row, and start in one column, stay so.
  const column = (n: number): number => A[n].start - (src.lastIndexOf('\n', A[n].start - 1) + 1);
  const width = (n: number): number => {
    let w = 0;
    let m = n - 1;
    for (; ; m--) {
      w += A[m].text.length;
      if (isFirst(m)) { break; }
      w += before[m].length;
    }
    return w + before[m].length - (before[m].lastIndexOf('\n') + 1);
  };
  const ends = A.map((_, n) => n).filter(n => A[n].tok < 0 && !isFirst(n));
  for (let i = 0; i < ends.length;) {
    let j = i + 1;
    // One line apart: exactly one line break from comment to comment.
    while (j < ends.length && column(ends[j]) === column(ends[i])
      && A.slice(ends[j - 1] + 1, ends[j] + 1).reduce((s, x) => s + x.breaks, 0) === 1) { j++; }
    const group = ends.slice(i, j);
    const gap = Math.max(1, Math.min(...group.map(n => A[n].start - A[n - 1].end)));
    const to = Math.max(...group.map(width)) + gap;
    group.forEach(n => { before[n] = ' '.repeat(to - width(n)); });
    i = j;
  }

  const edits: VerumEdit[] = [];
  const edit = (start: number, end: number, text: string): void => {
    if (src.slice(start, end) !== text && end >= range.start && start <= range.end) { edits.push({ start, end, text }); }
  };
  A.forEach((x, n) => edit(n === 0 ? 0 : A[n - 1].end, x.start, before[n]));
  if (A.length > 0) { edit(A[A.length - 1].end, src.length, eol); }
  return edits;
}
