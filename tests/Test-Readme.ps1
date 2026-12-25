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
                   GitHub Actions the second's blank repository is an ::error:: annotation; a fourth, rendered with
                   pre_release tracked, passes the check without the pre-release wording.
      gaps         A README.md without the block, one with an edited block, a blank repository answer, a missing
                   section, sections out of order and a lone or doubled marker, a heading inside a ``` fence, also a
                   four-backtick fence around a ``` sample, are each named, with exit code 1 and a last line that names
                   the fix.
      warn         -WarnOnly prints the gaps as warnings, without the line that names the fix, and exits 0, and as
                   ::warning:: annotations under GitHub Actions. Every other check runs without GITHUB_ACTIONS, so it
                   sees the plain form.
      fix          -Fix renders an edited block again, keeping every other line and CRLF line endings, adds the block
                   at the top of a README.md without one, and a second run finds no gap in the block; it leaves a
                   README.md whose closing marker is gone as it was, naming the gap.
      package      A package without a readme of its own, or whose readme lacks the package header block, is a gap
                   with exit code 1, which -Fix never writes, and a test project, one that sets IsPackable to false and
                   one in a dot-folder, under artifacts/ or in a folder Git ignores aren't packages; -Fix puts the
                   block, the PackageId and Markdown badges with absolute links, at the top of each readme, keeping CRLF
                   line endings, -Render renders an edited block again, both keep a package's own badge line below the
                   block, the block is the title alone without a repository answer, its badges read default_branch
                   master when the answers name it, markers inside a fenced sample don't count, a lone marker is named
                   and left as it was, and -Render adds no block to a README.md or package readme without one
                   (ADR-0061).
      project      A ## Project section without the template's list block, a block edited by hand, and a block outside
                   the section are each a gap with exit code 1; -Fix adds the block right below ## Project, keeping
                   the old links below it, and -Render renders an edited block again (ADR-0061).
      changelog    The ## Project block's changelog line links CHANGELOG.md once it exists, and speaks of a pre-release
                   catalog only while the Landing section's pre-release line says untracked, before and after the first
                   stable version is tagged.
      badges       A library's own badges in a centred paragraph right below the header block pass the check, and -Fix
                   on an edited block keeps them (ADR-0061).
      not-library  A project that isn't a .NET library has nothing to check.
      ci           A library's CI runs ./.template/Test-Readme.ps1, without -WarnOnly, and gets the script; a Python
                   project's does neither.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-readme-test-<process ID> in the temp folder,
    the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-Readme.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-readme-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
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
$agentsText = [IO.File]::ReadAllText((Join-Path $full 'AGENTS.md'))
$fullCriteria = [IO.File]::ReadAllText((Join-Path $full 'docs/best-practices-criteria.md'))
$bareCriteria = [IO.File]::ReadAllText((Join-Path $bare 'docs/best-practices-criteria.md'))
$unshallow = 'run `git fetch --unshallow origin` first'
Check 'render: the criteria map checks the documentation site''s headers only where docs_url names one, and every map says to unshallow a clone before the credentials scan' ($fullCriteria.Contains('curl -sI https://demo-site.ncode.io/') -and $fullCriteria.Contains('GitHub Pages lets a project set no response headers') -and -not $bareCriteria.Contains('GitHub Pages lets a project set no response headers') -and $fullCriteria.Contains($unshallow) -and $bareCriteria.Contains($unshallow)) 'docs/best-practices-criteria.md'
Check 'render: the full case''s description is folded in the answers file, so the check reads a folded value' ($answers -match '(?m)^project_description: .+\r?\n\s+\S') $answers
$r = Invoke-Readme $full
Check 'render: a library with every answer passes the check, with no warning' ($r.ExitCode -eq 0 -and $r.Output.Contains('follows the .NET library layout') -and -not $r.Output.Contains('Warning')) $r.Output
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
Check 'render: a library without an icon and with a license the template writes no LICENSE.txt for passes the check, with no icon or license badge' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('Warning') -and -not $text.Contains('<img src=') -and -not $text.Contains('alt="License"') -and $text.Contains('alt="OpenSSF Scorecard"')) $r.Output
Check 'render: a library whose default_branch is master records it, and its CI and target framework badges read master, as the check renders them' ($r.ExitCode -eq 0 -and $text.Contains('ci.yml?query=branch%3Amaster') -and $text.Contains('badge.svg?branch=master') -and $text.Contains('NCodeGroup%2FDemo%2Fmaster%2Fsrc') -and -not $text.Contains('branch=main') -and (Select-String -LiteralPath (Join-Path $noIcon '.copier-answers.yml') -Pattern '^default_branch: master$' -Quiet) -and -not (Select-String -LiteralPath (Join-Path $full '.copier-answers.yml') -Pattern '^default_branch:' -Quiet) -and (Read-Text $full).Contains('badge.svg?branch=main')) $text
$trackedLibrary = New-Library 'tracked' @('--data', 'pre_release=tracked', '--data', 'repository=NCodeGroup/Demo', '--data', 'license=MIT')
$r = Invoke-Readme $trackedLibrary
Check 'render: a library rendered with pre_release tracked passes the check, and its changelog line names no pre-release catalog' ($r.ExitCode -eq 0 -and (Read-Text $trackedLibrary).Contains('- `CHANGELOG.md`: in the Keep a Changelog format, what changed in each release. The first plan creates it.')) $r.Output

