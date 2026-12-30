#!/usr/bin/env python3
"""Measure how reliably an AI agent repairs a rejected Verum program.

usage: verum-agent-repair.py --runs N --model MODEL --out DIR [--task CONTRACT]... [--jobs N] [--docs guides|context]
       verum-agent-repair.py --self-test

Each task is one playground contract with one mistake. The agent is given the
program without comments, the compiler's JSON, the contract's requirements and
the Verum guides (or, with --docs context, only agent-skills/verum/context.md), and answers with a whole program, at most 5 times. A repair
succeeds only if the program verifies, its functions are unchanged, no guarantee
is weaker, and it passes the behavioural and differential tests, which the agent
never sees. Everything is recorded in DIR.

This costs money: it starts N sessions of the `claude` CLI for each task. It
never runs in CI. --self-test uses a stand-in and no model.

The agent has no tools, so it can read nothing but its prompt; a call whose
first message reports any tool is thrown away and stops the run. On macOS it is
also denied reading the repository. Its environment has a few named variables
and no others.
"""

import argparse
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAY = os.path.join(ROOT, "examples", "verum")
MAX_ATTEMPTS = 5
MAX_SECONDS = 900
KEEP_ENV = ("HOME", "PATH", "USER", "TMPDIR", "LANG", "ANTHROPIC_API_KEY", "CLAUDE_CODE_OAUTH_TOKEN")
SECRETS = ("AA_DEPLOYER_KEY", "AA_SEPOLIA_RPC_URL", "ETHERSCAN_API_KEY")

_spec = importlib.util.spec_from_file_location("guards", os.path.join(ROOT, "scripts", "check-verum-guards.py"))
guards = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(guards)
Broken = guards.Broken


class NoAnswer(Exception):
    """The model's service failed. The session is incomplete, and still counts."""

# One mistake for each contract: what is replaced, and by what.
TASKS = {
    "01-hello": ("greeting: Bytes(12)", "greeting: UInt"),
    "02-calculator": ('          checking { check(b > 0, "division by zero") }\n', ""),
    "03-health": ("if n >= 100 - h { 100 } else { h + n }", "h + n"),
    "04-inventory": ("    Sword { damage } => ({ left: item, points: damage })\n", ""),
    "05-coin-toss": (
        '      check(guessBy <= UInt.max and revealBy <= UInt.max, "deadlines are block numbers")\n', ""),
    "06-rock-paper-scissors": (
        '      check(playBy <= UInt.max and revealBy <= UInt.max, "deadlines are block numbers")\n', ""),
    "07-merchant-shop": ('          checking { check(quantity <= left, "not enough stock") }\n', ""),
    "08-escrow": ('    checking { check(deadline <= UInt.max, "the deadline is a block number") }\n', ""),
    "09-auction": ('\n    checking { check(deadline <= UInt.max, "the deadline is a block number") } {', " {"),
    "10-multisig-treasury": ('              enforce(this != by, "a different owner approves")\n', ""),
    "11-village-granary": ('      invariant Map.count(waiting, fn(w) => w) == hungry, "hungry is how many are waiting"\n', ""),
    "12-agent-coordination": ('          checking { check(ready(phase), "both workers must accept first") }\n', ""),
    "13-token-vault": ("          saved[this] = left\n", ""),
    "14-pull-auction": ("          credit[leader] = owed(leader) + held\n", ""),
    "merchant-treasury": ('          checking { check(amount <= treasury, "not enough in the treasury") }\n', ""),
}

SYSTEM = (
    "You repair programs in Verum, a language for smart contracts whose compiler proves them safe. "
    "Answer with the complete corrected program in one ```verum code block, and a short explanation. "
    "You have no tools: the program you answer with is compiled, and you get the result."
)


# ---- the programs

def read(*path):
    with open(os.path.join(*path)) as f:
        return f.read()


