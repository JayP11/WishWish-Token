// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Ownable} from "solady/auth/Ownable.sol";
import {ERC2981} from "solady/tokens/ERC2981.sol";
import {LibString} from "solady/utils/LibString.sol";
import {ERC721C, ERC721OpenZeppelin} from "creator-token-standards/src/erc721c/ERC721C.sol";

/// @title WishWishBox
/// @notice ERC721C blind/open box contract with royalty support
contract WishWishBox is ERC721C, Ownable, ERC2981 {
    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    error NotManager();
    error NotAllowed();
    error MaxSupplyReached();

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    event BaseURISet(string newURI);
    event ManagerSet(address manager);

    /*//////////////////////////////////////////////////////////////
                                STATE
    //////////////////////////////////////////////////////////////*/

    uint16 public immutable MAX_SUPPLY;
    string public baseURI;
    address public manager;
    address public royaltyReceiver;
    uint256 public minted = 0;

    /*//////////////////////////////////////////////////////////////
                             CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor(
        address _owner,
        address _manager,
        address _royaltyReceiver,
        string memory _name,
        string memory _symbol,
        uint16 _maxSupply
    ) ERC721OpenZeppelin(_name, _symbol) {
        _initializeOwner(_owner);
        manager = _manager;
        royaltyReceiver = _royaltyReceiver;
        MAX_SUPPLY = _maxSupply;
        _setDefaultRoyalty(_royaltyReceiver, 1000); // 10%
    }

    /*//////////////////////////////////////////////////////////////
                            METADATA LOGIC
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the token URI for a given token.
     */
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        return LibString.concat(baseURI, LibString.toString(tokenId));
    }

    /**
     * @notice Sets the base URI.
     */
    function setBaseURI(string memory _baseURI) external onlyOwner {
        baseURI = _baseURI;
        emit BaseURISet(baseURI);
    }

    /*//////////////////////////////////////////////////////////////
                        MANAGER CONFIGURATION
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Sets the Manager address that can mint and burn boxes.
     */
    function setManager(address _manager) external onlyOwner {
        manager = _manager;
        emit ManagerSet(manager);
    }

    /*//////////////////////////////////////////////////////////////
                      ROYALTY CONFIGURATION
    //////////////////////////////////////////////////////////////*/
    /**
     * @notice Sets the global royalty receiver.
     */
    function setRoyaltyReceiver(address _royaltyReceiver) external onlyOwner {
        royaltyReceiver = _royaltyReceiver;
    }

    /**
     * @notice Sets the global royalty rate.
     * @param _feeNumerator Royalty fee in basis points (e.g. 1000 = 10%).
     */
    function setGlobalRoyalty(uint96 _feeNumerator) external onlyOwner {
        _setDefaultRoyalty(royaltyReceiver, _feeNumerator);
    }

    /**
     * @notice Sets per-token royalty information.
     */
    function setTokenRoyalty(uint256 _tokenId, address _receiver, uint96 _feeNumerator) external onlyOwner {
        _setTokenRoyalty(_tokenId, _receiver, _feeNumerator);
    }

    /*//////////////////////////////////////////////////////////////
                               MINTING
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Mints a single box to the specified address.
     * @dev Callable only by the manager.
     */
    function mintBox(address to) external {
        if (msg.sender != manager) revert NotManager();
        if (minted >= MAX_SUPPLY) revert MaxSupplyReached();
        minted++;
        _mint(to, minted);
    }

    /**
     * @notice Mints multiple boxes to the specified address.
     * @dev Callable only by the manager.
     */
    function batchMintBox(address to, uint256 amount) external {
        if (msg.sender != manager) revert NotManager();
        if (minted + amount > MAX_SUPPLY) revert MaxSupplyReached();
        for (uint256 i = 0; i < amount; i++) {
            minted++;
            _safeMint(to, minted);
        }
    }

    /*//////////////////////////////////////////////////////////////
                               BURNING
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Burns a box.
     * @dev Callable only by the manager.
     */
    function burnBox(uint256 tokenId) external {
        if (msg.sender != manager) revert NotManager();
        _burn(tokenId);
    }

    /**
     * @notice Burns multiple boxes.
     * @dev Callable only by the manager.
     */
    function batchBurnBox(uint256[] calldata tokenIds) external {
        if (msg.sender != manager) revert NotManager();
        for (uint256 i = 0; i < tokenIds.length; i++) {
            _burn(tokenIds[i]);
        }
    }

    /*//////////////////////////////////////////////////////////////
                               INTERFACES
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns true if the contract supports a given interface.
     */
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC721C, ERC2981) returns (bool) {
        return ERC721C.supportsInterface(interfaceId) || ERC2981.supportsInterface(interfaceId);
    }

    /*//////////////////////////////////////////////////////////////
                               OWNERSHIP
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Disabled renouncing of ownership.
     * @dev Always reverts with `NotAllowed`.
     */
    function renounceOwnership() public payable override onlyOwner {
        revert NotAllowed();
    }

    function _requireCallerIsContractOwner() internal view virtual override {
        _checkOwner();
    }
}
