// Check the formatter for Verum (./format):
//   1. each case below becomes what it must, also with CRLF line endings;
//   2. for every .verum file in the corpus: formatting changes whitespace
//      only, and neither the tokens the parser sees nor the comments;
//      formatting again changes nothing; the file with its indentation and
//      spacing spoiled formats to the same; a file with a syntax error is
//      left alone; and the programs in examples/ are formatted already.
//
// usage: node out/verum/checkFormat.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { lex } from './completion';
import { FormatOptions, VerumEdit, verumFormat } from './format';
import { verumSyntaxErrors } from './syntax';

const root = process.argv[2];
const TWO: FormatOptions = { tabSize: 2, insertSpaces: true };

const apply = (src: string, edits: VerumEdit[]): string => {
  let out = '';
  let at = 0;
  for (const e of edits) { out += src.slice(at, e.start) + e.text; at = e.end; }
  return out + src.slice(at);
};
const format = (src: string, o: FormatOptions = TWO): string => apply(src, verumFormat(src, o));

interface Case { name: string; src: string; want: string; options?: FormatOptions }
const P = 'protocol main {\n';
const cases: Case[] = [
  { name: 'spaces', src: 'let a=f (1,2)+g[ 0 ]*( 3-b )\nlet r={a:1,..s}\nfn f( a:UInt,b : (UInt)->() )->UInt=a', want: 'let a = f(1, 2) + g[0] * (3 - b)\nlet r = { a: 1, ..s }\nfn f(a: UInt, b: (UInt) -> ()) -> UInt = a' },
  { name: 'spaces around keywords', src: 'let a = not(b)and(c)or(d)\nlet h = fn (x)=>x\nlet b = x . reduce (0)|>f ()', want: 'let a = not (b) and (c) or (d)\nlet h = fn(x) => x\nlet b = x.reduce(0) |> f()' },
  { name: 'contextual words as names', src: 'let a = to (1) + at [0]', want: 'let a = to(1) + at[0]' },
  { name: 'empty braces', src: 'let a = {}\nlet b = f(  )', want: 'let a = { }\nlet b = f()' },
  { name: 'blank lines and trailing spaces', src: '\n\nlet a = 1  \n\n\n\nfn f() {\n\n  a \n\n}\n\n', want: '\nlet a = 1\n\nfn f() {\n  a\n}' },
  { name: 'types', src: 'type S=|A|B( UInt )\ntype T =\n| A\n| B{x:UInt}\ntype P={n:UInt|n>0}', want: 'type S = | A | B(UInt)\ntype T =\n  | A\n  | B { x: UInt }\ntype P = { n: UInt | n > 0 }' },
  { name: 'step with clauses', src: `${P}A publishes(x,y)\nchecking{\ncheck(x>0,"x")\n}\npaying x{\ntransfer x to(A)\n}\n}`, want: `${P}  A publishes (x, y)\n    checking {\n      check(x > 0, "x")\n    }\n    paying x {\n    transfer x to (A)\n  }\n}` },
  { name: 'block after a clause that ends a line', src: `${P}A publishes x\nchecking {\ncheck(x > 0)\n} {\nf()\n}\n}`, want: `${P}  A publishes x\n    checking {\n      check(x > 0)\n    } {\n    f()\n  }\n}` },
  { name: 'loop and reduce', src: `${P}reduce(s=0)\ninvariant balance()==s,"b"\nwhile true{\non api C.f(x)\npaying x\nas k{\nnext s\n}\nwithin absoluteTime(9) else A publishes(){\nnext s\n}\n}\n}`, want: `${P}  reduce (s = 0)\n    invariant balance() == s, "b"\n    while true {\n      on api C.f(x)\n        paying x\n        as k {\n        next s\n      }\n      within absoluteTime(9) else A publishes () {\n        next s\n      }\n    }\n}` },
  { name: 'then', src: `${P}fork {\non A publishes () {\nf()\n} then {\nB publishes ()\n}\non B publishes () { }\nthen {\nA publishes ()\n}\n}\n}`, want: `${P}  fork {\n    on A publishes () {\n      f()\n    } then {\n      B publishes ()\n    }\n    on B publishes () { }\n    then {\n      A publishes ()\n    }\n  }\n}` },
  { name: 'timeout block', src: `${P}A publishes ()\nwithin absoluteTime(9) else {\nB publishes ()\n}\n}`, want: `${P}  A publishes ()\n    within absoluteTime(9) else {\n      B publishes ()\n    }\n}` },
  { name: 'if and else', src: 'fn f(c: Bool) {\nif c {\n1\n}\nelse if d { 2 }\nelse {\n3\n}\n}', want: 'fn f(c: Bool) {\n  if c {\n    1\n  }\n  else if d { 2 }\n  else {\n    3\n  }\n}' },
  { name: 'if and else in a value', src: 'let a = if c { 1 }\nelse if d { if e { 2 } else { 3 } }\nelse { 4 }', want: 'let a = if c { 1 }\n  else if d { if e { 2 } else { 3 } }\n  else { 4 }' },
  { name: 'body on the next line', src: 'fn f(s: S) -> UInt =\nmatch s {\nA =>\nif c { 1 }\nelse { 2 }\nB(x)=>x\n}', want: 'fn f(s: S) -> UInt =\n  match s {\n    A =>\n      if c { 1 }\n      else { 2 }\n    B(x) => x\n  }' },
  { name: 'lines that go on', src: 'let a = b and\nc\nlet d = xs\n|> f\n|> g', want: 'let a = b and\n  c\nlet d = xs\n  |> f\n  |> g' },
  { name: 'clause that goes on', src: `${P}loop (i = 0)\ninvariant a and\nb\nwhile c {\nnext i\n}\n}`, want: `${P}  loop (i = 0)\n    invariant a and\n      b\n    while c {\n      next i\n    }\n}` },
  { name: 'arguments on several lines', src: 'let a = f(\n1,\nfn(x) {\nx\n},\n2 +\n3\n)\nlet b = f({\na: 1,\nb: g(1,\n2)\n})', want: 'let a = f(\n  1,\n  fn(x) {\n    x\n  },\n  2 +\n    3\n)\nlet b = f({\n  a: 1,\n  b: g(1,\n    2)\n})' },
  { name: 'comments', src: '//a  \nfn f() {//b\n//c\nlet x = 1//d\n    //e\n}\n   // f', want: '//a\nfn f() { //b\n  //c\n  let x = 1 //d\n  //e\n}\n// f' },
  { name: 'aligned comments', src: `${P}participant A {\na:UInt    // one\nbcd: UInt // two\ne: UInt  // three\n}\n}`, want: `${P}  participant A {\n    a: UInt   // one\n    bcd: UInt // two\n    e: UInt  // three\n  }\n}` },
  { name: 'strings are kept', src: 'let a="x  , y//z"', want: 'let a = "x  , y//z"' },
  { name: 'several items on a line', src: 'let a=1;let b=2 ;\nfn f() { let x = 1\nx }', want: 'let a = 1; let b = 2;\nfn f() { let x = 1\n  x }' },
  { name: 'syntax error', src: 'let a=(1', want: 'let a=(1' },
  { name: 'four spaces', src: 'fn f() {\n a\n}', want: 'fn f() {\n    a\n}', options: { tabSize: 4, insertSpaces: true } },
  { name: 'tabs', src: 'fn f() {\n  if a {\n  b\n }\n}', want: 'fn f() {\n\tif a {\n\t\tb\n\t}\n}', options: { tabSize: 4, insertSpaces: false } },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
for (const c of cases) {
  const error = c.src === c.want;
  const src = `verum 0.1\n${c.src}`;
  const want = `verum 0.1\n${c.want}${error ? '' : '\n'}`;
  const got = format(src, c.options);
  if (got !== want) { fail(`${c.name}: becomes\n${got}\nexpected\n${want}`); }
  if (format(want, c.options) !== want) { fail(`${c.name}: changes when formatted again to\n${format(want, c.options)}`); }
  const crlf = (s: string): string => s.split('\n').join('\r\n');
  if (format(crlf(src), c.options) !== crlf(want)) { fail(`${c.name}: differs with CRLF line endings`); }
}
if (format('\n\n  verum 0.1  ') !== 'verum 0.1\n') { fail('the first line'); }
{
  const src = 'verum 0.1\nlet a=1\nfn f() {\nlet b=2\nlet c=3\n}\n';
  const at = src.indexOf('let b');
  const got = apply(src, verumFormat(src, TWO, { start: at, end: src.indexOf('\n', at) }));
  if (got !== src.replace('let b=2', '  let b = 2').replace('let c=3', '  let c=3')) { fail(`a range: becomes\n${got}`); }
}
console.log(`${cases.length} formatting cases, ${bad} failures`);

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}

