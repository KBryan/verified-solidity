// The editor parser for Verum (.verum): the parser ANTLR generates from the
// normative grammar hs/grammar/Verum.g4 (in ./gen, regenerated and checked
// by scripts/check-verum-editor-parser.sh), behind the layout rule that
// grammar documents.
//
// It checks syntax only, as you type, without running the compiler: the
// semantic rules (shadowing, recursion, where steps may appear, refinements,
// types) are the compiler's, hs/src/Reach/Verum.

import { CharStream, CommonTokenStream, ErrorListener, Lexer, PredictionMode, Recognizer, Token } from 'antlr4';
import VerumLexer from './gen/VerumLexer';
import VerumParser, { Module_Context } from './gen/VerumParser';

// The layout rule, as in Verum.g4 and Reach.Verum.Lexer.layout (and
// scripts/check-verum-grammar.py): which newlines the parser sees.
const CONT_END = new Set([
  '(', '[', '{', ',', '=', '=>', '->', '|>', '+', '-', '*', '/', '%',
  '==', '!=', '<', '<=', '>', '>=', ':', '|', '.', '..',
  'and', 'or', 'not', 'else',
]);
const CONT_START = new Set([
  '|>', '.', ')', ']', '{', '|', 'else', 'and', 'or', 'publishes',
  'allowing', 'checking', 'paying', 'within', 'invariant', 'while', 'as', 'when',
  'then',
]);

export function layout(toks: Token[]): Token[] {
  const out: Token[] = [];
  const stack: string[] = [];
  let prev: string | undefined = undefined;
  toks.forEach((t, i) => {
    if (t.type === VerumLexer.NL) {
      if (stack.length > 0 && stack[stack.length - 1] !== '{') { return; }
      if (prev === undefined || prev === '\n' || CONT_END.has(prev)) { return; }
      let j = i + 1;
      while (j < toks.length && toks[j].type === VerumLexer.NL) { j++; }
      const nxt = j < toks.length ? toks[j] : undefined;
      // A string literal never matches a symbol or keyword; EOF continues nothing.
      if (nxt !== undefined && nxt.type !== VerumLexer.STRING && nxt.type !== Token.EOF && CONT_START.has(nxt.text)) { return; }
      out.push(t);
      prev = '\n';
      return;
    }
    if (t.text === '(' || t.text === '[' || t.text === '{') {
      stack.push(t.text);
    } else if (t.text === ')' || t.text === ']' || t.text === '}') {
      stack.pop();
    }
    out.push(t);
    // A word after `.` is a member name (`xs.reduce`), even a keyword.
    prev = t.type === VerumLexer.STRING ? '<string>'
      : prev === '.' && /^[A-Za-z_]/.test(t.text) ? '<member>'
      : t.text;
  });
  return out;
}

// Replays the laid-out tokens; the last one is the lexer's EOF. The stream
// only calls nextToken (its typings ask for a Lexer).
// Error recovery makes the tokens it inserts with the source's _factory, so
// the source carries the lexer's (without it a typo throws).
class ListSource {
  private i = 0;
  constructor(private readonly toks: Token[], readonly _factory: unknown) { }
  nextToken(): Token {
    const t = this.toks[Math.min(this.i, this.toks.length - 1)];
    this.i++;
    return t;
  }
}

export interface SyntaxError {
  line: number;       // 1-based
  column: number;     // 0-based, in UTF-16 code units (as LSP positions)
  length: number;     // of the offending text, at least 1
  message: string;
  warning?: boolean;  // the file was not checked (see MAX_DEPTH)
}

// The parser is recursive descent, about ten calls deep per bracket, and
// overflows the stack near 600 nested brackets; past this depth the file is
// left to the compiler rather than half-checked.
export const MAX_DEPTH = 200;
// Full LL prediction is super-linear in nested `if ... else` (about 0.1 s
// at 10 levels, 2 s at 50); past this bracket depth at an `if`, an error
// SLL reports is not rechecked with LL (see below).
export const MAX_LL_IF_DEPTH = 16;
const notChecked = (why: string): SyntaxError[] =>
  [{ line: 1, column: 0, length: 1, message: `${why}; the editor does not check this file, the compiler still does`, warning: true }];

