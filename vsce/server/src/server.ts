/* --------------------------------------------------------------------------------------------
 * Copyright for portions from https://github.com/microsoft/vscode-extension-samples/tree/master/lsp-sample
 * are held by (c) Microsoft Corporation. All rights reserved.
 * Licensed under the MIT License. See License.txt in the project root for license information.
 *
 * Copyright (c) 2020 Eric Lau. All rights reserved.
 * Licensed under the Eclipse Public License v2.0
 *
 * Copyright (c) 2021 Reach Platform, Inc. All rights reserved.
 * Licensed under the Eclipse Public License v2.0
 * ------------------------------------------------------------------------------------------ */

import {
  TextDocuments,
  Diagnostic,
  DiagnosticSeverity,
  ProposedFeatures,
  InitializeParams,
  DidChangeConfigurationNotification,
  CompletionItem,
  CompletionItemKind,
  Position,
  TextDocumentPositionParams,
  TextDocumentSyncKind,
  InitializeResult,
  CodeAction,
  CodeActionKind,
  CodeActionParams,
  CodeActionContext,
  WorkspaceEdit,
  HoverParams,
  Hover,
  Location,
  InsertTextFormat,
  ErrorCodes,
  ResponseError,
  DocumentSymbol,
  SymbolInformation,
  SymbolKind,
  SignatureHelp,
  FoldingRange,
  DocumentFormattingRequest,
  DocumentRangeFormattingRequest,
  FormattingOptions,
  SemanticTokens,
  SemanticTokensBuilder,
  SemanticTokensRefreshRequest,
} from 'vscode-languageserver';

// edit env variable to track extension usage; see
// https://nodejs.org/api/process.html#processenv
import { env } from "process";
env.REACH_IDE = "1";

import {
  exec,
  ExecException,
  spawnSync
} from "child_process";
import { tmpdir } from 'os';
import { dirname, isAbsolute, join, resolve } from 'path';
import { fileURLToPath, pathToFileURL } from 'url';

// Do this import from vscode-languageserver/node instead of
// vscode-languageserver to avoid
// "Expected 2-3 arguments, but got 1.ts(2554)
// server.d.ts(866, 202):
// An argument for 'watchDog' was not provided."
// error from TypeScript later
import { createConnection } from 'vscode-languageserver/node';

import {
  TextDocument, Range, TextEdit
} from 'vscode-languageserver-textdocument';
import { KEYWORD_TO_COMPLETION_ITEM_KIND, REACH_KEYWORDS } from './keywordCompletion';
import KEYWORD_TO_DOCUMENTATION from './keywordToDocumentation';
import { verumSyntaxErrors } from './verum/syntax';
import { CompletionKind, CompletionOptions, isTestFile, verumCompletions } from './verum/completion';
import { verumHover } from './verum/hover';
import { verumActions } from './verum/actions';
import { verumFolds } from './verum/folding';
import { verumFormat } from './verum/format';
import { verumDefinition } from './verum/definition';
import { VerumFiles, VerumReference, verumReferences } from './verum/references';
import { OutlineKind, verumOutline, VerumSymbol } from './verum/outline';
import { verumHints } from './verum/hints';
import { verumSignatureHelp } from './verum/signature';
import { TOKEN_MODIFIERS, TOKEN_TYPES, verumTokens } from './verum/tokens';
import { RenameRefused, verumRename, verumRenameRange } from './verum/rename';

// for "smart auto-complete" for things like
// Reach.App, Participant.Set, Array.zip, etc.
import {
  KEYWORD_WITH_PERIOD_TO_KEYWORDS_LIST,
  KEYWORD_TO_ITEM_KIND_IMPORT
} from "./mapKeywordsWithAPeriodToAKeywordList";
import { For } from './constants';

// Create a connection for the server. The connection uses Node's IPC as a transport.
// Also include all preview / proposed LSP features.
let connection = createConnection(ProposedFeatures.all);

// Under --stdio (how editors other than VS Code, such as LSP4IJ, start the
// server) stdout carries the protocol, so a bare console call would corrupt
// it. Send console output to the client's log instead.
console.log = (...a: unknown[]) => connection.console.log(a.map(String).join(' '));
console.info = (...a: unknown[]) => connection.console.info(a.map(String).join(' '));
console.debug = console.log;
console.warn = (...a: unknown[]) => connection.console.warn(a.map(String).join(' '));
console.error = (...a: unknown[]) => connection.console.error(a.map(String).join(' '));

// Create a simple text document manager. The text document manager
// supports full document sync only
let documents: TextDocuments<TextDocument> = new TextDocuments(TextDocument);

let hasConfigurationCapability: boolean = false;
let hasWorkspaceFolderCapability: boolean = false;
let hasDiagnosticRelatedInformationCapability: boolean = false;
let hasSnippetCapability: boolean = false;
let hasLabelOffsetCapability: boolean = false;
let hasTokenRefreshCapability: boolean = false;
let registersFormatting: boolean = false;

const DIAGNOSTIC_SOURCE: string = 'Reach';
const DID_YOU_MEAN_PREFIX = 'Did you mean: ';
const INDEX_RSH = "index.rsh";


const { indexOfRegex, lastIndexOfRegex } = require('index-of-regex')

const fs = require('fs')

let reachTempIndexFile: string;
let tempFolder: string;
let workspaceFolder: string;

