// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {WishWishBox} from "./WishWishBox.sol";
import {WishWishCollectable} from "./WishWishCollectable.sol";

contract WishWishFactory {
    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    event CollectionContractsDeployed(
        string boxName, string collectableName, uint16 maxSupply, address box, address collectable
    );

    event ManagerUpdated(address newManager);
    event OwnerUpdated(address newOwner);

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    address public manager;
    address public owner;

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    error NotManager();
    error NotOwner();
    error InvalidAddress();

    /*//////////////////////////////////////////////////////////////
                                MODIFIERS
    //////////////////////////////////////////////////////////////*/

    modifier onlyManager() {
        if (msg.sender != manager) revert NotManager();
        _;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor(address _manager) {
        if (_manager == address(0)) revert InvalidAddress();
        manager = _manager;
        owner = msg.sender;
    }

    /*//////////////////////////////////////////////////////////////
                                ADMIN
    //////////////////////////////////////////////////////////////*/

    function setManager(address newManager) external onlyOwner {
        if (newManager == address(0)) revert InvalidAddress();
        manager = newManager;
        emit ManagerUpdated(newManager);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert InvalidAddress();
        emit OwnerUpdated(newOwner);
        owner = newOwner;
    }

    /*//////////////////////////////////////////////////////////////
                            COLLECTION DEPLOYMENT
    //////////////////////////////////////////////////////////////*/

    function deployCollectionContracts(
        address royaltyReceiver,
        string calldata boxName,
        string calldata collectableName,
        uint16 maxSupply
    ) external onlyManager returns (address box, address collectable) {
        // Deploy Box
        WishWishBox boxContract = new WishWishBox(manager, manager, royaltyReceiver, boxName, "BOX", maxSupply);
        box = address(boxContract);

        // Deploy Collectable
        WishWishCollectable collectableContract =
            new WishWishCollectable(manager, manager, royaltyReceiver, collectableName, "COLLECTABLE", maxSupply);
        collectable = address(collectableContract);

        emit CollectionContractsDeployed(boxName, collectableName, maxSupply, box, collectable);
    }
}
