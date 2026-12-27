#!/usr/bin/env python3
"""verum-hunt: look for bugs in a deployed contract, by comparing it with a
proved Verum model of what it should do.

usage: scripts/verum-hunt.py check HUNT.json
       scripts/verum-hunt.py run   HUNT.json OUT
       scripts/verum-hunt.py --self-test

  check  is the hunt complete, and may it run? Reads the target's code, and
         makes no calls on it
  run    also makes the same random calls on both, on a local fork of the
         chain, and writes OUT/report.json. OUT must be new or empty

A difference is a candidate: the target is wrong, or the model is, and a person
decides which. Finding none is not proof that the target is safe.

Nothing is sent to the chain. Foundry gets the address of a relay in this
process, which passes on only the methods in READS. An adapter is code that
runs on this computer: read one from somebody else before running it.

HUNT.json is described in examples/verum-hunt/README.md. VERUM_HUNT_RPC_URL is
the RPC of the chain. It is a secret, and is not in anything that is written.
SEED (1), SEQUENCES (500) and CALLS (16 in each) override what is run.

Exit codes: 0, no difference was found; 1, a difference; 2, wrong use, or the
hunt is refused; 3, nothing can be concluded.

Uses `reachc` 0.1.16 or later from PATH, or from `stack exec` in hs/. Needs
`z3`, `solc`, `forge` and `cast`.
"""

import argparse
import hashlib
import http.server
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import traceback
import urllib.error
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "examples", "verum-hunt", "Hunt.sol")

NONE = "no-difference-found"
DIFFERENCE = "difference"
WRONG_USE = "wrong-use"
MODEL_REJECTED = "model-rejected"
CANNOT_ATTACH = "cannot-attach"
NOT_COVERED = "not-covered"
INFRASTRUCTURE = "infrastructure"
EXIT = {NONE: 0, DIFFERENCE: 1, WRONG_USE: 2, MODEL_REJECTED: 3, CANNOT_ATTACH: 3, NOT_COVERED: 3, INFRASTRUCTURE: 3}

NOT_PROOF = "This is not proof that the contract is safe."

# Everything that may reach the RPC: what this script and Foundry (1.10.1 and
# 1.11.0) were seen to ask for. None of it can change a chain. Do not add a
# method because its name looks harmless: find out what needs it first.
READS = {
    "eth_chainId",
    "eth_getBalance",
    "eth_getBlockByNumber",
    "eth_getCode",
    "eth_getStorageAt",
    "eth_getTransactionCount",
}

# What Foundry asks for to learn whether the RPC has it, and does without. They
# are not passed on either, but anything else that is refused stops the hunt.
PROBES = {"anvil_nodeInfo", "eth_getAccountInfo"}

# The first compiler without the fault that PR #182 corrected: before it, a
# proof about a program that waits for a time could be false.
OLDEST_COMPILER = (0, 1, 16)
FIXTURE_CHAIN = 31337
EVM_VERSIONS = ("paris", "shanghai", "cancun", "prague", "osaka")

TOML = """[profile.default]
src = "src"
test = "test"
out = "out"
cache_path = "cache"
solc = %s
offline = true
ffi = false
evm_version = "paris"
via_ir = true
optimizer = true
gas_limit = "18446744073709551615"
memory_limit = 1073741824
fs_permissions = [{ access = "read", path = "./out" }, { access = "read-write", path = "./seen" }]
"""


class Stop(Exception):
    """There is no comparison: why, and what a person should read."""

    def __init__(self, status, detail):
        super().__init__(detail)
        self.status, self.detail = status, detail


def refuse(detail):
    raise Stop(WRONG_USE, detail)


# The hunt.


def only_keys(what, given, required, optional=()):
    if not isinstance(given, dict):
        refuse("%s must be an object" % what)
    for k in required:
        if k not in given:
            refuse("%s has no `%s`" % (what, k))
    for k in given:
        if k not in required and k not in optional:
            refuse("%s has an unknown field `%s`" % (what, k))


def no_duplicates(pairs):
    d = dict(pairs)
    if len(d) != len(pairs):
        refuse("a field is given twice: " + ", ".join(sorted({k for k, _ in pairs if [p[0] for p in pairs].count(k) > 1})))
    return d


def is_text(x):
    return isinstance(x, str) and bool(x.strip())


def is_url(x):
    return isinstance(x, str) and re.fullmatch(r"https?://[^\s\"/]+\S*", x) is not None


