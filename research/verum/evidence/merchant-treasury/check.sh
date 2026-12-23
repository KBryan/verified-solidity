#!/bin/sh
# usage: ./check.sh  -- compile and verify ./treasury.verum; prints the diagnostics document
set -u
cd "$(dirname "$0")" || exit
n=$(printf '%02d' $(( $(find attempts -mindepth 1 -maxdepth 1 | wc -l) + 1 )))
o=attempts/$n; mkdir -p "$o"; cp treasury.verum "$o/treasury.verum"; date -u +%Y-%m-%dT%H:%M:%SZ > "$o/time"
reachc --disable-reporting --sol --dir-dot-reach "$o/.reach" -o "$o/build" --diagnostics "$o/diagnostics.json" treasury.verum > "$o/log" 2>&1
echo $? > "$o/exit"
cat "$o/diagnostics.json"
