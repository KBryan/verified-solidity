// Code completion for Verum (.verum), as you type and without the compiler.
//
// It reads the tokens of the whole document (the lexer generated from
// hs/grammar/Verum.g4, behind the layout rule in ./syntax), not a parse
// tree: a document being edited is mostly not a valid program, and the
// tokens still say where the cursor is. From them it works out
//   * what kind of block the cursor is in (top level, protocol, consensus,
//     local `at` code, the cases of a `fork` or `reduce`, a `match`, a
//     declaration's fields);
//   * whether the cursor starts an item, follows `.`, `..` or a keyword that
//     takes a particular name (`at` a participant, `call` an API), is where
//     a type is written, or follows a complete operand (where only clause
//     keywords and operators can come);
//   * which names are in scope there: `let`, `fn`, parameters, `match` arm
//     bindings, `loop` and `reduce` state, API arguments, imports and the
//     protocol's declarations, following the guide's scoping (consensus and
//     `at` blocks are phases, not scopes).
//
// It is a heuristic: it never refuses anything, and offering a name the
// compiler would reject (a name used before a later scope rule hides it) is
// harmless. The compiler and the editor parser (./syntax) report errors.

import { CharStream, Token } from 'antlr4';
import VerumLexer from './gen/VerumLexer';
import { layout } from './syntax';

export type CompletionKind =
  | 'keyword' | 'snippet' | 'function' | 'value' | 'type' | 'constructor'
  | 'module' | 'field' | 'participant' | 'interface' | 'event';

// A range of the source, in UTF-16 code units, as LSP offsets.
export interface Span { start: number; end: number }

export interface VerumCompletion {
  label: string;
  kind: CompletionKind;
  detail?: string;
  documentation?: string;
  // For a module's export: its name, in the module's source.
  at?: Span;
  // For kind 'snippet': the text to insert, in LSP snippet syntax.
  insertText?: string;
}

export interface CompletionOptions {
  // Whether the client accepts snippets (LSP snippetSupport).
  snippets?: boolean;
  // The text of an imported file, by the path written in the import, or
  // undefined when it cannot be read. Used for `M.` after `import "f" as M`.
  readImport?: (path: string) => string | undefined;
  // Whether this is a file of tests (isTestFile), which `verumc --test` runs.
  test?: boolean;
}

// Tests have functions of their own, and few of a program's.
export const isTestFile = (path: string): boolean => path.toLowerCase().endsWith('.test.verum');

// ---------------------------------------------------------------- tokens

export type TokKind = 'word' | 'string' | 'number' | 'nl' | 'sym';

export interface Tok {
  text: string;
  kind: TokKind;
  start: number;   // offset in UTF-16 code units, as LSP offsets
  end: number;     // exclusive
}

const WORD = /^[A-Za-z_][A-Za-z0-9_]*$/;

export function lex(src: string): Tok[] {
  // Without decoding to code points, offsets count UTF-16 code units.
  const lexer = new VerumLexer(new CharStream(src, false));
  lexer.removeErrorListeners();
  const toks: Token[] = [];
  for (let t = lexer.nextToken(); ; t = lexer.nextToken()) {
    if (t.channel === Token.DEFAULT_CHANNEL) { toks.push(t); }
    if (t.type === Token.EOF) { break; }
  }
  return layout(toks).filter(t => t.type !== Token.EOF).map(t => ({
    text: t.text,
    kind: t.type === VerumLexer.STRING ? 'string'
      : t.type === VerumLexer.NL ? 'nl'
      : t.type === VerumLexer.NUMBER || t.type === VerumLexer.VERSION || t.type === VerumLexer.BADNUMBER ? 'number'
      : WORD.test(t.text) ? 'word'
      : 'sym',
    start: t.start,
    end: t.stop + 1,
  }));
}

// Keywords that are never names (Verum.g4's literals outside `ident`).
export const RESERVED = new Set([
  'verum', 'import', 'pub', 'let', 'fn', 'type', 'interface', 'protocol',
  'participant', 'api', 'publishes', 'pays', 'loop', 'reduce', 'next',
  'transfer', 'if', 'else', 'match', 'and', 'or', 'not', 'true', 'false',
  'fork',
]);
// Contextual keywords that, before the cursor, almost always act as
// keywords and expect something after them.
const EXPECTING = new Set([
  'as', 'at', 'each', 'call', 'on', 'to', 'allowing', 'checking', 'paying', 'within',
  'invariant', 'while', 'delete', 'when', 'then',
]);

const span = (t: Tok): Span => ({ start: t.start, end: t.end });
export const isName = (t: Tok | undefined): boolean => t !== undefined && t.kind === 'word' && !RESERVED.has(t.text);
export const isSep = (t: Tok | undefined): boolean => t === undefined || t.kind === 'nl' || t.text === ';';
// Whether token k is the `by` of `api A by P`, and not a name.
export const isApiBy = (T: Tok[], k: number): boolean =>
  T[k]?.text === 'by' && isName(T[k - 1]) && T[k - 2]?.text === 'api' && T[k - 3]?.text !== 'on';
export const OPEN = new Set(['(', '[', '{']);
export const CLOSE = new Set([')', ']', '}']);

// The comment or unterminated string that `line`, the text from the start of
// a line to the cursor, ends in (strings never span lines), if any.
export function commentOrString(line: string): { kind: 'comment' | 'string'; start: number } | undefined {
  let str = -1;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (str >= 0) {
      if (c === '\\') { i++; } else if (c === '"') { str = -1; }
    } else if (c === '"') {
      str = i;
    } else if (c === '/' && line[i + 1] === '/') {
      return { kind: 'comment', start: i };
    }
  }
  return str >= 0 ? { kind: 'string', start: str } : undefined;
}

// ------------------------------------------------------------- built-ins

export type Where = 'any' | 'local' | 'consensus';

export interface Builtin { name: string; kind: CompletionKind; where: Where; detail: string; doc: string }

