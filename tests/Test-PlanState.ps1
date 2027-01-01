<#
.SYNOPSIS
    Test that workflow\Get-PlanState.ps1 reads where a plan stands and names the next command.

.DESCRIPTION
    Builds a bare origin and a clone in a scratch folder, then walks a plan through its life: no plan, open steps, an
    escalated step, finished steps, a review, a stale review, the Landing section of AGENTS.md and its prelude, valid or not, a push to the default
    branch, a release tag only the clone has, a tag, an upstream commit, an upstream commit read with and without -NoFetch, a second plan worktree, analysis worktrees, no plan, and uncommitted changes, then merged GitHub pull requests, one of them squash-merged with a head that merges the default branch into the plan's branch, as GitHub's Update branch does, which the clone never fetched and origin keeps only as refs/pull/<number>/head, with fixtures where origin lacks that ref, where one of two merged requests lacks it, and where -NoFetch leaves the head out, then the issues of a one-issue plan and a group plan, and an open issue on the Refs: line, then the follow-ups of a merged plan, filed or not, and with follow-ups: none, and whether the default branch takes changes only through pull requests, read through a stand-in for gh, with a gh that refuses GitHub's GraphQL API, as a Claude Code cloud session's does, and answers only the REST paths, then a published release and one gh api doesn't find, then a plan whose release another plan took, before and while its pull request is open, and whose version tag only the clone has or origin can't be asked about, and the version a pull request merged into the default branch names on its Release: line, in a body with CRLF line endings too, with origin's tag for that version, with tags without a v, and in a list gh api fails to read or that isn't JSON, which leave it unknown, and a version.json ahead of every tag, which names none, then Keep a Changelog headings, the changelog lines and the headings a section has twice, then the version tags merged into HEAD that the changelog has no section for, then the files that conflict with the default branch, before and while a pull request is open, then the decision records a plan adds whose number another plan's record took, before and while a pull request is open, with Get-DecisionRenumber called directly on a record numbered 0000, which it never renumbers, on a record in a folder the default branch lacks, which has no collision, on a branch Git can't find, and on a default branch whose copy of a record's folder Git can't read, which it answers unknown for, and on a record kept as a .md.jinja file whose number another plan's .md.jinja record took, which it names, then the plan an /address-feedback run leaves, which names its pull request on a Pull request: line, then a plan pushed through a session's push branch: the clone's plan.pushBranch setting, valid or not, the pull request found through that branch and through the branch the plan was pushed to, other plans' pull requests from it left out, and whether that branch is new, the plan's, landed, busy with another pull request, other work or unknown, then a new plan's empty Plan: commit on an earlier plan's pull request from that branch, merged with a merge commit or by squashing, and the plan's own pull request from it, merged with a merge commit, by squashing or by rebasing,
    then an outside plan, whose branch holds only empty Plan: and Re-plan step commits, done or not, reviewed or not,
    or another commit, and its pull request into the target, from the target's own branch or the person's fork, open,
    merged, closed, missing or unreadable. After each move it runs
    Get-PlanState.ps1, in a runspace of its own in this process that a check compares once with a pwsh of its own, and compares the key: value lines it prints with what the state should be. Prints PASS or FAIL
    per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-plan-state-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-PlanState.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-plan-state-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}

$script = Join-Path $repoRoot 'workflow/Get-PlanState.ps1'
# Runs Get-PlanState.ps1 in a runspace of its own in this process: no pwsh start per call, and none of this script's variables or functions.
function Invoke-PlanState([string]$Path, [switch]$NoFetch) {
    $ps = [powershell]::Create()
    try {
        $null = $ps.AddCommand($script).AddParameter('Path', $Path)
        if ($NoFetch) { $null = $ps.AddParameter('NoFetch') }
        @($ps.Invoke() | ForEach-Object { "$_" })
    }
    catch { Write-Host "runspace error: $_"; @() }
    finally { $ps.Dispose() }
}
function Get-State([string]$Path, [switch]$NoFetch) {
    $state = @{}
    foreach ($line in (Invoke-PlanState $Path -NoFetch:$NoFetch)) {
        if ("$line" -match '^([a-z-]+): (.*)$') { $state[$Matches[1]] = $Matches[2] }
    }
    $state
}
function Test-State([hashtable]$State, [hashtable]$Expected) {
    $mismatches = foreach ($key in $Expected.Keys) {
        if ("$($State[$key])" -ne "$($Expected[$key])") { "$key='$($State[$key])' expected '$($Expected[$key])'" }
    }
    [pscustomobject]@{ Ok = -not $mismatches; Detail = $mismatches -join '; ' }
}
function Write-Text([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n"))
}
function Add-Commit([string]$Dir, [string]$File, [string]$Message) {
    Push-Location $Dir
    try { Write-Text (Join-Path $Dir $File) "$File`n"; Invoke-Git add $File; Invoke-Git commit -q -m $Message }
    finally { Pop-Location }
}
function Get-Head([string]$Dir) {
    Push-Location $Dir
    try { (git rev-parse HEAD).Trim() }
    finally { Pop-Location }
}
# Writes a tree of one entry, which may name an object the repository lacks, and returns its id. git mktree reads the
# entry from standard input, which a PowerShell pipe ends with a carriage return on Windows, so it reads a file.
# The file has no line break, because Start-Process on Linux adds one after each line.
# A copy of New-MissingTree in tests/Test-TemplateUpdate.ps1; change both.
function New-MissingTree([string]$Repo, [string]$Entry) {
    $in = Join-Path ([IO.Path]::GetTempPath()) "mktree-in-$([guid]::NewGuid()).txt"
    $out = Join-Path ([IO.Path]::GetTempPath()) "mktree-out-$([guid]::NewGuid()).txt"
    try {
        [IO.File]::WriteAllText($in, $Entry)
        $p = Start-Process git -ArgumentList '-C', $Repo, 'mktree', '--missing' -RedirectStandardInput $in -RedirectStandardOutput $out -NoNewWindow -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "git mktree --missing failed with exit code $($p.ExitCode)." }
        (Get-Content -Raw -LiteralPath $out).Trim()
    }
    finally { Remove-Item -LiteralPath $in, $out -Force -ErrorAction SilentlyContinue }
}
function New-PlanText([string]$Step2, [string]$Reviewed = '', [string]$Issue = '#7') {
    $reviewedLine = if ($Reviewed) { "Reviewed: $Reviewed`n" } else { '' }
    $text = @'
# Plan: Demo plan

Issue: @@ISSUE@@
Release: v0.2.0
@@REVIEWED@@
## Steps

### [x] 1. Add a

- Done when: `exit 0`

### [@@STEP2@@] 2. Add b

- Done when: `exit 0`

## Review checklist

- Check the steps.
'@
    $text.Replace("@@REVIEWED@@`n", $reviewedLine).Replace('@@STEP2@@', $Step2).Replace('@@ISSUE@@', $Issue).Replace("`r`n", "`n") + "`n"
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null
$origin = Join-Path $Work 'origin.git'
$seed = Join-Path $Work 'seed'
$repo = Join-Path $Work 'repo'

Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $origin
    Invoke-Git clone -q $origin $seed
}
finally { Pop-Location }
Add-Commit $seed 'README.md' 'Add README'
Push-Location $seed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $origin $repo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $repo '.git/info/exclude'), "PLAN.md`n.claude/worktrees/`n")

$planFile = Join-Path $repo 'PLAN.md'

# 1. On the default branch with no plan.
$r = Test-State (Get-State $repo) @{ plan = '-'; refs = '-'; default = 'main'; branch = 'main'; host = 'other'; worktree = '-';ahead = '0'; behind = '0'; landed = 'yes'; dirty = 'no'; plans = '-'; analyses = '-'; conflicts = '-'; protected = 'unknown'; unfiled = '-' }
Check 'local: a clean default branch with no plan' $r.Ok $r.Detail
$state = Get-State $repo
Check 'next: no plan means nothing to do' ($state['next'] -like 'none *') "next='$($state['next'])' expected 'none *'"
$child = @(& pwsh -NoProfile -File $script -Path $repo -NoFetch 2>$null | ForEach-Object { "$_" })
$inProcess = @(Invoke-PlanState $repo -NoFetch)
Check 'runspace: Get-PlanState.ps1 prints the same lines in a runspace as in a pwsh of its own' (($child.Count -gt 0) -and (($child -join "`n") -eq ($inProcess -join "`n"))) "pwsh: $($child -join ' | ') runspace: $($inProcess -join ' | ')"

# 2. A plan branch with one finished step and one open step.
Push-Location $repo
try { Invoke-Git switch -q -c worktree-demo }
finally { Pop-Location }
Add-Commit $repo 'a.txt' 'Plan step 1: A'
Write-Text $planFile (New-PlanText ' ')
$r = Test-State (Get-State $repo) @{ plan = 'Demo plan'; issue = '#7'; feedback = '-'; release = 'v0.2.0'; steps = '1/2 open=1 escalated=- failed=-'; reviewed = '-'; ahead = '1'; landed = 'no'; dirty = 'no'; tag = 'absent' }
Check "local: reads the plan's header and steps" $r.Ok $r.Detail
$r = Test-State (Get-State $repo) @{ next = 'orchestrate-plan' }
Check 'next: an open step runs orchestrate-plan' $r.Ok $r.Detail
Write-Text $planFile ((New-PlanText ' ').Replace("Release: v0.2.0`n", "Release: v0.2.0`nRefs: #3 owner/other#90`n"))
$r = Test-State (Get-State $repo) @{ issue = '#7'; refs = '#3 owner/other#90'; release = 'v0.2.0'; next = 'orchestrate-plan' }
Check 'local: reads the plan''s Refs: line apart from its Issue: line' $r.Ok $r.Detail

# 3. An escalated step.
Write-Text $planFile (New-PlanText '?')
$r = Test-State (Get-State $repo) @{ steps = '1/2 open=0 escalated=2 failed=-'; next = 'replan-step 2' }
Check 'next: an escalated step is re-planned first' $r.Ok $r.Detail

# 4. All steps finished, no review yet.
Write-Text $planFile (New-PlanText 'x')
$r = Test-State (Get-State $repo) @{ steps = '2/2 open=0 escalated=- failed=-'; reviewed = '-'; next = 'review-plan-diff' }
Check 'next: finished steps without a review run review-plan-diff' $r.Ok $r.Detail

# 5. Reviewed at the current HEAD, with no AGENTS.md.
Write-Text $planFile (New-PlanText 'x' (Get-Head $repo))
$r = Test-State (Get-State $repo) @{ landing = 'integrate=pull-request release=none changelog=CHANGELOG.md pre-release=tracked draft=no follow-ups=issues follow-up-label=follow-up gate=none protect=none pr-format=none review-bots=ncode-review max-review-rounds=3 board=none planning=none prelude=none template-feedback=NCodeGroup/project-template merge=person' }
Check 'local: the default landing policy applies without AGENTS.md' $r.Ok $r.Detail
$r = Test-State (Get-State $repo) @{ reviewed = 'current'; pr = '-'; merge = '-'; next = 'ship-plan' }
Check 'next: a reviewed plan is shipped' $r.Ok $r.Detail

# 6. A commit after the review.
Add-Commit $repo 'b.txt' 'Plan step 2: B'
$r = Test-State (Get-State $repo) @{ reviewed = 'stale'; next = 'review-plan-diff' }
Check 'next: a commit after the review needs a new review' $r.Ok $r.Detail

# 6a. An outside plan, whose Target: line names another repository: its Reviewed: line names the plan's commit and the
# commit of the target's clone, the folder named after that repository beside the plan's checkout.
$targetPlan = Join-Path $Work 'target-plan'
$targetClone = Join-Path $Work 'target-clone'
Push-Location $Work
try { Invoke-Git clone -q $origin $targetPlan; Invoke-Git init -q -b main $targetClone }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $targetPlan '.git/info/exclude'), "PLAN.md`n")
Add-Commit $targetClone 'fix.txt' 'Plan step 1: Fix'
Push-Location $targetPlan
try { Invoke-Git switch -q -c worktree-target; Invoke-Git commit -q --allow-empty -m 'Plan: Demo plan' }
finally { Pop-Location }
$targetPlanFile = Join-Path $targetPlan 'PLAN.md'
$targetBoth = "$(Get-Head $targetPlan) $(Get-Head $targetClone)"
Write-Text $targetPlanFile (New-PlanText 'x' $targetBoth).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'current'; next = 'ship-plan' }
Check 'target: an outside plan prints its Target: line and reads current while both commits on its Reviewed: line match' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' (Get-Head $targetPlan)).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'stale'; next = 'review-plan-diff' }
Check 'target: an outside plan whose Reviewed: line names only the plan''s commit reads stale' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' $targetBoth)
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = '-'; reviewed = 'stale' }
Check 'target: a plan without a Target: line whose Reviewed: line names two commits reads stale' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' $targetBoth).Replace("Release: v0.2.0`n", "Target: octo-org/..`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'invalid'; reviewed = 'stale' }
Check 'target: a Target: line that is not a plain owner/repo prints invalid and reads stale' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' $targetBoth).Replace("Release: v0.2.0`n", "Target: octo-org/no-such-clone`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/no-such-clone'; reviewed = 'stale' }
Check 'target: an outside plan whose target has no clone beside the checkout reads stale' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' $targetBoth).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
Add-Commit $targetClone 'more.txt' 'Plan step 2: More'
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'stale'; next = 'review-plan-diff' }
Check 'target: an outside plan reads stale once the target''s clone moves' $r.Ok $r.Detail

# 6b. Reads that fail answer stale, and the plan's text is read as the state script says: a plan with CRLF line
# endings, a Target: line below the first ## heading and a target folder that is no clone's root.
$targetCurrent = "$(Get-Head $targetPlan) $(Get-Head $targetClone)"
$targetText = (New-PlanText 'x' $targetCurrent).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
[IO.File]::WriteAllText($targetPlanFile, $targetText.Replace("`n", "`r`n"))
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'current' }
Check 'target: an outside plan whose PLAN.md has CRLF line endings reads current' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' "$(Get-Head $targetPlan) $('0' * 40)").Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'stale' }
Check 'target: an outside plan whose Reviewed: line names a commit the clone lacks reads stale' $r.Ok $r.Detail
Write-Text $targetPlanFile (New-PlanText 'x' (Get-Head $targetPlan)).Replace("## Steps`n", "## Steps`nTarget: octo-org/target-clone`n")
$r = Test-State (Get-State $targetPlan -NoFetch) @{ target = '-'; reviewed = 'current' }
Check 'target: a Target: line below the first ## heading is not read' $r.Ok $r.Detail
# The target's folder is a plain folder inside another repository, whose HEAD Git would read without the root check.
$nested = Join-Path $Work 'nested'
$nestedPlan = Join-Path $nested 'plan'
New-Item -ItemType Directory -Force (Join-Path $nested 'folder-only') | Out-Null
Push-Location $nested
try { Invoke-Git init -q -b main; Invoke-Git clone -q $origin $nestedPlan }
finally { Pop-Location }
Add-Commit $nested 'outer.txt' 'Outer'
Write-Text (Join-Path $nestedPlan 'PLAN.md') (New-PlanText 'x' "$(Get-Head $nestedPlan) $(Get-Head $nested)").Replace("Release: v0.2.0`n", "Target: octo-org/folder-only`n")
$r = Test-State (Get-State $nestedPlan -NoFetch) @{ target = 'octo-org/folder-only'; reviewed = 'stale' }
Check 'target: an outside plan whose target folder is no clone''s root reads stale' $r.Ok $r.Detail
# 6c. The plan's folder is a linked worktree under .claude/worktrees/, as every plan's is: the clone is found beside the
# main checkout, from the common Git folder, not beside the worktree's own Git folder.
$targetWorktree = Join-Path $targetPlan '.claude/worktrees/issue-9'
Push-Location $targetPlan
try { Invoke-Git worktree add -q --no-track -b worktree-issue-9 .claude/worktrees/issue-9 HEAD }
finally { Pop-Location }
Write-Text (Join-Path $targetWorktree 'PLAN.md') (New-PlanText 'x' "$(Get-Head $targetWorktree) $(Get-Head $targetClone)").Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
$r = Test-State (Get-State $targetWorktree -NoFetch) @{ target = 'octo-org/target-clone'; reviewed = 'current' }
Check 'target: an outside plan in a worktree under .claude/worktrees finds its target''s clone beside the main checkout' $r.Ok $r.Detail

# 7. AGENTS.md with a Landing section, review at the new HEAD, then an empty commit.
Write-Text (Join-Path $repo 'AGENTS.md') @'
# Demo

## Landing

