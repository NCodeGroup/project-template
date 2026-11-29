# Copyright (c) 2026 Marcin Polewski
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
    Check that a .NET library's README.md and its packages' readmes follow the template's layout.

.DESCRIPTION
    From the project template; template updates replace this file (the template's ADR-0055 and ADR-0059). A .NET
    library's README.md (stack dotnet, nuget_package true in .copier-answers.yml) opens with a header the template
    renders from the answers between the lines <!-- template:readme-header --> and <!-- /template:readme-header -->: the
    package icon, the title, the description and one row of badges, NuGet version and downloads, CI, target framework,
    documentation, license, OpenSSF Scorecard and OpenSSF Best Practices, each only when its answer is set. Below it come
    a few paragraphs on what the library is for, then ## Installation, ## Quick start and ## Usage, the project's own
    sections, and ## Project.

    Each package ships the README.md beside its project file as the readme nuget.org shows. A package is a .csproj
    outside a folder whose name starts with a dot and outside bin, obj and node_modules, whose name doesn't end in .Tests
    and that doesn't set IsPackable to false; its id is its PackageId, or else the file's name. Its readme opens with the
    package header block, between <!-- template:package-header --> and <!-- /template:package-header -->: the package id
    as a # title and one Markdown line of badges, CI, the package's own target framework, documentation and license,
    each only when its answer is set. It is plain Markdown, because nuget.org renders only part of README.md's HTML and
    shows images only from the hosts it allows. Below it come what the package is for, how to install it and an example.

    Each block is the template's, and every update renders it again; every other line is the project's.

    The check names each gap on a line of its own, "<file>: <gap>". In README.md: no README.md, no block, a block that
    differs from what the answers render, a blank repository answer, which leaves the header without its CI, target
    framework, license and Scorecard badges, a missing section, and sections out of order. A heading inside a ``` or ~~~
    fence doesn't count: a fence closes only on a line that holds a run of its character at least as long as the one that
    opened it, and one that never closes runs to the end of the file. In a package readme: no readme, so the package
    ships README.md and its HTML header, no block, or a block that differs. Markers that aren't one opening line followed
    by one closing line are a gap too. A package readme's gaps are warnings, "Warning: <file>: <gap>", for one template
    release before they fail CI (the template's ADR-0059). Under GitHub Actions each gap is an ::error:: or ::warning::
    annotation. It exits 1 when README.md has a gap, ending with a line that names the fix, ./.template/Test-Readme.ps1
    -Fix for the header block and /plan-template-update for the rest, else 0; with -WarnOnly it prints every gap as a
    warning and exits 0. Outside a .NET library there is nothing to check.

    With -Fix, it renders each block again between its markers, puts the header block at the top of a README.md that
    has none and the package header block at the top of a package readme that has none, and leaves a file alone whose
    markers aren't a pair, naming that gap, keeping every other line, the file's line endings and its final newline; then
    it prints the gaps left and exits 0. It writes no missing readme, which needs the project's own words. With -Render,
    which .template/Update-Project.ps1 runs on every update, it only renders each block again between its markers, adds
    none, and exits 0. template/README.md.jinja renders the same README.md header for a new library; the template's
    tests/Test-Readme.ps1 checks that the two agree.

.PARAMETER Root
    The repository root. Defaults to the folder above this script's.

.PARAMETER Fix
    Render each block again, and add the header blocks a README.md or a package readme lacks.

.PARAMETER Render
    Render each block again between its markers, adding none, as each update does.

.PARAMETER WarnOnly
    Print each gap as a warning and exit 0.

.EXAMPLE
    ./.template/Test-Readme.ps1

.EXAMPLE
    ./.template/Test-Readme.ps1 -Fix
#>
[CmdletBinding()]
param(
    [string]$Root = (Split-Path -Parent $PSScriptRoot),
    [switch]$Fix,
    [switch]$Render,
    [switch]$WarnOnly
)
$ErrorActionPreference = 'Stop'
$Root = [IO.Path]::GetFullPath($Root)
$begin = '<!-- template:readme-header -->'
$end = '<!-- /template:readme-header -->'
$packageBegin = '<!-- template:package-header -->'
$packageEnd = '<!-- /template:package-header -->'
$sections = 'Installation', 'Quick start', 'Usage', 'Project'

# An answer from .copier-answers.yml. PyYAML, which writes the file, folds a long value over several lines, each
# continuation line indented, and quotes some values: the lines are joined with one space and the quotes removed.
function Get-Answer([string]$Key) {
    $answers = Join-Path $Root '.copier-answers.yml'
    if (-not (Test-Path -LiteralPath $answers)) { return }
    $lines = @(Get-Content -LiteralPath $answers)
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch "^${Key}:(?:\s+(.*?))?\s*$") { continue }
        $parts = @($Matches[1])
        for ($j = $i + 1; $j -lt $lines.Count -and $lines[$j] -match '^\s+\S' -and $lines[$j] -notmatch '^\s*-\s'; $j++) { $parts += $lines[$j].Trim() }
        $value = ($parts | Where-Object { $_ }) -join ' '
        if ($value.Length -ge 2 -and $value.StartsWith("'") -and $value.EndsWith("'")) { return $value.Substring(1, $value.Length - 2).Replace("''", "'") }
        if ($value.Length -ge 2 -and $value.StartsWith('"') -and $value.EndsWith('"')) { return $value.Substring(1, $value.Length - 2).Replace('\"', '"').Replace('\\', '\') }
        return $value
    }
}

# The target framework badge's image: shields.io reads the TargetFramework or TargetFrameworks of the project file.
function Get-TargetFrameworkImage([string]$Repository, [string]$Project) {
    $raw = [uri]::EscapeDataString("https://raw.githubusercontent.com/$Repository/main/$Project")
    "https://img.shields.io/badge/dynamic/xml?url=$raw&query=%2F%2FTargetFramework%20%7C%20%2F%2FTargetFrameworks&label=target&logo=dotnet&color=512BD4"
}

# The documentation badge's image: shields.io reads - and _ as separators, so a host's own are doubled.
function Get-DocsImage([string]$Docs) {
    $host_ = ($Docs -replace '^https?://|/.*$', '').Replace('-', '--').Replace('_', '__')
    "https://img.shields.io/badge/docs-$host_-512BD4"
}

# The header's lines, as template/README.md.jinja renders them: change both together.
function Get-ReadmeHeader {
    $name = Get-Answer 'project_name'
    $description = Get-Answer 'project_description'
    $icon = Get-Answer 'package_icon'
    $author = Get-Answer 'author_name'
    $repository = Get-Answer 'repository'
    $docs = Get-Answer 'docs_url'
    $mainProject = Get-Answer 'main_project'
    $license = Get-Answer 'license'
    $bestPractices = Get-Answer 'best_practices_project'
    $id = "$mainProject" -replace '^.*/|\.csproj$', ''
    $begin
    if ($icon) {
        '<p align="center">'
        "  <img src=`"$icon`" alt=`"$author`" width=`"96`" height=`"96`">"
        '</p>'
        ''
    }
    "<h1 align=`"center`">$name</h1>"
    if ($description) {
        ''
        '<p align="center">'
        "  $description"
        '</p>'
    }
    ''
    '<p align="center">'
    "  <a href=`"https://www.nuget.org/packages/$id/`"><img alt=`"NuGet version`" src=`"https://img.shields.io/nuget/v/${id}?logo=nuget`"></a>"
    "  <a href=`"https://www.nuget.org/packages/$id/`"><img alt=`"NuGet downloads`" src=`"https://img.shields.io/nuget/dt/${id}?logo=nuget`"></a>"
    if ($repository) {
        "  <a href=`"https://github.com/$repository/actions/workflows/ci.yml?query=branch%3Amain`"><img alt=`"CI`" src=`"https://github.com/$repository/actions/workflows/ci.yml/badge.svg?branch=main`"></a>"
        "  <a href=`"https://www.nuget.org/packages/$id#supportedframeworks-body-tab`"><img alt=`"Target framework`" src=`"$(Get-TargetFrameworkImage $repository $mainProject)`"></a>"
    }
    if ($docs) {
        "  <a href=`"$docs`"><img alt=`"Documentation`" src=`"$(Get-DocsImage $docs)`"></a>"
    }
    if ($repository -and $license -cin 'Apache-2.0', 'MIT', 'Proprietary') {
        "  <a href=`"LICENSE.txt`"><img alt=`"License`" src=`"https://img.shields.io/github/license/$repository`"></a>"
    }
    if ($repository) {
        "  <a href=`"https://scorecard.dev/viewer/?uri=github.com/$repository`"><img alt=`"OpenSSF Scorecard`" src=`"https://api.scorecard.dev/projects/github.com/$repository/badge`"></a>"
    }
    if ($bestPractices) {
        "  <a href=`"https://www.bestpractices.dev/projects/$bestPractices`"><img alt=`"OpenSSF Best Practices`" src=`"https://www.bestpractices.dev/projects/$bestPractices/badge`"></a>"
    }
    '</p>'
    $end
}

