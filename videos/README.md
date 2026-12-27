# Verum videos

Scripts for three short screen recordings with voiceover, for developers who have seen some Solidity:

1. [What Verum is](1-what-is-verum.md), about 2 minutes
2. [Install the compiler](2-install.md), about 3 minutes
3. [Your first program](3-first-program.md), about 7 minutes

They use the public release 0.1.15.
In each script, **Screen** is what to show or type, and quoted text is the narration.

`programs/` has the program of video 3 at each stage, with the compiler's exact output in the `.txt` file next to it.
Viewers see only one file, `index.verum`, which changes.

## Before recording

- Use a clean user account or machine for video 2, without `reachc` installed.
- Work in `~/hello-verum`.
  Some errors print full paths, and the installer prints your home directory, so choose an account name you are happy to show.
- Use a large font and a terminal at least 100 columns wide, so that lines do not wrap.
- Turn off notifications, and clear the terminal's history and scrollback.
- Do not show `--verum-only`: it is not in 0.1.15.
- Do not show the VS Code extension until there is a way for viewers to install it.

## For a new release

```sh
scripts/check-verum-videos.sh
```

It compiles each program with the `reachc` on your `PATH`, and compares the output with the `.txt` file.
If the output changed on purpose, run it with `--accept`, then correct the output quoted in the scripts.
It does not check the installer: rehearse video 2 by hand, and change the version number in it.