- integrate: direct
- release: tag+release
- changelog: docs/CHANGES.md
- draft: `yes`
- follow-ups: owner/backlog
- follow-up-label: tech debt
- gate: `./build/dod.ps1 -Fast -Affected`
- protect: hook
- pr-format: `AGENTS.md#Pull requests`
- review-bots: ncode-review[bot], coderabbitai
- max-review-rounds: `5`
- prelude: `nvs use 26`
'@
Push-Location $repo
try { Invoke-Git add AGENTS.md; Invoke-Git commit -q -m 'Add AGENTS.md' }
finally { Pop-Location }
Write-Text $planFile (New-PlanText 'x' (Get-Head $repo))
Push-Location $repo
try { Invoke-Git commit -q --allow-empty -m 'Re-plan step 2: B' }
finally { Pop-Location }
$r = Test-State (Get-State $repo) @{ landing = 'integrate=direct release=tag+release changelog=docs/CHANGES.md pre-release=tracked draft=yes follow-ups=owner/backlog follow-up-label="tech debt" gate="./build/dod.ps1 -Fast -Affected" protect=hook pr-format="AGENTS.md#Pull requests" review-bots=ncode-review,coderabbitai max-review-rounds=5 board=none planning=none prelude="nvs use 26" template-feedback=NCodeGroup/project-template merge=person' }
Check 'local: reads the Landing section of AGENTS.md' $r.Ok $r.Detail
$agentsText = [IO.File]::ReadAllText((Join-Path $repo 'AGENTS.md'))
Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- review-bots: ncode-review[bot], coderabbitai', '- review-bots: none').Replace('- max-review-rounds: `5`', '- max-review-rounds: many')
$r = Test-State (Get-State $repo -NoFetch) @{ landing = 'integrate=direct release=tag+release changelog=docs/CHANGES.md pre-release=tracked draft=yes follow-ups=owner/backlog follow-up-label="tech debt" gate="./build/dod.ps1 -Fast -Affected" protect=hook pr-format="AGENTS.md#Pull requests" review-bots=none max-review-rounds=3 board=none planning=none prelude="nvs use 26" template-feedback=NCodeGroup/project-template merge=person' }
Check 'local: review-bots none names no bot, and a max-review-rounds that is not a whole number reads as 3' $r.Ok $r.Detail
$landingBase = 'integrate=direct release=tag+release changelog=docs/CHANGES.md pre-release=tracked draft=yes follow-ups=owner/backlog follow-up-label="tech debt" gate="./build/dod.ps1 -Fast -Affected" protect=hook pr-format="AGENTS.md#Pull requests"'
$cases = @(
    @{ Bots = '- review-bots:'; Rounds = '0'; Want = 'review-bots=ncode-review max-review-rounds=3' }
    @{ Bots = '- review-bots: ,'; Rounds = '1'; Want = 'review-bots=none max-review-rounds=1' }
    @{ Bots = '- review-bots: [bot]'; Rounds = '999'; Want = 'review-bots=none max-review-rounds=999' }
    @{ Bots = '- review-bots: ncode-review'; Rounds = '1000'; Want = 'review-bots=ncode-review max-review-rounds=3' }
    @{ Bots = '- review-bots: ncode-review'; Rounds = '2.5'; Want = 'review-bots=ncode-review max-review-rounds=3' }
)
$m = @(foreach ($case in $cases) {
        Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- review-bots: ncode-review[bot], coderabbitai', $case.Bots).Replace('- max-review-rounds: `5`', "- max-review-rounds: $($case.Rounds)")
        $r = Test-State (Get-State $repo -NoFetch) @{ landing = "$landingBase $($case.Want) board=none planning=none prelude=`"nvs use 26`" template-feedback=NCodeGroup/project-template merge=person" }
        if (-not $r.Ok) { "'$($case.Bots)' and max-review-rounds $($case.Rounds): $($r.Detail)" }
    })
Check 'local: an empty review-bots keeps the default, one with no login is none, and max-review-rounds takes 1 to 999, else 3' (-not $m) ($m -join '; ')
$boards = [ordered]@{ 'NCodeGroup/7' = 'NCodeGroup/7'; '`octo-org/12`' = 'octo-org/12'; 'none' = 'none'; 'https://github.com/orgs/NCodeGroup/projects/7' = 'invalid'; 'NCodeGroup/0' = 'invalid'; 'NCodeGroup' = 'invalid'; 'NCodeGroup/7/8' = 'invalid'; "NCodeGroup/7`u{0663}" = 'invalid'; "`u{212A}anban-org/7" = 'invalid'; ('a' * 39 + '/7') = ('a' * 39 + '/7'); ('a' * 40 + '/7') = 'invalid'; 'NCodeGroup/9999999999' = 'NCodeGroup/9999999999'; 'NCodeGroup/10000000000' = 'invalid' }
$m = @(foreach ($value in $boards.Keys) {
        Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- prelude: `nvs use 26`', "- board: $value`n- prelude: ``nvs use 26``")
        $landing = (Get-State $repo -NoFetch)['landing']
        if (-not $landing.Contains(" max-review-rounds=5 board=$($boards[$value]) planning=none prelude=")) { "board ${value}: landing='$landing'" }
    })
Check 'local: the Landing section''s board is none or <owner>/<number>, with an owner of at most 39 characters and a number of at most 10 digits, and any other value prints as invalid' (-not $m) ($m -join '; ')
$plannings = [ordered]@{ 'NCodeGroup/planning' = 'NCodeGroup/planning'; '`octo-org/plans.private_1`' = 'octo-org/plans.private_1'; 'none' = 'none'; 'https://github.com/NCodeGroup/planning' = 'invalid'; 'NCodeGroup' = 'invalid'; 'NCodeGroup/planning/docs' = 'invalid'; 'NCodeGroup/planning#7' = 'invalid'; '-x/planning' = 'invalid'; 'NCodeGroup/.github' = 'NCodeGroup/.github'; 'NCodeGroup/.' = 'invalid'; 'NCodeGroup/..' = 'invalid'; 'NCodeGroup/-planning' = 'invalid'; "`u{212A}anban-org/planning" = 'invalid'; "NCodeGroup/plan`u{0663}" = 'invalid'; ('a' * 39 + '/planning') = ('a' * 39 + '/planning'); ('a' * 40 + '/planning') = 'invalid'; ('NCodeGroup/' + 'a' * 100) = ('NCodeGroup/' + 'a' * 100); ('NCodeGroup/' + 'a' * 101) = 'invalid'; 'NCodeGroup/_plans' = 'NCodeGroup/_plans' }
$m = @(foreach ($value in $plannings.Keys) {
        Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- prelude: `nvs use 26`', "- planning: $value`n- prelude: ``nvs use 26``")
        $landing = (Get-State $repo -NoFetch)['landing']
        if (-not $landing.Contains(" board=none planning=$($plannings[$value]) prelude=")) { "planning ${value}: landing='$landing'" }
    })
Check 'local: the Landing section''s planning is none or a plain <owner/repo>, none when the line is missing, and any other value prints as invalid' (-not $m) ($m -join '; ')
$templateFeedbacks = [ordered]@{ 'NCodeGroup/project-template' = 'NCodeGroup/project-template'; '`octo-org/template`' = 'octo-org/template'; 'none' = 'none'; 'https://github.com/NCodeGroup/project-template' = 'invalid'; 'NCodeGroup' = 'invalid'; 'NCodeGroup/project-template/issues' = 'invalid'; 'NCodeGroup/..' = 'invalid' }
$m = @(foreach ($value in $templateFeedbacks.Keys) {
        Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- prelude: `nvs use 26`', "- prelude: ``nvs use 26```n- template-feedback: $value")
        $landing = (Get-State $repo -NoFetch)['landing']
        if (-not $landing.Contains(" prelude=`"nvs use 26`" template-feedback=$($templateFeedbacks[$value]) merge=")) { "template-feedback ${value}: landing='$landing'" }
    })
Check 'local: the Landing section''s template-feedback is NCodeGroup/project-template when the line is missing, none or a plain <owner/repo>, and any other value prints as invalid' (-not $m) ($m -join '; ')
$merges = @(@('person', 'person'), @('auto', 'auto'), @('`auto`', 'auto'), @('Auto', 'invalid'), @('yes', 'invalid'), @('"auto"', 'auto'), @('auto"', 'invalid'), @("person`n- merge: auto", 'auto'))
$m = @(foreach ($pair in $merges) {
        $value = $pair[0]
        Write-Text (Join-Path $repo 'AGENTS.md') $agentsText.Replace('- prelude: `nvs use 26`', "- prelude: ``nvs use 26```n- merge: $value")
        $landing = (Get-State $repo -NoFetch)['landing']
        if (-not $landing.EndsWith(" merge=$($pair[1])")) { "merge ${value}: landing='$landing'" }
    })
Write-Text (Join-Path $repo 'AGENTS.md') $agentsText
Check 'local: the Landing section''s merge is person or auto, person when the line is missing, the last line when there are two, and any other value prints as invalid' (-not $m) ($m -join '; ')
$r = Test-State (Get-State $repo) @{ protected = 'hook-off' }
Check 'protected: protect hook without the hook enabled, on another host, is hook-off, never unknown' $r.Ok $r.Detail
# A clone with no origin has no default branch: under protect: hook with the hook off, protected is still hook-off.
$noOrigin = Join-Path $Work 'no-origin'
Push-Location $Work
try { Invoke-Git init -q -b main $noOrigin }
finally { Pop-Location }
Add-Commit $noOrigin 'README.md' 'Add README'
Write-Text (Join-Path $noOrigin 'AGENTS.md') "# Sample`n`n## Landing`n`n- protect: hook`n"
$r = Test-State (Get-State $noOrigin -NoFetch) @{ host = 'none'; default = '-'; protected = 'hook-off' }
Check 'protected: protect hook without the hook enabled and without a default branch is hook-off, never -' $r.Ok $r.Detail
$r = Test-State (Get-State $repo) @{ reviewed = 'current'; next = 'ship-plan' }
Check 'next: an empty commit after the review keeps it current' $r.Ok $r.Detail

# 7b. A prelude that names a script in the repository, and preludes that aren't one command the workflow can dot-source.
$agentsFile = Join-Path $repo 'AGENTS.md'
$agentsText = [IO.File]::ReadAllText($agentsFile)
New-Item -ItemType Directory -Force (Join-Path $repo 'build') | Out-Null
Write-Text (Join-Path $repo 'build/env.ps1') "`$env:Path = `"`$PWD/tools;`$env:Path`"`n"
New-Item -ItemType Directory -Force (Join-Path $repo 'build/folder.ps1') | Out-Null
$preludes = [ordered]@{
    '`./build/env.ps1`'             = './build/env.ps1'
    '.\build\env.ps1'               = '.\build\env.ps1'
    '`./build/env.ps1 -Node 26`'    = '"./build/env.ps1 -Node 26"'
    '`./build/missing.ps1`'         = 'invalid'
    'build/env.ps1'                 = 'invalid'
    '`./../outside.ps1`'            = 'invalid'
    '`.\..\outside.ps1`'            = 'invalid'
    '`./build/folder.ps1`'          = 'invalid'
    "``$repo/build/env.ps1``"       = 'invalid'
    '`/opt/env.ps1`'                = 'invalid'
    '`. ./build/env.ps1`'           = 'invalid'
    '`& ./build/env.ps1`'           = 'invalid'
    '`& nvs use 26`'                = 'invalid'
    '`./build/env.ps1 # sets PATH`' = 'invalid'
    '`nvs use 26 || npm -v`'        = 'invalid'
    '`nvs use 26; npm -v`'          = 'invalid'
    '`nvs use 26 | Out-Null`'       = 'invalid'
    '`nvs use 26 && npm -v`'        = 'invalid'
    '`$env:Path = "C:\node;$env:Path"`' = 'invalid'
    '`nvs use "26`'                 = 'invalid'
}
foreach ($value in $preludes.Keys) {
    Write-Text $agentsFile $agentsText.Replace('- prelude: `nvs use 26`', "- prelude: $value")
    $landing = (Get-State $repo -NoFetch)['landing']
    $expected = "prelude=$($preludes[$value]) template-feedback=NCodeGroup/project-template merge=person"
    Check "local: the Landing section's prelude $value prints as $expected" ($landing.EndsWith(" $expected")) "landing='$landing'"
}
Write-Text $agentsFile ($agentsText -replace '(?m)^- prelude:[^\r\n]*(\r?\n)?', '')
$landing = (Get-State $repo -NoFetch)['landing']
Check 'local: a Landing section without a prelude line prints prelude=none' ($landing.EndsWith(' prelude=none template-feedback=NCodeGroup/project-template merge=person') -and $landing.StartsWith('integrate=direct ')) "landing='$landing'"
Write-Text $agentsFile $agentsText
Remove-Item -LiteralPath (Join-Path $repo 'build') -Recurse -Force

# 8. Pushed to the default branch.
Push-Location $repo
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
$r = Test-State (Get-State $repo) @{ landed = 'yes'; ahead = '0'; conflicts = '-'; 'decision-renumber' = '-'; tag = 'absent' }
Check 'local: work pushed to the default branch is landed' $r.Ok $r.Detail
$r = Test-State (Get-State $repo) @{ next = 'ship-plan' }
Check 'next: a landed plan without its tag is shipped again' $r.Ok $r.Detail
# A plan without a Release: line, which changes nothing a release ships, needs no tag once it has landed (#439).
$landedPlanText = [IO.File]::ReadAllText($planFile)
Write-Text $planFile $landedPlanText.Replace("Release: v0.2.0`n", '')
$r = Test-State (Get-State $repo -NoFetch) @{ release = '-'; tag = '-'; renumber = '-'; published = '-'; landed = 'yes'; next = 'finish-plan' }
Check 'next: a landed plan without a Release: line needs no tag and is finished (#439)' $r.Ok $r.Detail
Write-Text $planFile $landedPlanText

# 8b. A release tag only the clone has, such as one a failed push left.
Push-Location $repo
try { Invoke-Git tag -a v0.2.0 -m v0.2.0 }
finally { Pop-Location }
$r = Test-State (Get-State $repo) @{ tag = 'local'; published = '-'; next = 'ship-plan' }
Check 'tag: a landed plan whose tag only the clone has is local and shipped again' $r.Ok $r.Detail
Push-Location $repo
try { Invoke-Git tag -d v0.2.0 | Out-Null }
finally { Pop-Location }

# 9. Tagged and pushed.
Push-Location $repo
try { Invoke-Git tag -a v0.2.0 -m v0.2.0; Invoke-Git push -q origin v0.2.0 }
finally { Pop-Location }
$r = Test-State (Get-State $repo) @{ tag = 'present'; published = 'unknown'; 'issue-state' = 'unknown'; unfiled = '0'; next = 'finish-plan' }
Check 'next: a landed, tagged plan is finished' $r.Ok $r.Detail

# 10. A commit upstream on the default branch.
Push-Location $seed
try { Invoke-Git pull -q }
finally { Pop-Location }
Add-Commit $seed 'c.txt' 'Add c'
Push-Location $seed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
$r = Test-State (Get-State $repo) @{ behind = '1'; landed = 'yes' }
Check 'local: commits on the default branch upstream count as behind' $r.Ok $r.Detail

# 10b. A commit upstream after the last fetch.
Add-Commit $seed 'd.txt' 'Add d'
Push-Location $seed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
$r = Test-State (Get-State $repo -NoFetch) @{ behind = '1' }
Check 'local: -NoFetch leaves out commits pushed after the last fetch' $r.Ok $r.Detail
$r = Test-State (Get-State $repo) @{ behind = '2'; landed = 'yes' }
Check 'local: without -NoFetch, the fetch counts them as behind' $r.Ok $r.Detail

# 11. Another plan worktree.
Push-Location $repo
try { Invoke-Git worktree add -q .claude/worktrees/other -b worktree-other }
finally { Pop-Location }
$other = Join-Path $repo '.claude/worktrees/other'
Write-Text (Join-Path $other 'PLAN.md') @'
# Plan: Other plan

## Steps

### [ ] 1. X

- Done when: `exit 0`
'@
$r = Test-State (Get-State $repo) @{ plans = 'other=Other plan' }
Check 'local: lists the other plan worktrees' $r.Ok $r.Detail
$r = Test-State (Get-State $other) @{ worktree = 'other'; branch = 'worktree-other'; plan = 'Other plan' }
Check 'local: names the worktree it runs in' $r.Ok $r.Detail

# 11b. Analysis worktrees.
[IO.File]::AppendAllText((Join-Path $repo '.git/info/exclude'), "ANALYSIS.md`n")
Push-Location $repo
try {
    Invoke-Git worktree add -q --no-track -b worktree-study .claude/worktrees/study origin/main
    Invoke-Git worktree add -q --no-track -b worktree-pick-db .claude/worktrees/pick-db origin/main
}
finally { Pop-Location }
$study = Join-Path $repo '.claude/worktrees/study'
$pickDb = Join-Path $repo '.claude/worktrees/pick-db'
Write-Text (Join-Path $study 'ANALYSIS.md') "# Analysis: Study of the parser`n"
Add-Commit $pickDb 'docs.md' 'Record decision: Use SQLite'
$r = Test-State (Get-State $repo) @{ plans = 'other=Other plan'; analyses = 'pick-db=Use SQLite; study=Study of the parser' }
Check 'local: lists the analysis worktrees' $r.Ok $r.Detail
$r = Test-State (Get-State $study) @{ worktree = 'study'; plan = '-'; landed = 'yes'; next = 'none no plan in this folder; open plans: other; open analyses: pick-db'; analyses = 'pick-db=Use SQLite' }
Check 'local: an analysis worktree names itself and lists the other analyses' $r.Ok $r.Detail
$r = Test-State (Get-State $pickDb) @{ plan = '-'; landed = 'no'; analyses = 'study=Study of the parser'; next = 'none no plan in this folder; open plans: other; open analyses: study' }
Check 'next: a worktree without a plan names the open plans and analyses' $r.Ok $r.Detail
# A plan worktree made from the default branch waits for its plan: with no commit of its own, nothing landed from it.
Push-Location $repo
try { Invoke-Git worktree add -q --no-track -b worktree-fresh .claude/worktrees/fresh origin/main }
finally { Pop-Location }
$r = Test-State (Get-State (Join-Path $repo '.claude/worktrees/fresh')) @{ plan = '-'; ahead = '0'; landed = 'yes'; next = 'none no plan in this folder; open plans: other; open analyses: pick-db, study' }
Check 'next: a new plan worktree with no commit of its own waits for its plan, never finish-plan' $r.Ok $r.Detail
# With no reflog for the branch, the state script can't tell whether it moved: only a merged pull request finishes it.
$freshLog = (git -C (Join-Path $repo '.claude/worktrees/fresh') rev-parse --path-format=absolute --git-path logs/refs/heads/worktree-fresh | Out-String).Trim()
Remove-Item -LiteralPath $freshLog
$r = Test-State (Get-State (Join-Path $repo '.claude/worktrees/fresh')) @{ plan = '-'; landed = 'yes'; next = 'none no plan in this folder; open plans: other; open analyses: pick-db, study' }
Check 'next: a branch with no reflog and no merged pull request names no finish-plan' $r.Ok $r.Detail
# A PLAN.md without its "# Plan:" title line reads as no plan, and next says how to fix it.
$untitled = Join-Path $repo '.claude/worktrees/fresh/PLAN.md'
Write-Text $untitled "# Some title`n`n## Steps`n`n### [ ] 1. Do it`n- Files: none`n- Done when: ``exit 0```n"
$r = Test-State (Get-State (Join-Path $repo '.claude/worktrees/fresh')) @{ plan = '-'; next = 'none PLAN.md has no "# Plan: <title>" line: make it the first line' }
Check 'next: a PLAN.md without a "# Plan:" title line reads as no plan and says to write that line' $r.Ok $r.Detail
Remove-Item -LiteralPath $untitled
Push-Location $repo
try { Invoke-Git worktree remove --force .claude/worktrees/fresh; Invoke-Git branch -q -D worktree-fresh }
finally { Pop-Location }
Push-Location $repo
try {
    Invoke-Git worktree add -q --no-track -b worktree-notes .claude/worktrees/notes origin/main
    Invoke-Git worktree add -q --no-track -b worktree-bare .claude/worktrees/bare origin/main
}
finally { Pop-Location }
Write-Text (Join-Path $repo '.claude/worktrees/notes/ANALYSIS.md') "Notes without a heading`n"
$r = Test-State (Get-State $repo) @{ analyses = 'notes=-; pick-db=Use SQLite; study=Study of the parser' }
Check 'local: a headingless analysis prints - as its title, and a bare worktree is not an analysis' $r.Ok $r.Detail
Write-Text (Join-Path $pickDb 'PLAN.md') "# Plan: Pick a database`n"
$r = Test-State (Get-State $repo) @{ plans = 'other=Other plan; pick-db=Pick a database'; analyses = 'notes=-; study=Study of the parser' }
Check 'local: a worktree with a plan and a decision commit is listed only as a plan' $r.Ok $r.Detail
Push-Location $repo
try {
    Invoke-Git worktree remove --force .claude/worktrees/study
    Invoke-Git worktree remove --force .claude/worktrees/pick-db
    Invoke-Git worktree remove --force .claude/worktrees/notes
    Invoke-Git worktree remove --force .claude/worktrees/bare
    Invoke-Git branch -q -D worktree-study worktree-pick-db worktree-notes worktree-bare
}
finally { Pop-Location }

# 12. No plan on a landed branch.
Remove-Item -LiteralPath $planFile -Force
$r = Test-State (Get-State $repo) @{ plan = '-'; next = 'finish-plan' }
Check 'next: a landed branch without a plan is finished' $r.Ok $r.Detail

# 13. Uncommitted changes.
Write-Text (Join-Path $repo 'scratch.txt') "scratch`n"
$state = Get-State $repo
Check 'next: uncommitted changes stop everything' (($state['dirty'] -eq 'yes') -and ($state['next'] -like 'none *')) "dirty='$($state['dirty'])' next='$($state['next'])' expected dirty 'yes' and next 'none *'"
# An untracked file the plan names on its Planner files line, which a step commits unchanged, is no uncommitted change.
Write-Text $planFile ((New-PlanText ' ').Replace("## Steps`n", "- Planner files: ``scratch.txt```n`n## Steps`n"))
$state = Get-State $repo
Check 'dirty: an untracked file the plan''s Planner files line names is no uncommitted change' ($state['dirty'] -eq 'no') "dirty='$($state['dirty'])'"
Remove-Item -LiteralPath $planFile -Force

# A stand-in for gh. It refuses pr, issue and release as a Claude Code cloud session's proxy does, and answers the REST paths the state script calls.
$bin = Join-Path $Work 'bin'
New-Item -ItemType Directory -Force $bin | Out-Null
Write-Text (Join-Path $bin 'gh.ps1') @'
if ($args[0] -in 'pr', 'issue', 'release' -or ($args[0] -eq 'api' -and $args[1] -eq 'graphql')) { [Console]::Error.WriteLine('HTTP 403: GitHub GraphQL is not available from Claude Code sessions'); exit 1 }
if ($args[0] -eq 'api') {
    $file = Join-Path $PSScriptRoot 'api.json'
    if (-not (Test-Path $file)) { exit 1 }
    $responses = [IO.File]::ReadAllText($file) | ConvertFrom-Json
    $path = @($args[1..($args.Count - 1)] | Where-Object { -not "$_".StartsWith('-') })[0]
    if ($path -match '^repos/[^/]+/[^/]+/pulls\?state=closed&base=') {
        [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'merged-path.txt'), $path)
        if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'merged.json'))) { exit 1 }
        [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'merged.json')); exit 0
    }
    if ($path -match '^repos/[^/]+/[^/]+/pulls\?') {
        [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'pulls-path.txt'), $path)
        if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'pr.json'))) { exit 1 }
        [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'pr.json')); exit 0
    }
    if ($path -match '^repos/[^/]+/[^/]+/issues/(\d+)$') {
        $number = $Matches[1]
        . (Join-Path $PSScriptRoot 'StandInLog.ps1')
        Add-StandInLog (Join-Path $PSScriptRoot 'issue-paths.txt') $path
        $file = Join-Path $PSScriptRoot 'issues.json'
        if (-not (Test-Path $file)) { exit 1 }
        $issues = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        $property = $issues.PSObject.Properties[$number]
        if (-not $property) { exit 1 }
        ConvertTo-Json @{ state = "$($property.Value)".ToLowerInvariant() }
        exit 0
    }
    $include = $args -contains '--include'
    $property = $responses.PSObject.Properties["$path"]
    # A missing entry is not found (404); fail:<code> answers with that status, such as 502, and fail:none gets no response
    # at all; raw:<text> answers 200 with <text> as the body, such as a body that isn't JSON. With --include, the answer
    # starts with the status line and a header, as the CLIs' does.
    $status = 200; $body = $null
    if (-not $property) { $status = 404; $body = '{"message":"Not Found"}' }
    elseif ($property.Value -is [string] -and $property.Value -eq 'fail:none') { exit 1 }
    elseif ($property.Value -is [string] -and $property.Value.StartsWith('fail:')) { $status = [int]$property.Value.Substring(5); $body = '{"message":"Error"}' }
    elseif ($property.Value -is [string] -and $property.Value.StartsWith('deny:')) { $status = 403; $body = ConvertTo-Json -Compress -InputObject @{ message = $property.Value.Substring(5) } }
    elseif ($property.Value -is [string] -and $property.Value.StartsWith('raw:')) { $body = $property.Value.Substring(4) }
    else { $body = ConvertTo-Json -InputObject $property.Value -Depth 5 }
    if ($include) { "HTTP/2.0 $status Status"; 'Content-Type: application/json'; '' }
    $body
    if ($status -ne 200) { exit 1 }
    exit 0
}
exit 1
'@
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'StandInLog.ps1') -Destination (Join-Path $bin 'StandInLog.ps1')
function Set-MergedRequest([string]$Merge, [string]$Head, [string]$Newer = '', [string]$Base = 'main', [int]$Number = 6, [string]$NewerHead = $Head, [switch]$Draft) {
    $item = @{ number = $Number; state = 'closed'; merged_at = '2026-01-01T00:00:00Z'; merge_commit_sha = $Merge; head = @{ sha = $Head; ref = 'worktree-merged' }; base = @{ ref = $Base } }
    $items = @($item)
    if ($Newer) {
        $newerItem = @{ number = 8; draft = [bool]$Draft; state = $Newer.ToLowerInvariant(); merged_at = $null; merge_commit_sha = $null; head = @{ sha = $NewerHead; ref = 'worktree-merged' }; base = @{ ref = 'main' } }
        $items = @($newerItem, $item)
    }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject $items -Depth 3)
}
function Set-IssueStates([hashtable]$States) { Write-Text (Join-Path $bin 'issues.json') (ConvertTo-Json -InputObject $States) }
function Set-HostApi([hashtable]$Responses) { Write-Text (Join-Path $bin 'api.json') (ConvertTo-Json -InputObject $Responses -Depth 5) }
function New-MergedClone([string]$Dir) {
    New-Item -ItemType Directory -Force $Dir | Out-Null
    $repoDir = Join-Path $Dir 'repo'
    Push-Location $Dir
    try {
        Invoke-Git init -q --bare -b main (Join-Path $Dir 'origin.git')
        Invoke-Git clone -q (Join-Path $Dir 'origin.git') $repoDir
    }
    finally { Pop-Location }
    [IO.File]::AppendAllText((Join-Path $repoDir '.git/info/exclude'), "PLAN.md`n")
    Add-Commit $repoDir 'README.md' 'Add README'
    Push-Location $repoDir
    try {
        Invoke-Git push -q origin HEAD:refs/heads/main
        Invoke-Git switch -q -c worktree-merged
    }
    finally { Pop-Location }
    Add-Commit $repoDir 'e.txt' 'Plan step 1: E'
    $head = Get-Head $repoDir
    Push-Location $repoDir
    try {
        $squash = (Invoke-Git commit-tree 'HEAD^{tree}' -p origin/main -m 'E (squashed)' | Out-String).Trim()
        Invoke-Git push -q origin "${squash}:refs/heads/main"
        $twin = (Invoke-Git commit-tree 'HEAD^{tree}' -m 'E (rebased)' | Out-String).Trim()
    }
    finally { Pop-Location }
    [pscustomobject]@{ Repo = $repoDir; Head = $head; Squash = $squash; Twin = $twin }
}

# A merged clone whose pull request #6 was brought up to date with the default branch, as GitHub's Update branch does,
# then squash-merged: origin keeps its head only as refs/pull/6/head, which no fetch of origin's branches brings in.
function New-UpdateBranchClone([string]$Dir) {
    $clone = New-MergedClone $Dir
    $other = Join-Path $Dir 'other'
    Push-Location $clone.Repo
    try { Invoke-Git push -q origin HEAD:refs/heads/worktree-merged }
    finally { Pop-Location }
    Invoke-Git clone -q (Join-Path $Dir 'origin.git') $other
    Push-Location $other
    try { Invoke-Git switch -q -C main "$($clone.Squash)^" }
    finally { Pop-Location }
    Add-Commit $other 'm.txt' 'Main moves on'
    Push-Location $other
    try {
        $main = (git rev-parse HEAD).Trim()
        Invoke-Git switch -q -c update origin/worktree-merged
        Invoke-Git merge -q --no-ff -m "Merge branch 'main' into worktree-merged" $main
        $update = (git rev-parse HEAD).Trim()
        $squash = (Invoke-Git commit-tree "${update}^{tree}" -p $main -m 'E (#6)' | Out-String).Trim()
        Invoke-Git push -q -f origin "${squash}:refs/heads/main" "${update}:refs/pull/6/head" ':refs/heads/worktree-merged'
    }
    finally { Pop-Location }
    [pscustomobject]@{ Repo = $clone.Repo; Update = $update; Squash = $squash }
}