# A package readme's header lines: the package id and one Markdown line of the badges nuget.org shows, from hosts it
# allows, each linking to an absolute address, since nuget.org resolves no relative link.
function Get-PackageHeader([pscustomobject]$Package) {
    $repository = Get-Answer 'repository'
    $docs = Get-Answer 'docs_url'
    $license = Get-Answer 'license'
    $badges = @(
        if ($repository) {
            "[![CI](https://github.com/$repository/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/$repository/actions/workflows/ci.yml?query=branch%3Amain)"
            "[![Target framework]($(Get-TargetFrameworkImage $repository $Package.Project))](https://www.nuget.org/packages/$($Package.Id)#supportedframeworks-body-tab)"
        }
        if ($docs) { "[![Documentation]($(Get-DocsImage $docs))]($docs)" }
        if ($repository -and $license -cin 'Apache-2.0', 'MIT', 'Proprietary') {
            "[![License](https://img.shields.io/github/license/$repository)](https://github.com/$repository/blob/main/LICENSE.txt)"
        }
    )
    $packageBegin
    "# $($Package.Id)"
    if ($badges.Count) {
        ''
        $badges -join ' '
    }
    $packageEnd
}

# Each package: its id, its project file and its readme, relative to the root with / separators, and the readme's full
# path. A project file at the root shares README.md, which the check reads as README.md, so it is left out.
function Get-PackageProject {
    $folders = [Collections.Generic.Queue[string]]::new()
    $folders.Enqueue($Root)
    $packages = [Collections.Generic.List[object]]::new()
    while ($folders.Count) {
        foreach ($item in @(Get-ChildItem -LiteralPath $folders.Dequeue() -Force)) {
            if ($item.PSIsContainer) {
                if (-not $item.LinkType -and -not $item.Name.StartsWith('.') -and $item.Name -notin 'bin', 'obj', 'node_modules') { $folders.Enqueue($item.FullName) }
                continue
            }
            if ($item.Extension -ne '.csproj' -or $item.BaseName.EndsWith('.Tests')) { continue }
            $project = Get-Content -LiteralPath $item.FullName -Raw
            if ($project -match '<IsPackable>\s*false\s*</IsPackable>') { continue }
            $relative = [IO.Path]::GetRelativePath($Root, $item.FullName).Replace('\', '/')
            if (-not $relative.Contains('/')) { continue }
            $packages.Add([pscustomobject]@{
                    Id      = $(if ($project -match '<PackageId>\s*([^<\s]+)\s*</PackageId>') { $Matches[1] } else { $item.BaseName })
                    Project = $relative
                    Path    = $relative.Substring(0, $relative.LastIndexOf('/')) + '/README.md'
                    Full    = Join-Path $item.DirectoryName 'README.md'
                })
        }
    }
    $packages | Sort-Object Project
}

# A file's text as lines, without the empty string a final newline leaves after the split, with what it takes to write
# the lines back the same way: its line ending and whether it ends with one.
function Read-Doc([string]$Path) {
    $text = Get-Content -LiteralPath $Path -Raw
    if ($null -eq $text) { $text = '' }
    $lines = @($text -split '\r?\n')
    $finalNewline = $text.EndsWith("`n")
    if ($finalNewline) { $lines = @($lines | Select-Object -SkipLast 1) }
    [pscustomobject]@{ Path = $Path; Text = $text; Lines = $lines; FinalNewline = $finalNewline; Newline = $(if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }) }
}

