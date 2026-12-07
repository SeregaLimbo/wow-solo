param(
    [Parameter(Mandatory = $true)]
    [string]$ClientFolder
)

$ErrorActionPreference = 'Stop'
$client = (Get-Item -LiteralPath $ClientFolder).FullName
if (!(Test-Path -LiteralPath (Join-Path $client 'Wow.exe') -PathType Leaf)) {
    throw 'ClientFolder must contain Wow.exe.'
}

$server = Join-Path $client 'AzerothCore-Solo'
if (Test-Path -LiteralPath $server) {
    throw "AzerothCore-Solo already exists in this client folder. Choose a fresh installation."
}

function Invoke-Git {
    & git @args
    if ($LASTEXITCODE) {
        throw "Git failed while preparing AzerothCore ($LASTEXITCODE)."
    }
}

function Get-PinnedSource([string]$Path, [string]$Url, [string]$Commit) {
    Invoke-Git init --quiet $Path
    Invoke-Git -C $Path remote add origin $Url
    Invoke-Git -C $Path fetch --quiet --depth 1 origin $Commit
    Invoke-Git -C $Path checkout --quiet --detach FETCH_HEAD
}

Get-PinnedSource $server 'https://github.com/azerothcore/azerothcore-wotlk.git' '0dd9c28f000f7867805ff616943212d27eb866ca'
Invoke-Git -C $server apply (Join-Path $PSScriptRoot 'server\manual-melee.patch')

$modules = Join-Path $server 'modules'
Get-PinnedSource (Join-Path $modules 'mod-autobalance') 'https://github.com/azerothcore/mod-autobalance.git' `
    '1d707cb61a0962ab01e4123681e2d3b66cc558a2'
Get-PinnedSource (Join-Path $modules 'mod-solo-lfg') 'https://github.com/azerothcore/mod-solo-lfg.git' `
    '3821fe1d108ade8d2b7ad6611e41154e05864c65'

foreach ($module in 'mod-solo-melee', 'mod-solo-god') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "server\modules\$module") -Destination $modules -Recurse
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'server\docker-compose.override.yml') -Destination $server

$moduleConfig = Join-Path $server 'env\dist\etc\modules'
New-Item -ItemType Directory -Path $moduleConfig -Force | Out-Null
@(
    '[worldserver]'
    'AutoBalance.Enable.Global = 1'
    'AutoBalance.LevelScaling = 0'
    'AutoBalance.RewardScaling.XP = 0'
) | Set-Content -LiteralPath (Join-Path $moduleConfig 'AutoBalance.conf') -Encoding Ascii
@(
    '[worldserver]'
    'SoloLFG.FixedXP = 0'
) | Set-Content -LiteralPath (Join-Path $moduleConfig 'SoloLfg.conf') -Encoding Ascii

@(
    ('DOCKER_DB_ROOT_PASSWORD=' + [Guid]::NewGuid().ToString('N'))
    'DOCKER_IMAGE_TAG=wow-solo-local'
    'SOLO_XP_QUEST=3'
    'SOLO_XP_KILL=1'
) | Set-Content -LiteralPath (Join-Path $server '.env') -Encoding Ascii

foreach ($file in 'Play WoW Solo.cmd', 'Back Up WoW Solo.cmd', 'Start WoW Solo Client.ps1') {
    $target = Join-Path $client $file
    if (!(Test-Path -LiteralPath $target)) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $target
    }
}
$addons = Join-Path $client 'Interface\AddOns'
New-Item -ItemType Directory -Path $addons -Force | Out-Null
foreach ($addon in 'WoWSoloMelee', 'WoWSoloGod') {
    if (!(Test-Path -LiteralPath (Join-Path $addons $addon))) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot "Interface\AddOns\$addon") -Destination $addons -Recurse
    }
}
Write-Output "Server sources prepared in $server"
