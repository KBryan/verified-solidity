// Check the inlay hints for Verum (./hints):
//   1. each case below shows the hints it must, also with CRLF line endings,
//      and a range shows those in it only;
//   2. in the .verum corpus, a type is shown after a name that is bound there
//      and a parameter before a literal, each place once, in order; and
//      nothing throws, in the whole file or with the file cut anywhere.
// That the types are right was checked with the compiler, by passing the
// hinted names to functions of parameters with those types.
//
// usage: node out/verum/checkHints.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { Analysis } from './completion';
import { VerumHint, verumHints } from './hints';

const root = process.argv[2];

const IMPORTS: { [p: string]: string } = {
  'util.verum': 'verum 0.1\npub type Color = | Red | Mix(UInt)\npub fn helper(a: UInt, b: Bool) -> UInt = a\npub fn paint(n: UInt) -> Color = Mix(n)\n',
  'lib.rsh': "'reach 0.1';\nexport const triple = (x, n) => 3 * x;\n",
};
const HEAD = `verum 0.1
import "util.verum" as U
import "util.verum" (helper)
import "lib.rsh" (triple)
type Shape = | Dot | Circle { r: UInt, by: Pos } | Square(UInt)
type Pos = { n: UInt | n > 0 }
type Pair = (UInt, Bool)
type Big = { first: UInt, second: UInt256, third: Address, fourth: Bool }
fn area(s: Shape, scale: UInt) -> UInt = scale
fn pair(n: UInt) -> Pair = (n, true)
fn pos(n: UInt) -> Pos = 1
fn big(n: UInt) -> Big = n
fn plain(n) = n
let add = fn(x, y) => x + y
`;
const P = 'protocol main {\n  participant A { x: UInt, f: (UInt) -> Maybe(Address), ..hasRandom }\n  participant B { x: Bool, y: UInt }\n  api C { go: (UInt, Pair) -> Bool }\n';