# Writes lines back to a file read with Read-Doc, keeping its line endings and final newline, and only when they changed.
function Write-Doc([pscustomobject]$Doc, [string[]]$Lines, [switch]$FinalNewline) {
    $out = ($Lines -join $Doc.Newline) + $(if ($Doc.FinalNewline -or $FinalNewline) { $Doc.Newline } else { '' })
    if ($out -cne $Doc.Text) { [IO.File]::WriteAllText($Doc.Path, $out, [Text.UTF8Encoding]::new($false)) }
}

# Where a file's markers are: State none without either marker, pair for one opening marker line and one closing marker
# line after it, with their indexes, and broken for anything else, such as a lone or a doubled marker.
function Get-MarkerState([string[]]$Lines, [string]$Begin, [string]$End) {
    $opening = @(for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -ceq $Begin) { $i } })
    $closing = @(for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -ceq $End) { $i } })
    if (-not $opening.Count -and -not $closing.Count) { return [pscustomobject]@{ State = 'none' } }
    if ($opening.Count -eq 1 -and $closing.Count -eq 1 -and $closing[0] -gt $opening[0]) { return [pscustomobject]@{ State = 'pair'; First = $opening[0]; Last = $closing[0] } }
    [pscustomobject]@{ State = 'broken' }
}

