// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract MintSeason0AllTiers721 is Script {
    address constant PASS = 0xB476B0C8Faa3066e4051421c0BE7D762Ba347B01;
    address constant NFT_WALLET = 0x66a03A66C820CAca0CfCA089BF8ba2f61D0c0869;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");
        vm.startBroadcast(pk);

        DendritesSeason0Pass pass = DendritesSeason0Pass(PASS);

        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Mission0);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Standard);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Genesis);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Council);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Crown);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Crest);
        pass.mintTierTo(NFT_WALLET, DendritesSeason0Pass.Tier.Tokenmark);

        vm.stopBroadcast();
    }
}
