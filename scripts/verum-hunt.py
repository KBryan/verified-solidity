#!/usr/bin/env python3
"""verum-hunt: look for bugs in a deployed contract, by comparing it with a
proved Verum model of what it should do.

usage: scripts/verum-hunt.py check HUNT.json
       scripts/verum-hunt.py run   HUNT.json OUT
       scripts/verum-hunt.py replay CASE.json
       scripts/verum-hunt.py --self-test

  check  is the hunt complete, and may it run? Reads the target's code, and
         makes no calls on it
  run    also makes the same random calls on both, on a local fork of the
         chain, and writes OUT/report.json, and OUT/case.json with the shortest
         sequence that it finds for a difference. OUT must be new or empty
  replay makes the calls of one case again, on the same code, and says whether
         the same difference shows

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
import http.client
import http.server
import json
import os
import re
import secrets
import shutil
import signal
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
NOT_REPEATED = "not-repeated"
KINDS = ("only-target-accepts", "only-model-accepts", "paid-differently", "different-answer", "holds-differently",
         "different-view", "reentering-differs")
# What can become of a call from inside another: there was no payment that left
# enough gas for it; the target refused it, or accepted it; or the target refused
# the outer call because of it, and accepts that call without it.
# "nothing": the target accepted it and the model did not, and it changed nothing
# that was compared, and no storage.
BECAME = ("not-made", "refused", "accepted", "undone", "nothing")
EXIT = {NOT_REPEATED: 3, NONE: 0, DIFFERENCE: 1, WRONG_USE: 2, MODEL_REJECTED: 3, CANNOT_ATTACH: 3, NOT_COVERED: 3, INFRASTRUCTURE: 3}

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
# How long a program may take, and the comparison, in seconds.
LIMIT = COMPARISON_LIMIT = 3600
EVM_VERSIONS = ("paris", "shanghai", "cancun", "prague", "osaka")

TOML = """[profile.default]
src = "src"
test = "test"
out = "out"
cache_path = "cache"
solc = %s
offline = true
ffi = false
isolate = true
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


def plain(said):
    """Text from elsewhere, which cannot move the cursor or begin a line."""
    return "".join(c if c.isprintable() else c.encode("unicode_escape").decode() for c in said)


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
                  ("disclosure", "assumptions", "accepted"))
        self.path = os.path.abspath(path)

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
            if name not in ("receive", "fallback") and not re.fullmatch(r"([A-Za-z_$][\w$]*\([\w,()\[\]]*\)|0x[0-9a-f]{8})", name):
                refuse("`%s` is not a signature such as transfer(address,uint256), a selector, `receive` or `fallback`" % name)
            if isinstance(how, dict):
                only_keys("`functions.%s`" % name, how, ("ignored",))
                if not is_text(how["ignored"]):
                    refuse("`functions.%s` needs a reason to be ignored" % name)
            elif how not in ("compared", "view"):
                refuse("`functions.%s` must be \"compared\", \"view\" or { \"ignored\": \"why\" }" % name)
        if self.functions.get("fallback") == "view":
            refuse("`functions.fallback` cannot be a view")
        if "compared" not in self.functions.values():
            refuse("no function is compared")

        self.accepted = h.get("accepted", [])
        if not isinstance(self.accepted, list):
            refuse("`accepted` must be a list")
        for a in self.accepted:
            only_keys("an entry of `accepted`", a, ("function", "kind", "reason"), ("when",))
            if self.functions.get(a["function"] if isinstance(a["function"], str) else None) != "compared":
                refuse("`accepted` has `%s`, which is not one compared function" % (a["function"],))
            if a["kind"] not in KINDS:
                refuse("`accepted.kind` must be one of " + ", ".join(KINDS))
            if not is_text(a["reason"]) or not is_text(a.get("when", "x")):
                refuse("`accepted` needs a reason, and `when` is a text if it is given")
        whats = [(a["function"], a["kind"], a.get("when")) for a in self.accepted]
        for f, k, w in whats:
            if whats.count((f, k, w)) > 1 or (w is not None and (f, k, None) in whats):
                refuse("`accepted` has %s, %s twice" % (f, k))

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

    def keep(self, work):
        """Copies the model and the adapter, so that what is proved, run and
        named in the report is the same, whatever happens to the files."""
        self.sha256 = {}
        for k in ("model", "adapter"):
            d = os.path.join(work, "kept", k)
            os.makedirs(d)
            setattr(self, k, shutil.copy(getattr(self, k), d))
            self.sha256[k] = digest(getattr(self, k))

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
        parts |= {p.partition("=")[2] for p in u.query.split("&")}  # as written: `+` is not a space there
        parts |= {urllib.parse.unquote(p) for p in parts}
        for p in sorted(parts, key=len, reverse=True):
            if len(p) >= 6 or p and p == self.url:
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
        except (OSError, ValueError, http.client.HTTPException) as e:
            why = plain(self.redact("%s: %s" % (type(e).__name__, e)))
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
            # Only one that is built already: stack would install a GHC in silence.
            try:
                r = subprocess.run(["stack", "--no-install-ghc", "exec", "--", "which", "reachc"],
                                   cwd=os.path.join(ROOT, "hs"), stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                   stderr=subprocess.DEVNULL, universal_newlines=True, timeout=60)
                self.at["reachc"] = r.stdout.strip() if r.returncode == 0 else None
            except subprocess.TimeoutExpired:
                pass
        for t, where in self.at.items():
            if not where:
                raise Stop(INFRASTRUCTURE, "%s is not installed" % t)

    def run(self, tool, *args, cwd=None, env=None, limit=LIMIT):
        """Runs it to its end. If that does not come, or this script is stopped,
        what it has started is stopped too."""
        clean = {"PATH": os.environ.get("PATH", ""), "HOME": self.home, "TMPDIR": self.work, "LC_ALL": "C.UTF-8"}
        try:
            p = subprocess.Popen([self.at[tool]] + list(args), cwd=cwd or self.work, env=dict(clean, **(env or {})),
                                 stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 universal_newlines=True, errors="replace", start_new_session=True)
        except OSError as e:
            raise Stop(INFRASTRUCTURE, "%s: %s" % (tool, type(e).__name__))
        try:
            said, _ = p.communicate(timeout=limit)
        except BaseException as e:
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            p.communicate()
            if isinstance(e, subprocess.TimeoutExpired):
                raise Stop(INFRASTRUCTURE, "%s did not finish in %d seconds" % (tool, limit))
            raise
        return subprocess.CompletedProcess(p.args, p.returncode, said)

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


def tail(said, n=15):
    """The end of what a program said, which cannot be taken for a result."""
    return "\n".join("  | " + plain(ln) for ln in said.strip().splitlines()[-n:])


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


