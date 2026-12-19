<#
.SYNOPSIS
    Execute PLAN.md step by step on a cheap execution model, verify each step independently, commit it,
    and send steps that need deep reasoning back to the planner.

.DESCRIPTION
    Loop, until no "### [ ] N. Title" step is left (or only the steps given with -Step):
      1. Execute: sends the execute-step prompt plus the step text to Copilot CLI — offline against the
         shack PC's Ollama server (-Executor local, default) or with a GitHub-hosted model
         (-Executor copilot; Claude Sonnet 5.5 unless -Model says otherwise).
      2. Escalation: if the executor marks the step [?] with an "- Escalation:" note (it needs a decision,
         a refactor or a redesign the plan didn't make), the step goes to re-planning.
      3. Verify: runs the step's "- Done when: `command`" itself; the model's own claim is not trusted. When the plan's
         Context for the executor has a "- Prelude: `command`" line, that command is dot-sourced first in the same
         PowerShell, and the runner stops with its error when it fails, when the line doesn't hold one command in
         backticks, or when its command breaks the rule Get-PlanState.ps1 checks the Landing section's prelude by.
         Pass: marks [x] and commits "Plan step N: Title". Fail: retries with the error (-MaxAttempts),
         then marks [!].
         A step whose "- Files:" line is none, such as "- Files: none" on a check step, may change no file: its
         Done-when runs all the same, and a pass commits nothing. A step that names a file, or has no Files line,
         and changes none still fails.
         In an outside plan, whose "Target: <owner/repo>" line under its title names another repository, the step's
         files lie in that repository's clone, the folder named after <repo> beside the main checkout, on the plan's
         branch: a pass stages only the files its Files line lists there, commits "Plan step N: Title" there and
         makes no commit in the plan's worktree, and a file it doesn't list that changed there fails the attempt.
         The clone must be clean before the run, even with -AllowDirty, which covers the plan's worktree alone, and
         -NoCommit can't run an outside plan: a step's uncommitted files would fail the next step as unlisted.
      4. Re-plan: with -Replan claude|copilot|local, the planner model runs the replan-step prompt on the
         [?] or [!] step, the result is recorded as an empty "Re-plan step N" commit, and the loop continues — up to
         -MaxReplans per step. The empty commit is made only when Get-PlanState.ps1 exits 0 and its pr line is -, so the
         branch has no pull request yet. For any other answer, an open, merged or closed pull request, unknown, no pr
         line or a run that fails, the re-plan is recorded instead as the line "- Re-plan step N: <title>" at the end of
         the plan's ## Decisions, and a file the planner changed is committed as "Plan step N: <title>": no push to an
         open pull request's branch is forced, so an empty commit would reach the default branch when it merges, and
         any other answer can't rule out an open one. With -NoCommit no re-plan is recorded. With -Replan none
         (default), the runner stops so you can re-plan by hand.
    Edits the executor makes to PLAN.md are discarded, except step markers and escalation notes the runner
    applies itself. The plan is a local working file: commits never include it. Logs: %TEMP%\plan-runs\<repo>\.

    Exit codes: 0 all done · 1 a step failed ([!]) · 2 a step needs re-planning ([?]) ·
                3 re-planning limit reached or the planner left the step unresolved.
                A prelude that fails, or a "- Prelude:" line the runner can't use, stops the run with an error that
                names it, as other setup errors do, so pwsh exits 1 and the step keeps its marker.

.EXAMPLE
    .\Invoke-PlanSteps.ps1 -Plan C:\src\app\PLAN.md -DryRun
    .\Invoke-PlanSteps.ps1 -Plan .\PLAN.md                                  # local executor, manual re-planning
    .\Invoke-PlanSteps.ps1 -Plan .\PLAN.md -Replan claude                   # Opus on Claude Max re-plans automatically
    .\Invoke-PlanSteps.ps1 -Plan .\PLAN.md -Executor copilot -Replan copilot   # all Copilot
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'MaxAttempts', Justification = 'Invoke-Step, a nested function, retries up to it.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Server', Justification = 'Invoke-CopilotCli, a nested function, points the local model at it.')]
param(
    [string]$Plan = '.\PLAN.md',
    [int[]]$Step,
    [ValidateSet('local', 'copilot')][string]$Executor = 'local',
    [string]$Model,
    [int]$MaxAttempts = 2,
    [ValidateSet('none', 'claude', 'copilot', 'local')][string]$Replan = 'none',
    [string]$ReplanModel,
    [int]$MaxReplans = 2,
    [string]$Server = $(if ($env:COMPUTERNAME -eq 'K0MTP-SHACK') { 'http://localhost:11434' } else { 'http://10.65.1.102:11434' }),
    [switch]$NoCommit,
    [switch]$AllowDirty,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'HybridWorkflow.psm1') -Force

