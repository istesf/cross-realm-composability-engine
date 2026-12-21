$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

function Invoke-Gate {
	param([string]$Command, [string[]]$Arguments)
	$resolved = @(Get-Command -CommandType Application -Name $Command -ErrorAction SilentlyContinue) | Select-Object -First 1
	if (-not $resolved) {
		throw "required executable not found on PATH: $Command"
	}
	$global:LASTEXITCODE = -1
	& $resolved.Source @Arguments
	if ($LASTEXITCODE -eq -1) {
		throw "command did not report an exit code: $Command"
	}
	if ($LASTEXITCODE -ne 0) {
		exit ([int]$LASTEXITCODE)
	}
}

if ($env:GNOKEY_PASS) {
	Write-Error "GNOKEY_PASS must not be set in the environment; pipe the key password on stdin"
	exit 1
}

Invoke-Gate gno @("test", "./p/xrealm")

$realms = @(Get-ChildItem -Path ./r -Directory | Where-Object { Test-Path (Join-Path $_.FullName "gnomod.toml") })
if ($realms.Count -lt 7) {
	Write-Error "expected at least 7 realm packages, found $($realms.Count)"
	exit 1
}
foreach ($realm in $realms) {
	if ($realm.Name -eq "tests") { continue }
	if (-not (Select-String -Path (Join-Path $realm.FullName "gnomod.toml") -Pattern '^module = "gno\.land/r/' -Quiet)) {
		Write-Error "realm package without a gno.land/r/ module line: $($realm.FullName)"
		exit 1
	}
	if (-not (Select-String -Path (Join-Path $realm.FullName "*.gno") -Pattern '^func Manifest\(\)' -Quiet)) {
		Write-Error "realm package without Manifest(): $($realm.FullName)"
		exit 1
	}
	Invoke-Gate gno @("test", "./r/$($realm.Name)")
}

$filetests = @(Get-ChildItem ./r/tests/*_filetest.gno -ErrorAction SilentlyContinue)
if ($filetests.Count -lt 8) {
	Write-Error "expected at least 8 filetests, found $($filetests.Count)"
	exit 1
}
foreach ($file in $filetests) {
	Invoke-Gate gno @("test", "-run", ".*/$($file.Name)", "./r/tests")
}

Push-Location ./cmd/xrealm-lint
try {
	Invoke-Gate go @("run", ".", "../..")
	$unformatted = @(& gofmt -l .)
	if ($unformatted.Count -gt 0) {
		Write-Error "cmd/xrealm-lint is not gofmt-clean"
		exit 1
	}
} finally {
	Pop-Location
}
