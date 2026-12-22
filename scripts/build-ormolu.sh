#!/usr/bin/env bash
# Build the pinned ormolu (hs/ormolu-tool/) for scripts/git-hooks/pre-push.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
stack_cmd=(stack)

# The pinned GHC 8.10.7 needs LLVM on Apple Silicon; its x86_64 build does
# not, and runs under Rosetta. Apple's gcc still targets arm64 by default, so
# put wrappers that ask it for x86_64 first on PATH.
if [ "$(uname -s)/$(uname -m)" = "Darwin/arm64" ]; then
  stack_cmd+=(--arch x86_64)
  bin="$(mktemp -d)"
  trap 'rm -rf "$bin"' EXIT
  for cc in gcc cc clang; do
    printf '#!/bin/sh\nexec /usr/bin/%s -arch x86_64 "$@"\n' "$cc" > "$bin/$cc"
    chmod +x "$bin/$cc"
  done
  export PATH="$bin:$PATH"
fi

"${stack_cmd[@]}" --stack-yaml "$root/hs/ormolu-tool/stack.yaml" build ormolu
