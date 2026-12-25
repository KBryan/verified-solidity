#!/bin/sh
# Install reachc @VERSION@, the compiler of Verum, with the z3 and solc that it
# is tested with.
#
# usage: sh install.sh [--prefix DIR]      (DIR is ~/.local if not given)
#
# Every file is compared with a SHA-256 before it is used. It never asks for
# sudo, and writes only to:
#   DIR/share/reachc/@VERSION@    the compiler and its solvers
#   DIR/bin/reachc, DIR/bin/reach-sol
# To uninstall, delete those.
#
# This is a template: scripts/release/make-installer.sh fills in the words
# between @ signs.
set -eu

VERSION="@VERSION@"
# Only for tests. The checksums below hold wherever the file is from.
BASE_URL="${REACHC_BASE_URL:-@BASE_URL@}"
SHA256_linux_x86_64="@SHA256_LINUX_X86_64@"
SHA256_macos_arm64="@SHA256_MACOS_ARM64@"
# The oldest that the files work on: z3 is built for this glibc.
MIN_GLIBC="2.35"
MIN_MACOS="@MIN_MACOS@"
MARK="# Made by the installer of reachc"

die() {
  echo "install.sh: $*" >&2
  exit 1
}

# at_least A B: is version A at least B? Compares the first two numbers.
at_least() {
  a1="${1%%.*}" b1="${2%%.*}"
  a2="${1#*.}" b2="${2#*.}"
  [ "$a2" != "$1" ] || a2=0
  [ "$b2" != "$2" ] || b2=0
  a2="${a2%%.*}" b2="${b2%%.*}"
  [ "$a1" -gt "$b1" ] || { [ "$a1" -eq "$b1" ] && [ "$a2" -ge "$b2" ]; }
}

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1"
  else
    shasum -a 256 "$1"
  fi | cut -d' ' -f1
}

# get URL FILE SHA256
get() {
  echo "Downloading $1"
  curl -fsSL --retry 5 -o "$2" "$1" || die "cannot download $1"
  actual="$(sha256 "$2")"
  [ "$actual" = "$3" ] || die "the checksum of $1 is wrong, so nothing was installed.
  expected $3
  got      $actual"
}

# pin NAME: its value in DEPS
pin() {
  v="$(sed -n "s/^$1=//p" "$STAGE/DEPS")"
  [ -n "$v" ] || die "DEPS has no $1"
  echo "$v"
}

find_platform() {
  os="$(uname -s)" arch="$(uname -m)"
  # A shell under Rosetta says x86_64 on Apple silicon.
  if [ "$os" = Darwin ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = 1 ]; then
    arch=arm64
  fi
  case "$os-$arch" in
    Linux-x86_64)
      glibc="$(getconf GNU_LIBC_VERSION 2>/dev/null | sed -n 's/^glibc //p')"
      [ -n "$glibc" ] || die "this needs a Linux with glibc $MIN_GLIBC or later, such as Ubuntu 22.04 or Debian 12."
      at_least "$glibc" "$MIN_GLIBC" || die "this needs glibc $MIN_GLIBC or later, and this Linux has $glibc. Ubuntu 22.04 and Debian 12 are new enough."
      PLATFORM=linux-x86_64 SHA256="$SHA256_linux_x86_64"
      ;;
    Darwin-arm64)
      macos="$(sw_vers -productVersion)"
      at_least "$macos" "$MIN_MACOS" || die "this needs macOS $MIN_MACOS or later, and this is $macos."
      PLATFORM=macos-arm64 SHA256="$SHA256_macos_arm64"
      ;;
    *)
      die "there is no build for $os on $arch, only for Linux on x86_64 and macOS on Apple silicon.
To build from source, see https://github.com/KBryan/verified-solidity"
      ;;
  esac
}

# wrapper NAME: DIR/bin/NAME, which puts these solvers before any others
wrapper() {
  {
    echo "#!/bin/sh"
    echo "$MARK"
    echo "D='$DEST'"
    # shellcheck disable=SC2016 # for the wrapper to expand
    echo 'export PATH="$D/solvers:$D/bin:$PATH"'
    if [ "$PLATFORM" = linux-x86_64 ]; then
      # solc loads z3 as a library, to check companion contracts.
      # shellcheck disable=SC2016
      echo 'export LD_LIBRARY_PATH="$D/solvers${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"'
    fi
    # shellcheck disable=SC2016
    echo 'exec "$D/bin/'"$1"'" "$@"'
  } > "$PREFIX/bin/.$1.new"
  chmod 755 "$PREFIX/bin/.$1.new"
  mv "$PREFIX/bin/.$1.new" "$PREFIX/bin/$1"
}

