Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-DendritesSecretStorePath {
    $dir = Join-Path $env:USERPROFILE '.dendrites'
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    return (Join-Path $dir 'secrets.json')
}

function Read-SecretAsPlainText {
    param(
        [Parameter(Mandatory = $true)]
        [System.Security.SecureString] $Secure
    )

    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

function Get-DendritesSecretStore {
    $path = Get-DendritesSecretStorePath
    if (-not (Test-Path $path)) { return @{} }

    $raw = Get-Content -LiteralPath $path -Raw
    if ([string]::IsNullOrWhiteSpace($raw)) { return @{} }

    try {
        return ($raw | ConvertFrom-Json -AsHashtable)
    } catch {
        # If the store is corrupted/non-JSON, don't break deployments.
        # Back it up and continue with a fresh empty store.
        try {
            $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
            $backup = "$path.bad-$stamp"
            Copy-Item -LiteralPath $path -Destination $backup -Force
        } catch {
            # best-effort backup only
        }
        return @{}
    }
}

function Get-DendritesSecretNames {
    $store = Get-DendritesSecretStore
    return @($store.Keys | Sort-Object)
}

function Save-DendritesSecretStore {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable] $Store
    )

    $path = Get-DendritesSecretStorePath
    $Store | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $path -Encoding UTF8
}

function Set-DendritesSecret {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Name,

        [Parameter(Mandatory = $true)]
        [System.Security.SecureString] $SecureValue
    )

    $store = Get-DendritesSecretStore
    $store[$Name] = (ConvertFrom-SecureString -SecureString $SecureValue)  # DPAPI (current user)
    Save-DendritesSecretStore -Store $store
}

function Get-DendritesSecret {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Name
    )

    $store = Get-DendritesSecretStore
    if (-not $store.ContainsKey($Name)) { return $null }

    $cipher = [string]$store[$Name]
    if ([string]::IsNullOrWhiteSpace($cipher)) { return $null }

    try {
        $secure = ConvertTo-SecureString $cipher
        return (Read-SecretAsPlainText -Secure $secure)
    } catch {
        throw "Failed to decrypt secret '$Name' from store. It may have been created under a different Windows user/profile."
    }
}

function Ensure-EnvFromSecretOrPrompt {
    param(
        [Parameter(Mandatory = $true)]
        [string] $EnvName,

        [Parameter(Mandatory = $true)]
        [string] $Prompt,

        [Parameter(Mandatory = $false)]
        [switch] $Persist,

        [Parameter(Mandatory = $false)]
        [ScriptBlock] $TransformPlain
    )

    $existingItem = Get-Item -Path "Env:$EnvName" -ErrorAction SilentlyContinue
    $existing = if ($null -eq $existingItem) { $null } else { $existingItem.Value }
    if (-not [string]::IsNullOrWhiteSpace($existing)) { return }

    $fromStore = Get-DendritesSecret -Name $EnvName
    if (-not [string]::IsNullOrWhiteSpace($fromStore)) {
        $val = $fromStore
        if ($TransformPlain) {
            $val = & $TransformPlain $val
        }
        Set-Item -Path "Env:$EnvName" -Value $val

        if ($Persist -and $TransformPlain -and ($val -ne $fromStore)) {
            $secure2 = ConvertTo-SecureString -String $val -AsPlainText -Force
            Set-DendritesSecret -Name $EnvName -SecureValue $secure2
        }
        return
    }

    $secure = Read-Host -Prompt $Prompt -AsSecureString
    $plain = Read-SecretAsPlainText -Secure $secure
    if ($TransformPlain) {
        $plain = & $TransformPlain $plain
    }
    Set-Item -Path "Env:$EnvName" -Value $plain

    if ($Persist) {
        if ($TransformPlain) {
            $secure = ConvertTo-SecureString -String $plain -AsPlainText -Force
        }
        Set-DendritesSecret -Name $EnvName -SecureValue $secure
    }
}
