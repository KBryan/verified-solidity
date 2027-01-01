// The document outline of Verum (.verum): its declarations, and the steps of
// its protocols, as a tree. Like completion (./completion) it reads tokens,
// so it works in a file that does not parse.

import { Analysis, isName, isSep, OPEN, Span } from './completion';
import { isKeyword } from './hover';

export type OutlineKind =
  | 'module' | 'value' | 'function' | 'data' | 'record' | 'alias' | 'constructor'
  | 'interface' | 'protocol' | 'participant' | 'field' | 'method' | 'event'
  | 'block'    // `at`, `each`, `loop`, `reduce`, `fork`
  | 'step';    // what a participant or caller does, or a time limit

export interface VerumSymbol extends Span {
  name: string;     // never empty
  detail: string;
  kind: OutlineKind;
  selection: Span;  // the name, inside the symbol's own span
  children: VerumSymbol[];
}

const MAX_TEXT = 80;
const CLAUSES = new Set(['allowing', 'checking', 'paying', 'within', 'when', 'as', 'then', 'invariant', 'while', 'publishes', 'pays']);

class Outline {
  private readonly a: Analysis;
  constructor(src: string) { this.a = new Analysis(src, -1); }

  all(): VerumSymbol[] { return this.block(0, this.a.T.length); }

  private is(k: number, ...words: string[]): boolean { return words.includes(this.a.text(k) as string); }
  private opens(k: number): boolean { const t = this.a.T[k]; return t !== undefined && t.kind === 'sym' && OPEN.has(t.text); }
  // The index after the token at k, or after the group it opens.
  private after(k: number, end: number): number { return this.opens(k) ? Math.min(this.a.close(k) + 1, end) : k + 1; }
  // The first token from k at the item's own level that satisfies ok, or end.
  private find(k: number, end: number, ok: (j: number) => boolean): number {
    while (k < end && !ok(k)) { k = this.after(k, end); }
    return Math.min(k, end);
  }

  // The source of tokens [from, to) on one line, without comments.
  private text(from: number, to: number): string {
    const T = this.a.T;
    let out = '';
    for (let j = from; j < to && out.length <= MAX_TEXT; j++) {
      if (T[j].kind === 'nl') { continue; }
      out += (j > from && T[j].start > T[j - 1].end ? ' ' : '') + T[j].text;
    }
    return out.length > MAX_TEXT ? out.slice(0, MAX_TEXT - 3) + '...' : out;
  }

  // A symbol for tokens [from, to), named by those of [n, m).
  private symbol(kind: OutlineKind, name: string, detail: string, from: number, to: number, n: number, m: number, children: VerumSymbol[] = []): VerumSymbol {
    const T = this.a.T;
    return { kind, name, detail, start: T[from].start, end: T[to - 1].end, selection: { start: T[n].start, end: T[m - 1].end }, children };
  }

  // The symbols of the items in tokens [from, to).
  private block(from: number, to: number): VerumSymbol[] {
    const out: VerumSymbol[] = [];
    for (let i = from; i < to;) {
      if (isSep(this.a.T[i])) { i++; continue; }
      const end = this.find(i, to, j => isSep(this.a.T[j]));
      // The time limit of a `fork` or `reduce` continues its last case's line.
      const limit = this.is(i, 'on') && isKeyword(this.a.T, i) ? this.find(i, end, j => this.is(j, 'within') && isKeyword(this.a.T, j)) : end;
      out.push(...this.item(i, limit));
      if (limit < end) { out.push(...this.item(limit, end)); }
      i = end;
    }
    return out;
  }

  // The symbols in the blocks of tokens [from, to), at their own level.
  private inner(from: number, to: number): VerumSymbol[] {
    const out: VerumSymbol[] = [];
    for (let j = from; j < to; j = this.after(j, to)) {
      if (this.is(j, '{') && this.opens(j)) { out.push(...this.block(j + 1, Math.min(this.a.close(j), to))); }
    }
    return out;
  }

  private item(from: number, to: number): VerumSymbol[] {
    const { T } = this.a;
    const i = this.is(from, 'pub') && from + 1 < to ? from + 1 : from;
    const named = i + 1 < to && isName(T[i + 1]);
    const n = i + 1;
    if (isKeyword(T, i)) {
      switch (T[i].text) {
        case 'import': return this.importItem(i, from, to);
        case 'let': return this.letItem(i, from, to);
        case 'fn': {
          if (!named) { break; }
          const body = this.find(n + 1, to, j => this.is(j, '=', '{'));
          return [this.symbol('function', T[n].text, this.text(n + 1, body), from, to, n, n + 1, this.inner(body, to))];
        }
        case 'type': return named ? [this.typeItem(n, from, to)] : [];
        case 'interface':
        case 'participant':
        case 'api':
        case 'view':
        case 'events': {
          if (!named) { return []; }
          const o = this.a.declBody(i);
          return [this.symbol(T[i].text === 'interface' ? 'interface' : 'participant', T[n].text, T[i].text, from, to, n, n + 1, this.is(o, '{') && o < to ? this.fields(o) : [])];
        }
        case 'protocol':
          return named ? [this.symbol('protocol', T[n].text, 'protocol', from, to, n, n + 1, this.inner(n + 1, to))] : [];
        case 'at':
        case 'each':
        case 'fork': return [this.step('block', i, this.find(i, to, j => this.is(j, '{')), to)];
        case 'loop':
        case 'reduce': {
          const state = this.is(n, '(') && n < to ? this.a.groupNames(n, j => this.is(j + 1, '=')).map(t => t.text) : [];
          return [this.symbol('block', T[i].text, state.join(', '), from, to, i, i + 1, this.inner(n, to))];
        }
        case 'call':
        case 'within': return [this.step('step', i, this.find(n, to, j => this.is(j, '{', 'else') || (CLAUSES.has(T[j].text) && isKeyword(T, j))), to)];
        case 'on': return [this.caseItem(i, to)];
      }
    } else {
      const verb = this.find(i, to, j => this.is(j, 'publishes', 'pays') && isKeyword(T, j));
      if (verb < to) { return [this.step('step', i, this.verbEnd(verb, to), to)]; }
    }
    // Not a symbol itself: `if`, `match`, a match's arm, an expression.
    return this.inner(i, to);
  }

