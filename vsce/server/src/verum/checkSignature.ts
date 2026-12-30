// Check the editor's signature help for Verum (./signature):
//   1. each case below shows the signatures and active parameter it must;
//   2. every function completion offers has a signature;
//   3. in the .verum corpus, every call to a function the file declares has a
//      signature with as many parameters as the call has arguments, and no
//      cursor position makes it throw, in the whole file or with the file cut
//      there.
//
// usage: node out/verum/checkSignature.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { Analysis, BUILTIN_MEMBERS, BUILTINS, isTestFile, TEST_BUILTINS } from './completion';
import { MEMBER_SIGNATURES, verumSignatureHelp } from './signature';

const root = process.argv[2];

// `@` marks the cursor (Verum has no `@`). `sig` is the active signature with
// the active parameter in `<` `>`, or null where nothing must be shown.
interface Case { name: string; src: string; sig: string | null; others?: string[]; doc?: RegExp; test?: boolean }

const IMPORTS: { [p: string]: string } = {
  'util.verum': 'verum 0.1\nimport "lib.rsh" (triple)\npub fn helper(a: UInt, b: Bool) -> UInt = a\npub let twice = fn(n) => n * 2\npub type Color = | Red | Mix(UInt)\nfn hidden(z: UInt) -> UInt = z\n',
  'lib.rsh': "'reach 0.1';\nexport const triple = (x, n) => 3 * x;\nexport function quad(y) { return y; }\nexport const n = (1 + 2);\n",
};
const SRC = `verum 0.1
import "util.verum" as U
import "util.verum" (helper, Mix)
import "lib.rsh" (triple, quad, n)
type Pred = (UInt) -> Bool
type Shape = | Dot | Circle { r: UInt } | Square(UInt)
interface Party { ..hasRandom, tell: (Bytes(8), Bool) -> () }
let add = fn(x, y) => x + y
fn area(s: Shape, scale: { n: UInt | n > 0 }) -> UInt = scale
fn long(
  a: UInt, // the first
  b: {
    p: UInt
    q: Bool
  }
) -> Bool = b.q
fn apply(f: (UInt, Bool) -> UInt, g: Pred, v: UInt) { STMT }
protocol main {
  participant Alice {
    ..Party
    wager: UInt
    accept: (UInt) -> ()
  }
  participant Bob { ..hasConsoleLogger, accept: (UInt, Bool) -> (), tell: (Bytes(8), Bool) -> () }
  api Buyer by anyone { refund: (UInt, Maybe(Bool)) -> Bool, stop: () -> () }
  view Info { price: UInt, of: (Address) -> UInt }
  events Log { paid(Address, UInt) }
  STEP
}
`;
const top = (code: string): string => SRC.replace('{ STMT }', '= 0').replace('  STEP\n', '') + code;
const step = (code: string): string => SRC.replace('{ STMT }', '= 0').replace('STEP', () => code);

