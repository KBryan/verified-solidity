// Signature help for Verum (.verum): the parameters of the call around the
// cursor, and which of them is being written. From the same token analysis
// as completion (./completion), so it works in a call that is not closed.
//
// It has completion's limits: it does not infer types, so a call to a member
// of a value (`xs.map(`) or to the result of a call has no signature.

import {
  Analysis, Binding, BUILTIN_TYPES, builtinsOf, CLOSE, commentOrString, Completer, CompletionOptions,
  interactParticipants, isTypePosition, lex, moduleExports, OPEN,
} from './completion';
import { isKeyword } from './hover';

export interface VerumSignature {
  label: string;
  parameters: [number, number][];   // their places in the label
  documentation?: string;           // Markdown
}

export interface VerumSignatureHelp {
  signatures: VerumSignature[];
  activeSignature: number;
  // Past the last parameter when the call has too many arguments.
  activeParameter: number;
}

// The parameters of a function, as source text, and its result.
export interface Shape { params: string[]; result?: string }
export interface Callee { name: string; shape: Shape; documentation?: string }

// The functions of Array, Map and Set, as in the Reach reference
// (docs/src/rsh/compute). Array.empty is not a function.
export const MEMBER_SIGNATURES: { [ns: string]: { [f: string]: string[] } } = {
  Array: {
    all: ['(arr, f)'], and: ['(arr)'], any: ['(arr, f)'], average: ['(arr)'], concat: ['(x, y)'],
    count: ['(arr, f)'], elemType: ['(arr)'], find: ['(arr, f)'], findIndex: ['(arr, f)'],
    forEach: ['(arr, f)'], forEachWithIndex: ['(arr, f)'], imax: ['(arr)'], imin: ['(arr)'],
    includes: ['(arr, x)'], indexOf: ['(arr, x)'], iota: ['(len)'], length: ['(arr)'],
    map: ['(arr, f)'], mapWithIndex: ['(arr, f)'], max: ['(arr)'], min: ['(arr)'], or: ['(arr)'],
    product: ['(arr)'], range: ['(len)'], reduce: ['(arr, z, f)'], reduceWithIndex: ['(arr, z, f)'],
    replicate: ['(len, val)'], set: ['(arr, idx, val)'], size: ['(arr)'], slice: ['(arr, start, length)'],
    sum: ['(arr)'], withIndex: ['(arr)'], zip: ['(x, y)'],
  },
  Map: {
    new: ['(V)', '(K, V)'], reduce: ['(map, z, f)'], reduceWithKey: ['(map, z, f)'], size: ['(map)'],
    sum: ['(map)'], product: ['(map)'], or: ['(map)'], min: ['(map)'], max: ['(map)'], includes: ['(map, x)'],
  },
  Set: { new: ['()'] },
};

const TYPE_SIGNATURES: { [type: string]: string } = {
  Array: '(T, n)', Bytes: '(n)', Maybe: '(T)', Either: '(T, U)',
};

// Built-ins that take any number of arguments.
const VARIADIC = new Set(['digest', 'sha256']);

// Source text on one line, without its comments.
export function flat(src: string): string {
  const T = lex(src);
  let out = '';
  T.forEach((t, i) => {
    const prev = T[i - 1];
    if (t.kind === 'nl') {
      // A newline in braces separates fields.
      if (prev !== undefined && prev.text !== '{' && T[i + 1] !== undefined && T[i + 1].text !== '}') { out += ', '; }
      return;
    }
    if (prev !== undefined && t.start > prev.end && !out.endsWith(' ') && prev.text !== '(' && t.text !== ')') { out += ' '; }
    out += t.text;
  });
  return out;
}