$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    # 14. A squash-merged pull request on a GitHub origin.
    $sq = New-MergedClone (Join-Path $Work 'squash/github.com')
    Set-HostApi @{}

    Set-MergedRequest $sq.Squash $sq.Head
    $r = Test-State (Get-State $sq.Repo) @{ host = 'github'; pr = '6 MERGED'; merge = $sq.Squash; ahead = '1'; landed = 'yes'; next = 'finish-plan' }
    Check 'local: a squash-merged pull request that holds HEAD is landed' $r.Ok $r.Detail
    $mergedLog = (git -C $sq.Repo rev-parse --path-format=absolute --git-path logs/refs/heads/worktree-merged | Out-String).Trim()
    Move-Item -LiteralPath $mergedLog -Destination "$mergedLog.saved"
    $r = Test-State (Get-State $sq.Repo) @{ pr = '6 MERGED'; landed = 'yes'; next = 'finish-plan' }
    Check 'next: a branch with no reflog whose pull request merged names finish-plan' $r.Ok $r.Detail
    Move-Item -LiteralPath "$mergedLog.saved" -Destination $mergedLog

    Set-MergedRequest $sq.Squash $sq.Twin
    $r = Test-State (Get-State $sq.Repo) @{ landed = 'yes' }
    Check 'local: a merged head with the same tree as HEAD is landed' $r.Ok $r.Detail

    Set-MergedRequest $sq.Twin $sq.Head
    $r = Test-State (Get-State $sq.Repo) @{ landed = 'no' }
    Check 'local: a merge commit missing from the default branch is not landed' $r.Ok $r.Detail

    Set-MergedRequest $sq.Squash $sq.Head -Newer 'OPEN'
    $r = Test-State (Get-State $sq.Repo) @{ pr = '6 MERGED'; merge = $sq.Squash; landed = 'yes' }
    Check 'local: an older merged pull request that holds HEAD is landed under a newer open one' $r.Ok $r.Detail

    Set-MergedRequest $sq.Squash $sq.Head
    Add-Commit $sq.Repo 'f.txt' 'Plan step 2: F'
    Write-Text (Join-Path $sq.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $sq.Repo))
    $state = Get-State $sq.Repo
    Check 'next: commits after a merged pull request go to ship-plan' (($state['landed'] -eq 'no') -and ($state['next'] -ceq 'ship-plan')) "landed='$($state['landed'])' next='$($state['next'])' expected landed 'no' and next 'ship-plan'"

    Set-MergedRequest $sq.Squash $sq.Head -Newer 'OPEN' -NewerHead (Get-Head $sq.Repo)
    $r = Test-State (Get-State $sq.Repo) @{ pr = '8 OPEN'; landed = 'no'; next = 'wait pull request #8 is open: run ship-plan again once it merges' }
    Check 'next: a newer open pull request is waited for when no merged one holds HEAD' $r.Ok $r.Detail

    Set-MergedRequest $sq.Squash $sq.Head -Newer 'OPEN' -NewerHead (Get-Head $sq.Repo) -Draft
    $r = Test-State (Get-State $sq.Repo) @{ pr = '8 OPEN'; landed = 'no'; next = 'wait pull request #8 is an open draft: run ship-plan, which asks for its review and watches it, and again once it merges' }
    Check 'next: an open draft is waited for by a run of ship-plan, which asks for its review and watches it' $r.Ok $r.Detail

    Set-MergedRequest $sq.Squash $sq.Head -Base 'release'
    $r = Test-State (Get-State $sq.Repo) @{ landed = 'no'; next = 'none pull request #6 merged into release, not main: this branch lands once release reaches main; run ship-plan again then' }
    Check 'next: a pull request merged into another branch waits for that branch' $r.Ok $r.Detail

    Write-Text (Join-Path $sq.Repo 'AGENTS.md') "# Demo`n`n## Landing`n`n- integrate: direct`n"
    Push-Location $sq.Repo
    try { Invoke-Git add AGENTS.md; Invoke-Git commit -q -m 'Add AGENTS.md' }
    finally { Pop-Location }
    Write-Text (Join-Path $sq.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $sq.Repo))
    Set-MergedRequest $sq.Squash $sq.Head
    $r = Test-State (Get-State $sq.Repo) @{ landed = 'no'; next = 'ship-plan' }
    Check 'next: with integrate direct, a merged pull request without HEAD leaves the branch to ship-plan' $r.Ok $r.Detail

    # 14b. A squash-merged pull request whose head merges the default branch into the plan's branch, as GitHub's Update
    # branch does: no fetch of origin's branches brings that head in, and once GitHub deletes the branch, origin keeps
    # it only as refs/pull/<number>/head. Each case gets a fresh fixture, since a fetched head stays in the clone.
    $missingHead = '0' * 39 + '1'
    $ub = New-UpdateBranchClone (Join-Path $Work 'update-branch/github.com')
    Push-Location $ub.Repo
    try { Invoke-Git fetch -q origin }
    finally { Pop-Location }
    Set-MergedRequest $ub.Squash $ub.Update
    $r = Test-State (Get-State $ub.Repo -NoFetch) @{ pr = '6 MERGED'; landed = 'no' }
    & git -C $ub.Repo cat-file -e "$($ub.Update)^{commit}" 2>$null
    Check 'local: -NoFetch fetches no merged head the clone lacks, so the request reads as not landed' ($r.Ok -and $LASTEXITCODE -ne 0) "$($r.Detail); head in clone: $($LASTEXITCODE -eq 0)"
    $r = Test-State (Get-State $ub.Repo) @{ pr = '6 MERGED'; merge = $ub.Squash; landed = 'yes'; next = 'finish-plan' }
    Check 'local: a squash-merged pull request whose head merges the default branch, a commit the clone never fetched, is landed' $r.Ok $r.Detail
    Set-MergedRequest $ub.Squash $missingHead
    $r = Test-State (Get-State $ub.Repo) @{ pr = '6 MERGED'; landed = 'no' }
    Check 'local: a merged head that refs/pull/<number>/head does not hold stays missing and is not landed' $r.Ok $r.Detail

    $ubGone = New-UpdateBranchClone (Join-Path $Work 'update-branch-gone/github.com')
    Set-MergedRequest $ubGone.Squash $missingHead -Number 5
    $r = Test-State (Get-State $ubGone.Repo) @{ pr = '5 MERGED'; landed = 'no' }
    Check 'local: a merged request whose refs/pull/<number>/head origin lacks reads as not landed, and the script completes' $r.Ok $r.Detail

    $ubMixed = New-UpdateBranchClone (Join-Path $Work 'update-branch-mixed/github.com')
    $gone = @{ number = 5; state = 'closed'; merged_at = '2026-01-01T00:00:00Z'; merge_commit_sha = $ubMixed.Squash; head = @{ sha = $missingHead; ref = 'worktree-merged' }; base = @{ ref = 'main' } }
    $kept = @{ number = 6; state = 'closed'; merged_at = '2026-01-01T00:00:00Z'; merge_commit_sha = $ubMixed.Squash; head = @{ sha = $ubMixed.Update; ref = 'worktree-merged' }; base = @{ ref = 'main' } }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($gone, $kept) -Depth 3)
    $r = Test-State (Get-State $ubMixed.Repo) @{ pr = '6 MERGED'; merge = $ubMixed.Squash; landed = 'yes'; next = 'finish-plan' }
    Check 'local: one merged request whose refs/pull/<number>/head origin lacks keeps no other merged head out of the clone' $r.Ok $r.Detail

    # A landed plan whose branch took GitHub's Update branch merge after its review: the review is stale, yet a review
    # can't change work already on the default branch.
    $ubReviewed = New-UpdateBranchClone (Join-Path $Work 'update-branch-reviewed/github.com')
    Set-MergedRequest $ubReviewed.Squash $ubReviewed.Update
    $reviewedAt = Get-Head $ubReviewed.Repo
    $null = Get-State $ubReviewed.Repo
    Push-Location $ubReviewed.Repo
    try { Invoke-Git merge -q --ff-only $ubReviewed.Update }
    finally { Pop-Location }
    Write-Text (Join-Path $ubReviewed.Repo 'PLAN.md') (New-PlanText 'x' $reviewedAt)
    $r = Test-State (Get-State $ubReviewed.Repo) @{ landed = 'yes'; reviewed = 'stale'; next = 'finish-plan' }
    Check 'next: a landed plan whose review went stale after a merge-only push goes on to finish-plan, never review-plan-diff' $r.Ok $r.Detail

    # 14c. A pull request an earlier plan merged from a branch of the same name isn't this plan's, however it merged.
    foreach ($how in 'squash', 'merge') {
        $same = New-MergedClone (Join-Path $Work "same-name-$how/github.com")
        $earlierMerge = $same.Squash
        Push-Location $same.Repo
        try {
            if ($how -eq 'merge') {
                $earlierMerge = (Invoke-Git commit-tree 'HEAD^{tree}' -p "$($same.Squash)^" -p HEAD -m 'Merge pull request #6' | Out-String).Trim()
                Invoke-Git push -q -f origin "${earlierMerge}:refs/heads/main"
            }
            Invoke-Git tag v0.1.0 $earlierMerge
            Invoke-Git push -q origin v0.1.0
            Invoke-Git fetch -q origin
            Invoke-Git switch -q --no-track -C worktree-merged origin/main
        }
        finally { Pop-Location }
        Write-Text (Join-Path $same.Repo 'AGENTS.md') "# Demo`n`n## Landing`n`n- integrate: direct`n- release: tag`n"
        Push-Location $same.Repo
        try { Invoke-Git add AGENTS.md; Invoke-Git commit -q -m 'Plan step 1: Land directly' }
        finally { Pop-Location }
        Write-Text (Join-Path $same.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $same.Repo))
        Set-MergedRequest $earlierMerge $same.Head
        $r = Test-State (Get-State $same.Repo) @{ landed = 'no'; pr = '-'; merge = '-'; release = 'v0.2.0'; tag = 'absent'; next = 'ship-plan' }
        Check "own request: before the push, an earlier plan's $how-merged pull request from a branch of the same name names none" $r.Ok $r.Detail
        Push-Location $same.Repo
        try {
            Invoke-Git tag -a v0.2.0 -m v0.2.0
            Invoke-Git push -q --atomic origin HEAD:refs/heads/main refs/tags/v0.2.0
        }
        finally { Pop-Location }
        $r = Test-State (Get-State $same.Repo) @{ landed = 'yes'; pr = '-'; merge = '-'; release = 'v0.2.0'; tag = 'present'; next = 'finish-plan' }
        Check "own request: after a direct push, an earlier plan's $how-merged pull request gives neither merge nor release" $r.Ok $r.Detail
    }

    # The plan's own pull request, merged by a merge commit before the plan's last commit, stays the plan's until HEAD
    # holds that merge: the commits after it then land from the branch as new work.
    $late = New-MergedClone (Join-Path $Work 'late-commit/github.com')
    Push-Location $late.Repo
    try {
        $lateMerge = (Invoke-Git commit-tree 'HEAD^{tree}' -p "$($late.Squash)^" -p HEAD -m 'Merge pull request #6' | Out-String).Trim()
        Invoke-Git push -q -f origin "${lateMerge}:refs/heads/main"
    }
    finally { Pop-Location }
    Add-Commit $late.Repo 'late.txt' 'Plan step 2: Late'
    Write-Text (Join-Path $late.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $late.Repo))
    Set-MergedRequest $lateMerge $late.Head
    $state = Get-State $late.Repo
    $r = Test-State $state @{ landed = 'no'; pr = '6 MERGED'; merge = $lateMerge }
    Check 'own request: the plan''s own pull request, merged before its last commit, is still named' ($r.Ok -and $state['next'] -ceq 'ship-plan') "$($r.Detail) next='$($state['next'])'"
    Invoke-Git -C $late.Repo merge -q --no-ff -m 'Merge origin/main in' origin/main
    Write-Text (Join-Path $late.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $late.Repo))
    $r = Test-State (Get-State $late.Repo) @{ landed = 'no'; pr = '-'; merge = '-'; next = 'ship-plan' }
    Check 'own request: once the plan merges the default branch in, what is left lands as new work' $r.Ok $r.Detail

    # The release of the plan's own pull request, merged before the plan's last commit, is no other plan's: the plan
    # isn't told to renumber past it, while the version is still releasing and once origin has its tag, and the script
    # names the request and the next free version for the commits left.
    $left = New-MergedClone (Join-Path $Work 'left-commit/github.com')
    Push-Location $left.Repo
    try {
        $leftMerge = (Invoke-Git commit-tree 'HEAD^{tree}' -p "$($left.Squash)^" -p HEAD -m 'Merge pull request #6' | Out-String).Trim()
        Invoke-Git push -q -f origin "${leftMerge}:refs/heads/main"
    }
    finally { Pop-Location }
    [IO.File]::AppendAllText((Join-Path $left.Repo '.git/info/exclude'), "AGENTS.md`n")
    Write-Text (Join-Path $left.Repo 'AGENTS.md') "# Demo`n`n## Landing`n`n- release: tag`n"
    Add-Commit $left.Repo 'left.txt' 'Plan step 2: Left'
    $leftPlan = Join-Path $left.Repo 'PLAN.md'
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo))
    $leftBody = "Adds a.`r`n`r`nRelease: v0.2.0`r`nCloses #7`r`n"
    $leftItem = @{ number = 6; state = 'closed'; merged_at = '2026-01-01T00:00:00Z'; merge_commit_sha = $leftMerge; head = @{ sha = $left.Head; ref = 'worktree-merged' }; base = @{ ref = 'main' }; body = $leftBody }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($leftItem) -Depth 3)
    Write-Text (Join-Path $bin 'merged.json') (ConvertTo-Json -InputObject @($leftItem) -Depth 3)
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; pr = '6 MERGED'; releasing = 'v0.2.0'; renumber = '-'; 'earlier-request' = '6 v0.2.1'; next = 'ship-plan' }
    Check 'earlier request: the version the plan''s own merged pull request is releasing is none to renumber past, and the commits left get the next free version' $r.Ok $r.Detail
    Invoke-Git -C $left.Repo push -q origin "${leftMerge}:refs/tags/v0.2.0"
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; releasing = '-'; renumber = '-'; 'earlier-request' = '6 v0.2.1'; next = 'ship-plan' }
    Check 'earlier request: the tag of the plan''s own merged pull request is none to renumber past' $r.Ok $r.Detail
    Remove-Item -LiteralPath (Join-Path $bin 'pr.json')
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; pr = 'unknown'; renumber = '-'; 'earlier-request' = 'unknown' }
    Check 'earlier request: a pull request list gh api fails to read makes it unknown, and moves the plan past no version' $r.Ok $r.Detail
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($leftItem) -Depth 3)
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo)).Replace('Release: v0.2.0', 'Release: 0.2.0')
    $r = Test-State (Get-State $left.Repo) @{ release = '0.2.0'; renumber = '-'; 'earlier-request' = '6 0.2.1' }
    Check 'earlier request: the next free version has no v where the plan''s Release: version has none' $r.Ok $r.Detail
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo)).Replace('Release: v0.2.0', "Release: v0.2.0`nPull request: #6")
    Set-HostApi @{ 'repos/{owner}/{repo}/pulls/6' = $leftItem }
    $r = Test-State (Get-State $left.Repo) @{ feedback = '6'; pr = '6 MERGED'; landed = 'no'; 'earlier-request' = '-' }
    Check 'earlier request: the pull request whose feedback a plan answers is no earlier one of the plan''s own' $r.Ok $r.Detail
    Set-HostApi @{}
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo)).Replace('Release: v0.2.0', 'Release: v0.2.1')
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; release = 'v0.2.1'; tag = 'absent'; renumber = '-'; 'earlier-request' = '-'; next = 'ship-plan' }
    Check 'earlier request: a plan moved to the next free version keeps it, whatever tag its merged pull request has' $r.Ok $r.Detail
    # HEAD holds the merge, so pr names no request, and the plan's issue or its own line of commits still tells it.
    Invoke-Git -C $left.Repo fetch -q origin
    Invoke-Git -C $left.Repo merge -q --no-ff -m 'Merge origin/main in' origin/main
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo))
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; pr = '-'; renumber = '-'; 'earlier-request' = '6 v0.2.1'; next = 'ship-plan' }
    Check 'earlier request: the plan''s own merged pull request is still told once the branch holds its merge' $r.Ok $r.Detail
    Invoke-Git -C $left.Repo switch -q -C worktree-merged origin/main
    Add-Commit $left.Repo 'again.txt' 'Plan step 2: Left'
    Write-Text $leftPlan (New-PlanText 'x' (Get-Head $left.Repo))
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; renumber = '-'; 'earlier-request' = '6 v0.2.1' }
    Check 'earlier request: on a branch started again from the default branch, a request that closes the plan''s issue is the plan''s own' $r.Ok $r.Detail
    $leftItem.body = $leftBody.Replace('Closes #7', 'Closes #70')
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($leftItem) -Depth 3)
    $r = Test-State (Get-State $left.Repo) @{ landed = 'no'; renumber = 'v0.3.0'; 'earlier-request' = '-' }
    Check 'earlier request: another plan''s merged pull request from a branch of the same name still moves the plan past its version' $r.Ok $r.Detail
    # A commit gone from the clone, as in a damaged one, ends git rev-list with an error: the script stops, and only a
    # request that closes the plan's issue is still told, since that needs no read of HEAD's commits.
    $leftRoot = "$(Invoke-Git -C $left.Repo rev-list --first-parent --max-parents=0 HEAD)".Trim()
    Remove-Item -LiteralPath (Join-Path $left.Repo ".git/objects/$($leftRoot.Substring(0, 2))/$($leftRoot.Substring(2))") -Force -ErrorAction Stop
    $unread = @(Invoke-PlanState $left.Repo -NoFetch 6>&1 | ForEach-Object { "$_" })
    Check 'earlier request: a line of commits git rev-list can''t read stops the script, never reads as another plan''s request' ($unread.Count -eq 1 -and $unread[0].Contains("Can't read HEAD's own commits: git rev-list --first-parent HEAD exited") -and $unread[0].Contains($leftRoot)) ($unread -join ' | ')
    $leftItem.body = $leftBody
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($leftItem) -Depth 3)
    $r = Test-State (Get-State $left.Repo -NoFetch) @{ renumber = '-'; 'earlier-request' = '6 v0.2.1' }
    Check 'earlier request: a request that closes the plan''s issue is told without a read of HEAD''s commits' $r.Ok $r.Detail
    Remove-Item -LiteralPath (Join-Path $bin 'merged.json')

    # Another plan's request that merged after this branch left the default branch, from a branch of the same name.
    $apart = New-MergedClone (Join-Path $Work 'apart/github.com')
    Push-Location $apart.Repo
    try { Invoke-Git switch -q --no-track -C worktree-merged "$($apart.Squash)^" }
    finally { Pop-Location }
    Add-Commit $apart.Repo 'apart.txt' 'Plan step 1: Apart'
    Write-Text (Join-Path $apart.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $apart.Repo))
    Set-MergedRequest $apart.Squash $apart.Head
    $r = Test-State (Get-State $apart.Repo) @{ landed = 'no'; pr = '-'; merge = '-'; next = 'ship-plan' }
    Check 'own request: a merged pull request whose head shares none of the plan''s commits names none' $r.Ok $r.Detail

    # A plan that brings an earlier plan's files back ends with that plan's tree, and has still not landed.
    $back = New-MergedClone (Join-Path $Work 'back/github.com')
    Push-Location $back.Repo
    try {
        Invoke-Git fetch -q origin
        Invoke-Git switch -q --no-track -C worktree-merged origin/main
        Invoke-Git revert --no-edit HEAD | Out-Null
        Invoke-Git push -q origin HEAD:refs/heads/main
        Invoke-Git revert --no-edit HEAD | Out-Null
    }
    finally { Pop-Location }
    Write-Text (Join-Path $back.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $back.Repo))
    Set-MergedRequest $back.Squash $back.Head
    $r = Test-State (Get-State $back.Repo) @{ landed = 'no'; pr = '-'; merge = '-'; next = 'ship-plan' }
    Check 'own request: a plan that brings an earlier plan''s files back is not landed by that plan''s pull request' $r.Ok $r.Detail

    # 15. A merged pull request on a GitHub origin.
    $gh = New-MergedClone (Join-Path $Work 'github.com')

    Set-MergedRequest $gh.Squash $gh.Head
    $r = Test-State (Get-State $gh.Repo) @{ host = 'github'; pr = '6 MERGED'; merge = $gh.Squash; landed = 'yes' }
    Check 'local: a merged GitHub pull request that holds HEAD is landed' $r.Ok $r.Detail
    $pullsPath = [IO.File]::ReadAllText((Join-Path $bin 'pulls-path.txt'))
    Check 'pr: the GitHub pull request list asks for every state of this branch, with its colon encoded so gh fills no :name placeholder' ($pullsPath -ceq 'repos/{owner}/{repo}/pulls?head={owner}%3Aworktree-merged&state=all&per_page=100') "path: $pullsPath"

    Remove-Item -LiteralPath (Join-Path $bin 'pr.json')
    $r = Test-State (Get-State $gh.Repo) @{ pr = 'unknown'; merge = '-' }
    Check 'pr: a GitHub pull request list that gh api fails to read is unknown, not none' $r.Ok $r.Detail
    Set-MergedRequest $gh.Squash $gh.Head

    Push-Location $gh.Repo
    try { Invoke-Git branch -m worktree-merged feature/x-y }
    finally { Pop-Location }
    $null = Get-State $gh.Repo
    $escaped = [IO.File]::ReadAllText((Join-Path $bin 'pulls-path.txt'))
    Check 'pr: a branch name with a slash is escaped in the head filter' ($escaped -ceq 'repos/{owner}/{repo}/pulls?head={owner}%3Afeature%2Fx-y&state=all&per_page=100') "path: $escaped"
    Push-Location $gh.Repo
    try { Invoke-Git branch -m feature/x-y worktree-merged }
    finally { Pop-Location }

    Set-MergedRequest $gh.Twin $gh.Head
    $r = Test-State (Get-State $gh.Repo) @{ landed = 'no' }
    Check 'local: a GitHub merge commit missing from the default branch is not landed' $r.Ok $r.Detail

    Set-MergedRequest $gh.Squash $gh.Head -Newer 'CLOSED'
    $r = Test-State (Get-State $gh.Repo) @{ pr = '6 MERGED'; merge = $gh.Squash; landed = 'yes' }
    Check 'local: an older merged GitHub pull request that holds HEAD is landed under a newer closed one' $r.Ok $r.Detail

    $ff = New-MergedClone (Join-Path (Join-Path $Work 'ff') 'github.com')
    Push-Location $ff.Repo
    try { Invoke-Git push -q --force origin "$($ff.Head):refs/heads/main" }
    finally { Pop-Location }
    Set-MergedRequest $ff.Head $ff.Head -Newer 'CLOSED'
    $r = Test-State (Get-State $ff.Repo) @{ pr = '6 MERGED'; merge = $ff.Head; landed = 'yes' }
    Check 'local: a merged pull request is named when HEAD is already on the default branch, under a newer closed one' $r.Ok $r.Detail
    # A pull request closed without merging counts only when it holds this plan's commits, so one an earlier plan
    # left on a branch of the same name names no pull request.
    $earlier = @{ number = 9; state = 'closed'; merged_at = $null; merge_commit_sha = $null; head = @{ sha = '1111111111111111111111111111111111111111'; ref = 'worktree-merged' }; base = @{ ref = 'main' } }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($earlier) -Depth 3)
    $r = Test-State (Get-State $gh.Repo) @{ pr = '-' }
    Check 'local: a pull request closed without merging whose head the branch never held names no pull request' $r.Ok $r.Detail
    $own = @{ number = 9; state = 'closed'; merged_at = $null; merge_commit_sha = $null; head = @{ sha = $gh.Head; ref = 'worktree-merged' }; base = @{ ref = 'main' } }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($own) -Depth 3)
    $r = Test-State (Get-State $gh.Repo) @{ pr = '9 CLOSED' }
    Check 'local: a pull request closed without merging whose head the branch holds is still named' $r.Ok $r.Detail
    Set-MergedRequest $ff.Head $ff.Head -Newer 'CLOSED'

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = @(@{ type = 'pull_request' }) }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'host' }
    Check 'protected: a GitHub ruleset that requires a pull request' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = @(@{ type = 'deletion' }); 'repos/{owner}/{repo}/branches/main/protection/required_pull_request_reviews' = @{ required_approving_review_count = 1 } }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'host' }
    Check 'protected: a GitHub branch protection rule that requires reviews' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = @(@{ type = 'deletion' }) }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'no' }
    Check 'protected: a GitHub ruleset without a pull request rule' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'fail:404' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'no' }
    Check 'protected: GitHub rules and branch protection both not found (404) are no' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'fail:none' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'unknown' }
    Check 'protected: a GitHub call that gets no response at all is unknown, not no' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'raw:{"message":"see https://example.com/404 for help"}'; 'repos/{owner}/{repo}/branches/main/protection/required_pull_request_reviews' = 'fail:503' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'unknown' }
    Check 'protected: a 404 in a body does not count as not found; only the status line does' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'raw:<html>Bad Gateway</html>' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'unknown' }
    Check 'protected: GitHub rules that cannot be read, with no branch protection rule, are unknown, not no' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'raw:<html>Bad Gateway</html>'; 'repos/{owner}/{repo}/branches/main/protection/required_pull_request_reviews' = @{ required_approving_review_count = 0 } }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'host' }
    Check 'protected: GitHub rules that cannot be read, with a branch protection rule that requires reviews, are host' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'fail:502' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'unknown' }
    Check 'protected: a GitHub rules call that fails with anything but not found is unknown, not no' $r.Ok $r.Detail

    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = @(@{ type = 'deletion' }); 'repos/{owner}/{repo}/branches/main/protection/required_pull_request_reviews' = 'fail:502' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'unknown' }
    Check 'protected: a GitHub branch protection call that fails with anything but not found is unknown, not no' $r.Ok $r.Detail
    $hookAgents = Join-Path $gh.Repo 'AGENTS.md'
    $hookAgentsText = if (Test-Path -LiteralPath $hookAgents) { Get-Content -Raw -LiteralPath $hookAgents } else { $null }
    Write-Text $hookAgents "# Sample`n`n## Landing`n`n- protect: hook`n"
    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = 'fail:403' }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'hook-off' }
    Check 'protected: protect hook without the hook enabled is hook-off when GitHub refuses the rules, never unknown' $r.Ok $r.Detail
    Set-HostApi @{ 'repos/{owner}/{repo}/rules/branches/main' = @(@{ type = 'pull_request' }) }
    $r = Test-State (Get-State $gh.Repo) @{ protected = 'host' }
    Check 'protected: protect hook without the hook enabled is host when a GitHub ruleset requires a pull request' $r.Ok $r.Detail
    if ($null -ne $hookAgentsText) { Write-Text $hookAgents $hookAgentsText } else { Remove-Item -LiteralPath $hookAgents -Force }
    Set-HostApi @{}

    $ghAgents = Join-Path $gh.Repo 'AGENTS.md'
    $ghAgentsText = if (Test-Path -LiteralPath $ghAgents) { [IO.File]::ReadAllText($ghAgents) } else { $null }
    Write-Text $ghAgents "# Sample`n`n## Landing`n`n- merge: auto`n"
    Set-HostApi @{ 'repos/{owner}/{repo}/rulesets' = 'deny:Upgrade to GitHub Pro or make this repository public to enable this feature.' }
    $landing = (Get-State $gh.Repo -NoFetch)['landing']
    Check 'merge: auto turns unenforceable when GitHub refuses the rulesets with 403 and asks to upgrade' ($landing.EndsWith(' merge=unenforceable')) "landing='$landing'"
    Set-HostApi @{ 'repos/{owner}/{repo}/rulesets' = 'fail:403' }
    $landing = (Get-State $gh.Repo -NoFetch)['landing']
    Check 'merge: auto stays auto when GitHub refuses the rulesets with 403 and no upgrade message' ($landing.EndsWith(' merge=auto')) "landing='$landing'"
    Set-HostApi @{ 'repos/{owner}/{repo}/rulesets' = @() }
    $landing = (Get-State $gh.Repo -NoFetch)['landing']
    Check 'merge: auto stays auto when GitHub answers the rulesets' ($landing.EndsWith(' merge=auto')) "landing='$landing'"
    if ($null -ne $ghAgentsText) { Write-Text $ghAgents $ghAgentsText } else { Remove-Item -LiteralPath $ghAgents -Force }
    Set-HostApi @{}

    # 16. The issues of a one-issue plan and a group plan.
    Set-MergedRequest $gh.Squash $gh.Head
    Write-Text (Join-Path $gh.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $gh.Repo) '#7')
    Set-IssueStates @{ '7' = 'OPEN' }
    $r = Test-State (Get-State $gh.Repo) @{ issue = '#7'; 'issue-state' = 'OPEN'; 'issue-states' = '#7=OPEN'; next = 'ship-plan' }
    Check 'issues: a one-issue plan on GitHub reads its issue' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $gh.Repo) '#7 #8 owner/other#9')
    Set-IssueStates @{ '7' = 'CLOSED'; '8' = 'OPEN'; '9' = 'CLOSED' }
    if (Test-Path -LiteralPath (Join-Path $bin 'issue-paths.txt')) { Remove-Item -LiteralPath (Join-Path $bin 'issue-paths.txt') }
    $r = Test-State (Get-State $gh.Repo) @{ issue = '#7 #8 owner/other#9'; 'issue-state' = 'OPEN'; 'issue-states' = '#7=CLOSED #8=OPEN owner/other#9=CLOSED'; next = 'ship-plan' }
    Check 'issues: a group plan on GitHub is open while one issue is open' $r.Ok $r.Detail
    $issuePaths = @(Get-Content -LiteralPath (Join-Path $bin 'issue-paths.txt'))
    Check 'issues: each issue is read from its own repository' (($issuePaths -ccontains 'repos/owner/other/issues/9') -and ($issuePaths -ccontains 'repos/{owner}/{repo}/issues/8') -and ($issuePaths -ccontains 'repos/{owner}/{repo}/issues/7')) "paths: $($issuePaths -join ', ')"

    Set-IssueStates @{ '7' = 'CLOSED'; '8' = 'CLOSED'; '9' = 'CLOSED' }
    $r = Test-State (Get-State $gh.Repo) @{ 'issue-state' = 'CLOSED'; next = 'finish-plan' }
    Check 'issues: a group plan on GitHub with every issue closed is finished' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ((New-PlanText 'x' (Get-Head $gh.Repo) '#7').Replace("Release: v0.2.0`n", "Release: v0.2.0`nRefs: #8`n"))
    Set-IssueStates @{ '7' = 'CLOSED'; '8' = 'OPEN' }
    $r = Test-State (Get-State $gh.Repo) @{ issue = '#7'; refs = '#8'; 'issue-state' = 'CLOSED'; 'issue-states' = '#7=CLOSED'; next = 'finish-plan' }
    Check 'issues: an open issue on the Refs: line keeps no plan open' $r.Ok $r.Detail

    # An issue on the Issue: line that ## Out of scope names is one the plan leaves out or plans only in part.
    $scopePlan = Join-Path $gh.Repo 'PLAN.md'
    $issueLog = Join-Path $bin 'issue-paths.txt'
    Set-IssueStates @{ '7' = 'CLOSED'; '8' = 'OPEN'; '9' = 'OPEN' }
    Remove-Item -LiteralPath $issueLog -ErrorAction Ignore
    Write-Text $scopePlan ((New-PlanText 'x' (Get-Head $gh.Repo) '#7 #8 owner/other#9') + "`n## Out of scope`n`n- The second half of #8 waits on a decision.`n- A person's work in`n  Owner/Other#9.`n`n## Notes`n`n- #7 is done.`n")
    $r = Test-State (Get-State $gh.Repo) @{ 'issue-state' = 'CLOSED'; 'issue-states' = '#7=CLOSED #8=LEFT-OUT owner/other#9=LEFT-OUT'; next = 'finish-plan' }
    $issuePaths = @(Get-Content -LiteralPath $issueLog)
    Check 'issues: an open issue the plan''s Out of scope names reads as left out, is not read and keeps no plan open' ($r.Ok -and $issuePaths.Count -eq 1) "$($r.Detail) paths: $($issuePaths -join ', ')"

    Set-IssueStates @{ '7' = 'OPEN'; '8' = 'CLOSED' }
    Write-Text $scopePlan ((New-PlanText 'x' (Get-Head $gh.Repo) '#7 #8') + "`n## Out of scope`n`n- #8: the rest waits on a person.`n")
    $r = Test-State (Get-State $gh.Repo) @{ 'issue-state' = 'OPEN'; 'issue-states' = '#7=OPEN #8=LEFT-OUT'; next = 'ship-plan' }
    Check 'issues: an open issue the plan completes keeps it open beside one it leaves out' $r.Ok $r.Detail

    Write-Text $scopePlan ((New-PlanText 'x' (Get-Head $gh.Repo) '#7') + "`n## Out of scope`n`n- #77 and owner/other#7 are other work.`n- https://github.com/owner/other/issues/7 too.`n`n## Notes`n`n- #7 is done.`n")
    $r = Test-State (Get-State $gh.Repo) @{ 'issue-state' = 'OPEN'; 'issue-states' = '#7=OPEN'; next = 'ship-plan' }
    Check 'issues: Out of scope lines that name another issue, or #7 of another repository, leave no issue out' $r.Ok $r.Detail

    # An issue of this repository can also be named with the repository, which origin's address gives.
    $namedOrigin = Join-Path $Work 'named/github.com/acme/demo.git'
    New-Item -ItemType Directory -Force (Split-Path -Parent $namedOrigin) | Out-Null
    Copy-Item -LiteralPath (Join-Path $Work 'github.com/origin.git') -Destination $namedOrigin -Recurse
    Invoke-Git -C $gh.Repo remote set-url origin $namedOrigin
    $m = @(foreach ($name in '#7', '`#7`', 'acme/demo#7', 'https://github.com/Acme/demo/issues/7') {
            Write-Text $scopePlan ((New-PlanText 'x' (Get-Head $gh.Repo) '#7') + "`n## Out of scope`n`n- Half of ${name}: it waits on a person.`n")
            $r = Test-State (Get-State $gh.Repo -NoFetch) @{ 'issue-state' = '-'; 'issue-states' = '#7=LEFT-OUT'; next = 'finish-plan' }
            if (-not $r.Ok) { "${name}: $($r.Detail)" }
        })
    Check 'issues: Out of scope names an issue bare, in a code span, with this repository or by its address, and issue-state is - when it names every one' (-not $m) ($m -join '; ')
    Invoke-Git -C $gh.Repo remote set-url origin (Join-Path $Work 'github.com/origin.git')

    Write-Text (Join-Path $gh.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $gh.Repo) '#7')
    Set-IssueStates @{ '8' = 'OPEN' }
    $r = Test-State (Get-State $gh.Repo) @{ 'issue-state' = 'unknown'; 'issue-states' = '#7=unknown' }
    Check 'issues: a GitHub issue gh api cannot read is unknown' $r.Ok $r.Detail

    # 16b. The follow-ups of a merged plan.
    $dash = [char]0x2014
    $base = New-PlanText 'x' (Get-Head $gh.Repo) '#7'
    Set-IssueStates @{ '7' = 'CLOSED' }
    $open = "`n## Follow-ups`n`n- Unfiled gap: change x in y.ps1, because z.`n- None.`n"
    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + $open)
    $r = Test-State (Get-State $gh.Repo) @{ landed = 'yes'; 'issue-state' = 'CLOSED'; unfiled = '1'; next = 'ship-plan' }
    Check 'follow-ups: a merged plan with an unfiled follow-up goes back to ship-plan' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Filed gap: a. $dash filed as #12`n- Tracked gap: b. $dash already tracked as owner/backlog#3`n- Dropped gap: c. $dash dropped`n`n## Notes`n`n- Not a follow-up.`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '0'; next = 'finish-plan' }
    Check 'follow-ups: filed, tracked and dropped follow-ups let a merged plan finish' $r.Ok $r.Detail

    $marks = @(
        '- Hyphen gap: a - filed as #12'
        '- Dashes gap: b. -- already tracked as owner/backlog#3'
        "- En dash gap: c. $([char]0x2013) filed as owner/backlog#4"
        '- Parentheses gap: d (filed as owner/backlog#5).'
        "- Period gap: e. $dash filed as #13."
        "- Link gap: f. $dash filed as [owner/backlog#6](https://github.com/owner/backlog/issues/6)"
        "- Address gap: g. $dash already tracked as https://github.com/owner/backlog/issues/7"
        "- Dropped gap: h. $dash dropped."
    ) -join "`n"
    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n$marks`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '0'; next = 'finish-plan' }
    Check 'follow-ups: a mark written with a hyphen, in parentheses, with a period, as a link or as the issue''s address counts as filed' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Prose gap: ask why #12 was filed.`n- Hyphen gap: show a row as removed - dropped`n- Named gap: say what is filed as #12 in the guide`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '3'; next = 'ship-plan' }
    Check 'follow-ups: a line that only names an issue, or ends with dropped after a hyphen, still counts as unfiled' $r.Ok $r.Detail

    $marks = @(
        "- Filed case gap: a. $dash Filed as #12"
        "- Tracked case gap: b. $dash Already tracked as owner/backlog#3"
        "- Dropped case gap: c. $dash Dropped"
        "- Digit gap: d. $dash filed as #$([char]0x0661)$([char]0x0662)"
    ) -join "`n"
    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n$marks`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '4'; next = 'ship-plan' }
    Check 'follow-ups: a mark in another case, or whose number has a digit other than 0 to 9, still counts as unfiled' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Next gap: d. $dash next`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '1'; next = 'ship-plan' }
    Check 'follow-ups: a follow-up marked to act on next goes back to ship-plan until it is filed' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Next gap: d. $dash next $dash filed as #13`n- Next tracked gap: e. $dash next $dash already tracked as #14`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '0'; next = 'finish-plan' }
    Check 'follow-ups: follow-ups marked to act on next and then filed or tracked let a merged plan finish' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- ``owner/other``: Other gap: f. $dash filed as owner/other#5`n- ``owner/other``: Tracked other gap: g. $dash next $dash already tracked as owner/other#6`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '0'; next = 'finish-plan' }
    Check 'follow-ups: follow-ups that name another repository and are filed or tracked there let a merged plan finish' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Wrapped gap: change x in y.ps1,`n  because z. $dash filed as #15`n- Wrapped tracked gap: change u,`n  because v. $dash next $dash already tracked as #16`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '0'; next = 'finish-plan' }
    Check 'follow-ups: a follow-up wrapped across indented lines and marked at the end of its last line lets a merged plan finish' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- Wrapped gap: change x in y.ps1,`n  because z.`n- Filed gap: a. $dash filed as #12`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '1'; next = 'ship-plan' }
    Check 'follow-ups: a follow-up wrapped across indented lines without a mark still counts as unfiled' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + "`n## Follow-ups`n`n- ``owner/other``: Other gap: h.`n")
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '1'; next = 'ship-plan' }
    Check 'follow-ups: a follow-up that names another repository and is not filed yet goes back to ship-plan' $r.Ok $r.Detail

    Write-Text (Join-Path $gh.Repo 'AGENTS.md') "# Demo`n`n## Landing`n`n- follow-ups: none`n"
    [IO.File]::AppendAllText((Join-Path $gh.Repo '.git/info/exclude'), "AGENTS.md`n")
    Write-Text (Join-Path $gh.Repo 'PLAN.md') ($base + $open)
    $r = Test-State (Get-State $gh.Repo) @{ unfiled = '1'; next = 'finish-plan' }
    Check 'follow-ups: with follow-ups none, an unfiled follow-up keeps no plan open' $r.Ok $r.Detail
    Remove-Item -LiteralPath (Join-Path $gh.Repo 'AGENTS.md')

    # 16c. A published release, read through gh api.
    Set-IssueStates @{ '7' = 'CLOSED' }
    Write-Text (Join-Path $gh.Repo 'PLAN.md') (New-PlanText 'x' (Get-Head $gh.Repo) '#7')
    Write-Text (Join-Path $gh.Repo 'AGENTS.md') "# Demo`n`n## Landing`n`n- release: tag+release`n"
    Push-Location $gh.Repo
    try {
        Invoke-Git tag v0.2.0
        Invoke-Git push -q origin v0.2.0
    }
    finally { Pop-Location }
    Set-HostApi @{ 'repos/{owner}/{repo}/releases/tags/v0.2.0' = @{ tag_name = 'v0.2.0' } }
    $r = Test-State (Get-State $gh.Repo) @{ tag = 'present'; published = 'yes' }
    Check 'release: a GitHub release read through gh api is published' $r.Ok $r.Detail
    Set-HostApi @{}
    $r = Test-State (Get-State $gh.Repo) @{ tag = 'present'; published = 'no'; next = 'ship-plan' }
    Check 'release: a GitHub release gh api does not find is not published' $r.Ok $r.Detail
    # Any failed release read counts as not published, as gh release view's did: ship-plan then tries again and says what failed, where finish-plan would drop the release.
    Set-HostApi @{ 'repos/{owner}/{repo}/releases/tags/v0.2.0' = 'fail:502' }
    $r = Test-State (Get-State $gh.Repo) @{ tag = 'present'; published = 'no'; next = 'ship-plan' }
    Check 'release: a GitHub release read that fails with anything but not found is not published, so ship-plan runs again rather than finish-plan' $r.Ok $r.Detail
    Set-HostApi @{}
    # The release raised past a version another plan took reports the tag on the merge commit (#744).
    Push-Location $gh.Repo
    try {
        Invoke-Git tag v0.3.0 $gh.Squash
        Invoke-Git push -q origin v0.3.0
    }
    finally { Pop-Location }
    Set-HostApi @{ 'repos/{owner}/{repo}/releases/tags/v0.3.0' = @{ tag_name = 'v0.3.0' } }
    $r = Test-State (Get-State $gh.Repo) @{ release = 'v0.3.0'; tag = 'present'; published = 'yes' }
    Check 'release-follows-merge: a landed plan reports the version tag on its merge commit as its release (#744)' $r.Ok $r.Detail
    Push-Location $gh.Repo
    try {
        Invoke-Git push -q origin :refs/tags/v0.3.0
        Invoke-Git tag -d v0.3.0 | Out-Null
    }
    finally { Pop-Location }
    Push-Location $gh.Repo
    try {
        Invoke-Git tag -a v0.3.0 -m v0.3.0 $gh.Squash
        Invoke-Git push -q origin v0.3.0
    }
    finally { Pop-Location }
    Set-HostApi @{ 'repos/{owner}/{repo}/releases/tags/v0.3.0' = @{ tag_name = 'v0.3.0' } }
    $r = Test-State (Get-State $gh.Repo) @{ release = 'v0.3.0'; tag = 'present'; published = 'yes' }
    Check 'release-follows-merge: an annotated version tag on the merge commit, as a release makes, is the landed plan''s release (#744)' $r.Ok $r.Detail
    Push-Location $gh.Repo
    try {
        Invoke-Git push -q origin :refs/tags/v0.3.0
        Invoke-Git tag -d v0.3.0 | Out-Null
    }
    finally { Pop-Location }
    # A version tag on a commit that neither is the plan's merge commit, nor holds it, nor holds the plan's HEAD, such as
    # the commit of another plan that landed the same version first, is taken: the merge's own release was never tagged.
    $takenAt = "$(git -C $gh.Repo merge-base HEAD $gh.Squash)".Trim()
    Push-Location $gh.Repo
    try {
        Invoke-Git push -q origin :refs/tags/v0.2.0
        Invoke-Git tag -d v0.2.0 | Out-Null
        Invoke-Git tag v0.2.0 $takenAt
        Invoke-Git push -q origin v0.2.0
    }
    finally { Pop-Location }
    Set-HostApi @{}
    $takenState = Get-State $gh.Repo
    $r = Test-State $takenState @{ release = 'v0.2.0'; tag = 'taken'; published = '-' }
    Check 'tag: a version tag on a commit that holds neither the plan''s merge commit nor its HEAD is taken, and next stops' ($r.Ok -and "$($takenState['next'])".StartsWith('none ')) "$($r.Detail); next='$($takenState['next'])'"
    # A version tag on a commit the clone lacks, such as one origin took after the clone's last fetch, read with
    # -NoFetch, can't be compared with the plan's merge commit or HEAD: git merge-base exits 128, so the tag is
    # unknown, never taken, and next goes back to ship-plan, with no other line changed.
    $takenRead = Get-State $gh.Repo -NoFetch
    $tagSeed = Join-Path $Work 'github.com/tag-seed'
    Invoke-Git clone -q (Join-Path $Work 'github.com/origin.git') $tagSeed
    Add-Commit $tagSeed 'tagged.txt' 'Tagged elsewhere'
    Invoke-Git -C $tagSeed push -q -f origin HEAD:refs/tags/v0.2.0
    $missingState = Get-State $gh.Repo -NoFetch
    $changed = @(foreach ($key in $takenRead.Keys) { if ($key -cnotin 'tag', 'next' -and "$($missingState[$key])" -cne "$($takenRead[$key])") { "$key='$($missingState[$key])' read '$($takenRead[$key])'" } })
    Check 'tag: unknown for a version tag on a commit the clone lacks, which git merge-base can''t read, with no other line changed' ($takenRead['tag'] -ceq 'taken' -and $missingState['tag'] -ceq 'unknown' -and $missingState['next'] -ceq 'ship-plan' -and $changed.Count -eq 0) "tag='$($missingState['tag'])' read '$($takenRead['tag'])'; next='$($missingState['next'])'; $($changed -join '; ')"
    # A version tag on a later commit that holds the plan's merge is the merge's release, with entry files too, and also
    # when its version isn't the plan's own (the template's ADR-0963).
    $laterMerge = "$(git -C $gh.Repo commit-tree 'HEAD^{tree}' -p $gh.Squash -m 'A later plan')".Trim()
    Invoke-Git -C $gh.Repo push -q -f origin "${laterMerge}:refs/tags/v0.2.0"
    $r = Test-State (Get-State $gh.Repo) @{ landed = 'yes'; release = 'v0.2.0'; tag = 'present' }
    Check 'tag: without entry files, a version tag on a later commit that holds the plan''s merge is present' $r.Ok $r.Detail
    [IO.File]::AppendAllText((Join-Path $gh.Repo '.git/info/exclude'), "changelog.d/`n")
    New-Item -ItemType Directory -Force (Join-Path $gh.Repo 'changelog.d') | Out-Null
    Write-Text (Join-Path $gh.Repo 'changelog.d/README.md') "# Changelog entries`n"
    $r = Test-State (Get-State $gh.Repo) @{ 'changelog-entries' = 'files'; landed = 'yes'; release = 'v0.2.0'; tag = 'present'; published = 'no' }
    Check 'tag: with entry files, a version tag on a later commit that holds the plan''s merge is present' $r.Ok $r.Detail
    Set-HostApi @{ 'repos/{owner}/{repo}/releases/tags/v0.4.0' = @{ tag_name = 'v0.4.0' } }
    Invoke-Git -C $gh.Repo push -q origin ":refs/tags/v0.2.0" "${laterMerge}:refs/tags/v0.5.0" "${laterMerge}:refs/tags/v0.4.0" "${takenAt}:refs/tags/v0.3.0"
    $r = Test-State (Get-State $gh.Repo) @{ landed = 'yes'; release = 'v0.4.0'; tag = 'present'; published = 'yes'; next = 'finish-plan' }
    Check 'tag: a landed merge without a version tag takes the lowest version whose commit holds it as its release, and next is finish-plan once that is published' $r.Ok $r.Detail
    Invoke-Git -C $gh.Repo push -q origin ':refs/tags/v0.4.0' ':refs/tags/v0.5.0'
    Invoke-Git -C $gh.Repo tag -d v0.2.0 | Out-Null
    $r = Test-State (Get-State $gh.Repo) @{ landed = 'yes'; release = 'v0.2.0'; tag = 'absent'; next = 'ship-plan' }
    Check 'tag: with entry files, a landed merge that no version tag holds has no tag, and next is ship-plan' $r.Ok $r.Detail
    # Git can't list the tags that hold a merge commit the clone lacks, which is no answer. The clone's main holds HEAD
    # here, so the plan reads as landed without that commit.
    Set-MergedRequest '1234567890123456789012345678901234567890' $gh.Head
    Invoke-Git -C $gh.Repo update-ref refs/remotes/origin/main HEAD
    $r = Test-State (Get-State $gh.Repo -NoFetch) @{ landed = 'yes'; merge = '1234567890123456789012345678901234567890'; release = 'v0.2.0'; tag = 'unknown'; next = 'ship-plan' }
    Check 'tag: unknown when Git can''t list the tags that hold the landed merge' $r.Ok $r.Detail
    Invoke-Git -C $gh.Repo update-ref refs/remotes/origin/main $gh.Squash
    Set-MergedRequest $gh.Squash $gh.Head
    $laterAlone = "$(git -C $tagSeed commit-tree 'HEAD^{tree}' -p HEAD -m 'A tag alone')".Trim()
    Invoke-Git -C $tagSeed push -q origin "${laterAlone}:refs/tags/v0.6.0"
    $r = Test-State (Get-State $gh.Repo -NoFetch) @{ landed = 'yes'; release = 'v0.2.0'; tag = 'unknown'; next = 'ship-plan' }
    Check 'tag: unknown when a version tag''s commit can''t be read and no other holds the landed merge' $r.Ok $r.Detail
    Invoke-Git -C $gh.Repo push -q origin ':refs/tags/v0.6.0' ':refs/tags/v0.3.0' "+${laterMerge}:refs/tags/v0.2.0"
    # A shallow clone lacks the commits between the merge and HEAD, so the script's own fetch brings the history in.
    $shallowRepo = Join-Path $Work 'github.com/shallow'
    Invoke-Git clone -q --depth 1 --no-tags ('file:///' + ((Join-Path $Work 'github.com/origin.git') -replace '\\', '/').TrimStart('/')) $shallowRepo
    $before = "$(git -C $shallowRepo rev-parse --is-shallow-repository)"
    $null = Get-State $shallowRepo -NoFetch
    $kept = "$(git -C $shallowRepo rev-parse --is-shallow-repository)"
    $null = Get-State $shallowRepo
    $after = "$(git -C $shallowRepo rev-parse --is-shallow-repository)"
    Check 'fetch: a shallow clone gets the history it lacks, and -NoFetch leaves it shallow' ($before -ceq 'true' -and $kept -ceq 'true' -and $after -ceq 'false') "shallow before: $before; after -NoFetch: $kept; after: $after"
    Set-HostApi @{}
    # A changelog of format other takes no entry files, whatever changelog.d/ holds, so the tag rule reads none either.
    $ghLog = Join-Path $gh.Repo 'CHANGELOG.md'
    Write-Text $ghLog "# Changes`n`n## 0.1.0`n"
    $r = Test-State (Get-State $gh.Repo) @{ 'changelog-format' = 'other'; 'changelog-entries' = 'changelog'; landed = 'yes'; release = 'v0.2.0'; tag = 'present' }
    Check 'tag: with a changelog of format other, a version tag on a later commit that holds the plan''s merge is present, whatever changelog.d holds' $r.Ok $r.Detail
    Remove-Item -LiteralPath $ghLog
    Remove-Item -LiteralPath (Join-Path $gh.Repo 'changelog.d') -Recurse
    # With the pull requests unreadable, nothing says which commit the plan merged as, so a version tag whose commit
    # doesn't hold HEAD can't be called the plan's.
    $pullsRead = [IO.File]::ReadAllText((Join-Path $bin 'pr.json'))
    Write-Text (Join-Path $bin 'pr.json') 'not json'
    $r = Test-State (Get-State $gh.Repo) @{ pr = 'unknown'; merge = '-'; tag = 'unknown' }
    Check 'tag: unknown while the pull requests can''t be read and the version tag''s commit doesn''t hold HEAD' $r.Ok $r.Detail
    Write-Text (Join-Path $bin 'pr.json') $pullsRead
    Push-Location $gh.Repo
    try {
        Invoke-Git push -q origin :refs/tags/v0.2.0
        Invoke-Git tag -d v0.2.0 | Out-Null
    }
    finally { Pop-Location }
    Remove-Item -LiteralPath (Join-Path $gh.Repo 'AGENTS.md')
}
finally { $env:PATH = $savedPath }

