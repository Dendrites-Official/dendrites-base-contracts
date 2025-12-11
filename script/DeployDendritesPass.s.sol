// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/DendritesPass.sol";

contract DeployDendritesPass is Script {
    // Final owner for Season-0 NFTs (NFT OPS wallet)
    address constant OWNER = 0x66a03A66C820CAca0CfCA089BF8ba2f61D0c0869;

    function run() external {
        // Example: "ipfs://placeholder/{id}.json"
        string memory baseURI = vm.envString("DENDRITESPASS_BASE_URI");

        vm.startBroadcast();

        DendritesPass pass = new DendritesPass(baseURI);

        // Make sure ownership is handed to NFT OPS, not the deployer
        if (pass.owner() != OWNER) {
            pass.transferOwnership(OWNER);
        }

        vm.stopBroadcast();

        console2.log("DendritesPass deployed at", address(pass));
        console2.log("Owner set to", pass.owner());
    }
}
