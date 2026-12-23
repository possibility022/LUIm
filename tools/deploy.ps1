# Installs the working tree in the game: backs up the WTF folder of each client in tools\local.psd1, then replaces its
# Interface\AddOns\LUIm. Nothing else in the game folder is changed.
# Usage: .\tools\deploy.ps1            (add -WhatIf to only see what would happen)
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$config = Read-LocalConfig 'ClientPaths', 'BackupPath', 'SevenZip'

# --- Check everything before anything is changed ---
if (-not (Test-Path -LiteralPath $config.SevenZip)) { throw "7-Zip not found: $($config.SevenZip)" }
$files = Get-AddonFiles
foreach ($client in $config.ClientPaths) {
    $addOns = Join-Path $client 'Interface\AddOns'
    if (-not (Test-Path -LiteralPath $addOns -PathType Container)) { throw "AddOns folder not found: $addOns" }
    Assert-NoLinks (Join-Path $addOns $addonName)
    foreach ($needed in @(Get-RequiredAddons)) {
        if (-not (Test-Path -LiteralPath (Join-Path $addOns "$needed/$needed.toc"))) {
            throw "$addonName needs the addon $needed, which is not in $addOns. Without it the game would not load $addonName. Nothing was changed."
        }
    }
}

# --- Back up ---
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($client in $config.ClientPaths) {
    if (-not (Test-Path -LiteralPath (Join-Path $client 'WTF'))) { continue }
    $archive = Join-Path $config.BackupPath "WTF-$((Split-Path $client -Leaf).Trim('_'))-$stamp.7z"
    if (-not $PSCmdlet.ShouldProcess($archive, "Back up $client\WTF")) { continue }
    [System.IO.Directory]::CreateDirectory($config.BackupPath) | Out-Null
    Push-Location -LiteralPath $client
    try {
        & $config.SevenZip a -t7z -mx=3 -bso0 -bsp0 $archive 'WTF'
        if ($LASTEXITCODE -ne 0) { throw "7-Zip failed (exit $LASTEXITCODE), nothing was copied." }
    } finally { Pop-Location }
    Write-Host "Backup: $archive"
}

# --- Replace the addon ---
foreach ($client in $config.ClientPaths) {
    $target = Join-Path $client "Interface\AddOns\$addonName"
    if (-not $PSCmdlet.ShouldProcess($target, "Replace with $($files.Count) files")) { continue }
    # Without the old files, so that removed or renamed ones do not linger.
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    Copy-Addon $files $target
    Write-Host "Copied $($files.Count) files to $target"
}
if (Get-Process -Name 'Wow', 'WowT', 'WowB' -ErrorAction SilentlyContinue) {
    Write-Host 'WoW is running: use /reload, or restart the game if files were added or the .toc changed.'
}
