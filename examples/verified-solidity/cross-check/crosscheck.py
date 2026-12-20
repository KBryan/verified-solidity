"""Run the same scenarios against every build of ../index.rsh and compare them.

run.sh prepares the builds and the networks. Anvil running the verified
Solidity is the reference. The exit status is 0 only when every target agrees
with it, apart from exactly the differences listed in KNOWN.
"""
import argparse
import base64
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

from algosdk import account, mnemonic
from algosdk import transaction as tx
from algosdk.abi import Method
from algosdk.logic import get_application_address
from algosdk.v2client.algod import AlgodClient
from algosdk.v2client.models import SimulateRequest, SimulateRequestTransactionGroup
from eth_abi import encode as abi_encode
from eth_utils import keccak

# From the puya-sol checkout (GPL-3.0), which run.sh puts on PYTHONPATH.
from framework.xchain import CLAIM_PREFIX, EthereumUser

AMT = 1_000_000
PUBLISH0 = "(uint256,uint256)"  # time, amt
PUBLISH1 = "(uint256)"  # time
REACH_ERRORS = {  # puya-sol uses the second selector in its ARC-4 profile
    keccak(b"ReachError(uint256)")[:4],
    hashlib.new("sha512_256", b"ReachError(uint256)").digest()[:4],
}


class Reject(Exception):
    """The contract refused the call."""


class SetupError(Exception):
    """Anything else that failed. Never counts as a contract's decision."""


# --- EVM


class Evm:
    name = "evm"

    def __init__(self, opts):
        self.url = opts.anvil
        out = subprocess.run(
            ["solc", "--via-ir", "--optimize", "--evm-version", "paris", "--combined-json", "bin,bin-runtime",
             str(opts.work / "sol/build/index.main.sol")],
            check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout
        contract = next(v for k, v in json.loads(out)["contracts"].items() if k.endswith(":ReachContract"))
        self.code, self.size = contract["bin"], len(contract["bin-runtime"]) // 2
        self.alice, self.bob = self.rpc("eth_accounts")[:2]

    def rpc(self, method, *params):
        body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}).encode()
        request = urllib.request.Request(self.url, body, {"Content-Type": "application/json"})
        reply = json.load(urllib.request.urlopen(request, timeout=30))
        if "error" not in reply:
            return reply["result"]
        data = reply["error"].get("data") or ""
        if isinstance(data, str) and len(data) == 74 and bytes.fromhex(data[2:10]) in REACH_ERRORS:
            raise Reject(f"ReachError({int(data[10:], 16)})")
        raise SetupError(reply["error"])

    def send(self, **call):
        self.rpc("eth_call", call, "latest")  # gives the revert reason
        txid = self.rpc("eth_sendTransaction", {**call, "gas": hex(8_000_000)})
        for _ in range(500):
            receipt = self.rpc("eth_getTransactionReceipt", txid)
            if receipt:
                break
            time.sleep(0.02)
        if not receipt or receipt["status"] != "0x1":
            raise SetupError(f"eth_call succeeded but the transaction did not: {receipt}")
        self.cost = f"{int(receipt['gasUsed'], 16)} gas"
        return receipt

    def call(self, who, data, pay):
        before = self.balance()
        self.send(**{"from": who, "to": self.app, "value": hex(pay), "data": data})
        return before + pay - self.balance()

    def deposit(self, amt=AMT, pay=AMT, when=0):
        data = "0x" + self.code + abi_encode([PUBLISH0], [(when, amt)]).hex()
        receipt = self.send(**{"from": self.alice, "value": hex(pay), "data": data})
        self.app, self.round = receipt["contractAddress"], int(receipt["blockNumber"], 16)

    def withdraw(self, who="alice", when=0, pay=0):
        data = keccak(f"_reachp_1({PUBLISH1})".encode())[:4] + abi_encode([PUBLISH1], [(when,)])
        return self.call(getattr(self, who), "0x" + data.hex(), pay)

    def stray(self, pay):
        self.call(self.bob, "0x", pay)

    def balance(self):
        return int(self.rpc("eth_getBalance", self.app, "latest"), 16)

    left = balance


# --- AVM


class AlgorandUser:
    def __init__(self):
        self.key, self.address = account.generate_account()

    def sign(self, txns):
        return [t.sign(self.key) for t in txns]

    def note(self):
        return os.urandom(8)  # keeps repeated calls distinct


class EthereumOnAlgorandUser:
    """puya-sol's EVM profile knows callers by an Ethereum key."""

    def __init__(self):
        self.user = EthereumUser()
        self.address = self.user.address

    def sign(self, txns):
        return self.user.signer.sign_transactions(txns, list(range(len(txns))))

    def note(self):
        return CLAIM_PREFIX + self.user.identity + os.urandom(8)