if (-not $Model) { $Model = if ($Executor -eq 'local') { 'qwen3.6:35b-a3b-coding' } else { 'claude-sonnet-5.5' } }
if (-not $ReplanModel) { $ReplanModel = @{ none = ''; claude = 'opus'; copilot = 'claude-opus-5.5'; local = 'qwen3.6:35b-a3b-coding' }[$Replan] }

$planPath = (Resolve-Path $Plan).Path
$repo = (git -C (Split-Path $planPath) rev-parse --show-toplevel 2>$null)
if (-not $repo) { throw "$planPath is not inside a git repository." }
$repo = (Resolve-Path $repo).Path
$planRel = [IO.Path]::GetRelativePath($repo, $planPath).Replace('\', '/')
$copilot = (Get-Command copilot -ErrorAction SilentlyContinue).Source
if (-not $copilot -and $env:LOCALAPPDATA) { $copilot = Join-Path $env:LOCALAPPDATA 'Programs\copilot-cli\copilot.exe' }
if (-not $DryRun -and -not ($copilot -and (Test-Path $copilot))) { throw 'Copilot CLI not found. Install it, for example with personal-notes'' Install-CopilotCli.ps1.' }
if (-not $DryRun -and $Replan -eq 'claude' -and -not (Get-Command claude -ErrorAction SilentlyContinue)) { throw 'Claude Code (claude) not found on PATH.' }
$logDir = Join-Path ([IO.Path]::GetTempPath()) "plan-runs/$(Split-Path $repo -Leaf)"
New-Item -ItemType Directory -Force $logDir | Out-Null
$utf8 = New-Object Text.UTF8Encoding $false
$byokVars = 'COPILOT_OFFLINE', 'COPILOT_PROVIDER_BASE_URL', 'COPILOT_MODEL', 'COPILOT_PROVIDER_MAX_PROMPT_TOKENS', 'COPILOT_PROVIDER_MAX_OUTPUT_TOKENS'

function Read-Plan { [IO.File]::ReadAllText($planPath) }
function Write-Plan([string]$Text) { [IO.File]::WriteAllText($planPath, $Text, $utf8) }

# An outside plan names its target on a "Target: <owner/repo>" line above its first ## heading, and its steps commit in
# the target's clone: the folder named after <repo> beside the main checkout, on the plan's branch. Returns that
# folder, or nothing for a plan without the line, and stops on a target or a clone the runner can't use.
function Get-TargetClone([string]$Text, [string]$Root) {
    $line = [regex]::Match(($Text -split '(?m)^## ', 2)[0], '(?m)^Target:[ \t]*(.*?)[ \t]*\r?$')
    if (-not $line.Success) { return }
    $target = $line.Groups[1].Value
    if ($target -cnotmatch '^[A-Za-z0-9][A-Za-z0-9-]*/(?!\.\.?\z)[A-Za-z0-9._][A-Za-z0-9._-]*\z') { throw "The plan's Target: line names '$target', which isn't a plain owner/repo; correct it and run again." }
    $common = git -C $Root rev-parse --path-format=absolute --git-common-dir
    if ($LASTEXITCODE -ne 0 -or -not $common) { throw "git rev-parse --git-common-dir failed in $Root, so the target's clone can't be found." }
    $folder = Join-Path (Split-Path -Parent (Split-Path -Parent $common)) $target.Split('/')[1]
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) { throw "The plan's target, $target, has no clone at $folder; clone it, or the person's fork of it, there and run again." }
    $prefix = git -C $folder rev-parse --show-prefix 2>$null
    if ($LASTEXITCODE -ne 0 -or $prefix) { throw "$folder isn't the root of a clone of the plan's target, $target; clone it, or the person's fork of it, there and run again." }
    $branch = git -C $Root branch --show-current
    $cloneBranch = git -C $folder branch --show-current
    if ($LASTEXITCODE -ne 0 -or -not $branch -or $cloneBranch -ne $branch) { throw "The target's clone isn't on the plan's branch, '$branch', but on '$cloneBranch', at $folder, so a step would commit on another branch; switch it to '$branch' and run again." }
    $folder
}

