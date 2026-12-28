// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Makes calls on an emitted contract, and writes down what happens. It does
// not know what must happen: scripts/verum-differential.py compares what is
// written here with what the reference interpreter says.
//
// calls/NAME.jsonl has one sequence of calls on each line, of which the first
// deploys the contract. seen/NAME.jsonl gets one line for each of them.

interface Vm {
    function etch(address who, bytes calldata code) external;
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function recordLogs() external;
    function getRecordedLogs() external returns (Log[] memory);
    function getCode(string calldata artifact) external view returns (bytes memory);
    function readLine(string calldata path) external view returns (string memory);
    function writeLine(string calldata path, string calldata data) external;
    function parseJsonUint(string calldata json, string calldata key) external pure returns (uint256);
    function parseJsonAddress(string calldata json, string calldata key) external pure returns (address);
    function parseJsonUintArray(string calldata json, string calldata key) external pure returns (uint256[] memory);
    function parseJsonBytesArray(string calldata json, string calldata key) external pure returns (bytes[] memory);
    function parseJsonStringArray(string calldata json, string calldata key) external pure returns (string[] memory);
    function parseJsonAddressArray(string calldata json, string calldata key)
        external
        pure
        returns (address[] memory);
    function toString(uint256 value) external pure returns (string memory);
    function toString(bytes calldata value) external pure returns (string memory);

    struct Log {
        bytes32[] topics;
        bytes data;
        address emitter;
    }
}

// Whatever a sequence needs is set before each call.
contract ReplayToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function set(address who, address spender, uint256 n) external {
        balanceOf[who] = n;
        allowance[who][spender] = n;
    }

    function transfer(address to, uint256 n) external returns (bool) {
        balanceOf[msg.sender] -= n;
        balanceOf[to] += n;
        return true;
    }

    function transferFrom(address from, address to, uint256 n) external returns (bool) {
        allowance[from][msg.sender] -= n;
        balanceOf[from] -= n;
        balanceOf[to] += n;
        return true;
    }
}

interface Emitted {
    function _reachCurrentState() external view returns (uint256, bytes memory);
}

