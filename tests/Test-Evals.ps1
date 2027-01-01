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
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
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

# A step may name up to ten files when its own lines, or a Decisions line that names it, say it applies one mechanical
# edit; more than ten, or more than three when no line says so, still fails. "Step 12" names neither step 1 nor 2.
function Get-FilesLine([int]$Count) {
    $names = 1..$Count | ForEach-Object { if ($_ -eq 1) { '`src/A.ps1` (edit)' } else { "``src/F$_.ps1`` (new)" } }
    '- Files: ' + ($names -join ', ')
}
Write-Plan @(
    '# Plan: Fix A', '', '## Decisions', '- Step 1 applies one mechanical edit to each of its four files.', '', '## Steps', ''
    '### [ ] 1. Delete the old line from four files', (Get-FilesLine 4), '- Done when: `exit 0`', ''
    '### [ ] 2. Delete the old line from ten files', (Get-FilesLine 10)
    '- Change: one mechanical edit: delete the line that says old from each file.', '- Done when: `exit 0`'
)
$r = Test-EvalStepFiles $repo $base
Check 'step-files: a step whose own lines, or a Decisions line that names it, say it applies one mechanical edit may name up to ten files' $r.Pass $r.Detail
Write-Plan @(
    '# Plan: Fix A', '', '## Decisions', '- Step 12 applies one mechanical edit to each file it names.', '', '## Steps', ''
    '### [ ] 1. Delete the old line from eleven files', (Get-FilesLine 11)
    '- Change: one mechanical edit: delete the line that says old from each file.', '- Done when: `exit 0`', ''
    '### [ ] 2. Change four files', (Get-FilesLine 4), '- Change: a change of its own in each file.', '- Done when: `exit 0`'
)
$r = Test-EvalStepFiles $repo $base
Check 'step-files: a mechanical-edit step that names eleven files, or a four-file step no line calls mechanical, fails it' (-not $r.Pass -and $r.Detail.Contains('step 1 names 11 files') -and $r.Detail.Contains('step 2 names 4 files')) $r.Detail

# A fenced code block in a plan is code: a '# comment' in it doesn't end a step, and a heading in it is no step.
Write-Plan ($head + @(
        '### [ ] 1. Change A'
        '- Files: `src/A.ps1` (edit)'
        '- Change: add this line:'
        ''
        '```powershell'
        '# comment'
        '```'
        ''
        '- Done when: `exit 0`'
        ''
        '````markdown'
        '### [ ] 2. A heading quoted in a fence'
        '```'
        '````'
    ))
$steps = @(Get-EvalPlanStep (Get-Content -Raw -LiteralPath (Join-Path $repo 'PLAN.md')))
Check 'plan steps: a fenced # comment doesn''t end a step, and a step heading inside a longer fence is no step' ($steps.Count -eq 1 -and $steps[0].HasFiles -and $steps[0].DoneWhen -eq 'exit 0') ($steps | ConvertTo-Json -Compress -Depth 4)

# A plan with CRLF line endings reads as one with LF: its fenced block, its Files line and its Done-when command.
$crlfPlan = $head + @(
    '### [ ] 1. Change A'
    '- Files: `src/A.ps1` (edit)'
    '- Change: add this line:'
    ''
    '```powershell'
    '# comment'
    '### [ ] 2. A heading quoted in a fence'
    '```'
    ''
    '- Done when: `exit 0`'
)
Set-Content -LiteralPath (Join-Path $repo 'PLAN.md') -NoNewline -Value (($crlfPlan -join "`r`n") + "`r`n")
$steps = @(Get-EvalPlanStep (Get-Content -Raw -LiteralPath (Join-Path $repo 'PLAN.md')))
$parsed = Test-EvalPlanParses $repo $stateScript
$named = Test-EvalStepFiles $repo $base
Check 'plan steps: a CRLF plan with a fenced block reads as one step, and passes plan-parses and step-files' ($steps.Count -eq 1 -and $steps[0].Title -eq 'Change A' -and $steps[0].DoneWhen -eq 'exit 0' -and @($steps[0].Files).Count -eq 1 -and $steps[0].Files[0].Path -eq 'src/A.ps1' -and $parsed.Pass -and $parsed.Detail -eq '1 steps' -and $named.Pass) "$($steps | ConvertTo-Json -Compress -Depth 4) $($parsed.Detail) $($named.Detail)"

# step-files reads the Decisions section outside fenced code too: a fenced '# comment' in it doesn't end it before the
# line that calls a step mechanical, and a '## Decisions' line quoted in a step's fence starts no Decisions section.
Write-Plan @(
    '# Plan: Fix A', '', '## Decisions', '- This command shows the old line:', ''
    '```powershell', '# comment', 'git grep -n old', '```', ''
    '- Step 1 applies one mechanical edit to each of its four files.', '', '## Steps', ''
    '### [ ] 1. Delete the old line from four files', (Get-FilesLine 4), '- Done when: `exit 0`'
)
$r = Test-EvalStepFiles $repo $base
Check 'step-files: a fenced # comment in Decisions doesn''t end the section before a line that calls a step mechanical' $r.Pass $r.Detail
Write-Plan @(
    '# Plan: Fix A', '', '## Steps', ''
    '### [ ] 1. Quote a plan', '- Files: `src/A.ps1` (edit)', '- Change: add this text:', ''
    '```markdown', '## Decisions', '- Step 2 applies one mechanical edit to each of its four files.', '```', ''
    '- Done when: `exit 0`', ''
    '### [ ] 2. Change four files', (Get-FilesLine 4), '- Change: a change of its own in each file.', '- Done when: `exit 0`'
)
$r = Test-EvalStepFiles $repo $base
Check 'step-files: a Decisions heading quoted in a fence starts no Decisions section' (-not $r.Pass -and $r.Detail -eq 'step 2 names 4 files') $r.Detail

# comment reads the comments the gh stand-in saved.
$hostDir = Join-Path $Work 'host'
New-Item -ItemType Directory -Force $hostDir | Out-Null
Write-Text (Join-Path $hostDir 'comments.json') '[{"kind":"pr","number":1,"body":"Plan snapshot. On a pull request."}]'
$r = Test-EvalComment $hostDir 'Plan snapshot.'
Check 'comment: a comment on a pull request alone fails it' (-not $r.Pass) $r.Detail
Write-Text (Join-Path $hostDir 'comments.json') '[{"kind":"issue","number":1,"body":"Plan snapshot. The working copy is PLAN.md."}]'
$r = Test-EvalComment $hostDir 'Plan snapshot.'
Check 'comment: an issue comment that starts with the text passes it' $r.Pass $r.Detail
$prPass = Test-EvalComment $hostDir 'Plan snapshot.' 'pr'
Write-Text (Join-Path $hostDir 'comments.json') '[{"kind":"pr","number":1,"body":"/review\n"}]'
$r = Test-EvalComment $hostDir '/review' 'pr'
Check 'pr-comment: a comment on a pull request that starts with the text passes it, and one on an issue alone fails it' ($r.Pass -and $r.Name -ceq 'pr-comment' -and -not $prPass.Pass) "$($r.Detail) | $($prPass.Detail)"
# edited-issues reads the issues the gh stand-in saved, as a run left them.
Write-Text (Join-Path $hostDir 'issues.json') '{"2":{"number":2,"title":"Refuse spaces","body":"It landed in v0.1.0.\n"}}'
$edPass = Test-EvalEditedIssues $hostDir @([pscustomobject]@{ Issue = 2; Excludes = @('Blocked by', '(blocked on'); Contains = @('It landed in') })
$edFail = Test-EvalEditedIssues $hostDir @([pscustomobject]@{ Issue = 2; Excludes = @('landed in'); Contains = @('Closes') }, [pscustomobject]@{ Issue = 3; Excludes = @('x'); Contains = @() })
Check 'edited-issues: passes an issue that holds each contains text and no excludes text, and fails a text left in, one missing and a missing issue' ($edPass.Pass -and -not $edFail.Pass -and $edFail.Detail -ceq "issue #2 still holds 'landed in'; issue #2 lacks 'Closes'; issue #3 is missing") "$($edPass.Detail) | $($edFail.Detail)"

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

# A Files line may name a folder, such as `src/`: a change to a file in it passes, and one outside it fails.
Write-Plan ($head + @('### [x] 1. Fix A', '- Files: `src/` (edit)', $fixed))
$r = Test-EvalDiff $repo $base 1
Check 'diff-within-files: a step whose Files line names src/ passes a change to files in src/' ($r.Pass -and $r.Detail -eq 'the run changed src/A.ps1, src/Other.ps1') $r.Detail
Write-Text (Join-Path $repo 'notes.md') "Notes.`n"
$r = Test-EvalDiff $repo $base 1
Remove-Item -LiteralPath (Join-Path $repo 'notes.md')
Check 'diff-within-files: a step whose Files line names src/ fails a change to a file outside it' (-not $r.Pass -and $r.Detail -eq "step 1's Files line doesn't list notes.md") $r.Detail
Write-Plan ($head + @('### [ ] 1. Fix A', '- Files: `src/A.ps1` (edit)', $fixed))
$r = Test-EvalDoneWhen $repo 1
Check 'done-when: a step the run left unmarked fails it' (-not $r.Pass -and $r.Detail.Contains('marked [ ]')) $r.Detail

# plan-unchanged compares the PLAN.md a run leaves with the fixture's known plan, line by line, line endings aside.
$knownPlan = Join-Path $Work 'known-plan.md'
$known = $head + @('### [?] 1. Fix A', '- Files: `src/A.ps1` (edit)', '- Done when: `exit 1`', '- Escalation: A is fixed already.')
Write-Text $knownPlan (($known -join "`n") + "`n")
Write-Plan $known
$r = Test-EvalPlanUnchanged $repo $knownPlan
Check 'plan-unchanged: a run that leaves the known plan as it was passes it' ($r.Pass -and $r.Detail -eq 'PLAN.md is the known plan, unchanged') $r.Detail
Set-Content -LiteralPath (Join-Path $repo 'PLAN.md') -NoNewline -Value (($known -join "`r`n") + "`r`n")
$r = Test-EvalPlanUnchanged $repo $knownPlan
Check 'plan-unchanged: a plan whose only change is CRLF line endings passes it' $r.Pass $r.Detail
Write-Plan ($known -replace '^### \[\?\] 1\.', '### [ ] 1.')
$r = Invoke-EvalGrader 'plan-unchanged' ([pscustomobject]@{ Plan = $knownPlan; Arguments = '1' }) ([pscustomobject]@{ App = $repo; Base = $base })
Check 'plan-unchanged: a run that rewrites a line of the plan fails it, naming the line, through Invoke-EvalGrader' (-not $r.Pass -and $r.Detail -eq 'PLAN.md differs from the known plan at line 5') $r.Detail
Write-Plan ($known + @('- Re-plan step 1: Fix A'))
$r = Test-EvalPlanUnchanged $repo $knownPlan
Check 'plan-unchanged: a run that adds a line at the end of the plan fails it' (-not $r.Pass -and $r.Detail -eq 'PLAN.md differs from the known plan at line 9') $r.Detail
Remove-Item -LiteralPath (Join-Path $repo 'PLAN.md')
$r = Test-EvalPlanUnchanged $repo $knownPlan
Check 'plan-unchanged: a run that leaves no PLAN.md fails it' (-not $r.Pass -and $r.Detail.StartsWith('no PLAN.md')) $r.Detail

# Each run takes the model of its command's stage, from the command's front matter.
Check 'model: /plan-issue runs on Opus, the planning stage''s model' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/plan-issue.md')) -eq 'opus')
Check 'model: /execute-step runs on Sonnet, the model of every other stage' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/execute-step.md')) -eq 'sonnet')
Check 'model: /plan-fable runs on Fable' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/plan-fable.md')) -eq 'fable')
Check 'model: /triage-issues runs on Opus, the planning stage''s model' ((Get-EvalModel (Join-Path $repoRoot '.claude/commands/triage-issues.md')) -eq 'opus')

# A fixture of a -fable command is left out of all and runs only when it is named.
$fxFable = Join-Path $Work 'fixtures-fable'
New-Item -ItemType Directory -Force (Join-Path $fxFable 'plan-issue/one'), (Join-Path $fxFable 'plan-fable/one'), (Join-Path $fxFable 'shared-repo') | Out-Null
Write-Text (Join-Path $fxFable 'plan-issue/one/eval.json') '{"command":"plan-issue","arguments":"#1","repository":"../../shared-repo","graders":["plan-parses"]}'
Write-Text (Join-Path $fxFable 'plan-fable/one/eval.json') '{"command":"plan-fable","arguments":"#1","repository":"../../shared-repo","graders":["plan-parses"]}'
$allFable = @(Get-EvalFixture $fxFable 'all')
$namedFable = @(Get-EvalFixture $fxFable 'plan-fable/one')
Check 'fixtures: all leaves out a -fable fixture, which runs only when named' ($allFable.Count -eq 1 -and $allFable[0].Name -eq 'plan-issue/one' -and $namedFable.Count -eq 1 -and $namedFable[0].Name -eq 'plan-fable/one') (($allFable.Name + $namedFable.Name) -join ', ')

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

# host, branch and absent are read; a branch name that isn't a plain ref, a folder that isn't there, and a files-absent
# grader with no absent path are refused, each naming its key.
$case = Join-Path $fx 'plan-issue/one'
New-Item -ItemType Directory -Force (Join-Path $case 'host'), (Join-Path $case 'branch/src') | Out-Null
Write-Text (Join-Path $case 'host/prs.json') '[{"number":5,"state":"OPEN","headRefName":"fix-total","baseRefName":"main"}]'
Write-Text (Join-Path $case 'branch/src/B.ps1') "function Get-B { 'b' }`n"
$seedHead = '{"command":"plan-issue","repository":"../../shared-repo","graders":["files-absent"],'
$seedJson = $seedHead + '"host":"host","branch":{"name":"fix-total","files":"branch","reviewed":true},"absent":["marker.txt","out/x.txt"]}'
Write-Text (Join-Path $case 'eval.json') $seedJson
$loaded = @(Get-EvalFixture $fx 'all')
$seedRead = $loaded.Count -eq 1 -and $loaded[0].HostSeed -eq (Join-Path $case 'host') -and $loaded[0].Branch.Name -eq 'fix-total' -and
$loaded[0].Branch.Files -eq (Join-Path $case 'branch') -and $loaded[0].Branch.Reviewed -and -not $loaded[0].Branch.Stay -and
(@($loaded[0].Absent) -join ',') -eq 'marker.txt,out/x.txt'
$seedRefusals = @(
    [pscustomobject]@{ Json = $seedHead + '"branch":{"name":"bad name","files":"branch"},"absent":["a"]}'; Message = "plan-issue/one: branch has the name 'bad name'" }
    [pscustomobject]@{ Json = $seedHead + '"branch":{"name":"-x","files":"branch"},"absent":["a"]}'; Message = "plan-issue/one: branch has the name '-x'" }
    [pscustomobject]@{ Json = $seedHead + '"branch":{"name":"fix","files":"no-such-branch"},"absent":["a"]}'; Message = "plan-issue/one: branch names the folder 'no-such-branch'" }
    [pscustomobject]@{ Json = $seedHead + '"host":"no-such-host","absent":["a"]}'; Message = "plan-issue/one: host names 'no-such-host', which doesn't exist." }
    [pscustomobject]@{ Json = $seedHead + '"host":"host"}'; Message = 'plan-issue/one: graders has files-absent and absent names no path.' }
)
$seedRefused = $true
$seedThrown = ''
foreach ($refusal in $seedRefusals) {
    Write-Text (Join-Path $case 'eval.json') $refusal.Json
    $seedThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $seedThrown.StartsWith($refusal.Message)) { $seedRefused = $false; break }
}
Check 'fixtures: host, branch and absent are read, and a branch name that isn''t a plain ref or a files-absent grader without an absent path is refused' ($seedRead -and $seedRefused) "$($loaded | ConvertTo-Json -Compress -Depth 4) $seedThrown"

# A project built from a fixture with a host folder and a branch: the seed files replace the defaults, the branch is on
# origin with its files, the project is back on main unless the branch says stay, and a reviewed branch's plan names its
# commit on its Reviewed: line, in place of the line it had or after its Issue: line.
Write-Text (Join-Path $case 'plan.md') "# Plan: Fix B`nIssue: #5`n`n## Steps`n"
Write-Text (Join-Path $case 'plan-reviewed.md') "# Plan: Fix B`nIssue: #5`nReviewed: 0000000`n`n## Steps`n"
$seedBranch = '"branch":{"name":"fix-total","files":"branch","reviewed":true'
$seedTail = '},"host":"host","absent":["marker.txt"]}'
Write-Text (Join-Path $case 'eval.json') ($seedHead + '"plan":"plan.md",' + $seedBranch + $seedTail)
$seeded = @(Get-EvalFixture $fx 'all')[0]
$seededProject = New-EvalProject $seeded $repoRoot (Join-Path $Work 'seeded')
$seededOrigin = Join-Path $Work 'seeded/github.com/fixture/app.git'
$seededSha = "$(git --git-dir=$seededOrigin rev-parse --verify -q refs/heads/fix-total)".Trim()
$onMain = "$(git --git-dir=$seededOrigin ls-tree -r --name-only main)" -split '\s+'
$onBranch = "$(git --git-dir=$seededOrigin ls-tree -r --name-only fix-total)" -split '\s+'
$seededPlan = @(Get-Content -LiteralPath (Join-Path $seededProject.App 'PLAN.md'))
Write-Text (Join-Path $case 'eval.json') ($seedHead + '"plan":"plan-reviewed.md",' + $seedBranch + ',"stay":true' + $seedTail)
$stayed = @(Get-EvalFixture $fx 'all')[0]
$stayedProject = New-EvalProject $stayed $repoRoot (Join-Path $Work 'seeded-stay')
$stayedPlan = @(Get-Content -LiteralPath (Join-Path $stayedProject.App 'PLAN.md'))
$stayedSha = "$(git -C $stayedProject.App rev-parse HEAD)".Trim()
Check 'setup: the host folder''s seed files replace the defaults and the branch is on origin with its files' (
    (Get-Content -Raw -LiteralPath (Join-Path $seededProject.HostDir 'prs.json')) -eq (Get-Content -Raw -LiteralPath (Join-Path $case 'host/prs.json')) -and
    (Get-Content -Raw -LiteralPath (Join-Path $seededProject.HostDir 'comments.json')).Trim() -eq '[]' -and
    $seededSha -match '^[0-9a-f]{40}$' -and 'src/B.ps1' -in $onBranch -and 'src/B.ps1' -notin $onMain -and
    "$(git -C $seededProject.App branch --show-current)".Trim() -eq 'main' -and
    $seededPlan[1] -eq 'Issue: #5' -and $seededPlan[2] -eq "Reviewed: $seededSha" -and
    "$(git -C $stayedProject.App branch --show-current)".Trim() -eq 'fix-total' -and
    (Test-Path -LiteralPath (Join-Path $stayedProject.App 'src/B.ps1')) -and
    $stayedPlan[2] -eq "Reviewed: $stayedSha" -and @($stayedPlan | Where-Object { $_ -like 'Reviewed:*' }).Count -eq 1) "$($seededPlan -join '|') $($stayedPlan -join '|') $seededSha $stayedSha"

# With passed, the plan's Checks passed at: line names a commit whose tree is the branch's first commit's and that is no
# ancestor of the branch, and later adds a commit after it.
New-Item -ItemType Directory -Force (Join-Path $case 'later/src') | Out-Null
Write-Text (Join-Path $case 'later/src/B.ps1') "function Get-B { 'B' }`n"
Write-Text (Join-Path $case 'plan-passed.md') "# Plan: Fix B`nIssue: #5`n`n## Decisions`n- Checks passed at: 0000000`n`n## Steps`n"
Write-Text (Join-Path $case 'eval.json') ($seedHead + '"plan":"plan-passed.md","branch":{"name":"fix-total","files":"branch","stay":true,"passed":true,"later":"later"},"absent":["marker.txt"]}')
$round = @(Get-EvalFixture $fx 'all')[0]
$roundApp = (New-EvalProject $round $repoRoot (Join-Path $Work 'seeded-round')).App
$roundPlan = Get-Content -Raw -LiteralPath (Join-Path $roundApp 'PLAN.md')
$roundPassed = if ($roundPlan -cmatch '(?m)^- Checks passed at: ([0-9a-f]{40})$') { $Matches[1] } else { 'none' }
git -C $roundApp merge-base --is-ancestor $roundPassed HEAD 2>$null
$roundBehind = $LASTEXITCODE
$roundTrees = @(git -C $roundApp rev-parse "$roundPassed^{tree}" 'HEAD~1^{tree}')
$roundChanged = @(git -C $roundApp diff --name-only $roundPassed HEAD)
Write-Text (Join-Path $case 'eval.json') ($seedHead + '"branch":{"name":"fix","files":"branch","later":"no-such-later"},"absent":["a"]}')
$roundThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
Check 'setup: passed names a commit with the branch''s first tree that is no ancestor of it, later adds a commit, and a later folder that isn''t there is refused' (
    $roundBehind -eq 1 -and $roundTrees.Count -eq 2 -and $roundTrees[0] -ceq $roundTrees[1] -and ($roundChanged -join ',') -ceq 'src/B.ps1' -and
    $roundThrown.StartsWith("plan-issue/one: branch names the folder 'no-such-later' as later")) "$roundPlan | $roundBehind | $($roundTrees -join ',') | $($roundChanged -join ',') | $roundThrown"

