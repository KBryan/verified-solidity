#!/bin/sh
# Check install.sh and the archive for this platform, before a release.
#
# usage: scripts/release/check-installer.sh DIR [COMMIT]
#
# DIR has the archive, and the install.sh that make-installer.sh wrote. With
# COMMIT, the reports must name it. Needs a network, for the solvers, and only
# what install.sh needs, so that it runs on a clean system.
set -eu

DIST="$(cd "$1" && pwd)"
COMMIT="${2:-}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir "$T/bin" "$T/cache" "$T/home"
CURL="$(command -v curl)"
UNAME="$(command -v uname)"

# A curl that keeps the solvers, and damages the file that matches BREAK
cat > "$T/bin/curl" <<SH
#!/bin/sh
for a in "\$@"; do
  case "\$prev" in -o) out="\$a" ;; esac
  prev="\$a" url="\$a"
done
c="$T/cache/\$(basename "\$url")"
[ -e "\$c" ] || "$CURL" "\$@" || exit 1
[ -e "\$c" ] || cp "\$out" "\$c"
cp "\$c" "\$out"
if [ -n "\${BREAK:-}" ]; then
  case "\$url" in *\$BREAK*)
    # One byte in the middle, by its complement
    n=\$((\$(wc -c < "\$out") / 2))
    b=\$(od -An -tu1 -j "\$n" -N 1 "\$out" | tr -d ' ')
    # shellcheck disable=SC2059
    printf "\\\\\$(printf %03o \$((255 - b)))" | dd of="\$out" bs=1 seek="\$n" conv=notrunc 2>/dev/null ;;
  esac
fi
SH
cat > "$T/bin/uname" <<SH
#!/bin/sh
[ -z "\${FAKE_OS:-}" ] || { case "\$1" in -s) echo "\$FAKE_OS" ;; *) echo "riscv64" ;; esac; exit 0; }
exec "$UNAME" "\$@"
SH
chmod +x "$T/bin/curl" "$T/bin/uname"

n=0
ok() { n=$((n + 1)); echo "ok   $1"; }
bad() { echo "FAIL $1"; sed 's/^/     /' "$T/log"; exit 1; }
# clean VAR=... -- COMMAND: with nothing of this shell's environment
clean() { env -i HOME="$T/home" PATH="$T/bin:/usr/bin:/bin:/usr/sbin:/sbin" REACHC_BASE_URL="file://$DIST" "$@"; }
# refused NAME WORDS COMMAND: it must fail, say WORDS and install nothing
refused() {
  name="$1" words="$2"
  shift 2
  if clean "$@" sh "$DIST/install.sh" --prefix "$T/none" > "$T/log" 2>&1; then bad "$name: it did not fail"; fi
  grep -qF "$words" "$T/log" || bad "$name: it did not say \"$words\""
  [ -z "$(find "$T/none" ! -type d 2>/dev/null)" ] || bad "$name: it left files"
  ok "$name"
}

P="$T/a dir"
clean sh "$DIST/install.sh" --prefix "$P" > "$T/log" 2>&1 || bad "installs"
cat "$T/log"
ok "installs, in a directory with a space"

mkdir "$T/w"
cp "$ROOT/examples/verum/01-hello/index.verum" "$ROOT/examples/verum/01-hello/rejected-type.verum" "$T/w/"
cp "$ROOT/examples/verified-solidity-interop/"*.rsh "$ROOT/examples/verified-solidity-interop/"*.sol "$T/w/"
mv "$T/w/index.rsh" "$T/w/interop.rsh"

clean "$P/bin/verumc" --sol -o "$T/w/good" "$T/w/index.verum" > "$T/log" 2>&1 || bad "verifies a program"
[ -s "$T/w/good/index.main.sol" ] || bad "verifies a program: there is no Solidity"
r="$T/w/good/index.main.verify.json"
grep -q '"vr_verified": true' "$r" || bad "verifies a program: the report does not say so"
if grep -q "No such file" "$T/log"; then bad "verifies a program: something was not found"; fi
if grep -q RW0008 "$T/log"; then bad "verifies a program: a solver has another version"; fi
ok "verifies a program"

if [ -n "$COMMIT" ]; then
  grep -qF "\"commit\": \"$COMMIT\"" "$r" || { cp "$r" "$T/log"; bad "the report names the commit"; }
  ok "the report names the commit"
fi

if clean "$P/bin/verumc" --sol -o "$T/w/bad" "$T/w/rejected-type.verum" > "$T/log" 2>&1; then bad "refuses a wrong program"; fi
grep -q 'error\[' "$T/log" || bad "refuses a wrong program: for another reason"
[ -z "$(find "$T/w/bad" -name '*.sol')" ] || bad "refuses a wrong program: there is Solidity"
ok "refuses a wrong program, without any Solidity"

# solc has to find z3 for this one, or its checks prove nothing.
(cd "$T/w" && clean "$P/bin/verumc" --sol -o "$T/w/comp" interop.rsh) > "$T/log" 2>&1 || bad "checks a companion contract"
grep -q '"spr_status": "proven"' "$T/w/comp/interop.main.verify.json" || { cp "$T/w/comp/interop.main.verify.json" "$T/log"; bad "checks a companion contract: nothing was proved"; }
ok "checks a companion contract, with z3 in solc"

clean sh "$DIST/install.sh" --prefix "$P" > "$T/log" 2>&1 || bad "installs again over itself"
clean "$P/bin/verumc" --version > "$T/log" 2>&1 || bad "installs again over itself: it does not run"
[ -z "$(find "$P/share/verumc" -name '.new.*')" ] || bad "installs again over itself: it left files"
ok "installs again over itself"

refused "refuses a damaged compiler" "checksum" BREAK=verumc-
refused "refuses a damaged solc" "checksum" BREAK=/solc-
refused "refuses a damaged z3" "checksum" BREAK=/z3-
refused "refuses an unknown platform" "there is no build for Plan9 on riscv64" FAKE_OS=Plan9

mkdir -p "$T/mine/bin"
echo mine > "$T/mine/bin/verumc"
if clean sh "$DIST/install.sh" --prefix "$T/mine" > "$T/log" 2>&1; then bad "leaves a file that it did not make"; fi
grep -qF "this installer did not make it" "$T/log" || bad "leaves a file that it did not make: it failed for another reason"
if grep -q Downloading "$T/log"; then bad "leaves a file that it did not make: only after a download"; fi
[ "$(cat "$T/mine/bin/verumc")" = mine ] || bad "leaves a file that it did not make: it is gone"
ok "leaves a file that it did not make"

echo "$n checks passed"
