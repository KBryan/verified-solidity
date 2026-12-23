// Go to definition for Verum (.verum), from the same token analysis as
// completion (./completion) and hover (./hover), and with their limits: it
// works in a file that does not parse, and does not infer types, so a member
// of a value (`r.f`) has no definition. Neither do keywords and built-ins.

import { Analysis, Completer, CompletionOptions, isTypePosition, interactParticipants, lex, moduleExports, Span } from './completion';
import { isKeyword, isRefinement, wordAt } from './hover';

export interface VerumDefinition extends Span {
  // The file as the import writes it, or undefined for the document itself.
  path?: string;
}

// The declarations of the field `name` in a participant or interface, or in
// the interfaces it includes.
function fieldOf(a: Analysis, owner: string, name: string, seen: Set<string> = new Set()): Span[] {
  const d = a.decls.get(owner);
  if (d === undefined || seen.has(owner)) { return []; }
  seen.add(owner);
  const own = d.fields.filter(f => f.name === name && f.at !== undefined).map(f => f.at as Span);
  if (own.length > 0) { return own; }
  return d.spreads.reduce((out: Span[], s) => out.concat(fieldOf(a, s, name, seen)), []);
}

function exported(path: string, name: string, opts: CompletionOptions): VerumDefinition[] {
  const src = opts.readImport && opts.readImport(path);
  if (src === undefined) { return []; }
  return moduleExports(path, src).filter(e => e.label === name && e.at !== undefined)
    .slice(0, 1).map(e => ({ ...(e.at as Span), path }));
}

// The definitions of the word (or imported file) at `offset`, in UTF-16 code
// units. There can be several: `interact.f` in `each [P, Q]` is a field of
// each participant.
export function verumDefinition(src: string, offset: number, opts: CompletionOptions = {}): VerumDefinition[] {
  const T = lex(src);
  const file = T.findIndex(t => t.kind === 'string' && t.start <= offset && offset <= t.end);
  if (file > 0 && T[file - 1].text === 'import') {
    const path = T[file].text.slice(1, -1).replace(/\\(.)/g, '$1');
    return opts.readImport && opts.readImport(path) !== undefined ? [{ path, start: 0, end: 0 }] : [];
  }
  const k = wordAt(T, offset);
  if (k < 0 || isKeyword(T, k)) { return []; }
  const t = T[k];
  const here = [{ start: t.start, end: t.end }];
  const a = new Analysis(src, k);
  const visible = new Completer(a, t.start, opts).visible();
  const stack = a.stackAt[k];
  const inner = stack[stack.length - 1];

  if (a.text(k - 1) === '.') {
    const obj = a.text(k - 2) as string;
    if (T[k - 2]?.kind !== 'word') { return []; }
    if (obj === 'interact') {
      const all = interactParticipants(a, k - 1, stack).reduce((out: Span[], p) => out.concat(fieldOf(a, p, t.text)), []);
      // Participants can share an interface's field.
      return all.filter((s, i) => all.findIndex(x => x.start === s.start) === i);
    }
    if (a.text(k - 3) === '.') { return []; }
    const d = a.decls.get(obj);
    if (d !== undefined) { return d.what === 'participant' || d.what === 'interface' ? [] : fieldOf(a, obj, t.text); }
    const m = visible.filter(b => b.what === 'module' && b.name === obj)[0];
    return m?.path === undefined ? [] : exported(m.path, t.text, opts);
  }

  // The rest is in the order of hover's describeName.
  for (const s of stack.slice().reverse()) {
    if (a.text(s.idx + 1) === t.text && a.text(k + 1) !== ':' && isRefinement(a, s.idx)) {
      const v = T[s.idx + 1];
      return [{ start: v.start, end: v.end }];
    }
  }
  if (inner?.ch === '{') {
    if (inner.idx === k - 1 && isRefinement(a, inner.idx)) { return here; }
    if (a.text(k + 1) === ':') { return inner.kind === 'fields' || inner.kind === 'typefields' ? here : []; }
    if (inner.kind === 'events' && a.text(k + 1) === '(') { return here; }
  }
  const type = a.typeAt.get(t.text);
  if (type !== undefined && isTypePosition(a, k)) { return [type]; }
  const b = a.bindings.filter(x => x.start === t.start)[0] || visible.filter(x => x.name === t.text).pop();
  if (b !== undefined) {
    const from = /^from "(.*)"$/.exec(b.detail || '');
    const target = from ? exported(from[1], t.text, opts) : [];
    return target.length > 0 ? target : [{ start: b.start, end: b.end }];
  }
  const at = a.decls.get(t.text)?.at || a.ctorAt.get(t.text) || type;
  return at === undefined ? [] : [at];
}
