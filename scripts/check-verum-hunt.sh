#!/bin/sh
# check-verum-hunt: test scripts/verum-hunt.py on a local chain.
#
# usage: scripts/check-verum-hunt.sh
#
# Deploys the targets of examples/verum-hunt to Anvil. The hunts must find the
# mistake in one and nothing in its corrected twin. Then it tries what the tool
# must refuse, and what must not be taken for a comparison. Uses Anvil's public
# development key, and no public network.
#
# Needs what verum-hunt.py needs, and `anvil`; skipped, with a notice, without
# Foundry. JOBS is how many hunts run at once (default 4).

set -eu

if ! command -v forge >/dev/null 2>&1 || ! command -v anvil >/dev/null 2>&1; then
  echo "Foundry not installed; skipping the tests of verum-hunt"
  exit 0
fi

ROOT=$(cd "$(dirname "$0")/.." && pwd)
if ! command -v reachc >/dev/null 2>&1; then
  PATH=$(dirname "$(cd "$ROOT/hs" && stack exec -- which reachc)"):$PATH
  export PATH
fi
python3 "$ROOT/scripts/verum-hunt.py" --self-test

T=$(mktemp -d)
ANVIL=""
cleanup() {
  [ -z "$ANVIL" ] || kill "$ANVIL" 2>/dev/null || true
  rm -rf "$T"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

PORT=$(python3 -c '
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])')
anvil --silent --port "$PORT" &
ANVIL=$!
n=0
until cast chain-id --rpc-url "http://127.0.0.1:$PORT" >/dev/null 2>&1; do
  n=$((n + 1))
  [ "$n" -lt 60 ] || { echo "anvil did not start" >&2; exit 1; }
  sleep 0.5
done

ROOT=$ROOT T=$T PORT=$PORT python3 - <<'PY'
import concurrent.futures
import http.server
import importlib.util
import json
import os
import shutil
import stat
import subprocess
import sys
import threading
import traceback
import urllib.request

ROOT, T = os.environ["ROOT"], os.environ["T"]
RPC = "http://127.0.0.1:%s" % os.environ["PORT"]
TOOL = os.path.join(ROOT, "scripts", "verum-hunt.py")
FIXTURE = os.path.join(ROOT, "examples", "verum-hunt", "10-multisig-treasury")
VERUM = os.path.join(ROOT, "examples", "verum", "10-multisig-treasury")
SOL = os.path.join(ROOT, "research/verum/evidence/solidity-tools/contracts/10-multisig-treasury")
# Anvil's first development account; its key is public.
KEY = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
DEV = "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"
OWNERS = ["0x00000000000000000000000000000000000A11CE", "0x0000000000000000000000000000000000000B0B",
          "0x00000000000000000000000000000000000CA401"]
APPROVE = "approve(uint256,address,uint256)"

spec = importlib.util.spec_from_file_location("verum_hunt", TOOL)
hunt = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(hunt)


def sh(*cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)
    if r.returncode:
        raise RuntimeError("%s: %s" % (cmd[:2], r.stderr[-800:]))
    return r.stdout.strip()


def rpc(method, *params):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": list(params)}).encode()
    with urllib.request.urlopen(urllib.request.Request(RPC, body, {"Content-Type": "application/json"})) as r:
        return json.loads(r.read()).get("result")


def deploy(contract, *args):
    out = sh("forge", "create", contract, "--root", T + "/deploy", "--rpc-url", RPC, "--private-key", KEY,
             "--broadcast", *(["--constructor-args", *args] if args else []))
    return next(ln.split()[-1] for ln in out.splitlines() if ln.startswith("Deployed to:"))


os.makedirs(T + "/deploy/src")
for n in ("Bad", "Good"):
    shutil.copy("%s/%s.sol" % (SOL, n), T + "/deploy/src")
with open(T + "/deploy/src/Other.sol", "w") as f:
    f.write("""// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
contract Forwards {
    fallback() external payable {
        (bool ok,) = address(0xdead).delegatecall(msg.data);
        require(ok);
    }
}
""")
BAD, GOOD = (deploy("src/%s.sol:%sMultisig" % (n, n), *OWNERS) for n in ("Bad", "Good"))
FORWARDS = deploy("src/Other.sol:Forwards")
with open(T + "/deploy/src/Good.sol") as f:
    good = f.read()
