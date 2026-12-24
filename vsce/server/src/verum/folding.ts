// Code folding for Verum (.verum), by whole lines. Like completion
// (./completion) it reads tokens, so it works in a file that does not parse.
//
// What folds: a bracketed group, an item (a declaration, step, case or arm)
// that goes on over several lines, a run of imports, a run of comment lines,
// and what is between `// #region` and `// #endregion`.

import { Analysis, BlockKind, CLOSE, isSep, OPEN } from './completion';
import { isKeyword } from './hover';

// Lines `start` to `end`, from 0: folded, only `start` stays visible.
export interface VerumFold { start: number; end: number; kind?: 'comment' | 'imports' | 'region' }

// The blocks whose items a comma does not separate (`invariant c, "msg"`).
const CODE: Set<BlockKind> = new Set(['top', 'protocol', 'steps', 'cases', 'local', 'body']);

// Whether the `within` at token i is the time limit of a `fork` or `reduce`,
// which continues the line of its last case (`item` is where that starts): it
// comes after the case's block, not among its clauses.
export function isTimeLimit(a: Analysis, item: number, i: number): boolean {
  return i > item && a.text(i) === 'within' && a.text(item) === 'on' && a.text(i - 1) === '}'
    && a.text(a.open(i - 1) - 1) !== 'checking' && isKeyword(a.T, i);
}

// The folds of the Verum source `src`, by first line; at most one starts on
// each line, and any two are nested or apart.
export function verumFolds(src: string): VerumFold[] {
  const a = new Analysis(src, -1);
  const T = a.T;
  const lines = src.split(/\r\n|\n|\r/);
  const lineStart: number[] = [0];
  for (const re = /\r\n|\n|\r/g; re.exec(src) !== null;) { lineStart.push(re.lastIndex); }
  // The line of each token, and the first token on each line.
  const lineOf: number[] = [];
  const firstOn = new Map<number, number>();
  let line = 0;
  T.forEach((t, i) => {
    while (line + 1 < lineStart.length && lineStart[line + 1] <= t.start) { line++; }
    lineOf.push(line);
    if (t.kind !== 'nl' && !firstOn.has(line)) { firstOn.set(line, i); }
  });
  const closes = (i: number): boolean => T[i].kind === 'sym' && CLOSE.has(T[i].text);
  const opens = (i: number): boolean => T[i].kind === 'sym' && OPEN.has(T[i].text);
  const indent = (n: number): number => (/^\s*/.exec(lines[n]) as RegExpExecArray)[0].length;

  const folds = new Map<number, VerumFold>();
  // Of those that start on one line, the longest.
  const add = (start: number, end: number, kind?: VerumFold['kind']): void => {
    const old = folds.get(start);
    if (end > start && (old === undefined || end > old.end)) { folds.set(start, kind === undefined ? { start, end } : { start, end, kind }); }
  };
  // The last line to hide of what ends with token i: not that token's own
  // when a closing bracket starts it, or when more code follows there.
  const lastLine = (i: number, base: number = Infinity): number => {
    const n = lineOf[i];
    if (closes(firstOn.get(n) as number) && indent(n) <= base) { return n - 1; }
    for (let j = i + 1; j < T.length && lineOf[j] === n; j++) {
      if (!isSep(T[j]) && T[j].text !== ',' && !closes(j)) { return n - 1; }
    }
    return n;
  };

  T.forEach((_, o) => {
    if (opens(o) && a.close(o) < T.length) { add(lineOf[o], lastLine(a.close(o))); }
  });

  const item = (from: number, to: number): void => {
    const start = lineOf[from];
    // A group that starts on its first line folds instead, so that `if c {`
    // does not hide its `else`. One that is not closed has no end yet.
    for (let j = from; j < to; j++) {
      if (opens(j)) {
        if (a.close(j) >= T.length || (lineOf[j] === start && lineOf[a.close(j)] > start)) { return; }
        j = a.close(j);
      }
    }
    add(start, lastLine(to - 1, indent(start)));
  };
  // The items of tokens [from, to), and the runs of imports among them.
  const items = (from: number, to: number, code: boolean): void => {
    let imports: { from: number; to: number; count: number } | undefined;
    const endImports = (): void => {
      if (imports !== undefined && imports.count > 1) { add(lineOf[imports.from], lineOf[imports.to], 'imports'); }
      imports = undefined;
    };
    for (let i = from; i < to;) {
      if (isSep(T[i]) || (!code && T[i].text === ',')) { i++; continue; }
      const first = i;
      let start = i;
      let end = i;
      for (; i < to && !isSep(T[i]) && (code || T[i].text !== ','); i++) {
        if (isTimeLimit(a, start, i)) {
          item(start, i);
          start = i;
        }
        if (opens(i)) { i = Math.min(a.close(i), to - 1); }
        end = i + 1;
      }
      item(start, end);
      if (T[first].text === 'import' && isKeyword(T, first)) {
        imports = { from: imports?.from ?? first, to: end - 1, count: (imports?.count ?? 0) + 1 };
      } else {
        endImports();
      }
    }
    endImports();
  };
  items(0, T.length, true);
  T.forEach((t, o) => {
    if (t.kind === 'sym' && t.text === '{') {
      const stack = a.stackAt[o + 1];
      items(o + 1, a.close(o), CODE.has(stack[stack.length - 1].kind));
    }
  });

  // Comments. A string does not span lines, so a line starting with `//` is one.
  const regions: number[] = [];
  let run = -1;
  for (let n = 0; n <= lines.length; n++) {
    const text = n < lines.length ? lines[n].trim() : '';
    const marker = /^\/\/\s*#(region|endregion)\b/.exec(text);
    if (text.startsWith('//') && marker === null) {
      if (run < 0) { run = n; }
      continue;
    }
    if (run >= 0) { add(run, n - 1, 'comment'); run = -1; }
    if (marker !== null && marker[1] === 'region') { regions.push(n); }
    if (marker !== null && marker[1] === 'endregion' && regions.length > 0) { add(regions.pop() as number, n, 'region'); }
  }
  return [...folds.values()].sort((x, y) => x.start - y.start);
}
