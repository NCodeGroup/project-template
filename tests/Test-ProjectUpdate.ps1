<#
.SYNOPSIS
    Update a rendered project through two template versions with its own .template\Update-Project.ps1: the handover to the new version's script, the three kinds of file, a second run, and a conflict.

.DESCRIPTION
    Tests a committed, tagged (v0.1.0) snapshot of the current working tree in the work folder (-Work), so
    uncommitted template changes are tested too. Renders a python project and runs its .template\Update-Project.ps1
    to v0.2.0, which hands the update over to the new version's script, replaces template-owned files, merges merged
    files, leaves project-owned files alone and refuses to commit on the default branch. Then runs it again, which
    changes nothing, and to v0.3.0, which conflicts. Prints PASS or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-ProjectUpdate.ps1

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-project-update-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-project-update-test-$PID")
)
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
function Edit-File([string]$Path, [string]$Old, [string]$New) {
    $full = (Resolve-Path -LiteralPath $Path).Path
    $text = [IO.File]::ReadAllText($full)
    if (-not $text.Contains($Old)) { throw "'$Old' not found in $full." }
    [IO.File]::WriteAllText($full, $text.Replace($Old, $New))
}
function Invoke-Git {
    # A fixture commit's message needn't follow the template's commit-msg hook, which a project that updated has on.
    $noHooks = if ($args -contains 'commit') { @('-c', 'core.hooksPath=') } else { @() }
    git -c user.name=template-test -c user.email=template-test@example.invalid @noHooks @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'
# v0.1.0 holds a part of a Copilot skill that v0.2.0 drops, as an update of a split skill can.
$droppedPart = '.github/skills/plan-feature/references/dropped-part.md'
$addedPart = '.github/skills/plan-feature/references/added-part.md'
$tplUrl = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl -BeforeCommit {
    $null = New-Item -ItemType Directory -Force 'template/.github/skills/plan-feature/references'
    Set-Content -LiteralPath 'template/.github/skills/plan-feature/references/dropped-part.md' 'A part dropped in v0.2.0.' -NoNewline
}

# Get-PreReleaseAnswer and Invoke-TemplateRender from the template's script, with a stand-in Copier that records its arguments: the render's pre_release comes from -Data, else from AGENTS.md's Landing section.
$preRelease = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path (Split-Path -Parent $PSScriptRoot) 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'ConvertTo-CopierValue', 'Get-PreReleaseAnswer', 'Get-Answer', 'Get-OptInData', 'Get-LicenseData', 'Invoke-TemplateRender') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $recorded = [Collections.Generic.List[string]]::new()
    function Invoke-Copier { $recorded.Clear(); foreach ($a in $args) { $recorded.Add("$a") } }
    # Set-Variable: only the loaded functions read TemplateClone and Data, which the script analyzer can't see.
    Set-Variable -Name TemplateClone -Value $tpl
    $untrackedText = "## Landing`n`n- pre-release: untracked`n"
    $cases = [ordered]@{
        'untracked'       = @{ Agents = $untrackedText; Data = @{}; Want = 'untracked' }
        'tracked'         = @{ Agents = "## Landing`n`n- pre-release: tracked`n"; Data = @{}; Want = 'tracked' }
        'no-line'         = @{ Agents = "## Landing`n`n- draft: no`n"; Data = @{}; Want = 'tracked' }
        'outside-landing' = @{ Agents = "## Other`n`n- pre-release: untracked`n`n## Landing`n`n- draft: no`n"; Data = @{}; Want = 'tracked' }
        'no-agents'       = @{ Agents = $null; Data = @{}; Want = 'tracked' }
        'data-wins'       = @{ Agents = $untrackedText; Data = @{ pre_release = 'tracked' }; Want = 'tracked' }
    }
    foreach ($name in $cases.Keys) {
        $project = Join-Path $Work "pre-release-$name"
        $null = New-Item -ItemType Directory -Path $project -Force
        if ($null -ne $cases[$name].Agents) { [IO.File]::WriteAllText((Join-Path $project 'AGENTS.md'), $cases[$name].Agents) }
        Set-Variable -Name Data -Value $cases[$name].Data
        # Get-Answer reads .copier-answers.yml in the current folder.
        [IO.File]::WriteAllText((Join-Path $project '.copier-answers.yml'), "stack: python`n")
        Push-Location $project
        try { $null = Invoke-TemplateRender v0.1.0 (Join-Path $project 'out') }
        finally { Pop-Location }
        $got = @($recorded | Where-Object { $_ -like 'pre_release=*' })
        if ($got.Count -ne 1 -or $got[0] -ne "pre_release=$($cases[$name].Want)") { "${name}: $($got -join ',')" }
    }
}
Check 'unit: the render takes pre_release from -Data, else untracked only from the Landing section''s - pre-release: untracked line' (-not $preRelease) ($preRelease -join ' | ')

