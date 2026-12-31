#!/usr/bin/env python3
"""Fixtures for the Lean model of Verum, from the reference interpreter.

usage: scripts/verum-lean-fixtures.py write | check | verifier | evm
       scripts/verum-lean-fixtures.py explore SEED

write     ask the interpreter, and write research/verum/formal/lean/Fixtures
check     ask it again, and compare with the recorded fixtures
verifier  compare what fails in the fixtures of expressions with the proofs
          that `verumc --sol` cannot find, line by line
evm       make the recorded calls of random-guarded.verum and random-called.verum
          on the contracts that `verumc --sol` emits for them, on a local EVM,
          and those of the two protocols whose recipients refuse to be paid
explore   make other random functions, and do all of this with them, and the
          Lean model too. Nothing is recorded

REACHC and INTERP name the two programs; without them, PATH is searched.
`evm` and `explore` also need forge, and `explore` needs lake.
Exit codes: 0, they agree; 1, they do not; 2, something could not be run.
The format is documented in research/verum/formal/lean/README.md.
"""
import concurrent.futures
import hashlib
import importlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

import verum_functions

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEAN = "research/verum/formal/lean"
FIXTURES = LEAN + "/Fixtures"
FORMAT = "verum-conformance/1"
SEMANTICS = "verum-core/1"
SEED, CALLS = 1, 16
# The program, and how many sequences of calls. Few of those of the last one
# get as far as an execution.
PROGRAMS = {
    "calculator": ("examples/verum/02-calculator/index.verum", 25),
    "inventory": ("examples/verum/04-inventory/index.verum", 25),
    "treasury": ("examples/verum/merchant-treasury/index.verum", 25),
    "coordination": ("examples/verum/12-agent-coordination/index.verum", 100),
}
# The two that pay somebody, again, with recipients that refuse
REFUSALS = {name + "-refusals": PROGRAMS[name] for name in ("treasury", "coordination")}
EXPRESSIONS = FIXTURES + "/expressions.verum"
# Made by verum_functions.py: how, and how many functions
CLAIMS, GUARDED = FIXTURES + "/random-claims.verum", FIXTURES + "/random-guarded.verum"
CALLED = FIXTURES + "/random-called.verum"
RANDOM = {CLAIMS: (verum_functions.claims, 20), GUARDED: (verum_functions.guarded, 20), CALLED: (verum_functions.called, 20)}
# The functions that theorems in Verum/Examples/Calculator.lean are about. The
# model has the same list, and refuses another one.
THEOREMS = {
    "calculator-theorems": ("examples/verum/02-calculator/index.verum", ["min", "max", "average", "Calc_divide"]),
    "rejected-average-theorems": ("examples/verum/02-calculator/rejected-average.verum", ["average"]),
}
MAX = 2**256 - 1
WORDS = [0, 1, 2, 7, 2**128 - 1, 2**128, 2**255, MAX - 1, MAX]
# What the interpreter says, what the verifier says, and the name in the model.
FAILURES = {
    "an addition overflows": "overflow",
    "a multiplication overflows": "overflow",
    "a subtraction underflows": "underflow",
    "a division by zero": "divByZero",
    "a remainder of a division by zero": "divByZero",
    "assert": "assertion",
}
LABELS = {
    "add overflow": "overflow",
    "mul overflow": "overflow",
    "sub wraparound": "underflow",
    "div by zero": "divByZero",
    None: "assertion",
}


class Broken(Exception):
    pass


def sh(cmd, ok, **kw):
    try:
        r = subprocess.run(cmd, cwd=kw.pop("cwd", ROOT), capture_output=True, text=True, timeout=300, **kw)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise Broken("%s: %s" % (cmd[0], e))
    if r.returncode not in ok:
        raise Broken("%s: exit %d\n%s" % (" ".join(cmd), r.returncode, (r.stdout + r.stderr)[-1500:]))
    return r


def traces(args, stdin=None, ok=(0,)):
    out = sh([os.environ.get("INTERP", "verum-interp")] + args, ok, input=stdin).stdout.splitlines()
    head, body = json.loads(out[0]), [json.loads(x) for x in out[1:]]
    if head["format"] != "verum-trace/1" or not body:
        raise Broken("the interpreter wrote something else than traces")
    return head, body


