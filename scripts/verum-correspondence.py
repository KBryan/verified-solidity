#!/usr/bin/env python3
"""verum-correspondence: do the parser, the interpreter, the Lean model, the
verifier and the emitted contract agree, on many seeds?

usage: scripts/verum-correspondence.py functions FIRST COUNT OUTDIR
       scripts/verum-correspondence.py protocol FIRST COUNT OUTDIR
       scripts/verum-correspondence.py --self-test

functions  Random pure functions (scripts/verum_functions.py), three programs
           of 20 for each seed, each called with 144 pairs of numbers.
protocol   Random sequences of calls on the two contracts that the Lean model
           has, 100 of each for each seed. The same sequences are run by the
           interpreter, the model and the contract. Before each call that pays
           somebody, the same call is made while a recipient refuses the money.
FIRST, COUNT  the seeds: FIRST, FIRST + 1, ... The same seed gives the same
           programs and calls on every machine.
OUTDIR     gets functions.json or protocol.json, a program for each finding,
           and, for `protocol`, sequences.jsonl with each step.

Every comparison has one of these outcomes, and only the first is agreement:

  AGREEMENT               the two did the same
  SEMANTIC_DISAGREEMENT   they did not, or a claim was proved that is false
  EXPECTED_REJECTION      reachc refuses a function, and the interpreter shows
                          arguments for which it fails
  UNEXPECTED_REJECTION    reachc refuses, and no such arguments were found
  UNSUPPORTED             one side does not have a construct
  SOLVER_UNKNOWN, TIMEOUT the solver did not decide
  INFRASTRUCTURE_FAILURE  a tool failed, or a result is missing

A function that reachc refuses is never counted as run on an EVM.
Exit codes: 0, all is agreement or an expected rejection, except for what KNOWN
lists; 1, a disagreement; 2, wrong use; 3, something else.
Uses `reachc` and `verum-interp` from PATH, or from REACHC and INTERP. Needs
`z3`, `solc`, `forge` and `lake`. JOBS (6) programs are compared at a time.
Documented in research/verum/formal/production-correspondence.md.
"""
import collections
import concurrent.futures
import contextlib
import copy
import hashlib
import importlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

import verum_functions

F = importlib.import_module("verum-lean-fixtures")
D = importlib.import_module("verum-differential")
ROOT, LEAN = F.ROOT, os.path.join(F.ROOT, F.LEAN)
MODEL = os.path.join(LEAN, ".lake", "build", "bin", "verum-fixtures")
OUTCOMES = ["AGREEMENT", "SEMANTIC_DISAGREEMENT", "EXPECTED_REJECTION", "UNEXPECTED_REJECTION", "UNSUPPORTED",
            "SOLVER_UNKNOWN", "TIMEOUT", "INFRASTRUCTURE_FAILURE"]
AGREES, DISAGREES, EXPECTED, UNEXPECTED, UNSUPPORTED, UNKNOWN, TIMEOUT, BROKEN = OUTCOMES
# Around each power of two at which an implementation could change its mind
WORDS = [0, 1, 2, 7, 2**64 - 1, 2**64, 2**128 - 1, 2**128, 2**255 - 1, 2**255, F.MAX - 1, F.MAX]
KINDS = {"claims": verum_functions.claims, "guarded": verum_functions.guarded, "called": verum_functions.called}
FUNCTIONS = 20
MILLISECONDS = 20000  # for one claim
SEQUENCES, CALLS = 100, 16
PROTOCOLS = {"treasury": F.PROGRAMS["treasury"][0], "coordination": F.PROGRAMS["coordination"][0]}
# Refusals that are understood: they stay in the results as what they are, and
# do not make a run fail. Nothing wrong can come of this one: no contract is
# emitted, and the function could never have been called.
KNOWN = {"RC0000": "after a check that no arguments pass, reachc computes a constant that is not a UInt, and refuses it"}


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def tool(name, default):
    return shutil.which(os.environ.get(name, default)) or os.environ.get(name, default)


def environment():
    def first(cmd, at=0, **kw):
        try:
            r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True, **kw)
            return r.stdout.strip().splitlines()[at] if r.stdout.strip() else None
        except OSError:
            return None

    git = ["git", "-C", ROOT]
    reachc, interp = tool("REACHC", "reachc"), tool("INTERP", "verum-interp")
    return {
        "commit": first(git + ["rev-parse", "HEAD"]), "changedFiles": bool(first(git + ["status", "--porcelain"])),
        "reachc": first([reachc, "--version"]), "reachcSha256": sha256(reachc) if os.path.exists(reachc) else None,
        "interpSha256": sha256(interp) if os.path.exists(interp) else None,
        "lean": first(["lake", "--version"], cwd=LEAN), "z3": first(["z3", "--version"]), "solc": first(["solc", "--version"], -1),
        "forge": first(["forge", "--version"]), "evmVersion": "paris", "python": platform.python_version(),
        "system": platform.system(), "systemVersion": platform.release(), "machine": platform.machine(), "processors": os.cpu_count(),
    }