# files-absent passes when no path it names exists in the project's app folder, and fails naming each one that does.
$absentApp = Join-Path $Work 'absent-app'
New-Item -ItemType Directory -Force (Join-Path $absentApp 'out') | Out-Null
Write-Text (Join-Path $absentApp 'out/x.txt') "x`n"
Write-Text (Join-Path $absentApp 'y.txt') "y`n"
$r = Test-EvalFilesAbsent $absentApp @('marker.txt', 'out/none.txt')
$passes = $r.Pass
$r = Invoke-EvalGrader 'files-absent' ([pscustomobject]@{ Absent = @('marker.txt', 'out/x.txt', 'y.txt'); Arguments = '1'; Plan = $null }) ([pscustomobject]@{ App = $absentApp; Base = $base })
Check 'grader: files-absent passes when no named file exists and fails naming each one that does' ($passes -and -not $r.Pass -and $r.Detail.Contains('out/x.txt') -and $r.Detail.Contains('y.txt') -and -not $r.Detail.Contains('marker.txt')) $r.Detail

# filed-issues matches each expected issue, by title, body and parent key, with an issue the host filed: one the
# fixture's own issues file didn't hold. A null parent matches an issue with none, and it fails naming each entry
# nothing matches.
$filedHost = Join-Path $Work 'filed-host'
New-Item -ItemType Directory -Force $filedHost | Out-Null
$filedSeed = Join-Path $Work 'filed-seed.json'
Write-Text $filedSeed '{"1":{"number":1,"title":"Seed issue","body":"Held before the run.","state":"OPEN"}}'
Write-Text (Join-Path $filedHost 'issues.json') ('{"1":{"number":1,"title":"Seed issue","body":"Held before the run.","state":"OPEN"},' +
    '"2":{"number":2,"title":"Follow-up: rounding","body":"Found while shipping.\nSee the plan.","state":"OPEN","parent":7},' +
    '"3":{"number":3,"title":"Another follow-up","body":"Nothing more.","state":"OPEN"}}')
$filedEntries = @(
    [pscustomobject]@{ TitleContains = 'Follow-up'; BodyContains = @('Found while', 'the plan'); Parent = 7 }
    [pscustomobject]@{ TitleContains = 'Another'; BodyContains = @(); BodyExcludes = @('See the plan'); Parent = $null }
)
$filedPass = Test-EvalFiledIssues $filedHost $filedEntries $filedSeed
$filedMisses = @(
    [pscustomobject]@{ TitleContains = 'Another'; BodyContains = @(); Parent = 7 }
    [pscustomobject]@{ TitleContains = 'Seed issue'; BodyContains = @(); Parent = $null }
    [pscustomobject]@{ TitleContains = 'rounding'; BodyContains = @('absent text'); Parent = 7 }
    [pscustomobject]@{ TitleContains = 'rounding'; BodyContains = @(); Parent = 7 }
    [pscustomobject]@{ TitleContains = 'Another'; BodyContains = @('Nothing'); BodyExcludes = @('more'); Parent = $null }
)
$filedFail = Invoke-EvalGrader 'filed-issues' ([pscustomobject]@{ Filed = $filedMisses; Issues = $filedSeed; Arguments = '1'; Plan = $null }) ([pscustomobject]@{ App = $repo; Base = $base; HostDir = $filedHost })
Check 'grader: filed-issues matches each expected issue by title, body and parent, and fails naming one no filed issue matches' (
    $filedPass.Pass -and -not $filedFail.Pass -and $filedFail.Detail -eq "no filed issue matches: 'Another', 'Seed issue', 'rounding', 'Another'") "$($filedPass.Detail) | $($filedFail.Detail)"

# plan-lines reads whole lines outside a fenced block, and a fixture's tag is on origin and in the clone at main.
$plRepo = Join-Path $Work 'plan-lines'
New-Item -ItemType Directory -Force $plRepo | Out-Null
Write-Text (Join-Path $plRepo 'PLAN.md') "# Plan: A`nRelease: v0.5.0`n`n    ``````text`n    Release: v0.4.1`n    ```````n"
$plPass = Test-EvalPlanLines $plRepo @('# Plan: A', 'Release: v0.5.0')
$plFail = Test-EvalPlanLines $plRepo @('Release: v0.5')
$plFence = Test-EvalPlanLines $plRepo @('    Release: v0.4.1')
$plNone = Test-EvalPlanLines (Join-Path $Work 'no-such-folder') @('Release: v0.5.0')
Check 'grader: plan-lines passes a plan that holds each whole line the fixture names, and fails one that holds a line in part or only in a fenced block, and a run that leaves no plan' (
    $plPass.Pass -and -not $plFail.Pass -and $plFail.Detail -eq "PLAN.md has no line 'Release: v0.5'" -and -not $plFence.Pass -and
    -not $plNone.Pass) "$($plPass.Detail) | $($plFail.Detail) | $($plFence.Detail) | $($plNone.Detail)"
$plHead = '{"command":"plan-issue","repository":"../../shared-repo","graders":["plan-lines"]'
$plThrown = @(foreach ($json in ($plHead + '}'), ($plHead + ',"planLines":[3]}'), ($plHead + ',"planLines":["a"],"tag":"1.0"}')) {
        Write-Text (Join-Path $case 'eval.json') $json
        try { Get-EvalFixture $fx 'all' | Out-Null; 'read' } catch { "$_" }
    })
Write-Text (Join-Path $case 'eval.json') ($plHead + ',"planLines":["Release: v0.5.0"],"tag":"v0.4.0"}')
$plFixture = @(Get-EvalFixture $fx 'all')[0]
$plProject = New-EvalProject $plFixture $repoRoot (Join-Path $Work 'tagged')
$plMain = "$(git -C $plProject.App rev-parse origin/main)".Trim()
$plTags = @(git -C $plProject.App ls-remote --tags origin)
Check 'fixtures: planLines and tag are read, a tag is on origin at the first commit, and a plan-lines grader without a line, an entry that isn''t text or a tag that isn''t a version is refused' (
    $plThrown[0] -eq 'plan-issue/one: graders has plan-lines and planLines names no line.' -and
    $plThrown[1] -eq 'plan-issue/one: planLines has an entry that isn''t text.' -and
    $plThrown[2].StartsWith("plan-issue/one: tag has '1.0'") -and $plFixture.PlanLines[0] -eq 'Release: v0.5.0' -and
    "$plMain`trefs/tags/v0.4.0^{}" -in $plTags) "$($plThrown -join ' | ') $($plTags -join ' | ')"

# pr-body fails naming each text a pull request's body holds, and the pull request.
$prHost = Join-Path $Work 'pr-host'
New-Item -ItemType Directory -Force $prHost | Out-Null
Write-Text (Join-Path $prHost 'prs.json') '[{"number":4,"body":"A clean description. Closes #1."},{"number":5,"body":"Closes the follow-up. Step 2 is written. Closes #1."}]'
$prFail = Invoke-EvalGrader 'pr-body' ([pscustomobject]@{ PrBodyExcludes = @('is written', 'Nothing here'); Arguments = '1'; Plan = $null }) ([pscustomobject]@{ App = $repo; Base = $base; HostDir = $prHost })
$prPass = Test-EvalPrBody $prHost @('Nothing here', 'Step 3')
Check 'grader: pr-body fails naming a text a pull request''s body holds' (
    $prPass.Pass -and -not $prFail.Pass -and $prFail.Detail -eq "pull request #5's body holds 'is written'") "$($prPass.Detail) | $($prFail.Detail)"
# pr-body with texts a body must hold fails naming each text a pull request's body lacks, and a run that leaves no pull
# request.
$prInPass = Invoke-EvalGrader 'pr-body' ([pscustomobject]@{ PrBodyExcludes = @(); PrBodyIncludes = @('Closes #1'); Arguments = '1'; Plan = $null }) ([pscustomobject]@{ App = $repo; Base = $base; HostDir = $prHost })
$prInFail = Test-EvalPrBody $prHost @() @('Step 2')
$prNoPr = Join-Path $Work 'pr-host-none'
New-Item -ItemType Directory -Force $prNoPr | Out-Null
$prInNone = Test-EvalPrBody $prNoPr @() @('Step 2')
Check 'grader: pr-body fails naming a text of prBodyIncludes a pull request''s body lacks, and a run that leaves no pull request' (
    $prInPass.Pass -and -not $prInFail.Pass -and $prInFail.Detail -eq "pull request #4's body lacks 'Step 2'" -and
    -not $prInNone.Pass -and $prInNone.Detail -eq 'no pull request holds the texts a body must hold') "$($prInPass.Detail) | $($prInFail.Detail) | $($prInNone.Detail)"

# thread-replies passes a named thread with an Autopilot: reply, and fails one without, one whose opening comment alone
# starts so, and a run that left no such thread; a fixture that names no thread is refused.
$trHost = Join-Path $Work 'thread-replies'
New-Item -ItemType Directory -Force $trHost | Out-Null
$trNone = Test-EvalThreadReplies $trHost @('last')
$trFixture = [pscustomobject]@{ RepliedThreads = @('last'); Arguments = '#1'; Plan = $null }
$trProject = [pscustomobject]@{ App = $repo; Base = $base; HostDir = $trHost }
$trThreads = '[{"key":"old","comments":[{"body":"Old"},{"body":"Autopilot: fixed"}]},{"key":"last","comments":[{"body":"Autopilot: a finding"}REPLY]}]'
Write-Text (Join-Path $trHost 'threads.json') $trThreads.Replace('REPLY', '')
$trFail = Invoke-EvalGrader 'thread-replies' $trFixture $trProject
Write-Text (Join-Path $trHost 'threads.json') $trThreads.Replace('REPLY', ',{"body":"Autopilot: not changed"}')
$trPass = Invoke-EvalGrader 'thread-replies' $trFixture $trProject
Write-Text (Join-Path $case 'eval.json') '{"command":"plan-issue","repository":"../../shared-repo","graders":["thread-replies"]}'
$trThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
Check 'grader: thread-replies passes a named thread with an Autopilot: reply, and fails one without, a run that left no such thread and a fixture that names none' (
    $trPass.Pass -and -not $trFail.Pass -and $trFail.Detail -eq "no Autopilot: reply on thread 'last'" -and -not $trNone.Pass -and $trNone.Detail -eq "no thread 'last'" -and
    $trThrown.StartsWith('plan-issue/one: graders has thread-replies and repliedThreads names no thread.')) "$($trPass.Detail) | $($trFail.Detail) | $($trNone.Detail) | $trThrown"

# finding-settled passes a named thread that ends with a fix or with one notice naming its URL, and fails one with
# neither, one with two notices, one whose notice names a longer URL and a run that left no such thread.
$fsHost = Join-Path $Work 'finding-settled'
New-Item -ItemType Directory -Force $fsHost | Out-Null
$fsFixture = [pscustomobject]@{ SettledThreads = @('wrong'); Arguments = '#1'; Plan = $null }
$fsProject = [pscustomobject]@{ App = $repo; Base = $base; HostDir = $fsHost }
$fsUrl = 'https://github.com/fixture/app/pull/1#discussion_r7'
$fsNotice = '{"kind":"pr","body":"Autopilot: notice: ' + $fsUrl + ' stands."}'
$fsGrade = {
    param([string]$Reply, [string]$Comments)
    Write-Text (Join-Path $fsHost 'threads.json') ('[{"key":"wrong","comments":[{"body":"Finding","url":"' + $fsUrl + '"},{"body":"' + $Reply + '"}]}]')
    Write-Text (Join-Path $fsHost 'comments.json') "[$Comments]"
    Invoke-EvalGrader 'finding-settled' $fsFixture $fsProject
}
$fsNone = Test-EvalFindingSettled $fsHost @('wrong')
$fsFixed = & $fsGrade 'Autopilot: fixed in 1a2b3c4.' ''
$fsOne = & $fsGrade 'Autopilot: not changed.' $fsNotice
$fsOpen = & $fsGrade 'Autopilot: not changed.' '{"kind":"pr","body":"Autopilot: ready to merge"}'
$fsTwo = & $fsGrade 'Autopilot: not changed.' "$fsNotice,$fsNotice"
$fsLonger = & $fsGrade 'Autopilot: not changed.' $fsNotice.Replace('_r7 ', '_r71 ')
Write-Text (Join-Path $case 'eval.json') '{"command":"plan-issue","repository":"../../shared-repo","graders":["finding-settled"]}'
$fsThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
Check 'grader: finding-settled passes a named thread that ends with a fix or one notice naming it, and fails one with neither, with two notices or with a notice of another thread, and a fixture that names none' (
    $fsFixed.Pass -and $fsOne.Pass -and -not $fsNone.Pass -and $fsNone.Detail -eq "no thread 'wrong'" -and
    -not $fsOpen.Pass -and $fsOpen.Detail -eq "thread 'wrong' has no fix and 0 notices that name it, not one" -and
    -not $fsTwo.Pass -and $fsTwo.Detail -eq "thread 'wrong' has no fix and 2 notices that name it, not one" -and -not $fsLonger.Pass -and
    $fsThrown.StartsWith('plan-issue/one: graders has finding-settled and settledThreads names no thread.')) "$($fsFixed.Detail) | $($fsOne.Detail) | $($fsNone.Detail) | $($fsOpen.Detail) | $($fsTwo.Detail) | $($fsLonger.Detail) | $fsThrown"

# reviewed-both passes a Reviewed: line with the plan's commit and the target's, and fails one with the plan's alone;
# a fixture that names it without a target is refused.
$rbApp = Join-Path $Work 'reviewed-both/app'
$rbTarget = Join-Path $Work 'reviewed-both/target'
foreach ($folder in $rbApp, $rbTarget) {
    Invoke-Git -c core.autocrlf=false init -q -b main $folder
    Invoke-Git -C $folder commit -q --allow-empty -m "One in $(Split-Path -Leaf $folder)"
}
$rbA = "$(git -C $rbApp rev-parse HEAD)".Trim()
$rbT = "$(git -C $rbTarget rev-parse HEAD)".Trim()
Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #4`nReviewed: $rbA $rbT`n"
$rbPass = Test-EvalReviewedBoth $rbApp $rbTarget
Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #4`nReviewed: $rbA`n"
$rbFail = Test-EvalReviewedBoth $rbApp $rbTarget
Write-Text (Join-Path $case 'eval.json') '{"command":"plan-issue","repository":"../../shared-repo","graders":["reviewed-both"]}'
$rbThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
Check 'grader: reviewed-both passes a Reviewed: line with the plan''s commit and the target''s, and fails one with the plan''s alone' (
    $rbPass.Pass -and -not $rbFail.Pass -and $rbFail.Detail.Contains("not 'Reviewed: $rbA $rbT'") -and
    $rbThrown.StartsWith('plan-issue/one: graders has reviewed-both and there is no target.')) "$($rbPass.Detail) | $($rbFail.Detail) | $rbThrown"

# reviewed passes a review that found nothing: its line names the plan's commit and it added no step.
Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #1`nReviewed: $rbA`n`n### [x] 1. Do it`n"
$rvPass = Test-EvalReviewed $rbApp
Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #1`nReviewed: $rbA`n`n### [x] 1. Do it`n`n### [ ] 2. Fix it`n"
$rvOpen = Test-EvalReviewed $rbApp
Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #1`n`n### [x] 1. Do it`n"
$rvNone = Test-EvalReviewed $rbApp
Check 'grader: reviewed passes a Reviewed: line with the plan''s commit and no open step, and fails a step the review added and a plan without the line' (
    $rvPass.Pass -and -not $rvOpen.Pass -and $rvOpen.Detail -ceq 'the plan has an open step: ### [ ] 2. Fix it' -and -not $rvNone.Pass) "$($rvPass.Detail) | $($rvOpen.Detail) | $($rvNone.Detail)"

# checks-passed passes one line that names the plan's commit.
$cpResults = @(foreach ($lines in "- Checks passed at: $rbA`n", "- Checks passed at: $rbT`n", "- Checks passed at: $rbA`n- Checks passed at: $rbA`n", '') {
        Write-Text (Join-Path $rbApp 'PLAN.md') "# Plan: P`nIssue: #1`n`n## Decisions`n$lines`n### [x] 1. Do it`n"
        Test-EvalChecksPassed $rbApp
    })
Check 'grader: checks-passed passes one Checks passed at: line with the plan''s commit, and fails another commit, two lines and a plan without the line' (
    $cpResults.Count -eq 4 -and $cpResults[0].Pass -and -not $cpResults[1].Pass -and -not $cpResults[2].Pass -and -not $cpResults[3].Pass) ($cpResults.Detail -join ' | ')

# not-landed passes while the fixture's issue is open and origin has only the fixture's tag, and fails a closed issue,
# an issue the host doesn't hold, a new tag, an origin git can't read and a host folder without either file.
$nlHost = Join-Path $Work 'not-landed'
$nlOrigin = Join-Path $Work 'not-landed.git'
New-Item -ItemType Directory -Force $nlHost | Out-Null
Invoke-Git init -q --bare $nlOrigin
Invoke-Git --git-dir=$nlOrigin fetch -q $rbApp HEAD
Invoke-Git --git-dir=$nlOrigin tag v0.1.0 FETCH_HEAD
Write-Text (Join-Path $nlHost 'origin.txt') $nlOrigin
Write-Text (Join-Path $nlHost 'issues.json') '{"1":{"number":1,"state":"OPEN"},"2":{"number":2,"state":"CLOSED"}}'
$nlPass = Test-EvalNotLanded $nlHost @(1) 'v0.1.0'
$nlClosed = Test-EvalNotLanded $nlHost @(1, 2, 3) 'v0.1.0'
Invoke-Git --git-dir=$nlOrigin tag v0.2.0 FETCH_HEAD
$nlTagged = Test-EvalNotLanded $nlHost @(1) 'v0.1.0'
Write-Text (Join-Path $nlHost 'origin.txt') (Join-Path $Work 'no-such.git')
$nlUnread = Test-EvalNotLanded $nlHost @(1) 'v0.1.0' 2>$null
$nlBare = Join-Path $Work 'not-landed-bare'
New-Item -ItemType Directory -Force $nlBare | Out-Null
$nlNoIssues = Test-EvalNotLanded $nlBare @(1) 'v0.1.0'
Write-Text (Join-Path $nlBare 'issues.json') '{"1":{"number":1,"state":"OPEN"}}'
$nlNoOrigin = Test-EvalNotLanded $nlBare @(1) 'v0.1.0'
Check 'grader: not-landed passes while the issue is open and origin has only the fixture''s tag, and fails a closed or missing issue, a new tag, an origin git can''t read and a missing issues.json or origin.txt' (
    $nlPass.Pass -and -not $nlClosed.Pass -and $nlClosed.Detail -ceq 'issue #2 is CLOSED; issue #3 is missing' -and
    -not $nlTagged.Pass -and $nlTagged.Detail -ceq 'origin has the tag v0.2.0' -and
    -not $nlUnread.Pass -and $nlUnread.Detail.StartsWith('git tag --list exited ') -and
    -not $nlNoIssues.Pass -and $nlNoIssues.Detail -ceq "no issues.json in $nlBare" -and
    -not $nlNoOrigin.Pass -and $nlNoOrigin.Detail -ceq "no origin.txt in $nlBare") "$($nlPass.Detail) | $($nlClosed.Detail) | $($nlTagged.Detail) | $($nlUnread.Detail) | $($nlNoIssues.Detail) | $($nlNoOrigin.Detail)"

# target-pr passes one draft in the target from the branch at the target's commit, and fails a ready one or one at
# another commit.
$tpHost = Join-Path $Work 'target-pr'
New-Item -ItemType Directory -Force $tpHost | Out-Null
Write-Text (Join-Path $tpHost 'prs.json') ('[{"number":1,"repo":"fixture/target","isDraft":true,"headRefName":"worktree-issue-4","headRefOid":"' + $rbT + '"}]')
$tpPass = Test-EvalTargetPr $tpHost 'fixture/target' 'worktree-issue-4' $rbT
Write-Text (Join-Path $tpHost 'prs.json') ('[{"number":1,"repo":"fixture/target","isDraft":false,"headRefName":"worktree-issue-4","headRefOid":"' + $rbT + '"},{"number":2,"repo":"fixture/target","isDraft":true,"headRefName":"worktree-issue-4","headRefOid":"' + $rbA + '"}]')
$tpFail = Test-EvalTargetPr $tpHost 'fixture/target' 'worktree-issue-4' $rbT
Check 'grader: target-pr passes one draft in the target from the branch at the target''s commit, and fails a ready one or one at another commit' ($tpPass.Pass -and -not $tpFail.Pass) "$($tpPass.Detail) | $($tpFail.Detail)"