def header(kind, program, **more):
    with open(os.path.join(ROOT, program), "rb") as f:
        digest = hashlib.sha256(f.read()).hexdigest()
    return {"format": FORMAT, "semantics": SEMANTICS, "kind": kind, "program": program, "sha256": digest,
            "origin": "verum-interp", **more}


def step(accounts, s):
    if s["status"] not in ("accepted", "rejected"):
        raise Broken("a program that verifies stopped: " + json.dumps(s.get("stop")))
    if s["tokens"] != "0" or any(b["token"] != "0" for b in s["balanceChanges"].values()):
        raise Broken("the model has no tokens")
    want = {"status": s["status"], "state": s["after"]["values"], "terminated": s["after"]["terminated"],
            "balanceChanges": {accounts[n]: b["network"] for n, b in s["balanceChanges"].items() if b["network"] != "0"}}
    if s["status"] == "accepted":
        want["returns"] = s["returns"]
        want["transfers"] = [{"to": t["to"], "amount": t["amount"]} for t in s["transfers"]]
    else:
        want["category"] = s["category"]
    return {"action": s["action"], "args": s["args"], "caller": s["caller"], "payment": s["payment"],
            "time": s["time"], "expect": want, **({"refuses": [s["refuses"]]} if "refuses" in s else {})}


def refusing(steps, accounts):
    """The steps with, before each accepted call that pays, the same call once
    for each account that it pays, while that account refuses. Such a call must
    be refused and change nothing, so that all later calls do what they did:
    `Contract.play_skip` in Verum/Protocol/History.lean. The interpreter does
    not know of accounts that refuse. `accounts` is as in `balances`."""
    found = []
    for i, s in enumerate(steps):
        if i and s["status"] == "accepted":
            for to in sorted({t["to"] for t in s["transfers"]}):
                call = {k: s["evm"][k] for k in ("signature", "arguments", "line")}
                evm = dict(found[-1]["evm"], returned="0x", events=[], tokenBalances=["0"] * len(accounts),
                           balances=[s["payment"] if a == s["caller"] else "0" for a in accounts], **call)
                found.append(dict(s, status="rejected", category="recipient", refuses=to, evm=evm, after=found[-1]["after"],
                                  events=[], transfers=[], balanceChanges={}, returns=None, text="%s, refused by %s" % (s["text"], to)))
        found.append(s)
    return found


def protocol(program, count, refusals=False):
    head, body = traces(["generate", str(SEED), str(count), str(CALLS), program])
    yield header("protocol", program, seed=SEED, traces=count, calls=CALLS, accounts=sorted(head["accounts"].values()),
                 **({"refusals": True} if refusals else {}))
    if refusals:
        body = [dict(t, steps=refusing(t["steps"], list(head["accounts"].values()))) for t in body]
    for t in body:
        yield {"case": t["number"], "steps": [step(head["accounts"], s) for s in t["steps"]]}


def outcome(s):
    if s["status"] == "accepted":
        return {"value": s["returns"]}
    if s["status"] == "rejected" and s["category"] == "check":
        return {"failure": "check"}
    if s["status"] == "stopped" and s["stop"]["kind"] == "false-claim":
        m = re.sub(r"^.*?, line \d+: ", "", s["stop"]["message"])
        for text, name in FAILURES.items():
            if m.startswith(text):
                return {"failure": name}
    raise Broken("not a result of an expression: " + json.dumps(s))


def syntax(program):
    """The functions of a program, as the parser of the compiler read them."""
    out = sh([os.environ.get("INTERP", "verum-interp"), "syntax", program], (0,)).stdout.splitlines()
    if json.loads(out[0])["format"] != "verum-syntax/1" or not out[1:]:
        raise Broken("the interpreter wrote something else than a syntax tree")
    return [json.loads(x) for x in out[1:]]


def theorems(program, names):
    yield header("transcription", program, functions=names, syntax=syntax(program))
    for f in names:
        yield {"function": f}