// The parameters and result written in `src`, from its first `(`: `(T) -> R`
// or `fn f(a: T) -> R`. Undefined if there is no complete parameter list.
export function shapeOf(src: string): Shape | undefined {
  const T = lex(src);
  const o = T.findIndex(t => t.text === '(');
  if (o < 0) { return undefined; }
  const params: string[] = [];
  let depth = 0;
  let start = T[o].end;
  for (let j = o; j < T.length; j++) {
    const t = T[j];
    if (t.kind !== 'sym') { continue; }
    if (OPEN.has(t.text)) { depth++; }
    const closing = CLOSE.has(t.text);
    if (depth === 1 && (t.text === ',' || closing)) {
      const p = flat(src.slice(start, t.start));
      if (p !== '') { params.push(p); }
      start = t.end;
    }
    if (closing && --depth === 0) {
      return { params, result: T[j + 1]?.text === '->' ? flat(src.slice(T[j + 1].end)) : undefined };
    }
  }
  return undefined;
}

// The shape of a value of type `type`, if it is a function type or an alias
// of one.
export function functionType(a: Analysis, type: string, depth: number = 0): Shape | undefined {
  const T = lex(type);
  if (T[0]?.text === '(') {
    const s = shapeOf(type);
    return s?.result === undefined ? undefined : s;
  }
  const alias = T.length === 1 && depth < 8 ? a.types.get(type.trim()) : undefined;
  return alias === undefined ? undefined : functionType(a, alias.slice(alias.indexOf('=') + 1), depth + 1);
}

// The payload of a constructor `Name(T)`.
export function constructor(a: Analysis, name: string): Callee | undefined {
  const type = a.ctors.get(name);
  const src = type === undefined ? undefined : a.types.get(type);
  if (src === undefined) { return undefined; }
  const T = lex(src);
  const i = T.findIndex((t, j) => t.text === name && (T[j - 1]?.text === '|' || T[j - 1]?.text === '=') && T[j + 1]?.text === '(');
  const shape = i < 0 ? undefined : shapeOf(src.slice(T[i].end));
  return shape && { name, shape: { params: shape.params }, documentation: `A constructor of \`${type}\`.` };
}

// The function a binding is declared as, in its own file.
export function bound(a: Analysis, b: Binding, opts: CompletionOptions): Callee | undefined {
  const i = a.T.findIndex(t => t.start === b.start);
  const callee = (shape: Shape | undefined, documentation?: string): Callee | undefined => shape && { name: b.name, shape, documentation };
  if (b.detail === 'let') {
    if (a.text(i + 1) !== '=' || a.text(i + 2) !== 'fn') { return undefined; }
    const s = shapeOf(a.src.slice(a.T[i + 2].start));
    return callee(s && { params: s.params });
  }
  if (b.detail === 'parameter') {
    if (a.text(i + 1) !== ':') { return undefined; }
    const end = a.T[Math.min(a.skipType(i + 2), a.T.length) - 1].end;
    return callee(functionType(a, a.src.slice(a.T[i + 1].end, end)));
  }
  if (b.detail === 'returns the API call\'s result') {
    // The `k` of `call A.f(x) ... as k` or `on api A.f(x) ... as k`.
    const items = a.itemBack(i);
    const j = items.filter(x => (a.text(x) === 'call' || a.text(x) === 'api') && a.text(x + 2) === '.').pop();
    if (j === undefined) { return undefined; }
    const [api, f] = [a.text(j + 1) as string, a.text(j + 3) as string];
    const field = a.decls.get(api)?.fields.filter(x => x.name === f)[0];
    const result = field && functionType(a, field.detail)?.result;
    return callee(result === undefined ? undefined : { params: [result] }, `Returns the result of \`${api}.${f}\` to the caller.`);
  }
  const from = /^from "(.*)"$/.exec(b.detail || '');
  if (from) { return exported(from[1], b.name, opts); }
  return b.what === 'function' ? callee(shapeOf(b.detail || '')) : undefined;
}

