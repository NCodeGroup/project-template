<#
.SYNOPSIS
    Test the CodeQL alert check, tests/node/codeql-alerts.mjs.

.DESCRIPTION
    Runs tests/node/codeql-alerts.test.mjs with node --test, whose cases read SARIF fixtures and ADR-0077's table of
    accepted alerts as text, so it needs no network and no CodeQL.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-CodeQLAlerts.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/codeql-alerts.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  tests/node/codeql-alerts.mjs: node --test exited $LASTEXITCODE"
    $output
    'CodeQL alert tests: FAILED (1)'
    exit 1
}
'PASS  tests/node/codeql-alerts.mjs: every node --test case passes'
'CodeQL alert tests: PASSED'
exit 0
