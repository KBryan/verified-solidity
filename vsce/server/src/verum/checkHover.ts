// Check the editor's hover for Verum (./hover):
//   1. each case below shows the signature and documentation it must;
//   2. no word of the .verum corpus makes it throw, in the whole file or
//      with the file cut after it.
//
// usage: node out/verum/checkHover.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { isTestFile, lex } from './completion';
import { verumHover } from './hover';

const root = process.argv[2];

// `@` marks the cursor (Verum has no `@`).
interface Case { name: string; src: string; sig?: string; doc?: RegExp; keyword?: boolean; none?: boolean; test?: boolean }

const IMPORTS: { [p: string]: string } = {
  'util.verum': 'verum 0.1\npub fn helper(a: UInt) -> UInt = a\npub type Color = | Red | Blue\n',
  'lib.rsh': "'reach 0.1';\nexport const triple = (x) => 3 * x;\n",
};
const SRC = `verum 0.1
import "util.verum" as U
import "util.verum" (helper)
import "lib.rsh" (triple)
type Amount = UInt
type Shape = | Dot | Circle { r: UInt } | Square(UInt)
interface Party { name: Bytes(8), ..hasRandom }
let price = 3 * 4
fn area(s: Shape, scale: Amount) -> UInt =
  match s {
    Circle { r } => scale * r
    Square(side) => side * side
    Dot => 0
  }
protocol main {
  setOptions({ connectors: [ETH] })
  participant Alice {
    ..Party
    wager: UInt
  }
  participant Bob { accept: (UInt) -> () }
  api Buyer by anyone { refund: (UInt, Maybe(Bool)) -> Bool }
  view Info { price: UInt }
  events Log { paid(Address, UInt) }
  at Alice { let _salt = interact.random(); let w = reveal(interact.wager) }
  Alice publishes w paying w within absoluteTime(9) else closeTo(Bob, fn() => ()) {
    Info.price = w
    loop (i = 0) invariant balance() == w while i < 3 { next i + 1 }
    Log.paid(this, w)
    transfer balance() to Alice
  }
  call Buyer.refund(amt, _) as k { k(amt > 1) }
}
`;
// The case's cursor is in the first match of `at`, where `@` stands.
const on = (at: string): string => {
  const plain = at.replace('@', '');
  if (!SRC.includes(plain)) { throw new Error(`no ${plain}`); }
  return SRC.replace(plain, () => at);
};

