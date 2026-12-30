// Check the editor's semantic highlighting for Verum (./tokens):
//   1. each case below has the tokens it must;
//   2. in every .verum file in the corpus, the tokens are in order and on
//      words, every name in a program that parses has one (but
//      for a few from Reach's library), a name has the
//      same type as where it is declared (./definition), and no file makes it
//      throw, in whole or cut off at many points.
// vsce/scripts/check-verum-highlighting.js checks the contextual keywords
// against the parser.
//
// usage: node out/verum/checkTokens.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { isTestFile, lex, RESERVED } from './completion';
import { verumDefinition } from './definition';
import { isKeyword } from './hover';
import { verumSyntaxErrors } from './syntax';
import { VerumToken, verumTokens } from './tokens';

const root = process.argv[2];

const IMPORTS: { [p: string]: string } = {
  'u.verum': 'verum 0.1\nimport "u.verum" as Self\npub fn f(a: UInt) -> UInt = a\npub let g = fn(x) => x\npub let v = 1\npub type D = | R | M(UInt)\npub type S = { a: UInt }\npub interface I { a: UInt }\nfn hidden() = 1\n',
  'l.rsh': "'reach 0.1';\nexport const t = (x) => 3 * x;\nexport const n = 3;\n",
};

// The tokens as `text:type`, then `!` at a declaration and `*` when built in.
const show = (src: string, ts: VerumToken[]): string =>
  ts.map(t => `${src.slice(t.start, t.end)}:${t.type}${t.modifiers.includes('declaration') ? '!' : ''}${t.modifiers.includes('defaultLibrary') ? '*' : ''}`).join(' ');