class Network:
    def __init__(self, opts):
        self.algod = AlgodClient(opts.algod_token, opts.algod)
        goal = ["docker", "exec", opts.algod_container, "goal", "account"]
        self.address = subprocess.check_output([*goal, "list"], text=True).split()[1]
        words = re.search(r'"(.+)"', subprocess.check_output([*goal, "export", "-a", self.address], text=True))
        self.key = mnemonic.to_private_key(words.group(1))
        self.noop = self._noop_app()

    def params(self, fee=1000):
        params = self.algod.suggested_params()
        params.flat_fee, params.fee = True, fee
        return params

    def wait(self, txid):
        return tx.wait_for_confirmation(self.algod, txid, 4)

    def compile(self, teal):
        return base64.b64decode(self.algod.compile(teal)["result"])

    def fund(self, address, amt):
        pay = tx.PaymentTxn(self.address, self.params(), address, amt, note=os.urandom(8))
        self.wait(self.algod.send_transaction(pay.sign(self.key)))

    def _noop_app(self):
        program, none = self.compile("#pragma version 8\nint 1"), tx.StateSchema(0, 0)
        create = tx.ApplicationCreateTxn(self.address, self.params(), tx.OnComplete.NoOpOC, program, program, none, none)
        return self.wait(self.algod.send_transaction(create.sign(self.key)))["application-index"]


class Avm:
    User = AlgorandUser
    reserve = 0  # microAlgos the harness puts in the app account, not the contract's

    def __init__(self, net):
        self.net = net
        self.alice, self.bob = self.User(), self.User()
        for who in (self.alice, self.bob):
            net.fund(who.address, 100_000_000)

    @property
    def escrow(self):
        return get_application_address(self.app)

    def pay(self, who, amt):
        return tx.PaymentTxn(who.address, self.net.params(), self.escrow, amt, note=os.urandom(8))

    def group(self, who, txns):
        """Simulate the group to see the contract's decision and what it needs, then send it for real."""
        call = txns[-1]
        request = SimulateRequest(
            txn_groups=[SimulateRequestTransactionGroup(txns=self._sign(who, txns))],
            allow_unnamed_resources=True, extra_opcode_budget=320_000, allow_more_logs=True)
        result = self.net.algod.simulate_transactions(request)["txn-groups"][0]
        if "failure-message" in result:
            logs = [base64.b64decode(log) for t in result["txn-results"] for log in t["txn-result"].get("logs", [])]
            raise self.refusal(result["failure-message"], logs)

        used = result["app-budget-consumed"]
        self.cost = f"{used} opcodes"
        refs = self._references(result)
        # Calls to a no-op app add opcode budget and room for references. They
        # go first: a payment must stay right before the call it belongs to.
        n = max(0, math.ceil(used / 700) - 1, math.ceil((len(refs) - 4) / 7))
        pads = [tx.ApplicationNoOpTxn(who.address, self.net.params(), self.net.noop, note=os.urandom(8))
                for _ in range(n)]
        for i, (kind, value) in enumerate(refs):
            self._reference(call if i < 4 else pads[(i - 4) % n], kind, value)
        txns = pads + txns
        try:
            self.net.wait(self.net.algod.send_transactions(self._sign(who, txns)))
        except Exception as e:
            raise SetupError(f"the simulation succeeded but sending failed: {e}") from e
        return self.net.algod.pending_transaction_info(txns[-1].get_txid())

    @staticmethod
    def _sign(who, txns):
        for t in txns:
            t.group = None
        if len(txns) > 1:
            tx.assign_group_id(txns)
        return who.sign(txns)

    @staticmethod
    def _references(result):
        refs = []
        for part in [result, *result["txn-results"]]:
            found = part.get("unnamed-resources-accessed", {})
            refs += [("account", a) for a in found.get("accounts", [])]
            refs += [("app", a) for a in found.get("apps", [])]
            refs += [("box", (b["app"], base64.b64decode(b["name"]))) for b in found.get("boxes", [])]
            refs += [("box", (0, b""))] * found.get("extra-box-refs", 0)
        return refs

    @staticmethod
    def _reference(txn, kind, value):
        if kind == "account":
            txn.accounts = [*(txn.accounts or []), value]
        elif kind == "app":
            txn.foreign_apps = [*(txn.foreign_apps or []), value]
        else:
            app, name = value
            index = 0
            if app and app != txn.index:
                if app not in (txn.foreign_apps or []):
                    txn.foreign_apps = [*(txn.foreign_apps or []), app]
                index = txn.foreign_apps.index(app) + 1
            txn.boxes = [*(txn.boxes or []), tx.BoxReference(index, name)]

    def paid_to_alice(self, result):
        inner = [i["txn"]["txn"] for i in result.get("inner-txns", [])]
        return sum(i.get("amt", 0) for i in inner if i.get("rcv") == self.alice.address)

    def left(self):
        return self.net.algod.account_info(self.escrow)["amount"] - self.reserve


