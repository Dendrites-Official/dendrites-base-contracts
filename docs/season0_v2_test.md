# Season-0 v2 Smoke Test

Use this guide to run the automated smoke test for `DendritesSeason0Pass` on Base Sepolia.

## Prerequisites

- Foundry toolchain installed (`forge`, `cast`).
- RPC endpoint for Base Sepolia.
- Environment variables exported in your PowerShell session:
  - `RPC_URL_BASE_SEPOLIA` – Base Sepolia RPC URL.
  - `PASS_CONTRACT` – deployed `DendritesSeason0Pass` address.
  - `PK_OWNER` – private key for the contract owner/admin.
  - `PK_NFTOPS` – private key for the NFT ops wallet (must hold Crown tier token).
  - `TO_ADDRESS` – destination wallet used in transfer checks.
  - Optional `NEW_BASEURI` – new base URI to apply during the test (skips when unset).
  - Optional `NFTOPS_ADDRESS` – override for the NFT ops target address if it differs from the wallet derived from `PK_NFTOPS`.

Example setup (PowerShell):

```powershell
$env:RPC_URL_BASE_SEPOLIA = "https://base-sepolia.g.alchemy.com/v2/YOUR_KEY"
$env:PASS_CONTRACT = "0x7236df1660a5972E0C46f7a23B716EaA84b9D629"
$env:PK_OWNER = "0x...owner_private_key"
$env:PK_NFTOPS = "0x...nftops_private_key"
$env:TO_ADDRESS = "0xc9cB77cf3a98fE05C361804CeC423E5C9689d825"
# Optional override for metadata testing
#$env:NEW_BASEURI = "ipfs://<NEW_CID>/season0_v2/"
```

## Run the Smoke Test

From the repo root:

```powershell
powershell -ExecutionPolicy Bypass -File .\script\tests\season0_v2_smoke.ps1
```

The script performs:

1. `tokenURI` sanity check (before/after optional base URI update).
2. Crown transfer attempt plus Mission0 soulbound revert validation, with SKIP handling if wallets lack gas.
3. Mint + burn cycle for a Tokenmark tier (auto-detects the mint function via `forge inspect`, parses logs for the minted ID, and polls until the burn is confirmed).
4. Base URI verification, skipping the setter when `NEW_BASEURI` is omitted.

Results use `PASS`/`FAIL`/`SKIP` labels; the script exits non-zero on any failure. Review the console output for the exact reason when something fails or is skipped.

---

# Base Mainnet Deploy (Season-0 Pass)

## Env vars

```powershell
$env:RPC_URL_BASE_MAINNET = "https://mainnet.base.org"  # or your authenticated RPC
$env:PK_DEPLOYER = "<DEPLOYER_PRIVATE_KEY_HEX_NO_0x>"   # do not paste into chat
$env:OWNER_ADDRESS = "<NFT_OPS_WALLET_ADDRESS>"
$env:MINT_TARGET = "0xC9cB77cf3A98fE05c361804CEc423e5C9689d825"
$env:BASEURI = "ipfs://bafybeigmhhh4m6uvqsqjj5qt7bif7nvjsyl6prlg6clofljzmftuxggbsa/season0_v2/"
$env:DO_MINT = "true"      # optional
$env:LOCK_CAPS = "false"   # optional
```

## Dry run (no broadcast)

```powershell
forge build

forge script .\script\deploy\DeploySeason0PassBaseMainnet.s.sol:DeploySeason0PassBaseMainnet `
  --rpc-url $env:RPC_URL_BASE_MAINNET `
  --private-key $env:PK_DEPLOYER `
  -vvvv
```

## Broadcast

```powershell
forge script .\script\deploy\DeploySeason0PassBaseMainnet.s.sol:DeploySeason0PassBaseMainnet `
  --rpc-url $env:RPC_URL_BASE_MAINNET `
  --private-key $env:PK_DEPLOYER `
  --broadcast `
  -vvvv
```

## Read-only verify after deploy

```powershell
$env:SEASON0_PASS_ADDRESS = "<DEPLOYED_CONTRACT_ADDRESS>"
powershell -ExecutionPolicy Bypass -File .\script\tests\season0_mainnet_readonly.ps1
```
