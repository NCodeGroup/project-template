<#
.SYNOPSIS
    Test that an update renders a .NET library's README header block again and names the README's gaps.

.DESCRIPTION
    Renders .NET libraries from a v0.1.0 snapshot of the working tree (tests/New-TemplateSnapshot.ps1) and updates each
    to a v0.2.0 that changes one template-owned file, with the project's own .template/Update-Project.ps1 (the template's
    ADR-0055). Prints PASS or FAIL per check and exits 1 on any failure. Needs Copier, on PATH or through uvx, and Git.
      rerender    A library whose header block and ## Project block were edited by hand, whose ## Usage section has a
                  paragraph of its own and whose ## Project section has a link of its own below the block, updated
                  with a new project_description, commits the update; the header holds the new description and not
                  the hand edit, the ## Project block is rendered again, every other line is as it was, and README.md
                  is listed as modified.
      no-markers  A library whose README.md has no block commits the update with README.md byte for byte as it was,
                  and the update names the missing block and /plan-template-update.
      no-markers-actions The same update under GitHub Actions (GITHUB_ACTIONS=true) names the gaps in its note without
                  ::error:: workflow commands.
      repository  A library without a repository answer, whose origin remote is on GitHub, records that repository.
      lone-marker A library whose README.md lost its closing marker commits the update with README.md as it was, and
                  the note names the markers.
      clean       An untouched library's update prints no README note.
      package     A library whose package readme's header block was edited by hand gets it rendered again, keeping the
                  readme's own lines; a package readme without the block is left as it was, and the note names it
                  (the template's ADR-0061).
      render-fails A v0.3.0 whose .template/Test-Readme.ps1 only exits 3 makes the block render fail: the update exits
                  1, names the failure and leaves the library at its commit, with a clean status.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-readme-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdateReadme.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-readme-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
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
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}
function Read-Text([string]$Path) { [IO.File]::ReadAllText($Path) }

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'
$null = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl
# v0.2.0 changes one template-owned file, so each update has something to do.
$record = Join-Path $tpl 'template/docs/decisions/project-template/0001-conventions-and-lessons-live-in-the-repository.md'
[IO.File]::AppendAllText($record, "`n<!-- v0.2.0 -->`n")
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'v0.2.0'; Invoke-Git tag v0.2.0 }
finally { Pop-Location }

# Renders a library from v0.1.0, lets $Edit change it, and commits it.
function New-Library([string]$Name, [string[]]$Data, [scriptblock]$Edit) {
    $folder = Join-Path $Work $Name
    Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data project_name=NCode.Demo --data stack=dotnet --data nuget_package=true --data csharp_format=false --data 'workflow_tools=[claude]' @Data $tpl $folder | Out-Null
    Push-Location $folder
    try { Invoke-Git init -q -b main; if ($Edit) { $null = & $Edit $folder }; Invoke-Git add -A; Invoke-Git commit -q -m 'Render project-template v0.1.0' }
    finally { Pop-Location }
    $folder
}
# Runs a project's own update script, collecting its output and its exit code, or -1 when it throws.
function Invoke-Update([string]$Project, [hashtable]$Data = @{}) {
    $lines = [Collections.Generic.List[string]]::new()
    Push-Location $Project
    try { & (Join-Path $Project '.template\Update-Project.ps1') -Data $Data *>&1 | ForEach-Object { $lines.Add("$_") }; $code = $LASTEXITCODE }
    catch { $lines.Add("THROWN: $_"); $code = -1 }
    finally { Pop-Location }
    [pscustomobject]@{ ExitCode = $code; Output = ($lines -join "`n"); Status = (git -C $Project status --porcelain) }
}
$committed = 'Committed "Update from project-template v0.2.0"'
$note = "README.md doesn't follow the .NET library layout yet"
$end = '<!-- /template:readme-header -->'

