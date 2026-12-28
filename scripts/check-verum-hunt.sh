#!/bin/sh
# check-verum-hunt: test scripts/verum-hunt.py on a local chain.
#
# usage: scripts/check-verum-hunt.sh
#
# Deploys the targets of examples/verum-hunt to Anvil. The hunts must find the
# mistakes and nothing in the corrected twins. Then it tries what the tool
# must refuse, and what must not be taken for a comparison. Uses Anvil's public
# development keys, and no public network.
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
import hashlib
import http.server
import importlib.util
import json
import os
import shutil
import signal
import stat
import subprocess
import sys
import threading
import time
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
# The second one deploys the vaults, so that their addresses stay the same.
KEY2 = "0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d"
# The third deploys what is in live-vault, and has the tokens; it and the second
# and fourth are who used the vault before.
KEY3 = "0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a"
KEY4 = "0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6"
RICH, EARLIER, EARLIER_TOO = ("0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC", "0x70997970C51812dc3A010C7d01b50e0d17dc79C8",
                              "0x90F79bf6EB2c4f870365E785982E1f101E93b906")
LIVE = os.path.join(ROOT, "examples", "verum-hunt", "live-vault")
VAULT = os.path.join(ROOT, "examples", "verum-hunt", "reentrancy-vault")
CONTROL = os.path.join(ROOT, "research/verum/evidence/solidity-tools/contracts/control")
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