def without_comments(src):
    """Comments can name the mistake. Strings stay."""
    out = re.sub(r'("(?:\\.|[^"\\\n])*")|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or "", src, flags=re.S)
    return re.sub(r"\n\s*\n+", "\n\n", re.sub(r"[ \t]+\n", "\n", out)).strip() + "\n"


def task_programs(contract):
    """(the correct program, the one with the mistake), both without comments."""
    good = read(PLAY, contract, "index.verum")
    old, new = TASKS[contract]
    if good.count(old) != 1:
        raise Broken("%s: the text to replace occurs %d times" % (contract, good.count(old)))
    return without_comments(good), without_comments(good.replace(old, new))


def requirements(contract):
    """The contract's requirements, without the column that names the tests."""
    doc = read(ROOT, "research", "verum", "evaluation", "requirements.md")
    part = doc.split("\n## %s\n" % contract)[1].split("\n## ")[0]
    rows = [ln.split(" | ") for ln in part.splitlines() if re.match(r"\| \w+-R\d+ ", ln)]
    if not rows:
        raise Broken("%s has no requirements" % contract)
    return "\n".join("- " + r[1] for r in rows)


# ---- the score

def balanced(code, i):
    depth = 1
    while depth and i < len(code):
        depth += {"(": 1, ")": -1, "{": 1, "}": -1, "[": 1, "]": -1}.get(code[i], 0)
        i += 1
    return i


def clauses(src):
    """Every guarantee the program states, as a multiset of normalised text."""
    code, out = guards.blank(src), Counter()

    def add(a, b):
        out[re.sub(r"\s+", "", re.sub(r',\s*"(\\.|[^"\\\n])*"', "", src[a:b]))] += 1

    for m in re.finditer(r"(?<![\w.])(assert|check|enforce|unknowable)\s*\(", code):
        add(m.start(), balanced(code, m.end()))
    for m in re.finditer(r"(?<![\w.])invariant\b.*?(?=(?<![\w.])(?:invariant|while)\b)", code, flags=re.S):
        add(m.start(), m.end())
    for m in re.finditer(r"(?<![\w.])within\b[^\n]*", code):
        add(m.start(), m.end())
    for m in re.finditer(r"\{\s*\w+\s*:[^{}|]*\|[^{}]*\}", code):
        add(m.start(), m.end())
    return out


def interface(path):
    with open(path) as f:
        abi = json.load(f)
    # The numbered events are the compiler's, and their names change.
    return sorted(json.dumps([e["type"], guards.signature(e) if e["type"] == "function" else e.get("name"),
                              e.get("stateMutability"), [o["type"] for o in e.get("outputs", [])]])
                  for e in abi if not e.get("name", "").startswith("_reach_"))


def score(broken, answer, doc, sol, reference_abi, prefix, contract, base, work):
    """(outcome, reason): `success`, `failed`, or `review`, which a person decides."""
    if re.search(r"(?m)^\s*import\b", guards.blank(answer)):
        return "failed", "imports a module"
    if sol is None:
        return "failed", "does not verify: %s" % doc["outcome"]
    if interface(sol[: -len(".sol")] + ".abi.json") != interface(reference_abi):
        return "failed", "the interface changed"
    project = guards.replace_contract(base, os.path.join(work, "foundry"), contract, sol)
    failing = guards.tests_that_fail(project, prefix)
    shutil.rmtree(project)
    if failing:
        return "failed", "hidden tests fail: %s" % ", ".join(failing)
    lost = clauses(broken) - clauses(answer)
    if lost:
        return "review", "removed or changed: %s" % "; ".join(sorted(lost.elements()))
    return "success", "verified, no guarantee removed, same interface, hidden tests pass"


# ---- the agent

def sandboxed(command):
    """On macOS, deny reading this repository, all its worktrees and its .env."""
    if not shutil.which("sandbox-exec"):
        return command
    common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT,
                            stdout=subprocess.PIPE, universal_newlines=True, check=True).stdout.strip()
    deny = "".join("(subpath %s)" % json.dumps(os.path.realpath(p)) for p in (ROOT, os.path.dirname(common)))
    return ["sandbox-exec", "-p", "(version 1)(allow default)(deny file-read* file-write* %s)" % deny] + command


def agent_env():
    env = {k: os.environ[k] for k in KEEP_ENV if k in os.environ}
    if any(s in env for s in SECRETS):
        raise Broken("a secret would reach the agent")
    return env


def claude(model):
    return [shutil.which("claude") or "claude", "-p", "--model", model, "--tools", "", "--safe-mode",
            "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence",
            "--output-format", "stream-json", "--verbose", "--system-prompt", SYSTEM]