line = 'require(msg.sender != by, "a different owner approves");'
assert good.count(line) == 1
with open(T + "/deploy/src/Stuck.sol", "w") as f:
    f.write(good.replace("GoodMultisig", "StuckMultisig").replace(line, line + ' require(value > funds, "stuck");'))
sh("cast", "send", GOOD, "deposit()", "--value", "5", "--rpc-url", RPC, "--private-key", KEY)

STUCK = deploy("src/Stuck.sol:StuckMultisig", *OWNERS)
BAD_AGAIN = deploy("src/Bad.sol:BadMultisig", *OWNERS)


def rpc_block():
    return int(rpc("eth_blockNumber"), 16)


class Flaky(http.server.BaseHTTPRequestHandler):
    """The chain, until the hunt begins to call the target. Then an error with
    the URL in it."""

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        self.send_response(200)
        self.end_headers()
        if b"eth_getStorageAt" in body:
            url = "http://%s%s" % (self.headers["Host"], self.path)
            self.wfile.write(json.dumps({"jsonrpc": "2.0", "id": json.loads(body)["id"],
                                         "error": {"code": 1, "message": "no state for " + url}}).encode())
            return
        with urllib.request.urlopen(urllib.request.Request(RPC, body, {"Content-Type": "application/json"})) as r:
            self.wfile.write(r.read())

    def log_message(self, *args):
        pass


flaky = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Flaky)
flaky.daemon_threads = True
threading.Thread(target=flaky.serve_forever, daemon=True).start()
SECRET = "secret-of-the-rpc"


