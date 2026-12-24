// Check the code actions for Verum (./actions):
//   1. at the `^`s in each case below (which are removed), the actions are
//      those listed, and applying the first gives the text listed, also with
//      CRLF line endings;
//   2. for every .verum file in the corpus: no fix is offered in a program of
//      examples/ that the compiler accepts; a fix never adds a syntax error;
//      spelled with JavaScript's operators, quotes, `const` and `function`,
//      the fixes give the program back; and for every `match` on a type of the file, taking away an arm offers
//      it back.
//
// usage: node out/verum/checkActions.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { ActionEdit, applyEdits, verumActions, VerumAction } from './actions';
import { Analysis } from './completion';
import { verumSyntaxErrors } from './syntax';

const root = process.argv[2];

interface Case { name: string; src: string; want: string[]; becomes?: string; bare?: boolean }
const S = 'type S = | A | B(UInt) | C { x: UInt, y: UInt }\n';
const P = 'protocol main {\n  participant A { x: UInt }\n';
const cases: Case[] = [
  { name: 'and', src: 'let a = b &^& c', want: ['Replace `&&` with `and`'], becomes: 'let a = b and c' },
  { name: 'or without spaces', src: 'let a = b|^|c', want: ['Replace `||` with `or`'], becomes: 'let a = b or c' },
  { name: 'not', src: 'let a = ^!f(b)', want: ['Replace `!` with `not`'], becomes: 'let a = not f(b)' },
  { name: 'not after a comparison would not parse', src: 'let a = b == ^!c', want: [] },
  { name: 'the second of two', src: 'let a = b && c ^&& d', want: ['Replace `&&` with `and`'], becomes: 'let a = b && c and d' },
  { name: 'both of two', src: 'let a = ^b && c || d^', want: ['Replace `&&` with `and`', 'Replace `||` with `or`'] },
  { name: 'after another error', src: 'let a = = 1\nlet b = c ^&& d', want: ['Replace `&&` with `and`'], becomes: 'let a = = 1\nlet b = c and d' },
  { name: 'triple equals', src: 'let a = b ^=== c', want: ['Replace `===` with `==`'], becomes: 'let a = b == c' },
  { name: 'not triple equals', src: 'let a = b ^!== c', want: ['Replace `!==` with `!=`'], becomes: 'let a = b != c' },
  { name: 'Verum\'s operators', src: 'let a = ^b != c and d == e or f <= g^', want: [] },
  { name: 'in a string', src: 'let a = "b ^&& \'c\' ? /* */"', want: [] },
  { name: 'in a comment', src: '// b ^&& \'c\' /* */\nlet a = 1', want: [] },
  { name: 'single quotes', src: 'let a = f(^\'it\\\'s "b"\')', want: ['Use double quotes'], becomes: 'let a = f("it\'s \\"b\\"")' },
  { name: 'words in single quotes', src: 'let a = \'assume(^x) && 01\'', want: ['Use double quotes'], becomes: 'let a = "assume(x) && 01"' },
  { name: 'block comment', src: 'let a = 1 ^/* one */\nlet b = 2', want: ['Use `//` comments'], becomes: 'let a = 1 // one\nlet b = 2' },
  { name: 'block comment on several lines', src: 'fn f() {\n  /**^\n   * one && two\n   *\n   *   three\n   */\n  1\n}', want: ['Use `//` comments'], becomes: 'fn f() {\n  // one && two\n  //\n  //   three\n  1\n}' },
  { name: 'code after a block comment', src: 'let a = ^/* one */ 1', want: [] },
  { name: 'ternary', src: 'let a = f(b == 1 ^? c : d + 1, 2)', want: ['Replace `c ? a : b` with `if c { a } else { b }`'], becomes: 'let a = f(if b == 1 { c } else { d + 1 }, 2)' },
  { name: 'ternary on a constant', src: 'let a = Big ^? c : d', want: ['Replace `c ? a : b` with `if c { a } else { b }`'], becomes: 'let a = if (Big) { c } else { d }' },
  { name: 'ternary with other operators', src: 'let a = !b && c ^? d : e\nlet f = !g', want: ['Replace `c ? a : b` with `if c { a } else { b }`'], becomes: 'let a = if !b && c { d } else { e }\nlet f = !g' },
  { name: 'the name after a not', src: 'let a = !^b || c', want: ['Replace `!` with `not`'], becomes: 'let a = not b || c' },
  { name: 'nested ternary', src: 'let a = b ^? c : d ? e : f', want: [] },
  { name: 'ternary with records', src: 'let a = b ^? { x: 1 } : { x: 2 }', want: [] },
  { name: 'const', src: 'fn f() {\n  c^onst a = 1\n  a\n}', want: ['Replace `const` with `let`'], becomes: 'fn f() {\n  let a = 1\n  a\n}' },
  { name: 'var with a pattern', src: 'v^ar (a, b) = c', want: ['Replace `var` with `let`'], becomes: 'let (a, b) = c' },
  { name: 'function', src: 'func^tion f(a: UInt) { a }', want: ['Replace `function` with `fn`'], becomes: 'fn f(a: UInt) { a }' },
  { name: 'function in a call', src: 'let a = b.map(func^tion(x) { x })', want: ['Replace `function` with `fn`'], becomes: 'let a = b.map(fn(x) { x })' },
  { name: 'chain', src: 'let a = 1 < b.c + 1 ^<= 3', want: ['Compare with `b.c + 1` twice, joined by `and`'], becomes: 'let a = 1 < b.c + 1 and b.c + 1 <= 3' },
  { name: 'chain with a call', src: 'let a = 1 < f() ^< 3', want: [] },
  { name: 'negated chain', src: 'let a = not 1 < b ^< 3', want: [] },
  { name: 'a comparison', src: 'let a = 1 ^< b and b ^< 3', want: [] },
  { name: 'leading zeros', src: 'let a = 0^10', want: ['Replace `010` with `10`'], becomes: 'let a = 10' },
  { name: 'underscores', src: 'let a = 1__000^_', want: ['Replace `1__000_` with `1_000`'], becomes: 'let a = 1_000' },
  { name: 'zero', src: 'let a = 0^0', want: ['Replace `00` with `0`'], becomes: 'let a = 0' },
  { name: 'numbers', src: 'let a = 1_000^ + 0^ + 0x0^0', want: [] },
  { name: 'assume', src: `${P}  at A { ass^ume(x > 0) }\n}`, want: ['Replace `assume` with `check`'], becomes: `${P}  at A { check(x > 0) }\n}` },
  { name: 'a member called assume', src: 'let a = b.ass^ume(1)', want: [] },
  { name: 'fail', src: `${P}  at A { fa^il() }\n}`, want: ['Replace `fail()` with `check(false)`'], becomes: `${P}  at A { check(false) }\n}` },
  { name: 'commit', src: `${P}  A publishes ()\n  com^mit();\n  A publishes ()\n}`, want: ['Remove `commit()`, which the compiler inserts'], becomes: `${P}  A publishes ()\n  A publishes ()\n}` },
  { name: 'exit on a line with more', src: `${P}  f(); ex^it() // done\n}`, want: ['Remove `exit()`, which the compiler inserts'], becomes: `${P}  f();  // done\n}` },
  { name: 'first line', src: 'l^et a = 1\n', bare: true, want: ['Add the first line, `verum 0.1`'], becomes: 'verum 0.1\n\nlet a = 1\n' },
  { name: 'first line above a comment', src: '// a\nl^et a = 1\n', bare: true, want: ['Add the first line, `verum 0.1`'], becomes: 'verum 0.1\n\n// a\nlet a = 1\n' },
  { name: 'empty file', src: '^', bare: true, want: ['Add the first line, `verum 0.1`'], becomes: 'verum 0.1\n' },
  { name: 'first line is there', src: '// a\nver^um 0.1\n', bare: true, want: [] },
  { name: 'arms', src: `${S}fn f(s: S) -> UInt {\n  mat^ch s {\n    A => 1\n  }\n}`, want: ['Add the 2 missing arms'], becomes: `${S}fn f(s: S) -> UInt {\n  match s {\n    A => 1\n    B(value) => TODO\n    C { x, y } => TODO\n  }\n}` },
  { name: 'arms on one line', src: `${S}fn f(s: S) -> UInt = match^ s { A => 1, B(n) => n }`, want: ['Add the missing arm `C`'], becomes: `${S}fn f(s: S) -> UInt = match s { A => 1, B(n) => n, C { x, y } => TODO }` },
  { name: 'arms with bodies and comments', src: `${S}fn f(s: S) -> UInt = m^atch s {\n  A => {\n    1\n  }\n  C { x, y } if x > y => g({ x: 1, y })\n  // last\n}`, want: ['Add the missing arm `B`'], becomes: `${S}fn f(s: S) -> UInt = match s {\n  A => {\n    1\n  }\n  C { x, y } if x > y => g({ x: 1, y })\n  // last\n  B(value) => TODO\n}` },
  { name: 'arms without shadowing', src: `${S}let y = 1\nfn f(s: S, value: UInt) -> UInt = m^atch s { A => 1 }`, want: ['Add the 2 missing arms'], becomes: `${S}let y = 1\nfn f(s: S, value: UInt) -> UInt = match s { A => 1, B(value2) => TODO, C { x, y: y2 } => TODO }` },
  { name: 'names of other arms are free', src: `${S}fn f(s: S) -> UInt = m^atch s {\n  B(x) => x\n  A => 1\n}`, want: ['Add the missing arm `C`'], becomes: `${S}fn f(s: S) -> UInt = match s {\n  B(x) => x\n  A => 1\n  C { x, y } => TODO\n}` },
  { name: 'no arms', src: `${S}fn f(s: S) -> UInt {\n  match s {^ }\n}`, want: ['Add the 3 missing arms'], becomes: `${S}fn f(s: S) -> UInt {\n  match s {\n    A => TODO\n    B(value) => TODO\n    C { x, y } => TODO\n  }\n}` },
  { name: 'no arms, type unknown', src: `${S}fn f(s) {\n  match s {^ }\n}`, want: [] },
  { name: 'all arms', src: `${S}fn f(s: S) -> UInt = m^atch s { A => 1, B(n) => n, C { x } => x }`, want: [] },
  { name: 'an arm for the rest', src: `${S}fn f(s: S) -> UInt = m^atch s { A => 1, _ => 2 }`, want: [] },
  { name: 'a guarded arm for the rest', src: `${S}let t = true\nfn f(s: S) -> UInt = m^atch s { A => 1, C { x } => x, _ if t => 2 }`, want: ['Add the missing arm `B`'] },
  { name: 'Maybe', src: 'let a = m^atch b { Some(x) => x }', want: ['Add the missing arm `None`'], becomes: 'let a = match b { Some(x) => x, None => TODO }' },
  { name: 'Bool', src: 'let a = m^atch b { true => 1, }', want: ['Add the missing arm `false`'], becomes: 'let a = match b { true => 1, false => TODO }' },
  { name: 'numbers', src: 'let a = m^atch b {\n  0 => 1\n  0x01 => 2\n}', want: ['Add an arm for every other value'], becomes: 'let a = match b {\n  0 => 1\n  0x01 => 2\n  _ => TODO\n}' },
  { name: 'tuples', src: 'let a = m^atch (b, c) { (true, x) => 1 }', want: [] },
  { name: 'a constructor of another type', src: `${S}let a = m^atch b { A => 1, Other => 2 }`, want: [] },
  { name: 'cursor in an arm', src: `${S}let a = match b {\n  A => ^1\n}`, want: [] },
  { name: 'the inner match', src: `${S}let a = match b { A => m^atch c { true => 1 } }`, want: ['Add the missing arm `false`'], becomes: `${S}let a = match b { A => match c { true => 1, false => TODO } }` },
];

