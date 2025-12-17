Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$script:HasFailure = $false
$script:SkippedTests = @()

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
    } elseif ($Status -eq 'SKIP') {
        $script:SkippedTests += $Label
    }
}

function Get-EnvValue {
    param(
        [string]$Name,
        [bool]$Optional = $false,
        [string]$Default = $null
    )

    $value = [Environment]::GetEnvironmentVariable($Name)
    if ([string]::IsNullOrWhiteSpace($value)) {
        if ($Optional) {
            return $Default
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
    if ($Arguments) {
        $args += $Arguments
    }
    $args += @("--rpc-url", $RpcUrl)
    $output = & cast call @args 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw [System.Exception]::new(($output -join [Environment]::NewLine))
    }
    return ($output -join [Environment]::NewLine).Trim()
}

function Invoke-CastSend {
    param(
        [string]$Contract,
        [string]$Signature,
        [object[]]$Arguments,
        [string]$RpcUrl,
        [string]$PrivateKey
    )

    $args = @($Contract, $Signature)
    if ($Arguments) {
        $args += $Arguments
    }
    $args += @("--rpc-url", $RpcUrl, "--private-key", $PrivateKey, "-vv")
    $output = & cast send @args 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw [System.Exception]::new(($output -join [Environment]::NewLine))
    }
    return $output
}

function Get-WalletAddressFromKey {
    param([string]$PrivateKey)

    $output = & cast wallet address --private-key $PrivateKey 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to derive wallet address from private key"
    }
    return ($output -join '').Trim().ToLower()
}

function Get-BalanceEth {
    param([string]$Address, [string]$RpcUrl)

    $output = & cast balance $Address --rpc-url $RpcUrl --ether 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw [System.Exception]::new(($output -join [Environment]::NewLine))
    }
    return [decimal]::Parse(($output -join '').Trim(), [System.Globalization.CultureInfo]::InvariantCulture)
}

function RequireGasOrSkip {
    param(
        [string]$Address,
        [string]$Label,
        [decimal]$MinEth = 0.00005,
        [string]$RpcUrl
    )

    try {
        $balance = Get-BalanceEth -Address $Address -RpcUrl $RpcUrl
    } catch {
        Write-Result $Label 'SKIP' ("Unable to read balance for {0}: {1}" -f $Address, $_.Exception.Message)
        return $false
    }

    if ($balance -lt $MinEth) {
        Write-Result $Label 'SKIP' "wallet $Address has $balance ETH (< $MinEth)"
        return $false
    }

    return $true
}

function Convert-HexToUInt {
    param([string]$HexValue)

    $clean = $HexValue.Replace("0x", "")
    if ([string]::IsNullOrWhiteSpace($clean)) {
        return 0
    }
    return [System.Numerics.BigInteger]::Parse("0" + $clean, [System.Globalization.NumberStyles]::AllowHexSpecifier)
}

function Pad-Address {
    param([string]$Address)

    $clean = $Address.ToLower().Replace("0x", "")
    return "0x" + $clean.PadLeft(64, '0')
}

function Detect-MintSignature {
    param([string[]]$MethodsRaw)

    $preferred = @(
        "mint(address,uint8)",
        "mintTier(address,uint8)",
        "mintTo(address,uint8)",
        "airdrop(address[],uint8)"
    )

    foreach ($sig in $preferred) {
        if ($MethodsRaw -match [Regex]::Escape($sig)) {
            return $sig
        }
    }

    if ($MethodsRaw -match "mintTierTo\(address,uint8\)") {
        return "mintTierTo(address,uint8)"
    }

    return $null
}

function Extract-TransactionHash {
    param([string[]]$CastOutput)

    $matches = $CastOutput | Select-String -Pattern "transactionHash"
    foreach ($match in $matches) {
        $text = $match.ToString().Trim()
        if ([string]::IsNullOrWhiteSpace($text)) {
            continue
        }
        $parts = $text.Split() | Where-Object { $_ }
        if ($parts.Count -lt 2) {
            continue
        }
        if ($parts[0].Trim().Equals("transactionHash", [System.StringComparison]::OrdinalIgnoreCase)) {
            $candidate = $parts[-1].Trim()
            if ($candidate -match "^0x[0-9a-fA-F]+$") {
                return $candidate
            }
        }
    }
    return $null
}

# --- Environment setup ---
$rpcUrl = Get-EnvValue -Name "RPC_URL_BASE_SEPOLIA"
$contract = Get-EnvValue -Name "PASS_CONTRACT"
$pkOwner = Get-EnvValue -Name "PK_OWNER"
$pkNftOps = Get-EnvValue -Name "PK_NFTOPS"
$toAddress = Get-EnvValue -Name "TO_ADDRESS"
$newBaseUri = Get-EnvValue -Name "NEW_BASEURI" -Optional $true
$nftOpsEnv = Get-EnvValue -Name "NFTOPS_ADDRESS" -Optional $true -Default "0x66a03A66C820CAca0CfCA089BF8ba2f61D0c0869"