# 17. A plan whose release another plan took.
$lateOrigin = Join-Path $Work 'renumber.git'
$lateSeed = Join-Path $Work 'renumber-seed'
$lateRepo = Join-Path $Work 'renumber-repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $lateOrigin
    Invoke-Git clone -q $lateOrigin $lateSeed
}
finally { Pop-Location }
Write-Text (Join-Path $lateSeed 'AGENTS.md') "# Demo`n`n## Landing`n`n- release: tag+release`n"
Write-Text (Join-Path $lateSeed 'CHANGELOG.md') "# Changelog`n`n## v0.1.0`n`n- First.`n"
Push-Location $lateSeed
try {
    Invoke-Git add AGENTS.md CHANGELOG.md
    Invoke-Git commit -q -m 'Add landing and changelog'
    Invoke-Git tag v0.1.0
    Invoke-Git push -q origin HEAD:refs/heads/main
    Invoke-Git push -q origin v0.1.0
}
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $lateOrigin $lateRepo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $lateRepo '.git/info/exclude'), "PLAN.md`n")
Push-Location $lateRepo
try { Invoke-Git switch -q -c worktree-late }
finally { Pop-Location }
Add-Commit $lateRepo 'late.txt' 'Plan step 1: Late'
$latePlan = Join-Path $lateRepo 'PLAN.md'
Write-Text $latePlan (New-PlanText 'x' (Get-Head $lateRepo))
$r = Test-State (Get-State $lateRepo) @{ release = 'v0.2.0'; renumber = '-'; next = 'ship-plan' }
Check 'renumber: a version newer than every tag and changelog heading is free' $r.Ok $r.Detail

