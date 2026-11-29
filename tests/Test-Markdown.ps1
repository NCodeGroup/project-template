<#
.SYNOPSIS
    Test the Markdown checks and run them on README.md and its docs pages.

.DESCRIPTION
    Runs tests/node/markdown.test.mjs with node --test, then runs tests/node/markdown.mjs check on README.md,
    docs/files.md, docs/questions.md, docs/tests.md, docs/layout.md, docs/new-project.md, docs/adopt-project.md,
    docs/repository-baseline.md, docs/kanban-board.md, docs/outside-contributions.md, docs/update-project.md,
    docs/stay-current.md and docs/change-template.md: every table row must be 300 characters or fewer and every
    relative link must resolve. Then runs check --max-row 0 --max-line 400 on README.md and the eight reference
    pages from docs/new-project.md on: every line outside tables and code must be 400 characters or fewer.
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

$referencePages = @(
    'docs/new-project.md', 'docs/adopt-project.md', 'docs/repository-baseline.md', 'docs/kanban-board.md',
    'docs/outside-contributions.md', 'docs/update-project.md', 'docs/stay-current.md', 'docs/change-template.md'
)
$pages = (@('README.md', 'docs/files.md', 'docs/questions.md', 'docs/tests.md', 'docs/layout.md') + $referencePages) |
    ForEach-Object { Join-Path $repoRoot $_ }
$output = & node (Join-Path $repoRoot 'tests/node/markdown.mjs') check @pages 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  README.md and its docs pages: node tests/node/markdown.mjs check exited $LASTEXITCODE"
    $output
    'Markdown tests: FAILED (1)'
    exit 1
}
'PASS  README.md and its docs pages: every table row is 300 characters or fewer and every relative link resolves'

$linePages = (@('README.md') + $referencePages) | ForEach-Object { Join-Path $repoRoot $_ }
$output = & node (Join-Path $repoRoot 'tests/node/markdown.mjs') check --max-row 0 --max-line 400 @linePages 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  README.md and its reference pages: node tests/node/markdown.mjs check --max-line 400 exited $LASTEXITCODE"
    $output
    'Markdown tests: FAILED (1)'
    exit 1
}
'PASS  README.md and its reference pages: every line outside tables and code is 400 characters or fewer'
'Markdown tests: PASSED'
exit 0