main() {
  PREFIX="${HOME:?}/.local"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --prefix)
        [ "$#" -ge 2 ] || die "--prefix needs a directory"
        PREFIX="$2"
        shift 2
        ;;
      *)
        echo "usage: sh install.sh [--prefix DIR]" >&2
        exit 1
        ;;
    esac
  done
  case "$PREFIX" in *"'"*) die "the directory must not have a ' in its name" ;; esac

  find_platform
  for t in curl tar unzip; do
    command -v "$t" >/dev/null 2>&1 || die "this needs $t. Install it, and run this again."
  done
  command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 || die "this needs sha256sum or shasum."

  mkdir -p "$PREFIX/bin" "$PREFIX/share/reachc"
  PREFIX="$(cd "$PREFIX" && pwd)"
  DEST="$PREFIX/share/reachc/$VERSION"
  for n in reachc reach-sol; do
    f="$PREFIX/bin/$n"
    if [ -e "$f" ] || [ -L "$f" ]; then
      grep -qF "$MARK" "$f" 2>/dev/null || die "$f exists, and this installer did not make it. Move it away, or choose another directory with --prefix."
    fi
  done
  if [ -e "$DEST" ] && [ ! -e "$DEST/.reachc-installer" ]; then
    die "$DEST exists, and this installer did not make it. Move it away, or choose another directory with --prefix."
  fi

  # Next to DEST, so that the last step is a rename.
  T="$(mktemp -d "$PREFIX/share/reachc/.new.XXXXXX")"
  trap 'rm -rf "$T"' EXIT
  trap 'exit 1' HUP INT TERM

  name="reachc-$VERSION-$PLATFORM"
  get "$BASE_URL/$name.tar.gz" "$T/reachc.tar.gz" "$SHA256"
  tar -xzf "$T/reachc.tar.gz" -C "$T"
  STAGE="$T/$name"
  mkdir "$STAGE/solvers"

  solc_v="$(pin SOLC_VERSION)" z3_v="$(pin Z3_VERSION)"
  if [ "$PLATFORM" = linux-x86_64 ]; then
    solc_f=solc-static-linux solc_sha="$(pin SOLC_LINUX_SHA256)"
    z3_f="z3-$z3_v-x64-glibc-2.35" z3_sha="$(pin Z3_LINUX_X64_SHA256)"
  else
    solc_f=solc-macos solc_sha="$(pin SOLC_MACOS_SHA256)"
    z3_f="z3-$z3_v-arm64-osx-11.0" z3_sha="$(pin Z3_MACOS_ARM64_SHA256)"
  fi
  get "https://github.com/ethereum/solidity/releases/download/v$solc_v/$solc_f" "$STAGE/solvers/solc" "$solc_sha"
  chmod 755 "$STAGE/solvers/solc"
  get "https://github.com/Z3Prover/z3/releases/download/z3-$z3_v/$z3_f.zip" "$T/z3.zip" "$z3_sha"
  unzip -q "$T/z3.zip" -d "$T"
  mv "$T/$z3_f/bin/z3" "$STAGE/solvers/z3"
  cp "$T/$z3_f/LICENSE.txt" "$STAGE/licenses/z3.txt"
  if [ "$PLATFORM" = linux-x86_64 ]; then
    mv "$T/$z3_f/bin/libz3.so" "$STAGE/solvers/libz3.so"
    ln -s libz3.so "$STAGE/solvers/libz3.so.4"
    ln -s libz3.so "$STAGE/solvers/libz3.so.${z3_v%.*}"
  fi

  for t in bin/reachc solvers/z3 solvers/solc; do
    "$STAGE/$t" --version >/dev/null || die "$t does not run on this computer, so nothing was installed."
  done

  : > "$STAGE/.reachc-installer"
  if [ -e "$DEST" ]; then
    mv "$DEST" "$T/old"
  fi
  mv "$STAGE" "$DEST"
  wrapper reachc
  wrapper reach-sol

  echo "Installed $("$PREFIX/bin/reachc" --version), z3 $z3_v and solc $solc_v in $DEST"
  case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *)
      echo "Add this line to your shell's profile, such as ~/.profile or ~/.zshrc:"
      echo "  export PATH=\"$PREFIX/bin:\$PATH\""
      ;;
  esac
  echo "To verify a program: reach-sol index.verum"
}

# On the last line, so that a download that is cut off does nothing.
main "$@"
