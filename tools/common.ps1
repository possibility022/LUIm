# Shared by the scripts in tools\, which load it with: . (Join-Path $PSScriptRoot 'common.ps1')

$addonName = 'LUIm'
$libraries = 'LibStub', 'CallbackHandler-1.0', 'AceDB-3.0', 'LibSharedMedia-3.0'
$repo = Split-Path $PSScriptRoot -Parent

# The settings of local.psd1. Names the ones that are missing.
function Read-LocalConfig([string[]]$Needed) {
    $path = Join-Path $PSScriptRoot 'local.psd1'
    if (-not (Test-Path -LiteralPath $path)) { throw 'tools\local.psd1 is missing. Copy tools\local.example.psd1 and fill in the paths.' }
    $config = Import-PowerShellDataFile -LiteralPath $path
    $missing = @($Needed | Where-Object { -not $config[$_] })
    if ($missing) { throw "tools\local.psd1 has no value for: $($missing -join ', ')" }
    return $config
}

# What belongs into the addon folder, as paths relative to the repository: tracked and new files without those for developers,
# and the libraries. Keep the exclusions in step with the ignore list of .pkgmeta.
function Get-AddonFiles {
    $files = & git -C $repo -c core.quotepath=false ls-files --cached --others --exclude-standard
    if ($LASTEXITCODE -ne 0) { throw 'git ls-files failed' }
    $files = @($files | Where-Object { $_ -notmatch '^(\.|tests/|tools/|docs/)|\.md$' -and (Test-Path -LiteralPath (Join-Path $repo $_) -PathType Leaf) })
    if ($files -notcontains "$addonName.toc") { throw "$addonName.toc not found in $repo" }
    foreach ($library in $libraries) {
        $folder = Join-Path $repo "libs\$library"
        if (-not (Test-Path -LiteralPath $folder)) { throw "libs\$library is missing. Run tools\libs.ps1 first." }
        $files += Get-ChildItem -LiteralPath $folder -Recurse -File | ForEach-Object { $_.FullName.Substring($repo.Length + 1) }
    }
    return $files
}

function Copy-Addon([string[]]$Files, [string]$Target) {
    foreach ($file in $Files) {
        $destination = Join-Path $Target $file
        [System.IO.Directory]::CreateDirectory((Split-Path $destination -Parent)) | Out-Null
        Copy-Item -LiteralPath (Join-Path $repo $file) -Destination $destination -Force
    }
}

# Deleting a folder with a link in it could delete what the link leads to.
function Assert-NoLinks([string]$Folder) {
    if (-not (Test-Path -LiteralPath $Folder)) { return }
    $isLink = { $_.Attributes -band [System.IO.FileAttributes]::ReparsePoint }
    $links = @(Get-Item -LiteralPath $Folder -Force | Where-Object $isLink)
    if (-not $links) { $links = @(Get-ChildItem -LiteralPath $Folder -Recurse -Force | Where-Object $isLink) }
    if ($links) { throw "Refusing to delete: link or junction found at $($links[0].FullName)" }
}
