// Check the editor's find references for Verum (./references):
//   1. each case below finds the references it must, and no others, from
//      each of them;
//   2. for every declaration in the .verum corpus, the references are uses of
//      its name, and searching from the last one finds the same set.
//
// usage: node out/verum/checkReferences.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { lex } from './completion';
import { verumDefinition } from './definition';
import { VerumFiles, verumReferences } from './references';

const root = process.argv[2];

// In a case's files, `#` marks each reference and `^` the declaration (Verum
// has neither). The search starts at each of them in turn. A `@` marks a
// place where a search must find nothing.
interface Case { name: string; files: { [f: string]: string } }

const one = (src: string): { [f: string]: string } => ({ 'main.verum': `verum 0.1\n${src}` });
const cases: Case[] = [
  { name: 'let', files: one('let ^a = 1\nlet b = #a + #a\nlet c = b') },
  { name: 'unused', files: one('let ^a = 1') },
  { name: 'function and calls', files: one('fn ^f(n: UInt) -> UInt = n\nlet a = #f(1) + #f(2)') },
  { name: 'parameters of the same name', files: one('fn f(^a: UInt) -> UInt = #a + #a\nfn g(a: UInt) -> UInt = a') },
  { name: 'the other parameter', files: one('fn f(a: UInt) -> UInt = a\nfn g(^a: UInt) -> UInt = #a') },
  { name: 'comments and strings', files: one('let ^a = 1 // a\nlet s = "a"\nlet b = #a') },
  { name: 'record labels and members', files: one('let ^a = 1\nlet r = { a: #a }\nlet b = r.a + #a') },
  { name: 'keyword as a name', files: one('protocol main {\n  participant A { w: UInt }\n  at A { let ^to = reveal(interact.w) }\n  A publishes #to { transfer #to to A }\n}') },
  { name: 'type', files: one('type ^T = UInt\nfn f(a: #T, b: Maybe(#T)) -> #T = a') },
  { name: 'constructor', files: one('type S = | ^Dot | Sq(UInt)\nlet a = #Dot\nfn f(s: S) -> UInt = match s {\n  #Dot => 0\n  Sq(n) => n\n}') },
  { name: 'participant', files: one('protocol main {\n  participant ^A { w: UInt }\n  at #A { let w = reveal(interact.w) }\n  #A publishes w { transfer balance() to #A }\n}') },
  { name: 'interact field', files: one('protocol main {\n  participant A { ^w: UInt }\n  participant B { w: UInt }\n  at A { let x = interact.#w }\n  at B { let y = interact.w }\n}') },
  { name: 'interact field through a participant', files: one('protocol main {\n  participant A { ^f: () -> () }\n  participant B { f: () -> () }\n  A.interact.#f()\n  B.interact.f()\n  at A { interact.#f() }\n}') },
  { name: 'interface field', files: one('interface I { ^n: UInt }\nprotocol main {\n  participant A { ..I }\n  participant B { ..I }\n  at A { let x = interact.#n }\n  each [A, B] { let y = interact.#n }\n}') },
  { name: 'interface', files: one('interface ^I { n: UInt }\nprotocol main {\n  participant A { ..#I }\n  participant B { ..#I }\n}') },
  { name: 'view field', files: one('protocol main {\n  participant A { w: UInt }\n  view V { ^p: UInt }\n  A publishes () { V.#p = 1; V.#p = 2 }\n}') },
  { name: 'nothing to find', files: one('pro@tocol main {\n  setOptions({ connectors: [E@TH] })\n}\nlet s = "a@b"\nlet l = s.len@gth') },
  {
    name: 'public function', files: {
      'lib/util.verum': 'verum 0.1\npub fn ^helper(a: UInt) -> UInt = a\nlet x = #helper(1)',
      'main.verum': 'verum 0.1\nimport "lib/util.verum" as U\nlet y = U.#helper(1) + U.#helper(2)',
      'names.verum': 'verum 0.1\nimport "./lib/util.verum" (#helper)\nlet y = #helper(1)',
      'other.verum': 'verum 0.1\nfn helper(a: UInt) -> UInt = a\nlet y = helper(1)',
      'lib/same.verum': 'verum 0.1\nimport "../other/util.verum" (helper)\nlet y = helper(1)',
    },
  },
  {
    name: 'public constructor', files: {
      'util.verum': 'verum 0.1\npub type Color = | ^Red | Blue',
      'main.verum': 'verum 0.1\nimport "util.verum" as U\nlet y = U.#Red',
    },
  },
  {
    name: 'module name', files: {
      'util.verum': 'verum 0.1\npub let U = 1',
      'main.verum': 'verum 0.1\nimport "util.verum" as ^U\nlet y = #U.U',
    },
  },
  {
    name: 'from an .rsh file', files: {
      'lib.rsh': "'reach 0.1';\nexport const ^triple = (x) => 3 * x;\nexport const nine = triple(3);\n",
      'main.verum': 'verum 0.1\nimport "lib.rsh" (#triple)\nlet y = #triple(1)',
      'other.verum': 'verum 0.1\nimport "lib.rsh" as L\nlet y = L.#triple(1)',
    },
  },
];