$ownerWallet = Get-WalletAddressFromKey -PrivateKey $pkOwner
$nftOpsWallet = Get-WalletAddressFromKey -PrivateKey $pkNftOps
$nftOpsTarget = if ($nftOpsEnv) { $nftOpsEnv.ToLower() } else { $nftOpsWallet }

Write-Host "Using contract $contract on Base Sepolia"
Write-Host "Owner wallet: $ownerWallet"
Write-Host "NFT OPS wallet: $nftOpsWallet"
Write-Host "NFT OPS target: $nftOpsTarget"
Write-Host "Transfer target: $toAddress"

Write-Section "Base URI snapshot"
$tokenUri1 = Invoke-CastCall -Contract $contract -Signature "tokenURI(uint256)(string)" -Arguments @(1) -RpcUrl $rpcUrl
$tokenUri5 = Invoke-CastCall -Contract $contract -Signature "tokenURI(uint256)(string)" -Arguments @(5) -RpcUrl $rpcUrl
Write-Host "tokenURI(1): $tokenUri1"
Write-Host "tokenURI(5): $tokenUri5"

Write-Section "Transfer tests"
$ownerToken5 = Invoke-CastCall -Contract $contract -Signature "ownerOf(uint256)(address)" -Arguments @(5) -RpcUrl $rpcUrl
$ownerToken1 = Invoke-CastCall -Contract $contract -Signature "ownerOf(uint256)(address)" -Arguments @(1) -RpcUrl $rpcUrl

if ($ownerToken5.ToLower() -eq $toAddress.ToLower()) {
    Write-Result "Crown transfer" 'PASS' "token 5 already held by $toAddress"
} elseif ($ownerToken5.ToLower() -eq $nftOpsWallet) {
    if (RequireGasOrSkip -Address $ownerToken5 -Label "Crown transfer" -RpcUrl $rpcUrl) {
        try {
            Invoke-CastSend -Contract $contract -Signature "transferFrom(address,address,uint256)" -Arguments @($ownerToken5, $toAddress, 5) -RpcUrl $rpcUrl -PrivateKey $pkNftOps | Out-Null
            $newOwner = Invoke-CastCall -Contract $contract -Signature "ownerOf(uint256)(address)" -Arguments @(5) -RpcUrl $rpcUrl
            if ($newOwner.ToLower() -eq $toAddress.ToLower()) {
                Write-Result "Crown transfer" 'PASS' "token 5 moved to $toAddress"
            } else {
                Write-Result "Crown transfer" 'FAIL' "token 5 owner is $newOwner instead"
            }
        } catch {
            $msg = $_.Exception.Message
            if ($msg -match "insufficient funds") {
                Write-Result "Crown transfer" 'SKIP' "wallet has no ETH for gas"
            } else {
                Write-Result "Crown transfer" 'FAIL' "transferFrom reverted: $msg"
            }
        }
    }
} else {
    Write-Result "Crown transfer" 'FAIL' "token 5 owner $ownerToken5 not recognized"
}

if ($ownerToken1.ToLower() -ne $nftOpsWallet) {
    Write-Result "Mission0 soulbound" 'FAIL' "token 1 owner $ownerToken1 does not match NFT OPS wallet"
} else {
    if (RequireGasOrSkip -Address $ownerToken1 -Label "Mission0 soulbound" -RpcUrl $rpcUrl) {
        try {
            Invoke-CastSend -Contract $contract -Signature "transferFrom(address,address,uint256)" -Arguments @($ownerToken1, $toAddress, 1) -RpcUrl $rpcUrl -PrivateKey $pkNftOps | Out-Null
            Write-Result "Mission0 soulbound" 'FAIL' "transfer unexpectedly succeeded"
        } catch {
            $msg = $_.Exception.Message
            if ($msg -match "0xb428280f") {
                Write-Result "Mission0 soulbound" 'PASS' "reverted with SoulboundTier"
            } elseif ($msg -match "insufficient funds") {
                Write-Result "Mission0 soulbound" 'SKIP' "wallet has no ETH for gas"
            } else {
                Write-Result "Mission0 soulbound" 'FAIL' "unexpected revert: $msg"
            }
        }
    }
}

Write-Section "Mint + burn Tokenmark"
try {
    $onChainOwner = Invoke-CastCall -Contract $contract -Signature "owner()(address)" -Arguments @() -RpcUrl $rpcUrl
    if ($onChainOwner.ToLower() -ne $ownerWallet) {
        Write-Result "Owner auth" 'FAIL' "PK_OWNER address $ownerWallet does not match contract owner $onChainOwner"
        throw "Owner mismatch"
    }
} catch {
    if ($_.Exception.Message -eq "Owner mismatch") {
        exit 1
    }
    Write-Result "Owner auth" 'FAIL' "Failed to read owner(): $($_.Exception.Message)"
    exit 1
}

