[CmdletBinding()]
param(
    [switch]$ValidateOnly,
    [switch]$SkipDotfiles,
    [switch]$IncludeAudioBoost
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$cliArchiveUrl = 'https://github.com/reggieaalbios/personal-cli-bootstrap/archive/refs/heads/main.zip'
$dotfilesBootstrapUrl = 'https://raw.githubusercontent.com/reggieaalbios/personal-dotfiles/main/bootstrap-windows.ps1'
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("personal-machine-bootstrap-{0}" -f [guid]::NewGuid())

try {
    New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
    $cliArchive = Join-Path $tempRoot 'personal-cli-bootstrap.zip'
    Invoke-WebRequest -UseBasicParsing -Uri $cliArchiveUrl -OutFile $cliArchive
    Expand-Archive -LiteralPath $cliArchive -DestinationPath $tempRoot -Force

    $cliRoot = Get-ChildItem -LiteralPath $tempRoot -Directory -Filter 'personal-cli-bootstrap-*' | Select-Object -First 1
    if (-not $cliRoot) { throw 'The downloaded CLI archive has an unexpected layout.' }
    $cliInstaller = Join-Path $cliRoot.FullName 'install.ps1'
    $cliTest = Join-Path $cliRoot.FullName 'scripts\test-foundation.ps1'
    if (-not (Test-Path -LiteralPath $cliInstaller)) { throw 'The downloaded CLI archive has no install.ps1.' }

    if ($ValidateOnly) {
        & $cliTest | Out-Host
    }
    else {
        & $cliInstaller -IncludeAudioBoost:$IncludeAudioBoost
    }

    if (-not $SkipDotfiles) {
        $dotfilesBootstrap = Join-Path $tempRoot 'personal-dotfiles-bootstrap.ps1'
        Invoke-WebRequest -UseBasicParsing -Uri $dotfilesBootstrapUrl -OutFile $dotfilesBootstrap
        if ($ValidateOnly) {
            $dotfilesTestHome = Join-Path $tempRoot 'dotfiles-test-home'
            $dotfilesTestProfile = Join-Path $dotfilesTestHome 'Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1'
            & $dotfilesBootstrap -TargetHome $dotfilesTestHome -ProfilePaths $dotfilesTestProfile | Out-Host
        }
        else {
            & $dotfilesBootstrap
        }
    }

    if ($ValidateOnly) {
        Write-Host 'Remote CLI and dotfiles bootstrap validation passed.' -ForegroundColor Green
    }
    else {
        Write-Host 'Personal CLI tools and aliases are installed. Open a new terminal.' -ForegroundColor Green
    }
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
