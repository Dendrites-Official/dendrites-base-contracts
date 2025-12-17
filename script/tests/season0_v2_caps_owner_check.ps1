Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$script:HasFailure = $false

function Write-Section {
    param([string]$Title)
    Write-Host "`n==== $Title ===="
}

function Write-Result {
    param(
        [string]$Label,
        [ValidateSet('PASS','FAIL','SKIP')][string]$Status,
        [string]$Message
    )

    $color = 'White'
    switch ($Status) {
        'PASS' { $color = 'Green' }
        'FAIL' { $color = 'Red' }
        'SKIP' { $color = 'Yellow' }
    }

    Write-Host "$Status [$Label] - $Message" -ForegroundColor $color

    if ($Status -eq 'FAIL') {
        $script:HasFailure = $true
    }
}

function Get-EnvValue {
    param(
        [string]$Name,
        [bool]$Optional = $false
    )

    $value = [Environment]::GetEnvironmentVariable($Name)
    if ([string]::IsNullOrWhiteSpace($value)) {
        if ($Optional) {
            return $null
        }
        throw "Environment variable '$Name' is required"
    }
    return $value.Trim()
}

function Invoke-CastCall {
    param(
        [string]$Contract,
        [string]$Signature,
        [object[]]$Arguments,
        [string]$RpcUrl
    )

    $args = @($Contract, $Signature)
    if ($null -ne $Arguments -and $Arguments.Count -gt 0) {
        $args += $Arguments
    }
    $args += @("--rpc-url", $RpcUrl)
    $output = & cast call @args 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw [System.Exception]::new(($output -join [Environment]::NewLine))
    }
    return ($output -join [Environment]::NewLine).Trim()
}

function Test-OwnerOnlyWrite {
    param(
        [string]$Label,
        [string]$Signature,
        [object[]]$Arguments,
        [string]$RpcUrl,
        [string]$Contract,
        [string]$OwnerAddress
    )

    $ownerArgs = @($Contract, $Signature)
    if ($null -ne $Arguments -and $Arguments.Count -gt 0) {
        $ownerArgs += $Arguments
    }
    $ownerArgs += @('--rpc-url', $RpcUrl, '--from', $OwnerAddress)
    try {
        $ownerOutput = & cast call @ownerArgs 2>&1
        $ownerExit = $LASTEXITCODE
    } catch {
        $ownerOutput = $_.Exception.Message
        $ownerExit = 1
    }

    if ($ownerExit -ne 0) {
        Write-Result $Label 'FAIL' ("Owner simulation reverted: {0}" -f ($ownerOutput -join ' '))
        return
    }

    $nonOwner = "0x000000000000000000000000000000000000dEaD"
    if ($nonOwner.ToLower() -eq $OwnerAddress.ToLower()) {
        $nonOwner = "0x0000000000000000000000000000000000000001"
    }
    $nonArgs = @($Contract, $Signature)
    if ($null -ne $Arguments -and $Arguments.Count -gt 0) {
        $nonArgs += $Arguments
    }
    $nonArgs += @('--rpc-url', $RpcUrl, '--from', $nonOwner)
    try {
        $nonOutput = & cast call @nonArgs 2>&1
        $nonExit = $LASTEXITCODE
    } catch {
        $nonOutput = $_.Exception.Message
        $nonExit = 1
    }

    if ($nonExit -eq 0) {
        Write-Result $Label 'FAIL' "Non-owner simulation unexpectedly succeeded"
        return
    }

    Write-Result $Label 'PASS' "Owner allowed, non-owner reverted"
}

# --- Environment ---
$rpcUrl = Get-EnvValue -Name "RPC_URL_BASE_SEPOLIA"
$contract = Get-EnvValue -Name "PASS_CONTRACT"
$ownerEnv = Get-EnvValue -Name "OWNER_ADDRESS" -Optional $true
$pkOwner = Get-EnvValue -Name "PK_OWNER" -Optional $true

Write-Section "Owner controls"