# The files git status lists as changed in a folder's repository, each as a path from its root, and the old path of a
# renamed one too; a failed read stops. -z and core.quotePath=false give each path as it is, with no quotes. With
# -Unstaged, only a path the working tree changed since the index, the paths git add can still stage: one already
# staged, such as a deletion by git rm or a rename's old path, is in the commit as it is, and git add fails on it.
function Get-ChangedFile([string]$Folder, [switch]$Unstaged) {
    # Git writes paths as UTF-8, while PowerShell decodes a command's output with the console's encoding, which on a
    # Windows console is an OEM code page: read this call's output as UTF-8.
    $encoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
        $out = (git -C $Folder -c core.quotePath=false status --porcelain -z --untracked-files=all) -join "`n"
    }
    finally { [Console]::OutputEncoding = $encoding }
    if ($LASTEXITCODE -ne 0) { throw "git status failed in $Folder." }
    $fields = $out -split "`0"
    for ($i = 0; $i -lt $fields.Count; $i++) {
        if ($fields[$i].Length -lt 4) { continue }
        if (-not $Unstaged -or $fields[$i][1] -ne ' ') { $fields[$i].Substring(3) }
        if ($fields[$i].Substring(0, 2) -match '[RC]') {
            $i++
            if (-not $Unstaged -and $i -lt $fields.Count) { $fields[$i] }
        }
    }
}

# Test-Prelude, the rule Get-PlanState.ps1 checks the Landing section's prelude by, also checks the plan's copy of it.
function Get-PreludeRule([string]$StateScript) {
    $rule = if (Test-Path -LiteralPath $StateScript -PathType Leaf) { [Management.Automation.Language.Parser]::ParseFile($StateScript, [ref]$null, [ref]$null).Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-Prelude' }, $true) }
    if (-not $rule) { throw "$StateScript has no Test-Prelude function; Invoke-PlanSteps.ps1 needs the Get-PlanState.ps1 of the same workflow beside it." }
    [scriptblock]::Create($rule.Extent.Text)
}
. (Get-PreludeRule (Join-Path $PSScriptRoot 'Get-PlanState.ps1'))

function Get-PlanStep([string]$Text) {
    $lines = $Text -split "`r?`n"
    $steps = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^### \[([ xX!?])\] (\d+)\. (.+?)\s*$') {
            $s = [pscustomobject]@{ Marker = $Matches[1].ToLower(); Number = [int]$Matches[2]; Title = $Matches[3]; Text = ''; DoneWhen = $null; NamesNoFile = $false; Files = @(); Escalation = @() }
            $body = @($lines[$i])
            for ($j = $i + 1; $j -lt $lines.Count -and $lines[$j] -notmatch '^#{1,3} '; $j++) { $body += $lines[$j] }
            $s.Text = ($body -join "`n").Trim()
            $dw = $body | Where-Object { $_ -match '^\s*-\s*Done when:\s*`(.+)`\s*$' } | Select-Object -First 1
            if ($dw -and $dw -match '`(.+)`') { $s.DoneWhen = $Matches[1] }
            $s.NamesNoFile = [bool]($body | Where-Object { $_ -match '^\s*-\s*Files:\s*none\b' } | Select-Object -First 1)
            # The paths a Files line gives in backticks, which an outside plan's step commits alone, written as git
            # lists them: with / and no leading ./ .
            $filesLine = $body | Where-Object { $_ -match '^\s*-\s*Files:' } | Select-Object -First 1
            if ($filesLine) { $s.Files = @([regex]::Matches($filesLine, '`([^`]+)`') | ForEach-Object { ($_.Groups[1].Value -replace '\\', '/') -replace '^\./', '' }) }
            $s.Escalation = @($body | Where-Object { $_ -match '^\s*-\s*Escalation:' } | ForEach-Object { $_.Trim() })
            $steps += $s
        }
    }
    $steps
}

function Set-StepMarker([string]$Text, [int]$Number, [string]$Marker) {
    [regex]::Replace($Text, "(?m)^### \[[ xX!?]\] $Number\. ", "### [$Marker] $Number. ")
}