connection.onInitialize((params: InitializeParams) => {

  fs.mkdtemp(join(tmpdir(), 'reach-ide-'), (err: string, folder: string) => {
    if (err) {
      connection.console.error(err);
      throw err;
    }
    // Use a format like 'reach-ide-SUFFIX/reach-ide'
    tempFolder = join(folder, 'reach-ide');
    fs.mkdir(tempFolder, (err2:string) => {
      if (err2) {
        connection.console.error(err2);
        throw err2;
      }
      connection.console.log("Temp folder: " + tempFolder);
      reachTempIndexFile = join(tempFolder, INDEX_RSH);
    });
  });

  // Before workspace folders, a client sent only its root.
  rootFolders = (params.workspaceFolders?.map(f => f.uri) || (params.rootUri ? [params.rootUri] : []))
    .filter(uri => uri.startsWith('file:')).map(uri => fileURLToPath(uri));

  let capabilities = params.capabilities;

  // Does the client support the `workspace/configuration` request?
  // If not, we will fall back using global settings
  hasConfigurationCapability = !!(
    capabilities.workspace && !!capabilities.workspace.configuration
  );
  hasWorkspaceFolderCapability = !!(
    capabilities.workspace && !!capabilities.workspace.workspaceFolders
  );
  hasDiagnosticRelatedInformationCapability = !!(
    capabilities.textDocument &&
    capabilities.textDocument.publishDiagnostics &&
    capabilities.textDocument.publishDiagnostics.relatedInformation
  );
  hasSnippetCapability = !!(
    capabilities.textDocument &&
    capabilities.textDocument.completion &&
    capabilities.textDocument.completion.completionItem &&
    capabilities.textDocument.completion.completionItem.snippetSupport
  );

  hasTokenRefreshCapability = !!capabilities.workspace?.semanticTokens?.refreshSupport;
  hasLabelOffsetCapability = !!capabilities.textDocument?.signatureHelp?.signatureInformation?.parameterInformation?.labelOffsetSupport;
  hasSymbolTreeCapability = !!capabilities.textDocument?.documentSymbol?.hierarchicalDocumentSymbolSupport;

  const result: InitializeResult = {
    capabilities: {
      textDocumentSync: TextDocumentSyncKind.Full,
      // Tell the client that the server supports code completion
      completionProvider: {
        resolveProvider: true,
        triggerCharacters: ["."]
      },
      // codeLensProvider : {
      //   resolveProvider: true
      // },
      hoverProvider: {
        workDoneProgress: false
      },
      signatureHelpProvider: { triggerCharacters: ['(', ','] },
      definitionProvider: true,
      referencesProvider: true,
      documentSymbolProvider: true,
      renameProvider: capabilities.textDocument?.rename?.prepareSupport ? { prepareProvider: true } : true,
      codeActionProvider: {
        codeActionKinds: [CodeActionKind.QuickFix]
      }
    }
  };
  if (capabilities.textDocument?.semanticTokens) {
    result.capabilities.semanticTokensProvider = {
      // For Verum only: an editor can use one provider for a document, and
      // .rsh files may have another extension's.
      id: 'verum-semantic-tokens',
      documentSelector: [{ pattern: '**/*.verum' }],
      legend: { tokenTypes: [...TOKEN_TYPES], tokenModifiers: [...TOKEN_MODIFIERS] },
      full: true,
    };
  }
  if (capabilities.textDocument?.foldingRange) {
    // For Verum only: it replaces the editor's own folding.
    result.capabilities.foldingRangeProvider = { id: 'verum-folding', documentSelector: [{ pattern: '**/*.verum' }] };
  }
  // Inlay hints are newer than this server's library. An editor that has them
  // is told here; VS Code's client library is as old, so the extension asks
  // for them itself (client/src/inlayHints.ts).
  if ((capabilities.textDocument as { inlayHint?: unknown } | undefined)?.inlayHint) {
    Object.assign(result.capabilities, { inlayHintProvider: { id: 'verum-inlay-hints', documentSelector: [{ pattern: '**/*.verum' }] } });
  }
  // For Verum only, or an editor would ask which formatter to use for .rsh
  // files; that takes a registration (see onInitialized) where there can be one.
  registersFormatting = !!capabilities.textDocument?.formatting?.dynamicRegistration && !!capabilities.textDocument?.rangeFormatting?.dynamicRegistration;
  if (!registersFormatting) {
    result.capabilities.documentFormattingProvider = true;
    result.capabilities.documentRangeFormattingProvider = true;
  }
  if (hasWorkspaceFolderCapability) {
    result.capabilities.workspace = {
      workspaceFolders: {
        supported: true
      }
    };
  }

  return result;
});

connection.onInitialized(() => {
  if (hasConfigurationCapability) {
    // Register for all configuration changes.
    connection.client.register(DidChangeConfigurationNotification.type, undefined);
  }
  if (registersFormatting) {
    const documentSelector = [{ pattern: '**/*.verum' }];
    connection.client.register(DocumentFormattingRequest.type, { documentSelector });
    connection.client.register(DocumentRangeFormattingRequest.type, { documentSelector });
  }
  if (hasWorkspaceFolderCapability) {
    connection.workspace.onDidChangeWorkspaceFolders(_event => {
      const removed = _event.removed.map(f => verumFileOf(f.uri));
      rootFolders = rootFolders.filter(f => !removed.includes(f))
        .concat(_event.added.filter(f => f.uri.startsWith('file:')).map(f => verumFileOf(f.uri)));
      connection.console.log('Workspace folder change event received.');
    });
  }
});

const DEFAULT_MAX_PROBLEMS = 100;

interface ReachIdeSettings {
  maxNumberOfProblems: number;
  relativePathToShellScript: string;
}

let defaultSettings: ReachIdeSettings;
let globalSettings: ReachIdeSettings;

// Cache the settings of all open documents
let documentSettings: Map<string, Thenable<ReachIdeSettings>> = new Map();

connection.onDidChangeConfiguration(change => {
  if (hasConfigurationCapability) {
    // Reset all cached document settings
    documentSettings.clear();
  } else {
    globalSettings = <ReachIdeSettings>(
      (change.settings.reachide || defaultSettings)
    );
  }

  // Revalidate all open text documents
  documents.all().forEach(validateTextDocument);
});

function getDocumentSettings(resource: string): Thenable<ReachIdeSettings> {
  if (!hasConfigurationCapability) {
    return Promise.resolve(globalSettings);
  }
  let result = documentSettings.get(resource);
  if (!result) {
    result = connection.workspace.getConfiguration({
      scopeUri: resource,
      section: 'reachide'
    });
    documentSettings.set(resource, result);
  }
  return result;
}

documents.onDidOpen((event) => {
  connection.console.log(`Document opened: ${event.document.uri}`);
  let doc = event.document.uri;
  let folderUrl : URL = new URL(doc.substring(0, doc.lastIndexOf('/')));
  workspaceFolder = folderUrl.pathname;
  connection.console.log(`Workspace folder: ${workspaceFolder}`);

  // The global settings, used when the `workspace/configuration` request is not supported by the client.
  // Please note that this is not the case when using this server with the client provided in this example
  // but could happen with other clients.
  defaultSettings = {
    maxNumberOfProblems: DEFAULT_MAX_PROBLEMS,
    relativePathToShellScript: './reach',
  };

  globalSettings = defaultSettings;
});

// Only keep settings for open documents
documents.onDidClose(e => {
  documentSettings.delete(e.document.uri);
  // A closed .verum file's syntax errors would otherwise stay listed.
  if (isVerum(e.document.uri)) {
    const pending = verumPending.get(e.document.uri);
    if (pending !== undefined) { clearTimeout(pending); verumPending.delete(e.document.uri); }
    connection.sendDiagnostics({ uri: e.document.uri, diagnostics: [] });
  }
});