Write-Text $latePlan ((New-PlanText 'x' (Get-Head $lateRepo)) -replace 'Release: v0\.2\.0', 'Release: v0.2.0-alpha')
$r = Test-State (Get-State $lateRepo) @{ renumber = 'invalid'; next = 'ship-plan' }
Check 'renumber: a Release: line with a prerelease label is invalid' $r.Ok $r.Detail
Write-Text $latePlan (New-PlanText 'x' (Get-Head $lateRepo))

Push-Location $lateRepo
try { Invoke-Git tag -a v0.2.0 -m v0.2.0 }
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ tag = 'local'; renumber = '-' }
Check 'renumber: a version tag only the clone has leaves the version free' $r.Ok $r.Detail
Push-Location $lateRepo
try { Invoke-Git remote set-url origin (Join-Path $Work 'no-such-origin.git') }
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ tag = 'unknown' }
Check 'tag: a tag origin can''t be asked about is unknown' $r.Ok $r.Detail
Push-Location $lateRepo
try { Invoke-Git remote set-url origin $lateOrigin; Invoke-Git tag -d v0.2.0 | Out-Null }
finally { Pop-Location }

Write-Text (Join-Path $lateSeed 'CHANGELOG.md') "# Changelog`n`n## v0.2.0`n`n- Second.`n`n## v0.1.0`n`n- First.`n"
Push-Location $lateSeed
try {
    Invoke-Git add CHANGELOG.md
    Invoke-Git commit -q -m 'Release 0.2.0'
    Invoke-Git push -q origin HEAD:refs/heads/main
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ renumber = 'v0.3.0'; next = 'ship-plan' }
Check 'renumber: a merged changelog heading at the plan''s version moves it a minor version on' $r.Ok $r.Detail
$r = Test-State (Get-State $lateRepo) @{ releasing = 'v0.2.0' }
Check 'releasing: a changelog heading on the default branch that origin has no tag for is the version it releases' $r.Ok $r.Detail

Push-Location $lateSeed
try {
    Invoke-Git tag v0.3.0
    Invoke-Git push -q origin v0.3.0
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ renumber = 'v0.4.0' }
Check 'renumber: a newer tag moves it past the tag' $r.Ok $r.Detail

Write-Text (Join-Path $lateSeed 'version.json') "{`n  `"version`": `"0.4.0-alpha`"`n}`n"
Push-Location $lateSeed
try {
    Invoke-Git add version.json
    Invoke-Git commit -q -m 'Set version 0.4.0'
    Invoke-Git push -q origin HEAD:refs/heads/main
}
finally { Pop-Location }
# A plan that holds a breaking change for a later major release sets version.json ahead of every tag while nothing is
# releasing.
$r = Test-State (Get-State $lateRepo) @{ releasing = '-'; renumber = 'v0.4.0' }
Check 'releasing: a version.json on the default branch ahead of every tag names no version, and the plan moves past the tags alone' $r.Ok $r.Detail
Push-Location $lateSeed
try {
    Invoke-Git rm -q version.json
    Invoke-Git commit -q -m 'Drop version.json'
    Invoke-Git push -q origin HEAD:refs/heads/main
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ releasing = '-'; renumber = 'v0.4.0' }
Check 'releasing: nothing once origin has a tag for every version the default branch names' $r.Ok $r.Detail

Write-Text $latePlan ((Get-Content -Raw $latePlan).Replace('Release: v0.2.0', 'Release: v0.2.1').Replace("`r`n", "`n"))
$r = Test-State (Get-State $lateRepo) @{ release = 'v0.2.1'; renumber = 'v0.3.1' }
Check 'renumber: a patch plan moves to the next patch' $r.Ok $r.Detail

# 18. An open pull request whose release another plan took.
$prOrigin = Join-Path $Work 'late-pr/github.com/origin.git'
Invoke-Git clone -q --bare $lateOrigin $prOrigin
Push-Location $lateRepo
try { Invoke-Git remote set-url origin $prOrigin }
finally { Pop-Location }
Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 9; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $lateRepo) }; base = @{ ref = 'main' } }) -Depth 3)
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    $r = Test-State (Get-State $lateRepo) @{ host = 'github'; pr = '9 OPEN'; renumber = 'v0.3.1'; next = 'ship-plan' }
    Check 'next: an open pull request whose release another plan took goes back to ship-plan' $r.Ok $r.Detail

    Write-Text $latePlan ((Get-Content -Raw $latePlan).Replace('Release: v0.2.1', 'Release: v0.3.1').Replace("`r`n", "`n"))
    $r = Test-State (Get-State $lateRepo) @{ pr = '9 OPEN'; renumber = '-'; next = 'wait pull request #9 is open: run ship-plan again once it merges' }
    Check 'next: an open pull request at a free version waits' $r.Ok $r.Detail

    # A project that keeps its entries in changelog.d/ names the version a merge releases only on the merged pull
    # request's Release: line. A body written on Windows ends its lines with CRLF. A merged pull request names its
    # merge commit, which the state script reads for a revert: here the commit origin's main is on.
    $lateMerge = "$(git -C $lateRepo rev-parse refs/remotes/origin/main)".Trim()
    $merged = @(
        @{ number = 11; state = 'closed'; merged_at = '2026-01-02T00:00:00Z'; merge_commit_sha = $lateMerge; base = @{ ref = 'main' }; body = "Adds a thing.`r`n`r`nRelease: v0.4.0`r`n" }
        @{ number = 12; state = 'closed'; merged_at = $null; base = @{ ref = 'main' }; body = "Release: v0.8.0`n" }
        @{ number = 13; state = 'closed'; merged_at = '2026-01-03T00:00:00Z'; base = @{ ref = 'release' }; body = "Release: v0.9.0`n" }
        @{ number = 14; state = 'closed'; merged_at = '2026-01-04T00:00:00Z'; base = @{ ref = 'main' }; body = "Release: v0.7.0-rc.1`n" }
    )
    Write-Text (Join-Path $bin 'merged.json') (ConvertTo-Json -InputObject $merged -Depth 3)
    $r = Test-State (Get-State $lateRepo) @{ pr = '9 OPEN'; releasing = 'v0.4.0'; renumber = 'v0.4.1'; next = 'ship-plan' }
    $mergedPathFile = Join-Path $bin 'merged-path.txt'
    $mergedPath = if (Test-Path -LiteralPath $mergedPathFile) { [IO.File]::ReadAllText($mergedPathFile) } else { '' }
    Check 'releasing: the Release: line of a pull request merged into the default branch names the version it releases before origin has its tag, and the plan moves past it' ($r.Ok -and $mergedPath -ceq 'repos/{owner}/{repo}/pulls?state=closed&base=main&sort=updated&direction=desc&per_page=20') "$($r.Detail); path: $mergedPath"
    # origin's tag for the version a merged pull request names. -NoFetch keeps the tag out of the clone.
    Invoke-Git -C $lateRepo push -q origin refs/remotes/origin/main:refs/tags/v0.4.0
    $r = Test-State (Get-State $lateRepo -NoFetch) @{ pr = '9 OPEN'; releasing = '-'; renumber = 'v0.4.1' }
    Check 'releasing: nothing once origin has the tag of the version a merged pull request''s Release: line names' $r.Ok $r.Detail
    Invoke-Git -C $lateRepo push -q origin :refs/tags/v0.4.0

    # An origin whose version tags have no v.
    $plainOrigin = Join-Path $Work 'late-plain/github.com/origin.git'
    Invoke-Git init -q --bare -b main $plainOrigin
    Invoke-Git -C $lateRepo push -q $plainOrigin refs/remotes/origin/main:refs/heads/main refs/remotes/origin/main:refs/tags/0.3.0
    Invoke-Git -C $lateRepo remote set-url origin $plainOrigin
    $r = Test-State (Get-State $lateRepo -NoFetch) @{ pr = '9 OPEN'; releasing = '0.4.0'; renumber = 'v0.4.1' }
    Check 'releasing: names its version without a v when origin''s version tags have none' $r.Ok $r.Detail
    Invoke-Git -C $lateRepo remote set-url origin $prOrigin

    # A merged pull request whose merge a later commit on the default branch reverted names no version it releases.
    $revertOrigin = Join-Path $Work 'late-revert/github.com/origin.git'
    Invoke-Git clone -q --bare $prOrigin $revertOrigin
    $revertSeed = Join-Path $Work 'late-revert-seed'
    Invoke-Git clone -q $revertOrigin $revertSeed
    Add-Commit $revertSeed 'reverted.txt' 'Reverted plan'
    $revertedMerge = Get-Head $revertSeed
    Invoke-Git -C $revertSeed revert --no-edit $revertedMerge
    Invoke-Git -C $revertSeed push -q origin HEAD:main
    Invoke-Git -C $lateRepo remote set-url origin $revertOrigin
    Write-Text (Join-Path $bin 'merged.json') (ConvertTo-Json -InputObject @(@{ number = 15; state = 'closed'; merged_at = '2026-01-05T00:00:00Z'; merge_commit_sha = $revertedMerge; base = @{ ref = 'main' }; body = "Release: v0.5.0`n" }) -Depth 3)
    $r = Test-State (Get-State $lateRepo) @{ releasing = '-' }
    Check 'releasing: a merged pull request whose merge a later commit on the default branch reverted names no version' $r.Ok $r.Detail
    Remove-Item -LiteralPath (Join-Path $bin 'merged.json')
    Invoke-Git -C $lateRepo remote set-url origin $prOrigin
    Invoke-Git -C $lateRepo fetch -q origin

    # A list of merged pull requests the script can't read: every line but releasing as with a list it read.
    function Get-OtherChange([hashtable]$State, [hashtable]$Read) {
        @(foreach ($key in $Read.Keys) { if ($key -ne 'releasing' -and "$($State[$key])" -cne "$($Read[$key])") { "$key='$($State[$key])' read '$($Read[$key])'" } })
    }
    Write-Text (Join-Path $bin 'merged.json') "[]`n"
    $readState = Get-State $lateRepo
    Remove-Item -LiteralPath (Join-Path $bin 'merged.json')
    $failedState = Get-State $lateRepo
    $changed = @(Get-OtherChange $failedState $readState)
    Check 'releasing: unknown for a list of merged pull requests gh api fails to read, with no other line changed' ($readState['releasing'] -ceq '-' -and $failedState['releasing'] -ceq 'unknown' -and $changed.Count -eq 0) "releasing='$($failedState['releasing'])' read '$($readState['releasing'])'; $($changed -join '; ')"
    Write-Text (Join-Path $bin 'merged.json') "not json`n"
    $textState = Get-State $lateRepo
    $changed = @(Get-OtherChange $textState $readState)
    Check 'releasing: unknown for a list of merged pull requests that isn''t JSON, with no other line changed' ($textState['releasing'] -ceq 'unknown' -and $changed.Count -eq 0) "releasing='$($textState['releasing'])'; $($changed -join '; ')"
    # A merged pull request whose merge commit the clone lacks: git rev-list can't read the history after it, so
    # whether a commit reverted it can't be told, and releasing is unknown, with no other line changed.
    Write-Text (Join-Path $bin 'merged.json') (ConvertTo-Json -InputObject @(@{ number = 16; state = 'closed'; merged_at = '2026-01-06T00:00:00Z'; merge_commit_sha = '0123456789abcdef0123456789abcdef01234567'; base = @{ ref = 'main' }; body = "Release: v0.5.0`n" }) -Depth 3)
    $missingState = Get-State $lateRepo
    $changed = @(Get-OtherChange $missingState $readState)
    Check 'releasing: unknown for a merged pull request whose merge commit git rev-list can''t read, with no other line changed' ($missingState['releasing'] -ceq 'unknown' -and $changed.Count -eq 0) "releasing='$($missingState['releasing'])'; $($changed -join '; ')"
    # A merged pull request whose merge commit sha is missing, or isn't the 40 lowercase hex digits GitHub writes and
    # a revert's message names, such as the upper-case form of a commit the clone has, which Git still reads: whether
    # a commit reverted its merge can't be told, so releasing is unknown, with no other line changed.
    $shaChanges = @(foreach ($sha in $null, $lateMerge.ToUpperInvariant()) {
            Write-Text (Join-Path $bin 'merged.json') (ConvertTo-Json -InputObject @(@{ number = 17; state = 'closed'; merged_at = '2026-01-07T00:00:00Z'; merge_commit_sha = $sha; base = @{ ref = 'main' }; body = "Release: v0.5.0`n" }) -Depth 3)
            $shaState = Get-State $lateRepo
            if ($shaState['releasing'] -cne 'unknown') { "merge_commit_sha='$sha': releasing='$($shaState['releasing'])'" }
            Get-OtherChange $shaState $readState | ForEach-Object { "merge_commit_sha='$sha': $_" }
        })
    Check 'releasing: unknown for a merged pull request whose merge commit sha is missing or isn''t 40 lowercase hex digits, with no other line changed' ($shaChanges.Count -eq 0) ($shaChanges -join '; ')
    Remove-Item -LiteralPath (Join-Path $bin 'merged.json')
}
finally { $env:PATH = $savedPath }

# 19. Keep a Changelog headings.
Push-Location $lateRepo
try { Invoke-Git remote set-url origin $lateOrigin }
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ 'changelog-format' = 'other'; 'changelog-version' = 'v0.1.0' }
Check 'changelog: a changelog without Keep a Changelog headings is other' $r.Ok $r.Detail

Write-Text (Join-Path $lateSeed 'CHANGELOG.md') "# Changelog`n`n## [Unreleased]`n`n## [0.4.0] - 2026-10-28`n`n### Added`n`n- Fourth.`n`n## v0.2.0`n`n- Second.`n`n[unreleased]: https://example.invalid/compare/v0.4.0...HEAD`n"
Push-Location $lateSeed
try {
    Invoke-Git add CHANGELOG.md
    Invoke-Git commit -q -m 'Release 0.4.0'
    Invoke-Git push -q origin HEAD:refs/heads/main
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo) @{ release = 'v0.3.1'; renumber = 'v0.4.1' }
Check 'renumber: a Keep a Changelog heading on the default branch moves the plan past it' $r.Ok $r.Detail

$lateLog = Join-Path $lateRepo 'CHANGELOG.md'
Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n## [0.3.1] - 2026-10-28`n`n### Fixed`n`n- Third.`n"
$r = Test-State (Get-State $lateRepo) @{ 'changelog-format' = 'keep-a-changelog'; 'changelog-version' = 'v0.3.1' }
Check 'changelog: reads the newest Keep a Changelog release with the plan''s prefix' $r.Ok $r.Detail

Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n## [$([char]0x0661).4.0] - 2026-10-29`n`n### Fixed`n`n- Other digits.`n`n## [0.3.1] - 2026-10-28`n`n### Fixed`n`n- Third.`n"
$r = Test-State (Get-State $lateRepo) @{ 'changelog-format' = 'keep-a-changelog'; 'changelog-version' = 'v0.3.1' }
Check 'changelog: a heading in other digits is no release' $r.Ok $r.Detail

Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- Coming.`n"
$r = Test-State (Get-State $lateRepo) @{ 'changelog-format' = 'keep-a-changelog'; 'changelog-version' = '-'; 'changelog-duplicates' = '-' }
Check 'changelog: an Unreleased section alone is no release' $r.Ok $r.Detail

Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- A.`n`n### Changed`n`n- B.`n`n### Changed`n`n- C.`n`n## [0.3.1] - 2026-10-28`n`n### Fixed`n`n- D.`n`n### Fixed`n`n- E.`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-duplicates' = '[Unreleased] Changed, [0.3.1] Fixed' }
Check 'changelog: names each heading a section has more than once' $r.Ok $r.Detail

Remove-Item -LiteralPath $lateLog
$r = Test-State (Get-State $lateRepo) @{ 'changelog-format' = 'missing'; 'changelog-version' = '-'; 'changelog-duplicates' = '-' }
Check 'changelog: a missing changelog' $r.Ok $r.Detail

$lateEntries = Join-Path $lateRepo 'changelog.d'
$lateEntriesReadme = Join-Path $lateEntries 'README.md'
New-Item -ItemType Directory -Path $lateEntries | Out-Null
Write-Text $lateEntriesReadme "# Changelog entries`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-entries' = 'files' }
Check 'changelog-entries: changelog.d/README.md without a changelog is files' $r.Ok $r.Detail

Write-Text $lateLog "# Changes`n`n## 0.1.0`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-format' = 'other'; 'changelog-entries' = 'changelog' }
Check 'changelog-entries: a changelog of format other is changelog, whatever changelog.d holds' $r.Ok $r.Detail
Remove-Item -LiteralPath $lateLog

Remove-Item -LiteralPath $lateEntries -Recurse
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-entries' = 'changelog' }
Check 'changelog-entries: no changelog.d/README.md is changelog' $r.Ok $r.Detail

$lateVersion = Join-Path $lateRepo 'version.json'
Write-Text $lateVersion "{ `"version`": `"0.3.1`" }`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'version-file' = 'match' }
Check 'version-file: version.json at the plan''s Release: version matches' $r.Ok $r.Detail

Write-Text $lateVersion "{ `"version`": `"0.3.0`" }`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'version-file' = 'mismatch 0.3.0' }
Check 'version-file: version.json at another version names it' $r.Ok $r.Detail

Write-Text $lateVersion "not json`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'version-file' = 'mismatch unreadable' }
Check 'version-file: a version.json that isn''t JSON is mismatch unreadable' $r.Ok $r.Detail

$versionPlanText = [IO.File]::ReadAllText($latePlan)
Write-Text $latePlan ($versionPlanText -replace '(?m)^Release: .*\r?\n', '')
$r = Test-State (Get-State $lateRepo -NoFetch) @{ release = '-'; 'version-file' = '-' }
Check 'version-file: a plan without a Release: line is -' $r.Ok $r.Detail
Write-Text $latePlan $versionPlanText

Remove-Item -LiteralPath $lateVersion
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'version-file' = '-' }
Check 'version-file: no version.json is -' $r.Ok $r.Detail

# 19b. The entries a release plan leaves in its PublicAPI.Unshipped.txt files. Before 1.0 the whole surface may stay
# in PublicAPI.Unshipped.txt (the template's ADR-0131), so the count is for a Release: version of 1.0.0 or later.
$apiPlanText = [IO.File]::ReadAllText($latePlan)
$stablePlanText = $apiPlanText -replace '(?m)^Release: [^\r\n]*', 'Release: v1.0.0'
Write-Text $latePlan $stablePlanText
$lateApi = Join-Path $lateRepo 'src/Lib'
New-Item -ItemType Directory -Force (Join-Path $lateRepo 'build'), (Join-Path $lateApi 'bin'), (Join-Path $lateRepo 'src/Other') | Out-Null
Write-Text (Join-Path $lateRepo 'build/Update-PublicApi.ps1') "exit 0`n"
Write-Text (Join-Path $lateRepo '.gitignore') "bin/`n"
Write-Text (Join-Path $lateApi 'PublicAPI.Unshipped.txt') "#nullable enable`nLib.A() -> void`n`n*REMOVED*Lib.B() -> void`n"
Write-Text (Join-Path $lateApi 'bin/PublicAPI.Unshipped.txt') "#nullable enable`nLib.Ignored() -> void`n"
Write-Text (Join-Path $lateRepo 'src/Other/PublicAPI.Unshipped.txt') "#nullable enable`nOther.C.get -> int`n"
Write-Text (Join-Path $lateRepo 'src/Other/PublicAPI.Shipped.txt') "#nullable enable`nOther.D() -> void`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'unshipped-api' = '3' }
Check 'unshipped-api: counts the entries of every PublicAPI.Unshipped.txt outside an ignored folder, without blank lines or #nullable enable' $r.Ok $r.Detail

Write-Text $latePlan ($apiPlanText -replace '(?m)^Release: [^\r\n]*', 'Release: v0.9.0')
$r = Test-State (Get-State $lateRepo -NoFetch) @{ release = 'v0.9.0'; 'unshipped-api' = '-' }
Check 'unshipped-api: a Release: version below 1.0.0 is -, since the whole surface may stay in PublicAPI.Unshipped.txt before 1.0' $r.Ok $r.Detail
Write-Text $latePlan $stablePlanText

Write-Text (Join-Path $lateApi 'PublicAPI.Unshipped.txt') "#nullable enable`n"
Write-Text (Join-Path $lateRepo 'src/Other/PublicAPI.Unshipped.txt') "#nullable enable`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'unshipped-api' = '0' }
Check 'unshipped-api: 0 once every PublicAPI.Unshipped.txt holds only #nullable enable' $r.Ok $r.Detail

Write-Text $latePlan ($apiPlanText -replace '(?m)^Release: .*\r?\n', '')
$r = Test-State (Get-State $lateRepo -NoFetch) @{ release = '-'; 'unshipped-api' = '-' }
Check 'unshipped-api: a plan without a Release: line is -' $r.Ok $r.Detail
Write-Text $latePlan $stablePlanText

