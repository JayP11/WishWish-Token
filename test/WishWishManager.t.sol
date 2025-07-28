// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {WishWishManager} from "src/WishWishManager.sol";
import {WishWishFactory} from "src/WishWishFactory.sol";
import {WishWishToken} from "src/WishWishToken.sol";
import {ERC20} from "solmate/tokens/ERC20.sol";
import {WishWishBox} from "src/WishWishBox.sol";
import {WishWishCollectable} from "src/WishWishCollectable.sol";
import {LibString} from "lib/solady/src/utils/LibString.sol";
import {WishWishTokenTest} from "./WishWishToken.t.sol";
import {console} from "forge-std/console.sol";

contract WishWishManagerTest is Test, WishWishTokenTest {
    WishWishFactory public factory;

    address publicUser = makeAddr("publicUser");
    address protocolFeeTo = makeAddr("protocolFeeTo");
    address signer;
    uint256 signerPrivateKey;
    string baseURI = "https://wishwish.io/";
    address royaltyReceiver = makeAddr("royaltyReceiver");
    uint256 protocolFeePercent = 0.2 ether; // 20%

    function setUp() public virtual override {
        super.setUp();
        (signer, signerPrivateKey) = makeAddrAndKey("signer");
        vm.startPrank(admin);
        wishWishManager = new WishWishManager(wish);
        factory = new WishWishFactory(address(wishWishManager));
        wish.setManager(address(wishWishManager));

        wishWishManager.setBaseURI(baseURI);
        wishWishManager.setProtocolFeeTo(protocolFeeTo);
        wishWishManager.setRoyaltyReceiver(royaltyReceiver);
        wishWishManager.setProtocolFeePercent(protocolFeePercent);
        wishWishManager.setSigner(signer);
        wishWishManager.setCollectionFactory(address(factory));
        vm.stopPrank();
    }

    function testDeploySuccessWishWishManager() public {
        assertEq(wishWishManager.baseURI(), baseURI);
        assertEq(wishWishManager.protocolFeeTo(), protocolFeeTo);
        assertEq(wishWishManager.royaltyReceiver(), royaltyReceiver);
        assertEq(wishWishManager.signer(), signer);
        assertEq(address(wishWishManager.collectionFactory()), address(factory));
    }

    function testSetBaseURIByAdmin() public {
        vm.startPrank(admin);
        wishWishManager.setBaseURI("https://newish.wishwish.io/");
        assertEq(wishWishManager.baseURI(), "https://newish.wishwish.io/");
        vm.stopPrank();
    }

    function testSetBaseURIByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setBaseURI("https://newish.wishwish.io/");
        vm.stopPrank();
    }

    function testSetRoyaltyReceiverByAdmin() public {
        vm.startPrank(admin);
        wishWishManager.setRoyaltyReceiver(makeAddr("newRoyaltyReceiver"));
        assertEq(wishWishManager.royaltyReceiver(), makeAddr("newRoyaltyReceiver"));
        vm.stopPrank();
    }

    function testSetRoyaltyReceiverByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setRoyaltyReceiver(makeAddr("newRoyaltyReceiver"));
        vm.stopPrank();
    }

    function testSetProtocolFeeToByAdmin() public {
        vm.startPrank(admin);
        wishWishManager.setProtocolFeeTo(makeAddr("newProtocolFeeTo"));
        assertEq(wishWishManager.protocolFeeTo(), makeAddr("newProtocolFeeTo"));
        vm.stopPrank();
    }

    function testSetProtocolFeeToByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setProtocolFeeTo(makeAddr("newProtocolFeeTo"));
        vm.stopPrank();
    }

    function testSetProtocolFeePercentByAdmin() public {
        vm.startPrank(admin);
        wishWishManager.setProtocolFeePercent(0.1 ether);
        vm.stopPrank();
    }

    function testSetProtocolFeePercentByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setProtocolFeePercent(0.1 ether);
        vm.stopPrank();
    }

    function testSetProtocolFeePercentTooHigh() public {
        vm.startPrank(admin);
        vm.expectRevert(WishWishManager.InvalidProtocolFeePercent.selector);
        wishWishManager.setProtocolFeePercent(1.01 ether);
        vm.stopPrank();
    }

    function testSetCollectionFactoryByAdmin() public {
        vm.startPrank(admin);
        wishWishManager.setCollectionFactory(makeAddr("newCollectionFactory"));
        assertEq(address(wishWishManager.collectionFactory()), makeAddr("newCollectionFactory"));
        vm.stopPrank();
    }

    function testSetCollectionFactoryByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setCollectionFactory(makeAddr("newCollectionFactory"));
        vm.stopPrank();
    }

    function testOnlyOwnerCanChangeSigner() public {
        vm.startPrank(admin);
        wishWishManager.setSigner(address(0x08));
        assertEq(wishWishManager.signer(), address(0x08));
        vm.stopPrank();
    }

    function testChangeSignerByNonAdmin() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setSigner(address(0x08));
        vm.stopPrank();
    }

    function testLaunchNewCollectionSuccess() public returns (uint256) {
        string memory collectionName = "Test Collection";
        uint16 collectionSupply = 100;

        uint256 collectionId = wishWishManager.launchNewCollection(
            collectionName, collectionSupply, creator, WishWishManager.CollectionType.BLIND_BOX
        );

        assertEq(collectionId, 1);
        assertEq(wishWishManager.maxCollectionId(), collectionId);

        (
            string memory savedName,
            uint16 maxSupply,
            address savedCreator,
            WishWishManager.CollectionType savedBoxType,
            address savedBox,
            address savedCollectable
        ) = wishWishManager.idToCollection(collectionId);

        assertEq(savedName, collectionName);
        assertEq(maxSupply, collectionSupply);
        assertTrue(savedBox != address(0));
        assertTrue(savedCollectable != address(0));
        assertEq(uint8(savedBoxType), uint8(WishWishManager.CollectionType.BLIND_BOX));
        assertEq(savedCreator, creator);
        assertEq(WishWishBox(savedBox).baseURI(), string.concat(baseURI, LibString.toHexString(savedBox)));
        assertEq(
            WishWishCollectable(savedCollectable).baseURI(),
            string.concat(baseURI, LibString.toHexString(savedCollectable))
        );

        return collectionId;
    }

    function testLaunchNewCollectionInvalidCreator() public {
        vm.expectRevert(WishWishManager.InvalidCreatorAddress.selector);
        wishWishManager.launchNewCollection(
            "Test Collection", 100, address(0), WishWishManager.CollectionType.BLIND_BOX
        );
    }

    function testLaunchNewCollectionZeroSupply() public {
        vm.expectRevert(WishWishManager.AmountZero.selector);
        wishWishManager.launchNewCollection("Test Collection", 0, creator, WishWishManager.CollectionType.BLIND_BOX);
    }

    function testMintBoxSuccess() public returns (uint256 collectionId, uint256[] memory tokenIds) {
        collectionId = testLaunchNewCollectionSuccess();

        (
            string memory savedName,
            uint16 maxSupply,
            address savedCreator,
            WishWishManager.CollectionType savedBoxType,
            address savedBox,
            address savedCollectable
        ) = wishWishManager.idToCollection(1);

        uint256 amountToMint = 5;
        WishWishManager.MintData memory mintData =
            WishWishManager.MintData({collectionId: 1, amount: amountToMint, fee: 1 ether});
        uint256 nonceToUse = wishWishManager.userNonces(publicUser);
        bytes memory signature = getSignedHashForMintBox(publicUser, nonceToUse, mintData);

        deal(address(wish), publicUser, 1 ether);
        uint256 startingId;
        {
            vm.startPrank(publicUser);
            wish.approve(address(wishWishManager), 1 ether);
            uint256 wishTokenBalanceOfProtocolFeeTo = wish.balanceOf(protocolFeeTo);
            uint256 wishTokenBalanceOfCreator = wish.balanceOf(creator);
            startingId = WishWishBox(savedBox).minted();

            wishWishManager.mintBox(mintData, signature);

            assertEq(wish.balanceOf(publicUser), 0);
            assertEq(wish.balanceOf(protocolFeeTo), wishTokenBalanceOfProtocolFeeTo + 0.2 ether);
            assertEq(wish.balanceOf(creator), wishTokenBalanceOfCreator + 0.8 ether);
            assertEq(wish.redeemableBalance(creator), 0.8 ether);

            assertEq(wishWishManager.userNonces(publicUser), nonceToUse + 1);
            assertEq(WishWishBox(savedBox).minted(), startingId + amountToMint);
            assertEq(WishWishBox(savedBox).balanceOf(publicUser), amountToMint);
        }
        tokenIds = new uint256[](amountToMint);
        uint256 len = 0;
        for (uint256 i = startingId + 1; i < startingId + amountToMint + 1; i++) {
            assertEq(WishWishBox(savedBox).ownerOf(i), publicUser);
            tokenIds[len] = i;
            len++;
        }
        return (collectionId, tokenIds);
    }

    function testMintBoxZeroAmount() public {
        testLaunchNewCollectionSuccess();
        WishWishManager.MintData memory mintData = WishWishManager.MintData({collectionId: 1, amount: 0, fee: 1 ether});

        vm.expectRevert(WishWishManager.AmountZero.selector);
        wishWishManager.mintBox(mintData, "");
    }

    function testMintBoxInvalidSignature() public {
        testLaunchNewCollectionSuccess();
        WishWishManager.MintData memory mintData = WishWishManager.MintData({collectionId: 1, amount: 1, fee: 1 ether});

        vm.expectRevert(WishWishManager.InvalidSignature.selector);
        wishWishManager.mintBox(mintData, "");
    }

    function testBatchMintBoxSuccess() public {
        testLaunchNewCollectionSuccess();

        (
            string memory savedName,
            uint16 maxSupply,
            address savedCreator,
            WishWishManager.CollectionType savedBoxType,
            address savedBox,
            address savedCollectable
        ) = wishWishManager.idToCollection(1);

        WishWishManager.MintData memory mintData1 = WishWishManager.MintData({collectionId: 1, amount: 5, fee: 1 ether});
        WishWishManager.MintData memory mintData2 = WishWishManager.MintData({collectionId: 1, amount: 3, fee: 1 ether});

        WishWishManager.MintData[] memory mintDataList = new WishWishManager.MintData[](2);
        mintDataList[0] = mintData1;
        mintDataList[1] = mintData2;

        bytes memory signature1 = getSignedHashForMintBox(publicUser, 0, mintData1);
        bytes memory signature2 = getSignedHashForMintBox(publicUser, 1, mintData2);

        bytes[] memory signatures = new bytes[](2);
        signatures[0] = signature1;
        signatures[1] = signature2;

        vm.startPrank(publicUser);
        deal(address(wish), publicUser, 2 ether);
        wish.approve(address(wishWishManager), 2 ether);
        uint256 wishTokenBalanceOfProtocolFeeTo = wish.balanceOf(protocolFeeTo);
        uint256 wishTokenBalanceOfCreator = wish.balanceOf(creator);
        uint256 nonceToUse = wishWishManager.userNonces(publicUser);
        uint256 startingId = WishWishBox(savedBox).minted();

        wishWishManager.batchMintBox(mintDataList, signatures);

        assertEq(wish.balanceOf(publicUser), 0);
        assertEq(wish.balanceOf(protocolFeeTo), wishTokenBalanceOfProtocolFeeTo + 0.4 ether);
        assertEq(wish.balanceOf(creator), wishTokenBalanceOfCreator + 1.6 ether);
        assertEq(wish.redeemableBalance(creator), 1.6 ether);

        assertEq(wishWishManager.userNonces(publicUser), nonceToUse + 2);
        assertEq(WishWishBox(savedBox).minted(), startingId + 8);
        assertEq(WishWishBox(savedBox).balanceOf(publicUser), 8);
        for (uint256 i = startingId + 1; i < startingId + 8 + 1; i++) {
            assertEq(WishWishBox(savedBox).ownerOf(i), publicUser);
        }
    }

    function testBatchMintBoxInvalidLength() public {
        testLaunchNewCollectionSuccess();
        WishWishManager.MintData memory mintData1 = WishWishManager.MintData({collectionId: 1, amount: 5, fee: 1 ether});
        WishWishManager.MintData[] memory mintDataList = new WishWishManager.MintData[](1);
        mintDataList[0] = mintData1;

        bytes[] memory signatures = new bytes[](2);
        signatures[0] = "";

        vm.expectRevert(WishWishManager.LengthMismatch.selector);
        wishWishManager.batchMintBox(mintDataList, signatures);
    }

    function testRevealBoxSuccess() public {
        (uint256 collectionId, uint256[] memory boxTokenIds) = testMintBoxSuccess();

        (
            string memory savedName,
            uint16 maxSupply,
            address savedCreator,
            WishWishManager.CollectionType savedBoxType,
            address savedBox,
            address savedCollectable
        ) = wishWishManager.idToCollection(collectionId);

        vm.startPrank(publicUser);
        wishWishManager.revealBox(collectionId, boxTokenIds);
        vm.stopPrank();

        for (uint256 i = 0; i < boxTokenIds.length; i++) {
            assertEq(WishWishCollectable(savedCollectable).ownerOf(boxTokenIds[i]), publicUser);
        }
        assertEq(WishWishBox(savedBox).balanceOf(publicUser), 0);
    }

    function testRevealBoxWithoutOwner() public {
        (uint256 collectionId, uint256[] memory boxTokenIds) = testMintBoxSuccess();
        vm.startPrank(publicUser);
        boxTokenIds[0] = 1000000;
        vm.expectRevert();
        wishWishManager.revealBox(collectionId, boxTokenIds);
        vm.stopPrank();
    }

    function getSignedHashForMintBox(address caller, uint256 nonce, WishWishManager.MintData memory mintData)
        public
        view
        returns (bytes memory)
    {
        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                wishWishManager.DOMAIN_SEPARATOR(),
                keccak256(
                    abi.encode(
                        wishWishManager.MINT_TYPE_HASH(),
                        mintData.collectionId,
                        mintData.amount,
                        mintData.fee,
                        caller,
                        nonce
                    )
                )
            )
        );

        return makeSignature(signerPrivateKey, digest);
    }
}