def tally(outcomes):
    c = collections.Counter(outcomes)
    return {o: c[o] for o in OUTCOMES if c[o]}


def model(path):
    """What the Lean model says of a file of cases: outcomes, and differences."""
    r = subprocess.run([MODEL, path], stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True, timeout=600)
    m = re.search(r": (\d+) of (\d+) cases agree", r.stdout)
    with open(path) as f:
        cases = sum(1 for _ in f) - 1
    if not m:
        return {UNSUPPORTED if "the model has not" in r.stderr else BROKEN: cases}, [r.stderr.strip()[-500:]]
    good, n = int(m.group(1)), int(m.group(2))
    if n != cases or r.returncode != (0 if good == n else 1):
        return {BROKEN: cases}, ["%d cases, and not %d; exit %d" % (n, cases, r.returncode)]
    return ({AGREES: good, DISAGREES: n - good} if good < n else {AGREES: n}), r.stderr.strip().splitlines()


# --- Functions

def verdicts(text, tmp):
    """For each function: {kind of failure: (statuses, arguments that the
    solver found)}, and whether this can be of another function too: a claim is
    listed once though several make it, and one in a function at the top of the
    file counts here for all of them."""
    lines = {n: m.group(1).replace(".", "_") for n, x in enumerate(text.splitlines(), 1) if (m := re.search(r"on api (Ops\.\w+)", x))}
    with tempfile.TemporaryDirectory(dir=tmp) as d:
        with open(os.path.join(d, "functions.verum"), "w") as f:
            f.write(text)
        F.sh([tool("REACHC", "reachc"), "--disable-reporting", "--sol", "--verify-timeout", str(MILLISECONDS), "--diagnostics",
              os.path.join(d, "d.json"), "--dir-dot-reach", os.path.join(d, ".reach"), "-o", os.path.join(d, "out"), "functions.verum"],
             (0, 1), cwd=d)
        with open(os.path.join(d, "d.json")) as f:
            report = json.load(f)
    found, shared = {f: {} for f in lines.values()}, False
    if report["outcome"] == "success" and report["verified"]:
        return found, False
    if report["outcome"] not in ("rejected", "undecided"):
        raise F.Broken("reachc: %s: %s" % (report["outcome"], "; ".join(x["message"] for x in report["diagnostics"][:3])))
    for x in report["diagnostics"]:
        if x["severity"] != "error":
            continue
        line = (x["source"] or {}).get("line")
        shared |= line not in lines
        for f in [lines[line]] if line in lines else found:
            kind = F.LABELS.get(x["label"], "assertion") if x["phase"] == "verification" else x["code"]
            statuses, arguments = found[f].setdefault(kind, (set(), []))
            statuses.add(x["status"])
            for w in x["counterexample"] or []:
                # What a dishonest caller sends, or an honest one is asked for
                m = (re.fullmatch(r"%s0_\d+\(\[(\d+), (\d+) ?\] ?\)" % f, str(w["value"]))
                     or ('"%s".interact.in()' % f in str(w["expression"]) and re.fullmatch(r"\[(\d+), (\d+) ?\]", str(w["value"]))))
                if m:
                    arguments.append((int(m.group(1)), int(m.group(2))))
    return found, shared or any(a["theorems"]["omittedRepeats"] for a in report["apps"])


def nearby(pairs):
    """The solver chooses UInt.max too, often as 2^64 - 1. So what it found is
    tried as it is, and as far below the largest number as it was there."""
    small = 2**64 - 1

    def ways(n):
        return {n, F.MAX - (small - n)} if small // 2 < n <= small else {n}

    return sorted({(a, b) for x, y in pairs for a in ways(x) for b in ways(y)})


def fails(path, function, pairs):
    """How the interpreter fails for these arguments."""
    start, _ = F.asked(path, [0])
    call = {"action": function, "caller": start["caller"], "payment": "0", "tokens": "0", "time": 1000}
    given = "\n".join(json.dumps({"number": n, "steps": [start, dict(call, args=[{"UInt": str(a)}, {"UInt": str(b)}])]})
                      for n, (a, b) in enumerate(pairs))
    _, body = F.traces(["run", path], stdin=given, ok=(0, 4))
    return {o["failure"] for t in body for o in [F.outcome(t["steps"][1])] if "failure" in o} - {"check"}


def judge(path, function, failures, found):
    """The outcome of one function that need not verify."""
    failed = {k for k, (s, _) in found.items() if "failed" in s}
    if not failures <= set(found):
        return DISAGREES, "the interpreter fails with %s, and the verifier refuses only %s" % (sorted(failures), sorted(found))
    if failures:
        return (EXPECTED, None) if failures <= failed else (undecided(found), "the solver did not decide what the interpreter saw to fail")
    if not found:
        return AGREES, None
    pairs = nearby([p for _, ps in found.values() for p in ps])
    if failed and pairs and fails(path, function, pairs) & failed:
        return EXPECTED, None
    if failed:
        return UNEXPECTED, "refused with %s, and nothing was seen to fail" % sorted(failed)
    return undecided(found), "the solver did not decide %s" % sorted(found)