const cases: Case[] = [
  { name: 'test function', test: true, src: 'verum 0.1\nlet a = send(app.A.f(1), @', sig: 'send(app.Api.f(x), <{ from: who, pay: n }>)' },
  { name: 'balance in a test', test: true, src: 'verum 0.1\nlet a = balance(@', sig: 'balance(<x>) -> UInt' },
  { name: 'test function in a program', src: 'verum 0.1\nlet a = send(@', sig: null },
  { name: 'function', src: top('let v = area(@)'), sig: 'area(<s: Shape>, scale: { n: UInt | n > 0 }) -> UInt' },
  { name: 'second argument', src: top('let v = area(Dot, @)'), sig: 'area(s: Shape, <scale: { n: UInt | n > 0 }>) -> UInt' },
  { name: 'cursor in the first argument', src: top('let v = area(D@ot, 2)'), sig: 'area(<s: Shape>, scale: { n: UInt | n > 0 }) -> UInt' },
  { name: 'too many arguments', src: top('let v = area(Dot, 1, @)'), sig: 'area(s: Shape, scale: { n: UInt | n > 0 }) -> UInt' },
  { name: 'unclosed call', src: top('let v = area(Dot, @\nlet w = 1'), sig: 'area(s: Shape, <scale: { n: UInt | n > 0 }>) -> UInt' },
  { name: 'unclosed call before declarations', src: 'verum 0.1\nfn f(a: UInt) -> UInt = a\nlet v = f(@\nfn g(b: Bool) -> Bool = b', sig: 'f(<a: UInt>) -> UInt' },
  { name: 'declaration on several lines', src: top('let v = long(1, @)'), sig: 'long(a: UInt, <b: { p: UInt, q: Bool }>) -> Bool' },
  { name: 'call on several lines', src: top('let v = area(\n  Dot,\n  @\n)'), sig: 'area(s: Shape, <scale: { n: UInt | n > 0 }>) -> UInt' },
  { name: 'nested call', src: top('let v = area(Dot, add(1, @))'), sig: 'add(x, <y>)' },
  { name: 'after a nested call', src: top('let v = add(add(1, 2), @)'), sig: 'add(x, <y>)' },
  { name: 'before the call', src: top('let v = add@(1, 2)'), sig: null },
  { name: 'after the call', src: top('let v = add(1, 2)@'), sig: null },
  { name: 'grouping', src: top('let v = add(1, (2 + @3))'), sig: 'add(x, <y>)' },
  { name: 'tuple', src: top('let v = add((1, 2@), 3)'), sig: 'add(<x>, y)' },
  { name: 'array literal', src: top('let v = add([1, 2, @], 3)'), sig: 'add(<x>, y)' },
  { name: 'record', src: top('let v = add(1, { a: 1, b: @ })'), sig: 'add(x, <y>)' },
  { name: 'after an operator word', src: top('let v = add(1, not (@))'), sig: 'add(x, <y>)' },
  { name: 'lambda', src: top('let v = Array.map(xs, fn(x) => x + @)'), sig: 'Array.map(arr, <f>)' },
  { name: 'lambda parameters', src: top('let v = Array.map(xs, fn(x@) => x)'), sig: 'Array.map(arr, <f>)' },
  { name: 'lambda block', src: top('let v = Array.map(xs, fn(x) { @ })'), sig: null },
  { name: 'call in a lambda block', src: top('let v = Array.map(xs, fn(x) { add(@) })'), sig: 'add(<x>, y)' },
  { name: 'pipe', src: top('let v = 1 |> add(@)'), sig: 'add(x, <y>)' },
  { name: 'pipe to a member', src: top('let v = xs |> Array.reduce(0, @)'), sig: 'Array.reduce(arr, z, <f>)' },
  { name: 'pipe on the next line', src: top('let v = xs\n  |> Array.map(@)'), sig: 'Array.map(arr, <f>)' },
  { name: 'pipe inside an argument', src: top('let v = add(1 |> add(2), @)'), sig: 'add(x, <y>)' },
  { name: 'pipe to a constructor', src: top('let v = 1 |> Maybe(UInt).Some(@)'), sig: 'Maybe(UInt).Some(UInt)' },
  { name: 'type argument after a pipe', src: top('let v = 1 |> Maybe(@).Some()'), sig: 'Maybe(<T>)' },
  { name: 'string argument', src: step('Alice publishes () { enforce(true, "a, (b@") }'), sig: 'enforce(c, <"msg">)', doc: /contract/ },
  { name: 'unterminated string', src: step('Alice publishes () { enforce(true, "a, (b@'), sig: 'enforce(c, <"msg">)' },
  { name: 'comment', src: top('let v = add(1, // then, @\n 2)'), sig: null },
  { name: 'after a comment', src: top('let v = add(1, // one, two (\n @2)'), sig: 'add(x, <y>)' },
  { name: 'function declaration', src: 'verum 0.1\nfn f(a: UInt, @) -> UInt = a', sig: null },
  { name: 'type constructor in a declaration', src: 'verum 0.1\nfn f(a: Array(UInt, @)) -> UInt = a', sig: 'Array(T, <n>)', doc: /arrays of/ },
  { name: 'constructor declaration', src: 'verum 0.1\ntype S = | A | B(@UInt)', sig: null },
  { name: 'call in a refinement', src: 'verum 0.1\nfn ok(n: UInt) -> Bool = n > 0\ntype S = { n: UInt | ok(@n) }', sig: 'ok(<n: UInt>) -> Bool' },
  { name: 'event declaration', src: 'verum 0.1\nprotocol main {\n  events E { paid(@Address) }\n}', sig: null },
  { name: 'field type', src: 'verum 0.1\nprotocol main {\n  api A { f: (UInt, @Bool) -> () }\n}', sig: null },
  { name: 'loop state', src: step('loop (i = 0, @j = 1) invariant true while true { }'), sig: null },
  { name: 'published names', src: step('Alice publishes (a, @b)'), sig: null },
  { name: 'transfer to a group', src: step('transfer (1 + @2) to (Alice)'), sig: null },
  { name: 'setOptions', src: 'verum 0.1\nprotocol main {\n  setOptions({ connectors: [@ETH] })\n}', sig: null },
  { name: 'unknown function', src: top('let v = add(1, nope(@))'), sig: null },
  { name: 'member of a value', src: top('let v = add(1, xs.map(@))'), sig: null },
  { name: 'result of a call', src: top('let v = add(1, 2)(@)'), sig: null },
  { name: 'value', src: 'verum 0.1\nlet a = 1\nlet v = a(@)', sig: null },
  { name: 'out of scope', src: 'verum 0.1\nfn f(g: (UInt) -> UInt) -> UInt = g(1)\nlet x = g(@)', sig: null },
  { name: 'function parameter', src: SRC.replace('{ STMT }', '= f(v, @)').replace('STEP', ''), sig: 'f(UInt, <Bool>) -> UInt' },
  { name: 'aliased function type', src: SRC.replace('{ STMT }', '= g(@)').replace('STEP', ''), sig: 'g(<UInt>) -> Bool' },
  { name: 'constructor', src: top('let v = Square(@)'), sig: 'Square(<UInt>)', doc: /`Shape`/ },
  { name: 'constructor pattern', src: top('let v = match s {\n  Square(@x) => x\n}'), sig: 'Square(<UInt>)' },
  { name: 'typed Either', src: top('let v = Either(UInt, Bytes(8)).Right(@)'), sig: 'Either(UInt, Bytes(8)).Right(<Bytes(8)>)' },
  { name: 'built-in', src: top('let v = fromSome(m, @)'), sig: 'fromSome(m, <d>)', doc: /`Maybe`/ },
  { name: 'built-in without parameters', src: step('Alice publishes () { transfer balance(@) to Alice }'), sig: 'balance()' },
  { name: 'any number of arguments', src: top('let v = digest(1, 2, 3, @)'), sig: 'digest(a, <b>)' },
  { name: 'overload', src: step('Alice publishes () { let m = Map.new(@) }'), sig: 'Map.new(<V>)', others: ['Map.new(K, V)'] },
  { name: 'overload with more parameters', src: step('Alice publishes () { let m = Map.new(UInt, @) }'), sig: 'Map.new(K, <V>)', others: ['Map.new(V)'] },
  { name: 'secret copies', src: step('unknowable(Bob, Alice(_a, @_b))'), sig: 'unknowable(P, <Q(x, y)>)' },
  { name: 'interact', src: step('at Alice { interact.accept(@) }'), sig: 'interact.accept(<UInt>) -> ()' },
  { name: 'interact of another participant', src: step('Bob.interact.accept(1, @)'), sig: 'interact.accept(UInt, <Bool>) -> ()' },
  { name: 'interact from an interface', src: step('at Alice { interact.random(@) }'), sig: 'interact.random() -> UInt' },
  { name: 'interact in each, different', src: step('each [Alice, Bob] { interact.accept(@) }'), sig: 'interact.accept(<UInt>) -> ()', others: ['interact.accept(UInt, Bool) -> ()'] },
  { name: 'interact in each, the same', src: step('each [Alice, Bob] { interact.tell(@) }'), sig: 'interact.tell(<Bytes(8)>, Bool) -> ()' },
  { name: 'interact value', src: step('at Alice { interact.wager(@) }'), sig: null },
  { name: 'logger', src: step('at Bob { interact.log(1, 2, @) }'), sig: 'interact.log(<...>) -> ()' },
  { name: 'API call', src: step('call Buyer.refund(amt, @) as k { k(true) }'), sig: 'Buyer.refund(UInt, <Maybe(Bool)>) -> Bool' },
  { name: 'API case', src: step('fork {\n    on api Buyer.refund(@) as k { k(true) }\n  }'), sig: 'Buyer.refund(<UInt>, Maybe(Bool)) -> Bool' },
  { name: 'API result', src: step('call Buyer.refund(a, m)\n    checking { check(a > 1, "x") }\n    paying a as k { k(@) }'), sig: 'k(<Bool>)', doc: /`Buyer\.refund`/ },
  { name: 'API result in a case', src: step('fork {\n    on api Buyer.stop() as k { k(@) }\n  }'), sig: 'k(<()>)' },
  { name: 'event', src: step('Alice publishes () { Log.paid(this, @) }'), sig: 'Log.paid(Address, <UInt>)' },
  { name: 'view function', src: step('Alice publishes () { let v = Info.of(@) }'), sig: 'Info.of(<Address>) -> UInt' },
  { name: 'module function', src: top('let v = U.helper(1, @)'), sig: 'U.helper(a: UInt, <b: Bool>) -> UInt', doc: /util\.verum/ },
  { name: 'module lambda', src: top('let v = U.twice(@)'), sig: 'U.twice(<n>)' },
  { name: 'module constructor', src: top('let v = U.Mix(@)'), sig: 'U.Mix(<UInt>)', doc: /`Color`/ },
  { name: 'private module function', src: top('let v = U.hidden(@)'), sig: null },
  { name: 'imported function', src: top('let v = helper(@)'), sig: 'helper(<a: UInt>, b: Bool) -> UInt', doc: /util\.verum/ },
  { name: 'imported constructor', src: top('let v = Mix(@)'), sig: 'Mix(<UInt>)' },
  { name: 'imported from .rsh', src: top('let v = triple(1, @)'), sig: 'triple(x, <n>)', doc: /lib\.rsh/ },
  { name: 'imported .rsh function', src: top('let v = quad(@)'), sig: 'quad(<y>)' },
  { name: 'imported .rsh value', src: top('let v = n(@)'), sig: null },
  { name: 'member named like an object\'s', src: 'verum 0.1\nlet v = Array.toString(@)', sig: null },
  { name: 'name like an object\'s', src: 'verum 0.1\nlet v = toString(@)', sig: null },
  { name: 'type named like an object\'s', src: 'verum 0.1\nfn f(a: constructor(@)) -> UInt = 1', sig: null },
  { name: 'CRLF line endings', src: 'verum 0.1\r\nfn f(a: UInt,\r\n  b: UInt) -> UInt = a\r\nlet b = f(1,\r\n  @)', sig: 'f(a: UInt, <b: UInt>) -> UInt' },
  { name: 'not UTF-8 width', src: 'verum 0.1\nfn f(a: UInt, b: UInt) -> UInt = a\nlet s = "\u{1F600}"\nlet b = f(1, @)', sig: 'f(a: UInt, <b: UInt>) -> UInt' },
  { name: 'empty file', src: '@', sig: null },
];

