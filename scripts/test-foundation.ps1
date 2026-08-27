[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$manifestPath = Join-Path $RepositoryRoot 'manifests\windows.lock.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json

if ($manifest.schemaVersion -ne 1) { throw 'Unsupported manifest schema.' }
if (@($manifest.packages).Count -eq 0) { throw 'The Windows package lock is empty.' }

$duplicates = @($manifest.packages | Group-Object id | Where-Object Count -gt 1)
if ($duplicates.Count) { throw "Duplicate package IDs: $($duplicates.Name -join ', ')" }

foreach ($package in $manifest.packages) {
    if (-not $package.id -or -not $package.version) {
        throw 'Every package must have an ID and exact version.'
    }
    if ($package.version -match 'latest|\*|[<>]') {
        throw "Non-exact version forbidden for $($package.id): $($package.version)"
    }
}

$scriptFiles = @(
    (Join-Path $RepositoryRoot 'bootstrap-windows.ps1'),
    (Join-Path $RepositoryRoot 'install.ps1'),
    (Join-Path $PSScriptRoot 'doctor.ps1'),
    (Join-Path $PSScriptRoot 'inventory-current.ps1'),
    (Join-Path $RepositoryRoot 'tools\audio-boost-cli.ps1')
)
foreach ($file in $scriptFiles) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$errors)
    if ($errors.Count) { throw "PowerShell parse failure in ${file}: $($errors.Message -join '; ')" }
}

if (@($manifest.detectedButExternallyOwned) -notcontains 'LGUG2Z.komorebi') {
    throw 'The desktop ownership boundary is missing Komorebi.'
}

[pscustomobject]@{
    Status = 'PASS'
    LockedPackages = @($manifest.packages).Count
    OptionalComponents = @($manifest.optional).Count
    ExternallyOwned = @($manifest.detectedButExternallyOwned).Count
    UnmanagedExcluded = @($manifest.detectedUnmanaged).Count
}
