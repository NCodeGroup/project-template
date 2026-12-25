<#
.SYNOPSIS
    Test template/build/Update-Baseline.ps1, which raises PackageValidationBaselineVersion, without nuget.org.

.DESCRIPTION
    Builds one fixture folder per case and runs the script with -SkipNugetCheck: the file edits, the changelog entry and
    the earlier baseline entries it replaces, the baseline suppressions it removes from CompatibilitySuppressions.xml at
    a new major version, the pull request description raise-baseline.yml writes from them, run in a Git fixture, the
    lines of raise-baseline.yml that make the raise again on the newest default branch, run in a clone whose origin
    moved on, and its push, run against an origin that refuses it, the cases that change nothing, a project file under
    the repository's own .claude folder, a run from a plan's worktree in a clone below a folder named bin, a custom
    changelog file named by AGENTS.md, CRLF and byte order mark preservation, a prerelease version, a version in other
    Unicode digits or with a final line break, and a changelog whose only release heading is in other digits. Prints
    PASS or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-baseline-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdateBaseline.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-baseline-test-$PID")
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template\build\Update-Baseline.ps1'
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Text([string]$Path, [string]$Text, [bool]$Bom = $false) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($Bom))
}
function New-Case([string]$Name, [hashtable]$Files) {
    $folder = Join-Path $Work $Name
    New-Item -ItemType Directory -Force $folder | Out-Null
    foreach ($relative in $Files.Keys) {
        $value = $Files[$relative]
        if ($value -is [hashtable]) { Write-Text (Join-Path $folder $relative) $value.Text $value.Bom }
        else { Write-Text (Join-Path $folder $relative) $value }
    }
    $folder
}
function Read-Text([string]$Folder, [string]$Relative) {
    [IO.File]::ReadAllText((Join-Path $Folder $Relative))
}
function Test-Bom([string]$Folder, [string]$Relative) {
    $bytes = [IO.File]::ReadAllBytes((Join-Path $Folder $Relative))
    $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
}
function Invoke-Baseline([string]$Folder, [string]$Version = 'v5.0.2') {
    , @(& $script -Version $Version -Root $Folder -SkipNugetCheck 6>$null)
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

$changelogHead = "# Changelog`n`n## [Unreleased]`n"
$changelogTail = "`n## [5.0.1] - 2026-11-14`n`n### Added`n`n- Old.`n`n[unreleased]: https://example.test/compare/v5.0.1...HEAD`n"
$entry = '- Package validation compares each package with the published 5.0.2 package.'
$older = '- Package validation compares each package with the published 5.0.1 package.'
$oldest = '- Package validation compares each package with the published 5.0.0 package.'
$csproj = 'src/Fixture.A/Fixture.A.csproj'
function Get-Project([string]$Baseline) {
    "<Project Sdk=`"Microsoft.NET.Sdk`"><PropertyGroup><PackageId>Fixture.A</PackageId><PackageValidationBaselineVersion>$Baseline</PackageValidationBaselineVersion></PropertyGroup></Project>`n"
}
function Get-Suppressions([string[]]$Entries) {
    "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<!-- https://learn.microsoft.com/dotnet/fundamentals/package-validation/diagnostic-ids -->`n<Suppressions xmlns:xsd=`"http://www.w3.org/2001/XMLSchema`" xmlns:xsi=`"http://www.w3.org/2001/XMLSchema-instance`">`n" + ($Entries -join '') + "</Suppressions>`n"
}
$baselineCp = "  <Suppression>`n" +
"    <DiagnosticId>CP0002</DiagnosticId>`n" +
"    <Target>M:Fixture.A.Widget.Old</Target>`n" +
"    <Left>lib/net10.0/Fixture.A.dll</Left>`n" +
"    <Right>lib/net10.0/Fixture.A.dll</Right>`n" +
"    <IsBaselineSuppression>true</IsBaselineSuppression>`n" +
"  </Suppression>`n"
$droppedTfm = "  <Suppression>`n" +
"    <DiagnosticId>PKV006</DiagnosticId>`n" +
"    <Target>net8.0</Target>`n" +
"  </Suppression>`n"
$droppedRid = "  <Suppression>`n" +
"    <DiagnosticId>PKV007</DiagnosticId>`n" +
"    <Target>net8.0-win-x64</Target>`n" +
"  </Suppression>`n"
$tfmCp = "  <Suppression>`n" +
"    <DiagnosticId>CP0002</DiagnosticId>`n" +
"    <Target>M:Fixture.A.Widget.Span</Target>`n" +
"    <Left>lib/netstandard2.0/Fixture.A.dll</Left>`n" +
"    <Right>lib/net10.0/Fixture.A.dll</Right>`n" +
"    <IsBaselineSuppression>false</IsBaselineSuppression>`n" +
"  </Suppression>`n"

# The changelog cases: the Unreleased body before and after.
$changelogCases = [ordered]@{
    'empty body'                 = @{ Body = "`n"; Expect = "`n### Changed`n`n$entry`n" }
    'Changed section'            = @{ Body = "`n### Changed`n`n- Old entry.`n"; Expect = "`n### Changed`n`n$entry`n- Old entry.`n" }
    'Added section'              = @{ Body = "`n### Added`n`n- New.`n"; Expect = "`n### Added`n`n- New.`n`n### Changed`n`n$entry`n" }
    'Fixed section'              = @{ Body = "`n### Fixed`n`n- A bug.`n"; Expect = "`n### Changed`n`n$entry`n`n### Fixed`n`n- A bug.`n" }
    'older baseline entry'       = @{ Body = "`n### Changed`n`n$older`n- Old entry.`n"; Expect = "`n### Changed`n`n$entry`n- Old entry.`n" }
    'two older baseline entries' = @{ Body = "`n### Changed`n`n- Old entry.`n$older`n$oldest`n"; Expect = "`n### Changed`n`n- Old entry.`n$entry`n" }
    'same baseline entry'        = @{ Body = "`n### Changed`n`n$entry`n"; Expect = "`n### Changed`n`n$entry`n" }
}
foreach ($name in $changelogCases.Keys) {
    $case = $changelogCases[$name]
    $folder = New-Case "changelog-$($name -replace ' ', '-')" @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = "$changelogHead$($case.Body)$changelogTail" }
    $out = Invoke-Baseline $folder
    $actual = Read-Text $folder 'CHANGELOG.md'
    $expected = "$changelogHead$($case.Expect)$changelogTail"
    $ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2') -and $actual -ceq $expected
    Check "Update-Baseline: $name" $ok "Output: $($out -join ', ')`nGot:`n$actual`nExpected:`n$expected"
    if ($name -eq 'empty body') { $first = $folder }
}

