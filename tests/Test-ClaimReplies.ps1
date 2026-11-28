<#
.SYNOPSIS
    Test the claim reply an open repository can turn on, template/.template/answer-claim.mjs.

.DESCRIPTION
    Runs tests/node/answer-claim.test.mjs with node --test, whose cases drive the script with a stand-in for fetch, and
    run it as the workflow does against a local HTTP stand-in, so it needs no network and no token.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-ClaimReplies.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/answer-claim.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  template/.template/answer-claim.mjs: node --test exited $LASTEXITCODE"
    $output
    'Claim reply tests: FAILED (1)'
    exit 1
}
'PASS  template/.template/answer-claim.mjs: every node --test case passes'
'Claim reply tests: PASSED'
exit 0
