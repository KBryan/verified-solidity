// Check the editor's completion for Verum (./completion):
//   1. each case below offers the labels it must and none it must not;
//   2. no cursor position in the .verum corpus makes it throw.
//
// usage: node out/verum/checkCompletion.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { isTestFile, TEST_BUILTINS, verumCompletions } from './completion';

const root = process.argv[2];

// `@` marks the cursor (Verum has no `@`).
interface Case { name: string; src: string; has?: string[]; not?: string[]; none?: boolean; snippets?: boolean; test?: boolean; imports?: { [p: string]: string } }

const PROGRAM = `verum 0.1
import "util.verum" as U
type Shape =
  | Circle { r: UInt }
  | Square(UInt)
  | Empty
interface Party { name: Bytes(8) }
fn area(s: Shape) -> UInt =
  match s {
    Circle { r } => 3 * r * r
    Square(side) => side * side
    Empty => 0
  }
protocol main {
  setOptions({ connectors: [ETH] })
  participant Alice { ..Party, ..hasRandom, wager: UInt, deadline: UInt }
  participant Bob { acceptWager: (UInt) -> () }
  api Buyer by anyone { deposit: () -> (), refund: (UInt) -> Bool }
  view Info { price: UInt }
  events Log { paid(Address, UInt), closed() }
`;

