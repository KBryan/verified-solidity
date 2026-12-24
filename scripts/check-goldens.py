#!/usr/bin/env python3
"""check-goldens: run the whole Haskell test suite, in parallel, with
Algorand's `goal`.

usage: scripts/check-goldens.py [--jobs N] [--shard I/N] [--bin DIR]
                                [--propose DIR] [NAME...]

The suite changes the working directory of its process, and compiling writes
next to the programs, so its tests cannot run at once in one checkout. This
gives each of N workers its own copy of the working tree, and runs batches of
tests in them until none is left. It fails unless every test that the suite
lists has run and passed.

  --jobs N       how many workers (default: the number of CPUs, at most 8)
  --shard I/N    run only the I-th of N parts, for running each on a machine of
                 its own; together they are the whole suite
  --bin DIR      use the reachc and reach-test in DIR, not those of `stack`
  --propose DIR  write the goldens of failed tests as they would be after
                 `make hs-test-accept` to DIR, for review: changed.patch, and
                 new files under new/. The checkout is never changed.
  NAME           run only the tests whose name contains one of these

Build first with `make -C hs hs-build`. Needs z3, solc and Docker: `goal` runs
in one container, from the image that scripts/goal-devnet pins.
"""

import argparse
import concurrent.futures
import difflib
import os
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HS = os.path.join(ROOT, "hs")
# Written by `make expand` and not in git
GENERATED = ["hs/package.yaml", "hs/src/Reach/Version.hs", "hs/sol/stdlib.sol"]
GOLDEN = re.compile(r"(?:t/[yn]|\.\./examples)/\./.*\.(?:rsh|rmo|verum)$")
NOT_GOLDEN = '$2 != "t/y" && $2 != "t/n" && $2 != "../examples"'
RESULT = re.compile(r"^\s+(.*?):\s+(OK|FAIL)(?: \([\d.]+s\))?$")
# In a proposed golden, these mean that `goal` did not run
BROKEN_GOAL = re.compile(r"docker|createProcess|OCI runtime|No such container", re.I)
BATCH = 12


def out(cmd, **kw):
    return subprocess.run(cmd, check=True, stdout=subprocess.PIPE, universal_newlines=True, **kw).stdout


def shard(text):
    m = re.match(r"(\d+)/(\d+)$", text)
    if not m or not 1 <= int(m.group(1)) <= int(m.group(2)):
        raise argparse.ArgumentTypeError("not I/N, with I from 1 to N: " + text)
    return int(m.group(1)), int(m.group(2))


def binaries(bin_dir, given):
    if given:
        for name in ("reachc", "reach-test"):
            shutil.copy(os.path.join(given, name), bin_dir)
        return
    reachc = out(["stack", "exec", "--", "which", "reachc"], cwd=HS).strip()
    dist = out(["stack", "path", "--dist-dir"], cwd=HS).strip()
    suite = os.path.join(HS, dist, "build", "reach-test", "reach-test")
    if not os.path.exists(suite):
        sys.exit("check-goldens: no %s; build it with: make -C hs hs-build" % suite)
    shutil.copy(reachc, bin_dir)
    shutil.copy(suite, bin_dir)


def start_goal(work, bin_dir):
    env = dict(os.environ, REACH_GOAL_PRINT_IMAGE="1")
    image = out([os.path.join(ROOT, "scripts", "goal-devnet")], env=env).strip()
    try:
        container = out(["docker", "run", "--detach", "--rm", "--user", "%d:%d" % (os.getuid(), os.getgid()),
                         "--volume", "%s:%s" % (work, work), "--entrypoint", "/bin/sleep", image, "infinity"]).strip()
    except (OSError, subprocess.CalledProcessError):
        sys.exit("check-goldens: cannot start goal's container; is Docker running?")
    shim = os.path.join(bin_dir, "goal")
    with open(shim, "w") as f:
        f.write('#!/bin/sh\nexec docker exec --workdir "$(pwd -P)" %s /bin/goal "$@"\n' % container)
    os.chmod(shim, 0o755)
    return container


def copy_tree(dest):
    names = out(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT).split("\0")
    for name in sorted(set(filter(None, names)) | set(GENERATED)):
        src = os.path.join(ROOT, name)
        # Deleted in the working tree, or a nested checkout
        if not os.path.lexists(src) or (os.path.isdir(src) and not os.path.islink(src)):
            continue
        dst = os.path.join(dest, name)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(src, dst, follow_symlinks=False)


def run_suite(copy, env, pattern, **extra):
    p = subprocess.run(["reach-test"], cwd=os.path.join(copy, "hs"), env=dict(env, TASTY_PATTERN=pattern, **extra),
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True, errors="replace")
    results = [m.groups() for m in map(RESULT.match, p.stdout.splitlines()) if m]
    return p.returncode, results, p.stdout


def pattern_of(names):
    return " || ".join('$NF == "%s"' % n for n in names)