// The function or constructor `name` of an imported file.
export function exported(path: string, name: string, opts: CompletionOptions): Callee | undefined {
  const src = opts.readImport && opts.readImport(path);
  const e = src === undefined ? undefined : moduleExports(path, src).filter(x => x.label === name)[0];
  if (src === undefined || e?.at === undefined) { return undefined; }
  const at = e.at;
  const documentation = `From \`${path}\`.`;
  if (!path.endsWith('.verum')) {
    // `export const f = (a, b) =>` or `export function f(a, b) {`, with plain parameters.
    const m = /^\s*(?:=\s*\(([^(){}[\]]*)\)\s*=>|\(([^(){}[\]]*)\)\s*\{)/.exec(src.slice(at.end));
    const params = m && (m[1] ?? m[2]).split(',').map(p => p.trim()).filter(p => p !== '');
    return params ? { name, shape: { params }, documentation } : undefined;
  }
  const a = new Analysis(src, -1);
  if (e.kind === 'constructor') { return constructor(a, name); }
  const b = a.bindings.filter(x => x.start === at.start)[0];
  // Not what the file itself imports: that is not exported.
  const c = b && bound(a, b, {});
  return c && { ...c, documentation };
}

function builtin(name: string, opts: CompletionOptions): Callee | undefined {
  const b = builtinsOf(opts).filter(x => x.name === name)[0];
  if (b !== undefined && b.detail.startsWith(`${name}(`)) {
    return { name, shape: shapeOf(b.detail) as Shape, documentation: b.doc };
  }
  if (!Object.prototype.hasOwnProperty.call(TYPE_SIGNATURES, name)) { return undefined; }
  return { name, shape: shapeOf(TYPE_SIGNATURES[name]) as Shape, documentation: BUILTIN_TYPES.filter(t => t[0] === name)[0]?.[1] };
}

const some = (c: Callee | undefined): Callee[] => c === undefined ? [] : [c];

// What the `(` at index o calls.
//   'group': nothing, it only groups, so the call around it is the one.
//   []: something without a known signature, or a declaration.
function callees(a: Analysis, o: number, offset: number, opts: CompletionOptions): Callee[] | 'group' {
  const T = a.T;
  const h = o - 1;
  const head = T[h];
  if (head === undefined) { return 'group'; }
  if (head.kind !== 'word') { return head.text === ')' || head.text === ']' ? [] : 'group'; }
  const name = head.text;
  const prev = a.text(h - 1);
  const c = new Completer(a, offset, opts);
  if (prev === '.') {
    const dot = h - 1;
    const obj = T[dot - 1];
    if (obj === undefined) { return []; }
    if (obj.text === ')') {
      // `Maybe(T).Some(x)`, `Either(T, U).Left(x)`: the payload's type.
      const p = a.open(dot - 1);
      const type = a.text(p - 1) as string;
      const n = ({ Maybe: ['Some', 'None'], Either: ['Left', 'Right'] } as { [t: string]: string[] })[type]?.indexOf(name) ?? -1;
      const args = n < 0 ? undefined : shapeOf(a.src.slice(T[p].start, obj.end));
      if (args === undefined) { return []; }
      return [{ name: `${type}(${args.params.join(', ')}).${name}`, shape: { params: name === 'None' ? [] : args.params.slice(n, n + 1) } }];
    }
    if (obj.kind !== 'word') { return []; }
    if (obj.text === 'interact') {
      const out: Callee[] = [];
      for (const p of interactParticipants(a, dot, a.stackAt[h])) {
        const fields = new Completer(a, offset, opts);
        fields.interactFields(p);
        const f = fields.result().filter(x => x.label === name)[0];
        const shape = f?.detail === undefined ? undefined : functionType(a, f.detail);
        if (shape !== undefined) { out.push({ name: `interact.${name}`, shape }); }
      }
      return out;
    }
    if (a.text(dot - 2) === '.') { return []; }
    const full = `${obj.text}.${name}`;
    const d = a.decls.get(obj.text);
    if (d !== undefined) {
      const f = d.fields.filter(x => x.name === name)[0];
      const shape = f === undefined || d.what === 'participant' || d.what === 'interface' ? undefined
        : d.what === 'events' ? shapeOf(f.detail) : functionType(a, f.detail);
      return shape === undefined ? [] : [{ name: full, shape }];
    }
    const own = Object.prototype.hasOwnProperty;
    if (own.call(MEMBER_SIGNATURES, obj.text)) {
      const sigs = MEMBER_SIGNATURES[obj.text];
      return own.call(sigs, name) ? sigs[name].map(s => ({ name: full, shape: shapeOf(s) as Shape })) : [];
    }
    const m = c.visible().filter(b => b.what === 'module' && b.name === obj.text)[0];
    const e = m?.path === undefined ? undefined : exported(m.path, name, opts);
    return e === undefined ? [] : [{ ...e, name: full }];
  }

  if (isKeyword(T, h)) { return 'group'; }
  if (prev === 'fn') { return []; }
  const outer = a.stackAt[h][a.stackAt[h].length - 1];
  if (outer?.ch === '{' && outer.kind === 'events') { return []; }
  if (isTypePosition(a, h)) {
    return Object.prototype.hasOwnProperty.call(TYPE_SIGNATURES, name) ? some(builtin(name, opts)) : [];
  }
  if (prev === '|') {
    const items = a.itemTokens(h);
    if (items[0]?.text === 'type' || (items[0]?.text === 'pub' && items[1]?.text === 'type')) { return []; }
  }
  const b = c.visible().filter(x => x.name === name).pop();
  if (b !== undefined) {
    // `Q(x, y)` in `unknowable(P, Q(x, y))` is not a call.
    return b.what === 'participant' ? 'group' : some(bound(a, b, opts));
  }
  return some(constructor(a, name) || builtin(name, opts));
}

// Whether the call whose `(` is at index o has its first argument before a
// `|>`: `x |> f(y)` is `f(x, y)`.
export function piped(a: Analysis, o: number): boolean {
  const after = a.text(a.close(o) + 1);
  if (after === '.' || after === '(' || after === '[') { return false; }
  let j = o - 1;
  while (j > 0) {
    if (a.T[j].kind === 'sym' && CLOSE.has(a.T[j].text)) {
      j = a.open(j) - 1;
      if (j < 0) { return false; }
    } else if (a.text(j - 1) === '.') {
      j -= 2;
    } else {
      break;
    }
  }
  return a.text(j - 1) === '|>';
}

function render(c: Callee): VerumSignature {
  let label = `${c.name}(`;
  const parameters = c.shape.params.map((p, i): [number, number] => {
    if (i > 0) { label += ', '; }
    label += p;
    return [label.length - p.length, label.length];
  });
  label += c.shape.result === undefined ? ')' : `) -> ${c.shape.result}`;
  return { label, parameters, documentation: c.documentation };
}

// The signatures of the innermost call around `offset` (in UTF-16 code units)
// in the Verum source `src`, or undefined if there is none to show.
export function verumSignatureHelp(src: string, offset: number, opts: CompletionOptions = {}): VerumSignatureHelp | undefined {
  offset = Math.max(0, Math.min(offset, src.length));
  const lineStart = src.lastIndexOf('\n', offset - 1) + 1;
  const inside = commentOrString(src.slice(lineStart, offset));
  if (inside?.kind === 'comment') { return undefined; }
  // In a string, the argument is the one the string starts.
  if (inside !== undefined) { offset = lineStart + inside.start; }

  const T = lex(src);
  const next = T.findIndex(t => t.end > offset);
  const k = next < 0 ? T.length : next;
  const a = new Analysis(src, k);
  for (const s of a.stackAt[k].slice().reverse()) {
    // A block's code is not an argument, but a record's fields are.
    if (s.ch === '{' && s.kind !== 'expr') { return undefined; }
    if (s.ch !== '(') { continue; }
    const cs = callees(a, s.idx, offset, opts);
    if (cs === 'group') { continue; }

    const all = cs.map(render);
    const signatures = all.filter((x, i) => all.findIndex(y => y.label === x.label) === i);
    if (signatures.length === 0) { return undefined; }
    let n = piped(a, s.idx) ? 1 : 0;
    for (let j = s.idx + 1; j < k; j++) {
      if (T[j].kind === 'sym' && OPEN.has(T[j].text)) { j = a.close(j); } else if (T[j].text === ',') { n++; }
    }
    const last = signatures[0].parameters.length - 1;
    if (last >= 0 && (VARIADIC.has(cs[0].name) || cs[0].shape.params[last] === '...')) { n = Math.min(n, last); }
    const fits = signatures.findIndex(x => x.parameters.length > n);
    return { signatures, activeSignature: Math.max(fits, 0), activeParameter: n };
  }
  return undefined;
}
