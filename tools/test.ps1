<#
.SYNOPSIS
    Runs the same checks as CI (API usage list, luacheck, busted) in a Lua 5.1 container.

.EXAMPLE
    .\tools\test.ps1                  # everything
    .\tools\test.ps1 -Only busted     # just the tests
    .\tools\test.ps1 -ApiJson C:\path\to\api.json   # also check against the API reference
    .\tools\test.ps1 -Rebuild         # rebuild the container image first
#>
param(
    [ValidateSet("all", "usage", "luacheck", "busted")]
    [string]$Only = "all",
    [string]$ApiJson,
    [switch]$Rebuild
)

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$image = "whowasthat-lua"

# "docker images -q" prints nothing (and no error) when the image is missing.
$existing = docker images -q $image
if ($Rebuild -or -not $existing) {
    docker build -t $image -f "$repo\tools\Dockerfile" "$repo\tools"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$steps = @()
if ($Only -in "all", "usage") { $steps += "lua5.1 tools/check_usage.lua" }
if ($Only -in "all", "luacheck") { $steps += "luacheck ." }
if ($Only -in "all", "busted") { $steps += "busted" }

$mounts = @("-v", "${repo}:/src")
if ($ApiJson) {
    $mounts += @("-v", "$((Resolve-Path $ApiJson).Path):/api.json:ro")
    $steps += "lua5.1 tools/check_api.lua /api.json"
}

docker run --rm @mounts $image sh -c ($steps -join " && ")
exit $LASTEXITCODE