class ReachAlgo(Avm):
    name = "reach-algo"
    MBR = 100_000  # paid in on deployment, returned to the creator on exit

    def __init__(self, net, opts):
        super().__init__(net)
        build = opts.work / "algo/build"
        self.approval = net.compile((build / "index.main.appApproval.teal").read_text())
        self.clear = net.compile((build / "index.main.appClear.teal").read_text())
        self.size = len(self.approval)

    def refusal(self, message, _logs):
        # Reach's TEAL refuses with a bare assert. After exit the app is gone.
        if re.search(r"assert failed pc=|only ClearState is supported for an application \(\d+\) that does not exist",
                     message):
            return Reject("assert" if "assert" in message else "no application")
        return SetupError(message)

    def deposit(self, amt=AMT, pay=AMT, when=0):
        create = tx.ApplicationCreateTxn(
            self.alice.address, self.net.params(), tx.OnComplete.NoOpOC, self.approval, self.clear,
            tx.StateSchema(0, 2), tx.StateSchema(0, 0), note=os.urandom(8))
        txid = self.net.algod.send_transactions(self.alice.sign([create]))
        self.app = self.net.wait(txid)["application-index"]
        args = [Method.from_signature("_reachp_0((uint64,uint64))void").get_selector(),
                when.to_bytes(8, "big") + amt.to_bytes(8, "big")]
        call = tx.ApplicationNoOpTxn(self.alice.address, self.net.params(5000), self.app, args, note=os.urandom(8))
        result = self.group(self.alice, [self.pay(self.alice, self.MBR), self.pay(self.alice, pay), call])
        self.round = result["confirmed-round"]

    def withdraw(self, who="alice", when=0, pay=0):
        user = getattr(self, who)
        args = [Method.from_signature("_reachp_1((uint64))void").get_selector(), when.to_bytes(8, "big")]
        call = tx.ApplicationDeleteTxn(user.address, self.net.params(5000), self.app, args,
                                       accounts=[self.alice.address], note=os.urandom(8))
        return self.paid_to_alice(self.group(user, [*([self.pay(user, pay)] if pay else []), call]))

    def stray(self, pay):
        self.net.wait(self.net.algod.send_transactions(self.bob.sign([self.pay(self.bob, pay)])))

    def balance(self):
        return self.left() - self.MBR


class Puya(Avm):
    reserve = 2_000_000  # for the minimum balance of the app's storage boxes

    def __init__(self, net, opts):
        super().__init__(net)
        build = opts.work / self.profile
        self.approval, self.clear = ((build / f"ReachContract.{p}.bin").read_bytes() for p in ("approval", "clear"))
        self.spec = json.loads((build / "ReachContract.arc56.json").read_text())
        self.size = len(self.approval)

    def refusal(self, message, logs):
        if logs and len(logs[-1]) == 36 and logs[-1][:4] in REACH_ERRORS:
            return Reject(f"ReachError({int.from_bytes(logs[-1][4:], 'big')})")
        return SetupError(message)

    def call(self, who, args=None, pay=None):
        txn = tx.ApplicationNoOpTxn(who.address, self.net.params(10_000), self.app, args, note=who.note())
        return self.group(who, [*([] if pay is None else [self.pay(who, pay)]), txn])

    def deposit(self, amt=AMT, pay=AMT, when=0):
        schema = self.spec["state"]["schema"]["global"]
        pages = math.ceil((len(self.approval) + len(self.clear)) / 2048) - 1
        create = tx.ApplicationCreateTxn(
            self.alice.address, self.net.params(), tx.OnComplete.NoOpOC, self.approval, self.clear,
            tx.StateSchema(schema["ints"], schema["bytes"]), tx.StateSchema(0, 0),
            extra_pages=max(0, pages), note=self.alice.note())
        self.app = self.group(self.alice, [create])["application-index"]
        self.net.fund(self.escrow, self.reserve)
        # The constructor runs in a second call.
        result = self.call(self.alice, self.args("__postInit", PUBLISH0, (when, amt)), pay)
        self.round = result["confirmed-round"]

    def withdraw(self, who="alice", when=0, pay=0):
        return self.paid_to_alice(self.call(getattr(self, who), self.args("_reachp_1", PUBLISH1, (when,)), pay or None))

    def stray(self, pay):
        self.call(self.bob, pay=pay)

    balance = Avm.left