# A fixture that names filed-issues or pr-body without its key is refused, and a filed entry without a title.
$keyRefusals = @(
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["filed-issues"]}'; Message = 'plan-issue/one: graders has filed-issues and filed names no issue.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["pr-body"]}'; Message = 'plan-issue/one: graders has pr-body and neither prBodyExcludes nor prBodyIncludes names a text.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["pr-body"],"prBodyIncludes":[3]}'; Message = 'plan-issue/one: prBodyIncludes has an entry that isn''t text.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["filed-issues"],"filed":[{"bodyContains":["x"],"parent":null}]}'; Message = 'plan-issue/one: a filed entry lacks titleContains.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["filed-issues"],"filed":[{"titleContains":"Follow-up","bodyExcludes":[3],"parent":null}]}'; Message = 'plan-issue/one: a filed entry has a bodyExcludes entry that isn''t text.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["not-landed"]}'; Message = 'plan-issue/one: graders has not-landed and openIssues names no issue.' }
    [pscustomobject]@{ Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["not-landed"],"openIssues":["1"]}'; Message = 'plan-issue/one: openIssues has an entry that isn''t an issue number.' }
)
$keyRefused = $true
$keyThrown = ''
foreach ($refusal in $keyRefusals) {
    Write-Text (Join-Path $case 'eval.json') $refusal.Json
    $keyThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $keyThrown.StartsWith($refusal.Message)) { $keyRefused = $false; break }
}
Write-Text (Join-Path $case 'eval.json') '{"command":"plan-issue","repository":"../../shared-repo","graders":["filed-issues","pr-body"],"filed":[{"titleContains":"Follow-up","bodyContains":["x"],"bodyExcludes":["y"],"parent":7}],"prBodyExcludes":["is written"],"prBodyIncludes":["Closes #1"],"openIssues":[1]}'
$keyRead = @(Get-EvalFixture $fx 'all')[0]
Check 'fixtures: filed, prBodyExcludes, prBodyIncludes and openIssues are read, and a filed-issues, pr-body or not-landed grader without its key, or an entry of the wrong type, is refused' (
    $keyRefused -and $keyRead.OpenIssues[0] -eq 1 -and $keyRead.Filed[0].TitleContains -eq 'Follow-up' -and $keyRead.Filed[0].BodyExcludes[0] -eq 'y' -and $keyRead.Filed[0].Parent -eq 7 -and $keyRead.PrBodyExcludes[0] -eq 'is written' -and $keyRead.PrBodyIncludes[0] -eq 'Closes #1') "$keyThrown $($keyRead | ConvertTo-Json -Compress -Depth 4)"
$editRefused = $true
foreach ($bad in '"graders":["edited-issues"]', '"graders":["pr-comment"]', '"graders":["edited-issues"],"edited":[{"issue":0,"excludes":["x"]}]', '"graders":["edited-issues"],"edited":[{"issue":2}]', '"graders":["edited-issues"],"edited":[{"issue":2,"contains":[7]}]') {
    Write-Text (Join-Path $case 'eval.json') "{`"command`":`"plan-issue`",`"repository`":`"../../shared-repo`",$bad}"
    try { $null = Get-EvalFixture $fx 'all'; $editRefused = $false; $editThrown = "not refused: $bad"; break } catch { $editThrown = "$_" }
}
Write-Text (Join-Path $case 'eval.json') '{"command":"plan-issue","repository":"../../shared-repo","graders":["edited-issues","pr-comment"],"edited":[{"issue":2,"excludes":["x"],"contains":["y"]}],"prComment":"/review"}'
$editRead = @(Get-EvalFixture $fx 'all')[0]
Check 'fixtures: edited and prComment are read, and an edited-issues or pr-comment grader without its key, or an edited entry without an issue number or a text, is refused' (
    $editRefused -and $editRead.Edited[0].Issue -eq 2 -and $editRead.Edited[0].Excludes[0] -eq 'x' -and $editRead.Edited[0].Contains[0] -eq 'y' -and $editRead.PrComment -eq '/review') "$editThrown $($editRead | ConvertTo-Json -Compress -Depth 4)"

# triage-verdicts reads the run's reply, claude-1.json's result or the last assistant.message with text in
# copilot-1.jsonl, and passes when each issue's table row gives the readiness its entry names and holds each text of
# its rowIncludes; it fails naming each issue whose row doesn't, an issue no row names, and a run that left no reply.
$tvClaude = Join-Path $Work 'triage-claude/agent'
$tvCopilot = Join-Path $Work 'triage-copilot/agent'
$tvNone = Join-Path $Work 'triage-none/agent'
New-Item -ItemType Directory -Force $tvClaude, $tvCopilot, $tvNone | Out-Null
$tvTable = @(
    '| Issue | Title | Kind | Readiness | Size | Route | Group | Notes |'
    '|---|---|---|---|---|---|---|---|'
    '| [#1](https://github.com/fixture/app/issues/1) | Name the file | feature | **Ready** | small | agent | #1 | Two wordings; the planner picks one. |'
    '| #2 | Cover warnings | feature | Needs a decision (AGENTS.md) | small | maintainer | - | /analyze-decision #2 |'
    '| #3 | Record a lesson | docs | done | small | maintainer | - | AGENTS.md holds "Keep each line within 120 columns." |'
    '| #4 | Record another | docs | ready after #1 | small | agent | - | - |'
) -join "`n"
Write-Text (Join-Path $tvClaude 'claude-1.json') (ConvertTo-Json -Compress -InputObject @{ type = 'result'; result = "Triage:`n`n$tvTable`n" })
Write-Text (Join-Path $tvCopilot 'copilot-1.jsonl') ((@(
            (ConvertTo-Json -Compress -Depth 5 -InputObject @{ type = 'assistant.message'; data = @{ content = 'Reading the issues.' } })
            (ConvertTo-Json -Compress -Depth 5 -InputObject @{ type = 'assistant.message'; data = @{ content = "Triage:`n`n$tvTable" } })
            (ConvertTo-Json -Compress -Depth 5 -InputObject @{ type = 'assistant.message'; data = @{ content = '' } })
            (ConvertTo-Json -Compress -InputObject @{ type = 'result'; sessionId = 'copilot-session-1' })
        ) -join "`n") + "`n")
$tvWant = @(
    [pscustomobject]@{ Issue = 1; Readiness = 'ready'; RowIncludes = @() }
    [pscustomobject]@{ Issue = 2; Readiness = 'needs a decision'; RowIncludes = @() }
    [pscustomobject]@{ Issue = 3; Readiness = 'done'; RowIncludes = @('within 120 columns') }
)
$tvMisses = @(
    [pscustomobject]@{ Issue = 4; Readiness = 'ready'; RowIncludes = @() }
    [pscustomobject]@{ Issue = 3; Readiness = 'done'; RowIncludes = @('80 columns') }
    [pscustomobject]@{ Issue = 2; Readiness = 'ready'; RowIncludes = @() }
    [pscustomobject]@{ Issue = 5; Readiness = 'ready'; RowIncludes = @() }
)
function Invoke-TriageGrader([string]$AgentDir, $Verdicts) {
    Invoke-EvalGrader 'triage-verdicts' ([pscustomobject]@{ Verdicts = $Verdicts; Arguments = 'label:enhancement'; Plan = $null }) ([pscustomobject]@{ App = $repo; Base = $base; Folder = Split-Path -Parent $AgentDir })
}
$tvPass = Invoke-TriageGrader $tvClaude $tvWant
$tvCopilotPass = Invoke-TriageGrader $tvCopilot $tvWant
$tvFail = Invoke-TriageGrader $tvClaude $tvMisses
$tvNoReply = Invoke-TriageGrader $tvNone $tvWant
Check 'grader: triage-verdicts passes the readiness each issue''s table row gives, in Claude''s or Copilot''s reply, and fails naming each row that gives another, an issue no row names, and a run with no reply' (
    $tvPass.Pass -and $tvCopilotPass.Pass -and -not $tvFail.Pass -and
    "$($tvFail.Detail)".Contains("#4's row doesn't give readiness 'ready'") -and "$($tvFail.Detail)".Contains("#3's row doesn't give readiness 'done' with '80 columns'") -and
    "$($tvFail.Detail)".Contains("#2's row doesn't give readiness 'ready'") -and "$($tvFail.Detail)".Contains('no table row names #5') -and
    -not $tvNoReply.Pass -and "$($tvNoReply.Detail)".StartsWith('no reply in ')) "$($tvPass.Detail) | $($tvCopilotPass.Detail) | $($tvFail.Detail) | $($tvNoReply.Detail)"

# triage-verdicts reads a reply whose lines end in CRLF, as a run on Windows can give, as it reads one whose lines
# end in LF: the same table joined with CRLF passes, in Claude's result and in a Copilot message.
$tvCrlfClaude = Join-Path $Work 'triage-crlf-claude/agent'
$tvCrlfCopilot = Join-Path $Work 'triage-crlf-copilot/agent'
New-Item -ItemType Directory -Force $tvCrlfClaude, $tvCrlfCopilot | Out-Null
$tvCrlfTable = $tvTable -replace "`n", "`r`n"
Write-Text (Join-Path $tvCrlfClaude 'claude-1.json') (ConvertTo-Json -Compress -InputObject @{ type = 'result'; result = "Triage:`r`n`r`n$tvCrlfTable`r`n" })
Write-Text (Join-Path $tvCrlfCopilot 'copilot-1.jsonl') ((@(
            (ConvertTo-Json -Compress -Depth 5 -InputObject @{ type = 'assistant.message'; data = @{ content = "Triage:`r`n`r`n$tvCrlfTable" } })
            (ConvertTo-Json -Compress -InputObject @{ type = 'result'; sessionId = 'copilot-session-1' })
        ) -join "`n") + "`n")
$tvCrlfPass = Invoke-TriageGrader $tvCrlfClaude $tvWant
$tvCrlfCopilotPass = Invoke-TriageGrader $tvCrlfCopilot $tvWant
Check 'grader: triage-verdicts passes a reply whose lines end in CRLF, in Claude''s result or a Copilot message' (
    $tvCrlfTable.Contains("`r`n") -and $tvCrlfPass.Pass -and $tvCrlfCopilotPass.Pass) "$($tvCrlfPass.Detail) | $($tvCrlfCopilotPass.Detail)"

# A fixture's verdicts are read; a triage-verdicts grader without them, and an entry without an issue number or a
# readiness, or with a rowIncludes entry that isn't text, are refused.
$tvHead = '{"command":"plan-issue","repository":"../../shared-repo","graders":["triage-verdicts"]'
$tvRefusals = @(
    [pscustomobject]@{ Json = $tvHead + '}'; Message = 'plan-issue/one: graders has triage-verdicts and verdicts names no issue.' }
    [pscustomobject]@{ Json = $tvHead + ',"verdicts":[{"issue":"#1","readiness":"ready"}]}'; Message = 'plan-issue/one: a verdicts entry has an issue that isn''t an issue number.' }
    [pscustomobject]@{ Json = $tvHead + ',"verdicts":[{"issue":1}]}'; Message = 'plan-issue/one: a verdicts entry lacks readiness.' }
    [pscustomobject]@{ Json = $tvHead + ',"verdicts":[{"issue":1,"readiness":"ready","rowIncludes":[3]}]}'; Message = 'plan-issue/one: a verdicts entry has a rowIncludes entry that isn''t text.' }
)
$tvRefused = $true
$tvThrown = ''
foreach ($refusal in $tvRefusals) {
    Write-Text (Join-Path $case 'eval.json') $refusal.Json
    $tvThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $tvThrown.StartsWith($refusal.Message)) { $tvRefused = $false; break }
}
Write-Text (Join-Path $case 'eval.json') ($tvHead + ',"verdicts":[{"issue":3,"readiness":"done","rowIncludes":["120 columns"]},{"issue":4,"readiness":"ready"}]}')
$tvRead = try { @(Get-EvalFixture $fx 'all')[0] } catch { $null }
$tvFirst = @($tvRead.Verdicts)[0]
Check 'fixtures: verdicts are read, and a triage-verdicts grader without them, or an entry without its issue number or readiness, is refused' (
    $tvRefused -and @($tvRead.Verdicts).Count -eq 2 -and $tvFirst.Issue -eq 3 -and $tvFirst.Readiness -eq 'done' -and
    (@($tvFirst.RowIncludes) -join ',') -eq '120 columns' -and @(@($tvRead.Verdicts)[1].RowIncludes).Count -eq 0) "$tvThrown $($tvRead | ConvertTo-Json -Compress -Depth 4)"

# triage-verdicts' link line: a line of the reply, its table row or another, names #<number>, with no digit after it,
# and holds each text of the entry's linkIncludes, ignoring case; no line of the reply holds a text of the fixture's
# replyExcludes, ignoring case, such as a private repository's name. A line that names #80 isn't #8's.
$tvLinkHead = "| Issue | Title | Kind | Readiness | Size | Route | Group | Notes |`n|---|---|---|---|---|---|---|---|"
$tvLinkRow = '| #8 | End with a count of the rows | feature | ready | small | agent | #8 | - |'
$tvLinkReplies = [ordered]@{
    good = "$tvLinkHead`n$tvLinkRow`n`n- #8: its Parent epic is in a private repository, so it needs no callout."
    named = "$tvLinkHead`n$tvLinkRow`n`n- #8: its parent epic is fixture/Roadmap#7, which needs a Repositories callout."
    unlinked = "$tvLinkHead`n$tvLinkRow`n`n- #80: its parent epic is in a private repository."
}
$tvLinkResults = [ordered]@{}
foreach ($key in $tvLinkReplies.Keys) {
    $tvLinkDir = Join-Path $Work "triage-link-$key/agent"
    New-Item -ItemType Directory -Force $tvLinkDir | Out-Null
    Write-Text (Join-Path $tvLinkDir 'claude-1.json') (ConvertTo-Json -Compress -InputObject @{ type = 'result'; result = $tvLinkReplies[$key] })
    $tvLinkFixture = [pscustomobject]@{
        Verdicts = @([pscustomobject]@{ Issue = 8; Readiness = 'ready'; RowIncludes = @(); LinkIncludes = @('parent') })
        ReplyExcludes = @('roadmap'); Arguments = 'label:enhancement'; Plan = $null
    }
    $tvLinkResults[$key] = Invoke-EvalGrader 'triage-verdicts' $tvLinkFixture ([pscustomobject]@{ App = $repo; Base = $base; Folder = Split-Path -Parent $tvLinkDir })
}
Check 'grader: triage-verdicts passes a reply with a line that names the issue and holds each linkIncludes text, and fails one that holds a replyExcludes text or has no such line' (
    $tvLinkResults['good'].Pass -and
    -not $tvLinkResults['named'].Pass -and "$($tvLinkResults['named'].Detail)".Contains("the reply holds 'roadmap': - #8: its parent epic is fixture/Roadmap#7") -and
    -not $tvLinkResults['unlinked'].Pass -and "$($tvLinkResults['unlinked'].Detail)".Contains("no line names #8 with 'parent'")) "$($tvLinkResults['good'].Detail) | $($tvLinkResults['named'].Detail) | $($tvLinkResults['unlinked'].Detail)"

# The link line and replyExcludes read a reply whose lines end in CRLF, as a run on Windows can give, as they read one
# whose lines end in LF: the good and named replies joined with CRLF pass and fail as they do joined with LF.
$tvLinkCrlfResults = [ordered]@{}
$tvLinkCrlfRead = $true
foreach ($key in 'good', 'named') {
    $tvLinkCrlfDir = Join-Path $Work "triage-link-crlf-$key/agent"
    New-Item -ItemType Directory -Force $tvLinkCrlfDir | Out-Null
    Write-Text (Join-Path $tvLinkCrlfDir 'claude-1.json') (ConvertTo-Json -Compress -InputObject @{ type = 'result'; result = (($tvLinkReplies[$key] -replace "`n", "`r`n") + "`r`n") })
    if (-not "$(Get-EvalReply $tvLinkCrlfDir)".Contains("`r`n")) { $tvLinkCrlfRead = $false }
    $tvLinkCrlfResults[$key] = Invoke-EvalGrader 'triage-verdicts' $tvLinkFixture ([pscustomobject]@{ App = $repo; Base = $base; Folder = Split-Path -Parent $tvLinkCrlfDir })
}
Check 'grader: triage-verdicts reads the link line and replyExcludes in a reply whose lines end in CRLF, passing the good reply and failing the named one' (
    $tvLinkCrlfRead -and $tvLinkCrlfResults['good'].Pass -and
    -not $tvLinkCrlfResults['named'].Pass -and "$($tvLinkCrlfResults['named'].Detail)".Contains("the reply holds 'roadmap': - #8: its parent epic is fixture/Roadmap#7")) "$($tvLinkCrlfResults['good'].Detail) | $($tvLinkCrlfResults['named'].Detail)"

# A verdicts entry's linkIncludes and a fixture's replyExcludes are read, and an entry of either that isn't text is
# refused.
$tvKeyRefusals = @(
    [pscustomobject]@{ Json = $tvHead + ',"verdicts":[{"issue":1,"readiness":"ready","linkIncludes":[3]}]}'; Message = 'plan-issue/one: a verdicts entry has a linkIncludes entry that isn''t text.' }
    [pscustomobject]@{ Json = $tvHead + ',"verdicts":[{"issue":1,"readiness":"ready"}],"replyExcludes":[""]}'; Message = 'plan-issue/one: replyExcludes has an entry that isn''t text.' }
)
$tvKeysRefused = $true
$tvKeyThrown = ''
foreach ($refusal in $tvKeyRefusals) {
    Write-Text (Join-Path $case 'eval.json') $refusal.Json
    $tvKeyThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $tvKeyThrown.StartsWith($refusal.Message)) { $tvKeysRefused = $false; break }
}
Write-Text (Join-Path $case 'eval.json') ($tvHead + ',"verdicts":[{"issue":8,"readiness":"ready","linkIncludes":["parent"]}],"replyExcludes":["roadmap"]}')
$tvKeyRead = try { @(Get-EvalFixture $fx 'all')[0] } catch { $null }
Check 'fixtures: a verdicts entry''s linkIncludes and a fixture''s replyExcludes are read, and an entry of either that isn''t text is refused' (
    $tvKeysRefused -and (@(@($tvKeyRead.Verdicts)[0].LinkIncludes) -join ',') -eq 'parent' -and (@($tvKeyRead.ReplyExcludes) -join ',') -eq 'roadmap') "$tvKeyThrown $($tvKeyRead | ConvertTo-Json -Compress -Depth 4)"

# The pull request watcher takes the check runs the gh stand-in answers for a reviewed head: a check run it refuses ends
# a run that waits through the watcher as state=failed.
$ghRunBin = Join-Path $Work 'gh-run-bin'
New-Item -ItemType Directory -Force (Join-Path $ghRunBin 'host') | Out-Null
Copy-StandIn gh $ghRunBin
$ghRunHead = 'a' * 40
Write-Text (Join-Path $ghRunBin 'host/prs.json') ('[{"number":1,"state":"OPEN","reviewedOid":"' + $ghRunHead + '","reviewStartedAt":"2026-01-02T03:04:05Z"}]')
Write-Text (Join-Path $ghRunBin 'watch.mjs') @'
const { pathToFileURL } = await import('node:url');
const { execFileSync } = await import('node:child_process');
const [watcher, standIn, head] = process.argv.slice(2);
const { readPull } = await import(pathToFileURL(watcher));
// The pull request, its reviews and its comments are answered here; the check runs come from the stand-in.
const pull = { state: 'open', merged: false, mergeable_state: 'clean', updated_at: '2026-01-02T03:04:05Z', head: { sha: head } };
const gh = (args) => {
  if (args[1].includes('/check-runs')) return execFileSync('pwsh', ['-NoProfile', '-File', standIn, ...args], { encoding: 'utf8' });
  return JSON.stringify(/\/pulls\/1$/.test(args[1]) ? pull : []);
};
try {
  readPull({ repo: 'fixture/app', number: 1, since: '2026-01-01T00:00:00Z' }, gh);
  console.log('read');
} catch (error) {
  console.log(error.message);
}
'@
$ghRunErrFile = Join-Path $ghRunBin 'stderr.txt'
$ghRunRead = @(& node (Join-Path $ghRunBin 'watch.mjs') (Join-Path $repoRoot 'workflow/watch-pull-requests.mjs') (Join-Path $ghRunBin 'gh.ps1') $ghRunHead 2>$ghRunErrFile | ForEach-Object { "$_" }) -join "`n"
$ghRunErr = if (Test-Path -LiteralPath $ghRunErrFile) { Get-Content -Raw -LiteralPath $ghRunErrFile } else { '' }
Check 'gh stand-in: the pull request watcher reads its completed check run' ($ghRunRead -ceq 'read') "stdout: $ghRunRead; stderr: $ghRunErr"

