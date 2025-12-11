# Dendrites – Base & Season-0 Contracts

This repo holds the Dendrites contracts related to Base and Season-0.

## Ethereum (already deployed)

- Treasury EOA (Ethereum): `0xcb6b09f58d700ecc814f25de4cea84b5c6d545ae`
- Deployer EOA (Ethereum): `0x3c29dcdb796697fb0eaad36497008d6b54c35d5b`
- ENS Owner / Identity (Ethereum): `0x40e6bf6519af49e4af2c14e9380ebcbc2467f915`

- Mainnet DNDX address: `0xA861beA2f4B2C1B8042cf7C31010ce55C20044f4`
- Sepolia DNDX address: `0xB476B0C8Faa3066e4051421c0BE7D762Ba347B01`

The ERC-20 token contract is:
- Path: `src/DendritesToken.sol`
- Name: `DendritesToken`
- Deployer script passes one constructor arg: `DNDX_TREASURY_EOA` (the treasury wallet).

## Base (to deploy)

- `DendritesPass.sol` – ERC-1155 SBT + Prestige NFTs (Base mainnet)
- `QuickPayDemo.sol` – simple testnet payment demo (Base Sepolia)
- `EscrowDemo.sol` – simple escrow demo (Base Sepolia)

Scripts:
- `DeployDendritesPass.s.sol`
- `DeployQuickPayDemo.s.sol`
- `DeployEscrowDemo.s.sol`

## Environment variables (expected)

- `MAINNET_RPC_URL`
- `SEPOLIA_RPC_URL`
- `BASE_RPC_URL`
- `BASE_SEPOLIA_RPC_URL`
- `PRIVATE_KEY_BASE_DEPLOYER`
- (optional) `BASESCAN_API_KEY`
