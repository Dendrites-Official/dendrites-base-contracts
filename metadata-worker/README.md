# Dendrites Season-0 dynamic metadata (Cloudflare Worker)

Serves ERC-721 metadata JSON at:

- `GET /season0_v2/:tokenId`

Logic:
- Calls Base mainnet contract `ownerOf(tokenId)`; if it reverts, returns `404`.
- Calls `tokenTier(tokenId)` (uint8) and maps tier `0..6` to one of 7 JSON templates.
- Returns the chosen template verbatim (optionally appending ` #<tokenId>` to `name`).
- Caches responses at the edge (1 hour per tokenId; 404 cached briefly).

## Quick start (Windows PowerShell)

```powershell
cd .\metadata-worker
& npm.cmd install

# authenticate once
& npx.cmd wrangler login

# RPC URL should be a secret (Alchemy, QuickNode, etc.)
# You will be prompted to paste the URL.
& npx.cmd wrangler secret put RPC_URL

# Run locally
& npm.cmd run dev
```

Local test:
- http://localhost:8787/season0_v2/1

## Deploy

```powershell
cd .\metadata-worker
& npm.cmd install
& npx.cmd wrangler login
& npx.cmd wrangler secret put RPC_URL
& npm.cmd run deploy
```

After deploy, your metadata URLs will be:
- `https://<your-worker>.<your-account>.workers.dev/season0_v2/1`
- `https://<your-worker>.<your-account>.workers.dev/season0_v2/2`
- ...

## On-chain baseURI to set

Your contract uses OpenZeppelin default `tokenURI` behavior, so it returns:

- `tokenURI(tokenId) = baseURI + tokenId`

Set baseURI (must end with `/`) to:

- `https://<your-worker-domain>/season0_v2/`

Example:
- `https://dendrites-season0-metadata.<your-account>.workers.dev/season0_v2/`

Then `tokenURI(1)` becomes:
- `https://.../season0_v2/1`

## Set baseURI via cast (safe pattern)

This sends the transaction using an env var private key and does not print the key.

```powershell
$RPC=$env:RPC_URL_BASE_MAINNET
$CONTRACT="0x7236df1660a5972E0C46f7a23B716EaA84b9D629"
$NEW_BASEURI="https://<your-worker-domain>/season0_v2/"

# Set your deploy/owner key in the environment (do not paste into logs)
# $env:PK_OWNER="0x..."

cast send $CONTRACT "setBaseURI(string)" $NEW_BASEURI --rpc-url $RPC --private-key $env:PK_OWNER
```

## Config

`wrangler.toml` vars:
- `CONTRACT_ADDRESS` (default set to the provided Base mainnet address)
- `APPEND_TOKEN_ID_TO_NAME` (`"true"` or `"false"`)
- `CORS_ORIGIN` (default `"*"`)

Secret:
- `RPC_URL`
