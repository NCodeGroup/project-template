<#
.SYNOPSIS
    Test the break-glass revert only a person runs, tools/break-glass-revert.mjs.

.DESCRIPTION
    Runs tests/node/break-glass-revert.test.mjs with node --test, whose cases build small Git repositories with commits
    and their reverts and run the script on them with a stand-in for gh, so it needs no network.
    Needs the Node.js release .node-version names and Git 2.40 or later on PATH, and no packages. Prints PASS or FAIL
    and exits 1 on failure.

.EXAMPLE
    .\tests\Test-BreakGlassRevert.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/break-glass-revert.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  tools/break-glass-revert.mjs: node --test exited $LASTEXITCODE"
    $output
    'Break-glass revert tests: FAILED (1)'
    exit 1
}
'PASS  tools/break-glass-revert.mjs: every node --test case passes'
'Break-glass revert tests: PASSED'
exit 0