// `want` is the source with each hint in `⟦` `⟧`, where it is shown.
interface Case { name: string; want: string }
const cases: Case[] = [
  { name: 'interact', want: `${P}at A { let x⟦: UInt⟧ = reveal(interact.x)\nlet _y⟦: Maybe(Address)⟧ = interact.f(1)\nlet _z⟦: UInt⟧ = interact.random() }\n}` },
  { name: 'a tuple of interact', want: `${P}at B { let (x⟦: Bool⟧, y⟦: UInt⟧) = reveal((interact.x, interact.y)) }\n}` },
  { name: 'participants that differ', want: `${P}each [A, B] { let x = interact.x }\n}` },
  { name: 'an unknown field', want: `${P}at A { let x = interact.nothing }\n}` },
  { name: 'API arguments', want: `${P}call C.go(n⟦: UInt⟧, p⟦: Pair⟧) as k { k(true) }\n}` },
  { name: 'API cases', want: `${P}reduce (a = 0, b⟦: Address⟧ = A, c⟦: Shape⟧ = Dot) invariant true while true {\non api C.go(n⟦: UInt⟧, p⟦: Pair⟧) as k { next (a, b, c) }\n}\n}` },
  { name: 'loop state', want: `${P}at B { let y⟦: UInt⟧ = reveal(interact.y) }\nloop (i = 0, left⟦: UInt⟧ = y) invariant true while true { next (i, left) }\n}` },
  { name: 'results', want: 'let a⟦: UInt⟧ = area(Dot, ⟦scale:⟧2)\nlet p⟦: Pair⟧ = pair(⟦n:⟧1)\nlet (b⟦: UInt⟧, c⟦: Bool⟧) = p' },
  { name: 'imported functions', want: 'let a⟦: UInt⟧ = helper(⟦a:⟧1, ⟦b:⟧true)\nlet b⟦: UInt⟧ = U.helper(a, ⟦b:⟧false)\nlet c = triple(a, ⟦n:⟧2)' },
  { name: 'a type of the imported file only', want: 'let a = U.paint(⟦n:⟧1)' },
  { name: 'a refinement', want: 'let a = pos(⟦n:⟧1)\nfn f(p: Pos) { let q = p\nq }' },
  { name: 'no declared result', want: 'let a = plain(⟦n:⟧1)\nlet b = add(⟦x:⟧1, a)' },
  { name: 'values that say it', want: 'let a = 1\nlet b = "x"\nlet c = true' },
  { name: 'operators', want: 'fn f(n: UInt, w: UInt256) { let a⟦: UInt⟧ = n + 1\nlet b⟦: Bool⟧ = n < 2 and not (w == w)\nlet c = w + 1\nlet d = 1 + 2\nlet e⟦: UInt⟧ = 2 * (n - 1)\na }' },
  { name: 'what is not worked out', want: 'fn f(n: UInt) { let a = if n > 1 { n } else { 2 }\nlet b = n |> plain\nlet c = [n]\nlet d = { n }\nlet e = n.x\nlet g = plain(n)(n)\na }' },
  { name: 'constructors', want: 'let a⟦: Shape⟧ = Dot\nlet b⟦: Shape⟧ = Square(1)\nlet c⟦: Shape⟧ = Circle { r: 1, by: 2 }' },
  { name: 'match', want: 'fn f(s: Shape) = match s {\nCircle { r⟦: UInt⟧, by } => r\nSquare(n⟦: UInt⟧) => n\nx => 1\n}\nfn g(s: Shape) = match s { Circle { r: q⟦: UInt⟧ } => q, _ => 1 }' },
  { name: 'match in a Maybe', want: 'fn f(m: Maybe(Shape)) = match m { Some(Square(n⟦: UInt⟧)) => n, Some(x) => 2, None => 1 }' },
  { name: 'pipes', want: 'let a = 1 |> helper(⟦b:⟧true)' },
  { name: 'arguments that are not literals', want: 'let a = plain(1 + 2)\nlet b = plain(a)\nlet c = plain((1))' },
  { name: 'built-in functions', want: 'let a = Array.iota(4)\nassert(true)\ncheck(false, "no")' },
  { name: 'a long type', want: 'fn big2(n: UInt) -> { first: UInt, second: UInt256, third: Address } = n\nlet a⟦: { first: UInt, second: UInt256, third: …⟧ = big2(⟦n:⟧1)' },
  { name: 'this and built-in results', want: `${P}A publishes () { let a⟦: Address⟧ = this\nlet b⟦: UInt⟧ = balance()\nlet c⟦: Digest⟧ = digest(1, 2) }\n}` },
  { name: 'values that name themselves', want: 'let a = a\nlet b = c\nlet c = b' },
  { name: 'a file that does not parse', want: 'let a⟦: UInt⟧ = helper(⟦a:⟧1, ⟦b:⟧true)\nlet b = (' },
  { name: 'in strings and comments', want: 'let a = "helper(1)" // helper(1)' },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
const show = (src: string, hints: VerumHint[]): string => {
  let out = '';
  let at = 0;
  for (const h of hints) { out += `${src.slice(at, h.at)}⟦${h.label}⟧`; at = h.at; }
  return out + src.slice(at);
};
const opts = { readImport: (p: string): string | undefined => IMPORTS[p] };
for (const c of cases) {
  for (const nl of [(s: string): string => s, (s: string): string => s.split('\n').join('\r\n')]) {
    const want = nl(c.want);
    const src = nl(HEAD) + want.replace(/⟦[^⟧]*⟧/g, '');
    const from = nl(HEAD).length;
    const hints = verumHints(src, { start: from, end: src.length }, opts);
    const got = show(src, hints).slice(from);
    if (got !== want) { fail(`${c.name}: shows\n${got}\nexpected\n${want}`); }
    for (const h of hints) {
      const some = verumHints(src, { start: h.at, end: h.at }, opts);
      if (some.length !== 1 || some[0].label !== h.label) { fail(`${c.name}: the range of \`${h.label}\` shows ${some.length} hints`); }
    }
  }
}
{
  const src = `${HEAD}let a = big(1)\n`;
  if (verumHints(src, { start: HEAD.length, end: src.length }, opts)[0]?.label !== ': Big') { fail('an alias is not shown by its name'); }
}
console.log(`${cases.length} inlay hint cases, ${bad} failures`);

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
const count = { type: 0, parameter: 0 };
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const file = path.relative(root, p);
  const readImport = (f: string): string | undefined => {
    try { return fs.readFileSync(path.join(path.dirname(p), f), 'utf-8'); } catch (e) { return undefined; }
  };
  try {
    const a = new Analysis(src, -1);
    let last = -1;
    for (const h of verumHints(src, { start: 0, end: src.length }, { readImport })) {
      count[h.kind]++;
      if (h.at <= last) { fail(`${file}: two hints at ${h.at}, or out of order`); }
      last = h.at;
      const ok = h.kind === 'type' ? a.bindings.some(b => b.end === h.at)
        : a.T.some(t => t.start === h.at && (t.kind !== 'word' || t.text === 'true' || t.text === 'false'));
      if (!ok) { fail(`${file}: \`${h.label}\` is misplaced at ${h.at}`); }
    }
    const step = Math.max(1, Math.floor(src.length / 60));
    for (let n = 0; n < src.length; n += step) { verumHints(src.slice(0, n), { start: 0, end: n }, { readImport }); }
  } catch (e) {
    fail(`(throws) ${file}: ${e instanceof Error ? e.stack : e}`);
  }
}
if (count.type < 100 || count.parameter < 20) { fail('there are too few hints for the corpus to be read'); }
console.log(`${count.type} types and ${count.parameter} parameters shown in ${corpus.length} corpus files; ${bad} failures`);
process.exit(bad === 0 ? 0 : 1);