export const BUILTINS: Builtin[] = [
  { name: 'reveal', kind: 'function', where: 'local', detail: 'reveal(e)', doc: 'Makes a private value public (Reach\'s `declassify`).' },
  { name: 'check', kind: 'function', where: 'any', detail: 'check(c, "msg")', doc: 'In an `at` block, enforced by the honest participant\'s frontend; in `checking`, enforced by the contract and assumed of an honest publisher.' },
  { name: 'enforce', kind: 'function', where: 'consensus', detail: 'enforce(c, "msg")', doc: 'A condition checked by the contract when it runs.' },
  { name: 'assert', kind: 'function', where: 'any', detail: 'assert(c)', doc: 'A claim the verifier must prove.' },
  { name: 'interact', kind: 'value', where: 'local', detail: 'interact', doc: 'The participant\'s frontend: its interface\'s values and functions.' },
  { name: 'this', kind: 'value', where: 'any', detail: 'this: Address', doc: 'The participant running the code, or the caller in a consensus block.' },
  { name: 'balance', kind: 'function', where: 'consensus', detail: 'balance()', doc: 'The contract\'s balance.' },
  { name: 'thisConsensusTime', kind: 'function', where: 'consensus', detail: 'thisConsensusTime()', doc: 'The time of this consensus step.' },
  { name: 'thisConsensusSecs', kind: 'function', where: 'consensus', detail: 'thisConsensusSecs()', doc: 'The timestamp of this consensus step, in seconds.' },
  { name: 'lastConsensusTime', kind: 'function', where: 'any', detail: 'lastConsensusTime()', doc: 'The time of the step before this one. Not in the first step, nor in the invariant of a `loop` or `reduce` in it.' },
  { name: 'lastConsensusSecs', kind: 'function', where: 'any', detail: 'lastConsensusSecs()', doc: 'The timestamp of the step before this one, in seconds. Not in the first step, nor in the invariant of a `loop` or `reduce` in it.' },
  { name: 'absoluteTime', kind: 'function', where: 'any', detail: 'absoluteTime(t)', doc: 'A time limit at time `t`, for `within`.' },
  { name: 'absoluteSecs', kind: 'function', where: 'any', detail: 'absoluteSecs(t)', doc: 'A time limit at timestamp `t`, for `within`.' },
  { name: 'relativeTime', kind: 'function', where: 'any', detail: 'relativeTime(n)', doc: 'A time limit `n` blocks after the last step, for `within`. Away from the start of a program it may not verify: use `absoluteTime` with a deadline that you checked.' },
  { name: 'relativeSecs', kind: 'function', where: 'any', detail: 'relativeSecs(n)', doc: 'A time limit `n` seconds after the last step, for `within`. Away from the start of a program it may not verify: use `absoluteSecs` with a deadline that you checked.' },
  { name: 'closeTo', kind: 'function', where: 'any', detail: 'closeTo(P, f)', doc: 'Ends the program: any participant can publish, `P` receives the balance, and `f` runs.' },
  { name: 'makeCommitment', kind: 'function', where: 'local', detail: 'makeCommitment(interact, x)', doc: 'A commitment to `x` and a random salt. Needs `..hasRandom` in the interface.' },
  { name: 'checkCommitment', kind: 'function', where: 'consensus', detail: 'checkCommitment(c, salt, x)', doc: 'Checks that `salt` and `x` match the commitment `c`.' },
  { name: 'remote', kind: 'function', where: 'consensus', detail: 'remote(c, I)', doc: 'The contract at `c`, with the functions of the interface `I`. The verifier knows nothing about its answers, so `enforce` what you rely on.' },
  { name: 'makeEnum', kind: 'function', where: 'any', detail: 'makeEnum(n)', doc: 'A predicate and `n` distinct values: `let (isHand, ROCK, PAPER, SCISSORS) = makeEnum(3)`.' },
  { name: 'digest', kind: 'function', where: 'any', detail: 'digest(a, b)', doc: 'A hash of its arguments, of type `Digest`.' },
  { name: 'sha256', kind: 'function', where: 'any', detail: 'sha256(a, b)', doc: 'The SHA-256 hash of the bytes of its arguments, one after another, of type `Bytes(32)`.' },
  { name: 'xor', kind: 'function', where: 'any', detail: 'xor(a, b)', doc: 'The bits that differ between two values of type `UInt`, `UInt256`, `Bool` or `Digest`, or of the same `Bytes(n)`.' },
  { name: 'getAddress', kind: 'function', where: 'any', detail: 'getAddress()', doc: 'The contract\'s address. Only after the first publication.' },
  { name: 'getChainId', kind: 'function', where: 'any', detail: 'getChainId()', doc: 'The chain ID of the network, a `UInt`. Only on Ethereum-like connectors, and after the first publication.' },
  { name: 'array', kind: 'function', where: 'any', detail: 'array(T, [a, b])', doc: 'An array of values of type `T`.' },
  { name: 'is', kind: 'function', where: 'any', detail: 'is(v, T)', doc: 'The value `v`, which must have type `T`. If `T` is a refinement type, the verifier must prove its condition of `v`.' },
  { name: 'fromSome', kind: 'function', where: 'any', detail: 'fromSome(m, d)', doc: 'The value in a `Maybe`, or `d`.' },
  { name: 'isSome', kind: 'function', where: 'any', detail: 'isSome(m)', doc: 'Whether a `Maybe` has a value.' },
  { name: 'isNone', kind: 'function', where: 'any', detail: 'isNone(m)', doc: 'Whether a `Maybe` has no value.' },
  { name: 'muldiv', kind: 'function', where: 'any', detail: 'muldiv(a, b, c)', doc: '`a * b / c`. On Ethereum the product must be proved to fit in a `UInt`.' },
  { name: 'sqrt', kind: 'function', where: 'any', detail: 'sqrt(n)', doc: 'The square root of `n`, rounded down.' },
  { name: 'pow', kind: 'function', where: 'any', detail: 'pow(a, b, k)', doc: '`a` to the power `b`, where `b` has at most `k` bits.' },
  { name: 'unknowable', kind: 'function', where: 'any', detail: 'unknowable(P, Q(x, y))', doc: 'Proves that `P` cannot know `Q`\'s private `x` and `y` at this point.' },
  { name: 'Array', kind: 'module', where: 'any', detail: 'Array', doc: 'Array functions: `Array.map(xs, f)`, `Array.sum(xs)`, `Array.iota(n)`, ...' },
  { name: 'Map', kind: 'module', where: 'any', detail: 'Map', doc: '`Map.new(V)` or `Map.new(K, V)`: a map, created in a consensus block. In an `invariant`, `Map.size(m)`, `Map.count(m, f)` and `Map.reduce(m, z, f)` say something about all its entries.' },
  { name: 'Set', kind: 'module', where: 'any', detail: 'Set', doc: '`Set.new()`: a set of addresses, created in a consensus block.' },
  { name: 'UInt', kind: 'type', where: 'any', detail: 'UInt', doc: 'Unsigned integers up to `UInt.max`.' },
  { name: 'UInt256', kind: 'type', where: 'any', detail: 'UInt256(n)', doc: '256-bit unsigned integers, written `UInt256(7)`.' },
  { name: 'Maybe', kind: 'type', where: 'any', detail: 'Maybe(T)', doc: '`Maybe(T).Some(x)` or `Maybe(T).None()`.' },
  { name: 'Either', kind: 'type', where: 'any', detail: 'Either(T, U)', doc: '`Either(T, U).Left(x)` or `Either(T, U).Right(y)`.' },
  { name: 'Some', kind: 'constructor', where: 'any', detail: 'Some(x)', doc: 'A `Maybe` with a value, in a pattern.' },
  { name: 'None', kind: 'constructor', where: 'any', detail: 'None', doc: 'A `Maybe` without a value, in a pattern.' },
  { name: 'Left', kind: 'constructor', where: 'any', detail: 'Left(x)', doc: 'The left case of an `Either`, in a pattern.' },
  { name: 'Right', kind: 'constructor', where: 'any', detail: 'Right(y)', doc: 'The right case of an `Either`, in a pattern.' },
  { name: 'ETH', kind: 'value', where: 'any', detail: 'connector', doc: 'The Ethereum (EVM) connector, for `setOptions({ connectors: [ETH] })`.' },
  { name: 'ALGO', kind: 'value', where: 'any', detail: 'connector', doc: 'The Algorand connector, for `setOptions({ connectors: [ALGO] })`.' },
];

export const BUILTIN_TYPES: [string, string][] = [
  ['UInt', 'Unsigned integers up to `UInt.max`, the network\'s word size.'],
  ['UInt256', '256-bit unsigned integers.'],
  ['Bool', '`true` and `false`.'],
  ['Address', 'An account, such as a participant or `this`.'],
  ['Bytes', '`Bytes(n)`: byte strings of length `n`.'],
  ['Digest', 'The result of `digest`.'],
  ['Array', '`Array(T, n)`: arrays of `n` values of type `T`.'],
  ['Maybe', '`Maybe(T)`: `Some(x)` or `None`.'],
  ['Either', '`Either(T, U)`: `Left(x)` or `Right(y)`.'],
  ['BytesDyn', 'Byte strings of any length.'],
  ['StringDyn', 'Strings of any length.'],
  ['Token', 'A non-network token.'],
  ['Contract', 'A contract.'],
  ['Object', 'Reach\'s `Object`.'],
  ['Struct', 'Reach\'s `Struct`.'],
  ['Tuple', 'Reach\'s `Tuple`.'],
  ['Data', 'Reach\'s `Data`.'],
];

// What a file of tests has instead: `builtins` and `builtin` in
// hs/src/Reach/VerumTest/Translate.hs.
export const TEST_BUILTINS: Builtin[] = [
  { name: 'account', kind: 'function', where: 'any', detail: 'account("name") -> Address', doc: 'An account, which starts with no ether. The same name is always the same account.' },
  { name: 'deploy', kind: 'function', where: 'any', detail: 'deploy(P.main, who, { published }, { pay: n }) -> App', doc: 'Deploys the program imported as `P`: `who` takes the first step, and publishes these values. Leave out the last argument if nothing is paid.' },
  { name: 'send', kind: 'function', where: 'any', detail: 'send(app.Api.f(x), { from: who, pay: n })', doc: 'Calls an `api` function, which must accept, and gives its answer. Leave out `pay` if nothing is paid.' },
  { name: 'publish', kind: 'function', where: 'any', detail: 'publish(app.Bob, { published }, { from: who, pay: n })', doc: 'A step of the participant `Bob` after the first, which publishes these values, or `{}`. Leave out `pay` if nothing is paid.' },
  { name: 'timeout', kind: 'function', where: 'any', detail: 'timeout(app, { from: who })', doc: 'The step that is possible after a time limit, such as `closeTo`.' },
  { name: 'refused', kind: 'function', where: 'any', detail: 'refused(app.Api.f(x), { from: who, pay: n }, "reason")', doc: 'The contract must refuse this call, and for this reason: the message of the `check`, `enforce` or other rule. For a deployment, write `refused(deploy(...), "reason")`, and the same for `publish` and `timeout`.' },
  { name: 'expect', kind: 'function', where: 'any', detail: 'expect(c, "label")', doc: 'Fails the test if `c` is false, and shows the label.' },
  { name: 'balance', kind: 'function', where: 'any', detail: 'balance(x) -> UInt', doc: 'The ether of an account or of a deployed contract.' },
  { name: 'now', kind: 'function', where: 'any', detail: 'now() -> UInt', doc: 'The block number.' },
  { name: 'wait', kind: 'function', where: 'any', detail: 'wait(n)', doc: 'Moves on by `n` blocks.' },
  { name: 'waitSecs', kind: 'function', where: 'any', detail: 'waitSecs(n)', doc: 'Moves on by `n` seconds.' },
  ...BUILTINS.filter(b => b.name === 'digest' || b.name === 'UInt'),
];
const TEST_TYPES: [string, string][] = [
  ['App', 'A deployed contract, from `deploy`.'],
  ...BUILTIN_TYPES.filter(t => ['UInt', 'Bool', 'Address', 'Bytes', 'Digest'].includes(t[0])),
];
// The compiler refuses these in tests.
const NOT_IN_TESTS = new Set(['pub', 'type', 'interface', 'protocol', 'match']);

