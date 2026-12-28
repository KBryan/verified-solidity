#!/usr/bin/env python3
"""Compares emitted contracts with the reference interpreter of Verum. Run it
with scripts/check-verum-differential.sh, which says how, and finds the tools.

The interpreter writes traces: calls, and what each must do. Replay.sol makes
the calls on the contract, and writes down what each did. Neither side knows of
the other, and this script compares them. Something that could not be compared
is never counted as agreement.
"""

import argparse
import concurrent.futures
import copy
import glob
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import traceback

import emitted_bytecode

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERUM = os.path.join(ROOT, "examples", "verum")
CASES = os.path.join(ROOT, "research", "verum", "evidence", "differential", "cases")
# Recorded cases are numbered from here, after the random ones.
FIRST_CASE = 1000000
NOBODY = "0x" + 40 * "0"

AGREES = "agrees"
DISAGREEMENT = "disagreement"
FALSE_CLAIM = "false-claim"
REFUSED = "rejected-by-verifier"
UNSUPPORTED = "unsupported"
NOT_COVERED = "not-covered"
INFRASTRUCTURE = "infrastructure"
FINDINGS = (DISAGREEMENT, FALSE_CLAIM)

TOML = """[profile.default]
src = "src"
test = "test"
out = "out"
solc = "%s"
evm_version = "paris"
via_ir = true
optimizer = true
gas_limit = "18446744073709551615"
memory_limit = 1073741824
fs_permissions = [{ access = "read", path = "./" }, { access = "read", path = "./calls" }, { access = "read-write", path = "./seen" }]
"""


class Stop(Exception):
    """A program cannot be compared: why, and what a person should read."""

    def __init__(self, status, detail):
        super().__init__(detail)
        self.status, self.detail = status, detail


def programs():
    """The whole playground, and the programs that were written for tests."""
    found = {os.path.basename(os.path.dirname(f)): f for f in glob.glob(VERUM + "/*/index.verum")}
    for f in glob.glob(VERUM + "/foundry-test/*.verum"):
        found[os.path.basename(f)[:-len(".verum")]] = f
    return dict(sorted(found.items()))


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def tail(text, n=12):
    return "\n".join(text.strip().splitlines()[-n:])


def run(cmd, what, **kw):
    try:
        return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True,
                              timeout=1800, **kw)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise Stop(INFRASTRUCTURE, "%s: %s" % (what, e))


class Program:
    def __init__(self, name, source, out, compiled=None):
        """`compiled` is another source for the compiler, to plant a difference."""
        self.name, self.source, self.out = name, source, os.path.join(out, "programs", name)
        self.compiled = compiled or source
        self.contract = re.sub(r"\W", "_", name)
        self.diagnostics = None

    def compile(self, flags=(), cache=None):
        """With more flags for reachc, and another place for the solver's answers."""
        shutil.rmtree(self.out, ignore_errors=True)
        os.makedirs(self.out)
        diagnostics = os.path.join(self.out, "diagnostics.json")
        r = run([os.environ["REACHC"], "--disable-reporting", "--sol", "--diagnostics", diagnostics, "--dir-dot-reach",
                 cache or os.path.join(self.out, ".reach"), *flags, "-o", self.out, os.path.basename(self.compiled)], "reachc",
                cwd=os.path.dirname(self.compiled))
        try:
            with open(diagnostics) as f:
                d = json.load(f)
        except (OSError, ValueError):
            raise Stop(INFRASTRUCTURE, "reachc wrote no diagnostics:\n" + tail(r.stdout + r.stderr))
        self.diagnostics = d
        if d["outcome"] == "rejected":
            raise Stop(REFUSED, ", ".join("line %s: %s" % ((x.get("location") or {}).get("line"), x["category"])
                                          for x in d["diagnostics"] if x["severity"] == "error"))
        sols = glob.glob(self.out + "/*.main.sol")
        if r.returncode != 0 or d["outcome"] != "success" or not d["verified"] or len(sols) != 1:
            raise Stop(INFRASTRUCTURE, "reachc: %s\n%s" % (d["outcome"], tail(r.stdout + r.stderr)))
        self.sol = sols[0]
        self.theorems = sum(a["theorems"]["proved"] for a in d["apps"])
        self.steps = numbered_steps(self.sol)

    def interpret(self, args, given=None):
        """The header and the traces. Raises Stop unless all of it could be run."""
        r = run([os.environ["INTERP"]] + args + [self.source], "verum-interp",
                input=None if given is None else "".join(json.dumps(t) + "\n" for t in given))
        try:
            lines = [json.loads(ln) for ln in r.stdout.splitlines()]
        except ValueError as e:
            raise Stop(INFRASTRUCTURE, "verum-interp: %s" % e)
        status = {0: None, 3: UNSUPPORTED, 4: FALSE_CLAIM, 5: NOT_COVERED}.get(r.returncode, INFRASTRUCTURE)
        if status or not lines:
            e = Stop(status or INFRASTRUCTURE, tail(r.stderr, 40))
            e.traces = lines[1:]
            raise e
        self.header = lines[0]
        return lines[1:]