Remove-Item -LiteralPath (Join-Path $lateRepo 'build') -Recurse -Force
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'unshipped-api' = '-' }
Check 'unshipped-api: no build/Update-PublicApi.ps1 is -' $r.Ok $r.Detail
Remove-Item -LiteralPath (Join-Path $lateRepo 'src'), (Join-Path $lateRepo '.gitignore') -Recurse -Force
Write-Text $latePlan $apiPlanText

$apiFunctions = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in 'Read-Lines', 'ConvertTo-PlanVersion', 'Get-UnshippedApi' }, $true)
foreach ($apiFunction in $apiFunctions) { . ([scriptblock]::Create($apiFunction.Extent.Text)) }
$noGit = Join-Path $Work 'unshipped-no-git'
New-Item -ItemType Directory -Force (Join-Path $noGit 'build') | Out-Null
Write-Text (Join-Path $noGit 'build/Update-PublicApi.ps1') "exit 0`n"
Write-Text (Join-Path $noGit '.git') "gitdir: no-such-folder`n"
$answer = Get-UnshippedApi $noGit 'v1.2.0'
# Get-UnshippedApi's git call fails on purpose: don't let its exit code leak into the next section.
$global:LASTEXITCODE = 0
Check 'unshipped-api: unknown when Git can''t list the files' ($answer -eq 'unknown') "answer='$answer'"

$unreadable = Join-Path $Work 'unshipped-unreadable'
New-Item -ItemType Directory -Force (Join-Path $unreadable 'build') | Out-Null
Invoke-Git init -q -b main $unreadable
Write-Text (Join-Path $unreadable 'build/Update-PublicApi.ps1') "exit 0`n"
Write-Text (Join-Path $unreadable 'PublicAPI.Unshipped.txt') "#nullable enable`nLib.A() -> void`n"
# Read-Lines fails, as it does for a file Get-UnshippedApi can't read: the real function is put back right after.
function Read-Lines([string]$File) { throw "Can't read $File." }
$answer = Get-UnshippedApi $unreadable 'v1.2.0'
foreach ($apiFunction in $apiFunctions) { . ([scriptblock]::Create($apiFunction.Extent.Text)) }
Check 'unshipped-api: unknown when a PublicAPI.Unshipped.txt can''t be read' ($answer -eq 'unknown') "answer='$answer'"

$crlf = Join-Path $Work 'unshipped-crlf'
New-Item -ItemType Directory -Force (Join-Path $crlf 'build') | Out-Null
Invoke-Git init -q -b main $crlf
Write-Text (Join-Path $crlf 'build/Update-PublicApi.ps1') "exit 0`n"
# Write-Text writes LF, so the file a Windows checkout can leave with CRLF line endings is written as it is.
Set-Content -LiteralPath (Join-Path $crlf 'PublicAPI.Unshipped.txt') -Value "#nullable enable`r`nLib.A() -> void`r`n`r`nLib.B() -> void`r`n" -NoNewline
$answer = Get-UnshippedApi $crlf 'v1.2.0'
Check 'unshipped-api: counts a PublicAPI.Unshipped.txt with CRLF line endings as one with LF' ($answer -eq '2') "answer='$answer'"

$missing = Join-Path $Work 'unshipped-missing'
New-Item -ItemType Directory -Force (Join-Path $missing 'build'), (Join-Path $missing 'src/A'), (Join-Path $missing 'src/B') | Out-Null
Invoke-Git init -q -b main $missing
Write-Text (Join-Path $missing 'build/Update-PublicApi.ps1') "exit 0`n"
Write-Text (Join-Path $missing 'src/A/PublicAPI.Unshipped.txt') "#nullable enable`nA.One() -> void`n"
Write-Text (Join-Path $missing 'src/B/PublicAPI.Unshipped.txt') "#nullable enable`nB.Two() -> void`nB.Three() -> void`n"
Invoke-Git -C $missing add -- build src
# Git still lists a tracked file deleted from the working tree, which the count leaves out.
Remove-Item -LiteralPath (Join-Path $missing 'src/B/PublicAPI.Unshipped.txt')
$answer = Get-UnshippedApi $missing 'v1.2.0'
Check 'unshipped-api: leaves out a PublicAPI.Unshipped.txt Git lists that is gone from the working tree' ($answer -eq '1') "answer='$answer'"
$answer = Get-UnshippedApi $missing 'next'
Check 'unshipped-api: a Release: value that is not a version is -' ($answer -eq '-') "answer='$answer'"

# 20. Version tags without a changelog section.
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-backfill' = 'v0.1.0' }
Check 'backfill: a missing changelog names the tag merged into HEAD, not a later one' $r.Ok $r.Detail

Push-Location $lateRepo
try {
    Invoke-Git tag v0.1.1
    Invoke-Git tag 0.1.2
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-backfill' = 'v0.1.0..0.1.2' }
Check 'backfill: names the oldest and the newest tag without a section' $r.Ok $r.Detail

Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n## [0.1.2] - 2026-10-28`n`n- Third.`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-backfill' = 'v0.1.0..v0.1.1' }
Check 'backfill: a changelog started mid-history names the older tags' $r.Ok $r.Detail

Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n## [0.1.2] - 2026-10-28`n`n## v0.1.1`n`n## [0.1.0] - 2026-10-01 [YANKED]`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-backfill' = '-' }
Check 'backfill: every tag merged into HEAD has a section' $r.Ok $r.Detail

New-Item -ItemType Directory -Path $lateEntries | Out-Null
Write-Text $lateEntriesReadme "# Changelog entries`n"
Push-Location $lateRepo
try {
    Invoke-Git add changelog.d/README.md
    Invoke-Git commit -q -m 'Entry files' -- changelog.d/README.md
    Invoke-Git tag v0.1.3
}
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'changelog-backfill' = '-' }
Check 'backfill: a tag whose release kept its entries in files needs no section' $r.Ok $r.Detail
Push-Location $lateRepo
try {
    Invoke-Git tag -d v0.1.3 | Out-Null
    Invoke-Git reset -q --soft HEAD~1
    Invoke-Git rm -q --cached changelog.d/README.md
}
finally { Pop-Location }
Remove-Item -LiteralPath $lateEntries -Recurse

# 20b. A pre-release project.
$lateAgentsText = [IO.File]::ReadAllText((Join-Path $lateRepo 'AGENTS.md'))
$lateLogText = [IO.File]::ReadAllText($lateLog)
$latePlanText = [IO.File]::ReadAllText($latePlan)

Write-Text (Join-Path $lateRepo 'AGENTS.md') ($lateAgentsText + "- pre-release: untracked`n")
Remove-Item -LiteralPath $lateLog
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'yes'; 'changelog-backfill' = '-' }
$landing = (Get-State $lateRepo -NoFetch)['landing']
Check 'pre-release: untracked without a stable tag is pre-release, and its tags below 1.0.0 need no changelog section' ($r.Ok -and $landing -like '* pre-release=untracked *') "$($r.Detail) landing='$landing'"

Push-Location $lateRepo
try { Invoke-Git tag v1.0.0 }
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'no'; 'changelog-backfill' = 'v1.0.0' }
Check 'pre-release: a stable tag merged into HEAD ends it, and the backfill counts the stable tag' $r.Ok $r.Detail
Write-Text (Join-Path $lateRepo 'AGENTS.md') ($lateAgentsText + "- pre-release: tracked`n")
Write-Text $lateLog "# Changelog`n`n## [Unreleased]`n`n## [1.0.0] - 2026-12-01`n"
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'no'; 'changelog-backfill' = '-' }
Check 'changelog-backfill: once the oldest release section is a stable version, a tag below 1.0.0 needs none, also when tracked' $r.Ok $r.Detail
Remove-Item -LiteralPath $lateLog
Write-Text (Join-Path $lateRepo 'AGENTS.md') ($lateAgentsText + "- pre-release: untracked`n")

Push-Location $lateRepo
try { Invoke-Git tag -d v1.0.0 | Out-Null }
finally { Pop-Location }
Push-Location $lateRepo
try { Invoke-Git tag 1.0.0 }
finally { Pop-Location }
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'no'; 'changelog-backfill' = '1.0.0' }
Check 'pre-release: a stable tag without a leading v ends it too' $r.Ok $r.Detail
Push-Location $lateRepo
try { Invoke-Git tag -d 1.0.0 | Out-Null }
finally { Pop-Location }

Write-Text $latePlan $latePlanText.Replace('Release: v0.3.1', 'Release: v1.0.0')
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'no' }
Check 'pre-release: a plan that releases the first stable version is not pre-release' $r.Ok $r.Detail
Write-Text $latePlan $latePlanText

Write-Text (Join-Path $lateRepo 'AGENTS.md') ($lateAgentsText + "- pre-release: maybe`n")
$r = Test-State (Get-State $lateRepo -NoFetch) @{ 'in-pre-release' = 'no' }
$landing = (Get-State $lateRepo -NoFetch)['landing']
Check 'pre-release: another value prints as invalid and is not pre-release' ($r.Ok -and $landing -like '* pre-release=invalid *') "$($r.Detail) landing='$landing'"

Write-Text (Join-Path $lateRepo 'AGENTS.md') $lateAgentsText
Write-Text $lateLog $lateLogText

# 21. Files that conflict with the default branch.
$cOrigin = Join-Path $Work 'conflict/github.com/origin.git'
$cSeed = Join-Path $Work 'conflict/seed'
$cRepo = Join-Path $Work 'conflict/repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $cOrigin
    Invoke-Git clone -q $cOrigin $cSeed
}
finally { Pop-Location }
Add-Commit $cSeed 'shared.txt' 'Add shared'
Push-Location $cSeed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $cOrigin $cRepo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $cRepo '.git/info/exclude'), "PLAN.md`n")
Push-Location $cRepo
try { Invoke-Git switch -q -c worktree-conflict }
finally { Pop-Location }
Write-Text (Join-Path $cRepo 'shared.txt') "plan`n"
Push-Location $cRepo
try { Invoke-Git add shared.txt; Invoke-Git commit -q -m 'Plan step 1: Change shared' }
finally { Pop-Location }
$cPlan = Join-Path $cRepo 'PLAN.md'
Write-Text $cPlan (New-PlanText 'x' (Get-Head $cRepo))
Write-Text (Join-Path $bin 'pr.json') '[]'
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    $r = Test-State (Get-State $cRepo) @{ host = 'github'; behind = '0'; conflicts = 'none'; next = 'ship-plan' }
    Check 'conflicts: a branch level with the default branch merges cleanly' $r.Ok $r.Detail

    Add-Commit $cSeed 'other.txt' 'Add other'
    Push-Location $cSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $r = Test-State (Get-State $cRepo) @{ behind = '1'; conflicts = 'none'; next = 'ship-plan' }
    Check 'conflicts: a default branch that changed other files merges cleanly' $r.Ok $r.Detail

    New-Item -ItemType Directory -Force (Join-Path $cSeed 'docs') | Out-Null
    Write-Text (Join-Path $cSeed 'shared.txt') "main`n"
    Write-Text (Join-Path $cSeed 'docs/new file.md') "main`n"
    Push-Location $cSeed
    try {
        Invoke-Git add shared.txt 'docs/new file.md'
        Invoke-Git commit -q -m 'Change shared and add new file'
        Invoke-Git push -q origin HEAD:refs/heads/main
    }
    finally { Pop-Location }
    New-Item -ItemType Directory -Force (Join-Path $cRepo 'docs') | Out-Null
    Write-Text (Join-Path $cRepo 'docs/new file.md') "plan`n"
    Push-Location $cRepo
    try { Invoke-Git add 'docs/new file.md'; Invoke-Git commit -q -m 'Plan step 2: Add new file' }
    finally { Pop-Location }
    Write-Text $cPlan (New-PlanText 'x' (Get-Head $cRepo))
    $r = Test-State (Get-State $cRepo) @{ conflicts = 'docs/new file.md, shared.txt'; next = 'ship-plan' }
    Check 'conflicts: names each file that conflicts, in path order' $r.Ok $r.Detail

    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 4; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $cRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $cRepo) @{ pr = '4 OPEN'; renumber = '-'; conflicts = 'docs/new file.md, shared.txt'; next = 'ship-plan' }
    Check 'next: an open pull request that conflicts with the default branch goes back to ship-plan' $r.Ok $r.Detail

    Push-Location $cRepo
    try {
        git merge --no-commit --no-ff origin/main 2>$null | Out-Null
        Write-Text (Join-Path $cRepo 'shared.txt') "both`n"
        Write-Text (Join-Path $cRepo 'docs/new file.md') "both`n"
        Invoke-Git add shared.txt 'docs/new file.md'
        Invoke-Git commit -q -m 'Plan step 3: Merge main in'
    }
    finally { Pop-Location }
    Write-Text $cPlan (New-PlanText 'x' (Get-Head $cRepo))
    $r = Test-State (Get-State $cRepo) @{ pr = '4 OPEN'; conflicts = 'none'; next = 'ship-plan' }
    Check 'next: an open pull request that lacks commits HEAD has goes back to ship-plan, which pushes them' $r.Ok $r.Detail

    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 4; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $cRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $cRepo) @{ conflicts = 'none'; next = 'wait pull request #4 is open: run ship-plan again once it merges' }
    Check 'conflicts: none once the default branch is merged in' $r.Ok $r.Detail

    Push-Location $cSeed
    try {
        $lone = (Invoke-Git commit-tree 'HEAD^{tree}' -m 'Unrelated root' | Out-String).Trim()
        Invoke-Git push -q --force origin "${lone}:refs/heads/main"
    }
    finally { Pop-Location }
    $r = Test-State (Get-State $cRepo) @{ conflicts = 'unknown'; next = 'wait pull request #4 is open: run ship-plan again once it merges' }
    Check 'conflicts: unknown when git merge-tree cannot merge the default branch' $r.Ok $r.Detail

    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 4; state = 'OPEN'; mergeCommit = $null; head = @{ sha = ('e' * 40) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $cRepo -NoFetch) @{ pr = '4 OPEN'; next = 'none Git can''t tell whether pull request #4 holds this branch''s commits: run git fetch origin, then this command again' }
    Check 'next: an open pull request whose head this clone lacks names neither ship-plan nor wait' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

# 21b. Decision records whose number another plan took.
$dOrigin = Join-Path $Work 'decision/github.com/origin.git'
$dSeed = Join-Path $Work 'decision/seed'
$dRepo = Join-Path $Work 'decision/repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $dOrigin
    Invoke-Git clone -q $dOrigin $dSeed
}
finally { Pop-Location }
New-Item -ItemType Directory -Force (Join-Path $dSeed 'docs/decisions') | Out-Null
Add-Commit $dSeed 'docs/decisions/1000-first.md' 'Add the first record'
Push-Location $dSeed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $dOrigin $dRepo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $dRepo '.git/info/exclude'), "PLAN.md`n")
Push-Location $dRepo
try { Invoke-Git switch -q -c worktree-decision }
finally { Pop-Location }
Add-Commit $dRepo 'docs/decisions/1001-plan.md' 'Plan step 1: Add a record'
Add-Commit $dRepo 'docs/decisions/1002-second.md' 'Plan step 2: Add a second record'
$dPlan = Join-Path $dRepo 'PLAN.md'
Write-Text $dPlan (New-PlanText 'x' (Get-Head $dRepo))
Write-Text (Join-Path $bin 'pr.json') '[]'
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    Add-Commit $dSeed 'other.txt' 'Add other'
    Push-Location $dSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $r = Test-State (Get-State $dRepo) @{ host = 'github'; behind = '1'; 'decision-renumber' = 'none' }
    Check 'decision-renumber: none while no record on the default branch has the number of one the plan adds' $r.Ok $r.Detail

    Add-Commit $dSeed 'docs/decisions/1001-other.md' 'Add another plan''s record'
    Add-Commit $dSeed 'docs/decisions/1002-another.md' 'Add another plan''s second record'
    Push-Location $dSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $r = Test-State (Get-State $dRepo) @{ 'decision-renumber' = 'docs/decisions/1001-plan.md=1003, docs/decisions/1002-second.md=1004'; conflicts = 'none'; next = 'ship-plan' }
    Check 'decision-renumber: names each record the plan adds whose number the default branch took, with the lowest number neither side uses' $r.Ok $r.Detail

    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 5; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $dRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $dRepo) @{ pr = '5 OPEN'; renumber = '-'; conflicts = 'none'; next = 'ship-plan' }
    Check 'next: an open pull request whose decision record number another plan took goes back to ship-plan' $r.Ok $r.Detail

    Push-Location $dRepo
    try {
        Invoke-Git mv docs/decisions/1001-plan.md docs/decisions/1003-plan.md
        Invoke-Git mv docs/decisions/1002-second.md docs/decisions/1004-second.md
        Invoke-Git commit -q -m 'Plan step 3: Renumber the records'
    }
    finally { Pop-Location }
    Write-Text $dPlan (New-PlanText 'x' (Get-Head $dRepo))
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 5; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $dRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $dRepo) @{ 'decision-renumber' = 'none'; next = 'wait pull request #5 is open: run ship-plan again once it merges' }
    Check 'decision-renumber: none once the plan renumbers its records' $r.Ok $r.Detail

    $function = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-DecisionRenumber' }, $true) | Select-Object -First 1
    . ([scriptblock]::Create($function.Extent.Text))

    Add-Commit $dSeed 'docs/decisions/0000-template.md' 'Add a template record'
    Push-Location $dSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    Push-Location $dRepo
    try {
        Invoke-Git fetch -q origin
        Add-Commit $dRepo 'docs/decisions/0000-plan-template.md' 'Plan step 4: Add a template record'
        $answer = Get-DecisionRenumber 'main'
    }
    finally { Pop-Location }
    Check 'decision-renumber: a record numbered 0000 is never renumbered, whatever the default branch holds' ($answer -eq 'none') "answer='$answer'"

    New-Item -ItemType Directory -Force (Join-Path $dRepo 'docs/decisions/new') | Out-Null
    Push-Location $dRepo
    try {
        Add-Commit $dRepo 'docs/decisions/new/1001-x.md' 'Plan step 5: Add a record in a new folder'
        $answer = Get-DecisionRenumber 'main'
    }
    finally { Pop-Location }
    Check 'decision-renumber: a record in a folder the default branch lacks has no collision' ($answer -eq 'none') "answer='$answer'"

    Push-Location $dRepo
    try { $answer = Get-DecisionRenumber 'no-such-branch' }
    finally { Pop-Location }
    Check 'decision-renumber: unknown when Git can''t find where the branch left the default branch' ($answer -eq 'unknown') "answer='$answer'"

    # A default branch whose docs/decisions tree is missing, so origin's copy of a record's folder can't be read.
    Push-Location $dRepo
    try {
        $gone = '1' * 40
        $docs = New-MissingTree $dRepo "040000 tree $gone`tdecisions"
        $root = New-MissingTree $dRepo "040000 tree $docs`tdocs"
        $broken = git commit-tree $root -p origin/main -m 'A tree with a missing folder'
        git update-ref refs/remotes/origin/broken $broken
        $answer = Get-DecisionRenumber 'broken'
    }
    finally {
        git update-ref -d refs/remotes/origin/broken
        Pop-Location
    }
    Check 'decision-renumber: unknown when origin''s copy of a record''s folder can''t be read' ($answer -eq 'unknown') "answer='$answer'"

    Add-Commit $dSeed 'docs/decisions/1005-other.md.jinja' 'Add another plan''s Jinja record'
    Push-Location $dSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    Push-Location $dRepo
    try {
        Invoke-Git fetch -q origin
        Add-Commit $dRepo 'docs/decisions/1005-plan.md.jinja' 'Plan step 6: Add a Jinja record'
        $answer = Get-DecisionRenumber 'main'
    }
    finally { Pop-Location }
    Check 'decision-renumber: a record kept as a .md.jinja file whose number another plan''s .md.jinja record took is named' ("$answer".Contains('docs/decisions/1005-plan.md.jinja=1006')) "answer='$answer'"
    # Get-DecisionRenumber's git calls fail on purpose above (no-such-branch, broken): don't let their exit code leak into the next section.
    $global:LASTEXITCODE = 0
}
finally { $env:PATH = $savedPath }

# 21b2. A record the plan renames under its own number: the default branch's record of that number is the one the plan
# deletes, so only another plan's record can collide with it.
$nOrigin = Join-Path $Work 'rename/github.com/origin.git'
$nSeed = Join-Path $Work 'rename/seed'
$nRepo = Join-Path $Work 'rename/repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $nOrigin
    Invoke-Git clone -q $nOrigin $nSeed
}
finally { Pop-Location }
New-Item -ItemType Directory -Force (Join-Path $nSeed 'docs/decisions') | Out-Null
Add-Commit $nSeed 'docs/decisions/1000-old-title.md' 'Add the first record'
Push-Location $nSeed
try { Invoke-Git push -q origin HEAD:refs/heads/main }
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $nOrigin $nRepo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $nRepo '.git/info/exclude'), "PLAN.md`n")
Push-Location $nRepo
try {
    Invoke-Git switch -q -c worktree-rename
    Invoke-Git mv docs/decisions/1000-old-title.md docs/decisions/1000-new-title.md
    Write-Text (Join-Path $nRepo 'docs/decisions/1000-new-title.md') "The record, rewritten in place.`n"
    Invoke-Git add docs/decisions/1000-new-title.md
    Invoke-Git commit -q -m 'Plan step 1: Rewrite the record'
}
finally { Pop-Location }
Write-Text (Join-Path $nRepo 'PLAN.md') (New-PlanText 'x' (Get-Head $nRepo))
Write-Text (Join-Path $bin 'pr.json') '[]'
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    Add-Commit $nSeed 'other.txt' 'Add other'
    Push-Location $nSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $r = Test-State (Get-State $nRepo) @{ 'decision-renumber' = 'none' }
    Check 'decision-renumber: none for a record the plan renames' $r.Ok $r.Detail

    Add-Commit $nSeed 'docs/decisions/1000-other.md' 'Add another plan''s record'
    Push-Location $nSeed
    try { Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $r = Test-State (Get-State $nRepo) @{ 'decision-renumber' = 'docs/decisions/1000-new-title.md=1001' }
    Check 'decision-renumber: names a renamed record once another plan''s record takes its number' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

# 21c. Answers a plan changed while the default branch took a template update.
$aOrigin = Join-Path $Work 'answers/github.com/origin.git'
$aSeed = Join-Path $Work 'answers/seed'
$aRepo = Join-Path $Work 'answers/repo'
function New-AnswersText([string]$Commit, [string]$UsesNode) {
    "_commit: $Commit`n_src_path: gh:NCodeGroup/project-template`nuses_node: $UsesNode`n"
}
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $aOrigin
    Invoke-Git clone -q $aOrigin $aSeed
}
finally { Pop-Location }
Push-Location $aSeed
try {
    Write-Text (Join-Path $aSeed '.copier-answers.yml') (New-AnswersText 'v0.1.0' 'false')
    Invoke-Git add .copier-answers.yml
    Invoke-Git commit -q -m 'Add the answers'
    Invoke-Git push -q origin HEAD:refs/heads/main
}
finally { Pop-Location }
Push-Location $Work
try { Invoke-Git clone -q $aOrigin $aRepo }
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $aRepo '.git/info/exclude'), "PLAN.md`n")
Push-Location $aRepo
try {
    Invoke-Git switch -q -c worktree-answers
    Write-Text (Join-Path $aRepo '.copier-answers.yml') (New-AnswersText 'v0.1.0' 'true')
    Invoke-Git add .copier-answers.yml
    Invoke-Git commit -q -m 'Plan step 1: Turn uses_node on'
}
finally { Pop-Location }
$aPlan = Join-Path $aRepo 'PLAN.md'
Write-Text $aPlan (New-PlanText 'x' (Get-Head $aRepo))
Write-Text (Join-Path $bin 'pr.json') '[]'
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    $r = Test-State (Get-State $aRepo) @{ host = 'github'; rerender = 'none' }
    Check 'rerender: none while the default branch keeps the template version the plan branched from' $r.Ok $r.Detail

    Push-Location $aSeed
    try {
        Write-Text (Join-Path $aSeed '.copier-answers.yml') (New-AnswersText 'v0.2.0' 'false')
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Update the template'
        Invoke-Git push -q origin HEAD:refs/heads/main
    }
    finally { Pop-Location }
    $r = Test-State (Get-State $aRepo) @{ rerender = 'v0.2.0'; conflicts = 'none'; next = 'ship-plan' }
    Check 'rerender: names the version the default branch took when the plan changed another answer' $r.Ok $r.Detail

    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 6; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $aRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $aRepo) @{ pr = '6 OPEN'; rerender = 'v0.2.0'; next = 'ship-plan' }
    Check 'next: an open pull request whose answers must be rendered again at the default branch version goes back to ship-plan' $r.Ok $r.Detail

    Push-Location $aRepo
    try {
        Invoke-Git fetch -q origin
        Invoke-Git merge -q --no-ff -m 'Plan step 2: Merge origin/main in' origin/main
    }
    finally { Pop-Location }
    Write-Text $aPlan (New-PlanText 'x' (Get-Head $aRepo))
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 6; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $aRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $aRepo) @{ rerender = 'none'; next = 'wait pull request #6 is open: run ship-plan again once it merges' }
    Check 'rerender: none once the plan merged the default branch in' $r.Ok $r.Detail

    Push-Location $aRepo
    try {
        Invoke-Git switch -q -c worktree-update origin/main~1
        Write-Text (Join-Path $aRepo '.copier-answers.yml') (New-AnswersText 'v0.3.0' 'false')
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Plan step 1: Update the template'
    }
    finally { Pop-Location }
    Write-Text $aPlan (New-PlanText 'x' (Get-Head $aRepo))
    $r = Test-State (Get-State $aRepo) @{ rerender = 'none' }
    Check 'rerender: none for a template update, which moves _commit itself' $r.Ok $r.Detail

    Push-Location $aRepo
    try {
        Invoke-Git fetch -q origin
        Invoke-Git switch -q -c worktree-shape origin/main
        Write-Text (Join-Path $aRepo '.copier-answers.yml') (New-AnswersText 'v0.2.0' 'true')
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Plan step 1: Turn uses_node on'
    }
    finally { Pop-Location }
    Write-Text $aPlan (New-PlanText 'x' (Get-Head $aRepo))
    Push-Location $aSeed
    try {
        Write-Text (Join-Path $aSeed '.copier-answers.yml') (New-AnswersText '-v0.4.0' 'false')
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Name a version that is not one'
        Invoke-Git push -q origin HEAD:refs/heads/main
    }
    finally { Pop-Location }
    Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @(@{ number = 7; state = 'OPEN'; mergeCommit = $null; head = @{ sha = (Get-Head $aRepo) }; base = @{ ref = 'main' } }) -Depth 3)
    $r = Test-State (Get-State $aRepo) @{ pr = '7 OPEN'; rerender = 'unknown'; next = 'wait pull request #7 is open: run ship-plan again once it merges' }
    Check 'rerender: unknown, never a version, when the default branch _commit is not shaped like one' $r.Ok $r.Detail

    Push-Location $aSeed
    try {
        Write-Text (Join-Path $aSeed '.copier-answers.yml') "_src_path: gh:NCodeGroup/project-template`nuses_node: false`n"
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Drop the _commit line'
        Invoke-Git push -q origin HEAD:refs/heads/main
    }
    finally { Pop-Location }
    $r = Test-State (Get-State $aRepo) @{ rerender = 'none' }
    Check 'rerender: none when the default branch answers file has no _commit line' $r.Ok $r.Detail

    Push-Location $aSeed
    try {
        Invoke-Git rm -q .copier-answers.yml
        Invoke-Git commit -q -m 'Delete the answers file'
        Invoke-Git push -q origin HEAD:refs/heads/main
    }
    finally { Pop-Location }
    $r = Test-State (Get-State $aRepo) @{ rerender = 'none' }
    Check 'rerender: none when the default branch has no answers file' $r.Ok $r.Detail

    Push-Location $aRepo
    try {
        Invoke-Git switch -q --orphan worktree-orphan
        Write-Text (Join-Path $aRepo '.copier-answers.yml') (New-AnswersText 'v0.1.0' 'true')
        Invoke-Git add .copier-answers.yml
        Invoke-Git commit -q -m 'Plan step 1: Start over'
    }
    finally { Pop-Location }
    Write-Text $aPlan (New-PlanText 'x' (Get-Head $aRepo))
    $r = Test-State (Get-State $aRepo) @{ rerender = 'unknown' }
    Check 'rerender: unknown when the branch shares no commit with the default branch' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