export const builtinsOf = (opts: CompletionOptions): Builtin[] => opts.test ? TEST_BUILTINS : BUILTINS;
export const builtinTypesOf = (opts: CompletionOptions): [string, string][] => opts.test ? TEST_TYPES : BUILTIN_TYPES;

// Members of built-in namespaces; the Array and Map functions are those in
// the Reach reference (docs/src/rsh/compute).
export const BUILTIN_MEMBERS: { [ns: string]: string[] } = {
  Array: [
    'all', 'and', 'any', 'average', 'concat', 'count', 'elemType', 'empty',
    'find', 'findIndex', 'forEach', 'forEachWithIndex', 'imax', 'imin',
    'includes', 'indexOf', 'iota', 'length', 'map', 'mapWithIndex', 'max',
    'min', 'or', 'product', 'range', 'reduce', 'reduceWithIndex', 'replicate',
    'set', 'size', 'slice', 'sum', 'withIndex', 'zip',
  ],
  Map: ['new', 'reduce', 'reduceWithKey', 'size', 'sum', 'product', 'or', 'min', 'max', 'includes'],
  Set: ['new'],
  UInt: ['max'],
};

// Interfaces from Reach's standard library, for `..hasRandom` in a
// participant (hs/rsh/stdlib.rsh).
export const STDLIB_INTERFACES: { [name: string]: Field[] } = {
  hasRandom: [{ name: 'random', detail: '() -> UInt' }],
  hasConsoleLogger: [{ name: 'log', detail: '(...) -> ()' }],
};

export const KEYWORD_DOCS: { [k: string]: string } = {
  verum: 'The version line: `verum 0.1`.',
  import: '`import "file" (a, b)` or `import "file" as M`.',
  pub: 'Exports the item, so other files can import it.',
  let: '`let p = e` binds a value. Names are never reassigned or shadowed.',
  fn: '`fn f(a: T) -> R = e`, `fn f(a: T) { ... }`, or a lambda `fn(a) => e`.',
  type: 'A type alias, record, refinement or data type.',
  interface: '`interface I { f: T, ..J }`: fields included in a participant with `..I`.',
  protocol: '`protocol main { declarations, then steps }`: the contract.',
  setOptions: '`setOptions({ connectors: [ETH] })`: options for the compile.',
  participant: '`participant P { f: T }`: a participant and its interact interface.',
  api: '`api A by P { f: (T) -> R }`: functions that `P` may call; `by anyone`, or `by rule` to give each function an `allowing` clause.',
  by: '`api A by P`: only participant `P` may call; `by anyone`: everyone may; `by rule`: each function says who, with `allowing`.',
  view: '`view V { f: T }`: values frontends and other contracts can read.',
  events: '`events E { f(T, U) }`: events the contract emits.',
  at: '`at P { ... }`: local code on `P`\'s machine.',
  each: '`each [P, Q] { ... }`: local code on each participant\'s machine.',
  publishes: '`P publishes x`: `P` publishes values, then the consensus block runs.',
  pays: '`P pays e`: `P` pays without publishing.',
  call: '`call A.f(x) as k { ... }`: waits for a call to API function `A.f`.',
  fork: '`fork { cases }`: a race; the first case to happen runs.',
  transfer: '`transfer e to who`: sends `e` from the contract\'s balance.',
  to: 'The recipient of a `transfer`.',
  next: '`next s`: ends a loop round with the next state.',
  loop: '`loop (s = e) invariant c while w { ... }`: a fold over rounds of steps.',
  reduce: '`reduce (s = e) invariant c while w { cases }`: a fold over races (Reach\'s `parallelReduce`).',
  delete: '`delete m[k]`: removes a map entry.',
  if: '`if c { ... } else { ... }`.',
  else: 'The other branch of an `if`, or the handler of a time limit.',
  match: '`match e { p => a ... }`: must cover every case.',
  on: 'A case of a `fork` or `reduce`: `on P publishes x ...` or `on api A.f(x) ... as k { ... }`.',
  within: '`within t else h`: a time limit and what happens after it.',
  allowing: '`allowing this == who`: who may call a function of an `api` declared `by rule`, enforced by the contract and proved to be; `allowing true` if anyone may.',
  checking: '`checking { check(c, "msg") }`: enforced by the contract, assumed of an honest publisher.',
  paying: '`paying e`: the publisher or caller pays `e` into the contract.',
  as: 'Names the function that returns an API call\'s result, or a whole imported module.',
  when: '`when c`: a case publishes only when `c` holds.',
  then: '`then { steps }`: in a `fork` case, steps that end the program.',
  invariant: 'A loop invariant the verifier must prove.',
  while: 'The condition that keeps a `loop` or `reduce` going.',
  not: 'Boolean negation.',
  and: 'Boolean and.',
  or: 'Boolean or.',
  true: 'The `Bool` true.',
  false: 'The `Bool` false.',
};

interface Snippet { label: string; body: string; detail: string }

const SNIPPETS: { [kind: string]: Snippet[] } = {
  header: [{ label: 'verum', body: 'verum 0.1\n\n$0', detail: 'version line' }],
  top: [
    { label: 'protocol', body: 'protocol ${1:main} {\n\tsetOptions({ connectors: [${2:ETH}] })\n\t$0\n}', detail: 'protocol block' },
    { label: 'fn', body: 'fn ${1:name}(${2:a}: ${3:UInt}) -> ${4:UInt} = ${0}', detail: 'function' },
    { label: 'type', body: 'type ${1:Name} =\n\t| ${2:A}\n\t| ${0:B}', detail: 'data type' },
    { label: 'interface', body: 'interface ${1:Name} { ${0} }', detail: 'interface' },
  ],
  decls: [
    { label: 'participant', body: 'participant ${1:Name} { ${0} }', detail: 'participant declaration' },
    { label: 'api', body: 'api ${1:Name} by ${2:anyone} { ${3:f}: (${4:UInt}) -> ${5:()} }', detail: 'API declaration' },
    { label: 'view', body: 'view ${1:Name} { ${2:f}: ${3:UInt} }', detail: 'view declaration' },
    { label: 'events', body: 'events ${1:Name} { ${2:e}(${3:UInt}) }', detail: 'events declaration' },
  ],
  steps: [
    { label: 'at', body: 'at ${1:P} {\n\t$0\n}', detail: 'local step' },
    { label: 'loop', body: 'loop (${1:i} = ${2:0})\n\tinvariant ${3:balance() == 0}\n\twhile ${4:true} {\n\t$0\n}', detail: 'loop' },
    { label: 'reduce', body: 'reduce (${1:s} = ${2:0})\n\tinvariant ${3:balance() == 0}\n\twhile ${4:true} {\n\t$0\n}', detail: 'reduce' },
    { label: 'fork', body: 'fork {\n\t$0\n}', detail: 'race' },
    { label: 'call', body: 'call ${1:A}.${2:f}(${3:x}) as ${4:k} {\n\t$0\n}', detail: 'API call' },
    { label: 'transfer', body: 'transfer ${1:amount} to ${0:who}', detail: 'transfer' },
  ],
  cases: [
    { label: 'on', body: 'on ${1:P} publishes ${2:()} {\n\t$0\n}', detail: 'publish case' },
    { label: 'on api', body: 'on api ${1:A}.${2:f}(${3:x}) as ${4:k} {\n\t$0\n}', detail: 'API case' },
  ],
  expr: [
    { label: 'match', body: 'match ${1:e} {\n\t${2:_} => ${0}\n}', detail: 'match' },
    { label: 'if', body: 'if ${1:c} { ${2} } else { ${0} }', detail: 'if expression' },
  ],
};