class PuyaArc4(Puya):
    name, profile = "puya-arc4", "arc4"

    def args(self, name, _type, values):
        method = next(m for m in self.spec["methods"] if m["name"] == name)
        signature = f"{name}({','.join(a['type'] for a in method['args'])}){method['returns']['type']}"
        return [Method.from_signature(signature).get_selector(), b"".join(v.to_bytes(32, "big") for v in values)]


class PuyaEvm(Puya):
    name, profile = "puya-evm", "evm"
    User = EthereumOnAlgorandUser

    def args(self, name, type_, values):
        return [keccak(f"{name}({type_})".encode())[:4], abi_encode([type_], [values])]


# --- Scenarios. Alice deposits; each starts from a new contract.


def deposit(c):
    c.deposit()
    return f"holds {c.balance()}"


def withdraw(c, **kwargs):
    c.deposit()
    return f"paid {c.withdraw(**kwargs)}"


def zero(c):
    c.deposit(amt=0, pay=0)
    return f"paid {c.withdraw()}"


def at_exact_time(c):
    c.deposit()
    return f"paid {c.withdraw(when=c.round)}"


def at_wrong_time(c):
    c.deposit()
    return f"paid {c.withdraw(when=c.round + 12345)}"


def twice(c):
    c.deposit()
    c.withdraw()
    return f"paid {c.withdraw()}"


def stray(c):
    c.deposit()
    c.stray(5)
    return f"paid {c.withdraw()}, left {c.left()}"


REJECT = "reject"
SCENARIOS = {  # name: (scenario, what the Solidity must do)
    "deposit": (deposit, f"holds {AMT}"),
    "deposit, pays 1 less": (lambda c: c.deposit(pay=AMT - 1), REJECT),
    "deposit, pays 1 more": (lambda c: c.deposit(pay=AMT + 1), REJECT),
    "deposit, wrong time": (lambda c: c.deposit(when=999_999), REJECT),
    "deposit and withdraw 0": (zero, "paid 0"),
    "withdraw": (withdraw, f"paid {AMT}"),
    "withdraw, exact time": (at_exact_time, f"paid {AMT}"),
    "withdraw, wrong time": (at_wrong_time, REJECT),
    "withdraw, not depositor": (lambda c: withdraw(c, who="bob"), REJECT),
    "withdraw, pays 7": (lambda c: withdraw(c, pay=7), REJECT),
    "withdraw twice": (twice, REJECT),
    "stray payment of 5": (stray, f"paid {AMT}, left 5"),
}

# Accepted differences from the Solidity. The ALGO connector checks no payment
# when a publication's pay amount is statically 0, and closes whatever is left
# out to the deployer on exit.
KNOWN = {
    ("reach-algo", "withdraw, pays 7"): f"paid {AMT}",
    ("reach-algo", "stray payment of 5"): f"paid {AMT}, left 0",
}


def observe(contract, scenario):
    try:
        return scenario(contract) or "accepted"
    except Reject as e:
        return f"{REJECT} {e}"


def judge(target, name, want, reference, got):
    """Return (agrees, remark)."""
    if target == "evm":
        return (got.startswith(REJECT) if want == REJECT else got == want), ""
    known = KNOWN.get((target, name))
    if known is not None:
        return got == known, "known difference" if got == known else f"expected the known difference: {known}"
    if target == "reach-algo" and reference.startswith(REJECT):
        return got.startswith(REJECT), ""  # its TEAL gives no error number to compare
    return got == reference, ""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True)
    for option in ("--anvil", "--algod", "--algod-token", "--algod-container"):
        parser.add_argument(option, required=True)
    opts = parser.parse_args()

    net = Network(opts)
    contracts = [Evm(opts), ReachAlgo(net, opts), PuyaArc4(net, opts), PuyaEvm(net, opts)]
    reference, bad = {}, 0
    for contract in contracts:
        print(f"\n{contract.name} ({contract.size} bytes)")
        for name, (scenario, want) in SCENARIOS.items():
            try:
                got = observe(contract, scenario)
                if contract.name == "evm":
                    reference[name] = got
                agrees, remark = judge(contract.name, name, want, reference.get(name, ""), got)
            except Exception as e:  # a broken harness must not look like a verdict
                got, agrees, remark = f"{type(e).__name__}: {e}", False, "not a contract decision"
            bad += not agrees
            print(f"  {'ok  ' if agrees else 'FAIL'} {name:26} {got}{f'  ({remark})' if remark else ''}")
        try:
            contract.deposit()
            cost = contract.cost
            contract.withdraw()
            print(f"  cost: deposit {cost}, withdraw {contract.cost}")
        except Exception as e:
            bad += 1
            print(f"  FAIL cost: {e}")
    total = len(contracts) * len(SCENARIOS)
    print(f"\n{bad} failed; {total} checks" if bad else f"\nAll {total} checks passed, with {len(KNOWN)} known differences")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
