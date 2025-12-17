// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract MintCouncilInteractive is Script {
    uint8 constant COUNCIL_TIER = 3;

    function run() external {
        address passAddr = vm.envAddress("PASS_ADDR");
        uint256 pk = vm.envUint("PK_NFT_OPS");
        address recipient = vm.envAddress("MINT_TO");

        require(passAddr != address(0), "PASS_ADDR is zero");
        require(recipient != address(0), "MINT_TO is zero");

        console2.log("PASS_ADDR:", passAddr);
        console2.log("Recipient:", recipient);
        console2.log("Tier (uint8):", uint256(COUNCIL_TIER));

        DendritesSeason0Pass pass = DendritesSeason0Pass(passAddr);

        vm.startBroadcast(pk);
        uint256 tokenId = pass.mintTierTo(recipient, DendritesSeason0Pass.Tier(COUNCIL_TIER));
        vm.stopBroadcast();

        console2.log("Minted tokenId:", tokenId);
        console2.log("Note: tx hash is printed by forge script output.");
    }
}
