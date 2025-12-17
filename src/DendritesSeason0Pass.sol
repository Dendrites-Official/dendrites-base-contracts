// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract DendritesSeason0Pass is ERC721, Ownable {
    enum Tier {
        Mission0,
        Standard,
        Genesis,
        Council,
        Crown,
        Crest,
        Tokenmark
    }

    error SoulboundTier();
    error CapsAlreadyLocked();
    error MaxBelowCurrent();

    event TierMinted(address indexed to, uint256 indexed tokenId, Tier tier);
    event TierBurned(uint256 indexed tokenId, Tier tier);
    event MaxSupplyUpdated(Tier indexed tier, uint256 newMax);
    event CapsLocked();

    string private baseUri;
    uint256 private _nextTokenId;
    bool public capsLocked;

    mapping(uint256 => Tier) public tokenTier;
    mapping(Tier => uint256) public currentSupply;
    mapping(Tier => uint256) public maxSupply;

    constructor() ERC721("Dendrites Season-0 Pass", "DNDX-S0") Ownable(msg.sender) {
        _nextTokenId = 1;

        // Placeholder caps; owner should update before calling lockCaps().
        maxSupply[Tier.Mission0] = 200000;
        maxSupply[Tier.Standard] = 50000;
        maxSupply[Tier.Genesis] = 30000;
        maxSupply[Tier.Council] = 100; // council sigils
        maxSupply[Tier.Crown] = 15;
        maxSupply[Tier.Crest] = 35;
        maxSupply[Tier.Tokenmark] = 1005; // 1000 public + 5 team/test
    }

    function setBaseURI(string calldata newBaseUri) external onlyOwner {
        baseUri = newBaseUri;
    }

    function _baseURI() internal view override returns (string memory) {
        return baseUri;
    }

    function setMaxSupply(Tier tier, uint256 newMax) external onlyOwner {
        if (capsLocked) revert CapsAlreadyLocked();
        if (newMax < currentSupply[tier]) revert MaxBelowCurrent();
        maxSupply[tier] = newMax;
        emit MaxSupplyUpdated(tier, newMax);
    }

    function lockCaps() external onlyOwner {
        if (capsLocked) revert CapsAlreadyLocked();
        capsLocked = true;
        emit CapsLocked();
    }

    function mintTierTo(address to, Tier tier) external onlyOwner returns (uint256) {
        return _mintTier(to, tier);
    }

    function airdropTierToMany(address[] calldata recipients, Tier tier) external onlyOwner {
        uint256 len = recipients.length;
        for (uint256 i = 0; i < len; i++) {
            _mintTier(recipients[i], tier);
        }
    }

    function mintManyTiersTo(address to, Tier[] calldata tiers) external onlyOwner {
        uint256 len = tiers.length;
        for (uint256 i = 0; i < len; i++) {
            _mintTier(to, tiers[i]);
        }
    }

    function burn(uint256 tokenId) external onlyOwner {
        _requireOwned(tokenId);
        Tier tier = tokenTier[tokenId];
        currentSupply[tier] -= 1;
        delete tokenTier[tokenId];
        _burn(tokenId);
        emit TierBurned(tokenId, tier);
    }

    function getTier(uint256 tokenId) external view returns (Tier) {
        _requireOwned(tokenId);
        return tokenTier[tokenId];
    }

    function isSoulbound(uint256 tokenId) public view returns (bool) {
        _requireOwned(tokenId);
        return _isSoulboundTier(tokenTier[tokenId]);
    }

    function isPrestige(uint256 tokenId) public view returns (bool) {
        _requireOwned(tokenId);
        return !_isSoulboundTier(tokenTier[tokenId]);
    }

    function tierInfo(Tier tier) external view returns (uint256 current, uint256 maxCap) {
        current = currentSupply[tier];
        maxCap = maxSupply[tier];
    }

    function _mintTier(address to, Tier tier) internal returns (uint256 tokenId) {
        require(to != address(0), "Invalid recipient");
        require(currentSupply[tier] < maxSupply[tier], "Tier max supply reached");

        tokenId = _nextTokenId;
        _nextTokenId += 1;

        tokenTier[tokenId] = tier;
        currentSupply[tier] += 1;

        _safeMint(to, tokenId);
        emit TierMinted(to, tokenId, tier);
    }

    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override returns (address) {
        address from = super._update(to, tokenId, auth);

        if (from != address(0) && to != address(0) && _isSoulboundTier(tokenTier[tokenId])) {
            revert SoulboundTier();
        }

        return from;
    }

    function _isSoulboundTier(Tier tier) private pure returns (bool) {
        return tier == Tier.Mission0 ||
            tier == Tier.Standard ||
            tier == Tier.Genesis ||
            tier == Tier.Council;
    }
}