$managerGaps = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path (Split-Path -Parent $PSScriptRoot) 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-OptInData') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $managerCases = [ordered]@{
        'node-without-answer' = @{ Answers = "stack: node`n"; Given = @{}; Want = 'package_manager=npm' }
        'node-with-answer'    = @{ Answers = "stack: node`npackage_manager: yarn`n"; Given = @{}; Want = '' }
        'node-data'           = @{ Answers = "stack: node`n"; Given = @{ package_manager = 'pnpm' }; Want = '' }
        'python'              = @{ Answers = "stack: python`n"; Given = @{}; Want = '' }
    }
    foreach ($name in $managerCases.Keys) {
        $case = $managerCases[$name]
        $dir = Join-Path $Work "package-manager-$name"
        $null = New-Item -ItemType Directory -Path $dir -Force
        [IO.File]::WriteAllText((Join-Path $dir '.copier-answers.yml'), $case.Answers)
        Push-Location $dir
        try { $got = @(Get-OptInData $case.Given | Where-Object { $_ -like 'package_manager=*' }) -join ',' }
        finally { Pop-Location }
        if ($got -ne $case.Want) { "${name}: '$got'" }
    }
}
Check 'unit: an update gives a Node.js project whose answers lack package_manager npm, and gives no other project or answer one' (-not $managerGaps) ($managerGaps -join ' | ')

Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data 'project_name=Test python' --data 'stack=python' --data 'workflow_tools=[claude, copilot, local]' $tplUrl (Join-Path $Work 'python')

$project = Join-Path $Work 'python'
$hadDroppedPart = Test-Path -LiteralPath (Join-Path $project $droppedPart)
# Each project runs its own copy of the update script.
$updateProject = Join-Path $project '.template\Update-Project.ps1'
$handoffMarker = 'Update-Project.ps1 from v0.2.0 is running.'
$rules = '.github/instructions/project-template.instructions.md'
$added = '.claude/commands/added-in-v0.2.0.md'
Push-Location $project
try {
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
    # The project edits its own and its merged files, as it should, and edits and deletes template-owned files, which it shouldn't.
    Edit-File AGENTS.md "- (Add the project's conventions here, and any template rule this project overrides.)" '- Local convention added in the project.'
    # A project from before the pre-release line has none, which means tracked.
    Edit-File AGENTS.md "- pre-release: untracked`n" ''
    Edit-File README.md '## AI-Assisted Workflow' '## AI-Assisted Workflow in This Project'
    [IO.File]::AppendAllText((Resolve-Path -LiteralPath .gitignore).Path, "local-cache/`n")
    Edit-File CLAUDE.md '## Claude Code' '## Claude Code, Edited in the Project'
    # A local edit the target version also makes, and below a deletion it also makes: the update discards and restores nothing there (#432).
    Edit-File .claude/commands/plan-feature.md 'description: "Plan a new feature for the executor model to build"' 'description: "Plan a new feature, updated in v0.2.0"'
    # A local edit the target version also makes, in a file whose other lines the target version also changes: the
    # update keeps it and lists nothing there (#488).
    Edit-File .claude/commands/plan-tests.md 'description: "Plan tests for risky or untested code"' 'description: "Plan tests, updated in v0.2.0"'
    # Dependabot moves an action pin of a template-owned workflow past the template's: the update keeps it (#495).
    $scorecard = Join-Path $project '.github/workflows/scorecard.yml'
    $scorecardText = [IO.File]::ReadAllText($scorecard)
    $bumpedText = [regex]::Replace($scorecardText, 'upload-sarif@[0-9a-f]{40} # v[0-9.]+', 'upload-sarif@0123456789abcdef0123456789abcdef01234567 # v999.0.0')
    if ($bumpedText -ceq $scorecardText) { throw "No upload-sarif pin in $scorecard." }
    [IO.File]::WriteAllText($scorecard, $bumpedText)
    Remove-Item -LiteralPath .claude/commands/plan-docs.md, .vscode/extensions.json, .claude/commands/analyze-decision.md
    Invoke-Git add -A; Invoke-Git commit -q -m 'Local edits'
    $projectOwnedHashes = (Get-FileHash -LiteralPath AGENTS.md, README.md).Hash -join ','
}
finally { Pop-Location }