// The content of a text document has changed. This event is emitted
// when the text document first opened or when its content has changed.
documents.onDidChangeContent(change => {
  validateTextDocument(change.document);
});

// Verum (.verum) documents are checked by the editor parser generated from
// hs/grammar/Verum.g4, as you type and without the compiler; the Reach
// completion, hover and compilation below are for .rsh documents only.
const isVerum = (uri: string): boolean => uri.toLowerCase().endsWith('.verum');

// What the analysis of a document needs besides its text.
const verumOptions = (uri: string): CompletionOptions => ({ readImport: path => readVerumImport(uri, path), test: isTestFile(uri) });

// Checks run once typing pauses, not on every keystroke.
const verumPending: Map<string, ReturnType<typeof setTimeout>> = new Map();
const VERUM_DELAY_MS = 150;

function validateVerumDocument(textDocument: TextDocument): void {
  const uri = textDocument.uri;
  const pending = verumPending.get(uri);
  if (pending !== undefined) { clearTimeout(pending); }
  verumPending.set(uri, setTimeout(() => {
    verumPending.delete(uri);
    const current = documents.get(uri);
    if (current !== undefined) { checkVerumDocument(current); }
  }, VERUM_DELAY_MS));
}

function checkVerumDocument(textDocument: TextDocument): void {
  let diagnostics: Diagnostic[] = [];
  try {
    diagnostics = verumSyntaxErrors(textDocument.getText()).map(e => ({
      severity: e.warning ? DiagnosticSeverity.Warning : DiagnosticSeverity.Error,
      range: {
        start: { line: e.line - 1, character: e.column },
        end: { line: e.line - 1, character: e.column + e.length },
      },
      message: e.warning ? e.message : `syntax error: ${e.message}`,
      source: 'verum',
    }));
  } catch (e) {
    // The parser is not expected to throw (scripts/check-verum-editor-parser.sh
    // checks thousands of edited sources); if it does, say so in the log and
    // show nothing rather than stop the server.
    connection.console.error(`Verum editor parser failed on ${textDocument.uri}: ${e}`);
  }
  connection.sendDiagnostics({ uri: textDocument.uri, diagnostics });
}

const DOCKER_IS_NOT_RUNNING = (): boolean => {
  const dockerIsRunning: boolean = spawnSync(
    'docker', [ '--version' ]
  ).status === 0;

  return dockerIsRunning === false;
};

let theCompilerIsCompiling  = false;
let weNeedToCompileAgain    = false;

async function validateTextDocument(textDocument: TextDocument): Promise<void> {
  if (isVerum(textDocument.uri)) {
    validateVerumDocument(textDocument);
    return;
  }

  let textDocumentFromURI = documents.get(textDocument.uri)
  let textDocumentContents = textDocumentFromURI?.getText()

  // In this simple example we get the settings for every validate run.
  let settings = await getDocumentSettings(textDocument.uri);

  let diagnostics: Diagnostic[] = [];

  const { relativePathToShellScript } = settings;

  const absolutePathToShellScript = resolve(
    relativePathToShellScript
  );

  // Download the Reach shell script if it does not exist
  try {
    if (fs.existsSync(absolutePathToShellScript)) {
      connection.console.info(
        'Reach shell script exists at'
      );
      connection.console.info(absolutePathToShellScript);
    } else {
      connection.console.log('');
      connection.console.error(
        'Failed to find reach shell script at'
      );
      connection.console.error(absolutePathToShellScript);
      connection.console.error(
        'Attempting to download Reach shell script to'
      );
      connection.console.error(absolutePathToShellScript);
      connection.console.error('now...\n');
      exec(
        'curl https://raw.githubusercontent.com/' +
        'reach-sh/reach-lang/master/reach -o ' +
        absolutePathToShellScript + ' ; chmod +x ' +
        absolutePathToShellScript, (
          error: ExecException | null,
          stdout: string,
          stderr: string
        ) => {
          if (error) {
            connection.console.error(
              `Reach download error in try: ${
                error.message
              }`
            );
            connection.sendNotification(
              For.compilationCouldntCommence, error.message
            );
            return;
          }

          if (stderr) {
            connection.console.error(
              `Reach download stderr in try: ${
                stderr
              }`
            );
            connection.sendNotification(
              For.compilationCouldntCommence, stderr
            );
            return;
          }

          connection.console.log(
            `Reach download stdout in try: ${
              stdout
            }`
          );
          connection.sendNotification(
            For.compilationCouldntCommence, stdout
          );
        }
      );
    }
  } catch (err) {
    connection.console.log('');
    connection.console.error(
      'Failed to check if reach shell script exists at'
    );
    connection.console.error(absolutePathToShellScript);
    connection.console.error(`due to error: ${err}`);
    connection.console.error(
      'Attempting to download reach shell script to'
    );
    connection.console.error(absolutePathToShellScript);
    connection.console.error('now...\n');
    exec(
      'curl https://raw.githubusercontent.com/' +
      'reach-sh/reach-lang/master/reach -o ' +
      absolutePathToShellScript + ' ; chmod +x ' +
      absolutePathToShellScript, (
        error: ExecException | null,
        stdout: string,
        stderr: string
      ) => {
        if (error) {
          connection.console.error(
            `Reach download error in catch: ${
              error.message
            }`
          );
          return;
        }
        if (stderr) {
          connection.console.error(
            `Reach download stderr in catch: ${
              stderr
            }`
          );
          return;
        }
        connection.console.log(
          `Reach download stdout in catch: ${
            stdout
          }`
        );
      }
    );
  }

  // Compile temp file instead of this current file

  fs.writeFile(reachTempIndexFile, textDocumentContents, function (err: any) {
    if (err) {
      connection.console.error(`Failed to write temp source file: ${err}`);
      return;
    }
    connection.console.log(`Temp source file ${reachTempIndexFile} saved!`);
  });

  if (theCompilerIsCompiling) {
    weNeedToCompileAgain = true;
    console.debug(
      "Compilation already in process; will recompile",
      new Date().toLocaleTimeString()
    );
    return;
  }

  theCompilerIsCompiling = true;

  // Add blank lines for readability.
  connection.console.log('');
  connection.console.info(`Compiling ${INDEX_RSH} in`);
  connection.console.info(tempFolder);
  connection.console.info('using');
  connection.console.info(absolutePathToShellScript);
  connection.console.log('');

  connection.sendNotification(For.commencedCompilation);
  exec(
    "cd " + tempFolder + " && " + absolutePathToShellScript
    + " compile " + INDEX_RSH +
    " --error-format-json --stop-after-eval", (
      error: ExecException | null,
      stdout: string,
      stderr: string
    ) => {
      // This callback function should execute exactly
      // when this compilation command has finished.
      // "child_process.exec(): spawns a shell...
      // passing the stdout and stderr to a callback
      // function when complete". See
      // https://nodejs.org/api/child_process.html
      // Add blank lines for readability.
      connection.console.log('');
      connection.console.info('Compilation completed!');
      connection.console.log('');

      theCompilerIsCompiling = false;
      if (weNeedToCompileAgain) {
        weNeedToCompileAgain = false;
        validateTextDocument(textDocument);
        return;
      }

      if (error) {
        connection.console.error(`Found compile error: ${
          error.message
        }`);

        if (DOCKER_IS_NOT_RUNNING()) {
          const s =  "Docker doesn't seem to be running.";
          connection.sendNotification(
            For.compilationCouldntCommence, s
          );
          connection.console.error(s);
          return;
        }

        const errorLocations: ErrorLocation[]
          = findErrorLocations(error.message);
        let problems = 0;
        errorLocations.forEach(err => {
          connection.sendNotification(
            For.errorDuringCompilation, err.errorMessage
          );
          connection.console.log(
            `Displaying error message: ` +
            err.errorMessage
          );
          let maxProblems =
            settings?.maxNumberOfProblems ||
            DEFAULT_MAX_PROBLEMS;
          if (problems < maxProblems) {
            problems++;
            addDiagnostic(
              err,
              `${err.errorMessage}`,
              'Reach compilation encountered an error.',
              DiagnosticSeverity.Error,
              err.code,
              err.suggestions,
              DIAGNOSTIC_SOURCE
            );
          }
        });

        return;
      }
      connection.console.log(`Reach compiler output: ${
        stdout
      }`);
      connection.sendNotification(For.completedCompilation);
    }
  );

  // Send the computed diagnostics to VSCode (before the above promise finishes, just to clear stuff).
  connection.sendDiagnostics({ uri: textDocument.uri, diagnostics });

  function addDiagnostic(element: ErrorLocation, message: string, details: string, severity: DiagnosticSeverity, code: string | undefined, suggestions: string[], source: string) {
    // The same link as the compiler's `errorCodeDocUrl`
    const page = 'https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/errors/index.md';
    const anchor = code?.toLowerCase();
    const href = anchor ? `${page}#${anchor}-${anchor}` : page;
    let diagnostic: Diagnostic = {
      severity: severity,
      range: element.range,
      message: message,
      source,
      code: code,
      codeDescription: {
        href
      }
    };
    connection.console.info('New Diagnostic object has range');
    connection.console.info(JSON.stringify(diagnostic.range));
    connection.console.log('');

    if (hasDiagnosticRelatedInformationCapability) {
      diagnostic.relatedInformation = [
        {
          location: {
            uri: textDocument.uri,
            range: Object.assign({}, diagnostic.range)
          },
          message: suggestions.length ? DID_YOU_MEAN_PREFIX + suggestions : details
        },
      ];
    }
    diagnostics.push(diagnostic);

    // Send the computed diagnostics to VSCode.
    connection.sendDiagnostics({ uri: textDocument.uri, diagnostics });
  }
}

