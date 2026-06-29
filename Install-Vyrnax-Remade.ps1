[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Stop-Install {
    param([string]$Message, [int]$Code = 1)
    Write-Host ''
    Write-Host $Message -ForegroundColor Red
    exit $Code
}

function Resolve-SptFolder {
    param([string]$Selected)
    if ([string]::IsNullOrWhiteSpace($Selected)) {
        return $null
    }

    $path = [IO.Path]::GetFullPath($Selected).TrimEnd('\')
    if (Test-Path -LiteralPath (Join-Path $path 'SPT.Server.exe')) {
        return $path
    }
    if (Test-Path -LiteralPath (Join-Path $path 'SPT\SPT.Server.exe')) {
        return (Join-Path $path 'SPT')
    }
    return $null
}

function Find-SptFolder {
    $candidates = @(
        'C:\SPT\SPT',
        'C:\SPT2\SPT',
        'C:\SPT 2\SPT',
        'C:\SPT',
        'C:\SPT2',
        'C:\SPT 2',
        'C:\Games\SPT',
        (Join-Path $env:USERPROFILE 'Desktop\SPT'),
        (Join-Path $env:USERPROFILE 'Documents\SPT')
    )

    foreach ($candidate in $candidates) {
        $resolved = Resolve-SptFolder $candidate
        if ($resolved) {
            return $resolved
        }
    }

    return $null
}

function Resolve-ClientFolder {
    param([string]$SptFolder)
    $candidates = @()
    $parent = Split-Path -Parent $SptFolder
    if ($parent) {
        $candidates += $parent
    }
    $candidates += $SptFolder

    foreach ($candidate in $candidates) {
        if ((Test-Path -LiteralPath (Join-Path $candidate 'EscapeFromTarkov.exe')) -and
            (Test-Path -LiteralPath (Join-Path $candidate 'BepInEx')) -and
            (Test-Path -LiteralPath (Join-Path $candidate 'EscapeFromTarkov_Data'))) {
            return $candidate
        }
    }

    return $null
}

Write-Host ''
Write-Host 'Vyrnax Remade v2.0 - Hoardkeeper + Vault Installer' -ForegroundColor Cyan
Write-Host 'Target: SPT 4.0.13' -ForegroundColor Cyan
Write-Host ''

$payload = Join-Path $PSScriptRoot 'VyrnaxRemade'
if (-not (Test-Path -LiteralPath (Join-Path $payload 'VyrnaxTrader.dll'))) {
    Stop-Install 'The VyrnaxRemade payload folder is missing or incomplete. Extract the whole zip first.' 2
}

$spt = Find-SptFolder
if (-not $spt) {
    Stop-Install 'Could not find SPT.Server.exe. Move this installer near your SPT folder or install manually to user\mods\VyrnaxRemade.' 3
}

$client = Resolve-ClientFolder $spt
if (-not $client) {
    Stop-Install "Found SPT server folder but could not find the matching game/client folder for: $spt" 4
}

$runningNames = @(
    'SPT.Server',
    'SPT.Launcher',
    'EscapeFromTarkov',
    'Aki.Server',
    'Aki.Launcher'
)
$running = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $runningNames -contains $_.ProcessName
}
if ($running) {
    Write-Host 'Close SPT.Server, SPT Launcher, and EscapeFromTarkov before installing.' -ForegroundColor Yellow
    $running | Select-Object ProcessName,Id,Path | Format-Table -AutoSize
    Stop-Install 'Install stopped because SPT/Tarkov is currently running.' 5
}

$mods = Join-Path $spt 'user\mods'
$target = Join-Path $mods 'VyrnaxRemade'
$oldTarget = Join-Path $mods 'VyrnaxTrader'
$backupRoot = Join-Path $spt 'user\mods_DISABLED_BY_CODEX'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $mods 'VyrnaxRemade-install.log'
New-Item -ItemType Directory -Path $mods -Force | Out-Null
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null

function Write-InstallLog {
    param([string]$Message)
    Add-Content -LiteralPath $log -Value ('[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message) -Encoding UTF8
}

Write-InstallLog 'Starting Vyrnax Remade v2.0 install.'
Write-InstallLog "SPT folder: $spt"
Write-InstallLog "Client folder: $client"

foreach ($folder in @($target, $oldTarget)) {
    if (Test-Path -LiteralPath $folder) {
        $backup = Join-Path $backupRoot ((Split-Path -Leaf $folder) + ".backup-$stamp")
        Move-Item -LiteralPath $folder -Destination $backup -Force
        Write-Host "Backed up old mod folder to: $backup" -ForegroundColor Yellow
        Write-InstallLog "Backed up old mod folder to: $backup"
    }
}

$oldPlugin = Join-Path $client 'BepInEx\plugins\VyrnaxSecondChance'
if (Test-Path -LiteralPath $oldPlugin) {
    $pluginBackupRoot = Join-Path $client 'BepInEx\DISABLED_PLUGINS_BY_CODEX'
    New-Item -ItemType Directory -Path $pluginBackupRoot -Force | Out-Null
    $backup = Join-Path $pluginBackupRoot "VyrnaxSecondChance.backup-$stamp"
    Move-Item -LiteralPath $oldPlugin -Destination $backup -Force
    Write-Host "Removed old Second Chance plugin, backup: $backup" -ForegroundColor Yellow
    Write-InstallLog "Removed old Second Chance plugin, backup: $backup"
}

$oldConfig = Join-Path $client 'BepInEx\config\codex.vyrnax.secondchance.cfg'
if (Test-Path -LiteralPath $oldConfig) {
    Move-Item -LiteralPath $oldConfig -Destination "$oldConfig.disabled-by-vyrnax-remade-$stamp" -Force
    Write-Host 'Disabled old Second Chance config.' -ForegroundColor Yellow
    Write-InstallLog 'Disabled old Second Chance config.'
}

Copy-Item -LiteralPath $payload -Destination $target -Recurse
Write-Host "Installed Vyrnax Remade to: $target" -ForegroundColor Green
Write-InstallLog "Installed Vyrnax Remade to: $target"

$cleaner = Join-Path $PSScriptRoot 'Clean-Vyrnax-v2-OldItems.ps1'
if (Test-Path -LiteralPath $cleaner) {
    & $cleaner -SptFolder $spt
}

$refreshSource = Join-Path $target 'Refresh-Vyrnax.cmd'
if (Test-Path -LiteralPath $refreshSource) {
    Copy-Item -LiteralPath $refreshSource -Destination (Join-Path $spt 'Refresh-Vyrnax.cmd') -Force
}

Write-Host ''
Write-Host 'Vyrnax Remade v2.0 installed successfully.' -ForegroundColor Green
Write-Host "Install log: $log"
Write-Host 'Start SPT.Server and look for: Vyrnax Remade v2.0 loaded'
Write-Host 'Second Chance/revival plugin is not installed in v2.'
exit 0
