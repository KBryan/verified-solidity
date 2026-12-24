// Rename symbol for Verum (.verum): replaces the references that
// ./references finds. A rename must be complete and keep the program's
// meaning, so unlike the other features this one refuses, with a reason,
// when it cannot tell: the files it edits must parse, the new name must not
// collide with another, and the references of the renamed program must be
// the ones it edited. The uses in .rsh files and frontends are not renamed.

import { ParserRuleContext } from 'antlr4';
import {
  Analysis, BUILTIN_TYPES, BUILTINS, lex, moduleExports, RESERVED, Span, STDLIB_INTERFACES,
} from './completion';
import { AtomContext, FpatContext, PatternContext, RfieldContext } from './gen/VerumParser';
import { isRefinement } from './hover';
import { definitions, VerumFiles, VerumReference, verumReferences } from './references';
import { verumTree } from './syntax';

export interface VerumEdit extends VerumReference { newText: string }

// Why there is no rename, as a message for the user.
export class RenameRefused extends Error {
  constructor(message: string) {
    super(message);
    Object.setPrototypeOf(this, RenameRefused.prototype);
  }
}
const refuse = (message: string): never => { throw new RenameRefused(message); };

// ------------------------------------------------------------ the new name

// Names the compiler refuses (Reach.Verum.Parser's reservedWhy).
const REFUSED = new Set([
  'commit', 'exit', 'init', 'assume', 'unstrict', 'setOptions', 'fail',
  'call', 'parallelReduce', 'Refine', 'Fun',
  'paying', 'within', 'allowing', 'checking', 'invariant', 'as', 'when', 'then',
  // JavaScript's reserved words
  'break', 'case', 'catch', 'class', 'const', 'continue', 'debugger',
  'default', 'delete', 'do', 'export', 'extends', 'finally', 'for',
  'function', 'in', 'instanceof', 'new', 'return', 'super', 'switch',
  'throw', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield',
  'static', 'enum', 'await', 'implements', 'package', 'protected', 'private',
  'public', 'null', 'undefined', 'arguments', 'eval',
]);
// Names it refuses after a `.` (memberWhy).
const REFUSED_MEMBERS = new Set([
  'publish', 'pay', 'only', 'timeout', 'throwTimeout', 'case', 'api', 'api_', 'check',
]);
const BUILTIN_NAMES = new Set([
  ...BUILTINS.map(b => b.name), ...BUILTIN_TYPES.map(t => t[0]), ...Object.keys(STDLIB_INTERFACES),
]);

// Whether a program may declare `name` (it may still collide with its own names).
export const canDeclare = (name: string): boolean => !RESERVED.has(name) && !REFUSED.has(name) && !BUILTIN_NAMES.has(name);

type What = 'field' | 'constructor' | 'match' | 'name';

function checkNewName(name: string, whats: Set<What>, member: boolean): void {
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(name) || name === '_') {
    refuse(`\`${name}\` is not a name: use letters, digits and \`_\`, not starting with a digit.`);
  }
  if (RESERVED.has(name) || REFUSED.has(name)) { refuse(`\`${name}\` is reserved and cannot be used as a name.`); }
  if (member && REFUSED_MEMBERS.has(name)) { refuse(`\`.${name}\` is a protocol step in Reach and cannot be used as a member.`); }
  if (!whats.has('field') && BUILTIN_NAMES.has(name)) { refuse(`\`${name}\` is built in and cannot be declared again.`); }
  if (whats.has('constructor') && !/^[A-Z]/.test(name)) { refuse('A constructor\'s name starts with a capital letter.'); }
  if (whats.has('match') && /^[A-Z]/.test(name)) {
    refuse(`In a pattern \`${name}\` would be a constructor: a name that binds a value starts with a lowercase letter.`);
  }
}

// ------------------------------------------------------- what is renamed