# v0.2.0 changes the project-owned files, another part of .gitignore, CLAUDE.md and the rules, and removes and adds a template file.
Push-Location (Join-Path $tpl 'template')
try {
    Edit-File AGENTS.md.jinja 'Run from the repository root in PowerShell 7.' 'Run from the root of the {{ project_name }} repository in PowerShell 7.'
    $draftLine = "- draft: {% if code_review is defined and code_review %}yes{% else %}no{% endif %}`n"
    Edit-File AGENTS.md.jinja $draftLine "$draftLine- pre-release-check: {{ pre_release }}`n"
    Edit-File README.md.jinja '{{ project_description }}' '{{ project_description }} Updated.'
    Edit-File AGENTS.md.jinja "- (Add the project's conventions here, and any template rule this project overrides.)" '- Local convention added in the project.'
    Edit-File README.md.jinja '## AI-Assisted Workflow' '## AI-Assisted Workflow in This Project'
    Edit-File .gitignore.jinja 'Thumbs.db' "Thumbs.db`ndesktop.ini"
    Edit-File CLAUDE.md '## Claude Code' '## Claude Code, Updated'
    Edit-File "$rules.jinja" '## Conventions' '## Conventions, Updated'
    Edit-File .vscode/extensions.json.jinja '"editorconfig.editorconfig"' '"editorconfig.editorconfig", "example.added-in-v0-2-0"'
    Edit-File .claude/commands/plan-feature.md 'description: "Plan a new feature for the executor model to build"' 'description: "Plan a new feature, updated in v0.2.0"'
    Edit-File .claude/commands/plan-tests.md 'description: "Plan tests for risky or untested code"' 'description: "Plan tests, updated in v0.2.0"'
    Edit-File .claude/commands/plan-tests.md 'argument-hint: "[Module, feature or folder to cover]"' 'argument-hint: "[Module, feature or folder to cover, in v0.2.0]"'
    Edit-File .github/workflows/scorecard.yml.jinja 'timeout-minutes: 15' 'timeout-minutes: 20'
    Remove-Item -LiteralPath .claude/commands/analyze-decision.md
    Set-Content -LiteralPath $added 'Added in v0.2.0.' -NoNewline
    Remove-Item -LiteralPath $droppedPart
    Set-Content -LiteralPath $addedPart 'A part added in v0.2.0.' -NoNewline
    # A new version of the update script, which the project's v0.1.0 copy must hand the update over to.
    Edit-File .template/Update-Project.ps1 "`$ErrorActionPreference = 'Stop'`n" "`$ErrorActionPreference = 'Stop'`n'$handoffMarker'`n"
}
finally { Pop-Location }
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'Template change'; Invoke-Git tag v0.2.0 }
finally { Pop-Location }