class Hunt:
    """HUNT.json, if it is complete and allowed. Asks nobody."""

    def __init__(self, path):
        try:
            with open(path, encoding="utf-8") as f:
                h = json.load(f, object_pairs_hook=no_duplicates)
        except (OSError, ValueError) as e:
            refuse("%s cannot be read: %s" % (path, e))
        only_keys("the hunt", h, ("target", "authority", "model", "adapter", "functions"),
                  ("disclosure", "assumptions"))

        t = h["target"]
        only_keys("`target`", t, ("chainId", "address", "block"), ("evmVersion",))
        for k in ("chainId", "block"):
            if type(t[k]) is not int or t[k] < 1:
                refuse("`target.%s` must be a number; a report is about one block, so not `latest`" % k)
        if not isinstance(t["address"], str) or not re.fullmatch(r"0x[0-9a-fA-F]{40}", t["address"]):
            refuse("`target.address` is not an address")
        self.chain, self.block, self.address = t["chainId"], t["block"], t["address"].lower()
        self.evm = t.get("evmVersion", EVM_VERSIONS[-1])
        if self.evm not in EVM_VERSIONS:
            refuse("`target.evmVersion` must be one of " + ", ".join(EVM_VERSIONS))

        a = h["authority"]
        only_keys("`authority`", a, ("kind",), ("url",))
        self.authority, self.authority_url, self.disclosure = a["kind"], a.get("url"), h.get("disclosure")
        if self.authority not in ("fixture", "own", "programme", "historical"):
            refuse("`authority.kind` must be fixture, own, programme or historical")
        if self.authority == "fixture" and self.chain != FIXTURE_CHAIN:
            refuse("a fixture is on chain %d, which is a local one" % FIXTURE_CHAIN)
        if (self.authority in ("programme", "historical") or "url" in a) and not is_url(self.authority_url):
            refuse("`authority.url` must be the page of the %s" % (
                "post-mortem" if self.authority == "historical" else "bug bounty or security policy"))
        if (self.authority in ("own", "programme") or "disclosure" in h) and not is_text(self.disclosure):
            refuse("`disclosure` must say whom to tell about a finding")

        self.functions = h["functions"]
        if not isinstance(self.functions, dict):
            refuse("`functions` must be an object")
        for name, how in self.functions.items():
            if name != "receive" and not re.fullmatch(r"([A-Za-z_$][\w$]*\([\w,()\[\]]*\)|0x[0-9a-f]{8})", name):
                refuse("`%s` is not a signature such as transfer(address,uint256), a selector, or `receive`" % name)
            if isinstance(how, dict):
                only_keys("`functions.%s`" % name, how, ("ignored",))
                if not is_text(how["ignored"]):
                    refuse("`functions.%s` needs a reason to be ignored" % name)
            elif how not in ("compared", "view"):
                refuse("`functions.%s` must be \"compared\", \"view\" or { \"ignored\": \"why\" }" % name)
        if "compared" not in self.functions.values():
            refuse("no function is compared")

        self.assumptions = h.get("assumptions", {})
        if not isinstance(self.assumptions, dict) or not all(map(is_text, self.assumptions.values())):
            refuse("`assumptions` must be an object of texts")

        here = os.path.dirname(os.path.abspath(path))
        for k, end in (("model", ".verum"), ("adapter", ".sol")):
            if not is_text(h[k]) or not h[k].endswith(end):
                refuse("`%s` must be the path of a %s file" % (k, end))
            f = os.path.join(here, h[k])
            if not os.path.isfile(f):
                refuse("`%s` does not exist: %s" % (k, h[k]))
            setattr(self, k, f)

    def may_be_public(self):
        return self.authority in ("fixture", "historical")


def output(hunt, path):
    """Makes OUT, which only its owner can read. A finding about a live
    contract must not be committed by accident, so it is not in a work tree."""
    out = os.path.realpath(path)
    if not hunt.may_be_public():
        d = out
        while True:
            if os.path.lexists(os.path.join(d, ".git")):
                refuse("OUT is in the git work tree %s, where a finding could be published by accident" % d)
            if os.path.dirname(d) == d:
                break
            d = os.path.dirname(d)
    try:
        if os.path.isdir(out) and os.listdir(out):
            refuse("OUT is not empty: " + path)
        os.makedirs(out, mode=0o700, exist_ok=True)
        os.chmod(out, 0o700)
    except OSError as e:
        refuse("OUT cannot be used: %s" % e)
    return out


# The chain.


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Chain:
    """The only way to the RPC, for this script and for Foundry."""

    def __init__(self, url):
        self.url = url
        self.opener = urllib.request.build_opener(NoRedirect)
        self.lock = threading.Lock()
        self.asked, self.refused, self.failed = {}, [], {}

    def redact(self, text):
        """Removes the URL, and each part of it that could be a key."""
        u = urllib.parse.urlsplit(self.url)
        parts = {self.url, u.netloc, u.path.strip("/"), u.query, u.username or "", u.password or ""}
        parts |= set(u.path.split("/")) | {v for _, v in urllib.parse.parse_qsl(u.query)}
        parts |= {urllib.parse.unquote(p) for p in parts}
        for p in sorted(parts, key=len, reverse=True):
            if len(p) >= 6 or p == self.url:
                text = text.replace(p, "<rpc>")
        return text

    def forward(self, body):
        """The answer to a JSON-RPC request or batch. What is sent is written
        anew from what was understood, so that nothing hides in how it was
        written. One method that is not a read refuses the whole batch."""
        batch = isinstance(body, list)
        asks = body if batch else [body]
        bad = [a.get("method") if isinstance(a, dict) else None for a in asks
               if not isinstance(a, dict) or not isinstance(a.get("method"), str) or a["method"] not in READS]
        if bad or not asks:
            with self.lock:
                self.refused += [str(m)[:80] for m in bad]
            answers = [{"jsonrpc": "2.0", "id": a.get("id") if isinstance(a, dict) else None,
                        "error": {"code": -32601, "message": "verum-hunt passes on only reads"}} for a in asks]
            return answers if batch else (answers or [{}])[0]
        clean = [{"jsonrpc": "2.0", "id": a.get("id"), "method": a["method"], "params": a.get("params", [])}
                 for a in asks]
        keys = [json.dumps([a["method"], a["params"]], sort_keys=True) for a in clean]
        try:
            request = urllib.request.Request(self.url, json.dumps(clean if batch else clean[0]).encode(),
                                             {"Content-Type": "application/json", "User-Agent": "verum-hunt"})
            with self.opener.open(request, timeout=60) as r:
                answers = json.loads(r.read().decode("utf-8"))
            if isinstance(answers, list) != batch:
                raise ValueError("not an answer to what was asked")
            for a in answers if batch else [answers]:
                if not isinstance(a, dict) or ("error" in a) == ("result" in a):
                    raise ValueError("not a JSON-RPC answer")
            if batch and sorted(map(str, (a.get("id") for a in answers))) != sorted(str(a["id"]) for a in clean):
                raise ValueError("an answer is missing")
        except (OSError, ValueError, urllib.error.URLError) as e:
            why = self.redact(str(e))
            with self.lock:
                self.failed.update({k: why for k in keys})
            answers = [{"jsonrpc": "2.0", "id": a["id"], "error": {"code": -32000, "message": why}} for a in clean]
            return answers if batch else answers[0]
        by_id = {str(a.get("id")): a for a in answers} if batch else {str(clean[0]["id"]): answers}
        given = []
        with self.lock:
            for a, k in zip(clean, keys):
                r = by_id[str(a["id"])]
                self.asked[a["method"]] = self.asked.get(a["method"], 0) + 1
                if "error" in r:
                    r = {"jsonrpc": "2.0", "id": a["id"],
                         "error": {"code": -32000, "message": self.redact(json.dumps(r["error"]))}}
                    self.failed[k] = r["error"]["message"]
                else:
                    self.failed.pop(k, None)
                given.append(r)
        return given if batch else given[0]

    def ask(self, method, *params):
        r = self.forward({"jsonrpc": "2.0", "id": 1, "method": method, "params": list(params)})
        if "error" in r:
            hint = "; an old block needs an archive node" if len(params) > 1 else ""
            raise Stop(INFRASTRUCTURE, "the RPC failed on %s: %s%s" % (method, r["error"]["message"], hint))
        return r["result"]