# Appends lines to the end of a step's block (before the next heading or trailing blank lines).
function Add-StepLine([string]$Text, [int]$Number, [string[]]$NewLines) {
    if (-not $NewLines) { return $Text }
    $nl = if ($Text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = [Collections.Generic.List[string]]($Text -split "`r?`n")
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^### \[[ xX!?]\] $Number\. ") { $start = $i; break } }
    if ($start -lt 0) { return $Text }
    $end = $start + 1
    while ($end -lt $lines.Count -and $lines[$end] -notmatch '^#{1,3} ') { $end++ }
    $insert = $end
    while ($insert - 1 -gt $start -and $lines[$insert - 1].Trim() -eq '') { $insert-- }
    $lines.InsertRange($insert, [string[]]$NewLines)
    $lines -join $nl
}

function Invoke-DoneWhen([string]$Command) {
    # The plan's prelude, from the "- Prelude: `command`" line of its Context for the executor, sets up the shell first.
    $line = [regex]::Match((Read-Plan), '(?m)^\s*-\s*Prelude:(.*)$')
    $prelude = [regex]::Match($line.Groups[1].Value, '^\s*`([^`]+)`')
    if ($line.Success -and -not $prelude.Success) { throw "The plan's line '- Prelude:$($line.Groups[1].Value.TrimEnd())' doesn't hold one command in backticks, so no Done-when command can run; write it as - Prelude: ``<command>``, copied from the Landing section of AGENTS.md, and run again." }
    if ($prelude.Success) {
        if (-not (Test-Prelude $prelude.Groups[1].Value $repo)) { throw "The plan's - Prelude: line, $($prelude.Groups[1].Value), isn't a prelude the workflow can run: one command on one line, and a script in the repository that exists when it names one, so no Done-when command can run; copy the prelude from the Landing section of AGENTS.md and run again." }
        $Command = "`$global:LASTEXITCODE = 0; try { . $($prelude.Groups[1].Value) } catch { `$_; `"prelude failed`"; exit 2 }; if (-not `$? -or `$LASTEXITCODE) { `"prelude failed`"; exit 2 }; $Command"
    }
    Push-Location $repo
    try {
        $out = & pwsh -NoProfile -NonInteractive -Command $Command 2>&1 | Out-String
        $code = $LASTEXITCODE
        if ($prelude.Success -and $code -eq 2 -and $out.TrimEnd() -match '(^|\n)prelude failed$') { throw "The plan's prelude, $($prelude.Groups[1].Value), failed, so no Done-when command can run; fix it and run again.`n$out" }
        [pscustomobject]@{ ExitCode = $code; Output = $out }
    }
    finally { Pop-Location }
}

# Runs Copilot CLI: offline against Ollama (local) or with a GitHub-hosted model (copilot).
function Invoke-CopilotCli([string]$Prompt, [string]$Mode, [string]$UseModel, [string]$LogFile, [string[]]$Extra = @()) {
    $saved = @{}
    foreach ($k in $byokVars) { $saved[$k] = [Environment]::GetEnvironmentVariable($k, 'Process') }
    if ($Mode -eq 'local') {
        $set = @{ COPILOT_OFFLINE = 'true'; COPILOT_PROVIDER_BASE_URL = "$Server/v1"; COPILOT_MODEL = $UseModel; COPILOT_PROVIDER_MAX_PROMPT_TOKENS = '120000'; COPILOT_PROVIDER_MAX_OUTPUT_TOKENS = '8192' }
        foreach ($k in $byokVars) { [Environment]::SetEnvironmentVariable($k, $set[$k], 'Process') }
        $modelArgs = @()
    }
    else {
        foreach ($k in $byokVars) { [Environment]::SetEnvironmentVariable($k, $null, 'Process') }
        $modelArgs = @('--model', $UseModel)
    }
    # An outside plan's executor and planner work in the target's clone, outside the folder the CLI trusts.
    $pathArgs = @(if ($clone) { '--allow-all-paths' })
    Push-Location $repo
    try { & $copilot @modelArgs @Extra @pathArgs --trust-folder --allow-all-tools --no-ask-user -p $Prompt 2>&1 | Tee-Object -FilePath $LogFile | Out-Host }
    finally {
        Pop-Location
        foreach ($k in $byokVars) { [Environment]::SetEnvironmentVariable($k, $saved[$k], 'Process') }
    }
}