connection.onDidChangeWatchedFiles(_change => {
  // Monitored files have change in VSCode
  connection.console.log('We received a file change event.');
  // What an imported name is can have changed.
  if (hasTokenRefreshCapability && _change.changes.some(c => isVerum(c.uri) || c.uri.endsWith('.rsh'))) {
    connection.sendRequest(SemanticTokensRefreshRequest.type).catch(e => connection.console.warn(`Semantic tokens were not refreshed: ${e}`));
  }
});

export interface ErrorLocation {
  code: string;
  range: Range;
  errorMessage: string; // e.g. id ref: Invalid unbound identifier: declassify.
  suggestions: string[]; // e.g. literally this whole thing: "declassify","array","assert","assume","closeTo"
}

// Based on
// https://github.com/reach-sh/reach-lang/blob/master/hs/src/Reach/AST/Base.hs#L84
type ReachCompilerErrorJSON = {
  ce_position: number[];
  ce_suggestions: string[];
  ce_errorMessage: string;
  ce_offendingToken: string | null;
  ce_errorCode: string;
  ce_stackTrace: string;
}

function findErrorLocations(compileErrors: string): ErrorLocation[] {

  // Example output to parse
  /*
  WARNING: Found orphan containers (tut_ethereum-devnet_1) for this project. If you removed or renamed this service in your compose file, you can run this command with the --remove-orphans flag to clean it up.
Creating tut_reach_run ... done
reachc: error: ./.index.rsh:18:23:id ref: Invalid unbound identifier: declaaaaaaaaassify. Did you mean: ["declassify","addressEq","array","assert","assume"]
CallStack (from HasCallStack):
  error, called at src/Reach/AST.hs:58:3 in reach-0.1.2-KZ4oXxVSV3mFfbu8tz29Bg:Reach.AST
  expect_throw, called at src/Reach/Eval.hs:441:7 in reach-0.1.2-KZ4oXxVSV3mFfbu8tz29Bg:Reach.Eval
  env_lookup, called at src/Reach/Eval.hs:1638:41 in reach-0.1.2-KZ4oXxVSV3mFfbu8tz29Bg:Reach.Eval
  */

  let pattern = /error: .*/g  // look for error string
  let m: RegExpExecArray | null;

  let problems = 0;
  let locations: ErrorLocation[] = [];
  while ((m = pattern.exec(compileErrors)) && problems < 100 /*settings.maxNumberOfProblems*/) {
    connection.console.log(`Found pattern: ${m}`);

    // ERROR MESSAGE m: error: <json>
    console.info();
    console.info('Compilation errors string:');
    console.info(compileErrors);
    const errorJson: ReachCompilerErrorJSON = JSON.parse(m[0].substring(7));

    //connection.console.log(`Tokens: ` + tokens);
    let linePos = errorJson.ce_position[0] - 1;
    let charPos = errorJson.ce_position[1] - 1;
    const suggestions = errorJson.ce_suggestions;
    const actualMessage = errorJson.ce_errorMessage;
    const offendingToken = errorJson.ce_offendingToken;
    const reachCompilerErrorCode = errorJson.ce_errorCode;
    if (reachCompilerErrorCode === "RE0089") {
      const { ce_stackTrace } = errorJson;
      // Match "...at (/app/index.rsh:8:12:application)".
      const regexp: RegExp = /index.rsh:(\d+):(\d+):.+$/;
      const result = ce_stackTrace.match(regexp);
      if (result) {
        const [ _fullMatch, line, character ] = result;
        linePos = parseInt(line, 10) - 1;
        charPos = parseInt(character, 10) - 1;
      }
    }

    const start ={ line: linePos, character: charPos };
    const end = offendingToken ?
        { line: linePos, character: charPos + offendingToken.length }
      : { line: linePos + 1, character: 0 };

    // App options currently have error position at the `:` of a json field: `<k> : <v>`.
    // In other words, the highlighting for error "RE0013" is weird;
    // it highlights a colon instead of a word, so we have special
    // logic for this error code that we don't have for others.
    if (reachCompilerErrorCode === "RE0013") {
      // If we have this error code, an offendingToken will exist,
      // which is why we can assert to TypeScript that
      // offendingToken is non-null with the "!" operator.
      // https://stackoverflow.com/questions/38874928/operator-in-typescript-after-object-method
      start.character -= offendingToken!.length;
      end.character   -= offendingToken!.length;
    }

    connection.console.info('Error starts at');
    connection.console.info(JSON.stringify(start));
    connection.console.info('Error ends at');
    connection.console.info(JSON.stringify(end));

    let location: ErrorLocation = {
      code: reachCompilerErrorCode,
      range: { start: start, end: end },
      errorMessage: actualMessage,
      suggestions: suggestions
    };
    connection.console.info('Location is');
    connection.console.info(JSON.stringify(location));

    locations.push(location);
  }
  return locations;
}