# On the default branch the update refuses before it changes anything.
Push-Location $project
try {
    Invoke-Git update-ref refs/remotes/origin/main HEAD
    Invoke-Git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    $before = git rev-parse HEAD
    $refusal = try { & $updateProject | Out-Null; 'no refusal' } catch { $_.Exception.Message }
    Check 'update: refuses to commit on the default branch' ($refusal.Contains('git switch -c build/project-template-v0.2.0') -and (git rev-parse HEAD) -eq $before -and -not (git status --porcelain)) $refusal
    Invoke-Git symbolic-ref --delete refs/remotes/origin/HEAD
    Invoke-Git update-ref -d refs/remotes/origin/main
}
finally { Pop-Location }

$output = & $updateProject | Out-String
Push-Location $project
try {
    Check 'update: hands over to the v0.2.0 script through a blob-filtered clone' ($output.Contains('Handing the update over to the v0.2.0 version') -and $output.Contains($handoffMarker) -and (Select-String -LiteralPath .template/Update-Project.ps1 -SimpleMatch $handoffMarker -Quiet)) $output.Trim()
    Check 'update: one commit, nothing left over' (((git log -1 --format=%s) -eq 'Update from project-template v0.2.0') -and ((git rev-list --count HEAD) -eq 3) -and -not (git status --porcelain)) $output.Trim()
    $gitVersion = [version]((git version) -replace '^git version (\d+\.\d+\.\d+).*$', '$1')
    Check 'update: replaces the false Git version warning from Copier' (-not $output.Contains('installed to improve updates') -and ($gitVersion -lt [version]'2.55' -or $output.Contains('copier-org/copier#2759'))) $output.Trim()
    Check 'update: project-owned files untouched' (((Get-FileHash -LiteralPath AGENTS.md, README.md).Hash -join ',') -eq $projectOwnedHashes)
    $ownedListText = if (Test-Path -LiteralPath .template/template-owned.txt) { Get-Content -Raw -LiteralPath .template/template-owned.txt } else { '' }
    $ownedListLines = @($ownedListText -split "`n" | Where-Object { $_ })
    [string[]]$ownedSorted = $ownedListLines; [Array]::Sort($ownedSorted, [StringComparer]::Ordinal)
    Check 'update: commits .template/template-owned.txt, the files the template owns here in ordinal order, without a merged or project-owned file or the list itself' ((git ls-files -- .template/template-owned.txt) -and $ownedListText.EndsWith("`n") -and -not $ownedListText.Contains("`r") -and $ownedListLines -ccontains '.github/instructions/project-template.instructions.md' -and (Test-Path -LiteralPath .gitignore) -and $ownedListLines -cnotcontains '.gitignore' -and $ownedListLines -cnotcontains 'AGENTS.md' -and $ownedListLines -cnotcontains 'README.md' -and $ownedListLines -cnotcontains '.template/template-owned.txt' -and ($ownedSorted -join '|') -ceq ($ownedListLines -join '|')) "$($ownedListLines.Count) lines"
    Check 'update: lists .template/template-owned.txt, which it writes and stages, as added under Template v0.1.0 -> v0.2.0:' ($output -match '(?m)^  added     \.template/template-owned\.txt\r?$') $output.Trim()
    $owned = if ($output -match '(?s)The template changed these project-owned files.*?(?=\r?\n\r?\nCommitted)') { $Matches[0] } else { '' }
    Check 'update: shows project-owned changes rendered with the project answers' ($owned -match '(?m)^  AGENTS\.md:\r?$' -and $owned.Contains('+Run from the root of the Test python repository in PowerShell 7.') -and $owned -notmatch '\{%|\{\{' -and $owned -notmatch '(?m)^  README\.md') $output.Trim()
    Check 'update: leaves out project-owned changes the project already has' ($owned -match '(?m)^  AGENTS\.md:\r?$' -and -not $owned.Contains('+- Local convention added in the project.') -and $owned -notmatch '(?m)^  README\.md') $output.Trim()
    Check 'update: renders project-owned changes with the pre-release AGENTS.md names, tracked without the line' ($owned.Contains('+- pre-release-check: tracked') -and -not $owned.Contains('pre-release-check: untracked')) $output.Trim()
    $gitignore = Get-Content -LiteralPath .gitignore -Raw
    Check 'update: merged file keeps the project''s edit and gains the template''s' ($gitignore.Contains('local-cache/') -and $gitignore.Contains('desktop.ini'))
    Check 'update: deleted merged file stays deleted' (-not (Test-Path -LiteralPath .vscode/extensions.json))
    Check 'update: template-owned files replaced' ((Select-String -LiteralPath $rules -Pattern '## Conventions, Updated' -Quiet) -and (Select-String -LiteralPath CLAUDE.md -Pattern '## Claude Code, Updated' -Quiet))
    Check 'update: edit to a template-owned file discarded and reported' ((-not (Select-String -LiteralPath CLAUDE.md -Pattern 'Edited in the Project' -Quiet)) -and $output -match '(?s)Local edits discarded.*\n  CLAUDE\.md')
    Check 'update: deleted template-owned file restored and reported' ((Test-Path -LiteralPath .claude/commands/plan-docs.md) -and $output -match '(?s)Restored.*\n  \.claude/commands/plan-docs\.md')
    Check 'update: lists neither a local edit the new version also makes nor a deleted file it also deletes (#432)' ((Select-String -LiteralPath .claude/commands/plan-feature.md -SimpleMatch 'Plan a new feature, updated in v0.2.0' -Quiet) -and $output -notmatch '(?m)^  \.claude/commands/(plan-feature|analyze-decision)\.md\r?$') $output.Trim()
    Check 'update: lists no local edit the new version keeps beside changes of its own to the file (#488)' ((Select-String -LiteralPath .claude/commands/plan-tests.md -SimpleMatch 'Plan tests, updated in v0.2.0' -Quiet) -and (Select-String -LiteralPath .claude/commands/plan-tests.md -SimpleMatch 'folder to cover, in v0.2.0' -Quiet) -and $output -notmatch '(?m)^  \.claude/commands/plan-tests\.md\r?$') $output.Trim()
    Check 'update: keeps an action pin the project moved past the new version''s and lists it as kept, not as a discarded edit (#495)' ((Select-String -LiteralPath .github/workflows/scorecard.yml -SimpleMatch 'upload-sarif@0123456789abcdef0123456789abcdef01234567 # v999.0.0' -Quiet) -and (Select-String -LiteralPath .github/workflows/scorecard.yml -SimpleMatch 'timeout-minutes: 20' -Quiet) -and $output -match '(?m)^  \.github/workflows/scorecard\.yml: github/codeql-action/upload-sarif v999\.0\.0, where the template pins v' -and $output -notmatch '(?m)^  \.github/workflows/scorecard\.yml\r?$') $output.Trim()
    Check 'update: file removed from the template deleted' (-not (Test-Path -LiteralPath .claude/commands/analyze-decision.md))
    Check 'update: file added to the template created' ([bool](git ls-files -- $added))
    Check 'update: a part a Copilot skill gains is created, and one it drops is deleted' ($hadDroppedPart -and [bool](git ls-files -- $addedPart) -and -not (Test-Path -LiteralPath $droppedPart)) $output.Trim()
    Check 'update: no conflict markers or .rej files' (-not (git grep -lE '^(<<<<<<<|>>>>>>>) ') -and -not (Get-ChildItem -Recurse -Filter '*.rej' -File))
    Check 'update: answers record v0.2.0' ((Get-Content -LiteralPath .copier-answers.yml -Raw) -match '(?m)^_commit: v0\.2\.0$')
    Check 'update: .template-version records v0.2.0' ((Get-Content -LiteralPath .template-version -Raw) -eq "v0.2.0`n")
    Check 'update: enables the hooks in the clone' (((git config core.hooksPath) -join '') -eq '.githooks')
    $head = git rev-parse HEAD
}
finally { Pop-Location }