def deploy(contract, *args, key=KEY):
    out = sh("forge", "create", contract, "--root", T + "/deploy", "--rpc-url", RPC, "--private-key", key,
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

for n, path in (("BadVault", CONTROL + "/Bad.sol"), ("GoodVault", CONTROL + "/Good.sol"),
                ("AllowsVault", VAULT + "/Allows.sol")):
    shutil.copy(path, "%s/deploy/src/%s.sol" % (T, n))
VAULTS = {n: deploy("src/%s.sol:%s" % (n, n), key=KEY2) for n in ("BadVault", "GoodVault", "AllowsVault")}



def send(key, to, *call):
    sh("cast", "send", to, *call, "--rpc-url", RPC, "--private-key", key)


def fill(vault):
    """Two people put 1000 tokens in it, together."""
    for key, n in ((KEY2, "700"), (KEY4, "300")):
        send(key, COIN, "approve(address,uint256)", vault, n)
        send(key, vault, "deposit(uint256)", n)


for n in ("Vault", "Proxy", "Coin"):
    shutil.copy("%s/%s.sol" % (LIVE, n), T + "/deploy/src/Live%s.sol" % n)
COIN = deploy("src/LiveCoin.sol:Coin", key=KEY3)
GOOD_CODE, BAD_CODE = (deploy("src/LiveVault.sol:" + n, COIN, key=KEY3) for n in ("GoodVault", "BadVault"))
PROXIES = {n: deploy("src/LiveProxy.sol:Proxy", at, key=KEY3) for n, at in (("good", GOOD_CODE), ("bad", BAD_CODE))}
for who, n in ((RICH, 10 ** 24), (EARLIER, 10 ** 6), (EARLIER_TOO, 10 ** 6)):
    send(KEY3, COIN, "mint(address,uint256)", who, str(n))
for n in PROXIES:
    fill(PROXIES[n])
assert int(rpc("eth_blockNumber"), 16) == 23, "the block of the fixtures in live-vault is another one"

# The corrected contract, each with one change. The first ones are mistakes that
# must be found: the function and the kind of difference.
PAY = "payable(to).transfer(value);"
ONLY = 'require(isOwner(msg.sender), "only an owner");'
END = "        return funds;\n    }\n}"
SWEEP = "payable(msg.sender).transfer(address(this).balance);"
MISTAKES = {
    "Frozen": ("deposit()", "only-model-accepts",
               [("        funds += msg.value;", '        require(msg.sender != c, "frozen");\n        funds += msg.value;')]),
    "Misdirected": (APPROVE, "paid-differently", [(PAY, "payable(b).transfer(value);")]),
    "Leaks": (APPROVE, "holds-differently",
              [(PAY, PAY + " if (address(this).balance > 0) payable(address(0xdead)).transfer(1);")]),
    "Misreports": ("propose(address,uint256)", "different-answer", [("return ++count;", "++count; return 7;")]),
    # The model has one view that tells the block it began in. No block passes here.
    "Misdates": ("propose(address,uint256)", "different-view",
                 [(END, END[:-1] + "    function began() external view returns (uint256) { return block.number - count / 2; }\n}")]),
    # The proposer is forgotten when the transaction ends, so nothing is ever paid.
    "Forgets": (APPROVE, "only-model-accepts",
                [("    address by;\n", ""), ("(by, payee, amount) = (msg.sender, payee_, amount_);",
                                             "set(msg.sender); (payee, amount) = (payee_, amount_);"),
                 ("        by = address(0);", "        set(address(0));"),
                 ("        require(by != address(0)", "        address by = get();\n        require(by != address(0)"),
                 (END, END[:-1] + """    function set(address x) private { assembly { tstore(0, x) } }
    function get() private view returns (address x) { assembly { x := tload(0) } }
}""")]),
    # Calls the test again, to make it forget what it has found.
    "Interferes": (APPROVE, "paid-differently",
                   [(PAY, "payable(b).transfer(value);"), ("        funds += msg.value;", """        funds += msg.value;
        (bool ok,) = 0x7FA9385bE102ac3EAc297483Dd6233D62b3e1496.call(abi.encodeWithSignature("test_hunt()")); ok;""")]),
}
OTHERS = {
    "OnlyAccounts": [("        funds += msg.value;", '        require(msg.sender == tx.origin, "no contracts");\n        funds += msg.value;'),
                     (ONLY + "\n        (by,", 'require(msg.sender == tx.origin, "no contracts"); ' + ONLY + "\n        (by,")],
    "Fallback": [(END, END[:-1] + "    fallback() external payable { %s }\n}" % SWEEP)],
    "Receive": [(END, END[:-1] + "    receive() external payable { %s }\n}" % SWEEP)],
    "Upgraded": [],
}


def variant(name, changes):
    with open(SOL + "/Good.sol") as f:
        s = f.read().replace("GoodMultisig", name)
    for a, b_ in changes:
        assert s.count(a) == 1, (name, a)
        s = s.replace(a, b_)
    with open("%s/deploy/src/%s.sol" % (T, name), "w") as f:
        f.write(s)


for n, x in list(MISTAKES.items()) + list(OTHERS.items()):
    variant(n, x[2] if n in MISTAKES else x)
AT = {n: deploy("src/%s.sol:%s" % (n, n), *OWNERS) for n in list(MISTAKES) + list(OTHERS)}
# The vault that allows reentering, with changes: `lock` refuses a second call, and
# with `late` Solidity refuses the first one if there was a second.
with open(VAULT + "/Allows.sol") as f:
    allows = f.read()
ZERO, SENT = "        balances[msg.sender] = 0;\n", '        require(ok, "refused");\n'
NONE_LEFT, QUIET = '        require(amount > 0, "nothing to withdraw");\n', "        if (amount == 0) return;\n"
LOCK = "        require(!locked);\n        locked = true;\n"
VARIANTS = {
    "Locked": [("    function deposit", "    bool locked;\n\n    function deposit"),
               ("payable {\n", "payable {\n        require(!locked);\n"), (ZERO, ZERO + LOCK),
               (SENT, SENT + "        locked = false;\n")],
    "Late": [(ZERO, ""), (SENT, SENT + "        balances[msg.sender] -= amount;\n")],
    # The sum that was there before the payment is put back, so a deposit from inside is lost.
    "Forgetful": [(ZERO, "        uint256 left = 0;\n" + ZERO), (SENT, SENT + "        balances[msg.sender] = left;\n")],
    # The usual answer, unless there was a deposit from inside: then with that added.
    "Answers": [("withdraw() external {", "withdraw() external returns (uint256) {"),
                (SENT, SENT + "        return amount + balances[msg.sender];\n")],
    # Tries to change what the account with code will do. That address is the
    # one Foundry gives it; without code there, every deposit would be refused.
    "Meddles": [("payable {\n", """payable {
        (bool ok,) = 0x2e234DAe75C793f67A35089C9d99245E1C58470b.call(
            abi.encodeWithSignature("plan(address,uint256,bytes)", address(0xdead), 0, ""));
        require(!ok, "it takes orders from others");
""")],
    # Does nothing instead of refusing: correctly; paid before the update; and
    # with a loss to somebody else.
    "Silent": [(NONE_LEFT, QUIET)],
    "SilentLate": [(ZERO, ""), (NONE_LEFT, QUIET), (SENT, SENT + ZERO)],
    "SilentHurts": [(NONE_LEFT, QUIET.replace("return;", "{ balances[address(0xA11CE)] /= 2; return; }"))],
    # What it does shows later, or nowhere: it writes something down, also in
    # a contract of its own. A lock is as it was at the end.
    "SilentStores": [("    function deposit", "    uint256 asked;\n\n    function deposit"),
                     (NONE_LEFT, QUIET.replace("return;", "{ asked++; return; }"))],
    "SilentCreates": [("contract SilentCreates", "contract Empty {}\n\ncontract SilentCreates"),
                      (NONE_LEFT, QUIET.replace("return;", "{ new Empty(); return; }"))],
    "SilentLocks": [("    function deposit", "    uint256 locked;\n\n    function deposit"),
                    (NONE_LEFT, QUIET.replace("return;", "{ locked++; (bool b,) = msg.sender.call(\"\"); locked--; require(b); return; }"))],
    # It loses ether to somebody who is not watched; and the first call answers
    # something else because of the one inside.
    "SilentBurns": [(NONE_LEFT, QUIET.replace(
        "return;", "{ if (address(this).balance > 0) payable(address(0xdead)).transfer(1); return; }"))],
    "SilentAnswers": [("    function withdraw() external {", "    uint256 quiet;\n\n    function withdraw() external "
                       "returns (uint256) {\n        uint256 was = quiet;"),
                      (NONE_LEFT, QUIET.replace("return;", "{ quiet++; return 0; }")),
                      (SENT, SENT + "        return amount + quiet - was;\n")],
    # The same with ether sent along, which it keeps or gives back.
    "SilentKeeps": [("withdraw() external", "withdraw() external payable"), (NONE_LEFT, QUIET)],
    "SilentReturns": [("withdraw() external", "withdraw() external payable"),
                      (NONE_LEFT, QUIET.replace("return;", "{ payable(msg.sender).transfer(msg.value); return; }"))],
    "Overpays": [("value: amount", "value: amount > 50 ? amount - 1 : amount")],
}
for n, changes in VARIANTS.items():
    s = allows.replace("AllowsVault", n)
    for a, b_ in changes:
        assert s.count(a) == 1, (n, a)
        s = s.replace(a, b_)
    with open("%s/deploy/src/%s.sol" % (T, n), "w") as f:
        f.write(s)
    AT[n] = deploy("src/%s.sol:%s" % (n, n), key=KEY2)
TAP = """verum 0.1
protocol main {
  setOptions({ connectors: [ETH] })
  participant Deployer { }
  api Anyone by anyone { give: (UInt) -> (), take: (UInt) -> () }
  Deployer publishes () {
    reduce (funds = 0)
      invariant balance() == funds
      while true {
        on api Anyone.give(n)
          checking { check(n <= UInt.max - funds, "full") }
          paying n
          as k {
          k(())
          next funds + n
        }
        on api Anyone.take(n)
          checking { check(n <= 10 and n <= funds, "too much") }
          as k {
          transfer n to this
          k(())
          next funds - n
        }
      }
  }
}
"""
TAP_ADAPTER = """// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
import "../Hunt.sol";
contract Adapter is Hunt {
    address r;
    function attach() internal override {
        r = reenterer(false);
        deployModel(address(0xA11CE), 0, abi.encode(0));
    }
    function act(uint256 word) internal override {
        uint256 n = pick(word, 1, 12);
        uint256 m = pick(word, 2, 12);
        if (pick(word, 0, 2) == 0) {
            both(r, n, abi.encodeWithSignature("give()"), abi.encodeWithSignature("Anyone_give(uint256)", n), false);
            return;
        }
        reenter(r, 0, take("take(uint256)", m), take("Anyone_take(uint256)", m), false);
        both(r, 0, take("take(uint256)", n), take("Anyone_take(uint256)", n), false);
    }
    function take(string memory f, uint256 n) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, n);
    }
}
"""
# The second one keeps a part of what is taken from inside, for somebody else.
for n, pays in (("Taps", "n"), ("Drips", "inside && n > 1 ? n - 1 : n")):
    with open("%s/deploy/src/%s.sol" % (T, n), "w") as f:
        f.write("""// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
contract %s {
    bool inside;
    function give() external payable {}
    function take(uint256 n) external {
        require(n <= 10 && n <= address(this).balance);
        uint256 pays = %s;
        if (pays < n) payable(address(0xdead)).transfer(n - pays);
        bool before = inside;
        inside = true;
        (bool ok,) = msg.sender.call{value: pays}("");
        require(ok);
        inside = before;
    }
}
""" % (n, pays))
    AT[n] = deploy("src/%s.sol:%s" % (n, n), key=KEY2)
# The vault that is in use, with other mistakes, and with a token that is not plain.
with open(LIVE + "/Vault.sol") as f:
    live = f.read().split("// The same, but")[0]
with open(LIVE + "/Coin.sol") as f:
    coin = f.read()
PAYS, TAKES = "token.transfer(msg.sender, amount)", "        balanceOf[msg.sender] += amount;\n        require(token"
MOVES = "        balanceOf[to] += amount;\n        return true;"
LIVES = {
    "PaysLess": [(PAYS, "token.transfer(msg.sender, amount > 50 ? amount - 1 : amount)")],
    "LosesTokens": [(PAYS, PAYS + ' && token.transfer(address(0xdead), 1)')],
    # Moves what belongs to one earlier user to another, so the sum is right.
    "Shuffles": [(TAKES, "        if (balanceOf[%s] > 0) (balanceOf[%s]--, balanceOf[%s]++);\n" % (
        EARLIER, EARLIER, EARLIER_TOO) + TAKES)],
}
COINS = {
    "Fee": [(MOVES, MOVES.replace("+= amount", "+= amount - amount / 100"), 2)],
    "FeeOnTaking": [("        balanceOf[from] -= amount;\n        balanceOf[to] += amount;",
                     "        balanceOf[from] -= amount;\n        balanceOf[to] += amount - amount / 100;", 1)],
    "Rounds": [(MOVES, MOVES.replace("+= amount", "+= amount / 2 * 2"), 2)],
    "Grows": [("mapping(address => uint256) public balanceOf;", """mapping(address => uint256) shares;
    function balanceOf(address who) external view returns (uint256) { return shares[who] + shares[who] * ((block.timestamp - start) / 1 hours) / 1e5; }
    uint256 start = block.timestamp;""", 1), ("        balanceOf[", "        shares[", 5)],
}
for n, changes in LIVES.items():
    s = live.replace("GoodVault", n)
    for a, b_ in changes:
        assert s.count(a) == 1, (n, a)
        s = s.replace(a, b_)
    with open("%s/deploy/src/%s.sol" % (T, n), "w") as f:
        f.write(s)
    AT[n] = deploy("src/LiveProxy.sol:Proxy", deploy("src/%s.sol:%s" % (n, n), COIN, key=KEY3), key=KEY3)
    fill(AT[n])
for n, changes in COINS.items():
    s = coin.replace("contract Coin", "contract " + n)
    for a, b_, times in changes:
        assert s.count(a) == times, (n, a, s.count(a))
        s = s.replace(a, b_)
    with open("%s/deploy/src/%s.sol" % (T, n), "w") as f:
        f.write(s)
    AT[n] = deploy("src/%s.sol:%s" % (n, n), key=KEY3)
    send(KEY3, AT[n], "mint(address,uint256)", RICH, str(10 ** 24))
# EIP-1167: a proxy without storage, that always runs the same code.
minimal = "0x3d602d80600a3d3981f3363d3d373d3d3d363d73%s5af43d82803e903d91602b57fd5bf3" % GOOD_CODE[2:].lower()
AT["Minimal"] = json.loads(sh("cast", "send", "--json", "--rpc-url", RPC, "--private-key", KEY3, "--create", minimal))["contractAddress"]
fill(AT["Minimal"])
AT["RunsForwards"] = deploy("src/LiveProxy.sol:Proxy", FORWARDS, key=KEY3)
AT["RunsNothing"] = deploy("src/LiveProxy.sol:Proxy", "0x" + "12" * 20, key=KEY3)
# Upgraded after BLOCK, to the vault with the mistake.
AT["Replaced"] = deploy("src/LiveProxy.sol:Proxy", GOOD_CODE, key=KEY3)
fill(AT["Replaced"])
AT["TapsBefore"] = deploy("src/Taps.sol:Taps", key=KEY2)
send(KEY, AT["TapsBefore"], "give()", "--value", "500")
# Holds ether and tokens.
both = """// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
interface IERC20 {
    function balanceOf(address who) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}
contract Both {
    function give() external payable {}
    function take(uint256 n) external {
        require(n <= address(this).balance);
        (bool ok,) = msg.sender.call{value: n}("");
        require(ok);
    }
    function put(uint256 n) external {
        IERC20 coin = IERC20(COIN);
        MORE
        require(coin.transferFrom(msg.sender, address(this), n));
    }
}
"""
# With too many tokens asked for, two do not refuse: they take one from the
# caller, or lose one of their own.
for n, more in (("Both", ""),
                ("BothTakes", "if (n > 50) { coin.transferFrom(msg.sender, address(0xdead), 1); return; }"),
                ("BothLoses", "if (n > 50) { if (coin.balanceOf(address(this)) > 0) coin.transfer(address(0xdead), 1); return; }")):
    with open("%s/deploy/src/%s.sol" % (T, n), "w") as f:
        f.write(both.replace("contract Both", "contract " + n).replace("COIN", COIN).replace("MORE", more))
    AT[n] = deploy("src/%s.sol:%s" % (n, n), key=KEY3)
BLOCK = int(rpc("eth_blockNumber"), 16)
rpc("anvil_mine", "0x1")
send(KEY3, AT["Replaced"], "upgradeTo(address)", BAD_CODE)
UPGRADED = int(rpc("eth_blockNumber"), 16)
rpc("anvil_setCode", AT["Upgraded"], rpc("eth_getCode", BAD, "latest"))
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


class Inconsistent(http.server.BaseHTTPRequestHandler):
    """Gives the code of the bad contract to the tool, which asks twice, and
    then the code of the good one to Foundry."""
    asked = 0

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        with urllib.request.urlopen(urllib.request.Request(RPC, body, {"Content-Type": "application/json"})) as r:
            answer = json.loads(r.read())
        ask = json.loads(body)
        if ask["method"] == "eth_getCode" and ask["params"][0].lower() == BAD.lower():
            Inconsistent.asked += 1
            if Inconsistent.asked > 2:
                answer["result"] = rpc("eth_getCode", GOOD, "latest")
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps(answer).encode())

    def log_message(self, *args):
        pass