if (RequireGasOrSkip -Address $ownerWallet -Label "Mint Tokenmark" -RpcUrl $rpcUrl) {
    $methodsRaw = & forge inspect DendritesSeason0Pass methods
    $mintSignature = Detect-MintSignature -MethodsRaw $methodsRaw
    if (-not $mintSignature) {
        Write-Result "Mint/Burn Tokenmark" 'FAIL' "No supported mint function found"
    } else {
        try {
            $mintArgs = @()
            switch ($mintSignature) {
                "airdrop(address[],uint8)" { $mintArgs = @("[`"$nftOpsTarget`"]", 6) }
                default { $mintArgs = @($nftOpsTarget, 6) }
            }

            $mintOutput = Invoke-CastSend -Contract $contract -Signature $mintSignature -Arguments $mintArgs -RpcUrl $rpcUrl -PrivateKey $pkOwner
            $mintTxHash = Extract-TransactionHash -CastOutput $mintOutput
            if (-not $mintTxHash) {
                throw "Unable to parse mint transaction hash"
            }

            $receiptJson = & cast receipt $mintTxHash --rpc-url $rpcUrl --json
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to read mint receipt"
            }
            $receipt = $receiptJson | ConvertFrom-Json
            $transferSig = "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
            $targetTopic = Pad-Address -Address $nftOpsTarget
            $zeroTopic = Pad-Address -Address "0x0000000000000000000000000000000000000000"
            $mintLog = $receipt.logs | Where-Object {
                $_.topics[0].ToLower() -eq $transferSig -and
                $_.topics[1].ToLower() -eq $zeroTopic -and
                $_.topics[2].ToLower() -eq $targetTopic
            }

            if (-not $mintLog) {
                throw "Mint Transfer log not found"
            }
            $newTokenId = Convert-HexToUInt -HexValue $mintLog.topics[3]

            Invoke-CastSend -Contract $contract -Signature "burn(uint256)" -Arguments @($newTokenId) -RpcUrl $rpcUrl -PrivateKey $pkOwner | Out-Null
            $burnVerified = $false
            for ($attempt = 0; $attempt -lt 5; $attempt++) {
                try {
                    Invoke-CastCall -Contract $contract -Signature "ownerOf(uint256)(address)" -Arguments @($newTokenId) -RpcUrl $rpcUrl | Out-Null
                    if ($attempt -lt 4) {
                        Start-Sleep -Seconds 2
                    }
                } catch {
                    $burnVerified = $true
                    break
                }
            }

            if ($burnVerified) {
                Write-Result "Mint/Burn Tokenmark" 'PASS' "token $newTokenId minted and burned"
            } else {
                Write-Result "Mint/Burn Tokenmark" 'FAIL' "ownerOf($newTokenId) still succeeds"
            }
        } catch {
            $msg = $_.Exception.Message
            if ($msg -match "insufficient funds") {
                Write-Result "Mint/Burn Tokenmark" 'SKIP' "wallet has no ETH for gas"
            } else {
                Write-Result "Mint/Burn Tokenmark" 'FAIL' $msg
            }
        }
    }
}

Write-Section "Base URI verification"
$tokenUri1Latest = Invoke-CastCall -Contract $contract -Signature "tokenURI(uint256)(string)" -Arguments @(1) -RpcUrl $rpcUrl
$tokenUri5Latest = Invoke-CastCall -Contract $contract -Signature "tokenURI(uint256)(string)" -Arguments @(5) -RpcUrl $rpcUrl
Write-Host "Current tokenURI(1): $tokenUri1Latest"
Write-Host "Current tokenURI(5): $tokenUri5Latest"

if (-not [string]::IsNullOrWhiteSpace($newBaseUri)) {
    if (RequireGasOrSkip -Address $ownerWallet -Label "BaseURI update" -RpcUrl $rpcUrl) {
        try {
            Invoke-CastSend -Contract $contract -Signature "setBaseURI(string)" -Arguments @($newBaseUri) -RpcUrl $rpcUrl -PrivateKey $pkOwner | Out-Null
            $updatedUri = Invoke-CastCall -Contract $contract -Signature "tokenURI(uint256)(string)" -Arguments @(1) -RpcUrl $rpcUrl
            Write-Result "BaseURI update" 'PASS' "tokenURI(1) is now $updatedUri"
        } catch {
            $msg = $_.Exception.Message
            if ($msg -match "insufficient funds") {
                Write-Result "BaseURI update" 'SKIP' "wallet has no ETH for gas"
            } else {
                Write-Result "BaseURI update" 'FAIL' $msg
            }
        }
    }
} else {
    Write-Result "BaseURI update" 'SKIP' "NEW_BASEURI not provided"
}

if ($script:HasFailure) {
    Write-Host "`nSmoke test finished with FAILURES." -ForegroundColor Red
    exit 1
}

Write-Host "`nSmoke test finished without failures." -ForegroundColor Green
exit 0