const TOP_KEYWORDS = ['import', 'pub', 'let', 'fn', 'type', 'interface', 'protocol'];
const DECL_KEYWORDS = ['setOptions', 'participant', 'api', 'view', 'events'];
const STEP_KEYWORDS = ['at', 'each', 'call', 'fork', 'transfer', 'next', 'loop', 'reduce', 'delete', 'if', 'let', 'fn'];
const LOCAL_KEYWORDS = ['let', 'fn', 'if', 'match'];
const EXPR_KEYWORDS = ['if', 'match', 'fn', 'not', 'true', 'false'];

// ----------------------------------------------------------- the analysis

export type BlockKind =
  | 'top' | 'protocol' | 'steps' | 'cases' | 'local' | 'body' | 'arms'
  | 'expr' | 'fields' | 'events' | 'typefields';

export interface Open { ch: string; idx: number; kind: BlockKind; participants?: string[] }

export interface Field { name: string; detail: string; at?: Span }

export interface Decl {
  name: string;
  what: 'participant' | 'api' | 'view' | 'events' | 'interface';
  fields: Field[];
  spreads: string[];
  source: string;
  at: Span;   // of its name
}

export type BindingWhat = 'value' | 'function' | 'module' | 'participant' | 'api' | 'view' | 'events';

export interface Binding {
  name: string;
  start: number;   // offset of the name
  end: number;
  scope: number;
  what: BindingWhat;
  detail?: string;
  path?: string;   // for a module
}

interface ScopeEntry { id: number; depth: number; pseudo: boolean }

export class Analysis {
  readonly T: Tok[];
  // For each bracket token, the index of its partner (T.length if none).
  private readonly partner: number[] = [];
  // The open brackets before each token (and at T.length).
  readonly stackAt: Open[][] = [];
  readonly decls = new Map<string, Decl>();
  readonly types = new Map<string, string>();
  readonly ctors = new Map<string, string>();
  // Where the names of types and constructors are declared.
  readonly typeAt = new Map<string, Span>();
  readonly ctorAt = new Map<string, Span>();
  readonly bindings: Binding[] = [];
  // The innermost scope at each token, and the scope around each scope.
  readonly scopeAt: number[] = [];
  readonly scopeParent = new Map<number, number>();
  scopesAtCursor: Set<number> = new Set([0]);

  constructor(readonly src: string, readonly cursorTok: number) {
    this.T = lex(src);
    this.matchBrackets();
    this.walk();
  }

  private matchBrackets(): void {
    const T = this.T;
    const st: number[] = [];
    for (let i = 0; i < T.length; i++) { this.partner[i] = -1; }
    for (let i = 0; i < T.length; i++) {
      if (T[i].kind !== 'sym') { continue; }
      if (OPEN.has(T[i].text)) {
        st.push(i);
      } else if (CLOSE.has(T[i].text) && st.length > 0) {
        const o = st.pop() as number;
        this.partner[o] = i;
        this.partner[i] = o;
      }
    }
    for (const o of st) { this.partner[o] = T.length; }
  }

  // The partner of an opening bracket (T.length if unclosed), or of a
  // closing one (-1 if unopened).
  close(i: number): number { return this.partner[i] < 0 ? this.T.length : this.partner[i]; }
  open(i: number): number { return this.partner[i]; }

  text(i: number): string | undefined { return this.T[i]?.text; }

  // The indices of the item-level tokens before position k, nearest first:
  // back to a separator (newline, `;`, `,`) or an unclosed bracket, with
  // each bracketed group skipped as a whole (its closing token is listed).
  itemBack(k: number): number[] {
    const out: number[] = [];
    for (let j = k - 1; j >= 0; j--) {
      const t = this.T[j];
      if (isSep(t) || t.text === ',') { break; }
      if (t.kind === 'sym' && OPEN.has(t.text)) { break; }
      out.push(j);
      if (t.kind === 'sym' && CLOSE.has(t.text)) {
        const o = this.open(j);
        if (o < 0) { break; }
        j = o;
      }
    }
    return out;
  }

  // The item-level tokens before position k, in order.
  itemTokens(k: number): Tok[] {
    return this.itemBack(k).reverse().map(j => this.T[j]);
  }

  private walk(): void {
    const T = this.T;
    const stack: Open[] = [];
    const chain: ScopeEntry[] = [{ id: 0, depth: 0, pseudo: false }];
    let nextId = 1;
    const pendingBlock = new Map<number, Binding[]>();
    // The blocks of API calls and cases, by the scope of their clauses.
    const clauseScopes = new Map<number, number>();
    let armStart = false;

    const scope = (): number => chain[chain.length - 1].id;
    const bind = (b: Omit<Binding, 'scope'>, s: number = scope()): void => { this.bindings.push({ ...b, scope: s }); };
    const closePseudo = (): void => {
      while (chain.length > 1 && chain[chain.length - 1].pseudo && chain[chain.length - 1].depth >= stack.length) { chain.pop(); }
    };
    const push = (depth: number, pseudo: boolean): number => {
      const id = nextId++;
      this.scopeParent.set(id, scope());
      chain.push({ id, depth, pseudo });
      return id;
    };
    const pushPseudo = (): number => push(stack.length, true);

    for (let i = 0; i <= T.length; i++) {
      this.stackAt[i] = stack.slice();
      this.scopeAt[i] = scope();
      if (i === this.cursorTok) { this.scopesAtCursor = new Set(chain.map(c => c.id)); }
      if (i === T.length) { break; }
      const t = T[i];

      if (t.kind === 'nl' || t.text === ';' || t.text === ',') {
        closePseudo();
        if (stack.length > 0 && stack[stack.length - 1].kind === 'arms' && stack[stack.length - 1].ch === '{') { armStart = true; }
        continue;
      }
      // An arm's pattern can start with a bracket: `(a, b) => ...`.
      if (armStart && !(t.kind === 'sym' && CLOSE.has(t.text))) {
        armStart = false;
        const names = this.armBinders(i);
        if (names.length > 0) {
          const s = pushPseudo();
          for (const n of names) { bind({ name: n.text, start: n.start, end: n.end, what: 'value', detail: 'match binding' }, s); }
        }
      }
      if (t.kind === 'sym' && (t.text === '(' || t.text === '[')) {
        stack.push({ ch: t.text, idx: i, kind: 'expr' });
        continue;
      }
      if (t.kind === 'sym' && t.text === '{') {
        if (clauseScopes.get(i) === scope()) { chain.pop(); }
        const parent = nearestBraceKind(stack);
        const c = this.classify(i, parent);
        stack.push({ ch: '{', idx: i, kind: c.kind, participants: c.participants });
        if (c.scope) { push(stack.length, false); }
        for (const b of pendingBlock.get(i) || []) { this.bindings.push({ ...b, scope: scope() }); }
        armStart = c.kind === 'arms';
        continue;
      }
      if (t.kind === 'sym' && CLOSE.has(t.text)) {
        if (stack.length > 0) { stack.pop(); }
        while (chain.length > 1 && chain[chain.length - 1].depth > stack.length) { chain.pop(); }
        armStart = false;
        continue;
      }

      if (t.kind !== 'word') { continue; }
      switch (t.text) {
        case 'fn': this.onFn(i, bind, pushPseudo, pendingBlock); break;
        case 'let': this.onLet(i, bind); break;
        case 'call':
          if (isName(T[i + 1]) && this.text(i + 2) === '.') { this.onApiCase(i + 1, bind, pushPseudo, pendingBlock, clauseScopes); }
          break;
        case 'on':
          if (this.text(i + 1) === 'api') {
            this.onApiCase(i + 2, bind, pushPseudo, pendingBlock, clauseScopes);
          } else if (nearestBraceKind(stack) === 'cases' && (isSep(T[i - 1]) || this.text(i - 1) === '{')) {
            // What `on P { let x = ... }` binds is in scope in its case only.
            pushPseudo();
          }
          break;
        case 'loop':
        case 'reduce':
          if (this.text(i + 1) === '(') {
            for (const n of this.groupNames(i + 1, j => this.text(j + 1) === '=')) {
              bind({ name: n.text, start: n.start, end: n.end, what: 'value', detail: `${t.text} state` });
            }
          }
          break;
        case 'import': this.onImport(i, bind); break;
        case 'type':
          if (isSep(T[i - 1]) || this.text(i - 1) === 'pub') { this.onType(i); }
          break;
        case 'participant':
        case 'api':
        case 'view':
        case 'events':
        case 'interface':
          if (isName(T[i + 1]) && this.text(this.declBody(i)) === '{') { this.onDecl(i, bind); }
          break;
      }
    }
  }

