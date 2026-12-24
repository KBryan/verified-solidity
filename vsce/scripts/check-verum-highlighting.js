// check-verum-highlighting.js: check the Verum TextMate grammar
// (vsce/syntaxes/verum.tmLanguage.json) against hs/grammar/Verum.g4.
//
// usage: node scripts/check-verum-highlighting.js REPO_ROOT
// (from vsce/, after `npm run compile`: it uses the editor parser in
// server/out/verum as the oracle)
//
// 1. Every word of Verum.g4 is highlighted: a reserved word wherever it
//    occurs, a contextual word (the g4 `ident` rule) in a sample of its
//    keyword use and never in a sample of its use as a name.
// 2. On the .verum corpus, every token the parser reads as a contextual word
//    is highlighted as a keyword exactly when the parser does not read it as
//    a name; reserved words are keywords, strings strings, numbers numbers.
//    Hover (server/src/verum/hover.ts) makes the same distinction, and so
//    does semantic highlighting (server/src/verum/tokens.ts), next to another
//    clause word too.

'use strict';

const fs = require('fs');
const path = require('path');
const vsctm = require('vscode-textmate');
const oniguruma = require('vscode-oniguruma');
const antlr4 = require('../server/node_modules/antlr4');
const VerumLexer = require('../server/out/verum/gen/VerumLexer.js').default;
const VerumParser = require('../server/out/verum/gen/VerumParser.js');
const { layout } = require('../server/out/verum/syntax.js');
const { verumHover } = require('../server/out/verum/hover.js');
const { CONTEXTUAL, verumTokens } = require('../server/out/verum/tokens.js');

const root = process.argv[2];
let bad = 0;
const fail = (m) => { bad++; console.log(`FAIL ${m}`); };

// The words of the grammar.
const g4 = fs.readFileSync(path.join(root, 'hs/grammar/Verum.g4'), 'utf-8');
const words = new Set([...g4.matchAll(/'([A-Za-z]+)'/g)].map(m => m[1]));
words.add('setOptions');
const identRule = /^ident\s*:([\s\S]*?);/m.exec(g4)[1];
const contextual = new Set([...identRule.matchAll(/'([A-Za-z]+)'/g)].map(m => m[1]).concat(['setOptions']));
const reserved = [...words].filter(w => !contextual.has(w));

// A sample of each contextual word's keyword use (its first occurrence is
// checked), and of its use as a name. A contextual word added to Verum.g4 fails
// here until it has samples.
const KEYWORD_USE = {
  as: 'call A.f(x) as r { }', at: 'at A { }', call: 'call A.f(x) as r', on: 'on A publishes () { }',
  to: 'transfer e to who', by: 'api A by P { }', allowing: 'call A.f(x) allowing this == P as r', checking: 'P publishes x checking { }', paying: 'P pays x paying e',
  within: 'P publishes () within t else f', invariant: 'loop (i = 0) invariant i < 3 while i < 3 { }',
  while: 'loop (i = 0) invariant i < 3 while i < 3 { }', delete: 'delete m[k]', when: 'on A publishes () when c { }',
  then: '} then {', view: 'view V { n: UInt }', events: 'events E { e(UInt) }', each: 'each [A, B] { }',
  setOptions: 'setOptions({ connectors: [ETH] })',
};
const NAME_USES = (w) => [`let ${w} = 1`, `f(${w})`, `g(a, ${w})`, `{ ${w}: 1 }`, `x.${w}`, `fn(${w}: UInt) => ${w} + 1`,
  `if x.${w} { 1 } else { 2 }`, `if ${w} { 1 } else { 2 }`, `match ${w} { _ => 1 }`];

const wasm = fs.readFileSync(require.resolve('vscode-oniguruma/release/onig.wasm')).buffer;
const onig = oniguruma.loadWASM(wasm).then(() => ({
  createOnigScanner: (s) => new oniguruma.OnigScanner(s),
  createOnigString: (s) => new oniguruma.OnigString(s),
}));
const registry = new vsctm.Registry({
  onigLib: onig,
  loadGrammar: async () => vsctm.parseRawGrammar(
    fs.readFileSync(path.join(__dirname, '../syntaxes/verum.tmLanguage.json'), 'utf-8'), 'verum.tmLanguage.json'),
});

