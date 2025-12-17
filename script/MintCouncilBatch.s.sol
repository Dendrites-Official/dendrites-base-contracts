// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

import {DendritesSeason0Pass} from "../src/DendritesSeason0Pass.sol";

contract MintCouncilBatch is Script {
    uint8 constant COUNCIL_TIER = 3;

    function run() external {
        address passAddr = vm.envAddress("PASS_ADDR");
        uint256 pk = vm.envUint("PK_NFT_OPS");

        require(passAddr != address(0), "PASS_ADDR is zero");

        // No-file option:
        // - Set COUNCIL_WALLETS to a list of addresses separated by newlines, spaces, tabs, or commas.
        // - If COUNCIL_WALLETS is unset/empty, fall back to reading council_wallets.txt.
        string memory inlineWallets = vm.envOr("COUNCIL_WALLETS", string(""));

        string memory source;
        string memory contents;
        if (bytes(inlineWallets).length > 0) {
            source = "COUNCIL_WALLETS";
            contents = inlineWallets;
        } else {
            string memory path = string.concat(vm.projectRoot(), "/council_wallets.txt");
            source = path;
            contents = vm.readFile(path);
        }

        console2.log("PASS_ADDR:", passAddr);
        console2.log("Tier (uint8):", uint256(COUNCIL_TIER));
        console2.log("Wallet source:", source);

        DendritesSeason0Pass pass = DendritesSeason0Pass(passAddr);

        uint256 minted;
        uint256 skipped;

        vm.startBroadcast(pk);

        bytes memory data = _normalizeSeparators(bytes(contents));
        uint256 start;
        for (uint256 i = 0; i <= data.length; i++) {
            if (i == data.length || data[i] == bytes1("\n")) {
                uint256 end = i;
                if (end > start && data[end - 1] == bytes1("\r")) {
                    end -= 1;
                }

                string memory line = _trim(_substring(data, start, end));
                if (bytes(line).length == 0) {
                    skipped += 1;
                } else {
                    address recipient = vm.parseAddress(line);
                    require(recipient != address(0), "recipient is zero");

                    uint256 tokenId = pass.mintTierTo(recipient, DendritesSeason0Pass.Tier(COUNCIL_TIER));
                    minted += 1;
                    console2.log("Minted to:", recipient);
                    console2.log("tokenId:", tokenId);
                }

                start = i + 1;
            }
        }

        vm.stopBroadcast();

        console2.log("Done. Minted:", minted);
        console2.log("Skipped (blank lines):", skipped);
        console2.log("Note: tx hash is printed by forge script output.");
    }

    function _substring(bytes memory data, uint256 start, uint256 end) private pure returns (string memory) {
        if (end <= start) return "";
        bytes memory out = new bytes(end - start);
        for (uint256 i = 0; i < end - start; i++) {
            out[i] = data[start + i];
        }
        return string(out);
    }

    function _normalizeSeparators(bytes memory data) private pure returns (bytes memory) {
        // Convert commas/spaces/tabs into newlines so we can reuse the newline parser.
        bytes memory out = new bytes(data.length);
        for (uint256 i = 0; i < data.length; i++) {
            bytes1 c = data[i];
            if (c == bytes1(",") || c == bytes1(" ") || c == bytes1("\t")) {
                out[i] = bytes1("\n");
            } else {
                out[i] = c;
            }
        }
        return out;
    }

    function _trim(string memory s) private pure returns (string memory) {
        bytes memory b = bytes(s);
        if (b.length == 0) return s;

        uint256 left;
        while (left < b.length && _isWs(b[left])) {
            left++;
        }

        if (left == b.length) return "";

        uint256 right = b.length;
        while (right > left && _isWs(b[right - 1])) {
            right--;
        }

        bytes memory out = new bytes(right - left);
        for (uint256 i = 0; i < right - left; i++) {
            out[i] = b[left + i];
        }

        return string(out);
    }

    function _isWs(bytes1 c) private pure returns (bool) {
        return c == bytes1(" ") || c == bytes1("\t") || c == bytes1("\r") || c == bytes1("\n");
    }
}
