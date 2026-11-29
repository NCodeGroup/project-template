<#
.SYNOPSIS
    Test the README layout check a .NET library gets, template/.template/Test-Readme.ps1.

.DESCRIPTION
    Renders .NET libraries with Copier from a tagged snapshot of the working tree (tests/New-TemplateSnapshot.ps1), and
    runs the script with pwsh -NoProfile -File and -Root set to those and to hand-written fixtures. Prints PASS or FAIL
    per check and exits 1 on any failure (the template's ADR-0055). Needs Copier, on PATH or through uvx, and Git.
      render       Three libraries, one with every answer the header reads and a description PyYAML folds, one
                   without repository or description, and one without an icon, with a license expression the
                   template writes no LICENSE.txt for and default_branch master, each pass the check, so
                   template/README.md.jinja and the script render the same header; the first has every badge and the
                   second only the two NuGet ones, the third's CI and target framework badges read master, and under
                   GitHub Actions the second's blank repository is an ::error:: annotation.
      gaps         A README.md without the block, one with an edited block, a blank repository answer, a missing
                   section, sections out of order and a lone or doubled marker, a heading inside a ``` fence, also a four-backtick fence around a ``` sample, are each named, with exit code 1.
      warn         -WarnOnly prints the gaps as warnings and exits 0, and as ::warning:: annotations under GitHub
                   Actions. Every other check runs without GITHUB_ACTIONS, so it sees the plain form.
      fix          -Fix renders an edited block again, keeping every other line and CRLF line endings, adds the block
                   at the top of a README.md without one, and a second run finds no gap in the block; it leaves a
                   README.md whose closing marker is gone as it was, naming the gap.
      not-library  A project that isn't a .NET library has nothing to check.
      ci           A library's CI runs ./.template/Test-Readme.ps1 -WarnOnly and gets the script; a Python project's
                   does neither.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-readme-test-<process ID> in the temp folder,
    the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-Readme.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-readme-test-$PID"))
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template/.template/Test-Readme.ps1'
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Invoke-Copier {
    if (Get-Command copier -ErrorAction SilentlyContinue) { & copier @args }
    elseif (Get-Command uvx -ErrorAction SilentlyContinue) { & uvx --from copier copier @args }
    else { throw 'Copier not found. Install it with: uv tool install copier' }
    if ($LASTEXITCODE) { throw "copier $($args[0]) exited with code $LASTEXITCODE." }
}
function Write-Fixture([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text)
}
# Runs the check in a child PowerShell. -Actions runs it as under GitHub Actions, with GITHUB_ACTIONS set to true, which
# prefixes each gap with a workflow command; without it the variable is removed, for the plain form.
function Invoke-Readme([string]$Root, [string[]]$Extra = @(), [switch]$Actions) {
    $before = $env:GITHUB_ACTIONS
    try {
        if ($Actions) { $env:GITHUB_ACTIONS = 'true' } else { Remove-Item Env:GITHUB_ACTIONS -ErrorAction SilentlyContinue }
        $out = & pwsh -NoProfile -File $script -Root $Root @Extra 2>&1 | Out-String
        [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $out }
    }
    finally { $env:GITHUB_ACTIONS = $before }
}
function Read-Text([string]$Root) { [IO.File]::ReadAllText((Join-Path $Root 'README.md')) }

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'
$null = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl

$common = @('--data', 'project_name=NCode.Demo', '--data', 'stack=dotnet', '--data', 'nuget_package=true', '--data', 'csharp_format=false', '--data', 'workflow_tools=[claude]')
function New-Library([string]$Name, [string[]]$Data) {
    $folder = Join-Path $Work $Name
    Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 @common @Data $tpl $folder | Out-Null
    $folder
}

# render: Jinja's header and the script's agree for each set of answers.
$long = 'A demo library whose description is long enough that PyYAML folds it over two lines of the answers file.'
$full = New-Library 'full' @('--data', 'repository=NCodeGroup/Demo', '--data', 'docs_url=https://demo-site.ncode.io/', '--data', 'best_practices_project=12345', '--data', 'license=MIT', '--data', "project_description=$long")
$bare = New-Library 'bare' @()
$noIcon = New-Library 'no-icon' @('--data', 'package_icon=', '--data', 'license=MIT OR Apache-2.0', '--data', 'repository=NCodeGroup/Demo', '--data', 'default_branch=master')
$answers = [IO.File]::ReadAllText((Join-Path $full '.copier-answers.yml'))
Check 'render: the full case''s description is folded in the answers file, so the check reads a folded value' ($answers -match '(?m)^project_description: .+\r?\n\s+\S') $answers
$r = Invoke-Readme $full
Check 'render: a library with every answer passes the check' ($r.ExitCode -eq 0 -and $r.Output.Contains('follows the .NET library layout')) $r.Output
$text = Read-Text $full
$badges = 'NuGet version', 'NuGet downloads', 'CI', 'Target framework', 'Documentation', 'License', 'OpenSSF Scorecard', 'OpenSSF Best Practices'
$missing = @($badges | Where-Object { -not $text.Contains("alt=`"$_`"") })
Check 'render: it has every badge, in order, with the description and the icon' (-not $missing -and $text.IndexOf('alt="NuGet version"') -lt $text.IndexOf('alt="OpenSSF Best Practices"') -and $text.Contains("  $long") -and $text.Contains('<img src="NCodeGroup.png" alt="NCode Group"') -and $text.Contains('docs-demo--site.ncode.io-512BD4')) ($missing -join ', ')
$r = Invoke-Readme $bare
$text = Read-Text $bare
Check 'render: a library without repository or description renders only the NuGet badges, and the check names the blank repository alone' ($r.ExitCode -eq 1 -and $r.Output.Trim() -match '^README\.md: the repository answer is blank' -and @([regex]::Matches($r.Output, '(?m)^README\.md: ')).Count -eq 1 -and @([regex]::Matches($text, '<img alt=')).Count -eq 2 -and -not $text.Contains('<p align="center">' + "`n  `n")) $r.Output
$r = Invoke-Readme $bare -Actions
Check 'render: under GitHub Actions, the blank repository is an error annotation, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains('::error::README.md: the repository answer is blank')) $r.Output
$r = Invoke-Readme $noIcon
$text = Read-Text $noIcon
Check 'render: a library without an icon and with a license the template writes no LICENSE.txt for passes the check, with no icon or license badge' ($r.ExitCode -eq 0 -and -not $text.Contains('<img src=') -and -not $text.Contains('alt="License"') -and $text.Contains('alt="OpenSSF Scorecard"')) $r.Output
Check 'render: a library whose default_branch is master records it, and its CI and target framework badges read master, as the check renders them' ($r.ExitCode -eq 0 -and $text.Contains('ci.yml?query=branch%3Amaster') -and $text.Contains('badge.svg?branch=master') -and $text.Contains('NCodeGroup%2FDemo%2Fmaster%2Fsrc') -and -not $text.Contains('branch=main') -and (Select-String -LiteralPath (Join-Path $noIcon '.copier-answers.yml') -Pattern '^default_branch: master$' -Quiet) -and -not (Select-String -LiteralPath (Join-Path $full '.copier-answers.yml') -Pattern '^default_branch:' -Quiet) -and (Read-Text $full).Contains('badge.svg?branch=main')) $text

# ci: the CI step and the script, a library's only.
$ci = [IO.File]::ReadAllText((Join-Path $full '.github/workflows/ci.yml'))
$python = Join-Path $Work 'python'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data project_name=Demo --data stack=python --data 'workflow_tools=[claude]' $tpl $python | Out-Null
$pythonCi = [IO.File]::ReadAllText((Join-Path $python '.github/workflows/ci.yml'))
Check 'ci: a library''s CI runs the check as a warning and the library gets the script; a Python project gets neither' ($ci.Contains('run: ./.template/Test-Readme.ps1 -WarnOnly') -and (Test-Path -LiteralPath (Join-Path $full '.template/Test-Readme.ps1')) -and -not $pythonCi.Contains('Test-Readme') -and -not (Test-Path -LiteralPath (Join-Path $python '.template/Test-Readme.ps1'))) ''

# gaps: hand-written fixtures from the full case's answers and README.
$good = Read-Text $full
function New-Fixture([string]$Name, [string]$Readme, [string]$Answers = $answers) {
    $folder = Join-Path $Work "fixture-$Name"
    Write-Fixture (Join-Path $folder '.copier-answers.yml') $Answers
    if ($Readme -cne '<none>') { Write-Fixture (Join-Path $folder 'README.md') $Readme }
    $folder
}
$blockEnd = $good.IndexOf('<!-- /template:readme-header -->') + '<!-- /template:readme-header -->'.Length
$body = $good.Substring($blockEnd)
$cases = [ordered]@{
    'no block'         = @{ Readme = "# NCode.Demo`n" + $body; Expected = 'has no template header block' }
    'edited block'     = @{ Readme = $good.Replace('alt="CI"', 'alt="Build"'); Expected = 'its header block differs from what the answers render' }
    'blank repository' = @{ Readme = $good; Answers = ($answers -replace '(?m)^repository: .*$', "repository: ''"); Expected = 'the repository answer is blank' }
    'missing section'  = @{ Readme = $good.Replace("## Quick start`n", "## Getting started`n"); Expected = 'has no ## Quick start section' }
    'out of order'     = @{ Readme = $good.Replace("## Installation`n", "## Installed`n").Replace("## Usage`n", "## Usage`n`n## Installation`n"); Expected = "aren't in that order" }
    'fenced heading'   = @{ Readme = $good.Replace("## Usage`n", "``````markdown`n## Usage`n```````n"); Expected = 'has no ## Usage section' }
    'four-backtick fence' = @{ Readme = $good.Replace("## Usage`n", "````````markdown`n```````n## Usage`n````````n"); Expected = 'has no ## Usage section' }
    'no closing marker' = @{ Readme = $good.Replace("<!-- /template:readme-header -->`n", ''); Expected = "its header markers aren't one" }
    'two opening markers' = @{ Readme = "<!-- template:readme-header -->`n" + $good; Expected = "its header markers aren't one" }
    'no README'        = @{ Readme = '<none>'; Expected = 'README.md: is missing' }
}
foreach ($case in $cases.Keys) {
    $answersText = if ($cases[$case].Answers) { $cases[$case].Answers } else { $answers }
    $r = Invoke-Readme (New-Fixture ($case -replace ' ', '-') $cases[$case].Readme $answersText)
    Check "gaps: $case is named, with exit code 1" ($r.ExitCode -eq 1 -and $r.Output.Contains($cases[$case].Expected)) $r.Output
}

# warn: the same gaps as warnings, exit code 0.
$warnFolder = New-Fixture 'warn' ("# NCode.Demo`n" + $body)
$r = Invoke-Readme $warnFolder @('-WarnOnly')
Check 'warn: -WarnOnly prints each gap as a warning and exits 0' ($r.ExitCode -eq 0 -and $r.Output.Contains('Warning: README.md: has no template header block')) $r.Output
$r = Invoke-Readme $warnFolder @('-WarnOnly') -Actions
Check 'warn: under GitHub Actions, -WarnOnly prints each gap as a warning annotation and exits 0' ($r.ExitCode -eq 0 -and $r.Output.Contains('::warning::README.md: has no template header block') -and -not $r.Output.Contains('::error::')) $r.Output

# fix: an edited block in a CRLF file, and a README.md without a block.
$edited = $good.Replace('alt="CI"', 'alt="Build"').Replace("## Usage`n", "## Usage`n`nThe project's own paragraph.`n").Replace("`n", "`r`n")
$fixFolder = New-Fixture 'fix-edited' $edited
$r = Invoke-Readme $fixFolder @('-Fix')
$fixed = Read-Text $fixFolder
$expected = $good.Replace("## Usage`n", "## Usage`n`nThe project's own paragraph.`n").Replace("`n", "`r`n")
Check 'fix: -Fix renders an edited block again, keeps every other line and the CRLF line endings, and exits 0' ($r.ExitCode -eq 0 -and $fixed -ceq $expected) $r.Output
$addFolder = New-Fixture 'fix-add' ("# Old title`n`nOld text.`n")
$r = Invoke-Readme $addFolder @('-Fix')
$added = Read-Text $addFolder
$again = Invoke-Readme $addFolder
Check 'fix: -Fix adds the block at the top of a README.md without one, keeping its lines, and a second run finds no gap in the block' ($r.ExitCode -eq 0 -and $added.StartsWith('<!-- template:readme-header -->') -and $added.EndsWith("<!-- /template:readme-header -->`n`n# Old title`n`nOld text.`n") -and -not $again.Output.Contains('header block') -and $again.Output.Contains('has no ## Installation section')) "$($r.Output)`n$added"

$loneFolder = New-Fixture 'fix-lone' $good.Replace("<!-- /template:readme-header -->`n", '')
$lone = Read-Text $loneFolder
$r = Invoke-Readme $loneFolder @('-Fix')
Check 'fix: -Fix leaves a README.md whose closing marker is gone byte for byte as it was, names the gap and exits 0' ($r.ExitCode -eq 0 -and (Read-Text $loneFolder) -ceq $lone -and $r.Output.Contains("its header markers aren't one")) $r.Output

# not-library: a Python project has nothing to check.
$r = Invoke-Readme (New-Fixture 'python' "# Demo`n" "stack: python`nproject_name: Demo`n")
Check 'not-library: a project that isn''t a .NET library has nothing to check' ($r.ExitCode -eq 0 -and $r.Output.Contains('Not a .NET library')) $r.Output

''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "README layout check tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'README layout check tests: PASSED'
exit 0