class Relay:
    """Serves a Chain on this computer, at an address that nobody can guess."""

    def __init__(self, chain):
        path = "/" + secrets.token_hex(16)

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                if self.path != path:
                    self.send_error(404)
                    return
                try:
                    body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))).decode("utf-8"))
                except (ValueError, UnicodeDecodeError):
                    self.send_error(400)
                    return
                answer = json.dumps(chain.forward(body)).encode()
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(answer)))
                self.end_headers()
                self.wfile.write(answer)

            def log_message(self, *args):
                pass

        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.daemon_threads = True
        self.url = "http://127.0.0.1:%d%s" % (self.server.server_address[1], path)

    def __enter__(self):
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        return self

    def __exit__(self, *args):
        self.server.shutdown()
        self.server.server_close()


# The tools.


class Tools:
    """Runs programs in a private directory, with nothing of the caller's
    environment but PATH: no keys, and no settings of Foundry's."""

    def __init__(self, work):
        self.work = work
        self.home = os.path.join(work, "home")
        os.makedirs(self.home)
        self.at = {}
        for t in ("z3", "solc", "forge", "cast", "reachc"):
            self.at[t] = shutil.which(t)
        if not self.at["reachc"] and shutil.which("stack"):
            r = subprocess.run(["stack", "exec", "--", "which", "reachc"], cwd=os.path.join(ROOT, "hs"),
                               stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, universal_newlines=True)
            self.at["reachc"] = r.stdout.strip() if r.returncode == 0 else None
        for t, where in self.at.items():
            if not where:
                raise Stop(INFRASTRUCTURE, "%s is not installed" % t)

    def run(self, tool, *args, cwd=None, env=None):
        clean = {"PATH": os.environ.get("PATH", ""), "HOME": self.home, "TMPDIR": self.work, "LC_ALL": "C.UTF-8"}
        try:
            return subprocess.run([self.at[tool]] + list(args), cwd=cwd or self.work, env=dict(clean, **(env or {})),
                                  stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  universal_newlines=True, errors="replace", timeout=3600)
        except (OSError, subprocess.TimeoutExpired) as e:
            raise Stop(INFRASTRUCTURE, "%s: %s" % (tool, type(e).__name__))

    def cast(self, *args):
        r = self.run("cast", *args)
        if r.returncode != 0:
            raise Stop(INFRASTRUCTURE, "cast %s failed:\n%s" % (args[0], tail(r.stdout)))
        return r.stdout.strip()

    def versions(self):
        first = {}
        for t in ("reachc", "z3", "solc", "forge"):
            lines = [ln for ln in self.run(t, "--version").stdout.splitlines() if re.search(r"\d+\.\d+\.\d+", ln)]
            first[t] = lines[0].strip() if lines else "unknown"
        return first


def tail(text, n=15):
    return "\n".join(text.strip().splitlines()[-n:])


def new_enough(version):
    m = re.search(r"\b(\d+)\.(\d+)\.(\d+)\b", version)
    return m is not None and tuple(map(int, m.groups())) >= OLDEST_COMPILER


def prove(hunt, tools):
    """Compiles the model now, whatever an older report says. Gives the path of
    its contract and the number of claims proved."""
    version = tools.run("reachc", "--version").stdout
    if not new_enough(version):
        refuse("needs reachc %d.%d.%d or later, which corrects false proofs about time; found: %s" % (
            OLDEST_COMPILER + (version.strip()[:60],)))
    out = os.path.join(tools.work, "model")
    os.makedirs(out)
    diagnostics = os.path.join(out, "diagnostics.json")
    r = tools.run("reachc", "--disable-reporting", "--sol", "--verum-only", "--diagnostics", diagnostics,
                  "--dir-dot-reach", os.path.join(out, ".reach"), "-o", out, os.path.basename(hunt.model),
                  cwd=os.path.dirname(hunt.model))
    try:
        with open(diagnostics) as f:
            d = json.load(f)
    except (OSError, ValueError):
        raise Stop(INFRASTRUCTURE, "reachc wrote no diagnostics:\n" + tail(r.stdout))
    if d["outcome"] == "rejected":
        raise Stop(MODEL_REJECTED, "\n".join(
            "line %s: %s: %s" % ((x.get("source") or {}).get("line"), x["category"], x["message"])
            for x in d["diagnostics"] if x["severity"] == "error"))
    sols = [f for f in os.listdir(out) if f.endswith(".main.sol")]
    claims = sum(a["theorems"]["proved"] for a in d["apps"])
    if r.returncode != 0 or d["outcome"] != "success" or not d["verified"] or claims < 1 or len(sols) != 1:
        raise Stop(INFRASTRUCTURE, "reachc: %s\n%s" % (d["outcome"], tail(r.stdout)))
    return os.path.join(out, sols[0]), claims