const readImport = (p: string): string | undefined => IMPORTS[p];
let bad = 0;
for (const c of cases) {
  const at = c.src.indexOf('@');
  const h = verumSignatureHelp(c.src.slice(0, at) + c.src.slice(at + 1), at, { readImport, test: c.test });
  const problems: string[] = [];
  if (at < 0) { problems.push('has no cursor'); }
  const s = h?.signatures[h.activeSignature];
  const p = h && s?.parameters[h.activeParameter];
  const got = s === undefined ? null : p ? `${s.label.slice(0, p[0])}<${s.label.slice(p[0], p[1])}>${s.label.slice(p[1])}` : s.label;
  if (got !== c.sig) { problems.push(`shows ${got}, expected ${c.sig}`); }
  const others = (h?.signatures || []).filter(x => x !== s).map(x => x.label);
  if (others.join('\n') !== (c.others || []).join('\n')) { problems.push(`also shows ${JSON.stringify(others)}`); }
  if (c.doc !== undefined && !c.doc.test(s?.documentation || '')) { problems.push(`says ${JSON.stringify(s?.documentation)}`); }
  if (problems.length > 0) {
    bad++;
    console.log(`FAIL ${c.name}: ${problems.join('; ')}`);
  }
}
console.log(`${cases.length - bad} of ${cases.length} signature help cases pass`);

