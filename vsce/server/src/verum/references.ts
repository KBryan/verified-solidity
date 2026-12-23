// Find references for Verum (.verum): the words whose definition
// (./definition) is the one asked about. So it has that analysis's limits:
// it does not find what needs types, such as a record's field used as `r.f`,
// and it reads .verum files only, not the uses inside an .rsh file.

import { lex, moduleExports, Span } from './completion';
import { verumDefinition } from './definition';

// The files to search. A file is named by any string that identifies it.
export interface VerumFiles {
  read(file: string): string | undefined;
  // The file that an import in `from` names.
  resolve(from: string, path: string): string | undefined;
  // The .verum files that may import others.
  all(): string[];
}

export interface VerumReference extends Span { file: string }

export function definitions(file: string, src: string, offset: number, files: VerumFiles): VerumReference[] {
  const resolve = (path: string): string | undefined => files.resolve(file, path);
  const readImport = (path: string): string | undefined => {
    const f = resolve(path);
    return f === undefined ? undefined : files.read(f);
  };
  return verumDefinition(src, offset, { readImport })
    .map(d => ({ file: d.path === undefined ? file : resolve(d.path) as string, start: d.start, end: d.end }));
}

// The references to what the word at `offset` in `file` names, by file and
// position; the declaration is one of them if `declaration` is set.
export function verumReferences(file: string, offset: number, files: VerumFiles, declaration: boolean = true): VerumReference[] {
  const src = files.read(file);
  if (src === undefined) { return []; }
  // An import's file name leads to the start of a file, which is no name.
  const targets = definitions(file, src, offset, files).filter(d => d.end > d.start);
  if (targets.length === 0) { return []; }
  const key = (d: VerumReference): string => `${d.start}:${d.file}`;
  const wanted = new Set(targets.map(key));
  const name = (files.read(targets[0].file) as string).slice(targets[0].start, targets[0].end);

  // Only what a file exports can be used in another.
  const search = new Set(targets.map(d => d.file));
  search.add(file);
  const isExport = targets.some(d => moduleExports(d.file, files.read(d.file) as string).some(e => e.at?.start === d.start));
  if (isExport) { files.all().forEach(f => search.add(f)); }

  const out = new Map<string, VerumReference>();
  if (declaration) { targets.forEach(d => out.set(key(d), d)); }
  for (const f of search) {
    const text = f.endsWith('.rsh') ? undefined : files.read(f);
    if (text === undefined || !text.includes(name)) { continue; }
    for (const t of lex(text)) {
      if (t.kind !== 'word' || t.text !== name) { continue; }
      const at = { file: f, start: t.start, end: t.end };
      if (!wanted.has(key(at)) && definitions(f, text, t.start, files).some(d => wanted.has(key(d)))) { out.set(key(at), at); }
    }
  }
  return [...out.values()].sort((a, b) => a.file === b.file ? a.start - b.start : a.file < b.file ? -1 : 1);
}