# The target.


# STOP, JUMP, RETURN, REVERT, INVALID and SELFDESTRUCT.
ENDS = (0x00, 0x56, 0xF3, 0xFD, 0xFE, 0xFF)


def delegates(code):
    """Whether the code could run the code of another contract as its own.
    What follows an instruction that ends or jumps runs only from a JUMPDEST,
    and the EVM finds those by reading the code from the start, as this does.
    So this can say yes wrongly, about data that looks like code, but not no."""
    if code[:3] == b"\xef\x01\x00":  # EIP-7702: an account that runs a contract
        return True
    i, runs = 0, True
    while i < len(code):
        op = code[i]
        runs = runs or op == 0x5B
        if runs and op in (0xF2, 0xF4):
            return True
        if op in ENDS:
            runs = False
        i += op - 0x5E if 0x60 <= op <= 0x7F else 1
    return False


def read_target(hunt, tools, chain):
    given = int(chain.ask("eth_chainId"), 16)
    if given != hunt.chain:
        refuse("the RPC is of chain %d, and the hunt is on chain %d" % (given, hunt.chain))
    at = hex(hunt.block)
    code = chain.ask("eth_getCode", hunt.address, at)
    if not isinstance(code, str) or not re.fullmatch(r"0x([0-9a-fA-F]{2})*", code):
        raise Stop(INFRASTRUCTURE, "the RPC gave something else than code")
    if code == "0x":
        refuse("there is no code at %s in block %d" % (hunt.address, hunt.block))
    if delegates(bytes.fromhex(code[2:])) and "delegatecall" not in hunt.assumptions:
        refuse("the target can run the code of another contract (DELEGATECALL), whose functions are not looked for. "
               "Say in `assumptions.delegatecall` what it runs and why its functions are all in `functions`")

    selectors = {}
    for name in hunt.functions:
        s = "0x" if name == "receive" else name if name.startswith("0x") else tools.cast("sig", name)
        if s in selectors:
            refuse("`%s` and `%s` are the same function" % (selectors[s], name))
        selectors[s] = name
    found = set(re.findall(r"^0x[0-9a-f]{8}\b", tools.cast("selectors", code), re.M))
    unlisted = sorted(found - set(selectors))
    if unlisted:
        refuse("the target has functions that `functions` does not list: " + ", ".join(unlisted))
    now = chain.ask("eth_getCode", hunt.address, "latest")
    return {"codeHash": tools.cast("keccak", code), "codeChangedSince": now.lower() != code.lower(),
            "selectors": selectors, "found": found}


# The comparison.


def failure(chain, code, lines, said):
    """Why what was seen is not a comparison, if it is not."""
    refused = sorted(set(chain.refused) - PROBES)
    if refused:
        return "something other than a read was asked of the RPC, and refused: " + ", ".join(refused)
    # Foundry might take a failure for a call that reverts, so this is not left
    # to it.
    if chain.failed:
        return "the RPC failed: " + sorted(chain.failed.values())[0]
    if code != 0:
        return "forge failed:\n" + chain.redact(tail(said, 25))
    if "end" not in lines and not any(ln.startswith("cannot-attach ") for ln in lines):
        return "forge did not finish the comparison:\n" + chain.redact(tail(said, 25))
    return None


def compare(hunt, tools, chain, sol, options):
    """Runs the adapter. Gives what it wrote, and whether all of it did."""
    w = os.path.join(tools.work, "foundry")
    for d in ("src", "test/target", "seen"):
        os.makedirs(os.path.join(w, d))
    shutil.copy(sol, os.path.join(w, "src", "Model.sol"))
    shutil.copy(BASE, os.path.join(w, "test", "Hunt.sol"))
    shutil.copy(hunt.adapter, os.path.join(w, "test", "target", "Adapter.sol"))
    with open(os.path.join(w, "foundry.toml"), "w") as f:
        f.write(TOML % json.dumps(tools.at["solc"]))
    log = os.path.join(w, "seen", "log")
    open(log, "w").close()
    with Relay(chain) as relay:
        r = tools.run("forge", "test", "--match-contract", "^Adapter$", "--match-test", r"^test_hunt\(\)$", cwd=w, env={
            "HUNT_RPC": relay.url, "HUNT_BLOCK": str(hunt.block), "HUNT_TARGET": hunt.address, "HUNT_EVM": hunt.evm,
            "HUNT_SEED": str(options["seed"]), "HUNT_SEQUENCES": str(options["sequences"]),
            "HUNT_CALLS": str(options["calls"])})
    with open(log) as f:
        lines = f.read().splitlines()
    return lines, failure(chain, r.returncode, lines, r.stdout)


def text(hexed):
    return bytes.fromhex(hexed[2:]).decode("utf-8", "replace")


def reason(hexed):
    """What `require` said, from the bytes of a revert."""
    b = bytes.fromhex(hexed[2:])
    if b[:4] == bytes.fromhex("08c379a0") and len(b) >= 68:
        return b[68:68 + int.from_bytes(b[36:68], "big")].decode("utf-8", "replace")
    return "it reverted with " + hexed[:74]


