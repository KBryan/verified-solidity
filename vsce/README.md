# Reach IDE

This extension provides IDE support for the Reach DApp programming language.

This project implements a Reach language server and VS Code extension to help with writing Reach programs that can be deployed onto Ethereum and Algorand.

**[Download](https://marketplace.visualstudio.com/items?itemName=reachsh.reach-ide)**

## Screenshot
![screenshot](images/screenshot.png)

## Features
This extension will automatically download and set up the Reach compiler along with providing:
- Syntax support for Reach programs (`.rsh` files)
- Syntax highlighting, and syntax errors as you type, in Verum programs (`.verum` files), from Verum's grammar
- Code completion in Verum programs: keywords and snippets for where the cursor is, names in scope, types, participants, `interact.` fields, API, view and event members, and the members of imported modules
- Hover documentation in Verum programs: what a keyword or built-in does, and the declaration of a name
- Semantic highlighting of Verum programs: types, constructors, participants, parameters and functions told apart
- Signature help in Verum programs: a call's parameters, as you write its arguments
- Go to definition in Verum programs, including into imported `.verum` and `.rsh` files
- Find references in Verum programs, across the `.verum` files in the open folders
- Rename symbol in Verum programs, in the same files, refused when the new name would collide with another
- Outline of Verum programs: their declarations, and the steps of the protocol
- Code folding in Verum programs, by their structure, with `// #region` and `// #endregion`
- Formatting of Verum programs, whole or a selection: indentation, spacing and blank lines
- Quick fixes in Verum programs: JavaScript spellings (`&&`, `===`, `c ? a : b`), other mistakes with one correction, and the missing arms of a `match`
- Inlay hints in Verum programs: the types of names whose type is written elsewhere, and the parameters that literal arguments are for
- In files of tests (`.test.verum`), completion, hover, highlighting and signature help for what `verumc --test` gives them, such as `deploy`, `send` and `refused`, and not for what only programs can use
- Outside VS Code, the language server runs with `node server/out/server.js --stdio`; the docs' editor-support guide shows how to use it in JetBrains IDEs through LSP4IJ, from the server template in `lsp4ij/verum`
- Real time diagnostic highlighting for Reach compilation errors
- Quick fixes with suggestions provided by Reach compiler
- Hover documentation for all Reach keywords
- Snippet insertion for Reach templates
- Buttons to compile and Run Reach programs
- A Button to open the Reach documentation
- Right-click menu commands to:
	- Compile a program
	- Run a program
	- Update Reach's Docker images (this never changes your `reach` script)
