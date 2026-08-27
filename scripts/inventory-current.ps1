[CmdletBinding()]
param()

$names = @(
    'git','gh','rg','fd','fzf','bat','delta','eza','lsd','jq','yq','aria2c','7z',
    'make','cmake','ninja','gcc','clang','node','npm','pnpm','yarn','bun','deno',
    'python','python3','pip','pipx','uv','go','rustc','cargo','dotnet','java','mvn',
    'gradle','ruby','gem','php','composer','docker','kubectl','helm','terraform',
    'age','sops','zoxide','oh-my-posh','starship','fastfetch','micro','tldr'
)

foreach ($name in $names) {
    $command = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) {
        [pscustomobject]@{
            Name = $name
            CommandType = [string]$command.CommandType
            Path = [string]$command.Path
            Version = [string]$command.Version
        }
    }
}