let bad = 0;
const fail = (m: string): void => { if (++bad <= 40) { console.log(`FAIL ${m}`); } };
const crlf = (s: string): string => s.split('\n').join('\r\n');
const errors = (s: string): number => verumSyntaxErrors(s).length;

for (const c of cases) {
  const head = c.bare ? '' : 'verum 0.1\n';
  for (const nl of (head + c.src).includes('\n') ? [(s: string): string => s, crlf] : [(s: string): string => s]) {
    const parts = nl(head + c.src).split('^');
    const src = parts.join('');
    // Two `^`s are a selection; more are cursors, one after the other.
    const points: number[] = [];
    parts.slice(0, -1).reduce((n, p) => { points.push(n + p.length); return n + p.length; }, 0);
    const ranges = c.src.startsWith('let a = ^') && points.length === 2 ? [{ start: points[0], end: points[1] }] : points.map(p => ({ start: p, end: p }));
    for (const r of ranges) {
      const got = verumActions(src, r);
      const titles = got.map(a => a.title);
      if (JSON.stringify(titles) !== JSON.stringify(c.want)) { fail(`${c.name}: offers ${JSON.stringify(titles)}, expected ${JSON.stringify(c.want)}`); continue; }
      if (c.becomes === undefined) { continue; }
      const text = applyEdits(src, got[0].edits);
      if (text !== nl(head + c.becomes)) { fail(`${c.name}: becomes\n${text}\nexpected\n${head}${c.becomes}`); }
    }
  }
}
console.log(`${cases.length} code action cases, ${bad} failures`);

