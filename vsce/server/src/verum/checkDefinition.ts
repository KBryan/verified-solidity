// Check the editor's go to definition for Verum (./definition):
//   1. each case below goes to the places it must, and no others;
//   2. from every word of the .verum corpus it goes to declarations of the
//      same name, whose own definition is themselves, or nowhere, and does
//      not throw, also with the file cut after the word.
//
// usage: node out/verum/checkDefinition.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { lex } from './completion';
import { verumDefinition } from './definition';

const root = process.argv[2];

// In a case `@` marks the cursor and `#` the start of each definition
// (Verum has neither). `into` is a definition in an imported file: its path
// and the text at the definition.
interface Case { name: string; src: string; into?: [string, string] }

const IMPORTS: { [p: string]: string } = {
  'util.verum': 'verum 0.1\npub fn helper(a: UInt) -> UInt = a\npub type Color = | Red | Blue\npub let limit = 3\nfn hidden() = 1\n',
  'lib.rsh': "'reach 0.1';\nexport const triple = (x) => 3 * x;\n",
};
const P = 'verum 0.1\nprotocol main {\n';

const cases: Case[] = [
  { name: 'let', src: 'verum 0.1\nlet #price = 3\nlet x = pr@ice' },
  { name: 'let pattern', src: 'verum 0.1\nlet (isHand, #ROCK) = makeEnum(1)\nlet x = ROCK@' },
  { name: 'function', src: 'verum 0.1\nfn #f(a: UInt) -> UInt = a\nlet x = @f(1)' },
  { name: 'the declaration itself', src: 'verum 0.1\nfn #@f(a: UInt) -> UInt = a' },
  { name: 'parameters in two scopes', src: 'verum 0.1\nfn f(a: UInt) -> UInt = a\nfn g(#a: Bool) -> Bool = @a' },
  { name: 'out of scope', src: 'verum 0.1\nfn f(a: UInt) -> UInt = a\nlet x = @a' },
  { name: 'lambda parameter', src: 'verum 0.1\nlet g = fn(#z) => @z + 1' },
  { name: 'keyword as a name', src: 'verum 0.1\nfn f(#to: UInt) -> UInt = t@o + 1' },
  { name: 'type', src: 'verum 0.1\ntype #Amount = UInt\nfn f(a: Am@ount) -> UInt = a' },
  { name: 'type declared later', src: 'verum 0.1\nfn f(a: Am@ount) -> UInt = a\ntype #Amount = UInt' },
  { name: 'constructor', src: 'verum 0.1\ntype Shape = | Dot | #Square(UInt)\nlet s = Squ@are(2)' },
  { name: 'constructor in a pattern', src: 'verum 0.1\ntype Shape = | #Dot | Square(UInt)\nfn f(s: Shape) -> UInt = match s {\n  D@ot => 0\n  Square(n) => n\n}' },
  { name: 'match binding', src: 'verum 0.1\nfn f(s: Maybe(UInt)) -> UInt = match s {\n  Some(#n) => @n\n  None => 0\n}' },
  { name: 'refinement variable', src: 'verum 0.1\ntype Pos = { #n: UInt | @n > 0 }' },
  { name: 'refinement in an event', src: P + '  events Log { paid({ #@n: UInt | n > 0 }) }\n}' },
  { name: 'interface', src: 'verum 0.1\ninterface #Party { name: UInt }\nprotocol main {\n  participant A { ..Par@ty }\n}' },
  { name: 'participant', src: P + '  participant #Alice { w: UInt }\n  at Al@ice { let x = 1 }\n}' },
  { name: 'participant after to', src: P + '  participant #A { w: UInt }\n  A publishes () { transfer balance() to @A }\n}' },
  { name: 'interact field', src: P + '  participant A { #w: UInt }\n  participant B { w: UInt }\n  at A { let x = interact.@w }\n}' },
  { name: 'interact field through a participant', src: P + '  participant A { f: () -> () }\n  participant B { #f: () -> () }\n  B.interact.@f()\n}' },
  { name: 'interact field of an interface', src: 'verum 0.1\ninterface Party { #name: UInt }\nprotocol main {\n  participant A { ..Party }\n  at A { let x = interact.na@me }\n}' },
  { name: 'interact field of several participants', src: P + '  participant A { #w: UInt }\n  participant B { #w: UInt }\n  each [A, B] { let x = interact.@w }\n}' },
  { name: 'interact field of a shared interface', src: 'verum 0.1\ninterface Party { #name: UInt }\nprotocol main {\n  participant A { ..Party }\n  participant B { ..Party }\n  each [A, B] { let x = interact.na@me }\n}' },
  { name: 'standard interface field', src: P + '  participant A { ..hasRandom }\n  at A { let x = interact.ran@dom() }\n}' },
  { name: 'participant that may call an API', src: 'protocol main {\n  participant #Ann { }\n  api B by An@n { f: () -> () }\n}' },
  { name: 'function of an API declared by', src: P + '  api Buyer by anyone { #refund: (UInt) -> Bool }\n  call Buyer.ref@und(a) as k { k(true) }\n}' },
  { name: 'API function', src: P + '  api Buyer { #refund: (UInt) -> Bool }\n  call Buyer.ref@und(a) as k { k(true) }\n}' },
  { name: 'API argument', src: P + '  api Buyer { refund: (UInt) -> Bool }\n  call Buyer.refund(#amt) paying a@mt as k { k(true) }\n}' },
  { name: 'API result', src: P + '  api Buyer { refund: (UInt) -> Bool }\n  call Buyer.refund(amt) as #k { @k(true) }\n}' },
  { name: 'view', src: P + '  participant A { w: UInt }\n  view #Info { price: UInt }\n  A publishes () { In@fo.price = 1 }\n}' },
  { name: 'view field', src: P + '  participant A { w: UInt }\n  view Info { #price: UInt }\n  A publishes () { Info.pr@ice = 1 }\n}' },
  { name: 'event', src: P + '  participant A { w: UInt }\n  events Log { #paid(UInt) }\n  A publishes () { Log.pa@id(1) }\n}' },
  { name: 'loop state', src: P + '  participant A { w: UInt }\n  A publishes () {\n    loop (#i = 0) invariant true while @i < 3 { next i + 1 }\n  }\n}' },
  { name: 'phases share names', src: P + '  participant A { w: UInt }\n  at A { let #w = reveal(interact.w) }\n  A publishes w paying @w { }\n}' },
  { name: 'module', src: 'verum 0.1\nimport "util.verum" as #U\nlet x = @U.helper(1)' },
  { name: 'module function', src: 'verum 0.1\nimport "util.verum" as U\nlet x = U.hel@per(1)', into: ['util.verum', 'helper(a'] },
  { name: 'module value', src: 'verum 0.1\nimport "util.verum" as U\nlet x = U.lim@it', into: ['util.verum', 'limit ='] },
  { name: 'module type', src: 'verum 0.1\nimport "util.verum" as U\nfn f(c: U.Co@lor) -> UInt = 1', into: ['util.verum', 'Color ='] },
  { name: 'module constructor', src: 'verum 0.1\nimport "util.verum" as U\nlet x = U.Bl@ue', into: ['util.verum', 'Blue\n'] },
  { name: 'private item of a module', src: 'verum 0.1\nimport "util.verum" as U\nlet x = U.hid@den()' },
  { name: 'imported name', src: 'verum 0.1\nimport "util.verum" (helper)\nlet x = hel@per(1)', into: ['util.verum', 'helper(a'] },
  { name: 'imported name in the import', src: 'verum 0.1\nimport "util.verum" (hel@per)', into: ['util.verum', 'helper(a'] },
  { name: 'imported from .rsh', src: 'verum 0.1\nimport "lib.rsh" (triple)\nlet x = tri@ple(1)', into: ['lib.rsh', 'triple ='] },
  { name: 'imported from an unreadable file', src: 'verum 0.1\nimport "gone.verum" (#helper)\nlet x = hel@per(1)' },
  { name: 'imported file', src: 'verum 0.1\nimport "ut@il.verum" as U', into: ['util.verum', 'verum 0.1'] },
  { name: 'unreadable file', src: 'verum 0.1\nimport "go@ne.verum" as U' },
  { name: 'keyword', src: 'verum 0.1\npro@tocol main { }' },
  { name: 'built-in', src: 'verum 0.1\nlet x = dig@est(1)' },
  { name: 'record label', src: 'verum 0.1\nlet a = 1\nlet r = { @a: 2 }' },
  { name: 'member of a value', src: 'verum 0.1\nlet len = 1\nlet x = len.l@en' },
  { name: 'comment', src: 'verum 0.1\nlet a = 1 // @a' },
  { name: 'string', src: 'verum 0.1\nlet a = 1\nlet s = "@a"' },
  { name: 'file that does not parse', src: 'verum 0.1\nfn f(#a: UInt) -> = {\n  let x = (@a' },
  { name: 'CRLF line endings', src: 'verum 0.1\r\nlet #a = 1\r\nlet b = @a' },
];

