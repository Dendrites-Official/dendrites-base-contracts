Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_secrets.ps1"

function Prompt-Default($prompt, $default) {
  $p = "$prompt [$default]"
  $v = Read-Host -Prompt $p
  if ([string]::IsNullOrWhiteSpace($v)) { return $default }
  return $v
}

# Defaults
$defaultRpc = "https://mainnet.base.org"
$defaultMintTarget = "0xC9cB77cf3A98fE05c361804CEc423e5C9689d825"
$defaultBaseUri = "ipfs://bafybeigmhhh4m6uvqsqjj5qt7bif7nvjsyl6prlg6clofljzmftuxggbsa/season0_v2/"

# Set non-secrets (RPC may contain an API key; we never print it here)
if ([string]::IsNullOrWhiteSpace($env:RPC_URL_BASE_MAINNET)) {
  $env:RPC_URL_BASE_MAINNET = Prompt-Default "RPC_URL_BASE_MAINNET" $defaultRpc
}

if ([string]::IsNullOrWhiteSpace($env:OWNER_ADDRESS)) {
  $env:OWNER_ADDRESS = Read-Host -Prompt "OWNER_ADDRESS (NFT OPS wallet)"
}

if ([string]::IsNullOrWhiteSpace($env:MINT_TARGET)) {
  $env:MINT_TARGET = Prompt-Default "MINT_TARGET" $defaultMintTarget
}

if ([string]::IsNullOrWhiteSpace($env:BASEURI)) {
  $env:BASEURI = Prompt-Default "BASEURI (must end with /)" $defaultBaseUri
}

if ([string]::IsNullOrWhiteSpace($env:DO_MINT)) {
  $env:DO_MINT = Prompt-Default "DO_MINT (true/false)" "true"
}

if ([string]::IsNullOrWhiteSpace($env:LOCK_CAPS)) {
  $env:LOCK_CAPS = Prompt-Default "LOCK_CAPS (true/false)" "false"
}

# Secret: PK_DEPLOYER (prompt hidden) + persist encrypted locally (DPAPI)
Ensure-EnvFromSecretOrPrompt -EnvName "PK_DEPLOYER" -Prompt "Enter PK_DEPLOYER (64 hex, with or without 0x). Input is hidden" -Persist -TransformPlain {
  param($s)
  $t = ("" + $s).Trim()
  if ($t.StartsWith("0x")) { return $t }
  if ($t.Length -eq 64) { return "0x$t" }
  return $t
}

# If PK_DEPLOYER was already set in this session (possibly without 0x), normalize it too.
if (-not [string]::IsNullOrWhiteSpace($env:PK_DEPLOYER)) {
  $pk = ("" + $env:PK_DEPLOYER).Trim()
  if (-not $pk.StartsWith("0x") -and $pk.Length -eq 64) {
    $pk = "0x$pk"
    Set-Item -Path "Env:PK_DEPLOYER" -Value $pk

    # Persist the normalized form so subsequent sessions are correct.
    $securePk = ConvertTo-SecureString -String $pk -AsPlainText -Force
    Set-DendritesSecret -Name "PK_DEPLOYER" -SecureValue $securePk
  }
}

Write-Host "Env setup complete (no values printed)."

# Validate presence
& "$PSScriptRoot/check_mainnet_vars.ps1"