connection.onCodeAction(
  async (_params: CodeActionParams): Promise<CodeAction[]> => {
    let codeActions: CodeAction[] = [];

    let textDocument = documents.get(_params.textDocument.uri)
    if (textDocument === undefined) {
      return codeActions;
    }
    let context: CodeActionContext = _params.context;
    let diagnostics: Diagnostic[] = context.diagnostics;

    if (isVerum(textDocument.uri)) {
      return verumCodeActions(textDocument, _params.range, context);
    }

    codeActions = await getCodeActions(diagnostics, textDocument, _params);

    return codeActions;
  }
)

// Verum's fixes come from the text (./verum/actions), not from diagnostics:
// the editor's cover syntax only.
function verumCodeActions(doc: TextDocument, range: Range, context: CodeActionContext): CodeAction[] {
  // `only` names kinds by prefix; '' is all of them.
  if (context.only && !context.only.some(k => k === '' || k === CodeActionKind.QuickFix)) { return []; }
  try {
    const touches = (a: Range, b: Range): boolean => doc.offsetAt(a.start) <= doc.offsetAt(b.end) && doc.offsetAt(b.start) <= doc.offsetAt(a.end);
    return verumActions(doc.getText(), { start: doc.offsetAt(range.start), end: doc.offsetAt(range.end) }).map(a => {
      const at = { start: doc.positionAt(a.at.start), end: doc.positionAt(a.at.end) };
      const fixed = a.syntax ? context.diagnostics.filter(d => d.source === 'verum' && touches(d.range, at)) : [];
      return {
        title: a.title,
        kind: CodeActionKind.QuickFix,
        diagnostics: fixed.length > 0 ? fixed : undefined,
        edit: { changes: { [doc.uri]: a.edits.map(e => ({ range: { start: doc.positionAt(e.start), end: doc.positionAt(e.end) }, newText: e.text })) } },
      };
    });
  } catch (e) {
    // As with completion: say so in the log, offer nothing.
    connection.console.error(`Verum code actions failed on ${doc.uri}: ${e}`);
    return [];
  }
}

