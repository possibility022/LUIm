# Renders the addon from the working tree with wow-ui-sim, without the game. On Linux: pwsh tools/preview.ps1
# With SimRoot in tools/local.psd1 it runs the simulator installed there, on the data of the game. Otherwise it runs it in Docker
# (tools/sim/Dockerfile, built at the first use): both clients, but without the textures and fonts of the game.
# Usage: .\tools\preview.ps1                        screenshot to the folder shots
#        .\tools\preview.ps1 -Client forever        the other client (Docker only; default: retail)
#        .\tools\preview.ps1 -OutFile x.png -Width 2560 -Height 1440
#        .\tools\preview.ps1 -ExecLua 'SlashCmdList.LUIM("")' (or -ExecLua '@C:\path\file.lua')
#        .\tools\preview.ps1 -Class rogue           play another class
#        .\tools\preview.ps1 -Installer             with the installer, which is closed otherwise
#        .\tools\preview.ps1 -Errors                list unique Lua errors instead of a screenshot
[CmdletBinding()]
param(
    [ValidateSet('retail', 'forever')][string]$Client,
    [string]$OutFile,
    [int]$Width = 1920,
    [int]$Height = 1080,
    [string]$ExecLua,
    [string]$Class,
    [switch]$Errors,
    [switch]$Installer,
    [int]$TimeoutSec = 180
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$simVersion = '0.1.42' # release of github.com/Osso/wow-ui-sim for the Docker image
$docker = -not (Read-LocalConfig).SimRoot
if ($docker) {
    if (-not (Get-Command docker -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'Install Docker, or set SimRoot, SimApp and WowInstall in tools/local.psd1.'
    }
    if (-not $Client) { $Client = 'retail' }
    $simRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData', 'Create')) 'luim-sim'
    $image = "luim-sim:$simVersion"
} else {
    if ($Client) { throw '-Client works with Docker only. The installed simulator is made for one client, see SimApp.' }
    $config = Read-LocalConfig 'SimRoot', 'SimApp', 'WowInstall'
    $simRoot = $config.SimRoot
    $appDir = Join-Path $simRoot $config.SimApp
    $sim = Join-Path $appDir 'wow-sim.exe'
    if (-not (Test-Path -LiteralPath $sim)) { throw "Simulator not found: $sim" }
}
$shots = Join-Path $simRoot 'shots'
$logs = Join-Path $simRoot 'logs'
$sessionWtf = Join-Path $simRoot 'wtf-luim'
# This is the only folder that gets wiped. Its name is fixed, so that a wrong path in local.psd1 cannot lead to another one.
$addons = Join-Path $simRoot 'addons-luim'

if ($docker -and -not (& docker image ls --quiet $image)) {
    Write-Host "Building the image $image. This takes a few minutes, once."
    & docker build --tag $image --build-arg "SIM_VERSION=$simVersion" (Join-Path $PSScriptRoot 'sim') | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'docker build failed' }
}

# --- Assemble the addons folder ---
$files = Get-AddonFiles
$required = @(Get-RequiredAddons)
if (Test-Path -LiteralPath $addons) {
    Assert-NoLinks $addons
    $foreign = @(Get-ChildItem -LiteralPath $addons -Force | Where-Object { $_.Name -ne $addonName -and $required -notcontains $_.Name })
    if ($foreign) { throw "Refusing to wipe ${addons}: it has something in it that is not from this script: $($foreign[0].Name)" }
    Remove-Item -LiteralPath $addons -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $addons, $logs, $shots, $sessionWtf | Out-Null
Copy-Addon $files (Join-Path $addons $addonName)
# Required addons are only there by name: an empty one is enough to load, and what it would bring has a substitute in core/media.lua.
foreach ($name in $required) {
    New-Item -ItemType Directory -Force -Path (Join-Path $addons $name) | Out-Null
    $interface = Select-String -LiteralPath (Join-Path $repo "$addonName.toc") -Pattern '^## Interface:'
    [System.IO.File]::WriteAllText((Join-Path $addons "$name/$name.toc"), "$($interface.Line)`n## Title: $name (stand-in)`n")
}

# --- Run ---
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
if ($Client) { $stamp = "$Client-$stamp" }
if (-not $OutFile) {
    $OutFile = if ($Errors) { Join-Path $shots "luim-errors-$stamp.json" } else { Join-Path $shots "luim-$stamp.png" }
}
$OutFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutFile)
[System.IO.Directory]::CreateDirectory((Split-Path $OutFile -Parent)) | Out-Null
$stdout = Join-Path $logs "luim-$stamp.out.log"
$stderr = Join-Path $logs "luim-$stamp.err.log"

# The simulator writes here; in the container only simRoot exists, as /sim.
$png = Join-Path $shots "luim-$stamp.tmp.png"
function ConvertTo-SimPath([string]$Path) {
    if ($docker) { return '/sim' + $Path.Substring($simRoot.Length).Replace('\', '/') }
    return $Path
}

# Never add --window-size: it is GUI only and pops a modal error dialog.
$simArgs = @('--addons-path', (ConvertTo-SimPath $addons), '--session-wtf-path', (ConvertTo-SimPath $sessionWtf),
    '--no-saved-vars', '--allow-ui-version-mismatch', '--delay', '3000')
if ($Class) { $simArgs += '--class', $Class }
# There are no saved settings, so the installer opens and would cover everything.
$close = 'if LUIm.Installer.window then LUIm.Installer.window.frame:Hide() end '
if (-not $ExecLua -and -not $Installer) { $ExecLua = $close }
elseif (-not $Installer -and $ExecLua.StartsWith('@')) { $ExecLua = $close + [System.IO.File]::ReadAllText($ExecLua.Substring(1)) }
elseif (-not $Installer) { $ExecLua = $close + $ExecLua }
if ($ExecLua) {
    # Passed as @file so that quotes and line breaks survive the command line.
    $luaFile = Join-Path $logs "luim-$stamp.exec.lua"
    if ($ExecLua.StartsWith('@')) {
        Copy-Item -LiteralPath $ExecLua.Substring(1) -Destination $luaFile
    } else {
        [System.IO.File]::WriteAllText($luaFile, $ExecLua) # no BOM
    }
    $simArgs += '--exec-lua', "@$(ConvertTo-SimPath $luaFile)"
}
if ($Errors) {
    $simArgs += 'lua-errors'
} else {
    $simArgs += 'screenshot', '--width', $Width, '--height', $Height, '--png', '-o', (ConvertTo-SimPath $png)
}
if ($docker) {
    $container = "luim-sim-$stamp"
    $dockerArgs = @('run', '--rm', '--init', '--name', $container, '--network', 'none', '--volume', "${simRoot}:/sim",
        '--env', 'WOW_SIM_LOAD_OUT_OF_DATE_ADDONS')
    # On Linux the files would belong to root otherwise.
    if ([System.IO.Path]::DirectorySeparatorChar -eq '/') { $dockerArgs += '--user', "$(& id -u):$(& id -g)" }
    $simArgs = $dockerArgs + $image + "/opt/$Client/wow-sim" + $simArgs
    $sim = 'docker'
    $appDir = $simRoot
}
$argLine = ($simArgs | ForEach-Object { if ("$_" -match '\s') { "`"$_`"" } else { "$_" } }) -join ' '

$oldInstall = $env:WOW_INSTALL_PATH
$oldSound = $env:WOW_SIM_NO_SOUND
$oldOutOfDate = $env:WOW_SIM_LOAD_OUT_OF_DATE_ADDONS
$process = $null
try {
    if (-not $docker) { $env:WOW_INSTALL_PATH = $config.WowInstall }
    $env:WOW_SIM_NO_SOUND = '1'
    # The simulator can be a patch behind the .toc. Like the game it would leave the addon out then.
    $env:WOW_SIM_LOAD_OUT_OF_DATE_ADDONS = '1'
    $process = Start-Process -FilePath $sim -ArgumentList $argLine -WorkingDirectory $appDir -PassThru -NoNewWindow `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle # without this PowerShell 5.1 loses the exit code
    if (-not $process.WaitForExit($TimeoutSec * 1000)) {
        if ($docker) { & docker kill $container | Out-Null }
        Write-Host "Timeout after $TimeoutSec s. Logs: $stdout , $stderr"
        exit 1
    }
    $exitCode = $process.ExitCode
} finally {
    if ($process -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $env:WOW_INSTALL_PATH = $oldInstall
    $env:WOW_SIM_NO_SOUND = $oldSound
    $env:WOW_SIM_LOAD_OUT_OF_DATE_ADDONS = $oldOutOfDate
}

Write-Host "Logs: $stdout , $stderr"

# Without the addon there are no errors and a fine screenshot, so make sure that it was there: the simulator lists the loading time
# of every addon. An installed simulator may be another version that does not, so there it is only a warning.
if (-not (Select-String -LiteralPath $stdout, $stderr -Pattern "^\s+[\d.]+m?s\s+$addonName \(" -Quiet)) {
    Write-Host "${addonName} does not seem to have been loaded, see the logs."
    if ($docker) { exit 1 }
}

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

$result = Get-Item -LiteralPath $png -ErrorAction SilentlyContinue
if (-not $result -or $result.Length -eq 0) {
    Write-Host "No screenshot was produced (exit $exitCode). Check the logs."
    exit 1
}
Move-Item -LiteralPath $png -Destination $OutFile -Force
Write-Host "Output: $OutFile"
exit $exitCode