foreach ($baseline in '5.0.2', '5.1.0') {
    $changelog = "$changelogHead`n$changelogTail"
    $folder = New-Case "baseline-$baseline" @{ $csproj = Get-Project $baseline; 'CHANGELOG.md' = $changelog }
    $out = Invoke-Baseline $folder
    $ok = $out.Count -eq 0 -and (Read-Text $folder $csproj) -ceq (Get-Project $baseline) -and (Read-Text $folder 'CHANGELOG.md') -ceq $changelog
    Check "Update-Baseline: baseline $baseline is kept" $ok "Output: $($out -join ', ')"
}

$before = @{ Project = Read-Text $first $csproj; Changelog = Read-Text $first 'CHANGELOG.md' }
$out = Invoke-Baseline $first '5.0.2'
$ok = $out.Count -eq 0 -and (Read-Text $first $csproj) -ceq $before.Project -and (Read-Text $first 'CHANGELOG.md') -ceq $before.Changelog
Check 'Update-Baseline: a second run changes nothing' $ok "Output: $($out -join ', ')"

$props = "<Project><PropertyGroup><PackageValidationBaselineVersion>5.0.0</PackageValidationBaselineVersion></PropertyGroup></Project>`n"
$folder = New-Case 'props-and-project' @{ 'Directory.Build.props' = $props; $csproj = Get-Project '6.0.0' }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder 'Directory.Build.props') -ceq $props.Replace('5.0.0', '5.0.2') -and (Read-Text $folder $csproj) -ceq (Get-Project '6.0.0')
Check 'Update-Baseline: only the file below the version changes' $ok "Output: $($out -join ', ')"

$folder = New-Case 'claude-worktree' @{ $csproj = Get-Project '5.0.0'; ".claude/worktrees/wt/$csproj" = Get-Project '5.0.0' }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2') -and (Read-Text $folder ".claude/worktrees/wt/$csproj") -ceq (Get-Project '5.0.0')
Check 'Update-Baseline: a project file under the repository''s own .claude folder is left alone' $ok "Output: $($out -join ', ')"

$folder = New-Case 'bin/repo/.claude/worktrees/wt' @{ $csproj = Get-Project '5.0.0' }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2')
Check 'Update-Baseline: run from a plan''s worktree in a clone below a folder named bin, raises the worktree''s project' $ok "Output: $($out -join ', ')"

# The suppression files: a raise to a new major version removes the baseline suppressions beside the project it raises.
$suppressions = 'src/Fixture.A/CompatibilitySuppressions.xml'
$suppressionsB = 'src/Fixture.B/CompatibilitySuppressions.xml'
$noBaseline = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><PackageId>Fixture.A</PackageId></PropertyGroup></Project>' + "`n"
$folder = New-Case 'major-props' @{
    'Directory.Build.props'                = $props.Replace('5.0.0', '4.1.0')
    $csproj                                = $noBaseline
    $suppressions                          = Get-Suppressions @($baselineCp, $droppedTfm)
    'src/Fixture.B/Fixture.B.csproj'       = (Get-Project '6.0.0')
    $suppressionsB                         = Get-Suppressions @($baselineCp)
}
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and -not (Test-Path -LiteralPath (Join-Path $folder $suppressions))
Check 'Update-Baseline: a new major version deletes a suppression file that holds only baseline suppressions' $ok "Output: $($out -join ', ')"
Check 'Update-Baseline: a project whose own baseline isn''t raised keeps its suppressions' ((Read-Text $folder $suppressionsB) -ceq (Get-Suppressions @($baselineCp))) ''

