// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import "forge-std/Test.sol";
import "../src/WishWishToken.sol";
import "./mocks/MockERC20.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {WishWishManager} from "../src/WishWishManager.sol";

contract WishWishTokenTest is Test {
    using ECDSA for bytes32;

    WishWishToken public wish;
    WishWishManager public wishWishManager;
    MockERC20 public usdc;

    address admin = address(0xA11CE);
    address user = address(0xBEEF);
    address minter = address(0x1337);
    address creator = address(0xC0DE);
    address usdcReceiver = makeAddr("usdcReceiver");
    address redemptionSigner;
    uint256 redemptionPrivateKey;

    address redeemer;
    uint256 redeemerPrivateKey;

    function setUp() public virtual {
        (redemptionSigner, redemptionPrivateKey) = makeAddrAndKey("signer");
        (redeemer, redeemerPrivateKey) = makeAddrAndKey("redeemer");

        usdc = new MockERC20("Mock USDC", "USDC", 6);
        usdc.mint(user, 1000e6);

        wishWishManager = new WishWishManager(ERC20(wish));

        vm.prank(admin);
        wish = new WishWishToken(address(usdc), usdcReceiver, redemptionSigner);

        vm.prank(admin);
        wish.setUSDCRedeemer(redeemer);
        vm.prank(admin);
        wish.setMinter(minter, true);
        vm.prank(admin);
        wish.setManager(address(wishWishManager));

        vm.prank(user);
        usdc.approve(address(wish), type(uint256).max);
    }

    function testDeploySuccess() public {
        assertEq(wish.name(), "wish wish");
        assertEq(wish.symbol(), "Wish");
        assertEq(wish.decimals(), 18);
        assertEq(wish.totalSupply(), 0);
        assertEq(address(wish.usdc()), address(usdc));
        assertEq(wish.usdcReceiver(), usdcReceiver);
        assertEq(wish.owner(), admin);
        assertEq(wish.redemptionSigner(), redemptionSigner);
        assertEq(wish.isMinter(minter), true);
        assertEq(wish.manager(), address(wishWishManager));
        assertEq(wish.usdcRedeemer(), redeemer);
    }

    function makeSignature(uint256 privKey, bytes32 hash) internal view returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privKey, hash);
        return abi.encodePacked(r, s, v);
    }

    // ----- ADMIN FUNCTIONS -----

    function testSetUSDCReceiverByAdmin() public {
        vm.prank(admin);
        address newReceiver = makeAddr("newReceiver");
        wish.setUSDCReceiver(newReceiver);
        assertEq(wish.usdcReceiver(), newReceiver);
    }

    function testSetUSDCReceiverByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.setUSDCReceiver(usdcReceiver);
    }

    function testSetUSDCRedeemerByAdmin() public {
        vm.prank(admin);
        address newRedeemer = makeAddr("newRedeemer");
        wish.setUSDCRedeemer(newRedeemer);
        assertEq(wish.usdcRedeemer(), newRedeemer);
    }

    function testSetUSDCRedeemerByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.setUSDCRedeemer(redeemer);
    }

    function testSetRedemptionSignerByAdmin() public {
        vm.prank(admin);
        address newSigner = makeAddr("newSigner");
        wish.setRedemptionSigner(newSigner);
        assertEq(wish.redemptionSigner(), newSigner);
    }

    function testSetRedemptionSignerByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.setRedemptionSigner(redemptionSigner);
    }

    function testSetMinterByAdmin() public {
        vm.prank(admin);
        wish.setMinter(minter, false);
        assertEq(wish.isMinter(minter), false);
    }

    function testSetMinterByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.setMinter(minter, false);
    }

    function testSetManagerByAdmin() public {
        vm.prank(admin);
        address newManager = makeAddr("newManager");
        wish.setManager(newManager);
        assertEq(wish.manager(), newManager);
    }

    function testSetManagerByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.setManager(address(wishWishManager));
    }

    function testTransferOwnershipByAdmin() public {
        vm.prank(admin);
        address newOwner = makeAddr("newOwner");
        wish.transferOwnership(newOwner);
        assertEq(wish.owner(), newOwner);
    }

    function testTransferOwnershipByNonAdmin() public {
        vm.prank(user);
        vm.expectRevert(WishWishToken.NotOwner.selector);
        wish.transferOwnership(admin);
    }

    // // ----- MINT TESTS -----

    function testMintWithUSDC() public {
        uint256 amount = 100e6; // 100 USDC
        uint256 usdcBalanceOfUserBefore = usdc.balanceOf(user);
        uint256 usdcBalanceOfReceiverBefore = usdc.balanceOf(usdcReceiver);

        vm.prank(user);
        wish.mintWithUSDC(user, amount);

        uint256 usdcBalanceOfUserAfter = usdc.balanceOf(user);
        uint256 usdcBalanceOfReceiverAfter = usdc.balanceOf(usdcReceiver);

        assertEq(wish.balanceOf(user), amount * 1e12);
        assertEq(usdcBalanceOfUserBefore - usdcBalanceOfUserAfter, amount);
        assertEq(usdcBalanceOfReceiverAfter - usdcBalanceOfReceiverBefore, amount);
    }

    function testMintWithUSDCRevertsOnZero() public {
        vm.expectRevert(WishWishToken.ZeroAmount.selector);
        vm.prank(user);
        wish.mintWithUSDC(user, 0);
    }

    function testMintWithFiat() public {
        uint256 wishBalanceOfUserBefore = wish.balanceOf(user);
        vm.prank(minter);
        wish.mintWithFiat(user, 10e18, "tx123");

        uint256 wishBalanceOfUserAfter = wish.balanceOf(user);

        assertEq(wishBalanceOfUserAfter, wishBalanceOfUserBefore + 10e18);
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

    // // ----- REDEEM TESTS -----

    function testRedeemRevertsOnZeroAmount() public {
        bytes memory dummySig = makeSignature(redemptionPrivateKey, keccak256("dummy").toEthSignedMessageHash());

        vm.expectRevert(WishWishToken.ZeroAmount.selector);
        vm.prank(user);
        wish.redeem(0, user, dummySig);
    }

    function testRedeemRevertsOnZeroReceiver() public {
        bytes memory dummySig = makeSignature(redemptionPrivateKey, keccak256("dummy").toEthSignedMessageHash());

        vm.expectRevert(WishWishToken.ZeroReceiver.selector);
        vm.prank(user);
        wish.redeem(1e18, address(0), dummySig);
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

        vm.prank(address(wishWishManager));
        wish.creditCreator(user, wishAmount);

        assertEq(wish.redeemableBalance(user), wishAmount);

        uint256 nonce = wish.userNonces(user);
        bytes32 hash = keccak256(abi.encodePacked(user, user, wishAmount, nonce));
        bytes32 signedHash = hash.toEthSignedMessageHash();
        bytes memory sig = makeSignature(redemptionPrivateKey, signedHash);

        vm.prank(redeemer);
        usdc.mint(redeemer, usdcAmount);
        vm.prank(redeemer);
        usdc.approve(address(wish), usdcAmount);

        uint256 usdcBalanceOfRedeemerBefore = usdc.balanceOf(redeemer);
        uint256 wishBalanceOfUserBefore = wish.balanceOf(user);

        vm.prank(user);
        wish.redeem(wishAmount, user, sig);

        uint256 usdcBalanceOfRedeemerAfter = usdc.balanceOf(redeemer);
        uint256 wishBalanceOfUserAfter = wish.balanceOf(user);
        
        assertEq(wish.userNonces(user), nonce + 1);
        assertEq(wish.redeemableBalance(user), 0);
        assertEq(usdcBalanceOfRedeemerAfter, usdcBalanceOfRedeemerBefore - usdcAmount);
        assertEq(wishBalanceOfUserAfter, wishBalanceOfUserBefore - wishAmount);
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

        vm.prank(address(wishWishManager));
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
}
