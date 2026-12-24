// Check the editor's rename for Verum (./rename):
//   1. each case below gives the files it must, from every place it is
//      started at, or refuses with the reason it must;
//   2. every name in the .verum corpus can be renamed to a new one, or is
//      refused for a known reason, and renaming it back restores the files.
// Renaming checks its own result as well: see the end of verumRename.
//
// usage: node out/verum/checkRename.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { lex } from './completion';
import { verumDefinition } from './definition';
import { VerumFiles } from './references';
import { RenameRefused, VerumEdit, verumRename, verumRenameRange } from './rename';

const root = process.argv[2];

type Sources = { [f: string]: string };
// In a case's files, `#` marks each place to rename `from`. The result is
// `want`, by default with `to` at those places, or a refusal matching `no`.
interface Case { name: string; to: string; files: Sources; want?: Sources; no?: RegExp }

const one = (src: string): Sources => ({ 'main.verum': `verum 0.1\n${src}` });
const inProtocol = (src: string): Sources => one(`protocol main {\n  participant A { w: UInt }\n${src}\n}`);
const cases: Case[] = [
  { name: 'let', to: 'z', files: one('let #a = 1\nlet b = #a + #a // a') },
  { name: 'function', to: 'g', files: one('fn #f(n: UInt) -> UInt = n\nlet a = #f(1) + #f(2)') },
  { name: 'parameter', to: 'longer', files: one('fn f(#a: UInt) -> UInt = #a + #a\nfn g(a: UInt) -> UInt = a') },
  { name: 'record shorthand', to: 'z', files: one('let #a = 1\nlet r = { #a, b: #a }\nlet c = r.a'), want: one('let z = 1\nlet r = { a: z, b: z }\nlet c = r.a') },
  { name: 'record shorthand as a function\'s value', to: 'z', files: one('fn g(#a: UInt) -> R = { #a }'), want: one('fn g(z: UInt) -> R = { a: z }') },
  { name: 'a block is not a record', to: 'z', files: one('fn g(#a: UInt) -> UInt { #a }\nfn h(c: Bool) -> UInt = if c { 1 } else { 2 }') },
  { name: 'an if in a record', to: 'z', files: one('let #a = 1\nlet r = { b: if true { #a } else { #a } }') },
  { name: 'constructor record shorthand', to: 'z', files: one('type S = | Idle | Busy { n: UInt }\nfn g(#n: UInt) -> S = Busy { #n }'), want: one('type S = | Idle | Busy { n: UInt }\nfn g(z: UInt) -> S = Busy { n: z }') },
  { name: 'a block after a name', to: 'z', files: inProtocol('  at A { let #v = reveal(interact.w) }\n  A publishes #v paying #v { transfer #v to A }') },
  { name: 'pattern shorthand', to: 'k', files: one('type S = | Idle | Busy { n: UInt }\nfn f(s: S) -> UInt = match s {\n  Busy { #n } => #n\n  Idle => 0\n}'), want: one('type S = | Idle | Busy { n: UInt }\nfn f(s: S) -> UInt = match s {\n  Busy { n: k } => k\n  Idle => 0\n}') },
  { name: 'match binding', to: 'k', files: one('type S = | Dot | Sq(UInt)\nfn f(s: S) -> UInt = match s {\n  Dot => 0\n  Sq(#n) => #n\n}') },
  { name: 'match binding to a constructor', to: 'N', no: /would be a constructor/, files: one('type S = | Dot | Sq(UInt)\nfn f(s: S) -> UInt = match s {\n  Dot => 0\n  Sq(#n) => #n\n}') },
  { name: 'constructor', to: 'Spot', files: one('type S = | #Dot | Sq(UInt)\nlet a = #Dot\nfn f(s: S) -> UInt = match s {\n  #Dot => 0\n  Sq(n) => n\n}') },
  { name: 'constructor to lowercase', to: 'dot', no: /capital letter/, files: one('type S = | #Dot | Sq(UInt)') },
  { name: 'constructor used through its type', to: 'Spot', no: /without its type/, files: one('type S = | #Dot | Sq(UInt)\nlet a = S.Dot') },
  { name: 'type', to: 'U', files: one('type #T = UInt\nfn f(a: #T, b: Maybe(#T)) -> #T = a') },
  { name: 'participant', to: 'Alice', files: one('protocol main {\n  participant #A { w: UInt }\n  at #A { let w = reveal(interact.w) }\n  #A publishes w { transfer balance() to #A }\n}') },
  { name: 'interact field', to: 'wager', files: one('protocol main {\n  participant A { #w: UInt }\n  participant B { w: UInt }\n  at A { let w = reveal(interact.#w) }\n  at B { let y = interact.w }\n}') },
  { name: 'a field shared by `each`', to: 'bet', files: one('protocol main {\n  participant A { #w: UInt }\n  participant B { #w: UInt }\n  participant C { w: UInt }\n  each [A, B] { let y = interact.#w }\n  at A { let x = interact.#w }\n  at C { let z = interact.w }\n}') },
  { name: 'interface field', to: 'm', files: one('interface I { #n: UInt }\nprotocol main {\n  participant A { ..I }\n  at A { let x = interact.#n }\n}') },
  { name: 'field that exists', to: 'v', no: /already has a field/, files: one('interface I { #n: UInt }\nprotocol main {\n  participant A { ..I, v: UInt }\n}') },
  { name: 'field of the standard library', to: 'random', no: /already has a field/, files: one('protocol main {\n  participant A { ..hasRandom, #v: UInt }\n}') },
  { name: 'field named as a built-in', to: 'digest', files: one('protocol main {\n  participant A { #w: UInt }\n  at A { let y = interact.#w }\n}') },
  { name: 'field named as a step', to: 'publish', no: /protocol step/, files: one('protocol main {\n  participant A { #w: UInt }\n}') },
  { name: 'participant that may call an API', to: 'Bea', files: one('protocol main {\n  participant #Ann { }\n  api C by #Ann { f: () -> () }\n  #Ann publishes ()\n}') },
  { name: 'API function named as a step', to: 'pay', files: one('protocol main {\n  participant A { w: UInt }\n  api C { #f: (UInt) -> UInt }\n  A publishes ()\n  call C.#f(n) as k { k(n) }\n}') },
  { name: 'arguments of sibling cases', to: 'n', files: inProtocol('  api C { f: (UInt) -> UInt, g: (UInt) -> UInt }\n  A publishes () {\n    reduce (s = 0)\n      invariant balance() == s, "the balance"\n      while true {\n      on api C.f(#a) checking { check(#a > 0) } paying #a as k { k(#a); next s + #a }\n      on api C.g(n) as k { k(n); next s }\n    }\n  }') },
  { name: 'record type field', to: 'z', no: /record type/, files: one('type R = { #a: UInt }\nfn f(r: R) -> UInt = r.a') },
  { name: 'binding from a field', to: 'z', no: /reads the field/, files: one('let r = { a: 1 }\nlet { #a } = r\nlet b = #a') },
  { name: 'refinement variable', to: 'v', files: one('type T = { #x: UInt | #x < 5 and #x > 1 }') },
  { name: 'refinement variable that captures', to: 'm', no: /already declared/, files: one('let m = 5\ntype T = { #x: UInt | #x < m }') },
  { name: 'the same scope', to: 'b', no: /line 3, and Verum does not allow shadowing/, files: one('let #a = 1\nlet b = 2') },
  { name: 'a name an inner scope has', to: 'n', no: /shadowing/, files: one('let #a = 1\nfn f(n: UInt) -> UInt = n') },
  { name: 'a name an outer scope has', to: 'n', no: /shadowing/, files: one('let n = 1\nfn f(#a: UInt) -> UInt = #a') },
  { name: 'a name a sibling scope has', to: 'n', files: one('fn f(#a: UInt) -> UInt = #a\nfn g(n: UInt) -> UInt = n') },
  { name: 'a name an earlier scope has', to: 'n', files: one('fn f(n: UInt) -> UInt = n\nlet #a = 1\nlet b = #a') },
  { name: 'a type\'s name', to: 'T', no: /shadowing/, files: one('type T = UInt\nlet #a = 1') },
  { name: 'the protocol\'s name', to: 'main', no: /shadowing/, files: one('protocol main {\n  participant #A { w: UInt }\n}') },
  { name: 'an undeclared name that is used', to: 'max', no: /means something else/, files: one('let #a = 1\nlet b = max(#a, 2)') },
  { name: 'built-in', to: 'digest', no: /built in/, files: one('let #a = 1') },
  { name: 'reserved', to: 'match', no: /reserved/, files: one('let #a = 1') },
  { name: 'reserved in JavaScript', to: 'new', no: /reserved/, files: one('let #a = 1') },
  { name: 'contextual keyword', to: 'to', files: inProtocol('  at A { let #v = reveal(interact.w) }\n  A publishes #v { transfer #v to A }') },
  { name: 'contextual keyword that would be read as one', to: 'delete', no: /reserved/, files: one('let #a = 1\nlet b = #a') },
  { name: 'not a name', to: 'a b', no: /not a name/, files: one('let #a = 1') },
  { name: 'empty', to: '', no: /not a name/, files: one('let #a = 1') },
  { name: 'wildcard', to: '_', no: /not a name/, files: one('let #a = 1') },
  { name: 'a digit first', to: '1a', no: /not a name/, files: one('let #a = 1') },
  { name: 'the same name', to: 'a', files: one('let #a = 1\nlet b = { #a }'), want: one('let a = 1\nlet b = { a }') },
  { name: 'a keyword', to: 'z', no: /Only a name/, files: one('#let a = 1') },
  { name: 'a built-in\'s use', to: 'z', no: /Only a name/, files: one('let a = #digest(1)') },
  { name: 'syntax error', to: 'z', no: /syntax error/, files: one('let #a = 1\nlet b = = #a') },
  {
    name: 'public function', to: 'aid', files: {
      'lib/util.verum': 'verum 0.1\npub fn #helper(a: UInt) -> UInt = a',
      'main.verum': 'verum 0.1\nimport "lib/util.verum" as U\nlet y = U.#helper(1)',
      'names.verum': 'verum 0.1\nimport "./lib/util.verum" (#helper)\nlet y = { #helper }',
      'other.verum': 'verum 0.1\nfn helper(a: UInt) -> UInt = a\nlet aid = helper(1)',
    },
    want: {
      'lib/util.verum': 'verum 0.1\npub fn aid(a: UInt) -> UInt = a',
      'main.verum': 'verum 0.1\nimport "lib/util.verum" as U\nlet y = U.aid(1)',
      'names.verum': 'verum 0.1\nimport "./lib/util.verum" (aid)\nlet y = { helper: aid }',
      'other.verum': 'verum 0.1\nfn helper(a: UInt) -> UInt = a\nlet aid = helper(1)',
    },
  },
  {
    name: 'a name the importing file has', to: 'aid', no: /names\.verum, line 3/, files: {
      'util.verum': 'verum 0.1\npub let #helper = 1',
      'names.verum': 'verum 0.1\nimport "util.verum" (#helper)\nlet aid = #helper',
    },
  },
  {
    name: 'an importing file with a syntax error', to: 'aid', no: /names\.verum has a syntax error/, files: {
      'util.verum': 'verum 0.1\npub let #helper = 1',
      'names.verum': 'verum 0.1\nimport "util.verum" (#helper)\nlet = #helper',
    },
  },
  {
    name: 'public interface used elsewhere', to: 'm', no: /main\.verum, line 5/, files: {
      'i.verum': 'verum 0.1\npub interface I { #n: UInt }',
      'main.verum': 'verum 0.1\nimport "i.verum" (I)\nprotocol main {\n  participant A { ..I }\n  at A { let x = interact.n }\n}',
    },
  },
  {
    name: 'module name', to: 'V', files: {
      'util.verum': 'verum 0.1\npub let U = 1',
      'main.verum': 'verum 0.1\nimport "util.verum" as #U\nlet y = #U.U',
    },
  },
  {
    name: 'from an .rsh file', to: 'thrice', no: /lib\.rsh/, files: {
      'lib.rsh': '\'reach 0.1\';\nexport const triple = (x) => 3 * x;\n',
      'main.verum': 'verum 0.1\nimport "lib.rsh" (#triple)\nlet y = #triple(1)',
    },
  },
  { name: 'from a missing file', to: 'z', no: /cannot be read/, files: one('import "gone.verum" (#a)\nlet b = #a') },
];

