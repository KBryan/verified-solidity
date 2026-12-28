// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// A shop with a price and a stock. The host is the merchant.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    uint256 constant PRICE = 3;
    uint256 constant STOCK = 3;
    uint256 left = STOCK;

    function attach() internal override {
        actor(host, true);
        actor(a, false);
        actor(b, false);
        deployModel(host, 0, abi.encode(0, PRICE, STOCK));
    }

    // The model has no stock to show once everything is sold.
    function look() internal override {
        if (left > 0) same(sig("left()"), sig("Shop_stock()"));
    }

    function act(uint256 word) internal override {
        uint256 quantity = pick(word, 1, 2) == 0 ? 1 : amount(word, 2, left);
        if (quantity != 1) when("the quantity is not 1");
        uint256 value = PRICE;
        if (pick(word, 4, 4) == 0) value = pick(word, 5, 2) == 0 ? (quantity % 100) * PRICE : pick(word, 6, 9);
        // look() runs before both() returns.
        uint256 before = left;
        if (quantity == 1 && value == PRICE && left > 0) left--;
        if (
            !both(
                actors[pick(word, 0, 3)],
                value,
                abi.encodeWithSignature("buy(uint256)", quantity),
                abi.encodeWithSignature("Customer_buy(uint256)", quantity),
                true
            )
        ) left = before;
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }
}
