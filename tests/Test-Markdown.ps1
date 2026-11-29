<#
.SYNOPSIS
    Test the Markdown checks and run them on README.md and its docs pages.

.DESCRIPTION
    Runs tests/node/markdown.test.mjs with node --test, then runs tests/node/markdown.mjs check on README.md,
    docs/files.md, docs/questions.md, docs/tests.md and docs/layout.md: every table row must be 300 characters or
    fewer and every relative link must resolve.
    Needs the Node.js release .node-version names on PATH, and no packages. Prints PASS or FAIL and exits 1 on
    failure.

.EXAMPLE
    .\tests\Test-Markdown.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }

$output = & node --test (Join-Path $repoRoot 'tests/node/markdown.test.mjs') 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  tests/node/markdown.mjs: node --test exited $LASTEXITCODE"
    $output
    'Markdown tests: FAILED (1)'
    exit 1
}
'PASS  tests/node/markdown.mjs: every node --test case passes'

$pages = @('README.md', 'docs/files.md', 'docs/questions.md', 'docs/tests.md', 'docs/layout.md') |
    ForEach-Object { Join-Path $repoRoot $_ }
$output = & node (Join-Path $repoRoot 'tests/node/markdown.mjs') check @pages 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  README.md and its docs pages: node tests/node/markdown.mjs check exited $LASTEXITCODE"
    $output
    'Markdown tests: FAILED (1)'
    exit 1
}
'PASS  README.md and its docs pages: every table row is 300 characters or fewer and every relative link resolves'
'Markdown tests: PASSED'
exit 0