$folder = New-Case 'major-mixed' @{
    $csproj       = Get-Project '4.1.0'
    $suppressions = @{ Text = (Get-Suppressions @($baselineCp, $tfmCp, $droppedRid)).Replace("`n", "`r`n"); Bom = $true }
}
$out = Invoke-Baseline $folder
$actual = Read-Text $folder $suppressions
$expected = (Get-Suppressions @($tfmCp)).Replace("`n", "`r`n")
$ok = $actual -ceq $expected -and (Test-Bom $folder $suppressions)
Check 'Update-Baseline: a new major version keeps a suppression that compares target frameworks, with CRLF and a byte order mark' $ok "Got:`n$($actual.Replace("`r", '\r'))"

# -RegenerateSuppressions, against a stand-in for dotnet that answers IsPackable, false for a project named NotPacked,
# and writes the suppressions with a byte order mark as the SDK does: it packs each packable project a raise takes to
# a new major version, keeps a byte order mark only where the file had one, stops on a failed pack, and packs nothing
# within one major version.
$packed = [Collections.Generic.List[string]]::new()
$packOutputs = [Collections.Generic.List[string]]::new()
$packExit = 0
$regenerate = {
    param([string]$Folder)
    function dotnet {
        if ($args[0] -eq 'msbuild') { if ("$args".Contains('NotPacked')) { 'false' } else { 'true' }; $global:LASTEXITCODE = 0; return }
        $packed.Add("$args")
        $output = $args[[array]::IndexOf($args, '--output') + 1]
        $packOutputs.Add($output)
        New-Item -ItemType Directory -Force $output | Out-Null
        if ("$args".Contains('-p:ApiCompatGenerateSuppressionFile=true')) {
            Write-Text (Join-Path (Split-Path -Parent $args[1]) 'CompatibilitySuppressions.xml') (Get-Suppressions @($tfmCp)) $true
        }
        $global:LASTEXITCODE = $packExit
    }
    , @(& $script -Version 'v5.0.2' -Root $Folder -SkipNugetCheck -RegenerateSuppressions 6>$null)
}
$folder = New-Case 'major-regenerate' @{
    'Directory.Build.props'                          = $props.Replace('5.0.0', '4.1.0')
    $csproj                                          = $noBaseline
    $suppressions                                    = Get-Suppressions @($baselineCp)
    'src/Fixture.B/Fixture.B.csproj'                 = $noBaseline.Replace('Fixture.A', 'Fixture.B')
    $suppressionsB                                   = @{ Text = (Get-Suppressions @($baselineCp, $tfmCp)); Bom = $true }
    'src/Fixture.NotPacked/Fixture.NotPacked.csproj' = $noBaseline.Replace('Fixture.A', 'Fixture.NotPacked')
    'tests/Fixture.A.Tests/Fixture.A.Tests.csproj'   = '<Project Sdk="Microsoft.NET.Sdk" />' + "`n"
}
$out = & $regenerate $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and $packed.Count -eq 2 -and $packed[0].Contains('Fixture.A.csproj') -and $packed[1].Contains('Fixture.B.csproj') -and (Read-Text $folder $suppressions) -ceq (Get-Suppressions @($tfmCp)) -and -not (Test-Bom $folder $suppressions)
Check 'Update-Baseline: -RegenerateSuppressions packs each project a new major version reaches whose IsPackable MSBuild reads as true, and removes the byte order mark the SDK writes' $ok "Output: $($out -join ', '); packed: $($packed -join ' | ')"
Check 'Update-Baseline: -RegenerateSuppressions keeps the byte order mark of a suppression file that had one' (Test-Bom $folder $suppressionsB) ''
$packed.Clear()
$packOutputs.Clear()
$folder = New-Case 'major-regenerate-fails' @{ 'Directory.Build.props' = $props.Replace('5.0.0', '4.1.0'); $csproj = $noBaseline }
$failed = ''
$packExit = 1
try { $null = & $regenerate $folder } catch { $failed = $_.Exception.Message }
$packExit = 0
$ok = $failed.Contains('Fixture.A') -and $packOutputs.Count -eq 1 -and -not (Test-Path -LiteralPath $packOutputs[0])
Check 'Update-Baseline: -RegenerateSuppressions stops on a failed pack, naming the project, and removes its pack folder' $ok "Error: $failed; pack folders: $($packOutputs -join ', ')"
$packed.Clear()
$folder = New-Case 'minor-regenerate' @{ $csproj = Get-Project '5.0.0' }
$out = & $regenerate $folder
Check 'Update-Baseline: -RegenerateSuppressions packs nothing for a raise within one major version' ($out.Count -eq 1 -and $packed.Count -eq 0) "Output: $($out -join ', '); packed: $($packed -join ' | ')"

$folder = New-Case 'minor-keeps' @{
    $csproj       = Get-Project '5.0.0'
    $suppressions = Get-Suppressions @($baselineCp, $droppedTfm)
}
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $suppressions) -ceq (Get-Suppressions @($baselineCp, $droppedTfm))
Check 'Update-Baseline: a raise within one major version keeps the suppressions' $ok "Output: $($out -join ', ')"