# rerender: the block is the template's, every other line the project's.
$edited = New-Library 'rerender' @('--data', 'repository=NCodeGroup/Demo', '--data', 'project_description=Old.') {
    param($Folder)
    $readme = Join-Path $Folder 'README.md'
    $text = (Read-Text $readme).Replace('alt="CI"', 'alt="Build"').Replace("## Usage`n", "## Usage`n`nThe project's own paragraph.`n")
    $text = $text.Replace('report a bug or ask for a feature.', 'report a bug.').Replace('<!-- /template:readme-project -->', "<!-- /template:readme-project -->`n- [Codecov](https://codecov.io/gh/NCodeGroup/Demo): the coverage.")
    [IO.File]::WriteAllText($readme, $text)
}
$before = Read-Text (Join-Path $edited 'README.md')
$r = Invoke-Update $edited @{ project_description = 'Updated.' }
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
$after = Read-Text (Join-Path $edited 'README.md')
Check 'rerender: a library with an edited header block commits the update without a conflict' ($r.ExitCode -eq 0 -and $r.Output.Contains($committed) -and -not $r.Status) $detail
Check 'rerender: the block holds the new description and not the hand edit' ($after.Contains("  Updated.`n") -and -not $after.Contains('  Old.') -and $after.Contains('alt="CI"') -and -not $after.Contains('alt="Build"')) $after
Check 'rerender: the ## Project block is rendered again, and the project''s own link below it kept' ($after.Contains('report a bug or ask for a feature.') -and -not $after.Contains('report a bug.') -and $after.Contains("<!-- /template:readme-project -->`n- [Codecov](https://codecov.io/gh/NCodeGroup/Demo): the coverage.")) $after
Check 'rerender: every line outside the blocks is as it was' ($after.Substring($after.IndexOf($end)) -ceq $before.Substring($before.IndexOf($end)).Replace('report a bug.', 'report a bug or ask for a feature.') -and $after.Contains("The project's own paragraph.")) $after
Check 'rerender: lists README.md as modified, and prints no README note' ($r.Output -match '(?m)^  modified  README\.md\r?$' -and -not $r.Output.Contains($note)) $detail

# no-markers: a README.md without the block is the project's alone.
$old = New-Library 'no-markers' @('--data', 'repository=NCodeGroup/Demo') { param($Folder) [IO.File]::WriteAllText((Join-Path $Folder 'README.md'), "# Old README`n") }
$r = Invoke-Update $old
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'no-markers: a library whose README.md has no block commits the update, and README.md is byte for byte as it was' ($r.ExitCode -eq 0 -and $r.Output.Contains($committed) -and -not $r.Status -and (Read-Text (Join-Path $old 'README.md')) -ceq "# Old README`n") $detail
Check 'no-markers: the update names the missing block and /plan-template-update' ($r.Output.Contains($note) -and $r.Output.Contains('has no template header block') -and $r.Output.Contains('has no ## Installation section') -and $r.Output.Contains('/plan-template-update')) $detail

# no-markers-actions: under GitHub Actions the note words the gaps itself, with no workflow command in them.
$oldActions = New-Library 'no-markers-actions' @('--data', 'repository=NCodeGroup/Demo') { param($Folder) [IO.File]::WriteAllText((Join-Path $Folder 'README.md'), "# Old README`n") }
$actionsBefore = $env:GITHUB_ACTIONS
try { $env:GITHUB_ACTIONS = 'true'; $r = Invoke-Update $oldActions }
finally { $env:GITHUB_ACTIONS = $actionsBefore }
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'no-markers-actions: under GitHub Actions the update names the gaps in its note, without workflow commands' ($r.ExitCode -eq 0 -and $r.Output.Contains($note) -and $r.Output.Contains('  README.md: has no template header block') -and -not $r.Output.Contains('::error::')) $detail

