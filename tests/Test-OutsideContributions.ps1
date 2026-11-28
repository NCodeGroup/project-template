<#
.SYNOPSIS
    Test the outside contributions report, tools/outside-contributions.mjs.

.DESCRIPTION
    Runs tests/node/outside-contributions.test.mjs with node --test, whose cases drive the report's main with a
    stand-in for gh, so it needs no network and no token.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-OutsideContributions.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/outside-contributions.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  tools/outside-contributions.mjs: node --test exited $LASTEXITCODE"
    $output
    'Outside contributions tests: FAILED (1)'
    exit 1
}
'PASS  tools/outside-contributions.mjs: every node --test case passes'
'Outside contributions tests: PASSED'
exit 0