// The tokens the parser sees: the layout rule decides which newlines it does,
// so this is also that items are still separated as they were.
const tokens = (src: string): string => JSON.stringify(lex(src).map(t => t.kind === 'nl' ? 'nl' : t.text));
// The comments, each with the token before it. No string token holds a `//`
// after it is blanked out.
const comments = (src: string): string => {
  let text = src;
  for (const t of lex(src)) { if (t.kind === 'string') { text = text.slice(0, t.start) + '"'.repeat(t.end - t.start) + text.slice(t.end); } }
  return JSON.stringify((text.match(/\/\/[^\r\n]*/g) || []).map(c => c.trimEnd()));
};

// The source without indentation, and with its spaces between tokens spoiled:
// dropped where no two words meet, or tripled. A line that ends in a comment
// keeps its spaces, which the formatter keeps too.
function spoil(src: string, seed: number): string {
  let n = seed;
  const random = (): number => (n = (n * 1103515245 + 12345) % 2147483648) / 2147483648;
  const strings = lex(src).filter(t => t.kind === 'string');
  let at = 0;
  return src.split('\n').map(line => {
    const from = at;
    at += line.length + 1;
    const bare = line.replace(/^[ \t]+/, '');
    if (bare.includes('//')) { return ' '.repeat(seed % 3) + bare; }
    const indent = line.length - bare.length;
    return ' '.repeat(Math.floor(random() * 9)) + bare.replace(/ +/g, (s, i: number) => {
      const o = from + indent + i;
      if (strings.some(t => t.start <= o && o < t.end)) { return s; }
      const words = /\w/.test(bare[i - 1] || '') && /\w/.test(bare[i + s.length] || '');
      // Without the space, `> =` or `| >` would be another token.
      const symbols = /[-=<>|.!]/.test(bare[i - 1] || '') && /[-=<>|.]/.test(bare[i + s.length] || '');
      return words || symbols || random() < 0.5 ? '   ' : '';
    });
  }).join('\n');
}

