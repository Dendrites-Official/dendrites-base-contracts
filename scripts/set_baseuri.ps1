[CmdletBinding()]
param(
  [Parameter(Mandatory = $true, Position = 0)]
  [string]$WorkerUrl
)

$ErrorActionPreference = 'Stop'

function Invoke-WithRetry {
  param(
    [Parameter(Mandatory = $true)]
    [scriptblock]$Action,

    [int]$MaxAttempts = 5,
    [int]$BaseDelaySeconds = 3
  )

  for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
    try {
      return & $Action
    } catch {
      if ($attempt -ge $MaxAttempts) { throw }

      $delay = [Math]::Min(30, $BaseDelaySeconds * [Math]::Pow(2, ($attempt - 1)))
      Write-Warning ("Attempt {0}/{1} failed: {2}" -f $attempt, $MaxAttempts, $_.Exception.Message)
      Write-Host ("Retrying in {0}s..." -f [int]$delay)
      Start-Sleep -Seconds ([int]$delay)
    }
  }
}

if ([string]::IsNullOrWhiteSpace($env:RPC_URL_BASE_MAINNET)) {
  throw 'Missing env var RPC_URL_BASE_MAINNET (Base mainnet RPC URL).'
}
if ([string]::IsNullOrWhiteSpace($env:PK_OWNER)) {
  throw 'Missing env var PK_OWNER (owner private key, 0x...).'
}

$RPC = $env:RPC_URL_BASE_MAINNET
$CONTRACT = '0x7236df1660a5972E0C46f7a23B716EaA84b9D629'

$WORKERS_URL = $WorkerUrl.Trim()
$WORKERS_URL = $WORKERS_URL.TrimEnd('/')

if (-not ($WORKERS_URL.StartsWith('https://') -or $WORKERS_URL.StartsWith('http://'))) {
  throw 'WorkerUrl must start with https:// (or http://).'
}

$NEW_BASEURI = "$WORKERS_URL/season0_v2/"

Write-Host "Contract:  $CONTRACT"
Write-Host "RPC:       (from env RPC_URL_BASE_MAINNET)"
Write-Host "Worker:    $WORKERS_URL"
Write-Host "NEW_BASEURI: $NEW_BASEURI"

# Sanity: confirm chain id is Base mainnet (8453)
$chainId = Invoke-WithRetry -Action { cast chain-id --rpc-url $RPC }
if ($chainId -notmatch '8453') {
  throw "Unexpected chain id from RPC: $chainId (expected 8453)."
}

# Send tx (does not print the private key)
Invoke-WithRetry -Action {
  cast send $CONTRACT "setBaseURI(string)" $NEW_BASEURI --rpc-url $RPC --private-key $env:PK_OWNER
} | Out-Host

# Verify tokenURI(1) and tokenURI(7)
Invoke-WithRetry -Action { cast call $CONTRACT "tokenURI(uint256)(string)" 1 --rpc-url $RPC } | Out-Host
Invoke-WithRetry -Action { cast call $CONTRACT "tokenURI(uint256)(string)" 7 --rpc-url $RPC } | Out-Host
