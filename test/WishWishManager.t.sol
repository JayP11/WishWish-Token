// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {WishWishManager} from "src/WishWishManager.sol";
import {WishWishFactory} from "src/WishWishFactory.sol";
import {WishWishToken} from "src/WishWishToken.sol";
import {ERC20} from "solmate/tokens/ERC20.sol";
import {WishWishTokenTest} from "./WishWishToken.t.sol";

// contract MockWishToken is ERC20("Wish", "WISH", 18) {
//     function mint(address to, uint256 amount) external {
//         _mint(to, amount);
//     }
// }

contract WishWishManagerTest is Test, WishWishTokenTest {
    // address creator = address(0x0c);
    WishWishFactory public factory;
    // MockWishToken public wishToken;
    address publicUser = address(0x09);
    address protocolFeeTo = address(0x0d);
    address signer = address(0x0f);
    address receiver = address(0x0e);

    uint256 signerPrivateKey;
    string baseURI = "https://wishwishtoken.io/";
    uint256 protocolFeePercent = 0.2 ether; // 20%
    address royaltyReceiver = makeAddr("royaltyReceiver");

    // string baseURI = "https://wishwish.io/";
    // uint256 protocolFeePercent = 0.2 ether; // 20%

    function setUp() public virtual override {
        super.setUp();
        (signer, signerPrivateKey) = makeAddrAndKey("signer");
        vm.startPrank(admin);
        wishWishManager = new WishWishManager(wish);
        factory = new WishWishFactory(address(wishWishManager));
        wish.setManager(address(wishWishManager));

        wishWishManager.setBaseURI(baseURI);
        wishWishManager.setRoyaltyReceiver(royaltyReceiver);
        wishWishManager.setProtocolFeeTo(protocolFeeTo);
        wishWishManager.setProtocolFeePercent(protocolFeePercent);
        wishWishManager.setSigner(signer);
        wishWishManager.setCollectionFactory(address(factory));
        vm.stopPrank();
    }

    function testWishWishManagerConstructor() public view {
        assertEq(wishWishManager.baseURI(), baseURI);
        assertEq(wishWishManager.royaltyReceiver(), royaltyReceiver);
        assertEq(wishWishManager.protocolFeeTo(), protocolFeeTo);
        // assertEq(wishWishManager.protocolFeePercent(), protocolFeePercent);
        assertEq(
            address(wishWishManager.collectionFactory()),
            address(factory)
        );
        assertEq(wishWishManager.signer(), signer);
    }

    function testSetBaseURIAccessControl() public {
        vm.startPrank(admin);
        wishWishManager.setBaseURI("https://newish.wishwish.io/");
        assertEq(wishWishManager.baseURI(), "https://newish.wishwish.io/");
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setBaseURI("https://malicious.wishwish.io/");
        vm.stopPrank();
    }

    function testSetRoyaltyReceiverAccessControl() public {
        address newReceiver = makeAddr("newRoyaltyReceiver");

        vm.startPrank(admin);
        wishWishManager.setRoyaltyReceiver(newReceiver);
        assertEq(wishWishManager.royaltyReceiver(), newReceiver);
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setRoyaltyReceiver(makeAddr("maliciousReceiver"));
        vm.stopPrank();
    }

    function testSetProtocolFeeToAccessControl() public {
        address newProtocolFeeTo = makeAddr("newProtocolFeeTo");

        vm.startPrank(admin);
        wishWishManager.setProtocolFeeTo(newProtocolFeeTo);
        assertEq(wishWishManager.protocolFeeTo(), newProtocolFeeTo);
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setProtocolFeeTo(makeAddr("maliciousProtocolFeeTo"));
        vm.stopPrank();
    }

    function testSetProtocolFeePercentAccessControl() public {
        uint256 newFee = 0.1 ether;

        vm.startPrank(admin);
        wishWishManager.setProtocolFeePercent(newFee);
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setProtocolFeePercent(0.2 ether);
        vm.stopPrank();
    }

    function testSetProtocolFeePercentTooHigh() public {
        vm.startPrank(admin);
        vm.expectRevert(WishWishManager.InvalidProtocolFeePercent.selector);
        wishWishManager.setProtocolFeePercent(1.01 ether);
        vm.stopPrank();
    }

    function testSetCollectionFactoryAccessControl() public {
        address newFactory = makeAddr("newFactory");
        vm.startPrank(admin);
        wishWishManager.setCollectionFactory(newFactory);
        assertEq(address(wishWishManager.collectionFactory()), newFactory);
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setCollectionFactory(makeAddr("maliciousFactory"));
        vm.stopPrank();
    }

    function testSetSignerAccessControl() public {
        vm.startPrank(admin);
        wishWishManager.setSigner(address(0x08));
        assertEq(wishWishManager.signer(), address(0x08));
        vm.stopPrank();

        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        wishWishManager.setSigner(address(0x09));
        vm.stopPrank();
    }

    // LAUNCHING COLLECTION

    function testLaunchNewCollectionSuccess() public {
        string memory collectionName = "Collection1";
        uint16 collectionSupply = 100;

        vm.prank(admin);
        uint256 collectionId = wishWishManager.launchNewCollection(
            collectionName,
            collectionSupply,
            creator,
            WishWishManager.CollectionType.BLIND_BOX
        );

        assertEq(collectionId, 1);
        assertEq(wishWishManager.maxCollectionId(), collectionId);
    }

    // function testOnlyOwnerCanChangeProtocolFeeTo() public {
    //     vm.startPrank(publicUser);
    //     vm.expectRevert("UNAUTHORIZED");
    //     manager.setProtocolFeeTo(address(0x07));
    //     vm.stopPrank();

    //     manager.setProtocolFeeTo(address(0xbeef));
    //     assertEq(manager.protocolFeeTo(), address(0xbeef));
    // }

    // function testOnlyOwnerCanChangeProtocolFeePercent() public {
    //     vm.startPrank(publicUser);
    //     vm.expectRevert("UNAUTHORIZED");
    //     manager.setProtocolFeePercent(0.1 ether);
    //     vm.stopPrank();

    //     manager.setProtocolFeePercent(0.1 ether);
    // }

    // function testSetProtocolFeePercentTooHigh() public {
    //     vm.expectRevert(WishWishManager.InvalidProtocolFeePercent.selector);
    //     manager.setProtocolFeePercent(1.01 ether);
    // }

    // function testLaunchNewCollection() public {
    //     string memory name = "Test Collection";
    //     uint16 supply = 100;

    //     uint256 collectionId = manager.launchNewCollection(
    //         name,
    //         supply,
    //         creator,
    //         WishWishManager.CollectionType.BLIND_BOX
    //     );

    //     assertEq(collectionId, 1);

    //     (
    //         string memory savedName,
    //         uint16 maxSupply,
    //         ,
    //         ,
    //         address savedBox,
    //         address savedCollectable
    //     ) = manager.idToCollection(collectionId);

    //     assertEq(savedName, name);
    //     assertEq(maxSupply, supply);
    //     assertTrue(savedBox != address(0));
    //     assertTrue(savedCollectable != address(0));

    //     // Invalid creator check
    //     vm.expectRevert(WishWishManager.InvalidCreatorAddress.selector);
    //     manager.launchNewCollection(
    //         name,
    //         supply,
    //         address(0),
    //         WishWishManager.CollectionType.BLIND_BOX
    //     );

    //     // Zero supply check
    //     vm.expectRevert(WishWishManager.AmountZero.selector);
    //     manager.launchNewCollection(
    //         name,
    //         0,
    //         creator,
    //         WishWishManager.CollectionType.BLIND_BOX
    //     );
    // }
}