const walk = (d: string): string[] => fs.readdirSync(d, { withFileTypes: true }).reduce((out: string[], e) =>
  e.name === 'node_modules' || e.name.startsWith('.') ? out
    : out.concat(e.isDirectory() ? walk(path.join(d, e.name)) : e.name.endsWith('.verum') ? [path.join(d, e.name)] : []), []);
const files = ['examples', 'hs/t', 'vsce', 'docs'].reduce((out: string[], d) => out.concat(walk(path.join(root, d))), []);
const caseFailures = bad;
let offered = 0;
let arms = 0;
let spelled = 0;
const JS: { [t: string]: string } = { and: '&&', or: '||', not: '!', '==': '===', '!=': '!==' };
for (const f of files) {
  const src = fs.readFileSync(f, 'utf8');
  const name = path.relative(root, f);
  const ok = errors(src) === 0;
  const accepted = !path.basename(f).startsWith('rejected') && !name.startsWith('hs/t/n/');
  const a = new Analysis(src, -1);
  const seen = new Set<string>();
  const found: VerumAction[] = [];
  for (const t of [...a.T.map(x => x.start), src.length]) {
    for (const x of verumActions(src, { start: t, end: t })) {
      const key = `${x.title}:${x.at.start}`;
      if (!seen.has(key)) { seen.add(key); found.push(x); }
    }
  }
  offered += found.length;
  if (process.argv[3] === '--list') { found.forEach(x => console.log(`${name}: ${x.title}`)); }
  if (accepted && found.length > 0) { fail(`${name}: offers ${found[0].title}`); }
  for (const x of found) {
    if (ok && errors(applyEdits(src, x.edits)) > 0) { fail(`${name}: "${x.title}" adds a syntax error`); }
  }
  if (!ok || !accepted) { continue; }
  // Spell it as JavaScript would: the fixes there give the program back.
  let js = '';
  let from = 0;
  const spots: number[] = [];
  a.T.forEach((t, i) => {
    const to = a.text(i - 1) === '.' ? undefined
      : t.kind === 'string' ? (/\\/.test(t.text) ? undefined : `'${t.text.slice(1, -1).replace(/'/g, '\\\'')}'`)
      : t.text === 'let' ? 'const'
      : t.text === 'fn' && a.text(i + 1) !== '(' ? 'function'
      : JS[t.text];
    if (to === undefined) { return; }
    js += src.slice(from, t.start);
    spots.push(js.length);
    js += to;
    from = t.text === 'not' && src[t.end] === ' ' ? t.end + 1 : t.end;
  });
  js += src.slice(from);
  const back = spots.map(p => verumActions(js, { start: p, end: p }).filter(x => x.syntax && x.at.start === p)[0]);
  spelled += spots.length;
  const none = back.findIndex(x => x === undefined);
  if (none >= 0) {
    fail(`${name}: no fix for \`${js.slice(spots[none]).split('\n')[0]}\``);
  } else if (applyEdits(js, back.reduce((out: ActionEdit[], x) => out.concat(x.edits), [])) !== src) {
    fail(`${name}: spelled as JavaScript and fixed, it differs`);
  }
  // Take away each arm that starts with a constructor or a Bool.
  a.T.forEach((t, i) => {
    if (t.text !== '=>' || a.stackAt[i].slice(-1)[0]?.kind !== 'arms') { return; }
    const o = a.stackAt[i].slice(-1)[0].idx;
    let s = i;
    while (s - 1 > o && ![',', ';'].includes(a.T[s - 1].text) && a.T[s - 1].kind !== 'nl') { s = ['}', ')'].includes(a.T[s - 1].text) ? a.open(s - 1) : s - 1; }
    const ctor = a.T[s].text;
    if (!a.ctors.has(ctor) && !['Some', 'None', 'Left', 'Right', 'true', 'false'].includes(ctor)) { return; }
    let e = i + 1;
    while (e < a.close(o) && a.T[e].kind !== 'nl' && a.T[e].text !== ',') { e = ['{', '(', '['].includes(a.T[e].text) ? a.close(e) + 1 : e + 1; }
    const inner = a.T.slice(o + 1, a.close(o));
    const same = inner.filter((x, n) => x.text === ctor && (n === 0 || inner[n - 1].kind === 'nl' || inner[n - 1].text === ',')).length;
    const only = e === a.close(o) && s === o + 1;
    const rest = inner.some((x, n) => /^[a-z_]\w*$/.test(x.text) && inner[n + 1]?.text === '=>');
    if (same !== 1 || only || rest) { return; }
    const cutEnd = a.T[e].text === ',' ? a.T[e].end : e === a.close(o) ? a.T[e - 1].end : a.T[e].end;
    const cut = src.slice(0, a.T[s].start) + src.slice(cutEnd);
    if (errors(cut) > 0) { return; }
    let m = o;
    while (a.T[m].text !== 'match') { m--; }
    arms++;
    const at = a.T[m].start;
    const got = verumActions(cut, { start: at, end: at }).filter(x => x.title === `Add the missing arm \`${ctor}\``);
    if (got.length !== 1) { fail(`${name}: without the arm \`${ctor}\`, does not offer it`); } else if (errors(applyEdits(cut, got[0].edits)) > 0) { fail(`${name}: adding \`${ctor}\` back is a syntax error`); }
  });
}
if (arms < 20) { fail(`only ${arms} arms taken away: the check does not see the corpus`); }
console.log(`${files.length} corpus files, ${offered} actions offered in those the compiler refuses, ${arms} arms offered back, ${spelled} JavaScript spellings fixed; ${bad - caseFailures} failures`);
process.exit(bad === 0 ? 0 : 1);
