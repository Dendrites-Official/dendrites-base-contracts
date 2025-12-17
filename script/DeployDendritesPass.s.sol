// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "forge-std/Script.sol";
import "forge-std/console2.sol";
import {DendritesPass} from "../src/DendritesPass.sol";

contract DeployDendritesPass is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");
        vm.startBroadcast(pk);

        DendritesPass pass = new DendritesPass(
            "ipfs://bafybeify4t2tid3qxvjqrfhb3oossc2cmbcpo3pumtfvmbuoptcqhouwzu/"
        );

        console2.log("DendritesPass deployed at", address(pass));

        vm.stopBroadcast();
    }
}