def numbered_steps(sol):
    """From the line of a step in the source to its functions in the contract,
    each with the state in which the contract waits for it.

    The compiler chooses the numbers. It also writes the place of each check in
    a comment, and each step checks its payment. A step after a `fork` has a
    function for each case of the fork."""
    found = {}
    with open(sol) as f:
        text = f.read()
    for m in re.finditer(r"^  function _reachi_(\d+)\(.*?^    }$", text, re.S | re.M):
        at = re.search(r"/\*'\((?:(?!\*/).)*?\.verum:(\d+):(?:(?!\*/).)*?verify network token pay amount", m.group(0))
        state = re.search(r"\(current_step == uint256\((\d+)\)\)", m.group(0))
        if at and state:
            found.setdefault(int(at.group(1)), []).append((int(state.group(1)), int(m.group(1))))
    return found


def calls(program, trace):
    """What Replay.sol reads: one list for each thing it needs."""
    h, ss = program.header, trace["steps"]
    sigs, choices = [], []
    for i, s in enumerate(ss):
        e = s["evm"]
        sigs.append(e["signature"] if i and e["line"] is None else "")
        if i and e["line"] is not None:
            found = program.steps.get(e["line"], [])
            if not found or len({state for state, _ in found}) != len(found):
                raise Stop(INFRASTRUCTURE, "cannot tell which steps of the contract are line %d: %r" % (e["line"], found))
            choices += [(i, state, "_reachp_%d%s" % (n, e["signature"])) for state, n in found]
    return {
        "number": trace["number"], "accounts": addresses(h), "token": h["token"], "reads": h["reads"],
        "who": [s["caller"] for s in ss], "value": [s["payment"] for s in ss], "tokens": [s["tokens"] for s in ss],
        "time": [str(s["time"]) for s in ss], "sig": sigs, "args": [s["evm"]["arguments"] for s in ss],
        "choiceFor": [str(c[0]) for c in choices], "choiceState": [str(c[1]) for c in choices],
        "choiceSig": [c[2] for c in choices],
        # Only scripts/verum-correspondence.py has calls with such an account.
        "refuses": [s.get("refuses", NOBODY) for s in ss],
    }


def addresses(header):
    # In the order in which the interpreter lists balances.
    return [header["accounts"][n] for n in ("host", "alice", "bob", "carol", "payee")]


def forge(work, batch):
    """Make the calls of [(program, traces)]. Gives {(contract, number): [what each did]}."""
    for d in ("src", "test", "calls", "seen"):
        shutil.rmtree(os.path.join(work, d), ignore_errors=True)
        os.makedirs(os.path.join(work, d))
    with open(os.path.join(work, "foundry.toml"), "w") as f:
        f.write(TOML % shutil.which("solc"))
    shutil.copy(os.path.join(VERUM, "foundry-test", "replay", "Replay.sol"), os.path.join(work, "test"))
    for p, traces in batch:
        with open(os.path.join(work, "calls", p.contract + ".jsonl"), "w") as f:
            f.writelines(json.dumps(calls(p, t)) + "\n" for t in traces)
        with open(os.path.join(work, "test", p.contract + ".t.sol"), "w") as f:
            f.write('pragma solidity ^0.8.26;\nimport "./Replay.sol";\ncontract Replay_%s is Replay {\n'
                    '    function name() internal pure override returns (string memory) { return "%s"; }\n}\n'
                    % (p.contract, p.contract))
    try:
        emitted_bytecode.put_all(work, {p.contract: p.sol for p, _ in batch})
    except (emitted_bytecode.Mismatch, OSError, KeyError, ValueError, subprocess.SubprocessError) as e:
        raise Stop(INFRASTRUCTURE, "no bytecode as in the report: %s" % e)
    r = run(["forge", "test"], "forge", cwd=work)
    if r.returncode != 0:
        text = r.stdout + r.stderr
        fails = "\n".join(ln for ln in text.splitlines() if ln.startswith("[FAIL"))
        raise Stop(INFRASTRUCTURE, "forge:\n" + (fails or tail(text, 25)))
    seen = {}
    for p, _ in batch:
        path = os.path.join(work, "seen", p.contract + ".jsonl")
        if os.path.exists(path):
            with open(path) as f:
                for ln in f:
                    s = json.loads(ln)
                    seen.setdefault((p.contract, s["number"]), []).append(s)
    return seen


