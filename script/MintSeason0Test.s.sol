// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "forge-std/Script.sol";
import {DendritesPass} from "../src/DendritesPass.sol";

contract MintSeason0Test is Script {
    // Base Sepolia DendritesPass address – REPLACE with your deployed address
    address constant PASS = 0xA9CCDe44B58435B709a21D7E6A9A9d7224856449;

    // NFT wallet to receive the test NFT (your hot wallet)
    address constant NFT_WALLET = 0x66a03A66C820CAca0CfCA089BF8ba2f61D0c0869;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");
        vm.startBroadcast(pk);

        DendritesPass pass = DendritesPass(PASS);

        // Mint Mission-0 (id = 0) to your NFT wallet
        pass.mintAccess(NFT_WALLET, pass.MISSION0());

        vm.stopBroadcast();
    }
}
