<#
.SYNOPSIS
    Test the default-branch check every project gets, template/.template/check-default-branch.mjs.

.DESCRIPTION
    Runs tests/node/check-default-branch.test.mjs with node --test, whose cases run the script with stand-ins for git
    and gh that answer from a file of answers, so it needs no network, no repository and no gh login.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on failure.

.EXAMPLE
    .\tests\Test-DefaultBranchCheck.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/check-default-branch.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  template/.template/check-default-branch.mjs: node --test exited $LASTEXITCODE"
    $output
    'Default-branch check tests: FAILED (1)'
    exit 1
}
'PASS  template/.template/check-default-branch.mjs: every node --test case passes'
'Default-branch check tests: PASSED'
exit 0