const functions = BUILTINS.filter(b => b.kind === 'function').map(b => b.name);
for (const ns of Object.keys(MEMBER_SIGNATURES)) {
  for (const f of BUILTIN_MEMBERS[ns]) { if (f !== 'empty') { functions.push(`${ns}.${f}`); } }
  for (const f of Object.keys(MEMBER_SIGNATURES[ns])) {
    if (BUILTIN_MEMBERS[ns].indexOf(f) < 0) { bad++; console.log(`FAIL ${ns}.${f} has a signature but completion does not offer it`); }
  }
}
for (const f of functions) {
  const src = `verum 0.1\nlet v = ${f}()`;
  if (verumSignatureHelp(src, src.length - 1) === undefined) { bad++; console.log(`FAIL no signature for the built-in ${f}`); }
}

for (const b of TEST_BUILTINS.filter(x => x.kind === 'function')) {
  const src = `verum 0.1\nlet v = ${b.name}()`;
  if (verumSignatureHelp(src, src.length - 1, { test: true }) === undefined) { bad++; console.log(`FAIL no signature for ${b.name} in a test`); }
}

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
let positions = 0;
let shown = 0;
let calls = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const name = path.relative(root, p);
  const read = (f: string): string | undefined => {
    try { return fs.readFileSync(path.join(path.dirname(p), f), 'utf-8'); } catch (e) { return undefined; }
  };
  const a = new Analysis(src, -1);
  let at = 0;
  try {
    for (const t of a.T) {
      at = t.end;
      positions++;
      if (verumSignatureHelp(src, at, { readImport: read, test: isTestFile(p) }) !== undefined) { shown++; }
      verumSignatureHelp(src.slice(0, at), at, { readImport: read, test: isTestFile(p) });
    }
  } catch (e) {
    bad++;
    console.log(`FAIL (throws) ${name} at offset ${at}: ${e}`);
    continue;
  }
  // The rejected programs (hs/t/n) can call a function wrongly.
  if (name.startsWith(path.join('hs', 't', 'n'))) { continue; }
  const fns = new Set(a.bindings.filter(b => b.what === 'function' && (b.detail || '').startsWith('fn ')).map(b => b.name));
  a.T.forEach((t, i) => {
    if (!fns.has(t.text) || a.text(i + 1) !== '(' || a.text(i - 1) === 'fn' || a.text(i - 1) === '.') { return; }
    const c = a.close(i + 1);
    const h = verumSignatureHelp(src, a.T[c].start, { readImport: read, test: isTestFile(p) });
    calls++;
    const n = h?.signatures[0].parameters.length;
    // At the end of the last argument, the last parameter is active.
    if (h === undefined || !h.signatures[0].label.startsWith(`${t.text}(`) || (n === 0 ? c !== i + 2 : h.activeParameter + 1 !== n)) {
      bad++;
      console.log(`FAIL ${name}: the call ${src.slice(t.start, a.T[c].end)} shows ${JSON.stringify(h)}`);
    }
  });
}
console.log(`${positions} positions in ${corpus.length} corpus files without an exception, ${shown} with a signature; ${calls} calls to declared functions match their signatures`);
process.exit(bad === 0 ? 0 : 1);