// All references to what the word at `offset` names. In `each [P, Q]`,
// `interact.f` is a field of each, so renaming one renames the others.
function group(file: string, offset: number, files: VerumFiles): VerumReference[] {
  const key = (r: VerumReference): string => `${r.start}:${r.file}`;
  const out = new Map<string, VerumReference>();
  const queue: VerumReference[] = verumReferences(file, offset, files);
  for (const r of queue) {
    if (out.has(key(r))) { continue; }
    out.set(key(r), r);
    const src = files.read(r.file);
    if (src === undefined || r.file.endsWith('.rsh')) { continue; }
    if (definitions(r.file, src, r.start, files).some(d => !out.has(key(d)) && !queue.some(q => key(q) === key(d)))) {
      queue.push(...verumReferences(r.file, r.start, files));
    }
  }
  return [...out.values()].sort((a, b) => a.file === b.file ? a.start - b.start : a.file < b.file ? -1 : 1);
}

interface Shape {
  short: Set<number>;    // `a` in a record `{ a }` or a pattern `S { a }`
  fromField: Set<number>;   // `a` in `let { a } = r`
}

// Where a name in the file also stands for a field, by the name's offset.
function shape(src: string): Shape | undefined {
  const tree = verumTree(src);
  if (tree === undefined) { return undefined; }
  const ctors = new Analysis(src, -1).ctors;
  const out: Shape = { short: new Set(), fromField: new Set() };
  const todo: ParserRuleContext[] = [tree];
  for (let c = todo.pop(); c !== undefined; c = todo.pop()) {
    if (c instanceof RfieldContext && c.ident() && !c.expr()) {
      // `e { a }` has a record only if `e` is a constructor; otherwise the
      // braces are a block, which the grammar cannot tell.
      const atom = c.parentCtx?.parentCtx;
      const head = atom instanceof AtomContext ? atom.ident() : undefined;
      if (!head || ctors.has(head.getText())) { out.short.add(c.start.start); }
    } else if (c instanceof FpatContext && !c.mpat()) {
      out.short.add(c.start.start);
    } else if (c instanceof PatternContext && c.start.text === '{') {
      c.ident_list().forEach(i => out.fromField.add(i.start.start));
    }
    for (const child of (c.children || [])) {
      if (child instanceof ParserRuleContext) { todo.push(child); }
    }
  }
  return out;
}

// The names a file declares or imports, each with the scope it is in.
interface Declared extends Span { name: string; scope: number }
function declared(a: Analysis, parents: Map<number, number>): Declared[] {
  const out: Declared[] = a.bindings.slice();
  const add = (name: string, at: Span, scope: number = 0): void => { out.push({ name, scope, start: at.start, end: at.end }); };
  a.typeAt.forEach((at, name) => add(name, at));
  a.ctorAt.forEach((at, name) => add(name, at));
  a.decls.forEach(d => { if (d.what === 'interface') { add(d.name, d.at); } });
  a.T.forEach((t, i) => {
    if (t.text === 'protocol' && a.T[i + 1]?.kind === 'word' && a.text(i + 2) === '{') { add(a.T[i + 1].text, a.T[i + 1], a.scopeAt[i]); }
    if (t.text === '{' && isRefinement(a, i)) {
      // A refinement's variable has a scope of its own.
      parents.set(-i, a.scopeAt[i]);
      add(a.T[i + 1].text, a.T[i + 1], -i);
    }
  });
  return out;
}

interface Plan {
  refs: VerumReference[];
  shapes: Map<string, Shape>;
  whats: Set<What>;
  member: boolean;   // whether it can follow a `.`, other than in `call A.f` and `on api A.f`
}

const base = (file: string): string => file.split(/[\\/]/).pop() as string;
const lineOf = (src: string, offset: number): number => src.slice(0, offset).split('\n').length;

// Whether the file at `from` imports `file`.
function imports(from: string, src: string, file: string, files: VerumFiles): boolean {
  const T = lex(src);
  return T.some((t, i) => t.kind === 'string' && T[i - 1]?.text === 'import'
    && files.resolve(from, t.text.slice(1, -1).replace(/\\(.)/g, '$1')) === file);
}

