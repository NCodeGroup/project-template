<#
.SYNOPSIS
    Test the Markdown checks and run them on README.md, USAGE.md, CONTRIBUTING.md and the docs pages.

.DESCRIPTION
    Runs tests/node/markdown.test.mjs with node --test, then runs tests/node/markdown.mjs check --max-line 400 on
    README.md, USAGE.md, CONTRIBUTING.md and every page in docs/: every table row must be 300 characters or fewer,
    every other line outside code must be 400 characters or fewer, and every relative link must resolve.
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

$pages = @('README.md', 'USAGE.md', 'CONTRIBUTING.md') + @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'docs') -Filter '*.md' -File -Recurse | ForEach-Object { [IO.Path]::GetRelativePath($repoRoot, $_.FullName).Replace('\', '/') } | Sort-Object)
$output = & node (Join-Path $repoRoot 'tests/node/markdown.mjs') check --max-line 400 @($pages | ForEach-Object { Join-Path $repoRoot $_ }) 2>&1 | Out-String
if ($LASTEXITCODE) {
    "FAIL  README.md, USAGE.md, CONTRIBUTING.md and the docs pages: node tests/node/markdown.mjs check --max-line 400 exited $LASTEXITCODE"
    $output
    'Markdown tests: FAILED (1)'
    exit 1
}
'PASS  README.md, USAGE.md, CONTRIBUTING.md and the docs pages: every table row is 300 characters or fewer, every other line outside code 400 or fewer, and every relative link resolves'
'Markdown tests: PASSED'
exit 0