async function getCodeActions(diagnostics: Diagnostic[], textDocument: TextDocument, params: CodeActionParams): Promise<CodeAction[]> {
  let codeActions: CodeAction[] = [];
  const labelPrefix = 'Replace with ';

  // Get quick fixes for each diagnostic
  diagnostics.forEach(diagnostic => {
    const { range, relatedInformation } = diagnostic;
    const message = (relatedInformation || [])[0]?.message || "";
    // Diagnostics are either suggestions or generic 'Reach compilation error encountered' messages
    if (message.startsWith(DID_YOU_MEAN_PREFIX)) {
      const suggestions = message.substring(DID_YOU_MEAN_PREFIX.length).split(',');
      suggestions.forEach(suggestion => {
        codeActions.push(getQuickFix(diagnostic, labelPrefix + suggestion, range, suggestion, textDocument));
      });
    } else if (diagnostic.code === 'RE0002') {
      // Grab the general starting area of
      // the diagnostic.
      const { start } = range;

      // Then, start analyzing text from
      // the *beginning* of the line
      // containing the Diagnostic, since
      // the Diagnostic may start in the
      // middle of a declaration, i.e., it
      // may not contain "let", especially
      // if indented, like "    let ...".
      start.character = 0;

      const text = textDocument.getText(range);

      // This edit does not handle all possible
      // causes of RE0002! It only handles what
      // I imagine could be a common error where
      // developers assume "let" is a keyword.
      const newText = text.replace('let', 'var');

      if (newText !== text) {
        const textEdit: TextEdit = {
          newText, range,
        };
        const changes = {
          [ textDocument.uri ]: [ textEdit ]
        };
        const edit: WorkspaceEdit = { changes };
        const title = "Change 'let' to 'var'.";
        const codeAction: CodeAction = {
          diagnostics: [ diagnostic ],
          edit,
          kind: CodeActionKind.QuickFix,
          title
        };
        codeActions.push(codeAction);
      }
    } else if (diagnostic.code === "RE0048") {
      const title = "Add Reach program header.";

      // Extract the error message from Reach's
      // compiler, from the diagnostic variable.
      const { message } = diagnostic;

      // This is a relatively robust regular
      // expression. It'll find a match even if
      // the compiler's error message changes to
      // "reach 0.1";, 'reach 0.1', `reach 0.1`,
      // or "reach 1001.74", for example.
      const regEx: RegExp =
        /('|"|`)reach \d+\.\d+\1;?/;
      const regExMatch = message.match(regEx);

      // If, for some reason, a match doesn't
      // exist, which should never happen, use
      // 'reach 0.1'; as fallback text.
      let newText: string = "'reach 0.1';";
      if (regExMatch) {
        newText = regExMatch[0];
        console.debug(newText, regExMatch);
      }
      // Add newlines to improve readability.
      newText += "\n\n";

      const textEdit: TextEdit = {
        newText,
        range
      };
      const changes = {
        [ textDocument.uri ]: [ textEdit ]
      };
      const edit: WorkspaceEdit = {
        changes
      };
      const codeAction: CodeAction = {
        edit,
        diagnostics: [ diagnostic ],
        kind: CodeActionKind.QuickFix,
        title
      };
      codeActions.push(codeAction);
    }
  });

  return codeActions;
}

function getQuickFix(diagnostic: Diagnostic, title: string, range: Range, replacement: string, textDocument: TextDocument): CodeAction {
  let textEdit: TextEdit = {
    range: range,
    newText: replacement
  };
  let workspaceEdit: WorkspaceEdit = {
    changes: { [textDocument.uri]: [textEdit] }
  }
  let codeAction: CodeAction = {
    title: title,
    kind: CodeActionKind.QuickFix,
    edit: workspaceEdit,
    diagnostics: [diagnostic]
  }
  return codeAction;
}

const GET_KEYWORDS_FOR = (
  currentLine: string | undefined,
  map: { [key: string]: string[]; },
  fallbackCompletionList: string[]
): string[] => {
  for (const keywordWithPeriod in map)
    if (currentLine?.endsWith(keywordWithPeriod))
      return map[keywordWithPeriod];

  return fallbackCompletionList;
};

// This handler provides the initial list of the
// completion items.
connection.onCompletion((
  textDocumentPosition: TextDocumentPositionParams
): CompletionItem[] => {
  const {
    textDocument,
    position
  } = textDocumentPosition;

  console.debug(position);

  if (isVerum(textDocument.uri)) {
    const doc = documents.get(textDocument.uri);
    if (doc === undefined) { return []; }
    try {
      return verumCompletions(doc.getText(), doc.offsetAt(position), {
        snippets: hasSnippetCapability,
        ...verumOptions(textDocument.uri),
      }).map(c => ({
        label: c.label,
        kind: VERUM_COMPLETION_KIND[c.kind],
        detail: c.detail,
        documentation: c.documentation === undefined ? undefined : { kind: 'markdown', value: c.documentation },
        insertText: c.insertText,
        insertTextFormat: c.kind === 'snippet' ? InsertTextFormat.Snippet : undefined,
      }));
    } catch (e) {
      // As with the editor parser: say so in the log, offer nothing.
      connection.console.error(`Verum completion failed on ${textDocument.uri}: ${e}`);
      return [];
    }
  }

  const currentDocument = documents.get(
    textDocument.uri
  );

  // Grab the current line.
  const currentLine = currentDocument?.getText(
    {
      start: {
        line: position.line,
        character: 0
      },
      end: position
    }
  );

  console.debug(currentLine);

  // Do we have "smart auto-complete" for this
  // keyword? If so, just give the "smart"
  // suggestions. Otherwise, give the regular
  // suggestions.
  const keywords: string[] = GET_KEYWORDS_FOR(
    currentLine,
    KEYWORD_WITH_PERIOD_TO_KEYWORDS_LIST,
    REACH_KEYWORDS
  );

  // The passed parameter contains the position of
  // the text document in which code complete got
  // requested.
  return keywords.map(keyword => ({
    label: keyword,
    kind: KEYWORD_TO_COMPLETION_ITEM_KIND[
      keyword
    ] || CompletionItemKind.Text,
    data: undefined,
    detail: `(${
      KEYWORD_TO_ITEM_KIND_IMPORT[keyword]
    })`,
    documentation: {
      kind: 'markdown',
      value: KEYWORD_TO_DOCUMENTATION[keyword]
    },
  }));
});

const VERUM_COMPLETION_KIND: { [k in CompletionKind]: CompletionItemKind } = {
  keyword: CompletionItemKind.Keyword,
  snippet: CompletionItemKind.Snippet,
  function: CompletionItemKind.Function,
  value: CompletionItemKind.Variable,
  type: CompletionItemKind.Struct,
  constructor: CompletionItemKind.EnumMember,
  module: CompletionItemKind.Module,
  field: CompletionItemKind.Field,
  participant: CompletionItemKind.Constant,
  interface: CompletionItemKind.Interface,
  event: CompletionItemKind.Event,
};

// The files Verum documents are in and import, for the completion, hover,
// definitions, references and renames that cross files. A file is named by its path,
// or by its URI if it is not on disk (an unsaved document).
const verumFileOf = (uri: string): string => uri.startsWith('file:') ? fileURLToPath(uri) : uri;

const openDocument = (file: string): TextDocument | undefined =>
  documents.all().filter(d => verumFileOf(d.uri) === file)[0];

const MAX_VERUM_FILES = 5000;
let rootFolders: string[] = [];
// Whether the client takes an outline as a tree, or else as a list.
let hasSymbolTreeCapability: boolean = false;

const verumFiles: VerumFiles = {
  // A file open in the editor is read as it is there, unsaved changes
  // included; another one from disk if it is at most 1 MiB.
  read(file) {
    const open = openDocument(file);
    if (open !== undefined) { return open.getText(); }
    try {
      return fs.statSync(file).size > 1 << 20 ? undefined : fs.readFileSync(file, 'utf-8');
    } catch (e) {
      return undefined;
    }
  },
  // A path relative to the importing file's folder, not a package
  // (`@account/repo...`).
  resolve(from, path) {
    return !isAbsolute(from) || path.startsWith('@') || isAbsolute(path) ? undefined : resolve(dirname(from), path);
  },
  // The open documents, and the files in the workspace's folders outside
  // node_modules and hidden folders. Links are not followed.
  all() {
    const out = new Set(documents.all().filter(d => isVerum(d.uri)).map(d => verumFileOf(d.uri)));
    const dirs = rootFolders.slice();
    for (let dir = dirs.pop(); dir !== undefined; dir = dirs.pop()) {
      let entries: any[];
      try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch (e) { continue; }
      for (const d of entries) {
        if (d.isDirectory()) {
          if (d.name !== 'node_modules' && !d.name.startsWith('.')) { dirs.push(join(dir, d.name)); }
        } else if (d.isFile() && isVerum(d.name)) {
          out.add(join(dir, d.name));
          if (out.size >= MAX_VERUM_FILES) {
            connection.console.warn(`Only the first ${MAX_VERUM_FILES} .verum files are searched.`);
            return [...out];
          }
        }
      }
    }
    return [...out];
  },
};

// The text of a file a Verum document imports (`import "f" as M`).
function readVerumImport(uri: string, path: string): string | undefined {
  const file = verumFiles.resolve(verumFileOf(uri), path);
  return file === undefined ? undefined : verumFiles.read(file);
}

// The locations of spans of files, which must be readable.
function verumLocations(spans: VerumReference[]): Location[] {
  const docs = new Map<string, TextDocument>();
  return spans.map(s => {
    const doc = docs.get(s.file) || openDocument(s.file)
      || TextDocument.create(pathToFileURL(s.file).href, 'reach-verum', 0, verumFiles.read(s.file) || '');
    docs.set(s.file, doc);
    return { uri: doc.uri, range: { start: doc.positionAt(s.start), end: doc.positionAt(s.end) } };
  });
}

function insertSnippet(_textDocumentPosition: TextDocumentPositionParams, snippetText: string, completionItems: CompletionItem[], imports: string | undefined, label: string, sortOrder: number) {
  let textEdit: TextEdit = {
    range: {
      start: _textDocumentPosition.position,
      end: _textDocumentPosition.position
    },
    newText: snippetText
  };
  let completionItem: CompletionItem = {
    label: label,
    kind: CompletionItemKind.Snippet,
    data: undefined,
    textEdit: textEdit,
    sortText: String(sortOrder)
  };
  // check if imports should be added
  let textDocument = documents.get(_textDocumentPosition.textDocument.uri)
  let textDocumentContents = textDocument?.getText()
  if (imports !== undefined && (textDocumentContents === undefined || !String(textDocumentContents).includes(imports))) {
    let additionalTextEdit = {
      range: {
        start: { line: 0, character: 0 },
        end: { line: 0, character: 0 }
      },
      newText: imports
    };
    completionItem.additionalTextEdits = [additionalTextEdit]
  }

  completionItems.push(completionItem);
}

// This handler resolves additional information for the item selected in
// the completion list.
connection.onCompletionResolve(
  (item: CompletionItem): CompletionItem => {
    return item;
  }
);

function verumDocumentHover(doc: TextDocument, position: HoverParams['position']): Hover | null {
  try {
    const h = verumHover(doc.getText(), doc.offsetAt(position), {
      ...verumOptions(doc.uri),
    });
    if (h === undefined) { return null; }
    const parts: string[] = [];
    if (h.signature) { parts.push('```reach-verum\n' + h.signature + '\n```'); }
    if (h.documentation) { parts.push(h.documentation); }
    return {
      contents: { kind: 'markdown', value: parts.join('\n\n') },
      range: { start: doc.positionAt(h.start), end: doc.positionAt(h.end) },
    };
  } catch (e) {
    // As with completion: say so in the log, show nothing.
    connection.console.error(`Verum hover failed on ${doc.uri}: ${e}`);
    return null;
  }
}

function formatVerum(uri: string, options: FormattingOptions, range?: Range): TextEdit[] | null {
  const doc = documents.get(uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    return verumFormat(doc.getText(), options, range && { start: doc.offsetAt(range.start), end: doc.offsetAt(range.end) })
      .map(e => ({ range: { start: doc.positionAt(e.start), end: doc.positionAt(e.end) }, newText: e.text }));
  } catch (e) {
    // As with completion: say so in the log, change nothing.
    connection.console.error(`Verum formatting failed on ${doc.uri}: ${e}`);
    return null;
  }
}

connection.onDocumentFormatting((params): TextEdit[] | null => formatVerum(params.textDocument.uri, params.options));
connection.onDocumentRangeFormatting((params): TextEdit[] | null => formatVerum(params.textDocument.uri, params.options, params.range));

// As LSP 3.17's InlayHint.
interface InlayHint { position: Position; label: string; kind: 1 | 2; tooltip?: string; paddingRight?: boolean }

connection.onRequest('textDocument/inlayHint', (params: { textDocument: { uri: string }; range: Range }): InlayHint[] | null => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    return verumHints(doc.getText(), { start: doc.offsetAt(params.range.start), end: doc.offsetAt(params.range.end) }, {
      ...verumOptions(doc.uri),
    }).map(h => ({
      position: doc.positionAt(h.at),
      label: h.label,
      kind: h.kind === 'type' ? 1 : 2,
      tooltip: h.tooltip,
      paddingRight: h.kind === 'parameter',
    }));
  } catch (e) {
    // As with completion: say so in the log, show nothing.
    connection.console.error(`Verum inlay hints failed on ${doc.uri}: ${e}`);
    return null;
  }
});

