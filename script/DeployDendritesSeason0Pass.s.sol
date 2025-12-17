// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";
import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract DeployDendritesSeason0Pass is Script {
    // Optional: legacy default; can be overridden post-deploy via setBaseURI().
    string constant BASE_URI = "ipfs://bafybeify4t2tid3qxvjqrfhb3oossc2cmbcpo3pumtfvmbuoptcqhouwzu/";

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY_DEPLOYER");
        vm.startBroadcast(pk);

        DendritesSeason0Pass pass = new DendritesSeason0Pass();
        pass.setBaseURI(BASE_URI);

        console2.log("DendritesSeason0Pass deployed at", address(pass));

        vm.stopBroadcast();
    }
}