def compare_step(topics, want, got, deploys):
    """The first thing that differs: its name, what must be, and what is."""
    e = want["evm"]
    accepted = want["status"] == "accepted"
    if accepted != got["accepted"]:
        return "acceptance", want["status"], "accepted" if got["accepted"] else "rejected"
    pairs = [("balances", e["balances"], got["balances"]), ("tokenBalances", e["tokenBalances"], got["tokenBalances"])]
    if accepted or not deploys:
        pairs += [(k, e[k], got[k]) for k in ("held", "tokensHeld", "terminated")]
        events = [x["topic"] + " " + x["data"] for x in e["events"]]
        pairs.append(("events", events, [x for x in got["events"] if x.split(" ")[0] in topics]))
        pairs.append(("state", e["seen"], got["seen"]))
    if accepted and not deploys:
        pairs.insert(0, ("answer", e["returned"], got["returned"]))
    for name, x, y in pairs:
        if x != y:
            return name, x, y
    return None


def compare(program, trace, seen):
    """None, or where and how the contract first differs from the trace."""
    want, got = trace["steps"], seen or []
    if [s["step"] for s in got] != list(range(len(want))):
        raise Stop(INFRASTRUCTURE, "%d results for the %d calls of sequence %d" % (len(got), len(want), trace["number"]))
    topics = set(program.header["eventTopics"])
    for i, (w, g) in enumerate(zip(want, got)):
        d = compare_step(topics, w, g, i == 0)
        if d:
            return {"step": i, "call": w["text"], "differs": d[0], "interpreter": d[1], "contract": d[2]}
        # What the contract stores, in its own encoding, which no view shows.
        if i and not g["accepted"] and stored(g) != stored(got[i - 1]):
            return {"step": i, "call": w["text"], "differs": "stored", "interpreter": stored(got[i - 1]), "contract": stored(g)}
    return None


def stored(g):
    return "%s:%s" % (g["at"], g["state"])


