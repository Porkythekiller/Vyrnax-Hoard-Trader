[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$SptFolder
)

$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$mods = Join-Path $SptFolder 'user\mods'
$log = Join-Path $mods 'VyrnaxRemade-cleaninstall.log'
New-Item -ItemType Directory -Path $mods -Force | Out-Null

function Write-CleanLog {
    param([string]$Message)
    $line = '[{0}] {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -LiteralPath $log -Value $line -Encoding UTF8
    Write-Host $Message
}

function Clean-InventoryItems {
    param(
        [object]$Inventory,
        [hashtable]$KeepTemplates,
        [string]$VyrnaxPrefix
    )

    if ($null -eq $Inventory -or $null -eq $Inventory.items) {
        return 0
    }

    $items = @($Inventory.items)
    $removeIds = @{}
    foreach ($item in $items) {
        $tpl = [string]$item._tpl
        if ($tpl.StartsWith($VyrnaxPrefix, [StringComparison]::OrdinalIgnoreCase) -and -not $KeepTemplates.ContainsKey($tpl)) {
            $removeIds[[string]$item._id] = $true
        }
    }

    $changed = $true
    while ($changed) {
        $changed = $false
        foreach ($item in $items) {
            $id = [string]$item._id
            $parent = [string]$item.parentId
            if (-not $removeIds.ContainsKey($id) -and $removeIds.ContainsKey($parent)) {
                $removeIds[$id] = $true
                $changed = $true
            }
        }
    }

    if ($removeIds.Count -eq 0) {
        return 0
    }

    $Inventory.items = @($items | Where-Object { -not $removeIds.ContainsKey([string]$PSItem._id) })
    return $removeIds.Count
}

function Clean-Profiles {
    $profiles = Join-Path $SptFolder 'user\profiles'
    if (-not (Test-Path -LiteralPath $profiles)) {
        Write-CleanLog "No profile folder found at: $profiles"
        return
    }

    $backupRoot = Join-Path $SptFolder "user\profile_BACKUPS_BY_CODEX\vyrnax-remade-v2-cleaninstall-$stamp"
    New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null

    $vyrnaxPrefix = '67a1b2c3d4e5f6789012'
    $keepTemplates = @{}
    @(
        '67a1b2c3d4e5f67890124001',
        '67a1b2c3d4e5f67890124002',
        '67a1b2c3d4e5f67890124003',
        '67a1b2c3d4e5f67890124004'
    ) | ForEach-Object { $keepTemplates[$_] = $true }

    Get-ChildItem -LiteralPath $profiles -File -Filter '*.json' | ForEach-Object {
        $profilePath = $_.FullName
        $backupPath = Join-Path $backupRoot $_.Name
        Copy-Item -LiteralPath $profilePath -Destination $backupPath -Force

        try {
            $profile = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
            $removed = 0
            $removed += Clean-InventoryItems -Inventory $profile.characters.pmc.Inventory -KeepTemplates $keepTemplates -VyrnaxPrefix $vyrnaxPrefix
            $removed += Clean-InventoryItems -Inventory $profile.characters.scav.Inventory -KeepTemplates $keepTemplates -VyrnaxPrefix $vyrnaxPrefix

            if ($removed -gt 0) {
                $profile | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $profilePath -Encoding UTF8
                Write-CleanLog "Cleaned $removed obsolete Vyrnax profile item(s): $profilePath"
            } else {
                Write-CleanLog "No obsolete Vyrnax profile items found: $profilePath"
            }
        } catch {
            Copy-Item -LiteralPath $backupPath -Destination $profilePath -Force
            Write-CleanLog "Profile cleanup skipped and restored after error for $profilePath : $($_.Exception.Message)"
        }
    }

    Write-CleanLog "Profile backups saved to: $backupRoot"
}

Write-CleanLog 'Starting Vyrnax Remade v2 profile cleanup.'
Clean-Profiles
Write-CleanLog 'Vyrnax Remade v2 profile cleanup complete.'