# Where a proxy keeps the address of the contract that it runs (EIP-1967), and
# the whole code of a proxy that always runs the same one (EIP-1167).
IMPLEMENTATION_SLOT = "0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc"
MINIMAL_PROXY = re.compile(r"0x363d3d373d3d3d363d73([0-9a-f]{40})5af43d82803e903d91602b57fd5bf3", re.I)


def code_at(chain, address, at):
    code = chain.ask("eth_getCode", address, at)
    if not isinstance(code, str) or not re.fullmatch(r"0x([0-9a-fA-F]{2})*", code):
        raise Stop(INFRASTRUCTURE, "the RPC gave something else than code")
    return code.lower()


def implementation(chain, address, code, at):
    """The contract that a proxy runs, and how that was found; or two Nones."""
    m = MINIMAL_PROXY.fullmatch(code)
    if m:
        return "0x" + m.group(1), "EIP-1167"
    if not delegates(bytes.fromhex(code[2:])):
        return None, None
    word = chain.ask("eth_getStorageAt", address, IMPLEMENTATION_SLOT, at)
    if not isinstance(word, str) or not re.fullmatch(r"0x[0-9a-fA-F]{1,64}", word):
        raise Stop(INFRASTRUCTURE, "the RPC gave something else than a word of storage")
    found = int(word, 16) % 2 ** 160
    return ("0x%040x" % found, "EIP-1967") if found else (None, None)


def read_target(hunt, tools, chain):
    given = int(chain.ask("eth_chainId"), 16)
    if given != hunt.chain:
        refuse("the RPC is of chain %d, and the hunt is on chain %d" % (given, hunt.chain))
    at = hex(hunt.block)
    code = code_at(chain, hunt.address, at)
    if code == "0x":
        refuse("there is no code at %s in block %d" % (hunt.address, hunt.block))
    runs, how = implementation(chain, hunt.address, code, at)
    behind = code_at(chain, runs, at) if runs else None
    if behind == "0x":
        refuse("the target is a proxy for %s, where there is no code" % runs)
    if delegates(bytes.fromhex((behind or code)[2:])) and "delegatecall" not in hunt.assumptions:
        refuse("%s can run the code of another contract (DELEGATECALL), whose functions are not looked for. "
               "Say in `assumptions.delegatecall` what it runs and why its functions are all in `functions`" %
               ("the contract %s behind the proxy" % runs if runs else "the target"))

    selectors = {}
    for name in hunt.functions:
        if name == "fallback":
            continue
        s = "0x" if name == "receive" else name if name.startswith("0x") else tools.cast("sig", name)
        if s in selectors:
            refuse("`%s` and `%s` are the same function" % (selectors[s], name))
        selectors[s] = name
    # A proxy can have functions of its own, such as one that changes what it runs.
    found = {x for c in (code, behind) if c for x in re.findall(r"^0x[0-9a-f]{8}\b", tools.cast("selectors", c), re.M)}
    unlisted = sorted(found - set(selectors))
    if unlisted:
        refuse("the target has functions that `functions` does not list: " + ", ".join(unlisted))
    missing = sorted(n for s, n in selectors.items() if s not in found and s != "0x")
    if missing and not {"selectors", "delegatecall"} & set(hunt.assumptions):
        refuse("not found in the target's code, so other functions could be missed too: " + ", ".join(missing) +
               ". Say in `assumptions.selectors` how you know that `functions` has all of them")
    now = code_at(chain, hunt.address, "latest")
    changed = now != code
    if runs and not changed:
        latest, _ = implementation(chain, hunt.address, now, "latest")
        changed = latest != runs or code_at(chain, runs, "latest") != behind
    return {"codeHash": tools.cast("keccak", code), "codeChangedSince": changed,
            "implementation": {"address": runs, "codeHash": tools.cast("keccak", behind), "foundBy": how} if runs else None,
            "selectors": selectors, "found": found, "missing": missing}


# The comparison.


def failure(chain, code, lines, said, code_hash, behind=None):
    """Why what was seen is not a comparison, if it is not. `behind` is the
    implementation of a proxy, as read_target gives it."""
    refused = sorted(set(chain.refused) - PROBES)
    if refused:
        return "something other than a read was asked of the RPC, and refused: " + ", ".join(refused)
    # Foundry might take a failure for a call that reverts, so this is not left
    # to it.
    if chain.failed:
        return "the RPC failed: " + sorted(chain.failed.values())[0]
    ran = [ln[5:] for ln in lines if ln.startswith("code ")]
    if ran and ran != [code_hash]:
        return "the RPC gave Foundry other code (%s) than it gave this script (%s)" % (", ".join(ran), code_hash)
    ran_behind = [ln.lower().split()[1:] for ln in lines if ln.startswith("implementation ")]
    if ran and ran_behind != ([[behind["address"], behind["codeHash"]]] if behind else []):
        return "the RPC gave Foundry another implementation of the proxy (%s) than it gave this script (%s)" % (
            ran_behind, behind)
    if code != 0:
        return "forge failed:\n" + chain.redact(tail(said, 25))
    if "end" not in lines and not any(ln.startswith("cannot-attach ") for ln in lines):
        return "forge did not finish the comparison:\n" + chain.redact(tail(said, 25))
    if not ran:
        return "the adapter did not say which code it called"
    return None