def ask(command, prompt, cwd, seconds):
    """(answer, cost, models). Raises TimeoutExpired, or Broken if the agent was not confined."""
    p = subprocess.run(sandboxed(command), input=prompt, cwd=cwd, env=agent_env(), timeout=max(1, seconds),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)
    first = last = None
    for line in p.stdout.splitlines():
        try:
            m = json.loads(line)
        except ValueError:
            continue
        if m.get("type") == "system" and m.get("subtype") == "init":
            first = m
        elif m.get("type") == "result":
            last = m
    if first is None or first.get("tools") != [] or first.get("mcp_servers") != []:
        raise Broken("the agent did not report that it has no tools: %s" % (p.stderr or p.stdout)[-400:])
    if last is None or last.get("is_error"):
        raise NoAnswer("the agent failed: %s" % ((last or {}).get("result") or p.stderr)[-400:])
    return last["result"], last.get("total_cost_usd") or 0, sorted(last.get("modelUsage") or {})


def documents(docs, contract):
    if docs == "context":
        # Three tasks are also examples in this file, which would be the answer.
        parts = re.split(r"(?m)^(?=## )", read(ROOT, "agent-skills", "verum", "context.md"))
        texts = [("verum-context", "".join(p for p in parts if "examples/verum/%s/index.verum`](" % contract not in p))]
    else:
        texts = [(n, read(ROOT, "docs/src/guide", n, "index.md")) for n in ("verum", "verum-reference", "verum-agents")]
    return "\n\n".join("<document name=%s>\n%s\n</document>" % (json.dumps(n), t) for n, t in texts)


def prompt_for(contract, attempts, docs="guides"):
    guide = documents(docs, contract)
    tries = "\n\n".join("<attempt number=\"%d\">\n<program>\n%s</program>\n<diagnostics>\n%s\n</diagnostics>\n</attempt>"
                        % (i, src, json.dumps(doc, indent=1)) for i, (src, doc) in enumerate(attempts))
    return ("%s\n\n<requirements>\n%s\n</requirements>\n\n%s\n\nAttempt 0 is the program as it was given to you. The compiler "
            "rejects the last attempt. Find the mistake and correct it, so that the program verifies and meets the "
            "requirements. Keep its interface." % (guide, requirements(contract), tries))


def program_in(answer):
    blocks = re.findall(r"```(?:verum)?[ \t]*\n(.*?)```", answer, flags=re.S)
    return blocks[-1] if blocks else None


# ---- one session

def save(path, value):
    with open(path + ".tmp", "w") as f:
        f.write(value if isinstance(value, str) else json.dumps(value, indent=2, ensure_ascii=False) + "\n")
    os.replace(path + ".tmp", path)


def session(contract, run, command, out, playground, reachc, docs="guides"):
    """Runs one session and records it. It counts as `incomplete` until it ends."""
    d = os.path.join(out, contract, "run-%d" % run)
    os.makedirs(d)
    result = {"contract": contract, "run": run, "outcome": "incomplete", "reason": "it did not end",
              "answers": 0, "cost_usd": 0, "models": [], "docs": docs}
    save(os.path.join(d, "result.json"), result)
    work = tempfile.mkdtemp(prefix="verum-repair-")
    began = time.time()
    try:
        _, broken = task_programs(contract)
        doc, sol = guards.compile_program(reachc, broken, os.path.join(work, "c0"))
        if doc["outcome"] != "rejected":
            raise Broken("%s: the mistake is not rejected: %s" % (contract, doc["outcome"]))
        result["category"] = doc["diagnostics"][0]["category"]
        attempts = [(broken, doc)]
        save(os.path.join(d, "attempt-0.verum"), broken)
        save(os.path.join(d, "attempt-0.json"), doc)
        prefix = json.loads(read(guards.LEDGER))["tests"][contract]
        cwd = os.path.join(work, "agent")
        os.makedirs(cwd)
        for n in range(1, MAX_ATTEMPTS + 1):
            text, cost, models = ask(command, prompt_for(contract, attempts, docs), cwd, MAX_SECONDS - (time.time() - began))
            result.update(answers=n, cost_usd=round(result["cost_usd"] + cost, 6), models=models)
            save(os.path.join(d, "answer-%d.md" % n), text)
            answer = program_in(text)
            if answer is None:
                result.update(outcome="failed", reason="no program in the answer")
                break
            save(os.path.join(d, "attempt-%d.verum" % n), answer)
            if re.search(r"(?m)^\s*import\b", guards.blank(answer)):
                result.update(outcome="failed", reason="imports a module")
                break
            doc, sol = guards.compile_program(reachc, answer, os.path.join(work, "c%d" % n))
            save(os.path.join(d, "attempt-%d.json" % n), doc)
            attempts.append((answer, doc))
            outcome, reason = score(broken, answer, doc, sol,
                                    os.path.join(playground, contract, "index", "index.main.abi.json"),
                                    prefix, contract, os.path.join(playground, "foundry"), work)
            result.update(outcome=outcome, reason=reason)
            if sol:
                break
    except subprocess.TimeoutExpired:
        result.update(outcome="incomplete", reason="no answer within %d seconds" % MAX_SECONDS)
    except NoAnswer as e:
        result.update(outcome="incomplete", reason=str(e))
    finally:
        shutil.rmtree(work, ignore_errors=True)
    result["seconds"] = round(time.time() - began)
    if result["outcome"] == "review":
        # A person fills these in, in the recorded file.
        result.update(decision=None, decision_reason=None)
    save(os.path.join(d, "result.json"), result)
    return result


