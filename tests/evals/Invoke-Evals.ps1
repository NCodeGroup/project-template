<#
.SYNOPSIS
    Run the evals in tests/evals/: each fixture's command headless on its stage's model, graded, with a report.

.DESCRIPTION
    For each fixture -Fixture names, builds its repository under -Work with a local origin and the gh stand-in
    serving its issues, installs -TemplateRoot's commands into it as workflow/Install-HybridWorkflow.ps1 does, runs
    /<command> <arguments> once, headless, on the model the command's front matter gives its stage, and grades the run:
    the fixture's graders first, then, when they all pass, an Opus judge on its rubric. Each call gets the budget the run
    has left. Writes report.json and report.md to -Work, and report.md to the GitHub step summary when there is one.
    Exits 1 when a fixture fails or isn't run. ADR-0902 says why; docs/tests.md says how to run it and add a fixture.

.PARAMETER Fixture
    The fixtures to run, each as <command>/<case>, one per value or joined by commas, or all, the default.

.PARAMETER Tool
    claude, the default, runs each command in headless Claude Code; copilot runs it in the Copilot CLI. The judge
    always runs in Claude Code.

.PARAMETER MaxBudgetUsd
    The most the whole run may spend, in US dollars. Defaults to 20.

.PARAMETER TimeoutMinutes
    The longest each call may run, in minutes. Defaults to 30.

.PARAMETER TemplateRoot
    The checkout whose commands the fixtures get. Defaults to this repository's working tree.

.PARAMETER Work
    The scratch folder, created when missing, which keeps each fixture's project and the report. A run removes from it
    only what a run writes there: each fixture's folder, named <command>-<case>, and report.json and report.md.

.PARAMETER NoJudge
    Run no judge.

.PARAMETER SetupOnly
    Build and check each fixture without a model: its command is installed, its AGENTS.md says template-feedback: none,
    the gh stand-in serves its issue, or lists each issue a triage fixture's verdicts name for its label: filter,
    and its known plan's Done-when command fails before a run.

.EXAMPLE
    .\tests\evals\Invoke-Evals.ps1 -Fixture plan-issue/bugfix -MaxBudgetUsd 5
#>
[CmdletBinding()]
param(
    [string[]]$Fixture = @('all'),
    [ValidateSet('claude', 'copilot')][string]$Tool = 'claude',
    [string]$Claude = 'claude',
    [string]$Copilot = 'copilot',
    [double]$MaxBudgetUsd = 20,
    [double]$TimeoutMinutes = 30,
    [string]$TemplateRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) 'project-template-evals'),
    [switch]$NoJudge,
    [switch]$SetupOnly
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot '../Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
# The runner's Check adds each failed check's name to $failures; the session grader reports a run's own.
Set-Variable -Name failures -Value ([Collections.Generic.List[string]]::new())
. (Join-Path $PSScriptRoot '../e2e/Fixture.ps1')
. (Join-Path $PSScriptRoot 'Evals.ps1')
$fixtures = @(Get-EvalFixture $PSScriptRoot $Fixture)
if (-not $fixtures.Count) { "Evals: FAILED (no fixture: no eval.json under $PSScriptRoot)"; exit 1 }
$TemplateRoot = (Resolve-Path -LiteralPath $TemplateRoot).Path
New-Item -ItemType Directory -Force $Work | Out-Null
$Work = (Resolve-Path -LiteralPath $Work).Path
# -Work may hold the caller's own files: remove only what a run writes there, each fixture's folder and the two reports.
foreach ($old in @(@($fixtures | ForEach-Object { $_.Name.Replace('/', '-') }) + @('report.json', 'report.md'))) {
    $path = Join-Path $Work $old
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
}

$spent = 0.0
$results = [Collections.Generic.List[object]]::new()
foreach ($f in $fixtures) {
    $project = New-EvalProject $f $TemplateRoot (Join-Path $Work $f.Name.Replace('/', '-'))
    $result = [pscustomobject]@{
        Fixture = $f.Name; Command = $f.Command; Arguments = $f.Arguments; Tool = $Tool
        Model = Get-EvalModel (Join-Path $project.App ".claude/commands/$($f.Command).md")
        Status = ''; CostUsd = 0.0; Graders = @(); JudgeModel = ''; Scores = @(); JudgeNote = ''
    }
    $results.Add($result)
    if ($SetupOnly) {
        $result.Graders = @(Test-EvalSetup $f $project)
        $result.Status = if (@($result.Graders | Where-Object { -not $_.Pass }).Count) { 'fail' } else { 'pass' }
        continue
    }
    $left = $MaxBudgetUsd - $spent
    if ($left -le 0) { $result.Status = 'skipped: the run''s budget is spent'; continue }
    $agent = New-Agent -Tool $Tool -Claude $Claude -Copilot $Copilot -Model $result.Model -MaxBudgetUsd $left -TimeoutMinutes $TimeoutMinutes -App $project.App -Work (Join-Path $project.Folder 'agent')
    $graders = [Collections.Generic.List[object]]::new()
    Use-FixtureEnvironment $project.Folder $project.Bin {
        $log = @(Invoke-Agent $agent -Prompt "/$($f.Command) $($f.Arguments)" -Index 1)
        $graders.Add((New-EvalResult 'session' ([bool]$agent.SessionId) ($log -join ' ')))
        foreach ($g in $f.Graders) { $graders.Add((Invoke-EvalGrader $g $f $project)) }
    }
    $result.CostUsd = Get-EvalAgentCost $agent
    $spent += $result.CostUsd
    $result.Graders = @($graders)
    $result.Status = if (@($graders | Where-Object { -not $_.Pass }).Count) { 'fail' } else { 'pass' }
    $left = $MaxBudgetUsd - $spent
    if ($result.Status -eq 'pass' -and $f.Rubric.Count -and -not $NoJudge -and $left -gt 0) {
        $judge = Invoke-EvalJudge $f $project $Claude $left $TimeoutMinutes
        $result.JudgeModel = 'opus'
        $result.Scores = @($judge.Scores)
        $result.JudgeNote = $judge.Note
        if ($null -eq $judge.CostUsd) {
            # An unknown cost may be all the budget the judge was given: count it as spent, so no later call overruns it.
            $result.JudgeNote = (@($judge.Note, 'its cost is unknown, so the run counts the budget left as spent') | Where-Object { $_ }) -join '; '
            $spent = $MaxBudgetUsd
        } else {
            $result.CostUsd += $judge.CostUsd
            $spent += $judge.CostUsd
        }
    }
}

Write-EvalReport $results $Work $Tool $MaxBudgetUsd $spent
foreach ($r in $results) {
    if ($r.Status -eq 'pass') { "PASS  $($r.Fixture)" }
    else { "FAIL  $($r.Fixture)  $($r.Status): $((@($r.Graders) | Where-Object { -not $_.Pass } | ForEach-Object Name) -join ', ')" }
}
"Report: $(Join-Path $Work 'report.md')"
$bad = @($results | Where-Object Status -NE 'pass')
if ($bad.Count) { "Evals: FAILED ($($bad.Count))"; exit 1 }
'Evals: PASSED'
exit 0
