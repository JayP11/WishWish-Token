// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Owned} from "solmate/auth/Owned.sol";
import {ECDSA} from "solady/utils/ECDSA.sol";
import {ReentrancyGuard} from "solady/utils/ReentrancyGuard.sol";
import {LibString} from "solady/utils/LibString.sol";
import {SafeTransferLib} from "solmate/utils/SafeTransferLib.sol";
import {ERC20} from "solmate/tokens/ERC20.sol";
import {WishWishFactory} from "./WishWishFactory.sol";
import {WishWishBox} from "./WishWishBox.sol";
import {WishWishCollectable} from "./WishWishCollectable.sol";
import {WishWishToken} from "./WishWishToken.sol";

contract WishWishManager is Owned, ReentrancyGuard {
    using ECDSA for bytes32;
    using SafeTransferLib for address;

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/
    error AmountZero();
    error NotBoxOwner();
    error LengthMismatch();
    error InvalidAddress();
    error InvalidSignature();
    error InvalidCreatorAddress();
    error InvalidProtocolFeePercent();
    error NoMoreTokenIds();

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/
    event CollectionLaunched(
        uint256 indexed collectionId,
        string collectionName,
        address indexed creatorAddress,
        uint16 maxSupply,
        CollectionType boxType,
        address boxContract,
        address collectableContract
    );
    event BoxMinted(
        address user,
        address boxAddress,
        uint256 collectionId,
        uint256 amount,
        uint256 fees,
        uint256 nonce,
        uint256[] boxTokenIds
    );
    event BaseURIUpdated(string newBaseURI);
    event RoyaltyReceiverUpdated(address newRoyaltyReceiver);
    event ProtocolFeeToUpdated(address newProtocolFeeTo);
    event ProtocolFeePercentUpdated(uint256 newPercent);
    event SignerUpdated(address newSigner);
    event FactoryUpdated(address newFactory);
    event BoxRevealed(
        address user,
        address boxAddress,
        address collectableAddress,
        uint256 collectionId,
        uint256 indexed boxId,
        uint256 indexed collectableId
    );

    /*//////////////////////////////////////////////////////////////
                                STRUCTS & ENUMS
    //////////////////////////////////////////////////////////////*/

    enum CollectionType {
        OPEN_BOX,
        BLIND_BOX
    }

    struct Collection {
        string collectionName;
        uint16 maxSupply;
        address creatorAddress;
        CollectionType boxType;
        address boxContract;
        address collectableContract;
    }

    struct MintData {
        uint256 collectionId;
        uint256 amount;
        uint256 fee;
    }

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    uint256 internal immutable INITIAL_CHAIN_ID;
    bytes32 internal immutable INITIAL_DOMAIN_SEPARATOR;

    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        return
            block.chainid == INITIAL_CHAIN_ID
                ? INITIAL_DOMAIN_SEPARATOR
                : computeDomainSeparator();
    }

    function computeDomainSeparator() internal view returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    keccak256(
                        "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
                    ),
                    keccak256(bytes("WishWishManager")),
                    keccak256("1"),
                    block.chainid,
                    address(this)
                )
            );
    }

    bytes32 public constant MINT_TYPE_HASH =
        keccak256(
            "MintData(uint256 collectionId,uint256 amount,uint256 fee,address user,uint256 nonce)"
        );

    mapping(uint256 collectionId => Collection) public idToCollection;
    mapping(address user => uint256) public userNonces;

    string public baseURI;
    uint256 public maxCollectionId;
    address public royaltyReceiver;
    address public protocolFeeTo;
    address public signer;

    uint256 private PROTOCOL_FEE_PERCENT = 0.2 ether;

    WishWishFactory public collectionFactory;
    ERC20 public immutable wishToken;

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    constructor(ERC20 _wishToken) Owned(msg.sender) {
        wishToken = _wishToken;
    }

    /*//////////////////////////////////////////////////////////////
                                ADMIN
    //////////////////////////////////////////////////////////////*/
    function setBaseURI(string calldata newBaseURI) external onlyOwner {
        baseURI = newBaseURI;
        emit BaseURIUpdated(newBaseURI);
    }

    function setRoyaltyReceiver(address newRoyaltyReceiver) external onlyOwner {
        if (newRoyaltyReceiver == address(0)) revert InvalidAddress();
        royaltyReceiver = newRoyaltyReceiver;
        emit RoyaltyReceiverUpdated(newRoyaltyReceiver);
    }

    function setProtocolFeeTo(address newFeeRecipient) external onlyOwner {
        protocolFeeTo = newFeeRecipient;
        emit ProtocolFeeToUpdated(newFeeRecipient);
    }

    function setProtocolFeePercent(uint256 newPercent) external onlyOwner {
        if (newPercent > 1 ether) revert InvalidProtocolFeePercent();
        PROTOCOL_FEE_PERCENT = newPercent;
        emit ProtocolFeePercentUpdated(newPercent);
    }

    function setCollectionFactory(address newFactory) external onlyOwner {
        collectionFactory = WishWishFactory(newFactory);
        emit FactoryUpdated(newFactory);
    }

    function setSigner(address newSigner) external onlyOwner {
        signer = newSigner;
        emit SignerUpdated(newSigner);
    }

    /*//////////////////////////////////////////////////////////////
                        LAUNCHING COLLECTION
    //////////////////////////////////////////////////////////////*/
    function launchNewCollection(
        string calldata _collectionName,
        uint16 _maxSupply,
        address _creatorAddress,
        CollectionType _boxType
    ) public returns (uint256 collectionId) {
        if (_creatorAddress == address(0)) revert InvalidCreatorAddress();
        if (_maxSupply == 0) revert AmountZero();
        collectionId = ++maxCollectionId;

        (address box, address collectable) = collectionFactory
            .deployCollectionContracts(
                royaltyReceiver,
                string.concat(_collectionName, " Box"),
                string.concat(_collectionName, " Collectable"),
                _maxSupply
            );

        string memory boxURI = string.concat(
            baseURI,
            LibString.toHexString(box)
        );
        string memory collectableURI = string.concat(
            baseURI,
            LibString.toHexString(collectable)
        );
        WishWishBox(box).setBaseURI(boxURI);
        WishWishCollectable(collectable).setBaseURI(collectableURI);

        idToCollection[collectionId] = Collection({
            collectionName: _collectionName,
            maxSupply: _maxSupply,
            creatorAddress: _creatorAddress,
            boxType: _boxType,
            boxContract: box,
            collectableContract: collectable
        });

        emit CollectionLaunched(
            collectionId,
            _collectionName,
            _creatorAddress,
            _maxSupply,
            _boxType,
            box,
            collectable
        );
    }

    /*//////////////////////////////////////////////////////////////
                                MINTING
    //////////////////////////////////////////////////////////////*/

    function mintBox(
        MintData calldata mintData,
        bytes calldata signature
    ) public {
        if (mintData.amount == 0) revert AmountZero();

        Collection memory c = idToCollection[mintData.collectionId];
        uint256 nonce = userNonces[msg.sender];

        bytes32 hash = keccak256(
            abi.encodePacked(
                "\x19\x01",
                DOMAIN_SEPARATOR(),
                keccak256(
                    abi.encode(
                        MINT_TYPE_HASH,
                        mintData.collectionId,
                        mintData.amount,
                        mintData.fee,
                        msg.sender,
                        nonce
                    )
                )
            )
        );

        address recovered = ECDSA.recover(hash, signature);
        if (recovered != signer) revert InvalidSignature();

        nonce += 1;
        userNonces[msg.sender] = nonce;

        if (mintData.fee != 0) {
            uint256 protocolCut = (mintData.fee * PROTOCOL_FEE_PERCENT) /
                1 ether;
            uint256 creatorCut = mintData.fee - protocolCut;
            wishToken.transferFrom(msg.sender, protocolFeeTo, protocolCut);
            wishToken.transferFrom(msg.sender, c.creatorAddress, creatorCut);
            WishWishToken(address(wishToken)).creditCreator(
                c.creatorAddress,
                creatorCut
            );
        }

        WishWishBox box = WishWishBox(c.boxContract);

        uint256[] memory tokenIds = new uint256[](mintData.amount);
        uint256 startingId = box.minted();

        box.batchMintBox(msg.sender, mintData.amount);

        for (uint256 i = 0; i < mintData.amount; i++) {
            tokenIds[i] = startingId + i + 1;
        }

        emit BoxMinted(
            msg.sender,
            address(box),
            mintData.collectionId,
            mintData.amount,
            mintData.fee,
            nonce,
            tokenIds
        );
    }

    function batchMintBox(
        MintData[] calldata mintDataList,
        bytes[] calldata signatures
    ) external {
        if (mintDataList.length != signatures.length) revert LengthMismatch();

        for (uint256 i = 0; i < mintDataList.length; i++) {
            mintBox(mintDataList[i], signatures[i]);
        }
    }

    /*//////////////////////////////////////////////////////////////
                                REVEAL
    //////////////////////////////////////////////////////////////*/
    function revealBox(
        uint256 collectionId,
        uint256[] calldata boxTokenIds
    ) external nonReentrant returns (uint256[] memory) {
        Collection memory c = idToCollection[collectionId];
        WishWishBox boxContract = WishWishBox(c.boxContract);
        WishWishCollectable collectableContract = WishWishCollectable(
            c.collectableContract
        );

        uint256[] memory collectableIds = new uint256[](boxTokenIds.length);

        // Burn each box
        for (uint256 i = 0; i < boxTokenIds.length; i++) {
            if (boxContract.ownerOf(boxTokenIds[i]) != msg.sender)
                revert NotBoxOwner();
            uint256 boxId = boxTokenIds[i];
            boxContract.burnBox(boxId);
            collectableContract.mintCollectable(msg.sender, boxId);

            emit BoxRevealed(
                msg.sender,
                address(boxContract),
                address(collectableContract),
                collectionId,
                boxId,
                boxId
            );

            collectableIds[i] = boxId;
        }

        return collectableIds;
    }
}
