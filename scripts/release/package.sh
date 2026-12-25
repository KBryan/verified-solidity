#!/bin/sh
# Pack the reachc that hs/ has built, for a release.
#
# usage: scripts/release/package.sh NAME OUTDIR
#
# Writes OUTDIR/NAME.tar.gz, such as reachc-0.1.14-linux-x86_64. Fails if the
# license of a package that is linked in cannot be found.
# See specs/prebuilt-reachc.md.
set -eu

[ "$#" -eq 2 ] || { echo "usage: $0 NAME OUTDIR" >&2; exit 1; }
NAME="$1"
mkdir -p "$2"
OUT="$(cd "$2" && pwd)"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
W="$(mktemp -d)"
trap 'rm -r "$W"' EXIT
D="$W/$NAME"
mkdir -p "$D/bin" "$D/licenses"

cd "$ROOT/hs"
cp "$(stack path --local-install-root)/bin/reachc" "$D/bin/reachc"
if [ "$(uname -s)" = Darwin ]; then
  strip "$D/bin/reachc"
  # Apple silicon runs only signed code; this signature names nobody.
  codesign --force --sign - "$D/bin/reachc"
else
  strip "$D/bin/reachc"
fi
cp "$ROOT/scripts/reach-sol" "$D/bin/reach-sol"
cp "$ROOT/DEPS" "$ROOT/LICENSE" "$ROOT/NOTICE" "$D/"

# GHC's own packages come without license files; GHC.txt is for those. GMP is
# in GHC's big integers, and in the Mac binary itself.
cp "$ROOT/scripts/release/licenses/"* "$D/licenses/"
ghc_packages="$(stack exec -- ghc-pkg list --global --simple-output)"
# Not --snapshot-doc-root, which names a directory that does not exist
docs="$(stack path --snapshot-install-root)/doc"
missing=""
stack ls dependencies --license reach > "$W/licenses"
stack ls dependencies reach > "$W/versions"
while read -r p v; do
  l="$(awk -v p="$p" '$1 == p { print $2 }' "$W/licenses")"
  echo "$p $v $l" >> "$D/licenses/PACKAGES.txt"
  case " $ghc_packages " in *" $p-$v "*) continue ;; esac
  [ "$p" != reach ] || continue
  found=""
  for f in "$docs/$p-$v"/*; do
    case "$(basename "$f" | tr '[:upper:]' '[:lower:]')" in
      *licen[cs]e* | *copying* | *copyright*)
        cp "$f" "$D/licenses/$p-$v.$(basename "$f")"
        found=1
        ;;
    esac
  done
  [ -n "$found" ] || missing="$missing $p-$v($l)"
done < "$W/versions"
if [ -n "$missing" ]; then
  echo "package.sh: no license file for:$missing" >&2
  exit 1
fi

tar -czf "$OUT/$NAME.tar.gz" -C "$W" "$NAME"
echo "$OUT/$NAME.tar.gz: $(wc -c < "$OUT/$NAME.tar.gz") bytes, $(find "$D/licenses" -type f | wc -l) license files"
