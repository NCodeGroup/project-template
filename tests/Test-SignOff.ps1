<#
.SYNOPSIS
    Test the sign-off check an open repository gets, template/.template/check-sign-off.mjs.

.DESCRIPTION
    Runs tests/node/check-sign-off.test.mjs with node --test, whose cases drive the check with a stand-in for fetch,
    so it needs no network and no token.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-SignOff.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/check-sign-off.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  template/.template/check-sign-off.mjs: node --test exited $LASTEXITCODE"
    $output
    'Sign-off check tests: FAILED (1)'
    exit 1
}
'PASS  template/.template/check-sign-off.mjs: every node --test case passes'
'Sign-off check tests: PASSED'
exit 0