function Invoke-Planner([string]$Prompt, [string]$LogFile) {
    switch ($Replan) {
        'claude' {
            $dirArgs = @(if ($clone) { '--add-dir', $clone })
            Push-Location $repo
            try { & claude -p $Prompt --model $ReplanModel --permission-mode auto @dirArgs 2>&1 | Tee-Object -FilePath $LogFile | Out-Host }
            finally { Pop-Location }
        }
        'copilot' { Invoke-CopilotCli $Prompt 'copilot' $ReplanModel $LogFile @('--reasoning-effort', 'high') }
        'local' { Invoke-CopilotCli $Prompt 'local' $ReplanModel $LogFile }
    }
}

function Save-Commit([string]$Message, [switch]$AllowEmpty, [string]$Clone, [string[]]$Files) {
    if ($NoCommit) { return }
    $at = $repo
    if ($Clone) {
        # An outside plan's step commits in the target's clone, staging only the files its Files line lists.
        $at = $Clone
        # Only a listed file the working tree changed: git add fails on a listed path that is missing and unchanged, and
        # on one already staged as deleted.
        $stage = @(Get-ChangedFile $Clone -Unstaged | Where-Object { $_ -in $Files })
        if ($stage) {
            git -C $Clone --literal-pathspecs add -A -- @stage | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "git add failed in $Clone for $($stage -join ', ')." }
        }
    }
    else {
        # The plan is a local working file: never stage it, whatever the repository's .gitignore says.
        git -C $repo add -A -- . ":(exclude)$planRel" | Out-Null
    }
    git -C $at diff --cached --quiet
    if ($LASTEXITCODE -eq 0 -and -not $AllowEmpty) { return }
    $commit = @('commit', '-q', '-m', $Message)
    if ($AllowEmpty) { $commit += '--allow-empty' }
    git -C $at @commit | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "git commit failed (exit $LASTEXITCODE): $Message" }
}

# True only when the state script exits 0 and its pr line is -: the branch has no pull request yet. An open, merged or
# closed pull request, unknown, no pr line or a run that fails is not, since none of them rules out an open one.
function Test-NoRequest {
    $state = @(& pwsh -NoProfile -File (Join-Path $PSScriptRoot 'Get-PlanState.ps1') -Path $repo -NoFetch 2>$null)
    $LASTEXITCODE -eq 0 -and [bool]@($state | Where-Object { $_ -match '^pr: -\s*$' }).Count
}