# 22. The plan an /address-feedback run leaves, which names its pull request on a Pull request: line.
$fOrigin = Join-Path $Work 'feedback/github.com/origin.git'
$fRepo = Join-Path $Work 'feedback/repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $fOrigin
    Invoke-Git clone -q $fOrigin $fRepo
}
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $fRepo '.git/info/exclude'), "PLAN.md`n")
Add-Commit $fRepo 'README.md' 'Add README'
Push-Location $fRepo
try { Invoke-Git push -q origin HEAD:refs/heads/main; Invoke-Git switch -q -c worktree-feedback-42 }
finally { Pop-Location }
$fStart = Get-Head $fRepo
Add-Commit $fRepo 'fix.txt' 'Plan step 1: Fix'
$fPlan = Join-Path $fRepo 'PLAN.md'
function New-FeedbackPlanText([string]$Step2, [string]$Reviewed = '') {
    (New-PlanText $Step2 $Reviewed).Replace("Issue: #7`nRelease: v0.2.0`n", "Pull request: #42`nStart: $fStart`n")
}
function Set-FeedbackPullRequest([string]$State, [string]$MergedAt = '') {
    $merged = if ($MergedAt) { $MergedAt } else { $null }
    Set-HostApi @{ 'repos/{owner}/{repo}/pulls/42' = @{ number = 42; state = $State; merged_at = $merged; merge_commit_sha = $null; head = @{ sha = $fStart; ref = 'add-x' }; base = @{ ref = 'main' } } }
}
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    Set-FeedbackPullRequest 'open'
    Remove-Item -LiteralPath (Join-Path $bin 'pulls-path.txt') -ErrorAction Ignore
    Write-Text $fPlan (New-FeedbackPlanText ' ')
    $r = Test-State (Get-State $fRepo) @{ host = 'github'; feedback = '42'; issue = '-'; release = '-'; pr = '42 OPEN'; conflicts = '-'; next = 'orchestrate-plan' }
    $listed = Test-Path -LiteralPath (Join-Path $bin 'pulls-path.txt')
    Check 'feedback: a plan with a Pull request: line reads that pull request by its number, not the branch''s list' ($r.Ok -and -not $listed) "$($r.Detail) branch list read: $listed"

    Write-Text $fPlan ((New-FeedbackPlanText ' ').Replace('Pull request: #42', 'Pull request: !42'))
    $r = Test-State (Get-State $fRepo) @{ feedback = '-' }
    Check 'feedback: on GitHub a Pull request: line takes only #<number>' $r.Ok $r.Detail

    Write-Text $fPlan ((New-FeedbackPlanText ' ').Replace('Pull request: #42', "Pull request: #$([char]0x0664)$([char]0x0662)"))
    $r = Test-State (Get-State $fRepo) @{ feedback = '-' }
    Check 'feedback: a Pull request: line takes ASCII digits only' $r.Ok $r.Detail

    Write-Text $fPlan (New-FeedbackPlanText '?')
    $r = Test-State (Get-State $fRepo) @{ feedback = '42'; next = 'replan-step 2' }
    Check 'feedback: an escalated step in a feedback plan is re-planned first' $r.Ok $r.Detail

    Write-Text $fPlan (New-FeedbackPlanText 'x')
    $r = Test-State (Get-State $fRepo) @{ next = 'review-plan-diff' }
    Check 'feedback: a feedback plan with finished steps runs review-plan-diff' $r.Ok $r.Detail

    Write-Text $fPlan (New-FeedbackPlanText 'x' (Get-Head $fRepo))
    $r = Test-State (Get-State $fRepo) @{ pr = '42 OPEN'; landed = 'no'; next = 'address-feedback 42' }
    Check 'feedback: a reviewed feedback plan goes back to address-feedback, never to ship-plan' $r.Ok $r.Detail

    Set-FeedbackPullRequest 'closed' '2026-01-01T00:00:00Z'
    $r = Test-State (Get-State $fRepo) @{ pr = '42 MERGED'; next = 'none pull request #42 is merged: address-feedback 42 discards this run' }
    Check 'feedback: a feedback plan whose pull request merged is discarded through address-feedback' $r.Ok $r.Detail

    Set-FeedbackPullRequest 'closed'
    Write-Text $fPlan (New-FeedbackPlanText ' ')
    $r = Test-State (Get-State $fRepo) @{ pr = '42 CLOSED'; next = 'none pull request #42 is closed: address-feedback 42 discards this run' }
    Check 'feedback: a feedback plan whose pull request closed is discarded through address-feedback, open steps and all' $r.Ok $r.Detail

    Set-HostApi @{}
    Write-Text $fPlan (New-FeedbackPlanText 'x' (Get-Head $fRepo))
    $r = Test-State (Get-State $fRepo) @{ pr = 'unknown'; next = 'address-feedback 42' }
    Check 'feedback: a feedback plan whose pull request cannot be read still goes back to address-feedback' $r.Ok $r.Detail

    Write-Text $fPlan ((New-PlanText 'x' (Get-Head $fRepo)) + "`n## Notes`n`nPull request: #43`n")
    $r = Test-State (Get-State $fRepo) @{ feedback = '-' }
    Check 'feedback: a Pull request: line below the plan''s first heading names no pull request' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

# 23. A plan pushed through a session's push branch, the clone's plan.pushBranch setting.
$pOrigin = Join-Path $Work 'push/github.com/origin.git'
$pRepo = Join-Path $Work 'push/repo'
Push-Location $Work
try {
    Invoke-Git init -q --bare -b main $pOrigin
    Invoke-Git clone -q $pOrigin $pRepo
}
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $pRepo '.git/info/exclude'), "PLAN.md`n")
Add-Commit $pRepo 'README.md' 'Add README'
Push-Location $pRepo
try { Invoke-Git push -q origin HEAD:refs/heads/main; Invoke-Git switch -q -c worktree-earlier }
finally { Pop-Location }
Add-Commit $pRepo 'earlier.txt' 'Plan step 1: Earlier'
$pEarlier = Get-Head $pRepo
Push-Location $pRepo
try {
    Invoke-Git push -q origin HEAD:refs/heads/claude/test-abc1
    Invoke-Git switch -q main
    Invoke-Git merge -q --no-ff -m 'Merge pull request #3' worktree-earlier
    Invoke-Git push -q origin HEAD:refs/heads/main
    Invoke-Git switch -q --no-track -c worktree-push origin/main
}
finally { Pop-Location }
$pMerge = Get-Head $pRepo
Add-Commit $pRepo 'push.txt' 'Plan step 1: Push'
$pHead = Get-Head $pRepo
$pPlan = Join-Path $pRepo 'PLAN.md'
Write-Text $pPlan (New-PlanText 'x' $pHead)
function Set-PushRequests([object[]]$Items) { Write-Text (Join-Path $bin 'pr.json') (ConvertTo-Json -InputObject @($Items) -Depth 3) }
function New-PushRequest([int]$Number, [string]$State, [string]$Head, [string]$Merge = '') {
    $mergedAt = if ($Merge) { '2026-01-01T00:00:00Z' } else { $null }
    $mergeSha = if ($Merge) { $Merge } else { $null }
    @{ number = $Number; state = $State; merged_at = $mergedAt; merge_commit_sha = $mergeSha; head = @{ sha = $Head; ref = 'claude/test-abc1' }; base = @{ ref = 'main' } }
}
$pEarlierRequest = New-PushRequest 3 'closed' $pEarlier $pMerge
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    Set-HostApi @{}
    Set-IssueStates @{ '7' = 'CLOSED' }
    Set-PushRequests @()
    $r = Test-State (Get-State $pRepo) @{ host = 'github'; branch = 'worktree-push'; 'push-branch' = '-'; 'pr-branch' = 'worktree-push'; pr = '-' }
    Check 'push: without a push branch the pull request comes from the branch itself' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git config plan.pushBranch claude/test-abc1 }
    finally { Pop-Location }
    Set-PushRequests @($pEarlierRequest)
    $r = Test-State (Get-State $pRepo) @{ 'push-branch' = 'claude/test-abc1'; 'pr-branch' = 'claude/test-abc1'; pr = '-'; landed = 'no'; next = 'ship-plan' }
    Check 'push: a plan not yet pushed looks up the push branch and leaves out the earlier plan merged from it' $r.Ok $r.Detail
    $pullsPath = [IO.File]::ReadAllText((Join-Path $bin 'pulls-path.txt'))
    Check 'push: the pull request list asks for the push branch, with its slash escaped' ($pullsPath -ceq 'repos/{owner}/{repo}/pulls?head={owner}%3Aclaude%2Ftest-abc1&state=all&per_page=100') "path: $pullsPath"

    foreach ($bad in 'main', 'bad..name') {
        Push-Location $pRepo
        try { Invoke-Git config plan.pushBranch $bad }
        finally { Pop-Location }
        $r = Test-State (Get-State $pRepo -NoFetch) @{ 'push-branch' = 'invalid'; 'pr-branch' = 'worktree-push' }
        Check "push: a push branch of '$bad' is invalid, and the pull request comes from the branch itself" $r.Ok $r.Detail
    }

    Push-Location $pRepo
    try {
        Invoke-Git config plan.pushBranch claude/test-abc1
        Invoke-Git push -q -u origin HEAD:refs/heads/claude/test-abc1
        Invoke-Git config --unset plan.pushBranch
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 4 'open' $pHead), $pEarlierRequest)
    $r = Test-State (Get-State $pRepo) @{ 'push-branch' = '-'; 'pr-branch' = 'claude/test-abc1'; pr = '4 OPEN'; landed = 'no' }
    Check 'push: once pushed, the pull request comes from the branch it was pushed to, without the setting' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git switch -q main; Invoke-Git merge -q --no-ff -m 'Merge pull request #4' worktree-push; Invoke-Git push -q origin HEAD:refs/heads/main }
    finally { Pop-Location }
    $pMerge4 = Get-Head $pRepo
    Push-Location $pRepo
    try { Invoke-Git push -q origin --delete claude/test-abc1; Invoke-Git switch -q worktree-push }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 4 'closed' $pHead $pMerge4), $pEarlierRequest)
    $r = Test-State (Get-State $pRepo) @{ 'pr-branch' = 'claude/test-abc1'; pr = '4 MERGED'; merge = $pMerge4; landed = 'yes'; next = 'finish-plan' }
    Check 'push: a landed plan finds its merged pull request through the branch it was pushed to' $r.Ok $r.Detail

    $r = Test-State (Get-State $pRepo -NoFetch) @{ 'pr-branch-state' = '-' }
    Check 'push: a landed plan has no pr-branch-state' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git switch -q --no-track -c worktree-second origin/main; Invoke-Git config plan.pushBranch claude/test-abc1 }
    finally { Pop-Location }
    Add-Commit $pRepo 'second.txt' 'Plan step 1: Second'
    $pSecond = Get-Head $pRepo
    Write-Text $pPlan (New-PlanText 'x' $pSecond)
    Push-Location $pRepo
    try { $pOther = (Invoke-Git commit-tree 'origin/main^{tree}' -p origin/main -m 'Plan step 1: Other' | Out-String).Trim() }
    finally { Pop-Location }
    $r = Test-State (Get-State $pRepo) @{ 'pr-branch' = 'claude/test-abc1'; pr = '-'; 'pr-branch-state' = 'new' }
    Check 'push-state: origin without the push branch is new' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git push -q origin "${pMerge4}:refs/heads/claude/test-abc1" }
    finally { Pop-Location }
    $r = Test-State (Get-State $pRepo) @{ pr = '-'; 'pr-branch-state' = 'landed' }
    Check 'push-state: a push branch at a commit on the default branch is landed' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git push -q -f origin "${pOther}:refs/heads/claude/test-abc1" }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 5 'open' $pOther), (New-PushRequest 4 'closed' $pHead $pMerge4), $pEarlierRequest)
    $r = Test-State (Get-State $pRepo) @{ pr = '-'; 'pr-branch-state' = 'busy 5' }
    Check 'push-state: a push branch with another plan''s open pull request is busy' $r.Ok $r.Detail

    Set-PushRequests @((New-PushRequest 5 'closed' $pOther $pMerge4), (New-PushRequest 4 'closed' $pHead $pMerge4))
    $r = Test-State (Get-State $pRepo -NoFetch) @{ pr = '-'; landed = 'no'; 'pr-branch-state' = 'landed' }
    Check 'push-state: a push branch at a merged pull request''s head is landed' $r.Ok $r.Detail

    Set-PushRequests @((New-PushRequest 4 'closed' $pHead $pMerge4), $pEarlierRequest)
    $r = Test-State (Get-State $pRepo -NoFetch) @{ pr = '-'; 'pr-branch-state' = 'other' }
    Check 'push-state: a push branch with commits that are neither landed nor the plan''s is other' $r.Ok $r.Detail

    Remove-Item -LiteralPath (Join-Path $bin 'pr.json')
    $r = Test-State (Get-State $pRepo -NoFetch) @{ pr = 'unknown'; 'pr-branch-state' = 'unknown' }
    Check 'push-state: a push branch whose pull requests cannot be read is unknown' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git push -q -f -u origin HEAD:refs/heads/claude/test-abc1 }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 6 'open' $pSecond), (New-PushRequest 5 'closed' $pOther $pMerge4))
    $r = Test-State (Get-State $pRepo) @{ pr = '6 OPEN'; 'pr-branch-state' = 'ours'; next = 'wait pull request #6 is open: run ship-plan again once it merges' }
    Check 'push-state: a push branch that holds the plan''s commits is ours' $r.Ok $r.Detail

    Set-PushRequests @((New-PushRequest 7 'open' ('f' * 40)))
    $r = Test-State (Get-State $pRepo -NoFetch) @{ pr = '-' }
    Check 'push: a pull request from the push branch whose head is not in the clone is not this plan''s' $r.Ok $r.Detail

    Push-Location $pRepo
    try {
        $pAhead = (Invoke-Git commit-tree 'HEAD^{tree}' -p HEAD -m 'Plan step 2: Ahead' | Out-String).Trim()
        Invoke-Git push -q -f origin "${pAhead}:refs/heads/claude/test-abc1"
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 6 'open' $pAhead), (New-PushRequest 5 'closed' $pOther $pMerge4))
    $r = Test-State (Get-State $pRepo) @{ pr = '6 OPEN'; 'pr-branch-state' = 'ours' }
    Check 'push-state: a push branch one commit ahead of HEAD with the plan''s pull request is ours' $r.Ok $r.Detail

    $pGitLabOrigin = Join-Path $Work 'push/gitlab.com/origin.git'
    Copy-Item -LiteralPath $pOrigin -Destination $pGitLabOrigin -Recurse
    Push-Location $pRepo
    try { Invoke-Git remote set-url origin $pGitLabOrigin }
    finally { Pop-Location }
    Set-PushRequests @()
    Remove-Item -LiteralPath (Join-Path $bin 'pulls-path.txt') -ErrorAction Ignore
    if (Test-Path -LiteralPath (Join-Path $bin 'issue-paths.txt')) { Remove-Item -LiteralPath (Join-Path $bin 'issue-paths.txt') }
    $otherState = Get-State $pRepo
    $r = Test-State $otherState @{ host = 'other'; 'push-branch' = 'claude/test-abc1'; 'pr-branch' = 'claude/test-abc1'; pr = '-'; protected = 'unknown' }
    $listed = Test-Path -LiteralPath (Join-Path $bin 'pulls-path.txt')
    $issuesRead = Test-Path -LiteralPath (Join-Path $bin 'issue-paths.txt')
    $issueState = $otherState['issue-state']
    Check 'host: a GitLab origin is another host, whose pull requests, protection and issues gh is never asked for' ($r.Ok -and -not $listed -and -not $issuesRead -and ($issueState -in 'unknown', '-')) "$($r.Detail) pull request list read: $listed; issue-paths.txt exists: $issuesRead; issue-state: '$issueState'"
    Push-Location $pRepo
    try { Invoke-Git remote set-url origin $pOrigin }
    finally { Pop-Location }

    # A new plan right after an earlier plan's pull request from the push branch merged: its empty Plan: commit has that pull request's tree, but none of its work.
    Remove-Item -LiteralPath $pPlan
    Push-Location $pRepo
    try {
        Invoke-Git push -q -f origin "${pHead}:refs/heads/claude/test-abc1"
        Invoke-Git switch -q --no-track -c worktree-third origin/main
        Invoke-Git commit -q --allow-empty -m 'Plan: Third'
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 4 'closed' $pHead $pMerge4))
    $r = Test-State (Get-State $pRepo) @{ landed = 'no'; pr = '-'; merge = '-'; 'pr-branch-state' = 'landed'; next = 'none no plan in this folder' }
    Check 'push: a new plan''s empty Plan: commit on the merge commit of a pull request from the push branch is not landed' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git switch -q --no-track -c worktree-fourth origin/main }
    finally { Pop-Location }
    Add-Commit $pRepo 'fourth.txt' 'Plan step 1: Fourth'
    $pFourth = Get-Head $pRepo
    Push-Location $pRepo
    try {
        $pSquash = (Invoke-Git commit-tree "${pFourth}^{tree}" -p origin/main -m 'Fourth (#9)' | Out-String).Trim()
        Invoke-Git push -q origin "${pSquash}:refs/heads/main"
        Invoke-Git push -q -f origin "${pFourth}:refs/heads/claude/test-abc1"
        Invoke-Git switch -q --no-track -c worktree-fifth $pSquash
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 9 'closed' $pFourth $pSquash), (New-PushRequest 4 'closed' $pHead $pMerge4))
    $r = Test-State (Get-State $pRepo) @{ landed = 'yes'; pr = '-'; merge = '-' }
    Check 'push: a new plan''s branch at the squash commit of a pull request from the push branch names no pull request' $r.Ok $r.Detail

    Push-Location $pRepo
    try { Invoke-Git commit -q --allow-empty -m 'Plan: Fifth' }
    finally { Pop-Location }
    $r = Test-State (Get-State $pRepo) @{ landed = 'no'; pr = '-'; merge = '-'; 'pr-branch-state' = 'landed'; next = 'none no plan in this folder' }
    Check 'push: a new plan''s empty Plan: commit on the squash commit of a pull request from the push branch is not landed' $r.Ok $r.Detail

    # The plan's own pull request from the push branch still lands, whichever way it merged.
    Add-Commit $pRepo 'fifth.txt' 'Plan step 1: Fifth'
    $pFifth = Get-Head $pRepo
    Push-Location $pRepo
    try {
        Invoke-Git push -q -f origin "${pFifth}:refs/heads/claude/test-abc1"
        $pLandings = [ordered]@{
            'with a merge commit' = (Invoke-Git commit-tree "${pFifth}^{tree}" -p $pSquash -p $pFifth -m 'Merge pull request #10' | Out-String).Trim()
            'by squashing'        = (Invoke-Git commit-tree "${pFifth}^{tree}" -p $pSquash -m 'Fifth (#10)' | Out-String).Trim()
            'by rebasing'         = (Invoke-Git commit-tree "${pFifth}^{tree}" -p $pSquash -m 'Plan step 1: Fifth' | Out-String).Trim()
        }
    }
    finally { Pop-Location }
    foreach ($how in $pLandings.Keys) {
        Push-Location $pRepo
        try { Invoke-Git push -q -f origin "$($pLandings[$how]):refs/heads/main" }
        finally { Pop-Location }
        Set-PushRequests @((New-PushRequest 10 'closed' $pFifth $pLandings[$how]), (New-PushRequest 9 'closed' $pFourth $pSquash), (New-PushRequest 4 'closed' $pHead $pMerge4))
        $r = Test-State (Get-State $pRepo) @{ landed = 'yes'; pr = '10 MERGED'; merge = $pLandings[$how]; next = 'finish-plan' }
        Check "push: a plan whose pull request from the push branch merged $how is landed" $r.Ok $r.Detail
    }

    # A plan whose commits its pull request holds under other ids, on a default branch that gained a file since: neither
    # HEAD nor its tree is in the request, only the patches of its commits.
    Push-Location $pRepo
    try {
        Invoke-Git switch -q --no-track -c worktree-sixth origin/main
        Invoke-Git commit -q --allow-empty -m 'Plan: Sixth'
    }
    finally { Pop-Location }
    Add-Commit $pRepo 'sixth.txt' 'Plan step 1: Sixth'
    $pSixth = Get-Head $pRepo
    Push-Location $pRepo
    try { Invoke-Git switch -q --no-track -c sixth-copy origin/main }
    finally { Pop-Location }
    Add-Commit $pRepo 'other.txt' 'Another change'
    $pOtherChange = Get-Head $pRepo
    Push-Location $pRepo
    try { Invoke-Git cherry-pick $pSixth | Out-Null }
    finally { Pop-Location }
    $pCopy = Get-Head $pRepo
    Push-Location $pRepo
    try {
        $pMerge11 = (Invoke-Git commit-tree "${pCopy}^{tree}" -p $pOtherChange -p $pCopy -m 'Merge pull request #11' | Out-String).Trim()
        Invoke-Git push -q origin "${pMerge11}:refs/heads/main"
        Invoke-Git push -q -f origin "${pCopy}:refs/heads/claude/test-abc1"
        Invoke-Git switch -q worktree-sixth
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 11 'closed' $pCopy $pMerge11), (New-PushRequest 9 'closed' $pFourth $pSquash))
    $r = Test-State (Get-State $pRepo) @{ landed = 'yes'; pr = '11 MERGED'; merge = $pMerge11 }
    Check 'push-patches: a plan whose commits a merged pull request holds under other ids is landed' $r.Ok $r.Detail

    Add-Commit $pRepo 'late.txt' 'Plan step 2: Late'
    $r = Test-State (Get-State $pRepo) @{ landed = 'no'; pr = '-'; merge = '-' }
    Check 'push-patches: a plan with a commit no merged pull request holds is not landed' $r.Ok $r.Detail

    Push-Location $pRepo
    try {
        Invoke-Git reset -q --hard $pSixth
        Invoke-Git merge -q --no-ff --no-commit $pOtherChange
        Write-Text (Join-Path $pRepo 'resolution.txt') "resolution`n"
        Invoke-Git add resolution.txt
        Invoke-Git commit -q -m 'Merge main'
    }
    finally { Pop-Location }
    $r = Test-State (Get-State $pRepo) @{ landed = 'no'; pr = '-' }
    Check 'push-patches: a merge commit of the plan''s own, whose changes no patch shows, leaves the plan not landed' $r.Ok $r.Detail

    # The request's commit writes the same words with another indentation, which changes what a YAML or Python file means.
    Push-Location $pRepo
    try {
        Invoke-Git switch -q --no-track -c worktree-seventh origin/main
        Write-Text (Join-Path $pRepo 'seventh.yml') "job:`n  step: 1`n"
        Invoke-Git add seventh.yml
        Invoke-Git commit -q -m 'Plan step 1: Seventh'
        Invoke-Git switch -q --no-track -c seventh-copy origin/main
        Write-Text (Join-Path $pRepo 'seventh.yml') "job:`nstep: 1`n"
        Invoke-Git add seventh.yml
        Invoke-Git commit -q -m 'Plan step 1: Seventh, not indented'
        $pIndent = Get-Head $pRepo
        $pMerge12 = (Invoke-Git commit-tree "${pIndent}^{tree}" -p $pMerge11 -p $pIndent -m 'Merge pull request #12' | Out-String).Trim()
        Invoke-Git push -q origin "${pMerge12}:refs/heads/main"
        Invoke-Git push -q -f origin "${pIndent}:refs/heads/claude/test-abc1"
        Invoke-Git switch -q worktree-seventh
    }
    finally { Pop-Location }
    Set-PushRequests @((New-PushRequest 12 'closed' $pIndent $pMerge12), (New-PushRequest 11 'closed' $pCopy $pMerge11))
    $r = Test-State (Get-State $pRepo) @{ landed = 'no'; pr = '-'; merge = '-' }
    Check 'push-patches: a plan whose commit differs from the merged pull request''s only in indentation is not landed' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