def understand(lines, target, functions):
    """What the lines of the adapter say. Raises Stop if they make no sense."""
    selectors = target["selectors"]
    seen = {"calls": {n: {"accepted": 0, "refused": 0} for n, how in functions.items() if how == "compared"},
            "views": {n: 0 for n, how in functions.items() if how == "view"},
            "skipped": {}, "sequences": 0, "complete": False, "differences": {}}
    privileged, words, calls = {}, [], []

    def name(data, how):
        s = data[:10] if len(data) >= 10 else "0x"
        n = selectors.get(s)
        if n is None or functions[n] != how:
            refuse("the adapter uses %s as `%s`, and `functions` does not" % (n or s, how))
        return n

    for ln in lines:
        k, *v = ln.split(" ")
        if k == "cannot-attach":
            raise Stop(CANNOT_ATTACH, reason(v[0]))
        if k == "actor":
            privileged[v[0].lower()] = v[1] == "true"
        elif k == "sequence":
            seen["sequences"] += 1
            words, calls = [], []
        elif k == "word":
            words.append(v[0])
        elif k == "skip":
            seen["skipped"][text(v[0])] = seen["skipped"].get(text(v[0]), 0) + 1
        elif k == "view":
            seen["views"][name(v[0], "view")] += 1
        elif k == "call":
            who, value, to_target, to_model, ok_t, ok_m = v
            n = name(to_target, "compared")
            calls.append({"function": n, "caller": who, "privileged": privileged[who.lower()], "value": value,
                          "data": to_target, "modelData": to_model, "targetAccepts": ok_t == "true",
                          "modelAccepts": ok_m == "true"})
            if ok_t == ok_m:
                seen["calls"][n]["accepted" if ok_t == "true" else "refused"] += 1
        elif k == "difference":
            d = {"kind": v[0], "function": calls[-1]["function"], "detail": text(v[1]), "words": list(words),
                 "calls": list(calls), "times": 1,
                 # Of the calls that did something. A refused one gives nothing to a thief.
                 "needsPrivileged": any(c["privileged"] and c["targetAccepts"] for c in calls)}
            key = (d["kind"], d["function"])
            old = seen["differences"].get(key)
            if old:
                d["times"] += old["times"]
                if (old["needsPrivileged"], len(old["calls"])) <= (d["needsPrivileged"], len(d["calls"])):
                    d = dict(old, times=d["times"])
            seen["differences"][key] = d
        elif k == "end":
            seen["complete"] = True
        else:
            raise Stop(INFRASTRUCTURE, "the adapter wrote something else: " + k[:40])
    seen["differences"] = sorted(seen["differences"].values(), key=lambda d: (d["needsPrivileged"], len(d["calls"])))
    return seen


def conclude(seen, why, sequences):
    """The status. No difference is only a result if all of it was compared."""
    if why:
        return INFRASTRUCTURE, why
    if not seen["complete"] or seen["sequences"] != sequences:
        return INFRASTRUCTURE, "only %d of %d sequences were made" % (seen["sequences"], sequences)
    if seen["differences"]:
        return DIFFERENCE, None
    never = [n for n, c in seen["calls"].items() if c["accepted"] == 0]
    if never:
        return NOT_COVERED, "never accepted by both, so not compared: " + ", ".join(never)
    return NONE, None


def describe(report):
    """What a person reads first."""
    t = report["target"]
    lines = ["%s: %s on chain %d, at block %d, with code %s" % (
        report["status"], t["address"], t["chainId"], t["block"], t["codeHash"])]
    if t["codeChangedSince"]:
        lines.append("WARNING: the code at this address has changed since that block. This is about the old code.")
    if report["detail"]:
        lines.append(report["detail"])
    for d in report["differences"]:
        lines.append("- %s: %s, in %d sequences; the shortest kept has %d calls and %s%s" % (
            d["function"], d["kind"], d["times"], len(d["calls"]),
            "needs a privileged account" if d["needsPrivileged"] else "needs no privileged account",
            " (target / model: %s)" % d["detail"] if d["detail"] else ""))
    if report["differences"]:
        lines.append("Each is a candidate: the target is wrong, or the model is. Check the model first.")
        if report["authority"]["kind"] in ("own", "programme"):
            lines.append("Keep it private. Do not try it on a public chain. Tell: " + report["disclosure"])
    c = report["compared"]
    lines.append("%d calls accepted by both and %d refused by both, in %d sequences" % (
        sum(x["accepted"] for x in c["calls"].values()), sum(x["refused"] for x in c["calls"].values()),
        c["sequences"]))
    n = report["notCompared"]
    for what, names in (("ignored", ["%s (%s)" % x for x in n["ignored"].items()]), ("views", n["views"]),
                        ("calls without data", ["receive"] if n["callsWithoutData"] else []),
                        ("skipped by the adapter", ["%d x %s" % (k, r) for r, k in n["skipped"].items()])):
        if names:
            lines.append("not compared, %s: %s" % (what, "; ".join(names)))
    for k, v in report["assumptions"].items():
        lines.append("assumed, %s: %s" % (k, v))
    lines.append(NOT_PROOF)
    return "\n".join(lines)


