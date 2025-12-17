# Local runners (Windows PowerShell)

These scripts are meant to be run locally so you can enter private keys without printing them into chat.

## Encrypted local secret store

`script/run/_secrets.ps1` can save secrets encrypted with Windows DPAPI (current user) at:

- `%USERPROFILE%\.dendrites\secrets.json`

This file is local-only and not committed.

## Base mainnet deploy runner

Run:

```powershell
cd "f:/THUNDERBOLT/STARTS/Devils_Lab/DNDX - DOCS/git repo/dendrites-base-contracts/dendrites-base-contracts"
$env:OWNER_ADDRESS = "<NFT_OPS_WALLET_ADDRESS>"
# Optional: $env:RPC_URL_BASE_MAINNET = "https://base-mainnet.g.alchemy.com/v2/<KEY>"

powershell -ExecutionPolicy Bypass -File .\script\run\base_mainnet_deploy.ps1
```

The script will:
- Step 1: verify chain-id 8453
- Step 2: `forge build` + `forge script` dry-run (no broadcast)
- Step 3: prompt for `PRIVATE_KEY` (hidden), broadcast deploy, set BaseURI, mint tiers 0..5 to the required address, and transfer ownership to `OWNER_ADDRESS`.