  // Where the fields of the declaration at index i open: `api A {`, or
  // `api A by P {`.
  declBody(i: number): number {
    return this.text(i) === 'api' && this.text(i + 2) === 'by' ? i + 4 : i + 2;
  }

  // The names in the bracketed group opening at o, at its top level, that
  // follow `(`, `[` or `,` (the first word of each element) and satisfy ok.
  groupNames(o: number, ok: (j: number) => boolean = () => true): Tok[] {
    const out: Tok[] = [];
    const c = this.close(o);
    let depth = 0;
    for (let j = o + 1; j < c; j++) {
      const t = this.T[j];
      if (t.kind === 'sym' && OPEN.has(t.text)) { depth++; continue; }
      if (t.kind === 'sym' && CLOSE.has(t.text)) { depth--; continue; }
      if (depth === 0 && isName(t) && t.text !== '_' && (j === o + 1 || this.text(j - 1) === ',') && ok(j)) { out.push(t); }
    }
    return out;
  }

  // Every name in the group opening at o, at any depth (patterns).
  allNames(o: number): Tok[] {
    const out: Tok[] = [];
    const c = this.close(o);
    for (let j = o + 1; j < c; j++) {
      const t = this.T[j];
      if (isName(t) && t.text !== '_' && this.text(j + 1) !== ':') { out.push(t); }
    }
    return out;
  }

  // Skips a type starting at k; returns the index after it.
  skipType(k: number): number {
    const t = this.T[k];
    if (t === undefined) { return k; }
    if (t.text === '(') {
      const c = this.close(k) + 1;
      return this.text(c) === '->' ? this.skipType(c + 1) : c;
    }
    if (t.text === '{') { return this.close(k) + 1; }
    if (t.kind === 'word') {
      let j = k + 1;
      while (this.text(j) === '.' && this.T[j + 1]?.kind === 'word') { j += 2; }
      if (this.text(j) === '(') { j = this.close(j) + 1; }
      return j;
    }
    return k;
  }

  private onFn(i: number, bind: (b: Omit<Binding, 'scope'>, s?: number) => void, pushPseudo: () => number, pending: Map<number, Binding[]>): void {
    const T = this.T;
    let j = i + 1;
    let name: Tok | undefined;
    if (isName(T[j]) && this.text(j + 1) === '(') { name = T[j]; j++; }
    if (this.text(j) !== '(') { return; }
    const pc = this.close(j);
    const params = this.groupNames(j);
    let k = pc + 1;
    if (this.text(k) === '->') { k = this.skipType(k + 1); }
    if (name !== undefined) {
      const sig = this.src.slice(T[i].start, T[Math.min(k, T.length) - 1]?.end ?? T[i].end);
      bind({ name: name.text, start: name.start, end: name.end, what: 'function', detail: sig });
    }
    const asBindings = params.map(p => ({ name: p.text, start: p.start, end: p.end, scope: 0, what: 'value' as BindingWhat, detail: 'parameter' }));
    if (this.text(k) === '{') {
      pending.set(k, asBindings);
    } else {
      const s = pushPseudo();
      for (const b of asBindings) { bind(b, s); }
    }
  }

  private onLet(i: number, bind: (b: Omit<Binding, 'scope'>) => void): void {
    const T = this.T;
    const p = T[i + 1];
    if (p === undefined) { return; }
    let names: Tok[] = [];
    let after = i + 2;
    if (isName(p) && p.text !== '_') {
      names = [p];
    } else if (p.text === '(' || p.text === '{') {
      names = this.allNames(i + 1);
      after = this.close(i + 1) + 1;
    }
    const isFn = this.text(after) === '=' && this.text(after + 1) === 'fn';
    for (const n of names) { bind({ name: n.text, start: n.start, end: n.end, what: isFn ? 'function' : 'value', detail: 'let' }); }
  }

  // `A.f(x, y) ... as k`, starting at A, after `call` or `on api`.
  // The arguments are in scope in the clauses and the block, `k` in the block.
  private onApiCase(j: number, bind: (b: Omit<Binding, 'scope'>, s?: number) => void, pushPseudo: () => number, pending: Map<number, Binding[]>, clauses: Map<number, number>): void {
    if (!(isName(this.T[j]) && this.text(j + 1) === '.' && this.T[j + 2]?.kind === 'word' && this.text(j + 3) === '(')) { return; }
    const names = this.groupNames(j + 3);
    let k = this.close(j + 3) + 1;
    let kTok: Tok | undefined;
    for (; k < this.T.length; k++) {
      const t = this.T[k];
      if (isSep(t) || t.text === '}') { break; }
      if (t.kind === 'sym' && OPEN.has(t.text)) {
        if (t.text === '{' && kTok !== undefined) { break; }
        k = this.close(k);
        continue;
      }
      if (t.text === 'as' && isName(this.T[k + 1])) { kTok = this.T[k + 1]; k++; }
    }
    const all = names.map(n => ({ name: n.text, start: n.start, end: n.end, scope: 0, what: 'value' as BindingWhat, detail: 'API argument' }));
    if (kTok !== undefined) { all.push({ name: kTok.text, start: kTok.start, end: kTok.end, scope: 0, what: 'function', detail: 'returns the API call\'s result' }); }
    const args = all.slice(0, names.length);
    if (this.text(k) === '{') {
      pending.set(k, all);
      const s = pushPseudo();
      clauses.set(k, s);
      for (const b of args) { bind(b, s); }
    } else {
      for (const b of all) { bind(b); }
    }
  }

  private onImport(i: number, bind: (b: Omit<Binding, 'scope'>, s?: number) => void): void {
    const T = this.T;
    const s = T[i + 1];
    if (s === undefined || s.kind !== 'string') { return; }
    const path = s.text.slice(1, -1).replace(/\\(.)/g, '$1');
    if (this.text(i + 2) === 'as' && isName(T[i + 3])) {
      const m = T[i + 3];
      bind({ name: m.text, start: m.start, end: m.end, what: 'module', detail: `import "${path}"`, path }, 0);
    } else if (this.text(i + 2) === '(') {
      for (const n of this.groupNames(i + 2)) {
        bind({ name: n.text, start: n.start, end: n.end, what: 'value', detail: `from "${path}"` }, 0);
      }
    }
  }

  private onType(i: number): void {
    const T = this.T;
    const name = T[i + 1];
    if (!isName(name) || this.text(i + 2) !== '=') { return; }
    // The item's tokens at its top level, after `=`.
    const top: number[] = [];
    for (let j = i + 3; j < T.length; j++) {
      const t = T[j];
      if (isSep(t)) { break; }
      if (t.kind === 'sym' && CLOSE.has(t.text)) { break; }
      top.push(j);
      if (t.kind === 'sym' && OPEN.has(t.text)) { j = this.close(j); }
    }
    // A last bracketed group (`Square(UInt)`) ends at its closing bracket.
    const last = top[top.length - 1];
    const end = last === undefined ? name
      : T[last].kind === 'sym' && OPEN.has(T[last].text) ? T[Math.min(this.close(last), T.length - 1)]
      : T[last];
    this.types.set(name.text, this.src.slice(T[i].start, (end ?? name).end));
    this.typeAt.set(name.text, span(name));
    if (!top.some(j => T[j].text === '|')) { return; }
    top.forEach((j, n) => {
      const before = n === 0 ? '=' : T[top[n - 1]].text;
      if ((before === '=' || before === '|') && isName(T[j])) {
        this.ctors.set(T[j].text, name.text);
        this.ctorAt.set(T[j].text, span(T[j]));
      }
    });
  }

  // Whether the word at index j has a label's `:` after it, or a field's name
  // in the ABI, as in `f as "name": T`.
  isLabel(j: number): boolean { return this.text(j + 1) === ':' || this.hasAbiName(j); }

  // Where the type of the field at index j starts.
  fieldType(j: number): number { return this.hasAbiName(j) ? j + 4 : j + 2; }