connection.onFoldingRanges((params): FoldingRange[] | null => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    return verumFolds(doc.getText()).map(f => ({ startLine: f.start, endLine: f.end, kind: f.kind }));
  } catch (e) {
    // As with completion: say so in the log, fold nothing.
    connection.console.error(`Verum folding failed on ${doc.uri}: ${e}`);
    return null;
  }
});

connection.languages.semanticTokens.on((params): SemanticTokens => {
  const doc = documents.get(params.textDocument.uri);
  const out = new SemanticTokensBuilder();
  if (doc === undefined || !isVerum(doc.uri)) { return out.build(); }
  try {
    for (const t of verumTokens(doc.getText(), verumOptions(doc.uri))) {
      const { line, character } = doc.positionAt(t.start);
      const modifiers = t.modifiers.reduce((bits, m) => bits | 1 << TOKEN_MODIFIERS.indexOf(m), 0);
      out.push(line, character, t.end - t.start, TOKEN_TYPES.indexOf(t.type), modifiers);
    }
    return out.build();
  } catch (e) {
    // As with completion: say so in the log. The grammar still highlights.
    connection.console.error(`Verum semantic highlighting failed on ${doc.uri}: ${e}`);
    return new SemanticTokensBuilder().build();
  }
});

connection.onSignatureHelp((params): SignatureHelp | null => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    const h = verumSignatureHelp(doc.getText(), doc.offsetAt(params.position), {
      ...verumOptions(doc.uri),
    });
    if (h === undefined) { return null; }
    // Keep the signature the user chose with the arrow keys.
    const shown = params.context?.activeSignatureHelp;
    const chosen = shown?.activeSignature ?? -1;
    const keep = shown !== undefined && shown.signatures.length === h.signatures.length
      && shown.signatures.every((s, i) => s.label === h.signatures[i].label)
      && h.signatures[chosen]?.parameters.length > h.activeParameter;
    return {
      signatures: h.signatures.map(s => ({
        label: s.label,
        documentation: s.documentation === undefined ? undefined : { kind: 'markdown', value: s.documentation },
        parameters: s.parameters.map(([start, end]) => ({ label: hasLabelOffsetCapability ? [start, end] : s.label.slice(start, end) })),
      })),
      activeSignature: keep ? chosen : h.activeSignature,
      activeParameter: h.activeParameter,
    };
  } catch (e) {
    // As with completion: say so in the log, show nothing.
    connection.console.error(`Verum signature help failed on ${doc.uri}: ${e}`);
    return null;
  }
});