# The lines with the block between a pair of markers replaced by $Block.
function Join-Block([string[]]$Lines, [pscustomobject]$Markers, [string[]]$Block) {
    , (@(if ($Markers.First -gt 0) { $Lines[0..($Markers.First - 1)] }) + $Block + @(if ($Markers.Last -lt $Lines.Count - 1) { $Lines[($Markers.Last + 1)..($Lines.Count - 1)] }))
}

# The gap in a block, a phrase that follows "<file>: ", or nothing: no markers, markers that aren't a pair, or a block
# that differs from what the answers render.
function Get-BlockGap([string[]]$Lines, [string]$Begin, [string]$End, [string[]]$Block, [string]$Name, [string]$Where) {
    $markers = Get-MarkerState $Lines $Begin $End
    if ($markers.State -eq 'none') {
        "has no template $Name block: $Begin … $End $Where; ./.template/Test-Readme.ps1 -Fix adds it"
    }
    elseif ($markers.State -eq 'broken') {
        "its $Name markers aren't one $Begin line followed by one $End line; put them back, then ./.template/Test-Readme.ps1 -Fix renders the block again"
    }
    elseif (($Lines[$markers.First..$markers.Last] -join "`n") -cne ($Block -join "`n")) {
        "its $Name block differs from what the answers render; ./.template/Test-Readme.ps1 -Fix renders it again"
    }
}

# The gaps in README.md's lines, each a phrase that follows "README.md: ".
function Get-ReadmeGap([string[]]$Lines, [string[]]$Header) {
    Get-BlockGap $Lines $begin $end $Header 'header' 'at its top'
    if (-not (Get-Answer 'repository')) {
        "the repository answer is blank, so the header has no CI, target framework, license or Scorecard badge: run .\.template\Update-Project.ps1 -Data @{ repository = '<Owner/Name>' }"
    }
    $found = [Collections.Generic.List[string]]::new()
    # A fence opens with a run of three or more ` or ~ and closes on a line that holds only a run of the same character at
    # least as long, as CommonMark has it; one that never closes runs to the end of the file.
    $fence = $null
    foreach ($line in $Lines) {
        if ($fence) {
            if ($line -match '^\s{0,3}(`{3,}|~{3,})\s*$' -and $Matches[1][0] -eq $fence.Char -and $Matches[1].Length -ge $fence.Length) { $fence = $null }
            continue
        }
        if ($line -match '^\s{0,3}(`{3,}|~{3,})') {
            $fence = @{ Char = $Matches[1][0]; Length = $Matches[1].Length }
            continue
        }
        if ($line -cmatch '^## (.+?)\s*$' -and $Matches[1] -cin $sections) { $found.Add($Matches[1]) }
    }
    foreach ($section in $sections) { if ($section -cnotin $found) { "has no ## $section section" } }
    $order = @($found | Select-Object -Unique)
    $expected = @($sections | Where-Object { $_ -cin $order })
    if (($order -join "`n") -cne ($expected -join "`n")) {
        "its sections ## Installation, ## Quick start, ## Usage and ## Project aren't in that order"
    }
}

