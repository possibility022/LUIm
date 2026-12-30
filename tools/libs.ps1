# Fills libs/ (ignored by git) with the libraries the addon needs: from the folder LibsSource of tools/local.psd1 if they are there,
# otherwise from the addresses in .pkgmeta, which needs Subversion (svn) and git. Releases get them from the packager instead.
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

# Address and tag of a library in .pkgmeta.
function Get-LibraryEntry([string]$Library) {
    $pkgmeta = [System.IO.File]::ReadAllText((Join-Path $repo '.pkgmeta')) -replace "`r", ''
    $entry = [regex]::Match($pkgmeta, "(?m)^  libs/$([regex]::Escape($Library)):\n((?:    .*\n)+)").Groups[1].Value
    $url = [regex]::Match($entry, '(?m)^    url: *(\S+)').Groups[1].Value
    $tag = [regex]::Match($entry, '(?m)^    tag: *(\S+)').Groups[1].Value
    $commit = [regex]::Match($entry, '(?m)^    commit: *(\S+)').Groups[1].Value
    return @{ Url = $url; Tag = $tag; Commit = $commit }
}

# The address the packager would use for a library: it moves the old svn:// ones to https, and "latest" is the newest tag.
function Get-SvnUrl([string]$Library, [string]$Url, [string]$Tag) {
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
$needsSvn = -not $source -or @($libraries | Where-Object { $_ -ne 'oUF' -and $_ -ne 'LibActionButton-1.0' -and -not (Test-Path -LiteralPath (Join-Path $source $_)) })
if ($needsSvn -and -not (Get-Command svn -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'Install Subversion (svn), or set LibsSource in tools/local.psd1.'
}
$staging = Join-Path ([System.IO.Path]::GetTempPath()) "luim-libs-$([guid]::NewGuid().ToString('N'))"
[System.IO.Directory]::CreateDirectory($staging) | Out-Null
try {
    foreach ($library in $libraries) {
        $entry = Get-LibraryEntry $library
        $staged = Join-Path $staging $library
        if ($source -and (Test-Path -LiteralPath (Join-Path $source $library) -PathType Container)) {
            $from = Join-Path $source $library
            Copy-Item -LiteralPath $from -Destination $staged -Recurse
        } elseif ($entry.Url -like '*.git') {
            $from = "$($entry.Url) $($entry.Tag)$($entry.Commit)"
            if ($entry.Commit) {
                & git -c advice.detachedHead=false clone --quiet $entry.Url $staged
                if ($LASTEXITCODE -eq 0) { & git -C $staged -c advice.detachedHead=false checkout --quiet $entry.Commit }
            } else {
                & git -c advice.detachedHead=false clone --quiet --depth 1 --branch $entry.Tag $entry.Url $staged
            }
            if ($LASTEXITCODE -ne 0) { throw "git clone of $from failed" }
            Remove-Item -LiteralPath (Join-Path $staged '.git') -Recurse -Force
        } else {
            $from = Get-SvnUrl $library $entry.Url $entry.Tag
            Invoke-Svn 'export', '--quiet', $from, $staged | Out-Null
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
