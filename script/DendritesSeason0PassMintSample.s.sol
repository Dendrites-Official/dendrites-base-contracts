// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract DendritesSeason0PassMintSample is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address recipient = vm.envAddress("SEED_WALLET");
        address contractAddress = vm.envAddress("PASS_CONTRACT");

        DendritesSeason0Pass pass = DendritesSeason0Pass(contractAddress);

        vm.startBroadcast(deployerKey);

        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Mission0);
        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Standard);
        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Genesis);
        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Council);
        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Crown);
        pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Crest);
        uint256 lastTokenId = pass.mintTierTo(recipient, DendritesSeason0Pass.Tier.Tokenmark);

        console2.log("Seed wallet", recipient, "received last token", lastTokenId);

        vm.stopBroadcast();
    }
}