  private hasAbiName(j: number): boolean {
    return this.text(j + 1) === 'as' && this.T[j + 2]?.kind === 'string' && this.text(j + 3) === ':';
  }

  private onDecl(i: number, bind: (b: Omit<Binding, 'scope'>) => void): void {
    const T = this.T;
    const what = T[i].text as Decl['what'];
    const name = T[i + 1];
    const o = this.declBody(i);
    const c = this.close(o);
    const decl: Decl = { name: name.text, what, fields: [], spreads: [], source: this.src.slice(T[i].start, T[c]?.end ?? T[T.length - 1].end), at: span(name) };
    let depth = 0;
    for (let j = o + 1; j < c; j++) {
      const t = T[j];
      if (t.kind === 'sym' && OPEN.has(t.text)) { depth++; continue; }
      if (t.kind === 'sym' && CLOSE.has(t.text)) { depth--; continue; }
      if (depth !== 0) { continue; }
      if (t.text === '..' && isName(T[j + 1])) {
        decl.spreads.push(T[j + 1].text);
      } else if (t.kind === 'word' && what === 'events' && this.text(j + 1) === '(') {
        decl.fields.push({ name: t.text, detail: this.src.slice(t.start, T[this.close(j + 1)]?.end ?? t.end), at: span(t) });
      } else if (t.kind === 'word' && this.isLabel(j)) {
        // The field's type runs to the next separator at this depth.
        const ty = this.fieldType(j);
        let e = ty;
        let d = 0;
        for (; e < c; e++) {
          const u = T[e];
          if (u.kind === 'sym' && OPEN.has(u.text)) { d++; } else if (u.kind === 'sym' && CLOSE.has(u.text)) { d--; } else if (d === 0 && (u.kind === 'nl' || u.text === ',')) { break; }
        }
        decl.fields.push({ name: t.text, detail: e > ty ? this.src.slice(T[ty].start, T[e - 1].end) : '', at: span(t) });
      }
    }
    this.decls.set(name.text, decl);
    if (what !== 'interface') { bind({ name: name.text, start: name.start, end: name.end, what, detail: what }); }
  }

  // The names a match arm starting at token i binds: lowercase names in the
  // pattern (before `=>` or a guard), other than constructors with a
  // payload and field labels.
  private armBinders(i: number): Tok[] {
    const T = this.T;
    const out: Tok[] = [];
    let depth = 0;
    for (let j = i; j < T.length; j++) {
      const t = T[j];
      if (depth === 0 && (isSep(t) || t.text === ',' || t.text === '=>' || t.text === 'if' || t.text === '}')) { break; }
      if (t.kind === 'sym' && OPEN.has(t.text)) { depth++; continue; }
      if (t.kind === 'sym' && CLOSE.has(t.text)) { depth--; if (depth < 0) { break; } continue; }
      const nx = this.text(j + 1);
      if (isName(t) && /^[a-z]/.test(t.text) && nx !== '(' && nx !== '{' && nx !== ':') { out.push(t); }
    }
    return out;
  }

  // `loop` or `reduce`, for the `while` at index k. An item ends at a comma for
  // itemBack, but `invariant c, "msg"` has one.
  private whileHead(k: number): string | undefined {
    for (let j = k; j >= 0;) {
      const items = this.itemBack(j);
      const head = items.filter(i => this.text(i) === 'loop' || this.text(i) === 'reduce')[0];
      if (head !== undefined) { return this.text(head); }
      j = (items.length > 0 ? items[items.length - 1] : j) - 1;
      if (this.text(j) !== ',') { break; }
    }
    return undefined;
  }

  // What kind of block the `{` at index i opens, given its parent's kind.
  private classify(i: number, parent: BlockKind): { kind: BlockKind; scope: boolean; participants?: string[] } {
    const T = this.T;
    const inherit = (): BlockKind =>
      parent === 'protocol' || parent === 'cases' ? 'steps'
        : parent === 'top' || parent === 'arms' ? 'body'
        : parent === 'fields' || parent === 'typefields' || parent === 'events' ? 'expr'
        : parent;
    const consensus = (): { kind: BlockKind; scope: boolean } => ({ kind: 'steps', scope: parent === 'cases' });
    const items = this.itemBack(i);
    const has = (w: string): boolean => items.some(j => T[j].text === w);
    const prev = T[i - 1];
    if (prev === undefined) { return { kind: 'expr', scope: false }; }
    switch (prev.text) {
      case 'checking': return { kind: 'local', scope: false };
      case 'fork': return { kind: 'cases', scope: true };
      case 'then': return { kind: 'steps', scope: true };
      case '=>': return { kind: 'body', scope: true };
      case '->':
      case ':': return { kind: 'typefields', scope: false };
      case 'else': return has('within') ? { kind: 'steps', scope: true } : { kind: inherit(), scope: true };
    }
    if (prev.kind === 'word') {
      switch (this.text(i - 2)) {
        case 'at':
        case 'on': return { kind: 'local', scope: false, participants: [prev.text] };
        case 'as': return consensus();
        case 'protocol': return { kind: 'protocol', scope: true };
        case 'participant':
        case 'api':
        case 'view':
        case 'interface': return { kind: 'fields', scope: true };
        case 'events': return { kind: 'events', scope: true };
        case 'by':
          if (this.text(i - 4) === 'api') { return { kind: 'fields', scope: true }; }
          break;
      }
    }
    for (const j of items) {
      switch (T[j].text) {
        case 'publishes':
        case 'pays':
        case 'when':
        case 'as': return consensus();
        case 'while': return { kind: this.whileHead(j) === 'reduce' ? 'cases' : 'steps', scope: true };
        case 'each': {
          const o = j + 1;
          const ps = this.text(o) === '[' ? this.groupNames(o).map(n => n.text) : undefined;
          return { kind: 'local', scope: false, participants: ps };
        }
        case 'match': return { kind: 'arms', scope: true };
        case 'fn': return { kind: 'body', scope: true };
        case 'if': return { kind: inherit(), scope: true };
        case 'type': return { kind: 'typefields', scope: true };
        case 'at':
        case 'on': return { kind: 'local', scope: false };
      }
    }
    return { kind: 'expr', scope: false };
  }
}

function nearestBraceKind(stack: Open[]): BlockKind {
  for (let j = stack.length - 1; j >= 0; j--) {
    if (stack[j].ch === '{') { return stack[j].kind; }
  }
  return 'top';
}

// ---------------------------------------------------------- the completer

export class Completer {
  private readonly out: VerumCompletion[] = [];
  private readonly seen = new Set<string>();

  constructor(private readonly a: Analysis, private readonly offset: number, readonly opts: CompletionOptions) { }

  add(c: VerumCompletion): void {
    const key = c.kind === 'snippet' ? `snippet:${c.label}` : c.label;
    if (this.seen.has(key)) { return; }
    this.seen.add(key);
    this.out.push(c);
  }

  keywords(ws: string[]): void {
    for (const w of ws) {
      if (this.opts.test && NOT_IN_TESTS.has(w)) { continue; }
      this.add({ label: w, kind: 'keyword', documentation: KEYWORD_DOCS[w] });
    }
  }

  snippets(group: string): void {
    if (!this.opts.snippets) { return; }
    for (const s of SNIPPETS[group] || []) {
      if (this.opts.test && NOT_IN_TESTS.has(s.label)) { continue; }
      this.add({ label: s.label, kind: 'snippet', detail: s.detail, insertText: s.body, documentation: KEYWORD_DOCS[s.label.split(' ')[0]] });
    }
  }

  // The names bound before the cursor in a scope still open there.
  visible(): Binding[] {
    return this.a.bindings.filter(b => b.end <= this.offset && this.a.scopesAtCursor.has(b.scope));
  }

  values(where: BlockKind): void {
    const local = where === 'local';
    for (const b of this.visible()) {
      // A name starting with `_` is a participant's secret.
      if (b.name.startsWith('_') && !local) { continue; }
      this.add({ label: b.name, kind: bindingKind(b.what), detail: b.detail });
    }
    for (const [c, ty] of this.a.ctors) { this.add({ label: c, kind: 'constructor', detail: ty }); }
  }

  // What a match arm's pattern can start with.
  pattern(): void {
    this.add({ label: '_', kind: 'keyword', documentation: 'Matches anything.' });
    for (const [c, ty] of this.a.ctors) { this.add({ label: c, kind: 'constructor', detail: ty }); }
    for (const b of builtinsOf(this.opts)) {
      if (b.kind === 'constructor') { this.add({ label: b.name, kind: b.kind, detail: b.detail, documentation: b.doc }); }
    }
    this.keywords(['true', 'false']);
  }

