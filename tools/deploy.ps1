<#
	Addon: Callboard
	File: tools/deploy.ps1
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Copies Callboard into the game's AddOns folder. Files that no longer exist here
	are removed there.
#>
param([string]$AddOns = "D:\Games\World of Warcraft\_forever_\Interface\AddOns")
$from = Join-Path $PSScriptRoot "..\Callboard"
$to = Join-Path $AddOns "Callboard"
if (-not (Test-Path $AddOns)) { throw "No AddOns folder at $AddOns" }
robocopy $from $to /MIR /XF .luacheckrc *.local.md /NJH /NJS /NDL /NP
if ($LASTEXITCODE -ge 8) { throw "Copy failed ($LASTEXITCODE)" }
exit 0