def propose(dest, failed, copy, env):
    """Accept the failed goldens in `copy`, and write how they differ from the checkout's."""
    goldens = [n for n in failed if GOLDEN.match(n)]
    if not goldens:
        return
    env = {k: v for k, v in env.items() if k != "TASTY_NO_CREATE"}
    run_suite(copy, env, pattern_of(goldens), TASTY_ACCEPT="true")
    patch = []
    for name in goldens:
        rel = os.path.relpath(os.path.join(HS, os.path.splitext(name)[0] + ".txt"), ROOT)
        old, new = os.path.join(ROOT, rel), os.path.join(copy, rel)
        if not os.path.exists(new):
            continue
        with open(new, encoding="utf-8", errors="surrogateescape", newline="") as f:
            after = f.read()
        before = None
        if os.path.exists(old):
            with open(old, encoding="utf-8", errors="surrogateescape", newline="") as f:
                before = f.read()
        if after == before:
            continue
        if BROKEN_GOAL.search(after) and not BROKEN_GOAL.search(before or ""):
            print("not proposed, because goal did not run: " + rel)
            continue
        if before is None:
            to = os.path.join(dest, "new", rel)
            os.makedirs(os.path.dirname(to), exist_ok=True)
            shutil.copy(new, to)
            print("new golden: " + rel)
        else:
            print("changed golden: " + rel)
            patch.append("diff --git a/%s b/%s\n" % (rel, rel))
            for line in difflib.unified_diff(before.splitlines(True), after.splitlines(True), "a/" + rel, "b/" + rel):
                patch.append(line if line.endswith("\n") else line + "\n\\ No newline at end of file\n")
    if patch:
        os.makedirs(dest, exist_ok=True)
        with open(os.path.join(dest, "changed.patch"), "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
            f.writelines(patch)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--jobs", type=int, default=min(8, os.cpu_count() or 1))
    ap.add_argument("--shard", type=shard, default=(1, 1), metavar="I/N")
    ap.add_argument("--bin", metavar="DIR")
    ap.add_argument("--propose", metavar="DIR")
    ap.add_argument("names", nargs="*", metavar="NAME")
    args = ap.parse_args()
    if args.jobs < 1:
        ap.error("--jobs must be at least 1")

    start = time.time()
    # Docker Desktop cannot read ~/Documents or the default TMPDIR's symlink on macOS
    base = "/private/tmp" if sys.platform == "darwin" else None
    work = os.path.realpath(tempfile.mkdtemp(prefix="reach-goldens-", dir=base))
    container = None
    try:
        bin_dir, tmp = os.path.join(work, "bin"), os.path.join(work, "tmp")
        os.mkdir(bin_dir)
        os.mkdir(tmp)
        binaries(bin_dir, args.bin)
        container = start_goal(work, bin_dir)
        env = dict(os.environ, PATH=bin_dir + os.pathsep + os.environ["PATH"], TMPDIR=tmp,
                   TASTY_NO_CREATE="true", TASTY_NUM_THREADS="1")
        for k in ("TASTY_ACCEPT", "TASTY_PATTERN"):
            env.pop(k, None)
        # A broken goal must stop here, and not become the output of tests
        print(out(["goal", "--version"], env=env, cwd=work).splitlines()[1], flush=True)

        copies = [os.path.join(work, "w%d" % i) for i in range(args.jobs)]
        with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
            list(pool.map(copy_tree, copies))

        listed = out(["reach-test", "--list-tests"], env=env, cwd=os.path.join(copies[0], "hs")).splitlines()
        goldens, others = [], []
        for line in listed:
            m = GOLDEN.search(line)
            (goldens if m else others).append(m.group(0) if m else line)
        if args.names:
            goldens = [n for n in goldens if any(x in n for x in args.names)]
            others = [n for n in others if any(x in n for x in args.names)]
        if not goldens and not others:
            sys.exit("check-goldens: no test has such a name")
        if len(set(goldens)) != len(goldens):
            sys.exit("check-goldens: two goldens have the same name")

        # Neighbours in the list are similar, so deal them out. Every shard must
        # deal the same way, so do not rely on the order of the list.
        goldens.sort()
        n = -(-len(goldens) // BATCH)
        batches = [(pattern_of(goldens[i::n]), len(goldens[i::n])) for i in range(n)]
        if others:
            # With names, this runs all of them, as their names are not unique
            batches.insert(0, (NOT_GOLDEN, sum(1 for l in listed if not GOLDEN.search(l))))
        part, parts = args.shard
        whole = sum(c for _, c in batches)
        batches = batches[part - 1::parts]
        if not batches:
            sys.exit("check-goldens: nothing to run in shard %d/%d" % args.shard)
        if parts > 1:
            print("shard %d/%d, of %d tests:" % (part, parts, whole), end=" ")
        print("%d tests in %d batches, %d at a time" % (sum(c for _, c in batches), len(batches), args.jobs), flush=True)

        free = queue.Queue()
        for c in copies:
            free.put(c)

        def work_on(batch):
            copy = free.get()
            try:
                return batch, run_suite(copy, env, batch[0])
            finally:
                free.put(copy)

        passed, failed, bad = 0, [], False
        with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
            for (_, expected), (code, results, log) in pool.map(work_on, batches):
                oks = sum(1 for _, r in results if r == "OK")
                passed += oks
                failed += [name for name, r in results if r == "FAIL"]
                if code != 0 or oks != expected:
                    bad = True
                    print(log, flush=True)
                    if oks == len(results):
                        print("check-goldens: %d of the %d tests above ran, and the suite exited with %d"
                              % (oks, expected, code), flush=True)
        print("%d passed, %d failed, in %ds" % (passed, len(failed), time.time() - start))
        for name in failed:
            print("  FAIL " + name)
        if failed and args.propose:
            propose(os.path.abspath(args.propose), failed, copies[0], env)
        return 1 if bad else 0
    finally:
        if container:
            subprocess.run(["docker", "rm", "--force", container], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
