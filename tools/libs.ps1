# Fills libs/ (ignored by git) with the libraries the addon needs: from the folder LibsSource of tools/local.psd1 if it is set,
# otherwise from the addresses in .pkgmeta, which needs Subversion (svn). Releases get them from the packager instead.
# Usage: .\tools\libs.ps1            on Linux: pwsh tools/libs.ps1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$source = (Read-LocalConfig).LibsSource
$target = Join-Path $repo 'libs'

function Invoke-Svn([string[]]$Arguments) {
    $output = & svn --non-interactive @Arguments
    if ($LASTEXITCODE -ne 0) { throw "svn $($Arguments -join ' ') failed" }
    return $output
}

# The address the packager would use for a library: it moves the old svn:// ones to https, and "latest" is the newest tag.
function Get-LibraryUrl([string]$Library) {
    $pkgmeta = [System.IO.File]::ReadAllText((Join-Path $repo '.pkgmeta')) -replace "`r", ''
    $entry = [regex]::Match($pkgmeta, "(?m)^  libs/$([regex]::Escape($Library)):\n((?:    .*\n)+)").Groups[1].Value
    $url = [regex]::Match($entry, '(?m)^    url: *(\S+)').Groups[1].Value
    $tag = [regex]::Match($entry, '(?m)^    tag: *(\S+)').Groups[1].Value
    $parts = [regex]::Match($url, '^svn://svn\.(wowace|curseforge)\.com/wow/([^/]+)/mainline/trunk(/.+)?$')
    if (-not $parts.Success) { throw "No address for libs/$Library that this script understands in .pkgmeta" }
    $root = "https://repos.$($parts.Groups[1].Value).com/wow/$($parts.Groups[2].Value)"
    if (-not $tag) { return "$root/trunk$($parts.Groups[3].Value)" }
    if ($tag -eq 'latest') {
        $log = (Invoke-Svn 'log', '--verbose', '--limit', '1', "$root/tags") -join "`n"
        $tag = [regex]::Match($log, '(?m)^   A /tags/([^/\s]+)').Groups[1].Value
        if (-not $tag) { throw "No tag found in $root/tags" }
    }
    return "$root/tags/$tag$($parts.Groups[3].Value)"
}

# --- Get everything into a new folder first, so that a failure leaves libs/ as it was ---
if (-not $source -and -not (Get-Command svn -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'Install Subversion (svn), or set LibsSource in tools/local.psd1.'
}
$staging = Join-Path ([System.IO.Path]::GetTempPath()) "luim-libs-$([guid]::NewGuid().ToString('N'))"
[System.IO.Directory]::CreateDirectory($staging) | Out-Null
try {
    foreach ($library in $libraries) {
        $from = if ($source) { Join-Path $source $library } else { Get-LibraryUrl $library }
        if ($source) {
            if (-not (Test-Path -LiteralPath $from -PathType Container)) { throw "$library not found in $source" }
            Copy-Item -LiteralPath $from -Destination (Join-Path $staging $library) -Recurse
        } else {
            Invoke-Svn 'export', '--quiet', $from, (Join-Path $staging $library) | Out-Null
        }
        Write-Host "libs/$library  <-  $from"
    }
    [System.IO.Directory]::CreateDirectory($target) | Out-Null
    foreach ($library in $libraries) {
        $folder = Join-Path $target $library
        Assert-NoLinks $folder
        if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
        Copy-Item -LiteralPath (Join-Path $staging $library) -Destination $folder -Recurse
    }
} finally {
    Remove-Item -LiteralPath $staging -Recurse -Force
}
