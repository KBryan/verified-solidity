// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Asks the wallet through the interface of ERC-1271, as another contract does.

interface Vm {
    function prank(address sender) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
}

interface IERC1271 {
    function isValidSignature(bytes32 hash, bytes calldata signature) external view returns (bytes4);
}

interface IWallet is IERC1271 {
    struct Step {
        uint256 time;
        bool msg;
    }

    function Wallet_isValidSignature(bytes32 hash, bytes calldata signature) external view returns (bytes4);
    function Hashes_approve(bytes32 hash) external payable returns (bool);
    function Hashes_revoke(bytes32 hash) external payable returns (bool);
    function Hashes_close() external payable returns (bool);
}

contract WalletTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    bytes4 constant VALID = 0x1626ba7e;
    bytes32 constant HASH = keccak256("a message");
    IWallet wallet;

    function setUp() public {
        bytes memory code = bytes.concat(
            vm.getCode("index.main.sol:ReachContract"), abi.encode(IWallet.Step({time: 0, msg: false}))
        );
        address at;
        assembly {
            at := create(0, add(code, 0x20), mload(code))
        }
        require(at != address(0), "not deployed");
        wallet = IWallet(at);
    }

    function test_the_selector_is_that_of_the_standard() public view {
        require(IERC1271.isValidSignature.selector == VALID, "selector");
        // A raw call, so that nothing but the four bytes finds the function
        (bool ok, bytes memory answer) = address(wallet).staticcall(abi.encodeWithSelector(0x1626ba7e, HASH, bytes("")));
        require(ok && answer.length == 32, "no answer");
    }

    function test_only_approved_hashes_are_valid() public {
        require(wallet.isValidSignature(HASH, "") != VALID, "before");
        wallet.Hashes_approve(HASH);
        require(wallet.isValidSignature(HASH, "") == VALID, "approved");
        require(wallet.isValidSignature(HASH, "any signature") == VALID, "signature is not used");
        require(wallet.isValidSignature(keccak256("another"), "") != VALID, "another");
        wallet.Hashes_revoke(HASH);
        require(wallet.isValidSignature(HASH, "") != VALID, "revoked");
    }

    function test_both_names_give_the_same_answer(bytes32 hash, bytes calldata signature, bool approve) public {
        if (approve) wallet.Hashes_approve(hash);
        require(wallet.isValidSignature(hash, signature) == wallet.Wallet_isValidSignature(hash, signature), "differ");
    }

    function test_only_the_owner_approves() public {
        vm.prank(address(0xBAD));
        (bool ok,) = address(wallet).call(abi.encodeCall(IWallet.Hashes_approve, (HASH)));
        require(!ok, "somebody else approved");
    }

    function test_nothing_is_valid_after_it_closes() public {
        wallet.Hashes_approve(HASH);
        wallet.Hashes_close();
        try wallet.isValidSignature(HASH, "") returns (bytes4 answer) {
            require(answer != VALID, "still valid");
        } catch {}
    }
}