# repository: taken from a GitHub origin when the answers have none.
$noRepository = New-Library 'repository' @() { Invoke-Git remote add origin https://github.com/NCodeGroup/Demo.git }
$r = Invoke-Update $noRepository
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
$answers = Read-Text (Join-Path $noRepository '.copier-answers.yml')
Check 'repository: a library without the answer records the repository its GitHub origin names, and its header links it' ($r.ExitCode -eq 0 -and $answers -match '(?m)^repository: NCodeGroup/Demo\r?$' -and (Read-Text (Join-Path $noRepository 'README.md')).Contains('https://github.com/NCodeGroup/Demo/actions/workflows/ci.yml') -and -not $r.Output.Contains($note)) "$detail`n$answers"

# lone-marker: a README.md whose closing marker is gone holds no block to render again.
$loneMarker = New-Library 'lone-marker' @('--data', 'repository=NCodeGroup/Demo') {
    param($Folder)
    $readme = Join-Path $Folder 'README.md'
    [IO.File]::WriteAllText($readme, (Read-Text $readme).Replace("$end`n", ''))
}
$before = Read-Text (Join-Path $loneMarker 'README.md')
$r = Invoke-Update $loneMarker
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'lone-marker: a library whose README.md lost its closing marker commits the update, README.md byte for byte as it was, and the note names the markers' ($r.ExitCode -eq 0 -and $r.Output.Contains($committed) -and -not $r.Status -and (Read-Text (Join-Path $loneMarker 'README.md')) -ceq $before -and $r.Output.Contains($note) -and $r.Output.Contains("its header markers aren't one")) $detail

# clean: nothing to say about a README.md that follows the layout.
$clean = New-Library 'clean' @('--data', 'repository=NCodeGroup/Demo')
$r = Invoke-Update $clean
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'clean: an untouched library commits the update with no README note and no change to README.md' ($r.ExitCode -eq 0 -and $r.Output.Contains($committed) -and -not $r.Output.Contains($note) -and $r.Output -notmatch '(?m)^  modified  README\.md\r?$') $detail

# package: a package readme's block is rendered again, and one without it is left as it was and named (ADR-0061).
$withPackages = New-Library 'package' @('--data', 'repository=NCodeGroup/Demo') {
    param($Folder)
    foreach ($name in 'NCode.Demo', 'NCode.Demo.Extras') {
        New-Item -ItemType Directory -Force (Join-Path $Folder "src/$name") | Out-Null
        [IO.File]::WriteAllText((Join-Path $Folder "src/$name/$name.csproj"), "<Project Sdk=`"Microsoft.NET.Sdk`" />`n")
    }
    [IO.File]::WriteAllText((Join-Path $Folder 'src/NCode.Demo/README.md'), "<!-- template:package-header -->`n# Hand-edited`n<!-- /template:package-header -->`n`nThe package's own text.`n")
    [IO.File]::WriteAllText((Join-Path $Folder 'src/NCode.Demo.Extras/README.md'), "# NCode.Demo.Extras`n`nExtras.`n")
}
$r = Invoke-Update $withPackages
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
$demo = Read-Text (Join-Path $withPackages 'src/NCode.Demo/README.md')
Check 'package: the update renders an edited package header block again, keeping the readme''s own lines, and commits it' ($r.ExitCode -eq 0 -and $r.Output.Contains($committed) -and -not $r.Status -and $demo.StartsWith("<!-- template:package-header -->`n# NCode.Demo`n`n[![CI](https://github.com/NCodeGroup/Demo/") -and $demo.EndsWith("<!-- /template:package-header -->`n`nThe package's own text.`n")) "$detail`n$demo"
Check 'package: a package readme without the block is left as it was, and the note names it, with no Warning prefix and no gap in README.md' ((Read-Text (Join-Path $withPackages 'src/NCode.Demo.Extras/README.md')) -ceq "# NCode.Demo.Extras`n`nExtras.`n" -and $r.Output.Contains($note) -and $r.Output.Contains('  src/NCode.Demo.Extras/README.md: has no template package header block') -and -not $r.Output.Contains('  Warning: ') -and -not $r.Output.Contains('  README.md: ')) $detail

# render-fails: a v0.3.0 whose check only exits 3 stands in for a -Render that fails; a read-only README.md doesn't stop root.
$broken = New-Library 'render-fails' @('--data', 'repository=NCodeGroup/Demo')
$brokenHead = git -C $broken rev-parse HEAD
$check = Join-Path $tpl 'template/.template/Test-Readme.ps1'
[IO.File]::WriteAllText($check, "# Copyright (c) 2026 Marcin Polewski`n# SPDX-License-Identifier: MIT`n`nexit 3`n")
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'v0.3.0'; Invoke-Git tag v0.3.0 }
finally { Pop-Location }
Push-Location $broken
try { $output = (& (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $broken '.template/Update-Project.ps1') 2>&1 | ForEach-Object { "$_" }) -join "`n"; $code = $LASTEXITCODE }
finally { Pop-Location }
$detail = "exit $code`n$($output.Trim())"
# PowerShell's error view colors the message and wraps it into a gutter of "     | " lines at the console's width, as it
# does on a CI runner, so the check reads it with the escape sequences, the gutters and the line breaks taken out.
$flat = ($output -replace '\x1b\[[0-9;]*m', '' -replace '(?m)^\s*\|\s?', '' -replace '\s+', ' ')
Check 'render-fails: an update whose block render fails exits 1 and names the failure' ($code -eq 1 -and $flat.Contains("Rendering the template's blocks of README.md again failed: .template/Test-Readme.ps1 -Render exited with code 3.")) $detail
Check 'render-fails: it leaves the library at its commit, with a clean status' ((git -C $broken rev-parse HEAD) -eq $brokenHead -and -not (git -C $broken status --porcelain)) $detail

''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Update README tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Update README tests: PASSED'
exit 0