class Case:
    def __init__(self, name):
        self.dir = os.path.join(T, name)
        self.out = os.path.join(self.dir, "out")
        os.makedirs(self.dir)
        shutil.copy(FIXTURE + "/Adapter.sol", self.dir)
        with open(FIXTURE + "/good.json") as f:
            self.hunt = json.load(f)
        self.hunt["model"] = VERUM + "/index.verum"

    def adapter(self, act, extra=""):
        """An adapter that begins like the fixture's, with another act()."""
        with open(FIXTURE + "/Adapter.sol") as f:
            s = f.read()
        a, b = s.index("    function act("), s.index("    function sig(")
        s = s[:a] + "    function act(uint256 word) internal override { word; %s }\n\n" % act + s[b:] + extra
        with open(self.dir + "/Adapter.sol", "w") as f:
            f.write(s)

    def run(self, command="run", env=None, out=None, url=RPC):
        path = os.path.join(self.dir, "hunt.json")
        self.save()
        e = {**os.environ, "VERUM_HUNT_RPC_URL": url, "SEQUENCES": "40", **(env or {})}
        r = subprocess.run([sys.executable, TOOL, command, path] + ([out or self.out] if command == "run" else []),
                           env=e, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        self.said = r.stdout
        return r.returncode

    def save(self):
        with open(self.dir + "/hunt.json", "w") as f:
            json.dump(self.hunt, f)

    def replay(self):
        r = subprocess.run([sys.executable, TOOL, "replay", self.out + "/case.json"],
                           env=dict(os.environ, VERUM_HUNT_RPC_URL=RPC), stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, universal_newlines=True)
        self.said = r.stdout
        return r.returncode

    def report(self):
        with open(self.out + "/report.json") as f:
            return json.load(f)


def expect(c, code, want, *said):
    assert code == want, "exit %d, not %d:\n%s" % (code, want, c.said)
    for s in said:
        assert s in c.said, "%r was not said:\n%s" % (s, c.said)
    if want == 3 and "infrastructure" in c.said:
        assert not os.path.exists(c.out + "/report.json"), "an unfinished run left a report"


# The fixtures, as they are in the repository.


def fixture(name, address):
    c = Case(name)
    with open("%s/%s.json" % (FIXTURE, name)) as f:
        committed = json.load(f)
    assert committed["target"]["address"].lower() == address.lower(), "the fixture is deployed somewhere else"
    env = dict(os.environ, VERUM_HUNT_RPC_URL=RPC)
    r = subprocess.run([sys.executable, TOOL, "run", "%s/%s.json" % (FIXTURE, name), c.out], env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    c.said = r.stdout
    assert "This is not proof that the contract is safe." in c.said, c.said
    assert stat.S_IMODE(os.stat(c.out).st_mode) == 0o700
    assert stat.S_IMODE(os.stat(c.out + "/report.json").st_mode) == 0o600
    accepted, = c.report()["accepted"]
    assert accepted["times"] > 0 and "accepted, %d times" % accepted["times"] in c.said, c.said
    return c, r.returncode


def test_the_mistake_is_found():
    c, code = fixture("bad", BAD)
    expect(c, code, 1, "Check the model first")
    d, = c.report()["differences"]
    assert (d["function"], d["kind"]) == (APPROVE, "only-target-accepts"), d
    # The owner who approves is the one who proposed.
    proposal = [x for x in d["calls"] if x["function"].startswith("propose") and x["targetAccepts"]][-1]
    assert d["calls"][-1]["caller"] == proposal["caller"], d
    assert [x["function"] for x in d["calls"]] == ["propose(address,uint256)", APPROVE], "not the shortest"
    assert stat.S_IMODE(os.stat(c.out + "/case.json").st_mode) == 0o600
    expect(c, c.replay(), 1, "difference: %s: only-target-accepts" % APPROVE, "target accepts, model refuses")


def test_a_difference_is_shortened():
    c = Case("long")
    c.hunt["target"]["address"] = BAD
    # In the only sequence of this seed, the mistake shows at the 15th choice.
    expect(c, c.run(env={"SEED": "3", "SEQUENCES": "1"}), 1)
    d, = c.report()["differences"]
    assert 2 <= len(d["words"]) <= 8, d
    expect(c, c.replay(), 1)
    # Without any one of its steps, it does not show.
    with open(c.out + "/case.json") as f:
        case = json.load(f)
    for i in range(len(d["words"])):
        case["difference"]["words"] = d["words"][:i] + d["words"][i + 1:]
        with open(c.out + "/case.json", "w") as f:
            json.dump(case, f)
        expect(c, c.replay(), 3, "not-repeated")


def test_a_case_is_about_one_code():
    c = Case("replay")
    c.hunt["target"]["address"] = BAD
    expect(c, c.run(), 1)
    c.hunt["target"]["address"] = GOOD
    c.save()
    expect(c, c.replay(), 2, "the case is about code")
    # The same code somewhere else will do. A changed adapter is mentioned.
    c.hunt["target"].update(address=BAD_AGAIN, block=rpc_block())
    c.save()
    with open(c.dir + "/Adapter.sol", "a") as f:
        f.write("// changed\n")
    expect(c, c.replay(), 1, "note: the adapter has changed")
    with open(c.out + "/case.json", "w") as f:
        f.write("{}")
    expect(c, c.replay(), 2, "cannot be read as a case")


def test_accepting_one_circumstance_hides_no_other():
    # A treasury that refuses approvals that it should take, so the money is
    # stuck. The fixture's entry is about another circumstance.
    c = Case("stuck")
    c.hunt["target"].update(address=STUCK, block=rpc_block())
    expect(c, c.run(), 1, "%s: only-model-accepts, in" % APPROVE)
    # Without `when` the entry is too wide, and the report says so.
    del c.hunt["accepted"][0]["when"]
    shutil.rmtree(c.out)
    expect(c, c.run(), 3, "not-covered", "whenever")


def test_without_accepting_it_the_difference_is_reported():
    c = Case("not-accepted")
    del c.hunt["accepted"]
    expect(c, c.run(), 1, "only-model-accepts when nothing is proposed")


def test_the_corrected_contract_agrees():
    c, code = fixture("good", GOOD)
    expect(c, code, 0, "no-difference-found")
    assert not c.report()["differences"]
    assert all(x["accepted"] and x["refused"] for n, x in c.report()["compared"]["calls"].items() if n != "deposit()")


def test_the_adapter_does_not_name_the_mistake():
    with open(FIXTURE + "/Adapter.sol") as f:
        s = f.read().lower()
    assert not any(w in s for w in ("bad", "self-approv", "own payment", "different owner", "proposer"))


# Nothing is sent.


def signed():
    nonce = sh("cast", "nonce", DEV, "--rpc-url", RPC)
    return sh("cast", "mktx", OWNERS[0], "--value", "1", "--private-key", KEY, "--rpc-url", RPC, "--nonce", nonce,
              "--gas-limit", "21000", "--gas-price", "3000000000", "--priority-gas-price", "1")


def state():
    return rpc("eth_blockNumber"), rpc("eth_getTransactionCount", DEV, "latest"), rpc("eth_getBalance", OWNERS[0], "latest")


def alone_nothing_is_sent():
    """Runs by itself, because it changes the chain at the end."""
    tx, before = signed(), state()
    c = Case("sends")
    c.adapter("""
        Rpc(address(vm)).rpc(vm.envString("HUNT_RPC"), "eth_sendRawTransaction", "[\\"%s\\"]");""" % tx, """
interface Rpc { function rpc(string calldata url, string calldata method, string calldata params) external; }
""")
    expect(c, c.run(), 3, "refused: eth_sendRawTransaction")
    read = {"jsonrpc": "2.0", "id": 1, "method": "eth_chainId", "params": []}
    send = {"jsonrpc": "2.0", "id": 2, "method": "eth_sendRawTransaction", "params": [tx]}
    with hunt.Relay(hunt.Chain(RPC)) as relay:
        for body in (send, [send], [read, send], [send, read]):
            with urllib.request.urlopen(urllib.request.Request(relay.url, json.dumps(body).encode())) as r:
                assert "result" not in r.read().decode()
    assert state() == before, "the chain has changed"
    # The transaction was good: without the relay it is accepted.
    rpc("eth_sendRawTransaction", tx)
    assert state() != before, "the transaction is not valid, so this test shows nothing"


def test_no_key_reaches_a_child():
    c = Case("env")
    os.makedirs(c.dir + "/bin")
    for t in ("forge", "reachc", "cast"):
        with open("%s/bin/%s" % (c.dir, t), "w") as f:
            f.write('#!/bin/sh\nenv >>"%s/env"\nexec "%s" "$@"\n' % (c.dir, shutil.which(t)))
        os.chmod("%s/bin/%s" % (c.dir, t), 0o755)
    code = c.run(env={"PATH": c.dir + "/bin:" + os.environ["PATH"], "AA_DEPLOYER_KEY": KEY, "FOUNDRY_FFI": "true",
                      "ETHERSCAN_API_KEY": "x"}, url=RPC + "/?key=" + SECRET)
    expect(c, code, 0)
    with open(c.dir + "/env") as f:
        env = f.read()
    assert "HUNT_RPC=http://127.0.0.1:" in env
    for s in (KEY[2:], "AA_DEPLOYER_KEY", "FOUNDRY_FFI", "ETHERSCAN", SECRET):
        assert s not in env, s


# What is not a comparison is not reported as one.


def test_no_calls():
    c = Case("no-calls")
    c.adapter("")
    expect(c, c.run(), 3, "not-covered")


def test_refused_calls_only():
    c = Case("refused-calls")
    c.adapter("""both(stranger, 0, abi.encodeWithSignature("propose(address,uint256)", a, 1),
        abi.encodeWithSignature("Owner_propose(address,uint256)", a, 1), true);""")
    expect(c, c.run(), 3, "not-covered", "propose(address,uint256)")


def test_a_broken_adapter():
    c = Case("broken")
    c.adapter('require(word % 3 > 0, "a mistake in the adapter");')
    expect(c, c.run(), 3, "infrastructure", "a mistake in the adapter")


def test_the_rpc_fails():
    c = Case("rpc-fails")
    url = "http://127.0.0.1:%d/v2/%s" % (flaky.server_address[1], SECRET)
    expect(c, c.run(url=url), 3, "infrastructure", "no state for")
    assert not os.listdir(c.out), os.listdir(c.out)
    assert SECRET not in c.said, c.said


def test_another_starting_state():
    c = Case("start")
    c.hunt["target"]["block"] = 4
    expect(c, c.run(), 3, "cannot-attach", "hold different amounts")


def test_an_unproved_model():
    c = Case("unproved")
    shutil.copy(VERUM + "/rejected-one-owner.verum", c.dir + "/index.verum")
    os.makedirs(c.dir + "/build")
    for d in (c.dir, c.dir + "/build"):
        with open(d + "/index.main.verify.json", "w") as f:
            json.dump({"vr_verified": True, "vr_theoremCount": 87}, f)
    c.hunt["model"] = "index.verum"
    expect(c, c.run(), 3, "model-rejected", "line 52: assertion", "two owners agreed")


def test_a_model_that_is_not_only_verum():
    c = Case("not-verum")
    c.hunt["model"] = os.path.join(ROOT, "hs", "t", "n", "verum_only_import_module.verum")
    expect(c, c.run(), 3, "model-rejected", "import")


# What is refused.


def test_an_old_compiler():
    c = Case("old")
    os.makedirs(c.dir + "/bin")
    with open(c.dir + "/bin/reachc", "w") as f:
        f.write("#!/bin/sh\necho 'reachc 0.1.15 - Reach compiler'\n")
    os.chmod(c.dir + "/bin/reachc", 0o755)
    expect(c, c.run(env={"PATH": c.dir + "/bin:" + os.environ["PATH"]}), 2, "0.1.15")


def test_a_function_that_is_not_listed():
    c = Case("unlisted")
    del c.hunt["functions"]["count()"]
    for command in ("check", "run"):
        expect(c, c.run(command), 2, "0x06661abd")


def test_another_chain():
    c = Case("chain")
    c.hunt["target"]["chainId"] = 1
    c.hunt["authority"] = {"kind": "historical", "url": "https://example.org/post-mortem"}
    expect(c, c.run("check"), 2, "chain 31337")


def test_no_code():
    c = Case("no-code")
    c.hunt["target"]["address"] = "0x" + "12" * 20
    expect(c, c.run("check"), 2, "no code")
    c.hunt["target"].update(address=GOOD, block=1)
    expect(c, c.run("check"), 2, "no code")


def test_delegation():
    c = Case("delegation")
    c.hunt["target"].update(address=FORWARDS, block=3)
    expect(c, c.run("check"), 2, "DELEGATECALL")
    c.hunt["assumptions"] = {"delegatecall": "it runs nothing that matters here"}
    expect(c, c.run("check"), 0, "ready")


def test_refusals_ask_nothing_of_the_chain():
    # Nothing listens there, so a request would give `infrastructure`.
    for name, change, out in (
        ("authority", {"authority": {"kind": "programme"}}, None), ("block", {"target": {"block": "latest"}}, None),
        ("tree", {"authority": {"kind": "own"}, "disclosure": "me"}, ROOT + "/examples/verum-hunt/finding"),
    ):
        c = Case("silent-" + name)
        for k, v in change.items():
            c.hunt[k] = dict(c.hunt[k], **v) if k == "target" else v
        expect(c, c.run(url="http://127.0.0.1:9", out=out), 2, "wrong-use")
        assert not out or not os.path.exists(out)
    c = Case("silent-control")
    expect(c, c.run(url="http://127.0.0.1:9"), 3, "infrastructure")


def attempt(name, f):
    try:
        f()
        return True, "ok   " + name
    except Exception:
        return False, "FAIL %s\n%s" % (name, traceback.format_exc())


tests = [(n[5:], f) for n, f in list(globals().items()) if n.startswith("test_")]
bad = 0
with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
    for ok, said in pool.map(lambda t: attempt(*t), tests):
        bad += not ok
        print(said, flush=True)
ok, said = attempt("nothing_is_sent", alone_nothing_is_sent)
bad += not ok
print(said)
sys.exit("%d tests failed" % bad if bad else 0)
PY
