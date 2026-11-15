# Checks the addon's Lua with luacheck (rules in .luacheckrc at the addon's root).
#
#   powershell -ExecutionPolicy Bypass -File tools\lint.ps1
#
# The first run downloads the official luacheck.exe (v1.2.0, github.com/lunarmodules/luacheck)
# to tools\bin, which git ignores, and checks its SHA-256 before using it.
# Exit code: 0 when clean, non-zero when luacheck found something.

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$bin = Join-Path $PSScriptRoot "bin"
$exe = Join-Path $bin "luacheck.exe"
$url = "https://github.com/lunarmodules/luacheck/releases/download/v1.2.0/luacheck.exe"
$sha256 = "0f1c69c4d09f1ebb4d8df14c215e4553e2e639bd4cb7bf3c639b0daa6198317b"

if (-not (Test-Path $exe)) {
	New-Item -ItemType Directory -Force $bin | Out-Null
	Write-Host "Downloading luacheck 1.2.0..."
	# (Windows PowerShell 5.1 may not offer TLS 1.2 by default, which GitHub requires)
	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
	Invoke-WebRequest $url -OutFile $exe -UseBasicParsing
}
$hash = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()
if ($hash -ne $sha256) {
	Remove-Item $exe
	throw "luacheck.exe does not match the expected SHA-256 ($hash); removed."
}

Push-Location $root
try {
	& $exe . --no-color --codes
	exit $LASTEXITCODE
} finally {
	Pop-Location
}
