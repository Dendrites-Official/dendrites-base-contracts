Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/_secrets.ps1"

function Is-EnvSet($name) {
  $item = Get-Item "Env:$name" -ErrorAction SilentlyContinue
  if ($null -eq $item) { return $false }
  $v = $item.Value
  return (-not [string]::IsNullOrWhiteSpace($v))
}

function Require-EnvSet($name) {
  if (-not (Is-EnvSet $name)) { throw "$name is NOT set" }
  "$name is set"
}

$expected = @(
  'RPC_URL_BASE_MAINNET',
  'PK_DEPLOYER',
  'OWNER_ADDRESS',
  'MINT_TARGET',
  'BASEURI'
)

Write-Host "Env var presence (no values):"
foreach ($n in $expected) {
  Write-Host ("- {0}: {1}" -f $n, (Is-EnvSet $n))
}

Write-Host ""
Write-Host "Saved secret names in DPAPI store (no values):"
$storePath = Get-DendritesSecretStorePath
Write-Host "- store: $storePath"
$names = @(Get-DendritesSecretNames)
if ($names.Length -eq 0) {
  Write-Host "- (none found)"
} else {
  foreach ($n in $names) { Write-Host ("- {0}" -f $n) }
}

Write-Host ""
Write-Host "Required for mainnet dry-run/broadcast (must be set in env):"
Require-EnvSet 'RPC_URL_BASE_MAINNET'
Require-EnvSet 'PK_DEPLOYER'
Require-EnvSet 'OWNER_ADDRESS'
Require-EnvSet 'MINT_TARGET'
Require-EnvSet 'BASEURI'

Write-Host "OK"