// Refuses if `.name` is written where its meaning depends on something the
// analysis does not follow: in a file importing `file`, or also in `file`.
function checkMembers(name: string, file: string, own: boolean, files: VerumFiles): void {
  for (const f of new Set([file, ...files.all()])) {
    const src = files.read(f);
    if (src === undefined || !src.includes(name) || (f === file ? !own : !imports(f, src, file, files))) { continue; }
    const T = lex(src);
    T.forEach((t, i) => {
      if (t.kind === 'word' && t.text === name && T[i - 1]?.text === '.' && definitions(f, src, t.start, files).length === 0) {
        refuse(`\`.${name}\` in ${base(f)}, line ${lineOf(src, t.start)}, may be the same name, which cannot be told without its type.`);
      }
    });
  }
}

// What to rename for the word at `offset`, or a refusal that does not depend
// on the new name.
function plan(file: string, offset: number, files: VerumFiles): Plan {
  const src = files.read(file);
  const refs = src === undefined ? [] : group(file, offset, files);
  if (src === undefined || refs.length === 0) { return refuse('Only a name declared in a Verum program can be renamed.'); }
  const at = refs.filter(r => r.file === file && r.start <= offset && offset <= r.end)[0];
  if (at === undefined) { return refuse('Only a name declared in a Verum program can be renamed.'); }
  const name = src.slice(at.start, at.end);

  const shapes = new Map<string, Shape>();
  const whats = new Set<What>();
  let member = false;
  for (const f of new Set(refs.map(r => r.file))) {
    if (f.endsWith('.rsh')) { refuse(`\`${name}\` is declared in ${base(f)}, and only names declared in Verum files can be renamed.`); }
    const text = files.read(f) as string;
    const s = shape(text);
    if (s === undefined) { return refuse(`${base(f)} has a syntax error or nests too deeply; a rename needs to read the whole file.`); }
    shapes.set(f, s);
  }
  for (const r of refs) {
    const text = files.read(r.file) as string;
    const k = lex(text).findIndex(t => t.start === r.start);
    const a = new Analysis(text, k);
    if (a.text(k - 1) === '.' && a.text(k - 3) !== 'call' && a.text(k - 3) !== 'api') { member = true; }
    if (!definitions(r.file, text, r.start, files).some(d => d.file === r.file && d.start === r.start)) { continue; }

    // A declaration.
    if (moduleExports(r.file, text).some(e => e.at?.start === r.start)) { member = true; }
    if ((shapes.get(r.file) as Shape).fromField.has(r.start)) {
      refuse(`\`let { ${name} } = ...\` reads the field \`${name}\`, so the name cannot differ from the field's.`);
    }
    const owner = [...a.decls.values()].filter(d => d.fields.some(x => x.at?.start === r.start))[0];
    const binding = a.bindings.filter(b => b.start === r.start)[0];
    const inner = a.stackAt[k][a.stackAt[k].length - 1];
    if (owner !== undefined) {
      whats.add('field');
      if (owner.what !== 'api') { member = true; }
      // Another file's participants can include a public interface.
      if (owner.what === 'interface') { checkMembers(name, r.file, false, files); }
    } else if (binding !== undefined) {
      if (/^from "/.test(binding.detail || '')) { refuse(`\`${name}\` is imported from a file that cannot be read or does not export it.`); }
      whats.add(binding.detail === 'match binding' ? 'match' : 'name');
    } else if (a.ctorAt.get(name)?.start === r.start) {
      whats.add('constructor');
      checkMembers(name, r.file, true, files);
    } else if (a.typeAt.get(name)?.start === r.start || a.decls.get(name)?.at.start === r.start
      || (inner !== undefined && inner.idx === k - 1 && isRefinement(a, inner.idx))) {
      whats.add('name');
    } else {
      refuse(`\`${name}\` is a field of a record type, whose uses cannot be found without types.`);
    }
  }
  return { refs, shapes, whats, member };
}

// The range of the name to rename at `offset`. Throws RenameRefused.
export function verumRenameRange(file: string, offset: number, files: VerumFiles): Span {
  const at = plan(file, offset, files).refs.filter(r => r.file === file && r.start <= offset && offset <= r.end)[0];
  return { start: at.start, end: at.end };
}

// -------------------------------------------------------------- the rename

// Refuses if the compiler would find two declarations of `newName`, one of
// them in the scope of the other: Verum has no shadowing.
function checkScopes(file: string, src: string, refs: VerumReference[], newName: string): void {
  const a = new Analysis(src, -1);
  const parents = new Map(a.scopeParent);
  const all = declared(a, parents);
  const starts = new Set(refs.map(r => r.start));
  const encloses = (outer: number, inner: number): boolean => {
    for (let s: number | undefined = inner; s !== undefined; s = parents.get(s)) { if (s === outer) { return true; } }
    return false;
  };
  for (const other of all) {
    if (other.name !== newName || starts.has(other.start)) { continue; }
    for (const mine of all) {
      if (!starts.has(mine.start)) { continue; }
      const [first, second] = mine.start < other.start ? [mine, other] : [other, mine];
      if (encloses(first.scope, second.scope)) {
        refuse(`\`${newName}\` is already declared in ${base(file)}, line ${lineOf(src, other.start)}, and Verum does not allow shadowing.`);
      }
    }
  }

  // Fields that would share a name in one declaration, interfaces included.
  const fields = (owner: string, seen: Set<string>): { name: string; at?: Span }[] => {
    const d = a.decls.get(owner);
    if (seen.has(owner)) { return []; }
    seen.add(owner);
    if (d === undefined) { return STDLIB_INTERFACES[owner] || []; }
    return d.spreads.reduce((out: { name: string; at?: Span }[], s) => out.concat(fields(s, seen)), d.fields.slice());
  };
  for (const d of a.decls.values()) {
    const fs = fields(d.name, new Set());
    if (fs.some(f => f.at !== undefined && starts.has(f.at.start)) && fs.some(f => f.name === newName)) {
      refuse(`\`${d.name}\` already has a field \`${newName}\`.`);
    }
  }
}

function applyEdits(src: string, edits: VerumEdit[]): string {
  let out = '';
  let from = 0;
  for (const e of edits) { out += src.slice(from, e.start) + e.newText; from = e.end; }
  return out + src.slice(from);
}

// The edits, by file and position, that rename what the word at `offset`
// names. Throws RenameRefused.
export function verumRename(file: string, offset: number, newName: string, files: VerumFiles): VerumEdit[] {
  const { refs, shapes, whats, member } = plan(file, offset, files);
  const src = files.read(file) as string;
  const at = refs.filter(r => r.file === file && r.start <= offset && offset <= r.end)[0];
  const name = src.slice(at.start, at.end);
  if (newName === name) { return []; }
  checkNewName(newName, whats, member);

  const edits = refs.map(r => ({
    ...r,
    // `{ a }` is `{ a: a }`, and only the value is renamed.
    newText: (shapes.get(r.file) as Shape).short.has(r.start) ? `${name}: ${newName}` : newName,
  }));
  const changed = new Map<string, string>();
  const expected: VerumReference[] = [];
  let start = 0;
  for (const f of shapes.keys()) {
    const text = files.read(f) as string;
    const mine = edits.filter(e => e.file === f);
    checkScopes(f, text, mine, newName);
    changed.set(f, applyEdits(text, mine));
    let shift = 0;
    for (const e of mine) {
      const end = e.start + shift + e.newText.length;
      expected.push({ file: f, start: end - newName.length, end });
      if (f === at.file && e.start === at.start) { start = end - newName.length; }
      shift += e.newText.length - (e.end - e.start);
    }
    // A contextual keyword is a name only in some places.
    if (verumTree(changed.get(f) as string) === undefined) { refuse(`\`${newName}\` would be read as a keyword in ${base(f)}.`); }
  }

  // The renamed program must have the same references: otherwise a use of
  // another `newName` now means this one, or the other way round.
  const after: VerumFiles = { ...files, read: f => changed.get(f) ?? files.read(f), resolve: files.resolve, all: files.all };
  const key = (r: VerumReference): string => `${r.start}:${r.file}`;
  const got = group(file, start, after);
  const want = new Set(expected.map(key));
  const have = new Set(got.map(key));
  const wrong = got.filter(r => !want.has(key(r))).concat(expected.filter(r => !have.has(key(r))))[0];
  if (wrong !== undefined) {
    const line = lineOf(after.read(wrong.file) as string, wrong.start);
    refuse(`\`${newName}\` already means something else in ${base(wrong.file)}, line ${line}.`);
  }
  return edits;
}