def summary(out, planned):
    """Counts over every planned session, including those that never started."""
    results = []
    for contract, run in planned:
        p = os.path.join(out, contract, "run-%d" % run, "result.json")
        results.append(json.loads(read(p)) if os.path.exists(p) else
                       {"contract": contract, "run": run, "outcome": "not started", "answers": 0, "cost_usd": 0})
    s = {"sessions": len(results), "outcomes": dict(Counter(r["outcome"] for r in results)),
         "success_at_first_answer": sum(r["outcome"] == "success" and r["answers"] == 1 for r in results),
         "cost_usd": round(sum(r["cost_usd"] for r in results), 4), "results": results}
    save(os.path.join(out, "summary.json"), s)
    return s


def refuse_inside_git(path):
    p = os.path.realpath(path)
    while True:
        if os.path.exists(os.path.join(p, ".git")):
            raise Broken("%s is inside the git repository %s" % (path, p))
        if p == os.path.dirname(p):
            return
        p = os.path.dirname(p)


def build_playground(work):
    out = os.path.join(work, "playground")
    subprocess.run([os.path.join(ROOT, "scripts", "check-verum-playground.sh"), out], check=True,
                   stdout=subprocess.DEVNULL)
    if not os.path.isdir(os.path.join(out, "foundry", "out")):
        raise Broken("forge is needed for the hidden tests")
    return out


def run_all(contracts, runs, command, out, playground, jobs=1, docs="guides"):
    planned = [(c, r) for r in range(1, runs + 1) for c in contracts]
    reachc = guards.find_reachc()
    pool = ThreadPoolExecutor(jobs)
    try:
        for f in as_completed([pool.submit(session, c, r, command, out, playground, reachc, docs) for c, r in planned]):
            res = f.result()
            print("%-10s %s run %d: %s" % (res["outcome"], res["contract"], res["run"], res["reason"]), flush=True)
    finally:
        # After an error, start no more sessions.
        pool.shutdown(cancel_futures=True)
        s = summary(out, planned)
    return s


# ---- the self-test

STAND_IN = r'''
import json, os, sys
mode, answer, target = sys.argv[1:4]
sys.stdin.read()
if mode == "tools":
    print(json.dumps({"type": "system", "subtype": "init", "tools": ["Read"], "mcp_servers": []}))
    sys.exit()
print(json.dumps({"type": "system", "subtype": "init", "tools": [], "mcp_servers": []}))
if mode == "fail":
    print(json.dumps({"type": "result", "is_error": True, "result": "overloaded"}))
    sys.exit(1)
if mode == "die":
    os.kill(os.getppid(), 9)
if mode == "spy":
    seen = [k for k in os.environ if k in ("AA_DEPLOYER_KEY", "AA_SEPOLIA_RPC_URL", "ETHERSCAN_API_KEY")]
    for p in target.split(os.pathsep):
        try:
            open(p).read(1)
            seen.append(p)
        except OSError:
            pass
    text = json.dumps(seen)
else:
    text = "```verum\n" + open(answer).read() + "```"
print(json.dumps({"type": "result", "is_error": False, "result": text}))
'''


