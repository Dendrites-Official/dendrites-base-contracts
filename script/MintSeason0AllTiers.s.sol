// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "forge-std/Script.sol";
import {DendritesPass} from "../src/DendritesPass.sol";

contract MintSeason0AllTiers is Script {
    // Deployed DendritesPass on Base Sepolia
    address constant PASS = 0xA9CCDe44B58435B709a21D7E6A9A9d7224856449;

    // Your NFT wallet
    address constant NFT_WALLET = 0x66a03A66C820CAca0CfCA089BF8ba2f61D0c0869;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");
        vm.startBroadcast(pk);

        DendritesPass pass = DendritesPass(PASS);

        // --- Access tiers (soulbound) ---
        pass.mintAccess(NFT_WALLET, pass.NEURON_STANDARD());
        pass.mintAccess(NFT_WALLET, pass.NEURON_GENESIS());
        pass.mintAccess(NFT_WALLET, pass.COUNCIL_SIGIL());

        // --- Prestige tiers (tradable) ---
        address[] memory winners = new address[](1);
        winners[0] = NFT_WALLET;

        pass.mintPrestigeBatch(pass.GALAXY_CROWN(), winners);
        pass.mintPrestigeBatch(pass.GALAXY_CREST(), winners);
        pass.mintPrestigeBatch(pass.GALAXY_TOKENMARK(), winners);

        vm.stopBroadcast();
    }
}
