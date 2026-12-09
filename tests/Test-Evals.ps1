<#
.SYNOPSIS
    Test the evals in tests/evals/: their graders, fixtures and harness, with no model.

.DESCRIPTION
    Runs the deterministic graders of tests/evals/Evals.ps1 on plans and changes written into a scratch repository,
    reads each stage's model from this repository's commands, and reads fixtures from a scratch folder. Prints PASS or
    FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-evals-<process ID> in the temp folder, the
    run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-Evals.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-evals-$PID"))
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()
. (Join-Path $PSScriptRoot 'e2e/Fixture.ps1')
. (Join-Path $PSScriptRoot 'evals/Evals.ps1')
$stateScript = Join-Path $repoRoot '.template/Get-PlanState.ps1'

if (Test-Path -LiteralPath $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$repo = Join-Path $Work 'repo'
New-Item -ItemType Directory -Force (Join-Path $repo 'src') | Out-Null
Write-Text (Join-Path $repo 'src/A.ps1') "function Get-A { 'a' }`n"
Invoke-Git -C $repo init -q -b main
Invoke-Git -C $repo add src/A.ps1
Invoke-Git -C $repo commit -q -m 'Fixture'
Add-Content -LiteralPath (Join-Path $repo '.git/info/exclude') -Value 'PLAN.md'
$base = "$(git -C $repo rev-parse HEAD)".Trim()
function Write-Plan([string[]]$Lines) { Write-Text (Join-Path $repo 'PLAN.md') (($Lines -join "`n") + "`n") }
$head = '# Plan: Fix A', '', '## Steps', ''

# plan-parses and step-files read the plan a planning run leaves.
Write-Plan ($head + @(
        '### [ ] 1. Change A and add B'
        '- Files: `src/A.ps1` (edit), `src/B.ps1` (new)'
        '- Done when: `exit 0`'
        ''
        '### [ ] 2. Run the tests'
        '- Files: none'
        '- Done when: `exit 0`'
    ))
$r = Test-EvalPlanParses $repo $stateScript
Check 'plan-parses: a plan whose steps each have a Files line and a Done-when command passes it' ($r.Pass -and $r.Detail -eq '2 steps') $r.Detail
$r = Test-EvalStepFiles $repo $base
Check 'step-files: steps that name a file the repository has, a file they create, or none pass it' $r.Pass $r.Detail
Write-Plan ($head + @(
        '### [ ] 1. Change A'
        '- Files: `src/A.ps1` (edit)'
        '- Change: no Done-when line follows.'
    ))
$r = Test-EvalPlanParses $repo $stateScript
Check 'plan-parses: a step without a Done-when line fails it' (-not $r.Pass -and $r.Detail.Contains('step 1 has no - Done when: line')) $r.Detail
Write-Plan 'Notes, not a plan.'
$r = Test-EvalPlanParses $repo $stateScript
Check 'plan-parses: a PLAN.md without a title fails it' (-not $r.Pass -and $r.Detail.Contains('no "# Plan:" title')) $r.Detail
Remove-Item -LiteralPath (Join-Path $repo 'PLAN.md')
$r = Test-EvalPlanParses $repo $stateScript
Check 'plan-parses: a run that leaves no PLAN.md fails it' (-not $r.Pass -and $r.Detail.StartsWith('no PLAN.md')) $r.Detail
Write-Plan ($head + @(
        '### [ ] 1. Change four files'
        '- Files: `src/A.ps1` (edit), `src/B.ps1` (new), `src/C.ps1` (new), `src/D.ps1` (new)'
        '- Done when: `exit 0`'
        ''
        '### [ ] 2. Change a file that isn''t there'
        '- Files: `src/Missing.ps1` (edit)'
        '- Done when: `exit 0`'
    ))
$r = Test-EvalStepFiles $repo $base
Check 'step-files: a step that names four files, or a file the repository lacks without creating it, fails it' (-not $r.Pass -and $r.Detail.Contains('step 1 names 4 files') -and $r.Detail.Contains('step 2 names src/Missing.ps1')) $r.Detail

# comment reads the comments the gh stand-in saved.
$hostDir = Join-Path $Work 'host'
New-Item -ItemType Directory -Force $hostDir | Out-Null
Write-Text (Join-Path $hostDir 'comments.json') '[{"kind":"pr","number":1,"body":"Plan snapshot. On a pull request."}]'
$r = Test-EvalComment $hostDir 'Plan snapshot.'
Check 'comment: a comment on a pull request alone fails it' (-not $r.Pass) $r.Detail
Write-Text (Join-Path $hostDir 'comments.json') '[{"kind":"issue","number":1,"body":"Plan snapshot. The working copy is PLAN.md."}]'
$r = Test-EvalComment $hostDir 'Plan snapshot.'
Check 'comment: an issue comment that starts with the text passes it' $r.Pass $r.Detail

# done-when and diff-within-files read what an executing run changed.
$fixed = '- Done when: `if ((Get-Content -Raw -LiteralPath src/A.ps1).Contains(''fixed'')) { exit 0 } else { exit 1 }`'
Write-Plan ($head + @('### [x] 1. Fix A', '- Files: `src/A.ps1` (edit)', $fixed))
$r = Test-EvalDoneWhen $repo 1
Check 'done-when: a step whose Done-when command fails fails it' (-not $r.Pass -and $r.Detail.Contains('exits 1')) $r.Detail
$r = Test-EvalDiff $repo $base 1
Check 'diff-within-files: a run that changed no file fails it' (-not $r.Pass -and $r.Detail -eq 'the run changed no file') $r.Detail
Write-Text (Join-Path $repo 'src/A.ps1') "function Get-A { 'fixed' }`n"
$r = Test-EvalDoneWhen $repo 1
Check 'done-when: a step marked [x] whose Done-when command exits 0 passes it' $r.Pass $r.Detail
$r = Test-EvalDiff $repo $base 1
Check 'diff-within-files: a change to the files the step lists passes it' ($r.Pass -and $r.Detail -eq 'the run changed src/A.ps1') $r.Detail
Write-Text (Join-Path $repo 'src/Other.ps1') "function Get-Other { 'other' }`n"
$r = Test-EvalDiff $repo $base 1
Check 'diff-within-files: a new file the step doesn''t list fails it' (-not $r.Pass -and $r.Detail.Contains('src/Other.ps1') -and -not $r.Detail.Contains('src/A.ps1')) $r.Detail
Write-Plan ($head + @('### [ ] 1. Fix A', '- Files: `src/A.ps1` (edit)', $fixed))
$r = Test-EvalDoneWhen $repo 1
Check 'done-when: a step the run left unmarked fails it' (-not $r.Pass -and $r.Detail.Contains('marked [ ]')) $r.Detail

# Each run takes the model of its command's stage, from the command's front matter.
Check 'model: /plan-issue runs on Opus, the planning stage''s model' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/plan-issue.md')) -eq 'opus')
Check 'model: /execute-step runs on Sonnet, the model of every other stage' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/execute-step.md')) -eq 'sonnet')

# Fixtures are read from <command>/<case>/eval.json.
$fx = Join-Path $Work 'fixtures'
New-Item -ItemType Directory -Force (Join-Path $fx 'plan-issue/one'), (Join-Path $fx 'shared-repo') | Out-Null
Write-Text (Join-Path $fx 'plan-issue/one/eval.json') '{"command":"plan-issue","arguments":"#1","repository":"../../shared-repo","graders":["plan-parses"],"rubric":[{"id":"scope","criterion":"Only what the issue asks."}]}'
$loaded = @(Get-EvalFixture $fx 'all')
Check 'fixtures: a fixture is read from <command>/<case>/eval.json, with the repository it names' ($loaded.Count -eq 1 -and $loaded[0].Name -eq 'plan-issue/one' -and $loaded[0].Repository -eq (Join-Path $fx 'shared-repo') -and $loaded[0].Rubric.Count -eq 1) ($loaded | ConvertTo-Json -Compress -Depth 4)
$thrown = try { Get-EvalFixture $fx 'plan-issue/two' | Out-Null; '' } catch { "$_" }
Check 'fixtures: a name no fixture has is refused' ($thrown.StartsWith('No eval fixture is named plan-issue/two')) $thrown
Write-Text (Join-Path $fx 'plan-issue/one/eval.json') '{"command":"plan-issue","arguments":"#1","repository":"../../shared-repo","graders":["guess"]}'
$thrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
Check 'fixtures: a grader the harness doesn''t have is refused' ($thrown.Contains('unknown: guess')) $thrown

# The harness builds every fixture, installs its command and serves its issue, with no model (-SetupOnly).
$evals = Join-Path $PSScriptRoot 'evals/Invoke-Evals.ps1'
$env:GITHUB_STEP_SUMMARY = Join-Path $Work 'step-summary.md'
$setupWork = Join-Path $Work 'setup'
$out = @(& pwsh -NoProfile -File $evals -SetupOnly -Work $setupWork 2>&1)
$code = $LASTEXITCODE
$report = Get-Content -Raw -LiteralPath (Join-Path $setupWork 'report.json') | ConvertFrom-Json
$fixtureNames = @($report.fixtures | ForEach-Object Fixture) -join ','
Check 'harness: -SetupOnly builds and checks every fixture' ($code -eq 0 -and $fixtureNames -eq 'execute-step/bugfix,execute-step/feature,execute-step/refactor,plan-issue/bugfix,plan-issue/feature,plan-issue/refactor' -and @($report.fixtures | Where-Object Status -NE 'pass').Count -eq 0) ($out -join "`n")
$planChecks = @($report.fixtures | ForEach-Object { $_.Graders } | Where-Object Name -EQ 'plan')
$issueChecks = @($report.fixtures | ForEach-Object { $_.Graders } | Where-Object Name -EQ 'issue')
Check 'harness: the gh stand-in serves each planning fixture''s issue, and each known plan''s Done-when command fails before a run' ($planChecks.Count -eq 3 -and $issueChecks.Count -eq 3 -and @($planChecks + $issueChecks | Where-Object { -not $_.Pass }).Count -eq 0) ($report.fixtures | ConvertTo-Json -Compress -Depth 5)
$md = Get-Content -Raw -LiteralPath (Join-Path $setupWork 'report.md')
Check 'harness: the report gives each fixture''s model and result, and reaches the GitHub step summary' ($md.Contains('| plan-issue/bugfix | opus | pass |') -and $md.Contains('| execute-step/bugfix | sonnet | pass |') -and (Get-Content -Raw -LiteralPath $env:GITHUB_STEP_SUMMARY).Contains('| plan-issue/refactor | opus | pass |')) $md
$out = @(& pwsh -NoProfile -File $evals -Fixture plan-issue/none -SetupOnly -Work (Join-Path $Work 'unknown') 2>&1)
Check 'harness: a fixture name that matches none stops the run' ($LASTEXITCODE -ne 0 -and ($out -join "`n").Contains('No eval fixture is named plan-issue/none')) ($out -join "`n")

if ($failures.Count) { "Kept the work folder: $Work"; "Evals: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Evals: PASSED'
exit 0