$output = & $updateProject | Out-String
Check 'update: second run changes nothing' ($output.Contains('Already up to date') -and -not $output.Contains('Handing the update over') -and ((git -C $project rev-parse HEAD) -eq $head) -and -not (git -C $project status --porcelain)) $output.Trim()

# v0.3.0 changes the .gitignore line the project changed too, and CLAUDE.md, which the project edited again: one conflict.
Push-Location $project
try {
    Edit-File .gitignore 'Thumbs.db' 'Thumbs.db # project'
    Edit-File CLAUDE.md '## Claude Code, Updated' '## Claude Code, Edited Again'
    Invoke-Git commit -q -am 'More local edits'
    $head = git rev-parse HEAD
}
finally { Pop-Location }
Push-Location (Join-Path $tpl 'template')
try { Edit-File .gitignore.jinja 'Thumbs.db' 'Thumbs.db # template'; Edit-File CLAUDE.md '## Claude Code, Updated' '## Claude Code, Updated Again' }
finally { Pop-Location }
Push-Location $tpl
try { Invoke-Git commit -q -am 'Conflicting template change'; Invoke-Git tag v0.3.0 }
finally { Pop-Location }

$output = & $updateProject | Out-String
$exitCode = $LASTEXITCODE
Push-Location $project
try {
    Check 'update: a conflict exits 1 and commits nothing' (($exitCode -eq 1) -and ((git rev-parse HEAD) -eq $head)) $output.Trim()
    Check 'update: the conflict is inline, unmerged in git, and reported' (((Get-Content -LiteralPath .gitignore -Raw) -match '(?s)<<<<<<< before updating\nThumbs\.db # project\n=======\nThumbs\.db # template\n>>>>>>> after updating') -and ((git status --porcelain -- .gitignore) -match '^UU ') -and $output.Contains('conflict  .gitignore'))
    Check 'update: only merged files conflict; template-owned ones are still replaced' ((@(git diff --name-only --diff-filter=U) -join ',') -eq '.gitignore' -and (Select-String -LiteralPath CLAUDE.md -Pattern '## Claude Code, Updated Again' -Quiet))
    Edit-File .gitignore "<<<<<<< before updating`nThumbs.db # project`n=======`nThumbs.db # template`n>>>>>>> after updating" 'Thumbs.db # project'
    Invoke-Git add -A
    Check 'update: resolving and committing completes it' (-not (git diff --cached --check) -and $LASTEXITCODE -eq 0)
    Invoke-Git commit -q -m 'Update from project-template v0.3.0'
    Check 'update: answers record v0.3.0' ((Get-Content -LiteralPath .copier-answers.yml -Raw) -match '(?m)^_commit: v0\.3\.0$' -and -not (git status --porcelain))
}
finally { Pop-Location }