  builtins(where: BlockKind): void {
    const consensus = where === 'steps' || where === 'protocol';
    for (const b of builtinsOf(this.opts)) {
      if (b.where === 'local' && where !== 'local') { continue; }
      if (b.where === 'consensus' && !consensus) { continue; }
      this.add({ label: b.name, kind: b.kind, detail: b.detail, documentation: b.doc });
    }
  }

  expression(where: BlockKind): void {
    this.values(where);
    this.builtins(where);
    this.keywords(EXPR_KEYWORDS);
  }

  types(): void {
    for (const [name, detail] of this.a.types) { this.add({ label: name, kind: 'type', detail }); }
    for (const [name, doc] of builtinTypesOf(this.opts)) { this.add({ label: name, kind: 'type', documentation: doc }); }
    for (const b of this.visible()) {
      if (b.what === 'module') { this.add({ label: b.name, kind: 'module', detail: b.detail }); }
    }
  }

  declNames(what: Decl['what']): void {
    for (const d of this.a.decls.values()) {
      if (d.what === what) { this.add({ label: d.name, kind: what === 'interface' ? 'interface' : 'participant', detail: what }); }
    }
  }

  fields(fs: Field[], kind: CompletionKind): void {
    for (const f of fs) { this.add({ label: f.name, kind, detail: f.detail }); }
  }

  // The fields of a participant, its interfaces included.
  interactFields(p: string, seen: Set<string> = new Set()): void {
    if (seen.has(p)) { return; }
    seen.add(p);
    const d = this.a.decls.get(p);
    if (d === undefined) {
      if (STDLIB_INTERFACES[p]) { this.fields(STDLIB_INTERFACES[p], 'field'); }
      return;
    }
    this.fields(d.fields, 'field');
    for (const s of d.spreads) { this.interactFields(s, seen); }
  }

  result(): VerumCompletion[] { return this.out; }
}

function bindingKind(w: BindingWhat): CompletionKind {
  switch (w) {
    case 'function': return 'function';
    case 'module': return 'module';
    case 'participant':
    case 'api':
    case 'view':
    case 'events': return 'participant';
    default: return 'value';
  }
}

// The clause keywords that can follow the item-level tokens `items`.
function clauseKeywords(a: Analysis, items: Tok[]): string[] {
  const has = (w: string): boolean => items.some(t => t.text === w);
  const first = items[0]?.text;
  const last = items[items.length - 1]?.text;
  const after = (order: string[]): string[] => {
    let n = -1;
    order.forEach((w, j) => { if (has(w)) { n = j; } });
    return order.slice(n + 1);
  };
  if (first === undefined) { return []; }
  if (first === 'import') { return has('as') ? [] : ['as']; }
  if (first === 'api') { return items.length === 2 ? ['by'] : []; }
  if (first === 'transfer') { return has('to') ? [] : ['to']; }
  if (has('loop') || has('reduce')) { return has('while') ? [] : ['invariant', 'while']; }
  if (first === 'call' || (first === 'on' && items[1]?.text === 'api')) { return after(['allowing', 'checking', 'paying', 'as']); }
  if (first === 'on') {
    if (!has('publishes')) { return ['publishes']; }
    return last === '}' ? ['then'] : after(['when', 'paying']);
  }
  if (first === 'within') { return has('else') ? (has('publishes') ? [] : ['publishes']) : ['else']; }
  if (has('publishes') || has('pays')) {
    const out = after(['checking', 'paying', 'within']);
    if (has('within') && !has('else')) { out.unshift('else'); }
    return out;
  }
  if (has('if')) { return has('else') ? [] : ['else']; }
  const d = a.decls.get(first);
  if (items.length === 1 && d !== undefined && d.what === 'participant') { return ['publishes', 'pays']; }
  return [];
}

// The participants whose `interact` it is, given the index of the `.` after it
// and the blocks around it: `P` in `P.interact`, or else those of the
// enclosing local block, or all of them if there is none.
export function interactParticipants(a: Analysis, dot: number, stack: Open[]): string[] {
  if (a.text(dot - 2) === '.') {
    const p = a.text(dot - 3) as string;
    return a.decls.get(p)?.what === 'participant' && a.text(dot - 4) !== '.' ? [p] : [];
  }
  for (let j = stack.length - 1; j >= 0; j--) {
    const ps = stack[j].participants;
    if (stack[j].kind === 'local' && ps !== undefined) { return ps; }
  }
  return [...a.decls.values()].filter(d => d.what === 'participant').map(d => d.name);
}

// The members after `obj.`, where the `.` is at index dot.
export function members(a: Analysis, c: Completer, dot: number, stack: Open[]): void {
  const T = a.T;
  const obj = T[dot - 1];
  if (obj === undefined) { return; }
  if (obj.text === ')') {
    const o = a.open(dot - 1);
    const head = o > 0 ? T[o - 1]?.text : undefined;
    if (head === 'Maybe') { c.fields([{ name: 'Some', detail: 'Maybe(T).Some(x)' }, { name: 'None', detail: 'Maybe(T).None()' }], 'constructor'); }
    if (head === 'Either') { c.fields([{ name: 'Left', detail: 'Either(T, U).Left(x)' }, { name: 'Right', detail: 'Either(T, U).Right(y)' }], 'constructor'); }
    return;
  }
  if (obj.kind !== 'word') { return; }
  const name = obj.text;
  if (name === 'interact') {
    for (const p of interactParticipants(a, dot, stack)) { c.interactFields(p); }
    return;
  }
  if (a.text(dot - 2) === '.') { return; }
  const d = a.decls.get(name);
  if (d !== undefined) {
    if (d.what === 'api' || d.what === 'view') { c.fields(d.fields, 'field'); }
    if (d.what === 'events') { c.fields(d.fields, 'event'); }
    if (d.what === 'participant') { c.add({ label: 'interact', kind: 'value', documentation: 'The participant\'s frontend, as a step: `P.interact.f(x)`.' }); }
    return;
  }
  if (BUILTIN_MEMBERS[name]) {
    c.fields(BUILTIN_MEMBERS[name].map(m => ({ name: m, detail: `${name}.${m}` })), name === 'UInt' ? 'value' : 'function');
    return;
  }
  const m = c.visible().filter(b => b.what === 'module' && b.name === name)[0];
  const src = m !== undefined && m.path !== undefined && c.opts.readImport ? c.opts.readImport(m.path) : undefined;
  if (m !== undefined && m.path !== undefined && src !== undefined) {
    for (const e of moduleExports(m.path, src)) { c.add(e); }
  }
}

// The names a module exports: a .verum file's `pub` items (and the
// constructors of its public data types), or a .rsh file's `export const`
// and `export function`.
export function moduleExports(path: string, src: string): VerumCompletion[] {
  const out: VerumCompletion[] = [];
  if (path.endsWith('.verum')) {
    const a = new Analysis(src, -1);
    const T = a.T;
    for (let i = 0; i + 1 < T.length; i++) {
      if (T[i].text !== 'pub' || !isSep(T[i - 1])) { continue; }
      const kw = T[i + 1].text;
      if (kw === 'let') {
        const p = T[i + 2];
        const names = isName(p) ? [p] : p !== undefined && (p.text === '(' || p.text === '{') ? a.allNames(i + 2) : [];
        for (const n of names) { out.push({ label: n.text, kind: 'value', detail: `pub let, from "${path}"`, at: span(n) }); }
      } else if ((kw === 'fn' || kw === 'type' || kw === 'interface') && isName(T[i + 2])) {
        const n = T[i + 2].text;
        const detail = kw === 'type' ? a.types.get(n)
          : kw === 'fn' ? a.bindings.filter(b => b.name === n && b.what === 'function')[0]?.detail
          : a.decls.get(n)?.source;
        out.push({ label: n, kind: kw === 'fn' ? 'function' : kw === 'type' ? 'type' : 'interface', detail, documentation: `From \`${path}\`.`, at: span(T[i + 2]) });
        if (kw === 'type') {
          for (const [ctor, ty] of a.ctors) { if (ty === n) { out.push({ label: ctor, kind: 'constructor', detail: n, at: a.ctorAt.get(ctor) }); } }
        }
      }
    }
  } else {
    const re = /^[ \t]*export[ \t]+(?:const|function)[ \t]+([A-Za-z_][A-Za-z0-9_]*)/gm;
    for (let m = re.exec(src); m !== null; m = re.exec(src)) {
      const end = m.index + m[0].length;
      out.push({ label: m[1], kind: 'value', detail: `export, from "${path}"`, at: { start: end - m[1].length, end } });
    }
  }
  return out;
}