if ((Get-Answer 'stack') -ne 'dotnet' -or (Get-Answer 'nuget_package') -ne 'true') {
    'Not a .NET library: README.md has no layout to check.'
    exit 0
}

# Each gap: the file it is in, relative to the root, the phrase, and whether it is a warning for now (ADR-0059).
$gaps = [Collections.Generic.List[object]]::new()
function Add-Gap([string]$Path, [string[]]$Text, [switch]$Warn) {
    foreach ($phrase in $Text) { if ($phrase) { $gaps.Add([pscustomobject]@{ Path = $Path; Text = $phrase; Warn = [bool]$Warn }) } }
}

$readme = Join-Path $Root 'README.md'
$header = @(Get-ReadmeHeader)
if (-not (Test-Path -LiteralPath $readme -PathType Leaf)) { Add-Gap 'README.md' 'is missing' }
else {
    $doc = Read-Doc $readme
    $lines = $doc.Lines
    $markers = Get-MarkerState $lines $begin $end
    # Markers that aren't a pair leave no block to render again: the file stays as it is, and the gap says so.
    if (($Fix -or $Render) -and $markers.State -eq 'pair') { $lines = Join-Block $lines $markers $header; Write-Doc $doc $lines }
    elseif ($Fix -and $markers.State -eq 'none') { $lines = $header + @('') + $lines; Write-Doc $doc $lines -FinalNewline }
    Add-Gap 'README.md' @(Get-ReadmeGap $lines $header)
}

foreach ($package in @(Get-PackageProject)) {
    if (-not (Test-Path -LiteralPath $package.Full -PathType Leaf)) {
        Add-Gap $package.Path "is missing, so the $($package.Id) package ships README.md, whose HTML header nuget.org renders only in part: write it, then ./.template/Test-Readme.ps1 -Fix puts the package header block at its top" -Warn
        continue
    }
    $packageHeader = @(Get-PackageHeader $package)
    $doc = Read-Doc $package.Full
    $lines = $doc.Lines
    $markers = Get-MarkerState $lines $packageBegin $packageEnd
    if (($Fix -or $Render) -and $markers.State -eq 'pair') { $lines = Join-Block $lines $markers $packageHeader; Write-Doc $doc $lines }
    elseif ($Fix -and $markers.State -eq 'none') { $lines = $packageHeader + @('') + $lines; Write-Doc $doc $lines -FinalNewline }
    Add-Gap $package.Path @(Get-BlockGap $lines $packageBegin $packageEnd $packageHeader 'package header' 'at its top') -Warn
}

$actions = $env:GITHUB_ACTIONS -eq 'true'
foreach ($gap in $gaps) {
    $prefix = if ($gap.Warn -or $WarnOnly) { if ($actions) { '::warning::' } else { 'Warning: ' } } elseif ($actions) { '::error::' } else { '' }
    "$prefix$($gap.Path): $($gap.Text)"
}
$errors = @($gaps | Where-Object { -not $_.Warn })
if (-not $errors.Count) { 'README.md follows the .NET library layout.' }
elseif (-not $WarnOnly) {
    "README.md doesn't follow the .NET library layout (the template's ADR-0055): ./.template/Test-Readme.ps1 -Fix renders its header block, and /plan-template-update plans the step that adds or reorders its sections, keeping the project's own text."
}
exit $(if ($errors.Count -and -not $WarnOnly -and -not $Fix -and -not $Render) { 1 } else { 0 })