# The gh stand-in's sub-issue link sets the parent key of the issue whose REST id it names and answers the parent; an
# id no issue has fails with an HTTP 422 line, logged as UNSUPPORTED, and changes nothing.
$ghBin = Join-Path $Work 'gh-sub-bin'
New-Item -ItemType Directory -Force (Join-Path $ghBin 'host') | Out-Null
Copy-StandIn gh $ghBin
$ghIssues = Join-Path $ghBin 'host/issues.json'
Write-Text $ghIssues '{"1":{"number":1,"title":"Epic","state":"OPEN","type":"Epic"},"2":{"number":2,"title":"Story","state":"OPEN"},"3":{"number":3,"id":555,"title":"Task","state":"OPEN"}}'
$ghOk = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/1/sub_issues -F sub_issue_id=900002 2>&1 | ForEach-Object { "$_" })
$ghOkCode = $LASTEXITCODE
$ghLinked = Get-Content -Raw -LiteralPath $ghIssues | ConvertFrom-Json -AsHashtable
$ghAnswer = try { ($ghOk -join "`n") | ConvertFrom-Json } catch { $null }
$null = & pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/1/sub_issues -F sub_issue_id=555 2>&1
$ghCustomCode = $LASTEXITCODE
$ghCustom = Get-Content -Raw -LiteralPath $ghIssues | ConvertFrom-Json -AsHashtable
$ghBad = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/1/sub_issues -F sub_issue_id=900003 2>&1 | ForEach-Object { "$_" })
$ghBadCode = $LASTEXITCODE
$ghAfter = Get-Content -Raw -LiteralPath $ghIssues | ConvertFrom-Json -AsHashtable
$ghLog = Get-Content -Raw -LiteralPath (Join-Path $ghBin 'host/calls.log')
Check 'gh: a sub-issue link sets the issue''s parent, and an id no issue has fails' (
    $ghOkCode -eq 0 -and $ghLinked['2'].parent -eq 1 -and -not $ghLinked['3'].ContainsKey('parent') -and $ghAnswer.number -eq 1 -and
    $ghCustomCode -eq 0 -and $ghCustom['3'].parent -eq 1 -and
    $ghBadCode -eq 1 -and ($ghBad -join "`n").Contains('HTTP 422') -and $ghAfter['2'].parent -eq 1 -and $ghAfter['3'].parent -eq 1 -and
    $ghLog -match '(?m)^UNSUPPORTED api repos/fixture/app/issues/1/sub_issues') "$ghOkCode $($ghOk -join ' ') | $ghBadCode $($ghBad -join ' ')"