// The completions at `offset` (in UTF-16 code units) in the Verum source
// `src`. Never throws on a well-formed string, whatever its syntax.
export function verumCompletions(src: string, offset: number, opts: CompletionOptions = {}): VerumCompletion[] {
  offset = Math.max(0, Math.min(offset, src.length));
  const lineStart = src.lastIndexOf('\n', offset - 1) + 1;
  if (commentOrString(src.slice(lineStart, offset)) !== undefined) { return []; }

  // Find the word being typed, if any, and the tokens before it.
  const T = lex(src);
  let k = 0;
  while (k < T.length && T[k].end < offset) { k++; }
  // T[k] is the first token ending at or after the cursor.
  if (k < T.length && T[k].start < offset) {
    // The cursor is inside or at the end of T[k].
    if (T[k].kind === 'number' || T[k].kind === 'string') { return []; }
    if (T[k].kind !== 'word') { k++; }
  }
  const a = new Analysis(src, k);
  const c = new Completer(a, offset, opts);
  complete(a, c, k);
  return c.result();
}

function complete(a: Analysis, c: Completer, k: number): void {
  const T = a.T;
  const prev = T[k - 1];
  const stack = a.stackAt[k] || [];
  const inner = stack[stack.length - 1];
  const kind = nearestBraceKind(stack);
  const innerKind: BlockKind = inner === undefined ? 'top' : inner.ch === '{' ? inner.kind : 'expr';

  if (k === 0) { c.keywords(['verum']); c.snippets('header'); return; }
  // The version number, and the import's file name.
  if (prev.text === 'verum' || (prev.kind === 'number' && a.text(k - 2) === 'verum')) { return; }
  if (prev.text === 'import') { return; }

  // At the start of an item.
  const itemStart = isSep(prev) || (prev.text === '{' && inner !== undefined && inner.idx === k - 1);
  if (itemStart && (inner === undefined || inner.ch === '{')) {
    switch (innerKind) {
      case 'top':
        c.keywords(TOP_KEYWORDS); c.snippets('top');
        c.builtins('top');
        break;
      case 'protocol':
        c.keywords(DECL_KEYWORDS); c.snippets('decls');
        c.keywords(STEP_KEYWORDS); c.snippets('steps');
        c.values('steps'); c.builtins('steps');
        break;
      case 'steps':
        c.keywords(STEP_KEYWORDS); c.snippets('steps');
        c.values('steps'); c.builtins('steps');
        break;
      case 'cases':
        c.keywords(['on', 'within']); c.snippets('cases');
        break;
      case 'local':
        c.keywords(LOCAL_KEYWORDS); c.snippets('expr');
        c.values('local'); c.builtins('local');
        break;
      case 'arms':
        c.pattern();
        break;
      case 'body':
        c.keywords(LOCAL_KEYWORDS); c.snippets('expr');
        c.expression(nearestNonBody(stack));
        break;
      case 'expr':
        c.expression(nearestNonBody(stack));
        break;
      // Field names in a declaration are new names.
    }
    // A line starting with a clause keyword continues the line before.
    if (prev.kind === 'nl') { c.keywords(clauseKeywords(a, a.itemTokens(k - 1))); }
    return;
  }

  if (prev.text === '.') { members(a, c, k - 1, stack); return; }
  if (prev.text === '..') {
    if (innerKind === 'fields') {
      c.declNames('interface');
      for (const n of Object.keys(STDLIB_INTERFACES)) { c.add({ label: n, kind: 'interface', detail: 'Reach standard library' }); }
    } else {
      c.values(kind);
    }
    return;
  }

  // Where a new name is written.
  const items = a.itemTokens(k);
  const firstItem = items[0]?.text;
  if (['let', 'fn', 'type', 'interface', 'protocol', 'participant', 'as'].indexOf(prev.text) >= 0) { return; }
  const declStart = isSep(T[k - 2]) || a.text(k - 2) === '{';
  if ((prev.text === 'api' || prev.text === 'view' || prev.text === 'events') && declStart) { return; }
  if (prev.text === '|' && (firstItem === 'type' || firstItem === 'pub')) { return; }
  if (inner !== undefined && inner.ch !== '{' && (prev.text === '(' || prev.text === ',')) {
    const o = inner.idx;
    const b1 = a.text(o - 1);
    const b2 = a.text(o - 2);
    const binder = b1 === 'fn' || (T[o - 1]?.kind === 'word' && b2 === 'fn') || b1 === 'loop' || b1 === 'reduce' || b1 === 'let'
      || (a.text(o - 2) === '.' && (a.text(o - 4) === 'call' || a.text(o - 4) === 'api'));
    if (binder) { return; }
  }
  if (prev.text === '{' && inner !== undefined && a.text(inner.idx - 1) === 'let') { return; }

  if (isTypePosition(a, k)) { c.types(); return; }

  // A keyword that takes a particular kind of name.
  if (isApiBy(T, k - 1)) {
    c.declNames('participant');
    c.add({ label: 'anyone', kind: 'keyword', detail: 'everyone may call' });
    c.add({ label: 'rule', kind: 'keyword', detail: 'each function says who may call, with `allowing`' });
    return;
  }
  switch (prev.text) {
    case 'at': c.declNames('participant'); return;
    case 'on': c.declNames('participant'); c.keywords(['api']); return;
    case 'call': c.declNames('api'); return;
    case 'api': if (a.text(k - 2) === 'on') { c.declNames('api'); return; } break;
    case 'checking': return;
    case 'delete': c.values(kind); return;
  }
  if (prev.text === '[' && a.text(k - 2) === 'each' || prev.text === ',' && inner !== undefined && inner.ch === '[' && a.text(inner.idx - 1) === 'each') {
    c.declNames('participant');
    return;
  }

  // In a match arm's pattern.
  if (innerKind === 'arms' && !items.some(t => t.text === '=>' || t.text === 'if')) { c.pattern(); return; }

  // After a complete operand only an operator or a clause keyword can come.
  const operandEnd = prev.kind === 'string' || prev.kind === 'number'
    || (prev.kind === 'sym' && CLOSE.has(prev.text))
    || (prev.kind === 'word' && (!RESERVED.has(prev.text) || prev.text === 'true' || prev.text === 'false') && !EXPECTING.has(prev.text));
  if (operandEnd) {
    c.keywords(clauseKeywords(a, items));
    c.keywords(['and', 'or']);
    return;
  }

  c.expression(nearestNonBody(stack));
}

// The kind of the nearest enclosing block that decides which built-ins
// apply: an expression inside a consensus block is in consensus.
function nearestNonBody(stack: Open[]): BlockKind {
  for (let j = stack.length - 1; j >= 0; j--) {
    const s = stack[j];
    if (s.ch !== '{') { continue; }
    if (s.kind === 'expr' || s.kind === 'arms') { continue; }
    return s.kind;
  }
  return 'top';
}

// Whether a type is written at position k.
export function isTypePosition(a: Analysis, k: number, depth: number = 0): boolean {
  if (depth > 8) { return false; }
  const prev = a.T[k - 1];
  if (prev === undefined) { return false; }
  const stack = a.stackAt[k] || [];
  const inner = stack[stack.length - 1];
  if (prev.text === '->') { return true; }
  if (prev.text === ':') {
    if (inner === undefined) { return false; }
    if (inner.ch === '(') { return true; }
    return inner.ch === '{' && (inner.kind === 'fields' || inner.kind === 'typefields' || inner.kind === 'events');
  }
  if (prev.text === '=') {
    const items = a.itemTokens(k - 1);
    return items[0]?.text === 'type' || (items[0]?.text === 'pub' && items[1]?.text === 'type');
  }
  if ((prev.text === '(' || prev.text === ',') && inner !== undefined && inner.ch === '(') {
    const o = inner.idx;
    const head = a.T[o - 1];
    if (head === undefined) { return false; }
    const outer = a.stackAt[o] || [];
    const outerInner = outer[outer.length - 1];
    if (head.kind === 'word' && outerInner !== undefined && outerInner.ch === '{' && outerInner.kind === 'events') { return true; }
    if (head.kind === 'word' && isTypePosition(a, o - 1, depth + 1)) { return true; }
    return isTypePosition(a, o, depth + 1);
  }
  return false;
}