def asked(program, words=WORDS):
    """The first step, and the calls: each function with each pair of numbers."""
    call = {"payment": "0", "tokens": "0", "time": 1000}
    anyone = "0x0000000000000000000000000000000000000b0b"
    head, first = traces(["generate", str(SEED), "1", "1", program], ok=(0, 4, 5))
    start = {k: first[0]["steps"][0][k] for k in ("action", "args", "caller", "payment", "tokens", "time")}
    return start, [{"action": f, "caller": anyone, "args": [{"UInt": str(a)}, {"UInt": str(b)}], **call}
                   for f in head["functions"] for a in words for b in words]


def expressions(program, words=WORDS, **more):
    start, calls = asked(program, words)
    stdin = "\n".join(json.dumps({"number": n, "steps": [start, c]}) for n, c in enumerate(calls))
    _, body = traces(["run", program], stdin=stdin, ok=(0, 4))
    if len(body) != len(calls):
        raise Broken("not every expression was run")
    yield header("expression", program, syntax=syntax(program), **more)
    for c, t in zip(calls, body):
        yield {"function": c["action"], "args": c["args"], "expect": outcome(t["steps"][1])}


def everything():
    jobs = {"expressions": lambda: list(expressions(EXPRESSIONS))}
    for program in RANDOM:
        name = os.path.basename(program)[:-len(".verum")]
        jobs[name] = lambda program=program: list(expressions(program, seed=SEED))
    for name, (program, names) in THEOREMS.items():
        jobs[name] = lambda program=program, names=names: list(theorems(program, names))
    for name, (program, count) in PROGRAMS.items():
        jobs[name] = lambda program=program, count=count: list(protocol(program, count))
    for name, (program, count) in REFUSALS.items():
        jobs[name] = lambda program=program, count=count: list(protocol(program, count, True))
    with concurrent.futures.ThreadPoolExecutor() as ex:
        done = {name: ex.submit(job) for name, job in jobs.items()}
        return {name: "".join(json.dumps(x, separators=(",", ":"), sort_keys=True) + "\n" for x in f.result())
                for name, f in done.items()}


def place(name):
    return os.path.join(ROOT, FIXTURES, name + ".jsonl")


def recorded(fixture):
    """The cases of a fixture of expressions, by function."""
    found = {}
    with open(fixture) as f:
        for c in map(json.loads, list(f)[1:]):
            found.setdefault(c["function"], []).append(c)
    return found


def alone(text, function):
    """The program without the other functions of its API."""
    name = function.split("_")[1]
    kept = []
    for x in text.splitlines(True):
        m = re.search(r"on api Ops\.(\w+)", x) or re.match(r"\s+(\w+): \(UInt, UInt\) ->", x)
        if not m or m.group(1) == name:
            kept.append(x)
    return "".join(kept)


def refused(text, exact):
    """What `verumc --sol` cannot prove, by function, and whether it left out
    claims that are the same as one that it lists."""
    lines = {n: m.group(1).replace(".", "_") for n, x in enumerate(text.splitlines(), 1)
             if (m := re.search(r"on api (Ops\.\w+)", x))}
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "diagnostics.json")
        with open(os.path.join(tmp, "functions.verum"), "w") as f:
            f.write(text)
        sh([os.environ.get("REACHC", "verumc"), "--disable-reporting", "--sol", "--diagnostics", report]
           + ([] if exact else ["--verify-timeout", "2000"])
           + ["--dir-dot-reach", os.path.join(tmp, ".reach"), "-o", os.path.join(tmp, "out"), "functions.verum"],
           (0, 1), cwd=tmp)
        with open(report) as f:
            d = json.load(f)
    if d["outcome"] not in ("rejected", "success"):
        raise Broken("verumc: %s: %s" % (d["outcome"], "; ".join(x["message"] for x in d["diagnostics"][:3])))
    found = {f: set() for f in lines.values()}
    for x in d["diagnostics"]:
        if x["phase"] != "verification" or x["label"] not in LABELS or (exact and x["status"] != "failed"):
            raise Broken("an unexpected diagnostic: %s, %s" % (x["label"], x["message"]))
        # A claim in a function at the top of the file is of all its callers.
        for f in [lines[x["source"]["line"]]] if x["source"]["line"] in lines else found:
            found[f].add(LABELS[x["label"]])
    return found, any(a["theorems"]["omittedRepeats"] for a in d["apps"])


