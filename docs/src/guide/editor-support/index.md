# {#guide-editor-support} IDE/Text Editor Support

For Verum, the VS Code extension in this repository's `vsce/` highlights `.verum` files, marks syntax errors as you type, completes code, describes the word you hover over, goes to a name's definition, and finds its references; see [Verum](##guide-verum).
In JetBrains IDEs such as WebStorm, the same language server runs through the LSP4IJ plugin; see [Verum in JetBrains IDEs](##guide-install-JetBrains-verum).
The plugins below are for Reach `.rsh` files.

There are a number of text editor plugins available to provide a better development experience for Reach.
These plugins provide syntax highlighting, build commands, key mappings, snippets, and more.
The following plugins are available:

+ Visual Studio Code: [Reach IDE](https://marketplace.visualstudio.com/items?itemName=reachsh.reach-ide)
+ Atom: [Reach Language Support](https://atom.io/packages/language-reach), [Reach IDE](https://atom.io/packages/reach-ide)
+ Sublime Text: [Reach IDE](https://github.com/chrisnevers/reach-ide-sublime)

We highly recommend using Visual Studio Code IDE, it is the most advanced `Reach` extension.

# {#guide-install-VSCode} Install VSCode

Visual Studio Code (VSCode) enables users to both write and compile `Reach` code.
With the `Reach IDE VSCode extension` installed, VSCode compiles automatically in the background and alerts users of coding errors in seconds when the necessary prerequisites, such as Docker, are installed and running.

1. Download the [VSCode](https://code.visualstudio.com/download) IDE.
2. Double-click the file to install VSCode.
3. In VSCode, click extensions in the left panel.

![VSCode extensions`](/guide/editor-support/VS-extensions.png)

4. Search for `Reach`, and then install the most recent version of the `Reach IDE` extension.

![Reach-IDE`](/guide/editor-support/VS-Reach-IDE.png)

# {#guide-install-Atom} Install Atom

1. Download and install [Atom](https://github.com/atom/atom/releases/tag/v1.59.0) matching your system.
2. In Atom, click `File\Settings`.
3. Click `Install`.

![Click Install](/guide/editor-support/Atom-InstallBTN.png)

4. Type `Reach`.

![Search for Reach](/guide/editor-support/Atom-SearchReach.png)

5. Install `Reach IDE`.

![Reach-IDE`](/guide/editor-support/Atom-Reach-IDE.png)

6. Install `Reach Language Support`.

![Reach-language`](/guide/editor-support/Atom-LanguageReach.png)

# {#guide-install-Sublime} Install Sublime

1. Download and install [Sublime](https://www.sublimetext.com/).
2. Download the [Reach-IDE](https://github.com/chrisnevers/reach-ide-sublime/releases).
3. Unzip the `Reach-IDE` into the `\Sublime Text\Packages` folder of your Sublime installation.
4. Open your project in Sublime.
5. Click `Tools\Command Palette`, and then type `Reach`.

![Command Palette`](/guide/editor-support/CommandPalette.png)

6. Click `Set Syntax:Reach`.

![Set Syntax:Reach](/guide/editor-support/ReachSyntax.png)

7. Repeat 5 and then select `Reach - Compile` to build with `Reach`.

# {#guide-install-JetBrains-verum} Verum in JetBrains IDEs

JetBrains IDEs such as WebStorm and IntelliJ IDEA run Verum's language server through the [LSP4IJ](https://github.com/redhat-developer/lsp4ij) plugin, which gives `.verum` files the same syntax errors, semantic highlighting, completion, signature help, hover documentation, go to definition, find references, rename, document outline, code folding, formatting, quick fixes and inlay hints as VS Code.
No Verum plugin is published in the JetBrains Marketplace; you install LSP4IJ and import the server from a template in this repository.
The server runs from a checkout of this repository and needs Node.js.

1. Build the language server:

```cmd
$ cd vsce
$ npm ci
$ npm run compile
```

2. Install LSP4IJ from `Settings\Plugins`, or from the command line (for WebStorm on macOS, `/Applications/WebStorm.app/Contents/MacOS/webstorm installPlugins com.redhat.devtools.lsp4ij`), and restart the IDE.
3. In `Settings\Languages & Frameworks\Language Servers`, click `+`, choose `Import from custom template...` in the `Template` list, and select the `vsce/lsp4ij/verum` directory of your checkout.
The template sets the command to `node "$PROJECT_DIR$/vsce/server/out/server.js" --stdio` and maps `*.verum` files to language id `verum`.
4. If the checkout is not the project you have open, replace `$PROJECT_DIR$` in the command with the absolute path to your checkout.
5. For syntax highlighting, add the `vsce` directory of your checkout in `Settings\Editor\TextMate Bundles`; the IDE reads the Verum grammar from the extension's `package.json`.

Instead of the template, you can add the server by hand: name it `Verum`, set the command to `node /path/to/checkout/vsce/server/out/server.js --stdio`, and in the `Mappings` tab add the file name pattern `*.verum` with language id `verum`.

Open a `.verum` file, such as `examples/arbiter-escrow-verum/index.verum`, to start the server.
The `Language Servers` tool window shows its log and the messages it exchanges with the IDE.
After changing or updating the server, run `npm run compile` again and restart the server from that window.
