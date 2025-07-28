// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import "forge-std/Test.sol";
import "../src/WishWishToken.sol";
import "./mocks/MockERC20.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract WishWishTokenTest is Test {
    using ECDSA for bytes32;

    WishWishToken public wish;
    MockERC20 public usdc;

    address admin = address(0xA11CE);
    address user = address(0xBEEF);
    address minter = address(0x1337);
    address creator = address(0xC0DE);
    address manager = address(0xFAFA);
    address redemptionSigner;
    uint256 redemptionPrivateKey;

    address redeemer;
    uint256 redeemerPrivateKey;

    function setUp() public {
        (redemptionSigner, redemptionPrivateKey) = makeAddrAndKey("signer");
        (redeemer, redeemerPrivateKey) = makeAddrAndKey("redeemer");

        usdc = new MockERC20("Mock USDC", "USDC", 6);
        usdc.mint(user, 1000e6);

        vm.prank(admin);
        wish = new WishWishToken(address(usdc), address(0xDEAD), redemptionSigner);

        vm.prank(admin);
        wish.setUSDCRedeemer(redeemer);
        vm.prank(admin);
        wish.setMinter(minter, true);
        vm.prank(admin);
        wish.setManager(manager);

        vm.prank(user);
        usdc.approve(address(wish), type(uint256).max);
    }

    function makeSignature(uint256 privKey, bytes32 hash) internal view returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privKey, hash);
        return abi.encodePacked(r, s, v);
    }

    // ----- MINT TESTS -----

    function testMintWithUSDC() public {
        uint256 amount = 100e6; // 100 USDC

        vm.prank(user);
        wish.mintWithUSDC(user, amount);

        assertEq(wish.balanceOf(user), amount * 1e12);
    }

    function testMintWithUSDCRevertsOnZero() public {
        vm.expectRevert(WishWishToken.ZeroAmount.selector);
        vm.prank(user);
        wish.mintWithUSDC(user, 0);
    }

    function testMintWithFiat() public {
        vm.prank(minter);
        wish.mintWithFiat(user, 10e18, "tx123");

        assertEq(wish.balanceOf(user), 10e18);
        assertTrue(wish.processedFiatTx("tx123"));
    }

    function testMintWithFiatRevertsOnZeroAmount() public {
        vm.expectRevert(WishWishToken.ZeroAmount.selector);
        vm.prank(minter);
        wish.mintWithFiat(user, 0, "tx0");
    }

    function testMintWithFiatRevertsOnDuplicateTx() public {
        vm.prank(minter);
        wish.mintWithFiat(user, 1e18, "dup");

        vm.expectRevert(WishWishToken.DuplicateFiatTx.selector);
        vm.prank(minter);
        wish.mintWithFiat(user, 1e18, "dup");
    }

    // ----- REDEEM TESTS -----

    function testRedeemRevertsOnZeroAmount() public {
        bytes memory dummySig = makeSignature(redemptionPrivateKey, keccak256("dummy").toEthSignedMessageHash());

        vm.expectRevert(WishWishToken.ZeroAmount.selector);
        vm.prank(user);
        wish.redeem(0, user, dummySig);
    }

    function testRedeemWithValidSignature() public {
        uint256 wishAmount = 10e18;
        uint256 usdcAmount = wishAmount / 1e12;

        vm.prank(minter);
        wish.mintWithFiat(user, wishAmount, "fiat");

        uint256 balanceBefore = usdc.balanceOf(user);
        if (balanceBefore > 0) {
            vm.prank(user);
            usdc.burn(user, balanceBefore);
        }

        vm.prank(manager);
        wish.creditCreator(user, wishAmount);

        uint256 nonce = wish.userNonces(user);
        bytes32 hash = keccak256(abi.encodePacked(user, user, wishAmount, nonce));
        bytes32 signedHash = hash.toEthSignedMessageHash();
        bytes memory sig = makeSignature(redemptionPrivateKey, signedHash);

        vm.prank(redeemer);
        usdc.mint(redeemer, usdcAmount);
        vm.prank(redeemer);
        usdc.approve(address(wish), usdcAmount);

        vm.prank(user);
        wish.redeem(wishAmount, user, sig);

        assertEq(usdc.balanceOf(user), usdcAmount);
        assertEq(wish.balanceOf(user), 0);
        assertEq(wish.userNonces(user), nonce + 1);
    }

    function testRedeemWithInvalidSignatureReverts() public {
        uint256 wishAmount = 10e18;

        vm.prank(minter);
        wish.mintWithFiat(user, wishAmount, "f");

        (, uint256 fakeKey) = makeAddrAndKey("hacker");
        uint256 nonce = wish.userNonces(user);
        bytes32 hash = keccak256(abi.encodePacked(user, user, wishAmount, nonce));
        bytes32 signedHash = hash.toEthSignedMessageHash();
        bytes memory badSig = makeSignature(fakeKey, signedHash);

        vm.expectRevert(WishWishToken.InvalidSignature.selector);
        vm.prank(user);
        wish.redeem(wishAmount, user, badSig);
    }

    function testReplaySignatureReverts() public {
        uint256 wishAmount = 10e18;
        uint256 usdcAmount = wishAmount / 1e12;

        vm.prank(minter);
        wish.mintWithFiat(user, wishAmount, "fiat");

        vm.prank(manager);
        wish.creditCreator(user, wishAmount);

        uint256 nonce = wish.userNonces(user);
        bytes32 hash = keccak256(abi.encodePacked(user, user, wishAmount, nonce));
        bytes32 signedHash = hash.toEthSignedMessageHash();
        bytes memory sig = makeSignature(redemptionPrivateKey, signedHash);

        vm.prank(redeemer);
        usdc.mint(redeemer, usdcAmount * 2);
        vm.prank(redeemer);
        usdc.approve(address(wish), type(uint256).max);

        vm.prank(user);
        wish.redeem(wishAmount, user, sig);

        vm.expectRevert(WishWishToken.InvalidSignature.selector);
        vm.prank(user);
        wish.redeem(wishAmount, user, sig);
    }

    // ----- ACCESS CONTROL -----

    function testSettersRevertIfNotOwner() public {
        vm.expectRevert(WishWishToken.NotOwner.selector);
        vm.prank(user);
        wish.setUSDCReceiver(address(0x123));

        vm.expectRevert(WishWishToken.NotOwner.selector);
        vm.prank(user);
        wish.setUSDCRedeemer(address(0x456));

        vm.expectRevert(WishWishToken.NotOwner.selector);
        vm.prank(user);
        wish.setRedemptionSigner(address(0x789));

        vm.expectRevert(WishWishToken.NotOwner.selector);
        vm.prank(user);
        wish.setMinter(address(0x1337), true);
    }

    function testOwnershipTransfer() public {
        address newOwner = address(0xB0B);

        vm.prank(admin);
        wish.transferOwnership(newOwner);

        vm.prank(newOwner);
        wish.setMinter(address(0xABC), true);

        vm.expectRevert(WishWishToken.NotOwner.selector);
        vm.prank(admin);
        wish.setMinter(address(0xDEF), true);
    }
}