const readImport = (p: string): string | undefined => IMPORTS[p];
let bad = 0;
for (const c of cases) {
  let src = '';
  let cursor = -1;
  const want: string[] = [];
  for (const ch of c.src) {
    if (ch === '@') { cursor = src.length; } else if (ch === '#') { want.push(`${src.length}`); } else { src += ch; }
  }
  if (c.into) { want.push(`${c.into[0]}:${IMPORTS[c.into[0]].indexOf(c.into[1])}`); }
  const got = verumDefinition(src, cursor, { readImport }).map(d => d.path === undefined ? `${d.start}` : `${d.path}:${d.start}`);
  if (cursor < 0 || got.join() !== want.join()) {
    bad++;
    console.log(`FAIL ${c.name}: goes to [${got.join(', ')}], expected [${want.join(', ')}]`);
  }
}
console.log(`${cases.length - bad} of ${cases.length} definition cases pass`);

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
let words = 0;
let found = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  // Imports are read from disk here, as the language server does.
  const read = (f: string): string | undefined => {
    const file = path.resolve(path.dirname(p), f);
    return fs.existsSync(file) ? fs.readFileSync(file, 'utf-8') : undefined;
  };
  for (const t of lex(src)) {
    if (t.kind !== 'word') { continue; }
    words++;
    const where = `${path.relative(root, p)} at \`${t.text}\`, offset ${t.start}`;
    try {
      const defs = verumDefinition(src, t.start, { readImport: read });
      if (defs.length > 0) { found++; }
      for (const d of defs) {
        const text = d.path === undefined ? src : read(d.path) as string;
        if (text.slice(d.start, d.end) !== t.text) {
          bad++;
          console.log(`FAIL ${where}: goes to \`${text.slice(d.start, d.end)}\``);
        } else if (d.path === undefined && !verumDefinition(src, d.start, { readImport: read }).some(e => e.path === undefined && e.start === d.start)) {
          bad++;
          console.log(`FAIL ${where}: goes to offset ${d.start}, which is not its own definition`);
        }
      }
      verumDefinition(src.slice(0, t.end), t.start, { readImport: read });
    } catch (e) {
      bad++;
      console.log(`FAIL (throws) ${where}: ${e}`);
      break;
    }
  }
}
console.log(`${words} words in ${corpus.length} corpus files tried without an exception, ${found} with a definition`);
process.exit(bad === 0 ? 0 : 1);
