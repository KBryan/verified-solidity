// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Makes the calls that the reference interpreter chose on an emitted contract,
// and compares what happens with what the interpreter says must happen. Used by
// scripts/check-verum-interpreter.sh, which writes one contract for each
// program, and calls/NAME.jsonl with one sequence of calls on each line.

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
    function readLine(string calldata path) external view returns (string memory);
    function parseJsonBool(string calldata json, string calldata key) external pure returns (bool);
    function parseJsonUint(string calldata json, string calldata key) external pure returns (uint256);
    function parseJsonBytes(string calldata json, string calldata key) external pure returns (bytes memory);
    function parseJsonUintArray(string calldata json, string calldata key) external pure returns (uint256[] memory);
    function parseJsonBytesArray(string calldata json, string calldata key) external pure returns (bytes[] memory);
    function parseJsonStringArray(string calldata json, string calldata key) external pure returns (string[] memory);
    function parseJsonAddressArray(string calldata json, string calldata key)
        external
        pure
        returns (address[] memory);
    function toString(uint256 value) external pure returns (string memory);
    function toString(bytes calldata value) external pure returns (string memory);
}

abstract contract Replay {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    // In the interpreter's order. The first one deploys.
    address[5] accounts = [address(0x4057), address(0xA11CE), address(0xB0B), address(0xCA401), address(0x9A7EE)];

    struct Calls {
        string[] what;
        address[] who;
        uint256[] value;
        bytes[] data;
        string[] why; // empty: it must be accepted
        bytes[] answer;
        uint256[] paid; // to each account, for each call
        uint256[] held;
        bytes[] reads;
        bytes[] seen; // the answers to `reads`, after the deployment and each call
    }

    function name() internal pure virtual returns (string memory);
    function expected() internal pure virtual returns (uint256);

    function calls() internal pure virtual returns (string memory) {
        return name();
    }

    function test_the_contract_does_what_the_program_says() public {
        string memory path = string.concat("calls/", calls(), ".jsonl");
        uint256 n = 0;
        while (true) {
            string memory line = vm.readLine(path);
            if (bytes(line).length == 0) break;
            // A call of its own, so that memory is released.
            this.sequence(line);
            n++;
        }
        // No calls is not agreement.
        require(n > 0 && n == expected(), string.concat("only ", vm.toString(n), " sequences"));
    }

    function sequence(string calldata line) external {
        string memory where = string.concat("sequence ", vm.toString(vm.parseJsonUint(line, ".number")));
        address app = deploy(vm.parseJsonBytes(line, ".published"));
        bool deployed = vm.parseJsonBool(line, ".deployed");
        if (deployed != (app != address(0))) {
            revert(string.concat(where, ": the deployment is ", deployed ? "refused" : "accepted", " by the contract only"));
        }
        if (!deployed) return;
        Calls memory c = Calls({
            what: vm.parseJsonStringArray(line, ".what"),
            who: vm.parseJsonAddressArray(line, ".who"),
            value: vm.parseJsonUintArray(line, ".value"),
            data: vm.parseJsonBytesArray(line, ".data"),
            why: vm.parseJsonStringArray(line, ".why"),
            answer: vm.parseJsonBytesArray(line, ".answer"),
            paid: vm.parseJsonUintArray(line, ".paid"),
            held: vm.parseJsonUintArray(line, ".held"),
            reads: vm.parseJsonBytesArray(line, ".reads"),
            seen: vm.parseJsonBytesArray(line, ".seen")
        });
        uint256 n = c.what.length;
        require(n > 0 && c.paid.length == 5 * n, "no calls");
        require(c.seen.length == c.reads.length * (n + 1), "not every answer");
        string memory wrong = look(app, c, 0);
        if (bytes(wrong).length > 0) revert(string.concat(where, ", after the deployment", wrong));
        for (uint256 i = 0; i < n; i++) {
            wrong = one(app, c, i);
            if (bytes(wrong).length == 0) wrong = look(app, c, i + 1);
            if (bytes(wrong).length == 0) continue;
            where = string.concat(where, wrong);
            for (uint256 j = 0; j <= i; j++) where = string.concat(where, "\n  ", c.what[j]);
            revert(where);
        }
    }

    function deploy(bytes memory published) internal returns (address a) {
        bytes memory code = abi.encodePacked(vm.getCode(string.concat(name(), ".sol:ReachContract")), published);
        vm.prank(accounts[0]);
        assembly {
            a := create(0, add(code, 0x20), mload(code))
        }
    }

    // One call. Gives what is wrong, or nothing.
    function one(address app, Calls memory c, uint256 i) internal returns (string memory) {
        for (uint256 a = 0; a < 5; a++) vm.deal(accounts[a], 0);
        vm.deal(c.who[i], c.value[i]);
        vm.prank(c.who[i]);
        (bool ok, bytes memory ret) = app.call{value: c.value[i]}(c.data[i]);
        bool accepts = bytes(c.why[i]).length == 0;
        if (ok != accepts) {
            return ok
                ? string.concat(": the contract accepts what the program refuses (", c.why[i], ")")
                : ": the contract refuses what the program accepts";
        }
        if (app.balance != c.held[i]) return ": the contract holds another amount";
        for (uint256 a = 0; a < 5; a++) {
            // Whoever is refused keeps what they sent.
            uint256 due = c.paid[5 * i + a] + (!ok && accounts[a] == c.who[i] ? c.value[i] : 0);
            if (accounts[a].balance != due) return ": an account is paid another amount";
        }
        if (ok && keccak256(ret) != keccak256(c.answer[i])) return differ(": another answer", ret, c.answer[i]);
        return "";
    }

    // Reads every view and map. An empty answer means that the read fails.
    function look(address app, Calls memory c, uint256 at) internal view returns (string memory) {
        uint256 n = c.reads.length;
        for (uint256 r = 0; r < n; r++) {
            (bool ok, bytes memory ret) = app.staticcall(c.reads[r]);
            bytes memory want = c.seen[at * n + r];
            if (ok != (want.length > 0) || (ok && keccak256(ret) != keccak256(want))) {
                return differ(string.concat(": another state, read with ", vm.toString(c.reads[r])), ret, want);
            }
        }
        return "";
    }

    function differ(string memory what, bytes memory got, bytes memory want) internal pure returns (string memory) {
        return string.concat(what, ": ", vm.toString(got), " and not ", vm.toString(want));
    }
}