  // The index after what follows `publishes` or `pays`.
  private verbEnd(verb: number, to: number): number {
    if (this.is(verb, 'publishes')) { return verb + 1 < to && !this.is(verb + 1, '{') ? this.after(verb + 1, to) : verb + 1; }
    return this.find(verb + 1, to, j => this.is(j, '{') || (CLAUSES.has(this.a.T[j].text) && isKeyword(this.a.T, j)));
  }

  // A step named by its own first tokens, [i, m).
  private step(kind: OutlineKind, i: number, m: number, to: number): VerumSymbol {
    return this.symbol(kind, this.text(i, m), '', i, to, i, m, this.inner(m, to));
  }

  // `on api A.f(x) ...`, or `on P { local code } publishes x ...`.
  private caseItem(i: number, to: number): VerumSymbol {
    const { T } = this.a;
    const head = this.find(i + 1, to, j => this.is(j, '{') || (CLAUSES.has(T[j].text) && isKeyword(T, j)));
    const verb = this.is(i + 1, 'api') ? to : this.find(head, to, j => this.is(j, 'publishes') && isKeyword(T, j));
    const published = verb < to ? ' ' + this.text(verb, this.verbEnd(verb, to)) : '';
    return this.symbol('step', this.text(i, head) + published, '', i, to, i, head, this.inner(head, to));
  }

  private importItem(i: number, from: number, to: number): VerumSymbol[] {
    const { T } = this.a;
    const file = T[i + 1];
    if (i + 1 >= to || file.kind !== 'string') { return []; }
    return this.is(i + 2, 'as') && i + 3 < to && isName(T[i + 3])
      ? [this.symbol('module', T[i + 3].text, file.text, from, to, i + 3, i + 4)]
      : [this.symbol('module', file.text, this.text(i + 2, to), from, to, i + 1, i + 2)];
  }

  private letItem(i: number, from: number, to: number): VerumSymbol[] {
    const { T } = this.a;
    const eq = this.find(i + 1, to, j => this.is(j, '='));
    const children = this.inner(eq, to);
    const p = i + 1;
    if (p < to && isName(T[p]) && T[p].text !== '_') {
      const isFn = eq + 1 < to && this.is(eq + 1, 'fn');
      const detail = isFn ? this.text(eq + 2, this.find(eq + 2, to, j => this.is(j, '=>', '{'))) : '';
      return [this.symbol(isFn ? 'function' : 'value', T[p].text, detail, from, to, p, p + 1, children)];
    }
    // A pattern's names share the item, so each spans only itself.
    const names = p < to && this.is(p, '(', '{') ? this.a.allNames(p) : [];
    return names.map(t => ({ kind: 'value' as OutlineKind, name: t.text, detail: '', start: t.start, end: t.end, selection: { start: t.start, end: t.end }, children: [] as VerumSymbol[] })).concat(children);
  }

  private typeItem(n: number, from: number, to: number): VerumSymbol {
    const { T } = this.a;
    const body = Math.min(n + 2, to);
    const bar = (j: number): boolean => this.is(j, '|');
    if (this.find(body, to, bar) < to) {
      const ctors: VerumSymbol[] = [];
      for (let j = body; j < to;) {
        const end = this.find(j, to, bar);
        if (j < end && isName(T[j])) { ctors.push(this.symbol('constructor', T[j].text, this.text(j + 1, end), j, end, j, j + 1)); }
        j = end + 1;
      }
      return this.symbol('data', T[n].text, 'type', from, to, n, n + 1, ctors);
    }
    const fields = body < to && this.is(body, '{') && this.find(body + 1, this.a.close(body), bar) >= this.a.close(body) ? this.fields(body) : [];
    return fields.length > 0
      ? this.symbol('record', T[n].text, 'type', from, to, n, n + 1, fields)
      : this.symbol('alias', T[n].text, this.text(body, to), from, to, n, n + 1);
  }

  // The fields `f: T`, or the events `f(T)`, in the group that opens at o.
  private fields(o: number): VerumSymbol[] {
    const { T } = this.a;
    const out: VerumSymbol[] = [];
    const c = this.a.close(o);
    for (let j = o + 1; j < c;) {
      if (isSep(T[j]) || this.is(j, ',')) { j++; continue; }
      const end = this.find(j, c, k => isSep(T[k]) || this.is(k, ','));
      if (T[j].kind === 'word' && j + 1 < end && (this.a.isLabel(j) || this.is(j + 1, '('))) {
        const type = this.a.isLabel(j) ? this.a.fieldType(j) : j + 1;
        const kind = type === j + 1 ? 'event' : this.find(type, end, k => this.is(k, '->')) < end ? 'method' : 'field';
        out.push(this.symbol(kind, T[j].text, this.text(type, end), j, end, j, j + 1));
      }
      j = Math.max(end, j + 1);
    }
    return out;
  }
}

// The outline of the Verum source `src`, in its order. Offsets are in UTF-16
// code units, and a symbol's children are inside its span.
export function verumOutline(src: string): VerumSymbol[] { return new Outline(src).all(); }