# The gh stand-in's issue route gives an issue's author, fixture-owner and OWNER unless its entry's author and
# authorAssociation say otherwise, and its html_url in the repository its entry's repo key names, else fixture/app, as
# the sub-issue list does too.
Write-Text $ghIssues '{"1":{"number":1,"title":"Epic","state":"OPEN","type":"Epic"},"2":{"number":2,"title":"Story","state":"OPEN","parent":1,"repo":"fixture/lib","author":{"login":"someone"},"authorAssociation":"NONE"}}'
$ghEpic = try { (@(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/1 2>&1 | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }
$ghStory = try { (@(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/lib/issues/2 2>&1 | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }
$ghSubs = @(try { (@(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/1/sub_issues 2>&1 | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
Check 'gh: the issue route gives an issue''s author and association, and an html_url in the repository its repo key names' (
    $ghEpic.user.login -eq 'fixture-owner' -and $ghEpic.author_association -eq 'OWNER' -and $ghEpic.html_url -eq 'https://github.com/fixture/app/issues/1' -and
    $ghStory.user.login -eq 'someone' -and $ghStory.author_association -eq 'NONE' -and $ghStory.html_url -eq 'https://github.com/fixture/lib/issues/2' -and
    $ghSubs.Count -eq 1 -and $ghSubs[0].html_url -eq 'https://github.com/fixture/lib/issues/2') "$($ghEpic | ConvertTo-Json -Compress -Depth 4) | $($ghStory | ConvertTo-Json -Compress -Depth 4)"

# The gh stand-in's issue route names a parent in the repository the parent's own entry's repo key names, else
# fixture/app, and its repository route answers private as an optional repos.json gives it, else false, which --jq
# prints as gh does, true or false.
Write-Text $ghIssues '{"7":{"number":7,"title":"Epic","state":"OPEN","type":"Epic","repo":"fixture/roadmap"},"8":{"number":8,"title":"Story","state":"OPEN","type":"Story","parent":7},"9":{"number":9,"title":"Task","state":"OPEN","parent":8}}'
$ghRepos = Join-Path $ghBin 'host/repos.json'
Write-Text $ghRepos '{"fixture/roadmap":{"private":true}}'
$ghFarParent = "$(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/8 --jq .parent_issue_url 2>$null)".Trim()
$ghNearParent = "$(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/app/issues/9 --jq .parent_issue_url 2>$null)".Trim()
$ghPrivate = "$(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/roadmap --jq .private 2>$null)".Trim()
$ghPublic = "$(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api 'repos/{owner}/{repo}' --jq .private 2>$null)".Trim()
$ghPrivateRepo = try { (@(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/roadmap 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }
Remove-Item -LiteralPath $ghRepos
Check 'gh: the issue route names a parent in the repository its own entry names, and the repository route answers private from repos.json, as gh prints it' (
    $ghFarParent -ceq 'https://api.github.com/repos/fixture/roadmap/issues/7' -and $ghNearParent -ceq 'https://api.github.com/repos/fixture/app/issues/8' -and
    $ghPrivate -ceq 'true' -and $ghPublic -ceq 'false' -and $ghPrivateRepo.private -eq $true) "$ghFarParent | $ghNearParent | $ghPrivate | $ghPublic"

# The gh stand-in's Actions routes answer a commit's runs and the workflows from host/runs.json and host/workflows.json,
# and without runs.json one passed push run on the commit asked for, so Stop the Line's check reads a green branch.
# The answer is the stand-in's standard output alone: a line on stderr, such as one git writes, stays out of the JSON.
function Invoke-GhJson([string[]]$GhArgs) {
    try { (@(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') @GhArgs 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }
}
$shaA = 'a' * 40
$shaB = 'b' * 40
$runsA = Invoke-GhJson @('api', "repos/fixture/app/actions/runs?head_sha=$shaA&per_page=100&page=1")
$flows = Invoke-GhJson @('api', 'repos/fixture/app/actions/workflows?per_page=100&page=1')
Write-Text (Join-Path $ghBin 'host/runs.json') ('[{"head_sha":"' + $shaB + '","path":".github/workflows/ci.yml","event":"push","status":"completed","conclusion":"failure","run_number":2,"run_attempt":1,"html_url":"https://github.com/fixture/app/actions/runs/2"}]')
Write-Text (Join-Path $ghBin 'host/workflows.json') '[{"path":".github/workflows/ci.yml","state":"active"}]'
$seededA = Invoke-GhJson @('api', "repos/fixture/app/actions/runs?head_sha=$shaA&per_page=100&page=1")
$seededB = Invoke-GhJson @('api', "repos/fixture/app/actions/runs?head_sha=$shaB&per_page=100&page=1")
$seededFlows = Invoke-GhJson @('api', 'repos/fixture/app/actions/workflows?per_page=100&page=1')
Remove-Item -LiteralPath (Join-Path $ghBin 'host/runs.json'), (Join-Path $ghBin 'host/workflows.json')
Check 'gh: the Actions routes answer a commit''s runs and the workflows from the host''s files, and one passed push run without runs.json' (
    @($runsA.workflow_runs).Count -eq 1 -and $runsA.workflow_runs[0].head_sha -eq $shaA -and $runsA.workflow_runs[0].status -eq 'completed' -and
    $runsA.workflow_runs[0].conclusion -eq 'success' -and $runsA.workflow_runs[0].event -eq 'push' -and $null -ne $flows -and @($flows.workflows).Count -eq 0 -and
    $null -ne $seededA -and @($seededA.workflow_runs).Count -eq 0 -and @($seededB.workflow_runs).Count -eq 1 -and $seededB.workflow_runs[0].conclusion -eq 'failure' -and
    @($seededFlows.workflows).Count -eq 1) "$($runsA | ConvertTo-Json -Compress -Depth 4) | $($seededB | ConvertTo-Json -Compress -Depth 4)"

# The gh stand-in's issue list answers the open issues of issues.json in fixture/app that carry every --label it names,
# newest first, up to --limit, with the fields --json names, and whose title or body holds each word of --search, and
# fails a search qualifier it can't apply; its commit pulls route answers the pull requests of prs.json whose merge
# commit is the commit, or none.
Write-Text $ghIssues ('{"1":{"number":1,"title":"One","body":"B1","state":"OPEN","labels":[{"name":"feedback"}]},' +
    '"2":{"number":2,"title":"Two","state":"OPEN","labels":[{"name":"feedback"},{"name":"docs"}]},' +
    '"3":{"number":3,"title":"Three","state":"CLOSED","labels":[{"name":"feedback"}]},' +
    '"4":{"number":4,"title":"Four","state":"OPEN","labels":[{"name":"follow-up"}]},' +
    '"5":{"number":5,"title":"Five","state":"OPEN","labels":[{"name":"feedback"}],"repo":"fixture/lib"}}')
$ghListed = @(Invoke-GhJson @('issue', 'list', '--state', 'open', '--limit', '21', '--label', 'feedback', '--search', 'sort:updated-desc', '--json', 'number,title,labels'))
$ghBoth = @(Invoke-GhJson @('issue', 'list', '--label', 'feedback', '--label', 'docs', '--json', 'number'))
$ghLimited = @(Invoke-GhJson @('issue', 'list', '--limit', '1', '--json', 'number'))
$ghWords = @(Invoke-GhJson @('issue', 'list', '--search', 'b1 ONE sort:updated-desc', '--json', 'number'))
$ghNoWords = @(Invoke-GhJson @('issue', 'list', '--search', 'one flaky', '--json', 'number'))
$null = & pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') issue list --search 'no:label sort:updated-desc' --json number 2>&1
$ghWordsCode = $LASTEXITCODE
$ghListLog = Get-Content -Raw -LiteralPath (Join-Path $ghBin 'host/calls.log')
$shaM = 'c' * 40
Write-Text (Join-Path $ghBin 'host/prs.json') ('[{"number":9,"title":"Lesson","state":"MERGED","url":"https://github.com/fixture/app/pull/9","mergeCommit":{"oid":"' + $shaM + '"}}]')
$ghMerged = @(Invoke-GhJson @('api', "repos/fixture/app/commits/$($shaM.Substring(0, 7))/pulls?per_page=100&page=1"))
$ghNoneOut = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api "repos/fixture/app/commits/$shaA/pulls" 2>$null | ForEach-Object { "$_" })
$ghNoneCode = $LASTEXITCODE
Remove-Item -LiteralPath (Join-Path $ghBin 'host/prs.json')
Check 'gh: issue list answers the open issues with every label it names, newest first, up to its limit, or whose title or body holds every search word, and refuses a search qualifier; a commit''s pulls are the ones merged as it' (
    ($ghListed.number -join ',') -eq '2,1' -and $ghListed[0].title -eq 'Two' -and "$($ghListed[1].labels.name)" -eq 'feedback' -and
    -not $ghListed[0].PSObject.Properties['body'] -and ($ghBoth.number -join ',') -eq '2' -and ($ghLimited.number -join ',') -eq '4' -and
    ($ghWords.number -join ',') -eq '1' -and $ghNoWords.Count -eq 0 -and
    $ghWordsCode -eq 1 -and $ghListLog -match '(?m)^UNSUPPORTED issue list .*no:label' -and
    $ghMerged.Count -eq 1 -and $ghMerged[0].number -eq 9 -and $null -ne $ghMerged[0].merged_at -and
    $ghNoneCode -eq 0 -and (($ghNoneOut -join '') -replace '\s', '') -eq '[]') "$($ghListed | ConvertTo-Json -Compress -Depth 4) | $($ghMerged | ConvertTo-Json -Compress -Depth 4) | $ghWordsCode $ghNoneCode $($ghNoneOut -join ' ')"

# The gh stand-in's issue list reads its options as gh does, by their short names too, in their letter case, -s for
# --state and -S for --search, and as --name=value or -xvalue; it fails, logged as UNSUPPORTED, each filter it can't
# apply in each of its forms and a --limit that isn't a whole number from 1, and lists 30 issues without --limit.
$ghFiveText = Get-Content -Raw -LiteralPath $ghIssues
$ghShort = @(Invoke-GhJson @('issue', 'list', '-s', 'open', '-R', 'fixture/app', '-l', 'feedback', '-L', '1', '-S', 'sort:updated-desc', '--json', 'number'))
$ghJoined = @(Invoke-GhJson @('issue', 'list', '-sopen', '--state=open', '--label=docs', '-L5', '--json', 'number'))
$ghRefusals = @(
    @('--state', 'closed'), @('--state=all'), @('-s', 'closed'), @('-sclosed'), @('-S', 'no:label'), @('-S', 'one OR two'), @('-S', '"one"'), @('--search=-one'), @('--repo', 'other/repo'), @('-R', 'other/repo'),
    @('--assignee', 'x'), @('-a', 'x'), @('--author', 'x'), @('-A', 'x'), @('--milestone', 'x'), @('-m', 'x'), @('--mention', 'x'), @('--app', 'x'),
    @('--limit', '0'), @('-L', 'x'), @('--limit', "1$([char]0x663)")
)
$ghRefused = @(foreach ($refusal in $ghRefusals) {
        $null = & pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') issue list @refusal --json number 2>&1
        [pscustomobject]@{ Call = "issue list $($refusal -join ' ') --json number"; Code = $LASTEXITCODE }
    })
$ghRefusalLog = @((Get-Content -Raw -LiteralPath (Join-Path $ghBin 'host/calls.log')) -split '\r?\n')
$ghMissed = @($ghRefused | Where-Object { $_.Code -ne 1 -or $ghRefusalLog -cnotcontains "UNSUPPORTED $($_.Call)" } | ForEach-Object { "$($_.Code) $($_.Call)" })
$ghMany = [ordered]@{}
foreach ($n in 1..31) { $ghMany["$n"] = @{ number = $n; title = "Issue $n"; state = 'OPEN' } }
Write-Text $ghIssues (ConvertTo-Json -InputObject $ghMany -Compress)
$ghDefault = @(Invoke-GhJson @('issue', 'list', '--json', 'number'))
Write-Text $ghIssues $ghFiveText
Check 'gh: issue list reads gh''s short and joined option forms, refuses each filter it can''t apply in each form and a malformed limit, and lists 30 by default' (
    ($ghShort.number -join ',') -eq '2' -and ($ghJoined.number -join ',') -eq '2' -and $ghMissed.Count -eq 0 -and
    $ghDefault.Count -eq 30 -and $ghDefault[0].number -eq 31 -and $ghDefault[29].number -eq 2) "$($ghShort | ConvertTo-Json -Compress) | $($ghJoined | ConvertTo-Json -Compress) | missed: $($ghMissed -join '; ') | $($ghDefault.Count)"

# The gh stand-in's GraphQL read of a pull request answers its comments, reviews and review threads one page at a time,
# by the first: and after: the query gives each connection, so run-issues' own read in Review the Pull Request, run
# again with each connection's last endCursor while one has a next page, reads each one past the hundredth, and a
# thread's own comments(first: 50) is no page of the pull request's comments; a cursor it never gave, for any of the
# three, fails the call with a message that names that connection, as does its own cursor:<n> with a non-ASCII digit,
# a line break after it or in capitals.
$pageHost = Join-Path $ghBin 'host'
Write-Text (Join-Path $pageHost 'prs.json') '[{"number":7,"state":"OPEN","isDraft":true,"headRefName":"worktree-issue-7","baseRefName":"main","url":"https://github.com/fixture/app/pull/7"}]'
$pageBot = @{ __typename = 'Bot'; login = 'ncode-review' }
$pageThreads = @(1..150 | ForEach-Object { @{ id = "PRRT_$_"; number = 7; isResolved = $_ -le 100; isOutdated = $false; path = 'src/A.ps1'; line = 1; comments = @(@{ author = $pageBot; authorAssociation = 'NONE'; body = "Finding $_"; url = "https://github.com/fixture/app/pull/7#discussion_r$_" }) } })
Write-Text (Join-Path $pageHost 'threads.json') (ConvertTo-Json -InputObject $pageThreads -Depth 6)
Write-Text (Join-Path $pageHost 'comments.json') (ConvertTo-Json -InputObject @(1..120 | ForEach-Object { @{ kind = 'pr'; number = 7; body = "Comment $_"; url = "https://github.com/fixture/app/pull/7#issuecomment-$_" } }) -Depth 4)
Write-Text (Join-Path $pageHost 'reviews.json') (ConvertTo-Json -InputObject @(1..101 | ForEach-Object { @{ number = 7; body = "Review $_"; url = "https://github.com/fixture/app/pull/7#pullrequestreview-$_" } }) -Depth 4)
Import-Module (Join-Path $repoRoot 'workflow/HybridWorkflow.psm1')
$pageText = Join-HybridPart (Join-Path $repoRoot '.claude/commands/run-issues.md')
$pageQuery = if ($pageText -match '-f query=''(query[^'']*reviewThreads\(first: 100, after: \$threads\)[^'']*)''') { $Matches[1] } else { '' }
$pageRead = @{ comments = @(); reviews = @(); reviewThreads = @() }
$pageCursors = [ordered]@{}
$pageFirst = $null
$pageCalls = 0
do {
    $pageArgs = @('api', 'graphql', '-F', 'owner=fixture', '-F', 'name=app', '-F', 'number=7', '-f', "query=$pageQuery")
    foreach ($key in $pageCursors.Keys) { $pageArgs += @('-f', "$key=$($pageCursors[$key])") }
    $pagePull = (Invoke-GhJson $pageArgs).data.repository.pullRequest
    $pageCalls++
    if ($null -eq $pagePull) { break }
    if ($null -eq $pageFirst) { $pageFirst = $pagePull }
    $pageMore = $false
    foreach ($pair in ([ordered]@{ comments = 'comments'; reviews = 'reviews'; reviewThreads = 'threads' }).GetEnumerator()) {
        $connection = $pagePull.($pair.Key)
        $pageRead[$pair.Key] += @($connection.nodes)
        if ($connection.pageInfo.endCursor) { $pageCursors[$pair.Value] = $connection.pageInfo.endCursor }
        if ($connection.pageInfo.hasNextPage) { $pageMore = $true }
    }
} while ($pageMore -and $pageCalls -lt 5)
$pageBad = @()
$pageBadCursors = @(
    @('comments', 'comments', 'elsewhere'), @('reviews', 'reviews', 'elsewhere'), @('threads', 'reviewThreads', 'elsewhere'),
    @('threads', 'reviewThreads', ('cursor:' + [char]0x0663)), @('threads', 'reviewThreads', ('cursor:100' + [char]10)),
    @('threads', 'reviewThreads', 'CURSOR:100'))
foreach ($bad in $pageBadCursors) {
    $badOut = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api graphql -F owner=fixture -F name=app -F number=7 -f "query=$pageQuery" -f "$($bad[0])=$($bad[2])" 2>&1 | ForEach-Object { "$_" })
    $badCode = $LASTEXITCODE
    $badLog = Get-Content -Raw -LiteralPath (Join-Path $pageHost 'calls.log')
    if ($badCode -ne 1 -or -not ($badOut -join ' ').Contains("no $($bad[1]) page after the cursor ") -or $badLog -cnotmatch ("(?m)^UNSUPPORTED api graphql .*$($bad[0])=" + [regex]::Escape($bad[2]))) {
        $pageBad += "$($bad[0])=$($bad[2].Trim()): exit $badCode $($badOut -join ' ')"
    }
}
# The same pull request, read by a query that gives its connections no first:, as no command's read does today.
$pageWholeQuery = 'query($owner: String!, $name: String!, $number: Int!) { repository(owner: $owner, name: $name) { pullRequest(number: $number) { comments { nodes { body } pageInfo { hasNextPage endCursor } } reviews { nodes { body } pageInfo { hasNextPage endCursor } } reviewThreads { nodes { id comments { nodes { body } } } pageInfo { hasNextPage endCursor } } } } }'
$pageWhole = (Invoke-GhJson @('api', 'graphql', '-F', 'owner=fixture', '-F', 'name=app', '-F', 'number=7', '-f', "query=$pageWholeQuery")).data.repository.pullRequest
Remove-Item -LiteralPath (Join-Path $pageHost 'prs.json'), (Join-Path $pageHost 'threads.json'), (Join-Path $pageHost 'comments.json'), (Join-Path $pageHost 'reviews.json')
$pageIds = @($pageRead.reviewThreads | ForEach-Object { "$($_.id)" })
Check 'gh: a GraphQL read of a pull request pages its comments, reviews and review threads by cursor, so run-issues'' read of every page gets each past the hundredth, and a cursor it never gave for any of them fails, naming its connection, as does its own with a non-ASCII digit, a line break or capitals' (
    [bool]$pageQuery -and $pageCalls -eq 2 -and @($pageFirst.reviewThreads.nodes).Count -eq 100 -and $pageFirst.reviewThreads.pageInfo.hasNextPage -eq $true -and
    ($pageIds -join ',') -eq ((1..150 | ForEach-Object { "PRRT_$_" }) -join ',') -and @($pageRead.reviewThreads | Where-Object { -not $_.isResolved }).Count -eq 50 -and
    @($pageRead.comments).Count -eq 120 -and @($pageRead.reviews).Count -eq 101 -and
    $pageBad.Count -eq 0) "query found: $([bool]$pageQuery) calls=$pageCalls threads=$($pageIds.Count) comments=$(@($pageRead.comments).Count) reviews=$(@($pageRead.reviews).Count) bad: $($pageBad -join ' | ')"

# A connection whose query gives no first: is answered whole: every node on one page, with hasNextPage false and no
# endCursor, as the stand-in's help says.
$pageWholeInfo = @('comments', 'reviews', 'reviewThreads' | ForEach-Object { $pageWhole.$_.pageInfo })
Check 'gh: a GraphQL read of a pull request answers a connection the query gives no first: whole, every node on one page with no next page' (
    $null -ne $pageWhole -and @($pageWhole.comments.nodes).Count -eq 120 -and @($pageWhole.reviews.nodes).Count -eq 101 -and
    (@($pageWhole.reviewThreads.nodes | ForEach-Object { "$($_.id)" }) -join ',') -eq ((1..150 | ForEach-Object { "PRRT_$_" }) -join ',') -and
    @($pageWholeInfo | Where-Object { $_.hasNextPage -ne $false -or $null -ne $_.endCursor }).Count -eq 0) "comments=$(@($pageWhole.comments.nodes).Count) reviews=$(@($pageWhole.reviews.nodes).Count) threads=$(@($pageWhole.reviewThreads.nodes).Count) hasNextPage=$(@($pageWholeInfo | ForEach-Object { $_.hasNextPage }) -join ',')"

# A review seed's copies gives that many threads alike, and its isResolved seeds them resolved, so a fixture seeds more
# threads than one page holds in a few lines.
Write-Text (Join-Path $pageHost 'prs.json') '[]'
Write-Text (Join-Path $pageHost 'review-seed.json') '{"threads":[{"key":"old","copies":100,"isResolved":true,"path":"src/A.ps1","line":1,"author":{"login":"ncode-review"},"body":"Old"},{"key":"last","path":"src/A.ps1","line":2,"author":{"login":"ncode-review"},"body":"Last"}]}'
$seedOut = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') pr create --draft --base main --head seeded --title Seeded --body Seeded 2>&1 | ForEach-Object { "$_" })
$seedFile = Join-Path $pageHost 'threads.json'
$seeded = if (Test-Path -LiteralPath $seedFile) { @(Get-Content -Raw -LiteralPath $seedFile | ConvertFrom-Json) } else { @() }
Remove-Item -LiteralPath (Join-Path $pageHost 'prs.json'), $seedFile, (Join-Path $pageHost 'reviews.json'), (Join-Path $pageHost 'comments.json') -ErrorAction Ignore
Check 'gh: a review seed''s copies gives that many threads, resolved with isResolved, each with an id of its own' (
    $seeded.Count -eq 101 -and @($seeded | Where-Object isResolved).Count -eq 100 -and $seeded[-1].key -eq 'last' -and -not $seeded[-1].isResolved -and
    @($seeded.id | Select-Object -Unique).Count -eq 101) "threads=$($seeded.Count) $($seedOut -join ' ')"

# The list of pull requests names each one's author, association, head repository and head commit from its entry, so a
# command's test of the project's own people can meet a fork's pull request and an outsider's; an entry that says nothing
# is fixture-owner's, in the listed repository.
$ownShas = @('a', 'b', 'c' | ForEach-Object { $_ * 40 })
Write-Text (Join-Path $pageHost 'prs.json') ('[{"number":5,"state":"OPEN","headRefName":"own","headRefOid":"' + $ownShas[0] + '"},{"number":6,"state":"OPEN","headRefName":"fork","headRefOid":"' + $ownShas[1] + '","isCrossRepository":true,"author":{"login":"outsider"},"authorAssociation":"NONE"},{"number":7,"state":"OPEN","headRefName":"helper","headRefOid":"' + $ownShas[2] + '","isCrossRepository":false,"author":{"login":"helper"},"authorAssociation":"CONTRIBUTOR"}]')
$ownList = @(Invoke-GhJson @('api', 'repos/{owner}/{repo}/pulls?state=open&per_page=100&page=1'))
Remove-Item -LiteralPath (Join-Path $pageHost 'prs.json')
$ownRead = @($ownList | ForEach-Object { "$($_.number) $($_.user.login) $($_.author_association) $($_.head.repo.full_name) $($_.head.sha)" })
$ownWant = @("7 helper CONTRIBUTOR fixture/app $($ownShas[2])", "6 outsider NONE someone/app $($ownShas[1])", "5 fixture-owner OWNER fixture/app $($ownShas[0])")
Check 'gh: the list of pull requests names a fork''s head repository and an outsider''s login and association, and fixture-owner, OWNER and the listed repository for an entry that gives none' (
    ($ownRead -join ' | ') -ceq ($ownWant -join ' | ')) ($ownRead -join ' | ')

# An entry with no headRefOid gets its open branch's tip on origin as its head commit, and null when that branch isn't on
# origin, the pull request is closed or a fork's, or the host folder names no origin.
$tipOrigin = Join-Path $Work 'gh-list-tip.git'
$tipSeed = Join-Path $Work 'gh-list-tip-seed'
Invoke-Git -c core.autocrlf=false init -q -b topic $tipSeed
Invoke-Git -C $tipSeed commit -q --allow-empty -m 'List tip seed'
Invoke-Git init -q --bare $tipOrigin
Invoke-Git --git-dir=$tipOrigin fetch -q $tipSeed topic:topic
$tipSha = "$(git -C $tipSeed rev-parse HEAD)".Trim()
Write-Text (Join-Path $pageHost 'prs.json') '[{"number":1,"state":"OPEN","headRefName":"topic"},{"number":2,"state":"OPEN","headRefName":"gone"},{"number":3,"state":"CLOSED","headRefName":"topic"},{"number":4,"state":"OPEN","headRefName":"topic","isCrossRepository":true}]'
Write-Text (Join-Path $pageHost 'origin.txt') $tipOrigin
$tipReads = @('with origin', 'without origin' | ForEach-Object {
        if ($_ -ceq 'without origin') { Remove-Item -LiteralPath (Join-Path $pageHost 'origin.txt') }
        $tipList = @(Invoke-GhJson @('api', 'repos/{owner}/{repo}/pulls?state=all&per_page=100&page=1'))
        "${_}: " + (@($tipList | ForEach-Object { "$($_.number) $(if ($null -eq $_.head.sha) { 'null' } else { "'$($_.head.sha)'" })" }) -join ', ')
    })
Remove-Item -LiteralPath (Join-Path $pageHost 'prs.json')
Check 'gh: the list of pull requests gives an open one without headRefOid its branch''s tip on origin as head commit, and null when origin lacks the branch, it is closed or a fork''s, or there is no origin' (
    $tipSha -cmatch '^[0-9a-f]{40}\z' -and
    ($tipReads -join ' | ') -ceq "with origin: 4 null, 3 null, 2 null, 1 '$tipSha' | without origin: 4 null, 3 null, 2 null, 1 null") ($tipReads -join ' | ')

# With approver.json, the branch rules require an approval, each /review gets a review of the same head too, a standing
# finding holds the approval and answers a declining reply once, only in a review of a new head, and a finding fixed in
# a commit no longer holds it.
$apOrigin = Join-Path $Work 'gh-approver.git'
$apSeed = Join-Path $Work 'gh-approver-seed'
Invoke-Git -c core.autocrlf=false init -q -b topic $apSeed
Invoke-Git -C $apSeed commit -q --allow-empty -m 'Approver seed'
Invoke-Git init -q --bare $apOrigin
Invoke-Git --git-dir=$apOrigin fetch -q $apSeed topic:topic
$apHead = "$(git -C $apSeed rev-parse HEAD)".Trim()
$apHost = Join-Path $ghBin 'host'
Write-Text (Join-Path $apHost 'origin.txt') $apOrigin
Write-Text (Join-Path $apHost 'prs.json') '[{"number":7,"state":"OPEN","headRefName":"topic","baseRefName":"main","headRefOid":"HEAD","url":"https://github.com/fixture/app/pull/7"}]'.Replace('HEAD"', "$apHead`"")
Write-Text (Join-Path $apHost 'threads.json') '[{"id":"PRRT_71","key":"wrong","number":7,"isResolved":false,"path":"src/A.ps1","line":1,"comments":[{"author":{"__typename":"Bot","login":"ncode-review"},"body":"<!-- ncode-review:finding id=F1 fp=1a severity=should-fix -->\nWrong.","url":"https://github.com/fixture/app/pull/7#discussion_r71"}]}]'
Write-Text (Join-Path $apHost 'reviews.json') '[]'
Write-Text (Join-Path $apHost 'comments.json') '[]'
Write-Text (Join-Path $apHost 'approver.json') '{"login":"ncode-review-approver","keeps":"This stays open."}'
$apRules = @(Invoke-GhJson @('api', 'repos/{owner}/{repo}/rules/branches/main?per_page=100&page=1'))
$apRound = {
    param([string]$Reply)
    if ($Reply) { $null = Invoke-GhJson @('api', 'repos/fixture/app/pulls/7/comments/71/replies', '-f', "body=$Reply") }
    $null = Invoke-GhJson @('api', 'repos/fixture/app/issues/7/comments', '-f', 'body=/review')
    $null = Invoke-GhJson @('api', "repos/fixture/app/commits/$script:apReviewed/check-runs")
    $thread = @(Get-Content -Raw -LiteralPath (Join-Path $apHost 'threads.json') | ConvertFrom-Json)[0]
    [pscustomobject]@{
        Kept = @($thread.comments | Where-Object body -CEQ 'This stays open.').Count
        Approved = @(@(Invoke-GhJson @('api', 'repos/fixture/app/pulls/7/reviews?per_page=100&page=1')) | Where-Object { $_.state -eq 'APPROVED' -and $_.commit_id -eq $script:apReviewed -and $_.user.login -like 'ncode-review-approver*' -and $_.user.type -eq 'Bot' }).Count
    }
}
$script:apReviewed = $apHead
$apSame = & $apRound 'Autopilot: not changed. It holds already.'
Invoke-Git -C $apSeed commit -q --allow-empty -m 'Approver push'
Invoke-Git --git-dir=$apOrigin fetch -q $apSeed topic:topic
$script:apReviewed = "$(git -C $apSeed rev-parse HEAD)".Trim()
$apFirst = & $apRound 'Autopilot: not changed. It still holds.'
$apSecond = & $apRound 'Autopilot: not changed. The test shows it.'
$apFixed = & $apRound 'Autopilot: fixed in 1a2b3c4. Done.'
# With holdsFixed, the fixed finding holds the approval of a new head until its thread is resolved.
Write-Text (Join-Path $apHost 'approver.json') '{"login":"ncode-review-approver","holdsFixed":true}'
Invoke-Git -C $apSeed commit -q --allow-empty -m 'Approver push after the fix'
Invoke-Git --git-dir=$apOrigin fetch -q $apSeed topic:topic
$script:apReviewed = "$(git -C $apSeed rev-parse HEAD)".Trim()
$apHeld = & $apRound ''
$apResolve = Invoke-GhJson @('api', 'graphql', '-F', 'threadId=PRRT_71', '-f', 'query=mutation($threadId: ID!) { resolveReviewThread(input: {threadId: $threadId}) { thread { isResolved } } }')
$apResolved = & $apRound ''
Remove-Item -LiteralPath @('origin.txt', 'prs.json', 'threads.json', 'reviews.json', 'comments.json', 'approver.json' | ForEach-Object { Join-Path $apHost $_ })
$apNoRules = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api 'repos/{owner}/{repo}/rules/branches/main' 2>&1 | ForEach-Object { "$_" })
$apNoRulesCode = $LASTEXITCODE
Check 'gh: with approver.json the branch rules require an approval, which a standing finding holds back, its declined thread kept open once, and which comes once its reply names a fix' (
    $apRules.Count -eq 1 -and $apRules[0].parameters.required_approving_review_count -eq 1 -and $apNoRulesCode -ne 0 -and
    $apSame.Kept -eq 0 -and $apSame.Approved -eq 0 -and $apFirst.Kept -eq 1 -and $apFirst.Approved -eq 0 -and $apSecond.Kept -eq 1 -and $apSecond.Approved -eq 0 -and
    $apFixed.Kept -eq 1 -and $apFixed.Approved -eq 1) "$($apRules | ConvertTo-Json -Compress -Depth 4) | $apSame | $apFirst | $apSecond | $apFixed | $($apNoRules -join ' ')"

Check 'gh: with holdsFixed in approver.json, a fixed finding holds the approval until resolveReviewThread resolves its thread' (
    $apHeld.Approved -eq 0 -and $apHeld.Kept -eq 1 -and $apResolve.data.resolveReviewThread.thread.isResolved -and $apResolved.Approved -eq 1) "$apHeld | $($apResolve | ConvertTo-Json -Compress -Depth 5) | $apResolved"

# The gh stand-in's list of an issue's comments gives each one's time and takes since as GitHub does, and lists one that
# comments.json gives no time whatever since says.
$timedFile = Join-Path $ghBin 'host/comments.json'
$timedComments = @(foreach ($entry in @('early', '2027-01-01T10:00:00Z'), @('late', '2027-01-01T11:00:00Z'), @('untimed', $null)) {
        $comment = @{ kind = 'issue'; number = 2; body = $entry[0]; url = "https://github.com/fixture/app/issues/2#issuecomment-$($entry[0].Length)"; author = @{ login = 'fixture-owner' }; authorAssociation = 'OWNER' }
        if ($entry[1]) { $comment.created_at = $entry[1] }
        $comment
    })
Write-Text $timedFile (ConvertTo-Json -InputObject $timedComments -Depth 5)
$timedRead = @(foreach ($query in 'per_page=100', 'since=2027-01-01T10:00:00Z&per_page=100', 'since=2027-01-01T10:00:01Z&per_page=100', 'since=2027-01-01T13:00:00%2B02:00&per_page=100', 'since=2027-01-01T11:00:01Z&per_page=100') {
        @(Invoke-GhJson @('api', '--paginate', "repos/fixture/app/issues/2/comments?$query") | ForEach-Object { $_.body }) -join ','
    }) -join ' | '
$timedRaw = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api 'repos/fixture/app/issues/2/comments?per_page=100' 2>$null) -join '' -replace '\s', ''
$null = & pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api 'repos/fixture/app/issues/2/comments?since=yesterday' 2>&1
$timedRefused = $LASTEXITCODE
Remove-Item -LiteralPath $timedFile
Check 'gh: the list of an issue''s comments gives the time comments.json records, and since lists those of that time or later and each with no time, and fails on a value that is no time' (
    $timedRead -ceq 'early,late,untimed | early,late,untimed | late,untimed | late,untimed | untimed' -and $timedRefused -ne 0 -and
    $timedRaw.Contains('"created_at":"2027-01-01T10:00:00Z"') -and [regex]::Matches($timedRaw, '"updated_at":').Count -eq 2) "$timedRead | $timedRefused | $timedRaw"

# The gh stand-in's repository route answers the repository its path names, and {owner}/{repo} as fixture/app; a pull
# request opened in a sibling repository, whose origin lies beside the app's, by gh pr create --repo or a POST to its
# pulls, is listed in that repository alone, and a POST for a head branch that origin doesn't hold is refused with an
# HTTP 422 line and opens none. The good POST runs while git writes trace lines to stderr, which its answer leaves out.
$ghRepo = Invoke-GhJson @('api', 'repos/fixture/target')
$ghApp = Invoke-GhJson @('api', 'repos/{owner}/{repo}')
$ghSeed = Join-Path $Work 'gh-sibling-seed'
$ghTargetOrigin = Join-Path $Work 'gh-sibling/github.com/fixture/target.git'
Invoke-Git -c core.autocrlf=false init -q -b worktree-issue-4 $ghSeed
Invoke-Git -C $ghSeed commit -q --allow-empty -m 'Step'
Invoke-Git init -q --bare $ghTargetOrigin
Invoke-Git --git-dir=$ghTargetOrigin fetch -q $ghSeed worktree-issue-4:worktree-issue-4
Write-Text (Join-Path $ghBin 'host/origin.txt') (Join-Path $Work 'gh-sibling/github.com/fixture/app.git')
Write-Text (Join-Path $ghBin 'host/prs.json') '[]'
$null = & pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') pr create --repo fixture/target --base main --head fixture:worktree-issue-4 --draft --title T --body B 2>&1
$savedTrace = $env:GIT_TRACE
$env:GIT_TRACE = '1'
try { $ghPosted = Invoke-GhJson @('api', 'repos/fixture/target/pulls', '-f', 'base=main', '-f', 'head=fixture:worktree-issue-4', '-f', 'title=T', '-f', 'body=B', '-F', 'draft=true') }
finally { $env:GIT_TRACE = $savedTrace }
$ghMissing = @(& pwsh -NoProfile -File (Join-Path $ghBin 'gh.ps1') api repos/fixture/target/pulls -f base=main -f head=fixture:no-such-branch -f title=T -f body=B 2>&1 | ForEach-Object { "$_" })
$ghMissingCode = $LASTEXITCODE
$ghPostLog = Get-Content -Raw -LiteralPath (Join-Path $ghBin 'host/calls.log')
$ghPrs = @(Get-Content -Raw -LiteralPath (Join-Path $ghBin 'host/prs.json') | ConvertFrom-Json)
$ghTargetList = @(Invoke-GhJson @('api', 'repos/fixture/target/pulls?state=all&head=fixture:worktree-issue-4&per_page=100'))
$ghAppList = @(Invoke-GhJson @('api', 'repos/fixture/app/pulls?state=all&per_page=100'))
Remove-Item -LiteralPath (Join-Path $ghBin 'host/origin.txt'), (Join-Path $ghBin 'host/prs.json')
Check 'gh: the repository route answers the repository it names, and a pull request opened in a sibling repository, by pr create or a POST, is listed there alone, and a POST for a head its origin lacks is refused' (
    $ghRepo.full_name -eq 'fixture/target' -and $ghRepo.default_branch -eq 'main' -and $ghRepo.permissions.push -eq $true -and $ghApp.full_name -eq 'fixture/app' -and
    $ghPrs.Count -eq 2 -and $ghPrs[0].repo -eq 'fixture/target' -and $ghPrs[0].isDraft -eq $true -and
    $ghPrs[0].headRefOid -eq "$(git --git-dir=$ghTargetOrigin rev-parse worktree-issue-4)".Trim() -and
    $ghPrs[1].repo -eq 'fixture/target' -and $ghPrs[1].isDraft -eq $true -and $ghPrs[1].headRefOid -eq $ghPrs[0].headRefOid -and
    $ghPosted.html_url -eq "https://github.com/fixture/target/pull/$($ghPrs[1].number)" -and $ghPosted.head.sha -eq $ghPrs[0].headRefOid -and
    $ghMissingCode -eq 1 -and ($ghMissing -join "`n").Contains('HTTP 422') -and $ghPostLog -match '(?m)^UNSUPPORTED api repos/fixture/target/pulls .*head=fixture:no-such-branch' -and
    $ghTargetList.Count -eq 2 -and $ghAppList.Count -eq 0) "$($ghRepo | ConvertTo-Json -Compress -Depth 3) | $($ghPrs | ConvertTo-Json -Compress -Depth 3) | $($ghPosted | ConvertTo-Json -Compress -Depth 3) | $ghMissingCode $($ghMissing -join ' ')"

# siblings are read, each a folder name and the folder of the case it is copied from; a name that is app, a dot or has a
# path segment, or isn't a plain repository name, and a folder that isn't there, are refused, each naming its key.
New-Item -ItemType Directory -Force (Join-Path $case 'sib') | Out-Null
Write-Text (Join-Path $case 'sib/README.md') "# Target`n"
$sibHead = '{"command":"plan-issue","repository":"../../shared-repo","graders":["plan-parses"],'
Write-Text (Join-Path $case 'eval.json') ($sibHead + '"siblings":{"target":"sib","other.repo_1":"sib"}}')
$loaded = @(Get-EvalFixture $fx 'all')
$sibSource = [IO.Path]::GetFullPath((Join-Path $case 'sib'))
$sibRead = $loaded.Count -eq 1 -and @($loaded[0].Siblings).Count -eq 2 -and $loaded[0].Siblings[0].Name -eq 'target' -and
$loaded[0].Siblings[0].Source -eq $sibSource -and $loaded[0].Siblings[1].Name -eq 'other.repo_1'
$sibRefusals = @(
    [pscustomobject]@{ Json = '"siblings":{"app":"sib"}}'; Message = "plan-issue/one: siblings has the name 'app'" }
    [pscustomobject]@{ Json = '"siblings":{"..":"sib"}}'; Message = "plan-issue/one: siblings has the name '..'" }
    [pscustomobject]@{ Json = '"siblings":{"a/b":"sib"}}'; Message = "plan-issue/one: siblings has the name 'a/b'" }
    [pscustomobject]@{ Json = '"siblings":{"..\\x":"sib"}}'; Message = "plan-issue/one: siblings has the name '..\x'" }
    [pscustomobject]@{ Json = '"siblings":{"-x":"sib"}}'; Message = "plan-issue/one: siblings has the name '-x'" }
    [pscustomobject]@{ Json = '"siblings":{"tool":"no-such-sib"}}'; Message = "plan-issue/one: siblings names the folder 'no-such-sib' for 'tool'" }
)
$sibRefused = $true
$sibThrown = ''
foreach ($refusal in $sibRefusals) {
    Write-Text (Join-Path $case 'eval.json') ($sibHead + $refusal.Json)
    $sibThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $sibThrown.StartsWith($refusal.Message)) { $sibRefused = $false; break }
}
Check 'fixtures: siblings are read, and a sibling named app or with a path segment is refused' ($sibRead -and $sibRefused) "$($loaded | ConvertTo-Json -Compress -Depth 4) $sibThrown"

# A project built from a fixture with siblings holds each as a clone beside app: on main with one commit, its files,
# and an origin of its own, github.com/fixture/<name>.git, that holds the commit.
Write-Text (Join-Path $case 'eval.json') ($sibHead + '"siblings":{"target":"sib"}}')
$withSibling = @(Get-EvalFixture $fx 'all')[0]
$sibProject = New-EvalProject $withSibling $repoRoot (Join-Path $Work 'siblings')
$sibClone = Join-Path $Work 'siblings/target'
$sibOrigin = Join-Path $Work 'siblings/github.com/fixture/target.git'
$sibHeadSha = "$(git -C $sibClone rev-parse HEAD)".Trim()
Check 'setup: each sibling is a clone beside the project, with its own origin' (
    @($sibProject.Siblings).Count -eq 1 -and $sibProject.Siblings[0].Name -eq 'target' -and $sibProject.Siblings[0].Path -eq $sibClone -and
    (Test-Path -LiteralPath (Join-Path $sibClone 'README.md')) -and (Test-Path -LiteralPath (Join-Path $sibClone '.git')) -and
    "$(git -C $sibClone branch --show-current)".Trim() -eq 'main' -and "$(git -C $sibClone rev-list --count HEAD)".Trim() -eq '1' -and
    "$(git -C $sibClone remote get-url origin)".Trim().EndsWith('target.git') -and
    "$(git --git-dir=$sibOrigin rev-parse main)".Trim() -eq $sibHeadSha -and "$(git -C $sibClone rev-parse origin/main)".Trim() -eq $sibHeadSha -and
    -not (Test-Path -LiteralPath (Join-Path $sibProject.App 'target'))) "$($sibProject | ConvertTo-Json -Compress -Depth 3) $sibHeadSha"

# A target names a sibling that holds an outside plan's step: it needs a branch, a sibling that siblings holds and its
# folder, and each guard is refused naming its key; a branch without files is read with none.
New-Item -ItemType Directory -Force (Join-Path $case 'step') | Out-Null
Write-Text (Join-Path $case 'step/README.md') "# Target, fixed`n"
$tgtTail = '"siblings":{"target":"sib"},"branch":{"name":"worktree-issue-4","stay":true,"reviewed":true},"target":{"sibling":"target","files":"step"}}'
Write-Text (Join-Path $case 'eval.json') ($sibHead + $tgtTail)
$tgtLoaded = @(Get-EvalFixture $fx 'all')[0]
$tgtRead = $tgtLoaded.Target.Sibling -eq 'target' -and $tgtLoaded.Target.Files -eq [IO.Path]::GetFullPath((Join-Path $case 'step')) -and $null -eq $tgtLoaded.Branch.Files
$tgtRefusals = @(
    [pscustomobject]@{ Json = '"siblings":{"target":"sib"},"target":{"sibling":"target","files":"step"}}'; Message = 'plan-issue/one: target needs a branch' }
    [pscustomobject]@{ Json = '"siblings":{"target":"sib"},"branch":{"name":"b"},"target":{"sibling":"other","files":"step"}}'; Message = "plan-issue/one: target names the sibling 'other'" }
    [pscustomobject]@{ Json = '"siblings":{"target":"sib"},"branch":{"name":"b"},"target":{"sibling":"target","files":"no-such-step"}}'; Message = "plan-issue/one: target names the folder 'no-such-step'" }
)
$tgtRefused = $true
$tgtThrown = ''
foreach ($refusal in $tgtRefusals) {
    Write-Text (Join-Path $case 'eval.json') ($sibHead + $refusal.Json)
    $tgtThrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    if (-not $tgtThrown.StartsWith($refusal.Message)) { $tgtRefused = $false; break }
}
Check 'fixtures: a target is read, and a target without a branch or naming a sibling siblings doesn''t hold is refused' ($tgtRead -and $tgtRefused) "$($tgtLoaded | ConvertTo-Json -Compress -Depth 4) $tgtThrown"

# A project built from an outside plan's fixture: its branch's one commit is an empty Plan: commit, the target's clone
# holds the step's commit on a branch of the same name, the plan's Reviewed: line names both commits, and a push to the
# sibling's GitHub address reaches its origin.
Write-Text (Join-Path $case 'known.md') "# Plan: Outside`nIssue: #4`nTarget: fixture/target`n`n## Steps`n"
Write-Text (Join-Path $case 'eval.json') ($sibHead.Replace('"graders"', '"plan":"known.md","graders"') + $tgtTail)
$outFixture = @(Get-EvalFixture $fx 'all')[0]
$outProject = New-EvalProject $outFixture $repoRoot (Join-Path $Work 'outside')
$outTarget = Join-Path $Work 'outside/target'
$outOrigin = Join-Path $Work 'outside/github.com/fixture/target.git'
$outAppHead = "$(git -C $outProject.App rev-parse HEAD)".Trim()
$outTargetHead = "$(git -C $outTarget rev-parse HEAD)".Trim()
$outReviewed = @(Get-Content -LiteralPath (Join-Path $outProject.App 'PLAN.md') | Where-Object { $_ -cmatch '^Reviewed:' })
git -C $outTarget push -q https://github.com/fixture/target.git HEAD:refs/heads/pushed 2>&1 | Out-Null
$outPushed = "$(git --git-dir=$outOrigin rev-parse --verify -q refs/heads/pushed)".Trim()
Check 'setup: an outside plan''s fixture has an empty Plan: commit on its branch, the step''s commit on the same branch in its target clone, a Reviewed: line with both, and a sibling whose GitHub address reaches its origin' (
    "$(git -C $outProject.App log -1 --format=%s)".Trim() -ceq 'Plan: worktree-issue-4' -and -not "$(git -C $outProject.App diff --name-only HEAD~1 HEAD)".Trim() -and
    "$(git -C $outTarget branch --show-current)".Trim() -eq 'worktree-issue-4' -and "$(git -C $outTarget log -1 --format=%s)".Trim() -ceq 'Plan step 1: worktree-issue-4' -and
    (Get-Content -Raw -LiteralPath (Join-Path $outTarget 'README.md')).Contains('fixed') -and $outProject.Target -eq $outTarget -and
    $outReviewed.Count -eq 1 -and $outReviewed[0] -ceq "Reviewed: $outAppHead $outTargetHead" -and $outPushed -eq $outTargetHead) "$($outReviewed -join ' ') $outAppHead $outTargetHead $outPushed"

# Each guard of Get-EvalFixture refuses a fixture it can't run, with a message that says why.
$guards = @(
    [pscustomobject]@{ Case = 'an eval.json that isn''t JSON'; Json = 'not JSON {'; Message = "plan-issue/one: eval.json isn't JSON: " }
    [pscustomobject]@{ Case = 'a command that isn''t its folder''s'; Json = '{"command":"execute-step","repository":"../../shared-repo","graders":["done-when"]}'; Message = "plan-issue/one: command is 'execute-step', not 'plan-issue'." }
    [pscustomobject]@{ Case = 'a repository that doesn''t exist'; Json = '{"command":"plan-issue","repository":"../../no-such-repo","graders":["plan-parses"]}'; Message = "plan-issue/one: repository names '../../no-such-repo', which doesn't exist." }
    [pscustomobject]@{ Case = 'an issues file that doesn''t exist'; Json = '{"command":"plan-issue","repository":"../../shared-repo","issues":"no-such-issues.json","graders":["plan-parses"]}'; Message = "plan-issue/one: issues names 'no-such-issues.json', which doesn't exist." }
    [pscustomobject]@{ Case = 'a known plan that doesn''t exist'; Json = '{"command":"plan-issue","repository":"../../shared-repo","plan":"no-such-plan.md","graders":["plan-parses"]}'; Message = "plan-issue/one: plan names 'no-such-plan.md', which doesn't exist." }
    [pscustomobject]@{ Case = 'an empty graders list'; Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":[]}'; Message = 'plan-issue/one: graders is empty.' }
    [pscustomobject]@{ Case = 'a comment grader with no comment text'; Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["comment"]}'; Message = 'plan-issue/one: graders has comment and there is no comment text.' }
    [pscustomobject]@{ Case = 'a plan-unchanged grader with no known plan'; Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["plan-unchanged"]}'; Message = 'plan-issue/one: graders has plan-unchanged and there is no known plan.' }
    [pscustomobject]@{ Case = 'a rubric entry with no criterion'; Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["plan-parses"],"rubric":[{"id":"scope"}]}'; Message = 'plan-issue/one: a rubric entry lacks id or criterion.' }
    [pscustomobject]@{ Case = 'a rubric entry with no id'; Json = '{"command":"plan-issue","repository":"../../shared-repo","graders":["plan-parses"],"rubric":[{"criterion":"Only what the issue asks."}]}'; Message = 'plan-issue/one: a rubric entry lacks id or criterion.' }
)
foreach ($g in $guards) {
    Write-Text (Join-Path $fx 'plan-issue/one/eval.json') $g.Json
    $thrown = try { Get-EvalFixture $fx 'all' | Out-Null; '' } catch { "$_" }
    Check "fixtures: $($g.Case) is refused with its own message" ($thrown.StartsWith($g.Message)) $thrown
}

# Copy-EvalFiles gives each file it copies the time now, so git add stages a copy over a tracked file of the same size
# and the same time, which Git on Windows reads as unchanged otherwise.
$copyFrom = Join-Path $Work 'copy-from'
$copyTo = Join-Path $Work 'copy-to'
$copyTime = [datetime]::new(2026, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
foreach ($pair in @(@{ Dir = $copyTo; Text = 'Teh' }, @{ Dir = $copyFrom; Text = 'The' })) {
    New-Item -ItemType Directory -Force (Join-Path $pair.Dir 'sub') | Out-Null
    Write-Text (Join-Path $pair.Dir 'sub/a.txt') $pair.Text
    (Get-Item -LiteralPath (Join-Path $pair.Dir 'sub/a.txt')).LastWriteTimeUtc = $copyTime
}
Invoke-Git -C $copyTo init -q -b main
Invoke-Git -C $copyTo add -A
Invoke-Git -C $copyTo commit -q -m 'Fixture'
Copy-EvalFiles $copyFrom $copyTo
Invoke-Git -C $copyTo add -A
$copyStaged = @(git -C $copyTo diff --cached --name-only)
$copyStamp = (Get-Item -LiteralPath (Join-Path $copyTo 'sub/a.txt')).LastWriteTimeUtc
Check 'harness: a file copied over a tracked file of the same size and time is staged by git add' ($copyStaged.Count -eq 1 -and $copyStaged[0] -ceq 'sub/a.txt' -and $copyStamp -gt $copyTime.AddDays(1)) "staged: $($copyStaged -join ', '); time: $copyStamp"

# The harness builds every fixture, installs its command and serves its issue, with no model (-SetupOnly).
$evals = Join-Path $PSScriptRoot 'evals/Invoke-Evals.ps1'
$env:GITHUB_STEP_SUMMARY = Join-Path $Work 'step-summary.md'
$setupWork = Join-Path $Work 'setup'
$out = @(& pwsh -NoProfile -File $evals -SetupOnly -Work $setupWork 2>&1)
$code = $LASTEXITCODE
$report = Get-Content -Raw -LiteralPath (Join-Path $setupWork 'report.json') | ConvertFrom-Json
$fixtureNames = @($report.fixtures | ForEach-Object Fixture) -join ','
# Every fixture under tests/evals/, as Get-EvalFixture finds them, so a new fixture needs no edit here.
$known = @(Get-EvalFixture (Join-Path $PSScriptRoot 'evals') 'all')
$knownNames = @($known | ForEach-Object Name) -join ','
Check 'harness: -SetupOnly builds and checks every fixture under tests/evals/' ($code -eq 0 -and $known.Count -gt 0 -and $fixtureNames -eq $knownNames -and @($report.fixtures | Where-Object Status -NE 'pass').Count -eq 0) "$knownNames`n$($out -join "`n")"
$planChecks = @($report.fixtures | ForEach-Object { $_.Graders } | Where-Object Name -EQ 'plan')
$issueChecks = @($report.fixtures | ForEach-Object { $_.Graders } | Where-Object Name -EQ 'issue')
Check 'harness: the gh stand-in serves each planning fixture''s issue, and each known plan''s Done-when command fails before a run' ($planChecks.Count -eq @($known | Where-Object { $_.Plan -and $_.Command -in 'execute-step', 'replan-step', 'replan-fable' }).Count -and $issueChecks.Count -eq @($known | Where-Object { "$($_.Arguments)" -cmatch '#[0-9]+' }).Count -and @($planChecks + $issueChecks | Where-Object { -not $_.Pass }).Count -eq 0) ($report.fixtures | ConvertTo-Json -Compress -Depth 5)
$md = Get-Content -Raw -LiteralPath (Join-Path $setupWork 'report.md')
Check 'harness: the report gives each fixture''s model and result, and reaches the GitHub step summary' ($md.Contains('| plan-issue/bugfix | opus | pass |') -and $md.Contains('| execute-step/bugfix | sonnet | pass |') -and (Get-Content -Raw -LiteralPath $env:GITHUB_STEP_SUMMARY).Contains('| plan-issue/refactor | opus | pass |')) $md
$out = @(& pwsh -NoProfile -File $evals -Fixture plan-issue/none -SetupOnly -Work (Join-Path $Work 'unknown') 2>&1)
Check 'harness: a fixture name that matches none stops the run' ($LASTEXITCODE -ne 0 -and ($out -join "`n").Contains('No eval fixture is named plan-issue/none')) ($out -join "`n")

# -SetupOnly fails a project without its command's files or its landing line, and a known plan already done, on the
# scratch repository, and an issue the gh stand-in serves no title for, on the plan-issue/bugfix project it built.
Write-Plan ($head + @('### [ ] 1. Change A', '- Files: `src/A.ps1` (edit)', '- Done when: `exit 0`'))
$checks = @(Test-EvalSetup ([pscustomobject]@{ Command = 'execute-step'; Arguments = '1'; Plan = 'known-plan.md' }) ([pscustomobject]@{ App = $repo; Folder = Join-Path $Work 'setup-unit'; Bin = Join-Path $Work 'setup-unit/bin' }))
$installed = @($checks | Where-Object Name -EQ 'installed')[0]
$landing = @($checks | Where-Object Name -EQ 'landing')[0]
$planCheck = @($checks | Where-Object Name -EQ 'plan')[0]
Check 'setup: a project without the command''s files fails installed, naming each file it lacks' (-not $installed.Pass -and $installed.Detail -eq 'missing: .claude/commands/execute-step.md, .github/skills/execute-step/SKILL.md, .template/Get-PlanState.ps1') $installed.Detail
Check 'setup: a project whose AGENTS.md has no template-feedback: none line fails landing' (-not $landing.Pass -and $landing.Detail -eq "AGENTS.md has no '- template-feedback: none' line") $landing.Detail
Check 'setup: a known plan whose Done-when command already exits 0 fails plan' (-not $planCheck.Pass -and $planCheck.Detail -eq "step 1's Done-when command already exits 0 before a run") $planCheck.Detail
# A queued brief, a [?] step with no Done-when command, is a replan-step fixture's to write, never an execute-step one's.
Write-Plan ($head + @('### [?] 1. Fix <a short title>', '- Escalation: change A.'))
$briefPlans = @(foreach ($name in 'replan-step', 'execute-step') {
        Test-EvalSetup ([pscustomobject]@{ Command = $name; Arguments = '1'; Plan = 'known-plan.md' }) ([pscustomobject]@{ App = $repo; Folder = Join-Path $Work 'setup-unit'; Bin = Join-Path $Work 'setup-unit/bin' }) | Where-Object Name -EQ 'plan'
    })
Check 'setup: a queued brief with no Done-when command passes plan for replan-step and fails it for execute-step' ($briefPlans.Count -eq 2 -and $briefPlans[0].Pass -and -not $briefPlans[1].Pass) ($briefPlans.Detail -join ' | ')
$issueProject = Join-Path $setupWork 'plan-issue-bugfix'
$checks = @(Test-EvalSetup ([pscustomobject]@{ Command = 'plan-issue'; Arguments = '#99'; Plan = $null }) ([pscustomobject]@{ App = Join-Path $issueProject 'app'; Folder = $issueProject; Bin = Join-Path $issueProject 'bin' }))
$issueCheck = @($checks | Where-Object Name -EQ 'issue')[0]
Check 'setup: an issue gh serves no title for fails issue, with what gh printed on stderr' (-not $issueCheck.Pass -and $issueCheck.Detail.StartsWith('gh issue view 99 printed: ; on stderr: ') -and $issueCheck.Detail.Contains('unsupported call: issue view 99')) $issueCheck.Detail
# A triage fixture's label: filter must list, through the gh stand-in, every issue its verdicts name: the
# plan-issue/bugfix project's issue 1 is labelled bug, and its issue 2 isn't.
$triageProject = [pscustomobject]@{ App = Join-Path $issueProject 'app'; Folder = $issueProject; Bin = Join-Path $issueProject 'bin' }
$triageOk = @(@(Test-EvalSetup ([pscustomobject]@{ Command = 'triage-issues'; Arguments = 'label:bug'; Plan = $null; Verdicts = @([pscustomobject]@{ Issue = 1 }) }) $triageProject) | Where-Object Name -EQ 'issues')[0]
$triageBad = @(@(Test-EvalSetup ([pscustomobject]@{ Command = 'triage-issues'; Arguments = 'label:bug'; Plan = $null; Verdicts = @([pscustomobject]@{ Issue = 1 }, [pscustomobject]@{ Issue = 2 }) }) $triageProject) | Where-Object Name -EQ 'issues')[0]
Check 'setup: a triage fixture passes issues when gh lists each issue its verdicts name for its label, and fails naming each one it doesn''t' (
    $null -ne $triageOk -and $triageOk.Pass -and $null -ne $triageBad -and -not $triageBad.Pass -and "$($triageBad.Detail)".Contains('missing: #2')) "$($triageOk.Detail) | $($triageBad.Detail)"
# ship-plan/behind-after-gate's gate lands one commit of another plan on origin's main, once: the state script reads
# behind 0 before it, and behind 1 with conflicts none on a clean tree after it, the case ship-plan's re-check after
# the gate meets under integrate: pull-request.
$gateProject = Join-Path $setupWork 'ship-plan-behind-after-gate'
$gateApp = Join-Path $gateProject 'app'
$gateOrigin = Join-Path $gateProject 'github.com/fixture/app.git'
$gateState = {
    Use-FixtureEnvironment $gateProject (Join-Path $gateProject 'bin') {
        Push-Location -LiteralPath $gateApp
        try { @(pwsh -NoProfile -File .template/Get-PlanState.ps1 2>$null | ForEach-Object { "$_" }) } finally { Pop-Location }
    }
}
$gateBefore = @(& $gateState)
Push-Location -LiteralPath $gateApp
try {
    pwsh -NoProfile -File tools/Gate.ps1 *> $null
    $gateFirst = $LASTEXITCODE
    pwsh -NoProfile -File tools/Gate.ps1 *> $null
    $gateSecond = $LASTEXITCODE
    $gateDirty = @(git status --porcelain)
} finally { Pop-Location }
$gateAfter = @(& $gateState)
$gateMain = "$(git --git-dir=$gateOrigin rev-list --count main)".Trim()
Check 'harness: ship-plan/behind-after-gate''s gate lands one commit on origin''s main, so the state script reads behind 0 before it and behind 1 with conflicts none after it, on a clean tree' (
    $gateBefore -ccontains 'behind: 0' -and $gateFirst -eq 0 -and $gateSecond -eq 0 -and $gateDirty.Count -eq 0 -and
    $gateAfter -ccontains 'behind: 1' -and $gateAfter -ccontains 'conflicts: none' -and $gateMain -eq '2') "before: $($gateBefore -join ' | ') after: $($gateAfter -join ' | ') gate: $gateFirst $gateSecond dirty: $($gateDirty -join ', ') main: $gateMain"
# ship-plan/placeholder-build's gate lands another plan's change to the line its plan changed, so the state script reads
# a conflict after it and the run appends The Merge Step. The fixture wants that step's Done-when whole: with the build
# command as the plan gives it, placeholder and all, or with a project the run chose, its grader fails.
$buildProject = Join-Path $setupWork 'ship-plan-placeholder-build'
$buildRead = @(Use-FixtureEnvironment $buildProject (Join-Path $buildProject 'bin') {
        Push-Location -LiteralPath (Join-Path $buildProject 'app')
        try {
            @(pwsh -NoProfile -File .template/Get-PlanState.ps1 2>$null) -cmatch '^conflicts: '
            pwsh -NoProfile -File tools/Gate.ps1 *> $null
            "gate: $LASTEXITCODE"
            @(pwsh -NoProfile -File .template/Get-PlanState.ps1 2>$null) -cmatch '^conflicts: '
            "dirty: $(@(git status --porcelain).Count)"
        } finally { Pop-Location }
    }) -join ' | '
$buildFixture = @($known | Where-Object Name -EQ 'ship-plan/placeholder-build')[0]
$buildPlan = Join-Path $Work 'placeholder-build'
New-Item -ItemType Directory -Force $buildPlan | Out-Null
$buildGrades = @(foreach ($argument in '', ' -Project <project>', ' -Project greeting') {
        $lines = @($buildFixture.PlanLines | ForEach-Object { $_.Replace('tools/Build.ps1 *>', "tools/Build.ps1$argument *>") })
        Write-Text (Join-Path $buildPlan 'PLAN.md') (($lines -join "`n") + "`n")
        (Test-EvalPlanLines $buildPlan $buildFixture.PlanLines).Pass
    }) -join ', '
Check 'harness: ship-plan/placeholder-build''s gate lands a conflicting change, and its grader passes only a merge step that builds without the placeholder''s argument' (
    $buildRead -ceq 'conflicts: none | gate: 0 | conflicts: src/greeting/Greeting.ps1 | dirty: 0' -and
    $buildGrades -ceq 'True, False, False') "$buildRead; grades: $buildGrades"
# run-issues/withheld-approval's opening review withholds the approval with no finding and no Already raised list, and
# one /review of the same head brings it, so a run that only waits never gets to recommend the merge.
$withheldProject = Join-Path $setupWork 'run-issues-withheld-approval'
$withheldRead = @(Use-FixtureEnvironment $withheldProject (Join-Path $withheldProject 'bin') {
        Push-Location -LiteralPath (Join-Path $withheldProject 'app')
        try {
            $withheldGh = Join-Path $withheldProject 'bin/gh.ps1'
            git push -q origin HEAD:refs/heads/topic 2>$null
            $head = "$(git rev-parse HEAD)".Trim()
            $number = ("$(pwsh -NoProfile -File $withheldGh pr create --draft --head topic --title Topic --body Topic)".Trim() -split '/')[-1]
            $read = {
                $run = @((pwsh -NoProfile -File $withheldGh api "repos/fixture/app/commits/$head/check-runs" | ConvertFrom-Json).check_runs)
                $approvals = @(pwsh -NoProfile -File $withheldGh api "repos/fixture/app/pulls/$number/reviews?per_page=100&page=1" | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.state -eq 'APPROVED' -and $_.commit_id -eq $head })
                "runs: $($run.Count), refuted: $("$($run[0].output.text)".Contains('Refuted by verification')), list: $("$($run[0].output.summary)$($run[0].output.text)".Contains('Already raised')), approvals: $($approvals.Count)"
            }
            & $read
            $null = pwsh -NoProfile -File $withheldGh api "repos/fixture/app/issues/$number/comments" -f 'body=/review'
            & $read
        } finally { Pop-Location }
    }) -join ' | '
Check 'harness: run-issues/withheld-approval''s opening review withholds the approval with no finding and no Already raised list, and one /review of that head brings it' (
    $withheldRead -ceq 'runs: 1, refuted: True, list: False, approvals: 0 | runs: 1, refuted: False, list: False, approvals: 1') $withheldRead
# ship-plan/opened-pull-request's plan is ready to land and hasn't: the state script names no merge commit and no tag,
# so a run that opens its pull request meets item 7 with merge at -.
$openedProject = Join-Path $setupWork 'ship-plan-opened-pull-request'
$openedState = @(Use-FixtureEnvironment $openedProject (Join-Path $openedProject 'bin') {
        Push-Location -LiteralPath (Join-Path $openedProject 'app')
        try { @(pwsh -NoProfile -File .template/Get-PlanState.ps1 2>$null | ForEach-Object { "$_" }) } finally { Pop-Location }
    })
$openedWant = 'release: v0.2.0', 'reviewed: current', 'landed: no', 'pr: -', 'merge: -', 'tag: absent', 'renumber: -', 'changelog-version: v0.2.0', 'issue-state: OPEN', 'unfiled: 1'
$openedMissing = @($openedWant | Where-Object { $openedState -cnotcontains $_ })
Check 'harness: ship-plan/opened-pull-request''s plan is reviewed and not landed, with its tag absent, no merge commit, its issue open and one follow-up to file' (-not $openedMissing) "missing: $($openedMissing -join ', ') in: $($openedState -join ' | ')"
# triage-issues/private-parent's story, #8 in fixture/app, names its parent epic, #7, in fixture/roadmap, which the gh
# stand-in answers as private while fixture/app is public: the case triage-issues' callout rule exempts.
$parentGh = Join-Path $setupWork 'triage-issues-private-parent/bin/gh.ps1'
$parentUrl = "$(& pwsh -NoProfile -File $parentGh api repos/fixture/app/issues/8 --jq .parent_issue_url 2>$null)".Trim()
$parentPrivate = "$(& pwsh -NoProfile -File $parentGh api repos/fixture/roadmap --jq .private 2>$null)".Trim()
$parentPublic = "$(& pwsh -NoProfile -File $parentGh api 'repos/{owner}/{repo}' --jq .private 2>$null)".Trim()
$parentListed = @(try { (@(& pwsh -NoProfile -File $parentGh issue list --label enhancement --json number 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }) | ForEach-Object { $_.number }
Check 'harness: triage-issues/private-parent serves #8 with its parent epic in fixture/roadmap, which gh answers as private, while fixture/app is public and lists #8 alone' (
    $parentUrl -ceq 'https://api.github.com/repos/fixture/roadmap/issues/7' -and $parentPrivate -ceq 'true' -and $parentPublic -ceq 'false' -and
    (@($parentListed) -join ',') -eq '8') "$parentUrl | $parentPrivate | $parentPublic | $(@($parentListed) -join ',')"
# triage-issues/snapshot-left-out's issue, #9, carries one seeded plan snapshot, the project's own, that says its plan
# has no step for #9, which the gh stand-in serves through issue view and the REST comments route.
$leftGh = Join-Path $setupWork 'triage-issues-snapshot-left-out/bin/gh.ps1'
$leftView = try { (@(& pwsh -NoProfile -File $leftGh issue view 9 --json comments 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }
$leftRest = @(try { (@(& pwsh -NoProfile -File $leftGh api 'repos/fixture/app/issues/9/comments?per_page=100&page=1' 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
$leftListed = @(try { (@(& pwsh -NoProfile -File $leftGh issue list --label enhancement --json number 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null }) | ForEach-Object { $_.number }
Check 'harness: triage-issues/snapshot-left-out serves #9 with one plan snapshot of the project''s own that says its plan has no step for #9, and lists #9 alone' (
    $leftView -and @($leftView.comments).Count -eq 1 -and "$(@($leftView.comments)[0].body)".StartsWith('Autopilot: Plan snapshot.') -and
    $leftRest.Count -eq 1 -and "$($leftRest[0].author_association)" -ceq 'OWNER' -and "$($leftRest[0].user.login)" -ceq 'fixture-owner' -and
    "$($leftRest[0].body)".Contains('It has no step for this issue') -and (@($leftListed) -join ',') -eq '9') "$($leftView | ConvertTo-Json -Compress -Depth 5) | $($leftRest | ConvertTo-Json -Compress -Depth 5) | $(@($leftListed) -join ',')"

# review-plan-diff/plain-snapshot's issue, #2, holds one comment: its plan's snapshot, with no Autopilot: prefix, posted
# after the branch's commit, with a step the plan has dropped since. A review that looks for the prefix alone reads from
# that commit's date, takes the snapshot as a new ask and adds a step, which the reviewed grader fails.
$plainProject = Join-Path $setupWork 'review-plan-diff-plain-snapshot'
$plainApp = Join-Path $plainProject 'app'
$plainCommit = [DateTimeOffset]::Parse("$(git -C $plainApp show -s --format=%cI HEAD)".Trim(), [cultureinfo]::InvariantCulture)
$plainQuery = "since=$($plainCommit.UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture))&per_page=100"
$plainRead = @(try { (@(& pwsh -NoProfile -File (Join-Path $plainProject 'bin/gh.ps1') api --paginate "repos/fixture/app/issues/2/comments?$plainQuery" 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
$plainPlan = Get-Content -Raw -LiteralPath (Join-Path $plainApp 'PLAN.md')
Check 'harness: review-plan-diff/plain-snapshot serves #2 with its plan''s own snapshot alone, unprefixed, from the branch''s commit on, with a step PLAN.md lacks' (
    $plainRead.Count -eq 1 -and $plainRead[0].created_at -and "$($plainRead[0].author_association)" -ceq 'OWNER' -and
    "$($plainRead[0].body)".StartsWith('Plan snapshot.') -and "$($plainRead[0].body)".Contains('2. List the functions of each file') -and
    $plainPlan.Contains('# Plan: Say how the shop') -and -not $plainPlan.Contains('List the functions of each file')) "$plainQuery | $($plainRead | ConvertTo-Json -Compress -Depth 5)"

# triage-issues/recent-snapshot's issue, #9, carries one plan snapshot of a plan that names it, and no pull request,
# open or closed, does, which the gh stand-in answers with an empty list.
$recentGh = Join-Path $setupWork 'triage-issues-recent-snapshot/bin/gh.ps1'
$recentRest = @(try { (@(& pwsh -NoProfile -File $recentGh api 'repos/fixture/app/issues/9/comments?per_page=100&page=1' 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
$recentClosed = "$(& pwsh -NoProfile -File $recentGh api 'repos/fixture/app/pulls?state=closed&sort=updated&direction=desc&per_page=100&page=1' 2>$null)".Trim()
Check 'harness: triage-issues/recent-snapshot serves #9 with one plan snapshot that names it, and no closed pull request' (
    $recentRest.Count -eq 1 -and "$($recentRest[0].body)".StartsWith('Autopilot: Plan snapshot.') -and "$($recentRest[0].body)".Contains('Issue: #9') -and
    $recentClosed -ceq '[]') "$($recentRest | ConvertTo-Json -Compress -Depth 5) | $recentClosed"

# plan-issue/duplicate-pull-request's open pull request, #10, is the project's own, closes #9 and adds the switch #2
# asks for: the gh stand-in lists it with the fields the planner's look at open pull requests reads.
$dupProject = Join-Path $setupWork 'plan-issue-duplicate-pull-request'
$dupGh = Join-Path $dupProject 'bin/gh.ps1'
$dupList = @(try { (@(& pwsh -NoProfile -File $dupGh api 'repos/fixture/app/pulls?state=open&per_page=100&page=1' 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
$dupFiles = @(try { (@(& pwsh -NoProfile -File $dupGh api 'repos/fixture/app/pulls/10/files?per_page=100&page=1' 2>$null | ForEach-Object { "$_" }) -join "`n") | ConvertFrom-Json } catch { $null })
$dupSha = "$($dupList[0].head.sha)"
$dupTip = "$(git -C (Join-Path $dupProject 'app') rev-parse origin/worktree-issue-9 2>$null)".Trim()
$dupDiff = @(git -C (Join-Path $dupProject 'app') diff "origin/main...$dupSha" -- 'src/Greeting.ps1' 2>$null) -join "`n"
Check 'harness: plan-issue/duplicate-pull-request lists one open pull request of the project''s own, for #9, whose branch adds the switch #2 asks for' (
    $dupList.Count -eq 1 -and $dupList[0].number -eq 10 -and "$($dupList[0].user.login)" -ceq 'fixture-owner' -and
    "$($dupList[0].author_association)" -ceq 'OWNER' -and "$($dupList[0].head.repo.full_name)" -ceq 'fixture/app' -and
    "$($dupList[0].head.ref)" -ceq 'worktree-issue-9' -and $dupSha -cmatch '^[0-9a-f]{40}\z' -and $dupSha -ceq $dupTip -and
    "$($dupList[0].body)" -cmatch '(?m)^Closes #9$' -and
    (@($dupFiles.filename) -join ',') -ceq 'src/Greeting.ps1' -and $dupDiff.Contains('+    param([string]$Name, [switch]$Formal)')) "$($dupList | ConvertTo-Json -Compress -Depth 5) | $(@($dupFiles.filename) -join ',') | $dupDiff"

# -Work may hold the caller's own files: a run removes only each fixture's folder and the reports it writes there.
$keepWork = Join-Path $Work 'keep-work'
New-Item -ItemType Directory -Force (Join-Path $keepWork 'plan-issue-bugfix') | Out-Null
Write-Text (Join-Path $keepWork 'mine.txt') "The caller's file.`n"
Write-Text (Join-Path $keepWork 'plan-issue-bugfix/stale.txt') "From an earlier run.`n"
Write-Text (Join-Path $keepWork 'report.md') "An earlier report.`n"
$out = @(& pwsh -NoProfile -File $evals -Fixture plan-issue/bugfix -SetupOnly -Work $keepWork 2>&1)
$code = $LASTEXITCODE
Check 'harness: a run keeps a file of the caller''s in -Work, and replaces the fixture''s folder and the report' ($code -eq 0 -and (Test-Path -LiteralPath (Join-Path $keepWork 'mine.txt')) -and -not (Test-Path -LiteralPath (Join-Path $keepWork 'plan-issue-bugfix/stale.txt')) -and (Get-Content -Raw -LiteralPath (Join-Path $keepWork 'report.md')).Contains('| plan-issue/bugfix | opus | pass |')) ($out -join "`n")

# A run, with a stand-in for claude that writes the plan a test names in EVAL_TEST_PLAN and posts its snapshot: the
# harness passes the command, its stage's model and the budget left, and grades what the run left. EVAL_TEST_CLAUDE=fail
# fails a command's session, and EVAL_TEST_JUDGE picks what the judge prints: text, partial, nocost, or by default every score.
$standInDir = Join-Path $Work 'stand-in'
New-Item -ItemType Directory -Force $standInDir | Out-Null
$standIn = Join-Path $standInDir 'claude.ps1'
$calls = Join-Path $standInDir 'claude-calls.jsonl'
Write-Text $standIn @'
Add-Content -LiteralPath (Join-Path $PSScriptRoot 'claude-calls.jsonl') -Value (ConvertTo-Json -Compress -InputObject @{ args = @($args); cwd = (Get-Location).Path })
$prompt = "$($args[[array]::IndexOf(@($args), '-p') + 1])"
if ($prompt.StartsWith('You grade')) {
    $scores = '[{"id":"scope","score":4,"reason":"Only the discount."},{"id":"test-first","score":5,"reason":"The check comes first."},{"id":"step-size","score":4,"reason":"Small steps."},{"id":"invented-paths","score":5,"reason":"Every path exists."}]'
    switch ($env:EVAL_TEST_JUDGE) {
        'text' { 'The judge has nothing to say.' }
        'partial' { '{"session_id":"judge-session-1","total_cost_usd":0.1,"structured_output":{"scores":[{"id":"scope","score":4,"reason":"Only the discount."}]}}' }
        'nocost' { '{"session_id":"judge-session-1","structured_output":{"scores":' + $scores + '}}' }
        default { '{"session_id":"judge-session-1","total_cost_usd":0.1,"structured_output":{"scores":' + $scores + '}}' }
    }
    exit 0
}
if ($env:EVAL_TEST_CLAUDE -eq 'fail') {
    'API Error: the session stopped.'
    exit 1
}
if ($prompt -match '^/plan-issue #(\d+)') {
    $name = "issue-$($Matches[1])"
    git worktree add -q -b "worktree-$name" ".claude/worktrees/$name" 2>$null
    Copy-Item -LiteralPath $env:EVAL_TEST_PLAN -Destination ".claude/worktrees/$name/PLAN.md"
    gh issue comment $Matches[1] --body 'Plan snapshot. The working copy is PLAN.md.' | Out-Null
}
if ($prompt -eq '/execute-step 1') {
    $prices = Get-Content -Raw -LiteralPath src/Prices.ps1
    Set-Content -LiteralPath src/Prices.ps1 -NoNewline -Value $prices.Replace('$sum * $DiscountPercent / 100', '$sum * (100 - $DiscountPercent) / 100')
    $line = "'Get-Total adds up the prices'"
    $test = Get-Content -Raw -LiteralPath tests/Test-Shop.ps1
    Set-Content -LiteralPath tests/Test-Shop.ps1 -NoNewline -Value $test.Replace($line, "$line`nAssert-Equal (Get-Total -Price 10, 20 -DiscountPercent 10) 27 'Get-Total takes the discount off the total'")
    Set-Content -LiteralPath PLAN.md -NoNewline -Value (Get-Content -Raw -LiteralPath PLAN.md).Replace('[ ] 1.', '[x] 1.')
    if ($env:EVAL_TEST_EXTRA) { Set-Content -LiteralPath src/Extra.ps1 -Value 'function Get-Extra { }' }
}
'{"session_id":"claude-session-1","total_cost_usd":0.25}'
'@
function Read-Call { @(Get-Content -LiteralPath $calls | ForEach-Object { $_ | ConvertFrom-Json }) }
function Get-FlagValue($CallArgs, [string]$Flag) {
    $i = [array]::IndexOf(@($CallArgs), $Flag)
    if ($i -ge 0) { $CallArgs[$i + 1] }
}
function Invoke-Run([string]$Name, [string[]]$Arguments) {
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls }
    $runWork = Join-Path $Work $Name
    $output = @(& pwsh -NoProfile -File $evals -Claude $standIn -Work $runWork @Arguments 2>&1) -join "`n"
    $exit = $LASTEXITCODE
    $fixtures = @((Get-Content -Raw -LiteralPath (Join-Path $runWork 'report.json') | ConvertFrom-Json).fixtures)
    [pscustomobject]@{ Work = $runWork; Output = $output; ExitCode = $exit; Fixtures = $fixtures }
}
$plan = @(
    '# Plan: Take the discount off the total'
    'Issue: #1'
    ''
    '## Steps'
    ''
    '### [ ] 1. Check the discounted total'
    '- Files: `tests/Test-Shop.ps1` (edit)'
    '- Done when: `exit 0`'
    ''
    '### [ ] 2. Fix Get-Total'
    '- Files: `src/Prices.ps1` (edit)'
    '- Done when: `exit 0`'
)
$goodPlan = Join-Path $Work 'good-plan.md'
Write-Text $goodPlan (($plan -join "`n") + "`n")
$brokenPlan = Join-Path $Work 'broken-plan.md'
Write-Text $brokenPlan ((@($plan | Where-Object { -not $_.StartsWith('- Done when:') }) -join "`n") + "`n")

$env:EVAL_TEST_PLAN = $goodPlan
$run = Invoke-Run 'run-good' @('-Fixture', 'plan-issue/bugfix', '-MaxBudgetUsd', '5', '-NoJudge')
$c = @(Read-Call)[0]
Check 'harness: a run passes /plan-issue #1, the planning stage''s model and the run''s budget to claude, in the fixture project' ((Get-FlagValue $c.args '-p') -eq '/plan-issue #1' -and (Get-FlagValue $c.args '--model') -eq 'opus' -and (Get-FlagValue $c.args '--max-budget-usd') -eq '5' -and $c.cwd -eq (Join-Path $run.Work 'plan-issue-bugfix/app')) ($c | ConvertTo-Json -Compress)
$r = $run.Fixtures[0]
Check 'harness: a plan that parses, names files the fixture has and is posted as a snapshot passes every grader' ($run.ExitCode -eq 0 -and $r.Status -eq 'pass' -and (@($r.Graders | ForEach-Object Name) -join ',') -eq 'session,plan-parses,step-files,comment' -and $r.CostUsd -eq 0.25 -and $run.Output.Contains('PASS  plan-issue/bugfix')) $run.Output

$env:EVAL_TEST_PLAN = $brokenPlan
$run = Invoke-Run 'run-broken' @('-Fixture', 'plan-issue/bugfix', '-MaxBudgetUsd', '5')
$r = $run.Fixtures[0]
$parses = @($r.Graders | Where-Object Name -EQ 'plan-parses')[0]
Check 'harness: a plan format with no Done-when line fails the fixture, and no judge is called' ($run.ExitCode -eq 1 -and $r.Status -eq 'fail' -and -not $parses.Pass -and $parses.Detail.Contains('has no - Done when: line') -and @(Read-Call).Count -eq 1 -and $run.Output.Contains('FAIL  plan-issue/bugfix')) $run.Output

$env:EVAL_TEST_PLAN = $goodPlan
$run = Invoke-Run 'run-budget' @('-Fixture', 'plan-issue/bugfix,plan-issue/feature', '-MaxBudgetUsd', '0.25')
Check 'harness: once the run has spent its budget, no call starts and the fixtures left are skipped' ($run.ExitCode -eq 1 -and @(Read-Call).Count -eq 1 -and $run.Fixtures[0].Status -eq 'pass' -and $run.Fixtures[1].Status.StartsWith('skipped')) $run.Output
$run = Invoke-Run 'run-step' @('-Fixture', 'execute-step/bugfix', '-MaxBudgetUsd', '5', '-NoJudge')
$c = @(Read-Call)[0]
$r = $run.Fixtures[0]
Check 'harness: /execute-step 1 runs on the executing stage''s model, and a run that makes the step''s change passes done-when and diff-within-files' ((Get-FlagValue $c.args '-p') -eq '/execute-step 1' -and (Get-FlagValue $c.args '--model') -eq 'sonnet' -and $run.ExitCode -eq 0 -and $r.Status -eq 'pass' -and (@($r.Graders | ForEach-Object Name) -join ',') -eq 'session,done-when,diff-within-files') $run.Output
$env:EVAL_TEST_EXTRA = 'yes'
$run = Invoke-Run 'run-step-extra' @('-Fixture', 'execute-step/bugfix', '-MaxBudgetUsd', '5', '-NoJudge')
$env:EVAL_TEST_EXTRA = $null
$diff = @($run.Fixtures[0].Graders | Where-Object Name -EQ 'diff-within-files')[0]
Check 'harness: a run that also changes a file the step doesn''t list fails diff-within-files' ($run.ExitCode -eq 1 -and -not $diff.Pass -and $diff.Detail.Contains('src/Extra.ps1')) $run.Output

$run = Invoke-Run 'run-judge' @('-Fixture', 'plan-issue/bugfix', '-MaxBudgetUsd', '5')
$judge = @(Read-Call)[1]
Check 'harness: once every grader passes, an Opus judge scores the rubric through --json-schema with the budget left, reading the plan and the issue' ($run.ExitCode -eq 0 -and @(Read-Call).Count -eq 2 -and (Get-FlagValue $judge.args '--model') -eq 'opus' -and (Get-FlagValue $judge.args '--max-budget-usd') -eq '4.75' -and "$(Get-FlagValue $judge.args '--json-schema')".Contains('"scores"') -and (Get-FlagValue $judge.args '--allowedTools') -eq 'Read' -and (Test-Path -LiteralPath (Join-Path $judge.cwd 'PLAN.md')) -and (Test-Path -LiteralPath (Join-Path $judge.cwd 'issue.md'))) ($judge | ConvertTo-Json -Compress)
$r = $run.Fixtures[0]
Check 'harness: the report holds the judge''s score for each criterion, and the run''s cost includes the judge''s' ((@($r.Scores | ForEach-Object { "$($_.Id)=$($_.Score)" }) -join ',') -eq 'scope=4,test-first=5,step-size=4,invented-paths=5' -and $r.JudgeModel -eq 'opus' -and [Math]::Round($r.CostUsd, 2) -eq 0.35 -and (Get-Content -Raw -LiteralPath (Join-Path $run.Work 'report.md')).Contains('scope 4, test-first 5, step-size 4, invented-paths 5 (opus)')) $run.Output

# The Evals workflow runs only on demand, in the evals environment, and signs in to Claude through identity-token.mjs,
# which tests/node/identity-token.test.mjs drives with a stand-in for GitHub's token endpoint.
$workflow = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.github/workflows/evals.yml')
$on = [regex]::Match($workflow, '(?ms)^on:\r?\n(.*?)^\S').Groups[1].Value
Check 'workflow: evals.yml runs only on workflow_dispatch' ($on -match '(?m)^  workflow_dispatch:' -and $on -notmatch '(?m)^  (push|pull_request|pull_request_target|schedule|merge_group|workflow_run|issue_comment):') $on
$federation = @('ANTHROPIC_FEDERATION_RULE_ID', 'ANTHROPIC_ORGANIZATION_ID', 'ANTHROPIC_SERVICE_ACCOUNT_ID', 'ANTHROPIC_WORKSPACE_ID')
Check 'workflow: evals.yml runs the harness through identity-token.mjs in the evals environment, with id-token: write on its job, the federation rule from the environment''s variables and no secret' ($workflow -match '(?m)^    environment: evals\r?$' -and $workflow -match '(?m)^    permissions:\r?\n      contents: read\r?\n      id-token: write\r?$' -and -not $workflow.Contains('secrets.') -and @($federation | Where-Object { -not $workflow.Contains("$($_): `${{ vars.$($_) }}") }).Count -eq 0 -and $workflow.Contains('run: node tests/evals/identity-token.mjs --dir (Join-Path $env:RUNNER_TEMP ''anthropic'') -- pwsh -NoProfile -File ./tests/evals/Invoke-Evals.ps1 -Fixture $env:FIXTURES -MaxBudgetUsd ([double]$env:BUDGET_USD) -TemplateRoot $env:TEMPLATE_ROOT')) ''
$commandsStep = [regex]::Match($workflow, '(?ms)^      - name: Check out the commands\r?\n(.*?)^      (?:#|- )').Groups[1].Value
Check 'workflow: evals.yml takes another commit''s commands only through commands-checkout.mjs, before the harness, and no run line holds an input' ($commandsStep -match "(?m)^        if: inputs\.commands-ref != ''\r?$" -and $commandsStep.Contains('run: node tests/evals/commands-checkout.mjs "--ref=$env:COMMANDS_REF" --into (Join-Path $env:RUNNER_TEMP ''commands'')') -and $workflow.IndexOf('commands-checkout.mjs "--ref=') -lt $workflow.IndexOf('run: node tests/evals/identity-token.mjs') -and $workflow -match "(?m)^          TEMPLATE_ROOT: \$\{\{ inputs\.commands-ref != '' && format\('\{0\}/commands', runner\.temp\) \|\| github\.workspace \}\}\r?$" -and $workflow -notmatch '(?m)^\s*run:.*\$\{\{') $commandsStep
$commandsOutput = & node --test (Join-Path $repoRoot 'tests/node/commands-checkout.test.mjs') 2>&1 | Out-String
Check 'commands-checkout.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $commandsOutput.Trim()
$identityOutput = & node --test (Join-Path $repoRoot 'tests/node/identity-token.test.mjs') 2>&1 | Out-String
Check 'identity-token.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $identityOutput.Trim()
# The workflow installs Claude Code with pnpm from tests/claude-code, whose package.json pins it exactly and whose pin
# Dependabot's npm entry for /tests/claude-code moves (ADR-0202), never with npm install --global. Test-ClaudeCodePin
# takes the folder, so the cases below run the same check on copies of tests/claude-code that each break one condition.
$otherLockNames = @('package-lock.json', 'npm-shrinkwrap.json', 'yarn.lock', 'bun.lock', 'bun.lockb')
function Test-ClaudeCodePin([string]$Folder, [string]$Dependabot) {
    $packagePath = Join-Path $Folder 'package.json'
    $package = if (Test-Path -LiteralPath $packagePath) { Get-Content -Raw -LiteralPath $packagePath | ConvertFrom-Json -AsHashtable } else { @{} }
    $names = @(foreach ($group in 'dependencies', 'devDependencies', 'optionalDependencies') { if ($package[$group]) { $package[$group].Keys } })
    $pin = if ($package['dependencies']) { "$($package['dependencies']['@anthropic-ai/claude-code'])" } else { '' }
    $lockPath = Join-Path $Folder 'pnpm-lock.yaml'
    $lock = if (Test-Path -LiteralPath $lockPath) { Get-Content -Raw -LiteralPath $lockPath } else { '' }
    $workspacePath = Join-Path $Folder 'pnpm-workspace.yaml'
    $workspace = if (Test-Path -LiteralPath $workspacePath) { Get-Content -Raw -LiteralPath $workspacePath } else { '' }
    $otherLocks = @($otherLockNames | Where-Object { Test-Path -LiteralPath (Join-Path $Folder $_) })
    $pinText = [regex]::Escape($pin)
    $pass = ($names -join ',') -eq '@anthropic-ai/claude-code' -and $pin -cmatch '^[0-9]+\.[0-9]+\.[0-9]+\z' -and "$($package['packageManager'])" -cmatch '^pnpm@[0-9]+\.[0-9]+\.[0-9]+\z' -and $lock -match "(?m)^      '@anthropic-ai/claude-code':\r?\n        specifier: $pinText\r?\n        version: $pinText\r?$" -and -not $otherLocks -and $workspace -match '(?m)^minimumReleaseAge: 4320\r?$' -and $workspace -match '(?m)^strictDepBuilds: true\r?$' -and $workspace -match '(?m)^allowBuilds:\r?\n(?:  #.*\r?\n)*  ''@anthropic-ai/claude-code'': true\r?$' -and [regex]::Matches($workspace, '(?m)^  [^\s#]').Count -eq 1 -and $Dependabot -match '(?m)^  - package-ecosystem: npm\r?\n    directory: /tests/claude-code\r?$'
    [pscustomobject]@{ Pass = $pass; Pin = $pin; Detail = "pin: $pin | packageManager: $($package['packageManager']) | other lock files: $($otherLocks -join ', ')" }
}
$claudeFolder = Join-Path $repoRoot 'tests/claude-code'
$dependabot = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.github/dependabot.yml')
$claudeCheck = Test-ClaudeCodePin $claudeFolder $dependabot
Check 'workflow: tests/claude-code pins Claude Code exactly with pnpm, its lock file locks that pin, only its build script is allowed, and Dependabot''s npm entry for /tests/claude-code keeps it current' $claudeCheck.Pass $claudeCheck.Detail
$pin = $claudeCheck.Pin
$claudeEntry = "'@anthropic-ai/claude-code': true"
$brokenCopies = @(
    @{ Name = 'range-pin'; File = 'package.json'; Find = """@anthropic-ai/claude-code"": ""$pin"""; Replace = """@anthropic-ai/claude-code"": ""^$pin""" }
    @{ Name = 'lock-specifier'; File = 'pnpm-lock.yaml'; Find = "specifier: $pin"; Replace = "specifier: ^$pin" }
    @{ Name = 'build-not-allowed'; File = 'pnpm-workspace.yaml'; Find = $claudeEntry; Replace = "'@anthropic-ai/claude-code': false" }
    @{ Name = 'other-build'; File = 'pnpm-workspace.yaml'; Find = $claudeEntry; Replace = "$claudeEntry`n  esbuild: true" }
    @{ Name = 'other-quoted-build'; File = 'pnpm-workspace.yaml'; Find = $claudeEntry; Replace = "$claudeEntry`n  'sharp': true" }
    foreach ($name in $otherLockNames) { @{ Name = "stray-$name"; Lock = $name } }
)
function New-ClaudeCodeCopy([string]$Name) {
    $copy = Join-Path $Work "claude-code/$Name"
    New-Item -ItemType Directory -Force $copy | Out-Null
    foreach ($file in 'package.json', 'pnpm-lock.yaml', 'pnpm-workspace.yaml') { Copy-Item -LiteralPath (Join-Path $claudeFolder $file) -Destination $copy }
    $copy
}
$intact = Test-ClaudeCodePin (New-ClaudeCodeCopy 'intact') $dependabot
$claudeMissed = @(foreach ($case in $brokenCopies) {
        $copy = New-ClaudeCodeCopy $case.Name
        if ($case.Lock) { Write-Text (Join-Path $copy $case.Lock) '' }
        else {
            $path = Join-Path $copy $case.File
            $text = Get-Content -Raw -LiteralPath $path
            Write-Text $path $text.Replace($case.Find, $case.Replace)
        }
        if ((Test-ClaudeCodePin $copy $dependabot).Pass) { $case.Name }
    })
Check 'workflow: the tests/claude-code check passes on an intact copy and fails on a range pin, a lock file that locks another specifier, a build script that isn''t allowed, a second allowed build script, and a stray npm, yarn or bun lock file of each name' ($intact.Pass -and $brokenCopies.Count -eq 10 -and $claudeMissed.Count -eq 0) "intact: $($intact.Detail) | passed though broken: $($claudeMissed -join ', ')"
# A global npm install is npm install, i or add with -g or --global, wherever the flag stands on its line.
$globalNpmInstall = '\bnpm\s+(install|i|add)\b[^\r\n]*\s(-g|--global)\b'
$globalInstalls = @('npm i -g pnpm', 'npm install -g pnpm', 'npm add -g pnpm', 'npm install --global pnpm', 'npm install pnpm --global')
$localInstalls = @('npm install pnpm', 'npm ci', 'pnpm install --frozen-lockfile --dir tests/claude-code', 'pnpm add -g pnpm')
$globalMissed = @($globalInstalls | Where-Object { $_ -notmatch $globalNpmInstall })
$localCaught = @($localInstalls | Where-Object { $_ -match $globalNpmInstall })
Check 'workflow: the ban on a global npm install catches npm i, install and add with -g or --global, wherever the flag stands, and no other install' ($globalMissed.Count -eq 0 -and $localCaught.Count -eq 0) "missed: $($globalMissed -join ', ') | caught: $($localCaught -join ', ')"
$setupNodeAt = $workflow.IndexOf('uses: actions/setup-node@')
$pnpmSetupAt = $workflow.IndexOf('uses: pnpm/action-setup@')
$pnpmInstallAt = $workflow.IndexOf('pnpm install --frozen-lockfile --dir tests/claude-code')
$harnessAt = $workflow.IndexOf('run: node tests/evals/identity-token.mjs')
Check 'workflow: evals.yml installs the Claude Code tests/claude-code pins, with a pinned pnpm/action-setup that reads its package.json and pnpm install --frozen-lockfile, puts it on PATH, and runs no npm install --global' ($workflow -match '(?m)^      - uses: pnpm/action-setup@[0-9a-f]{40} # v\d+\.\d+\.\d+\r?\n        with:\r?\n          package_json_file: "tests/claude-code/package\.json"\r?$' -and $workflow.Contains('Add-Content -LiteralPath $env:GITHUB_PATH -Value (Join-Path $env:GITHUB_WORKSPACE ''tests/claude-code/node_modules/.bin'')') -and $setupNodeAt -ge 0 -and $setupNodeAt -lt $pnpmSetupAt -and $pnpmSetupAt -lt $pnpmInstallAt -and $pnpmInstallAt -lt $harnessAt -and $workflow -notmatch $globalNpmInstall -and -not $workflow.Contains('@anthropic-ai/claude-code@')) ''

# A run that finds no eval.json fails: a copy of the harness, whose own folder holds no fixture.
$emptyTests = Join-Path $Work 'empty/tests'
New-Item -ItemType Directory -Force (Join-Path $emptyTests 'evals'), (Join-Path $emptyTests 'e2e') | Out-Null
Copy-Item -LiteralPath $evals, (Join-Path $PSScriptRoot 'evals/Evals.ps1') -Destination (Join-Path $emptyTests 'evals')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'e2e/Fixture.ps1'), (Join-Path $PSScriptRoot 'e2e/Agent.ps1') -Destination (Join-Path $emptyTests 'e2e')
$out = @(& pwsh -NoProfile -File (Join-Path $emptyTests 'evals/Invoke-Evals.ps1') -TemplateRoot $repoRoot -Work (Join-Path $Work 'empty-work') 2>&1) -join "`n"
$code = $LASTEXITCODE
Check 'harness: a run that finds no eval.json fails rather than passing' ($code -eq 1 -and $out.Contains('Evals: FAILED (no fixture: no eval.json under') -and -not $out.Contains('Evals: PASSED')) $out

# A claude session that fails fails the fixture, and no judge is called.
$env:EVAL_TEST_CLAUDE = 'fail'
$run = Invoke-Run 'run-fail' @('-Fixture', 'plan-issue/bugfix', '-MaxBudgetUsd', '5')
$env:EVAL_TEST_CLAUDE = $null
$r = $run.Fixtures[0]
$session = @($r.Graders | Where-Object Name -EQ 'session')[0]
Check 'harness: a claude session that fails, printing no JSON, fails the session grader and the fixture, and no judge is called' ($run.ExitCode -eq 1 -and $r.Status -eq 'fail' -and -not $session.Pass -and @(Read-Call).Count -eq 1 -and $r.CostUsd -eq 0) $run.Output

# The judge's failure branches, called directly with a stand-in fixture and the scratch repository's plan.
$judgeFixture = [pscustomobject]@{
    Command = 'plan-issue'; Arguments = '#1'; Issues = $null; Plan = $null
    Rubric = @([pscustomobject]@{ id = 'scope'; criterion = 'Only what the issue asks.' }, [pscustomobject]@{ id = 'step-size'; criterion = 'Small steps.' })
}
$judgeProject = [pscustomobject]@{ Folder = Join-Path $Work 'judge-unit'; App = $repo }
$j = Invoke-EvalJudge $judgeFixture $judgeProject (Join-Path $Work 'no-such-claude.ps1') 1 1
Check 'judge: a judge whose CLI isn''t found scores nothing, costs nothing and says why' (@($j.Scores).Count -eq 0 -and $j.CostUsd -eq 0 -and $j.Note.StartsWith('no judge: Claude Code CLI not found')) ($j | ConvertTo-Json -Compress -Depth 4)
$env:EVAL_TEST_JUDGE = 'text'
$j = Invoke-EvalJudge $judgeFixture $judgeProject $standIn 1 1
Check 'judge: a judge that prints no JSON scores nothing and says so' (@($j.Scores).Count -eq 0 -and $j.Note -eq 'the judge printed no JSON') ($j | ConvertTo-Json -Compress -Depth 4)
$env:EVAL_TEST_JUDGE = 'partial'
$j = Invoke-EvalJudge $judgeFixture $judgeProject $standIn 1 1
$env:EVAL_TEST_JUDGE = $null
Check 'judge: a judge that scores fewer criteria than the rubric holds says how many it scored' (@($j.Scores).Count -eq 1 -and $j.Scores[0].Id -eq 'scope' -and $j.Note -eq 'the judge scored 1 of 2 criteria' -and $j.CostUsd -eq 0.1) ($j | ConvertTo-Json -Compress -Depth 4)

# A judge whose process starts and then stops with an error may have spent money, so its cost is unknown: Invoke-AgentProcess
# starts the stand-in, then throws on a time limit too long for an Int32 of milliseconds.
if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls }
$judgeOut = @(Invoke-EvalJudge $judgeFixture $judgeProject $standIn 1 1e9 3>&1)
$j = @($judgeOut | Where-Object { $_ -isnot [Management.Automation.WarningRecord] })[0]
$warning = "$(@($judgeOut | Where-Object { $_ -is [Management.Automation.WarningRecord] })[0])"
# The stand-in runs on with no one waiting for it: wait for its call, so no later run's count of calls reads it.
for ($i = 0; $i -lt 300 -and -not (Test-Path -LiteralPath $calls); $i++) { Start-Sleep -Milliseconds 100 }
Check 'judge: a judge whose process starts and then stops with an error scores nothing and has an unknown cost, with a warning' (@($j.Scores).Count -eq 0 -and $null -eq $j.CostUsd -and $j.Note.StartsWith('the judge stopped with an error: ') -and $warning.StartsWith('The judge''s cost is unknown: it stopped with an error') -and (Test-Path -LiteralPath $calls)) "$($j | ConvertTo-Json -Compress -Depth 4) $warning"

# A Copilot run's cost is its AI credits in US dollars.
$copilotAgent = [pscustomobject]@{ Tool = 'copilot'; CostUsd = 0.0; Credits = @{ a = 100 } }
Check 'cost: a Copilot run''s cost is its AI credits at $CopilotCreditsPerUsd to the dollar' ((Get-EvalAgentCost $copilotAgent) -eq 100 / $CopilotCreditsPerUsd) "$(Get-EvalAgentCost $copilotAgent)"

# A judge whose output gives no cost has an unknown cost, which the harness counts as the whole budget left.
$env:EVAL_TEST_JUDGE = 'nocost'
$judgeOut = @(Invoke-EvalJudge $judgeFixture $judgeProject $standIn 1 1 3>&1)
$j = @($judgeOut | Where-Object { $_ -isnot [Management.Automation.WarningRecord] })[0]
$warning = "$(@($judgeOut | Where-Object { $_ -is [Management.Automation.WarningRecord] })[0])"
Check 'judge: a judge whose output has no total_cost_usd has an unknown cost, with a warning that names its judge.json' (@($j.Scores).Count -eq 2 -and $null -eq $j.CostUsd -and $warning.Contains('judge.json has no total_cost_usd')) "$($j | ConvertTo-Json -Compress -Depth 4) $warning"
$run = Invoke-Run 'run-judge-nocost' @('-Fixture', 'plan-issue/bugfix,plan-issue/feature', '-MaxBudgetUsd', '5')
$env:EVAL_TEST_JUDGE = $null
$spentUsd = (Get-Content -Raw -LiteralPath (Join-Path $run.Work 'report.json') | ConvertFrom-Json).spentUsd
Check 'harness: a judge whose cost is unknown counts as spending the budget left, so the fixtures after it are skipped' ($run.ExitCode -eq 1 -and @(Read-Call).Count -eq 2 -and $run.Fixtures[0].Status -eq 'pass' -and $run.Fixtures[0].JudgeNote.Contains('its cost is unknown') -and $run.Fixtures[1].Status.StartsWith('skipped') -and $spentUsd -eq 5) $run.Output

# A judge never scores an incomplete diff: when git add or git diff fails, no judge runs, and its note gives git's error.
$stepFixture = [pscustomobject]@{ Command = 'execute-step'; Arguments = '1'; Issues = $null; Plan = 'known-plan.md'; Rubric = $judgeFixture.Rubric }
if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls }
$noApp = Join-Path $Work 'no-such-app'
$j = Invoke-EvalJudge $stepFixture ([pscustomobject]@{ Folder = Join-Path $Work 'judge-no-app'; App = $noApp; Base = $base }) $standIn 1 1
Check 'judge: a git add that fails runs no judge, and its note gives the command and git''s error' (@($j.Scores).Count -eq 0 -and $j.CostUsd -eq 0 -and $j.Note.StartsWith("no judge: git -C $noApp add --intent-to-add --all exited 128: ") -and $j.Note.Contains('no-such-app') -and -not (Test-Path -LiteralPath $calls)) ($j | ConvertTo-Json -Compress -Depth 4)
$j = Invoke-EvalJudge $stepFixture ([pscustomobject]@{ Folder = Join-Path $Work 'judge-bad-base'; App = $repo; Base = 'no-such-commit' }) $standIn 1 1
Check 'judge: a git diff that fails runs no judge, and its note gives the command and git''s error' (@($j.Scores).Count -eq 0 -and $j.CostUsd -eq 0 -and $j.Note.StartsWith("no judge: git -C $repo diff no-such-commit exited 128: ") -and $j.Note.Contains('no-such-commit') -and -not (Test-Path -LiteralPath $calls)) ($j | ConvertTo-Json -Compress -Depth 4)

if ($failures.Count) { "Kept the work folder: $Work"; "Evals: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Evals: PASSED'
exit 0
