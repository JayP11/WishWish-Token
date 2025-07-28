/// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

interface IRNG {
    function setCaller(address newCaller) external;
    function rng() external returns (uint256 nonce);
    function viewRngForNonce(uint256 nonce) external view returns (bytes32 randomness);
}
