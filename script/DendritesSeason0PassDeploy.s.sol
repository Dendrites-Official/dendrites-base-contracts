// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract DendritesSeason0PassDeploy is Script {
    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerKey);

        DendritesSeason0Pass pass = new DendritesSeason0Pass();
        console2.log("DendritesSeason0Pass deployed at", address(pass));

        vm.stopBroadcast();
    }
}