class Bench:
    """The adapter, the model and the fork, ready to make calls."""

    def __init__(self, hunt, tools, chain, relay, sol, target, options):
        self.hunt, self.tools, self.chain, self.relay = hunt, tools, chain, relay
        self.target, self.options = target, options
        self.dir = os.path.join(tools.work, "foundry")
        for d in ("src", "test/target", "seen"):
            os.makedirs(os.path.join(self.dir, d))
        shutil.copy(sol, os.path.join(self.dir, "src", "Model.sol"))
        shutil.copy(BASE, os.path.join(self.dir, "test", "Hunt.sol"))
        shutil.copy(hunt.adapter, os.path.join(self.dir, "test", "target", "Adapter.sol"))
        with open(os.path.join(self.dir, "foundry.toml"), "w") as f:
            f.write(TOML % json.dumps(tools.at["solc"]))
        by_name = {n: s for s, n in target["selectors"].items()}
        # What Hunt.sol looks for in this is made in `both`.
        self.accepted = "|" + "|".join("%s %s %s" % (
            by_name[a["function"]], a["kind"], "0x" + a["when"].encode().hex() if "when" in a else "*")
            for a in hunt.accepted) + "|"

    def play(self, given=None):
        """Makes the sequences of `given`, or else random ones. Gives what the
        adapter wrote, and why that is not a comparison, if it is not."""
        log, words = (os.path.join(self.dir, "seen", n) for n in ("log", "words"))
        open(log, "w").close()
        with open(words, "w") as f:
            for ws in given or []:
                f.write("".join("%s\n" % w for w in [len(ws)] + ws))
        stopped, behind = None, self.target["implementation"]
        try:
            r = self.tools.run(
                "forge", "test", "--match-contract", "^Adapter$", "--match-test", r"^test_hunt\(\)$", cwd=self.dir,
                limit=COMPARISON_LIMIT, env={
                    "HUNT_RPC": self.relay.url, "HUNT_BLOCK": str(self.hunt.block), "HUNT_TARGET": self.hunt.address,
                    "HUNT_EVM": self.hunt.evm,
                    "HUNT_IMPLEMENTATION": behind["address"] if behind else "0x" + "0" * 40,
                    "HUNT_SLOT": IMPLEMENTATION_SLOT if behind and behind["foundBy"] == "EIP-1967" else "0x" + "0" * 64,
                    "HUNT_ACCEPTED": self.accepted,
                    "HUNT_REPLAY": str(int(given is not None)), "HUNT_SEED": str(self.options["seed"]),
                    "HUNT_SEQUENCES": str(self.options["sequences"]), "HUNT_CALLS": str(self.options["calls"])})
        except Stop as e:  # what it found before that still counts
            stopped = e.detail
        with open(log) as f:
            # The last line may be cut short.
            lines = f.read().split("\n")[:-1]
        return lines, stopped or failure(self.chain, r.returncode, lines, r.stdout, self.target["codeHash"],
                                        self.target["implementation"])

    def each(self, given):
        """What each of the given sequences showed, by itself."""
        lines, why = self.play(given)
        if why:
            raise Stop(INFRASTRUCTURE, why)
        actors = [ln for ln in lines if ln.startswith("actor ")]
        parts = []
        for ln in lines:
            if ln == "sequence":
                parts.append(actors + [ln])
            elif parts:
                parts[-1].append(ln)
        if len(parts) != len(given):
            raise Stop(INFRASTRUCTURE, "only %d of %d sequences were made" % (len(parts), len(given)))
        return [understand(p, self.target, self.hunt.functions, self.hunt.accepted) for p in parts]


def same_difference(d, e):
    return all(d[k] == e[k] for k in ("function", "kind", "when")) and d.get("inside") == e.get("inside") and d["usesPrivileged"] >= e["usesPrivileged"]


def shorter(words):
    """The sequence without each half, each quarter, and so on to each word."""
    size, found = len(words), []
    while size > 1:
        size = (size + 1) // 2
        found += [words[:i] + words[i + size:] for i in range(0, len(words), size)]
    return [w for w in found if w]


def shorten(d, each):
    """The same difference, from a sequence in which every word is needed."""
    while True:
        tries = shorter(d["words"])
        if not tries:
            return d
        shown = [e for seen in each(tries) for e in seen["differences"] if same_difference(d, e)]
        best = min(shown, key=lambda e: len(e["words"]), default=d)
        if len(best["words"]) >= len(d["words"]):
            return d
        d = dict(best, times=d["times"])


def text(hexed):
    return plain(bytes.fromhex(hexed[2:]).decode("utf-8", "replace"))


def reason(hexed):
    """What `require` said, from the bytes of a revert."""
    b = bytes.fromhex(hexed[2:])
    if b[:4] == bytes.fromhex("08c379a0") and len(b) >= 68:
        return plain(b[68:68 + int.from_bytes(b[36:68], "big")].decode("utf-8", "replace"))
    return "it reverted with " + hexed[:74]


def understand(lines, target, functions, accepted=()):
    """What the lines of the adapter say. Raises Stop if they make no sense."""
    selectors = target["selectors"]
    seen = {"calls": {n: {"accepted": 0, "refused": 0} for n, how in functions.items() if how == "compared"},
            "views": {n: 0 for n, how in functions.items() if how == "view"},
            "skipped": {}, "sequences": 0, "complete": False, "differences": {},
            "accepted": [dict(a, times=0) for a in accepted], "answersNotCompared": set(), "acceptsUnlisted": set(),
            "reentering": {}, "watched": set(), "atStart": {"wei": 0, "token": None, "tokens": 0}}
    privileged, words, calls, waited = {}, [], [], [0, 0]

    def name(data, how):
        s = data[:10] if len(data) >= 10 else "0x"
        n = selectors.get(s, "fallback" if "fallback" in functions and s != "0x" else None)
        if n is None or functions[n] != how:
            refuse("the adapter uses %s as `%s`, and `functions` does not" % (n or s, how))
        return n

    for ln in lines:
        k, *v = ln.split(" ")
        if k == "cannot-attach":
            raise Stop(CANNOT_ATTACH, reason(v[0]))
        if k == "code":
            pass  # failure() has compared it
        elif k == "implementation":
            pass  # and this
        elif k == "holds":
            seen["atStart"] = {"wei": int(v[0]), "token": v[1] if int(v[1], 16) else None, "tokens": int(v[2])}
        elif k == "unchanged":
            seen["views"][name(v[0], "view")] += 1
            seen["watched"].add(v[0])
        elif k == "actor":
            privileged[v[0].lower()] = v[1] == "true"
        elif k == "sequence":
            seen["sequences"] += 1
            words, calls, waited = [], [], [0, 0]
        elif k == "wait":
            waited = [a + int(b) for a, b in zip(waited, v)]
        elif k == "accepts":
            n = "receive" if v[0] == "0x" else "fallback"
            if n not in functions:
                seen["acceptsUnlisted"].add(n)
        elif k == "word":
            words.append(v[0])
        elif k == "skip":
            seen["skipped"][text(v[0])] = seen["skipped"].get(text(v[0]), 0) + 1
        elif k == "view":
            seen["views"][name(v[0], "view")] += 1
        elif k == "call":
            who, value, to_target, to_model, ok_t, ok_m, answers = v
            n = name(to_target, "compared")
            calls.append({"function": n, "caller": who, "privileged": privileged[who.lower()], "value": value,
                          "data": to_target, "modelData": to_model, "targetAccepts": ok_t == "true",
                          "modelAccepts": ok_m == "true"})
            if any(waited):
                calls[-1]["after"] = {"blocks": waited[0], "seconds": waited[1]}
                waited = [0, 0]
            if answers != "true":
                seen["answersNotCompared"].add(n)
            if ok_t == ok_m:
                seen["calls"][n]["accepted" if ok_t == "true" else "refused"] += 1
        elif k == "inside":
            who, value, to_target, to_model, became, answers = v
            n = name(to_target, "compared")
            calls[-1]["inside"] = {"function": n, "caller": who, "privileged": privileged[who.lower()], "value": value,
                                   "data": to_target, "modelData": to_model, "became": became}
            pair = seen["reentering"].setdefault("%s inside %s" % (n, calls[-1]["function"]), dict.fromkeys(BECAME, 0))
            pair[became] += 1
            if answers != "true":
                seen["answersNotCompared"].add(n)
        elif k == "nothing":
            c = calls[-1]
            pair = seen["reentering"]["%s inside %s" % (c["inside"]["function"], c["function"])]
            pair[c["inside"]["became"]] -= 1
            c["inside"]["became"] = "nothing"
            pair["nothing"] += 1
            # The model gives none.
            seen["answersNotCompared"].add(c["inside"]["function"])
        elif k in ("difference", "accepted"):
            c, when = calls[-1], text(v[1])
            if c["targetAccepts"] == c["modelAccepts"]:  # they differ in something else, so it was not the same
                seen["calls"][c["function"]]["accepted" if c["targetAccepts"] else "refused"] -= 1
            if k == "accepted":
                a = next(a for a in seen["accepted"] if a["function"] == c["function"] and a["kind"] == v[0]
                         and plain(a.get("when", when)) == when)
                a["times"] += 1
                c["undone"] = True
                continue
            inside = c["inside"]["function"] if v[0] == "reentering-differs" else None
            d = {"kind": v[0], "function": c["function"], "inside": inside, "when": when, "detail": text(v[2]), "words": list(words),
                 "calls": list(calls), "times": 1,
                 # Of the calls that did something. A refused one gives nothing to a thief.
                 # It may not be needed: another account could perhaps do the same.
                 "usesPrivileged": any(c["targetAccepts"] and "undone" not in c and (c["privileged"] or (
                     "inside" in c and c["inside"]["privileged"] and c["inside"]["became"] in ("accepted", "nothing")))
                                        for c in calls)}
            key = (d["kind"], d["function"], inside, when)
            old = seen["differences"].get(key)
            if old:
                d["times"] += old["times"]
                if (old["usesPrivileged"], len(old["calls"])) <= (d["usesPrivileged"], len(d["calls"])):
                    d = dict(old, times=d["times"])
            seen["differences"][key] = d
        elif k == "end":
            seen["complete"] = True
        else:
            raise Stop(INFRASTRUCTURE, "the adapter wrote something else: " + k[:40])
    seen["differences"] = sorted(seen["differences"].values(), key=lambda d: (d["usesPrivileged"], len(d["calls"])))
    for k in ("answersNotCompared", "acceptsUnlisted", "watched"):
        seen[k] = sorted(seen[k])
    return seen


