#!/bin/sh
# ci-skip: can CI skip its checks for this change?
#
# usage: scripts/ci-skip.sh BASE HEAD     prints `true` or `false`
#        scripts/ci-skip.sh --self-test
#
# `true` only if every file that differs between the two commits is Markdown in
# specs/, which no check reads. Anything else is `false`, also a path that
# nobody thought of. If the commits cannot be compared, it fails and prints
# nothing, and .github/workflows/ci.yml then runs everything.
#
# To add a path, first make sure that no check reads it. Many look for files by
# type in the whole repository, such as `make sh-lint`.

set -eu

skip() {
  # Without --no-renames, a file that moves into specs/ would not show where it
  # came from. A path with odd characters is quoted, so it does not match.
  files=$(git diff --name-only --no-renames "$1" "$2" --) || return 1
  if [ -n "$files" ] && ! printf '%s\n' "$files" | grep -qvE '^specs/.*\.md$'; then
    echo true
  else
    echo false
  fi
}

self_test() {
  T=$(mktemp -d)
  trap 'rm -rf "$T"' EXIT
  cd "$T"
  git init -q .
  git config user.name test
  git config user.email test@example.org
  git config commit.gpgsign false
  mkdir -p specs hs docs
  for f in specs/old.md hs/A.hs docs/moves.md; do
    printf 'a file, long enough to be seen as the same one\n%s\n' "$f" >"$f"
  done
  git add .
  git commit -qm base
  base=$(git rev-parse HEAD)
  bad=0
  # try WANTED NAME COMMANDS: what is printed for a commit with that change.
  try() {
    git checkout -q --detach "$base"
    sh -euc "$3"
    git add -A
    git commit -q --allow-empty -m "$2"
    got=$(skip "$base" HEAD)
    if [ "$got" = "$1" ]; then
      echo "ok   $2"
    else
      echo "FAIL $2: $got"
      bad=1
    fi
  }
  try true "a new spec" 'echo x >specs/new.md'
  try true "a spec in a directory" 'mkdir specs/d; echo x >specs/d/new.md'
  try true "a changed spec and a deleted one" 'echo x >specs/new.md; rm specs/old.md'
  try false "a spec and code" 'echo x >specs/new.md; echo x >>hs/A.hs'
  try false "only code" 'echo x >>hs/A.hs'
  try false "nothing" ':'
  # scripts/check-learn-verum.py reads it, and a push to main publishes it.
  try false "only the Learn Verum guide" 'echo x >docs/Learn-Verum.html'
  try false "a script in specs" 'echo x >specs/a.sh'
  try false "a program in specs" 'echo x >specs/a.verum'
  try false "a file moved into specs" 'mv docs/moves.md specs/moves.md'
  try false "a file moved out of specs" 'mv specs/old.md docs/old.md'
  try false "another directory called specs" 'mkdir hs/specs; echo x >hs/specs/a.md'
  try false "a directory whose name begins the same" 'mkdir specs2; echo x >specs2/a.md'
  try false "a line break in a name" 'mkdir "x
specs"; echo x >"x
specs/a.md"'
  if (skip "$base" 0000000000000000000000000000000000000001) >out 2>/dev/null || [ -s out ]; then
    echo "FAIL a commit that does not exist"
    bad=1
  else
    echo "ok   a commit that does not exist"
  fi
  return "$bad"
}

case "$#:${1:-}" in
  1:--self-test) self_test ;;
  2:*) skip "$1" "$2" ;;
  *)
    sed -n 's/^# \{0,1\}//; 4,5p' "$0" >&2
    exit 2
    ;;
esac