interface Case { name: string; src: string; want: string; test?: boolean }
const cases: Case[] = [
  { name: 'empty', src: '', want: '' },
  { name: 'values and functions', src: 'let a = 1\nfn f(b: UInt, _) -> Bool = a == b\nlet g = fn(c) => f(c, a)', want: 'a:variable! f:function! b:parameter! UInt:type* Bool:type* a:variable b:parameter g:function! c:parameter! f:function c:parameter a:variable' },
  { name: 'types', src: 'type A = UInt\ntype R = { x: A, h: (A) -> A }\ntype D = | P | Q(R)\nlet d = Q(r)', want: 'A:type! UInt:type* R:struct! x:property! A:type h:method! A:type A:type D:enum! P:enumMember! Q:enumMember! R:struct d:variable! Q:enumMember' },
  { name: 'refinement', src: 'type P = { n: UInt | n > 0 }', want: 'P:type! n:variable! UInt:type* n:variable' },
  { name: 'match', src: 'type D = | P | C { r: UInt, s: UInt }\nfn f(d: D) -> UInt = match d {\n  C { r: q, s } => q + s\n  P => 0\n}', want: 'D:enum! P:enumMember! C:enumMember! r:property! UInt:type* s:property! UInt:type* f:function! d:parameter! D:enum UInt:type* d:parameter C:enumMember r:property q:variable! s:variable! q:variable s:variable P:enumMember' },
  { name: 'records', src: 'let a = 1\nlet r = { a, b: a }\nlet { a2, b2 } = r\nlet s = r.b', want: 'a:variable! r:variable! a:variable b:property a:variable a2:variable! b2:variable! r:variable s:variable! r:variable b:property' },
  { name: 'built-ins', src: 'let a = Array.map(Array.empty, isSome)\nlet m = Maybe(UInt).Some(UInt.max)\nlet n = xs.map(f).length', want: 'a:variable! Array:type* map:function* Array:type* empty:property* isSome:function* m:variable! Maybe:type* UInt:type* Some:enumMember* UInt:type* max:property* n:variable! map:method length:property' },
  { name: 'imports', src: 'import "u.verum" as U\nimport "u.verum" (f, g, v, D, M, I)\nimport "l.rsh" (t, n)\nlet a = f(g(v))\nlet b = U.f(U.M(U.v))\nfn c(x: U.S, y: D) = t(n)', want: 'as:keyword U:namespace! f:function! g:function! v:variable! D:enum! M:enumMember! I:interface! t:function! n:variable! a:variable! f:function g:function v:variable b:variable! U:namespace f:function U:namespace M:enumMember U:namespace v:variable c:function! x:parameter! U:namespace S:struct y:parameter! D:enum t:function n:variable' },
  { name: 'imports that cannot be read', src: 'import "no.verum" as U\nimport "no.verum" (f)\nlet a = U.f(U.x, f)\nlet b = U.hidden', want: 'as:keyword U:namespace! f:variable! a:variable! U:namespace f:method U:namespace x:property f:variable b:variable! U:namespace hidden:property' },
  { name: 'declarations', src: 'interface I { n: UInt }\nprotocol main {\n  setOptions({ connectors: [ETH] })\n  participant A { ..I, ..hasRandom, f: (UInt) -> () }\n  api B { g: (UInt) -> Bool }\n  view V { p: UInt }\n  events E { paid(Address) }\n}', want: 'I:interface! n:property! UInt:type* main:class! connectors:property ETH:variable* A:class! I:interface hasRandom:interface* f:method! UInt:type* B:class! g:method! UInt:type* Bool:type* V:class! p:property! UInt:type* E:class! paid:event! Address:type*' },
  { name: 'steps', src: 'type F = (UInt) -> ()\nprotocol main {\n  participant A { w: UInt, f: F, ..hasRandom }\n  api B { g: (UInt) -> () }\n  view V { p: UInt }\n  events E { paid(UInt) }\n  at A { let w = reveal(interact.w); interact.f(interact.random()) }\n  A publishes w paying w within absoluteTime(9) else closeTo(A, h) {\n    V.p = w\n    E.paid(w)\n    loop (i = 0) invariant i < w while i < w { next i }\n    transfer w to this\n  }\n  call B.g(x) paying x as k { k(x) }\n  A.interact.f(1)\n}', want: 'F:type! UInt:type* main:class! A:class! w:property! UInt:type* f:method! F:type hasRandom:interface* B:class! g:method! UInt:type* V:class! p:property! UInt:type* E:class! paid:event! UInt:type* at:keyword A:class w:variable! reveal:function* interact:variable* w:property interact:variable* f:method interact:variable* random:method A:class w:variable paying:keyword w:variable within:keyword absoluteTime:function* closeTo:function* A:class V:class p:property w:variable E:class paid:event w:variable i:variable! invariant:keyword i:variable w:variable while:keyword i:variable w:variable i:variable w:variable to:keyword this:variable* call:keyword B:class g:method x:parameter! paying:keyword x:parameter as:keyword k:function! k:function x:parameter A:class interact:variable* f:method' },
  { name: 'contextual words as names', src: 'fn at(to: UInt) = to + as\nlet on = at(within(on))\nlet r = { to: on.to }', want: 'at:function! to:parameter! UInt:type* to:parameter as:variable on:variable! at:function within:function on:variable r:variable! to:property on:variable to:property' },
  { name: 'clause words side by side', src: 'protocol main {\n  let within = 1\n  A publishes () paying within within within else f\n}', want: 'main:class! within:variable! paying:keyword within:variable within:keyword within:variable' },
  { name: 'keyword member on the next line', src: 'let a = xs.\n  reduce(0, f)\nlet b = xs\n  .match', want: 'a:variable! reduce:method b:variable! match:property' },
  { name: 'one name in two scopes', src: 'fn f(a: UInt) = a\nfn g() { let a = fn(x) => x\n a }\nlet b = a', want: 'f:function! a:parameter! UInt:type* a:parameter g:function! a:function! x:parameter! x:parameter a:function b:variable!' },
  { name: 'names like an object\'s', src: 'let a = toString(constructor.toString)\nlet b = Array.toString', want: 'a:variable! toString:property b:variable! Array:type* toString:property' },
  { name: 'comments and strings', src: '// let a = at\nlet s = "at P"', want: 's:variable!' },
  { name: 'test functions', test: true, src: 'let a = account("a")\nfn f(app: App) -> UInt {\n  wait(1)\n  balance(app)\n}', want: 'a:variable! account:function* f:function! app:parameter! App:type* UInt:type* wait:function* balance:function* app:parameter' },
  { name: 'test functions in a program', src: 'let a = account("a")', want: 'a:variable!' },
  { name: 'half typed', src: 'fn f(a: UInt, \nlet b = {\n  a: at', want: 'f:function! a:parameter! UInt:type* b:variable! a:property at:variable' },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
for (const c of cases) {
  const src = `verum 0.1\n${c.src}`;
  const got = show(src, verumTokens(src, { readImport: p => IMPORTS[p], test: c.test }));
  if (got !== c.want) { fail(`${c.name}: has\n  ${got}\nexpected\n  ${c.want}`); }
}
console.log(`${cases.length} semantic token cases, ${bad} failures`);

function verumFiles(dir: string): string[] {
  let out: string[] = [];
  for (const d of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, d.name);
    if (d.isDirectory()) { out = out.concat(verumFiles(p)); } else if (d.name.endsWith('.verum')) { out.push(p); }
  }
  return out.sort();
}
const corpus = verumFiles(path.join(root, 'hs/t')).concat(verumFiles(path.join(root, 'examples')));
// Names from Reach's library that completion does not list.
const LEFT_TO_GRAMMAR = new Set(['forall', 'getContract', 'isNone', 'lsh', 'rsh']);
const CUTS = 40;
let count = 0;
let compared = 0;
for (const p of corpus) {
  const src = fs.readFileSync(p, 'utf-8');
  const file = path.relative(root, p);
  const readImport = (f: string): string | undefined => {
    try { return fs.readFileSync(path.join(path.dirname(p), f), 'utf-8'); } catch (e) { return undefined; }
  };
  const opts = { readImport, test: isTestFile(p) };
  try {
    for (let i = 1; i < CUTS; i++) { verumTokens(src.slice(0, Math.floor(src.length * i / CUTS)), opts); }
    const tokens = verumTokens(src, opts);
    count += tokens.length;
    const T = lex(src);
    const words = new Map(T.filter(t => t.kind === 'word').map(t => [t.start, t.end]));
    tokens.forEach((t, i) => {
      if (words.get(t.start) !== t.end || (i > 0 && t.start < tokens[i - 1].end)) { fail(`${file}: the token at ${t.start} is not a word, or out of order`); }
    });
    const at = new Map(tokens.map(t => [t.start, t]));
    // The rejected programs (hs/t/n) use names nothing declares.
    if (!file.startsWith(path.join('hs', 't', 'n')) && verumSyntaxErrors(src).length === 0) {
      T.forEach((t, k) => {
        if (t.kind === 'word' && t.text !== '_' && !RESERVED.has(t.text) && !LEFT_TO_GRAMMAR.has(t.text) && !isKeyword(T, k) && !at.has(t.start)) {
          fail(`${file}: \`${t.text}\` at ${t.start} has no token`);
        }
      });
    }
    for (const t of tokens) {
      if (t.type === 'keyword') { continue; }
      for (const d of verumDefinition(src, t.start, { readImport })) {
        if (d.path !== undefined) { continue; }
        const target = at.get(d.start);
        compared++;
        if (target?.type !== t.type) { fail(`${file}: \`${src.slice(t.start, t.end)}\` at ${t.start} is a ${t.type}, but its declaration at ${d.start} is ${target?.type}`); }
        if ((d.start === t.start) !== t.modifiers.includes('declaration')) { fail(`${file}: \`${src.slice(t.start, t.end)}\` at ${t.start} is ${d.start === t.start ? 'not ' : ''}marked as a declaration`); }
      }
    }
  } catch (e) {
    fail(`(throws) ${file}: ${e}`);
  }
}
console.log(`${count} tokens in ${corpus.length} corpus files, ${compared} of them compared with their declarations; ${bad} failures`);
process.exit(bad === 0 ? 0 : 1);