const cases: Case[] = [
  { name: 'empty file', src: '@', has: ['verum'], not: ['protocol'] },
  { name: 'version number', src: 'verum @', none: true },
  { name: 'top level', src: 'verum 0.1\n@', has: ['protocol', 'fn', 'type', 'import', 'let', 'pub', 'interface', 'assert'], not: ['at', 'publishes', 'interact'] },
  { name: 'top level, typing', src: 'verum 0.1\npro@', has: ['protocol'] },
  { name: 'top level of a test', test: true, src: 'verum 0.1\n@', has: ['import', 'let', 'fn'], not: ['protocol', 'type', 'interface', 'pub', 'reveal'] },
  { name: 'top level of a test, snippets', test: true, snippets: true, src: 'verum 0.1\n@', has: ['fn'], not: ['protocol', 'type', 'interface'] },
  { name: 'body of a test', test: true, src: 'verum 0.1\nlet owner = account("owner")\nfn test_a() {\n  @\n}', has: ['owner', 'deploy', 'send', 'publish', 'timeout', 'refused', 'expect', 'balance', 'now', 'wait', 'waitSecs', 'let', 'if'], not: ['reveal', 'check', 'assert', 'match'] },
  { name: 'type in a test', test: true, src: 'verum 0.1\nfn f(app: @', has: ['App', 'UInt', 'Address'], not: ['Maybe', 'Token'] },
  { name: 'body of a program function', src: 'verum 0.1\nfn f() {\n  @\n}', has: ['check', 'match'], not: ['send', 'refused', 'expect'] },
  { name: 'after pub', src: 'verum 0.1\npub @', not: ['protocol'] },
  { name: 'comment', src: 'verum 0.1\n// at @', none: true },
  { name: 'string', src: 'verum 0.1\nlet s = "ab @', none: true },
  { name: 'after a string with //', src: 'verum 0.1\nlet s = "a//b"\n@', has: ['protocol'] },
  { name: 'new name after let', src: 'verum 0.1\nlet @', none: true },
  { name: 'new name after fn', src: 'verum 0.1\nfn @', none: true },
  { name: 'parameter names', src: 'verum 0.1\nfn f(@', none: true },
  { name: 'parameter type', src: 'verum 0.1\ntype Amount = UInt\nfn f(a: @', has: ['UInt', 'Bool', 'Address', 'Amount', 'Maybe'], not: ['reveal', 'protocol'] },
  { name: 'second parameter type', src: 'verum 0.1\nfn f(a: UInt, b: @', has: ['UInt'], not: ['a'] },
  { name: 'result type', src: 'verum 0.1\nfn f(a: UInt) -> @', has: ['UInt', 'Bool'], not: ['a'] },
  { name: 'type argument', src: 'verum 0.1\nfn f(a: Maybe(@', has: ['UInt'] },
  { name: 'alias type', src: 'verum 0.1\ntype T = @', has: ['UInt'] },
  { name: 'new constructor', src: 'verum 0.1\ntype T = | A | @', none: true },
  { name: 'module type', src: PROGRAM + '}\nfn g(x: @', has: ['Shape', 'U', 'UInt'] },
  { name: 'parameters in body', src: 'verum 0.1\nfn f(alpha: UInt, beta: UInt) -> UInt = alpha + @', has: ['alpha', 'beta', 'f'], not: ['interact', 'protocol'] },
  { name: 'parameters out of scope', src: 'verum 0.1\nfn f(alpha: UInt) -> UInt = alpha\nlet x = @', has: ['f'], not: ['alpha'] },
  { name: 'block parameters out of scope', src: 'verum 0.1\nfn f(alpha: UInt) -> UInt {\n  let inner = alpha\n  inner\n}\nlet x = @', has: ['f'], not: ['alpha', 'inner'] },
  { name: 'block parameters in scope', src: 'verum 0.1\nfn f(alpha: UInt) -> UInt {\n  let inner = alpha\n  @\n}', has: ['alpha', 'inner', 'let', 'match'] },
  { name: 'lambda parameter', src: 'verum 0.1\nlet g = fn(zeta) => zeta + @', has: ['zeta'] },
  { name: 'lambda parameter out of scope', src: 'verum 0.1\nlet g = array(UInt, [1]).map(fn(zeta) => zeta, @', not: ['zeta'] },
  { name: 'built-in, typing', src: 'verum 0.1\ntype Positive = { v: UInt | v > 0 }\nlet y = i@', has: ['is', 'isSome'] },
  { name: 'later names are not offered', src: 'verum 0.1\nlet a = @\nlet later = 1', not: ['later'] },
  { name: 'tuple and record patterns', src: 'verum 0.1\nlet (isHand, ROCK) = makeEnum(1)\nlet { px, py } = { px: 1, py: 2 }\nlet z = @', has: ['isHand', 'ROCK', 'px', 'py', 'makeEnum'] },
  { name: 'constructors in expressions', src: PROGRAM + '}\nlet s = @', has: ['Circle', 'Square', 'Empty', 'area'] },
  { name: 'arm pattern', src: PROGRAM.replace('    Empty => 0\n', '    @\n'), has: ['Circle', 'Empty', '_', 'Some'], not: ['area', 'reveal', 'let'] },
  { name: 'arm pattern, typing', src: PROGRAM.replace('    Empty => 0\n', '    Em@\n'), has: ['Empty'] },
  { name: 'arm binding in body', src: PROGRAM.replace('3 * r * r', '3 * r * @'), has: ['r', 's'], not: ['side'] },
  { name: 'arm binding in its own arm only', src: PROGRAM.replace('side * side', 'side * @'), has: ['side'], not: ['r'] },
  { name: 'protocol declarations', src: PROGRAM.replace('  setOptions', '  @\n  setOptions'), has: ['participant', 'api', 'view', 'events', 'setOptions', 'at'] },
  { name: 'interface spread', src: 'verum 0.1\ninterface Party { name: UInt }\nprotocol main {\n  participant A { ..@ }', has: ['Party', 'hasRandom'], not: ['UInt'] },
  { name: 'field name', src: 'verum 0.1\nprotocol main {\n  participant A { @ }', none: true },
  { name: 'field type', src: 'verum 0.1\nprotocol main {\n  participant A { w: @ }', has: ['UInt', 'Bool'] },
  { name: 'function field type', src: 'verum 0.1\nprotocol main {\n  participant A { f: (@', has: ['UInt'] },
  { name: 'event argument type', src: 'verum 0.1\nprotocol main {\n  events E { paid(@', has: ['Address', 'UInt'] },
  { name: 'steps', src: PROGRAM + '  @', has: ['at', 'each', 'call', 'fork', 'Alice', 'Bob', 'Info', 'Log', 'unknowable'], not: ['interact', 'reveal'] },
  { name: 'at a participant', src: PROGRAM + '  at @', has: ['Alice', 'Bob'], not: ['Buyer', 'Info', 'area'] },
  { name: 'each participant', src: PROGRAM + '  each [Alice, @', has: ['Bob'], not: ['Buyer'] },
  { name: 'local block', src: PROGRAM + '  at Alice {\n    @\n  }', has: ['interact', 'reveal', 'let', 'check', 'makeCommitment'], not: ['balance', 'enforce', 'remote', 'transfer'] },
  { name: 'interact members', src: PROGRAM + '  at Alice { let w = interact.@ }', has: ['wager', 'deadline', 'name', 'random'], not: ['acceptWager'] },
  { name: 'interact members of another participant', src: PROGRAM + '  at Bob { interact.@ }', has: ['acceptWager'], not: ['wager'] },
  { name: 'interact members through a participant', src: PROGRAM + '  Bob.interact.@', has: ['acceptWager'], not: ['wager'] },
  { name: 'participant members', src: PROGRAM + '  Bob.@', has: ['interact'], not: ['acceptWager'] },
  { name: 'interact members of an unknown name', src: PROGRAM + '  x.interact.@', none: true },
  { name: 'interact members in each', src: PROGRAM + '  each [Alice, Bob] { interact.@ }', has: ['acceptWager', 'wager'] },
  { name: 'secrets in local code only', src: PROGRAM + '  at Alice { let _salt = 1 }\n  at Alice { let x = @ }', has: ['_salt'] },
  { name: 'secrets not in consensus', src: PROGRAM + '  at Alice { let _salt = 1; let w = reveal(1) }\n  Alice publishes w {\n    @\n  }', has: ['w'], not: ['_salt'] },
  { name: 'publish clauses', src: PROGRAM + '  at Alice { let w = reveal(interact.wager) }\n  Alice publishes w @', has: ['checking', 'paying', 'within', 'and'], not: ['allowing', 'publishes', 'reveal'] },
  { name: 'clauses after paying', src: PROGRAM + '  at Alice { let w = reveal(interact.wager) }\n  Alice publishes w paying w @', has: ['within'], not: ['checking', 'paying'] },
  { name: 'clause on the next line', src: PROGRAM + '  at Alice { let w = reveal(interact.wager) }\n  Alice publishes w\n    @', has: ['checking', 'paying', 'within'] },
  { name: 'participant step', src: PROGRAM + '  Alice @', has: ['publishes', 'pays'] },
  { name: 'checking block', src: PROGRAM + '  at Alice { let w = reveal(interact.wager) }\n  Alice publishes w checking { @ }', has: ['check', 'w'] },
  { name: 'consensus block', src: PROGRAM + '  at Alice { let w = reveal(interact.wager) }\n  Alice publishes w {\n    @\n  }', has: ['transfer', 'loop', 'reduce', 'balance', 'enforce', 'remote', 'Info', 'w', 'next'], not: ['interact', 'reveal'] },
  { name: 'transfer to', src: PROGRAM + '  Alice publishes () {\n    transfer balance() @', has: ['to'] },
  { name: 'transfer recipient', src: PROGRAM + '  Alice publishes () {\n    transfer balance() to @', has: ['Alice', 'Bob'] },
  { name: 'view members', src: PROGRAM + '  Alice publishes () {\n    Info.@', has: ['price'] },
  { name: 'event members', src: PROGRAM + '  Alice publishes () {\n    Log.@', has: ['paid', 'closed'] },
  { name: 'after the name of an API', src: 'verum 0.1\nprotocol main {\n  participant A { }\n  api B @', has: ['by'], not: ['A', 'allowing', 'checking'] },
  { name: 'who may call an API', src: 'verum 0.1\nprotocol main {\n  participant A { }\n  api B by @', has: ['A', 'anyone', 'rule'], not: ['by', 'let', 'UInt'] },
  { name: 'types in an API declared by', src: 'verum 0.1\nprotocol main {\n  participant A { }\n  api B by A { f: (@', has: ['UInt', 'Address'], not: ['A'] },
  { name: 'members of an API declared by', src: 'verum 0.1\nprotocol main {\n  participant A { }\n  api B by A { f: () -> () }\n  A publishes ()\n  call B.@', has: ['f'] },
  { name: 'members with a name in the ABI', src: 'verum 0.1\nprotocol main {\n  participant A { }\n  api B by A { f as "g": () -> () }\n  A publishes ()\n  call B.@', has: ['f'], not: ['g', 'as'] },
  { name: 'call an API', src: PROGRAM + '  call @', has: ['Buyer'], not: ['Alice'] },
  { name: 'API members', src: PROGRAM + '  call Buyer.@', has: ['deposit', 'refund'] },
  { name: 'API arguments', src: PROGRAM + '  call Buyer.refund(@', none: true },
  { name: 'call clauses', src: PROGRAM + '  call Buyer.refund(amt) @', has: ['allowing', 'checking', 'paying', 'as'], not: ['within'] },
  { name: 'clauses after allowing', src: PROGRAM + '  call Buyer.refund(amt) allowing this == Alice @', has: ['checking', 'paying', 'as'], not: ['allowing', 'within'] },
  { name: 'API arguments in a clause', src: PROGRAM + '  call Buyer.refund(amt) paying @ as k { k(true) }', has: ['amt'], not: ['k'] },
  { name: 'API arguments in checking', src: PROGRAM + '  call Buyer.refund(amt) checking { check(@) } as k { k(true) }', has: ['amt'], not: ['k'] },
  { name: 'API arguments after the call', src: PROGRAM + '  call Buyer.refund(amt) paying amt as k { let kept = 1 }\n  Alice publishes () {\n    @', has: ['kept'] },
  { name: 'tuple arm pattern', src: 'verum 0.1\nfn f(p: (Maybe(UInt), UInt)) -> UInt =\n  match p {\n    (Some(x), y) => @\n    _ => 0\n  }', has: ['x', 'y'] },
  { name: 'tuple arm pattern in its own arm only', src: 'verum 0.1\nfn f(p: (Maybe(UInt), UInt)) -> UInt =\n  match p {\n    (Some(x), y) => x\n    _ => @\n  }', has: ['p'], not: ['x', 'y'] },
  { name: 'call result name', src: PROGRAM + '  call Buyer.refund(amt) as @', none: true },
  { name: 'call block', src: PROGRAM + '  call Buyer.refund(amt) as k {\n    @\n  }', has: ['amt', 'k', 'transfer'] },
  { name: 'loop clauses', src: PROGRAM + '  Alice publishes () {\n    loop (i = 0) @', has: ['invariant', 'while'] },
  { name: 'loop state', src: PROGRAM + '  Alice publishes () {\n    loop (count = 0) invariant @', has: ['count', 'balance'] },
  { name: 'loop state names', src: PROGRAM + '  Alice publishes () {\n    loop (@', none: true },
  { name: 'reduce cases', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      @\n    }', has: ['on', 'within'], not: ['transfer', 'Alice'] },
  { name: 'case participant', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on @', has: ['Alice', 'Bob', 'api'] },
  { name: 'case API', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on api @', has: ['Buyer'], not: ['Alice'] },
  { name: 'case clauses', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on Alice publishes () @', has: ['when', 'paying'] },
  { name: 'case local block', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on Bob { interact.@', has: ['acceptWager'], not: ['wager'] },
  { name: 'API case block', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on api Buyer.refund(amt) as k {\n        @', has: ['amt', 'k', 'open', 'next'] },
  { name: 'reduce cases after an invariant with a message', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true)\n      invariant balance() == 0, "empty"\n      invariant open or not open\n      while open {\n      @\n    }', has: ['on', 'within'], not: ['transfer', 'Alice'] },
  { name: 'loop body after an invariant with a message', src: PROGRAM + '  Alice publishes () {\n    loop (open = true) invariant balance() == 0, "empty" while open {\n      @\n    }', has: ['transfer', 'next'], not: ['on'] },
  { name: 'case local names in its block', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on Bob { let bid = 1 } publishes bid when bid > 0 paying @', has: ['bid'] },
  { name: 'case local names are scoped', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on Bob { let bid = 1 } publishes bid { next open }\n      on Alice publishes () {\n        @', has: ['open'], not: ['bid'] },
  { name: 'API case arguments are scoped', src: PROGRAM + '  Alice publishes () {\n    reduce (open = true) invariant balance() == 0 while open {\n      on api Buyer.refund(amt) as k { k(true); next (open) }\n      on Alice publishes () {\n        @', has: ['open'], not: ['amt', 'k'] },
  { name: 'fork cases', src: PROGRAM + '  fork {\n    @\n  }', has: ['on', 'within'] },
  { name: 'timeout block', src: PROGRAM + '  Alice publishes () within absoluteTime(1) else {\n    @\n  }', has: ['at', 'Alice'] },
  { name: 'within argument', src: PROGRAM + '  Alice publishes () within @', has: ['absoluteTime'] },
  { name: 'if in consensus', src: PROGRAM + '  Alice publishes () {\n    if true {\n      @\n    }', has: ['transfer', 'balance'] },
  { name: 'if names are scoped', src: PROGRAM + '  Alice publishes () {\n    if true { let hidden = 1 }\n    @', not: ['hidden'] },
  { name: 'phases are not scopes', src: PROGRAM + '  at Alice { let shown = reveal(1) }\n  Alice publishes shown {\n    @', has: ['shown'] },
  { name: 'else', src: 'verum 0.1\nlet x = if true { 1 } @', has: ['else'] },
  { name: 'Array members', src: 'verum 0.1\nlet x = Array.@', has: ['map', 'iota', 'sum', 'reduce'] },
  { name: 'UInt members', src: 'verum 0.1\nlet x = UInt.@', has: ['max'] },
  { name: 'Maybe members', src: 'verum 0.1\nlet x = Maybe(UInt).@', has: ['Some', 'None'] },
  { name: 'unknown members', src: 'verum 0.1\nlet x = 1\nlet y = x.@', none: true },
  { name: 'module members', src: PROGRAM + '}\nlet v = U.@', has: ['helper', 'Color', 'Red'], not: ['hidden'], imports: { 'util.verum': 'verum 0.1\npub fn helper(a: UInt) -> UInt = a\nfn hidden() = 1\npub type Color = | Red | Blue\n' } },
  { name: 'rsh module members', src: 'verum 0.1\nimport "lib.rsh" as L\nlet v = L.@', has: ['triple'], imports: { 'lib.rsh': "'reach 0.1';\nexport const triple = (x) => 3 * x;\n" } },
  { name: 'imported names', src: 'verum 0.1\nimport "lib.rsh" (triple, double)\nlet v = @', has: ['triple', 'double'] },
  { name: 'after an operand', src: 'verum 0.1\nlet a = 1\nlet b = a @', has: ['and', 'or'], not: ['a', 'protocol'] },
  { name: 'after an operator', src: 'verum 0.1\nlet a = 1\nlet b = a + @', has: ['a'], not: ['and'] },
  { name: 'snippets', src: 'verum 0.1\n@', snippets: true, has: ['protocol'] },
  { name: 'no snippets', src: 'verum 0.1\n@', not: [] },
  { name: 'CRLF line endings', src: 'verum 0.1\r\nfn f(alpha: UInt) -> UInt = alpha\r\nlet b = @', has: ['f'], not: ['alpha'] },
];

let bad = 0;
for (const c of cases) {
  const at = c.src.indexOf('@');
  const src = c.src.slice(0, at) + c.src.slice(at + 1);
  const items = verumCompletions(src, at, {
    snippets: c.snippets === true,
    test: c.test,
    readImport: p => c.imports ? c.imports[p] : undefined,
  });
  const labels = new Set(items.map(i => i.label));
  const problems: string[] = [];
  if (c.none && items.length > 0) { problems.push(`offers ${items.length} items, expected none: ${[...labels].slice(0, 8).join(', ')}`); }
  for (const l of c.has || []) { if (!labels.has(l)) { problems.push(`does not offer ${l}`); } }
  for (const l of c.not || []) { if (labels.has(l)) { problems.push(`offers ${l}`); } }
  if (c.snippets && !items.some(i => i.kind === 'snippet')) { problems.push('offers no snippet'); }
  if (!c.snippets && items.some(i => i.kind === 'snippet')) { problems.push('offers a snippet without snippet support'); }
  if (problems.length > 0) {
    bad++;
    console.log(`FAIL ${c.name}: ${problems.join('; ')}`);
  }
}
console.log(`${cases.length - bad} of ${cases.length} completion cases pass`);

// The compiler decides what a test can use. `App` is a type.
const translate = fs.readFileSync(path.join(root, 'hs/src/Reach/VerumTest/Translate.hs'), 'utf-8');
const listed = /^builtins = \[(.*)\]$/m.exec(translate);
const theirs = (listed === null ? [] : listed[1].split(',').map(x => x.trim().replace(/"/g, ''))).filter(x => x !== 'App').sort().join(' ');
const ours = TEST_BUILTINS.map(b => b.name).sort().join(' ');
if (ours !== theirs) { bad++; console.log(`FAIL the compiler gives tests ${theirs || 'nothing that can be read'}, and the editor ${ours}`); }

// Robustness: completion at every token boundary of every corpus file, and
// in every line prefix of it (the states an editor sees while typing),
// must not throw.
function verumFiles(dir: string): string[] {
  if (!fs.existsSync(dir)) { return []; }
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
let positions = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const offsets = new Set<number>();
  const boundary = /\b|(?=[^\w\s])|$/gm;
  for (let m = boundary.exec(src); m !== null && m.index <= src.length; m = boundary.exec(src)) {
    offsets.add(m.index);
    if (m.index === src.length) { break; }
    if (m[0] === '') { boundary.lastIndex++; }
  }
  const lines = src.split('\n');
  for (const off of offsets) {
    positions++;
    try {
      verumCompletions(src, off, { snippets: true, test: isTestFile(p) });
    } catch (e) {
      bad++;
      console.log(`FAIL (throws) ${path.relative(root, p)} at offset ${off}: ${e}`);
      break;
    }
  }
  // Each line prefix, completed at its end.
  let prefix = '';
  for (const l of lines) {
    prefix += l;
    positions++;
    try {
      verumCompletions(prefix, prefix.length, { snippets: true, test: isTestFile(p) });
    } catch (e) {
      bad++;
      console.log(`FAIL (throws) ${path.relative(root, p)} on a prefix of ${prefix.length} characters: ${e}`);
      break;
    }
    prefix += '\n';
  }
}
console.log(`${positions} cursor positions in ${corpus.length} corpus files completed without an exception`);
process.exit(bad === 0 ? 0 : 1);