def undecided(found):
    return TIMEOUT if any("timeout" in s for s, _ in found.values()) else UNKNOWN


def never(text, function, cases, tmp):
    """Does no call get past the checks of the function? Those that were tried
    must not, and the verifier must prove `false` behind the same checks."""
    if any(c["expect"].get("failure") != "check" for c in cases):
        return False
    text = F.alone(text, function)
    answer = "0 == 1" if re.search(r"^\s+\w+: \(UInt, UInt\) -> Bool", text, re.M) else "0"
    alone, n = re.subn(r"(on api Ops\.\w+\(a, b\) .*?) ?as k \{.*", r"\1 as k { assert(0 == 1); k(%s); next () }" % answer, text)
    return n == 1 and set(verdicts(alone, tmp)[0][function]) <= set(KNOWN)


def known(codes, text, function, cases, tmp):
    """The entry of KNOWN, if all of this is that."""
    return min(codes) if codes and set(codes) <= set(KNOWN) and never(text, function, cases, tmp) else None


def judge_claims(path, text, cases, tmp):
    failures = {f: {c["expect"]["failure"] for c in cs if c["expect"].get("failure", "check") != "check"} for f, cs in cases.items()}
    found, unclear = verdicts(text, tmp)
    if found.keys() != failures.keys():
        raise F.Broken("the verifier saw other functions")
    outcomes = {}
    for f in found:
        outcomes[f] = judge(path, f, failures[f], found[f])
        # Unless it is clear whose claims these are, ask for the function by
        # itself: the failure of another could hide that its own was not seen.
        if unclear or (outcomes[f][0] != EXPECTED and found[f]):
            found[f] = verdicts(F.alone(text, f), tmp)[0][f]
            outcomes[f] = judge(path, f, failures[f], found[f])
        outcomes[f] += (known(found[f], text, f, cases[f], tmp) if outcomes[f][0] == UNEXPECTED else None,)
    return outcomes


def on_evm(path, text, cases, tmp, compiled=None):
    """Make the calls on the contract. Functions that reachc refuses are left
    out, one after the other, and judged. Gives their outcomes, those of the
    calls, how many of these were accepted, the claims proved, differences."""
    refused, work = {}, os.path.join(tmp, "evm")
    os.makedirs(work)
    while True:
        names = [f for f in cases if f not in refused]
        if not names:
            return refused, {}, 0, 0, []
        kept = text
        for f in refused:
            kept = without(kept, f)
        source = os.path.join(work, "functions.verum")
        with open(source, "w") as f:
            f.write(kept)
        p = D.Program("functions", source, work, compiled)
        try:
            p.compile(["--verify-timeout", str(MILLISECONDS)], os.path.join(work, ".reach"))
            break
        except D.Stop as e:
            d = p.diagnostics
            if not d or d["outcome"] not in ("rejected", "undecided"):
                raise F.Broken("%s: %s" % (e.status, e.detail))
            lines = {n: m.group(1).replace(".", "_") for n, x in enumerate(kept.splitlines(), 1) if (m := re.search(r"on api (Ops\.\w+)", x))}
            found = {}
            for x in d["diagnostics"]:
                f = lines.get((x["source"] or {}).get("line"))
                if x["severity"] == "error" and f:
                    found.setdefault(f, []).append(x)
            # The place of a constant can be in a function that others call, and
            # reachc stops at the first. So each function that could be the
            # reason is asked for by itself.
            if any(x["code"] in KNOWN for x in d["diagnostics"]):
                for f in names:
                    codes = verdicts(F.alone(text, f), tmp)[0][f] if all(c["expect"].get("failure") == "check" for c in cases[f]) else {}
                    code = known(codes, text, f, cases[f], tmp)
                    if code:
                        refused[f] = (UNEXPECTED, "%s: %s" % (code, KNOWN[code]), code)
                        found.pop(f, None)
                if set(names) & set(refused) and not found:
                    continue
            if not found:
                raise F.Broken("reachc refuses the program, and not a function: " + e.detail)
            for f, xs in found.items():
                statuses = {x["status"] for x in xs}
                why = "%s: %s" % (xs[0]["code"], xs[0]["message"][:200])
                if statuses <= {"timeout", "unknown"}:
                    refused[f] = (TIMEOUT if "timeout" in statuses else UNKNOWN, why, None)
                else:
                    refused[f] = (UNEXPECTED, why, known({x["code"] for x in xs}, text, f, cases[f], tmp))
    # As the interpreter reads the source that was compiled, or was meant to be.
    start, calls = F.asked(source, WORDS)
    given = [{"number": n, "steps": [start] + [c for c in calls if c["action"] == f]} for n, f in enumerate(names)]
    ran = p.interpret(["run"], given)
    seen = D.forge(os.path.join(work, "foundry"), [(p, ran)])
    outcomes, accepted, bad, topics = [], 0, [], set(p.header["eventTopics"])
    for f, t in zip(names, ran):
        want = [(c["args"], c["expect"]) for c in cases[f]]
        if want != [(s["args"], F.outcome(s)) for s in t["steps"][1:]]:
            raise F.Broken(f + ": the interpreter gives something else than before")
        got = seen.get((p.contract, t["number"]), [])
        if [g["step"] for g in got] != list(range(len(t["steps"]))):
            raise F.Broken("%s: %d results for %d calls" % (f, len(got), len(t["steps"])))
        first = None
        for i, (w, g) in enumerate(zip(t["steps"], got)):
            x = D.compare_step(topics, w, g, i == 0)
            if not x and i and not g["accepted"] and D.stored(g) != D.stored(got[i - 1]):
                x = "stored", D.stored(got[i - 1]), D.stored(g)
            if i:
                outcomes.append(DISAGREES if x else AGREES)
                accepted += g["accepted"]
            first = first or (x and (w["text"], x))
        if first:
            bad.append((f, "%s: %s: the interpreter says %s, and the contract %s" % (first[0], *first[1])))
    return refused, tally(outcomes), accepted, p.theorems, bad


