// Parse the .verum corpus with the editor parser, as
// scripts/check-verum-grammar.py does with the Python one: every accepted
// file must parse and every listed syntax negative must be rejected.
//
// usage: node out/verum/checkCorpus.js REPO_ROOT

import * as fs from 'fs';
import * as path from 'path';
import { verumSyntaxErrors } from './syntax';

const root = process.argv[2];

function verumFiles(dir: string): string[] {
  return fs.readdirSync(dir).filter(f => f.endsWith('.verum')).sort().map(f => path.join(dir, f));
}

const examples = path.join(root, 'examples');
const accept = verumFiles(path.join(root, 'hs/t/y')).concat(
  ...fs.readdirSync(examples).filter(d => d.endsWith('-verum')).sort().map(d => verumFiles(path.join(examples, d))),
  // The playground's rejected variants are refused after parsing.
  ...fs.readdirSync(path.join(examples, 'verum'), { withFileTypes: true }).filter(d => d.isDirectory()).map(d => d.name).sort()
    .map(d => verumFiles(path.join(examples, 'verum', d))));
const reject = fs.readFileSync(path.join(root, 'hs/grammar/verum-syntax-negatives.txt'), 'utf-8')
  .split('\n').map(l => l.trim()).filter(l => l !== '' && !l.startsWith('#'))
  .map(n => path.join(root, 'hs/t/n', n));

let bad = 0;
const rel = (p: string) => path.relative(root, p);
for (const p of accept) {
  const errs = verumSyntaxErrors(fs.readFileSync(p, 'utf-8'));
  if (errs.length > 0) {
    bad++;
    console.log(`FAIL (should parse) ${rel(p)}: ${errs[0].line}:${errs[0].column}: ${errs[0].message}`);
  }
}
for (const p of reject) {
  if (!fs.existsSync(p)) {
    bad++;
    console.log(`FAIL (missing) ${rel(p)}`);
  } else if (verumSyntaxErrors(fs.readFileSync(p, 'utf-8')).length === 0) {
    bad++;
    console.log(`FAIL (should be rejected) ${rel(p)}`);
  }
}
// Robustness: the editor sees every half-typed state, so no input may make
// the parser throw. Every line prefix of every accepted file, and every copy
// with one token (a run of non-space characters) deleted, must parse or be
// refused without an exception.
let variants = 0;
for (const p of accept) {
  const src = fs.readFileSync(p, 'utf-8');
  const cuts: string[] = [];
  for (let i = src.indexOf('\n'); i >= 0; i = src.indexOf('\n', i + 1)) { cuts.push(src.slice(0, i)); }
  const word = /\S+/g;
  for (let m = word.exec(src); m !== null; m = word.exec(src)) { cuts.push(src.slice(0, m.index) + src.slice(m.index + m[0].length)); }
  for (const c of cuts) {
    variants++;
    try {
      verumSyntaxErrors(c);
    } catch (e) {
      bad++;
      console.log(`FAIL (parser threw) on a cut of ${rel(p)}: ${e}`);
      break;
    }
  }
}
console.log(`${variants} edited variants parsed without an exception`);

// Inputs found by independent review: deep nesting must not overflow the
// stack (the file is left to the compiler, with a warning), and nested
// `if ... else`, super-linear under LL prediction, must stay fast.
const nestedIf = (n: number) => 'verum 0.1\nlet x = ' + 'if a { '.repeat(n) + '1' + ' } else { 2 }'.repeat(n) + '\n';
const cases: [string, string, (e: ReturnType<typeof verumSyntaxErrors>) => boolean][] = [
  ['700 nested (', 'verum 0.1\nlet x = ' + '('.repeat(700) + '1' + ')'.repeat(700) + '\n', e => e.length === 1 && e[0].warning === true],
  ['5000 nested not', 'verum 0.1\nlet x = ' + 'not '.repeat(5000) + 'true\n', e => e.length <= 1 && (e.length === 0 || e[0].warning === true)],
  ['100 nested if', nestedIf(100), e => e.length === 0],
  ['100 nested if and an error', nestedIf(100) + 'let = 1\n', e => e.length === 1 && e[0].warning === true],
  ['16 nested if and an error', nestedIf(16) + 'let = 1\n', e => e.length === 1 && e[0].warning !== true && e[0].line === 3],
  ['199 nested (', 'verum 0.1\nlet x = ' + '('.repeat(199) + '1' + ')'.repeat(199) + '\n', e => e.length === 0],
];
for (const [name, src, ok] of cases) {
  const t = Date.now();
  let e: ReturnType<typeof verumSyntaxErrors>;
  try {
    e = verumSyntaxErrors(src);
  } catch (x) {
    bad++;
    console.log(`FAIL (parser threw) on ${name}: ${x}`);
    continue;
  }
  const ms = Date.now() - t;
  if (!ok(e) || ms > 1000) {
    bad++;
    console.log(`FAIL on ${name}: ${ms} ms, ${JSON.stringify(e)}`);
  }
}
console.log(`${accept.length} accepted files, ${reject.length} syntax negatives, ${bad} mismatches`);
process.exit(bad > 0 ? 1 : 0);