// The clause words the grammar matches inside a line (see the TextMate
// grammar's `contextual` rules).
const CLAUSE = new Set(['as', 'to', 'allowing', 'checking', 'paying', 'within', 'invariant', 'while', 'when', 'then']);  // `then`: before `{`

const OPERATORS = new Set(['|>', '=>', '->', '==', '!=', '<=', '>=', '<', '>', '..', '+', '-', '*', '/', '%', '=']);

const isKeyword = (scopes) => scopes.some(s => /^(keyword|storage|constant\.language)\./.test(s));

// The scopes at each UTF-16 column of each line.
function scopesOf(grammar, src) {
  let state = vsctm.INITIAL;
  return src.split('\n').map(line => {
    const r = grammar.tokenizeLine(line.replace(/\r$/, ''), state);
    state = r.ruleStack;
    return (col) => (r.tokens.find(t => t.startIndex <= col && col < t.endIndex) || { scopes: [] }).scopes;
  });
}

function sampleChecks(grammar) {
  if ([...contextual].sort().join() !== [...CONTEXTUAL].sort().join()) { fail('the contextual words in server/src/verum/tokens.ts are not those of Verum.g4'); }
  for (const w of reserved) {
    const s = scopesOf(grammar, `${w} x`)[0](0);
    if (!isKeyword(s)) { fail(`reserved word \`${w}\` is not highlighted: ${s.join(' ')}`); }
    // After `.` it is a member name (the g4 `member` rule).
    for (const n of [`x.${w}`, `x.${w}(1)`, `x .${w}`, `if x.${w} { 1 } else { 2 }`]) {
      if (isKeyword(scopesOf(grammar, n)[0](n.indexOf(`.${w}`) + 1))) { fail(`the member \`${w}\` is highlighted as a keyword in \`${n}\``); }
    }
  }
  for (const w of contextual) {
    const use = KEYWORD_USE[w];
    if (use === undefined) { fail(`contextual word \`${w}\` has no keyword sample in this script`); continue; }
    const at = new RegExp(`\\b${w}\\b`).exec(use).index;
    const s = scopesOf(grammar, use)[0](at);
    if (!isKeyword(s)) { fail(`\`${w}\` is not highlighted in \`${use}\`: ${s.join(' ')}`); }
    for (const n of NAME_USES(w)) {
      const sc = scopesOf(grammar, n);
      const word = new RegExp(`\\b${w}\\b`, 'g');
      for (let m = word.exec(n); m !== null; m = word.exec(n)) {
        if (isKeyword(sc[0](m.index))) { fail(`the name \`${w}\` is highlighted as a keyword in \`${n}\``); }
      }
    }
  }
}

// The tokens the parser reads as names (under the `ident` rule).
function parse(src) {
  const lexer = new VerumLexer(new antlr4.CharStream(src, false));
  lexer.removeErrorListeners();
  const toks = [];
  for (let t = lexer.nextToken(); ; t = lexer.nextToken()) {
    if (t.channel === antlr4.Token.DEFAULT_CHANNEL) { toks.push(t); }
    if (t.type === antlr4.Token.EOF) { break; }
  }
  const laid = layout(toks);
  let i = 0;
  const parser = new VerumParser.default(new antlr4.CommonTokenStream({
    nextToken: () => laid[Math.min(i++, laid.length - 1)], _factory: lexer._factory,
  }));
  let errors = 0;
  parser.removeErrorListeners();
  parser.addErrorListener(new (class extends antlr4.ErrorListener { syntaxError() { errors++; } })());
  const tree = parser.module_();
  const names = new Set();
  const members = new Set();
  const walk = (node) => {
    if (node instanceof VerumParser.IdentContext) { names.add(node.start.tokenIndex); return; }
    if (node instanceof VerumParser.MemberContext) { members.add(node.start.tokenIndex); }
    for (const c of node.children || []) { if (c.children) { walk(c); } }
  };
  walk(tree);
  return { toks, names, members, errors };
}

