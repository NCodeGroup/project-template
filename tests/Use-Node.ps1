<#
.SYNOPSIS
    Put the Node.js release .node-version names on PATH for this repository's suites, wherever nvs can select it.

.DESCRIPTION
    The prelude of AGENTS.md's Landing section, dot-sourced before the gate and each Done-when command. It does
    nothing when the node on PATH is the .node-version release, as after actions/setup-node in CI. Otherwise it runs
    "nvs use", then "nvs add" and "nvs use" again when that doesn't select it, through the nvs command or the nvs
    home's nvs.ps1 ($env:NVS_HOME, else $env:LOCALAPPDATA\nvs on Windows, else ~/.nvs). Where nvs isn't installed,
    such as a cloud session, or doesn't select the release, it warns and leaves PATH as it is, because a failing
    prelude stops every command that runs it. It never throws or calls exit, sets $LASTEXITCODE to 0 and leaves no
    variable behind. template/.template/Use-Node.ps1 is the template's version for a project, which throws instead.

.EXAMPLE
    . ./tests/Use-Node.ps1
#>
& {
    $ErrorActionPreference = 'Continue'
    $PSNativeCommandUseErrorActionPreference = $false
    $version = "$(Get-Content -LiteralPath (Join-Path $PSScriptRoot '../.node-version') -TotalCount 1 -ErrorAction Ignore)".Trim() -creplace '^v', ''
    if (-not $version) { Write-Warning 'Use-Node.ps1: .node-version names no version, so Node.js is left as it is.'; return }
    $isWanted = {
        if (-not (Get-Command node -CommandType Application -ErrorAction Ignore)) { return $false }
        $actual = "$(node --version 2>$null | Select-Object -First 1)".Trim() -creplace '^v', ''
        [bool]$actual -and ($actual -ceq $version -or $actual.StartsWith("$version.", [StringComparison]::Ordinal))
    }
    if (& $isWanted) { return }
    $nvs = Get-Command nvs -ErrorAction Ignore
    if (-not $nvs) {
        $nvsHome = if ($env:NVS_HOME) { $env:NVS_HOME } elseif ($IsWindows) { Join-Path $env:LOCALAPPDATA 'nvs' } else { Join-Path $HOME '.nvs' }
        $nvsScript = Join-Path $nvsHome 'nvs.ps1'
        if (Test-Path -LiteralPath $nvsScript -PathType Leaf) { $nvs = $nvsScript }
    }
    if ($nvs) {
        & $nvs use $version *> $null
        if (-not (& $isWanted)) {
            & $nvs add $version *> $null
            & $nvs use $version *> $null
        }
    }
    if (-not (& $isWanted)) { Write-Warning "Use-Node.ps1: Node.js $version from .node-version is not on PATH, and nvs didn't select it, so a suite that needs Node.js fails. Install nvs, or put Node.js $version on PATH another way." }
}
$global:LASTEXITCODE = 0
