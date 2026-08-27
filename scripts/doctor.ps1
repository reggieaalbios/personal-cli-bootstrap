[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$manifestPath = Join-Path $RepositoryRoot 'manifests\windows.lock.json'
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw "Manifest not found: $manifestPath"
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$commands = @(
    @{ Name='git'; Args=@('--version') },
    @{ Name='gh'; Args=@('--version') },
    @{ Name='rg'; Args=@('--version') },
    @{ Name='fzf'; Args=@('--version') },
    @{ Name='eza'; Args=@('--version') },
    @{ Name='fastfetch'; Args=@('--version') },
    @{ Name='micro'; Args=@('--version') },
    @{ Name='tldr'; Args=@('--version') },
    @{ Name='node'; Args=@('--version') },
    @{ Name='npm.cmd'; DisplayName='npm'; Args=@('--version') },
    @{ Name='pnpm.cmd'; DisplayName='pnpm'; Args=@('--version') },
    @{ Name='python'; Args=@('--version') },
    @{ Name='rustup'; Args=@('--version') },
    @{ Name='rustc'; Args=@('--version') },
    @{ Name='cargo'; Args=@('--version') },
    @{ Name='clang'; Args=@('--version') }
)

$results = foreach ($probe in $commands) {
    $command = Get-Command $probe.Name -ErrorAction SilentlyContinue | Select-Object -First 1
    $works = $false
    $version = $null
    if ($command) {
        $previousPreference = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $output = & $command.Source @($probe.Args) 2>&1
            $works = $LASTEXITCODE -eq 0
            $version = [string]($output | Select-Object -First 1)
        }
        catch {
            $version = $_.Exception.Message
        }
        finally {
            $ErrorActionPreference = $previousPreference
        }
    }
    [pscustomobject]@{
        Name = if ($probe.DisplayName) { $probe.DisplayName } else { $probe.Name }
        Found = $works
        Path = if ($command) { $command.Path } else { $null }
        Version = $version
    }
}

$results | Format-Table -AutoSize
$missing = @($results | Where-Object { -not $_.Found })
[pscustomobject]@{
    ManifestPackages = @($manifest.packages).Count
    MissingCommands = $missing.Name -join ', '
    Status = if ($missing.Count -eq 0) { 'PASS' } else { 'DEGRADED' }
}
