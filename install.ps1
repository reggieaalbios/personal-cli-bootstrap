[CmdletBinding()]
param(
    [switch]$IncludeAudioBoost,
    [switch]$SkipRustToolchain,
    [string]$RepositoryRoot = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

if ([Environment]::OSVersion.Platform -ne 'Win32NT') {
    throw 'This entrypoint supports Windows only.'
}

$manifestPath = Join-Path $RepositoryRoot 'manifests\windows.lock.json'
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw "Manifest not found: $manifestPath"
}

$winget = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $winget) {
    throw 'WinGet is required. Install or update Microsoft App Installer, then retry.'
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$stateRoot = Join-Path $env:LOCALAPPDATA 'PersonalCliBootstrap'
$logRoot = Join-Path $stateRoot 'logs'
New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
$logPath = Join-Path $logRoot ("install-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Transcript -LiteralPath $logPath | Out-Null

function Test-CliProbe {
    param([Parameter(Mandatory)][string]$Name)

    $command = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $command) { return $false }
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $command.Source --version *> $null
        return $LASTEXITCODE -eq 0
    }
    catch {
        return $false
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
}

try {
    $packageResults = [System.Collections.Generic.List[object]]::new()
    foreach ($package in $manifest.packages) {
        & $winget.Source list --id $package.id --exact --source winget --accept-source-agreements --disable-interactivity *> $null
        $registered = $LASTEXITCODE -eq 0
        $functional = $true
        if ($package.probe) {
            $functional = Test-CliProbe -Name $package.probe
        }

        if ($registered -and $functional) {
            Write-Host "Skipping $($package.id): already installed." -ForegroundColor DarkGray
            $packageResults.Add([pscustomobject]@{ id=$package.id; version=$package.version; action='skipped-existing' })
            continue
        }

        $action = if ($registered) { 'repaired-broken-registration' } else { 'installed' }
        Write-Host "$action $($package.id) $($package.version)..." -ForegroundColor Cyan
        $arguments = @('install','--id',$package.id,'--version',$package.version,'--exact','--source','winget','--accept-package-agreements','--accept-source-agreements','--disable-interactivity')
        if ($registered) { $arguments += '--force' }
        & $winget.Source @arguments
        if ($LASTEXITCODE -ne 0) {
            throw "WinGet failed for $($package.id) with exit code $LASTEXITCODE."
        }
        $packageResults.Add([pscustomobject]@{ id=$package.id; version=$package.version; action=$action })
    }

    $pathCandidates = @(
        "$env:ProgramFiles\Git\cmd",
        "$env:ProgramFiles\GitHub CLI",
        "$env:ProgramFiles\nodejs",
        "$env:ProgramFiles\LLVM\bin",
        "$env:USERPROFILE\.cargo\bin",
        "$env:APPDATA\npm"
    ) | Where-Object { Test-Path -LiteralPath $_ }
    $env:Path = (($pathCandidates + ($env:Path -split ';')) | Select-Object -Unique) -join ';'

    $npm = Get-Command npm.cmd -ErrorAction SilentlyContinue
    if (-not $npm) { throw 'npm was not discoverable after installing Node.js.' }
    if (Get-Command pnpm.cmd -ErrorAction SilentlyContinue) {
        Write-Host 'Skipping pnpm: already installed.' -ForegroundColor DarkGray
        $pnpmAction = 'skipped-existing'
    }
    else {
        & $npm.Source install --global "pnpm@$($manifest.postInstall.pnpm)"
        if ($LASTEXITCODE -ne 0) { throw "pnpm installation failed with exit code $LASTEXITCODE." }
        $pnpmAction = 'installed'
    }

    if (-not $SkipRustToolchain) {
        $rustup = Get-Command rustup.exe -ErrorAction SilentlyContinue
        if (-not $rustup) { throw 'rustup was not discoverable after installation.' }
        $installedToolchains = @(& $rustup.Source toolchain list)
        if ($installedToolchains -match "^$([regex]::Escape($manifest.postInstall.rustToolchain))-") {
            Write-Host "Skipping Rust $($manifest.postInstall.rustToolchain): already installed." -ForegroundColor DarkGray
            $rustAction = 'skipped-existing'
        }
        else {
            & $rustup.Source toolchain install $manifest.postInstall.rustToolchain --profile $manifest.postInstall.rustProfile
            if ($LASTEXITCODE -ne 0) { throw "Rust toolchain installation failed with exit code $LASTEXITCODE." }
            & $rustup.Source default $manifest.postInstall.rustToolchain
            if ($LASTEXITCODE -ne 0) { throw "Rust default selection failed with exit code $LASTEXITCODE." }
            $rustAction = 'installed'
        }
    }

    if ($IncludeAudioBoost) {
        $equalizerConfigurator = Join-Path $env:ProgramFiles 'EqualizerAPO\Configurator.exe'
        if (-not (Test-Path -LiteralPath $equalizerConfigurator)) {
            throw 'The optional audio-boost command requires an existing, configured Equalizer APO installation.'
        }

        $binRoot = Join-Path $env:USERPROFILE 'bin'
        New-Item -ItemType Directory -Path $binRoot -Force | Out-Null
        $audioTarget = Join-Path $binRoot 'audio-boost.cmd'
        if (Test-Path -LiteralPath $audioTarget) {
            Write-Host 'Skipping audio-boost: already installed.' -ForegroundColor DarkGray
        }
        else {
            Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'tools\audio-boost-cli.ps1') -Destination $binRoot
            Copy-Item -LiteralPath (Join-Path $RepositoryRoot 'tools\audio-boost.cmd') -Destination $binRoot
        }
        Write-Warning 'Confirm Equalizer APO is attached to the intended playback device before using audio-boost.'
    }

    $state = [ordered]@{
        schemaVersion = 1
        installedAt = (Get-Date).ToString('o')
        manifest = $manifestPath
        includeAudioBoost = [bool]$IncludeAudioBoost
        packages = @($packageResults)
        pnpm = $pnpmAction
        rustToolchain = if ($SkipRustToolchain) { 'skipped-by-option' } else { $rustAction }
        log = $logPath
    }
    $state | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $stateRoot 'install-state.json') -Encoding UTF8

    Write-Host 'Bootstrap installation completed. Open a new terminal, then run scripts\doctor.ps1.' -ForegroundColor Green
}
finally {
    Stop-Transcript | Out-Null
}
