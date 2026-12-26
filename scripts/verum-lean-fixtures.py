#!/usr/bin/env python3
"""Fixtures for the Lean model of Verum, from the reference interpreter.

usage: scripts/verum-lean-fixtures.py write | check | verifier

write     ask the interpreter, and write research/verum/formal/lean/Fixtures
check     ask it again, and compare with the recorded fixtures
verifier  compare what fails in the fixtures of expressions with the proofs
          that `reachc --sol` cannot find, line by line

REACHC and INTERP name the two programs; without them, PATH is searched.
Exit codes: 0, they agree; 1, they do not; 2, something could not be run.
The format is documented in research/verum/formal/lean/README.md.
"""
import concurrent.futures
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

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
EXPRESSIONS = FIXTURES + "/expressions.verum"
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
            "time": s["time"], "expect": want}


def protocol(program, count):
    head, body = traces(["generate", str(SEED), str(count), str(CALLS), program])
    yield header("protocol", program, seed=SEED, traces=count, calls=CALLS, accounts=sorted(head["accounts"].values()))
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


def expressions():
    call = {"payment": "0", "tokens": "0", "time": 1000}
    anyone = "0x0000000000000000000000000000000000000b0b"
    head, first = traces(["generate", str(SEED), "1", "1", EXPRESSIONS], ok=(0, 4, 5))
    start = {k: first[0]["steps"][0][k] for k in ("action", "args", "caller", "payment", "tokens", "time")}
    asked = [(f, a, b) for f in head["functions"] for a in WORDS for b in WORDS]
    stdin = "\n".join(json.dumps({"number": n, "steps": [
        start, {"action": f, "caller": anyone, "args": [{"UInt": str(a)}, {"UInt": str(b)}], **call}]})
        for n, (f, a, b) in enumerate(asked))
    _, body = traces(["run", EXPRESSIONS], stdin=stdin, ok=(4,))
    if len(body) != len(asked):
        raise Broken("not every expression was run")
    yield header("expression", EXPRESSIONS)
    for (f, a, b), t in zip(asked, body):
        yield {"function": f.removeprefix("Ops_"), "args": [{"UInt": str(a)}, {"UInt": str(b)}],
               "expect": outcome(t["steps"][1])}


def everything():
    jobs = {"expressions": lambda: list(expressions())}
    for name, (program, count) in PROGRAMS.items():
        jobs[name] = lambda program=program, count=count: list(protocol(program, count))
    with concurrent.futures.ThreadPoolExecutor() as ex:
        done = {name: ex.submit(job) for name, job in jobs.items()}
        return {name: "".join(json.dumps(x, separators=(",", ":"), sort_keys=True) + "\n" for x in f.result())
                for name, f in done.items()}


def place(name):
    return os.path.join(ROOT, FIXTURES, name + ".jsonl")


def verifier():
    """The verifier must fail to prove a claim on the line of a function exactly
    if the fixtures have a failure of that kind, and prove all the others."""
    with open(os.path.join(ROOT, EXPRESSIONS)) as f:
        lines = {m.group(1): n for n, x in enumerate(f, 1) if (m := re.search(r"on api Ops\.(\w+)", x))}
    recorded = {f: set() for f in lines}
    with open(place("expressions")) as f:
        for c in map(json.loads, list(f)[1:]):
            failure = c["expect"].get("failure")
            if failure and failure != "check":
                recorded[c["function"]].add(failure)
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "diagnostics.json")
        sh([os.environ.get("REACHC", "reachc"), "--disable-reporting", "--sol", "--diagnostics", report,
            "--dir-dot-reach", os.path.join(tmp, ".reach"), "-o", os.path.join(tmp, "out"),
            os.path.basename(EXPRESSIONS)], (1,), cwd=os.path.join(ROOT, FIXTURES))
        with open(report) as f:
            d = json.load(f)
    if d["outcome"] != "rejected":
        raise Broken("reachc: " + d["outcome"])
    found = {f: set() for f in lines}
    names = {n: f for f, n in lines.items()}
    for x in d["diagnostics"]:
        if x["phase"] != "verification" or x["status"] != "failed" or x["label"] not in LABELS:
            raise Broken("an unexpected diagnostic: %s, %s" % (x["label"], x["message"]))
        found[names[x["source"]["line"]]].add(LABELS[x["label"]])
    bad = [f for f in lines if recorded[f] != found[f]]
    for f in bad:
        print("%s: the interpreter fails with %s, the verifier with %s" % (f, sorted(recorded[f]), sorted(found[f])))
    if not bad:
        print("verifier: %d functions agree, %d with an obligation that can fail"
              % (len(lines), sum(1 for f in found if found[f])))
    return 1 if bad else 0


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("write", "check", "verifier"):
        print(__doc__, file=sys.stderr)
        return 2
    if sys.argv[1] == "verifier":
        return verifier()
    made, bad = everything(), 0
    for name, text in made.items():
        if sys.argv[1] == "write":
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