let bad = 0;
const show = (rs: { file: string; start: number }[]): string => rs.map(r => `${r.file}:${r.start}`).join(' ');
for (const c of cases) {
  const src = new Map<string, string>();
  const refs: { file: string; start: number }[] = [];
  const nothing: { file: string; start: number }[] = [];
  let decl = '';
  for (const f of Object.keys(c.files).sort()) {
    let text = '';
    for (const ch of c.files[f]) {
      const here = { file: f, start: text.length };
      if (ch === '@') { nothing.push(here); } else if (ch === '#' || ch === '^') {
        refs.push(here);
        if (ch === '^') { decl = show([here]); }
      } else { text += ch; }
    }
    src.set(f, text);
  }
  const files: VerumFiles = {
    read: f => src.get(f),
    resolve: (from, p) => path.posix.join(path.posix.dirname(from), p),
    all: () => [...src.keys()].filter(f => f.endsWith('.verum')),
  };
  const problems: string[] = [];
  for (const from of refs) {
    if (from.file.endsWith('.rsh')) { continue; }
    const got = show(verumReferences(from.file, from.start, files));
    if (got !== show(refs)) { problems.push(`from ${show([from])} finds [${got}], expected [${show(refs)}]`); }
    const uses = show(verumReferences(from.file, from.start, files, false));
    const want = show(refs.filter(r => show([r]) !== decl));
    if (uses !== want) { problems.push(`without the declaration finds [${uses}], expected [${want}]`); }
  }
  for (const from of nothing) {
    const got = show(verumReferences(from.file, from.start, files));
    if (got !== '') { problems.push(`from ${show([from])} finds [${got}], expected nothing`); }
  }
  if (problems.length > 0) { bad++; console.log(`FAIL ${c.name}: ${problems.join('; ')}`); }
}
console.log(`${cases.length - bad} of ${cases.length} reference cases pass`);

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
const files: VerumFiles = {
  read: f => {
    if (!cache.has(f)) { cache.set(f, fs.existsSync(f) ? fs.readFileSync(f, 'utf-8') : undefined); }
    return cache.get(f);
  },
  resolve: (from, p) => path.join(path.dirname(from), p),
  all: () => corpus,
};
let decls = 0;
let uses = 0;
for (const p of corpus) {
  const src = files.read(p) as string;
  for (const t of lex(src)) {
    if (t.kind !== 'word') { continue; }
    const where = `${path.relative(root, p)} at \`${t.text}\`, offset ${t.start}`;
    try {
      // The declarations: the words that are their own definition.
      if (!verumDefinition(src, t.start).some(d => d.path === undefined && d.start === t.start)) { continue; }
      const found = verumReferences(p, t.start, files);
      decls++;
      uses += found.length - 1;
      if (!found.some(r => r.file === p && r.start === t.start)) { bad++; console.log(`FAIL ${where}: does not find itself`); }
      for (const r of found) {
        if ((files.read(r.file) as string).slice(r.start, r.end) !== t.text) { bad++; console.log(`FAIL ${where}: finds another word at ${show([r])}`); }
      }
      const last = found[found.length - 1];
      const again = show(verumReferences(last.file, last.start, files));
      // A use in `each` can belong to several declarations, and so find more.
      if (!found.every(r => again.split(' ').includes(show([r])))) { bad++; console.log(`FAIL ${where}: finds [${show(found)}], but [${again}] from the last`); }
    } catch (e) {
      bad++;
      console.log(`FAIL (throws) ${where}: ${e}`);
      break;
    }
  }
}
console.log(`${uses} uses of ${decls} declarations found in ${corpus.length} corpus files`);
process.exit(bad === 0 ? 0 : 1);