# A .NET project from before csharp_format has no such answer: an update keeps it out of the formatter, and -Data opts it in.
$dotnet = Join-Path $Work 'dotnet'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data 'project_name=Test dotnet' --data 'stack=dotnet' --data 'csharp_format=false' $tplUrl $dotnet
Push-Location $dotnet
try {
    $answersFile = (Resolve-Path -LiteralPath .copier-answers.yml).Path
    [IO.File]::WriteAllText($answersFile, ([IO.File]::ReadAllText($answersFile) -replace '(?m)^csharp_format:.*\r?\n', ''))
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
    $output = & (Join-Path $dotnet '.template\Update-Project.ps1') | Out-String
    Check 'update: a project without csharp_format stays out of the formatter and records csharp_format: false' (-not (Test-Path -LiteralPath .config/dotnet-tools.json) -and -not (Test-Path -LiteralPath .csharpierignore) -and (Get-Content -LiteralPath .copier-answers.yml -Raw) -match '(?m)^csharp_format: false\s*$') $output.Trim()
    $output = & (Join-Path $dotnet '.template\Update-Project.ps1') -Data @{ csharp_format = $true } | Out-String
    Check 'update: -Data csharp_format = $true adds the manifest and the ignore file' ((Test-Path -LiteralPath .config/dotnet-tools.json) -and (Test-Path -LiteralPath .csharpierignore)) $output.Trim()
}
finally { Pop-Location }

$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Project update tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Project update tests: PASSED'
exit 0
