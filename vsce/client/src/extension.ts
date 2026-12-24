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

import * as path from 'path';
import {
  AccessibilityInformation,
  commands,
  ConfigurationTarget,
  env,
  ExtensionContext,
  languages,
  LanguageStatusItem,
  LanguageStatusSeverity,
  Terminal,
  Uri,
  window,
  workspace,
} from 'vscode';
import { initButtons } from './buttons';
import {
  LanguageClient,
  LanguageClientOptions,
  ServerOptions,
  TransportKind,
} from 'vscode-languageclient/node';
import CHECK_FOR_UPDATES_USING from './util/checkForUpdates';
import { CommandsTreeDataProvider, DocumentationTreeDataProvider, HelpTreeDataProvider } from './CommandsTreeDataProvider';
import { terminalOptions } from "./terminalOptions";
import { For, REACH_SCRIPT_URL } from './constants';
import { registerInlayHints } from './inlayHints';

const COMMANDS = require('../../data/commands.json');

let client: LanguageClient;
let terminal: Terminal;

export function activate(context: ExtensionContext) {
  // The server is implemented in node
  let serverModule = context.asAbsolutePath(path.join('server', 'out', 'server.js'));
  // The debug options for the server
  // --inspect=6009: runs the server in Node's Inspector mode so VS Code can attach to the server for debugging
  let debugOptions = { execArgv: ['--nolazy', '--inspect=6009'] };

  // If the extension is launched in debug mode then the debug server options are used
  // Otherwise the run options are used
  let serverOptions: ServerOptions = {
    run: { module: serverModule, transport: TransportKind.ipc },
    debug: {
      module: serverModule,
      transport: TransportKind.ipc,
      options: debugOptions
    }
  };

  terminal = window.createTerminal(terminalOptions);
  const reachExecutablePath = workspace.getConfiguration().get(
    'reachide.relativePathToShellScript'
  ) as string;
  // Without an open folder there is no `reach` script to run, but the
  // language server still works.
  const folder = workspace.workspaceFolders?.[0];
  const reachPath = folder && path.join(folder.uri.fsPath, reachExecutablePath);
  registerCommands(context, reachPath);

  const sourceFiles = workspace.createFileSystemWatcher('**/*.{rsh,verum}');

  // Options to control the language client
  const clientOptions: LanguageClientOptions = {
    // Register the server for Reach .rsh documents, and for Verum .verum
    // documents, which it checks with the editor parser from Verum.g4
    documentSelector: [
      {
        pattern: '**/*.rsh',
        scheme: 'file'
      },
      {
        pattern: '**/*.verum',
        scheme: 'file'
      }
    ],
    synchronize: {
      // Notify the server about file changes to '.clientrc files contained in the workspace
      fileEvents: sourceFiles
    }
  };

  // Background compilation runs for .rsh documents only.
  const documentSelector = [{ pattern: '**/*.rsh', scheme: 'file' }];
  const id = 'reach.automaticBackgroundCompilationStatus';
  const langStatItem: LanguageStatusItem =
    languages.createLanguageStatusItem(id, documentSelector);

  const label =
    'Automatic, background compilation status for Reach files';
  langStatItem.accessibilityInformation = { label };
  langStatItem.detail = label;
  langStatItem.text = 'Reach ABC';

  // Create the language client and start the client.
  client = new LanguageClient(
    'reachide',
    'Reach IDE',
    serverOptions,
    clientOptions
  );

  // Start the client. This will also launch the server
  client.start();
  registerInlayHints(context, client, sourceFiles);

  initButtons(context);

  const reset = (lsi: LanguageStatusItem) => {
    lsi.busy = false;
    lsi.detail = label;
    lsi.severity = LanguageStatusSeverity.Information;
    lsi.text = 'Reach ABC';
  };

  const commencedHandler = () => {
    reset(langStatItem);
    langStatItem.busy = true;
    langStatItem.detail +=
      '\n\nCompilation currently in progress...';
  };

  const completedHandler = () => {
    reset(langStatItem);
    langStatItem.detail +=
      '\n\nCompilation completed successfully!';
    langStatItem.text += ` $(check)`;
  };

  const errorDuringCompHandler = (reason: string) => {
    reset(langStatItem);
    langStatItem.detail += `\n\n${reason}`;
    langStatItem.severity = LanguageStatusSeverity.Error;
    langStatItem.text += ` $(error)`;
  };

  const cccHandler = (reason: string) => {
    reset(langStatItem);
    langStatItem.detail += "\n\nCompilation couldn't commence!";
    langStatItem.detail += ` ${reason}`;
    langStatItem.severity = LanguageStatusSeverity.Error;
    langStatItem.text += ` $(circle-slash)`;
  };

  client.onReady().then(() => {
    if (reachPath) CHECK_FOR_UPDATES_USING(reachPath);

    client.onNotification(
      For.commencedCompilation, commencedHandler
    );
    client.onNotification(
      For.completedCompilation, completedHandler
    );
    client.onNotification(
      For.errorDuringCompilation, errorDuringCompHandler
    );
    client.onNotification(
      For.compilationCouldntCommence, cccHandler
    );
  });

  // Inject association for .rsh file type
  if (folder?.uri.scheme === 'file') {
    associateRshFiles();
  }

  window.registerTreeDataProvider('reach-commands', new CommandsTreeDataProvider());
  window.registerTreeDataProvider('reach-help', new HelpTreeDataProvider());
  window.registerTreeDataProvider('reach-docs', new DocumentationTreeDataProvider());
};