# Appends a line to the end of the plan's ## Decisions section, before the blank lines that close it.
function Add-DecisionLine([string]$Text, [string]$Line) {
    $nl = if ($Text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = [Collections.Generic.List[string]]($Text -split "`r?`n")
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^## Decisions\s*$') { $start = $i; break } }
    if ($start -lt 0) { throw "The plan has no '## Decisions' section to record the re-plan under; add one, add the line '$Line' to it, and run again." }
    $end = $start + 1
    while ($end -lt $lines.Count -and $lines[$end] -notmatch '^#{1,2} ') { $end++ }
    $insert = $end
    while ($insert - 1 -gt $start -and $lines[$insert - 1].Trim() -eq '') { $insert-- }
    $lines.Insert($insert, $Line)
    $lines -join $nl
}

# Records a re-plan. When the state script reads no pull request for the branch: an empty "Re-plan step N" commit,
# which ship-plan drops before the branch's first push, holding any file the planner changed. Otherwise, since no push
# to an open pull request's branch is forced and an empty commit would reach the default branch when it merges, a line
# under the plan's Decisions instead, which replan-step counts as such a commit, and a "Plan step N" commit only for a
# file the planner changed.
function Save-Replan([int]$Number, [string]$Title) {
    if ($NoCommit) { return }
    if (Test-NoRequest) { Save-Commit "Re-plan step ${Number}: $Title" -AllowEmpty }
    else {
        Write-Plan (Add-DecisionLine (Read-Plan) "- Re-plan step ${Number}: $Title")
        Save-Commit "Plan step ${Number}: $Title"
    }
}

# Runs one step through the executor; returns passed, escalated or failed.
function Invoke-Step($s) {
    $basePrompt = (Get-HybridPromptText -Name 'execute-step' -Placeholder "$($s.Number)") +
    "`nStep text, copied from $planRel (the runner verifies the Done-when command and records the step marker itself):`n`n$($s.Text)`n"
    if ($clone) { $basePrompt += "`nThe plan's Target: line makes it an outside plan: the step's files lie in the target's clone at $clone, and each path on its Files line is relative to that folder.`n" }
    $prompt = $basePrompt
    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        Write-Host "`n=== Step $($s.Number): $($s.Title) — attempt $attempt of $MaxAttempts ($Executor, $Model) ===" -ForegroundColor Cyan
        $planBefore = Read-Plan
        Invoke-CopilotCli $prompt $Executor $Model (Join-Path $logDir ('step-{0}-attempt-{1}.log' -f $s.Number, $attempt))
        $after = Get-PlanStep (Read-Plan) | Where-Object Number -EQ $s.Number | Select-Object -First 1
        Write-Plan $planBefore
        $changed = if ($clone) { @(Get-ChangedFile $clone) } else { git -C $repo status --porcelain | Where-Object { $_.Substring(3).Trim('"') -ne $planRel } }
        if ($after -and ($after.Marker -eq '?' -or $after.Escalation.Count -gt $s.Escalation.Count)) {
            $note = @($after.Escalation | Where-Object { $_ -notin $s.Escalation })
            if (-not $note) { $note = @('- Escalation: the executor stopped without a note; see its log.') }
            Write-Plan (Add-StepLine (Set-StepMarker (Read-Plan) $s.Number '?') $s.Number $note)
            Write-Host "Step $($s.Number) escalated: $($note -join ' ')" -ForegroundColor Yellow
            return [pscustomobject]@{ Result = 'escalated'; Attempts = $attempt; Detail = ($note -join "`n") }
        }
        if (-not $changed -and -not $s.NamesNoFile) {
            Write-Host 'The executor changed no files; not counting this attempt as done.' -ForegroundColor Yellow
            $prompt = $basePrompt + "`nA previous attempt changed no files. Make the step's changes, or — if the step cannot be done as written — escalate it with [?] and an Escalation line.`n"
            $lastFailure = 'The executor changed no files.'
            continue
        }
        $unlisted = @(if ($clone) { $changed | Where-Object { $_ -notin $s.Files } })
        if ($unlisted) {
            Write-Host "The executor changed files the step doesn't list in ${clone}: $($unlisted -join ', ')" -ForegroundColor Yellow
            $prompt = $basePrompt + "`nA previous attempt changed files the step doesn't list in the target's clone at ${clone}: $($unlisted -join ', '). Undo those changes there, with git -C, and change only the files the step lists.`n"
            $lastFailure = "The executor changed files the step doesn't list in ${clone}: $($unlisted -join ', ')"
            continue
        }
        Write-Host "--- Verifying: $($s.DoneWhen)" -ForegroundColor Cyan
        $check = Invoke-DoneWhen $s.DoneWhen
        if ($check.ExitCode -eq 0) {
            Write-Plan (Set-StepMarker (Read-Plan) $s.Number 'x')
            Save-Commit "Plan step $($s.Number): $($s.Title)" -Clone $clone -Files $s.Files
            Write-Host "Step $($s.Number) passed." -ForegroundColor Green
            return [pscustomobject]@{ Result = 'passed'; Attempts = $attempt; Detail = '' }
        }
        $tail = ($check.Output -split "`r?`n" | Select-Object -Last 60) -join "`n"
        Write-Host "Done-when failed (exit $($check.ExitCode))." -ForegroundColor Yellow
        $prompt = $basePrompt + "`nA previous attempt did not finish this step. The Done-when command ``$($s.DoneWhen)`` exited with code $($check.ExitCode). Its last output was:`n`n``````text`n$tail`n```````n`nFix the cause if it is a mistake in your edit; escalate if it needs a decision or a change the step does not list.`n"
        $lastFailure = "Done-when ``$($s.DoneWhen)`` exited $($check.ExitCode):`n$tail"
    }
    Write-Plan (Set-StepMarker (Read-Plan) $s.Number '!')
    [pscustomobject]@{ Result = 'failed'; Attempts = $MaxAttempts; Detail = $lastFailure }
}

# --- Pre-flight -------------------------------------------------------------------------------
$all = Get-PlanStep (Read-Plan)
if (-not $all) { throw "No steps found. Headings must look like '### [ ] 1. Title'." }
$missing = $all | Where-Object { -not $_.DoneWhen }
if ($missing) { throw "Step(s) $($missing.Number -join ', ') have no '- Done when: ``command``' line." }
$clone = Get-TargetClone (Read-Plan) $repo

