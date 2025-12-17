# Season-0 v2 Caps + Owner Check

This script validates that owner-only controls remain restricted and that per-tier supply caps are configured as expected on Base Sepolia.

## Prerequisites

- Foundry toolchain available in your shell (`cast`).
- Environment variables set in the current PowerShell session:
  - `RPC_URL_BASE_SEPOLIA`
  - `PASS_CONTRACT`
  - `PK_OWNER` (only used for suggesting the optional `lockCaps` command)
  - `OWNER_ADDRESS` (optional; enables the owner equality check)

Example:

```powershell
$env:RPC_URL_BASE_SEPOLIA = "https://base-sepolia.g.alchemy.com/v2/YOUR_KEY"
$env:PASS_CONTRACT = "0x7236df1660a5972E0C46f7a23B716EaA84b9D629"
$env:PK_OWNER = "0x..."
$env:OWNER_ADDRESS = "0x3c29dcdb796697fb0eaad36497008d6b54c35d5b"
```

## Running the Script

```powershell
powershell -ExecutionPolicy Bypass -File .\script\tests\season0_v2_caps_owner_check.ps1
```

## What It Does

1. **Owner controls**
   - Reads `owner()` and optionally confirms it matches `OWNER_ADDRESS`.
   - Uses `eth_estimateGas` to dry-run `setBaseURI`, `mintTierTo`, and `burn`, ensuring the call succeeds for the contract owner address returned by `owner()` and reverts for a dummy non-owner address (no transactions are broadcast).
2. **Caps overview**
   - Displays `capsLocked()` and per-tier `currentSupply` / `maxSupply` (tiers 0–6).
   - Emits a prominent warning if caps remain unlocked and prints the manual `lockCaps` command referencing the existing env vars (the script never executes it automatically).

PASS/FAIL/SKIP markers mirror the style of the main smoke test so failures can be gated in CI or ad-hoc runs.