const commandHelper = (
  context: ExtensionContext,
  reachPath: string | undefined
) => (label: string) => {
  const disposable = commands.registerCommand(`reach.${label}`, () => {
    if (!reachPath) {
      window.showErrorMessage(
        'Open a folder to run Reach commands.'
      );
      return;
    }
    if (label === 'update') {
      // Not `reach update`: see ./util/update.
      return CHECK_FOR_UPDATES_USING(reachPath, true);
    }
    terminal.show();
    if (label === 'download Reach shell script') {
      terminal.sendText(`curl -fsS ${REACH_SCRIPT_URL} -o "${reachPath}" && chmod +x "${reachPath}"`);
    } else {
      terminal.sendText(`"${reachPath}" ${label}`);
    }
  });
  context.subscriptions.push(disposable);
};

const urlHelper = (
  context: ExtensionContext,
  label: string,
  url: string
) => {
  const disposable = commands.registerCommand(`reach.${label}`, () => {
    env.openExternal(Uri.parse(url));
  });
  context.subscriptions.push(disposable);
};

function registerCommands(context: ExtensionContext, reachPath: string | undefined) {
  const cmdHelper = commandHelper(context, reachPath);

  // If a command has a url, we should call
  // something like
  // urlHelper(context, 'docs', 'https://link');
  // Otherwise, call something like
  // cmdHelper('compile');
  COMMANDS.forEach((commandObject: {
    label: string; url?: string;
  }) => {
    // Extract all the properties we might need
    // from the parameter.
    const { label, url } = commandObject;
    commandObject.url ?
      urlHelper(context, label, url) :
      cmdHelper(label);
  });
};

// Uses VS Code's settings API, which keeps the comments and other
// settings in .vscode/settings.json, and leaves a file it can't parse
// alone. Settings that users already have are not changed.
async function associateRshFiles() {
  const config = workspace.getConfiguration();
  const isSet = (key: string): boolean => {
    const { globalValue, workspaceValue } =
      config.inspect(key) ?? {};
    return globalValue !== undefined || workspaceValue !== undefined;
  };

  try {
    const associations = 'files.associations';
    if (config.get<{ [glob: string]: string }>(associations, {})['*.rsh'] === undefined) {
      await config.update(associations, {
        ...config.inspect<object>(associations)?.workspaceValue,
        '*.rsh': 'javascript'
      }, ConfigurationTarget.Workspace);
    }

    const completeCalls = 'javascript.suggest.completeFunctionCalls';
    if (!isSet(completeCalls)) {
      await config.update(
        completeCalls, true, ConfigurationTarget.Workspace
      );
    }
  } catch (error) {
    console.error(`Could not update the workspace settings: ${error}`);
  }
};

export function deactivate(): Thenable<void> | undefined {
  if (client) {
    return client.stop();
  }
};