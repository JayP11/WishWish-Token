// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC20} from "solmate/tokens/ERC20.sol";
import {IERC20} from "src/interfaces/IERC20.sol";
import {ReentrancyGuard} from "solady/utils/ReentrancyGuard.sol";
import {SafeTransferLib} from "solady/utils/SafeTransferLib.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract WishWishToken is ERC20, ReentrancyGuard {
    using SafeTransferLib for address;
    using ECDSA for bytes32;

    IERC20 public immutable usdc;
    address public usdcReceiver;
    address public usdcRedeemer;
    address public owner;
    address public redemptionSigner;
    address public manager;

    uint256 public constant MINT_PRICE = 1e6;

    error ZeroAmount();
    error ZeroReceiver();
    error DuplicateFiatTx();
    error NotOwner();
    error NotMinter();
    error InvalidSignature();
    error NotManager();
    error InsufficientRedeemableBalance();

    event FiatMinted(address indexed to, uint256 amount, string fiatTxId);
    event USDCMinted(
        address indexed user,
        uint256 usdcAmount,
        uint256 wishAmount
    );
    event NonceUpdated(address indexed user, uint256 newNonce);
    event Redeemed(
        address indexed user,
        address indexed receiver,
        uint256 wishAmount,
        uint256 usdcAmount
    );
    event OwnershipTransferred(
        address indexed oldOwner,
        address indexed newOwner
    );

    mapping(address => bool) public isMinter;
    mapping(string => bool) public processedFiatTx;
    mapping(address => uint256) public userNonces;
    mapping(address => uint256) public redeemableBalance;

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier onlyMinter() {
        if (!isMinter[msg.sender]) revert NotMinter();
        _;
    }

    modifier onlyManager() {
        if (msg.sender != manager) revert NotManager();
        _;
    }

    constructor(
        address _usdc,
        address _usdcReceiver,
        address _redemptionSigner
    ) ERC20("wish wish", "Wish", 18) {
        usdc = IERC20(_usdc);
        usdcReceiver = _usdcReceiver;
        redemptionSigner = _redemptionSigner;
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    // --- Admin functions ---

    function setUSDCReceiver(address newReceiver) external onlyOwner {
        usdcReceiver = newReceiver;
    }

    function setUSDCRedeemer(address newRedeemer) external onlyOwner {
        usdcRedeemer = newRedeemer;
    }

    function setRedemptionSigner(address newSigner) external onlyOwner {
        redemptionSigner = newSigner;
    }

    function setMinter(address minter, bool approved) external onlyOwner {
        isMinter[minter] = approved;
    }

    function setManager(address _manager) external onlyOwner {
        manager = _manager;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    // --- Core functions ---
    function creditCreator(
        address creator,
        uint256 amount
    ) external onlyManager {
        redeemableBalance[creator] += amount;
    }

    function mintWithUSDC(address to, uint256 usdcAmount) external {
        if (usdcAmount == 0) revert ZeroAmount();
        uint256 mintAmount = usdcAmount * 1e12;

        usdc.transferFrom(msg.sender, usdcReceiver, usdcAmount);
        _mint(to, mintAmount);

        emit USDCMinted(to, usdcAmount, mintAmount);
    }

    function mintWithFiat(
        address to,
        uint256 wishAmount,
        string calldata fiatTxId
    ) external onlyMinter {
        if (wishAmount == 0) revert ZeroAmount();
        if (processedFiatTx[fiatTxId]) revert DuplicateFiatTx();

        processedFiatTx[fiatTxId] = true;
        _mint(to, wishAmount);

        emit FiatMinted(to, wishAmount, fiatTxId);
    }

    function redeem(
        uint256 wishAmount,
        address receiver,
        bytes calldata signature
    ) external nonReentrant {
        if (wishAmount == 0) revert ZeroAmount();
        if (receiver == address(0)) revert ZeroReceiver();

        uint256 nonce = userNonces[msg.sender];
        bytes32 hashVal = keccak256(
            abi.encodePacked(msg.sender, receiver, wishAmount, nonce)
        );
        bytes32 signedHash = hashVal.toEthSignedMessageHash();

        if (signedHash.recover(signature) != redemptionSigner)
            revert InvalidSignature();

        userNonces[msg.sender]++;
        emit NonceUpdated(msg.sender, userNonces[msg.sender]);

        uint256 usdcAmount = wishAmount / 1e12;

        if (redeemableBalance[msg.sender] < wishAmount)
            revert InsufficientRedeemableBalance();
        redeemableBalance[msg.sender] -= wishAmount;

        _burn(msg.sender, wishAmount);
        address(usdc).safeTransferFrom(usdcRedeemer, receiver, usdcAmount);

        emit Redeemed(msg.sender, receiver, wishAmount, usdcAmount);
    }
}