def without(text, function):
    name = function.split("_")[1]
    return "".join(x for x in text.splitlines(True)
                   if not (re.search(r"on api Ops\.%s\(" % name, x) or re.match(r"\s+%s: \(UInt, UInt\) ->" % name, x)))


def bodies(text):
    """The functions without their names, to count those that are different."""
    top = "\n".join(x for x in text.splitlines() if x.startswith("fn "))
    return {(top if "h0" in x or "h1" in x or "h2" in x else "") + re.sub(r"Ops\.\w+", "", x) for x in text.splitlines() if "on api Ops." in x}


def one_program(seed, kind, out, text=None, compiled=None):
    """All the comparisons of one program. `text` and `compiled` are for the self-test."""
    began = time.time()
    text = text or KINDS[kind](seed, FUNCTIONS)
    r = {"seed": seed, "kind": kind, "sourceSha256": hashlib.sha256(text.encode()).hexdigest(), "functions": text.count("on api Ops."),
         "cases": 0, "model": {}, "verifier": {}, "evm": {}, "evmAccepted": 0, "claimsProved": 0, "findings": []}

    def finding(where, outcome, what, function=None, understood=None):
        r["findings"].append({"where": where, "outcome": outcome, "function": function, "what": what, "known": understood})
        if function:
            with open(os.path.join(out, "findings", "%s-%d-%s.verum" % (kind, seed, function)), "w") as f:
                f.write(F.alone(text, function))

    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, kind + ".verum")
        with open(path, "w") as f:
            f.write(text)
        try:
            lines = list(F.expressions(path, WORDS, seed=seed))
            fixture = path[:-len("verum")] + "jsonl"
            with open(fixture, "w") as f:
                f.writelines(json.dumps(x) + "\n" for x in lines)
            r["cases"] = len(lines) - 1
            r["model"], bad = model(fixture)
            for x in bad:
                finding("model", next(o for o in r["model"] if o != AGREES), x)
            cases = F.recorded(fixture)
            if kind == "claims":
                outcomes = judge_claims(path, text if compiled is None else compiled, cases, tmp)
                r["verifier"] = tally(o for o, _, _ in outcomes.values())
                for f, (o, why, understood) in outcomes.items():
                    if why:
                        finding("verifier", o, why, f, understood)
            else:
                if compiled is not None:
                    with open(os.path.join(tmp, "compiled.verum"), "w") as f:
                        f.write(compiled)
                refused, r["evm"], r["evmAccepted"], r["claimsProved"], bad = on_evm(
                    path, text, cases, tmp, compiled and os.path.join(tmp, "compiled.verum"))
                r["verifier"] = tally([o for o, _, _ in refused.values()] + [AGREES] * (r["functions"] - len(refused)))
                for f, (o, why, understood) in refused.items():
                    finding("verifier", o, why, f, understood)
                for f, why in bad:
                    finding("evm", DISAGREES, why, f)
        except (F.Broken, D.Stop, OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError) as e:
            finding("run", BROKEN, str(e)[-900:] or repr(e))
    r["seconds"] = round(time.time() - began, 1)
    return r