const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
let formatted = 0;
let unchanged = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const file = path.relative(root, p);
  try {
    const edits = verumFormat(src, TWO);
    if (verumSyntaxErrors(src).length > 0) {
      if (edits.length > 0) { fail(`${file} has a syntax error but is formatted`); }
      continue;
    }
    formatted++;
    let prev = 0;
    for (const e of edits) {
      if (e.start < prev || e.end < e.start) { fail(`${file}: the edits are out of order at ${e.start}`); }
      if (/\S/.test(src.slice(e.start, e.end) + e.text)) { fail(`${file}: the edit at ${e.start} is not of whitespace`); }
      prev = e.end;
    }
    const out = apply(src, edits);
    if (out === src) { unchanged++; } else if (file.startsWith('examples')) { fail(`${file} is not formatted`); }
    if (tokens(out) !== tokens(src)) { fail(`${file}: the tokens change`); }
    if (comments(out) !== comments(src)) { fail(`${file}: the comments change`); }
    if (format(out) !== out) { fail(`${file}: formatting again changes it`); }
    for (let seed = 1; seed <= 5; seed++) {
      const spoiled = spoil(src, seed);
      if (tokens(spoiled) !== tokens(src)) { fail(`${file}: this check spoils it wrongly`); continue; }
      const again = format(spoiled);
      if (again !== out) {
        const [x, y] = [again.split('\n'), out.split('\n')];
        const i = x.findIndex((l, k) => l !== y[k]);
        fail(`${file}: spoiled, line ${i + 1} becomes\n  ${x[i]}\ninstead of\n  ${y[i]}`);
      }
    }
  } catch (e) {
    fail(`(throws) ${file}: ${e}`);
  }
}
console.log(`${formatted} of ${corpus.length} corpus files formatted, ${unchanged} of them unchanged; ${bad} failures`);
process.exit(bad === 0 ? 0 : 1);
