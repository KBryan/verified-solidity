#!/usr/bin/env python3
"""smartbugs-slither: which labelled vulnerabilities of SmartBugs Curated does
Slither report?

usage: scripts/smartbugs-slither.py DATASET [--accept]

DATASET is a checkout of github.com/smartbugs/smartbugs-curated at COMMIT. See
research/verum/evidence/smartbugs/PROTOCOL.md for the rule. The results must be
those in slither.json there; --accept rewrites it.

Needs slither (or SLITHER=path) and compilers installed with solc-select.
JOBS is how many run at once (default 4).
"""

import concurrent.futures
import glob
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESULTS = os.path.join(ROOT, "research", "verum", "evidence", "smartbugs", "slither.json")
COMMIT = "230e649123477eff332742a59a1c7cc6dc286cab"
SLITHER = os.environ.get("SLITHER", "slither")
SLITHER_VERSION = "0.11.6"

# The detectors about each category, chosen from Slither's list of detectors
# before it was run. An empty list means that it has none.
DETECTORS = {
    "access_control": ["suicidal", "arbitrary-send-eth", "controlled-delegatecall", "tx-origin",
                       "unprotected-upgrade", "protected-vars", "controlled-array-length"],
    "arithmetic": [],
    "bad_randomness": ["weak-prng", "gelato-unprotected-randomness"],
    "denial_of_service": ["calls-loop", "msg-value-loop", "delegatecall-loop"],
    "front_running": [],
    "other": ["uninitialized-storage", "uninitialized-state", "uninitialized-local"],
    "reentrancy": ["reentrancy-eth", "reentrancy-balance", "reentrancy-no-eth", "reentrancy-benign",
                   "reentrancy-events"],
    "short_addresses": [],
    "time_manipulation": ["timestamp", "weak-prng"],
    "unchecked_low_level_calls": ["unchecked-lowlevel", "unchecked-send"],
}


def solc(version):
    base = os.path.join(os.environ.get("VIRTUAL_ENV", os.path.expanduser("~")), ".solc-select", "artifacts")
    found = glob.glob(os.path.join(base, "solc-" + version, "solc-" + version))
    return found[0] if found else None


def analyse(root, entry):
    path = entry["path"]
    # Slither cannot use the oldest compilers; their pragmas allow a later one.
    tried = []
    for version in dict.fromkeys([entry["pragma"], "0.4.11", "0.4.18", "0.4.25"]):
        exe = solc(version)
        if exe is None:
            tried.append(version + ": not installed")
            continue
        r = subprocess.run([SLITHER, path, "--json", "-", "--solc", exe, "--disable-color"],
                           cwd=root, capture_output=True, text=True, timeout=240)
        try:
            d = json.loads(r.stdout)
        except ValueError:
            d = {"success": False}
        if d["success"]:
            break
        tried.append(version + ": failed")
    else:
        return {"path": path, "error": tried}
    found = d["results"].get("detectors", [])
    labels = []
    for v in entry["vulnerabilities"]:
        hits = set()
        for x in found:
            if x["check"] in DETECTORS[v["category"]] and x["impact"] in ("High", "Medium", "Low"):
                for e in x["elements"]:
                    if e["type"] != "contract" and set(e["source_mapping"]["lines"]) & set(v["lines"]):
                        hits.add(x["check"])
        labels.append({"category": v["category"], "lines": v["lines"], "caught_by": sorted(hits)})
    return {"path": path, "solc": version, "labels": labels}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        sys.exit(__doc__)
    root = os.path.abspath(args[0])
    head = subprocess.run(["git", "rev-parse", "HEAD"], cwd=root, capture_output=True, text=True).stdout.strip()
    if head != COMMIT:
        sys.exit("the dataset must be at " + COMMIT)
    if subprocess.run([SLITHER, "--version"], capture_output=True, text=True).stdout.strip() != SLITHER_VERSION:
        sys.exit("slither must be " + SLITHER_VERSION)
    with open(os.path.join(root, "vulnerabilities.json")) as f:
        entries = json.load(f)
    with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
        got = sorted(pool.map(lambda e: analyse(root, e), entries), key=lambda x: x["path"])
    total = {}
    for x in got:
        for v in x.get("labels", []):
            t = total.setdefault(v["category"], [0, 0])
            t[0] += bool(v["caught_by"])
            t[1] += 1
    for c, (a, b) in sorted(total.items()):
        print("%-26s %3d of %3d%s" % (c, a, b, "" if DETECTORS[c] else "   (no detector)"))
    print("%-26s %3d of %3d" % ("all", sum(t[0] for t in total.values()), sum(t[1] for t in total.values())))
    for x in got:
        if "error" in x:
            print("not analysed:", x["path"], x["error"])
    if "--accept" in sys.argv:
        with open(RESULTS, "w") as f:
            json.dump(got, f, indent=1)
            f.write("\n")
    else:
        with open(RESULTS) as f:
            if json.load(f) != got:
                sys.exit("the results are not those in slither.json")


if __name__ == "__main__":
    main()