def functions(first, count, out, jobs):
    texts = {(s, k): KINDS[k](s, FUNCTIONS) for s in range(first, first + count) for k in KINDS}
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        done = [pool.submit(one_program, s, k, out) for s, k in texts]
        programs = [x.result() for x in done]
    totals = {where: dict(sum((collections.Counter(p[where]) for p in programs), collections.Counter())) for where in ("model", "verifier", "evm")}
    broken = sum(f["outcome"] == BROKEN and f["where"] == "run" for p in programs for f in p["findings"])
    return {
        "design": {"kinds": list(KINDS), "functionsInEach": FUNCTIONS, "arguments": [str(w) for w in WORDS], "millisecondsForAClaim": MILLISECONDS},
        "totals": {
            "programs": len(programs), "functions": sum(p["functions"] for p in programs),
            "differentFunctions": len(set().union(*(bodies(t) for t in texts.values()))),
            "expressionCases": sum(p["cases"] for p in programs), "evmCalls": sum(sum(p["evm"].values()) for p in programs),
            "evmAccepted": sum(p["evmAccepted"] for p in programs), "claimsProved": sum(p["claimsProved"] for p in programs),
            "programsNotCompared": broken, "outcomes": totals},
        "programs": programs,
    }


# --- Protocols

def word(v, enums):
    """A value as one word of the contract's storage."""
    (kind, x), = v.items()
    if kind == "UInt":
        return int(x)
    if kind == "Bool":
        return int(x)
    if kind == "Address":
        return int(x, 16)
    if kind == "Data" and x["payload"] is None:
        for names in enums:
            if x["constructor"] in names:
                return names.index(x["constructor"])
    raise F.Broken("no word for " + json.dumps(v))


class Stored:
    """Which word of what the contract stores is each variable of the program?
    reachc decides, and does not say. A word is a variable's if it has been
    equal to it after every call. If a variable has none, the contract does not
    store what the interpreter says. Two that were always equal share words."""

    def __init__(self, sol):
        with open(sol) as f:
            self.enums = [m.group(1).replace(" ", "").split(",") for m in re.finditer(r"enum \w+ \{([^}]*)\}", f.read())]
        self.places, self.steps = {}, 0

    def see(self, after, state):
        """The variables that lose their last place with this step."""
        raw = bytes.fromhex(state[2:])
        words = [int.from_bytes(raw[i:i + 32], "big") for i in range(0, len(raw), 32)]
        lost = []
        self.steps += 1
        for name, v in after.items():
            w, old = word(v, self.enums), self.places.get(name, set(range(len(words))))
            new = {i for i in old if i < len(words) and words[i] == w}
            if old and not new:
                lost.append(name)
            self.places[name] = new
        return lost


