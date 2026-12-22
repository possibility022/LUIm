# Fills libs\ (ignored by git) with the libraries the addon needs, from the folder LibsSource of tools\local.psd1.
# Releases get them from the packager instead, see .pkgmeta.
# Usage: .\tools\libs.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$source = (Read-LocalConfig 'LibsSource').LibsSource

foreach ($library in $libraries) {
    if (-not (Test-Path -LiteralPath (Join-Path $source $library) -PathType Container)) { throw "$library not found in $source" }
}
$target = Join-Path $repo 'libs'
[System.IO.Directory]::CreateDirectory($target) | Out-Null
foreach ($library in $libraries) {
    $folder = Join-Path $target $library
    Assert-NoLinks $folder
    if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
    Copy-Item -LiteralPath (Join-Path $source $library) -Destination $folder -Recurse
    Write-Host "libs\$library"
}
