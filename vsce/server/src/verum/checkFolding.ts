// Check the editor's code folding for Verum (./folding):
//   1. each case below has the folds it must;
//   2. for every .verum file in the corpus, and for each cut off at many
//      points, the folds are inside the file, one to a line, and nested or
//      apart; in the whole files, every block over several lines folds and
//      hides no line that code outside it shares.
//
// usage: node out/verum/checkFolding.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { Analysis } from './completion';
import { verumFolds } from './folding';

const root = process.argv[2];

// The expected folds are drawn: each line starts with a column per fold, `>`
// at its first line, `|` where it hides, and then a `~` before the source.
interface Case { name: string; src: string; kinds?: string }
const cases: Case[] = [
  { name: 'empty', src: ' ~' },
  { name: 'one line', src: ' ~fn f() { 1 }\n ~let a = 1' },
  { name: 'block', src: '> ~fn f(a: UInt) {\n| ~  let b = a\n| ~\n| ~  b\n  ~}' },
  { name: 'if and else', src: '>  ~fn f(c: Bool) {\n|> ~  if c {\n|| ~    1\n|> ~  } else {\n|| ~    2\n|  ~  }\n   ~}' },
  { name: 'else on its own line', src: '>  ~fn f(c: Bool) {\n|> ~  if c {\n|| ~    1\n|  ~  }\n|> ~  else {\n|| ~    2\n|  ~  }\n   ~}' },
  { name: 'data type', src: '> ~type S =\n| ~  | Dot\n| ~  | Sq(UInt)\n  ~type T = UInt' },
  { name: 'record type', src: '> ~type S = {\n| ~  a: UInt\n| ~  b: UInt\n  ~}' },
  { name: 'body on the next line', src: '>  ~fn f(s: S) -> UInt =\n|> ~  match s {\n|| ~    Dot => 0\n|| ~    Sq(n) => n\n|  ~  }\n   ~let a = 1' },
  { name: 'pipeline', src: '> ~let a = xs\n| ~  |> Array.map(f)\n| ~  |> Array.sum\n  ~\n  ~let b = 1' },
  { name: 'parameters on several lines', src: '> ~fn f(\n| ~  a: UInt,\n| ~  b: UInt\n> ~) {\n| ~  a\n  ~}' },
  { name: 'parameters closed by the last one', src: '> ~fn f(a: UInt,\n| ~  b: UInt,\n> ~  c: UInt) {\n| ~  a\n  ~}' },
  { name: 'closed at the end of a line', src: '> ~let a = [1,\n| ~  2,\n| ~  3]\n  ~let b = 1' },
  { name: 'nested brackets', src: '> ~let a = f([{\n| ~  b: 1\n  ~}])\n  ~let c = 1' },
  { name: 'arm on several lines', src: '>  ~let a = match s {\n|> ~  Dot =>\n|| ~    f(1)\n|  ~  Sq(n) => n\n   ~}' },
  { name: 'arms separated by commas', src: '>  ~let a = match s {\n|  ~  Dot => 0,\n|> ~  Sq(n) =>\n|| ~    n\n   ~}' },
  { name: 'step with clauses', src: '>   ~protocol main {\n|>  ~  A publishes x\n||> ~    checking {\n||| ~      check(x > 0)\n||  ~    }\n||> ~    paying x {\n||| ~    let y = x\n|   ~  }\n|   ~  A publishes ()\n    ~}' },
  { name: 'API case', src: '>     ~protocol main {\n|>    ~  reduce (s = 0)\n||    ~    invariant balance() == s, "the balance"\n||>   ~    while true {\n|||>  ~      on api C.f(x)\n||||  ~        paying x\n||||> ~        as k {\n||||| ~        k(x)\n|||   ~      }\n||    ~    }\n      ~}' },
  { name: 'time limit after a case', src: '>   ~protocol main {\n|>  ~  fork {\n||> ~    on A publishes () {\n||| ~      f()\n||  ~    }\n||> ~    within absoluteTime(9)\n||| ~      else closeTo(A, f)\n|   ~  }\n    ~}' },
  { name: 'time limit after a case with clauses', src: '>    ~protocol main {\n|>   ~  fork {\n||>  ~    on A publishes ()\n|||> ~      paying 1 {\n|||| ~      f()\n||   ~    }\n||>  ~    within absoluteTime(9)\n|||  ~      else closeTo(A, f)\n|    ~  }\n     ~}' },
  { name: 'time limit of a case', src: '>   ~fork {\n|>  ~  on A publishes ()\n||  ~    checking { check(true) }\n||> ~    within absoluteTime(9) else closeTo(A, f) {\n||| ~    f()\n|   ~  }\n    ~}' },
  { name: 'imports', src: '> ~import "a.verum" as A\n| ~\n| ~import "b.verum" (f, g)\n| ~import "c.rsh" (h)\n  ~\n  ~let a = 1', kinds: 'imports' },
  { name: 'import list on several lines', src: '> ~import "a.verum" (\n| ~  f,\n| ~  g\n  ~)\n  ~let a = 1' },
  { name: 'imports, the first on several lines', src: '> ~import "a.verum" (\n| ~  f\n| ~)\n| ~import "b.verum" as B\n  ~let a = 1', kinds: 'imports' },
  { name: 'one import', src: ' ~import "a.verum" as A\n ~let a = 1' },
  { name: 'comments', src: '  ~// one\n  ~let a = 1 // two\n> ~  // three\n| ~  // four\n  ~\n> ~// five\n| ~// { six', kinds: 'comment comment' },
  { name: 'regions', src: '>  ~// #region Types\n|  ~type A = UInt\n|> ~//#region Inner\n|| ~type B = UInt\n|| ~//#endregion\n|  ~// #endregion\n   ~// #endregion', kinds: 'region region' },
  { name: 'comment in a string', src: ' ~let a = "// #region"\n ~let b = "// {"\n ~let c = 1' },
  { name: 'unclosed block', src: '  ~protocol main {\n> ~  at A {\n| ~    f()\n  ~  }\n  ~  at B {\n  ~    g()' },
  { name: 'stray brackets', src: '  ~) }\n> ~let a = {\n| ~  b: 1\n  ~}\n  ~]' },
  { name: 'several items on a line', src: '  ~let a = [1,\n> ~  2]; let b = 1; let c = [3,\n| ~  4]' },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
const draw = (src: string): string => {
  const folds = verumFolds(src);
  const lines = src.split('\n');
  const open = lines.map((_, n) => folds.filter(f => f.start <= n && n <= f.end));
  const width = Math.max(...open.map(o => o.length)) + 1;
  return lines.map((l, n) => open[n].map(f => f.start === n ? '>' : '|').join('').padEnd(width) + '~' + l).join('\n');
};
for (const c of cases) {
  const src = c.src.split('\n').map(l => l.slice(l.indexOf('~') + 1)).join('\n');
  const got = draw(src);
  if (got !== c.src) { fail(`${c.name}: has\n${got}\nexpected\n${c.src}`); }
  const kinds = verumFolds(src).map(f => f.kind).filter(k => k !== undefined).join(' ');
  if (kinds !== (c.kinds || '')) { fail(`${c.name}: has the kinds \`${kinds}\``); }
  if (JSON.stringify(verumFolds(src.split('\n').join('\r\n'))) !== JSON.stringify(verumFolds(src))) { fail(`${c.name}: differs with CRLF line endings`); }
}
console.log(`${cases.length} folding cases, ${bad} failures`);

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
// As editors count lines; the lexer does not take a lone \r for a newline.
const EOL = /\r\n|\n|\r/;
const CUTS = 40;
let count = 0;
let blocks = 0;
for (const p of corpus) {
  const whole = fs.readFileSync(p, 'utf-8');
  const file = path.relative(root, p);
  for (let i = 1; i <= CUTS; i++) {
    const src = whole.slice(0, Math.floor(whole.length * i / CUTS));
    const where = i === CUTS ? file : `${file} cut at ${src.length}`;
    try {
      const folds = verumFolds(src);
      const last = src.split(EOL).length - 1;
      const open: number[] = [];
      let prev = -1;
      for (const f of folds) {
        if (f.start <= prev) { fail(`${where}: two folds start on line ${f.start + 1}`); }
        prev = f.start;
        if (f.end <= f.start || f.end > last) { fail(`${where}: the fold of lines ${f.start + 1}-${f.end + 1} is not in the file`); }
        while (open.length > 0 && open[open.length - 1] < f.start) { open.pop(); }
        if (open.length > 0 && open[open.length - 1] < f.end) { fail(`${where}: the fold of lines ${f.start + 1}-${f.end + 1} crosses one that ends on ${open[open.length - 1] + 1}`); }
        open.push(f.end);
      }
      if (i < CUTS) { continue; }
      count += folds.length;
      const a = new Analysis(src, -1);
      const line = (offset: number): number => src.slice(0, offset).split(EOL).length - 1;
      a.T.forEach((t, o) => {
        if (t.kind !== 'sym' || t.text !== '{' || a.close(o) >= a.T.length) { return; }
        const [from, to] = [line(t.start), line(a.T[a.close(o)].start)];
        if (to <= from + 1) { return; }
        blocks++;
        const f = folds.filter(x => x.start === from)[0];
        if (f === undefined || f.end < to - 1) { fail(`${where}: the block on lines ${from + 1}-${to + 1} does not fold`); }
      });
    } catch (e) {
      fail(`(throws) ${where}: ${e}`);
    }
  }
}
console.log(`${count} folds in ${corpus.length} corpus files, with their ${blocks} blocks; ${bad} failures`);
process.exit(bad === 0 ? 0 : 1);