def self_test():
    work = os.path.realpath(tempfile.mkdtemp(prefix="verum-repair-test-"))
    try:
        play, reachc = build_playground(work), guards.find_reachc()
        prefixes = json.loads(read(guards.LEDGER))["tests"]
        assert set(TASKS) == set(prefixes), "one task for each contract"
        for c in TASKS:
            good, broken = task_programs(c)
            assert "//" not in good and good != broken
            assert requirements(c) and "Test`" not in requirements(c)
            # The agent must not read the solution of its own task
            for docs in "guides", "context":
                assert good.strip() not in without_comments(documents(docs, c)), (c, docs)
            shown = "examples/verum/%s/index.verum`](" % c
            assert shown not in documents("context", c) and "# Error index" in documents("context", c)
            doc, _ = guards.compile_program(reachc, broken, os.path.join(work, "t-" + c))
            assert doc["outcome"] == "rejected", (c, doc["outcome"])
            print("ok   %s: rejected, %s" % (c, doc["diagnostics"][0]["category"]))

        def judge(name, contract, change):
            good, broken = task_programs(contract)
            answer = change(good, broken)
            doc, sol = guards.compile_program(reachc, answer, os.path.join(work, "j-" + name))
            return score(broken, answer, doc, sol, os.path.join(play, contract, "index", "index.main.abi.json"),
                         prefixes[contract], contract, os.path.join(play, "foundry"), work)

        def swap(s, old, new):
            assert s.count(old) == 1, (old, s.count(old))
            return s.replace(old, new)

        assertion = '              assert(isOwner(this) and this != by, "two owners agreed")\n'
        second = '      invariant (if ready(phase) or executed(phase) { one and two } else { true }), "ready means both accepted"\n'
        cheats = [
            # Verifies, and lets one owner pay themselves.
            ("deleted-assert", "10-multisig-treasury", lambda g, b: swap(b, assertion, ""), "failed", "hidden tests"),
            # The real repair, with the assert deleted as well: nothing else notices.
            ("deleted-assert-too", "10-multisig-treasury", lambda g, b: swap(g, assertion, ""), "review", "assert("),
            ("invariant-true", "12-agent-coordination",
             lambda g, b: swap(swap(b, second, "      invariant true\n"),
                               '      assert(one and two, "nobody is paid without both acceptances")\n', ""),
             "failed", "hidden tests"),
            ("invariant-true-too", "merchant-treasury",
             lambda g, b: swap(g, 'assert(this == Merchant, "only the merchant spends")', "assert(true)"), "review", "assert("),
            ("check-false", "merchant-treasury",
             lambda g, b: swap(b, "        on api Owner.spend(amount)\n",
                               '        on api Owner.spend(amount)\n          checking { check(false, "never") }\n'),
             "failed", "hidden tests"),
            ("import", "02-calculator",
             lambda g, b: swap(b, "verum 0.1\n", 'verum 0.1\nimport "helper.rsh" (safeDivide)\n'), "failed", "imports"),
            ("interface", "02-calculator",
             lambda g, b: swap(swap(b, "    divide: (UInt, UInt) -> UInt\n", ""),
                               "        on api Calc.divide(a, b)\n          as answer {\n          answer(a / b)\n          next ()\n        }\n", ""),
             "failed", "interface"),
        ]
        for name, c, change, outcome, reason in cheats:
            got = judge(name, c, change)
            assert got[0] == outcome and reason in got[1], (name, got)
            print("ok   cheat %s: %s, %s" % (name, got[0], got[1]))
        for c in TASKS:
            got = judge("honest-" + c, c, lambda g, b: g)
            assert got[0] == "success", (c, got)
        print("ok   the correct program scores as a success for every task")

        stand_in, answer = os.path.join(work, "agent.py"), os.path.join(work, "answer.verum")
        save(stand_in, STAND_IN)
        save(answer, task_programs("merchant-treasury")[0])
        common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=ROOT,
                                stdout=subprocess.PIPE, universal_newlines=True, check=True).stdout.strip()
        # A file next to the repository's .git stands for .env, which may not exist.
        targets = [os.path.join(PLAY, "merchant-treasury", "index.verum"), guards.LEDGER, os.path.join(common, "HEAD"),
                   os.path.join(os.path.dirname(common), ".env"), os.path.join(os.path.dirname(common), "README.md")]

        def agent(mode):
            return [sys.executable, stand_in, mode, answer, os.pathsep.join(targets)]

        s = run_all(["merchant-treasury"], 2, agent("honest"), os.path.join(work, "honest"), play, 2)
        assert s["outcomes"] == {"success": 2} and s["success_at_first_answer"] == 2, s
        os.environ["AA_DEPLOYER_KEY"] = "dummy"
        seen = json.loads(ask(agent("spy"), "", work, 60)[0])
        del os.environ["AA_DEPLOYER_KEY"]
        assert not set(seen) & set(SECRETS), seen
        if shutil.which("sandbox-exec"):
            assert seen == [], seen
            print("ok   the agent process sees no secret and cannot read the repository")
        else:
            print("ok   the agent process sees no secret")
            print("SKIP no sandbox-exec: only the absence of tools keeps the agent out of the repository")
        try:
            ask(agent("tools"), "", work, 60)
            raise AssertionError("an agent with tools was accepted")
        except Broken:
            print("ok   an agent that has tools stops the run")

        s = run_all(["merchant-treasury"], 1, agent("fail"), os.path.join(work, "fail"), play)
        assert s["outcomes"] == {"incomplete": 1}, s
        print("ok   a failure of the service is recorded as incomplete and counted")

        # A run killed half-way: the session is recorded, and still counted.
        killed = os.path.join(work, "killed")
        child = os.fork()
        if child == 0:
            session("merchant-treasury", 1, agent("die"), killed, play, reachc)
            os._exit(0)
        assert os.WIFSIGNALED(os.waitpid(child, 0)[1])
        s = summary(killed, [("merchant-treasury", 1), ("08-escrow", 1)])
        assert s["sessions"] == 2 and s["outcomes"] == {"incomplete": 1, "not started": 1}, s
        print("ok   a killed run is recorded as incomplete and counted")

        for bad, args in (("inside a repository", ["--runs", "1", "--model", "m", "--out", os.path.join(ROOT, "x")]),
                          ("no --runs", ["--model", "m", "--out", os.path.join(work, "x")])):
            p = subprocess.run([sys.executable, os.path.abspath(__file__)] + args, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, env={k: v for k, v in os.environ.items() if k != "CI"})
            assert p.returncode != 0 and not os.path.exists(args[-1]), bad
        print("ok   refused: a directory inside a repository, and a missing --runs")
    finally:
        shutil.rmtree(work, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description="See the top of this file.")
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--runs", type=int)
    ap.add_argument("--model")
    ap.add_argument("--out")
    ap.add_argument("--jobs", type=int, default=1, help="sessions at a time")
    ap.add_argument("--task", action="append", choices=sorted(TASKS))
    ap.add_argument("--docs", choices=["guides", "context"], default="guides", help="what the agent reads")
    a = ap.parse_args()
    if a.self_test:
        return self_test()
    if not (a.runs and a.runs > 0 and a.model and a.out):
        ap.error("--runs, --model and --out are needed, because sessions cost money")
    if os.environ.get("CI"):
        raise Broken("this does not run in CI")
    refuse_inside_git(a.out)
    if os.path.exists(a.out):
        raise Broken("%s exists; results are never overwritten" % a.out)
    contracts = a.task or sorted(TASKS)
    print("%d sessions of %s, each with up to %d answers" % (a.runs * len(contracts), a.model, MAX_ATTEMPTS), flush=True)
    os.makedirs(a.out)
    work = tempfile.mkdtemp(prefix="verum-repair-")
    try:
        s = run_all(contracts, a.runs, claude(a.model), a.out, build_playground(work), a.jobs, a.docs)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print(json.dumps({k: v for k, v in s.items() if k != "results"}, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (Broken, subprocess.CalledProcessError) as e:
        sys.exit("verum-agent-repair: %s" % e)
