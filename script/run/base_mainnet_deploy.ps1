Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_secrets.ps1"

# --- Config (non-secret) ---
$MintTo = "0xC9cB77cf3A98fE05c361804CEc423e5C9689d825"
$BaseUri = "ipfs://bafybeigmhhh4m6uvqsqjj5qt7bif7nvjsyl6prlg6clofljzmftuxggbsa/season0_v2/"

# --- Ensure Foundry on PATH ---
$env:PATH = "$env:USERPROFILE\.foundry\bin;$env:PATH"

Write-Host "STEP 1: RPC connectivity + chain-id"
$publicRpc = "https://mainnet.base.org"
$chainIdPublic = cast chain-id --rpc-url $publicRpc
Write-Host "Public RPC chain-id: $chainIdPublic"
if ($chainIdPublic -ne "8453") { throw "Expected 8453 from public RPC, got $chainIdPublic" }
$null = cast block-number --rpc-url $publicRpc

# Prefer authenticated RPC if set; else default to public
if ([string]::IsNullOrWhiteSpace($env:RPC_URL_BASE_MAINNET)) {
    $env:RPC_URL_BASE_MAINNET = $publicRpc
}
$chainId = cast chain-id --rpc-url $env:RPC_URL_BASE_MAINNET
Write-Host "Using RPC chain-id: $chainId"
if ($chainId -ne "8453") { throw "Expected 8453 from RPC_URL_BASE_MAINNET, got $chainId" }

Read-Host "STEP 1 OK. Press Enter to continue to STEP 2 (compile + dry-run)."

Write-Host "STEP 2: compile + dry-run (no broadcast)"
forge build
forge script script/DendritesSeason0PassDeploy.s.sol:DendritesSeason0PassDeploy --rpc-url $env:RPC_URL_BASE_MAINNET -vvv

Read-Host "STEP 2 OK. Press Enter to continue to STEP 3 (broadcast deploy)."

# --- Secrets (prompt or encrypted local store) ---
# Stores are encrypted with DPAPI for the current Windows user if -Persist is used.
Ensure-EnvFromSecretOrPrompt -EnvName 'PRIVATE_KEY' -Prompt 'Enter deployer PRIVATE_KEY (64 hex, no 0x). Input is hidden' -Persist

if ([string]::IsNullOrWhiteSpace($env:OWNER_ADDRESS)) {
    throw 'OWNER_ADDRESS must be set to the NFT OPS wallet address (not a secret).'
}

Write-Host "STEP 3: broadcast deploy"
$deployOut = forge script script/DendritesSeason0PassDeploy.s.sol:DendritesSeason0PassDeploy --rpc-url $env:RPC_URL_BASE_MAINNET --broadcast --private-key $env:PRIVATE_KEY -vvv 2>&1 | Out-String
$deployOut

$contract = ([regex]::Match($deployOut, "DendritesSeason0Pass deployed at\s+(0x[a-fA-F0-9]{40})")).Groups[1].Value
if ([string]::IsNullOrWhiteSpace($contract)) { throw 'Could not parse deployed contract address from forge output.' }
Write-Host "DEPLOYED_CONTRACT=$contract"

Write-Host "POST-DEPLOY: read owner() and tokenURI(1)"
$owner = cast call $contract "owner()(address)" --rpc-url $env:RPC_URL_BASE_MAINNET
Write-Host "owner()=$owner"
$uri1 = cast call $contract "tokenURI(uint256)(string)" 1 --rpc-url $env:RPC_URL_BASE_MAINNET
Write-Host "tokenURI(1)=$uri1"

Write-Host "POST-DEPLOY: setBaseURI"
$null = cast send $contract "setBaseURI(string)" $BaseUri --rpc-url $env:RPC_URL_BASE_MAINNET --private-key $env:PRIVATE_KEY
$uri1After = cast call $contract "tokenURI(uint256)(string)" 1 --rpc-url $env:RPC_URL_BASE_MAINNET
Write-Host "tokenURI(1) after baseURI=$uri1After"
if ($uri1After -ne ($BaseUri + '1')) { throw "tokenURI(1) mismatch; expected $($BaseUri + '1')" }

Write-Host "POST-DEPLOY: initial mint tiers 0..5 (no tier 6)"
0..5 | ForEach-Object {
    $tier = $_
    $null = cast send $contract "mintTierTo(address,uint8)" $MintTo $tier --rpc-url $env:RPC_URL_BASE_MAINNET --private-key $env:PRIVATE_KEY
    Write-Host "Minted tier $tier to $MintTo"
}

Write-Host "POST-DEPLOY: ensure final owner is NFT OPS"
if (($owner.Trim()).ToLower() -ne ($env:OWNER_ADDRESS.Trim()).ToLower()) {
    Write-Host "Transferring ownership to OWNER_ADDRESS=$($env:OWNER_ADDRESS)"
    $null = cast send $contract "transferOwnership(address)" $env:OWNER_ADDRESS --rpc-url $env:RPC_URL_BASE_MAINNET --private-key $env:PRIVATE_KEY
}
$finalOwner = cast call $contract "owner()(address)" --rpc-url $env:RPC_URL_BASE_MAINNET
Write-Host "final owner()=$finalOwner"
if (($finalOwner.Trim()).ToLower() -ne ($env:OWNER_ADDRESS.Trim()).ToLower()) { throw 'Final owner() does not match OWNER_ADDRESS' }

Write-Host "DONE"
