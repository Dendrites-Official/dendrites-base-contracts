# Dendrites Season-0 Pass

Documentation for `DendritesSeason0Pass.sol`, the ERC-721 collection that powers Season-0 access passes for the Dendrites (DNDX) protocol on Base.

## Overview

- Contract: `DendritesSeason0Pass`
- Symbol: `DNDX-S0`
- Standards: OpenZeppelin ERC721 + Ownable
- Chain: Base (test on Base Sepolia, then deploy to Base mainnet)
- Purpose: Single contract that mints all Season-0 access tiers, mixes soulbound access passes with transferable prestige trophies, and enforces per-tier supply caps on-chain.

Soulbound tiers (Mission0, Standard, Genesis, Council) act as access credentials that cannot be traded. Prestige tiers (Crown, Crest, Tokenmark) stay transferable so holders can flex their achievements or move them between wallets.

## Tier Design and Supply

| Tier | Type | Planned Cap | Notes |
| --- | --- | --- | --- |
| Mission0 | Soulbound access | 200,000 | Broad access onboarding tier |
| Standard | Soulbound access | 50,000 | Upgraded access for active users |
| Genesis | Soulbound access | 30,000 | High-conviction early adopters |
| Council | Soulbound access | 100 | Extremely rare contributor/council sigils |
| Crown | Prestige transfer | 15 | Ultra-rare trophy |
| Crest | Prestige transfer | 35 | Top-tier prestige |
| Tokenmark | Prestige transfer | 1,005 | 1,000 public trophies + 5 reserved for team/test |

- Mission0/Standard/Genesis provide broad access while Council/Crown/Crest/Tokenmark recognize deeper contribution.
- Per-tier supply is tracked with `currentSupply[tier]` and capped by `maxSupply[tier]`.
- `_nextTokenId` mints sequentially from 1; every token stores its tier via `tokenTier[tokenId]`.
- `capsLocked` flips permanently once `lockCaps()` runs, preventing any future `maxSupply` edits.

## Soulbound vs Transferable Logic

- `isSoulboundTier(tier)` returns true for Mission0, Standard, Genesis, Council.
- `_beforeTokenTransfer` permits mints (`from == address(0)`) and burns (`to == address(0)`), but blocks transfers between non-zero addresses for any soulbound tier by reverting with `SoulboundTier()`.
- Prestige tiers (Crown, Crest, Tokenmark) bypass the soulbound check and remain freely transferable trophies.
- Even the owner cannot transfer a soulbound token; only mint or burn operations are allowed.

## Owner Powers and Admin Workflow

All administrative actions are `onlyOwner`:

- `setBaseURI(string newBaseUri)`: configure metadata base URI.
- `setMaxSupply(Tier tier, uint256 newMax)`: adjust a tier cap before caps are locked (`newMax >= currentSupply[tier]`).
- `lockCaps()`: permanently freeze `maxSupply` for every tier.
- `mintTierTo(address to, Tier tier)`: mint a single token for the specified tier.
- `airdropTierToMany(address[] recipients, Tier tier)`: batch mint one tier to many addresses.
- `mintManyTiersTo(address to, Tier[] tiers)`: mint multiple tiers to one address.
- `burn(uint256 tokenId)`: burn a token, decrementing `currentSupply` and clearing `tokenTier`.

### Safe Usage Guidelines for the Owner

- **Delay `lockCaps()`** until caps are final and public; once set, they cannot change.
- **Adjust `maxSupply` cautiously**: you may raise caps or lower them down to `currentSupply`, but only while caps remain unlocked.
- **Use `burn` sparingly** to correct mistakes (wrong tier/wallet); remember it reduces supply and deletes the tier mapping.
- **Batch vs single mints**: keep `airdropTierToMany` for large reward waves, and `mintTierTo` for individual manual awards.

## Recommended Deployment & Testing Steps

### Base Sepolia (testnet)

1. Set environment variables: `BASE_SEPOLIA_RPC_URL`, deployer private key, optional `BASESCAN_API_KEY`.
2. Deploy `DendritesSeason0Pass` with Foundry.
3. Call `setBaseURI` with staging metadata.
4. Mint test tokens for each tier (`mintTierTo`, `airdropTierToMany`, `mintManyTiersTo`).
5. Verify expected behavior:
	- Soulbound tiers revert on transfer attempts in wallets/UIs.
	- Prestige tiers transfer normally.
	- `tierInfo`, `getTier`, `isSoulbound`, `isPrestige` return correct values.

### Base Mainnet

1. Reconcile tier caps with official Season-0 communications.
2. Deploy the contract with identical code to Base mainnet.
3. Set the production `baseURI`.
4. Perform any final `setMaxSupply` adjustments if required.
5. Once 100% confident, call `lockCaps()` from the owner wallet.
6. Begin controlled minting/airdrops per Season-0 rollout.

## Integration Notes (Front-End and Backend)

- Fetch holder tiers via standard ERC-721 queries (`balanceOf`, `tokenOfOwnerByIndex`) plus `getTier(tokenId)`.
- Gate features by checking for minimum tiers (e.g., possession of Standard or higher).
- Tailor UI copy and visuals for each tier category (access vs prestige).
- Off-chain services (Supabase, airdrop backends, analytics) must treat the on-chain `tokenTier` and ownership data as the canonical source of truth.

## Security and Upgrade Notes

- The contract is non-upgradeable; future changes require deploying a new contract.
- After `lockCaps()` executes, no entity (including the owner) can raise per-tier caps beyond their frozen values.
- Soulbound guarantees are enforced on-chain: even the owner cannot transfer Mission0/Standard/Genesis/Council tokens, only mint or burn them.
- Prestige tiers remain freely transferable to support secondary-market display and reputation signaling without compromising access control.