def one_protocol(name, seeds, out, compiled=None, harness=None):
    """All the sequences of one contract."""
    source = os.path.join(ROOT, PROTOCOLS[name])
    r = {"program": PROTOCOLS[name], "sourceSha256": sha256(source), "sequences": 0, "calls": 0, "accepted": 0, "refusedBecause": {},
         "model": {}, "evm": {}, "variables": {}, "findings": []}
    with tempfile.TemporaryDirectory() as tmp:
        p = D.Program(name, source, tmp, compiled)
        p.compile(["--no-smt-cache"])
        r["claimsProved"], r["soliditySha256"] = p.theorems, sha256(p.sol)
        given = []
        for seed in seeds:
            head, body = F.traces(["generate", str(seed), str(SEQUENCES), str(CALLS), source], ok=(0, 5))
            given += [dict(t, number=seed * 1000 + t["number"]) for t in body if t["steps"]]
        p.header = head
        for t in given:
            t["steps"] = F.refusing(t["steps"], D.addresses(head))
        # The model starts after the deployment, so if that is refused, it is
        # compared only between the interpreter and the contract.
        deployed = [t for t in given if t["steps"][0]["status"] == "accepted"]
        r["deploymentsRefused"] = len(given) - len(deployed)
        fixture = os.path.join(tmp, name + ".jsonl")
        with open(fixture, "w") as f:
            f.write(json.dumps(F.header("protocol", PROTOCOLS[name], accounts=sorted(head["accounts"].values()))) + "\n")
            for t in deployed:
                f.write(json.dumps({"case": t["number"], "steps": [
                    F.step(head["accounts"], s) for s in t["steps"]]}) + "\n")
        r["model"], bad = model(fixture)
        wrong = {}
        for x in bad:
            r["findings"].append({"where": "model", "outcome": next(o for o in r["model"] if o != AGREES), "what": x})
            m = re.search(r"case (\d+): (.*)", x)
            if m:
                wrong[deployed[int(m.group(1)) - 1]["number"]] = m.group(2)
        # The contract
        # A test for each seed: Foundry runs these at the same time.
        batch = []
        for seed in seeds:
            q = copy.copy(p)
            q.contract = "%s_%d" % (p.contract, seed)
            ts = [t for t in given if t["number"] // 1000 == seed]
            batch.append((q, ts if harness is None else [harness(t) for t in ts]))
        seen = D.forge(os.path.join(tmp, "foundry"), batch)
        stored, outcomes, because = Stored(p.sol), [], collections.Counter()
        with open(os.path.join(out, "sequences.jsonl"), "a") as f:
            for t in given:
                got = seen.get(("%s_%d" % (p.contract, t["number"] // 1000), t["number"]))
                differs = D.compare(p, t, got)
                if differs:
                    why = "%s: %s: the interpreter says %s, and the contract %s" % (differs["call"], differs["differs"], differs["interpreter"], differs["contract"])
                else:
                    why = None
                    for s, g in zip(t["steps"], got):
                        if g["accepted"] and not g["terminated"]:
                            lost = stored.see(s["after"]["values"], g["state"])
                            if lost and not why:
                                why = "%s: no word of the contract's state has always been %s" % (s["text"], ", ".join(lost))
                outcomes.append(DISAGREES if why else AGREES)
                if why:
                    r["findings"].append({"where": "evm", "outcome": DISAGREES, "sequence": t["number"], "what": why})
                for s in t["steps"][1:]:
                    r["calls"] += 1
                    r["accepted"] += s["status"] == "accepted"
                    if s["status"] == "rejected":
                        because[s["category"]] += 1
                f.write(json.dumps(record(name, t, got, wrong.get(t["number"]), why)) + "\n")
        r["sequences"], r["evm"], r["refusedBecause"] = len(given), tally(outcomes), dict(because)
        r["variables"] = {v: sorted(w) for v, w in sorted(stored.places.items())}
        r["statesCompared"] = stored.steps
        if not r["variables"] or sum(map(len, r["variables"].values())) != len(set().union(*r["variables"].values())):
            r["findings"].append({"where": "evm", "outcome": BROKEN, "what": "two variables cannot be told apart in the contract's state"})
    return r


def record(name, t, got, model_says, contract_says):
    """One sequence, with what each implementation did."""
    first, steps = t["steps"][0], []
    for s, g in zip(t["steps"], got or []):
        steps.append({
            "call": s["text"], "caller": s["caller"], "payment": s["payment"], "block": s["time"], "refuses": s.get("refuses"),
            "expected": {"status": s["status"], "category": s.get("category"), "state": s["after"]["values"], "terminated": s["after"]["terminated"],
                         "transfers": [[x["to"], x["amount"]] for x in s.get("transfers") or []], "held": s["evm"]["held"]},
            # A deployment that is refused leaves no contract to look at.
            "contract": {k: g.get(k) for k in ("accepted", "returned", "balances", "held", "terminated", "at", "state")}})
    return {"program": name, "sequence": t["number"], "initial": first["after"]["values"], "steps": steps,
            "final": t["steps"][-1]["after"], "modelDiffers": model_says, "contractDiffers": contract_says}


def protocol(first, count, out):
    with contextlib.suppress(OSError):
        os.remove(os.path.join(out, "sequences.jsonl"))
    found = {}
    for name in PROTOCOLS:
        try:
            found[name] = one_protocol(name, range(first, first + count), out)
        except (F.Broken, D.Stop, OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError) as e:
            found[name] = {"program": PROTOCOLS[name], "sequences": 0, "calls": 0, "accepted": 0, "refusedBecause": {}, "model": {}, "evm": {},
                           "findings": [{"where": "run", "outcome": BROKEN, "what": str(e)[-900:] or repr(e)}]}
    ps = found.values()
    return {
        "design": {"sequencesForASeed": SEQUENCES, "callsInEach": CALLS},
        "totals": {"sequences": sum(p["sequences"] for p in ps), "deploymentsRefused": sum(p.get("deploymentsRefused", 0) for p in ps),
                   "claimsProved": sum(p.get("claimsProved", 0) for p in ps), "calls": sum(p["calls"] for p in ps), "accepted": sum(p["accepted"] for p in ps),
                   "refusedBecause": dict(sum((collections.Counter(p["refusedBecause"]) for p in ps), collections.Counter())),
                   "outcomes": {w: dict(sum((collections.Counter(p[w]) for p in ps), collections.Counter())) for w in ("model", "evm")}},
        "programs": found,
    }


# --- Results

def exit_code(findings):
    states = {f["outcome"] for f in findings if not f.get("known")}
    return 1 if DISAGREES in states else 3 if states - {EXPECTED} else 0


def write(kind, r, first, count, out, seconds):
    ps = r["programs"].values() if isinstance(r["programs"], dict) else r["programs"]
    findings = [dict(f, program="%s-%s" % (p["kind"], p["seed"]) if "kind" in p else p["program"]) for p in ps for f in p["findings"]]
    known = {f["known"]: KNOWN[f["known"]] for f in findings if f.get("known")}
    r = {"format": "verum-correspondence/1", "experiment": kind, "seeds": list(range(first, first + count)), "environment": environment(),
         "seconds": round(seconds), "exitCode": exit_code(findings), "known": known, **r}
    with open(os.path.join(out, kind + ".json"), "w") as f:
        json.dump(r, f, indent=1, sort_keys=True)
        f.write("\n")
    print(json.dumps(r["totals"], indent=1))
    for f in findings:
        print("%s%s: %s: %s %s" % (f["outcome"], " (known)" if f.get("known") else "", f["program"], f.get("function") or f.get("sequence") or "", f["what"]))
    print("report: " + os.path.join(out, kind + ".json"))
    return r["exitCode"]


# --- Checks of this check

SOLVER = """#!/bin/sh
while read -r line; do
  case "$line" in
    *check-sat*) echo unknown ;;
    *:reason-unknown*) echo '(:reason-unknown "%s")' ;;
    *:version*) echo '(:version "4.12.5")' ;;
    *exit*) echo success; exit 0 ;;
    *) echo success ;;
  esac
done
"""


def self_test(out):
    """Is each outcome given to what it is for?"""
    bad = []

    def expect(what, got, want):
        ok = got == want
        print("%s %s: %s" % ("ok  " if ok else "FAIL", what, got if ok else "%r, and not %r" % (got, want)))
        if not ok:
            bad.append(what)

    def program(*bodies, top=""):
        return verum_functions.program([], [top] if top else [], [("t%d" % i, "UInt") for i in range(len(bodies))],
                                       ["on api Ops.t%d(a, b) %s; next () }" % (i, b) for i, b in enumerate(bodies)])

    def outcomes(kind, text, where, compiled=None):
        r = one_program(0, kind, out, text, compiled)
        return r[where] if r["findings"] == [] or r["findings"][0]["where"] != "run" else {BROKEN: 1}, r

    @contextlib.contextmanager
    def path_with(name, text):
        with tempfile.TemporaryDirectory() as d:
            with open(os.path.join(d, name), "w") as f:
                f.write(text)
            os.chmod(os.path.join(d, name), 0o755)
            old = os.environ["PATH"]
            os.environ["PATH"] = d + os.pathsep + old
            try:
                yield
            finally:
                os.environ["PATH"] = old

    n = len(WORDS) ** 2
    good = program("checking { check(b <= a) } as k { k(a - b)", "checking { check(b > 0) } as k { k(a / b)")
    got, r = outcomes("guarded", good, "evm")
    expect("two right functions, on the contract", got, {AGREES: 2 * n})
    expect("  in the model", r["model"], {AGREES: 2 * n})
    expect("  by the verifier", r["verifier"], {AGREES: 2})
    got, r = outcomes("guarded", good, "evm", good.replace("b <= a", "b < a"))
    expect("a contract with `<` for `<=`: calls that differ", got, {AGREES: 2 * n - len(WORDS), DISAGREES: len(WORDS)})
    expect("  exit code", exit_code(r["findings"]), 1)
    got, _ = outcomes("guarded", good, "evm", good.replace("a / b", "a % b"))
    expect("a contract with `%` for `/` differs", DISAGREES in got, True)
    one_wrong = program("checking { check(b <= a) } as k { k(a - b)", "as k { k(a - b)")
    got, r = outcomes("guarded", one_wrong, "evm")
    expect("a function that is refused is not run", got, {AGREES: n})
    expect("  and is", r["verifier"], {UNEXPECTED: 1, AGREES: 1})
    dead = program("checking { check(3 <= 1) } as k { k(1 - 3)", "as k { k(a)")
    got, r = outcomes("guarded", dead, "verifier")
    expect("a constant that is no UInt, in code that never runs", got, {UNEXPECTED: 1, AGREES: 1})
    expect("  is known, so the exit code is", exit_code(r["findings"]), 0)
    got, r = outcomes("claims", dead, "verifier")
    expect("  and so it is where claims are judged", (got, exit_code(r["findings"])), ({UNEXPECTED: 1, AGREES: 1}, 0))
    truth = program("checking { check(3 <= 1) } as k { k(1 - 3 <= a)").replace("-> UInt", "-> Bool")
    got, r = outcomes("guarded", truth, "verifier")
    expect("  and where the function gives a Bool", (got, exit_code(r["findings"])), ({UNEXPECTED: 1}, 0))
    shared = program("checking { check(3 <= 1) } as k { k(h(b))", "as k { k(a)", top="fn h(x: UInt) -> UInt = if x == x { 1 - 3 } else { x }")
    got, r = outcomes("guarded", shared, "verifier")
    expect("  and where the constant is in a function that it calls", (got, r["evm"], exit_code(r["findings"])), ({UNEXPECTED: 1, AGREES: 1}, {AGREES: n}, 0))
    # 1000 is not among the numbers that are tried.
    rare = program("checking { check(a == 1_000); check(3 <= 1 or a == 1_000) } as k { k(if a == 5 { 1 - 3 } else { a })")
    got, r = outcomes("guarded", rare, "verifier")
    expect("  but not for a function that can be called", (got, exit_code(r["findings"])), ({UNEXPECTED: 1}, 3))

    got, _ = outcomes("claims", program("as k { k(a - b)", "as k { k(a % 7)"), "verifier")
    expect("a claim that is false, and none", got, {EXPECTED: 1, AGREES: 1})
    # Only 1000 and 1001 fail, and they are not among the numbers that are tried.
    got, _ = outcomes("claims", program("as k { k(if a == 1_000 { 7 - b % 10 } else { 0 })"), "verifier")
    expect("a claim that only the solver knows to be false", got, {EXPECTED: 1})
    fails_too = "fn h(x: UInt, y: UInt) -> UInt = x - y"
    got, _ = outcomes("claims", program("as k { k(h(a, b))", "as k { k(a - b)", top=fails_too), "verifier",
                      program("as k { k(h(a, b))", "as k { k(a)", top=fails_too))
    expect("  also if a function that others call fails in the same way", got, {EXPECTED: 1, DISAGREES: 1})
    expect("the solver gives up on what is seen to fail", judge("", "", {"underflow"}, {"underflow": ({"timeout"}, [])})[0], TIMEOUT)
    got, r = outcomes("claims", program("as k { k(a - b)"), "verifier", program("as k { k(a)"))
    expect("a false claim that the verifier does not see", got, {DISAGREES: 1})
    expect("  exit code", exit_code(r["findings"]), 1)
    refinement = program("as k { k(r(a))", top="fn r(x: { n: UInt | n >= 0 }) -> UInt = x")
    got, r = outcomes("claims", refinement, "model")
    expect("a refinement, in the model", got, {UNSUPPORTED: n})
    for reason, want in (("(incomplete (theory arithmetic))", UNKNOWN), ("canceled", TIMEOUT)):
        with path_with("z3", SOLVER % reason):
            got, r = outcomes("guarded", program("checking { check(b <= a) } as k { k(a - b)"), "verifier")
        expect("a solver that says " + reason, got, {want: 1})
        expect("  calls on a contract, and exit code", (r["evm"], exit_code(r["findings"])), ({}, 3))
    with path_with("forge", "#!/bin/sh\nexit 1\n"):
        got, r = outcomes("guarded", good, "evm")
    expect("forge fails", (got, exit_code(r["findings"])), ({BROKEN: 1}, 3))

    # Protocols
    def whole(name, **kw):
        r = one_protocol(name, [1], out, **kw)
        return sorted(r["model"]), sorted(r["evm"]), exit_code(r["findings"])

    def edited(name, old, new):
        path = os.path.join(out, "edited", new.split()[0].strip("(") + "-" + name, "index.verum")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(os.path.join(ROOT, PROTOCOLS[name])) as f:
            text = f.read()
        assert text.count(old) == 1, old
        with open(path, "w") as f:
            f.write(text.replace(old, new))
        return path

    both = ([AGREES], [AGREES], 0)
    wrong = ([AGREES], [AGREES, DISAGREES], 1)
    expect("the coordination example", whole("coordination"), both)
    expect("nobody refuses on the contract", whole("coordination", harness=lambda t: dict(t, steps=[
        {k: v for k, v in s.items() if k != "refuses"} for s in t["steps"]])), wrong)
    # What the contract holds and pays is right, and only its state is not.
    state = edited("coordination", "let one1 = one or this == first", "let one1 = one or this == first or one")
    expect("the same program in other words", whole("coordination", compiled=state), both)
    state = edited("coordination", "next (Executed, one, two)", "next (Cancelled, one, two)")
    expect("an execution that refunds", whole("coordination", compiled=state), wrong)
    state = edited("coordination", "next (if one1 and two1 { Ready } else { Proposed }, one1, two1)", "next (if one1 and two1 { Ready } else { Proposed }, one1 and two1, two1 or one1)")
    expect("a worker's acceptance that is stored wrongly", whole("coordination", compiled=state)[1:], (sorted([AGREES, DISAGREES]), 1))
    return 1 if bad else 0


def main():
    args = sys.argv[1:]
    alone = args == ["--self-test"]
    if not alone and (len(args) != 4 or args[0] not in ("functions", "protocol") or not args[1].isdigit() or not args[2].isdigit() or args[2] == "0"):
        print(__doc__, file=sys.stderr)
        return 2
    os.environ["REACHC"], os.environ["INTERP"] = tool("REACHC", "reachc"), tool("INTERP", "verum-interp")
    missing = [t for t in (os.environ["REACHC"], os.environ["INTERP"], "z3", "solc", "forge", "lake") if not shutil.which(t)]
    if missing:
        print("not installed, so nothing can be compared: " + ", ".join(missing), file=sys.stderr)
        return 3
    r = subprocess.run(["lake", "build", "verum-fixtures"], cwd=LEAN, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    if r.returncode != 0:
        print("the Lean model does not build:\n" + r.stdout[-2000:], file=sys.stderr)
        return 3
    if alone:
        with tempfile.TemporaryDirectory() as out:
            os.makedirs(os.path.join(out, "findings"))
            return self_test(out)
    kind, first, count, out = args[0], int(args[1]), int(args[2]), os.path.abspath(args[3])
    os.makedirs(os.path.join(out, "findings"), exist_ok=True)
    began = time.time()
    r = functions(first, count, out, int(os.environ.get("JOBS", "6"))) if kind == "functions" else protocol(first, count, out)
    return write(kind, r, first, count, out, time.time() - began)


if __name__ == "__main__":
    sys.exit(main())