const cases: Case[] = [
  { name: 'reserved keyword', src: on('pro@tocol main'), keyword: true, doc: /the contract/ },
  { name: 'contextual keyword', src: on('() t@o Alice'), keyword: true, doc: /recipient/ },
  { name: 'end of a word', src: on('protocol@ main'), keyword: true },
  { name: 'keyword as a name', src: 'verum 0.1\nfn f(to: UInt) -> UInt = t@o + 1', sig: 'to: UInt' },
  { name: 'by', src: 'verum 0.1\nprotocol main {\n  participant P { }\n  api A b@y P { }\n}', keyword: true, doc: /by anyone/ },
  { name: 'by anyone', src: 'verum 0.1\nprotocol main {\n  api A by an@yone { }\n}', keyword: true, doc: /Everyone may call/ },
  { name: 'by as a name', src: 'verum 0.1\nlet b@y = 1', sig: 'let by = 1' },
  { name: 'case of an API', src: 'verum 0.1\nprotocol main {\n  fork {\n    on a@pi A.f() as k { k(()) }\n  }\n}', keyword: true, doc: /case of a `fork`/ },
  { name: 'function', src: 'verum 0.1\nfn twice(n: UInt) -> UInt = n * 2\nlet x = tw@ice(1)', sig: 'fn twice(n: UInt) -> UInt' },
  { name: 'function declaration', src: on('fn ar@ea('), sig: 'fn area(s: Shape, scale: Amount) -> UInt' },
  { name: 'parameter', src: on('sc@ale * r'), sig: 'scale: Amount' },
  { name: 'parameter declaration', src: on('sc@ale: Amount'), sig: 'scale: Amount' },
  { name: 'let', src: 'verum 0.1\nlet price = 3 * 4\nlet x = pr@ice', sig: 'let price = 3 * 4' },
  { name: 'let pattern', src: 'verum 0.1\nlet (isHand, ROCK) = makeEnum(1)\nlet x = RO@CK', sig: 'let (isHand, ROCK) = makeEnum(1)' },
  { name: 'let in a one-line block', src: on('publishes @w paying'), sig: 'let w = reveal(interact.wager)' },
  { name: 'names in two scopes', src: 'verum 0.1\nfn f(a: UInt) -> UInt = a\nfn g(a: Bool) -> Bool = @a', sig: 'a: Bool' },
  { name: 'out of scope', src: 'verum 0.1\nfn f(alpha: UInt) -> UInt = alpha\nlet x = al@pha', none: true },
  { name: 'match binding', src: on('=> si@de *'), sig: 'side', doc: /match/ },
  { name: 'loop state', src: on('next @i + 1'), sig: 'i = 0', doc: /`loop`/ },
  { name: 'secret', src: on('let _sa@lt'), sig: 'let _salt = interact.random()', doc: /secret/ },
  { name: 'alias', src: on('scale: Am@ount'), sig: 'type Amount = UInt' },
  { name: 'data type', src: on('s: Sh@ape'), sig: 'type Shape = | Dot | Circle { r: UInt } | Square(UInt)' },
  { name: 'constructor', src: on('Squ@are(side)'), sig: 'type Shape = | Dot | Circle { r: UInt } | Square(UInt)', doc: /constructor of `Shape`/ },
  { name: 'built-in type', src: on('name: By@tes(8)'), sig: 'Bytes', doc: /length/ },
  { name: 'built-in function', src: on('invariant bal@ance'), sig: 'balance()', doc: /contract's balance/ },
  { name: 'built-in that proves a type', src: 'verum 0.1\ntype Positive = { v: UInt | v > 0 }\nlet y = i@s(1, Positive)', sig: 'is(v, T)', doc: /refinement type/ },
  { name: 'test function', test: true, src: 'verum 0.1\nfn f() { ref@used(c, { from: a }, "why") }', sig: 'refused(app.Api.f(x), { from: who, pay: n }, "reason")', doc: /for this reason/ },
  { name: 'test function with a program\'s name', test: true, src: 'verum 0.1\nlet a = bal@ance(b)', sig: 'balance(x) -> UInt', doc: /of an account/ },
  { name: 'test type', test: true, src: 'verum 0.1\nfn f(app: A@pp) = 1', sig: 'App', doc: /deploy/ },
  { name: 'test function in a program', src: 'verum 0.1\nlet a = acc@ount("a")', none: true },
  { name: 'program function in a test', test: true, src: 'verum 0.1\nlet a = rev@eal(b)', none: true },
  { name: 'built-in value', src: on('[E@TH]'), sig: 'ETH', doc: /Ethereum/ },
  { name: 'standard interface', src: on('..has@Random'), sig: 'interface hasRandom { random: () -> UInt }' },
  { name: 'interface', src: on('    ..Pa@rty'), sig: 'interface Party { name: Bytes(8), ..hasRandom }' },
  { name: 'participant', src: on('to Al@ice'), sig: 'participant Alice {\n  ..Party\n  wager: UInt\n}' },
  { name: 'participant after a keyword', src: on('at Al@ice'), sig: 'participant Alice {\n  ..Party\n  wager: UInt\n}' },
  { name: 'field declaration', src: on('wa@ger: UInt'), sig: 'wager: UInt' },
  { name: 'interact field', src: on('interact.wa@ger'), sig: 'interact.wager: UInt' },
  { name: 'interact field through a participant', src: 'verum 0.1\nprotocol main {\n  participant A { f: UInt }\n  participant B { f: () -> () }\n  B.interact.@f()\n}', sig: 'interact.f: () -> ()' },
  { name: 'interact of a participant', src: 'verum 0.1\nprotocol main {\n  participant B { f: () -> () }\n  B.inter@act.f()\n}', sig: 'B.interact', doc: /frontend/ },
  { name: 'interact field of an interface', src: on('interact.ran@dom'), sig: 'interact.random: () -> UInt' },
  { name: 'view field', src: on('Info.pr@ice'), sig: 'Info.price: UInt' },
  { name: 'event', src: on('Log.pa@id'), sig: 'Log.paid(Address, UInt)' },
  { name: 'event declaration', src: on('pa@id(Address'), sig: 'paid(Address, UInt)' },
  { name: 'API function', src: on('call Buyer.re@fund'), sig: 'Buyer.refund: (UInt, Maybe(Bool)) -> Bool' },
  { name: 'API argument', src: on('k(a@mt'), sig: 'amt: UInt', doc: /Buyer\.refund/ },
  { name: 'second API argument', src: on('(amt, _) as k { k(amt > 1)').replace('(amt, _) as k { k(amt > 1)', '(amt, m) as k { k(isSome(@m))'), sig: 'm: Maybe(Bool)' },
  { name: 'API argument in a clause', src: on('(amt, _) as k').replace('(amt, _) as k', '(amt, _) paying a@mt as k'), sig: 'amt: UInt' },
  { name: 'tuple pattern', src: 'verum 0.1\nfn f(p: (Maybe(UInt), UInt)) -> UInt =\n  match p {\n    (Some(x), y) => x + @y\n    _ => 0\n  }', sig: 'y', doc: /match/ },
  { name: 'refinement variable', src: 'verum 0.1\ntype Positive = { n: UInt | @n > 0 }', sig: 'n: UInt', doc: /refinement/ },
  { name: 'refinement declaration', src: 'verum 0.1\nfn f(a: { n@: UInt | n > 0 }) -> UInt = a', sig: 'n: UInt', doc: /refinement/ },
  { name: 'API result', src: on('as k { @k('), sig: 'k', doc: /result/ },
  { name: 'module', src: on('as @U'), sig: 'import "util.verum" as U' },
  { name: 'module member', src: SRC + 'let v = U.hel@per(1)', sig: 'fn helper(a: UInt) -> UInt', doc: /util\.verum/ },
  { name: 'module constructor', src: SRC + 'let v = U.Re@d', doc: /constructor of `Color`/ },
  { name: 'imported function', src: on('(hel@per)'), sig: 'fn helper(a: UInt) -> UInt', doc: /util\.verum/ },
  { name: 'imported from .rsh', src: on('(tri@ple)'), sig: 'triple', doc: /lib\.rsh/ },
  { name: 'library member', src: 'verum 0.1\nlet x = Array.io@ta(4)', sig: 'Array.iota', doc: /Reach syntax[\s\S]*Array\.iota/ },
  { name: 'reserved word as a member', src: 'verum 0.1\nlet x = Array.red@uce(xs, 0, f)', sig: 'Array.reduce' },
  { name: 'member of a value', src: 'verum 0.1\nlet xs = 1\nlet n = xs.len@gth', none: true },
  { name: 'record label', src: 'verum 0.1\nlet a = 1\nlet r = { @a: 2 }', none: true },
  { name: 'comment', src: 'verum 0.1\n// let the pro@tocol\nlet x = 1', none: true },
  { name: 'string', src: 'verum 0.1\nlet s = "pro@tocol"', none: true },
  { name: 'number', src: 'verum 0.1\nlet s = 1@2', none: true },
  { name: 'whitespace', src: 'verum 0.1\nlet s =  @  12', none: true },
  { name: 'file that does not parse', src: 'verum 0.1\nfn f(a: UInt -> = {\nlet x = pro@tocol (', keyword: true },
  { name: 'long declaration', src: `verum 0.1\nprotocol main {\n  participant @P {\n${'    a: UInt\n'.repeat(30)}  }\n}`, sig: `participant P {\n${'  a: UInt\n'.repeat(11)}...` },
  { name: 'CRLF line endings', src: 'verum 0.1\r\nfn f(a: UInt) -> UInt = a\r\nlet b = @f(1)', sig: 'fn f(a: UInt) -> UInt' },
];

const readImport = (p: string): string | undefined => IMPORTS[p];
let bad = 0;
for (const c of cases) {
  const at = c.src.indexOf('@');
  const src = c.src.slice(0, at) + c.src.slice(at + 1);
  const h = verumHover(src, at, { readImport, test: c.test });
  const problems: string[] = [];
  if (at < 0) { problems.push('has no cursor'); }
  if ((h === undefined) !== (c.none === true)) { problems.push(h === undefined ? 'shows nothing' : `shows ${JSON.stringify(h)}, expected nothing`); }
  if (h !== undefined && !c.none) {
    if ((h.kind === 'keyword') !== (c.keyword === true)) { problems.push(`is a ${h.kind}`); }
    if (c.sig !== undefined && h.signature !== c.sig) { problems.push(`shows ${JSON.stringify(h.signature)}, expected ${JSON.stringify(c.sig)}`); }
    if (c.doc !== undefined && !c.doc.test(h.documentation || '')) { problems.push(`says ${JSON.stringify(h.documentation)}`); }
    if (!(h.start <= at && at <= h.end)) { problems.push('has a range without the cursor'); }
  }
  if (problems.length > 0) {
    bad++;
    console.log(`FAIL ${c.name}: ${problems.join('; ')}`);
  }
}
console.log(`${cases.length - bad} of ${cases.length} hover cases pass`);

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
let shown = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const opts = { readImport, test: isTestFile(p) };
  for (const t of lex(src)) {
    if (t.kind !== 'word') { continue; }
    words++;
    try {
      if (verumHover(src, t.start, opts) !== undefined) { shown++; } else if (process.env.VERBOSE) { console.log(`none: ${path.relative(root, p)}: ${src.slice(src.lastIndexOf('\n', t.start - 1) + 1, t.start)}[${t.text}]`); }
      verumHover(src.slice(0, t.end), t.start, opts);
    } catch (e) {
      bad++;
      console.log(`FAIL (throws) ${path.relative(root, p)} at \`${t.text}\`, offset ${t.start}: ${e}`);
      break;
    }
  }
}
console.log(`${words} words in ${corpus.length} corpus files hovered without an exception, ${shown} with something to show`);
process.exit(bad === 0 ? 0 : 1);