try {
    $ownerOnChain = Invoke-CastCall -Contract $contract -Signature "owner()(address)" -Arguments @() -RpcUrl $rpcUrl
    Write-Host "owner(): $ownerOnChain"
    Write-Result "owner() read" 'PASS' "Successfully fetched on-chain owner"
} catch {
    Write-Result "owner() read" 'FAIL' $_.Exception.Message
    Write-Host "Aborting due to missing owner()" -ForegroundColor Red
    exit 1
}

if ($ownerEnv) {
    if ($ownerOnChain.ToLower() -eq $ownerEnv.ToLower()) {
        Write-Result "Owner matches env" 'PASS' "owner() equals OWNER_ADDRESS"
    } else {
        Write-Result "Owner matches env" 'FAIL' ("owner() {0} != OWNER_ADDRESS {1}" -f $ownerOnChain, $ownerEnv)
    }
} else {
    Write-Result "Owner matches env" 'SKIP' "OWNER_ADDRESS not set"
}

Test-OwnerOnlyWrite -Label "setBaseURI owner-only" -Signature "setBaseURI(string)" -Arguments @("ipfs://caps-owner-check/") -RpcUrl $rpcUrl -Contract $contract -OwnerAddress $ownerOnChain
Test-OwnerOnlyWrite -Label "mintTierTo owner-only" -Signature "mintTierTo(address,uint8)" -Arguments @($ownerOnChain, 6) -RpcUrl $rpcUrl -Contract $contract -OwnerAddress $ownerOnChain

try {
    Invoke-CastCall -Contract $contract -Signature "ownerOf(uint256)(address)" -Arguments @(1) -RpcUrl $rpcUrl | Out-Null
    Test-OwnerOnlyWrite -Label "burn owner-only" -Signature "burn(uint256)" -Arguments @(1) -RpcUrl $rpcUrl -Contract $contract -OwnerAddress $ownerOnChain
} catch {
    Write-Result "burn owner-only" 'SKIP' "Token 1 missing; cannot simulate burn"
}

Write-Section "Caps + lockCaps"

try {
    $capsLockedRaw = Invoke-CastCall -Contract $contract -Signature "capsLocked()(bool)" -Arguments @() -RpcUrl $rpcUrl
    $capsLocked = [bool]::Parse($capsLockedRaw)
    Write-Result "capsLocked()" 'PASS' ("capsLocked = {0}" -f $capsLocked)
} catch {
    Write-Result "capsLocked()" 'FAIL' $_.Exception.Message
    $capsLocked = $false
}

for ($tier = 0; $tier -le 6; $tier++) {
    try {
        $maxSupply = Invoke-CastCall -Contract $contract -Signature "maxSupply(uint8)(uint256)" -Arguments @($tier) -RpcUrl $rpcUrl
        $currentSupply = Invoke-CastCall -Contract $contract -Signature "currentSupply(uint8)(uint256)" -Arguments @($tier) -RpcUrl $rpcUrl
        $tierInfo = $null
        try {
            $tierInfo = Invoke-CastCall -Contract $contract -Signature "tierInfo(uint8)(uint256,uint256)" -Arguments @($tier) -RpcUrl $rpcUrl
        } catch {
            $tierInfo = "unavailable"
        }
        Write-Host ("Tier {0}: current={1} max={2} tierInfo={3}" -f $tier, $currentSupply, $maxSupply, $tierInfo)
    } catch {
        Write-Result ("Tier {0} caps" -f $tier) 'FAIL' $_.Exception.Message
    }
}

if (-not $capsLocked) {
    Write-Host "WARNING: Caps are NOT locked. Do NOT call lockCaps on testnet unless you want to mirror mainnet behavior." -ForegroundColor Yellow
    if ($pkOwner) {
        Write-Host "Manual lock command (not executed):"
        Write-Host 'cast send $env:PASS_CONTRACT "lockCaps()" --rpc-url $env:RPC_URL_BASE_SEPOLIA --private-key $env:PK_OWNER'
    } else {
        Write-Host "Set PK_OWNER if you need to run lockCaps manually." -ForegroundColor Yellow
    }
}

if ($script:HasFailure) {
    Write-Host "`nCaps/owner check finished with FAILURES." -ForegroundColor Red
    exit 1
}

Write-Host "`nCaps/owner check finished without failures." -ForegroundColor Green
exit 0
