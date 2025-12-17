Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Require-Env($name) {
  $v = (Get-Item "Env:$name" -ErrorAction SilentlyContinue).Value
  if ([string]::IsNullOrWhiteSpace($v)) { throw "$name is NOT set" }
  $v
}

$rpc = $env:RPC_URL_BASE_MAINNET
if ([string]::IsNullOrWhiteSpace($rpc)) { $rpc = "https://mainnet.base.org" }

$addr = Require-Env "SEASON0_PASS_ADDRESS"

$chainId = cast chain-id --rpc-url $rpc
if ($chainId -ne "8453") { throw "Wrong chain-id ($chainId). Expected 8453." }

Write-Host "RPC=$rpc"
Write-Host "CHAIN_ID=$chainId"
Write-Host "SEASON0_PASS_ADDRESS=$addr"

$owner = cast call $addr "owner()(address)" --rpc-url $rpc
Write-Host "owner()=$owner"

$capsLocked = cast call $addr "capsLocked()(bool)" --rpc-url $rpc
Write-Host "capsLocked()=$capsLocked"

for ($i = 0; $i -le 6; $i++) {
  $cur = cast call $addr "currentSupply(uint8)(uint256)" $i --rpc-url $rpc
  $max = cast call $addr "maxSupply(uint8)(uint256)" $i --rpc-url $rpc
  Write-Host ("tier {0}: currentSupply={1} maxSupply={2}" -f $i, $cur, $max)
}

try {
  $uri1 = cast call $addr "tokenURI(uint256)(string)" 1 --rpc-url $rpc 2>$null
  if ([string]::IsNullOrWhiteSpace($uri1)) {
    Write-Host "tokenURI(1) returned empty"
  } else {
    Write-Host "tokenURI(1)=$uri1"
  }
} catch {
  Write-Host "token 1 not minted yet"
}
