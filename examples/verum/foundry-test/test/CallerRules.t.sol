// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Authority.t.sol";

// Who can pass each rule of ../caller-rules.verum, from `api B by Merchant` or
// from `allowing`: in `call`, `fork` and `reduce`, with and without `checking`,
// through the named function and the numbered step that does the same.
contract CallerRules is Authority {
    string constant C = "caller-rules";

    function start() internal {
        begin(C, 0, abi.encode(0));
    }

    function table() internal override {
        start();
        row(C, "B_plain()", "", 0, HOST);
        row(C, "_reachp_1((uint256,bool))", abi.encode(0, false), 0, HOST);
        go(host, 0, "B_plain()", "");

        row(C, "A_checked(uint256)", abi.encode(9), 0, HOST);
        row(C, "A_checked(uint256)", abi.encode(10), 0, NOBODY);
        row(C, "_reachp_2((uint256,(uint256)))", abi.encode(0, 9), 0, HOST);
        go(host, 0, "A_checked(uint256)", abi.encode(9));

        row(C, "B_forkPlain()", "", 0, HOST);
        row(C, "A_forkChecked(uint256)", abi.encode(9), 0, HOST);
        row(C, "A_forkChecked(uint256)", abi.encode(10), 0, NOBODY);
        for (uint256 i = 0; i < 2; i++) {
            row(C, "_reachp_3((uint256,(uint8,(uint256),bool)))", abi.encode(0, i, 9, false), 0, HOST);
        }

        loop("B_forkPlain()", "");
        loop("A_forkChecked(uint256)", abi.encode(9));
    }

    // The steps after the fork are numbered separately for each of its cases.
    function loop(string memory sig, bytes memory args) internal {
        start();
        go(host, 0, "B_plain()", "");
        go(host, 0, "A_checked(uint256)", abi.encode(9));
        go(host, 0, sig, args);
        bool first = run(app, host, 0, abi.encodeWithSignature("_reachp_4((uint256))", 0)).ok;
        if (!first) go(host, 0, "_reachp_7((uint256))", abi.encode(0));
        string memory step =
            first ? "_reachp_6((uint256,(uint8,bool,bool,(uint256))))" : "_reachp_9((uint256,(uint8,bool,bool,(uint256))))";

        row(C, "A_pay()", "", 5, ANYONE);
        row(C, step, abi.encode(0, 0, false, false, 0), 5, ANYONE);
        go(alice, 5, "A_pay()", "");
        row(C, "A_spend()", "", 0, HOST);
        row(C, "B_spendChecked(uint256)", abi.encode(5), 0, HOST);
        row(C, "B_spendChecked(uint256)", abi.encode(6), 0, NOBODY);
        row(C, step, abi.encode(0, 1, false, false, 0), 0, HOST);
        row(C, step, abi.encode(0, 2, false, false, 5), 0, HOST);

        go(host, 0, "B_spendChecked(uint256)", abi.encode(2));
        require(host.balance == 2, "the merchant is paid");
        go(host, 0, "A_spend()", "");
        require(host.balance == 3 && app.balance == 0, "the rest");
    }
}
