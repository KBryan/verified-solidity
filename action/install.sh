#!/usr/bin/env bash
# Install a release of reachc for action.yml, after comparing its install.sh
# with a checksum. install.sh does the same for all that it downloads.
set -euo pipefail

die() {
  echo "::error title=reachc was not installed::$*"
  exit 1
}

known="$(dirname "$0")/releases.txt"
version="${VERSION:-$(awk '!/^#/ && NF {v = $1} END {print v}' "$known")}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the version must be like 0.1.20"
sha="${INSTALLER_SHA256:-$(awk -v v="$version" '$1 == v {print $2}' "$known")}"
[ -n "$sha" ] || die "This action does not know reachc $version. Versions that are missing can have accepted false claims, or emitted wrong contracts. To use it all the same, give installer-sha256."
[[ "$sha" =~ ^[0-9a-f]{64}$ ]] || die "installer-sha256 must be 64 hexadecimal digits"

d="$(mktemp -d "$RUNNER_TEMP/reachc.XXXXXX")"
curl -fsSL --retry 5 --retry-all-errors -o "$d/install.sh" \
  "https://github.com/KBryan/verified-solidity/releases/download/v$version/install.sh" ||
  die "cannot download the installer of reachc $version"
echo "$sha  $d/install.sh" | shasum -a 256 -c - || die "the checksum of install.sh of reachc $version is wrong"
sh "$d/install.sh" --prefix "$d"

"$d/bin/reachc" --version | grep -F "reachc $version (" || die "this is not reachc $version"
echo "$d/bin" >>"$GITHUB_PATH"
echo "version=$version" >>"$GITHUB_OUTPUT"
