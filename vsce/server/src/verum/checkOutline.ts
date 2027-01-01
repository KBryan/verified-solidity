// Check the editor's document outline for Verum (./outline):
//   1. each case below has the outline it must;
//   2. for every .verum file in the corpus, and for each cut off at many
//      points, the spans nest and follow the source's order, and the
//      declarations completion knows are in it if the file parses.
//
// usage: node out/verum/checkOutline.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { Analysis } from './completion';
import { verumOutline, VerumSymbol } from './outline';
import { verumSyntaxErrors } from './syntax';

const root = process.argv[2];

// The outline as `kind name | detail` lines, indented by depth.
const show = (ss: VerumSymbol[], depth: number = 0): string[] => ss.reduce((out: string[], s) =>
  out.concat(`${'  '.repeat(depth)}${s.kind} ${s.name}${s.detail ? ` | ${s.detail}` : ''}`, show(s.children, depth + 1)), []);

interface Case { name: string; src: string; want: string[] }
const cases: Case[] = [
  { name: 'empty', src: '', want: [] },
  { name: 'imports', src: 'import "a.verum" as M\nimport "b.rsh" (f, g)', want: ['module M | "a.verum"', 'module "b.rsh" | (f, g)'] },
  { name: 'lets', src: 'pub let a = 1\nlet (b, c) = p; let { d } = r\nlet _ = 2', want: ['value a', 'value b', 'value c', 'value d'] },
  { name: 'functions', src: 'pub fn f(a: UInt) -> UInt = a\nfn g(\n  a: UInt, // one\n  b: UInt) {\n  let c = a\n  c\n}\nlet h = fn(x) => { let y = x\n y }', want: ['function f | (a: UInt) -> UInt', 'function g | ( a: UInt, b: UInt)', '  value c', 'function h | (x)', '  value y'] },
  { name: 'types', src: 'type T = UInt\ntype R = { a: UInt, b: Bool }\ntype S =\n  | Dot\n  | Sq(UInt)\n  | Re { w: UInt }\ntype P = { x: UInt | x < 5 }', want: ['alias T | UInt', 'record R | type', '  field a | UInt', '  field b | Bool', 'data S | type', '  constructor Dot', '  constructor Sq | (UInt)', '  constructor Re | { w: UInt }', 'alias P | { x: UInt | x < 5 }'] },
  { name: 'declarations', src: 'interface I { n: UInt }\nprotocol main {\n  setOptions({ connectors: [ETH] })\n  participant A { ..I, f: (UInt) -> () }\n  api B by A { g: () -> Bool\n h: () -> () }\n  view V { p: UInt }\n  events E { paid(Address, UInt), done() }\n}', want: ['interface I | interface', '  field n | UInt', 'protocol main | protocol', '  participant A | participant', '    method f | (UInt) -> ()', '  participant B | api', '    method g | () -> Bool', '    method h | () -> ()', '  participant V | view', '    field p | UInt', '  participant E | events', '    event paid | (Address, UInt)', '    event done | ()'] },
  { name: 'names in the ABI', src: 'protocol main {\n  api B by anyone { g as "x": () -> Bool, h: () -> () }\n  view V { p as "q": UInt }\n}', want: ['protocol main | protocol', '  participant B | api', '    method g | () -> Bool', '    method h | () -> ()', '  participant V | view', '    field p | UInt'] },
  { name: 'steps', src: 'protocol main {\n  at A { let w = 1 }\n  each [A, B] { let v = 1 }\n  A publishes (w, v)\n    checking { check(w > 0) }\n    paying w {\n    let t = w\n    transfer t to A\n  }\n  B pays w within absoluteTime(9) else { let late = 1 }\n  B publishes w\n  call C.f(x) as k { let y = x\n k(y) }\n}', want: ['protocol main | protocol', '  block at A', '    value w', '  block each [A, B]', '    value v', '  step A publishes (w, v)', '    value t', '  step B pays w', '    value late', '  step B publishes w', '  step call C.f(x)', '    value y'] },
  { name: 'loops and cases', src: 'protocol main {\n  A publishes () {\n    loop (i = 0, n = 1) invariant i < 5, "small" while i < 5 { let j = i\n next (j, n) }\n    reduce (s = 0)\n      invariant balance() == s, "the balance"\n      while true {\n      on api C.f(x) paying x as k { let y = x\n next s }\n      on A { let b = 1 } publishes b when b > 0 { next s }\n      within absoluteTime(9) else A publishes () { let end = 1\n next s }\n    }\n  }\n}', want: ['protocol main | protocol', '  step A publishes ()', '    block loop | i, n', '      value j', '    block reduce | s', '      step on api C.f(x)', '        value y', '      step on A publishes b', '        value b', '      step within absoluteTime(9)', '        value end'] },
  { name: 'fork', src: 'protocol main {\n  fork {\n    on A publishes () { let x = 1 } then { B publishes () }\n    within absoluteTime(9) else closeTo(A, f)\n  }\n}', want: ['protocol main | protocol', '  block fork', '    step on A publishes ()', '      value x', '      step B publishes ()', '    step within absoluteTime(9)'] },
  { name: 'names in branches', src: 'fn f(c: Bool) -> UInt {\n  if c { let a = 1\n a } else { let b = 2\n b }\n}', want: ['function f | (c: Bool) -> UInt', '  value a', '  value b'] },
  { name: 'contextual keywords as names', src: 'protocol main {\n  at A { let at = 1\n let on = at\n view + 1 }\n  A publishes to\n}', want: ['protocol main | protocol', '  block at A', '    value at', '    value on', '  step A publishes to'] },
  { name: 'comments and strings', src: '// let a = 1\nlet s = "let b = 2" // let c = 3', want: ['value s'] },
  { name: 'half typed', src: 'let\nfn\nfn (\n', want: [] },
  { name: 'unclosed block', src: 'type T = UInt\nprotocol main {\n  participant A {\n    w: UInt\n', want: ['alias T | UInt', 'protocol main | protocol', '  participant A | participant', '    field w | UInt'] },
  { name: 'stray brackets', src: ')\nlet a = 1 }\nlet b = 2', want: ['value a', 'value b'] },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
for (const c of cases) {
  const got = show(verumOutline(`verum 0.1\n${c.src}`)).join('\n');
  if (got !== c.want.join('\n')) { fail(`${c.name}: has\n${got}\nexpected\n${c.want.join('\n')}`); }
}
console.log(`${cases.length} outline cases, ${bad} failures`);

// The spans an editor needs: names not empty, each selection and child
// inside its symbol, and siblings in order without overlap.
function checkSpans(ss: VerumSymbol[], start: number, end: number, where: string): number {
  let n = ss.length;
  for (const s of ss) {
    if (s.name === '') { fail(`${where}: a symbol without a name at ${s.start}`); }
    if (s.start < start || s.end > end || s.end <= s.start) { fail(`${where}: \`${s.name}\` spans ${s.start}-${s.end}, outside ${start}-${end}`); }
    if (s.selection.start < s.start || s.selection.end > s.end || s.selection.end <= s.selection.start) { fail(`${where}: the selection of \`${s.name}\` is outside it`); }
    n += checkSpans(s.children, s.start, s.end, where);
    start = s.end;
  }
  return n;
}

function verumFilesIn(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFilesIn(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const CUTS = 40;
const corpus = verumFilesIn(path.join(root, 'hs/t')).concat(verumFilesIn(path.join(root, 'examples')));
let symbols = 0;
let declared = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const where = path.relative(root, p);
  try {
    const outline = verumOutline(src);
    symbols += checkSpans(outline, 0, src.length, where);
    const at = new Set<number>();
    const visit = (ss: VerumSymbol[]): void => ss.forEach(s => { at.add(s.selection.start); visit(s.children); });
    visit(outline);
    const a = new Analysis(src, -1);
    const need = [...a.typeAt.values(), ...a.ctorAt.values()];
    a.decls.forEach(d => { need.push(d.at); d.fields.forEach(f => { if (f.at) { need.push(f.at); } }); });
    a.T.forEach((t, i) => {
      // What a `let` or `fn` names, other than inside an expression's brackets.
      if (a.stackAt[i].some(o => o.ch !== '{')) { return; }
      if ((t.text === 'let' || t.text === 'fn') && a.text(i - 1) !== '.') { a.bindings.filter(b => b.start === a.T[i + 1]?.start).forEach(b => need.push(b)); }
    });
    // In a file with a syntax error it is not certain what is declared.
    for (const d of verumSyntaxErrors(src).length === 0 ? need : []) {
      declared++;
      if (!at.has(d.start)) { fail(`${where}: \`${src.slice(d.start, d.end)}\` at ${d.start} is not in the outline`); }
    }
    for (let i = 1; i < CUTS; i++) {
      const cut = src.slice(0, Math.floor(src.length * i / CUTS));
      checkSpans(verumOutline(cut), 0, cut.length, `${where} cut at ${cut.length}`);
    }
  } catch (e) {
    fail(`(throws) ${where}: ${e}`);
  }
}
console.log(`${symbols} symbols in ${corpus.length} corpus files, with their ${declared} declarations; ${bad} failures`);
process.exit(bad === 0 ? 0 : 1);
