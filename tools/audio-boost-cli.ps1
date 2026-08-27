param(
    [ValidateRange(1, 300)]
    [double]$Percent = 150
)

$gainDb = 20 * [Math]::Log10($Percent / 100)
$configPath = Join-Path $env:USERPROFILE '.config\equalizerapo\boost.txt'
$line = 'Preamp: {0:+0.00;-0.00;0.00} dB' -f $gainDb
$parent = Split-Path -Parent $configPath
New-Item -ItemType Directory -Path $parent -Force | Out-Null
Set-Content -LiteralPath $configPath -Value $line -Encoding ascii
Write-Host ('Audio boost set to {0}% ({1:+0.00;-0.00;0.00} dB).' -f $Percent, $gainDb)

