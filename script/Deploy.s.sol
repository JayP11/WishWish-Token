// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "forge-std/Script.sol";
import {WishWishCollectable} from "src/WishWishCollectable.sol";
import {WishWishBox} from "src/WishWishBox.sol";
import {WishWishToken} from "src/WishWishToken.sol";
import {WishWishManager} from "src/WishWishManager.sol";
import {WishWishFactory} from "src/WishWishFactory.sol";

contract DeployWishWish is Script {
    function run() external {
        uint256 deployerPk = vm.envUint("PRIVATE_KEY");
        address signer = vm.envAddress("SIGNER_ADDRESS");
        address receiver = vm.envAddress("ROYALTIES_ADDRESS");
        address operator = vm.envAddress("OPERATOR_ADDRESS");
        address protocolFeeTo = vm.envAddress("PROTOCOL_FEE_TO");

        vm.startBroadcast(deployerPk);

        // 1. Deploy WishWishToken
        address usdcAddress = 0x5dEaC602762362FE5f135FA5904351916053cF70;
        WishWishToken token = new WishWishToken(usdcAddress, protocolFeeTo, signer);
        console.log("WishWishToken deployed at:", address(token));

        // 2. Deploy WishWishManager
        WishWishManager manager = new WishWishManager(token);
        console.log("WishWishManager deployed at:", address(manager));

        // 3. Deploy WishWishFactory
        WishWishFactory factory = new WishWishFactory(address(manager));
        console.log("WishWishFactory deployed at:", address(factory));

        // 4. Wire up contracts
        token.setManager(address(manager));
        manager.setCollectionFactory(address(factory));

        // 5. Configure roles
        manager.setSigner(signer);
        manager.setRoyaltyReceiver(receiver);
        manager.setProtocolFeeTo(protocolFeeTo);
        token.setMinter(operator, true);

        vm.stopBroadcast();
    }
}
