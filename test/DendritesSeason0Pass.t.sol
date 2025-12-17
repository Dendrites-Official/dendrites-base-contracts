// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract DendritesSeason0PassTest is Test {
    // OpenZeppelin Ownable (v5) uses `error OwnableUnauthorizedAccount(address)`.
    // If you change OZ versions, you may need to loosen `expectRevert` checks.
    bytes4 internal constant OWNABLE_UNAUTHORIZED_SELECTOR =
        bytes4(keccak256("OwnableUnauthorizedAccount(address)"));

    DendritesSeason0Pass internal pass;

    address internal owner;
    address internal alice;
    address internal bob;
    address internal target;

    uint256[7] internal expectedCaps = [uint256(200000), 50000, 30000, 100, 15, 35, 1005];

    function setUp() public {
        owner = address(this);
        alice = address(0xA11CE);
        bob = address(0xB0B);
        target = address(0xBEEF);
        pass = new DendritesSeason0Pass();
    }

    function testTierConstantsAndCaps() public {
        assertEq(pass.name(), "Dendrites Season-0 Pass");
        assertEq(pass.symbol(), "DNDX-S0");
        assertEq(pass.capsLocked(), false);

        for (uint8 i = 0; i < 7; i++) {
            DendritesSeason0Pass.Tier tier = DendritesSeason0Pass.Tier(i);
            uint256 maxCap = pass.maxSupply(tier);
            uint256 cur = pass.currentSupply(tier);
            assertEq(cur, 0, "currentSupply should start at 0");
            assertEq(maxCap, expectedCaps[i], "default maxSupply mismatch");
        }

        // Caps can be updated pre-lock, then become immutable.
        pass.setMaxSupply(DendritesSeason0Pass.Tier.Mission0, expectedCaps[0] + 1);
        assertEq(pass.maxSupply(DendritesSeason0Pass.Tier.Mission0), expectedCaps[0] + 1);
        pass.lockCaps();
        assertEq(pass.capsLocked(), true);

        vm.expectRevert(DendritesSeason0Pass.CapsAlreadyLocked.selector);
        pass.setMaxSupply(DendritesSeason0Pass.Tier.Mission0, expectedCaps[0] + 2);
    }

    function testOwnerOnlyMinting() public {
        // Non-owner cannot mint.
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(OWNABLE_UNAUTHORIZED_SELECTOR, alice));
        pass.mintTierTo(alice, DendritesSeason0Pass.Tier.Mission0);

        // Owner can mint every tier (0..6) and tier is recorded correctly.
        for (uint8 i = 0; i < 7; i++) {
            uint256 tokenId = pass.mintTierTo(alice, DendritesSeason0Pass.Tier(i));
            assertEq(pass.ownerOf(tokenId), alice);
            assertEq(uint256(pass.tokenTier(tokenId)), uint256(i), "tokenTier mismatch");
        }
        assertEq(pass.balanceOf(alice), 7);
    }

    function testCapEnforcementPerTier() public {
        // Reduce caps so we can test efficiently.
        for (uint8 i = 0; i < 7; i++) {
            pass.setMaxSupply(DendritesSeason0Pass.Tier(i), 2);
            assertEq(pass.maxSupply(DendritesSeason0Pass.Tier(i)), 2);
        }

        for (uint8 i = 0; i < 7; i++) {
            pass.mintTierTo(target, DendritesSeason0Pass.Tier(i));
            pass.mintTierTo(target, DendritesSeason0Pass.Tier(i));
            assertEq(pass.currentSupply(DendritesSeason0Pass.Tier(i)), 2);

            vm.expectRevert(bytes("Tier max supply reached"));
            pass.mintTierTo(target, DendritesSeason0Pass.Tier(i));
        }
    }

    function testTokenURIMatchesBaseURI() public {
        string memory baseUri = "ipfs://example/season0_v2/";
        pass.setBaseURI(baseUri);

        // Detect tokenURI pattern (tokenId-based vs tier-based)
        uint256 t1 = pass.mintTierTo(alice, DendritesSeason0Pass.Tier.Mission0);
        uint256 t2 = pass.mintTierTo(alice, DendritesSeason0Pass.Tier.Mission0);
        string memory uri1 = pass.tokenURI(t1);
        string memory uri2 = pass.tokenURI(t2);

        bool tokenIdBased = keccak256(bytes(uri1)) != keccak256(bytes(uri2));
        console2.log("tokenURI pattern tokenIdBased:", tokenIdBased);
        console2.log("tokenURI(1)", uri1);
        console2.log("tokenURI(2)", uri2);

        // Mint one token of each tier and assert the chosen pattern.
        for (uint8 i = 0; i < 7; i++) {
            uint256 tokenId = pass.mintTierTo(bob, DendritesSeason0Pass.Tier(i));
            string memory actual = pass.tokenURI(tokenId);

            string memory expected;
            if (tokenIdBased) {
                expected = string.concat(baseUri, vm.toString(tokenId));
            } else {
                // Tier-based (if ever implemented): baseUri + (tierIndex + 1)
                expected = string.concat(baseUri, vm.toString(uint256(i) + 1));
            }

            assertEq(actual, expected, "tokenURI mismatch");
        }
    }

    function testInitialMintManyTiersTo() public {
        DendritesSeason0Pass.Tier[] memory tiers = new DendritesSeason0Pass.Tier[](7);
        for (uint8 i = 0; i < 7; i++) {
            tiers[i] = DendritesSeason0Pass.Tier(i);
        }

        vm.recordLogs();
        pass.mintManyTiersTo(target, tiers);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertEq(pass.balanceOf(target), 7);

        // Verify each tier appeared exactly once in TierMinted logs.
        bytes32 sig = keccak256("TierMinted(address,uint256,uint8)");
        bool[7] memory seen;
        uint256 seenCount = 0;

        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics.length == 0) continue;
            if (logs[i].topics[0] != sig) continue;

            address to = address(uint160(uint256(logs[i].topics[1])));
            if (to != target) continue;

            uint256 tokenId = uint256(logs[i].topics[2]);
            uint8 tier = abi.decode(logs[i].data, (uint8));
            require(tier < 7, "unexpected tier emitted");
            assertEq(uint256(pass.tokenTier(tokenId)), uint256(tier), "tokenTier mismatch");

            if (!seen[tier]) {
                seen[tier] = true;
                seenCount++;
            }
        }

        assertEq(seenCount, 7, "expected exactly one mint per tier 0..6");
    }

    function testSoulboundTransferReverts() public {
        // Soulbound tiers: 0..3
        for (uint8 i = 0; i <= 3; i++) {
            uint256 tokenId = pass.mintTierTo(alice, DendritesSeason0Pass.Tier(i));
            vm.prank(alice);
            vm.expectRevert(DendritesSeason0Pass.SoulboundTier.selector);
            pass.transferFrom(alice, bob, tokenId);
            assertEq(pass.ownerOf(tokenId), alice);
        }
    }

    function testTransferableTiersTransferSucceeds() public {
        // Transferable tiers: 4..6
        for (uint8 i = 4; i <= 6; i++) {
            uint256 tokenId = pass.mintTierTo(alice, DendritesSeason0Pass.Tier(i));
            vm.prank(alice);
            pass.transferFrom(alice, bob, tokenId);
            assertEq(pass.ownerOf(tokenId), bob);
        }
    }
}
