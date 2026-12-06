[CmdletBinding()]
param(
    [string]$PackageRoot = '.release'
)

$ErrorActionPreference = 'Stop'
$outputRoot = (Resolve-Path -LiteralPath $PackageRoot).Path
$addonName = 'SmartFriendlyNameplates'
$addonRoot = Join-Path $outputRoot $addonName
$directories = @(Get-ChildItem -LiteralPath $outputRoot -Directory -Force)
if ($directories.Count -ne 1 -or $directories[0].Name -cne $addonName) {
    throw "The package must have exactly one addon folder: $addonName."
}
if (@(Get-ChildItem -LiteralPath $addonRoot -Directory -Force).Count -ne 0) {
    throw 'The addon folder must be flat, without a nested wrapper or development folders.'
}
$expectedFiles = @("$addonName.toc", "$addonName.lua", 'Options.lua', 'OptionsTemplates.xml', 'Localization.lua', 'LocalesEurope.lua', 'LocalesAsia.lua', 'DiagnosticsLocalization.lua', 'OptionsLocalization.lua', 'README.md', 'LICENSE')
foreach ($name in $expectedFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $addonRoot $name) -PathType Leaf)) {
        throw "Missing package file: $addonName/$name"
    }
}
foreach ($file in Get-ChildItem -LiteralPath $addonRoot -File -Force) {
    if ($file.Name -cnotin $expectedFiles) {
        throw "Unexpected package file: $($file.Name)"
    }
}
foreach ($file in Get-ChildItem -LiteralPath $addonRoot -Filter '*.xml' -File) {
    try {
        [xml](Get-Content -LiteralPath $file.FullName -Raw) | Out-Null
    } catch {
        throw "Malformed XML: $($file.Name). $($_.Exception.Message)"
    }
}
$toc = Get-Content -LiteralPath (Join-Path $addonRoot "$addonName.toc") -Raw
if ($toc -notmatch '(?m)^## Interface: 16001\s*$') {
    throw 'The package must target WoW Forever, interface 16001.'
}
if ($toc -notmatch '(?m)^## X-Curse-Project-ID: 1798982\s*$') {
    throw 'The package must point to CurseForge project 1798982.'
}
if ($toc -notmatch '(?m)^## SavedVariables: SmartFriendlyNameplatesGlobalDB\s*$' -or
    $toc -notmatch '(?m)^## SavedVariablesPerCharacter: SmartFriendlyNameplatesDB\s*$') {
    throw 'The package must declare global and character saved variables.'
}
Write-Output 'CurseForge package layout verified.'
