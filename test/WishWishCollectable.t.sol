// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {WishWishCollectable} from "src/WishWishCollectable.sol";
import {Ownable} from "solady/auth/Ownable.sol";
import {LibString} from "solady/utils/LibString.sol";
import {Test} from "forge-std/Test.sol";

interface ICreatorToken {
    event TransferValidatorUpdated(address oldValidator, address newValidator);

    function getTransferValidator() external view returns (address validator);
    function setTransferValidator(address validator) external;
    function getTransferValidationFunction() external view returns (bytes4 functionSignature, bool isViewFunction);
}

interface ICreatorTokenLegacy {
    event TransferValidatorUpdated(address oldValidator, address newValidator);

    function getTransferValidator() external view returns (address validator);
    function setTransferValidator(address validator) external;
}

contract WishWishCollectableTest is Test {
    WishWishCollectable public collectable;

    address deployer;
    string public constant baseURI = "https://sofamon.xyz/collectibles/";

    function setUp() public {
        deployer = address(this);
        collectable = new WishWishCollectable(deployer, deployer, deployer, "TestCollectable", "TEST", 1000);
        collectable.setBaseURI(baseURI);
    }

    function _mintFromManager(address to, uint256 id) internal {
        collectable.mintCollectable(to, id);
    }

    function testMetadata() public {
        for (uint256 i = 1; i <= 5; i++) {
            _mintFromManager(address(this), i);
            string memory expected = string.concat(baseURI, LibString.toString(i));
            assertEq(collectable.tokenURI(i), expected);
        }
    }

    function testSetManager(address _machine) public {
        collectable.setManager(_machine);
        assertEq(collectable.manager(), _machine);
    }

    function testMintCollectable() public {
        address recipient = address(0xabcd);
        uint256 id = 42;
        _mintFromManager(recipient, id);
        assertEq(collectable.ownerOf(id), recipient);
    }

    function testSetBaseURI(string memory newBase) public {
        collectable.setBaseURI(newBase);
        assertEq(collectable.tokenURI(1), string.concat(newBase, LibString.toString(uint256(1))));
    }

    function testSupportedInterfaces() public {
        assertTrue(collectable.supportsInterface(type(ICreatorToken).interfaceId));
        assertTrue(collectable.supportsInterface(type(ICreatorTokenLegacy).interfaceId));
        assertTrue(collectable.supportsInterface(0x80ac58cd)); // ERC721
        assertTrue(collectable.supportsInterface(0x5b5e139f)); // ERC721Metadata
        assertTrue(collectable.supportsInterface(0x2a55205a)); // ERC2981 (royalties)
    }

    function testRenounceOwnershipShouldFail() public {
        vm.expectRevert(WishWishCollectable.NotAllowed.selector);
        collectable.renounceOwnership();
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }
}
