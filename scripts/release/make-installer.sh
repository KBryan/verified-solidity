#!/bin/sh
# Write install.sh and SHA256SUMS for the archives of a release.
#
# usage: scripts/release/make-installer.sh VERSION BASE_URL MIN_MACOS DIR
#
# DIR has the archives that scripts/release/package.sh made. A platform without
# an archive gets a checksum that no file has, for trying one platform alone.
set -eu

[ "$#" -eq 4 ] || { echo "usage: $0 VERSION BASE_URL MIN_MACOS DIR" >&2; exit 1; }
VERSION="$1" BASE_URL="$2" MIN_MACOS="$3" DIR="$4"
HERE="$(cd "$(dirname "$0")" && pwd)"
case "$VERSION$BASE_URL$MIN_MACOS" in
  *[!A-Za-z0-9._:/-]*) echo "make-installer.sh: unexpected character in an argument" >&2; exit 1 ;;
esac

sum() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}
sha() {
  f="$DIR/reachc-$VERSION-$1.tar.gz"
  if [ -e "$f" ]; then sum "$f" | cut -d' ' -f1; else echo "no-archive"; fi
}

sed -e "s|@VERSION@|$VERSION|g" \
  -e "s|@BASE_URL@|$BASE_URL|g" \
  -e "s|@MIN_MACOS@|$MIN_MACOS|g" \
  -e "s|@SHA256_LINUX_X86_64@|$(sha linux-x86_64)|g" \
  -e "s|@SHA256_MACOS_ARM64@|$(sha macos-arm64)|g" \
  -e '/^# This is a template:/,/^# between @ signs/d' \
  "$HERE/install.sh" > "$DIR/install.sh"
if grep -n '@[A-Z0-9_]*@' "$DIR/install.sh"; then
  echo "make-installer.sh: a word was not filled in" >&2
  exit 1
fi
(cd "$DIR" && sum reachc-*.tar.gz install.sh > SHA256SUMS)