class Collect<T> extends ErrorListener<T> {
  readonly errors: SyntaxError[] = [];
  syntaxError(_r: Recognizer<T>, offending: T, line: number, column: number, msg: string): void {
    const tok = offending as unknown as Token | undefined;
    const text = tok && typeof tok === 'object' && tok.type !== Token.EOF ? tok.text : '';
    // A newline token's text is the line break: point at the end of the line.
    const length = text && !text.includes('\n') ? text.length : 1;
    this.errors.push({ line, column, length, message: readable(msg) });
  }
}

// ANTLR writes a newline token as '\n' and lists every alternative it
// expected; long lists say nothing a reader can use.
function readable(msg: string): string {
  let m = msg.replace(/'\\r?\\n'/g, 'end of line').replace(/\bNL\b/g, 'end of line');
  const exp = /^(.*) expecting \{([^}]*)\}$/.exec(m);
  if (exp && exp[2].split(',').length > 6) { m = exp[1]; }
  return m;
}

// The syntax errors in a Verum source, the first one only: after it, the
// parser's error recovery mostly reports consequences of the first.
export function verumSyntaxErrors(src: string): SyntaxError[] {
  return check(src).errors;
}

// The parse tree of a source without syntax errors, or undefined. Its tokens'
// offsets are UTF-16 code units.
export function verumTree(src: string): Module_Context | undefined {
  const { errors, tree } = check(src);
  return errors.length === 0 ? tree : undefined;
}

function check(src: string): { errors: SyntaxError[]; tree?: Module_Context } {
  const errs = new Collect<number>();
  // Without decoding to code points, columns count UTF-16 code units, as
  // LSP positions do, so a non-BMP character in a string or comment does
  // not shift the rest of its line.
  const lexer = new VerumLexer(new CharStream(src, false));
  lexer.removeErrorListeners();
  lexer.addErrorListener(errs);
  const toks: Token[] = [];
  for (let t = lexer.nextToken(); ; t = lexer.nextToken()) {
    if (t.channel === Token.DEFAULT_CHANNEL) { toks.push(t); }
    if (t.type === Token.EOF) { break; }
  }
  let depth = 0;
  let ifDepth = 0;
  for (const t of toks) {
    if (t.text === 'if' && t.type !== VerumLexer.STRING) { ifDepth = Math.max(ifDepth, depth); }
    if (t.text === '(' || t.text === '[' || t.text === '{') {
      if (++depth > MAX_DEPTH) { return { errors: notChecked(`brackets nest more than ${MAX_DEPTH} deep`) }; }
    } else if (t.text === ')' || t.text === ']' || t.text === '}') {
      depth = Math.max(0, depth - 1);
    }
  }
  const laid = layout(toks);
  const factory = (lexer as unknown as { _factory: unknown })._factory;
  // Two stages: SLL prediction is fast, and a parse without errors is
  // conclusive; only on an error does full LL parse again, since SLL also
  // reports errors in some valid sources (6 of the 11,722 edited corpus
  // sources). LL alone is super-linear in nested `if ... else`, where the
  // statement and expression forms of `if` compete, so a deeply nested one
  // with an SLL error is left to the compiler rather than block the editor
  // or show an error that may be false.
  let tree: Module_Context | undefined;
  const parse = (mode: number): SyntaxError[] => {
    const perrs = new Collect<Token>();
    const parser = new VerumParser(new CommonTokenStream(new ListSource(laid, factory) as unknown as Lexer));
    parser.removeErrorListeners();
    parser.addErrorListener(perrs);
    parser._interp.predictionMode = mode;
    tree = parser.module_();
    return perrs.errors;
  };
  let perrs: SyntaxError[];
  try {
    perrs = parse(PredictionMode.SLL);
    if (perrs.length > 0) {
      if (ifDepth > MAX_LL_IF_DEPTH) { return { errors: notChecked(`an \`if\` nests more than ${MAX_LL_IF_DEPTH} deep`) }; }
      perrs = parse(PredictionMode.LL);
    }
  } catch (e) {
    // Deep nesting without brackets (`not not ... not`) can still overflow.
    if (e instanceof RangeError) { return { errors: notChecked('the file nests too deeply') }; }
    throw e;
  }
  const all = errs.errors.concat(perrs);
  all.sort((a, b) => a.line - b.line || a.column - b.column);
  return { errors: all.slice(0, 1), tree };
}