$folder = New-Case 'workflow-body' @{
    'Directory.Build.props'          = $props.Replace('5.0.0', '4.1.0')
    $csproj                          = $noBaseline
    $suppressions                    = Get-Suppressions @($baselineCp, $droppedTfm)
    'src/Fixture.B/Fixture.B.csproj' = $noBaseline.Replace('Fixture.A', 'Fixture.B')
    $suppressionsB                   = Get-Suppressions @($baselineCp, $tfmCp)
}
git -c init.defaultBranch=main -C $folder init -q
git -C $folder config core.autocrlf false
git -C $folder add -A
git -C $folder -c user.name=Test -c user.email=test@example.test -c commit.gpgsign=false -c core.hooksPath=NUL commit -q -m Fixture
if ($LASTEXITCODE) { throw "git commit failed with exit code $LASTEXITCODE." }
$out = Invoke-Baseline $folder
Write-Text (Join-Path $folder 'src/Fixture.C/CompatibilitySuppressions.xml') (Get-Suppressions @($tfmCp))
# The workflow's own lines that list the suppression files and write the description, run in the fixture.
$workflow = Join-Path $repoRoot 'template\.github\workflows\raise-baseline.yml'
$lines = @(Get-Content -LiteralPath $workflow | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^(\$deleted = |\$edited = |\$body = |if \(\$deleted\.Count\) |if \(\$edited\.Count\) |\$added = |if \(\$added\.Count\) |if \(Test-Path -LiteralPath changelog\.d/README\.md )' })
$savedVersion = $env:VERSION
$env:VERSION = '5.0.2'
Push-Location -LiteralPath $folder
try { $body = "$(& ([scriptblock]::Create(($lines -join "`n") + "`n`$body")))" }
finally { Pop-Location; $env:VERSION = $savedVersion }
$ok = $lines.Count -eq 8 -and $out.Count -eq 1 -and $body.StartsWith('Raises `PackageValidationBaselineVersion` to 5.0.2,') -and $body.Contains('Deletes `src/Fixture.A/CompatibilitySuppressions.xml`: the baseline reached a new major version') -and $body.Contains('Rewrites `src/Fixture.B/CompatibilitySuppressions.xml`: removes the suppressions that compared with the previous major version') -and $body.Contains('Adds `src/Fixture.C/CompatibilitySuppressions.xml`: the suppressions the default branch''s changes since that release need')
Check 'raise-baseline.yml: the pull request description names the suppression files the script deleted, edited and added' $ok "Lines: $($lines.Count); body: $body"
Write-Text (Join-Path $folder 'changelog.d/README.md') "# Changelog entries`n"
$env:VERSION = '5.0.2'
Push-Location -LiteralPath $folder
try { $entryBody = "$(& ([scriptblock]::Create(($lines -join "`n") + "`n`$body")))" }
finally { Pop-Location; $env:VERSION = $savedVersion }
Check 'raise-baseline.yml: in a project with changelog.d, the pull request description says an earlier raise''s published entry file stays' ($entryBody.Contains('An earlier raise''s entry file in `changelog.d/` stays where the newest version tag''s tree holds it') -and -not $body.Contains('changelog.d')) $entryBody

# The workflow's lines that make the raise again on the newest default branch, run in a clone whose origin moved on.
$refreshLines = @(Get-Content -LiteralPath $workflow | ForEach-Object { $_.Trim() })
$from = [Array]::FindIndex($refreshLines, [Predicate[string]] { param($l) $l -match '^git -c "http\.https://github\.com/\.extraheader=AUTHORIZATION: basic \$auth" fetch ' })
$to = [Array]::FindIndex($refreshLines, [Predicate[string]] { param($l) $l.StartsWith('if (-not $set)') })
$refresh = if ($from -ge 0 -and $to -gt $from) { @($refreshLines[$from..$to] | Where-Object { $_ -notmatch '^(- (name|uses): |id: |if: |shell: |env:$|run: \|$|[A-Z_]+: \$\{\{)' }) } else { @() }
Check 'raise-baseline.yml: has the lines that make the raise again on the newest default branch' ($refresh.Count -ge 5) "lines: $($refresh.Count)"
# The raise to a new major version packs with Nerdbank.GitVersioning, which needs the whole history: the checkout
# and the fetch of the default branch keep it.
$workflowText = Get-Content -Raw -LiteralPath $workflow
$wholeHistory = $workflowText.Contains("`n          fetch-depth: 0`n") -and -not $workflowText.Contains('--depth')
Check 'raise-baseline.yml: the checkout and the fetch of the default branch keep the whole history' $wholeHistory 'no fetch-depth: 0, or a --depth'
$gitIdentity = @('-c', 'user.name=Test', '-c', 'user.email=test@example.test', '-c', 'commit.gpgsign=false', '-c', 'core.hooksPath=NUL')
function Invoke-Git([string]$Folder, [string[]]$GitArguments) {
    $out = & git -C $Folder @GitArguments 2>&1
    if ($LASTEXITCODE) { throw "git $($GitArguments -join ' ') failed with exit code ${LASTEXITCODE}: $out" }
}
function New-RaiseClone([string]$Name) {
    $origin = Join-Path $Work "$Name-origin.git"
    git init -q --bare -b main $origin
    if ($LASTEXITCODE) { throw "git init failed with exit code $LASTEXITCODE." }
    $seed = New-Case "$Name-seed" @{
        $csproj                        = Get-Project '5.0.1'
        'CHANGELOG.md'                 = "$changelogHead`n$changelogTail"
        'build/Update-Baseline.ps1'    = [IO.File]::ReadAllText($script)
        '.github/workflows/ci.yml'     = "name: CI`n"
    }
    Invoke-Git $seed @('init', '-q', '-b', 'main')
    Invoke-Git $seed @('remote', 'add', 'origin', $origin)
    Invoke-Git $seed @('add', '-A')
    Invoke-Git $seed ($gitIdentity + @('commit', '-q', '-m', 'Fixture'))
    Invoke-Git $seed @('push', '-q', 'origin', 'main')
    $job = Join-Path $Work "$Name-job"
    # The job's clone checks out LF line endings, as raise-baseline.yml's ubuntu-latest runner does, whatever
    # core.autocrlf the machine's Git config sets, such as Git for Windows' true: the checks compare LF text.
    git clone -q -c core.autocrlf=false --depth 1 ([uri]::new($origin)).AbsoluteUri $job
    if ($LASTEXITCODE) { throw "git clone failed with exit code $LASTEXITCODE." }
    & (Join-Path $job 'build/Update-Baseline.ps1') -Version 5.0.2 -SkipNugetCheck 6>$null | Out-Null
    @{ Seed = $seed; Job = $job }
}
function Invoke-Refresh([string]$Job) {
    $stepScript = Join-Path $Work "refresh-$([IO.Path]::GetFileName($Job)).ps1"
    $summaryFile = Join-Path $Work "refresh-$([IO.Path]::GetFileName($Job)).summary.md"
    Write-Text $stepScript ((@('$auth = ''eA==''') + $refresh + '"set=$set"') -join "`n")
    Write-Text $summaryFile ''
    $saved = @{}
    foreach ($name in 'DEFAULT_BRANCH', 'VERSION', 'GITHUB_STEP_SUMMARY') { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }
    $env:DEFAULT_BRANCH = 'main'
    $env:VERSION = '5.0.2'
    $env:GITHUB_STEP_SUMMARY = $summaryFile
    Push-Location -LiteralPath $Job
    try { $output = @(pwsh -NoProfile -File $stepScript 2>&1 | ForEach-Object { "$_" }); $code = $LASTEXITCODE }
    finally {
        Pop-Location
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }
    @{ Code = $code; Output = $output -join "`n"; Summary = [IO.File]::ReadAllText($summaryFile) }
}

$c = New-RaiseClone 'refresh-moved'
Write-Text (Join-Path $c.Seed '.github/workflows/ci.yml') "name: CI`n# changed`n"
Invoke-Git $c.Seed @('add', '-A')
Invoke-Git $c.Seed ($gitIdentity + @('commit', '-q', '-m', 'Change the workflow'))
Invoke-Git $c.Seed @('push', '-q', 'origin', 'main')
$r = Invoke-Refresh $c.Job
$ok = $r.Code -eq 0 -and $r.Output.Contains('set=5.0.2') -and "$(git -C $c.Job rev-parse HEAD)" -eq "$(git -C $c.Seed rev-parse HEAD)" -and (Read-Text $c.Job '.github/workflows/ci.yml').Contains('# changed') -and (Read-Text $c.Job $csproj) -ceq (Get-Project '5.0.2')
Check 'raise-baseline.yml: a workflow change merged while the raise step waited is in the base of the branch it pushes' $ok "Code: $($r.Code); output: $($r.Output)"

$c = New-RaiseClone 'refresh-raised'
Write-Text (Join-Path $c.Seed $csproj) (Get-Project '5.0.2')
Invoke-Git $c.Seed @('add', '-A')
Invoke-Git $c.Seed ($gitIdentity + @('commit', '-q', '-m', 'Raise the baseline'))
Invoke-Git $c.Seed @('push', '-q', 'origin', 'main')
$r = Invoke-Refresh $c.Job
$ok = $r.Code -eq 0 -and $r.Summary.Contains('nothing to push') -and -not $r.Output.Contains('set=5.0.2') -and -not "$(git -C $c.Job status --porcelain)"
Check 'raise-baseline.yml: a default branch that already has the version leaves nothing to push' $ok "Code: $($r.Code); summary: $($r.Summary); output: $($r.Output)"

$c = New-RaiseClone 'refresh-stale-entry'
$staleEntry = Join-Path $c.Job 'changelog.d/20000101-baseline-5.0.2.md'
Write-Text $staleEntry "### Changed`n`n- An entry the first raise wrote on an earlier day.`n"
$r = Invoke-Refresh $c.Job
$ok = $r.Code -eq 0 -and $r.Output.Contains('set=5.0.2') -and -not (Test-Path -LiteralPath $staleEntry)
Check 'raise-baseline.yml: the raise again drops the entry file the first raise left in changelog.d' $ok "Code: $($r.Code); output: $($r.Output)"

$pushFrom = [Array]::FindIndex($refreshLines, [Predicate[string]] { param($l) $l -match '^git -c "http\.https://github\.com/\.extraheader=AUTHORIZATION: basic \$auth" push origin \$branch$' })
$push = if ($pushFrom -ge 0) { @($refreshLines[$pushFrom..($pushFrom + 1)]) } else { @() }
$c = New-RaiseClone 'push-refused'
Invoke-Git $c.Job @('remote', 'set-url', 'origin', (Join-Path $Work 'push-refused-gone.git'))
Invoke-Git $c.Job @('switch', '-q', '-c', 'baseline-5.0.2')
$pushScript = Join-Path $Work 'push-refused.ps1'
Set-Content -LiteralPath $pushScript -Value ((@('$ErrorActionPreference = ''Stop''', '$auth = ''eA==''', '$branch = ''baseline-5.0.2''', 'try {') + $push + '} catch { [Console]::Out.WriteLine($_.Exception.Message); exit 1 }') -join "`n")
Push-Location -LiteralPath $c.Job
try { $pushOut = (& pwsh -NoProfile -File $pushScript 2>&1 | ForEach-Object { "$_" }) -join "`n"; $pushCode = $LASTEXITCODE }
finally { Pop-Location }
$ok = $push.Count -eq 2 -and $pushCode -ne 0 -and $pushOut.Contains('re-run the failed job, which makes the raise again on the newest default branch')
Check 'raise-baseline.yml: a refused push fails and says that re-running the failed job finishes the work' $ok $pushOut

$changelog = "$changelogHead`n$changelogTail"
$plain = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><PackageId>Fixture.A</PackageId></PropertyGroup></Project>' + "`n"
$folder = New-Case 'no-setting' @{ $csproj = $plain; 'CHANGELOG.md' = $changelog }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 0 -and (Read-Text $folder $csproj) -ceq $plain -and (Read-Text $folder 'CHANGELOG.md') -ceq $changelog
Check 'Update-Baseline: no file sets the baseline' $ok "Output: $($out -join ', ')"

$folder = New-Case 'entry-file' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = "$changelogHead`n$changelogTail"; 'changelog.d/README.md' = "# Changelog entries`n" }
$out = Invoke-Baseline $folder
$entryFiles = @(Get-ChildItem -LiteralPath (Join-Path $folder 'changelog.d') -File | Where-Object Name -ne 'README.md')
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and $entryFiles.Count -eq 1 -and $entryFiles[0].Name -cmatch '^[0-9]{8}-baseline-5\.0\.2\.md\z' -and [IO.File]::ReadAllText($entryFiles[0].FullName) -ceq "### Changed`n`n$entry`n" -and (Read-Text $folder 'CHANGELOG.md') -ceq "$changelogHead`n$changelogTail"
Check 'Update-Baseline: with changelog.d/README.md, the entry goes to a file of its own in changelog.d and the changelog is left alone' $ok "Output: $($out -join ', '); files: $($entryFiles.Name -join ', ')"

# An earlier raise's entry file that the newest version tag's tree lacks, so no release published it, is replaced;
# one a release published stays.
$folder = New-Case 'entry-file-unreleased' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = "$changelogHead`n$changelogTail"; 'changelog.d/README.md' = "# Changelog entries`n"; 'changelog.d/20000101-baseline-5.0.0.md' = "### Changed`n`n$oldest`n" }
Invoke-Git $folder @('init', '-q', '-b', 'main')
Invoke-Git $folder @('-c', 'user.name=t', '-c', 'user.email=t@example.invalid', 'add', '-A')
Invoke-Git $folder @('-c', 'user.name=t', '-c', 'user.email=t@example.invalid', 'commit', '-q', '-m', 'Release 5.0.1')
Invoke-Git $folder @('tag', 'v5.0.1')
Write-Text (Join-Path $folder 'changelog.d/20000102-baseline-5.0.1.md') "### Changed`n`n$older`n"
$out = Invoke-Baseline $folder
$names = @(Get-ChildItem -LiteralPath (Join-Path $folder 'changelog.d') -File | Where-Object Name -ne 'README.md' | ForEach-Object Name)
$ok = $out.Count -eq 1 -and $names.Count -eq 2 -and '20000101-baseline-5.0.0.md' -in $names -and @($names | Where-Object { $_ -cmatch '^[0-9]{8}-baseline-5\.0\.2\.md\z' }).Count -eq 1
Check 'Update-Baseline: replaces an earlier baseline entry file no release published and keeps one a release published' $ok "Output: $($out -join ', '); files: $($names -join ', ')"