// Each contextual word as a name in every position the grammar allows one
// (a parse only: shadowing and types are not the point),
// next to its keyword uses; the parser decides which is which.
function synthetic(w) {
  return `verum 0.1
fn f${w}(${w}: UInt) -> UInt = ${w} + 1
let ${w} = f${w}(2) * 3
let r${w} = { ${w}: ${w}, n: ${w} }
let q${w} = r${w}.${w} |> f${w}
let { ${w}, n } = r${w}
let t${w} = (${w}, ${w} == 1, not (${w} < 2), [${w}][0])
protocol p${w} {
  setOptions({ connectors: [ETH] })
  participant A { ${w}: UInt }
  view V { ${w}: UInt }
  at A { let a${w} = declassify(interact.${w}) }
  A publishes () {
    V.${w} = ${w}
    transfer ${w} to A
    transfer 1 to ${w}
    if ${w} > 0 and ${w} < 9 { transfer ${w} to A }
    if n == ${w} { transfer 1 to A } else { transfer 2 to A }
    let b${w} = ${w} and ${w} or not ${w}
    loop (i = 0) invariant i <= ${w} while i < ${w} {
      next i + 1
    }
  }
  A publishes ${w} {
    let c${w} = 1
  }
  fork {
    on A publishes () {
      let d${w} = 1
    }
    then
    {
      A publishes () checking { check(true) }
    }
    on A publishes () { let e${w} = 1 }
  }
  A publishes () paying ${w} within ${w} else closeTo(A, fn() => ()) {
    let z${w} = ${w}
  }
}
`;
}

function corpusChecks(grammar) {
  const dirs = [path.join(root, 'hs/t/y')].concat(
    fs.readdirSync(path.join(root, 'examples')).filter(d => d.endsWith('-verum')).map(d => path.join(root, 'examples', d)),
    fs.readdirSync(path.join(root, 'examples/verum'), { withFileTypes: true }).filter(d => d.isDirectory())
      .map(d => path.join(root, 'examples/verum', d.name)));
  const sources = [];
  for (const dir of dirs) {
    for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.verum')).sort()) {
      const p = path.join(dir, f);
      sources.push([path.relative(root, p), fs.readFileSync(p, 'utf-8')]);
    }
  }
  for (const w of contextual) { sources.push([`synthetic(${w})`, synthetic(w)]); }
  const stats = { corpus: { files: 0, hovers: 0, checked: 0, nameUses: 0, adjacent: 0 }, synthetic: { files: 0, hovers: 0, checked: 0, nameUses: 0, adjacent: 0 } };
  {
    for (const [rel, src] of sources) {
      const st = rel.startsWith('synthetic(') ? stats.synthetic : stats.corpus;
      const { toks, names, members, errors } = parse(src);
      if (errors > 0) { fail(`${rel} does not parse`); continue; }
      st.files++;
      const lines = scopesOf(grammar, src);
      // Hover describes a contextual word as a keyword exactly when the
      // parser reads it as one.
      const semantic = new Map(verumTokens(src).map(t => [t.start, t.type]));
      for (const t of toks) {
        if (!contextual.has(t.text) || t.type === VerumLexer.STRING) { continue; }
        const isName = names.has(t.tokenIndex) || members.has(t.tokenIndex);
        const h = verumHover(src, t.start);
        st.hovers++;
        // `view`, `events` and `setOptions` as keywords are the grammar's.
        const type = semantic.get(t.start);
        if (isName ? type === undefined || type === 'keyword' : type !== (['view', 'events', 'setOptions'].includes(t.text) ? undefined : 'keyword')) {
          fail(`${rel}:${t.line}:${t.column + 1}: semantic highlighting reads \`${t.text}\` as ${type}, the parser as a ${isName ? 'name' : 'keyword'}`);
        }
        if ((h !== undefined && h.kind === 'keyword') === isName) { fail(`${rel}:${t.line}:${t.column + 1}: hover reads \`${t.text}\` as a ${isName ? 'keyword' : 'name'}`); }
      }
      for (const t of toks) {
        if (t.type === antlr4.Token.EOF || t.type === VerumLexer.NL) { continue; }
        const s = lines[t.line - 1](t.column);
        const where = `${rel}:${t.line}:${t.column + 1}`;
        let ok = true, want = '';
        if (contextual.has(t.text) && t.type !== VerumLexer.IDENT) {
          // A clause word next to another clause word is ambiguous to a
          // regex (`paying within within else`): counted, not checked.
          const k = toks.indexOf(t);
          if (CLAUSE.has(t.text) && [toks[k - 1], toks[k + 1]].some(u => u && CLAUSE.has(u.text))) { st.adjacent++; continue; }
          const asName = names.has(t.tokenIndex);
          if (asName) { st.nameUses++; }
          ok = isKeyword(s) !== asName;
          want = asName ? 'a name' : 'a keyword';
        } else if (words.has(t.text) && !contextual.has(t.text)) {
          // A reserved word after `.` is a member name.
          const asMember = members.has(t.tokenIndex);
          ok = isKeyword(s) !== asMember; want = asMember ? 'a member name' : 'a keyword';
        } else if (t.type === VerumLexer.STRING) {
          ok = s.some(x => x.startsWith('string.')); want = 'a string';
        } else if (t.type === VerumLexer.NUMBER) {
          ok = s.some(x => x.startsWith('constant.numeric')); want = 'a number';
        } else if (t.type === VerumLexer.IDENT) {
          // A capitalized name is a type, constructor, participant or module;
          // a name right before `(` is a function (a call or a declaration).
          const k = toks.indexOf(t);
          const call = toks[k + 1] && toks[k + 1].text === '(' && toks[k + 1].column === t.column + t.text.length;
          if (/^[A-Z]/.test(t.text)) { ok = s.includes('entity.name.type.verum'); want = 'a type name'; }
          else if (call) { ok = s.some(x => x.startsWith('entity.name.function')); want = 'a function name'; }
          else { ok = !isKeyword(s) && !s.some(x => x.startsWith('string.') || x.startsWith('comment.')); want = 'a name'; }
        } else if (OPERATORS.has(t.text)) {
          ok = s.some(x => x.startsWith('keyword.operator')); want = 'an operator';
        } else {
          continue;
        }
        st.checked++;
        if (!ok) { fail(`${where}: \`${t.text}\` should be ${want}: ${s.join(' ')}`); }
      }
      // Comments are skipped by the lexer: every `//` outside a string
      // token starts a comment that runs to the end of its line.
      const strings = toks.filter(t => t.type === VerumLexer.STRING);
      src.split('\n').forEach((line, i) => {
        for (let c = line.indexOf('//'); c >= 0; c = line.indexOf('//', c + 1)) {
          if (strings.some(t => t.line === i + 1 && t.column <= c && c < t.column + t.text.length)) { continue; }
          const end = line.replace(/\r$/, '').length - 1;
          if (![c, end].every(x => lines[i](x).some(y => y.startsWith('comment.')))) { fail(`${rel}:${i + 1}:${c + 1}: the comment is not highlighted`); }
          st.checked++;
          break;
        }
      });
    }
  }
  for (const [k, v] of Object.entries(stats)) {
    console.log(`${k}: ${v.files} sources, ${v.checked} tokens and comments checked against the parser, ${v.nameUses} contextual words used as names; ${v.adjacent} clause words next to another not checked; ${v.hovers} contextual words hovered and given semantic tokens`);
  }
}

