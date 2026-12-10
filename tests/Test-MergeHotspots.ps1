<#
.SYNOPSIS
    Test the merge hotspot report every project gets, template/.template/find-merge-hotspots.mjs.

.DESCRIPTION
    Runs tests/node/find-merge-hotspots.test.mjs with node --test, whose cases build small Git repositories with merges
    and conflicts and run the script on them, so it needs no network.
    Needs the Node.js release .node-version names and Git 2.36 or later on PATH, and no packages. Prints PASS or FAIL
    and exits 1 on failure.

.EXAMPLE
    .\tests\Test-MergeHotspots.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/find-merge-hotspots.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  template/.template/find-merge-hotspots.mjs: node --test exited $LASTEXITCODE"
    $output
    'Merge hotspot tests: FAILED (1)'
    exit 1
}
'PASS  template/.template/find-merge-hotspots.mjs: every node --test case passes'
'Merge hotspot tests: PASSED'
exit 0