def shorten(trace, still):
    """Remove calls while `still` holds. `still` judges many traces at once."""
    steps, size = trace["steps"], max(1, (len(trace["steps"]) - 1) // 2)
    while True:
        # The first call deploys the contract, and stays.
        cuts = [steps[:i] + steps[i + size:] for i in range(1, len(steps), size)]
        tries = [{"number": n, "steps": c} for n, c in enumerate(cuts)]
        good = still(tries) if tries else []
        if any(good):
            steps = cuts[good.index(True)]
            size = min(size, max(1, len(steps) - 1))
        elif size == 1:
            return {"number": trace["number"], "steps": steps}
        else:
            size //= 2


def shortest_disagreement(work, program, trace, found):
    def still(tries):
        try:
            ran = program.interpret(["run"], tries)
            seen = forge(work, [(program, ran)])
        except Stop:
            return [False] * len(tries)
        out = []
        for t in ran:
            d = compare(program, t, seen.get((program.contract, t["number"])))
            out.append(bool(d) and d["differs"] == found["differs"])
        return out

    short = shorten({"number": trace["number"], "steps": trace["steps"][:found["step"] + 1]}, still)
    return program.interpret(["run"], [short])[0]


def shortest_false_claim(program, trace):
    def one(t):
        try:
            program.interpret(["run"], [t])
        except Stop as e:
            return e.traces if e.status == FALSE_CLAIM else None
        return None

    short = shorten(trace, lambda tries: [one(t) is not None for t in tries])
    return (one(short) or [short])[0]


def save(out, program, trace, why):
    path = os.path.join(out, "cases", "%s-%d.json" % (program.name, trace["number"]))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump({"format": "verum-case/1", "program": program.name, "why": why, "trace": trace}, f, indent=1, sort_keys=True)
        f.write("\n")
    return path


def recorded(names):
    """The recorded cases: {program: [(file, case)]}."""
    found = {}
    for path in sorted(glob.glob(CASES + "/*.json")):
        case = read_case(path)
        if case["program"] in names:
            found.setdefault(case["program"], []).append((os.path.basename(path), case))
    return found


def read_case(path):
    try:
        with open(path) as f:
            case = json.load(f)
        if case["format"] != "verum-case/1":
            raise ValueError("format " + str(case["format"]))
        case["program"], case["trace"]["steps"][0]["action"]
        return case
    except (OSError, ValueError, KeyError, IndexError, TypeError) as e:
        sys.exit("verum-differential: %s is not a case: %r" % (path, e))


def prepare(program, options, cases):
    """Compile a program, and find out what it must do."""
    program.compile()
    traces = program.interpret(["generate", str(options.seed), str(options.sequences), str(options.calls)])
    if len(traces) != options.sequences:
        raise Stop(INFRASTRUCTURE, "%d traces, and not %d" % (len(traces), options.sequences))
    if cases:
        given = [dict(c["trace"], number=FIRST_CASE + i) for i, (_, c) in enumerate(cases)]
        ran = program.interpret(["run"], given)
        for (name, c), t in zip(cases, ran):
            if [s["evm"] for s in c["trace"]["steps"]] != [s["evm"] for s in t["steps"]]:
                raise Stop(DISAGREEMENT, "the interpreter no longer does what the recorded case %s says" % name)
        traces += ran
    # Now and then the generator finds nothing that a participant would publish.
    traces = [t for t in traces if t["steps"]]
    for t in traces:
        calls(program, t)  # stops here if it cannot be done, and not with all the programs
    return traces


def counts(traces):
    """How often each call was accepted, and why others were not. Without deployments."""
    functions, reasons, transfers, ended = {}, {}, 0, 0
    for t in traces:
        for s in t["steps"][1:]:
            f = functions.setdefault(s["action"], {"accepted": 0, "rejected": 0})
            f[s["status"]] += 1
            if s["status"] == "rejected":
                reasons[s["category"]] = reasons.get(s["category"], 0) + 1
            else:
                transfers += len(s["transfers"])
        ended += t["steps"][-1]["after"]["terminated"]
    return {
        "calls": sum(len(t["steps"]) - 1 for t in traces),
        "deployments": {"accepted": sum(t["steps"][0]["status"] == "accepted" for t in traces),
                        "rejected": sum(t["steps"][0]["status"] == "rejected" for t in traces)},
        "functions": functions, "rejectedBecause": reasons, "transfers": transfers, "programsEnded": ended,
    }


def check(chosen, options, out, cases):
    """Compare all the programs. Gives the results by name."""
    results, ready = {}, []

    def failed(p, e):
        results[p.name] = {"status": e.status, "detail": e.detail}
        return e

    with concurrent.futures.ThreadPoolExecutor(options.jobs) as pool:
        jobs = [(p, pool.submit(prepare, p, options, cases.get(p.name))) for p in chosen]
        for p, job in jobs:
            try:
                ready.append((p, job.result()))
            except Stop as e:
                failed(p, e)
                bad = [t for t in getattr(e, "traces", []) if t["steps"] and t["steps"][-1]["status"] == "stopped"]
                if e.status == FALSE_CLAIM and bad:
                    short = shortest_false_claim(p, bad[0])
                    results[p.name]["case"] = save(out, p, short, e.detail.splitlines()[0])
                    results[p.name]["calls"] = [s["text"] for s in short["steps"]]
    work = os.path.join(out, "foundry")
    try:
        seen = forge(work, ready) if ready else {}
    except Stop:
        # One at a time, to find out which of them it was.
        seen, together, ready = {}, ready, []
        for p, traces in together:
            try:
                seen.update(forge(work, [(p, traces)]))
                ready.append((p, traces))
            except Stop as e:
                failed(p, e)
    for p, traces in ready:
        try:
            found = [(t, d) for t in traces for d in [compare(p, t, seen.get((p.contract, t["number"])))] if d]
            r = dict(counts(traces), status=AGREES, theorems=p.theorems, sequences=sum(t["number"] < FIRST_CASE for t in traces),
                     recordedCases=sum(t["number"] >= FIRST_CASE for t in traces), notEvaluated=p.header["notEvaluated"],
                     sourceSha256=sha256(p.source), soliditySha256=sha256(p.sol))
            if found:
                t, d = found[0]
                short = shortest_disagreement(work, p, t, d)
                r.update(status=DISAGREEMENT, sequencesThatDiffer=len(found), first=dict(d, sequence=t["number"]),
                         calls=[s["text"] for s in short["steps"]],
                         case=save(out, p, short, "%s: the interpreter says %s, and the contract %s"
                                   % (d["differs"], d["interpreter"], d["contract"])))
            results[p.name] = r
        except Stop as e:
            failed(p, e)
    return results


def exit_code(results):
    states = {r["status"] for r in results.values()}
    return 1 if states & set(FINDINGS) else 0 if states == {AGREES} else 3


def version(cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    return r.stdout.strip().splitlines()[-1 if cmd[0] == "solc" else 0] if r.stdout.strip() else None


def environment():
    git = ["git", "-C", ROOT]
    return {
        "commit": version(git + ["rev-parse", "HEAD"]),
        "changedFiles": bool(version(git + ["status", "--porcelain"])),
        "reachc": version([os.environ["REACHC"], "--version"]), "z3": version(["z3", "--version"]),
        "solc": version(["solc", "--version"]), "forge": version(["forge", "--version"]),
        "evmVersion": "paris", "solidityOptimizer": "as in the report of each contract",
    }


def show(results):
    for name, r in sorted(results.items()):
        if r["status"] == AGREES:
            yes = sum(f["accepted"] for f in r["functions"].values())
            print("ok   %s: %d calls accepted, %d refused, in %d sequences%s" % (
                name, yes, r["calls"] - yes, r["sequences"],
                " and %d recorded cases" % r["recordedCases"] if r["recordedCases"] else ""))
        else:
            print("FAIL %s: %s" % (name, r["status"]))
            if "first" in r:
                d = r["first"]
                print("  %s: the interpreter says %s\n  and the contract %s" % (d["differs"], d["interpreter"], d["contract"]))
            elif "detail" in r:
                print("  " + r["detail"].replace("\n", "\n  "))
            for c in r["calls"] if isinstance(r.get("calls"), list) else []:
                print("    " + c)
            if "case" in r:
                print("  run it again: scripts/check-verum-differential.sh --replay " + r["case"])


def replay(path, options, out):
    case = read_case(path)
    known = programs()
    if case["program"] not in known:
        sys.exit("verum-differential: no program is called " + case["program"])
    p = Program(case["program"], known[case["program"]], out)
    try:
        p.compile()
        t = p.interpret(["run"], [case["trace"]])[0]
        seen = forge(os.path.join(out, "foundry"), [(p, [t])]).get((p.contract, t["number"]), [])
        d = compare(p, t, seen)
    except Stop as e:
        print("%s: %s" % (e.status, e.detail))
        return 1 if e.status in FINDINGS else 3
    for s, g in zip(t["steps"], seen):
        print("%s\n  interpreter: %s%s\n  contract:    %s" % (
            s["text"], s["status"], " (%s: %s)" % (s["category"], s["reason"]) if s["status"] == "rejected" else "",
            "accepted" if g["accepted"] else "rejected"))
    if d:
        print("disagreement at call %d, %s:\n  interpreter: %s\n  contract:    %s"
              % (d["step"], d["differs"], d["interpreter"], d["contract"]))
        return 1
    print("they agree")
    return 0


# --- Checks of this check

def edited(out, name, old, new):
    """The merchant treasury, with one change."""
    path = os.path.join(out, "edited", name, "index.verum")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(programs()["merchant-treasury"]) as f:
        text = f.read()
    assert text.count(old) == 1, old
    with open(path, "w") as f:
        f.write(text.replace(old, new))
    return path


def self_test(options, out):
    bad = []

    def expect(what, got, want):
        ok = got == want
        print("%s %s: %s" % ("ok  " if ok else "FAIL", what, got if ok else "%r, and not %r" % (got, want)))
        if not ok:
            bad.append(what)

    known = programs()
    # Not SEED: a case is made short by removing calls, and how short depends on
    # the calls it starts from, so what part 3 expects holds for one seed.
    options.seed, options.sequences, options.calls = 1, 20, 12

    # 1. A result that is changed in any one way is noticed.
    chosen = [Program(n, known[n], out) for n in ("07-merchant-shop", "13-token-vault")]
    ready = [(p, prepare(p, options, None)) for p in chosen]
    seen = forge(os.path.join(out, "foundry"), ready)
    changes = {
        "acceptance": lambda g: g.update(accepted=not g["accepted"]),
        "answer": lambda g: g.update(returned=g["returned"][:-1] + ("0" if g["returned"][-1] != "0" else "1")),
        "balances": lambda g: g["balances"].__setitem__(4, "123"),
        "tokenBalances": lambda g: g["tokenBalances"].__setitem__(4, "123"),
        "held": lambda g: g.update(held="123"),
        "tokensHeld": lambda g: g.update(tokensHeld="123"),
        "terminated": lambda g: g.update(terminated=not g["terminated"]),
        "events": lambda g: g["events"].clear(),
        "state": lambda g: g["seen"].__setitem__(0, "0x12"),
    }
    for p, traces in ready:
        t = next(t for t in traces if any(s["status"] == "accepted" for s in t["steps"][1:]))
        i = next(i for i, s in enumerate(t["steps"]) if i and s["status"] == "accepted")
        got = seen[(p.contract, t["number"])]
        expect(p.name + ", unchanged", compare(p, t, got), None)
        for name, change in changes.items():
            g = copy.deepcopy(got)
            change(g[i])
            d = compare(p, t, g)
            expect("%s, another %s" % (p.name, name), d and (d["step"], d["differs"]), (i, name))
        for name, g in (("a result is missing", got[:-1]), ("no results", None)):
            try:
                compare(p, t, g)
                status = AGREES
            except Stop as e:
                status = e.status
            expect("%s, %s" % (p.name, name), status, INFRASTRUCTURE)

    # 2. Each way of not comparing a program has a status of its own.
    def status(program, **env):
        old = dict(os.environ)
        os.environ.update(env)
        try:
            r = check([program], options, os.path.join(out, "one"), {})
        finally:
            os.environ.clear()
            os.environ.update(old)
        return r[program.name], exit_code(r)

    def both(r):
        return r[0]["status"], r[1]

    treasury = known["merchant-treasury"]
    no = os.path.join(out, "no")
    os.makedirs(no)
    for name, text in (("forge", "exit 1"), ("reachc", "exit 1")):
        with open(os.path.join(no, name), "w") as f:
            f.write("#!/bin/sh\n%s\n" % text)
        os.chmod(os.path.join(no, name), 0o755)
    expect("forge fails", both(status(Program("t", treasury, out), PATH=no + ":" + os.environ["PATH"])), (INFRASTRUCTURE, 3))
    # A contract that `forge` cannot make calls on does not hide the others.
    broken, fine = Program("broken", treasury, out), Program("fine", known["01-hello"], out)
    compile_ = broken.compile

    def without_state():
        compile_()
        with open(broken.sol) as f:
            text = f.read()
        with open(broken.sol, "w") as f:
            f.write(text.replace("_reachCurrentState", "_reachOtherState"))

    broken.compile = without_state
    r = check([broken, fine], options, os.path.join(out, "one"), {})
    expect("one contract of two is broken", (r["broken"]["status"], r["fine"]["status"], exit_code(r)), (INFRASTRUCTURE, AGREES, 3))
    expect("reachc fails", both(status(Program("t", treasury, out), REACHC=no + "/reachc")), (INFRASTRUCTURE, 3))
    expect("no interpreter", both(status(Program("t", treasury, out), INTERP=no + "/none")), (INFRASTRUCTURE, 3))
    expect("a program that does not verify",
           both(status(Program("t", os.path.join(VERUM, "merchant-treasury", "rejected-overspend.verum"), out))), (REFUSED, 3))
    pays = edited(out, "pays", "  Merchant publishes () {", "  Merchant pays 0\n  Merchant publishes () {")
    r = status(Program("t", pays, out, compiled=treasury))
    expect("something unsupported", both(r) + ("`pays`" in r[0]["detail"],), (UNSUPPORTED, 3, True))
    never = edited(out, "never", 'check(amount <= treasury, "not', 'check(amount <= treasury and false, "not')
    expect("a function that is never accepted", both(status(Program("t", never, out))), (NOT_COVERED, 3))

    # 3. A difference between the program and the contract is found, and made
    # short. The compiler gets another program than the interpreter.
    less = edited(out, "less", "check(amount <= treasury,", "check(amount < treasury,")
    r = status(Program("merchant-treasury", treasury, out, compiled=less))
    expect("a check that is too strict", both(r) + (r[0]["first"]["differs"],), (DISAGREEMENT, 1, "acceptance"))
    # An empty treasury can be asked for nothing, so one call shows it.
    expect("  is shown by", [c.split("(")[0] for c in r[0]["calls"]], ["Merchant@11", "Owner_spend"])
    expect("  and can be replayed, on the correct contract", replay(r[0]["case"], options, os.path.join(out, "again")), 0)
    # The state is wrong after a payment, and only a later call shows it.
    kept = edited(out, "kept", "          k(treasury - amount)\n          next treasury - amount",
                  "          k(treasury - amount)\n          next treasury")
    r = status(Program("t", kept, out, compiled=treasury))
    expect("a claim that is false", both(r), (FALSE_CLAIM, 1))
    expect("  is shown by", [c.split("(")[0] for c in r[0]["calls"]], ["Merchant@11", "Customer_pay", "Owner_spend"])
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser(prog="check-verum-differential.sh")
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--replay", metavar="CASE")
    ap.add_argument("outdir", nargs="?")
    options = ap.parse_args()
    env = os.environ.get
    try:
        options.seed, options.sequences = int(env("SEED", "1")), int(env("SEQUENCES", "100"))
        options.calls, options.jobs = int(env("CALLS", "16")), int(env("JOBS", "6"))
        if options.seed < 0 or min(options.sequences, options.calls, options.jobs) < 1:
            raise ValueError("SEQUENCES, CALLS and JOBS are at least 1")
    except ValueError as e:
        ap.error(str(e))
    known = programs()
    names = env("PROGRAMS", "").split() or list(known)
    for n in names:
        if n not in known:
            ap.error("no program is called %s; there are %s" % (n, ", ".join(known)))
    for tool in ("forge", "solc", "z3"):
        if not shutil.which(tool):
            print("infrastructure: %s is not installed, so nothing can be compared" % tool)
            return 3
    out = os.path.abspath(options.outdir) if options.outdir else tempfile.mkdtemp()
    os.makedirs(out, exist_ok=True)
    kept = bool(options.outdir)
    try:
        if options.self_test:
            return self_test(options, out)
        if options.replay:
            return replay(options.replay, options, out)
        results = check([Program(n, known[n], out) for n in names], options, out, recorded(names))
        code = exit_code(results)
        kept = kept or code != 0
        show(results)
        tally = {s: sum(r["status"] == s for r in results.values()) for s in
                 (AGREES, DISAGREEMENT, FALSE_CLAIM, REFUSED, UNSUPPORTED, NOT_COVERED, INFRASTRUCTURE)}
        print("; ".join("%d %s" % (n, s) for s, n in tally.items() if n or s == AGREES))
        for r in results.values():
            if "case" in r:
                r["case"] = os.path.relpath(r["case"], out)
        with open(os.path.join(out, "report.json"), "w") as f:
            json.dump({"format": "verum-differential/1", "seed": options.seed, "sequences": options.sequences,
                       "callsInEach": options.calls, "environment": environment(), "programs": results, "totals": tally},
                      f, indent=1, sort_keys=True)
            f.write("\n")
        if kept:
            print("report: " + os.path.join(out, "report.json"))
        return code
    finally:
        if not kept:
            shutil.rmtree(out, ignore_errors=True)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:  # not a disagreement, which is what Python's own 1 would say
        traceback.print_exc()
        print("infrastructure: this script failed, so nothing was compared")
        sys.exit(3)
