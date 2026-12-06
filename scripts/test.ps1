[CmdletBinding()]
param(
    [switch]$SyntaxOnly
)

# Run the CI checks locally: Lua 5.1 syntax for every addon file, then the
# simulated integration suite. Native lua5.1/luac5.1 are used when installed.
# Otherwise the reference Lua 5.1 embedded by the Python package lupa runs in
# the ignored .tools/lua51-venv, created on first use.
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sources = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot 'SmartFriendlyNameplates') -Filter '*.lua' -File |
    Sort-Object Name | ForEach-Object { "SmartFriendlyNameplates/$($_.Name)" })
$suite = 'tests/test_addon.lua'
$lupaVersion = '2.8'

function Find-Command([string[]]$Names) {
    foreach ($name in $Names) {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
    }
}

function Find-Python {
    # Skip the Microsoft Store alias, which exists without a usable Python.
    foreach ($candidate in @(@('py', '-3'), @('python3'), @('python'))) {
        $path = Find-Command @($candidate[0])
        if (-not $path) { continue }
        $arguments = @($candidate | Select-Object -Skip 1)
        $version = & $path @arguments -c 'import sys; print(int(sys.version_info >= (3, 9)))' 2>$null
        if ($LASTEXITCODE -eq 0 -and "$version".Trim() -eq '1') { return , @($path) + $arguments }
    }
    throw 'Install Lua 5.1 (lua5.1 and luac5.1) or Python 3.9+ to run the checks.'
}

function Get-VenvPython([string]$Venv) {
    foreach ($relative in @('Scripts/python.exe', 'bin/python')) {
        $path = Join-Path $Venv $relative
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
}

Push-Location $projectRoot
try {
    $lua = Find-Command @('lua5.1', 'lua51')
    $luac = Find-Command @('luac5.1', 'luac51')
    if ($lua -and $luac) {
        & $luac -p @sources
        if ($LASTEXITCODE -ne 0) { throw 'Lua syntax check failed.' }
        Write-Output "Lua 5.1 syntax verified for $($sources.Count) files."
        if (-not $SyntaxOnly) {
            & $lua $suite
            if ($LASTEXITCODE -ne 0) { throw 'Integration checks failed.' }
        }
        return
    }

    $venv = Join-Path $projectRoot '.tools/lua51-venv'
    $python = Get-VenvPython $venv
    if (-not $python) {
        $basePython = Find-Python
        $baseArguments = @($basePython | Select-Object -Skip 1)
        & $basePython[0] @baseArguments -m venv $venv
        if ($LASTEXITCODE -ne 0) { throw "Could not create $venv." }
        $python = Get-VenvPython $venv
    }
    & $python -I -c 'import lupa.lua51' 2>$null
    if ($LASTEXITCODE -ne 0) {
        & $python -m pip install --quiet --disable-pip-version-check "lupa==$lupaVersion"
        if ($LASTEXITCODE -ne 0) { throw "Could not install lupa $lupaVersion in $venv." }
    }
    $runner = Join-Path $PSScriptRoot 'run-lua51.py'
    & $python -I $runner --syntax @sources
    if ($LASTEXITCODE -ne 0) { throw 'Lua syntax check failed.' }
    Write-Output "Lua 5.1 syntax verified for $($sources.Count) files."
    if (-not $SyntaxOnly) {
        & $python -I $runner $suite
        if ($LASTEXITCODE -ne 0) { throw 'Integration checks failed.' }
    }
} finally {
    Pop-Location
}