let bad = 0;
const fail = (m: string): void => { bad++; console.log(`FAIL ${m}`); };
const filesOf = (src: Map<string, string>): VerumFiles => ({
  read: f => src.get(f),
  resolve: (from, p) => path.posix.join(path.posix.dirname(from), p),
  all: () => [...src.keys()].filter(f => f.endsWith('.verum')),
});
// The edited files, from edits applied last first.
function apply(edits: VerumEdit[], read: (f: string) => string): Map<string, string> {
  const out = new Map<string, string>();
  for (const e of edits.slice().sort((a, b) => b.start - a.start)) {
    const s = out.get(e.file) ?? read(e.file);
    out.set(e.file, s.slice(0, e.start) + e.newText + s.slice(e.end));
  }
  return out;
}
for (const c of cases) {
  const src = new Map<string, string>();
  const want = new Map<string, string>();
  const from: { file: string; start: number }[] = [];
  for (const f of Object.keys(c.files)) {
    const parts = c.files[f].split('#');
    parts.slice(1).forEach((_, i) => from.push({ file: f, start: parts.slice(0, i + 1).join('').length }));
    src.set(f, parts.join(''));
    want.set(f, c.want ? c.want[f] : c.files[f].replace(/#\w+/g, c.to));
  }
  for (const at of from) {
    const where = `${c.name}, from ${at.file}:${at.start}`;
    try {
      const got = apply(verumRename(at.file, at.start, c.to, filesOf(src)), f => src.get(f) as string);
      if (c.no) { fail(`${where}: is not refused`); continue; }
      const range = verumRenameRange(at.file, at.start, filesOf(src));
      if (range.start !== at.start) { fail(`${where}: the range starts at ${range.start}`); }
      want.forEach((text, f) => {
        const g = got.get(f) ?? src.get(f);
        if (g !== text) { fail(`${where}: ${f} becomes\n${g}\nexpected\n${text}`); }
      });
    } catch (e) {
      if (!(e instanceof RenameRefused) || !c.no || !c.no.test(e.message)) { fail(`${where}: ${e}`); }
    }
  }
}
console.log(`${cases.length} rename cases, ${bad} failures`);

function verumFilesIn(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFilesIn(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFilesIn(path.join(root, 'hs/t')).concat(verumFilesIn(path.join(root, 'examples')));
const cache = new Map<string, string | undefined>();
const read = (f: string): string | undefined => {
  if (!cache.has(f)) { cache.set(f, fs.existsSync(f) ? fs.readFileSync(f, 'utf-8') : undefined); }
  return cache.get(f);
};
const files: VerumFiles = { read, resolve: (from, p) => path.join(path.dirname(from), p), all: () => corpus };
const KNOWN = [/record type/, /reads the field/, /syntax error/, /is declared in .*\.rsh/, /cannot be read/];
// A rejected program (hs/t/n) can have a name that no rename may give it back.
const BACK = /reserved|built in|capital letter|shadowing|already has a field/;
const refused = new Map<string, number>();
let unrestored = 0;
let renamed = 0;
for (const p of corpus) {
  const src = read(p) as string;
  for (const t of lex(src)) {
    if (t.kind !== 'word' || !verumDefinition(src, t.start).some(d => d.path === undefined && d.start === t.start)) { continue; }
    const where = `${path.relative(root, p)} at \`${t.text}\`, offset ${t.start}`;
    const fresh = `${t.text}Zq`;
    try {
      const edits = verumRename(p, t.start, fresh, files);
      const got = apply(edits, f => read(f) as string);
      renamed++;
      // Back again; `{ a }` stays written out, as `{ a: a }`.
      const shift = edits.filter(e => e.file === p && e.start < t.start).reduce((n, e) => n + e.newText.length - (e.end - e.start), 0);
      const own = (edits.filter(e => e.file === p && e.start === t.start)[0] as VerumEdit).newText.length - fresh.length;
      const restored = apply(verumRename(p, t.start + shift + own, t.text, { ...files, read: f => got.get(f) ?? read(f) }), f => got.get(f) as string);
      const written = apply(edits.map(e => ({ ...e, newText: e.newText.replace(fresh, t.text) })), f => read(f) as string);
      written.forEach((text, f) => { if (restored.get(f) !== text) { fail(`${where}: renaming back changes ${path.relative(root, f)}`); } });
    } catch (e) {
      const message = e instanceof RenameRefused ? e.message : undefined;
      if (message !== undefined && BACK.test(message) && p.startsWith(path.join(root, 'hs/t/n'))) { unrestored++; continue; }
      const known = message === undefined ? undefined : KNOWN.filter(k => k.test(message))[0];
      if (known === undefined) { fail(`${where}: ${e}`); } else { refused.set(known.source, (refused.get(known.source) || 0) + 1); }
    }
  }
}
console.log(`${renamed} names renamed in ${corpus.length} corpus files, ${unrestored} of them not restored; refused: ${[...refused].map(([k, n]) => `${n} (${k})`).join(', ') || 'none'}`);
process.exit(bad === 0 ? 0 : 1);
