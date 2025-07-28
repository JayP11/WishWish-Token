// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {WishWishManager} from "src/WishWishManager.sol";
import {WishWishFactory} from "src/WishWishFactory.sol";
import {WishWishToken} from "src/WishWishToken.sol";
import {ERC20} from "solmate/tokens/ERC20.sol";

contract MockWishToken is ERC20("Wish", "WISH", 18) {
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract WishWishManagerTest is Test {
    WishWishManager public manager;
    WishWishFactory public factory;
    MockWishToken public wishToken;

    address publicUser = address(0x09);
    address creator = address(0x0c);
    address protocolFeeTo = address(0x0d);
    address receiver = address(0x0e);
    address signer = address(0x0f);

    function setUp() public {
        wishToken = new MockWishToken();
        manager = new WishWishManager(wishToken);
        factory = new WishWishFactory(address(manager));

        manager.setProtocolFeeTo(protocolFeeTo);
        manager.setRoyaltyReceiver(receiver);
        manager.setSigner(signer);
        manager.setCollectionFactory(address(factory));
    }

    function testOnlyOwnerCanChangeSigner() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        manager.setSigner(address(0x08));
        vm.stopPrank();

        manager.setSigner(address(0x08));
        assertEq(manager.signer(), address(0x08));
    }

    function testOnlyOwnerCanChangeProtocolFeeTo() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        manager.setProtocolFeeTo(address(0x07));
        vm.stopPrank();

        manager.setProtocolFeeTo(address(0xbeef));
        assertEq(manager.protocolFeeTo(), address(0xbeef));
    }

    function testOnlyOwnerCanChangeProtocolFeePercent() public {
        vm.startPrank(publicUser);
        vm.expectRevert("UNAUTHORIZED");
        manager.setProtocolFeePercent(0.1 ether);
        vm.stopPrank();

        manager.setProtocolFeePercent(0.1 ether);
    }

    function testSetProtocolFeePercentTooHigh() public {
        vm.expectRevert(WishWishManager.InvalidProtocolFeePercent.selector);
        manager.setProtocolFeePercent(1.01 ether);
    }

    function testLaunchNewCollection() public {
        string memory name = "Test Collection";
        uint16 supply = 100;

        uint256 collectionId =
            manager.launchNewCollection(name, supply, creator, WishWishManager.CollectionType.BLIND_BOX);

        assertEq(collectionId, 1);

        (string memory savedName, uint16 maxSupply,,, address savedBox, address savedCollectable) =
            manager.idToCollection(collectionId);

        assertEq(savedName, name);
        assertEq(maxSupply, supply);
        assertTrue(savedBox != address(0));
        assertTrue(savedCollectable != address(0));

        // Invalid creator check
        vm.expectRevert(WishWishManager.InvalidCreatorAddress.selector);
        manager.launchNewCollection(name, supply, address(0), WishWishManager.CollectionType.BLIND_BOX);

        // Zero supply check
        vm.expectRevert(WishWishManager.AmountZero.selector);
        manager.launchNewCollection(name, 0, creator, WishWishManager.CollectionType.BLIND_BOX);
    }
}