connection.onDefinition((params): Location[] => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return []; }
  const file = verumFileOf(doc.uri);
  try {
    return verumLocations(verumDefinition(doc.getText(), doc.offsetAt(params.position), {
      ...verumOptions(doc.uri),
    }).map(d => ({ ...d, file: d.path === undefined ? file : verumFiles.resolve(file, d.path) as string })));
  } catch (e) {
    // As with completion: say so in the log, offer nothing.
    connection.console.error(`Verum definition failed on ${doc.uri}: ${e}`);
    return [];
  }
});

connection.onReferences((params): Location[] => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return []; }
  try {
    return verumLocations(verumReferences(verumFileOf(doc.uri), doc.offsetAt(params.position), verumFiles, params.context.includeDeclaration));
  } catch (e) {
    connection.console.error(`Verum references failed on ${doc.uri}: ${e}`);
    return [];
  }
});

const VERUM_SYMBOL_KIND: { [k in OutlineKind]: SymbolKind } = {
  module: SymbolKind.Module,
  value: SymbolKind.Variable,
  function: SymbolKind.Function,
  data: SymbolKind.Enum,
  record: SymbolKind.Struct,
  alias: SymbolKind.Struct,
  constructor: SymbolKind.EnumMember,
  interface: SymbolKind.Interface,
  protocol: SymbolKind.Class,
  participant: SymbolKind.Object,
  field: SymbolKind.Field,
  method: SymbolKind.Method,
  event: SymbolKind.Event,
  block: SymbolKind.Namespace,
  step: SymbolKind.Event,
};

connection.onDocumentSymbol((params): DocumentSymbol[] | SymbolInformation[] | null => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  const range = (s: { start: number; end: number }): Range => ({ start: doc.positionAt(s.start), end: doc.positionAt(s.end) });
  const tree = (s: VerumSymbol): DocumentSymbol => ({
    name: s.name,
    detail: s.detail,
    kind: VERUM_SYMBOL_KIND[s.kind],
    range: range(s),
    selectionRange: range(s.selection),
    children: s.children.map(tree),
  });
  const list = (ss: VerumSymbol[], containerName?: string): SymbolInformation[] => ss.reduce((out: SymbolInformation[], s) => out.concat(
    { name: s.name, kind: VERUM_SYMBOL_KIND[s.kind], location: { uri: doc.uri, range: range(s) }, containerName },
    list(s.children, s.name)), []);
  try {
    const outline = verumOutline(doc.getText());
    return hasSymbolTreeCapability ? outline.map(tree) : list(outline);
  } catch (e) {
    connection.console.error(`Verum outline failed on ${doc.uri}: ${e}`);
    return null;
  }
});

// A refused rename answers with its reason, which the editor shows.
function verumRenameError(uri: string, e: unknown): ResponseError<void> {
  if (e instanceof RenameRefused) { return new ResponseError(ErrorCodes.InvalidRequest, e.message); }
  connection.console.error(`Verum rename failed on ${uri}: ${e}`);
  return new ResponseError(ErrorCodes.InternalError, 'The rename failed; see the language server\'s log.');
}

connection.onPrepareRename((params) => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    const at = verumRenameRange(verumFileOf(doc.uri), doc.offsetAt(params.position), verumFiles);
    return { start: doc.positionAt(at.start), end: doc.positionAt(at.end) };
  } catch (e) {
    return verumRenameError(doc.uri, e);
  }
});

connection.onRenameRequest((params) => {
  const doc = documents.get(params.textDocument.uri);
  if (doc === undefined || !isVerum(doc.uri)) { return null; }
  try {
    const edits = verumRename(verumFileOf(doc.uri), doc.offsetAt(params.position), params.newName, verumFiles);
    const changes: { [uri: string]: TextEdit[] } = {};
    verumLocations(edits).forEach((l, i) => {
      (changes[l.uri] = changes[l.uri] || []).push({ range: l.range, newText: edits[i].newText });
    });
    return { changes };
  } catch (e) {
    return verumRenameError(doc.uri, e);
  }
});

connection.onHover(

  async (_params: HoverParams): Promise<Hover | null> => {
    let textDocument = documents.get(_params.textDocument.uri)
    let position = _params.position
    if (textDocument !== undefined && isVerum(textDocument.uri)) {
      return verumDocumentHover(textDocument, position);
    }
    let hover: Hover = {
      contents: ""
    }
    if (textDocument !== undefined) {
      var start = {
        line: position.line,
        character: 0,
      };
      var end = {
        line: position.line + 1,
        character: 0,
      };
      var text = textDocument.getText({ start, end });
      var index = textDocument.offsetAt(position) - textDocument.offsetAt(start);

      var word = getWord(text, index, true);
      let documentation = KEYWORD_TO_DOCUMENTATION[word];
      if (documentation) {
        hover.contents = documentation;
        return hover;
      }

      var word = getWord(text, index, false);
      documentation = KEYWORD_TO_DOCUMENTATION[word];
      if (documentation) {
        hover.contents = documentation;
        return hover;
      }
    }
    return hover;
  }

);

function getWord(text: string, index: number, includeDot: boolean) {
  var beginSubstring = text.substring(0, index);

  var endSubstring = text.substring(index, text.length);
  var boundaryRegex;
  if (includeDot) {
    boundaryRegex = /[^0-9a-zA-Z.]{1}/g; // boundaries are: not alphanumeric or dot
  } else {
    boundaryRegex = /[^0-9a-zA-Z]{1}/g; // boundaries are: not alphanumeric or dot
  }
  var first = lastIndexOfRegex(beginSubstring, boundaryRegex) + 1;
  var last = index + indexOfRegex(endSubstring, boundaryRegex);

  return text.substring(first !== -1 ? first : 0, last !== -1 ? last : text.length - 1);
}

// Make the text document manager listen on the connection
// for open, change and close text document events
documents.listen(connection);

// Listen on the connection
connection.listen();