# With no version tag, or a newest one whose tree has no changelog.d folder, no release published an entry file:
# each earlier baseline entry file is replaced, with no warning.
foreach ($case in @(@{ Name = 'no-tag'; Tagged = $false; Rule = 'with no version tag' }, @{ Name = 'tag-without-entries'; Tagged = $true; Rule = 'when the tree of the newest version tag has no changelog.d folder' })) {
    $folder = New-Case "entry-file-$($case.Name)" @{ $csproj = Get-Project '5.0.1'; 'CHANGELOG.md' = "$changelogHead`n$changelogTail" }
    Invoke-Git $folder @('init', '-q', '-b', 'main')
    Invoke-Git $folder @('config', 'core.autocrlf', 'false')
    if ($case.Tagged) {
        Invoke-Git $folder @('add', '-A')
        Invoke-Git $folder ($gitIdentity + @('commit', '-q', '-m', 'Release 5.0.1'))
        Invoke-Git $folder @('tag', 'v5.0.1')
    }
    Write-Text (Join-Path $folder 'changelog.d/README.md') "# Changelog entries`n"
    Write-Text (Join-Path $folder 'changelog.d/20000101-baseline-5.0.1.md') "### Changed`n`n$older`n"
    Invoke-Git $folder @('add', '-A')
    Invoke-Git $folder ($gitIdentity + @('commit', '-q', '-m', 'Raise the baseline to 5.0.1'))
    $warnings = @(& $script -Version v5.0.2 -Root $folder -SkipNugetCheck 3>&1 6>$null | Where-Object { $_ -is [Management.Automation.WarningRecord] } | ForEach-Object { $_.Message })
    $names = @(Get-ChildItem -LiteralPath (Join-Path $folder 'changelog.d') -File | Where-Object Name -ne 'README.md' | ForEach-Object Name)
    $ok = $warnings.Count -eq 0 -and $names.Count -eq 1 -and $names[0] -cmatch '^[0-9]{8}-baseline-5\.0\.2\.md\z'
    Check "Update-Baseline: $($case.Rule), replaces each earlier baseline entry file, with no warning" $ok "warnings: $($warnings -join ' | '); files: $($names -join ', ')"
}

