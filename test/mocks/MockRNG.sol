// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

contract MockRNG {
    /*//////////////////////////////////////////////////////////////
                              STORAGE
    //////////////////////////////////////////////////////////////*/
    uint256 maxNonce;
    address public caller;
    mapping(uint256 nonce => bytes32 result) public rngForNonce;

    error NotCorrectCaller();

    /*//////////////////////////////////////////////////////////////
                              CONFIG
    //////////////////////////////////////////////////////////////*/
    function setCaller(address newCaller) external {
        caller = newCaller;
    }

    /*//////////////////////////////////////////////////////////////
                                RNG
    //////////////////////////////////////////////////////////////*/
    function rng() external returns (uint256 nonce) {
        if (msg.sender != caller) {
            revert NotCorrectCaller();
        }

        maxNonce++;
        nonce = maxNonce;
        rngForNonce[nonce] = keccak256(abi.encodePacked(nonce));
    }

    function viewRngForNonce(uint256 nonce) external view returns (bytes32 randomness) {
        randomness = rngForNonce[nonce];
    }
}
