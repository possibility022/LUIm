# Offline checks: every tests/*.lua with LuaJIT, then luacheck. On Linux: pwsh tests/run.ps1
#   .\tests\run.ps1                    run everything
#   .\tests\run.ps1 modules colors     run only the named tests, then luacheck
# The tests use the real libraries in libs/ (see tools/libs.ps1).
# Exit code: 0 = everything passed, 1 = a test or luacheck failed.
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Tests)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

function Find-Tool([string]$name) {
	if ($env:LOCALAPPDATA) { # Windows only
		$local = Join-Path $env:LOCALAPPDATA "Programs\LuaJIT\bin\$name.exe"
		if (Test-Path $local) { return $local }
	}
	$cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($cmd) { return $cmd.Source }
	return $null
}

# Runs a program and returns its output as text, also what it wrote to stderr.
function Invoke-Tool([string]$path, [string[]]$arguments) {
	$ErrorActionPreference = 'Continue'
	& $path @arguments 2>&1 | ForEach-Object { "$_" }
}

$luajit = Find-Tool 'luajit'
if (-not $luajit) { Write-Host 'luajit not found (expected on PATH, or on Windows in %LOCALAPPDATA%\Programs\LuaJIT\bin)'; exit 1 }
$luacheck = Find-Tool 'luacheck'

$failures = 0
Push-Location $root
try {
	if ($Tests) {
		$files = @($Tests | ForEach-Object { 'tests/' + ($_ -replace '\.lua$', '') + '.lua' })
	} else {
		$files = @(Get-ChildItem -Path 'tests' -Filter '*.lua' -File | Sort-Object Name | ForEach-Object { "tests/$($_.Name)" })
	}

	foreach ($file in $files) {
		if (-not (Test-Path $file)) { Write-Host "FAIL  ${file}: no such test"; $failures++; continue }
		$name = Split-Path $file -Leaf
		$out = @(Invoke-Tool $luajit @($file))
		if ($LASTEXITCODE -eq 0) {
			Write-Host ("ok    {0,-20} {1}" -f $name, $out[-1])
		} else {
			Write-Host "FAIL  $name"
			$out | ForEach-Object { Write-Host "      $_" }
			$failures++
		}
	}

	if ($luacheck) {
		$out = @(Invoke-Tool $luacheck @('.', '-q', '--codes', '--no-color'))
		if ($LASTEXITCODE -eq 0) {
			Write-Host ("ok    {0,-20} {1}" -f 'luacheck', $out[-1])
		} else {
			Write-Host 'FAIL  luacheck'
			$out | ForEach-Object { Write-Host "      $_" }
			$failures++
		}
	} else {
		Write-Host 'WARNING: luacheck not found, lint skipped'
	}
} finally {
	Pop-Location
}

Write-Host ''
if ($failures -gt 0) { Write-Host "$failures check(s) failed"; exit 1 }
Write-Host 'All checks passed'
exit 0