inconsistent = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Inconsistent)
inconsistent.daemon_threads = True
threading.Thread(target=inconsistent.serve_forever, daemon=True).start()
flaky = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Flaky)
flaky.daemon_threads = True
threading.Thread(target=flaky.serve_forever, daemon=True).start()
SECRET = "secret-of-the-rpc"


class Case:
    def __init__(self, name, target=None):
        self.dir = os.path.join(T, name)
        self.out = os.path.join(self.dir, "out")
        os.makedirs(self.dir)
        shutil.copy(FIXTURE + "/Adapter.sol", self.dir)
        with open(FIXTURE + "/good.json") as f:
            self.hunt = json.load(f)
        self.hunt["model"] = VERUM + "/index.verum"
        if target:
            self.hunt["target"].update(address=AT[target], block=BLOCK)

    def edit(self, *changes):
        with open(self.dir + "/Adapter.sol") as f:
            s = f.read()
        for a, b_ in changes:
            assert s.count(a) == 1, a
            s = s.replace(a, b_)
        with open(self.dir + "/Adapter.sol", "w") as f:
            f.write(s)

    def adapter(self, act, extra=""):
        """An adapter that begins like the fixture's, with another act()."""
        with open(FIXTURE + "/Adapter.sol") as f:
            s = f.read()
        a, b = s.index("    function act("), s.index("    function sig(")
        s = s[:a] + "    function act(uint256 word) internal override { word; %s }\n\n" % act + s[b:] + extra
        with open(self.dir + "/Adapter.sol", "w") as f:
            f.write(s)

    def run(self, command="run", env=None, out=None, url=RPC, tool=TOOL, then=None):
        path = os.path.join(self.dir, "hunt.json")
        self.save()
        e = {**os.environ, "VERUM_HUNT_RPC_URL": url, "SEQUENCES": "40", **(env or {})}
        r = subprocess.Popen([sys.executable, tool, command, path] + ([out or self.out] if command == "run" else []),
                             env=e, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        if then:
            then(r)
        try:
            self.said, _ = r.communicate(timeout=300)
        except subprocess.TimeoutExpired:
            r.kill()
            raise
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


def fixture(name, address, where=FIXTURE):
    c = Case(os.path.basename(where) + "-" + name)
    with open("%s/%s.json" % (where, name)) as f:
        committed = json.load(f)
    assert committed["target"]["address"].lower() == address.lower(), "the fixture is deployed somewhere else"
    env = dict(os.environ, VERUM_HUNT_RPC_URL=RPC)
    r = subprocess.run([sys.executable, TOOL, "run", "%s/%s.json" % (where, name), c.out], env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    c.said = r.stdout
    assert "This is not proof that the contract is safe." in c.said, c.said
    assert stat.S_IMODE(os.stat(c.out).st_mode) == 0o700
    assert stat.S_IMODE(os.stat(c.out + "/report.json").st_mode) == 0o600
    for accepted in c.report()["accepted"]:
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


def finds(name):
    function, kind, _ = MISTAKES[name]
    c = Case("finds-" + name, name)
    if kind == "different-view":
        c.edit(("    function act(", """    function look() internal override {
        same(sig("began()"), sig("_reachCreationTime()"));
    }

    function act("""))
        c.hunt["functions"]["began()"] = "view"
    expect(c, c.run(), 1)
    assert (function, kind) in [(d["function"], d["kind"]) for d in c.report()["differences"]], c.said
    # Shortened and made again as transactions too.
    expect(c, c.replay(), 1)


def test_a_case_says_when_time_passes():
    c = Case("waits", "Frozen")
    c.edit(("        address who = actors[", "        wait(2, 24);\n        address who = actors["))
    expect(c, c.run(), 1)
    expect(c, c.replay(), 1, "2 blocks and 24 seconds pass")


# One by one, so that each kind of difference is known to be seen.
for n in MISTAKES:
    globals()["test_finds_" + n] = lambda n=n: finds(n)


def test_a_contract_that_only_accounts_may_call():
    c = Case("only-accounts", "OnlyAccounts")
    expect(c, c.run(), 0, "no-difference-found")


def test_calls_to_functions_that_are_not_there():
    # A fallback also takes what has no data, if there is no `receive`.
    for target, names in (("Fallback", ["fallback", "receive"]), ("Receive", ["receive"])):
        c = Case("accepts-" + target, target)
        expect(c, c.run(), 3, "not-covered", "List: " + ", ".join(names))
        c = Case("lists-" + target, target)
        for name in names:
            c.hunt["functions"][name] = {"ignored": "anyone can take everything, as is known"}
        expect(c, c.run(), 0, "as is known")


def test_a_listed_function_that_is_not_found():
    c = Case("not-found")
    c.hunt["functions"]["sweep()"] = {"ignored": "why not"}
    expect(c, c.run("check"), 2, "sweep()", "assumptions.selectors")
    c.hunt["assumptions"] = {"selectors": "read from the source"}
    expect(c, c.run("check"), 0)


def test_an_answer_that_is_not_compared_is_named():
    c = Case("no-answer", "Misreports")
    c.edit(("""abi.encodeWithSignature("Owner_propose(address,uint256)", to, n),
                    true""", """abi.encodeWithSignature("Owner_propose(address,uint256)", to, n),
                    false"""))
    expect(c, c.run(), 0, "not compared, the answers of: propose(address,uint256)")


def test_the_report_names_the_code():
    c = Case("upgraded", "Upgraded")
    expect(c, c.run(), 0, "has changed since")
    code = rpc("eth_getCode", AT["Upgraded"], hex(BLOCK))
    assert code != rpc("eth_getCode", AT["Upgraded"], "latest")
    t = c.report()["target"]
    assert (t["codeHash"], t["codeChangedSince"]) == (sh("cast", "keccak", code), True), t


def test_the_rpc_gives_two_codes():
    c = Case("two-codes")
    with open(FIXTURE + "/bad.json") as f:
        c.hunt["target"] = json.load(f)["target"]
    expect(c, c.run(url="http://127.0.0.1:%d" % inconsistent.server_address[1]), 3, "infrastructure", "gave Foundry other code")


def test_a_password_in_the_url():
    c = Case("password")
    expect(c, c.run(url=RPC.replace("//", "//me:%s@" % SECRET)), 2, "not supported")
    assert SECRET not in c.said, c.said


def test_the_adapter_does_not_name_the_mistake():
    with open(FIXTURE + "/Adapter.sol") as f:
        s = f.read().lower()
    assert not any(w in s for w in ("bad", "self-approv", "own payment", "different owner", "proposer"))


# Reentering.


class VaultCase(Case):
    def __init__(self, name, target):
        super().__init__(name)
        shutil.copy(VAULT + "/Adapter.sol", self.dir)
        with open(VAULT + "/bad.json") as f:
            self.hunt = json.load(f)
        self.hunt["model"] = VAULT + "/index.verum"
        self.hunt["target"].update(address=AT[target] if target in AT else VAULTS[target], block=BLOCK)


WITHDRAW, DEPOSIT = "withdraw() inside withdraw()", "deposit() inside withdraw()"


def became(c, pair):
    """What became of the calls from inside, without what did not happen."""
    return {k for k, n in c.report()["compared"]["reentering"][pair].items() if n}


def test_reentering_the_control_is_found():
    c, code = fixture("bad", VAULTS["BadVault"], VAULT)
    expect(c, code, 1, "withdraw(): reentering-differs with withdraw() inside")
    found = c.report()["differences"]
    # Nothing is wrong without reentering.
    assert {(d["function"], d["kind"], d["inside"]) for d in found} == {
        ("withdraw()", "reentering-differs", "withdraw()"), ("withdraw()", "reentering-differs", "deposit()")}, found
    assert not any(d["usesPrivileged"] for d in found)
    d = next(d for d in found if d["inside"] == "withdraw()")
    # Somebody else's deposit, one's own, and the theft.
    assert [x["function"] for x in d["calls"]] == ["deposit()", "deposit()", "withdraw()"], d
    assert d["calls"][0]["caller"] != d["calls"][1]["caller"], d
    assert d["detail"].startswith("the model refuses the call from inside, which does something: paid-differently: "), d
    expect(c, c.replay(), 1, "from inside, when it is paid")


def test_reentering_the_corrected_control():
    # It pays with `transfer`, which leaves no gas for another call, and must
    # not look as if it refused the payment.
    c, code = fixture("good", VAULTS["GoodVault"], VAULT)
    expect(c, code, 0, "no-difference-found", "0 made it refuse")
    assert became(c, WITHDRAW) == became(c, DEPOSIT) == {"not-made"}, c.said


def test_reentering_where_it_is_allowed_and_correct():
    c, code = fixture("allows", VAULTS["AllowsVault"], VAULT)
    expect(c, code, 0, "no-difference-found")
    # There is nothing left to withdraw, and a deposit is as good as any other.
    # An outer call that is refused pays nothing.
    assert became(c, WITHDRAW) == {"not-made", "refused"}, c.said
    assert became(c, DEPOSIT) == {"not-made", "accepted"}, c.said


def test_reentering_where_it_is_refused():
    c = VaultCase("locked", "Locked")
    expect(c, c.run(), 0)
    assert became(c, WITHDRAW) == became(c, DEPOSIT) == {"not-made", "refused"}, c.said


def test_reentering_that_makes_the_first_call_fail():
    c = VaultCase("late", "Late")
    expect(c, c.run(), 0)
    assert "undone" in became(c, WITHDRAW), c.said


OUTER = "both(who, 0, withdraw(), modelWithdraw(), false);"


def silent(name, value=0, more=""):
    c = VaultCase(name + str(value) + more, name)
    c.hunt["accepted"] = [{"function": "withdraw()", "kind": "only-target-accepts", "reason": "it does nothing"}]
    c.edit(("reenter(r, 0, withdraw()", "reenter(r, %d, withdraw()" % value))
    return c


def test_reentering_that_does_nothing():
    c = silent("Silent")
    expect(c, c.run(), 0, "of those that it accepted the model refuses, and the call changed nothing that was compared, and no storage",
           "not compared, the answers of: deposit(); withdraw()")
    assert became(c, WITHDRAW) == {"not-made", "nothing"}, c.said
    # There is no answer of the model to compare with, and it was not accepted by both.
    c = silent("Silent", 0, "answers")
    c.edit(("reenter(r, 0, withdraw(), modelWithdraw(), false)", "reenter(r, 0, withdraw(), modelWithdraw(), true)"),
           (OUTER, OUTER + '\n        if (k == 1) require(!reentered(), "both accepted it");'))
    expect(c, c.run(), 0)
    assert "nothing" in became(c, WITHDRAW), c.said
    c = silent("SilentLocks")
    expect(c, c.run(), 0)
    assert "nothing" in became(c, WITHDRAW), c.said
    c = silent("SilentReturns", 7)
    expect(c, c.run(), 0)
    assert "nothing" in became(c, WITHDRAW), c.said


def test_reentering_that_looks_like_nothing():
    for name, value, how in (("SilentLate", 0, "paid-differently"), ("SilentHurts", 0, "different-view"),
                             ("SilentKeeps", 7, "paid-differently"), ("SilentBurns", 0, "holds-differently"),
                             ("SilentStores", 0, "different-storage"), ("SilentCreates", 0, "different-storage"),
                             ("SilentAnswers", 0, "different-answer")):
        c = silent(name, value)
        if name == "SilentAnswers":
            c.edit((OUTER, OUTER.replace("false", "true")))
        expect(c, c.run(), 1, "withdraw(): reentering-differs with withdraw() inside", "which does something: " + how)
        assert {x["calls"][-1]["inside"]["became"] for x in c.report()["differences"]} == {"accepted"}, c.said
        expect(c, c.replay(), 1)


def test_reentering_loses_a_deposit():
    c = VaultCase("forgetful", "Forgetful")
    expect(c, c.run(), 1)
    d, = c.report()["differences"]
    assert (d["kind"], d["inside"]) == ("reentering-differs", "deposit()"), d
    assert d["detail"].startswith("different-view: "), d
    expect(c, c.replay(), 1)


def test_a_difference_without_reentering_has_its_own_kind():
    c = VaultCase("overpays", "Overpays")
    expect(c, c.run(), 1, "withdraw(): paid-differently, in")


def test_accepting_a_difference_does_not_accept_it_with_reentering():
    c = VaultCase("accepts-other", "BadVault")
    c.hunt["accepted"] = [{"function": "withdraw()", "kind": k, "reason": "a test"}
                          for k in hunt.KINDS if k != "reentering-differs"]
    expect(c, c.run(), 1, "reentering-differs")
    c = VaultCase("accepts-it", "BadVault")
    c.hunt["accepted"] = [{"function": "withdraw()", "kind": "reentering-differs", "reason": "a test"}]
    expect(c, c.run(), 0, "withdraw(): reentering-differs, whenever (a test)")


def test_an_answer_from_inside():
    # Of the call from inside, a wrong answer is seen; the model returns a value here.
    c = VaultCase("answer-inside", "AllowsVault")
    c.edit(("reenter(r, n, deposit(), modelDeposit(n), false)", "reenter(r, n, deposit(), modelDeposit(n), true)"))
    expect(c, c.run(), 1, "different-answer: 0x / 0x")


def test_an_answer_after_reentering():
    # The first call answers with what is true after both, which is correct.
    c = VaultCase("answer-outer", "Answers")
    c.edit(("both(who, 0, withdraw(), modelWithdraw(), false);", "both(who, 0, withdraw(), modelWithdraw(), true);"))
    expect(c, c.run(), 0)
    assert "accepted" in became(c, DEPOSIT), c.said


def test_the_account_with_code_takes_orders_only_from_the_test():
    c = VaultCase("meddles", "Meddles")
    expect(c, c.run(), 0)


def test_both_calls_pay():
    # Anyone may take a little, as often as they like.
    for name, code in (("Taps", 0), ("Drips", 1)):
        c = VaultCase("pays-" + name, name)
        c.hunt["functions"] = {"give()": "compared", "take(uint256)": "compared"}
        c.hunt["model"] = "index.verum"
        with open(c.dir + "/index.verum", "w") as f:
            f.write(TAP)
        with open(c.dir + "/Adapter.sol", "w") as f:
            f.write(TAP_ADAPTER)
        expect(c, c.run(), code)
        assert "accepted" in became(c, "take(uint256) inside take(uint256)"), c.said
    d, = c.report()["differences"]
    assert (d["kind"], d["detail"].split(":")[0]) == ("reentering-differs", "paid-differently"), d


def test_reentering_that_is_not_planned_well():
    for name, call, why in (
            ("left", "reenter(r, 0, withdraw(), modelWithdraw(), false);", "is for a both() that follows"),
            ("account", "reenter(a, 0, withdraw(), modelWithdraw(), false);", "only an account from reenterer()")):
        c = VaultCase("plan-" + name, "BadVault")
        c.edit(("        address who = actors[pick(word, 0, 3)];",
                "        address who = actors[pick(word, 0, 3)];\n        if (word > 0) { %s return; }" % call))
        expect(c, c.run(), 3, "infrastructure", why)


def test_reentering_is_named_if_it_is_not_tried():
    c = VaultCase("not-tried", "BadVault")
    c.edit(("k == 1) reenter", "k == 7) reenter"), ("k == 2) reenter", "k == 7) reenter"))
    expect(c, c.run(), 0, "not compared: calls from inside another call (reentering)")


# Contracts that people already use, behind a proxy, with a token.


class LiveCase(Case):
    def __init__(self, name, target, block=None):
        super().__init__(name)
        shutil.copy(LIVE + "/Adapter.sol", self.dir)
        with open(LIVE + "/good.json") as f:
            self.hunt = json.load(f)
        self.hunt["model"] = LIVE + "/index.verum"
        self.hunt["target"].update(address=AT[target], block=block or BLOCK)


def test_a_vault_in_use_has_its_mistake_found():
    c, code = fixture("bad", PROXIES["bad"], LIVE)
    expect(c, code, 1, "give(address,uint256): different-answer", "needs no privileged account")
    d, = c.report()["differences"]
    assert [x["function"] for x in d["calls"]] == ["deposit(uint256)", "give(address,uint256)"], d
    assert not d["usesPrivileged"] and d["calls"][-1]["caller"][2:].lower() in d["calls"][-1]["data"], d
    expect(c, c.replay(), 1)
    # The same proxy with other code behind it is another contract.
    with open(c.out + "/case.json") as f:
        case = json.load(f)
    case["hunt"] = LIVE + "/good.json"
    case["target"]["codeHash"] = sh("cast", "keccak", rpc("eth_getCode", PROXIES["good"], "latest"))
    with open(c.out + "/case.json", "w") as f:
        json.dump(case, f)
    expect(c, c.replay(), 2, "the case is about code")


def test_a_vault_in_use_that_is_correct():
    c, code = fixture("good", PROXIES["good"], LIVE)
    expect(c, code, 0, "no-difference-found", "it is a proxy (EIP-1967) for " + GOOD_CODE.lower(),
           "it held 0 wei and 1000 of the token", "but 2 views of it had to stay the same")
    assert "not compared: tokens" not in c.said, c.said
    behind = c.report()["target"]["implementation"]
    assert behind["codeHash"] == sh("cast", "keccak", rpc("eth_getCode", GOOD_CODE, "latest")), behind


def test_a_minimal_proxy():
    c = LiveCase("minimal", "Minimal")
    del c.hunt["functions"]["upgradeTo(address)"]
    expect(c, c.run(), 0, "it is a proxy (EIP-1167) for " + GOOD_CODE.lower())


def test_tokens_are_compared():
    for name, function, kind in (("PaysLess", "withdraw(uint256)", "paid-differently"),
                                 ("LosesTokens", "withdraw(uint256)", "holds-differently")):
        c = LiveCase("tokens-" + name, name)
        expect(c, c.run(), 1)
        assert (function, kind) in [(d["function"], d["kind"]) for d in c.report()["differences"]], c.said


def test_what_belongs_to_somebody_who_makes_no_calls():
    c = LiveCase("shuffles", "Shuffles")
    expect(c, c.run(), 1, "deposit(uint256): different-view", "it was to stay the same")
    # Without that, the sum is right and nobody notices. The report says so.
    c = LiveCase("shuffles-unseen", "Shuffles")
    c.edit(("        unchanged(balanceOf(EARLIER));\n", ""), ("        unchanged(balanceOf(EARLIER_TOO));\n", ""))
    expect(c, c.run(), 0, "so whose it is was not compared\n")


def test_a_model_that_begins_with_another_sum():
    c = LiveCase("other-sum", "Replaced")
    c.edit(("OTHERS = 1000", "OTHERS = 999"))
    expect(c, c.run(), 3, "cannot-attach", "different amounts of the token")


def test_tokens_that_are_not_plain():
    for name, why in (("Fee", "takes a fee, or rounds"), ("FeeOnTaking", "takes a fee, or rounds"),
                      ("Rounds", "takes a fee, or rounds"),
                      ("Grows", "change by themselves")):
        c = LiveCase("coin-" + name, "Replaced")
        c.edit(("COIN = " + COIN, "COIN = " + AT[name]))
        expect(c, c.run(), 3, "cannot-attach", why)
    c = LiveCase("coin-few", "Replaced")
    c.edit(("RICH = " + RICH, "RICH = address(0x1234)"))
    expect(c, c.run(), 3, "cannot-attach", "has too few")


def tokens_inside(target):
    c = LiveCase("tokens-inside-" + target, target)
    c.hunt["functions"] = {f: "compared" for f in ("give()", "take(uint256)", "put(uint256)")}
    c.hunt["model"] = "index.verum"
    with open(c.dir + "/index.verum", "w") as f:
        f.write("""verum 0.1
protocol main {
  setOptions({ connectors: [ETH] })
  participant Deployer { token: Token }
  api Anyone by anyone { give: (UInt) -> (), take: (UInt) -> (), put: (UInt) -> () }
  at Deployer { let token = reveal(interact.token) }
  Deployer publishes token {
    reduce (funds = 0, coins = 0)
      invariant balance() == funds and balance(token) == coins
      while true {
        on api Anyone.give(n)
          checking { check(n <= UInt.max - funds, "full") }
          paying [n, [0, token]]
          as k {
          k(())
          next (funds + n, coins)
        }
        on api Anyone.take(n)
          checking { check(n <= funds, "too much") }
          paying [0, [0, token]]
          as k {
          transfer n to this
          k(())
          next (funds - n, coins)
        }
        on api Anyone.put(n)
          checking { check(n <= UInt.max - coins, "full") }
          paying [0, [n, token]]
          as k {
          k(())
          next (funds, coins + n)
        }
      }
  }
}
""")
    with open(c.dir + "/Adapter.sol", "w") as f:
        f.write("""// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
import "../Hunt.sol";
contract Adapter is Hunt {
    address r;
    function attach() internal override {
        r = reenterer(false);
        useToken(%s, %s, 50);
        deployModel(address(0xA11CE), 0, abi.encode(0, %s));
    }
    function act(uint256 word) internal override {
        uint256 k = pick(word, 0, 3);
        uint256 n = pick(word, 1, 40);
        uint256 m = pick(word, 2, 60);
        if (k == 0) both(r, n, abi.encodeWithSignature("give()"), call("Anyone_give(uint256)", n), false);
        if (k == 1) both(r, 0, call("put(uint256)", m), call("Anyone_put(uint256)", m), false);
        if (k == 2) {
            reenter(r, 0, call("put(uint256)", m), call("Anyone_put(uint256)", m), false);
            both(r, 0, call("take(uint256)", n), call("Anyone_take(uint256)", n), false);
        }
    }
    function call(string memory f, uint256 n) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, n);
    }
}
""" % (COIN, RICH, COIN))
    if target != "Both":
        c.hunt["accepted"] = [{"function": "put(uint256)", "kind": "only-target-accepts", "reason": "it does not refuse"}]
    return c


def test_tokens_that_are_paid_from_inside():
    c = tokens_inside("Both")
    expect(c, c.run(), 0)
    assert "accepted" in became(c, "put(uint256) inside take(uint256)"), c.said


def test_tokens_that_a_call_from_inside_takes():
    for target, how in (("BothTakes", "paid-differently: tokens left"), ("BothLoses", "holds-differently: tokens")):
        c = tokens_inside(target)
        expect(c, c.run(), 1, "which does something: " + how)


def test_an_upgrade_is_another_contract():
    before, after = LiveCase("before", "Replaced"), LiveCase("after", "Replaced", UPGRADED)
    expect(before, before.run(), 0, "has changed since")
    expect(after, after.run(), 1)
    a, b = before.report()["target"], after.report()["target"]
    assert a["codeHash"] == b["codeHash"], "the proxy itself is the same"
    assert a["implementation"]["codeHash"] != b["implementation"]["codeHash"]
    assert (a["codeChangedSince"], b["codeChangedSince"]) == (True, False)


def test_functions_behind_a_proxy_must_be_listed():
    for name in ("give(address,uint256)", "upgradeTo(address)"):
        c = LiveCase("unlisted-" + name[:4], "Replaced")
        del c.hunt["functions"][name]
        expect(c, c.run("check"), 2, sh("cast", "sig", name))
    c = LiveCase("behind-forwards", "RunsForwards")
    expect(c, c.run("check"), 2, "behind the proxy can run the code of another contract")
    c = LiveCase("behind-nothing", "RunsNothing")
    expect(c, c.run("check"), 2, "where there is no code")


def test_ether_from_before():
    c = VaultCase("ether-before", "TapsBefore")
    c.hunt["functions"] = {"give()": "compared", "take(uint256)": "compared"}
    c.hunt["model"] = "index.verum"
    model = TAP.replace("participant Deployer { }", "participant Deployer { others: UInt }")
    model = model.replace("  Deployer publishes () {", "  at Deployer { let others = reveal(interact.others) }\n"
                          "  Deployer publishes others paying others {").replace("funds = 0", "funds = others")
    with open(c.dir + "/index.verum", "w") as f:
        f.write(model)
    with open(c.dir + "/Adapter.sol", "w") as f:
        f.write(TAP_ADAPTER.replace("0, abi.encode(0)", "500, abi.encode(0, 500)"))
    expect(c, c.run(), 0, "at the start it held 500 wei.", "not compared: tokens")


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
    for _ in range(100):  # Anvil can answer before the block is made
        if state() != before:
            break
        time.sleep(0.1)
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


def test_an_adapter_stays_in_its_place():
    for name, call in (("ffi", 'string[] memory s = new string[](2); (s[0], s[1]) = ("touch", "%s/made"); More(address(vm)).ffi(s);'),
                       ("write", 'More(address(vm)).writeFile("%s/made", "x");'),
                       ("line", 'vm.writeLine("seen/log", "all is well");')):
        c = Case("adapter-" + name)
        c.adapter(call % c.dir if "%s" in call else call, """
interface More {
    function ffi(string[] calldata command) external returns (bytes memory);
    function writeFile(string calldata path, string calldata data) external;
}
""")
        expect(c, c.run(), 3, "infrastructure")
        assert not os.path.exists(c.dir + "/made"), name


def stand_in(c, name, script):
    os.makedirs(c.dir + "/bin", exist_ok=True)
    with open("%s/bin/%s" % (c.dir, name), "w") as f:
        f.write("#!/bin/sh\n" + script)
    os.chmod("%s/bin/%s" % (c.dir, name), 0o755)
    return {"PATH": c.dir + "/bin:" + os.environ["PATH"]}


def endless(c):
    """A forge that finds something, starts another program, and never ends."""
    code = sh("cast", "keccak", rpc("eth_getCode", GOOD, "0x2"))
    seen = ["code " + code, "actor %s false" % OWNERS[0], "sequence", "word 1",
            "call %s 1 0xd0e30db0 0x00 true false true" % OWNERS[0], "difference only-target-accepts 0x 0x", "sequence"]
    return stand_in(c, "forge", """[ "$1" = test ] || exec "%s" "$@"
printf '%%s\\n' %s >>seen/log
printf 'wor' >>seen/log
sleep 400 &
echo $$ $! >"%s/pids"
wait
""" % (shutil.which("forge"), " ".join("'%s'" % s for s in seen), c.dir))


def gone(c):
    with open(c.dir + "/pids") as f:
        pids = f.read().split()
    assert len(pids) == 2
    for _ in range(50):
        left = [p for p in pids if subprocess.run(["ps", "-o", "stat=", "-p", p], stdout=subprocess.PIPE,
                                                  universal_newlines=True).stdout.strip()[:1] not in ("", "Z")]
        if not left:
            return
        time.sleep(0.1)
    raise AssertionError("still running: %s" % left)


def test_a_run_that_takes_too_long_keeps_what_it_found():
    c = Case("endless")
    env = endless(c)
    # As the script itself, but with a shorter limit.
    with open(TOOL) as f:
        s = f.read()
    assert s.count("LIMIT = COMPARISON_LIMIT = 3600") == 1
    os.makedirs(c.dir + "/r/scripts")
    os.symlink(ROOT + "/examples", c.dir + "/r/examples")
    with open(c.dir + "/r/scripts/verum-hunt.py", "w") as f:
        f.write(s.replace("LIMIT = COMPARISON_LIMIT = 3600", "LIMIT, COMPARISON_LIMIT = 3600, 5"))
    expect(c, c.run(env=env, tool=c.dir + "/r/scripts/verum-hunt.py"), 3, "did not finish in 5 seconds", "case.json")
    with open(c.out + "/case.json") as f:
        assert json.load(f)["difference"]["kind"] == "only-target-accepts"
    gone(c)


def test_a_run_that_is_stopped_leaves_nothing():
    c = Case("stopped")
    os.makedirs(c.dir + "/tmp")
    env = dict(endless(c), TMPDIR=c.dir + "/tmp")

    def kill(p):
        for _ in range(600):
            if os.path.exists(c.dir + "/pids") and os.path.getsize(c.dir + "/pids"):
                break
            time.sleep(0.1)
        assert os.listdir(c.dir + "/tmp")
        p.send_signal(signal.SIGTERM)

    assert c.run(env=env, then=kill) == 128 + signal.SIGTERM, c.said
    gone(c)
    assert not os.listdir(c.dir + "/tmp") and not os.listdir(c.out)


def test_the_model_changes_during_a_run():
    c = Case("changes")
    with open(VERUM + "/index.verum", "rb") as f:
        model = f.read()
    c.hunt["model"] = "index.verum"
    with open(c.dir + "/index.verum", "wb") as f:
        f.write(model)
    env = stand_in(c, "forge", """[ "$1" = test ] && echo "not a model" >"%s/index.verum"
exec "%s" "$@"
""" % (c.dir, shutil.which("forge")))
    expect(c, c.run(env=env), 0)
    with open(c.dir + "/index.verum", "rb") as f:
        assert f.read() != model
    assert c.report()["model"]["sha256"] == hashlib.sha256(model).hexdigest()


def test_a_failure_of_the_script_is_not_a_difference():
    c = Case("crash")
    # It is not written for diagnostics that are a list.
    env = stand_in(c, "reachc", """case "$*" in *--version*) echo "reachc 0.1.16"; exit;; esac
while [ "$1" != --diagnostics ]; do shift; done
echo "[]" >"$2"
""")
    expect(c, c.run(env=env, url=RPC + "/?key=" + SECRET), 3, "infrastructure: this script failed")


def test_the_rpc_fails():
    c = Case("rpc-fails")
    url = "http://127.0.0.1:%d/v2/%s" % (flaky.server_address[1], SECRET)
    expect(c, c.run(url=url), 3, "infrastructure", "no state for")
    # Foundry 1.10 takes the failure for a call that is refused, and 1.11 stops.
    if os.listdir(c.out):
        assert "report.json" not in os.listdir(c.out)
        assert "A failure can look like a difference" in c.said, c.said
        for name in os.listdir(c.out):
            with open(c.out + "/" + name) as f:
                assert SECRET not in f.read()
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
