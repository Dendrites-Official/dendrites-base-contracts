// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

/// @title Dendrites Season-0 Pass
/// @notice ERC1155 with soulbound access passes + tradable prestige rewards.
contract DendritesPass is ERC1155, Ownable {
	using Strings for uint256;

	// -------- Token IDs --------
	uint256 public constant MISSION0 = 0;          // SBT
	uint256 public constant NEURON_STANDARD = 1;   // SBT
	uint256 public constant NEURON_GENESIS = 2;    // SBT
	uint256 public constant COUNCIL_SIGIL = 7;     // SBT

	uint256 public constant GALAXY_CROWN = 100;        // tradable
	uint256 public constant GALAXY_CREST = 101;        // tradable
	uint256 public constant GALAXY_TOKENMARK = 102;    // tradable

	// soulbound flags
	mapping(uint256 => bool) public soulbound;

	// optional supply caps for prestige tiers
	mapping(uint256 => uint256) public maxSupply;   // only used for 100/101/102
	mapping(uint256 => uint256) public totalMinted;

	string private _baseURI;

	event BaseURIUpdated(string newBaseURI);
	event AccessMinted(address indexed to, uint256 indexed id);
	event PrestigeMinted(address indexed to, uint256 indexed id);

	constructor(string memory baseURI_) ERC1155("") {
		_baseURI = baseURI_;

		// mark access tiers as soulbound
		soulbound[MISSION0] = true;
		soulbound[NEURON_STANDARD] = true;
		soulbound[NEURON_GENESIS] = true;
		soulbound[COUNCIL_SIGIL] = true;

		// supply caps for prestige tiers (Top 10 / 30 / 1000)
		maxSupply[GALAXY_CROWN] = 10;
		maxSupply[GALAXY_CREST] = 20;      // ranks 11–30
		maxSupply[GALAXY_TOKENMARK] = 970; // ranks 31–1000
	}

	// -------- URI logic --------

	function setBaseURI(string calldata newBaseURI) external onlyOwner {
		_baseURI = newBaseURI;
		emit BaseURIUpdated(newBaseURI);
	}

	function uri(uint256 id) public view override returns (string memory) {
		return string(abi.encodePacked(_baseURI, id.toString(), ".json"));
	}

	// -------- Access minting (0 / 1 / 2 / 7) --------

	/// @notice Mint or upgrade an access pass for `to`.
	/// @dev 0->1->2 is an upgrade chain; 7 (Council) is independent.
	function mintAccess(address to, uint256 id) external onlyOwner {
		require(
			id == MISSION0 ||
				id == NEURON_STANDARD ||
				id == NEURON_GENESIS ||
				id == COUNCIL_SIGIL,
			"Not access id"
		);

		if (id == COUNCIL_SIGIL) {
			// council sigil can coexist with any other pass
			_mint(to, id, 1, "");
			emit AccessMinted(to, id);
			return;
		}

		// upgrade chain among 0 / 1 / 2
		uint256 currentTier = _currentAccessTier(to);
		if (currentTier == id) revert("Already owns this tier");
		if (currentTier != type(uint256).max) {
			// prevent downgrade (e.g., Genesis -> Standard)
			require(id > currentTier, "Cannot downgrade");
			_burn(to, currentTier, 1);
		}

		_mint(to, id, 1, "");
		emit AccessMinted(to, id);
	}

	/// @notice Batch mint same access tier to many addresses (useful for scripts).
	function batchMintAccess(uint256 id, address[] calldata recipients) external onlyOwner {
		require(
			id == MISSION0 ||
				id == NEURON_STANDARD ||
				id == NEURON_GENESIS ||
				id == COUNCIL_SIGIL,
			"Not access id"
		);

		if (id == COUNCIL_SIGIL) {
			for (uint256 i = 0; i < recipients.length; i++) {
				_mint(recipients[i], id, 1, "");
				emit AccessMinted(recipients[i], id);
			}
			return;
		}

		for (uint256 i = 0; i < recipients.length; i++) {
			uint256 currentTier = _currentAccessTier(recipients[i]);
			if (currentTier == id) continue;
			if (currentTier != type(uint256).max) {
				require(id > currentTier, "Cannot downgrade");
				_burn(recipients[i], currentTier, 1);
			}
			_mint(recipients[i], id, 1, "");
			emit AccessMinted(recipients[i], id);
		}
	}

	function _currentAccessTier(address user) internal view returns (uint256) {
		if (balanceOf(user, NEURON_GENESIS) > 0) return NEURON_GENESIS;
		if (balanceOf(user, NEURON_STANDARD) > 0) return NEURON_STANDARD;
		if (balanceOf(user, MISSION0) > 0) return MISSION0;
		return type(uint256).max; // means "none"
	}

	// -------- Prestige minting (100 / 101 / 102) --------

	/// @notice Mint prestige NFTs (Galaxy tiers) to a batch of recipients.
	/// @dev Enforces simple max supply caps for safety.
	function mintPrestigeBatch(uint256 id, address[] calldata recipients) external onlyOwner {
		require(
			id == GALAXY_CROWN ||
				id == GALAXY_CREST ||
				id == GALAXY_TOKENMARK,
			"Not prestige id"
		);

		uint256 amount = recipients.length;
		uint256 cap = maxSupply[id];

		if (cap > 0) {
			require(totalMinted[id] + amount <= cap, "Exceeds cap");
		}

		totalMinted[id] += amount;

		for (uint256 i = 0; i < amount; i++) {
			_mint(recipients[i], id, 1, "");
			emit PrestigeMinted(recipients[i], id);
		}
	}

	// -------- Soulbound logic --------

	/// @dev Block transfers for soulbound IDs (0,1,2,7). Prestiges are tradable.
	function _beforeTokenTransfer(
		address operator,
		address from,
		address to,
		uint256[] memory ids,
		uint256[] memory amounts,
		bytes memory data
	) internal override {
		super._beforeTokenTransfer(operator, from, to, ids, amounts, data);

		bool isMint = from == address(0);
		bool isBurn = to == address(0);

		if (!isMint && !isBurn) {
			// normal transfer – block if soulbound
			for (uint256 i = 0; i < ids.length; i++) {
				if (soulbound[ids[i]]) {
					revert("Soulbound: non-transferable");
				}
			}
		}
	}

	// -------- Interfaces --------

	function supportsInterface(
		bytes4 interfaceId
	) public view override(ERC1155) returns (bool) {
		return super.supportsInterface(interfaceId);
	}
}