abstract contract Replay {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    struct Calls {
        address[] accounts;
        ReplayToken token;
        address[] who;
        uint256[] value;
        uint256[] tokens;
        uint256[] time;
        string[] sig; // of the function of an API
        bytes[] args;
        // A step has a function for each state in which the contract waits for
        // it: for call `choiceFor`, in state `choiceState`, this one.
        uint256[] choiceFor;
        uint256[] choiceState;
        string[] choiceSig;
        bytes[] reads;
        // For each call, an account that refuses to be paid while it runs, or 0.
        address[] refuses;
    }

    function name() internal pure virtual returns (string memory);

    function test_replay() public {
        string memory path = string.concat("calls/", name(), ".jsonl");
        while (true) {
            string memory line = vm.readLine(path);
            if (bytes(line).length == 0) break;
            // A call of its own, so that memory is released.
            this.sequence(line);
        }
    }

    function sequence(string calldata line) external {
        Calls memory c = Calls({
            accounts: vm.parseJsonAddressArray(line, ".accounts"),
            token: ReplayToken(vm.parseJsonAddress(line, ".token")),
            who: vm.parseJsonAddressArray(line, ".who"),
            value: vm.parseJsonUintArray(line, ".value"),
            tokens: vm.parseJsonUintArray(line, ".tokens"),
            time: vm.parseJsonUintArray(line, ".time"),
            sig: vm.parseJsonStringArray(line, ".sig"),
            args: vm.parseJsonBytesArray(line, ".args"),
            choiceFor: vm.parseJsonUintArray(line, ".choiceFor"),
            choiceState: vm.parseJsonUintArray(line, ".choiceState"),
            choiceSig: vm.parseJsonStringArray(line, ".choiceSig"),
            reads: vm.parseJsonBytesArray(line, ".reads"),
            refuses: vm.parseJsonAddressArray(line, ".refuses")
        });
        vm.etch(address(c.token), type(ReplayToken).runtimeCode);
        string memory path = string.concat("seen/", name(), ".jsonl");
        string memory number = vm.toString(vm.parseJsonUint(line, ".number"));
        address app;
        for (uint256 i = 0; i < c.who.length; i++) {
            string memory out;
            (app, out) = one(app, c, i);
            vm.writeLine(path, string.concat('{"number":', number, ',"step":', vm.toString(i), out, "}"));
            if (app == address(0)) break;
        }
    }

    function one(address app, Calls memory c, uint256 i) internal returns (address, string memory) {
        address who = c.who[i];
        for (uint256 a = 0; a < c.accounts.length; a++) {
            vm.deal(c.accounts[a], 0);
            c.token.set(c.accounts[a], app, 0);
        }
        vm.deal(who, c.value[i]);
        c.token.set(who, app, c.tokens[i]);
        vm.roll(c.time[i]);
        vm.recordLogs();
        bool ok;
        bytes memory ret;
        if (i == 0) {
            bytes memory code = abi.encodePacked(vm.getCode(string.concat(name(), ".sol:ReachContract")), c.args[0]);
            uint256 value = c.value[0];
            vm.prank(who);
            assembly {
                app := create(value, add(code, 0x20), mload(code))
            }
            ok = app != address(0);
        } else {
            bytes memory data = abi.encodePacked(bytes4(keccak256(bytes(signature(app, c, i)))), c.args[i]);
            // PUSH1 0, PUSH1 0, REVERT
            if (c.refuses[i] != address(0)) vm.etch(c.refuses[i], hex"60006000fd");
            vm.prank(who);
            (ok, ret) = app.call{value: c.value[i]}(data);
            if (c.refuses[i] != address(0)) vm.etch(c.refuses[i], "");
        }
        return (app, string.concat(',"accepted":', ok ? "true" : "false", ',"returned":"', vm.toString(ret), '"', look(app, c)));
    }

    function signature(address app, Calls memory c, uint256 i) internal view returns (string memory sig) {
        sig = c.sig[i];
        if (bytes(sig).length > 0) return sig;
        (uint256 state,) = Emitted(app)._reachCurrentState();
        for (uint256 j = 0; j < c.choiceFor.length; j++) {
            if (c.choiceFor[j] != i) continue;
            // In a state that is not one of them, all must be refused.
            if (bytes(sig).length == 0 || c.choiceState[j] == state) sig = c.choiceSig[j];
        }
    }

    function look(address app, Calls memory c) internal returns (string memory out) {
        out = string.concat(',"events":[', logs(app), '],"balances":[');
        for (uint256 a = 0; a < c.accounts.length; a++) out = item(out, a, vm.toString(c.accounts[a].balance));
        out = string.concat(out, '],"tokenBalances":[');
        for (uint256 a = 0; a < c.accounts.length; a++) out = item(out, a, vm.toString(c.token.balanceOf(c.accounts[a])));
        out = string.concat(out, '],"held":"', vm.toString(app.balance), '","tokensHeld":"');
        out = string.concat(out, vm.toString(c.token.balanceOf(app)), '"');
        if (app == address(0)) return out;
        (uint256 step, bytes memory state) = Emitted(app)._reachCurrentState();
        out = string.concat(out, ',"at":', vm.toString(step), ',"state":"', vm.toString(state), '"');
        out = string.concat(out, ',"terminated":', step == 0 ? "true" : "false", ',"seen":[');
        for (uint256 r = 0; r < c.reads.length; r++) {
            (bool ok, bytes memory ret) = app.staticcall(c.reads[r]);
            // An empty answer means that the read fails.
            out = item(out, r, ok ? vm.toString(ret) : "0x");
        }
        out = string.concat(out, "]");
    }

    function logs(address app) internal returns (string memory out) {
        Vm.Log[] memory all = vm.getRecordedLogs();
        uint256 n = 0;
        for (uint256 i = 0; i < all.length; i++) {
            if (all[i].emitter != app || app == address(0)) continue;
            string memory log = string.concat(vm.toString(abi.encodePacked(all[i].topics)), " ", vm.toString(all[i].data));
            out = item(out, n++, log);
        }
    }

    function item(string memory out, uint256 at, string memory s) internal pure returns (string memory) {
        return string.concat(out, at == 0 ? '"' : ',"', s, '"');
    }
}