"Plan: $planPath"
if ($clone) { "Target clone: $clone (an outside plan: each step commits there, and none in the plan's worktree)" }
"Executor: $Executor ($Model)   Re-plan: $Replan$(if ($Replan -ne 'none') { " ($ReplanModel, up to $MaxReplans per step)" })"
$all | Format-Table @{ n = 'Step'; e = { $_.Number } }, @{ n = 'Status'; e = { switch ($_.Marker) { 'x' { 'done' } '!' { 'failed' } '?' { 'needs re-plan' } default { 'pending' } } } }, Title, DoneWhen -AutoSize | Out-String -Width 220
if ($DryRun) {
    $first = $all | Where-Object { $_.Marker -eq ' ' -and (-not $Step -or $_.Number -in $Step) } | Select-Object -First 1
    if ($first) { "--- Prompt for step $($first.Number) ---"; (Get-HybridPromptText -Name 'execute-step' -Placeholder "$($first.Number)") + "`nStep text, copied from $planRel`:`n`n$($first.Text)" }
    return
}
if (-not $AllowDirty) {
    $dirty = git -C $repo status --porcelain | Where-Object { $_.Substring(3).Trim('"') -ne $planRel }
    if ($dirty) { throw "Uncommitted changes besides $planRel. Commit or stash them, or pass -AllowDirty.`n$($dirty -join "`n")" }
}
# An outside plan's clone holds only the plan's work, so -AllowDirty, which covers the plan's worktree, never covers it,
# and -NoCommit would leave one step's files to fail the next as files it doesn't list.
$cloneDirty = @(if ($clone) { Get-ChangedFile $clone })
if ($cloneDirty) { throw "Uncommitted changes in the target's clone at $clone. An outside plan's clone holds only the plan's work: commit, stash or discard them first, since -AllowDirty covers the plan's worktree alone.`n$($cloneDirty -join "`n")" }
if ($clone -and $NoCommit) { throw "An outside plan's steps commit in the target's clone, so -NoCommit can't run it: a step's uncommitted files would fail the next step as files it doesn't list." }
if (-not $NoCommit -and -not (git -C $repo config user.email)) {
    throw "Git has no user.email for $repo, so step commits would fail. Set one (git config --global user.name/user.email) or pass -NoCommit."
}
if ($clone -and -not (git -C $clone config user.email)) {
    throw "Git has no user.email for $clone, so step commits would fail. Set one (git config --global user.name/user.email)."
}
if ($Step) { $text = Read-Plan; foreach ($n in $Step) { $text = Set-StepMarker $text $n ' ' }; Write-Plan $text }

# --- Main loop --------------------------------------------------------------------------------
$results = [Collections.Generic.List[object]]::new()
$replans = @{}
$exitCode = 0
while ($true) {
    $s = Get-PlanStep (Read-Plan) | Where-Object { $_.Marker -eq ' ' -and (-not $Step -or $_.Number -in $Step) } | Select-Object -First 1
    if (-not $s) { break }
    if (-not $s.DoneWhen) { throw "Step $($s.Number) has no '- Done when:' line." }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-Step $s
    $note = if (-not $clone -or $r.Result -ne 'passed') { '' } elseif ($s.NamesNoFile) { 'no commit: the step changed no file' } else { "committed in $clone; no commit in the worktree" }
    $results.Add([pscustomobject]@{ Step = $s.Number; Result = $r.Result; Attempts = $r.Attempts; Seconds = [int]$sw.Elapsed.TotalSeconds; Title = $s.Title; Note = $note })
    if ($r.Result -eq 'passed') { continue }

    $code = if ($r.Result -eq 'escalated') { 2 } else { 1 }
    if ($Replan -eq 'none') { $exitCode = $code; break }
    $count = [int]$replans[$s.Number]
    if ($count -ge $MaxReplans) {
        Write-Host "Step $($s.Number) was re-planned $count times and still came back; it needs you." -ForegroundColor Red
        $exitCode = 3; break
    }
    $replans[$s.Number] = $count + 1
    Write-Host "`n=== Re-planning step $($s.Number) with $Replan ($ReplanModel), round $($count + 1) of $MaxReplans ===" -ForegroundColor Magenta
    $replanInput = "Step $($s.Number) ($($s.Title)) $(if ($r.Result -eq 'escalated') { 'was escalated by the executor' } else { 'failed verification' }):`n$($r.Detail)`n`n" +
    'You are running non-interactively inside the step runner: do not ask questions. Fix the plan only — do not implement the step and do not commit; the runner hands the re-planned step back to the executor model and commits the result. When you are done, the step heading must read "### [ ] N. <title>" and its Escalation line must be gone. If a decision truly needs the user, leave the step marked [?] and explain why in its Escalation line.'
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $beforePlan = Get-PlanStep (Read-Plan) | Where-Object Number -EQ $s.Number | Select-Object -First 1
    Invoke-Planner (Get-HybridPromptText -Name 'replan-step' -Placeholder $replanInput) (Join-Path $logDir ('replan-step-{0}-round-{1}.log' -f $s.Number, ($count + 1)))
    $afterPlan = Get-PlanStep (Read-Plan) | Where-Object Number -EQ $s.Number | Select-Object -First 1
    if ($afterPlan -and $afterPlan.Marker -in '?', '!' -and $afterPlan.Escalation.Count -eq 0 -and $afterPlan.Text -ne $beforePlan.Text) {
        Write-Plan (Set-StepMarker (Read-Plan) $s.Number ' ')
        $afterPlan.Marker = ' '
        Write-Host "The planner revised step $($s.Number) and cleared its escalation; handing it back as [ ]." -ForegroundColor Cyan
    }
    Save-Replan $s.Number $s.Title
    $results.Add([pscustomobject]@{ Step = $s.Number; Result = "re-planned ($Replan)"; Attempts = 1; Seconds = [int]$sw.Elapsed.TotalSeconds; Title = $(if ($afterPlan) { $afterPlan.Title } else { '(removed)' }); Note = '' })
    if ($afterPlan -and $afterPlan.Marker -in '?', '!') {
        Write-Host "The planner left step $($s.Number) marked [$($afterPlan.Marker)]; it needs you." -ForegroundColor Red
        $exitCode = 3; break
    }
    if ($afterPlan -and $afterPlan.Marker -eq 'x') {
        $check = Invoke-DoneWhen $afterPlan.DoneWhen
        if ($check.ExitCode -ne 0) {
            Write-Plan (Set-StepMarker (Read-Plan) $s.Number '!')
            Write-Host "The planner marked step $($s.Number) done, but its Done-when check fails; it needs you." -ForegroundColor Red
            $exitCode = 3; break
        }
        $unlisted = @(if ($clone) { Get-ChangedFile $clone | Where-Object { $_ -notin $afterPlan.Files } })
        if ($unlisted) {
            Write-Plan (Set-StepMarker (Read-Plan) $s.Number '!')
            Write-Host "The planner marked step $($s.Number) done, but changed files in ${clone} that the step doesn't list: $($unlisted -join ', '); it needs you." -ForegroundColor Red
            $exitCode = 3; break
        }
        Write-Host "The planner completed step $($s.Number) itself; its Done-when check passes." -ForegroundColor Green
        # An outside plan's step the planner completed commits in the target's clone, as the executor's would.
        if ($clone) {
            $tip = git -C $clone rev-parse HEAD
            if ($LASTEXITCODE -ne 0) { throw "git rev-parse HEAD failed in $clone." }
            Save-Commit "Plan step $($s.Number): $($afterPlan.Title)" -Clone $clone -Files $afterPlan.Files
            $newTip = git -C $clone rev-parse HEAD
            if ($LASTEXITCODE -ne 0) { throw "git rev-parse HEAD failed in $clone." }
            # The re-plan's row says whether the step was committed in the clone, and a step that changed no listed file
            # wasn't; Save-Replan records the re-plan itself in the worktree.
            $results[$results.Count - 1].Note = if ($newTip -ne $tip) { "committed in $clone" } else { 'no commit: the step changed no file' }
        }
    }
}

$results | Format-Table -AutoSize | Out-String -Width 200
switch ($exitCode) {
    0 { "All requested steps passed. Logs: $logDir" }
    1 { "A step failed and is marked [!]. Re-plan it (replan-step), or rerun with -Replan claude|copilot|local. Logs: $logDir" }
    2 { "A step needs re-planning and is marked [?]. Re-plan it (replan-step), or rerun with -Replan claude|copilot|local. Logs: $logDir" }
    3 { "Stopped: re-planning did not resolve the step. Logs: $logDir" }
}
exit $exitCode
