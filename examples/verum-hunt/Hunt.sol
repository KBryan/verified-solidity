// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// The base of an adapter: makes the same calls on a deployed contract, on a
// local fork of its chain, and on the contract of a proved Verum model.
// scripts/verum-hunt.py runs it, and reads what it writes to seen/log. It
// decides nothing itself.
//
// An adapter is a contract called `Adapter` with:
//
//   attach()   names the accounts with `actor`, and deploys the model with
//              `deployModel`, to match what the target is at that block
//   look()     compares views with `same`; it runs at the start and after
//              each call, and may be left out
//   act(word)  makes one call on both with `both`, or says with `skip` why it
//              makes none. All of its choices come from `word`, so that a
//              sequence can be made again from its words
//
// `reenter`, before `both`, plans a call that an account makes from inside, when
// the target pays it. The model gets the same calls one after another.
//
// `useToken`, in attach(), is for a target that holds an ERC-20 token. If the
// target already holds money, the model must begin with the same amount, as one
// number; `openModel` is for a model that takes it in a second step. `unchanged`,
// in look(), watches what belongs to somebody who makes no calls.
//
// `when` names the circumstance of the next call, so that hunt.json can accept
// a harmless difference in that circumstance only.
//
// Write it from what the target should do. Anything that it leaves out is not
// tested, so leave out nothing without `skip`.
//
// Each call on the target or the model is a transaction of its own, whose
// sender is also its origin. This needs `isolate` in foundry.toml, and calls
// that come from test_hunt() itself and not from a call to this contract.

interface Vm {
    struct ChainInfo {
        uint256 forkId;
        uint256 chainId;
    }

    struct StorageAccess {
        address account;
        bytes32 slot;
        bool isWrite;
        bytes32 previousValue;
        bytes32 newValue;
        bool reverted;
    }

    struct AccountAccess {
        ChainInfo chainInfo;
        uint8 kind;
        address account;
        address accessor;
        bool initialized;
        uint256 oldBalance;
        uint256 newBalance;
        bytes deployedCode;
        uint256 value;
        bytes data;
        bool reverted;
        StorageAccess[] storageAccesses;
        uint64 depth;
        uint64 oldNonce;
        uint64 newNonce;
    }

    function startStateDiffRecording() external;
    function stopAndReturnStateDiff() external returns (AccountAccess[] memory);
    function createSelectFork(string calldata url, uint256 blockNumber) external returns (uint256);
    function setEvmVersion(string calldata version) external;
    function envString(string calldata name) external view returns (string memory);
    function envUint(string calldata name) external view returns (uint256);
    function envAddress(string calldata name) external view returns (address);
    function load(address where, bytes32 slot) external view returns (bytes32);
    function envBytes32(string calldata name) external view returns (bytes32);
    function getCode(string calldata artifact) external view returns (bytes memory);
    function deal(address who, uint256 balance) external;
    function prank(address sender, address origin) external;
    function roll(uint256 blockNumber) external;
    function warp(uint256 timestamp) external;
    function snapshotState() external returns (uint256);
    function revertToState(uint256 id) external returns (bool);
    function writeLine(string calldata path, string calldata data) external;
    function readLine(string calldata path) external view returns (string memory);
    function parseUint(string calldata text) external pure returns (uint256);
    function contains(string calldata text, string calldata part) external returns (bool);
    function deleteStateSnapshot(uint256 id) external returns (bool);
    function toString(address value) external pure returns (string memory);
    function toString(uint256 value) external pure returns (string memory);
    function toString(bytes calldata value) external pure returns (string memory);
    function toString(bytes32 value) external pure returns (string memory);
    function toString(bool value) external pure returns (string memory);
}

