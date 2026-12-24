# Verum language server

Syntax errors, semantic highlighting, code completion, signature help, hover documentation, go to definition, find references, rename, document outline, code folding, formatting, quick fixes and inlay hints for `.verum` files, from the language server in this repository's `vsce/server`.

Build the server before you start it:

```
cd vsce
npm ci
npm run compile
```

The command runs `$PROJECT_DIR$/vsce/server/out/server.js`, so it finds the server when this repository is the open project.
To use the server from another project, replace `$PROJECT_DIR$` in the command with the absolute path to your checkout.
It needs `node` on your `PATH`.

For syntax highlighting, add the `vsce` directory of your checkout in `Settings | Editor | TextMate Bundles`.