# ci: the CI step and the script, a library's only.
$ci = [IO.File]::ReadAllText((Join-Path $full '.github/workflows/ci.yml'))
$python = Join-Path $Work 'python'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data project_name=Demo --data stack=python --data 'workflow_tools=[claude]' $tpl $python | Out-Null
$pythonCi = [IO.File]::ReadAllText((Join-Path $python '.github/workflows/ci.yml'))
Check 'ci: a library''s CI checks the layout only through build/dod.ps1, and the library gets the script; a Python project gets neither' (-not $ci.Contains('Test-Readme') -and $ci.Contains('build/dod.ps1') -and (Test-Path -LiteralPath (Join-Path $full '.template/Test-Readme.ps1')) -and -not $pythonCi.Contains('Test-Readme') -and -not (Test-Path -LiteralPath (Join-Path $python '.template/Test-Readme.ps1'))) ''

# gaps: hand-written fixtures from the full case's answers and README.
$good = Read-Text $full
function New-Fixture([string]$Name, [string]$Readme, [string]$Answers = $answers, [string]$Agents = $agentsText) {
    $folder = Join-Path $Work "fixture-$Name"
    Write-Fixture (Join-Path $folder '.copier-answers.yml') $Answers
    if ($Agents) { Write-Fixture (Join-Path $folder 'AGENTS.md') $Agents }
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
$fixLine = "The READMEs don't follow the .NET library layout (the template's ADR-0055 and ADR-0061): ./.template/Test-Readme.ps1 -Fix renders their blocks and adds the ones they lack, and /plan-template-update plans the step that adds or reorders README.md's sections and writes each missing package readme, keeping the project's own text."
foreach ($case in $cases.Keys) {
    $answersText = if ($cases[$case].Answers) { $cases[$case].Answers } else { $answers }
    $r = Invoke-Readme (New-Fixture ($case -replace ' ', '-') $cases[$case].Readme $answersText)
    Check "gaps: $case is named, with exit code 1 and a last line that names the fix" ($r.ExitCode -eq 1 -and $r.Output.Contains($cases[$case].Expected) -and $r.Output.TrimEnd().EndsWith($fixLine)) $r.Output
}

# warn: the same gaps as warnings, exit code 0.
$warnFolder = New-Fixture 'warn' ("# NCode.Demo`n" + $body)
$r = Invoke-Readme $warnFolder @('-WarnOnly')
Check 'warn: -WarnOnly prints each gap as a warning, no line naming the fix, and exits 0' ($r.ExitCode -eq 0 -and -not $r.Output.Contains("doesn't follow") -and $r.Output.Contains('Warning: README.md: has no template header block')) $r.Output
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
Check 'fix: -Fix adds the block at the top of a README.md without one, keeping its lines, and a second run finds no gap in the block' ($r.ExitCode -eq 0 -and $added.StartsWith('<!-- template:readme-header -->') -and $added.EndsWith("<!-- /template:readme-header -->`n`n# Old title`n`nOld text.`n") -and $again.Output -notmatch '(?m)^README\.md: .*header block' -and $again.Output.Contains('has no ## Installation section')) "$($r.Output)`n$added"

$loneFolder = New-Fixture 'fix-lone' $good.Replace("<!-- /template:readme-header -->`n", '')
$lone = Read-Text $loneFolder
$r = Invoke-Readme $loneFolder @('-Fix')
Check 'fix: -Fix leaves a README.md whose closing marker is gone byte for byte as it was, names the gap and exits 0' ($r.ExitCode -eq 0 -and (Read-Text $loneFolder) -ceq $lone -and $r.Output.Contains("its header markers aren't one")) $r.Output

# package: each package's own readme, which nuget.org shows, opens with the package header block (ADR-0061).
$packages = New-Fixture 'package' $good
Write-Fixture (Join-Path $packages 'src/NCode.Demo/NCode.Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $packages 'src/NCode.Demo.Abstractions/NCode.Demo.Abstractions.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`">`n  <PropertyGroup>`n    <PackageId>NCode.Demo.Contracts</PackageId>`n  </PropertyGroup>`n</Project>`n"
Write-Fixture (Join-Path $packages 'tests/NCode.Demo.Tests/NCode.Demo.Tests.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $packages 'samples/Demo/Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`">`n  <PropertyGroup>`n    <IsPackable>false</IsPackable>`n  </PropertyGroup>`n</Project>`n"
Write-Fixture (Join-Path $packages '.claude/worktrees/other/src/NCode.Other/NCode.Other.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $packages 'src/NCode.Demo.Analyzers/NCode.Demo.Analyzers.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $packages 'src/NCode.Demo.Analyzers/Directory.Build.props') "<Project>`n  <PropertyGroup>`n    <IsPackable>false</IsPackable>`n  </PropertyGroup>`n</Project>`n"
$r = Invoke-Readme $packages
Check 'package: each package without a readme of its own is a gap, with exit code 1 and the closing line, and no test, unpackable or dot-folder project, or one a Directory.Build.props turns off, is' ($r.ExitCode -eq 1 -and $r.Output.Contains('src/NCode.Demo/README.md: is missing, so the NCode.Demo package ships README.md') -and $r.Output.Contains('src/NCode.Demo.Abstractions/README.md: is missing, so the NCode.Demo.Contracts package ships README.md') -and @([regex]::Matches($r.Output, '(?m)^src/')).Count -eq 2 -and -not $r.Output.Contains('Warning') -and $r.Output.TrimEnd().EndsWith($fixLine)) $r.Output
$r = Invoke-Readme $packages -Actions
Check 'package: under GitHub Actions, a package readme''s gap is an error annotation, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains('::error::src/NCode.Demo/README.md: is missing') -and -not $r.Output.Contains('::warning::')) $r.Output
$r = Invoke-Readme $packages @('-Fix')
Check 'package: -Fix writes no missing package readme, and still names it' ($r.ExitCode -eq 0 -and -not (Test-Path -LiteralPath (Join-Path $packages 'src/NCode.Demo/README.md')) -and -not (Test-Path -LiteralPath (Join-Path $packages 'src/NCode.Demo.Abstractions/README.md')) -and $r.Output.Contains('src/NCode.Demo/README.md: is missing') -and -not $r.Output.Contains('Warning')) $r.Output
$renderFolder = New-Fixture 'render-adds-none' ("# NCode.Demo`n`n## Installation`n`n## Quick start`n`n## Usage`n`n## Project`n`n- [Own](https://example.com/): a link.`n")
Write-Fixture (Join-Path $renderFolder 'src/NCode.Demo/NCode.Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $renderFolder 'src/NCode.Demo/README.md') "# NCode.Demo`n`nThe package's own text.`n"
$renderBefore = (Read-Text $renderFolder) + [IO.File]::ReadAllText((Join-Path $renderFolder 'src/NCode.Demo/README.md'))
$r = Invoke-Readme $renderFolder @('-Render')
Check 'render-adds-none: -Render adds no header, package header or ## Project block, leaving each file byte for byte as it was, and exits 0' ($r.ExitCode -eq 0 -and ((Read-Text $renderFolder) + [IO.File]::ReadAllText((Join-Path $renderFolder 'src/NCode.Demo/README.md'))) -ceq $renderBefore -and $r.Output.Contains('has no template header block')) $r.Output
$demoReadme = Join-Path $packages 'src/NCode.Demo/README.md'
$contractsReadme = Join-Path $packages 'src/NCode.Demo.Abstractions/README.md'
Write-Fixture $demoReadme "# NCode.Demo`r`n`r`nThe package's own text.`r`n"
Write-Fixture $contractsReadme "The contracts.`n"
$r = Invoke-Readme $packages
Check 'package: a package readme without the block is a gap, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains('src/NCode.Demo/README.md: has no template package header block: <!-- template:package-header --> … <!-- /template:package-header --> at its top') -and -not $r.Output.Contains('Warning')) $r.Output
$r = Invoke-Readme $packages @('-Fix')
$badges = '[![CI](https://github.com/NCodeGroup/Demo/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/NCodeGroup/Demo/actions/workflows/ci.yml?query=branch%3Amain) [![Target framework](https://img.shields.io/badge/dynamic/xml?url=https%3A%2F%2Fraw.githubusercontent.com%2FNCodeGroup%2FDemo%2Fmain%2Fsrc%2FNCode.Demo%2FNCode.Demo.csproj&query=%2F%2FTargetFramework%20%7C%20%2F%2FTargetFrameworks&label=target&logo=dotnet&color=512BD4)](https://www.nuget.org/packages/NCode.Demo#supportedframeworks-body-tab) [![Documentation](https://img.shields.io/badge/docs-demo--site.ncode.io-512BD4)](https://demo-site.ncode.io/) [![License](https://img.shields.io/github/license/NCodeGroup/Demo)](https://github.com/NCodeGroup/Demo/blob/main/LICENSE.txt)'
$expected = "<!-- template:package-header -->`r`n# NCode.Demo`r`n`r`n$badges`r`n<!-- /template:package-header -->`r`n`r`n# NCode.Demo`r`n`r`nThe package's own text.`r`n"
$demo = [IO.File]::ReadAllText($demoReadme)
Check 'package: -Fix puts the block at the top of a package readme, Markdown badges with absolute links and no HTML, keeping its lines and CRLF line endings' ($r.ExitCode -eq 0 -and $demo -ceq $expected) "$($r.Output)`n$demo"
$contracts = [IO.File]::ReadAllText($contractsReadme)
Check 'package: the block names the package by its PackageId and links its own project file' ($contracts.StartsWith("<!-- template:package-header -->`n# NCode.Demo.Contracts`n") -and $contracts.Contains('%2Fsrc%2FNCode.Demo.Abstractions%2FNCode.Demo.Abstractions.csproj&') -and $contracts.Contains('(https://www.nuget.org/packages/NCode.Demo.Contracts#supportedframeworks-body-tab)') -and $contracts.EndsWith("<!-- /template:package-header -->`n`nThe contracts.`n")) $contracts
$r = Invoke-Readme $packages
Check 'package: a second run finds no gap' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('Warning')) $r.Output
[IO.File]::WriteAllText($contractsReadme, $contracts.Replace("# NCode.Demo.Contracts`n", "# Contracts`n"))
$r = Invoke-Readme $packages
Check 'package: an edited block is a gap, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains('src/NCode.Demo.Abstractions/README.md: its package header block differs from what the answers render') -and -not $r.Output.Contains('Warning')) $r.Output
$r = Invoke-Readme $packages @('-Render')
Check 'package: -Render renders the edited block again' ($r.ExitCode -eq 0 -and [IO.File]::ReadAllText($contractsReadme) -ceq $contracts -and -not $r.Output.Contains('Warning')) $r.Output
$ownLine = '[![Coverage](https://codecov.io/gh/NCodeGroup/Demo/branch/main/graph/badge.svg)](https://codecov.io/gh/NCodeGroup/Demo)'
$withOwn = $contracts.Replace("<!-- /template:package-header -->`n", "<!-- /template:package-header -->`n$ownLine`n")
[IO.File]::WriteAllText($contractsReadme, $withOwn.Replace("# NCode.Demo.Contracts`n", "# Contracts`n"))
$r = Invoke-Readme $packages @('-Render')
$rendered = [IO.File]::ReadAllText($contractsReadme)
$again = Invoke-Readme $packages @('-Fix')
Check 'package: -Render and -Fix keep the package''s own badge line right below the block, which the check accepts' ($r.ExitCode -eq 0 -and $rendered -ceq $withOwn -and $again.ExitCode -eq 0 -and [IO.File]::ReadAllText($contractsReadme) -ceq $withOwn -and -not $again.Output.Contains('Warning')) "$($r.Output)`n$($again.Output)`n$rendered"
$bareAnswers = [IO.File]::ReadAllText((Join-Path $bare '.copier-answers.yml'))
$barePackages = New-Fixture 'package-bare' (Read-Text $bare) $bareAnswers
Write-Fixture (Join-Path $barePackages 'src/NCode.Demo/NCode.Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $barePackages 'src/NCode.Demo/README.md') "The package's own text.`n"
$r = Invoke-Readme $barePackages @('-Fix')
$bareReadme = [IO.File]::ReadAllText((Join-Path $barePackages 'src/NCode.Demo/README.md'))
Check 'package: without a repository answer, the block is the title alone, with no badge line' ($r.ExitCode -eq 0 -and $bareReadme -ceq "<!-- template:package-header -->`n# NCode.Demo`n<!-- /template:package-header -->`n`nThe package's own text.`n" -and -not $r.Output.Contains('Warning')) "$($r.Output)`n$bareReadme"
$masterPackages = New-Fixture 'package-master' $good ($answers.TrimEnd() + "`ndefault_branch: master`n")
Write-Fixture (Join-Path $masterPackages 'src/NCode.Demo/NCode.Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $masterPackages 'src/NCode.Demo/README.md') "The package's own text.`n"
$r = Invoke-Readme $masterPackages @('-Fix')
$masterReadme = [IO.File]::ReadAllText((Join-Path $masterPackages 'src/NCode.Demo/README.md'))
Check 'package: with default_branch master, the CI, target framework and license badges read master (ADR-0060)' ($r.ExitCode -eq 0 -and $masterReadme.Contains('badge.svg?branch=master)') -and $masterReadme.Contains('ci.yml?query=branch%3Amaster)') -and $masterReadme.Contains('NCodeGroup%2FDemo%2Fmaster%2Fsrc') -and $masterReadme.Contains('/blob/master/LICENSE.txt)') -and -not $masterReadme.Contains('main')) "$($r.Output)`n$masterReadme"
$lone = $demo.Replace("<!-- /template:package-header -->`r`n", '')
[IO.File]::WriteAllText($demoReadme, $lone)
$r = Invoke-Readme $packages @('-Fix')
Check 'package: -Fix leaves a package readme whose closing marker is gone as it was, naming the gap' ($r.ExitCode -eq 0 -and [IO.File]::ReadAllText($demoReadme) -ceq $lone -and $r.Output.Contains("src/NCode.Demo/README.md: its package header markers aren't one") -and -not $r.Output.Contains('Warning')) $r.Output
$fenced = New-Fixture 'package-fenced' $good
Write-Fixture (Join-Path $fenced 'src/NCode.Demo/NCode.Demo.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
$sample = "The package's own text.`n`n``````markdown`n<!-- template:package-header -->`n# Sample`n<!-- /template:package-header -->`n```````n"
Write-Fixture (Join-Path $fenced 'src/NCode.Demo/README.md') $sample
$r = Invoke-Readme $fenced
$f = Invoke-Readme $fenced @('-Fix')
$fencedReadme = [IO.File]::ReadAllText((Join-Path $fenced 'src/NCode.Demo/README.md'))
Check 'package: markers inside a fenced sample don''t count: the readme has no block, and -Fix adds it at the top, leaving the sample as it was' ($r.ExitCode -eq 1 -and $r.Output.Contains('src/NCode.Demo/README.md: has no template package header block') -and -not $r.Output.Contains('Warning') -and $fencedReadme.StartsWith("<!-- template:package-header -->`n# NCode.Demo`n") -and $fencedReadme.EndsWith("<!-- /template:package-header -->`n`n$sample") -and -not $f.Output.Contains('Warning')) "$($r.Output)`n$($f.Output)`n$fencedReadme"
# A project file under artifacts/ or a folder Git ignores is a build's output, never a package (#673).
$built = New-Fixture 'package-build-output' $good
Write-Fixture (Join-Path $built 'artifacts/xml-examples/Examples.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $built 'generated/Gen/Gen.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`" />`n"
Write-Fixture (Join-Path $built '.gitignore') "generated/`n"
git -C $built init -q
if ($LASTEXITCODE) { throw "git init failed in $built" }
$r = Invoke-Readme $built
Check 'package: a project file under artifacts/ or a folder Git ignores is no package, so the check passes' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('artifacts/') -and -not $r.Output.Contains('generated/')) $r.Output
# A project file MSBuild can't load fails the check, which names the project and the error MSBuild wrote.
$unreadable = New-Fixture 'package-unreadable' $good
Write-Fixture (Join-Path $unreadable 'src/NCode.Demo.Broken/NCode.Demo.Broken.csproj') "<Project Sdk=`"Microsoft.NET.Sdk`">`n  <PropertyGroup>`n"
$r = Invoke-Readme $unreadable
$flat = $r.Output -replace '\s*\r?\n\s*\|?\s*', ' '
Check 'package: a project file MSBuild can''t load fails the check with exit code 1, naming the project and the error MSBuild wrote' ($r.ExitCode -eq 1 -and $flat -match 'Couldn''t read IsPackable from src[\\/]NCode\.Demo\.Broken[\\/]NCode\.Demo\.Broken\.csproj: dotnet msbuild exited with code 1\. .*error MSB4025') $r.Output

# project: the ## Project list's block, whose gaps fail the check (ADR-0061).
$projectStart = $good.IndexOf('<!-- template:readme-project -->')
$projectStop = $good.IndexOf('<!-- /template:readme-project -->') + '<!-- /template:readme-project -->'.Length
$projectBlock = $good.Substring($projectStart, $projectStop - $projectStart)
$ownLinks = "- [CONTRIBUTING.md](CONTRIBUTING.md): how to build.`n- [Codecov](https://codecov.io/gh/NCodeGroup/Demo): the coverage."
$projectFolder = New-Fixture 'project-none' $good.Replace($projectBlock, $ownLinks)
$r = Invoke-Readme $projectFolder
Check 'project: a ## Project section without the block is a gap, with exit code 1 and the closing line' ($r.ExitCode -eq 1 -and $r.Output.Contains('README.md: has no template project list block: <!-- template:readme-project --> … <!-- /template:readme-project --> right below ## Project') -and -not $r.Output.Contains('Warning') -and $r.Output.TrimEnd().EndsWith($fixLine)) $r.Output
$r = Invoke-Readme $projectFolder @('-Fix')
$fixedProject = Read-Text $projectFolder
$again = Invoke-Readme $projectFolder
Check 'project: -Fix adds the block right below ## Project, keeping the old links below it, and a second run finds no gap' ($r.ExitCode -eq 0 -and $fixedProject.Contains("## Project`n`n$projectBlock`n`n$ownLinks") -and $again.ExitCode -eq 0 -and -not $again.Output.Contains('Warning')) "$($r.Output)`n$fixedProject"
$projectFolder = New-Fixture 'project-edited' $good.Replace('report a bug or ask for a feature.', 'report a bug.')
$r = Invoke-Readme $projectFolder
Check 'project: an edited block is a gap, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains('README.md: its project list block differs from what the answers render') -and -not $r.Output.Contains('Warning')) $r.Output
$r = Invoke-Readme $projectFolder @('-Render')
Check 'project: -Render renders the edited block again' ($r.ExitCode -eq 0 -and (Read-Text $projectFolder) -ceq $good) $r.Output
$projectFolder = New-Fixture 'project-moved' $good.Replace("$projectBlock`n", '').Replace("## Usage`n", "## Usage`n`n$projectBlock`n")
$r = Invoke-Readme $projectFolder
Check 'project: a block outside ## Project is a gap, with exit code 1' ($r.ExitCode -eq 1 -and $r.Output.Contains("README.md: its project list block isn't in its ## Project section") -and -not $r.Output.Contains('Warning')) $r.Output

# changelog: the ## Project block's changelog line links CHANGELOG.md once it exists and speaks of a pre-release catalog
# only while the Landing section says untracked, before and after the first stable version is tagged.
$preLine = 'in the Keep a Changelog format, what the product does until its first stable release, and what changed in each release from then on.'
$trackedLine = 'in the Keep a Changelog format, what changed in each release.'
$changelogCases = [ordered]@{
    'pre-release without a changelog' = @{ Pre = 'untracked'; File = $false; Tag = ''; Line = "- ``CHANGELOG.md``: $preLine The first plan creates it." }
    'pre-release with a changelog' = @{ Pre = 'untracked'; File = $true; Tag = ''; Line = "- [CHANGELOG.md](CHANGELOG.md): $preLine" }
    'tracked without a changelog' = @{ Pre = 'tracked'; File = $false; Tag = ''; Line = "- ``CHANGELOG.md``: $trackedLine The first plan creates it." }
    'tracked with a changelog' = @{ Pre = 'tracked'; File = $true; Tag = ''; Line = "- [CHANGELOG.md](CHANGELOG.md): $trackedLine" }
    'untracked with a 1.0.0 tag and a changelog' = @{ Pre = 'untracked'; File = $true; Tag = 'v1.0.0'; Line = "- [CHANGELOG.md](CHANGELOG.md): $preLine" }
    'untracked, rendered before its first stable tag' = @{ Pre = 'untracked'; File = $true; Tag = 'v0.9.0'; Later = 'v1.0.0'; Line = "- [CHANGELOG.md](CHANGELOG.md): $preLine" }
}
foreach ($case in $changelogCases.Keys) {
    $c = $changelogCases[$case]
    $folder = New-Fixture "changelog-$($case -replace '[^A-Za-z0-9]+', '-')" $good $answers ($agentsText.Replace('- pre-release: untracked', "- pre-release: $($c.Pre)"))
    if ($c.File) { Write-Fixture (Join-Path $folder 'CHANGELOG.md') "# Changelog`n" }
    if ($c.Tag) {
        & git -C $folder init -q
        & git -C $folder -c user.name=Test -c user.email=test@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m Start
        & git -C $folder tag $c.Tag
    }
    $first = Invoke-Readme $folder @('-Render')
    if ($c.Later) { & git -C $folder tag $c.Later }
    $second = Invoke-Readme $folder
    $readme = Read-Text $folder
    Check "changelog: $case renders its line, and the check then passes" ($first.ExitCode -eq 0 -and $readme.Contains("`n$($c.Line)`n") -and @([regex]::Matches($readme, '(?m)^- (`CHANGELOG\.md`|\[CHANGELOG\.md\])')).Count -eq 1 -and $second.ExitCode -eq 0) "$($first.Output)`n$($second.Output)`n$readme"
}

# badges: a library's own badges in a centred paragraph right below the header block pass the check and survive -Fix
# (ADR-0061).
$ownBadges = "<p align=`"center`">`n  <a href=`"https://codecov.io/gh/NCodeGroup/Demo`"><img alt=`"Coverage`" src=`"https://codecov.io/gh/NCodeGroup/Demo/branch/main/graph/badge.svg`"></a>`n</p>"
$withBadges = $good.Replace("<!-- /template:readme-header -->`n", "<!-- /template:readme-header -->`n`n$ownBadges`n")
$badgeFolder = New-Fixture 'own-badges' $withBadges.Replace('alt="CI"', 'alt="Build"')
$before = Invoke-Readme $badgeFolder
$r = Invoke-Readme $badgeFolder @('-Fix')
$again = Invoke-Readme $badgeFolder
Check 'badges: -Fix renders an edited block again and keeps the library''s own badge paragraph right below it, which the check accepts' ($before.ExitCode -eq 1 -and $r.ExitCode -eq 0 -and (Read-Text $badgeFolder) -ceq $withBadges -and $again.ExitCode -eq 0 -and -not $again.Output.Contains('Warning')) "$($r.Output)`n$($again.Output)"

# not-library: a Python project has nothing to check.
$r = Invoke-Readme (New-Fixture 'python' "# Demo`n" "stack: python`nproject_name: Demo`n")
Check 'not-library: a project that isn''t a .NET library has nothing to check' ($r.ExitCode -eq 0 -and $r.Output.Contains('Not a .NET library')) $r.Output

''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "README layout check tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'README layout check tests: PASSED'
exit 0
