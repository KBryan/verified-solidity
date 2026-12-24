import {
  EventEmitter,
  ExtensionContext,
  FileSystemWatcher,
  InlayHint,
  InlayHintKind,
  languages,
  Position,
} from 'vscode';
import { LanguageClient } from 'vscode-languageclient/node';

// As LSP 3.17's InlayHint.
interface ServerHint {
  position: { line: number; character: number };
  label: string;
  kind: 1 | 2;
  tooltip?: string;
  paddingRight?: boolean;
}

// Inlay hints for Verum. vscode-languageclient 7 does not have them, so this
// asks the server itself; a version that does (8 or later) replaces it.
export function registerInlayHints(
  context: ExtensionContext,
  client: LanguageClient,
  sourceFiles: FileSystemWatcher
) {
  // A hint can come from an imported file.
  const changed = new EventEmitter<void>();
  const fire = () => changed.fire();
  context.subscriptions.push(
    changed,
    sourceFiles.onDidChange(fire),
    sourceFiles.onDidCreate(fire),
    sourceFiles.onDidDelete(fire),
    languages.registerInlayHintsProvider(
      { pattern: '**/*.verum', scheme: 'file' },
      {
        onDidChangeInlayHints: changed.event,
        async provideInlayHints(document, range, token) {
          await client.onReady();
          const hints = await client.sendRequest<ServerHint[] | null>(
            'textDocument/inlayHint',
            {
              textDocument: { uri: client.code2ProtocolConverter.asUri(document.uri) },
              range: client.code2ProtocolConverter.asRange(range),
            },
            token
          );
          return (hints || []).map(h => {
            const hint = new InlayHint(
              new Position(h.position.line, h.position.character),
              h.label,
              h.kind === 1 ? InlayHintKind.Type : InlayHintKind.Parameter
            );
            hint.tooltip = h.tooltip;
            hint.paddingRight = h.paddingRight;
            return hint;
          });
        },
      }
    )
  );
}
