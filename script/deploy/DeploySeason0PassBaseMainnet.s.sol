// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../../src/DendritesSeason0Pass.sol";

contract DeploySeason0PassBaseMainnet is Script {
    function run() external returns (DendritesSeason0Pass pass) {
        require(block.chainid == 8453, "Wrong chainid (expected Base mainnet 8453)");

        address ownerAddress = vm.envAddress("OWNER_ADDRESS");
        address mintTarget = vm.envAddress("MINT_TARGET");
        string memory baseUri = vm.envString("BASEURI");

        bool doMint = vm.envOr("DO_MINT", false);
        bool lockCaps = vm.envOr("LOCK_CAPS", false);

        bytes memory baseUriBytes = bytes(baseUri);
        require(baseUriBytes.length > 0 && baseUriBytes[baseUriBytes.length - 1] == 0x2f, "BASEURI must end with /");

        // IMPORTANT:
        // Do NOT use `vm.parseUint(<pk string>)` here; under `forge script -vvvv`,
        // Foundry traces will print the *full string argument* (leaking the private key).
        // Instead use `envUint`, which keeps env values redacted in traces.
        // Require the env var to be a normal 0x-prefixed hex string.
        uint256 pk = vm.envUint("PK_DEPLOYER");

        vm.startBroadcast(pk);

        pass = new DendritesSeason0Pass();
        console2.log("DendritesSeason0Pass deployed at", address(pass));

        pass.setBaseURI(baseUri);

        if (doMint) {
            DendritesSeason0Pass.Tier[] memory tiers = new DendritesSeason0Pass.Tier[](7);
            tiers[0] = DendritesSeason0Pass.Tier.Mission0;
            tiers[1] = DendritesSeason0Pass.Tier.Standard;
            tiers[2] = DendritesSeason0Pass.Tier.Genesis;
            tiers[3] = DendritesSeason0Pass.Tier.Council;
            tiers[4] = DendritesSeason0Pass.Tier.Crown;
            tiers[5] = DendritesSeason0Pass.Tier.Crest;
            tiers[6] = DendritesSeason0Pass.Tier.Tokenmark;

            pass.mintManyTiersTo(mintTarget, tiers);
        }

        if (lockCaps) {
            pass.lockCaps();
        }

        pass.transferOwnership(ownerAddress);

        vm.stopBroadcast();

        console2.log("OWNER_ADDRESS", ownerAddress);
        console2.log("MINT_TARGET", mintTarget);
        console2.log("BASEURI", baseUri);
        console2.log("DO_MINT", doMint);
        console2.log("LOCK_CAPS", lockCaps);
    }
}