# An empty value, which keeps a package nuget.org doesn't list yet from the solution-wide baseline, gets a warning
# that says to remove it once nuget.org lists the package.
$folder = New-Case 'empty-value' @{ $csproj = "<Project Sdk=`"Microsoft.NET.Sdk`">`n  <PropertyGroup>`n    <PackageValidationBaselineVersion></PackageValidationBaselineVersion>`n  </PropertyGroup>`n</Project>`n"; 'CHANGELOG.md' = "$changelogHead`n$changelogTail" }
$warnings = @(& $script -Version v5.0.2 -Root $folder -SkipNugetCheck 3>&1 6>$null | Where-Object { $_ -is [Management.Automation.WarningRecord] } | ForEach-Object { $_.Message })
Check 'Update-Baseline: an empty PackageValidationBaselineVersion gets a warning to remove it once nuget.org lists the package' (@($warnings | Where-Object { $_.Contains('remove that empty element once nuget.org lists') }).Count -eq 1) ($warnings -join ' | ')

# When Git can't say which entry files a release published, each earlier baseline entry file stays, with a warning.
$folder = New-Case 'entry-file-unreadable' @{ $csproj = Get-Project '5.0.1'; 'CHANGELOG.md' = "$changelogHead`n$changelogTail"; 'changelog.d/README.md' = "# Changelog entries`n"; 'changelog.d/20000101-baseline-5.0.1.md' = "### Changed`n`n$older`n" }
$savedGitDir = $env:GIT_DIR
$env:GIT_DIR = Join-Path $Work 'no-such-git-dir'
try { $warnings = @(& $script -Version v5.0.2 -Root $folder -SkipNugetCheck 3>&1 6>$null | Where-Object { $_ -is [Management.Automation.WarningRecord] } | ForEach-Object { $_.Message }) }
finally { $env:GIT_DIR = $savedGitDir }
$kept = Test-Path -LiteralPath (Join-Path $folder 'changelog.d/20000101-baseline-5.0.1.md') -PathType Leaf
$named = @($warnings | Where-Object { $_.Contains('left each earlier baseline entry file as it is') -and $_.Contains('git tag --list --sort=-version:refname failed with exit code 128: ') -and $_.Contains('no-such-git-dir') }).Count -eq 1
Check 'Update-Baseline: an earlier baseline entry file stays when Git fails to list the tags, with a warning that names the failed Git command and what Git printed' ($kept -and $named) "kept: $kept; warnings: $($warnings -join ' | ')"

# A newest version tag that names a blob, whose tree Git can't list, keeps each earlier baseline entry file, with a
# warning that names the failed command.
$folder = New-Case 'entry-file-tag-not-a-tree' @{ $csproj = Get-Project '5.0.1'; 'CHANGELOG.md' = "$changelogHead`n$changelogTail"; 'changelog.d/README.md' = "# Changelog entries`n"; 'changelog.d/20000101-baseline-5.0.1.md' = "### Changed`n`n$older`n" }
Invoke-Git $folder @('init', '-q', '-b', 'main')
Invoke-Git $folder @('config', 'core.autocrlf', 'false')
Invoke-Git $folder @('add', '-A')
Invoke-Git $folder ($gitIdentity + @('commit', '-q', '-m', 'Release 5.0.1'))
Invoke-Git $folder @('tag', 'v5.0.1', 'HEAD:CHANGELOG.md')
$warnings = @(& $script -Version v5.0.2 -Root $folder -SkipNugetCheck 3>&1 6>$null | Where-Object { $_ -is [Management.Automation.WarningRecord] } | ForEach-Object { $_.Message })
$kept = Test-Path -LiteralPath (Join-Path $folder 'changelog.d/20000101-baseline-5.0.1.md') -PathType Leaf
$named = @($warnings | Where-Object { $_.Contains('left each earlier baseline entry file as it is') -and $_.Contains('git ls-tree --name-only v5.0.1 -- changelog.d/ failed with exit code') }).Count -eq 1
Check 'Update-Baseline: an earlier baseline entry file stays when Git fails to read the tree of the newest version tag, with a warning that names the failed Git command' ($kept -and $named) "kept: $kept; warnings: $($warnings -join ' | ')"

$noRelease = "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- A thing.`n"
$folder = New-Case 'no-release-section' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = $noRelease }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2') -and (Read-Text $folder 'CHANGELOG.md') -ceq $noRelease
Check 'Update-Baseline: a changelog without a release section is left alone' $ok "Output: $($out -join ', ')"

$otherHeading = "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- A thing.`n`n## [$([char]0x0665).0.1] - 2026-11-14`n`n### Added`n`n- Old.`n"
$folder = New-Case 'other-digits-heading' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = $otherHeading }
$out = Invoke-Baseline $folder
$ok = $out.Count -eq 1 -and $out[0] -eq '5.0.2' -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2') -and (Read-Text $folder 'CHANGELOG.md') -ceq $otherHeading
Check 'Update-Baseline: a changelog whose only release heading is in other digits is left alone' $ok "Output: $($out -join ', ')"

