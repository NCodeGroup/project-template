<#
.SYNOPSIS
    Install the plan-and-execute workflow into a repository or your user profile.

.DESCRIPTION
    Safe to re-run; overwrites the files it generates from templates\.

    Variants (VS Code agents):
      Local    Hybrid Planner / Local Implementer / Hybrid Reviewer / Hybrid Orchestrator / Hybrid Runner
               — Opus plans; Sonnet reviews, coordinates and runs the other stages; the shack PC's local model executes.
      Copilot  Copilot Planner / Copilot Implementer / Copilot Reviewer / Copilot Orchestrator / Copilot Runner
               — Opus plans; Sonnet reviews, coordinates and runs the other stages; Claude Sonnet 5.5 executes (-CopilotExecutorModel).

    Targets and where they write:
      VSCode      -Repo: .github\agents\<variant agents>.agent.md, .github\prompts\<template>.prompt.md
                  -User: ~\.copilot\agents (Copilot harness)
      Claude      -Repo: .claude\commands\<template>.md, .claude\command-parts\<template>\<part>.md, .claude\agents\plan-executor.md
                  -User: ~\.claude\commands, ~\.claude\command-parts, ~\.claude\agents
      CopilotCli  -Repo: .github\skills\<template>\SKILL.md, .github\agents\plan-executor.agent.md, planning-stage.agent.md, workflow-stage.agent.md,
                         .github\copilot\settings.json (model: -CliStageModel; contextTier: long_context; includeCoAuthoredBy: false;
                         its other settings kept)
                  -User: ~\.copilot\skills, ~\.copilot\agents

    Version file: records the template version it installed in .template-version, one line: git describe of this
    clone (the newest v* tag, -<n>-g<sha> past it, -dirty with uncommitted changes), or "unknown" outside a Git
    checkout. -Repo writes it at the repository root; -User writes it in ~\.claude\ (Claude) and ~\.copilot\
    (VSCode, CopilotCli). -NoVersionMarker skips it, as tools\Update-Template.ps1 does, because a project made
    from the template renders its own .template-version from .copier-answers.yml.

    The installer also writes Get-PlanState.ps1, which /ship-plan, /continue-plan and /finish-plan run, and check-default-branch.mjs, which Stop the Line runs, to .template\ (-Repo), or to ~\.claude\ and ~\.copilot\ (-User).
    It writes watch-pull-requests.mjs, which Watch the Pull Request runs, beside each check-default-branch.mjs.

    Claude Code commands, VS Code prompts and Copilot CLI skills of templates with a "worktree" field all start with that tool's section that puts the plan in a git worktree of its own (create), puts an analysis or a decision record in one (analyze), moves the session into it (join), or removes it once the work is pushed (finish): templates\_claude-worktree-*.md for Claude Code, templates\_copilot-worktree-*.md for Copilot.

    A template's text marks a section as a part with a line {{PART:<name>|<case>}} before it and a line {{/PART}} after it (the template's ADR-0906). A Copilot CLI skill takes each part out into references\<name>.md beside its SKILL.md, which opens with a note to read it whole first and then each part whose case applies, and a list of its parts with their cases, and holds one line that names the part where its text stood; it deletes the skill's references\ folder before it writes the skill, so a part whose token is gone doesn't stay. The Copilot worktree section a skill starts with is split the same way.
    A Claude Code command is split the same way too (the template's ADR-0953): its file is the entry, and its parts are command-parts\<command>\<name>.md in the same .claude folder, outside commands\, so Claude Code makes no command of one. The installer stops when a part would hold $ARGUMENTS, which Claude Code fills in only in the command's own file.
    VS Code prompts, the agents and New-PlanPrompt.ps1 keep each part's text in place, word for word.

    A template's "targets" field limits it to the targets it names, such as "targets: Claude" for run-issues, which only Claude Code gets; without it a template goes to every target.

    A template's "command" field names the command, prompt file and skill it installs as, its own name by default: run-issues-copilot has "targets: VSCode, CopilotCli" and "command: run-issues", so Copilot Chat and Copilot CLI get their own /run-issues; run-issues-all-in-copilot, address-feedback-copilot, run-feedback-copilot and run-epic-copilot give them /run-issues-all-in, /address-feedback, /run-feedback and /run-epic the same way.

    A template whose role is fable-planner, plan-fable and replan-fable, is a Claude Code command with "model: fable" and "effort: high"; it opens with templates\_fable-model.md, ahead of its worktree section, which has a session on another model hand the planning to a subagent on Fable.

    VS Code model names use "<model name> (<vendor>)"; the Settings dropdown for
    chat.planAgent.defaultModel lists the exact names. Copilot CLI uses model IDs such as
    claude-sonnet-5.5 (see `copilot help config`); Claude Code uses aliases such as sonnet or full model IDs such as claude-sonnet-5-5.

.EXAMPLE
    .\Install-HybridWorkflow.ps1 -User
    .\Install-HybridWorkflow.ps1 -Repo C:\src\my-project
    .\Install-HybridWorkflow.ps1 -Repo . -Variant Copilot -CopilotExecutorModel 'Claude Haiku 5.5 (copilot)'
#>
param(
    [string]$Repo,
    [switch]$User,
    [ValidateSet('Local', 'Copilot', 'Both')][string]$Variant = 'Both',
    [ValidateSet('VSCode', 'Claude', 'CopilotCli')][string[]]$Target = @('VSCode', 'Claude', 'CopilotCli'),
    [string]$PlannerModel = 'Claude Opus 5.5 (copilot)',
    [string]$ReviewerModel = 'Claude Sonnet 5.5 (copilot)',
    [string]$LocalModel = 'qwen3.6:35b-a3b-coding (ollama-models)',
    [string]$FastLocalModel = 'ornith:9b (ollama-models)',
    [string]$CopilotExecutorModel = 'Claude Sonnet 5.5 (copilot)',
    [string]$CopilotFastModel = 'Claude Haiku 5.5 (copilot)',
    [string]$ClaudeExecutorModel = 'sonnet',
    [string]$CliExecutorModel = 'claude-sonnet-5.5',
    [string]$CliPlanningModel = 'claude-opus-5.5',
    [string]$CliStageModel = 'claude-sonnet-5.5',
    [switch]$NoVersionMarker
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'HybridWorkflow.psm1') -Force
if (-not $Repo -and -not $User) { throw 'Specify -Repo <path>, -User, or both.' }
$templateDir = Get-HybridTemplateDir

$utf8 = New-Object Text.UTF8Encoding $false
$written = [Collections.Generic.List[string]]::new()
function Q([string]$s) { '"' + $s.Replace('\', '\\').Replace('"', '\"') + '"' }
function Write-Generated([string]$Path, [string]$Content) {
    New-Item -ItemType Directory -Force (Split-Path $Path) | Out-Null
    [IO.File]::WriteAllText($Path, ($Content.TrimEnd() + "`n"), $utf8)
    $written.Add($Path)
}
function Expand-Token([string]$Text, [hashtable]$Tokens) {
    foreach ($k in $Tokens.Keys) { $Text = $Text.Replace("{{$k}}", [string]$Tokens[$k]) }
    $Text
}
# Renders an agent-style template: front matter tokens, then includes in the body, with each part's text in place.
function Get-RenderedFile([string]$Path, [hashtable]$Tokens) {
    $f = Read-HybridTemplateFile $Path
    Expand-Token "---`n$($f.FrontMatter)`n---`n$(Expand-HybridPart (Expand-HybridInclude $f.Body))" $Tokens
}
# Stops when the repository's ignore rules match a part's file: Git never commits such a part, as .gitignore's PLAN.md
# would match references/plan.md where Git ignores case, so it would exist only on this disk. A folder that isn't in a
# Git working tree, such as a plain folder, has no ignore rules: Git is asked that once, at the first part.
function Assert-PartKept([string]$Root, [string]$Folder, [string]$What, [string[]]$Name) {
    if (-not $Name) { return }
    if ($null -eq $script:inWorkTree) { $script:inWorkTree = "$(git -C $Root rev-parse --is-inside-work-tree 2>$null)".Trim() -eq 'true' }
    if (-not $script:inWorkTree) { return }
    $partPaths = @($Name | ForEach-Object { "$Folder/$_.md" })
    $ignored = @(git -C $Root check-ignore -- @partPaths 2>$null)
    $checkExit = $LASTEXITCODE
    if ($checkExit -eq 0) { throw "The repository's ignore rules match $($ignored -join ', '), a part of the $What, so Git would never commit it: give the part another name." }
    # Exit 1 means no part is ignored; any other exit code is a failed read, which answers nothing.
    if ($checkExit -ne 1) { throw "git -C '$Root' check-ignore failed with exit code $checkExit, so the installer can't tell whether the repository's ignore rules match a part of the ${What}: run it to see Git's message." }
}
# The template version of this clone: the newest v* tag, -<n>-g<sha> past it, -dirty with uncommitted changes.
function Get-TemplateVersion {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return 'unknown' }
    $version = git -C $PSScriptRoot describe --tags --always --dirty --match 'v[0-9]*' 2>$null
    if ($LASTEXITCODE -or -not $version) { return 'unknown' }
    "$version".Trim()
}

$variants = [ordered]@{}
if ($Variant -in 'Local', 'Both') {
    $variants.Local = @{
        Tokens = @{
            PLANNER_AGENT = 'Hybrid Planner'; RUNNER_AGENT = 'Hybrid Runner'; IMPLEMENTER_AGENT = 'Local Implementer'; REVIEWER_AGENT = 'Hybrid Reviewer'; ORCHESTRATOR_AGENT = 'Hybrid Orchestrator'
            EXECUTOR_LABEL = 'the local model on the shack PC'; EXECUTOR_MODEL = $LocalModel; FAST_EXECUTOR_MODEL = $FastLocalModel
        }
        Files  = @{ planner = 'hybrid-planner'; implementer = 'local-implementer'; reviewer = 'hybrid-reviewer'; orchestrator = 'hybrid-orchestrator'; runner = 'hybrid-runner' }
    }
}
if ($Variant -in 'Copilot', 'Both') {
    $variants.Copilot = @{
        Tokens = @{
            PLANNER_AGENT = 'Copilot Planner'; RUNNER_AGENT = 'Copilot Runner'; IMPLEMENTER_AGENT = 'Copilot Implementer'; REVIEWER_AGENT = 'Copilot Reviewer'; ORCHESTRATOR_AGENT = 'Copilot Orchestrator'
            EXECUTOR_LABEL = ($CopilotExecutorModel -replace '\s*\([^)]*\)\s*$', ''); EXECUTOR_MODEL = $CopilotExecutorModel; FAST_EXECUTOR_MODEL = $CopilotFastModel
        }
        Files  = @{ planner = 'copilot-planner'; implementer = 'copilot-implementer'; reviewer = 'copilot-reviewer'; orchestrator = 'copilot-orchestrator'; runner = 'copilot-runner' }
    }
}
foreach ($v in $variants.Values) { $v.Tokens.PLANNER_MODEL = $PlannerModel; $v.Tokens.REVIEWER_MODEL = $ReviewerModel }

$claudeRole = @{
    planner      = "model: opus`neffort: high"
    'fable-planner' = "model: fable`neffort: high"
    analyst      = "model: opus`neffort: high"
    orchestrator = "model: sonnet`neffort: high"
    reviewer     = "model: sonnet`neffort: high"
    executor     = 'model: inherit'
}
# The section that puts a plan in a worktree of its own (create), puts an analysis or a decision record in one (analyze), moves the session to it (join), or removes it (finish), for Claude Code ($Tool is claude) or Copilot ($Tool is copilot). With -KeepParts, each part token stays, for the installer to split a Copilot skill or a Claude Code command by; without it, each part's text stays in place.
function Get-WorktreeSection([string]$Tool, [string]$Kind, [switch]$KeepParts) {
    $path = Join-Path $templateDir "_$Tool-worktree-$Kind.md"
    if ($Kind -notin 'create', 'analyze', 'join', 'finish' -or -not (Test-Path -LiteralPath $path)) { throw "Unknown worktree value '$Kind'; use create, analyze, join or finish." }
    $section = Expand-HybridInclude (Read-HybridTemplateFile $path).Body
    if (-not $KeepParts) { $section = Expand-HybridPart $section }
    $section.TrimEnd()
}
$vscodeModel = @{ planner = $PlannerModel; analyst = $PlannerModel; orchestrator = $ReviewerModel; reviewer = $ReviewerModel }
$skillInput = 'the request given after the command name'

$templates = Get-HybridTemplateList
$agentTemplates = Get-ChildItem $templateDir -Filter '*.agent.md' -File

$dest = @()
if ($Repo) {
    $root = (Resolve-Path $Repo).Path
    # Whether $root is in a Git working tree; Assert-PartKept asks Git at the first part it checks.
    $inWorkTree = $null
    $dest += [pscustomobject]@{ Scope = 'repo'; Agents = "$root/.github/agents"; Prompts = "$root/.github/prompts"; Skills = "$root/.github/skills"; ClaudeCommands = "$root/.claude/commands"; ClaudeParts = "$root/.claude/command-parts"; ClaudeAgents = "$root/.claude/agents"; CopilotVersionFile = "$root/.template-version"; ClaudeVersionFile = "$root/.template-version"; ClaudeStateFile = "$root/.template/Get-PlanState.ps1"; CopilotStateFile = "$root/.template/Get-PlanState.ps1"; ClaudeStateScript = 'pwsh -NoProfile -File .template/Get-PlanState.ps1'; CopilotStateScript = 'pwsh -NoProfile -File .template/Get-PlanState.ps1'; ClaudeCheckScript = '.template/check-default-branch.mjs'; CopilotCheckScript = '.template/check-default-branch.mjs' }
}
if ($User) {
    $dest += [pscustomobject]@{ Scope = 'user'; Agents = "$HOME/.copilot/agents"; Prompts = $null; Skills = "$HOME/.copilot/skills"; ClaudeCommands = "$HOME/.claude/commands"; ClaudeParts = "$HOME/.claude/command-parts"; ClaudeAgents = "$HOME/.claude/agents"; CopilotVersionFile = "$HOME/.copilot/.template-version"; ClaudeVersionFile = "$HOME/.claude/.template-version"; ClaudeStateFile = "$HOME/.claude/Get-PlanState.ps1"; CopilotStateFile = "$HOME/.copilot/Get-PlanState.ps1"; ClaudeStateScript = 'pwsh -NoProfile -File "$HOME/.claude/Get-PlanState.ps1"'; CopilotStateScript = 'pwsh -NoProfile -File "$HOME/.copilot/Get-PlanState.ps1"'; ClaudeCheckScript = '$HOME/.claude/check-default-branch.mjs'; CopilotCheckScript = '$HOME/.copilot/check-default-branch.mjs' }
}

$version = if (-not $NoVersionMarker) { Get-TemplateVersion }
foreach ($d in $dest) {
    if ('VSCode' -in $Target) {
        foreach ($v in $variants.Values) {
            foreach ($a in $agentTemplates) {
                $role = $a.Name -replace '\.agent\.md$'
                Write-Generated (Join-Path $d.Agents "$($v.Files[$role]).agent.md") (Get-RenderedFile $a.FullName ($v.Tokens + @{ STATE_SCRIPT = $d.CopilotStateScript }))
            }
        }
        if ($d.Prompts) {
            foreach ($t in $templates) {
                if ('VSCode' -notin $t.Targets) { continue }
                $promptModels = [Collections.Generic.List[object]]::new()
                if ($t.Role -ne 'executor') { $promptModels.Add([pscustomobject]@{ Suffix = ''; Model = $vscodeModel[$t.Role] }) }
                else {
                    if ($variants.Copilot) { $promptModels.Add([pscustomobject]@{ Suffix = ''; Model = $CopilotExecutorModel }) }
                    if ($variants.Local) { $promptModels.Add([pscustomobject]@{ Suffix = $(if ($variants.Copilot) { '-local' } else { '' }); Model = $LocalModel }) }
                }
                $hint = $t.ArgumentHint
                if ($t.Worktree -in 'join', 'finish') { $hint += "; the plan's worktree name when several are open" }
                foreach ($m in $promptModels) {
                    $body = Get-HybridPromptText -Name $t.Name -Placeholder "`${input:details:$hint}" -StateScript $d.CopilotStateScript -CheckScript $d.CopilotCheckScript -TemplateFeedback
                    if ($t.Worktree) { $body = (Get-WorktreeSection copilot $t.Worktree) + "`n`n## Task`n`n" + $body }
                    $fm = "---`ndescription: $(Q $t.Description)`nargument-hint: $(Q $hint)`nagent: agent`nmodel: $(Q $m.Model)`n---`n"
                    Write-Generated (Join-Path $d.Prompts "$($t.Command)$($m.Suffix).prompt.md") ($fm + $body)
                }
            }
        }
    }
    if ('Claude' -in $Target) {
        foreach ($t in $templates) {
            if ('Claude' -notin $t.Targets) { continue }
            $body = Get-HybridPromptText -Name $t.Name -Placeholder '$ARGUMENTS' -StateScript $d.ClaudeStateScript -CheckScript $d.ClaudeCheckScript -TemplateFeedback -KeepParts
            $hint = $t.ArgumentHint
            if ($t.Worktree) { $body = (Get-WorktreeSection claude $t.Worktree -KeepParts) + "`n`n## Task`n`n" + $body }
            if ($t.Role -eq 'fable-planner') { $body = (Read-HybridTemplateFile (Join-Path $templateDir '_fable-model.md')).Body.TrimEnd() + "`n`n" + $body }
            if ($t.Worktree -in 'join', 'finish') { $hint += "; the plan's worktree name when several are open" }
            $fm = "---`ndescription: $(Q $t.Description)`nargument-hint: $(Q "[$hint]")`n$($claudeRole[$t.Role])`ndisable-model-invocation: true`n---`n"
            $partsFolder = Join-Path $d.ClaudeParts $t.Command
            if (Test-Path -LiteralPath $partsFolder) { Remove-Item -LiteralPath $partsFolder -Recurse -Force }
            $partsName = "$(if ($d.Scope -eq 'user') { '~/' }).claude/command-parts/$($t.Command)/"
            $split = Split-HybridPart $body $partsName
            if ($split.Parts.Count) { $body = (Get-HybridPartNote $split.Parts $partsName) + "`n`n" + $split.Body }
            # Claude Code fills in $ARGUMENTS in the command's own file alone (the template's ADR-0953 decision 4).
            $withInput = @($split.Parts.Keys | Where-Object { $split.Parts[$_].Text.Contains('$ARGUMENTS') })
            if ($withInput) { throw "The part $($withInput -join ', ') of the $($t.Command) command holds `$ARGUMENTS, which Claude Code replaces only in the command's entry: end the part before {{INPUT}}, or start it after." }
            Write-Generated (Join-Path $d.ClaudeCommands "$($t.Command).md") ($fm + $body)
            foreach ($name in $split.Parts.Keys) { Write-Generated (Join-Path $partsFolder "$name.md") $split.Parts[$name].Text }
            if ($d.Scope -eq 'repo') { Assert-PartKept $root ".claude/command-parts/$($t.Command)" "$($t.Command) command" @($split.Parts.Keys) }
        }
        Write-Generated (Join-Path $d.ClaudeAgents 'plan-executor.md') (Get-RenderedFile "$templateDir/plan-executor.claude.md" @{ CLAUDE_EXECUTOR_MODEL = $ClaudeExecutorModel })
    }
    if ('CopilotCli' -in $Target) {
        foreach ($t in $templates) {
            if ('CopilotCli' -notin $t.Targets) { continue }
            $body = Get-HybridPromptText -Name $t.Name -Placeholder $skillInput -StateScript $d.CopilotStateScript -CheckScript $d.CopilotCheckScript -TemplateFeedback -KeepParts
            if ($t.Worktree) { $body = (Get-WorktreeSection copilot $t.Worktree -KeepParts) + "`n`n## Task`n`n" + $body }
            $fm = "---`nname: $($t.Command)`ndescription: $(Q $t.Description)`n---`n"
            $references = Join-Path (Join-Path $d.Skills $t.Command) 'references'
            if (Test-Path -LiteralPath $references) { Remove-Item -LiteralPath $references -Recurse -Force }
            $split = Split-HybridPart $body
            if ($split.Parts.Count) { $body = (Get-HybridPartNote $split.Parts) + "`n`n" + $split.Body }
            Write-Generated (Join-Path $d.Skills "$($t.Command)\SKILL.md") ($fm + $body)
            foreach ($name in $split.Parts.Keys) { Write-Generated (Join-Path $references "$name.md") $split.Parts[$name].Text }
            if ($d.Scope -eq 'repo') { Assert-PartKept $root ".github/skills/$($t.Command)/references" "$($t.Command) skill" @($split.Parts.Keys) }
        }
        Write-Generated (Join-Path $d.Agents 'plan-executor.agent.md') (Get-RenderedFile "$templateDir/plan-executor.cli.md" @{ CLI_EXECUTOR_MODEL = $CliExecutorModel })
        Write-Generated (Join-Path $d.Agents 'planning-stage.agent.md') (Get-RenderedFile "$templateDir/planning-stage.cli.md" @{ CLI_PLANNING_MODEL = $CliPlanningModel })
        Write-Generated (Join-Path $d.Agents 'workflow-stage.agent.md') (Get-RenderedFile "$templateDir/workflow-stage.cli.md" @{ CLI_STAGE_MODEL = $CliStageModel })
        if ($d.Scope -eq 'repo') {
            # Copilot CLI starts a session in the repository on -CliStageModel and adds no co-author trailer (the
            # template's ADR-0947 decision 8); every other setting the file holds stays as it is. A repository's model
            # drops the user's own contextTier, so the file names the tier too (ADR-0972).
            $copilotSettingsPath = Join-Path $root '.github/copilot/settings.json'
            $copilotSettings = [ordered]@{}
            if (Test-Path -LiteralPath $copilotSettingsPath) {
                try { $copilotSettings = Get-Content -Raw -LiteralPath $copilotSettingsPath | ConvertFrom-Json -AsHashtable }
                catch { throw "$copilotSettingsPath isn't valid JSON, so the installer can't set its model, contextTier and includeCoAuthoredBy: fix or delete it, then run the installer again. $($_.Exception.Message)" }
                if ($copilotSettings -isnot [Collections.IDictionary]) { throw "$copilotSettingsPath holds no JSON object, so the installer can't set its model, contextTier and includeCoAuthoredBy: fix or delete it, then run the installer again." }
            }
            $copilotSettings['model'] = $CliStageModel
            $copilotSettings['contextTier'] = 'long_context'
            $copilotSettings['includeCoAuthoredBy'] = $false
            # ConvertTo-Json ends its lines with CRLF on Windows; every generated file is LF.
            Write-Generated $copilotSettingsPath (($copilotSettings | ConvertTo-Json -Depth 20).Replace("`r`n", "`n"))
        }
    }
    $stateFiles = @(
        if ('VSCode' -in $Target -or 'CopilotCli' -in $Target) { $d.CopilotStateFile }
        if ('Claude' -in $Target) { $d.ClaudeStateFile }
    ) | Select-Object -Unique
    foreach ($file in $stateFiles) { Write-Generated $file ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Get-PlanState.ps1'))) }
    # Stop the Line runs check-default-branch.mjs from the folder that holds Get-PlanState.ps1.
    foreach ($file in $stateFiles) { Write-Generated (Join-Path (Split-Path -Parent $file) 'check-default-branch.mjs') ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'check-default-branch.mjs'))) }
    # Watch the Pull Request runs watch-pull-requests.mjs from the same folder.
    foreach ($file in $stateFiles) { Write-Generated (Join-Path (Split-Path -Parent $file) 'watch-pull-requests.mjs') ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'watch-pull-requests.mjs'))) }
    if ($version) {
        $versionFiles = @(
            if ('VSCode' -in $Target -or 'CopilotCli' -in $Target) { $d.CopilotVersionFile }
            if ('Claude' -in $Target) { $d.ClaudeVersionFile }
        ) | Select-Object -Unique
        foreach ($file in $versionFiles) { Write-Generated $file $version }
    }
}

"Wrote $($written.Count) files (variant: $Variant; targets: $($Target -join ', ')):"
$written | ForEach-Object { "  $_" }
