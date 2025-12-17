// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract MintCouncilSigil is Script {
    // Update this tier if/when Council Sigil maps to a different enum value.
    DendritesSeason0Pass.Tier constant COUNCIL_TIER = DendritesSeason0Pass.Tier.Council;

    address[] internal councilWallets;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");

        DendritesSeason0Pass pass = DendritesSeason0Pass(
            0xB476B0C8Faa3066e4051421c0BE7D762Ba347B01
        );

        // Add the current batch of council wallets.
        councilWallets.push(0x02389cf2eD1fAa8d6680B3A264A32D3C421543f7);
        councilWallets.push(0x2948d865DC31B7fd7113e68DcfB396e1131bf4d5);
        councilWallets.push(0x146c64c1c37E50197202471F5FA3873955e1270F);
        councilWallets.push(0x167f60F15e186956cF32B26962af693C244e041d);
        councilWallets.push(0xc694F9Aa25Ce272A6b83cea53f83fADdb5617091);
        councilWallets.push(0x50EEcDaDF4b0505C56EA00c6108Fc93235DB9ed8);

        vm.startBroadcast(pk);

        for (uint256 i = 0; i < councilWallets.length; i++) {
            pass.mintTierTo(councilWallets[i], COUNCIL_TIER);
        }

        vm.stopBroadcast();
    }
}