$shipped = "`n## [5.0.1] - 2026-11-14`n`n### Changed`n`n$older`n`n[unreleased]: https://example.test/compare/v5.0.1...HEAD`n"
$folder = New-Case 'release-section-entry' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = "$changelogHead`n$shipped" }
$out = Invoke-Baseline $folder
$expected = "$changelogHead`n### Changed`n`n$entry`n$shipped"
$actual = Read-Text $folder 'CHANGELOG.md'
Check 'Update-Baseline: a baseline entry in a release section stays' ($out.Count -eq 1 -and $out[0] -eq '5.0.2' -and $actual -ceq $expected) "Got:`n$actual"

$agents = "# A`n`n## Landing`n`n- changelog: ``docs/CHANGES.md```n"
$main = "$changelogHead`n$changelogTail"
$folder = New-Case 'agents-changelog' @{ $csproj = Get-Project '5.0.0'; 'AGENTS.md' = $agents; 'CHANGELOG.md' = $main; 'docs/CHANGES.md' = "$changelogHead`n$changelogTail" }
$out = Invoke-Baseline $folder
$expected = "$changelogHead`n### Changed`n`n$entry`n$changelogTail"
$ok = $out.Count -eq 1 -and (Read-Text $folder 'docs/CHANGES.md') -ceq $expected -and (Read-Text $folder 'CHANGELOG.md') -ceq $main
Check 'Update-Baseline: the entry goes to the changelog AGENTS.md names' $ok "Output: $($out -join ', ')`nGot:`n$(Read-Text $folder 'docs/CHANGES.md')"

$crlfText = "$changelogHead`n$changelogTail".Replace("`n", "`r`n")
$folder = New-Case 'crlf-bom' @{ $csproj = @{ Text = (Get-Project '5.0.0'); Bom = $true }; 'CHANGELOG.md' = $crlfText }
$out = Invoke-Baseline $folder
$expected = "$changelogHead`n### Changed`n`n$entry`n$changelogTail".Replace("`n", "`r`n")
$actual = Read-Text $folder 'CHANGELOG.md'
Check 'Update-Baseline: a CRLF changelog keeps CRLF' ($out.Count -eq 1 -and $actual -ceq $expected) "Got:`n$($actual.Replace("`r", '\r'))"
Check 'Update-Baseline: a project file with a byte order mark keeps it' ((Test-Bom $folder $csproj) -and (Read-Text $folder $csproj).Contains('>5.0.2<')) ''

$folder = New-Case 'prerelease' @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = $changelog }
try { Invoke-Baseline $folder '5.0.2-rc.1' | Out-Null; $threw = $false } catch { $threw = $true }
$ok = $threw -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.0') -and (Read-Text $folder 'CHANGELOG.md') -ceq $changelog
Check 'Update-Baseline: a prerelease version throws and changes nothing' $ok "Threw: $threw"

foreach ($case in @{ Name = 'a version in other digits'; Version = "v$([char]0x0665).0.2" }, @{ Name = 'a version with a final line break'; Version = "v5.0.2`n" }) {
    $folder = New-Case "version-$($case.Name -replace ' ', '-')" @{ $csproj = Get-Project '5.0.0'; 'CHANGELOG.md' = $changelog }
    try { Invoke-Baseline $folder $case.Version | Out-Null; $message = '' } catch { $message = $_.Exception.Message }
    $ok = $message.Contains("isn't a stable version") -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.0') -and (Read-Text $folder 'CHANGELOG.md') -ceq $changelog
    Check "Update-Baseline: $($case.Name) throws and changes nothing" $ok "Message: $message"
}

# The wait: stand-ins for the script's network calls and sleeps, seen only by the script run here.
$stubState = @{ Requests = $null; Sleeps = $null; Answers = $null }
function Invoke-RestMethod {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidOverwritingBuiltInCmdlets', '', Justification = 'Stand-ins for the script''s network calls and waits, seen only by the script this test runs.')]
    param([string]$Uri, [int]$TimeoutSec)
    $stubState.Requests.Add(@{ Uri = $Uri; TimeoutSec = $TimeoutSec })
    $answer = $stubState.Answers.Dequeue()
    if ($answer -is [string] -and $answer -eq 'throw') { throw 'nuget.org stand-in: not found' }
    @{ versions = $answer }
}
function Start-Sleep {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidOverwritingBuiltInCmdlets', '', Justification = 'Stand-ins for the script''s network calls and waits, seen only by the script this test runs.')]
    param([int]$Seconds)
    $stubState.Sleeps.Add($Seconds)
}
# A stand-in for dotnet that answers IsPackable as MSBuild would: false for a project named NotPacked, which the
# Directory.Build.props beside it turns off, and true for any other. For a project named Unreadable it fails as
# MSBuild does on a project file it can't load, with its error on standard error, as the .NET 10 SDK's MSBuild writes
# it, and for one named Unloadable with the error on standard output, as the .NET 11 SDK's MSBuild writes it.
function dotnet {
    if ($args[0] -eq 'msbuild' -and "$args".Contains('Unloadable')) {
        'MSBUILD : error MSB4025: The project file could not be loaded.'
        $global:LASTEXITCODE = 1
        return
    }
    if ($args[0] -eq 'msbuild' -and "$args".Contains('Unreadable')) {
        Write-Error 'error MSB4025: The project file could not be loaded.' -ErrorAction Continue
        $global:LASTEXITCODE = 1
        return
    }
    if ($args[0] -eq 'msbuild') { if ("$args".Contains('NotPacked')) { 'false' } else { 'true' }; $global:LASTEXITCODE = 0; return }
    $global:LASTEXITCODE = 1
}
function Invoke-WaitCase([string]$Folder, [object[]]$Answers, [int]$TimeoutMinutes = 30) {
    $stubState.Requests = [Collections.Generic.List[hashtable]]::new()
    $stubState.Sleeps = [Collections.Generic.List[int]]::new()
    $stubState.Answers = [Collections.Generic.Queue[object]]::new([object[]]$Answers)
    $threw = $false; $message = ''; $out = @()
    try { $out = @(& $script -Version v5.0.2 -Root $Folder -TimeoutMinutes $TimeoutMinutes 3>$null 6>$null) }
    catch { $threw = $true; $message = $_.Exception.Message }
    @{ Out = $out; Threw = $threw; Message = $message }
}
$waitFiles = { param($Baseline) @{ $csproj = Get-Project $Baseline; 'tests/Fixture.A.Tests/Fixture.A.Tests.csproj' = '<Project />' } }
$fixtureUri = 'https://api.nuget.org/v3-flatcontainer/fixture.a/index.json'