# 24. An outside plan, whose steps commit in its target's clone: its own branch holds only empty Plan: and Re-plan
# step commits, and its work lands through a pull request into the target, from the target's own branch or the
# person's fork.
$oDir = Join-Path $Work 'outside/github.com'
$oRepo = Join-Path $oDir 'plan'
$oClone = Join-Path $oDir 'target-clone'
New-Item -ItemType Directory -Force $oDir | Out-Null
Push-Location $oDir
try {
    Invoke-Git init -q --bare -b main (Join-Path $oDir 'origin.git')
    Invoke-Git clone -q (Join-Path $oDir 'origin.git') $oRepo
    Invoke-Git init -q -b main $oClone
}
finally { Pop-Location }
[IO.File]::AppendAllText((Join-Path $oRepo '.git/info/exclude'), "PLAN.md`n")
Add-Commit $oRepo 'README.md' 'Add README'
Push-Location $oRepo
try { Invoke-Git push -q origin HEAD:refs/heads/main; Invoke-Git switch -q -c worktree-outside; Invoke-Git commit -q --allow-empty -m 'Plan: Demo plan' }
finally { Pop-Location }
Add-Commit $oClone 'fix.txt' 'Plan step 1: Fix'
$oPlan = Join-Path $oRepo 'PLAN.md'
$oStray = 'none the branch holds a commit that is not an empty Plan: or Re-plan step commit, which an outside plan never lands'
# Writes the outside plan with its second step marked Step2, reviewed at both heads as they stand.
function Set-OutsidePlan([string]$Step2 = 'x', [string]$Issue = '#7', [string]$Extra = '') {
    $text = (New-PlanText $Step2 "$(Get-Head $oRepo) $(Get-Head $oClone)" $Issue).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
    Write-Text $oPlan ($text + $Extra)
}
function New-TargetRequest([int]$Number, [string]$State, [switch]$Merged) {
    $mergedAt = if ($Merged) { '2026-01-01T00:00:00Z' } else { $null }
    @{ number = $Number; state = $State; merged_at = $mergedAt; head = @{ sha = (Get-Head $oClone); ref = 'worktree-outside' }; base = @{ ref = 'main' } }
}
$oTarget = @{ default_branch = 'main'; permissions = @{ push = $false } }
$oUser = @{ login = 'octo-me' }
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    Set-HostApi @{ 'repos/octo-org/target-clone' = $oTarget; user = $oUser }
    Set-IssueStates @{ '7' = 'OPEN' }
    Set-PushRequests @((New-TargetRequest 11 'closed'), (New-TargetRequest 12 'open'))
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ host = 'github'; target = 'octo-org/target-clone'; reviewed = 'current'; ahead = '1'; landed = 'yes'; pr = 'octo-org/target-clone#12 OPEN'; merge = '-'; 'pr-branch-state' = '-'; next = 'ship-plan' }
    $oPath = [IO.File]::ReadAllText((Join-Path $bin 'pulls-path.txt'))
    Check 'outside: an outside plan whose steps are done and reviewed and whose branch holds only its empty Plan: commit is landed' $r.Ok $r.Detail
    Check 'outside: its pull request is the newest one from the person''s fork into the target while the session can''t push to the target' ($oPath -ceq 'repos/octo-org/target-clone/pulls?head=octo-me%3Aworktree-outside&state=all&per_page=100') "path: $oPath"

    $oTarget.permissions.push = $true
    Set-HostApi @{ 'repos/octo-org/target-clone' = $oTarget }
    $r = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 OPEN' }
    $oPath = [IO.File]::ReadAllText((Join-Path $bin 'pulls-path.txt'))
    Check 'outside: its pull request comes from the target''s own branch, with no read of the login, when the session can push to the target' ($r.Ok -and $oPath -ceq 'repos/octo-org/target-clone/pulls?head=octo-org%3Aworktree-outside&state=all&per_page=100') "$($r.Detail) path: $oPath"
    $oTarget.permissions.push = $false
    Set-HostApi @{ 'repos/octo-org/target-clone' = $oTarget; user = $oUser }

    Push-Location $oRepo
    try { Invoke-Git commit -q --allow-empty -m 'Re-plan step 2: Add b' }
    finally { Pop-Location }
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ ahead = '2'; landed = 'yes'; next = 'ship-plan' }
    Check 'outside: an empty Re-plan step commit leaves an outside plan landed' $r.Ok $r.Detail

    Set-OutsidePlan ' '
    $r = Test-State (Get-State $oRepo) @{ landed = 'no'; next = 'orchestrate-plan' }
    Check 'outside: an outside plan with an open step is not landed' $r.Ok $r.Detail

    Write-Text $oPlan (New-PlanText 'x' (Get-Head $oRepo)).Replace("Release: v0.2.0`n", "Target: octo-org/target-clone`n")
    $r = Test-State (Get-State $oRepo) @{ reviewed = 'stale'; landed = 'no'; next = 'review-plan-diff' }
    Check 'outside: an outside plan whose review is stale is not landed' $r.Ok $r.Detail

    Set-PushRequests @((New-TargetRequest 12 'closed' -Merged))
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 MERGED'; 'issue-state' = 'OPEN'; next = 'ship-plan' }
    Check 'outside: once its pull request into the target merges, ship-plan comes next while an issue of this repository on the Issue: line is open' $r.Ok $r.Detail
    Set-OutsidePlan 'x' '#7' "`n## Out of scope`n`n- Half of #7 waits on a person.`n"
    $r = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 MERGED'; 'issue-states' = '#7=LEFT-OUT'; next = 'finish-plan' }
    Check 'outside: once its pull request into the target merges, an open issue its Out of scope names doesn''t hold the plan' $r.Ok $r.Detail
    Set-IssueStates @{ '7' = 'CLOSED'; '3' = 'OPEN' }
    Set-OutsidePlan 'x' '#7 octo-org/target-clone#3'
    $r = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 MERGED'; 'issue-state' = 'OPEN'; next = 'finish-plan' }
    Check 'outside: a merged pull request into the target names finish-plan once this repository''s issues are closed, whatever the target''s' $r.Ok $r.Detail

    Set-PushRequests @((New-TargetRequest 12 'closed'))
    Set-IssueStates @{ '7' = 'OPEN' }
    Set-OutsidePlan 'x' '#7' "`n## Follow-ups`n`n- Add the stray check: make the state script name it.`n"
    $r = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 CLOSED'; 'issue-state' = 'OPEN'; unfiled = '1'; next = 'finish-plan' }
    Check 'outside: a pull request into the target closed without merging names finish-plan, its issues open and its follow-ups unfiled' $r.Ok $r.Detail

    Set-PushRequests @()
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ pr = '-'; landed = 'yes'; next = 'ship-plan' }
    Check 'outside: an outside plan with no pull request into the target yet names ship-plan' $r.Ok $r.Detail

    # A read that fails answers unknown, which finishes nothing, though the pull request merged and the issue is closed.
    Set-IssueStates @{ '7' = 'CLOSED' }
    Remove-Item -LiteralPath (Join-Path $bin 'pr.json')
    $rList = Test-State (Get-State $oRepo) @{ pr = 'unknown'; next = 'ship-plan' }
    Set-PushRequests @((New-TargetRequest 12 'closed' -Merged))
    Set-HostApi @{ 'repos/octo-org/target-clone' = $oTarget }
    $rUser = Test-State (Get-State $oRepo) @{ pr = 'unknown'; next = 'ship-plan' }
    Set-HostApi @{ user = $oUser }
    $rTarget = Test-State (Get-State $oRepo) @{ pr = 'unknown'; next = 'ship-plan' }
    Set-HostApi @{ 'repos/octo-org/target-clone' = $oTarget; user = $oUser }
    $rRead = Test-State (Get-State $oRepo) @{ pr = 'octo-org/target-clone#12 MERGED'; next = 'finish-plan' }
    Check 'outside: a read of the target, the login or its pull requests that fails answers unknown and names ship-plan, never finish-plan' ($rList.Ok -and $rUser.Ok -and $rTarget.Ok -and $rRead.Ok) "list: $($rList.Detail); login: $($rUser.Detail); target: $($rTarget.Detail); read: $($rRead.Detail)"

    Set-PushRequests @((New-TargetRequest 12 'open'))
    Push-Location $oRepo
    try { Invoke-Git commit -q --allow-empty -m 'Plan step 3: Nothing' }
    finally { Pop-Location }
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ reviewed = 'current'; landed = 'no'; next = $oStray }
    Check 'outside: an empty commit other than a Plan: or Re-plan step one leaves an outside plan not landed' $r.Ok $r.Detail
    Push-Location $oRepo
    try { Invoke-Git reset -q --hard HEAD~1 }
    finally { Pop-Location }
    Add-Commit $oRepo 'stray.txt' 'Plan: Stray'
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ reviewed = 'current'; landed = 'no'; pr = 'octo-org/target-clone#12 OPEN'; next = $oStray }
    Check 'outside: a commit that changes a file leaves an outside plan not landed, even under a Plan: subject' $r.Ok $r.Detail

    # A merge commit is no empty Plan: commit, though its subject is one and its tree is that of each of its parents.
    Push-Location $oRepo
    try {
        Invoke-Git reset -q --hard HEAD~1
        Invoke-Git switch -q -c outside-side
        Invoke-Git commit -q --allow-empty -m 'Re-plan step 2: Add c'
        Invoke-Git switch -q worktree-outside
        Invoke-Git merge -q --no-ff -m 'Plan: Merge outside-side' outside-side
        Invoke-Git branch -q -d outside-side
    }
    finally { Pop-Location }
    Set-OutsidePlan
    $r = Test-State (Get-State $oRepo) @{ reviewed = 'current'; landed = 'no'; pr = 'octo-org/target-clone#12 OPEN'; next = $oStray }
    Check 'outside: a merge commit leaves an outside plan not landed, even under a Plan: subject and with its parents'' tree' $r.Ok $r.Detail
}
finally { $env:PATH = $savedPath }

''
# The protected paths a branch changes, each edited by hand or regenerated by the repository's own generator.
$ppOrigin = Join-Path $Work 'protected-paths/origin.git'
$ppRepo = Join-Path $Work 'protected-paths/repo'
Invoke-Git init -q --bare -b main $ppOrigin
Invoke-Git init -q -b main $ppRepo
$ppFunctions = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in 'Get-ProtectedPaths', 'Get-ProtectedPathsLine' }, $true)
. ([scriptblock]::Create(@($ppFunctions | ForEach-Object { $_.Extent.Text }) -join "`n"))
# Writes each file in the fixture's repository, with its folder, and commits them all.
function Add-PathCommit([string[]]$Files, [string]$Message) {
    foreach ($file in $Files) {
        $full = Join-Path $ppRepo $file
        New-Item -ItemType Directory -Force (Split-Path -Parent $full) | Out-Null
        Write-Text $full "$file`n"
    }
    Invoke-Git add -A
    Invoke-Git commit -q -m $Message
}
# Each folder and file name the protected-path rule lists, as a path under deep/: a folder holds f.txt, and *.props is any.props.
$ruleText = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'workflow/templates/_protected-paths.md')
$ruleText = $ruleText.Substring(0, $ruleText.IndexOf('A folder named `scripts`'))
$folderText = $ruleText.Substring(0, $ruleText.IndexOf('at any depth'))
$rulePaths = @(@([regex]::Matches($folderText, '`([^`]+)`') | ForEach-Object { "deep/$($_.Groups[1].Value)/f.txt" }) + @([regex]::Matches($ruleText.Substring($folderText.Length), '`([^`]+)`') | ForEach-Object { "deep/$($_.Groups[1].Value -replace '^\*', 'any')" }))
# Template sources: the first four render a protected file, the last three an ordinary one.
$ppSources = 'template/.devcontainer/Dockerfile.jinja', 'template/Directory.Packages.props.JINJA', 'template/agents.md.jinja', 'template/src/App.csproj.jinja',
    'template/README.md.jinja', 'template/Dockerfile.jinja.txt', 'template/props.jinja'
# Lock file names: the first two end in .lock.json and .lock, and the last four only look like a lock file.
$ppLocks = 'deep/pins.LOCK', 'deep/vendored.lock.json', 'deep/lock.json', 'deep/notes.lockfile.txt', 'deep/pins.lock.txt', 'deep/unlock'
Push-Location $ppRepo
try {
    Invoke-Git remote add origin $ppOrigin
    Add-PathCommit @('README.md') 'Seed'
    Invoke-Git push -q origin main
    Invoke-Git fetch -q origin
    Invoke-Git remote set-head origin main
    Invoke-Git switch -q -c feature
    $ppNone = Get-ProtectedPaths 'main'
    # -ProtectedPathsList prints the one bullet - none where the state line prints -, as for this branch, which holds no
    # commit of its own yet, and where it prints none, as once the branch changes only a file no rule protects.
    $ppDashState = (Get-State $ppRepo -NoFetch)['protected-paths']
    $ppDashList = @(& pwsh -NoProfile -File $script -Path $ppRepo -NoFetch -ProtectedPathsList)
    Add-PathCommit @('docs/notes.md') 'Change a file no rule protects'
    $ppNoneState = (Get-State $ppRepo -NoFetch)['protected-paths']
    $ppNoneList = @(& pwsh -NoProfile -File $script -Path $ppRepo -NoFetch -ProtectedPathsList)
    Add-PathCommit @('src/app.ps1', 'src/App.csproj', '.github/workflows/ci.yml', '.claude/commands/x.md', 'AGENTS.md', 'build/Make.ps1') 'Plan step 1: Change files'
    $ppHand = Get-ProtectedPaths 'main'
    $ppState = Get-State $ppRepo -NoFetch
    $ppList = @(& pwsh -NoProfile -File $script -Path $ppRepo -NoFetch -ProtectedPathsList)
    Add-PathCommit @('workflow/Install-HybridWorkflow.ps1', 'workflow/templates/x.md', 'template/.github/copilot/settings.json', 'template/.claude/command-parts/x/y.md', 'template/.github/skills/x/SKILL.md', '.template/Get-PlanState.ps1', '.template/check-default-branch.mjs', '.template/watch-pull-requests.mjs', 'template/.github/workflows/ci.yml') 'Plan step 2: Add a generator'
    $ppCopies = Get-ProtectedPaths 'main'
    $ppCopiesState = (Get-State $ppRepo -NoFetch)['protected-paths']
    $ppCopiesList = @(& pwsh -NoProfile -File $script -Path $ppRepo -NoFetch -ProtectedPathsList)
    $ppUnknown = Get-ProtectedPaths 'no-such-branch'
    # With origin/HEAD naming a branch origin has no ref for, Git can't say where the branch left it: unknown.
    $ppErrFile = Join-Path $Work 'protected-paths/unknown-stderr.txt'
    Invoke-Git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/no-such-branch
    $ppUnknownList = @(& pwsh -NoProfile -File $script -Path $ppRepo -NoFetch -ProtectedPathsList 2>$ppErrFile)
    $ppUnknownExit = $LASTEXITCODE
    Invoke-Git remote set-head origin main
    Invoke-Git switch -q -c rules main
    Add-PathCommit $rulePaths 'Plan step 1: Change every protected name'
    $ppRules = @((Get-ProtectedPaths 'main') -split ', ')
    Invoke-Git switch -q -c locks main
    Add-PathCommit $ppLocks 'Plan step 1: Change lock files'
    $ppLockAnswer = Get-ProtectedPaths 'main'
    Invoke-Git switch -q -c sources main
    Add-PathCommit $ppSources 'Plan step 1: Change template sources'
    $ppSourceState = (Get-State $ppRepo -NoFetch)['protected-paths']
}
finally { Pop-Location }
# Get-ProtectedPaths' git calls fail on purpose above (no-such-branch): don't let their exit code leak into the summary.
$global:LASTEXITCODE = 0
$ppHandWant = '.claude/commands/x.md, .github/workflows/ci.yml, AGENTS.md, build/Make.ps1, src/App.csproj'
Check 'protected-paths: none when the branch changes no file since it left the default branch' ($ppNone -eq 'none') "answer='$ppNone'"
Check 'protected-paths: each protected path the branch changes is named in Git''s order, edited by hand where the repository has no generator of its own, and the state line prints the same list' ($ppHand -eq $ppHandWant -and $ppState['protected-paths'] -eq $ppHandWant) "answer='$ppHand' state='$($ppState['protected-paths'])'"
Check 'protected-paths: a copy workflow/Install-HybridWorkflow.ps1 writes is marked (regenerated) and listed after the paths edited by hand' ($ppCopies -eq '.github/workflows/ci.yml, AGENTS.md, build/Make.ps1, src/App.csproj, template/.github/workflows/ci.yml, .claude/commands/x.md (regenerated), .template/Get-PlanState.ps1 (regenerated), .template/check-default-branch.mjs (regenerated), .template/watch-pull-requests.mjs (regenerated), template/.claude/command-parts/x/y.md (regenerated), template/.github/copilot/settings.json (regenerated), template/.github/skills/x/SKILL.md (regenerated)') "answer='$ppCopies'"
$ppCopiesWant = '.github/workflows/ci.yml, AGENTS.md, build/Make.ps1, src/App.csproj, template/.github/workflows/ci.yml, 7 regenerated copies'
$ppOneCopy = Get-ProtectedPathsLine 'template/.github/skills/x/SKILL.md (regenerated)'
Check 'protected-paths: the state line gives the regenerated copies as one count after the paths edited by hand' ($ppCopiesState -ceq $ppCopiesWant -and $ppOneCopy -ceq '1 regenerated copy') "state='$ppCopiesState' one='$ppOneCopy'"
Check 'protected-paths: -ProtectedPathsList names every copy the state line counts' (@($ppCopiesList -cmatch ' \(regenerated\)\z').Count -eq 7 -and $ppCopiesList.Count -eq 12) "copies: $($ppCopiesList -join ' | ')"
$ppListWant = '- `.claude/commands/x.md`', '- `.github/workflows/ci.yml`', '- `AGENTS.md`', '- `build/Make.ps1`', '- `src/App.csproj`'
Check 'protected-paths: -ProtectedPathsList prints one Markdown bullet per path, the path in backticks and (regenerated) after each regenerated copy' (($ppList -join '|') -ceq ($ppListWant -join '|') -and $ppCopiesList[-1] -ceq '- `template/.github/skills/x/SKILL.md` (regenerated)') "list: $($ppList -join ' | '); copies: $($ppCopiesList -join ' | ')"
Check 'protected-paths: unknown when Git can''t find where the branch left the default branch' ($ppUnknown -eq 'unknown') "answer='$ppUnknown'"
Check 'protected-paths: -ProtectedPathsList prints the one bullet - none when the state line prints - or none' (($ppDashList -join '|') -ceq '- none' -and ($ppNoneList -join '|') -ceq '- none' -and $ppDashState -eq '-' -and $ppNoneState -eq 'none') "-: $($ppDashList -join ' | ') (state '$ppDashState'); none: $($ppNoneList -join ' | ') (state '$ppNoneState')"
$ppUnknownErr = if (Test-Path -LiteralPath $ppErrFile) { Get-Content -Raw -LiteralPath $ppErrFile } else { '' }
Check 'protected-paths: -ProtectedPathsList prints nothing on standard output, says why on standard error and exits 1 when the list is unknown' ($ppUnknownExit -eq 1 -and $ppUnknownList.Count -eq 0 -and "$ppUnknownErr".Contains('protected-paths is unknown')) "exit $ppUnknownExit; out: $($ppUnknownList -join ' | '); err: $ppUnknownErr"
Check 'protected-paths: every folder and file name the protected-path rule in _protected-paths.md lists counts' ($rulePaths.Count -gt 30 -and $ppRules.Count -eq $rulePaths.Count -and -not @($rulePaths | Where-Object { $_ -notin $ppRules }).Count) "missing: $(@($rulePaths | Where-Object { $_ -notin $ppRules }) -join ', ')"
$ppLocksWant = $ppLocks[0..1] -join ', '
Check 'protected-paths: a file whose name ends in .lock or .lock.json counts, ignoring case, as a path edited by hand, and one whose name only looks like a lock file''s doesn''t' ($ppLockAnswer -ceq $ppLocksWant) "answer='$ppLockAnswer'"
$ppSourcesWant = $ppSources[0..3] -join ', '
Check 'protected-paths: a template source of a protected file counts by its name without .jinja, ignoring case, under its real path, and one of an ordinary file doesn''t' ($ppSourceState -ceq $ppSourcesWant) "answer='$ppSourceState'"

if ($failures.Count) { "Kept the work folder: $Work"; "Plan state tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Plan state tests: PASSED'
exit 0
