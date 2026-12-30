<#
.SYNOPSIS
    Test the commit message check every project gets, template/.template/check-commit-message.mjs.

.DESCRIPTION
    Runs tests/node/check-commit-message.test.mjs with node --test, whose cases check the first line of a message
    against Conventional Commits, run the script on message files and run the commit-msg hook in a new Git repository.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-CommitMessage.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/check-commit-message.test.mjs') (Join-Path $repoRoot 'tests/node/commit-msg-hook.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  template/.template/check-commit-message.mjs: node --test exited $LASTEXITCODE"
    $output
    'Commit message tests: FAILED (1)'
    exit 1
}
'PASS  template/.template/check-commit-message.mjs: every node --test case passes'
'Commit message tests: PASSED'
exit 0