$folder = New-Case 'wait-listed' (& $waitFiles '5.0.0')
$r = Invoke-WaitCase $folder @('throw', @(), @('5.0.2'))
$badRequests = @($stubState.Requests | Where-Object { $_.Uri -ne $fixtureUri -or $_.TimeoutSec -ne 30 })
$ok = $r.Out.Count -eq 1 -and $r.Out[0] -eq '5.0.2' -and $stubState.Sleeps.Count -eq 2 -and $stubState.Sleeps[0] -in 15..19 -and $stubState.Sleeps[1] -in 30..34 -and $stubState.Requests.Count -eq 3 -and -not $badRequests -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.2')
Check 'Update-Baseline: waits with a doubling delay until nuget.org lists the version' $ok "Output: $($r.Out -join ', '); sleeps: $($stubState.Sleeps -join ', '); requests: $($stubState.Requests.Count); bad: $($badRequests.Count)"

$folder = New-Case 'wait-timeout' (& $waitFiles '5.0.0')
$r = Invoke-WaitCase $folder @(1..10 | ForEach-Object { 'throw' }) 1
$ok = $r.Threw -and $r.Message.Contains('Fixture.A') -and $r.Message.Contains('5.0.2') -and $r.Message.Contains('The last error from nuget.org: Fixture.A: nuget.org stand-in: not found') -and $stubState.Sleeps.Count -eq 3 -and $stubState.Sleeps[0] -in 15..19 -and $stubState.Sleeps[1] -in 30..34 -and $stubState.Sleeps[2] -in 60..64 -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.0')
Check 'Update-Baseline: gives up after three sleeps at a one minute timeout and changes nothing' $ok "Threw: $($r.Threw); message: $($r.Message); sleeps: $($stubState.Sleeps -join ', ')"

$folder = New-Case 'wait-timeout-major' ((& $waitFiles '4.1.0') + @{ 'src/Fixture.A/CompatibilitySuppressions.xml' = (Get-Suppressions @($baselineCp)) })
$r = Invoke-WaitCase $folder @(1..10 | ForEach-Object { 'throw' }) 1
Check 'Update-Baseline: a timeout leaves the suppressions as they are' ($r.Threw -and (Read-Text $folder $suppressions) -ceq (Get-Suppressions @($baselineCp))) "Threw: $($r.Threw)"

$folder = New-Case 'wait-already' (& $waitFiles '5.0.2')
$r = Invoke-WaitCase $folder @()
Check 'Update-Baseline: asks nuget.org nothing when the baseline is already raised' ($stubState.Requests.Count -eq 0 -and $stubState.Sleeps.Count -eq 0 -and $r.Out.Count -eq 0) "Requests: $($stubState.Requests.Count)"

$folder = New-Case 'wait-packable' ((& $waitFiles '5.0.0') + @{
        'src/Fixture.NotPacked/Fixture.NotPacked.csproj' = $noBaseline.Replace('Fixture.A', 'Fixture.NotPacked')
        'src/Fixture.NotPacked/Directory.Build.props'    = "<Project><PropertyGroup><IsPackable>false</IsPackable></PropertyGroup></Project>`n"
    })
$r = Invoke-WaitCase $folder @(, @('5.0.2'))
$asked = @($stubState.Requests | ForEach-Object { $_.Uri })
$ok = $r.Out.Count -eq 1 -and $r.Out[0] -eq '5.0.2' -and $asked.Count -eq 1 -and $asked[0] -eq $fixtureUri
Check 'Update-Baseline: waits on nuget.org only for projects whose IsPackable MSBuild reads as true' $ok "Output: $($r.Out -join ', '); asked: $($asked -join ', '); message: $($r.Message)"

$folder = New-Case 'wait-unreadable' ((& $waitFiles '5.0.0') + @{
        'src/Fixture.Unreadable/Fixture.Unreadable.csproj' = $noBaseline.Replace('Fixture.A', 'Fixture.Unreadable')
    })
$r = Invoke-WaitCase $folder @()
$expected = 'Couldn''t read IsPackable from src[\\/]Fixture\.Unreadable[\\/]Fixture\.Unreadable\.csproj: dotnet msbuild exited with code 1\. error MSB4025: The project file could not be loaded\.\z'
$ok = $r.Threw -and $r.Message -cmatch $expected -and $stubState.Requests.Count -eq 0 -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.0')
Check 'Update-Baseline: stops before asking nuget.org or changing a file, naming the project and the error MSBuild wrote, when it can''t read a project''s IsPackable' $ok "Threw: $($r.Threw); message: $($r.Message); requests: $($stubState.Requests.Count)"

$folder = New-Case 'wait-unloadable' ((& $waitFiles '5.0.0') + @{
        'src/Fixture.Unloadable/Fixture.Unloadable.csproj' = $noBaseline.Replace('Fixture.A', 'Fixture.Unloadable')
    })
$r = Invoke-WaitCase $folder @()
$expected = 'Couldn''t read IsPackable from src[\\/]Fixture\.Unloadable[\\/]Fixture\.Unloadable\.csproj: dotnet msbuild exited with code 1\. MSBUILD : error MSB4025: The project file could not be loaded\.\z'
$ok = $r.Threw -and $r.Message -cmatch $expected -and $stubState.Requests.Count -eq 0 -and (Read-Text $folder $csproj) -ceq (Get-Project '5.0.0')
Check 'Update-Baseline: names the error MSBuild wrote to standard output, as the .NET 11 SDK''s MSBuild does, when it can''t read a project''s IsPackable' $ok "Threw: $($r.Threw); message: $($r.Message); requests: $($stubState.Requests.Count)"

''
if ($failures.Count) { "Kept the work folder: $Work"; "Update baseline tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Update baseline tests: PASSED'
exit 0
