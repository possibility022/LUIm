# Renders the addon from the working tree with wow-ui-sim, without the game. Paths come from tools\local.psd1.
# Usage: .\tools\preview.ps1                        screenshot to SimRoot\shots
#        .\tools\preview.ps1 -OutFile x.png -Width 2560 -Height 1440
#        .\tools\preview.ps1 -ExecLua 'SlashCmdList.LUIM("")' (or -ExecLua '@C:\path\file.lua')
#        .\tools\preview.ps1 -Errors                list unique Lua errors instead of a screenshot
[CmdletBinding()]
param(
    [string]$OutFile,
    [int]$Width = 1920,
    [int]$Height = 1080,
    [string]$ExecLua,
    [switch]$Errors,
    [int]$TimeoutSec = 180
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$config = Read-LocalConfig 'SimRoot', 'SimApp', 'WowInstall'
$simRoot = $config.SimRoot
$appDir = Join-Path $simRoot $config.SimApp
$sim = Join-Path $appDir 'wow-sim.exe'
$shots = Join-Path $simRoot 'shots'
$logs = Join-Path $simRoot 'logs'
$sessionWtf = Join-Path $simRoot 'wtf-luim'
# This is the only folder that gets wiped. Its name is fixed, so that a wrong path in local.psd1 cannot lead to another one.
$addons = Join-Path $simRoot 'addons-luim'

if (-not (Test-Path -LiteralPath $sim)) { throw "Simulator not found: $sim" }

# --- Assemble the addons folder ---
$files = Get-AddonFiles
if (Test-Path -LiteralPath $addons) {
    Assert-NoLinks $addons
    $foreign = @(Get-ChildItem -LiteralPath $addons -Force | Where-Object { $_.Name -ne $addonName })
    if ($foreign) { throw "Refusing to wipe ${addons}: it has something in it that is not from this script: $($foreign[0].Name)" }
    Remove-Item -LiteralPath $addons -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $addons, $logs, $shots, $sessionWtf | Out-Null
Copy-Addon $files (Join-Path $addons $addonName)

# --- Run ---
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
if (-not $OutFile) {
    $OutFile = if ($Errors) { Join-Path $shots "luim-errors-$stamp.json" } else { Join-Path $shots "luim-$stamp.png" }
}
$OutFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutFile)
[System.IO.Directory]::CreateDirectory((Split-Path $OutFile -Parent)) | Out-Null
$stdout = Join-Path $logs "luim-$stamp.out.log"
$stderr = Join-Path $logs "luim-$stamp.err.log"

# Never add --window-size: it is GUI only and pops a modal error dialog.
$simArgs = @('--addons-path', $addons, '--session-wtf-path', $sessionWtf,
    '--no-saved-vars', '--allow-ui-version-mismatch', '--delay', '3000')
if ($ExecLua) {
    # Passed as @file so that quotes and line breaks survive the command line.
    if ($ExecLua.StartsWith('@')) {
        $luaFile = (Resolve-Path -LiteralPath $ExecLua.Substring(1)).ProviderPath
    } else {
        $luaFile = Join-Path $logs "luim-$stamp.exec.lua"
        [System.IO.File]::WriteAllText($luaFile, $ExecLua) # no BOM
    }
    $simArgs += '--exec-lua', "@$luaFile"
}
if ($Errors) {
    $simArgs += 'lua-errors'
} else {
    $simArgs += 'screenshot', '--width', $Width, '--height', $Height, '--png', '-o', $OutFile
}
$argLine = ($simArgs | ForEach-Object { if ("$_" -match '\s') { "`"$_`"" } else { "$_" } }) -join ' '

$started = Get-Date
$oldInstall = $env:WOW_INSTALL_PATH
$oldSound = $env:WOW_SIM_NO_SOUND
$process = $null
try {
    $env:WOW_INSTALL_PATH = $config.WowInstall
    $env:WOW_SIM_NO_SOUND = '1'
    $process = Start-Process -FilePath $sim -ArgumentList $argLine -WorkingDirectory $appDir -PassThru -NoNewWindow `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle # without this PowerShell 5.1 loses the exit code
    if (-not $process.WaitForExit($TimeoutSec * 1000)) {
        Write-Host "Timeout after $TimeoutSec s. Logs: $stdout , $stderr"
        exit 1
    }
    $exitCode = $process.ExitCode
} finally {
    if ($process -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $env:WOW_INSTALL_PATH = $oldInstall
    $env:WOW_SIM_NO_SOUND = $oldSound
}

Write-Host "Logs: $stdout , $stderr"

if ($Errors) {
    $text = [System.IO.File]::ReadAllText($stdout)
    $json = [regex]::Match($text, '(?ms)^\[(\]|\r?\n.*^\])')
    if (-not $json.Success) {
        Write-Host "No error list in the simulator output (exit $exitCode)."
        exit 1
    }
    [System.IO.File]::WriteAllText($OutFile, $json.Value)
    $parsed = ConvertFrom-Json $json.Value
    $list = @($parsed | Where-Object { $_ })
    # The simulator does not have all of the client: Blizzard's own files fail in it too. Only the first group is about LUIm.
    $own = @($list | Where-Object { "$($_.message)$($_.stack)" -match "$addonName[\\/]" })
    $other = @($list | Where-Object { $own -notcontains $_ })
    Write-Host "Unique Lua errors that name ${addonName}: $($own.Count)"
    foreach ($item in $own) { Write-Host ("{0,4}x {1}" -f $item.count, ($item.message -split "`n")[0]) }
    Write-Host "Unique Lua errors elsewhere: $($other.Count)"
    foreach ($item in $other) { Write-Host ("{0,4}x {1}" -f $item.count, ($item.message -split "`n")[0]) }
    Write-Host "Output: $OutFile"
    exit $exitCode
}

$png = Get-Item -LiteralPath $OutFile -ErrorAction SilentlyContinue
if (-not $png -or $png.Length -eq 0 -or $png.LastWriteTime -lt $started.AddSeconds(-2)) {
    Write-Host "No screenshot was produced (exit $exitCode). Check the logs."
    exit 1
}
Write-Host "Output: $OutFile"
exit $exitCode