def verifier(program, fixture, exact):
    """The verifier must fail to prove a claim on the line of a function if the
    fixture has a failure of that kind. If `exact`, it must prove all others.
    For random functions it need not: the arguments that make a claim false may
    not be among those tried, and the verifier may be unable to decide."""
    with open(os.path.join(ROOT, program)) as f:
        text = f.read()
    failures = {f: {c["expect"]["failure"] for c in cs if c["expect"].get("failure", "check") != "check"}
                for f, cs in recorded(fixture).items()}
    found, repeats = refused(text, exact)
    if found.keys() != failures.keys():
        raise Broken("the fixture has other functions than " + program)
    bad = [f for f in found if (failures[f] != found[f] if exact else not failures[f] <= found[f])]
    # The verifier lists a claim once, though two functions may make it: one
    # that comes to `false`, say. So ask about such a function by itself.
    if repeats and not exact:
        for f in bad:
            found[f] = refused(alone(text, f), exact)[0][f]
        bad = [f for f in bad if not failures[f] <= found[f]]
    for f in bad:
        print("%s: the interpreter fails with %s, the verifier with %s" % (f, sorted(failures[f]), sorted(found[f])))
    if not bad:
        print("verifier: %s: %d functions agree, %d with an obligation that is seen to fail"
              % (os.path.basename(program), len(found), sum(1 for f in found if failures[f])))
    return 1 if bad else 0


def evm(program, fixture):
    """Make the calls of a fixture on the contract, and compare what each did
    with what the fixture says, and with everything else that a call must do."""
    os.environ.setdefault("REACHC", "verumc")
    os.environ.setdefault("INTERP", "verum-interp")
    d = importlib.import_module("verum-differential")
    cases = recorded(fixture)
    with tempfile.TemporaryDirectory() as tmp:
        p = d.Program("functions", os.path.join(ROOT, program), tmp)
        try:
            p.compile()
            start, calls = asked(program)
            given = [{"number": n, "steps": [start] + [c for c in calls if c["action"] == f]} for n, f in enumerate(cases)]
            ran = p.interpret(["run"], given)
            seen = d.forge(os.path.join(tmp, "foundry"), [(p, ran)])
            bad, done = 0, {"accepted": 0, "rejected": 0}
            for (f, cs), t in zip(cases.items(), ran):
                if [(c["args"], c["expect"]) for c in cs] != [(s["args"], outcome(s)) for s in t["steps"][1:]]:
                    raise Broken("%s: the fixture is not what the interpreter does: run `check`" % f)
                for s in t["steps"][1:]:
                    done[s["status"]] += 1
                x = d.compare(p, t, seen.get((p.contract, t["number"])))
                if x:
                    bad = 1
                    print("%s: %s: the fixture says %s, and the contract %s" % (x["call"], x["differs"], x["interpreter"], x["contract"]))
        except d.Stop as e:
            raise Broken("%s: %s" % (e.status, e.detail))
    if not bad:
        print("evm: %s: %d calls agree, %d accepted and %d refused; the verifier proved %d claims"
              % (os.path.basename(program), sum(done.values()), done["accepted"], done["rejected"], p.theorems))
    return bad


def evm_refusals():
    """Make the calls of the fixtures with recipients that refuse on the contracts."""
    os.environ.setdefault("REACHC", "verumc")
    os.environ.setdefault("INTERP", "verum-interp")
    d = importlib.import_module("verum-differential")
    bad = 0
    with tempfile.TemporaryDirectory() as tmp:
        try:
            batch = []
            for name, (program, count) in REFUSALS.items():
                p = d.Program(name, os.path.join(ROOT, program), tmp)
                p.compile()
                ran = p.interpret(["generate", str(SEED), str(count), str(CALLS)])
                batch.append((p, [dict(t, steps=refusing(t["steps"], d.addresses(p.header))) for t in ran]))
            seen = d.forge(os.path.join(tmp, "foundry"), batch)
            for p, ran in batch:
                with open(place(p.name)) as f:
                    fixture = [json.loads(x)["steps"] for x in list(f)[1:]]
                if fixture != [[step(p.header["accounts"], s) for s in t["steps"]] for t in ran]:
                    raise Broken("%s: the fixture is not what the interpreter does: run `check`" % p.name)
                found = [x for t in ran for x in [d.compare(p, t, seen.get((p.contract, t["number"])))] if x]
                for x in found:
                    bad = 1
                    print("%s: %s: the fixture says %s, and the contract %s" % (x["call"], x["differs"], x["interpreter"], x["contract"]))
                if not found:
                    print("evm: %s: %d calls in %d sequences agree, %d of them refused by a recipient"
                          % (p.name, sum(len(t["steps"]) - 1 for t in ran), len(ran), sum("refuses" in s for t in ran for s in t["steps"])))
        except d.Stop as e:
            raise Broken("%s: %s" % (e.status, e.detail))
    return bad