// The extension must contribute the language and this grammar (a regenerated
// package.json once dropped them). The ID and scope are `reach-verum` because
// the extension of an unrelated language named Verum (`.vr` files) uses `verum`.
const pkg = JSON.parse(fs.readFileSync(path.join(__dirname, '../package.json'), 'utf-8'));
const lang = ((pkg.contributes || {}).languages || []).find(l => l.id === 'reach-verum');
const gram = ((pkg.contributes || {}).grammars || []).find(g => g.language === 'reach-verum');
if (!lang || !(lang.extensions || []).includes('.verum')) { fail('vsce/package.json does not contribute the reach-verum language'); }
if (!gram || gram.scopeName !== 'source.reach-verum' || path.normalize(gram.path) !== path.normalize('./syntaxes/verum.tmLanguage.json')) {
  fail('vsce/package.json does not contribute syntaxes/verum.tmLanguage.json for reach-verum');
}
if (lang && !fs.existsSync(path.join(__dirname, '..', lang.configuration || ''))) { fail('the verum language configuration file is missing'); }

registry.loadGrammar('source.reach-verum').then(grammar => {
  sampleChecks(grammar);
  corpusChecks(grammar);
  console.log(`${reserved.length} reserved and ${contextual.size} contextual words, ${bad} failures`);
  process.exit(bad > 0 ? 1 : 0);
});