def digest(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def make_report(hunt, tools, chain, target, claims, seen, status, detail, options):
    return {
        "format": "verum-hunt/1", "status": status, "detail": detail, "notice": NOT_PROOF,
        "target": {"chainId": hunt.chain, "address": hunt.address, "block": hunt.block, "evmVersion": hunt.evm,
                   "codeHash": target["codeHash"], "codeChangedSince": target["codeChangedSince"]},
        "authority": {"kind": hunt.authority, "url": hunt.authority_url}, "disclosure": hunt.disclosure,
        "assumptions": hunt.assumptions,
        "model": {"sha256": digest(hunt.model), "claimsProved": claims}, "adapter": {"sha256": digest(hunt.adapter)},
        "differences": seen["differences"],
        "compared": {"calls": seen["calls"], "views": {n: k for n, k in seen["views"].items() if k},
                     "sequences": seen["sequences"], "callsInEach": options["calls"], "seed": options["seed"]},
        "notCompared": {"ignored": {n: how["ignored"] for n, how in hunt.functions.items() if isinstance(how, dict)},
                        "views": [n for n, k in seen["views"].items() if not k], "skipped": seen["skipped"],
                        "callsWithoutData": hunt.functions.get("receive") != "compared"},
        "selectorsFound": sorted(target["found"]),
        "listedButNotFound": sorted(n for s, n in target["selectors"].items() if s not in target["found"] and s != "0x"),
        "rpcMethods": dict(sorted(chain.asked.items())), "environment": tools.versions(),
    }


def rpc_url():
    url = os.environ.get("VERUM_HUNT_RPC_URL", "")
    if not is_url(url):
        refuse("VERUM_HUNT_RPC_URL is missing or is not an http(s) URL")
    return url


def hunt_(command, path, outdir, options):
    # Everything that can be refused without asking the chain comes first.
    hunt = Hunt(path)
    chain = Chain(rpc_url())
    out = output(hunt, outdir) if command == "run" else None
    with tempfile.TemporaryDirectory(prefix="verum-hunt.") as work:
        work = os.path.realpath(work)
        tools = Tools(work)
        sol, claims = prove(hunt, tools)
        target = read_target(hunt, tools, chain)
        if command == "check":
            print("ready: %d claims of the model are proved, and every function that was found is listed" % claims)
            if target["codeChangedSince"]:
                print("WARNING: the code at this address has changed since block %d" % hunt.block)
            return 0
        lines, why = compare(hunt, tools, chain, sol, options)
        try:
            seen = understand(lines, target, hunt.functions)
        except (ValueError, IndexError, KeyError):
            # A line that is cut short, after a failure that says more.
            raise Stop(INFRASTRUCTURE, why or "what the adapter wrote cannot be read")
        except Stop as e:
            raise Stop(INFRASTRUCTURE, why) if why else e
        status, detail = conclude(seen, why, options["sequences"])
        report = make_report(hunt, tools, chain, target, claims, seen, status, detail, options)
        print(describe(report))
        # An unfinished run leaves no report. What it found is still kept.
        name = "report.json" if status != INFRASTRUCTURE else "unfinished.json" if seen["differences"] else None
        if name:
            part = os.path.join(out, "." + name)
            with open(os.open(part, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
                json.dump(report, f, indent=1)
                f.write("\n")
            os.rename(part, os.path.join(out, name))
            print("written: " + os.path.join(out, name))
        return EXIT[status]


def self_test():
    """Without a chain or a compiler. scripts/check-verum-hunt.sh has both."""
    import copy
    import unittest

    good = {"target": {"chainId": 31337, "address": "0x" + "ab" * 20, "block": 2}, "authority": {"kind": "fixture"},
            "model": "m.verum", "adapter": "A.sol", "functions": {"f()": "compared", "g()": "view"}}
    missing = object()

    class Stub(http.server.BaseHTTPRequestHandler):
        """An RPC that notes what it is asked, and answers with `answer`."""
        got, answer = [], None

        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            Stub.got.append(body)
            status, reply = Stub.answer(body)
            self.send_response(status)
            if status == 302:
                self.send_header("Location", reply)
                reply = ""
            self.end_headers()
            self.wfile.write(reply.encode() if isinstance(reply, str) else json.dumps(reply).encode())

        def log_message(self, *args):
            pass

    def echo(body):
        one = [{"jsonrpc": "2.0", "id": a["id"], "result": "0x1"} for a in (body if isinstance(body, list) else [body])]
        return 200, one if isinstance(body, list) else one[0]

    class Tests(unittest.TestCase):
        def setUp(self):
            d = tempfile.TemporaryDirectory()
            self.addCleanup(d.cleanup)
            self.d = os.path.realpath(d.name)
            for f in ("m.verum", "A.sol"):
                open(os.path.join(self.d, f), "w").close()
            server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Stub)
            self.addCleanup(server.server_close)
            self.addCleanup(server.shutdown)
            threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
            Stub.got, Stub.answer = [], echo
            self.secret = "s3cr3tkey" + "0" * 8
            self.url = "http://127.0.0.1:%d/v2/%s?token=%s" % (server.server_address[1], self.secret, "t0ken" * 3)
            self.chain = Chain(self.url)

        def hunt(self, changes=(), raw=None):
            h = copy.deepcopy(good)
            for path, value in dict(changes).items():
                *to, last = path.split(".")
                d = h
                for k in to:
                    d = d[k]
                if value is missing:
                    del d[last]
                else:
                    d[last] = value
            path = os.path.join(self.d, "hunt.json")
            with open(path, "w") as f:
                f.write(raw or json.dumps(h))
            return Hunt(path)

        def test_refuses_an_incomplete_hunt(self):
            self.hunt()
            self.hunt({"authority": {"kind": "programme", "url": "https://x.org/b"}, "disclosure": "a@x.org",
                       "target.chainId": 1})
            self.hunt({"functions": {"f((uint256,address)[],bytes)": "compared", "0x01020304": {"ignored": "why"},
                                     "receive": "compared"}})
            for changes in (
                {"authority": missing}, {"authority": {"kind": "research"}}, {"authority": "own"},
                {"authority": {"kind": "programme"}, "disclosure": "x"},
                {"authority": {"kind": "programme", "url": "ask me"}, "disclosure": "x"},
                {"authority": {"kind": "programme", "url": "https://x.org"}},
                {"authority": {"kind": "historical"}}, {"authority": {"kind": "own"}},
                {"authority": {"kind": "own"}, "disclosure": " "}, {"target.chainId": 1},
                {"target.block": missing}, {"target.block": "latest"}, {"target.block": "2"}, {"target.block": 0},
                {"target.block": True}, {"target.address": "0x12"}, {"target.evmVersion": "latest"},
                {"functions": {}}, {"functions": {"f()": "view"}}, {"functions": {"f()": "compared", "g()": "skip"}},
                {"functions": {"f()": "compared", "g()": {"ignored": ""}}}, {"functions": {"f": "compared"}},
                {"model": "none.verum"}, {"model": "A.sol"}, {"adapter": "none.sol"}, {"extra": 1},
                {"assumptions": {"delegatecall": ""}}, {"assumptions": "none"},
            ):
                with self.subTest(changes=str(changes)), self.assertRaises(Stop) as e:
                    self.hunt(changes)
                self.assertEqual(e.exception.status, WRONG_USE)
            twice = json.dumps(good).replace('"f()": "compared"', '"f()": "compared", "f()": "view"')
            for raw in (twice, "{", "[]"):
                with self.subTest(raw=raw[:20]), self.assertRaises(Stop):
                    self.hunt(raw=raw)

        def test_a_finding_is_not_written_into_a_work_tree(self):
            live = self.hunt({"authority": {"kind": "own"}, "disclosure": "me", "target.chainId": 1})
            repo = os.path.join(self.d, "repo")
            os.makedirs(os.path.join(repo, "sub"))
            open(os.path.join(repo, ".git"), "w").close()  # a file, as in a linked work tree
            os.symlink(os.path.join(repo, "sub"), os.path.join(self.d, "link"))
            for out in ("repo/sub/out", "link/out"):
                with self.subTest(out=out), self.assertRaises(Stop):
                    output(live, os.path.join(self.d, out))
            self.assertEqual(os.listdir(os.path.join(repo, "sub")), [])
            output(self.hunt(), os.path.join(repo, "sub", "out"))
            out = output(live, os.path.join(self.d, "out"))
            self.assertEqual(os.stat(out).st_mode & 0o777, 0o700)
            open(os.path.join(out, "x"), "w").close()
            with self.assertRaises(Stop):
                output(live, out)

        def post(self, relay, body, path=None):
            u = relay.url if path is None else relay.url.rsplit("/", 1)[0] + path
            with urllib.request.urlopen(urllib.request.Request(u, body.encode())) as r:
                return json.loads(r.read())

        def test_the_relay_passes_on_only_reads(self):
            read = {"jsonrpc": "2.0", "id": 7, "method": "eth_chainId", "params": []}
            send = dict(read, method="eth_sendRawTransaction", params=["0x02"])
            with Relay(self.chain) as relay:
                self.assertEqual(self.post(relay, json.dumps(read))["result"], "0x1")
                self.assertEqual(len(self.post(relay, json.dumps([read, dict(read, id=8)]))), 2)
                n = len(Stub.got)
                for bad in (send, [read, send], [send], [[send]], [read, [send]], [], {}, dict(read, method=None),
                            dict(read, method=["eth_chainId"]), dict(read, method="ETH_CHAINID"),
                            dict(read, method="eth_chainId "), dict(read, method="anvil_setBalance"), 1, None, "x"):
                    with self.subTest(bad=str(bad)):
                        r = self.post(relay, json.dumps(bad))
                        self.assertTrue(all("result" not in a for a in (r if isinstance(r, list) else [r])))
                self.assertEqual(len(Stub.got), n, "something was passed on")
                # Two methods in one request: another reader could take the other one.
                self.post(relay, '{"id":1,"method":"eth_sendRawTransaction","method":"eth_chainId","params":[],"x":1}')
                self.assertEqual(Stub.got[-1], dict(read, id=1))
                for path in ("/", "/x"):
                    with self.assertRaises(urllib.error.HTTPError):
                        self.post(relay, json.dumps(read), path)
            self.assertIn("eth_sendRawTransaction", self.chain.refused)

        def test_a_failure_is_remembered_until_the_same_request_succeeds(self):
            read = {"id": 1, "method": "eth_getCode", "params": ["0x1", "0x2"]}
            for answer in (lambda b: (500, "no"), lambda b: (200, "{"), lambda b: (200, {"id": 1}),
                           lambda b: (200, []), lambda b: (302, "http://127.0.0.1:9/"),
                           lambda b: (200, {"id": 1, "error": {"code": -1, "message": "missing trie node"}})):
                Stub.answer = answer
                self.assertIn("error", self.chain.forward(read))
                self.assertTrue(self.chain.failed)
                Stub.answer = echo
                self.assertIn("result", self.chain.forward(dict(read, method="eth_getBalance")))
                self.assertTrue(self.chain.failed, "another request does not make up for it")
                self.chain.forward(dict(read, id=2))
                self.assertFalse(self.chain.failed)
            Stub.answer = lambda b: (200, [{"id": 1, "result": "0x1"}])
            self.assertIn("error", self.chain.forward([read, dict(read, id=2)])[0])

        def test_what_is_not_a_comparison(self):
            self.assertIsNone(failure(self.chain, 0, ["end"], ""))
            self.assertIsNone(failure(self.chain, 0, ["cannot-attach 0x"], ""))
            self.assertIn("forge failed", failure(self.chain, 1, ["end"], ""))
            self.assertIn("did not finish", failure(self.chain, 0, ["sequence"], ""))
            self.chain.refused = ["anvil_nodeInfo"]
            self.assertIsNone(failure(self.chain, 0, ["end"], ""))
            self.chain.failed = {"x": "gone"}
            self.assertIn("gone", failure(self.chain, 0, ["end"], ""))
            self.chain.refused.append("eth_sendTransaction")
            self.assertIn("eth_sendTransaction", failure(self.chain, 0, ["end"], ""))

        def test_the_url_is_a_secret(self):
            Stub.answer = lambda b: (200, {"id": 1, "error": {"message": "bad key %s in %s" % (self.secret, self.url)}})
            with self.assertRaises(Stop) as e:
                self.chain.ask("eth_chainId")
            for part in (self.secret, "t0ken", self.url):
                self.assertNotIn(part, str(e.exception) + str(self.chain.failed))

        def test_versions(self):
            for v, ok in (("reachc 0.1.16 - x", True), ("reachc 0.2.0", True), ("reachc 1.0.0", True),
                          ("reachc 0.1.15 - x", False), ("reachc 0.0.99", False), ("", False)):
                self.assertEqual(new_enough(v), ok, v)

        def test_delegates(self):
            for code, yes in (("60016002", False), ("f4", True), ("f2", True), ("60f4", False), ("61f4f400", False),
                              ("60f4f4", True), ("7f" + "f4" * 32, False), ("7f" + "f4" * 33, True), ("5ff4", True),
                              ("00f4", False), ("fef4", False), ("56f4", False), ("57f4", True), ("ef0100" + "00" * 20, True), ("005bf4", True),
                              ("00605bf4", False), ("00f45b00", False), ("", False)):
                self.assertEqual(delegates(bytes.fromhex(code)), yes, code)

        def outcome(self, lines, why=None, sequences=1):
            target = {"selectors": {"0x01020304": "f()", "0x05060708": "g()", "0x": "receive"}, "found": {"0x01020304"},
                      "codeHash": "0x00", "codeChangedSince": True}
            functions = dict(good["functions"], receive={"ignored": "why"})
            seen = understand(lines, target, functions)
            status, detail = conclude(seen, why, sequences)
            report = {"status": status, "detail": detail, "differences": seen["differences"],
                      "target": dict(good["target"], **target), "authority": {"kind": "own"}, "disclosure": "a@x.org",
                      "assumptions": {"x": "y"}, "compared": seen,
                      "notCompared": {"ignored": {}, "views": ["g()"], "skipped": seen["skipped"],
                                      "callsWithoutData": True}}
            return status, seen, describe(report)

        def test_no_difference_needs_a_whole_comparison(self):
            start = ["actor 0xAa true", "actor 0xBb false"]
            call = "call %s 0 0x01020304 0x0a %s %s"
            accepted = ["sequence", "word 1", call % ("0xAa", "true", "true")]
            status, _, said = self.outcome(start + accepted + ["skip 0x" + b"a reason".hex(), "end"])
            self.assertEqual(status, NONE)
            self.assertIn("1 x a reason", said)
            for lines, why, n, want in (
                (accepted + ["end"], "the RPC failed", 1, INFRASTRUCTURE), (accepted, None, 1, INFRASTRUCTURE),
                (accepted + ["end"], None, 2, INFRASTRUCTURE), ([], None, 1, INFRASTRUCTURE),
                (["sequence", "end"], None, 1, NOT_COVERED),
                (["sequence", call % ("0xAa", "false", "false"), "end"], None, 1, NOT_COVERED),
            ):
                with self.subTest(lines=lines, why=why):
                    status, _, said = self.outcome(start + lines, why, n)
                    self.assertEqual(status, want)
                    self.assertNotEqual(EXIT[status], 0)
            for bad in ("call 0xAa 0 0x05060708 0x 0x true true", "call 0xAa 0 0x99999999 0x true true",
                        "view 0x01020304", "call 0xAa 0 0x 0x true true"):
                with self.subTest(bad=bad), self.assertRaises((Stop, ValueError)):
                    self.outcome(start + ["sequence", bad])
            with self.assertRaises(Stop) as e:
                self.outcome(["cannot-attach 0x"])
            self.assertEqual(e.exception.status, CANNOT_ATTACH)

        def test_differences(self):
            start = ["actor 0xAa true", "actor 0xBb false"]
            owner, other = ("call %s 0 0x01020304 0x0a true false" % w for w in ("0xAa", "0xBb"))
            differs = "difference only-target-accepts 0x"
            fine = "call 0xBb 0 0x01020304 0x0a true true"
            status, seen, said = self.outcome(start + ["sequence", owner, differs, "sequence", fine, other, differs,
                                                       "sequence", fine, fine, other, differs, "end"], None, 3)
            self.assertEqual(status, DIFFERENCE)
            d, = seen["differences"]
            # What a stranger can do comes before a shorter one that needs the owner.
            self.assertEqual((d["times"], len(d["calls"]), d["needsPrivileged"]), (3, 2, False))
            self.assertIn("a@x.org", said)
            self.assertEqual(self.outcome(start + ["sequence", other, differs], "forge failed")[0], INFRASTRUCTURE)

        def test_what_is_said_of_the_target(self):
            start = ["actor 0xAa true", "sequence", "call 0xAa 0 0x01020304 0x0a true %s"]
            for ok, more in (("true", []), ("false", ["difference only-target-accepts 0x"])):
                _, _, said = self.outcome([ln % ok if "%" in ln else ln for ln in start] + more + ["end"])
                self.assertIn(NOT_PROOF, said)
                self.assertIn("has changed since", said)
                self.assertNotRegex(said.replace(NOT_PROOF, "").lower(), r"\b(safe|secure|verified|audited)\b")

    r = unittest.TextTestRunner(verbosity=1).run(unittest.defaultTestLoader.loadTestsFromTestCase(Tests))
    return 0 if r.wasSuccessful() and r.testsRun else 3


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
    ap = argparse.ArgumentParser(prog="verum-hunt.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    for c in ("check", "run"):
        p = sub.add_parser(c)
        p.add_argument("hunt")
        if c == "run":
            p.add_argument("out")
    a = ap.parse_args()
    try:
        options = {k: int(os.environ.get(k.upper(), d)) for k, d in (("seed", 1), ("sequences", 500), ("calls", 16))}
    except ValueError:
        options = {"sequences": 0}
    if min(options.values()) < 0 or min(options.get("sequences"), options.get("calls", 0)) < 1:
        ap.error("SEED is a number, and SEQUENCES and CALLS are at least 1")
    try:
        return hunt_(a.command, a.hunt, getattr(a, "out", None), options)
    except Stop as e:
        print("%s: %s" % (e.status, e.detail))
        return EXIT[e.status]


if __name__ == "__main__":
    os.umask(0o077)
    try:
        sys.exit(main())
    except Exception:  # not a difference, which is what Python's own 1 would say
        traceback.print_exc()
        print("infrastructure: this script failed, so nothing was compared")
        sys.exit(3)