def explore(seed):
    """All comparisons, with functions that are not recorded."""
    with tempfile.TemporaryDirectory() as tmp:
        files = {}
        for program, (make, count) in RANDOM.items():
            path = os.path.join(tmp, os.path.basename(program))
            with open(path, "w") as f:
                f.write(make(seed, count))
            files[program] = (path, path[:-len("verum")] + "jsonl")
            with open(files[program][1], "w") as f:
                f.writelines(json.dumps(x) + "\n" for x in expressions(path, seed=seed))
        r = sh(["lake", "exe", "verum-fixtures"] + [f for _, f in files.values()], (0, 1, 2), cwd=os.path.join(ROOT, LEAN))
        print(r.stdout + r.stderr, end="")
        if r.returncode == 2:
            raise Broken("the model cannot read a program")
        with concurrent.futures.ThreadPoolExecutor() as ex:
            jobs = [ex.submit(verifier, *files[CLAIMS], False), ex.submit(evm, *files[GUARDED]), ex.submit(evm, *files[CALLED])]
            bad = [r.returncode] + [j.result() for j in jobs]
        if any(bad):
            keep = tempfile.mkdtemp(prefix="verum-functions-")
            for fs in files.values():
                for f in fs:
                    shutil.copy(f, keep)
            print("the programs are in " + keep)
        return max(bad)


def same_programs():
    """The random programs must be what the generator makes of their seed."""
    bad = 0
    for program, (make, count) in RANDOM.items():
        with open(os.path.join(ROOT, program)) as f:
            if f.read() != make(SEED, count):
                bad = 1
                print(program + " is not what scripts/verum_functions.py makes")
    return bad


def main():
    args = sys.argv[1:]
    if len(args) == 2 and args[0] == "explore" and args[1].isdigit():
        return explore(int(args[1]))
    if len(args) != 1 or args[0] not in ("write", "check", "verifier", "evm"):
        print(__doc__, file=sys.stderr)
        return 2
    if args[0] == "verifier":
        with concurrent.futures.ThreadPoolExecutor() as ex:
            jobs = [ex.submit(verifier, EXPRESSIONS, place("expressions"), True),
                    ex.submit(verifier, CLAIMS, place("random-claims"), False)]
            return max(j.result() for j in jobs)
    if args[0] == "evm":
        with concurrent.futures.ThreadPoolExecutor() as ex:
            jobs = [ex.submit(evm, GUARDED, place("random-guarded")), ex.submit(evm, CALLED, place("random-called")),
                    ex.submit(evm_refusals)]
            return max(j.result() for j in jobs)
    if args[0] == "write":
        for program, (make, count) in RANDOM.items():
            with open(os.path.join(ROOT, program), "w") as f:
                f.write(make(SEED, count))
    bad = same_programs()
    for name, text in everything().items():
        if args[0] == "write":
            with open(place(name), "w") as f:
                f.write(text)
        else:
            with open(place(name)) as f:
                if f.read() != text:
                    bad = 1
                    print(name + ": the interpreter does something else than what is recorded")
        print("%s: %d cases" % (name, text.count("\n") - 1))
    return bad


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (Broken, OSError, KeyError, ValueError) as e:
        print("could not compare: %r" % e if not isinstance(e, Broken) else "could not compare: %s" % e, file=sys.stderr)
        sys.exit(2)