def conclude(seen, why, sequences):
    """The status. No difference is only a result if all of it was compared."""
    if why:
        return INFRASTRUCTURE, why
    if not seen["complete"] or seen["sequences"] != sequences:
        return INFRASTRUCTURE, "only %d of %d sequences were made" % (seen["sequences"], sequences)
    if seen["differences"]:
        return DIFFERENCE, None
    if seen["acceptsUnlisted"]:
        return NOT_COVERED, ("the target accepts calls %s, and `functions` does not say what becomes of them. "
                             "List: %s") % (" and ".join(
                                 "without data" if n == "receive" else "to functions that it does not have"
                                 for n in seen["acceptsUnlisted"]), ", ".join(seen["acceptsUnlisted"]))
    never = [n for n, c in seen["calls"].items() if c["accepted"] == 0]
    if never:
        return NOT_COVERED, "never accepted by both, so not compared: " + ", ".join(never)
    return NONE, None


def named(d):
    """The difference in a few words."""
    return "%s: %s%s%s" % (d["function"], d["kind"], " with %s inside" % d["inside"] if d.get("inside") else "",
                           " when " + d["when"] if d["when"] else "")


def describe(report):
    """What a person reads first."""
    t = report["target"]
    lines = ["%s: %s on chain %d, at block %d, with code %s" % (
        report["status"], t["address"], t["chainId"], t["block"], t["codeHash"])]
    behind = t["implementation"]
    if behind:
        lines.append("it is a proxy (%s) for %s, with code %s" % (behind["foundBy"], behind["address"], behind["codeHash"]))
    if t["codeChangedSince"]:
        lines.append("WARNING: the code at this address has changed since that block. This is about the old code.")
    if report["detail"]:
        lines.append(report["detail"])
    for d in report["differences"]:
        lines.append("- %s, in %d sequences; the shortest found has %d calls and %s%s" % (
            named(d), d["times"], len(d["calls"]),
            "a privileged account made some of them, which may not be needed" if d["usesPrivileged"]
            else "needs no privileged account",
            " (target / model: %s)" % d["detail"] if d["detail"] else ""))
    if report["differences"]:
        if report["status"] == INFRASTRUCTURE:
            lines.append("The run failed. A failure can look like a difference, so replay it before you believe one.")
        lines.append("Each is a candidate: the target is wrong, or the model is. Check the model first.")
        if report["authority"]["kind"] in ("own", "programme"):
            lines.append("Keep it private. Do not try it on a public chain. Tell: " + report["disclosure"])
    c = report["compared"]
    lines.append("%d calls accepted by both and %d refused by both, in %d sequences" % (
        sum(x["accepted"] for x in c["calls"].values()), sum(x["refused"] for x in c["calls"].values()),
        c["sequences"]))
    start = c["atStart"]
    if start["wei"] or start["tokens"]:
        lines.append("at the start it held %d wei%s. The model has that as one number, so whose it is was not compared%s" % (
            start["wei"], " and %d of the token %s" % (start["tokens"], start["token"]) if start["token"] else "",
            ", but %d views of it had to stay the same" % len(c["watched"]) if c["watched"] else ""))
    if not start["token"]:
        lines.append("not compared: tokens")
    for pair, k in c["reentering"].items():
        lines.append("reentering, %s: tried %d times; the target accepted %d and refused %d, %d made it refuse the "
                     "outer call, and %d could not be made" % (
                         pair, sum(k.values()), k["accepted"] + k["nothing"], k["refused"], k["undone"], k["not-made"]))
        if k["nothing"]:
            lines.append("reentering, %s: in %d of those that it accepted the model refuses, and the call changed nothing that "
                         "was compared, and no storage. What it answered was not compared" % (pair, k["nothing"]))
    if not c["reentering"]:
        lines.append("not compared: calls from inside another call (reentering)")
    n = report["notCompared"]
    for what, names in (("ignored", ["%s (%s)" % x for x in n["ignored"].items()]), ("views", n["views"]),
                        ("calls without data", ["receive"] if n["callsWithoutData"] else []),
                        ("the answers of", n["answers"]), ("accepted by the target but not listed", n["acceptsUnlisted"]),
                        ("skipped by the adapter", ["%d x %s" % (k, r) for r, k in n["skipped"].items()])):
        if names:
            lines.append("not compared, %s: %s" % (what, "; ".join(names)))
    for a in report["accepted"]:
        lines.append("accepted, %d times: %s: %s%s (%s)" % (
            a["times"], a["function"], a["kind"], " when " + a["when"] if "when" in a else ", whenever", a["reason"]))
        if not a["times"]:
            lines.append("  It never happened: take it out, or it could hide something later.")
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
                   "codeHash": target["codeHash"], "implementation": target["implementation"],
                   "codeChangedSince": target["codeChangedSince"]},
        "authority": {"kind": hunt.authority, "url": hunt.authority_url}, "disclosure": hunt.disclosure,
        "assumptions": hunt.assumptions,
        "model": {"sha256": hunt.sha256["model"], "claimsProved": claims}, "adapter": {"sha256": hunt.sha256["adapter"]},
        "differences": seen["differences"], "accepted": seen["accepted"],
        "compared": {"calls": seen["calls"], "views": {n: k for n, k in seen["views"].items() if k},
                     "sequences": seen["sequences"], "callsInEach": options["calls"], "seed": options["seed"],
                     "reentering": seen["reentering"], "atStart": seen["atStart"], "watched": seen["watched"]},
        "notCompared": {"ignored": {n: how["ignored"] for n, how in hunt.functions.items() if isinstance(how, dict)},
                        "views": [n for n, k in seen["views"].items() if not k], "skipped": seen["skipped"],
                        "answers": seen["answersNotCompared"], "acceptsUnlisted": seen["acceptsUnlisted"],
                        "callsWithoutData": hunt.functions.get("receive") != "compared"},
        "selectorsFound": sorted(target["found"]),
        "listedButNotFound": target["missing"],
        "rpcMethods": dict(sorted(chain.asked.items())), "environment": tools.versions(),
    }