// An account with code. When it is paid it makes one call, if one is planned.
contract Reenterer {
    address private immutable hunt = msg.sender;
    address private to;
    uint256 private value;
    bytes private data;
    bool private made;
    bool private accepted;
    bytes private answer;

    function plan(address to_, uint256 value_, bytes calldata data_) external {
        require(msg.sender == hunt);
        (to, value, data) = (to_, value_, data_);
        (made, accepted, answer) = (false, false, "");
    }

    // What became of the plan, which ends here.
    function result() external returns (bool, bool, bytes memory) {
        require(msg.sender == hunt);
        to = address(0);
        return (made, accepted, answer);
    }

    receive() external payable {
        paid();
    }

    // Like an account without code, it accepts everything.
    fallback() external payable {
        paid();
    }

    function paid() private {
        // `transfer` and `send` leave too little gas to do anything. The
        // payment must succeed all the same.
        if (msg.value == 0 || gasleft() < 100_000) return;
        address a = to;
        if (a == address(0)) return;
        (to, made) = (address(0), true);
        (accepted, answer) = a.call{value: value}(data);
    }
}

abstract contract Hunt {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    string constant LOG = "seen/log";
    string constant WORDS = "seen/words";
    // More than a block allows on most chains. Without a limit, a call that
    // never ends would never be refused.
    uint256 constant GAS = 60_000_000;

    address target;
    address model;
    address[] actors;
    mapping(address => bool) known;
    bool private started;
    bool private attached;
    // This sequence has shown a difference, so the rest of it means nothing.
    bool private over;
    // What the last call showed, if it was a difference.
    string private kind;
    string private detail;
    string private circumstance;

    // A call from inside another one.
    struct Inner {
        address by;
        uint256 value;
        bytes toTarget;
        bytes toModel;
        bool answers;
    }

    // What a call did. `tokens` is what each actor has after it, of the `each`
    // that they all have before it.
    struct Result {
        bool ok;
        bytes ret;
        uint256[] paid;
        uint256[] tokens;
    }

    address private token;
    address private holder;
    uint256 private each;
    mapping(bytes32 => bytes32) private atStart;

    // The target accepted the call from inside, and the model refused it.
    bool private modelRefused;
    // That call left something stored that was not there before it.
    bool private stored;
    mapping(address => bool) private hasCode;
    Inner private planned;
    // The target accepted a call from inside the last one.
    bool private inside;

    function attach() internal virtual;
    function act(uint256 word) internal virtual;
    function look() internal virtual {}

    // What the tool runs.

    function test_hunt() public {
        // Once: the target knows this address, and could call it.
        require(!started);
        started = true;
        vm.createSelectFork(vm.envString("HUNT_RPC"), vm.envUint("HUNT_BLOCK"));
        vm.setEvmVersion(vm.envString("HUNT_EVM"));
        target = vm.envAddress("HUNT_TARGET");
        // The tool looked at the code too, and must have been given the same.
        line(string.concat("code ", vm.toString(target.codehash)));
        address runs = vm.envAddress("HUNT_IMPLEMENTATION");
        if (runs != address(0)) {
            bytes32 slot = vm.envBytes32("HUNT_SLOT");
            if (slot != 0) runs = address(uint160(uint256(vm.load(target, slot))));
            line(string.concat("implementation ", vm.toString(runs), " ", vm.toString(runs.codehash)));
        }
        try this.begin() {}
        catch (bytes memory why) {
            line(string.concat("cannot-attach ", vm.toString(why)));
            return;
        }
        line(
            string.concat(
                string.concat("holds ", vm.toString(target.balance), " ", vm.toString(token)),
                string.concat(" ", vm.toString(tokensOf(target)))
            )
        );
        for (uint256 i = 0; i < actors.length; i++) {
            line(string.concat("actor ", vm.toString(actors[i]), " ", vm.toString(known[actors[i]])));
        }
        if (vm.envUint("HUNT_REPLAY") == 1) return replay();
        uint256 sequences = vm.envUint("HUNT_SEQUENCES");
        uint256 calls = vm.envUint("HUNT_CALLS");
        uint256 seed = vm.envUint("HUNT_SEED");
        uint256 start = vm.snapshotState();
        for (uint256 s = 0; s < sequences; s++) {
            line("sequence");
            uint256 free;
            assembly ("memory-safe") {
                free := mload(0x40)
            }
            sequence(seed, s, calls);
            // Nothing in memory outlives a sequence, and there can be many.
            assembly ("memory-safe") {
                mstore(0x40, free)
            }
            require(vm.revertToState(start), "the state could not be restored");
        }
        line("end");
    }

    // The sequences in seen/words: for each, how many words, and the words.
    function replay() private {
        uint256 start = vm.snapshotState();
        for (string memory n = vm.readLine(WORDS); bytes(n).length > 0; n = vm.readLine(WORDS)) {
            uint256[] memory words = new uint256[](vm.parseUint(n));
            for (uint256 i = 0; i < words.length; i++) words[i] = vm.parseUint(vm.readLine(WORDS));
            line("sequence");
            for (uint256 i = 0; i < words.length && !over; i++) step(words[i]);
            require(vm.revertToState(start), "the state could not be restored");
        }
        line("end");
    }

    function begin() external {
        require(msg.sender == address(this));
        attach();
        require(model != address(0), "attach() deployed no model");
        require(target.balance == model.balance, "the target and the model hold different amounts");
        require(tokensOf(target) == tokensOf(model), "the target and the model hold different amounts of the token");
        if (token != address(0)) {
            require(holder != target && holder != model && !isActor(holder), "take the tokens from somebody else");
            for (uint256 i = 0; i < actors.length; i++) {
                approve(actors[i], target);
                approve(actors[i], model);
            }
            allot();
        }
        look();
        attached = true;
    }

    function sequence(uint256 seed, uint256 s, uint256 calls) private {
        for (uint256 i = 0; i < calls && !over; i++) {
            step(uint256(keccak256(abi.encode(seed, s, i))));
        }
        // Not when a sequence is made again: this is about the target, not about a difference.
        if (!over && actors.length > 0) probe(uint256(keccak256(abi.encode(seed, s, "probe"))));
    }

    // Does the target accept a call without data, or to a function that it does
    // not have? No search in the bytecode would find what that runs.
    function probe(uint256 word) private {
        address who = actors[pick(word, 0, actors.length)];
        bytes memory data = abi.encodePacked(bytes4(uint32(word >> 32)), new bytes(32 * pick(word, 1, 3)));
        for (uint256 value = 0; value < 2; value++) {
            if (run(target, who, value, "", 0, address(0)).ok) line("accepts 0x");
            if (run(target, who, value, data, 0, address(0)).ok) line(string.concat("accepts ", vm.toString(data)));
        }
    }

    function step(uint256 word) private {
        line(string.concat("word ", vm.toString(word)));
        circumstance = "";
        act(word);
        require(over || planned.by == address(0), "reenter() is for a both() that follows");
    }

    // What an adapter uses.

    // An account that makes calls or is paid. What it receives is compared.
    // `privileged` is for owners and the like: a loss that needs one of them
    // is not the same as one that a stranger can cause.
    function actor(address who, bool privileged) internal {
        require(!attached, "actors are named in attach()");
        for (uint256 i = 0; i < actors.length; i++) require(actors[i] != who, "an actor is named twice");
        actors.push(who);
        known[who] = privileged;
    }

    // An actor with code, which `reenter` needs. Its address is new.
    function reenterer(bool privileged) internal returns (address who) {
        who = address(new Reenterer());
        actor(who, privileged);
        hasCode[who] = true;
    }

    function deployModel(address by, uint256 value, bytes memory args) internal {
        bytes memory code = abi.encodePacked(vm.getCode("Model.sol:ReachContract"), args);
        address a;
        vm.deal(by, value);
        vm.prank(by, by);
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
        require(a != address(0), "the model refuses to be deployed like this");
        model = a;
    }

    // The target holds the ERC-20 token `t`. Before each call every actor has
    // `each_` of it, taken from `from`, who has enough of it at this block. All
    // of them let the target and the model take it.
    function useToken(address t, address from, uint256 each_) internal {
        require(!attached && token == address(0), "one token, in attach()");
        (token, holder, each) = (t, from, each_);
        // Tokens that do not move exactly what they are asked to, or that
        // change by themselves, would look like differences of the target.
        address other = address(uint160(uint256(keccak256("verum-hunt: another account"))));
        uint256 start = vm.snapshotState();
        for (uint256 n = 1; n <= each_; n = n < each_ && n * 7 > each_ ? each_ : n * 7) {
            move(from, other, n);
            approve(other, address(this));
            uint256 had = tokensOf(from);
            called(address(this), abi.encodeWithSignature("transferFrom(address,address,uint256)", other, from, n));
            require(tokensOf(from) == had + n && tokensOf(other) == 0, "the token takes a fee, or rounds");
        }
        (uint256 a, uint256 b) = (tokensOf(from), tokensOf(target));
        vm.roll(block.number + 7200);
        vm.warp(block.timestamp + 1 days);
        require(tokensOf(from) == a && tokensOf(target) == b, "the token's balances change by themselves");
        require(vm.revertToState(start), "the state could not be restored");
    }

    // A call on the model alone, before anything is compared, for a model that
    // takes in what the target already holds. `by` pays `value` and `tokens`.
    function openModel(address by, uint256 value, uint256 tokens, bytes memory data) internal {
        require(!attached && model != address(0), "openModel() is for attach(), after deployModel()");
        if (tokens > 0) {
            move(holder, by, tokens);
            approve(by, model);
        }
        vm.deal(by, value);
        vm.prank(by, by);
        (bool ok,) = model.call{value: value}(data);
        require(ok, "the model refuses to begin like this");
    }

    // Names what is special about the next call. Say what the state is, and not
    // what you expect to happen.
    function when(string memory what) internal {
        circumstance = what;
    }

    // If the target pays `by` during the next both(), `by` makes this call from
    // inside. If the target accepts it, the model gets it too, after the other
    // one. So a difference means that reentering gave something that the same
    // calls one after another do not.
    function reenter(address by, uint256 value, bytes memory toTarget, bytes memory toModel, bool answers) internal {
        require(hasCode[by], "only an account from reenterer() can reenter");
        planned = Inner(by, value, toTarget, toModel, answers);
    }

    // Was the call of `reenter` made, and accepted by both? For after both().
    function reentered() internal view returns (bool) {
        return inside;
    }

    // The same call on both. `answers`: compare what they return, byte by
    // byte. True if both accept it and nothing differs. After a difference
    // that hunt.json accepts, both are as they were before the call.
    function both(address who, uint256 value, bytes memory toTarget, bytes memory toModel, bool answers)
        internal
        returns (bool)
    {
        if (over) return false;
        require(attached && isActor(who), "calls are made in act(), by an actor");
        // Before the snapshot, so that going back to it does not plan it again.
        Inner memory inner = planned;
        delete planned;
        (inside, modelRefused, stored) = (false, false, false);
        string memory name = vm.toString(toTarget.length < 4 ? bytes("") : abi.encodePacked(bytes4(toTarget)));
        string memory accepted = vm.envString("HUNT_ACCEPTED");
        bool undo = vm.contains(accepted, string.concat("|", name, " "));
        uint256 before = undo ? vm.snapshotState() : 0;
        bool ok = compare(who, value, toTarget, toModel, answers, inner);
        if (bytes(kind).length == 0) {
            if (undo) vm.deleteStateSnapshot(before);
            return ok;
        }
        string memory what = string.concat(kind, " ", vm.toString(bytes(circumstance)));
        string memory any = string.concat("|", name, " ", kind, " *|");
        if (
            undo
                && (vm.contains(accepted, string.concat("|", name, " ", what, "|")) || vm.contains(accepted, any))
        ) {
            // This also undoes `kind`, and whatever else this contract stored.
            require(vm.revertToState(before), "the state could not be restored");
            line(string.concat("accepted ", what));
            return false;
        }
        over = true;
        line(string.concat("difference ", what, " ", vm.toString(bytes(detail))));
        return false;
    }

    function compare(
        address who,
        uint256 value,
        bytes memory toTarget,
        bytes memory toModel,
        bool answers,
        Inner memory inner
    ) private returns (bool) {
        (Result memory t, string memory became, bytes memory innerT) = onTarget(who, value, toTarget, inner);
        Result memory m = run(model, who, value, toModel, 0, address(0));
        line(
            string.concat(
                string.concat("call ", vm.toString(who), " ", vm.toString(value), " ", vm.toString(toTarget)),
                string.concat(" ", vm.toString(toModel), " ", vm.toString(t.ok), " ", vm.toString(m.ok)),
                string.concat(" ", vm.toString(answers))
            )
        );
        if (inner.by != address(0)) {
            line(
                string.concat(
                    string.concat("inside ", vm.toString(inner.by), " ", vm.toString(inner.value)),
                    string.concat(" ", vm.toString(inner.toTarget), " ", vm.toString(inner.toModel)),
                    string.concat(" ", became, " ", vm.toString(inner.answers))
                )
            );
        }
        if (t.ok != m.ok) return differs(t.ok ? "only-target-accepts" : "only-model-accepts", "");
        if (inside) {
            Result memory n = run(model, inner.by, inner.value, inner.toModel, 0, address(0));
            // Some contracts do nothing where the model refuses. Then everything
            // below must be as if that call had not been made. A refused call
            // leaves its caller what it was given for it, so `n` is right for that.
            modelRefused = !n.ok;
            if (n.ok && inner.answers && keccak256(innerT) != keccak256(n.ret)) {
                return differs("different-answer", string.concat(vm.toString(innerT), " / ", vm.toString(n.ret)));
            }
            for (uint256 i = 0; i < actors.length; i++) {
                m.paid[i] += n.paid[i];
                // Both began with `each`. What is spent can be more than that.
                unchecked {
                    m.tokens[i] += n.tokens[i] - each;
                }
            }
        }
        if (t.ok) {
            for (uint256 i = 0; i < actors.length; i++) {
                if (t.paid[i] != m.paid[i]) {
                    return differs("paid-differently", amounts(actors[i], t.paid[i], m.paid[i]));
                }
                if (t.tokens[i] != m.tokens[i]) {
                    return differs(
                        "paid-differently", string.concat("tokens left, ", amounts(actors[i], t.tokens[i], m.tokens[i]))
                    );
                }
            }
            // A call that was reentered may answer with what is true after both.
            if (answers && (!inside || modelRefused) && keccak256(t.ret) != keccak256(m.ret)) {
                return differs("different-answer", string.concat(vm.toString(t.ret), " / ", vm.toString(m.ret)));
            }
        }
        if (target.balance != model.balance) {
            return differs("holds-differently", amounts(target, target.balance, model.balance));
        }
        if (tokensOf(target) != tokensOf(model)) {
            return differs(
                "holds-differently", string.concat("tokens, ", amounts(target, tokensOf(target), tokensOf(model)))
            );
        }
        look();
        if (modelRefused && bytes(kind).length == 0) {
            // It may show much later, or in a call that hunt.json accepts.
            if (stored) return differs("different-storage", "");
            inside = false;
            line("nothing");
        }
        return t.ok;
    }

    // The call on the target, with the other one inside if there is a payment.
    function onTarget(address who, uint256 value, bytes memory data, Inner memory inner)
        private
        returns (Result memory r, string memory became, bytes memory answer)
    {
        if (inner.by == address(0)) return (run(target, who, value, data, 0, address(0)), "", "");
        Reenterer(payable(inner.by)).plan(target, inner.value, inner.toTarget);
        vm.startStateDiffRecording();
        r = run(target, who, value, data, inner.value, inner.by);
        Vm.AccountAccess[] memory all = vm.stopAndReturnStateDiff();
        (bool made, bool accepted, bytes memory a) = Reenterer(payable(inner.by)).result();
        if (!r.ok) {
            // Nothing has happened. If reentering is why, that is no loss to
            // anybody else, so compare the call without it.
            r = run(target, who, value, data, 0, address(0));
            return (r, r.ok ? "undone" : "not-made", "");
        }
        inside = accepted;
        if (accepted) {
            stored = stores(all, inner.by);
        } else {
            // It still has what it was given for its call.
            for (uint256 i = 0; i < actors.length; i++) if (actors[i] == inner.by) r.paid[i] -= inner.value;
        }
        return (r, accepted ? "accepted" : made ? "refused" : "not-made", a);
    }

    // Did the call that `by` made on the target leave any storage, of any
    // contract, other than it was? What it changes and puts back, such as a
    // lock, does not count.
    function stores(Vm.AccountAccess[] memory all, address by) private view returns (bool) {
        uint256 from = 0;
        // 0 is a call. The first on the target is the outer one, which `by` may
        // have made too; from inside, `by` makes one and no other.
        while (all[from].kind != 0 || all[from].account != target) from++;
        do from++;
        while (all[from].kind != 0 || all[from].accessor != by || all[from].account != target);
        // What it does is deeper, up to the next one that is not. 6 is the
        // rest of a call, after one that it made.
        uint256 end = from + 1;
        while (
            end < all.length
                && (all[end].depth > all[from].depth || (all[end].depth == all[from].depth && all[end].kind == 6))
        ) end++;
        for (uint256 i = from; i < end; i++) {
            // 4 is a new contract.
            if (all[i].kind == 4 && !all[i].reverted) return true;
            for (uint256 j = 0; j < all[i].storageAccesses.length; j++) {
                Vm.StorageAccess memory s = all[i].storageAccesses[j];
                if (s.isWrite && !s.reverted && changes(all, from, end, s.account, s.slot)) return true;
            }
        }
        return false;
    }

    // Is what the first of these calls found there not what the last one left?
    function changes(Vm.AccountAccess[] memory all, uint256 from, uint256 end, address account, bytes32 slot)
        private
        pure
        returns (bool)
    {
        bool found;
        bytes32 first;
        bytes32 last;
        for (uint256 i = from; i < end; i++) {
            for (uint256 j = 0; j < all[i].storageAccesses.length; j++) {
                Vm.StorageAccess memory s = all[i].storageAccesses[j];
                if (!s.isWrite || s.reverted || s.account != account || s.slot != slot) continue;
                if (!found) (found, first) = (true, s.previousValue);
                last = s.newValue;
            }
        }
        return first != last;
    }

    // The same question to both, which must have the same answer.
    function same(bytes memory toTarget, bytes memory toModel) internal {
        if (over || bytes(kind).length > 0) return;
        (bool okT, bytes memory retT) = target.staticcall{gas: GAS}(toTarget);
        (bool okM, bytes memory retM) = model.staticcall{gas: GAS}(toModel);
        bool agree = okT == okM && (!okT || keccak256(retT) == keccak256(retM));
        if (!attached) {
            require(agree, "a view of the target and the model differs at the start");
            require(okT, "a view fails at the start");
        }
        line(string.concat("view ", vm.toString(toTarget)));
        if (!agree) differs("different-view", string.concat(vm.toString(retT), " / ", vm.toString(retM)));
    }

    // For look(): a view of the target that no call here may change, such as the
    // balance of somebody who used it before. The model has nothing to compare
    // it with, because it has all of them as one number.
    function unchanged(bytes memory toTarget) internal {
        if (over || bytes(kind).length > 0) return;
        (bool ok, bytes memory ret) = target.staticcall{gas: GAS}(toTarget);
        bytes32 now_ = keccak256(abi.encode(ok, ret));
        bytes32 key = keccak256(toTarget);
        if (!attached) {
            require(ok, "a view fails at the start");
            atStart[key] = now_;
        }
        require(atStart[key] != 0, "unchanged() must also be used at the start");
        line(string.concat("unchanged ", vm.toString(toTarget)));
        if (atStart[key] != now_) differs("different-view", string.concat("it was to stay the same: ", vm.toString(ret)));
    }

    // Says that a call is not made, and why. The report counts these.
    function skip(string memory reason) internal {
        line(string.concat("skip ", vm.toString(bytes(reason))));
    }

    function wait(uint256 blocks, uint256 secs) internal {
        vm.roll(block.number + blocks);
        vm.warp(block.timestamp + secs);
        line(string.concat("wait ", vm.toString(blocks), " ", vm.toString(secs)));
    }

    // Slices of the word, so that choices are independent. `at` is below 32.
    function pick(uint256 word, uint256 at, uint256 n) internal pure returns (uint256) {
        return (word >> (8 * at)) % 256 % n;
    }

    // Amounts near the limits that matter; a uniform one is nearly always huge.
    function amount(uint256 word, uint256 at, uint256 limit) internal pure returns (uint256) {
        uint256 k = pick(word, at, 10);
        unchecked {
            if (k == 0) return 0;
            if (k == 1) return 1;
            if (k == 2) return limit;
            if (k == 3) return limit + 1;
            if (k == 4) return limit - 1;
            if (k == 5) return type(uint256).max;
            if (k == 6) return limit / 2;
        }
        return pick(word, at + 1, 100);
    }

    // The rest is for this contract.

    function isActor(address who) private view returns (bool) {
        for (uint256 i = 0; i < actors.length; i++) if (actors[i] == who) return true;
        return false;
    }

    // `more` is what `other` has too, for a call of its own.
    function run(address to, address who, uint256 value, bytes memory data, uint256 more, address other)
        private
        returns (Result memory r)
    {
        allot();
        for (uint256 i = 0; i < actors.length; i++) vm.deal(actors[i], 0);
        vm.deal(who, value);
        if (more > 0) vm.deal(other, other.balance + more);
        vm.prank(who, who);
        (r.ok, r.ret) = to.call{value: value, gas: GAS}(data);
        (r.paid, r.tokens) = (new uint256[](actors.length), new uint256[](actors.length));
        for (uint256 i = 0; i < actors.length; i++) {
            (r.paid[i], r.tokens[i]) = (actors[i].balance, tokensOf(actors[i]));
        }
    }

    // Gives every actor `each` tokens again.
    function allot() private {
        if (token == address(0)) return;
        for (uint256 i = 0; i < actors.length; i++) {
            uint256 has = tokensOf(actors[i]);
            if (has > each) move(actors[i], holder, has - each);
            if (has < each) move(holder, actors[i], each - has);
        }
    }

    function tokensOf(address who) private view returns (uint256) {
        if (token == address(0)) return 0;
        (bool ok, bytes memory ret) = token.staticcall(abi.encodeWithSignature("balanceOf(address)", who));
        require(ok && ret.length == 32, "the token does not tell a balance");
        return abi.decode(ret, (uint256));
    }

    function move(address from, address to, uint256 n) private {
        (uint256 a, uint256 b) = (tokensOf(from), tokensOf(to));
        require(a >= n, "the account that the tokens come from has too few");
        called(from, abi.encodeWithSignature("transfer(address,uint256)", to, n));
        require(tokensOf(from) == a - n && tokensOf(to) == b + n, "the token takes a fee, or rounds");
    }

    function approve(address who, address spender) private {
        called(who, abi.encodeWithSignature("approve(address,uint256)", spender, type(uint256).max));
    }

    // Some tokens return nothing.
    function called(address by, bytes memory data) private {
        vm.prank(by, by);
        (bool ok, bytes memory ret) = token.call(data);
        require(ok && (ret.length == 0 || abi.decode(ret, (bool))), "the token refuses");
    }

    function differs(string memory how, string memory more) private returns (bool) {
        // Its own kind, so that no entry for the calls by themselves accepts it.
        if (inside) {
            string memory what = modelRefused ? "the model refuses the call from inside, which does something: " : "";
            (kind, detail) =
                ("reentering-differs", string.concat(what, how, bytes(more).length > 0 ? ": " : "", more));
        } else {
            (kind, detail) = (how, more);
        }
        return false;
    }

    function amounts(address who, uint256 t, uint256 m) private pure returns (string memory) {
        return string.concat(vm.toString(who), ": ", vm.toString(t), " / ", vm.toString(m));
    }

    function line(string memory text) private {
        vm.writeLine(LOG, text);
    }
}
