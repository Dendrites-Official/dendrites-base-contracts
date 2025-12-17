# Admin Actions Guide

**Dendrites Season-0 Pass v2 - Base Mainnet**

## Contract Information

- **Contract Address:** `0x7236df1660a5972E0C46f7a23B716EaA84b9D629`
- **Chain:** Base Mainnet (Chain ID: 8453)
- **Verified:** [BaseScan](https://basescan.org/address/0x7236df1660a5972E0C46f7a23B716EaA84b9D629)

## Tier Mapping

```solidity
enum Tier {
    Mission0   = 0,  // Soulbound
    Standard   = 1,  // Soulbound
    Genesis    = 2,  // Soulbound
    Council    = 3,  // Soulbound
    Crown      = 4,  // Tradeable (Prestige)
    Crest      = 5,  // Tradeable (Prestige)
    Tokenmark  = 6   // Tradeable (Prestige)
}
```

**Soulbound Tiers:** Cannot be transferred after mint (Mission0, Standard, Genesis, Council)  
**Prestige Tiers:** Can be traded on secondary markets (Crown, Crest, Tokenmark)

---

## Environment Setup

Create a `.env` file in the repo root (see `.env.example`):

```bash
# Base Mainnet RPC (Alchemy, Infura, or your own)
BASE_RPC="https://base-mainnet.g.alchemy.com/v2/YOUR_ALCHEMY_KEY"

# Deployed contract address
PASS_ADDR="0x7236df1660a5972E0C46f7a23B716EaA84b9D629"

# Private key for owner operations (NEVER commit!)
PRIVATE_KEY="0x0000000000000000000000000000000000000000000000000000000000000000"
```

**PowerShell:**
```powershell
# Load from .env file
Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.+)$') {
        Set-Item -Path "Env:$($matches[1].Trim())" -Value $matches[2].Trim('"')
    }
}
```

---

## Admin Operations

### 1. Mint Single Pass (Any Tier)

**Using Foundry Script (MintCouncilInteractive.s.sol):**

```powershell
# Set environment variables
$env:BASE_RPC = "https://base-mainnet.g.alchemy.com/v2/YOUR_KEY"
$env:PASS_ADDR = "0x7236df1660a5972E0C46f7a23B716EaA84b9D629"
$env:PRIVATE_KEY = "0xYOUR_PRIVATE_KEY"
$env:MINT_TO = "0xRECIPIENT_ADDRESS"

# Run the script (Council tier = 3)
forge script script/MintCouncilInteractive.s.sol:MintCouncilInteractive --rpc-url $env:BASE_RPC --broadcast
```

**Using Cast directly:**

```powershell
# Mint Council tier (3) to specific address
cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "mintTierTo(address,uint8)" \
  0xRECIPIENT_ADDRESS \
  3 \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

### 2. Batch Mint from Environment Variable

**Using MintCouncilBatch.s.sol:**

```powershell
# Set recipient addresses (comma or newline separated)
$env:COUNCIL_WALLETS = @"
0x1111111111111111111111111111111111111111
0x2222222222222222222222222222222222222222
0x3333333333333333333333333333333333333333
"@

# Run batch mint (Council tier = 3)
forge script script/MintCouncilBatch.s.sol:MintCouncilBatch --rpc-url $env:BASE_RPC --broadcast
```

### 3. Airdrop to Multiple Addresses (Same Tier)

```powershell
# Prepare addresses as JSON array
$recipients = @(
    "0x1111111111111111111111111111111111111111",
    "0x2222222222222222222222222222222222222222",
    "0x3333333333333333333333333333333333333333"
)

# Convert to comma-separated string for cast
$recipientList = $recipients -join ','

# Airdrop Crown tier (4) to multiple addresses
cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "airdropTierToMany(address[],uint8)" \
  "[$recipientList]" \
  4 \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

### 4. Set Base URI (Metadata Endpoint)

```powershell
$NEW_BASEURI = "https://dendrites-season0-metadata.YOUR_WORKER.workers.dev/"

cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "setBaseURI(string)" \
  $NEW_BASEURI \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

### 5. Update Max Supply (Before Locking)

```powershell
# Update Council tier (3) max supply to 150
cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "setMaxSupply(uint8,uint256)" \
  3 \
  150 \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

**⚠️ Cannot update max supply after calling `lockCaps()`**

### 6. Lock Supply Caps (Permanent)

```powershell
# Lock all tier max supplies (irreversible!)
cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "lockCaps()" \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

**⚠️ This action is permanent and cannot be undone!**

### 7. Burn Token

```powershell
# Burn token ID 42
cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "burn(uint256)" \
  42 \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

### 8. Transfer Ownership

```powershell
$NEW_OWNER = "0xNEW_OWNER_ADDRESS"

cast send 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "transferOwnership(address)" \
  $NEW_OWNER \
  --rpc-url $env:BASE_RPC \
  --private-key $env:PRIVATE_KEY
```

---

## Query Operations (Read-Only)

### Check Tier Info

```powershell
# Get current supply and max supply for Council tier (3)
cast call 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "tierInfo(uint8)(uint256,uint256)" \
  3 \
  --rpc-url $env:BASE_RPC
```

### Check Token Tier

```powershell
# Get tier of token ID 42
cast call 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "getTier(uint256)(uint8)" \
  42 \
  --rpc-url $env:BASE_RPC
```

### Check if Token is Soulbound

```powershell
# Check if token ID 42 is soulbound
cast call 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "isSoulbound(uint256)(bool)" \
  42 \
  --rpc-url $env:BASE_RPC
```

### Check Owner

```powershell
# Get current contract owner
cast call 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "owner()(address)" \
  --rpc-url $env:BASE_RPC
```

### Check if Caps are Locked

```powershell
# Check capsLocked status
cast call 0x7236df1660a5972E0C46f7a23B716EaA84b9D629 \
  "capsLocked()(bool)" \
  --rpc-url $env:BASE_RPC
```

---

## Security Best Practices

1. **Never commit private keys** - Always use environment variables or encrypted secret stores
2. **Use hardware wallets** - For mainnet operations, consider using Ledger/Trezor with `--ledger` flag
3. **Test on testnet first** - Run all operations on Base Sepolia before mainnet
4. **Verify transactions** - Check BaseScan for confirmation before proceeding with multiple operations
5. **Backup broadcast receipts** - Keep `broadcast/` folder backups locally (excluded from git)

---

## Foundry Scripts Available

- **`script/MintCouncilInteractive.s.sol`** - Mint single Council pass (prompted recipient)
- **`script/MintCouncilBatch.s.sol`** - Batch mint Council passes from env var or file
- **`script/deploy/DeploySeason0PassBaseMainnet.s.sol`** - Full deployment script

---

## Troubleshooting

### "Tier max supply reached"
Check current supply vs max supply using `tierInfo(uint8)`. If needed and caps are not locked, increase max supply.

### "CapsAlreadyLocked"
Cannot modify max supply after `lockCaps()` is called. This is permanent.

### "SoulboundTier"
Cannot transfer soulbound tiers (Mission0, Standard, Genesis, Council). Only owner can burn and re-mint.

### RPC errors
Ensure `BASE_RPC` is set correctly with a valid Alchemy/Infura endpoint. Check rate limits.

---

## Additional Resources

- [Foundry Book](https://book.getfoundry.sh/)
- [Base Documentation](https://docs.base.org/)
- [Contract Source](./src/DendritesSeason0Pass.sol)