def rpc_url():
    url = os.environ.get("VERUM_HUNT_RPC_URL", "")
    if not is_url(url):
        refuse("VERUM_HUNT_RPC_URL is missing or is not an http(s) URL")
    try:
        u = urllib.parse.urlsplit(url)
        fine = bool(u.hostname) and (u.port is None or u.port > 0)
    except ValueError:
        fine = False
    if "@" in url.split("//", 1)[1].split("/")[0]:
        refuse("VERUM_HUNT_RPC_URL has a user or a password before the host, which is not supported")
    if not fine:
        refuse("VERUM_HUNT_RPC_URL has no host, or a port that is not a number")
    return url


def write(out, name, what):
    """All of it, or nothing, and only for its owner."""
    part = os.path.join(out, "." + name)
    with open(os.open(part, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
        json.dump(what, f, indent=1)
        f.write("\n")
    os.rename(part, os.path.join(out, name))
    print("written: " + os.path.join(out, name))


def case_of(hunt, target, d):
    return {"format": "verum-hunt-case/1", "hunt": hunt.path,
            "target": {"chainId": hunt.chain, "address": hunt.address, "block": hunt.block, "evmVersion": hunt.evm,
                       "codeHash": target["codeHash"], "implementation": target["implementation"]},
            "model": hunt.sha256["model"], "adapter": hunt.sha256["adapter"], "difference": d}


def read_case(path):
    try:
        with open(path, encoding="utf-8") as f:
            c = json.load(f)
        d = c["difference"]
        if c["format"] != "verum-hunt-case/1" or not d["words"] or not all(
                re.fullmatch(r"\d{1,78}", w) for w in d["words"]):
            raise ValueError("it is not a case")
        for k in ("function", "kind", "when", "usesPrivileged"):
            d[k]
        for k in ("hunt", "model", "adapter"):
            c[k] + ""
        c["target"]["codeHash"] + ""
        return c
    except (OSError, ValueError, KeyError, TypeError) as e:
        refuse("%s cannot be read as a case: %s: %s" % (path, type(e).__name__, e))


def replay(case, hunt, target, bench):
    d = case["difference"]

    def codes(t):
        behind = t.get("implementation")
        return t["codeHash"] + (" behind a proxy" if behind else ""), behind["codeHash"] if behind else None

    if codes(case["target"]) != codes(target):
        refuse("the case is about code %s, and the hunt is now about %s" % tuple(
            c if b is None else "%s (%s)" % (b, c) for c, b in (codes(case["target"]), codes(target))))
    for what, now in hunt.sha256.items():
        if case[what] != now:
            print("note: the %s has changed since the case was written" % what)
    seen, = bench.each([d["words"]])
    shown = next((e for e in seen["differences"] if same_difference(d, e)), None)
    what = named(d)
    if not shown:
        other = "".join("; it shows %s: %s instead" % (e["function"], e["kind"]) for e in seen["differences"])
        raise Stop(NOT_REPEATED, "the case no longer shows %s%s. That is about this sequence only: run the hunt again"
                   % (what, other))
    print("%s: %s, on code %s" % (DIFFERENCE, what, target["codeHash"]))
    for c in shown["calls"]:
        if "after" in c:
            print("  %d blocks and %d seconds pass" % (c["after"]["blocks"], c["after"]["seconds"]))
        print("  %s%s calls %s with %s wei: target %s, model %s%s\n    %s" % (
            c["caller"], " (privileged)" if c["privileged"] else "", c["function"], c["value"],
            "accepts" if c["targetAccepts"] else "refuses", "accepts" if c["modelAccepts"] else "refuses",
            "; accepted, and undone" if "undone" in c else "", c["data"]))
        if "inside" in c:
            i = c["inside"]
            print("    from inside, when it is paid, %s%s calls %s with %s wei: %s\n      %s" % (
                i["caller"], " (privileged)" if i["privileged"] else "", i["function"], i["value"], i["became"], i["data"]))
    if shown["detail"]:
        print("  target / model: " + shown["detail"])
    return EXIT[DIFFERENCE]


def hunt_(command, path, outdir, options):
    # Everything that can be refused without asking the chain comes first.
    case = read_case(path) if command == "replay" else None
    hunt = Hunt(case["hunt"] if case else path)
    chain = Chain(rpc_url())
    out = output(hunt, outdir) if command == "run" else None
    with tempfile.TemporaryDirectory(prefix="verum-hunt.") as work:
        work = os.path.realpath(work)
        hunt.keep(work)
        tools = Tools(work)
        sol, claims = prove(hunt, tools)
        target = read_target(hunt, tools, chain)
        if command == "check":
            print("ready: %d claims of the model are proved, and every function that was found is listed" % claims)
            if target["codeChangedSince"]:
                print("WARNING: the code at this address has changed since block %d" % hunt.block)
            return 0
        with Relay(chain) as relay:
            bench = Bench(hunt, tools, chain, relay, sol, target, options)
            if case:
                return replay(case, hunt, target, bench)
            lines, why = bench.play()
            try:
                seen = understand(lines, target, hunt.functions, hunt.accepted)
            except (ValueError, IndexError, KeyError, StopIteration):
                # A line that is cut short, after a failure that says more.
                raise Stop(INFRASTRUCTURE, why or "what the adapter wrote cannot be read")
            except Stop as e:
                raise Stop(INFRASTRUCTURE, why) if why else e
            status, detail = conclude(seen, why, options["sequences"])
            if status == DIFFERENCE:
                try:
                    seen["differences"] = [shorten(d, bench.each) for d in seen["differences"]]
                except Stop as e:
                    # What was found is still true.
                    detail = "not every sequence could be shortened: " + e.detail
        report = make_report(hunt, tools, chain, target, claims, seen, status, detail, options)
        print(describe(report))
        # An unfinished run leaves no report. What it found is still kept.
        for i, d in enumerate(seen["differences"], 1):
            write(out, "case.json" if i == 1 else "case-%d.json" % i, case_of(hunt, target, d))
        if status != INFRASTRUCTURE:
            write(out, "report.json", report)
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
            ok = {"function": "f()", "kind": KINDS[0], "reason": "why"}
            self.hunt()
            self.hunt({"accepted": [dict(ok, when="x"), dict(ok, when="y"), dict(ok, kind=KINDS[1])]})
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
                {"accepted": {}}, {"accepted": ["f()"]}, {"accepted": [{"function": "f()", "kind": KINDS[0]}]},
                {"accepted": [dict(ok, reason=" ")]}, {"accepted": [dict(ok, function="*")]},
                {"accepted": [dict(ok, function=["f()"])]}, {"accepted": [dict(ok, function="g()")]},
                {"accepted": [dict(ok, function="h()")]}, {"accepted": [dict(ok, kind="*")]},
                {"accepted": [dict(ok, when="")]}, {"accepted": [ok, ok]}, {"accepted": [ok, dict(ok, when="x")]},
                {"accepted": [dict(ok, always=True)]}, {"assumptions": {"delegatecall": ""}}, {"assumptions": "none"},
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
            bounty = self.hunt({"authority": {"kind": "programme", "url": "https://x.org/b"}, "disclosure": "me",
                                "target.chainId": 1})
            repo = os.path.join(self.d, "repo")
            os.makedirs(os.path.join(repo, "sub"))
            open(os.path.join(repo, ".git"), "w").close()  # a file, as in a linked work tree
            os.symlink(os.path.join(repo, "sub"), os.path.join(self.d, "link"))
            for h in (live, bounty):
                for out in ("repo/sub/out", "link/out"):
                    with self.subTest(out=out, of=h.authority), self.assertRaises(Stop):
                        output(h, os.path.join(self.d, out))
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
            def failure(chain, code, lines, said):
                return globals()["failure"](chain, code, ["code 0xaa"] + lines, said, "0xaa")

            self.assertIsNone(failure(self.chain, 0, ["end"], ""))
            self.assertIsNone(failure(self.chain, 0, ["cannot-attach 0x"], ""))
            self.assertIn("forge failed", failure(self.chain, 1, ["end"], ""))
            self.assertIn("did not finish", failure(self.chain, 0, ["sequence"], ""))
            self.assertIn("other code", failure(self.chain, 0, ["code 0xbb", "end"], ""))
            self.assertIn("other code", globals()["failure"](self.chain, 0, ["code 0xbb", "end"], "", "0xaa"))
            self.assertIn("which code", globals()["failure"](self.chain, 0, ["end"], "", "0xaa"))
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

        def test_a_key_is_a_secret_as_it_is_written(self):
            chain = Chain("https://x.org/?token=ab+cdEFGH12/ef%3D&x=1")
            for part in ("ab+cdEFGH12/ef%3D", "ab cdEFGH12/ef="):
                self.assertEqual(chain.redact("bad: " + part), "bad: <rpc>")

        def test_the_url_of_the_rpc(self):
            old = os.environ.get("VERUM_HUNT_RPC_URL")
            self.addCleanup(lambda: os.environ.pop("VERUM_HUNT_RPC_URL") if old is None else
                            os.environ.update(VERUM_HUNT_RPC_URL=old))
            for url in ("https://x.org", "http://127.0.0.1:8545/v2/k@y?a=b@c", "http://[::1]:1/"):
                os.environ["VERUM_HUNT_RPC_URL"] = url
                self.assertEqual(rpc_url(), url)
            for url in ("", "ftp://x.org", "https://me:hunter22@x.org/", "https://hunter22@x.org", "https://:80/",
                        "https://x.org:hunter22/", "http://[::1"):
                os.environ["VERUM_HUNT_RPC_URL"] = url
                with self.subTest(url=url), self.assertRaises(Stop) as e:
                    rpc_url()
                self.assertNotIn("hunter22", e.exception.detail)

        def test_what_others_say_stays_on_its_line(self):
            forged = "x\n\x1b[2J\u202eno-difference-found"
            said = reason("0x08c379a0" + (32).to_bytes(32, "big").hex() + len(forged.encode()).to_bytes(32, "big").hex() +
                          forged.encode().hex())
            for t in (said, text("0x" + forged.encode().hex()), plain(forged)):
                self.assertEqual(t, "x\\n\\x1b[2J\\u202eno-difference-found")
            self.assertEqual(tail("a\nno-difference-found\x1b"), "  | a\n  | no-difference-found\\x1b")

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

        def test_proxies(self):
            at, behind = "0x" + "aa" * 20, "0x" + "bb" * 20
            Stub.answer = lambda b: (200, {"id": 1, "result": "0x" + "0" * 24 + "bb" * 20})
            self.assertEqual(implementation(self.chain, at, "0x5ff4", "0x1"), (behind, "EIP-1967"))
            self.assertEqual(implementation(self.chain, at, "0x363d3d373d3d3d363d73" + "cc" * 20 +
                                            "5af43d82803e903d91602b57fd5bf3", "0x1"), ("0x" + "cc" * 20, "EIP-1167"))
            # Whatever is in that slot, code that delegates nothing is no proxy.
            self.assertEqual(implementation(self.chain, at, "0x6001", "0x1"), (None, None))
            Stub.answer = lambda b: (200, {"id": 1, "result": "0x" + "0" * 64})
            self.assertEqual(implementation(self.chain, at, "0x5ff4", "0x1"), (None, None))
            for wrong in ("0x", None, "0x" + "0" * 65, "bb"):
                Stub.answer = lambda b, wrong=wrong: (200, {"id": 1, "result": wrong})
                with self.subTest(wrong=wrong), self.assertRaises(Stop):
                    implementation(self.chain, at, "0x5ff4", "0x1")

        def test_foundry_must_run_the_same_implementation(self):
            chain = type("C", (), {"refused": [], "failed": {}, "redact": staticmethod(str)})
            behind = {"address": "0xbb", "codeHash": "0xcc", "foundBy": "EIP-1967"}
            for lines, given, ok in ((["implementation 0xBB 0xcc"], behind, True), (["implementation 0xBB 0xcd"], behind, False),
                                     (["implementation 0xBD 0xcc"], behind, False), ([], behind, False), ([], None, True),
                                     (["implementation 0xBB 0xcc"], None, False)):
                why = failure(chain, 0, ["code 0xaa"] + lines + ["end"], "", "0xaa", given)
                self.assertEqual(why is None, ok, (lines, given))

        def test_what_the_target_held_before(self):
            start = ["actor 0xAa false", "sequence", "call 0xAa 0 0x01020304 0x0a true true true", "end"]
            token = "0x" + "0" * 38 + "11"
            said = self.outcome(["holds 0 0x0 0"] + start)[2]
            self.assertNotIn("at the start", said)
            self.assertIn("not compared: tokens", said)
            said = self.outcome(["holds 7 %s 9" % token] + start)[2]
            self.assertIn("at the start it held 7 wei and 9 of the token " + token, said)
            self.assertNotIn("not compared: tokens", said)
            status, seen, said = self.outcome(["holds 7 %s 9" % token, "unchanged 0x05060708", "unchanged 0x05060708"] + start,
                                              more={"g()": "view"})
            self.assertEqual((status, seen["watched"], seen["views"]["g()"]), (NONE, ["0x05060708"], 2))
            self.assertIn("but 1 views of it had to stay the same", said)

        def outcome(self, lines, why=None, sequences=1, accepted=(), more=None):
            target = {"selectors": {"0x01020304": "f()", "0x05060708": "g()", "0x": "receive"}, "found": {"0x01020304"},
                      "codeHash": "0x00", "codeChangedSince": True,
                      "implementation": None}
            functions = dict(good["functions"], **(more or {"receive": {"ignored": "why"}}))
            seen = understand(lines, target, functions, accepted)
            status, detail = conclude(seen, why, sequences)
            report = {"status": status, "detail": detail, "differences": seen["differences"],
                      "target": dict(good["target"], **target), "authority": {"kind": "own"}, "disclosure": "a@x.org",
                      "assumptions": {"x": "y"}, "compared": seen, "accepted": seen["accepted"],
                      "notCompared": {"ignored": {}, "views": ["g()"], "skipped": seen["skipped"],
                                      "answers": seen["answersNotCompared"],
                                      "acceptsUnlisted": seen["acceptsUnlisted"], "callsWithoutData": True}}
            return status, seen, describe(report)

        def test_no_difference_needs_a_whole_comparison(self):
            start = ["actor 0xAa true", "actor 0xBb false"]
            call = "call %s 0 0x01020304 0x0a %s %s true"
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
            for bad in ("call 0xAa 0 0x05060708 0x true true true", "call 0xAa 0 0x99999999 0x true true true",
                        "view 0x01020304", "call 0xAa 0 0x 0x true true true"):
                with self.subTest(bad=bad), self.assertRaises((Stop, ValueError)):
                    self.outcome(start + ["sequence", bad])
            with self.assertRaises(Stop) as e:
                self.outcome(["cannot-attach 0x"])
            self.assertEqual(e.exception.status, CANNOT_ATTACH)

        def test_what_the_target_accepts_must_be_listed(self):
            start = ["actor 0xAa true", "sequence", "call 0xAa 0 0x01020304 0x0a true true true"]
            ignored = {"ignored": "why"}
            for line, name in (("accepts 0x", "receive"), ("accepts 0x99999999", "fallback")):
                both = {"receive": ignored, "fallback": ignored}
                self.assertEqual(self.outcome(start + [line, "end"], more=both)[0], NONE)
                del both[name]
                status, _, said = self.outcome(start + [line, "end"], more=both)
                self.assertEqual(status, NOT_COVERED)
                self.assertIn(name, said)
                # It does not hide a difference.
                status, _, said = self.outcome(start + ["difference paid-differently 0x 0x", line, "end"], more=both)
                self.assertEqual(status, DIFFERENCE)
                self.assertIn("not listed: " + name, said)
            other = "call 0xAa 0 0x99999999 0x0a true true true"
            _, seen, _ = self.outcome(start + [other, "end"], more={"fallback": "compared"})
            self.assertEqual(seen["calls"]["fallback"]["accepted"], 1)
            with self.assertRaises(Stop):
                self.hunt({"functions": {"f()": "compared", "fallback": "view"}})

        def test_the_report_says_what_the_adapter_did(self):
            _, seen, said = self.outcome([
                "actor 0xAa true", "sequence", "wait 2 20", "wait 3 40", "call 0xAa 0 0x01020304 0x0a true true false",
                "call 0xAa 0 0x01020304 0x0a true false true", "difference only-target-accepts 0x 0x", "end"])
            self.assertEqual([c.get("after") for c in seen["differences"][0]["calls"]], [{"blocks": 5, "seconds": 60}, None])
            self.assertIn("not compared, the answers of: f()", said)
            self.assertNotIn("needs a privileged", said)

        def test_differences(self):
            start = ["actor 0xAa true", "actor 0xBb false"]
            owner, other = ("call %s 0 0x01020304 0x0a true false true" % w for w in ("0xAa", "0xBb"))
            differs = "difference only-target-accepts 0x 0x"
            fine = "call 0xBb 0 0x01020304 0x0a true true true"
            status, seen, said = self.outcome(start + ["sequence", owner, differs, "sequence", fine, other, differs,
                                                       "sequence", fine, fine, other, differs, "end"], None, 3)
            self.assertEqual(status, DIFFERENCE)
            d, = seen["differences"]
            # What a stranger can do comes before a shorter one that needs the owner.
            self.assertEqual((d["times"], len(d["calls"]), d["usesPrivileged"]), (3, 2, False))
            self.assertIn("a@x.org", said)
            self.assertEqual(self.outcome(start + ["sequence", other, differs], "forge failed")[0], INFRASTRUCTURE)

        def test_accepted_differences(self):
            start = ["actor 0xAa true", "actor 0xBb false", "sequence"]
            entry = {"function": "f()", "kind": "paid-differently", "when": "idle", "reason": "why"}
            both = "call 0xAa 0 0x01020304 0x0a true true true"
            idle = "0x" + b"idle".hex()
            taken = [both, "accepted paid-differently " + idle]
            # Accepted by both, but it was undone, so it compared nothing.
            status, seen, said = self.outcome(start + taken + ["end"], accepted=[entry])
            self.assertEqual((status, seen["accepted"][0]["times"]), (NOT_COVERED, 1))
            self.assertIn("accepted, 1 times: f(): paid-differently when idle (why)", said)
            self.assertEqual(self.outcome(start + taken + [both, "end"], accepted=[entry])[0], NONE)
            self.assertIn("never happened", self.outcome(start + [both, "end"], accepted=[entry])[2])
            # A call of the owner that was undone is not needed for what a stranger does after it.
            status, seen, _ = self.outcome(start + taken + ["call 0xBb 0 0x01020304 0x0a true false true",
                                                            "difference only-target-accepts 0x 0x", "end"],
                                           accepted=[entry])
            self.assertEqual((status, seen["differences"][0]["usesPrivileged"]), (DIFFERENCE, False))

        def test_reentering(self):
            start = ["actor 0xAa true", "actor 0xBb false", "sequence", "call 0xBb 0 0x01020304 0x0a true true true"]
            inside = "inside %s 0 0x01020304 0x0a %s true"
            for became in BECAME:
                status, seen, said = self.outcome(start + [inside % ("0xAa", became), "end"])
                self.assertEqual((status, seen["reentering"]),
                                 (NONE, {"f() inside f()": dict(dict.fromkeys(BECAME, 0), **{became: 1})}))
                self.assertIn("f() inside f(): tried 1 times", said)
            self.assertIn("not compared: calls from inside", self.outcome(start + ["end"])[2])
            differs = "difference reentering-differs 0x 0x"
            for who, privileged in (("0xAa", True), ("0xBb", False)):
                status, seen, said = self.outcome(start + [inside % (who, "accepted"), differs, "end"])
                d, = seen["differences"]
                self.assertEqual((status, d["inside"], d["usesPrivileged"]), (DIFFERENCE, "f()", privileged))
                self.assertIn("f(): reentering-differs with f() inside", said)
            start_ = start + [inside % ("0xAa", "accepted"), "nothing"]
            status, seen, said = self.outcome(start_ + ["end"])
            self.assertEqual((status, seen["reentering"]["f() inside f()"]), (NONE, dict(dict.fromkeys(BECAME, 0), nothing=1)))
            self.assertIn("tried 1 times; the target accepted 1 and refused 0", said)
            self.assertIn("in 1 of those that it accepted the model refuses", said)
            self.assertIn("not compared, the answers of: f()", said)
            # One of each: the number is not that of all.
            two = start_ + [start[-1], inside % ("0xAa", "refused")]
            self.assertIn(": in 1 of those that it accepted the model refuses", self.outcome(two + ["end"])[2])
            d, = self.outcome(two + ["difference paid-differently 0x 0x"])[1]["differences"]
            self.assertEqual([c["inside"]["became"] for c in d["calls"]], ["nothing", "refused"])
            # It may have changed something all the same, that shows later.
            d, = self.outcome(start_ + [start[-1], "difference paid-differently 0x 0x"])[1]["differences"]
            self.assertTrue(d["usesPrivileged"])
            # An account whose call was refused has done nothing.
            _, seen, _ = self.outcome(start + [inside % ("0xAa", "refused"), "difference paid-differently 0x 0x"])
            d, = seen["differences"]
            self.assertEqual((d["inside"], d["usesPrivileged"]), (None, False))
            _, seen, _ = self.outcome(start + ["inside 0xBb 0 0x01020304 0x0a accepted false"])
            self.assertEqual(seen["answersNotCompared"], ["f()"])
            # What is made from inside must be listed as well.
            with self.assertRaises(Stop):
                self.outcome(start + ["inside 0xBb 0 0x05060708 0x0a accepted true"])

        def test_shorten(self):
            def d(words, **more):
                return dict({"function": "f()", "kind": "k", "when": "", "usesPrivileged": False, "words": words,
                             "times": 5}, **more)

            def shows(needed, **more):
                def each(tries):
                    asked.append(len(tries))
                    # In order, and with others between them.
                    return [{"differences": [d(t, **dict(more, times=1))] if in_order(needed, t) else []}
                            for t in tries]
                return each

            def in_order(needed, words):
                it = iter(words)
                return all(n in it for n in needed)

            words = [str(i) for i in range(40)]
            for needed in (["39"], ["0"], ["3", "17", "39"], ["5", "6", "7"], words):
                asked = []
                e = shorten(d(words), shows(needed))
                self.assertEqual((e["words"], e["times"]), (needed, 5))
            for other in ({"kind": "x"}, {"function": "g()"}, {"when": "x"}, {"inside": "g()"}, {"usesPrivileged": True}):
                self.assertEqual(shorten(d(words), shows(["39"], **other))["words"], words, other)
            self.assertEqual(shorten(d(["1"]), None)["words"], ["1"])

        def test_what_is_said_of_the_target(self):
            start = ["actor 0xAa true", "sequence", "call 0xAa 0 0x01020304 0x0a true %s true"]
            for ok, more in (("true", []), ("false", ["difference only-target-accepts 0x 0x"])):
                _, _, said = self.outcome([ln % ok if "%" in ln else ln for ln in start] + more + ["end"])
                self.assertIn(NOT_PROOF, said)
                self.assertIn("has changed since", said)
                self.assertNotRegex(said.replace(NOT_PROOF, "").lower(), r"\b(safe|secure|verified|audited)\b")

    r = unittest.TextTestRunner(verbosity=1).run(unittest.defaultTestLoader.loadTestsFromTestCase(Tests))
    return 0 if r.wasSuccessful() and r.testsRun else 3


def stop(number, _):
    """Ends the script, but through every `finally`, so that nothing is left."""
    for n in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(n, signal.SIG_IGN)
    sys.exit(128 + number)


def main():
    if sys.argv[1:] == ["--self-test"]:
        return self_test()
    ap = argparse.ArgumentParser(prog="verum-hunt.py", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    for c in ("check", "run", "replay"):
        p = sub.add_parser(c)
        p.add_argument("case" if c == "replay" else "hunt")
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
        return hunt_(a.command, a.case if a.command == "replay" else a.hunt, getattr(a, "out", None), options)
    except Stop as e:
        print("%s: %s" % (e.status, e.detail))
        return EXIT[e.status]


if __name__ == "__main__":
    os.umask(0o077)
    for n in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(n, stop)
    try:
        sys.exit(main())
    except Exception:  # not a difference, which is what Python's own 1 would say
        try:
            print(Chain(os.environ.get("VERUM_HUNT_RPC_URL", "")).redact(traceback.format_exc()))
        except ValueError:
            print("the error is not shown, because it could have the RPC's URL in it")
        print("infrastructure: this script failed, so nothing was compared")
        sys.exit(3)
