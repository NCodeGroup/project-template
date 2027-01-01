<#
.SYNOPSIS
    Render the template for every stack and check the result: expected files, LF line endings, valid JSON, no leftover Jinja, no Markdown line that joins two list items, no citation of a template decision record the project doesn't have, and no line past 120 columns in CODE_OF_CONDUCT.md, docs/README.md, docs/assurance-case.md or a comment of .editorconfig, apart from a line that is one unbreakable token, such as a long link, and no comment line past 120 columns in any rendered file, which tests/node/comment-width.mjs finds. tests\Test-TemplateDotnet.ps1 builds the .NET layer. tests\Test-ProjectUpdate.ps1 and tests\Test-ProjectUpdateHooks.ps1 test a rendered project's update.

.DESCRIPTION
    Tests a committed, tagged (v0.1.0) snapshot of the current working tree in the work folder (-Work), so
    uncommitted template changes are tested too. Renders every stack, up to one render per processor at once, and checks YAML, the
    pwsh run: blocks and copier.yml's _exclude patterns with the Node.js scripts in tests/node, which use the yaml and nunjucks versions tests/node/package.json
    pins exactly; it installs them with pnpm install --frozen-lockfile when tests/node/node_modules doesn't hold what tests/node/pnpm-lock.yaml locks, so it needs Node.js and pnpm
    on PATH. It checks those scripts on small fixtures first. Also checks that .github/workflows/test-template.yml runs every tests/Test-*.ps1, sets up Node.js from .node-version and installs the Copier version tests/requirements.txt pins, which a Dependabot pip entry keeps current, that tests/node/package.json pins every package exactly and pnpm in its packageManager field, that tests/node has no lock file but pnpm-lock.yaml and its pnpm-workspace.yaml holds back versions younger than three days and fails on a dependency build script, that CI installs pnpm with a pinned pnpm/action-setup, and that a Dependabot npm entry keeps the packages current, that tests/requirements.txt pins only the Python programs the tests run and no Python file outside template/ is in the repository (ADR-0021), that this repository's own .github/workflows/code-review.yml is identical to the template's, and that the generated workflow files under template/ and at the repository root
    match a fresh run of workflow\Install-HybridWorkflow.ps1, and, with tests/node/command-size.mjs after its node --test cases, that each rendered command, prompt, skill and agent under template/ stays within its size budget in tests/command-size-budgets.json, printing the ten largest (ADR-0902 decision 12). tests\Test-Workflow.ps1 checks the workflow's text and scripts. Also checks that docs/tests.md links a page in docs/tests/ for every tests/Test-*.ps1 and docs/layout.md gives each its own item. It runs tests/Test-Markdown.ps1 in a child PowerShell, whatever -Only names, so README.md, USAGE.md, CONTRIBUTING.md and the docs pages keep the limits CI's Markdown job holds them to. It runs the code review auto-merge workflow's diff check, as rendered, against a stand-in for gh with fixture pages of changed files. It runs its merge-method choice the same way, against a stand-in that answers with fixture repository settings and branch rules. It checks that choice leaves the pull request for a person, turning on nothing, where the rules require no status check or the plan offers no rulesets, and fails where the rules can't be read for another reason. It checks each render's dev container (ADR-0062): the Dockerfile's one FROM names the stack's image by tag and digest, devcontainer.json pins each Feature to a version, builds the Dockerfile and runs .template/Initialize-DevContainer.ps1, which parses, Dependabot has the docker and devcontainers entries that move them, README.md and CONTRIBUTING.md point to it, and, where the render has copilot-setup-steps.yml, tests/node/check-devcontainer.mjs finds every step of it mirrored in the setup script. For the Python render, it runs the setup's Test-HashFiles on a fixture folder, and the setup script itself in a child pwsh with a stand-in python, which runs no step without a .py file, both pip lines with one and stops with a non-zero exit code when one fails. Prints PASS or FAIL
    per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-Template.ps1
    .\tests\Test-Template.ps1 -Only python, node

.PARAMETER Only
    Render only these cases, by name, given as an array or as one comma-joined string. A name that matches no case
    stops the run with exit code 2 before anything renders.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-test-<process ID> in the temp folder, the
    run's own: deleted when every check passes, kept when one fails.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string[]]$Only,
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-test-$PID")
)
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
# Returns "<file name>:<line>: <text>" for each if: of the workflow at $Path whose whole condition is a constant, with or
# without ${{ }} and quotes, such as if: false or if: ${{ true }}.
function Get-ConstantCondition([string]$Path) {
    $number = 0
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $number++
        if ($line -match '^\s*(?:- )?if:\s*["'']?(?:\$\{\{\s*)?(?:true|false|null|\d+)(?:\s*\}\})?["'']?\s*(?:#.*)?$') { "$(Split-Path -Leaf $Path):${number}: $($line.Trim())" }
    }
}
# One message per pwsh run: block in the YAML files that PowerShell can't parse, with ${{ }} expressions swapped for text.
function Get-PwshParseError([string[]]$Files) {
    $out = node "$repoRoot/tests/node/pwsh-steps.mjs" @Files 2>&1 | Out-String
    if ($LASTEXITCODE) { throw $out }
    foreach ($entry in @($out | ConvertFrom-Json)) {
        $script = [regex]::Replace($entry.run, '\$\{\{.*?\}\}', 'x', 'Singleline')
        $errors = $null
        [Management.Automation.Language.Parser]::ParseInput($script, [ref]$null, [ref]$errors) | Out-Null
        if ($errors) { "$([IO.Path]::GetFileName($entry.file)) ($($entry.step)): $(($errors | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Message)" }) -join '; ')" }
    }
}
# The run: block of the step with the given id in a workflow, dedented as YAML reads a block scalar: its lines up to the
# next line indented no deeper than run: itself. Empty when the step or its run: | block isn't there.
function Get-StepScript([string]$Workflow, [string]$Id) {
    $lines = $Workflow -split '\r?\n'
    $at = [array]::FindIndex($lines, [Predicate[string]] { param($l) $l -match "^\s+id: $([regex]::Escape($Id))\s*$" })
    if ($at -lt 0) { return '' }
    $runAt = [array]::FindIndex($lines, $at, [Predicate[string]] { param($l) $l -match '^\s+run: \|\s*$' })
    if ($runAt -lt 0) { return '' }
    $runIndent = $lines[$runAt].Length - $lines[$runAt].TrimStart().Length
    $block = @(for ($i = $runAt + 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i].Trim() -and $lines[$i].Length - $lines[$i].TrimStart().Length -le $runIndent) { break }
        $lines[$i]
    })
    $first = @($block | Where-Object { $_.Trim() })[0]
    if (-not $first) { return '' }
    $indent = $first.Length - $first.TrimStart().Length
    ($block | ForEach-Object { if ($_.Length -ge $indent) { $_.Substring($indent) } else { '' } }) -join "`n"
}
# Runs the code review auto-merge workflow's diff check as the runner does (pwsh, $ErrorActionPreference Stop), with gh
# as a stand-in that answers pulls/7/files of o/r with $Pages, the pages gh api --paginate --slurp prints. Returns what
# it wrote to GITHUB_OUTPUT, what it printed, the gh calls it made and the error it stopped with, if any.
function Invoke-AutoMergeDiffCheck([string]$Script, [object[]]$Pages, [string]$Folder) {
    $calls = [Collections.Generic.List[string]]::new()
    $json = '[' + ($(for ($i = 0; $i -lt $Pages.Count; $i++) { ConvertTo-Json -Compress -Depth 6 -InputObject @($Pages[$i]) }) -join ',') + ']'
    function gh { $calls.Add($args -join ' '); if (($args -join ' ') -eq 'api --paginate --slurp repos/o/r/pulls/7/files') { $json } else { throw "unexpected gh $($args -join ' ')" } }
    $output = Join-Path $Folder "output-$([guid]::NewGuid().ToString('N')).txt"
    $saved = @{ GH_REPO = $env:GH_REPO; PR_NUMBER = $env:PR_NUMBER; GITHUB_OUTPUT = $env:GITHUB_OUTPUT }
    $env:GH_REPO = 'o/r'; $env:PR_NUMBER = '7'; $env:GITHUB_OUTPUT = $output
    $printed = ''; $failed = ''
    try { $printed = (& ([scriptblock]::Create("`$ErrorActionPreference = 'Stop'`n$Script")) 2>&1 | Out-String).Trim() }
    catch { $failed = "$_" }
    finally { foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) } }
    $written = if (Test-Path -LiteralPath $output) { (Get-Content -LiteralPath $output -Raw).Trim() } else { '' }
    [pscustomobject]@{ Output = $written; Printed = $printed; Calls = @($calls); Error = $failed }
}
# Runs the code review auto-merge workflow's merge step as the runner does, with gh as a stand-in that answers the
# settings of o/r with $Settings and the rules of its main branch with $Pages. Returns what it printed, the gh calls it
# made and the error it stopped with, if any. $Pages may be 'upgrade' (the plan refuses rulesets, HTTP 403) or 'fail'
# (another refusal), or 'upgrade-not-403' (the upgrade text with HTTP 404); gh then prints the refusal's JSON for the
# rules and its 'gh: <message> (HTTP <status>)' line, and exits with 1.
function Invoke-AutoMergeMethod([string]$Script, [hashtable]$Settings, $Pages) {
    $calls = [Collections.Generic.List[string]]::new()
    $settingsJson = ConvertTo-Json -Compress -InputObject $Settings
    $refusal = if ($Pages -is [string]) { @{ upgrade = @('Upgrade to GitHub Pro or make this repository public to enable this feature.', 403); fail = @('Server Error', 500); 'upgrade-not-403' = @('Upgrade to GitHub Pro or make this repository public to enable this feature.', 404) }[$Pages] }
    $rulesJson = if ($refusal) { ConvertTo-Json -Compress -InputObject @{ message = $refusal[0] } } else { '[' + ($(for ($i = 0; $i -lt $Pages.Count; $i++) { ConvertTo-Json -Compress -Depth 6 -InputObject @($Pages[$i]) }) -join ',') + ']' }
    function gh { $global:LASTEXITCODE = 0; $call = $args -join ' '; $calls.Add($call); if ($call -eq 'repo view o/r --json mergeCommitAllowed,rebaseMergeAllowed,squashMergeAllowed') { $settingsJson } elseif ($call -eq 'api --paginate --slurp repos/o/r/rules/branches/main') { $rulesJson; if ($refusal) { "gh: $($refusal[0]) (HTTP $($refusal[1]))"; $global:LASTEXITCODE = 1 } } elseif ($call -notlike 'pr merge *') { throw "unexpected gh $call" } }
    $saved = @{ GH_REPO = $env:GH_REPO; BASE_REF = $env:BASE_REF; HEAD_SHA = $env:HEAD_SHA; PR_URL = $env:PR_URL }
    $env:GH_REPO = 'o/r'; $env:BASE_REF = 'main'; $env:HEAD_SHA = '0123456789abcdef0123456789abcdef01234567'; $env:PR_URL = 'https://github.com/o/r/pull/7'
    $printed = ''; $failed = ''
    try { $printed = (& ([scriptblock]::Create("`$ErrorActionPreference = 'Stop'`n$Script")) 2>&1 | Out-String).Trim() }
    catch { $failed = "$_" }
    finally { foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }; $global:LASTEXITCODE = 0 }
    [pscustomobject]@{ Printed = $printed; Calls = @($calls); Error = $failed }
}

# Runs the install-dotnet action's runtimes step as the runner does (pwsh, $ErrorActionPreference Stop) in a scratch
# folder whose build/Get-TestRuntimes.ps1 is a stand-in that runs $Printed. Returns what the step wrote to
# GITHUB_OUTPUT, with LF line endings.
function Invoke-RuntimesStep([string]$Script, [string]$Printed, [string]$Folder) {
    $stub = Join-Path $Folder "runtimes-step-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Force -Path (Join-Path $stub 'build') | Out-Null
    [IO.File]::WriteAllText((Join-Path $stub 'build/Get-TestRuntimes.ps1'), $Printed)
    $output = Join-Path $stub 'output.txt'
    $saved = $env:GITHUB_OUTPUT
    $env:GITHUB_OUTPUT = $output
    Push-Location -LiteralPath $stub
    try { & ([scriptblock]::Create("`$ErrorActionPreference = 'Stop'`n$Script")) | Out-Null }
    finally { Pop-Location; $env:GITHUB_OUTPUT = $saved }
    if (Test-Path -LiteralPath $output) { [IO.File]::ReadAllText($output).Replace("`r", '') } else { '' }
}

# Compares the links between the decision records in $Folder, a rendered docs/decisions/project-template: each
# amendment shows in the amended record's status line and index row and in the amending record's index row, and each
# supersession in the superseded record's status line and index row and in the superseding record's index row. Only
# records the folder has are compared. Returns one line per gap, and a line when it reads no record or no index row.
function Get-DecisionLinkGap([string]$Folder) {
    $numbers = { param([string]$Text) @([regex]::Matches($Text, '\b\d{4}\b') | ForEach-Object Value | Sort-Object -Unique) }
    $noteNumbers = { param([string]$Note, [string]$Kind) @($Note -split '[;,] (?=supersedes|amends|amended by|extends)' | Where-Object { $_.Trim() -match "^$Kind\b" } | ForEach-Object { & $numbers $_ } | Sort-Object -Unique) }
    $records = @{}
    foreach ($file in Get-ChildItem -LiteralPath $Folder -File -Filter '0*.md') {
        $lines = @(Get-Content -LiteralPath $file.FullName)
        $status = [string]@($lines | Where-Object { $_.StartsWith('- **Status:** ') })[0]
        $note = if ($status -match '^- \*\*Status:\*\* Accepted \((.*)\)$') { $Matches[1] } else { '' }
        $header = @{ Amends = ''; Supersedes = '' }
        foreach ($kind in 'Amends', 'Supersedes') {
            for ($at = 0; $at -lt $lines.Count; $at++) {
                if ($lines[$at].StartsWith("- **${kind}:** ")) {
                    $header[$kind] = $lines[$at]
                    for ($next = $at + 1; $next -lt $lines.Count -and $lines[$next] -match '^\s+\S'; $next++) { $header[$kind] += ' ' + $lines[$next] }
                    break
                }
            }
        }
        $records[$file.Name.Substring(0, 4)] = @{
            Amends       = @(@(& $noteNumbers $note 'amends') + @(& $numbers $header.Amends) | Sort-Object -Unique)
            AmendedBy    = @(& $noteNumbers $note 'amended by')
            Supersedes   = @(& $numbers $header.Supersedes)
            SupersededBy = @(if ($status -match '^- \*\*Status:\*\* Superseded by (\d{4})') { $Matches[1] })
        }
    }
    $rows = @{}
    $index = Join-Path $Folder 'README.md'
    if (Test-Path -LiteralPath $index) {
        foreach ($line in Get-Content -LiteralPath $index) {
            if ($line -match '^\| \[(\d{4})\]\(') {
                $number = $Matches[1]
                $note = if ($line -match '\(((?:supersedes|amends|amended by|extends)\b[^()]*)\) \|$') { $Matches[1] } else { '' }
                $rows[$number] = @{
                    Amends       = @(& $noteNumbers $note 'amends')
                    AmendedBy    = @(& $noteNumbers $note 'amended by')
                    Supersedes   = @(& $noteNumbers $note 'supersedes')
                    SupersededBy = @(if ($line -match '\(superseded by \[(\d{4})\]\(') { $Matches[1] })
                }
            }
        }
    }
    if (-not $records.Count) { 'no decision record read' }
    if (-not $rows.Count) { 'no index row read' }
    foreach ($number in @($records.Keys | Sort-Object)) {
        $record = $records[$number]
        $row = $rows[$number]
        foreach ($amended in @(@($record.Amends) + @($row.Amends) | Sort-Object -Unique)) { if ($records.ContainsKey($amended) -and $number -notin $records[$amended].AmendedBy) { "the status line of $amended doesn't name $number, which amends it" } }
        foreach ($amender in $record.AmendedBy) { if ($records.ContainsKey($amender) -and $number -notin $rows[$amender].Amends) { "the index row of $amender doesn't say it amends $number" } }
        if (($record.AmendedBy -join ', ') -ne ($row.AmendedBy -join ', ')) { "the index row of $number says amended by [$($row.AmendedBy -join ', ')], its status line [$($record.AmendedBy -join ', ')]" }
        foreach ($superseded in @(@($record.Supersedes) + @($row.Supersedes) | Sort-Object -Unique)) { if ($records.ContainsKey($superseded) -and $number -notin $records[$superseded].SupersededBy) { "the status line of $superseded doesn't say it is superseded by $number" } }
        foreach ($superseder in $record.SupersededBy) { if ($records.ContainsKey($superseder) -and $number -notin $rows[$superseder].Supersedes) { "the index row of $superseder doesn't say it supersedes $number" } }
        if (($record.SupersededBy -join ', ') -ne ($row.SupersededBy -join ', ')) { "the index row of $number says superseded by [$($row.SupersededBy -join ', ')], its status line [$($record.SupersededBy -join ', ')]" }
    }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$tpl = Join-Path $Work 'template-repo'
$tplUrl = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl

# Get-DecisionLinkGap finds no gap in records whose links agree, each kind of gap in records whose links don't, and
# says so when a folder has no record.
$linkFiles = @{
    '0001-a.md' = "# 0001. A`n`n- **Status:** Accepted (amended by 0003)`n"
    '0002-b.md' = "# 0002. B`n`n- **Status:** Superseded by 0004`n"
    '0003-c.md' = "# 0003. C`n`n- **Status:** Accepted`n- **Amends:** 0001`n"
    '0004-d.md' = "# 0004. D`n`n- **Status:** Accepted`n- **Supersedes:** 0002`n"
    'README.md' = "| ADR | Decision |`n| --- | --- |`n| [0001](0001-a.md) | A (amended by 0003) |`n| [0002](0002-b.md) | B (superseded by [0004](0004-d.md)) |`n| [0003](0003-c.md) | C (amends 0001) |`n| [0004](0004-d.md) | D (supersedes 0002) |`n"
}
$linkCases = [ordered]@{
    'agree'             = @{ Changes = @{}; Expected = @() }
    'amender left out'  = @{ Changes = @{ '0001-a.md' = "# 0001. A`n`n- **Status:** Accepted`n" }; Expected = @("the status line of 0001 doesn't name 0003, which amends it", 'the index row of 0001 says amended by [0003], its status line []') }
    'amends left out'   = @{ Changes = @{ 'README.md' = $linkFiles['README.md'].Replace(' C (amends 0001) |', ' C |') }; Expected = @("the index row of 0003 doesn't say it amends 0001") }
    'superseder left out' = @{ Changes = @{ '0002-b.md' = "# 0002. B`n`n- **Status:** Accepted`n" }; Expected = @("the status line of 0002 doesn't say it is superseded by 0004", 'the index row of 0002 says superseded by [0004], its status line []') }
    'supersedes left out' = @{ Changes = @{ 'README.md' = $linkFiles['README.md'].Replace(' D (supersedes 0002) |', ' D |') }; Expected = @("the index row of 0004 doesn't say it supersedes 0002") }
    'no record'         = @{ Changes = @{ '0001-a.md' = $null; '0002-b.md' = $null; '0003-c.md' = $null; '0004-d.md' = $null; 'README.md' = $null }; Expected = @('no decision record read', 'no index row read') }
}
foreach ($linkCase in $linkCases.Keys) {
    $linkFolder = Join-Path $Work "decision-links-$($linkCase.Replace(' ', '-'))"
    New-Item -ItemType Directory -Force -Path $linkFolder | Out-Null
    foreach ($linkFile in $linkFiles.Keys) {
        $linkText = if ($linkCases[$linkCase].Changes.ContainsKey($linkFile)) { $linkCases[$linkCase].Changes[$linkFile] } else { $linkFiles[$linkFile] }
        if ($null -ne $linkText) { Set-Content -LiteralPath (Join-Path $linkFolder $linkFile) -Value $linkText -NoNewline }
    }
    $linkGaps = @(Get-DecisionLinkGap $linkFolder)
    Check "Get-DecisionLinkGap: $linkCase" ((@($linkGaps | Sort-Object) -join "`n") -ceq (@($linkCases[$linkCase].Expected | Sort-Object) -join "`n")) ($linkGaps -join '; ')
}

$common = 'AGENTS.md', 'README.md', '.copier-answers.yml', '.template-version', '.gitignore', '.gitattributes', '.editorconfig', '.github\copilot\settings.json',
    '.github\instructions\project-template.instructions.md', '.template\Update-Project.ps1', '.template\Get-PlanState.ps1', '.template\Get-TemplateUpdate.ps1', '.template\Test-MergeGate.ps1', '.template\Publish-Release.ps1', 'changelog.d\README.md', '.template\Test-AdrIndex.ps1', '.template\Test-Coverage.ps1', '.template\Test-FileHeaders.ps1', '.template\Test-ScriptLocation.ps1', '.template\check-default-branch.mjs', '.template\watch-pull-requests.mjs', '.template\check-markdown.mjs', '.template\check-instructions.mjs', '.template\Initialize-DevContainer.ps1', '.devcontainer\devcontainer.json', '.devcontainer\Dockerfile', '.vscode\settings.json', '.vscode\extensions.json',
    'docs\decisions\README.md', 'docs\decisions\0000-template.md', 'docs\decisions\project-template\README.md', 'docs\README.md', 'docs\designs\_template.md', 'SECURITY.md', 'CONTRIBUTING.md', 'CODE_OF_CONDUCT.md', 'GOVERNANCE.md', 'ROADMAP.md', 'docs\architecture.md', 'docs\assurance-case.md', 'docs\best-practices-badge.md', 'docs\best-practices-criteria.md'
$allTools = 'claude', 'copilot', 'local'
$toolFiles = @{
    claude = 'CLAUDE.md', '.claude\settings.json', '.claude\agents\plan-executor.md', '.claude\commands\plan-feature.md',
        '.claude\commands\orchestrate-plan.md', '.claude\commands\replan-step.md', '.claude\commands\review-plan-diff.md'
    copilot = '.github\agents\copilot-planner.agent.md', '.github\agents\plan-executor.agent.md', '.github\agents\planning-stage.agent.md', '.github\agents\workflow-stage.agent.md',
        '.github\prompts\plan-feature.prompt.md', '.github\prompts\execute-step.prompt.md', '.github\skills\plan-feature\SKILL.md'
    local = '.github\agents\local-implementer.agent.md', '.github\agents\hybrid-planner.agent.md',
        '.github\prompts\plan-feature.prompt.md', '.github\prompts\execute-step-local.prompt.md'
}
$dotnetOnly = '.template\Test-NestedCalls.ps1', 'Directory.Build.props', 'build\ProjectTemplate.props', 'build\ProjectTemplate.globalconfig', 'build\ProjectTemplate.Tests.globalconfig', 'build\BannedSymbols.txt', 'build\dod.ps1', 'build\Get-TestRuntimes.ps1', 'build\Install-Dotnet.ps1', 'build\Test-DotnetSupport.ps1', 'Directory.Packages.props', 'global.json', 'nuget.config', 'docs\metrics.md',
    '.claude\rules\csharp.md', '.claude\rules\csharp-*.md', '.github\instructions\csharp.instructions.md', '.github\instructions\csharp-*.instructions.md', 'docs\decisions\project-template\0156-*.md', 'docs\decisions\project-template\0155-*.md',
    'docs\decisions\project-template\0159-*.md', 'docs\decisions\project-template\0160-*.md', 'docs\decisions\project-template\0161-*.md',
    'docs\decisions\project-template\0163-*.md'
# Files only a project that needs Node.js gets (stack node, or uses_node answered yes).
$nodeOnly = '.node-version', '.template\Initialize-Nvs.ps1', '.template\Use-Node.ps1', '.template\use-node.sh', '.template\install-nvs.sh', 'docs\decisions\project-template\0200-*.md', 'docs\decisions\project-template\0202-*.md', 'docs\decisions\project-template\0203-*.md'
# Files only a .NET library gets (nuget_package), and the ones it gets with the license or icon it answered.
$libraryOnly = 'docs\decisions\project-template\013*.md', 'docs\decisions\project-template\0147-*.md', 'docs\decisions\project-template\0149-*.md', 'docs\decisions\project-template\0152-*.md', 'docs\decisions\project-template\0157-*.md', 'docs\decisions\project-template\0162-*.md', 'docs\decisions\project-template\0158-*.md', 'docs\decisions\project-template\0204-*.md', 'docs\decisions\project-template\0205-*.md', 'build\Update-PublicApi.ps1', 'docs\api-compatibility.md', '.template\Test-Readme.ps1'
$githubOnly = '.github\workflows\ci.yml', '.github\dependabot.yml', '.github\workflows\template-update.yml', '.github\workflows\merge-gate.yml', '.github\workflows\tag-release.yml', '.github\workflows\code-review-auto-merge.yml', '.github\workflows\scorecard.yml', '.github\workflows\codeql.yml', '.github\workflows\dependency-review.yml'
# The model the installer's -CliStageModel defaults to, which every render's .github/copilot/settings.json names.
$cliStageAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'workflow/Install-HybridWorkflow.ps1'), [ref]$null, [ref]$null)
$installerCliStageModel = "$(($cliStageAst.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'CliStageModel' }).DefaultValue.Value)"
# tests\Test-TemplateDotnet.ps1 renders the dotnet and dotnet-library-apache cases again with the same answers: change both together.
$cases = @(
    @{ Name = 'dotnet'; Stack = 'dotnet' }
    @{ Name = 'python'; Stack = 'python' }
    @{ Name = 'node'; Stack = 'node' }
    @{ Name = 'powershell'; Stack = 'powershell' }
    @{ Name = 'other'; Stack = 'other' }
    @{ Name = 'other-code-review'; Stack = 'other'; Data = @{ code_review = 'true' } }
    @{ Name = 'dotnet-no-format'; Stack = 'dotnet'; Data = @{ csharp_format = 'false' } }
    @{ Name = 'python-no-gate'; Stack = 'python'; Data = @{ coverage_gate = 'false'; file_headers = 'false' } }
    @{ Name = 'node-npm'; Stack = 'node'; Data = @{ package_manager = 'npm' } }
    @{ Name = 'node-bun'; Stack = 'node'; Data = @{ package_manager = 'bun' } }
    @{ Name = 'node-no-lint'; Stack = 'node'; Data = @{ node_lint = 'false' } }
    @{ Name = 'node-yarn'; Stack = 'node'; Data = @{ package_manager = 'yarn' } }
    @{ Name = 'dotnet-node'; Stack = 'dotnet'; Data = @{ uses_node = 'true' } }
    @{ Name = 'python-node'; Stack = 'python'; Data = @{ uses_node = 'true' } }
    @{ Name = 'powershell-node'; Stack = 'powershell'; Data = @{ uses_node = 'true' } }
    @{ Name = 'other-node'; Stack = 'other'; Data = @{ uses_node = 'true' } }
    @{ Name = 'dotnet-library'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = 'MIT'; package_icon = 'icon.png' } }
    @{ Name = 'dotnet-library-apache'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = 'Apache-2.0' } }
    @{ Name = 'dotnet-library-master'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = 'MIT'; repository = 'NCodeGroup/Demo'; default_branch = 'master' } }
    @{ Name = 'dotnet-library-own-publisher'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = 'MIT'; nuget_publisher = '.github/workflows/main.yml'; release_policy = 'none' } }
    @{ Name = 'dotnet-library-unlicensed'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = '' }; Refused = 'Required for a NuGet package' }
    @{ Name = 'python-copilot'; Stack = 'python'; Tools = @('copilot') }
    @{ Name = 'python-license'; Stack = 'python'; Data = @{ license = 'MIT'; conduct_contact = 'conduct@example.test'; best_practices_project = '16752' } }
    @{ Name = 'python-unlicensed'; Stack = 'python'; Data = @{ license = '' } }
    @{ Name = 'python-proprietary'; Stack = 'python'; Data = @{ license = 'Proprietary' }; LicenseId = 'LicenseRef-NCode-Group-Proprietary' }
    @{ Name = 'python-proprietary-punctuation'; Stack = 'python'; Data = @{ license = 'Proprietary'; author_name = '(Test Org, Inc.)' }; LicenseId = 'LicenseRef-Test-Org-Inc.-Proprietary' }
    @{ Name = 'python-proprietary-symbols'; Stack = 'python'; Data = @{ license = 'Proprietary'; author_name = '++' }; LicenseId = 'LicenseRef-Proprietary' }
    @{ Name = 'python-proprietary-no-author'; Stack = 'python'; Data = @{ license = 'Proprietary'; author_name = '' }; Refused = 'Required for a Proprietary license' }
    @{ Name = 'dotnet-library-proprietary'; Stack = 'dotnet'; Tools = 'claude', 'copilot'; Data = @{ nuget_package = 'true'; license = 'Proprietary' }; LicenseId = 'LicenseRef-NCode-Group-Proprietary' }
    @{ Name = 'python-bad-project-number'; Stack = 'python'; Data = @{ best_practices_project = 'abc' }; Refused = 'number at bestpractices.dev, such as 16752' }
    @{ Name = 'python-claude'; Stack = 'python'; Tools = @('claude') }
    @{ Name = 'python-open'; Stack = 'python'; Data = @{ contributions = 'open' } }
    @{ Name = 'python-open-claims'; Stack = 'python'; Data = @{ contributions = 'open'; claim_replies = 'true' } }
    @{ Name = 'python-curated-claims'; Stack = 'python'; Data = @{ contributions = 'curated'; claim_replies = 'true' } }
    @{ Name = 'python-curated'; Stack = 'python'; Data = @{ contributions = 'curated' } }
    @{ Name = 'python-private'; Stack = 'python'; Data = @{ private_repository = 'true' } }
    @{ Name = 'python-deployable'; Stack = 'python'; Data = @{ container_dockerfile = 'src/api/Dockerfile'; helm_chart = 'charts/api'; e2e_check = 'End-to-end tests'; container_image = 'platform/api' } }
    @{ Name = 'python-images'; Stack = 'python'; Data = @{ container_dockerfile = 'src/worker/Dockerfile, src/api/Dockerfile'; container_image = 'worker, platform/api'; container_platforms = 'linux/amd64, linux/arm64'; container_release_workflows = '.github/workflows/publish-charts.yml'; helm_chart = 'charts/api, charts/worker'; public_packages = 'true' } }
    @{ Name = 'python-charts'; Stack = 'python'; Data = @{ helm_chart = 'charts/api, charts/worker' } }
    @{ Name = 'python-image-check-only'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; release_policy = 'none' } }
    @{ Name = 'python-bad-dockerfile'; Stack = 'python'; Data = @{ container_dockerfile = '../Dockerfile' }; Refused = 'A file path from the repository root' }
    @{ Name = 'python-bad-image'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_image = 'Platform/API' }; Refused = 'A name of lowercase letters' }
    @{ Name = 'python-images-unnamed'; Stack = 'python'; Data = @{ container_dockerfile = 'src/api/Dockerfile, src/worker/Dockerfile' }; Refused = 'With several Dockerfiles, the container_image answer names each image' }
    @{ Name = 'python-images-miscount'; Stack = 'python'; Data = @{ container_dockerfile = 'src/api/Dockerfile, src/worker/Dockerfile'; container_image = 'api' }; Refused = 'One name for each Dockerfile' }
    @{ Name = 'python-image-no-dockerfile'; Stack = 'python'; Data = @{ container_image = 'api' }; Refused = 'Names an image only for a Dockerfile' }
    @{ Name = 'python-images-twice'; Stack = 'python'; Data = @{ container_dockerfile = 'src/api/Dockerfile, src/worker/Dockerfile'; container_image = 'api, api' }; Refused = 'Each image''s name once' }
    @{ Name = 'python-images-same-dockerfile'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile, Dockerfile'; container_image = 'api, worker' }; Refused = 'Each Dockerfile once' }
    @{ Name = 'python-dockerfile-empty-entry'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile,' }; Refused = 'A file path from the repository root' }
    @{ Name = 'python-image-empty-entry'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_image = 'api,' }; Refused = 'A name of lowercase letters' }
    @{ Name = 'python-bad-platform'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_platforms = 'linux/s390x' }; Refused = 'linux/amd64, linux/arm64 or both' }
    @{ Name = 'python-platform-twice'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_platforms = 'linux/arm64, linux/arm64' }; Refused = 'Each platform once' }
    @{ Name = 'python-platform-no-dockerfile'; Stack = 'python'; Data = @{ container_platforms = 'linux/arm64' }; Refused = 'Names platforms only for' }
    @{ Name = 'python-bad-release-workflow'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_release_workflows = 'charts.yml' }; Refused = 'A workflow in .github/workflows/' }
    @{ Name = 'python-release-workflow-image'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_release_workflows = '.github/workflows/publish-image.yml' }; Refused = 'A workflow in .github/workflows/' }
    @{ Name = 'python-release-workflow-container-image'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_release_workflows = '.github/workflows/container-image.yml' }; Refused = 'A workflow in .github/workflows/' }
    @{ Name = 'python-release-workflow-chart'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_release_workflows = '.github/workflows/publish-chart.yml' }; Refused = 'A workflow in .github/workflows/' }
    @{ Name = 'python-release-workflow-twice'; Stack = 'python'; Data = @{ container_dockerfile = 'Dockerfile'; container_release_workflows = '.github/workflows/a.yml, .github/workflows/a.yml' }; Refused = 'Each workflow once' }
    @{ Name = 'python-chart-empty-entry'; Stack = 'python'; Data = @{ helm_chart = 'charts/api,' }; Refused = 'A folder path from the repository root' }
    @{ Name = 'python-chart-twice'; Stack = 'python'; Data = @{ helm_chart = 'charts/api, charts/api' }; Refused = 'Each chart folder once' }
    @{ Name = 'python-public-packages-alone'; Stack = 'python'; Data = @{ public_packages = 'true' }; Refused = 'Holds the releases of the images and charts' }
    @{ Name = 'python-release-workflow-no-dockerfile'; Stack = 'python'; Data = @{ container_release_workflows = '.github/workflows/a.yml' }; Refused = 'Starts workflows only after' }
    @{ Name = 'python-bad-e2e-check'; Stack = 'python'; Data = @{ e2e_check = 'e2e, smoke' }; Refused = "The check's name" }
    @{ Name = 'python-repository-answers'; Stack = 'python'; Data = @{ required_checks = 'Reference tests (ubuntu-latest), Benchmark gate,, fast'; mutable_releases = 'true' } }
    @{ Name = 'python-bad-required-checks'; Stack = 'python'; Data = @{ required_checks = 'Benchmark gate,' }; Refused = "A check's name" }
    @{ Name = 'python-required-checks-twice'; Stack = 'python'; Data = @{ required_checks = 'Benchmark gate, Benchmark gate' }; Refused = 'Each check once' }
    @{ Name = 'python-required-checks-semicolon'; Stack = 'python'; Data = @{ required_checks = 'Benchmark gate; Nightly' }; Refused = "A check's name" }
    @{ Name = 'python-required-checks-three-commas'; Stack = 'python'; Data = @{ required_checks = 'Benchmark gate,,, Nightly' }; Refused = "A check's name" }
    @{ Name = 'dotnet-author-comment'; Stack = 'dotnet'; Data = @{ author_name = 'C# Tools; Inc.' } }
)
if ($Only) {
    # pwsh -File passes -Only a,b as the one string 'a,b', so split each entry on commas; a name that matches no case
    # stops the run, so a misspelt or comma-joined -Only can't pass by rendering nothing.
    $Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $unknown = @($Only | Where-Object { $_ -notin $cases.Name })
    if ($unknown.Count) { Write-Error "-Only names no case: $($unknown -join ', ')." -ErrorAction Continue; exit 2 }
    $cases = @($cases | Where-Object { $_.Name -in $Only })
}
# The YAML, pwsh run: block and _exclude checks run the Node.js scripts in tests/node, with the yaml and nunjucks versions
# tests/node/package.json pins exactly, which Dependabot's npm entry for /tests/node moves, not the newest release.
# pnpm install --frozen-lockfile installs them when tests/node/node_modules doesn't hold what tests/node/pnpm-lock.yaml locks (ADR-0202).
if (-not (Get-Command node -ErrorAction SilentlyContinue) -or -not (Get-Command pnpm -ErrorAction SilentlyContinue)) { throw 'Node.js or pnpm not found: install the release .node-version names, then pnpm once with npm install --global pnpm, see CONTRIBUTING.md' }
$nodeTests = Join-Path $repoRoot 'tests/node'
# pnpm keeps a copy of the lock file it installed from in node_modules/.pnpm/lock.yaml: the packages are current when it
# holds the same text as pnpm-lock.yaml. A missing or unreadable pnpm-lock.yaml stops the run; a missing copy means
# nothing is installed yet.
function Get-LockText([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return '' }
    try { (Get-Content -LiteralPath $Path -Raw -ErrorAction Stop) -replace '\r\n', "`n" } catch { '' }
}
$lockText = Get-LockText (Join-Path $nodeTests 'pnpm-lock.yaml')
if (-not $lockText) { throw 'tests/node/pnpm-lock.yaml is missing or unreadable' }
if ($lockText -cne (Get-LockText (Join-Path $nodeTests 'node_modules/.pnpm/lock.yaml'))) {
    Push-Location -LiteralPath $nodeTests
    try { $pnpmOutput = pnpm install --frozen-lockfile 2>&1 | Out-String }
    finally { Pop-Location }
    if ($LASTEXITCODE) { throw "pnpm install --frozen-lockfile in tests/node failed: $($pnpmOutput.Trim())" }
}
# The Node.js scripts, on small fixtures: an invalid YAML file and one with an unknown tag, patterns that exclude a path or fail without the answers, a copier.yml with no _exclude list, and a pwsh step beside a bash one.
$nodeFixture = Join-Path $Work 'node-scripts'
New-Item -ItemType Directory -Force $nodeFixture | Out-Null
$fixtureGood = Join-Path $nodeFixture 'good.yml'; $fixtureBad = Join-Path $nodeFixture 'bad.yml'
[IO.File]::WriteAllText($fixtureGood, "a: 1`n")
[IO.File]::WriteAllText($fixtureBad, "a: [1, 2`n")
$fixtureTag = Join-Path $nodeFixture 'tag.yml'
[IO.File]::WriteAllText($fixtureTag, "value: !custom [a, b]`n")
$fixtureOutput = node "$repoRoot/tests/node/check-yaml.mjs" $fixtureGood $fixtureBad $fixtureTag 2>&1 | Out-String
Check 'tests/node/check-yaml.mjs: names an invalid YAML file and one with an unknown tag, and only them, and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains("${fixtureBad}: ") -and $fixtureOutput.Contains("${fixtureTag}: ") -and -not $fixtureOutput.Contains($fixtureGood)) $fixtureOutput.Trim()
$fixtureFlowPush = Join-Path $nodeFixture 'flow-push.yml'
[IO.File]::WriteAllText($fixtureFlowPush, "on: { push: { branches: [main] } }`njobs: {}`n")
$fixtureOutput = node "$repoRoot/tests/node/push-triggers.mjs" "$repoRoot/template/.template/check-default-branch.mjs" $fixtureFlowPush 2>&1 | Out-String
Check 'tests/node/push-triggers.mjs: names a workflow whose push trigger it can''t read and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains("${fixtureFlowPush}: unreadable")) $fixtureOutput.Trim()
$fixtureOutput = node "$repoRoot/tests/node/pwsh-steps.mjs" $fixtureTag 2>&1 | Out-String
Check 'tests/node/pwsh-steps.mjs: prints only the JSON for a file with an unknown tag' ($LASTEXITCODE -eq 0 -and $fixtureOutput.Trim() -eq '[]') $fixtureOutput.Trim()
$fixtureCopier = Join-Path $nodeFixture 'copier-bad.yml'
[IO.File]::WriteAllText($fixtureCopier, "_exclude:`n  - `"{% if x is defined and not x %}kept{% endif %}`"`n  - `"{% if not x %}docs{% endif %}`"`n")
$fixtureOutput = node "$repoRoot/tests/node/check-exclude.mjs" $fixtureCopier 2>&1 | Out-String
Check 'tests/node/check-exclude.mjs: names a pattern that renders a path without the answers, and only it, and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Trim() -eq '{% if not x %}docs{% endif %}') $fixtureOutput.Trim()
[IO.File]::WriteAllText($fixtureCopier, "_exclude:`n  - `"{% if x is defined and x.y %}kept{% endif %}`"`n  - `"{% if x.y %}docs{% endif %}`"`n")
$fixtureOutput = node "$repoRoot/tests/node/check-exclude.mjs" $fixtureCopier 2>&1 | Out-String
Check 'tests/node/check-exclude.mjs: names a pattern that reads an attribute of an unanswered question, as Jinja2 fails on, and only it, and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Trim().StartsWith('{% if x.y %}docs{% endif %} (') -and -not $fixtureOutput.Contains('kept')) $fixtureOutput.Trim()
[IO.File]::WriteAllText($fixtureCopier, "_skip_if_exists: []`n")
$fixtureOutput = node "$repoRoot/tests/node/check-exclude.mjs" $fixtureCopier 2>&1 | Out-String
Check 'tests/node/check-exclude.mjs: exits 1 when copier.yml has no _exclude list' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains('_exclude is missing or not a list')) $fixtureOutput.Trim()
$fixtureCopier = Join-Path $nodeFixture 'copier-good.yml'
[IO.File]::WriteAllText($fixtureCopier, "_exclude:`n  - `"{% if x is defined and not x %}kept{% endif %}`"`n  - `"{% if 'a' not in (tools | default(['a'])) %}a{% endif %}`"`n")
$fixtureOutput = node "$repoRoot/tests/node/check-exclude.mjs" $fixtureCopier 2>&1 | Out-String
Check 'tests/node/check-exclude.mjs: exits 0 when every pattern renders empty without the answers' ($LASTEXITCODE -eq 0 -and -not $fixtureOutput.Trim()) $fixtureOutput.Trim()
$fixtureWorkflow = Join-Path $nodeFixture 'workflow.yml'
[IO.File]::WriteAllText($fixtureWorkflow, "on: push`njobs:`n  build:`n    defaults:`n      run:`n        shell: pwsh`n    steps:`n      - name: In pwsh`n        run: Write-Output pwsh`n      - name: In bash`n        shell: bash`n        run: echo bash`n")
$fixtureOutput = node "$repoRoot/tests/node/pwsh-steps.mjs" $fixtureWorkflow 2>&1 | Out-String
$fixtureSteps = if ($LASTEXITCODE -eq 0) { @($fixtureOutput | ConvertFrom-Json) } else { @() }
Check 'tests/node/pwsh-steps.mjs: returns the pwsh step and not the bash one' ($fixtureSteps.Count -eq 1 -and $fixtureSteps[0].file -eq $fixtureWorkflow -and $fixtureSteps[0].step -eq 'In pwsh' -and $fixtureSteps[0].run -eq 'Write-Output pwsh') $fixtureOutput.Trim()
# check-devcontainer.mjs: a fixture project whose setup script mirrors its Copilot setup, then one with three steps it doesn't mirror, then one whose
# setup-node input and condition its stand-ins don't mirror.
$fixtureProject = Join-Path $nodeFixture 'devcontainer'
foreach ($folder in '.github/workflows', '.template', '.devcontainer') { New-Item -ItemType Directory -Force (Join-Path $fixtureProject $folder) | Out-Null }
$fixtureSetup = Join-Path $fixtureProject '.github/workflows/copilot-setup-steps.yml'
$fixtureSetupSteps = "jobs:`n  copilot-setup-steps:`n    steps:`n      - uses: actions/checkout@abc`n      - uses: actions/setup-node@abc`n        with:`n          node-version-file: .node-version`n      - name: Install dependencies`n        if: hashFiles('package-lock.json') != ''`n        shell: pwsh`n        run: npm ci`n"
[IO.File]::WriteAllText($fixtureSetup, $fixtureSetupSteps)
[IO.File]::WriteAllText((Join-Path $fixtureProject '.template/Initialize-DevContainer.ps1'), "./.template/Initialize-Nvs.ps1`nif (Test-HashFiles 'package-lock.json') {`n    npm ci`n}`n")
[IO.File]::WriteAllText((Join-Path $fixtureProject '.devcontainer/Dockerfile'), "FROM mcr.microsoft.com/devcontainers/base:noble`n")
$fixtureOutput = node "$repoRoot/tests/node/check-devcontainer.mjs" $fixtureProject 2>&1 | Out-String
Check 'tests/node/check-devcontainer.mjs: exits 0 for a setup script that mirrors every step' ($LASTEXITCODE -eq 0 -and -not $fixtureOutput.Trim()) $fixtureOutput.Trim()
[IO.File]::WriteAllText($fixtureSetup, $fixtureSetupSteps + "      - uses: actions/setup-go@abc`n      - name: Test`n        shell: pwsh`n        run: npm test`n      - name: Yarn`n        if: hashFiles('yarn.lock') != ''`n        shell: pwsh`n        run: npm ci`n")
$fixtureOutput = node "$repoRoot/tests/node/check-devcontainer.mjs" $fixtureProject 2>&1 | Out-String
Check 'tests/node/check-devcontainer.mjs: names an action without a stand-in, a run line the script lacks and a condition it doesn''t test, and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains('no stand-in for actions/setup-go') -and $fixtureOutput.Contains("doesn't run npm test") -and $fixtureOutput.Contains("Test-HashFiles 'yarn.lock'") -and ([regex]::Matches($fixtureOutput, '(?m)^step ').Count -eq 3)) $fixtureOutput.Trim()
[IO.File]::WriteAllText($fixtureSetup, $fixtureSetupSteps.Replace('node-version-file: .node-version', 'node-version-file: other').Replace("if: hashFiles('package-lock.json') != ''", "if: github.event_name == 'push'"))
$fixtureOutput = node "$repoRoot/tests/node/check-devcontainer.mjs" $fixtureProject 2>&1 | Out-String
Check 'tests/node/check-devcontainer.mjs: names an input the stand-in doesn''t assume and a condition other than hashFiles(...), and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains('its node-version-file is other') -and $fixtureOutput.Contains("its if: github.event_name == 'push' has no stand-in; .template/Initialize-DevContainer.ps1 mirrors only hashFiles") -and ([regex]::Matches($fixtureOutput, '(?m)^step ').Count -eq 2)) $fixtureOutput.Trim()
# check-markdown.mjs: a fixture with a missing file and a missing heading among links it skips, then one whose links resolve, then a git repository.
$markdownFixture = Join-Path $nodeFixture 'markdown'
New-Item -ItemType Directory -Force $markdownFixture | Out-Null
$markdownScript = Join-Path $repoRoot 'template/.template/check-markdown.mjs'
$markdownA = Join-Path $markdownFixture 'a.md'; $markdownB = Join-Path $markdownFixture 'b.md'
[IO.File]::WriteAllText($markdownB, "# B`n")
$markdownLines = @(
    '# Title', '', '## Second part', '',
    '[ok](b.md) [anchor](#second-part) [web](https://example.com/x.md) [mail](mailto:a@example.com)',
    'a code span `[code](missing-code.md)`',
    '```', '[fenced](missing-fence.md)', '```',
    '[broken](missing.md) [bad anchor](b.md#nowhere)'
)
[IO.File]::WriteAllText($markdownA, ($markdownLines -join "`n") + "`n")
$fixtureOutput = node $markdownScript $markdownA $markdownB 2>&1 | Out-String
Check 'check-markdown.mjs: names a missing file and a missing heading, skips code, fenced code and links with a scheme, and exits 1' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains('link to a missing file: missing.md') -and $fixtureOutput.Contains('link to a missing heading: b.md#nowhere') -and ([regex]::Matches($fixtureOutput, ': link to a missing').Count -eq 2) -and -not $fixtureOutput.Contains('missing-code.md') -and -not $fixtureOutput.Contains('missing-fence.md') -and -not $fixtureOutput.Contains('example.com') -and -not $fixtureOutput.Contains('mailto:')) $fixtureOutput.Trim()
$fixtureOutput = node $markdownScript $markdownB 2>&1 | Out-String
Check 'check-markdown.mjs: a file whose links resolve passes' ($LASTEXITCODE -eq 0 -and $fixtureOutput.Contains('every relative link resolves')) $fixtureOutput.Trim()
$markdownC = Join-Path $markdownFixture 'c.md'
[IO.File]::WriteAllText($markdownC, "# C`n`n- [ADR-0001](b.md)`n- [ADR-0002](b.md): A named record`n- See [ADR-0003](b.md), which decides it.`n- [ADR-0004](b.md)`n  and what this record adds to the one above`n- [ADR-0005](b.md)`n  - a nested item, which is no text of the item above`n")
$fixtureOutput = node $markdownScript $markdownC 2>&1 | Out-String
Check 'check-markdown.mjs: names a list item that only links a decision record, also one whose next line is a nested item, and passes one that names its title, a citation in a sentence and one whose indented next line goes on with its text' ($LASTEXITCODE -eq 1 -and $fixtureOutput.Contains('c.md:3: a list item that only links a decision record') -and $fixtureOutput.Contains('c.md:8: a list item that only links a decision record') -and ([regex]::Matches($fixtureOutput, 'only links a decision record').Count -eq 2)) $fixtureOutput.Trim()
$markdownRepo = Join-Path $nodeFixture 'markdown-git'
New-Item -ItemType Directory -Force (Join-Path $markdownRepo 'docs'), (Join-Path $markdownRepo 'ignored') | Out-Null
[IO.File]::WriteAllText((Join-Path $markdownRepo 'README.md'), "[guide](docs/guide.md)`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo 'docs/guide.md'), "# Guide`n`n[back](../README.md#nothing)`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo '.gitignore'), "ignored/`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo 'ignored/x.md'), "[gone](nowhere.md)`n")
New-Item -ItemType Directory -Force (Join-Path $markdownRepo 'vendor/brand'), (Join-Path $markdownRepo 'lib/Vendor'), (Join-Path $markdownRepo 'docs/revendor') | Out-Null
[IO.File]::WriteAllText((Join-Path $markdownRepo 'vendor/brand/TRADEMARKS.md'), "[logo](logo/README.md)`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo 'lib/Vendor/notes.md'), "[gone](missing.md)`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo 'docs/revendor/notes.md'), "[gone](missing.md)`n")
Invoke-Git -C $markdownRepo init -q
Push-Location $markdownRepo
try {
    $fixtureOutput = node $markdownScript 2>&1 | Out-String
    $fixtureExit = $LASTEXITCODE
}
finally { Pop-Location }
Check 'check-markdown.mjs: with no file, checks the Markdown files git lists, leaving out ignored ones' ($fixtureExit -eq 1 -and $fixtureOutput.Contains('docs/guide.md:3: link to a missing heading: ../README.md#nothing') -and -not $fixtureOutput.Contains('ignored/x.md')) $fixtureOutput.Trim()
Check 'check-markdown.mjs: with no file, leaves out the files under a vendor/ folder, in any case' ($fixtureExit -eq 1 -and $fixtureOutput -notmatch '(?m)(^|/)vendor/') $fixtureOutput.Trim()
Check 'check-markdown.mjs: with no file, still checks a folder whose name only ends in vendor' ($fixtureExit -eq 1 -and $fixtureOutput.Contains('docs/revendor/notes.md:1: link to a missing file: missing.md')) $fixtureOutput.Trim()
[IO.File]::WriteAllText((Join-Path $markdownRepo 'docs/guide.md'), "# Guide`n`n[back](../README.md)`n")
[IO.File]::WriteAllText((Join-Path $markdownRepo 'docs/revendor/notes.md'), "[guide](../guide.md)`n")
Push-Location $markdownRepo
try {
    $fixtureOutput = node $markdownScript 2>&1 | Out-String
    $fixtureExit = $LASTEXITCODE
}
finally { Pop-Location }
Check 'check-markdown.mjs: passes once every link resolves' ($fixtureExit -eq 0) $fixtureOutput.Trim()
Push-Location $markdownRepo
try {
    $fixtureOutput = node $markdownScript vendor/brand/TRADEMARKS.md 2>&1 | Out-String
    $fixtureExit = $LASTEXITCODE
}
finally { Pop-Location }
Check 'check-markdown.mjs: a file under vendor/ named on the command line is still checked' ($fixtureExit -eq 1 -and $fixtureOutput.Contains('vendor/brand/TRADEMARKS.md:1: link to a missing file: logo/README.md')) $fixtureOutput.Trim()
$markdownRoot = Join-Path $nodeFixture 'markdown-root'
New-Item -ItemType Directory -Force (Join-Path $markdownRoot 'docs') | Out-Null
[IO.File]::WriteAllText((Join-Path $markdownRoot 'docs/b.md'), "# Top`n")
$markdownRootLines = @(
    '# A',
    '[root](/docs/b.md) [case](docs/b.md#TOP)',
    '[gone](docs/b.md#gone) [missing root](/docs/none.md) [scheme-relative](//example.com/x.md)'
)
[IO.File]::WriteAllText((Join-Path $markdownRoot 'a.md'), ($markdownRootLines -join "`n") + "`n")
Push-Location $markdownRoot
try {
    $fixtureOutput = node $markdownScript a.md docs/b.md 2>&1 | Out-String
    $fixtureExit = $LASTEXITCODE
}
finally { Pop-Location }
Check 'check-markdown.mjs: resolves a leading / against the repository root, matches an anchor whatever its case and skips a // link' ($fixtureExit -eq 1 -and $fixtureOutput.Contains('a.md:3: link to a missing heading: docs/b.md#gone') -and $fixtureOutput.Contains('a.md:3: link to a missing file: /docs/none.md') -and -not $fixtureOutput.Contains('a.md:2:') -and -not $fixtureOutput.Contains('example.com')) $fixtureOutput.Trim()
$markdownEntries = Join-Path $nodeFixture 'markdown-entries'
New-Item -ItemType Directory -Force (Join-Path $markdownEntries 'docs'), (Join-Path $markdownEntries 'changelog.d') | Out-Null
[IO.File]::WriteAllText((Join-Path $markdownEntries 'docs/x.md'), "# X`n")
[IO.File]::WriteAllText((Join-Path $markdownEntries 'changelog.d/README.md'), "[x](../docs/x.md)`n")
[IO.File]::WriteAllText((Join-Path $markdownEntries 'changelog.d/a.md'), "- A ([x](docs/x.md))`n")
[IO.File]::WriteAllText((Join-Path $markdownEntries 'changelog.d/b.md'), "- B ([x](../docs/x.md))`n")
Push-Location $markdownEntries
try {
    $fixtureOutput = node $markdownScript changelog.d/README.md changelog.d/a.md changelog.d/b.md 2>&1 | Out-String
    $fixtureExit = $LASTEXITCODE
}
finally { Pop-Location }
Check 'check-markdown.mjs: resolves an entry file''s links from the repository root' ($fixtureExit -eq 1 -and $fixtureOutput.Contains('changelog.d/b.md:1: link to a missing file: ../docs/x.md') -and -not $fixtureOutput.Contains('changelog.d/a.md') -and -not $fixtureOutput.Contains('changelog.d/README.md')) $fixtureOutput.Trim()
$markdownFences = Join-Path $nodeFixture 'markdown-fences'
New-Item -ItemType Directory -Force $markdownFences | Out-Null
$markdownFencesB = Join-Path $markdownFences 'b.md'; $markdownFencesA = Join-Path $markdownFences 'a.md'
[IO.File]::WriteAllText($markdownFencesB, (@('# B', '', '## Two Words') -join "`r`n") + "`r`n")
$markdownFencesLines = @(
    '# A', '[ok](b.md#two-words)',
    '~~~', '[tilde](missing-tilde.md)', '~~~',
    '````', '```', '[four](missing-four.md)', '```', '````',
    '[after](missing-after.md)',
    '```', '[unclosed](missing-unclosed.md)'
)
[IO.File]::WriteAllText($markdownFencesA, ($markdownFencesLines -join "`r`n") + "`r`n")
$fixtureOutput = node $markdownScript $markdownFencesA $markdownFencesB 2>&1 | Out-String
Check 'check-markdown.mjs: reads CRLF files, skips a ~~~ fence, a four-backtick fence holding a three-backtick line and an unclosed fence, and names a broken link after a closed fence' ($LASTEXITCODE -eq 1 -and ([regex]::Matches($fixtureOutput, ': link to a missing').Count -eq 1) -and $fixtureOutput.Contains('a.md:11: link to a missing file: missing-after.md') -and -not $fixtureOutput.Contains('missing-tilde.md') -and -not $fixtureOutput.Contains('missing-four.md') -and -not $fixtureOutput.Contains('missing-unclosed.md') -and -not $fixtureOutput.Contains('two-words')) $fixtureOutput.Trim()
$markdownListFences = Join-Path $nodeFixture 'markdown-list-fences'
New-Item -ItemType Directory -Force $markdownListFences | Out-Null
$markdownListLines = @(
    '# A', '- A step:',
    '    ```markdown', '    [indented](missing-indented.md)', '    ```',
    '  - Deeper:',
    '        ~~~', '        [deeper](missing-deeper.md)', '        ~~~',
    '[after](missing-list-after.md)'
)
[IO.File]::WriteAllText((Join-Path $markdownListFences 'a.md'), ($markdownListLines -join "`n") + "`n")
$fixtureOutput = node $markdownScript (Join-Path $markdownListFences 'a.md') 2>&1 | Out-String
Check 'check-markdown.mjs: skips a fenced block indented under a list item, at any depth, and names a broken link after it' ($LASTEXITCODE -eq 1 -and ([regex]::Matches($fixtureOutput, ': link to a missing').Count -eq 1) -and $fixtureOutput.Contains('a.md:10: link to a missing file: missing-list-after.md') -and -not $fixtureOutput.Contains('missing-indented.md') -and -not $fixtureOutput.Contains('missing-deeper.md')) $fixtureOutput.Trim()
$markdownIndentedFences = Join-Path $nodeFixture 'markdown-indented-fences'
New-Item -ItemType Directory -Force $markdownIndentedFences | Out-Null
$markdownIndentedLines = @(
    '# A', '',
    '    ```', '    [inside](missing-inside.md)', '    ```',
    '',
    '[after](missing-indented-after.md)',
    '',
    '    ```', '    [lone](missing-lone.md)',
    '',
    '[hidden](missing-hidden.md)'
)
[IO.File]::WriteAllText((Join-Path $markdownIndentedFences 'a.md'), ($markdownIndentedLines -join "`n") + "`n")
$fixtureOutput = node $markdownScript (Join-Path $markdownIndentedFences 'a.md') 2>&1 | Out-String
Check 'check-markdown.mjs: opens a fence at any indentation, as under a list item, so it skips the links in a fence pair inside a top-level indented code block, and a lone fence line in one hides every link after it' ($LASTEXITCODE -eq 1 -and ([regex]::Matches($fixtureOutput, ': link to a missing').Count -eq 1) -and $fixtureOutput.Contains('a.md:7: link to a missing file: missing-indented-after.md') -and -not $fixtureOutput.Contains('missing-inside.md') -and -not $fixtureOutput.Contains('missing-lone.md') -and -not $fixtureOutput.Contains('missing-hidden.md')) $fixtureOutput.Trim()
# The step that reads whether the repository is public is in codeql.yml, scorecard.yml, dependency-review.yml and tag-release.yml: the four copies must match, and the body runs against a stand-in for gh.
function Get-VisibilityStepBody([string]$Path) {
    $lines = @((Get-Content -LiteralPath $Path -Raw) -split "`r?`n")
    $step = 0..($lines.Count - 1) | Where-Object { $lines[$_] -match '^\s*- name: Read whether the repository is public\s*$' } | Select-Object -First 1
    if ($null -eq $step) { return $null }
    $run = ($step + 1)..($lines.Count - 1) | Where-Object { $lines[$_] -match '^\s*run: \|\s*$' } | Select-Object -First 1
    if ($null -eq $run) { return $null }
    $keyIndent = $lines[$run].Length - $lines[$run].TrimStart().Length
    $body = [Collections.Generic.List[string]]::new()
    for ($i = $run + 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.Trim() -and ($line.Length - $line.TrimStart().Length) -le $keyIndent) { break }
        $body.Add($line)
    }
    $indent = ($body | Where-Object { $_.Trim() } | ForEach-Object { $_.Length - $_.TrimStart().Length } | Measure-Object -Minimum).Minimum
    (($body | ForEach-Object { if ($_.Length -ge $indent) { $_.Substring($indent) } else { $_.TrimStart() } }) -join "`n").TrimEnd()
}
$codeqlBody = Get-VisibilityStepBody (Join-Path $repoRoot 'template/.github/workflows/codeql.yml.jinja')
$scorecardBody = Get-VisibilityStepBody (Join-Path $repoRoot 'template/.github/workflows/scorecard.yml.jinja')
$dependencyBody = Get-VisibilityStepBody (Join-Path $repoRoot 'template/.github/workflows/dependency-review.yml')
$tagReleaseBody = Get-VisibilityStepBody (Join-Path $repoRoot 'template/.github/workflows/tag-release.yml.jinja')
Check 'visibility step: codeql.yml, scorecard.yml, dependency-review.yml and tag-release.yml run the same body' ($codeqlBody -and $codeqlBody -ceq $scorecardBody -and $dependencyBody -ceq $codeqlBody -and $tagReleaseBody -ceq $codeqlBody) "codeql.yml: $codeqlBody`nscorecard.yml: $scorecardBody`ndependency-review.yml: $dependencyBody`ntag-release.yml: $tagReleaseBody"
$m = @('codeql.yml.jinja', 'scorecard.yml.jinja', 'dependency-review.yml', 'tag-release.yml.jinja' | Where-Object { -not [IO.File]::ReadAllText((Join-Path $repoRoot "template/.github/workflows/$_")).Contains('(the template''s tests/Test-Template.ps1 checks it).') })
Check 'visibility step: codeql.yml, scorecard.yml, dependency-review.yml and tag-release.yml cite the template''s test, which a project doesn''t have (#636)' (-not $m) ($m -join ', ')
$visibilityFolder = Join-Path $Work 'visibility-step'
New-Item -ItemType Directory -Force $visibilityFolder | Out-Null
$visibilityCases = @(
    @{ Name = 'false'; Answer = 'false'; Code = 0; Exit = 0; Line = 'public=true' }
    @{ Name = 'true'; Answer = 'true'; Code = 0; Exit = 0; Line = 'public=false' }
    @{ Name = 'maybe'; Answer = 'maybe'; Code = 0; Exit = 1; Line = $null }
    @{ Name = 'empty answer and exit code 1'; Answer = ''; Code = 1; Exit = 1; Line = $null }
)
foreach ($visibilityCase in $visibilityCases) {
    $caseName = $visibilityCase.Name -replace '[^a-z]+', '-'
    $bodyFile = Join-Path $visibilityFolder "$caseName-body.ps1"
    $caseFile = Join-Path $visibilityFolder "$caseName-case.ps1"
    $outputFile = Join-Path $visibilityFolder "$caseName-output.txt"
    Set-Content -LiteralPath $bodyFile -Value $codeqlBody -Encoding utf8NoBOM
    Set-Content -LiteralPath $outputFile -Value '' -NoNewline
    $answer = if ($visibilityCase.Answer) { "'$($visibilityCase.Answer)'" } else { '' }
    Set-Content -LiteralPath $caseFile -Encoding utf8NoBOM -Value @(
        "function gh { $answer; `$global:LASTEXITCODE = $($visibilityCase.Code) }"
        "`$env:GITHUB_REPOSITORY = 'NCodeGroup/demo'"
        "`$env:GITHUB_OUTPUT = '$($outputFile -replace "'", "''")'"
        ". '$($bodyFile -replace "'", "''")'"
        'exit 0'
    )
    $visibilityRun = & pwsh -NoProfile -NonInteractive -Command ". '$($caseFile -replace "'", "''")'" 2>&1 | Out-String
    $visibilityExit = $LASTEXITCODE
    $outputLines = @(Get-Content -LiteralPath $outputFile | Where-Object { $_ })
    $wantExit = if ($visibilityCase.Exit -eq 0) { $visibilityExit -eq 0 } else { $visibilityExit -ne 0 }
    $wantOutput = if ($visibilityCase.Line) { $outputLines.Count -eq 1 -and $outputLines[0] -ceq $visibilityCase.Line } else { -not @($outputLines | Where-Object { $_ -like 'public=*' }).Count }
    Check "visibility step: $($visibilityCase.Name)" ($wantExit -and $wantOutput) "exit $visibilityExit; output: $($outputLines -join ' | '); $visibilityRun"
    Remove-Item -LiteralPath $bodyFile, $caseFile, $outputFile -Force -ErrorAction SilentlyContinue
}
# The lines past 120 columns in a render's CODE_OF_CONDUCT.md, docs/README.md, docs/assurance-case.md and .editorconfig's
# comments, as <file>:<line> (<n> columns). Prose and comments wrap at 120 columns; a longer line is allowed only when it
# holds no space after its indentation, such as one long link.
function Get-WideLine([string]$Root) {
    foreach ($wrapped in 'CODE_OF_CONDUCT.md', 'docs/README.md', 'docs/assurance-case.md', '.editorconfig') {
        $wrappedPath = Join-Path $Root $wrapped
        if (-not (Test-Path -LiteralPath $wrappedPath)) { continue }
        $wrappedLines = @(Get-Content -LiteralPath $wrappedPath)
        for ($i = 0; $i -lt $wrappedLines.Count; $i++) {
            $line = $wrappedLines[$i]
            if ($wrapped -eq '.editorconfig' -and -not $line.StartsWith('#')) { continue }
            if ($line.Length -gt 120 -and $line.Trim().Contains(' ')) { "${wrapped}:$($i + 1) ($($line.Length) columns)" }
        }
    }
}
# The scan on a fixture: a long line with spaces and a long comment are named; a long link, a long setting and a short line aren't.
$wideFixture = Join-Path $Work 'wide-lines'
New-Item -ItemType Directory -Force (Join-Path $wideFixture 'docs') | Out-Null
[IO.File]::WriteAllText((Join-Path $wideFixture 'docs/README.md'), (('word ' * 26).TrimEnd() + "`n" + '[link](' + ('a' * 122) + ")`nshort`n"))
[IO.File]::WriteAllText((Join-Path $wideFixture '.editorconfig'), ('# ' + ('word ' * 26).TrimEnd() + "`n" + 'key = ' + ('value ' * 22).TrimEnd() + "`n"))
$wideNamed = @(Get-WideLine $wideFixture)
Check 'wrap check: it names a long line with spaces and a long .editorconfig comment, and neither a long unbreakable link nor a long setting' (($wideNamed -join ', ') -ceq 'docs/README.md:1 (129 columns), .editorconfig:1 (131 columns)') ($wideNamed -join ', ')
$commentOutput = node --test "$repoRoot/tests/node/comment-width.test.mjs" 2>&1 | Out-String
Check 'tests/node/comment-width.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $commentOutput.Trim()
# tools/transcript-review.mjs has no suite of its own, since each suite needs a CI entry, so this suite runs its cases.
$reviewOutput = node --test "$repoRoot/tests/node/transcript-review.test.mjs" 2>&1 | Out-String
Check 'tools/transcript-review.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $reviewOutput.Trim()
# tools/agent-cost.mjs has no suite of its own, since each suite needs a CI entry, so this suite runs its cases.
$costOutput = node --test "$repoRoot/tests/node/agent-cost.test.mjs" 2>&1 | Out-String
Check 'tools/agent-cost.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $costOutput.Trim()
# tools/feedback-digest.mjs has no suite of its own, since each suite needs a CI entry, so this suite runs its cases.
$digestOutput = node --test "$repoRoot/tests/node/feedback-digest.test.mjs" 2>&1 | Out-String
Check 'tools/feedback-digest.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $digestOutput.Trim()
# tools/repeated-rules.mjs has no suite of its own either, so this suite runs its cases.
$repeatedOutput = node --test "$repoRoot/tests/node/repeated-rules.test.mjs" 2>&1 | Out-String
Check 'tools/repeated-rules.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $repeatedOutput.Trim()
# template/.template/apply-plan-step.mjs has no suite of its own either, so this suite runs its cases.
$applyOutput = node --test "$repoRoot/tests/node/apply-plan-step.test.mjs" 2>&1 | Out-String
Check 'template/.template/apply-plan-step.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $applyOutput.Trim()
# template/.template/check-instructions.mjs has no suite of its own either, so this suite runs its cases.
$instructionOutput = node --test "$repoRoot/tests/node/check-instructions.test.mjs" 2>&1 | Out-String
Check 'template/.template/check-instructions.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $instructionOutput.Trim()
# template/.template/read-skill.mjs has no suite of its own either, so this suite runs its cases.
$readSkillOutput = node --test "$repoRoot/tests/node/read-skill.test.mjs" 2>&1 | Out-String
Check 'template/.template/read-skill.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $readSkillOutput.Trim()
# workflow/watch-pull-requests.mjs has no suite of its own either, so this suite runs its cases.
$watchOutput = node --test "$repoRoot/tests/node/watch-pull-requests.test.mjs" 2>&1 | Out-String
Check 'workflow/watch-pull-requests.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $watchOutput.Trim()
# The script gives each rendered skill's and each Claude Code command's text as Join-HybridPart joins it, so a project's
# check reads a split skill or command whole.
Import-Module (Join-Path $repoRoot 'workflow/HybridWorkflow.psm1') -Force
$readSkillScript = Join-Path $repoRoot 'template/.template/read-skill.mjs'
$readSkillDir = Join-Path ([IO.Path]::GetTempPath()) "read-skill-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Force $readSkillDir | Out-Null
$readSkillFaults = @(
    foreach ($skillFolder in @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'template/.github/skills') -Directory) + @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'template/.claude/commands') -Filter '*.md' -File)) {
        $readSkillFile = Join-Path $readSkillDir "$($skillFolder.Name).txt"
        $readSkillError = node $readSkillScript $skillFolder.FullName --output $readSkillFile 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0) { "$($skillFolder.Name): $($readSkillError.Trim())"; continue }
        try { $readSkillWant = Join-HybridPart $skillFolder.FullName } catch { "$($skillFolder.Name): $($_.Exception.Message)"; continue }
        if ([IO.File]::ReadAllText($readSkillFile) -cne $readSkillWant) { $skillFolder.Name }
    }
)
Remove-Item -LiteralPath $readSkillDir -Recurse -Force
Check 'template/.template/read-skill.mjs: gives each rendered skill''s and each Claude Code command''s text as Join-HybridPart joins it' (-not $readSkillFaults) ($readSkillFaults -join '; ')
$copierCommand = @(if (Get-Command copier -ErrorAction SilentlyContinue) { 'copier' } elseif (Get-Command uvx -ErrorAction SilentlyContinue) { 'uvx', '--from', 'copier', 'copier' } else { throw 'Copier not found. Install it with: uv tool install copier' })
# Render every case at once, then check each: the renders don't depend on each other, and each takes seconds.
$renders = @($cases | ForEach-Object -ThrottleLimit ([Environment]::ProcessorCount) -Parallel {
    $case = $_
    $command = @($using:copierCommand)
    $exe = (Get-Command $command[0] -CommandType Application | Select-Object -First 1).Source
    $prefix = @($command | Select-Object -Skip 1)
    $tools = if ($case.Tools) { @($case.Tools) } else { $using:allTools }
    $copierArgs = [Collections.Generic.List[string]]::new()
    foreach ($a in @($prefix) + @('copy', '--defaults', '--quiet', '--vcs-ref', 'v0.1.0', '--data', "project_name=Test $($case.Name)", '--data', "stack=$($case.Stack)", '--data', "workflow_tools=[$($tools -join ', ')]")) { $copierArgs.Add($a) }
    foreach ($k in $case.Data.Keys) { $copierArgs.Add('--data'); $copierArgs.Add("$k=$($case.Data[$k])") }
    $copierArgs.Add($using:tplUrl); $copierArgs.Add((Join-Path $using:Work $case.Name))
    # Each render gets a Copier cache of its own: Copier refreshes one shared mirror per template URL without a lock, so parallel copies race on it, and the runspaces share one environment, so the variable is set on Copier's process only.
    $start = [Diagnostics.ProcessStartInfo]::new($exe)
    foreach ($a in $copierArgs) { $start.ArgumentList.Add($a) }
    $start.Environment['COPIER_CACHE_DIR'] = Join-Path $using:Work "copier-cache/$($case.Name)"
    $start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($start)
    $stdout = $process.StandardOutput.ReadToEndAsync()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    [pscustomobject]@{ Name = $case.Name; ExitCode = $process.ExitCode; Output = ($stdout.Result + $stderr).Trim() }
})
$refusedNames = @($cases | Where-Object Refused | ForEach-Object Name)
$failedRenders = @($renders | Where-Object { $_.ExitCode -ne 0 -and $_.Name -notin $refusedNames })
if ($failedRenders) { throw (($failedRenders | ForEach-Object { "copier copy for $($_.Name) exited with code $($_.ExitCode): $($_.Output)" }) -join "`n") }

$copierLines = @(Get-Content -LiteralPath (Join-Path $repoRoot 'copier.yml'))
$skipAt = [Array]::IndexOf($copierLines, '_skip_if_exists:')
$skipIfExists = @(for ($i = $skipAt + 1; $i -lt $copierLines.Count -and $copierLines[$i] -match '^  - /(.+)$'; $i++) { $Matches[1] })

# Returns "<page>: <link>" for each link with a # anchor, in a page $Owned doesn't list, to a .md file $Owned lists.
function Get-ProjectHeadingLink([string]$Root, [string[]]$Pages, [string[]]$Owned) {
    foreach ($page in @($Pages | Where-Object { $_ -notin $Owned })) {
        $pageText = [IO.File]::ReadAllText((Join-Path $Root $page))
        foreach ($m in [regex]::Matches($pageText, '\]\(([^)\s#]+\.md)#[^)\s]*\)')) {
            $target = [IO.Path]::GetRelativePath($Root, [IO.Path]::GetFullPath([IO.Path]::Combine($Root, (Split-Path -Parent $page), $m.Groups[1].Value))).Replace('\', '/')
            if ($target -in $Owned) { "${page}: $($m.Value)" }
        }
    }
}

$headingFixture = Join-Path $Work 'heading-link-fixture'
New-Item -ItemType Directory -Force -Path (Join-Path $headingFixture 'docs') | Out-Null
Set-Content -LiteralPath (Join-Path $headingFixture 'docs/page.md') -Value 'See [SECURITY.md](../SECURITY.md#verify-a-release) and [the guide](guide.md#setup).'
Set-Content -LiteralPath (Join-Path $headingFixture 'SECURITY.md') -Value ''
$r = @(Get-ProjectHeadingLink $headingFixture @('docs/page.md', 'SECURITY.md') @('SECURITY.md'))
Check 'the heading-link check names a template-owned page that links a heading of a project-owned file' ($r.Count -eq 1 -and $r[0] -eq 'docs/page.md: ](../SECURITY.md#verify-a-release)') ($r -join ', ')

foreach ($case in $cases) {
    $name = $case.Name
    if ($case.Refused) {
        $render = $renders | Where-Object Name -EQ $name
        Check "${name}: Copier refuses it: $($case.Refused)" ($render.ExitCode -ne 0 -and $render.Output.Contains($case.Refused)) $render.Output
        continue
    }
    $dest = Join-Path $Work $name
    $tools = if ($case.Tools) { @($case.Tools) } else { $allTools }
    # The license answered, else copier.yml's default.
    $wantLicense = if ($case.Data -and $case.Data.Contains('license')) { $case.Data.license } else { 'Apache-2.0' }

    $missing = $common | Where-Object { -not (Test-Path (Join-Path $dest $_)) }
    Check "${name}: common files" (-not $missing) ($missing -join ', ')
    # Windows caps a command line at 32,767 characters, so the files go to node in batches of 100, as paths relative to the render's root, which is the folder CI runs check-markdown.mjs from and the root a link starting with / resolves against.
    $markdownFiles = @(Get-ChildItem -LiteralPath $dest -Recurse -File -Force -Filter *.md | ForEach-Object { [IO.Path]::GetRelativePath($dest, $_.FullName) })
    $markdownExit = 0
    Push-Location -LiteralPath $dest
    try {
        $markdownOut = @(for ($i = 0; $i -lt $markdownFiles.Count; $i += 100) {
                & node .template/check-markdown.mjs @($markdownFiles[$i..([Math]::Min($i + 99, $markdownFiles.Count - 1))]) 2>&1
                if ($LASTEXITCODE) { $markdownExit = $LASTEXITCODE }
            }) | Out-String
    } finally { Pop-Location }
    Check "${name}: every relative link and heading anchor in the render's Markdown resolves, as CI's Markdown checks job checks" ($markdownExit -eq 0 -and $markdownFiles.Count -gt 0) $markdownOut
    # The check lists the project's files with git, so it runs over a repository of its own whose folder isn't the render's.
    $instructionGit = Join-Path $Work "$name-instructions"
    git -c core.autocrlf=false init -q $instructionGit
    Push-Location -LiteralPath $dest
    try {
        $env:GIT_DIR = Join-Path $instructionGit '.git'
        $env:GIT_WORK_TREE = $dest
        $instructionOut = node .template/check-instructions.mjs 2>&1 | Out-String
        $instructionExit = $LASTEXITCODE
        # The render has no .template/template-owned.txt yet, so the check reads the scripts the template ships too.
        $locationOut = & ./.template/Test-ScriptLocation.ps1 2>&1 | Out-String
        $locationExit = $LASTEXITCODE
    } finally {
        Remove-Item Env:GIT_DIR, Env:GIT_WORK_TREE -ErrorAction SilentlyContinue
        Pop-Location
        Remove-Item -LiteralPath $instructionGit -Recurse -Force
    }
    Check "${name}: every PowerShell script of the render gives its caller's location back, as CI checks" ($locationExit -eq 0 -and $locationOut.StartsWith('Script locations: PASSED (')) $locationOut
    Check "${name}: the instruction files load within the limits of .template/check-instructions.mjs" ($instructionExit -eq 0 -and $instructionOut.Contains('Instruction files: every session loads')) $instructionOut
    # A template-owned page links a file _skip_if_exists makes the project's by the file alone, since the project
    # may write it without the heading (#674).
    $headingLinks = @(Get-ProjectHeadingLink $dest ($markdownFiles | ForEach-Object { $_.Replace('\', '/') }) $skipIfExists)
    Check "${name}: no template-owned Markdown page links a heading of a file copier.yml's _skip_if_exists makes the project's" ($skipIfExists.Count -gt 10 -and -not $headingLinks) ($headingLinks -join ', ')
    $conduct = [IO.File]::ReadAllText((Join-Path $dest 'CODE_OF_CONDUCT.md'))
    $conductWant = if ($case.Data.conduct_contact) { 'lists, at ' + $case.Data.conduct_contact + ".`nAll complaints" } else { 'choose **Report a vulnerability** and start the title with' }
    Check "${name}: CODE_OF_CONDUCT.md sends a report to the conduct contact, or else to the host's private form" ($conduct.Contains($conductWant) -and $conduct.Contains('version 2.1')) $conductWant
    $wide = @(Get-WideLine $dest)

    Check "${name}: CODE_OF_CONDUCT.md, docs/README.md, docs/assurance-case.md and .editorconfig's comments wrap at 120 columns, apart from a line that is one unbreakable token" (-not $wide) ($wide -join ', ')
    $commentWide = node "$repoRoot/tests/node/comment-width.mjs" check $dest 2>&1 | Out-String
    Check "${name}: no comment line in a rendered file runs past 120 columns, apart from one that is a single unbreakable token (tests/node/comment-width.mjs wrap wraps one in the template's source)" ($LASTEXITCODE -eq 0) $commentWide.Trim()
    # The default_branch answer: the workflows run on it, SECURITY.md's tag identity and a library's README badges name it, and the answers record it only when it isn't main (ADR-0060).
    $wantBranch = if ($case.Data -and $case.Data.Contains('default_branch')) { $case.Data.default_branch } else { 'main' }
    $branchMisses = @(foreach ($workflow in 'ci.yml', 'tag-release.yml', 'codeql.yml', 'scorecard.yml', 'copilot-setup-steps.yml', 'container-image.yml', 'helm-chart.yml') {
        $workflowPath = Join-Path $dest ".github/workflows/$workflow"
        if (-not (Test-Path -LiteralPath $workflowPath)) { continue }
        $workflowText = [IO.File]::ReadAllText($workflowPath)
        if (-not $workflowText.Contains("    branches: [$wantBranch]`n")) { $workflow }
        if ($workflow -eq 'tag-release.yml' -and -not $workflowText.Contains("    if: github.ref == 'refs/heads/$wantBranch'`n")) { "$workflow's policy job" }
    })
    $securityText = [IO.File]::ReadAllText((Join-Path $dest 'SECURITY.md'))
    if ($securityText.Contains('tag-release.yml@refs/heads/') -and -not $securityText.Contains("tag-release.yml@refs/heads/$wantBranch ")) { $branchMisses += 'SECURITY.md' }
    if ($name -eq 'dotnet-library-master' -and -not ($securityText.Contains('tag-release.yml@refs/heads/master ') -and [IO.File]::ReadAllText((Join-Path $dest 'README.md')).Contains('badge.svg?branch=master'))) { $branchMisses += 'the master case''s SECURITY.md or README.md' }
    $recordsBranch = Select-String -LiteralPath (Join-Path $dest '.copier-answers.yml') -Pattern '^default_branch:' -Quiet
    Check "${name}: the workflows, SECURITY.md and a library's README follow the default branch, $wantBranch, which the answers record only when it isn't main" (-not $branchMisses -and $recordsBranch -eq ($wantBranch -ne 'main')) ($branchMisses -join ', ')
    $governance = [IO.File]::ReadAllText((Join-Path $dest 'GOVERNANCE.md'))
    $governanceHeadings = '## Roles', '## Decisions', '## Releases', '## Continuity', '## Changing This Document'
    $governanceWantsBot = $case.Data.code_review -eq 'true'
    Check "${name}: GOVERNANCE.md has its sections" (-not ($governanceHeadings | Where-Object { -not $governance.Contains($_) }) -and $governance.Contains('ncode-review[bot]') -eq $governanceWantsBot) $governance
    $roadmap = [IO.File]::ReadAllText((Join-Path $dest 'ROADMAP.md'))
    $architecture = [IO.File]::ReadAllText((Join-Path $dest 'docs\architecture.md'))
    $roadmapHeadings = '## Scope', '## Next Twelve Months', '## Not Planned'
    $architectureHeadings = '## Components', '## Design Rules', '## Build and Release'
    Check "${name}: ROADMAP.md and docs/architecture.md have their sections" (-not ($roadmapHeadings | Where-Object { -not $roadmap.Contains($_) }) -and -not ($architectureHeadings | Where-Object { -not $architecture.Contains($_) })) ($roadmap + $architecture)
    Check "${name}: GOVERNANCE.md and docs/architecture.md describe how releases are turned on without naming the project's setting" (-not $governance.Contains('release: none') -and -not $architecture.Contains('release: none')) ($governance + $architecture)
    $assurance = [IO.File]::ReadAllText((Join-Path $dest 'docs\assurance-case.md'))
    $assuranceHeadings = '## Security Requirements', '## Threat Model', '## Secure Design Principles Applied', '## Common Weaknesses Countered', '## Evidence'
    $assuranceWantsPublishing = $case.Stack -eq 'dotnet' -and [bool]$case.Data.nuget_package -and -not $case.Data.nuget_publisher
    Check "${name}: docs/assurance-case.md has its sections" (-not ($assuranceHeadings | Where-Object { -not $assurance.Contains($_) }) -and $assurance.Contains('trusted publishing') -eq $assuranceWantsPublishing) $assurance
    $badge = [IO.File]::ReadAllText((Join-Path $dest 'docs\best-practices-badge.md'))
    Check "${name}: docs/best-practices-badge.md maps the silver criteria" ($badge.Contains('## Toward Silver') -and $badge.Contains('access_continuity') -and $badge.Contains('PROJECT_ID') -ne [bool]$case.Data.best_practices_project -and $badge.Contains('signed_releases') -eq $assuranceWantsPublishing) $badge
    $criteriaText = [IO.File]::ReadAllText((Join-Path $dest 'docs\best-practices-criteria.md'))
    $criteriaRows = [regex]::Matches($criteriaText, '(?m)^\| `[A-Za-z0-9_]+` \| (MUST|SHOULD|SUGGESTED) \| (yes|no) \| (yes|no) \| ').Count
    Check "${name}: docs/best-practices-criteria.md maps all 145 criteria, says what stops a level and how to check, and holds the registration prompt" ($criteriaRows -eq 145 -and $criteriaText.Contains('## Where a Level Stops') -and $criteriaText.Contains('## Checks') -and $criteriaText.Contains('## Register and Answer') -and $criteriaText.Contains('REPORT AT THE END')) "$criteriaRows rows"
    $coverageGated = $case.Stack -in 'dotnet', 'python', 'node', 'powershell' -and $case.Data.coverage_gate -ne 'false'
    $coverageCheck = [regex]::Match($criteriaText, '(?m)^- \*\*Coverage\*\* .*$').Value
    Check "${name}: docs/best-practices-criteria.md's Coverage check says CI doesn't gate on coverage exactly when it doesn't, and names Test-Coverage.ps1 exactly when it does" ($coverageCheck -and $coverageCheck.Contains("even when CI doesn't gate on it") -ne $coverageGated -and $coverageCheck.Contains('Test-Coverage.ps1') -eq $coverageGated) $coverageCheck
    $collectsCoverage = $coverageCheck.Contains('`dotnet test --results-directory artifacts/test-results --collect "Code Coverage;Format=cobertura"`')
    Check "${name}: docs/best-practices-criteria.md's Coverage check collects the coverage on .NET with the command build/dod.ps1's Test stage runs, never with coverlet's collector" ($collectsCoverage -eq ($case.Stack -eq 'dotnet') -and -not $criteriaText.Contains('XPlat Code Coverage')) $coverageCheck
    Check "${name}: docs/best-practices-criteria.md's Coverage check has the collector's temp files deleted exactly on .NET" ($coverageCheck.Contains('with `TMPDIR` set, for `dotnet test` alone, to a new folder under the system temp folder that you delete once it ends, also when it fails') -eq ($case.Stack -eq 'dotnet')) $coverageCheck
    $fixedRow = [regex]::Match($criteriaText, '(?m)^\| `static_analysis_fixed` \|.*$').Value
    Check "${name}: docs/best-practices-criteria.md's static_analysis_fixed row leaves out Scorecard's dismissed alerts exactly on a stack CodeQL analyzes" ($fixedRow -and $fixedRow.Contains('not code findings, so never name a dismissed one here') -eq ($case.Stack -in 'dotnet', 'node', 'python')) $fixedRow
    # A .NET project's map answers dynamic_analysis_unsafe by checking for unsafe code, with an Unsafe code check; another stack's answers N/A.
    $unsafeRows = @([regex]::Matches($criteriaText, '(?m)^\| `dynamic_analysis_unsafe` \|.*$') | ForEach-Object Value)
    $unsafeCheck = [regex]::Match($criteriaText, '(?m)^- \*\*Unsafe code\*\* .*$').Value
    $isDotnet = $case.Stack -eq 'dotnet'
    $unsafeOk = $unsafeRows.Count -eq 2 -and -not @($unsafeRows | Where-Object { $_.Contains('**Check**') -ne $isDotnet -or $_.Contains('**N/A**') -eq $isDotnet }).Count -and [bool]$unsafeCheck -eq $isDotnet
    Check "${name}: docs/best-practices-criteria.md answers dynamic_analysis_unsafe by checking for unsafe code on a .NET project, with an Unsafe code check, and N/A on another stack" $unsafeOk (($unsafeRows + $unsafeCheck) -join ' / ')
    $projectNumber = $case.Data.best_practices_project
    $readmeText = [IO.File]::ReadAllText((Join-Path $dest 'README.md'))
    $answersText = [IO.File]::ReadAllText((Join-Path $dest '.copier-answers.yml'))
    $projectOk = if ($projectNumber) { $badgeUrl = "https://www.bestpractices.dev/projects/$projectNumber/badge"; $readmeText.Contains($badgeUrl) -and $badge.Contains($badgeUrl) -and $criteriaText.Contains($badgeUrl) -and $answersText -match "(?m)^best_practices_project: '?$projectNumber'?\r?$" } else { -not $readmeText.Contains('bestpractices.dev/projects/') -and $answersText -notmatch '(?m)^best_practices_project:' }
    Check "${name}: best_practices_project, when answered, is recorded and puts the badge in README.md, docs/best-practices-badge.md and docs/best-practices-criteria.md" $projectOk $answersText
    $contributingText = [IO.File]::ReadAllText((Join-Path $dest 'CONTRIBUTING.md'))
    $securityText = [IO.File]::ReadAllText((Join-Path $dest 'SECURITY.md'))
    # The contribution policy (ADR-0052): the answer, or curated for a .NET library and maintainers for anything else.
    $policy = if ($case.Data.contributions) { $case.Data.contributions } elseif ($case.Stack -eq 'dotnet' -and $case.Data.nuget_package -eq 'true') { 'curated' } else { 'maintainers' }
    # A maintainers repository says it is public for transparency, or private when private_repository says so (ADR-0052).
    $visibilityWords = if ($case.Data.private_repository -eq 'true') { 'private' } else { 'public for transparency' }
    $otherVisibilityWords = if ($visibilityWords -eq 'private') { 'public for transparency' } else { 'private' }
    Check "${name}: CONTRIBUTING.md has Review Requirements, names good first issue exactly when the policy is open, SECURITY.md acknowledges within 14 days, and docs/assurance-case.md records security reviews" ($contributingText.Contains('## Review Requirements') -and $contributingText.Contains('`good first issue`') -eq ($policy -eq 'open') -and $securityText.Contains('within 14 days') -and $assurance.Contains('## Security Reviews'))
    $policyWords = @{
        open        = @("Issues and pull requests are welcome. We don't assign issues. Comment only if you have something to add, and open a pull request that names the issue.", 'Outside issues and pull requests are welcome: [CONTRIBUTING.md](CONTRIBUTING.md)')
        curated     = @('Issues and discussion are welcome, and code is by invitation while the design settles', 'Issues and discussion are welcome, and code is by invitation while the design settles, as [CONTRIBUTING.md](CONTRIBUTING.md) says.')
        maintainers = @("This repository is $visibilityWords and doesn't take outside contributions; issues aren't assigned outside NCodeGroup and pull requests from forks aren't merged.", "This repository is $visibilityWords and doesn't take outside contributions, as [CONTRIBUTING.md](CONTRIBUTING.md) says.")
    }
    $others = @($policyWords.Keys | Where-Object { $_ -ne $policy } | ForEach-Object { $policyWords[$_][0] })
    $openingLine = ($contributingText -split "\r?\n" | Where-Object { $_ } | Select-Object -Skip 1 -First 1)
    $maintainersWords = if ($policy -eq 'maintainers' -and $case.Data.author_name -and $case.Data.author_name -ne 'NCode Group') { $policyWords.maintainers[0].Replace('outside NCodeGroup', 'outside its maintainers') } else { $policyWords[$policy][0] }
    Check "${name}: contributions is recorded as $policy, CONTRIBUTING.md opens with its words and no other policy's, and README.md states it and links CONTRIBUTING.md" ($answersText -match "(?m)^contributions: $policy\r?$" -and $openingLine.StartsWith($maintainersWords) -and -not @($others | Where-Object { $contributingText.Contains($_) }).Count -and $readmeText.Contains($policyWords[$policy][1])) "$policy | $openingLine"
    # The standard replies: docs/replies.md holds one fenced block under each reply's heading, in the policy's words.
    $repliesPath = Join-Path $dest 'docs\replies.md'
    $repliesText = if (Test-Path -LiteralPath $repliesPath) { [IO.File]::ReadAllText($repliesPath) } else { '' }
    $replyWords = @{
        open        = @('We can''t merge it: <reason>.', 'when you''re ready, open a pull request that names this issue')
        curated     = @('Code here is by invitation while the design settles, and a pull request from outside the maintainers is merged only when a maintainer asked for it', 'a maintainer asks for a pull request when an issue is ready for one')
        maintainers = @("This repository is $visibilityWords and doesn't take outside contributions, as CONTRIBUTING.md says, so we're closing it without review.", 'This repository doesn''t take outside contributions, so its issues aren''t assigned outside')
    }
    $replySections = @([regex]::Split($repliesText, '(?m)^## ') | Select-Object -Skip 1)
    $replyHeadings = @($replySections | ForEach-Object { ($_ -split "\r?\n")[0] })
    $oneBlockEach = $replySections.Count -eq 3 -and -not @($replySections | Where-Object { [regex]::Matches($_, '(?m)^```text\r?$').Count -ne 1 }).Count
    $otherReplyWords = @($replyWords.Keys | Where-Object { $_ -ne $policy } | ForEach-Object { $replyWords[$_] })
    if ($policy -eq 'maintainers') { $replyOwner = if ($case.Data.author_name -and $case.Data.author_name -ne 'NCode Group') { 'its maintainers' } else { 'NCodeGroup' }; $replyWords.maintainers += @("Post it when a pull request comes from outside $replyOwner, then close the pull request.", "its issues aren't assigned outside $replyOwner.") }
    Check "${name}: docs/replies.md holds one text block under each of its three replies, in the $policy policy's words and no other's, and CONTRIBUTING.md and docs/README.md point to it" ($oneBlockEach -and ($replyHeadings -join '|') -eq 'Declining an Issue|Closing a Pull Request|Answering a Claim' -and $repliesText.Contains('<reason>. We''re closing it as not planned') -and -not @($replyWords[$policy] | Where-Object { -not $repliesText.Contains($_) }).Count -and -not @($otherReplyWords | Where-Object { $repliesText.Contains($_) }).Count -and $contributingText.Contains('[docs/replies.md](docs/replies.md)') -and [IO.File]::ReadAllText((Join-Path $dest 'docs\README.md')).Contains('[replies.md](replies.md)')) ($replyHeadings -join '|')
    Check "${name}: a maintainers repository's README.md, CONTRIBUTING.md and docs/replies.md say it is $visibilityWords, never $otherVisibilityWords, and .copier-answers.yml never records private_repository (ADR-0052)" (-not $answersText.Contains('private_repository') -and ($policy -ne 'maintainers' -or -not @($readmeText, $contributingText, $repliesText | Where-Object { $_.Contains("This repository is $otherVisibilityWords") }).Count)) $policy
    Check "${name}: CONTRIBUTING.md states a first response within 7 days exactly when the policy is open" ($contributingText.Contains('a maintainer gives a first response to a new issue or pull request within 7 days') -eq ($policy -eq 'open')) $policy
    # AGENTS.md tells an agent working for an outsider the policy, and what it may do under it (#565).
    $agentsPolicyText = [IO.File]::ReadAllText((Join-Path $dest 'AGENTS.md'))
    $outsideWords = @{
        open        = @('Work only on an issue that exists, and name it in the pull request with a `Closes #<issue>` line.', 'Run the build and test commands under Commands before you push.', 'Say in the pull request which tools helped, as `CONTRIBUTING.md` asks, never in commit trailers.')
        curated     = @('Code is by invitation: open no pull request unless a maintainer asked for it on its issue, and post no comment that only claims an issue.', 'A person may file an issue in their own words.')
        maintainers = @('Stop here: post no issue comment and open no pull request.')
    }
    $outsideOk = $agentsPolicyText.Contains('## Outside Contributions') -and $agentsPolicyText.Contains(('First read the contribution policy at the top of [CONTRIBUTING.md](CONTRIBUTING.md); it is `{0}`.' -f $policy)) -and -not @($outsideWords[$policy] | Where-Object { -not $agentsPolicyText.Contains($_) }).Count -and -not @($outsideWords.Keys | Where-Object { $_ -ne $policy } | ForEach-Object { $outsideWords[$_][0] } | Where-Object { $agentsPolicyText.Contains($_) }).Count -and $agentsPolicyText.IndexOf('## Outside Contributions') -lt $agentsPolicyText.IndexOf('## Instructions')
    Check "${name}: AGENTS.md's Outside Contributions section, before Instructions, names the $policy policy and only its rules for an outside agent" $outsideOk $policy
    $smallTasks = [regex]::Match($criteriaText, '(?m)^\| `small_tasks` \|.*$').Value
    $smallTasksCites = $policy -eq 'open' -or ($smallTasks.Contains(('as its `contributions` answer, `{0}`, and [README.md](../README.md) say' -f $policy)) -and $smallTasks.Contains('[ADR-0058](decisions/project-template/0058-a-projects-contribution-policy-is-cited-from-its-readme.md)') -and -not $smallTasks.Contains('CONTRIBUTING.md'))
    Check "${name}: docs/best-practices-criteria.md answers small_tasks from the policy: a check on good first issue when open, otherwise Unmet, citing the contributions answer and README.md for the policy, never CONTRIBUTING.md (ADR-0058)" ($smallTasks -and $smallTasks.Contains('**Unmet**') -ne ($policy -eq 'open') -and $criteriaText.Contains('- `small_tasks` (gold MUST)') -ne ($policy -eq 'open') -and $smallTasksCites) $smallTasks
    # An open repository asks outside contributors to sign off their commits, and checks it (ADR-0053).
    $isOpen = $policy -eq 'open'
    $signOffWorkflow = Join-Path $dest '.github\workflows\sign-off.yml'
    $signOffScript = Join-Path $dest '.template\check-sign-off.mjs'
    $dcoRow = [regex]::Match($criteriaText, '(?m)^\| `dco` \|.*$').Value
    $governanceText = [IO.File]::ReadAllText((Join-Path $dest 'GOVERNANCE.md'))
    $signOffWords = 'sign off each commit with `git commit -s`, which certifies the [Developer Certificate of Origin](https://developercertificate.org). A coding agent can help you write a change, but only you can sign it off.'
    $signOffFiles = (Test-Path -LiteralPath $signOffWorkflow) -eq $isOpen -and (Test-Path -LiteralPath $signOffScript) -eq $isOpen
    if ($isOpen) {
        $signOffText = [IO.File]::ReadAllText($signOffWorkflow)
        $signOffFiles = $signOffFiles -and $signOffText -match '(?m)^  pull_request:\r?$' -and $signOffText -match '(?m)^  merge_group:\r?\n    types: \[checks_requested\]\r?$' -and $signOffText -notmatch '(?m)^\s+(paths|paths-ignore|branches|branches-ignore):' -and $signOffText -match "(?m)^        if: github\.event_name == 'merge_group'\r?$" -and @([regex]::Matches($signOffText, "(?m)^      (- |  )if: github\.event_name == 'pull_request'\r?$")).Count -eq 2 -and -not $signOffText.Contains('pull_request_target:') -and $signOffText -match '(?m)^permissions: \{\}\r?$' -and $signOffText -match '(?m)^    name: Check sign-off\r?$' -and $signOffText -match '(?m)^      contents: read\r?$' -and -not ($signOffText -match '(?m)^\s+[a-z-]+: write\r?$') -and -not @([regex]::Matches($signOffText, '(?m)^\s*-?\s*uses: (\S+)') | Where-Object { $_.Groups[1].Value -notmatch '@[0-9a-f]{40}$' }).Count
    }
    Check "${name}: .github/workflows/sign-off.yml, on pull_request and merge_group with no path or branch filter, passing a merge group at once, read-only and pinned by SHA, and .template/check-sign-off.mjs exist exactly when the policy is open" $signOffFiles $policy
    Check "${name}: CONTRIBUTING.md asks for a sign-off, GOVERNANCE.md says who certifies it, and docs/best-practices-criteria.md and docs/best-practices-badge.md answer dco Met exactly when the policy is open" ($contributingText.Contains($signOffWords) -eq $isOpen -and $contributingText.Contains('git rebase --signoff') -eq $isOpen -and $governanceText.Contains('submits only work they have the right to submit') -and $governanceText.Contains('`Signed-off-by:` line') -eq $isOpen -and $dcoRow -and $dcoRow.Contains('**Met**') -eq $isOpen -and $dcoRow.Contains('**Unmet**') -ne $isOpen -and $criteriaText.Contains('- `dco` (silver SHOULD)') -ne $isOpen -and $badge.Contains('- `dco` (silver SHOULD)') -ne $isOpen -and $badge.Contains('| `dco` |') -eq $isOpen) $dcoRow
    # The badge page keeps the dco row inside the Toward Silver table when the policy is open, and a blank line before ## Where It Stands for every policy.
    $badgeLf = $badge.Replace("`r", '')
    $testPolicyRowEnd = 'adds or updates the automated tests that cover it |'
    Check "${name}: docs/best-practices-badge.md has a blank line before ## Where It Stands, and its dco row follows the Test policy row in the Toward Silver table exactly when the policy is open" ($badgeLf.Contains("|`n`n## Where It Stands`n") -and $badgeLf.Contains("$testPolicyRowEnd`n| ``dco`` |") -eq $isOpen -and $badgeLf.Contains("$testPolicyRowEnd`n`n## Where It Stands`n") -ne $isOpen) ([regex]::Match($badgeLf, '(?s)\| Test policy.*?## Where It Stands').Value)
    # GOVERNANCE.md says who contributes and who comments in the policy's words and no other's (ADR-0052).
    $governanceWords = @{
        open        = @('| Contributor | Anyone | Opens issues and pull requests, under [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md) |', '- Day-to-day decisions are made in issues and pull requests. Anyone can comment; a maintainer decides.')
        curated     = @('| Contributor | Anyone | Opens issues, and a pull request a maintainer asked for on its issue, under [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md) |', '- Day-to-day decisions are made in issues and pull requests. Anyone can comment; a maintainer decides.')
        maintainers = @('| Contributor | A collaborator the maintainers add: the repository takes no outside contributions, as [CONTRIBUTING.md](CONTRIBUTING.md) says | Opens issues and pull requests, under [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md) |', "- Day-to-day decisions are made in issues and pull requests, where the repository's collaborators comment; a maintainer decides.")
    }
    $governanceLines = @($governanceText -split '\r?\n')
    $otherGovernanceWords = @($governanceWords.Keys | Where-Object { $_ -ne $policy } | ForEach-Object { $governanceWords[$_] } | Where-Object { $_ -notin $governanceWords[$policy] })
    Check "${name}: GOVERNANCE.md's Contributor row and Decisions line say who contributes and who comments in the $policy policy's words and no other's" (-not @($governanceWords[$policy] | Where-Object { $_ -notin $governanceLines }).Count -and -not @($otherGovernanceWords | Where-Object { $_ -in $governanceLines }).Count) (@($governanceLines | Where-Object { $_ -match '^\| Contributor \||^- Day-to-day' }) -join ' || ')
    # An open repository that turns claim_replies on answers a claim comment once per author and issue (ADR-0052,
    # decision 8). The question is asked only where the policy is open, so no other repository records it or gets the
    # workflow, even with claim_replies given.
    $claimsOn = $policy -eq 'open' -and $case.Data.claim_replies -eq 'true'
    $claimWorkflow = Join-Path $dest '.github\workflows\claim-replies.yml'
    $claimScript = Join-Path $dest '.template\answer-claim.mjs'
    $claimRecorded = if ($policy -eq 'open') { $answersText -match "(?m)^claim_replies: $(if ($claimsOn) { 'true' } else { 'false' })\r?$" } else { $answersText -notmatch '(?m)^claim_replies:' }
    $claimOk = $claimRecorded -and (Test-Path -LiteralPath $claimWorkflow) -eq $claimsOn -and (Test-Path -LiteralPath $claimScript) -eq $claimsOn -and $repliesText.Contains('claim-replies.yml') -eq $claimsOn
    $claimDetail = "$policy | claim_replies $($case.Data.claim_replies)"
    if ($claimsOn) {
        $claimText = [IO.File]::ReadAllText($claimWorkflow)
        $claimPermissions = @([regex]::Matches($claimText, '(?m)^\s+(contents|issues|[a-z-]+): (read|write)\r?$') | ForEach-Object { $_.Value.Trim() })
        $claimUnpinned = @([regex]::Matches($claimText, '(?m)^\s*-?\s*uses: (\S+)') | Where-Object { $_.Groups[1].Value -notmatch '@[0-9a-f]{40}$' })
        $claimOk = $claimOk -and $claimText -match '(?m)^  issue_comment:\r?\n    types: \[created\]\r?$' -and -not $claimText.Contains('pull_request_target') -and $claimText -match '(?m)^permissions: \{\}\r?$' -and ($claimPermissions -join ',') -eq 'contents: read,issues: write' -and -not $claimUnpinned.Count -and $claimText.Contains('persist-credentials: false') -and $claimText -match '(?m)^        run: node \.template/answer-claim\.mjs\r?$' -and $claimText -match '(?m)^          COMMENT_BODY: \$\{\{ github\.event\.comment\.body \}\}\r?$' -and @([regex]::Matches($claimText, 'github\.event\.comment\.body')).Count -eq 1 -and -not $claimText.Contains('assignees')
        # One pending run per issue and author, never cancelled, and the job's gate names the associations the script answers.
        $claimScriptText = [IO.File]::ReadAllText($claimScript)
        $gateList = [regex]::Match($claimText, "fromJSON\('\[([^\]]*)\]'\)").Groups[1].Value -replace '[\s"]', ''
        $scriptList = [regex]::Match($claimScriptText, "const OUTSIDERS = new Set\(\[([^\]]*)\]\)").Groups[1].Value -replace "[\s']", ''
        $claimOk = $claimOk -and $claimText -match '(?m)^  group: \$\{\{ github\.workflow \}\}-\$\{\{ github\.event\.issue\.number \}\}-\$\{\{ github\.event\.comment\.user\.login \}\}\r?\n  cancel-in-progress: false\r?$' -and $claimText -match '(?m)^          IS_PULL_REQUEST: \$\{\{ github\.event\.issue\.pull_request != null \}\}\r?$' -and $claimText.Contains('github.event.issue.pull_request == null &&') -and $gateList -and $gateList -eq $scriptList
        $claimDetail += " | gate $gateList | script $scriptList"
        # The reply the workflow posts is the rendered docs/replies.md's claim block, read by the script's own parser.
        $claimReply = node --input-type=module -e "import { readClaimReply } from '$([Uri]::new($claimScript).AbsoluteUri)'; import { readFileSync } from 'node:fs'; process.stdout.write(readClaimReply(readFileSync(process.argv[1], 'utf8')));" $repliesPath 2>&1 | Out-String
        $claimReply = $claimReply.TrimEnd()
        $claimOk = $claimOk -and $LASTEXITCODE -eq 0 -and $claimReply -eq "Thank you for your interest. We don't assign issues: when you're ready, open a pull request that names this issue. Comment again only if you have something to add."
        $claimDetail += " | $(($claimPermissions -join ',')) | $claimReply"
    }
    Check "${name}: .github/workflows/claim-replies.yml, on issue_comment with contents: read and issues: write alone, pinned by SHA, one pending run per issue and author, its gate naming the script's associations, and .template/answer-claim.mjs exist exactly when the policy is open and claim_replies is on, and post docs/replies.md's claim reply" $claimOk $claimDetail
    $testPolicy = 'a change that adds or changes behavior adds or updates the automated tests that cover it'
    $byPlace = @([regex]::Matches($badge + "`n" + $criteriaText, '(?m)^\|.*CONTRIBUTING\.md\]\(\.\./CONTRIBUTING\.md\).*$') | ForEach-Object Value | Where-Object { $_ -cmatch '(?i:\bitem \d)|CONTRIBUTING\.md\), [A-Z]' })
    Check "${name}: docs/best-practices-badge.md and docs/best-practices-criteria.md cite what CONTRIBUTING.md says, never a heading or a list item by number, and CONTRIBUTING.md says it" (-not $byPlace.Count -and -not $criteriaText.Contains('the same item') -and $badge.Contains("says that $testPolicy") -and $criteriaText.Contains("says that $testPolicy") -and $criteriaText.Contains('says to start each change with an issue') -and $criteriaText.Contains('says what a reviewer checks in each') -and $criteriaText.Contains('names the prerequisites') -and $contributingText.Contains('Work on a short-lived branch from the default branch.') -and $contributingText.Contains('is the index of the conventions') -and $contributingText.Contains('A change that adds or changes behavior adds or updates the automated tests that cover it.') -and $contributingText.Contains('Start with an issue that says what should change and why.') -and $contributingText.Contains('A reviewer checks that:')) ($byPlace -join ' || ')
    $testInvocation = @([regex]::Matches($criteriaText, '`([^`]+)`, the test command \[CONTRIBUTING\.md\]') | ForEach-Object { $_.Groups[1].Value })
    Check "${name}: CONTRIBUTING.md names the build and test commands that docs/best-practices-criteria.md's build, test and test_invocation rows cite" ($contributingText -match '(?m)^\| Build \| ' -and $contributingText -match '(?m)^\| Test \| ' -and -not @($testInvocation | Where-Object { -not $contributingText.Contains("| Test | ``$_`` |") }).Count) ($testInvocation -join ', ')
    $releasePolicy = if ($case.Data.release_policy) { $case.Data.release_policy } elseif (($case.Stack -eq 'dotnet' -and $case.Data.nuget_package -eq 'true') -or $case.Data.container_dockerfile -or $case.Data.helm_chart) { 'tag+release' } else { 'none' }
    $agentsReleaseText = [IO.File]::ReadAllText((Join-Path $dest 'AGENTS.md'))
    Check "${name}: AGENTS.md's release line is the release_policy answer, and SECURITY.md says how to verify a release tag exactly when the project's releases are tagged" ($agentsReleaseText -match "(?m)^- release: $([regex]::Escape($releasePolicy))\r?$" -and ($securityText.Contains('gitsign verify-tag') -eq ($releasePolicy -ne 'none')) -and $securityText -notmatch '(?m)^## Verify a Release\r?\n(\r?\n)*(## |\z)') $securityText
    Check "${name}: .copier-answers.yml records nuget_publisher only when it is answered, and never release_policy" ($answersText -notmatch '(?m)^release_policy:' -and (($answersText -match '(?m)^nuget_publisher: \.github/workflows/main\.yml\r?$') -eq [bool]$case.Data.nuget_publisher)) $answersText
    $startsWant = if ($case.Data.nuget_publisher) { 'for a .NET library starts `' + $case.Data.nuget_publisher + '`, the workflow that publishes its packages, through its `workflow_dispatch` trigger;' } else { 'for a .NET library starts `.github/workflows/publish.yml`;' }
    Check "${name}: AGENTS.md's Landing section says tag-release.yml starts the nuget_publisher workflow when it is answered, else publish.yml" ($agentsReleaseText.Contains($startsWant)) $startsWant
    $rulesText = [IO.File]::ReadAllText((Join-Path $dest '.github\instructions\project-template.instructions.md'))
    # Each build/ file whose header says template updates replace it is among the files the rules say the template owns.
    $ownedUnlisted = @(Get-ChildItem -LiteralPath (Join-Path $dest 'build') -File -ErrorAction SilentlyContinue | Where-Object { (Get-Content -LiteralPath $_.FullName -TotalCount 12 | Out-String).Contains('template updates replace this file') -and -not $rulesText.Contains("``build/$($_.Name)``") } | ForEach-Object Name)
    Check "${name}: project-template.instructions.md names each build/ file whose header says template updates replace it among the files the template owns" (-not $ownedUnlisted) ($ownedUnlisted -join ', ')
    Check "${name}: project-template.instructions.md says a list of decision records gives each one's title, and a citation in a sentence says its decision" ($rulesText.Contains('a list of records gives each one''s title after its link') -and $rulesText.Contains('a citation in a sentence says the decision in words beside its link')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md has a script end with its caller where the caller started, or say why not" ($rulesText.Contains('- A script, in any language, ends with its caller in the directory the caller started in, on success and on failure') -and $rulesText.Contains('`Push-Location`, then `try` and a `finally` block with `Pop-Location`') -and $rulesText.Contains('`# Moves the caller: <why>`. `.template/Test-ScriptLocation.ps1`, which CI runs')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md has a change amend a decision record it contradicts with a new one, never edit it" ($rulesText.Contains('A decision record it contradicts is amended by a new record, never edited beyond its status line') -and -not $rulesText.Contains('update the comments, docs and decision records it touches')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md retires a plan at a push by hand only once its Reviewed: line names the pushed commit" ($rulesText.Contains('and its `Reviewed:` line names the commit you push, delete `PLAN.md`') -and $rulesText.Contains('When every step is done and no `Reviewed:` line names that commit, keep it too')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md closes no issue the plan's Out of scope names, by ship-plan or a push by hand" ($rulesText.Contains('comments on and closes each of the plan''s issues, but none that its `## Out of scope` names') -and $rulesText.Contains('note the issues on the `Issue:` and `Completes:` lines, but none that its `## Out of scope` names') -and $rulesText.Contains('line per issue on the `Issue:` line, none for one its `## Out of scope` names as left out or planned only in part')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says the links that end a changelog entry are references" ($rulesText.Contains('while the links in parentheses that end a changelog entry are references and need none')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md gives a pre-release refactor that changes no catalog entry no Release: line" ($rulesText.Contains('has none either, even when it refactors the product''s code: the next release ships it, as ADR-0961 in') -and $rulesText.Contains('is one its readers can observe, so a plan that makes one takes the line.')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says a rule a review must read goes in a project instruction file whose applyTo covers its files" ($rulesText.Contains('goes in a project instruction file whose `applyTo` covers those files')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says how a project takes over a template-owned file with the project_owned_files answer" ($rulesText.Contains('takes it over with the `project_owned_files` answer')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md names a split command's parts among the files the template owns exactly where the project takes Claude Code" ($rulesText.Contains('the generated commands in `.claude/commands/` and their parts in `.claude/command-parts/`') -eq ('claude' -in $tools)) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says a project's check reads a split skill or Claude Code command through .template/read-skill.mjs" ($rulesText.Contains('reads the skill through `node .template/read-skill.mjs <skill folder> --output <file>` and the command the same way, by its file')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says each update lists the files the template owns in .template/template-owned.txt" ($rulesText.Contains('Each update lists the files the template owns in this project, one per line, in `.template/template-owned.txt`')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md has a public issue name a private blocker only through its link" (($rulesText -replace '\s+', ' ').Contains('A public issue names a blocker in a private repository only through that link, as ADR-0981 says')) 'project-template.instructions.md'
    Check "${name}: project-template.instructions.md says a public document links a private epic's public issues, never the epic" (($rulesText -replace '\s+', ' ').Contains('links an epic only when it is public: for an epic in a private repository, such as the planning repository, it links the public issues that carry the direction instead')) 'project-template.instructions.md'
    if ($case.Stack -eq 'dotnet') {
        # The rules name each stage build/dod.ps1 runs, and the C# rules settle the members the read-only interface
        # rule covers, the forms a nested call takes, the region for a constant and a new test project's first file.
        $dodBullet = [regex]::Match($rulesText, '(?m)^- `\./build/dod\.ps1` is the Definition of Done: .*$').Value
        # The C# rules are csharp.instructions.md and its topic files, read as one text whichever file a rule is in.
        $csharpFiles = @(Get-ChildItem -LiteralPath (Join-Path $dest '.github/instructions') -Filter 'csharp*.instructions.md' -File | Where-Object Name -CNE 'csharp-tests.instructions.md')
        $csharpRules = @($csharpFiles | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
        $testRules = [IO.File]::ReadAllText((Join-Path $dest '.github\instructions\csharp-tests.instructions.md'))
        $dotnetRulesOk = $dodBullet.Contains('`-SkipCoverage`') -and $dodBullet.Contains('`-Serial`') -and $csharpRules.Contains('`-Serial` tests the solution''s projects one after another') -and ($dodBullet.Contains('README layout') -eq ($case.Data.nuget_package -eq 'true')) -and $csharpRules.Contains('as analyzer CA1859 asks') -and $csharpRules.Contains('a lambda body passed as an argument is left alone') -and $testRules.Contains('`{ConstantName} Property Tests`') -and $testRules.Contains('gets its first `.cs` file in the same change that creates it')
        Check "${name}: the .NET rules name each dod.ps1 stage and settle nested calls, read-only parameters, constant regions and a new test project's first file" $dotnetRulesOk $dodBullet
        Check "${name}: the .NET rules never say build/dod.ps1 checks the README layout as CI does, since CI checks it only through that gate" (-not $csharpRules.Contains('README layout as CI does') -and -not $rulesText.Contains('README layout as CI does')) 'README layout as CI does'
        Check "${name}: the .NET rules say how to add a project to a .slnx without CRLF" (($rulesText -replace '\s+', ' ').Contains('run `dotnet csharpier format` on the `.slnx` after it, or add the project''s line to the `.slnx` as text')) ''
        # An immediate check passes with the limit removed when the thread pool hasn't started the second call yet.
        Check "${name}: the C# test rules prove a limit with a bounded wait on a signal, not with an immediate check" (($testRules -replace '\s+', ' ').Contains('To prove a limit, set it to one, hold the first call on the gate and wait, with a bound, for a signal the second call''s stub sets once it gets past the limit: `WaitAsync` with a timeout on that stub''s `TaskCompletionSource` throws `TimeoutException` while the limit holds. Then release the gate and assert that the second call goes on.') -and -not $testRules.Contains('To prove a limit, set it to one and assert that a second call does not complete while the first waits.')) ''
        Check "${name}: the C# test rules say how a test with no tag of its own finds its own telemetry" (($testRules -replace '\s+', ' ').Contains('starts an `Activity` of its own and keeps only the spans and measurements in that activity''s trace')) ''
        # A path can't show everything a change does, and projects link to the headings, so csharp.instructions.md names
        # the change that needs each topic file and keeps each moved section's heading, with the file its rules are in.
        $csharpIndex = [IO.File]::ReadAllText((Join-Path $dest '.github/instructions/csharp.instructions.md')) -replace "`r"
        $topicFiles = @($csharpFiles | Where-Object Name -CNE 'csharp.instructions.md')
        $topicFaults = @(foreach ($file in $topicFiles) {
                $topicPath = "``.github/instructions/$($file.Name)``"
                if (-not $csharpIndex.Contains("`n- ${topicPath}: a change that ")) { "$($file.Name): the index doesn't name the change that needs it" }
                $headings = @([regex]::Matches(([IO.File]::ReadAllText($file.FullName) -replace "`r"), '(?m)^## (.+)$') | ForEach-Object { $_.Groups[1].Value })
                if (-not $headings.Count) { "$($file.Name): has no section" }
                foreach ($heading in $headings) { if (-not $csharpIndex.Contains("`n## $heading`n`nThe rules are in $topicPath.`n")) { "$($file.Name): csharp.instructions.md doesn't point to it under ## $heading" } }
            })
        Check "${name}: csharp.instructions.md lists each topic file with the change that needs it, and keeps the heading of each section that moved to one" ($topicFiles.Count -gt 0 -and -not $topicFaults) ($topicFaults -join '; ')
        # Claude Code reads a topic file only through a rules file that gives its paths, so each has exactly one.
        if ('claude' -in $tools) {
            $ruledTopics = @(Get-ChildItem -LiteralPath (Join-Path $dest '.github/instructions') -Filter 'csharp-*.instructions.md' -File | ForEach-Object Name)
            $topicsNamed = [Collections.Generic.List[string]]::new()
            $topicRuleFaults = @(
                foreach ($file in Get-ChildItem -LiteralPath (Join-Path $dest '.claude/rules') -Filter 'csharp-*.md' -File) {
                    $topicRule = [IO.File]::ReadAllText($file.FullName) -replace "`r"
                    if ($topicRule -cnotmatch '\A---\npaths:\n(  - "[^"\n]+"\n)+---\n') { "$($file.Name): gives no paths" }
                    $topics = @([regex]::Matches($topicRule, '`\.github/instructions/(csharp-[^`/]+\.instructions\.md)`') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
                    if ($topics.Count -ne 1) { "$($file.Name): names $($topics.Count) topic files, not one" }
                    foreach ($topic in $topics) {
                        $topicsNamed.Add($topic)
                        if ($topic -cnotin $ruledTopics) { "$($file.Name): names $topic, which doesn't exist" }
                    }
                }
                foreach ($topic in $ruledTopics) {
                    $ruleCount = @($topicsNamed | Where-Object { $_ -ceq $topic }).Count
                    if ($ruleCount -ne 1) { "${topic}: $ruleCount rules files name it, not one" }
                }
            )
            Check "${name}: each .claude/rules/csharp-<topic>.md gives its paths and names one topic file that exists, and each topic file has one such rules file" ($ruledTopics.Count -gt 1 -and -not $topicRuleFaults) ($topicRuleFaults -join '; ')
        }
        Check "${name}: the C# conventions say a project scopes one of their rules in an instruction file of its own with the same applyTo" ($csharpRules.Contains('writes the scope in an instruction file of its own whose `applyTo` covers the same files')) 'csharp.instructions.md'
        Check "${name}: the C# conventions bind the rule against flag parameters to the public surface, and leave a private member's flag to the Clean Code rules" ($csharpRules.Contains('No behavior-selecting flag parameters on the public surface: a `public` or `protected` member other assemblies can call.') -and $csharpRules.Contains('A flag on an internal or private member is judged by the Clean Code rules below.')) 'csharp.instructions.md'
        Check "${name}: the C# conventions name .template/Test-NestedCalls.ps1, which finds the calls nested in another call's arguments that a change adds, and say nameof(...) and array creation aren't calls" ($csharpRules.Contains('`./.template/Test-NestedCalls.ps1 -Base <commit>` names each one a change adds since that commit') -and $csharpRules.Contains('`nameof(...)` isn''t a call, and neither is array creation, such as `new byte[length]`, though a call in its length or its elements is one.')) 'csharp.instructions.md'
        Check "${name}: the C# conventions make a value non-null on its own line before a call that proved it is hoisted" ($csharpRules.Contains('first make the value non-null on a line of its own, such as with `Assert.NotNull(name)` or `?? string.Empty`')) 'csharp.instructions.md'
        Check "${name}: the C# conventions take the metrics catalog from the page the project's own instructions name, docs/metrics.md otherwise" ($csharpRules.Contains('`docs/metrics.md` or the page the project''s own instructions name in its place')) 'csharp.instructions.md'
        if ($name -in 'dotnet', 'dotnet-library') {
            # .template/Test-NestedCalls.ps1 names each call or new expression an argument of another call holds, in an
            # operand, an interpolation hole or an assertion too, leaves lambdas, nameof(...) and obj folders alone, and
            # with -Base names only the sites on the lines that differ from that commit.
            $nestedScan = Join-Path $dest '.template\Test-NestedCalls.ps1'
            $nestedFolder = Join-Path $Work "$name-nested-calls"
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'src\obj'), (Join-Path $nestedFolder 'clean'), (Join-Path $nestedFolder 'repo') | Out-Null
            $nestedSites = @(
                'namespace Demo;'
                ''
                'internal sealed class Sites(int seed) : Base(Seed(seed))'
                '{'
                '    internal static void Run(string[] parts, int value)'
                '    {'
                '        Console.WriteLine(string.Join(" ", parts));'
                '        Console.WriteLine("80" + new string(''0'', 94));'
                '        Console.WriteLine($"{string.Join(" ", parts)}");'
                '        Assert.Equal(value, Parse("1"));'
                '        var items = new List<int>(Enumerable.Range(0, value));'
                '        Console.WriteLine(nameof(value));'
                '        var mapped = parts.Select(part => part.Trim());'
                '        Use(new());'
                '        Console.WriteLine(mapped);'
                '    }'
                '}'
                ''
            ) -join "`n"
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'src\Sites.cs'), $nestedSites)
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'src\obj\Generated.cs'), "class Generated { void M() => A(B()); }`n")
            $nestedOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'src') 2>&1 | ForEach-Object { "$_" })
            $nestedCode = $LASTEXITCODE
            $nestedWant = @(
                'src/Sites.cs:3:46: Seed(seed) in an argument of Base'
                'src/Sites.cs:7:27: string.Join(" ", parts) in an argument of Console.WriteLine'
                'src/Sites.cs:8:34: new string(''0'', 94) in an argument of Console.WriteLine'
                'src/Sites.cs:9:30: string.Join(" ", parts) in an argument of Console.WriteLine'
                'src/Sites.cs:10:29: Parse("1") in an argument of Assert.Equal'
                'src/Sites.cs:11:35: Enumerable.Range(0, value) in an argument of new List<int>'
                'src/Sites.cs:14:13: new() in an argument of Use'
                'Nested calls: 7 found'
            ) -join "`n"
            Check "${name}: .template/Test-NestedCalls.ps1 names each call or new expression nested in another call's arguments, in an operand, an interpolation hole or an assertion too, and leaves a lambda, nameof(...) and an obj folder alone" ($nestedCode -eq 1 -and ($nestedOut -join "`n") -ceq $nestedWant) ($nestedOut -join ' | ')
            # Array creation runs no constructor of the type it names, so only a call inside it is a site.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'array') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'array\Array.cs'), "class Array`n{`n    void M()`n    {`n        Write(new byte[Max + 1]);`n        Write(new[] { 1, 2 });`n        Write(new[] { G() });`n        Write(new byte[G()]);`n        Check(await H());`n    }`n}`n")
            $nestedArrayOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'array') 2>&1 | ForEach-Object { "$_" })
            $nestedArrayCode = $LASTEXITCODE
            $nestedArrayWant = "array/Array.cs:7:23: G() in an argument of Write`narray/Array.cs:8:24: G() in an argument of Write`narray/Array.cs:9:21: H() in an argument of Check`nNested calls: 3 found"
            Check "${name}: .template/Test-NestedCalls.ps1 names no array creation in an argument, and names a call in an array's length or elements, and an awaited one" ($nestedArrayCode -eq 1 -and ($nestedArrayOut -join "`n") -ceq $nestedArrayWant) ($nestedArrayOut -join ' | ')
            # The rule leaves the body of a lambda passed as an argument alone, whatever calls it nests.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'lambda') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'lambda\Lambda.cs'), "class Lambda`n{`n    void M()`n    {`n        Run(() => Use(Other(1)));`n        Run((Action)(() => Use(Other(2))));`n        Run(delegate { Use(Other(3)); });`n        Run(x => { Each(y => Use(Other(4))); });`n        var held = () => Use(Other(5));`n        Run(held);`n    }`n}`n")
            $nestedLambdaOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'lambda') 2>&1 | ForEach-Object { "$_" })
            $nestedLambdaCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 leaves alone a call nested inside a lambda or anonymous method passed as an argument, also in parentheses or a cast, and names one inside a lambda a local holds" ($nestedLambdaCode -eq 1 -and ($nestedLambdaOut -join "`n") -ceq "lambda/Lambda.cs:9:30: Other(5) in an argument of Use`nNested calls: 1 found") ($nestedLambdaOut -join ' | ')
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'clean\Clean.cs'), "class Clean`n{`n    void M(string text)`n    {`n        var trimmed = text.Trim();`n        Use(trimmed);`n    }`n}`n")
            $nestedCleanOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'clean') 2>&1 | ForEach-Object { "$_" })
            $nestedCleanCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 says none and exits 0 for a file without a nested call" ($nestedCleanCode -eq 0 -and ($nestedCleanOut -join "`n") -ceq 'Nested calls: none') ($nestedCleanOut -join ' | ')
            # A folder with no C# file has nothing to name; a -Path or -Root that doesn't exist exits 2 and names it.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'empty') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'empty\Notes.txt'), "No C# here.`n")
            $nestedEmptyOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'empty') 2>&1 | ForEach-Object { "$_" })
            $nestedEmptyCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 says none and exits 0 for a folder that holds no C# file" ($nestedEmptyCode -eq 0 -and ($nestedEmptyOut -join "`n") -ceq 'Nested calls: none') ($nestedEmptyOut -join ' | ')
            # pwsh -File passes -Path a,b as one string, which the script reads as a list of paths.
            $nestedListOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path "$(Join-Path $nestedFolder 'src'),$(Join-Path $nestedFolder 'clean')" 2>&1 | ForEach-Object { "$_" })
            $nestedListCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 reads a -Path that pwsh -File passes as one comma-separated string as a list of paths" ($nestedListCode -eq 1 -and ($nestedListOut -join "`n") -ceq $nestedWant) ($nestedListOut -join ' | ')
            # A -Path entry that names an existing folder is kept whole, also when the folder's name holds a comma.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'with,comma') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'with,comma\Comma.cs'), "class Comma`n{`n    void M() => A(B());`n}`n")
            $nestedCommaOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'with,comma') 2>&1 | ForEach-Object { "$_" })
            $nestedCommaCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 keeps whole a -Path entry that names an existing folder whose name holds a comma" ($nestedCommaCode -eq 1 -and ($nestedCommaOut -join "`n") -ceq "with,comma/Comma.cs:3:19: B() in an argument of A`nNested calls: 1 found") ($nestedCommaOut -join ' | ')
            # An outer call whose receiver spans lines is named on one line, so each site prints as one line.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'chain') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'chain\Chain.cs'), "class Chain`n{`n    void M(string[] parts)`n    {`n        var all = parts`n            .Select(part => part.Trim())`n            .Concat(Other());`n    }`n}`n")
            $nestedChainOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'chain') 2>&1 | ForEach-Object { "$_" })
            $nestedChainCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 prints each site on one line, also when the outer call's receiver spans lines" ($nestedChainCode -eq 1 -and ($nestedChainOut -join "`n") -ceq "chain/Chain.cs:7:21: Other() in an argument of parts .Select(part => part.Trim()) .Concat`nNested calls: 1 found") ($nestedChainOut -join ' | ')
            # A nested expression that spans lines is shown on one line, so each site prints as one line.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'span') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'span\Span.cs'), "class Span`n{`n    void M() => Use(Other(`n        1));`n}`n")
            $nestedSpanOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'span') 2>&1 | ForEach-Object { "$_" })
            $nestedSpanCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 prints each site on one line, also when the nested expression spans lines" ($nestedSpanCode -eq 1 -and ($nestedSpanOut -join "`n") -ceq "span/Span.cs:3:21: Other( 1) in an argument of Use`nNested calls: 1 found") ($nestedSpanOut -join ' | ')
            $nestedMissingPath = Join-Path $nestedFolder 'missing'
            $nestedMissingOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path $nestedMissingPath 2>&1 | ForEach-Object { "$_" })
            $nestedMissingCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 exits 2 and names the entry for a -Path that doesn't exist" ($nestedMissingCode -eq 2 -and ($nestedMissingOut -join "`n") -ceq "No such file or folder: $nestedMissingPath") ($nestedMissingOut -join ' | ')
            $nestedMissingRoot = Join-Path $nestedFolder 'missing-root'
            $nestedRootOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedMissingRoot 2>&1 | ForEach-Object { "$_" })
            $nestedRootCode = $LASTEXITCODE
            Check "${name}: .template/Test-NestedCalls.ps1 exits 2 and names the folder for a -Root that doesn't exist" ($nestedRootCode -eq 2 -and ($nestedRootOut -join "`n") -ceq "No such folder: $nestedMissingRoot") ($nestedRootOut -join ' | ')
            # An anonymous object creation runs its type's constructor, so an argument that holds one is a site.
            New-Item -ItemType Directory -Force (Join-Path $nestedFolder 'anonymous') | Out-Null
            [IO.File]::WriteAllText((Join-Path $nestedFolder 'anonymous\Anonymous.cs'), "class Anonymous`n{`n    void M()`n    {`n        Foo(new { });`n        Foo(new { A = G() });`n        Foo(items.Select(x => new { x }));`n    }`n}`n")
            $nestedAnonymousOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedFolder -Path (Join-Path $nestedFolder 'anonymous') 2>&1 | ForEach-Object { "$_" })
            $nestedAnonymousWant = "anonymous/Anonymous.cs:5:13: new { } in an argument of Foo`nanonymous/Anonymous.cs:6:13: new { A = G() } in an argument of Foo`nanonymous/Anonymous.cs:7:13: items.Select(x => new { x }) in an argument of Foo`nNested calls: 3 found"
            Check "${name}: .template/Test-NestedCalls.ps1 names an anonymous object creation in an argument, and none in a lambda passed as one" (($nestedAnonymousOut -join "`n") -ceq $nestedAnonymousWant) ($nestedAnonymousOut -join ' | ')
            # -Base: the working tree adds a nested call to a committed file and holds one in a file Git doesn't track.
            $nestedRepo = Join-Path $nestedFolder 'repo'
            Invoke-Git -C $nestedRepo init -q
            Invoke-Git -C $nestedRepo config core.autocrlf false
            Invoke-Git -C $nestedRepo config diff.mnemonicPrefix true
            [IO.File]::WriteAllText((Join-Path $nestedRepo 'Old.cs'), "class Old`n{`n    void M() => A(B());`n}`n")
            Invoke-Git -C $nestedRepo add Old.cs
            Invoke-Git -C $nestedRepo -c commit.gpgsign=false commit -q -m 'Add Old.cs'
            [IO.File]::WriteAllText((Join-Path $nestedRepo 'Old.cs'), "class Old`n{`n    void M() => A(B());`n    void N() => C(D());`n}`n")
            [IO.File]::WriteAllText((Join-Path $nestedRepo 'New.cs'), "class New`n{`n    void M() => E(F());`n}`n")
            $nestedBaseOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedRepo -Base HEAD 2>&1 | ForEach-Object { "$_" })
            $nestedBaseCode = $LASTEXITCODE
            $nestedBadOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedRepo -Base no-such-commit 2>&1 | ForEach-Object { "$_" })
            $nestedBadCode = $LASTEXITCODE
            Invoke-Git -C $nestedRepo config --unset diff.mnemonicPrefix
            Invoke-Git -C $nestedRepo config diff.noprefix true
            $nestedPrefixOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedRepo -Base HEAD 2>&1 | ForEach-Object { "$_" })
            $nestedPrefixCode = $LASTEXITCODE
            $nestedBaseWant = "Old.cs:4:19: D() in an argument of C`nNew.cs:3:19: F() in an argument of E`nNested calls: 2 found"
            Check "${name}: .template/Test-NestedCalls.ps1 -Base names only the sites on the lines that differ from that commit, in a changed file and in an untracked one, and exits 2 when Git can't read the commit, and reads each path whichever prefix Git's diff.mnemonicPrefix or diff.noprefix gives it" ($nestedBaseCode -eq 1 -and ($nestedBaseOut -join "`n") -ceq $nestedBaseWant -and $nestedPrefixCode -eq 1 -and ($nestedPrefixOut -join "`n") -ceq $nestedBaseWant -and $nestedBadCode -eq 2 -and ($nestedBadOut -join "`n").Contains('git merge-base no-such-commit HEAD failed')) "$($nestedBaseOut -join ' | ') || $($nestedBadOut -join ' | ')"
            # Once the base branch edits a line, its tip differs from the branch there, though the branch never changed it.
            Invoke-Git -C $nestedRepo checkout -q -- Old.cs
            Invoke-Git -C $nestedRepo switch -q -c moved
            [IO.File]::WriteAllText((Join-Path $nestedRepo 'Old.cs'), "class Old`n{`n    void M() => A(1);`n}`n")
            Invoke-Git -C $nestedRepo -c commit.gpgsign=false commit -q -a -m 'Edit Old.cs on the base branch'
            Invoke-Git -C $nestedRepo switch -q -
            $nestedMovedOut = @(& pwsh -NoProfile -File $nestedScan -Root $nestedRepo -Base moved 2>&1 | ForEach-Object { "$_" })
            Check "${name}: .template/Test-NestedCalls.ps1 with a -Base that moved on names only the sites added since the merge base" (($nestedMovedOut -join "`n") -ceq "New.cs:3:19: F() in an argument of E`nNested calls: 1 found") ($nestedMovedOut -join ' | ')
        }
    }
    $releasesBullet = [regex]::Match($rulesText, '(?m)^- Releases: .*$').Value
    $ownPublishing = [bool]$case.Data.nuget_publisher
    $releasesOk = if ($case.Stack -eq 'dotnet' -and $case.Data.nuget_package -eq 'true') {
        $releasesBullet.Contains('With `release: tag+release` in `AGENTS.md`''s Landing section, `.github/workflows/tag-release.yml` tags each release and publishes its GitHub release as its pull request merges') -and ($releasesBullet.Contains('`nuget` environment') -ne $ownPublishing) -and ($rulesText.Contains('`.github/workflows/raise-baseline.yml`') -ne $ownPublishing) -and (-not $ownPublishing -or $releasesBullet.Contains('`' + $case.Data.nuget_publisher + '`, the project''s own workflow'))
    } else { -not $releasesBullet -and -not $rulesText.Contains('raise-baseline.yml') }
    Check "${name}: the template rules' Releases bullet says how a .NET library on GitHub publishes, naming its own publishing workflow when nuget_publisher is answered, and no other project has it" $releasesOk $releasesBullet
    $dependabotBullet = [regex]::Match($rulesText, '(?m)^- Dependabot opens a pull request each week .*$').Value
    $reviewsDependabot = $case.Data.code_review -eq 'true'
    $dependabotOk = $dependabotBullet.Contains('A Dependabot pull request adds no changelog entry: Dependabot can''t write one') -and ($dependabotBullet.Contains('NCode Review reviews it when it opens and after each push Dependabot makes, and approves a clean one (ADR-0041 in `docs/decisions/project-template/`)') -eq $reviewsDependabot) -and ($dependabotBullet.Contains('which `.github/workflows/code-review-auto-merge.yml` merges by itself') -eq $reviewsDependabot) -and ($dependabotBullet.Contains('CI tests it and a person merges it.') -ne $reviewsDependabot)
    Check "${name}: the template rules' Dependabot bullet says NCode Review reviews and approves Dependabot's pull requests and auto-merges its pin bump exactly when the project runs it, and always that a Dependabot pull request adds no changelog entry" $dependabotOk $dependabotBullet
    $unquotedRulesPaths = @([regex]::Matches($rulesText, 'gh api (-X ?[A-Z]+ |--method[= ][A-Z]+ )?repos/\{owner\}[^`]*') | ForEach-Object Value)
    Check "${name}: the template rules quote every gh api path that holds {owner} and {repo}, so PowerShell passes it to gh whole" (-not $unquotedRulesPaths) ($unquotedRulesPaths -join '; ')
    Check "${name}: the template rules say run-issues-all-in asks for a review after every push but the one that opens the pull request" ($rulesText.Contains('asks NCode Review for a review after every push but the one that opens the pull request, which NCode Review reviews on its own, sets no caps')) ''
    $decisionsReadme = Get-Content -LiteralPath (Join-Path $dest 'docs\decisions\README.md') -Raw
    Check "${name}: docs/decisions/README.md's Writing Rules name a pinned tool, package, action or template version by the file that pins it, never by its version number" ($decisionsReadme -match '(?s)## Writing Rules.*Name a pinned tool, package, action or template version by the file that pins it, such as a workflow or\s+`\.copier-answers\.yml`, never by its version number.*## The Template''s Decisions') ''
    # A record amended again keeps each number in its status note and index row, and a record's date is its UTC day.
    $decisionsFlat = $decisionsReadme -replace '\s+', ' '
    $recordFlat = (Get-Content -LiteralPath (Join-Path $dest 'docs\decisions\0000-template.md') -Raw) -replace '\s+', ' '
    $amendedAgainOk = $decisionsFlat.Contains('A record amended again keeps each number in its note, in ascending order') -and $decisionsFlat.Contains('an index row whose record both amends one and is amended holds both notes, the amends first') -and $recordFlat.Contains('one that several later records change keeps each number, in ascending order') -and $recordFlat.Contains('Its date is the day it is written, in UTC')
    Check "${name}: docs/decisions/README.md and 0000-template.md keep each number of a record amended again, in ascending order, in its status note and index row, and date a record by the UTC day" $amendedAgainOk ''
    Check "${name}: docs/decisions/README.md says a record superseded and amended in one change names both records and drops its amended-by note" ($decisionsFlat.Contains('names both on its status line and index row, "Superseded by NNNN and MMMM", and drops its "(amended by NNNN)" note')) ''
    $claudeFile = Join-Path $dest 'CLAUDE.md'
    Check "${name}: the template rules, and CLAUDE.md where the project has it, say a filter run of run-issues-all-in changes protected paths once the maintainer authorizes them in the session" ($rulesText.Contains('or, with a filter, once you authorize them in the session') -and (-not (Test-Path -LiteralPath $claudeFile) -or (Get-Content -Raw -LiteralPath $claudeFile).Contains('or once you authorize them in the session'))) ''
    Check "${name}: the template rules, and CLAUDE.md where the project has it, say a protected:yes word in the request authorizes protected paths from the start" ($rulesText.Contains('or with a `protected:yes` word in the request') -and $rulesText.Contains('A `protected:yes` word authorizes protected paths from the start for each story whose action the pass''s own session takes') -and (-not (Test-Path -LiteralPath $claudeFile) -or (Get-Content -Raw -LiteralPath $claudeFile).Contains('or with a `protected:yes` word in the request'))) ''
    Check "${name}: the template rules, and CLAUDE.md where the project has it, say the runs watch each pull request until it merges or closes and run independent entries side by side" ($rulesText.Contains('runs up to two entries at once, or the number a `parallel:<n>` word sets, up to five') -and $rulesText.Contains('it then watches the pull request as `/run-feedback` does') -and $rulesText.Contains('A `parallel:<n>` word keeps up to `<n>` stories of a repository in progress at once') -and (-not (Test-Path -LiteralPath $claudeFile) -or (Get-Content -Raw -LiteralPath $claudeFile).Contains('watches each draft pull request until it merges or closes'))) ''
    if ($case.Data.nuget_publisher) {
        $ownPublisher = $case.Data.nuget_publisher
        $stalePhrases = 'publish.yml', 'trusted publishing', '`nuget` environment', 'provenance', 'raise-baseline.yml', 'intoto'
        foreach ($doc in 'SECURITY.md', 'GOVERNANCE.md', 'docs/architecture.md', 'docs/assurance-case.md', 'docs/best-practices-badge.md', 'docs/api-compatibility.md') {
            $docText = [IO.File]::ReadAllText((Join-Path $dest $doc))
            $stale = @($stalePhrases | Where-Object { $docText.Contains($_) })
            $namesOwn = $doc -eq 'docs/best-practices-badge.md' -or $docText.Contains($ownPublisher)
            Check "${name}: $doc names the project's own publishing workflow and describes no publish.yml, trusted publishing, nuget environment or provenance" ($stale.Count -eq 0 -and $namesOwn) "stale: $($stale -join ', '); names $ownPublisher`: $namesOwn"
        }
        $signedRow = [regex]::Match($criteriaText, '(?m)^\| `signed_releases` \|.*$').Value
        Check "${name}: docs/best-practices-criteria.md's signed_releases row names the project's own publishing workflow and isn't Met" ($signedRow.Contains($ownPublisher) -and -not $signedRow.Contains('**Met**')) $signedRow
        # ADR-0020 may name provenance, which Scorecard scores among a release's assets, but none of the template's publishing workflows or the records that describe them.
        $scorecardText = [IO.File]::ReadAllText((Join-Path $dest 'docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md'))
        $staleRecord = @('publish.yml', 'release-provenance.yml', 'raise-baseline.yml', 'trusted publishing', '`nuget` environment', 'ADR-0139', 'ADR-0151' | Where-Object { $scorecardText.Contains($_) })
        Check "${name}: ADR-0020 names the project's own publishing workflow and no publish.yml, release-provenance.yml, raise-baseline.yml, ADR-0139 or ADR-0151" ($staleRecord.Count -eq 0 -and $scorecardText.Contains($ownPublisher)) "stale: $($staleRecord -join ', '); names $ownPublisher`: $($scorecardText.Contains($ownPublisher))"
    }
    # Every template decision record a rendered Markdown file cites by number is one the project has.
    $recordNumbers = @(Get-ChildItem -LiteralPath (Join-Path $dest 'docs\decisions'), (Join-Path $dest 'docs\decisions\project-template') -File -Filter '*.md' | ForEach-Object { if ($_.Name -match '^(\d{4})-') { $Matches[1] } })
    $unknownCitations = @(Get-ChildItem -LiteralPath $dest -Recurse -File -Force -Filter '*.md' | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } | ForEach-Object {
        $file = $_
        Select-String -LiteralPath $file.FullName -Pattern 'ADR-(0\d{3})\b' -AllMatches | ForEach-Object {
            $hit = $_
            $hit.Matches | Where-Object { $_.Groups[1].Value -notin $recordNumbers } | ForEach-Object { "$($file.FullName.Substring($dest.Length + 1)):$($hit.LineNumber) ADR-$($_.Groups[1].Value)" }
        }
    })
    Check "${name}: every template decision record a Markdown file cites is one the project has" (-not $unknownCitations) ($unknownCitations -join '; ')
    # Each amendment and supersession between two decision records the project has shows on both sides, as Get-DecisionLinkGap compares them.
    $decisionLinkGaps = @(Get-DecisionLinkGap (Join-Path $dest 'docs\decisions\project-template'))
    Check "${name}: each amendment and supersession between the project's decision records shows in the changed record's status line and index row and in the other record's index row" (-not $decisionLinkGaps) ($decisionLinkGaps -join '; ')
    # The index has a row for each decision record the project has and none for another, so a row file decision-index lacks, or a row condition that disagrees with copier.yml's _exclude, shows.
    $indexRows = @(Get-Content -LiteralPath (Join-Path $dest 'docs\decisions\project-template\README.md') | ForEach-Object { if ($_ -match '^\| \[\d{4}\]\((\d{4}-[^)]+\.md)\) \|') { $Matches[1] } })
    $projectRecords = @(Get-ChildItem -LiteralPath (Join-Path $dest 'docs\decisions\project-template') -File -Filter '0*.md' | ForEach-Object Name)
    $indexGaps = @(@($projectRecords | Where-Object { $_ -notin $indexRows } | ForEach-Object { "$_ has no row" }) + @($indexRows | Group-Object | Where-Object Count -GT 1 | ForEach-Object { "$($_.Name) has $($_.Count) rows" }) + @($indexRows | Where-Object { $_ -notin $projectRecords } | ForEach-Object { "$_ has a row but isn't in the project" }))
    Check "${name}: the decision index has one row for each decision record the project has, and none for another" (($projectRecords.Count -gt 0) -and -not $indexGaps) ($indexGaps -join '; ')
    $adr16 = [IO.File]::ReadAllText((Join-Path $dest 'docs\decisions\project-template\0016-releases-are-tagged-and-published-when-their-pull-request-merges.md'))
    $has137 = Test-Path -LiteralPath (Join-Path $dest 'docs\decisions\project-template\0137-the-release-workflow-starts-package-publishing.md')
    $adr16Starts = if ($case.Data.nuget_publisher) { 'the script starts\s+the workflow that publishes the project''s packages, `' + [regex]::Escape($case.Data.nuget_publisher) + '`, through `workflow_dispatch`' } else { 'the script starts\s+the project''s `\.github/workflows/publish\.yml`' }
    Check "${name}: ADR-0016 cites ADR-0137 exactly when the project has it" (($adr16 -match $adr16Starts) -and ($adr16.Contains('ADR-0137') -eq $has137)) "has ADR-0137: $has137"
    $present = @($dotnetOnly | Where-Object { Test-Path (Join-Path $dest $_) })
    if ($case.Stack -eq 'dotnet') { Check "${name}: .NET layer present" ($present.Count -eq $dotnetOnly.Count) }
    else { Check "${name}: no .NET layer" ($present.Count -eq 0) ($present -join ', ') }
    $toolManifest = Join-Path $dest '.config\dotnet-tools.json'
    $formatIgnore = Join-Path $dest '.csharpierignore'
    if ($case.Stack -eq 'dotnet') {
        $wantFormat = $case.Data.csharp_format -ne 'false'
        $formatOk = (Test-Path -LiteralPath $toolManifest) -eq $wantFormat -and (Test-Path -LiteralPath $formatIgnore) -eq $wantFormat
        if ($formatOk -and $wantFormat) {
            $formatOk = (Get-Content -LiteralPath $toolManifest -Raw).Contains('"csharpier"') -and (Get-Content -LiteralPath $toolManifest -Raw).Contains('"rollForward": false') -and (Get-Content -LiteralPath $formatIgnore -Raw).Contains('build/ProjectTemplate.props') -and (Get-Content -LiteralPath $formatIgnore -Raw).Contains('**/Migrations/')
        }
        Check "${name}: .config/dotnet-tools.json pins CSharpier and .csharpierignore skips the template-owned XML exactly when csharp_format is not false" $formatOk
    }
    else { Check "${name}: no CSharpier manifest or ignore file" (-not (Test-Path -LiteralPath $toolManifest) -and -not (Test-Path -LiteralPath $formatIgnore)) }
    $usesNode = $case.Stack -eq 'node' -or $case.Data.uses_node -eq 'true'
    $nodePresent = @($nodeOnly | Where-Object { [bool](Get-ChildItem -Path (Join-Path $dest $_) -Force -ErrorAction SilentlyContinue) })
    if ($usesNode) { Check "${name}: Node.js files present" ($nodePresent.Count -eq $nodeOnly.Count) ((@($nodeOnly | Where-Object { $_ -notin $nodePresent })) -join ', ') }
    else { Check "${name}: no Node.js files" ($nodePresent.Count -eq 0) ($nodePresent -join ', ') }
    $rulesText = Get-Content -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md') -Raw
    $rulesPm = if ($case.Stack -ne 'node') { 'pnpm' } elseif ($case.Data.package_manager) { $case.Data.package_manager } else { 'pnpm' }
    $wantPnpmRule = $usesNode -and $rulesPm -eq 'pnpm'
    Check "${name}: the project rules tell a project that uses Node.js to install with pnpm as ADR-0202 says, and a Node.js project on another manager that it keeps its answer" ($rulesText.Contains('Install and add Node.js packages with pnpm, as ADR-0202') -eq $wantPnpmRule -and $rulesText.Contains("installs its Node.js packages with $rulesPm, its ``package_manager`` answer") -eq ($usesNode -and -not $wantPnpmRule)) $rulesPm
    Check "${name}: the project rules have a pnpm project commit pnpm-lock.yaml before it lists a dependency" ($rulesText.Contains('`pnpm-lock.yaml` is committed, also while `package.json` lists no dependency') -eq $wantPnpmRule) $rulesPm
    $entryRuleTexts = @('and never edits the changelog, except in a pre-release project, as below:', 'where the project has `changelog.d/README.md`, its changelog step writes the capabilities and protections the plan adds to the plan''s own entry file, and rewrites or deletes an entry the plan reshapes or removes where that entry is')
    $entryRuleMissing = @($entryRuleTexts | Where-Object { -not $rulesText.Contains($_) })
    Check "${name}: the project rules have a pre-release plan with changelog.d write what it adds to its own entry file and edit an entry it reshapes or removes where that entry is" ($entryRuleMissing.Count -eq 0) ('missing: ' + ($entryRuleMissing -join ' | '))
    $foldRule = 'The other exception is a template update''s plan: when `.template/Publish-Release.ps1 -Fold -WhatIf` finds entries to fold, it runs `-Fold` as a step of its own, before the step that writes its own entry file'
    Check "${name}: the project rules name a template update's fold step as the other exception to never editing the changelog, beside a pre-release project" ($rulesText.Contains($foldRule)) $foldRule
    $renumberRule = 'it moves the plan''s `Release:` line, and adds a step only where a version file, such as `version.json`, holds the version, to set it to the new one'
    Check "${name}: the project rules say a pre-release renumber also sets the version file" ($rulesText.Contains($renumberRule)) $renumberRule
    $replanRule = 'only when the state script exits 0 and reads no pull request for the branch yet, and otherwise, for a pull request that is open, merged or closed, `unknown`, or a state script that fails, as a line `- Re-plan step N: <title>` under the plan''s Decisions'
    Check "${name}: the project rules make the empty re-plan commit only when the state script exits 0 and reads no pull request, and record any other re-plan under its Decisions" ($rulesText.Contains($replanRule)) $replanRule
    $hasClaude = -not $case.Tools -or 'claude' -in $case.Tools
    $frontendRecord = @(Get-ChildItem -Path (Join-Path $dest 'docs\decisions\project-template\0095-*.md') -File -ErrorAction SilentlyContinue)
    $frontendText = if ($frontendRecord.Count -eq 1) { Get-Content -LiteralPath $frontendRecord[0].FullName -Raw } else { '' }
    Check "${name}: every project has ADR-0095, the frontend stack record, naming React and MUI for a page and Starlight for a documentation site" ($frontendText.Contains('TypeScript with React and MUI') -and $frontendText.Contains('Astro Starlight')) ($frontendRecord.FullName -join ', ')
    if ($hasClaude) {
        $planFeatureText = Join-HybridPart (Join-Path $dest '.claude\commands\plan-feature.md')
        $decomposeText = Join-HybridPart (Join-Path $dest '.claude\commands\decompose-issue.md')
        Check "${name}: /plan-feature and /decompose-issue name ADR-0095 for a web frontend's stack" ($planFeatureText.Contains('the stack ADR-0095 in `docs/decisions/project-template/` names for its kind') -and $decomposeText.Contains('ADR-0095 in `docs/decisions/project-template/` names it for each kind'))
    }
    Check "${name}: .claude/hooks/session-start.sh present exactly when the project uses Claude Code" ((Test-Path (Join-Path $dest '.claude\hooks\session-start.sh')) -eq $hasClaude)
    Check "${name}: .claude/hooks/ensure-githooks.sh present exactly when the project uses Claude Code" ((Test-Path (Join-Path $dest '.claude\hooks\ensure-githooks.sh')) -eq $hasClaude)
    Check "${name}: .githooks/commit-msg and .template/check-commit-message.mjs are present" ((Test-Path -LiteralPath (Join-Path $dest '.githooks\commit-msg')) -and (Test-Path -LiteralPath (Join-Path $dest '.template\check-commit-message.mjs')))
    $agents = Get-Content -Raw -LiteralPath (Join-Path $dest 'AGENTS.md')
    Check "${name}: AGENTS.md sets pr-format to its Pull requests section" (($agents -cmatch '(?m)^- pr-format: AGENTS\.md#Pull requests$') -and ($agents -cmatch '(?m)^## Pull requests$'))
    Check "${name}: AGENTS.md puts a pull request's Release: and Closes lines before any list (ADR-0950)" ($agents.Contains('then gives its `Release:` and `Closes` lines, before any list.') -and $agents.Contains('which still give their `Closes` lines right after the summary, before any list.') -and $agents -notmatch 'ends? with (its|their) `Closes` lines')
    Check "${name}: the project's instructions state the Conventional Commits rule" ((Get-Content -Raw -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md')).Contains('Commit subjects and pull request titles follow Conventional Commits'))
    Check "${name}: the project's instructions say the merged stable tag, not the pre-release key, decides whether a project is pre-release" ((Get-Content -Raw -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md')).Contains('the script prints `in-pre-release: no` though the key still says `untracked`, and the script wins'))
    Check "${name}: the project's instructions say how another shell runs a .ps1 script" ((Get-Content -Raw -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md')).Contains('run `pwsh -NoProfile -File ./<path>.ps1` there, with the same parameters'))
    Check "${name}: .claude/hooks/ensure-nvs.sh present exactly when the project uses Node.js and Claude Code" ((Test-Path (Join-Path $dest '.claude\hooks\ensure-nvs.sh')) -eq ($usesNode -and $hasClaude))
    $agentsPrelude = @(Select-String -LiteralPath (Join-Path $dest 'AGENTS.md') -Pattern '^- prelude: (.*)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
    $wantPrelude = if ($usesNode) { './.template/Use-Node.ps1' } else { 'none' }
    Check "${name}: AGENTS.md sets the prelude to Use-Node.ps1 exactly when the project uses Node.js" ($agentsPrelude.Count -eq 1 -and $agentsPrelude[0] -eq $wantPrelude) "prelude=$($agentsPrelude -join '|') want=$wantPrelude"
    $agentsTemplateFeedback = @(Select-String -LiteralPath (Join-Path $dest 'AGENTS.md') -Pattern '^- template-feedback: (.*)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
    $rulesTemplateFeedback = (Get-Content -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md') -Raw).Contains('ends by filing the problems its run met with a shipped command, script or file as issues labelled `feedback`')
    Check "${name}: AGENTS.md's Landing section names NCodeGroup/project-template as template-feedback, and the template rules say every command files its run's problems there (ADR-0092)" ($agentsTemplateFeedback.Count -eq 1 -and $agentsTemplateFeedback[0] -eq 'NCodeGroup/project-template' -and $rulesTemplateFeedback) "template-feedback=$($agentsTemplateFeedback -join '|')"
    $modelRulesText = Get-Content -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md') -Raw
    $modelRules = $modelRulesText.Contains('- Planning and re-planning run on Opus, and every other stage on Sonnet') -and ($modelRulesText.Contains('- Pick Sonnet as the model of a session on an issue') -eq ('copilot' -in $tools))
    $modelAgents = (Get-Content -LiteralPath (Join-Path $dest 'AGENTS.md') -Raw).Contains('- Models: planning and re-planning run on Opus and every other stage on Sonnet')
    Check "${name}: the template rules and AGENTS.md say planning runs on Opus and every other stage on Sonnet, and the Copilot Cloud Agent section says to pick Sonnet exactly when the project uses Copilot (ADR-0097)" ($modelRules -and $modelAgents)
    if ($case.Stack -eq 'dotnet') {
        $buildProps = Get-Content -LiteralPath (Join-Path $dest 'build\ProjectTemplate.props') -Raw
        $library = [bool]$case.Data.nuget_package
        # Without an answer, an NCode Group library takes the template's own icon.
        $icon = if ($case.Data.package_icon) { $case.Data.package_icon } else { 'NCodeGroup.png' }
        # A Proprietary license has no SPDX expression: each package carries LICENSE.txt (ADR-0054).
        $packageLicenseOk = if ($case.Data.license -ceq 'Proprietary') {
            $buildProps.Contains('<PackageLicenseFile>LICENSE.txt</PackageLicenseFile>') -and $buildProps.Contains('<None Include="$(MSBuildThisFileDirectory)../LICENSE.txt" Pack="true" PackagePath="/" Visible="false" />') -and -not $buildProps.Contains('PackageLicenseExpression')
        } else { $buildProps.Contains("<PackageLicenseExpression>$($case.Data.license)</PackageLicenseExpression>") -and -not $buildProps.Contains('PackageLicenseFile') }
        $nugetOk = if ($library) { $packageLicenseOk -and $buildProps.Contains("<PackageIcon>$icon</PackageIcon>") -and $buildProps.Contains("../$icon") -and -not $buildProps.Contains('<NoWarn>$(NoWarn);CS1591</NoWarn>') }
            else { -not $buildProps.Contains('PackageLicenseExpression') -and $buildProps.Contains('<NoWarn>$(NoWarn);CS1591</NoWarn>') }
        Check "${name}: NuGet package settings" $nugetOk
        Check "${name}: the build's Copyright names no year and nothing from the clock" ($buildProps -match '<Copyright>Copyright © [^<$]+</Copyright>' -and -not $buildProps.Contains('DateTime')) $buildProps
        Check "${name}: analyzers, banned APIs and test-project suppressions in the build settings" ($buildProps.Contains('<AnalysisLevel>latest-recommended</AnalysisLevel>') -and $buildProps.Contains('<EnforceCodeStyleInBuild>true</EnforceCodeStyleInBuild>') -and $buildProps.Contains('ProjectTemplate.globalconfig') -and $buildProps.Contains('BannedSymbols.txt') -and $buildProps.Contains('ProjectTemplate.Tests.globalconfig')) $buildProps
        $packages = Get-Content -LiteralPath (Join-Path $dest 'Directory.Packages.props') -Raw
        Check "${name}: every project references the banned API analyzer" ($packages -match '<GlobalPackageReference Include="Microsoft\.CodeAnalysis\.BannedApiAnalyzers" Version="\d+\.\d+\.\d+" />') $packages
        Check "${name}: the null-forgiving operator is banned outside test projects" ($packages -match '<PackageVersion Include="Nullable\.Extended\.Analyzer" Version="\d+\.\d+\.\d+" />' -and $buildProps.Contains('<PackageReference Include="Nullable.Extended.Analyzer"') -and $buildProps.Contains("<ItemGroup Condition=`"!`$(MSBuildProjectName.EndsWith('.Tests'))`">")) "$packages | $buildProps"
        $apiTracked = ($packages -match '<PackageVersion Include="Microsoft\.CodeAnalysis\.PublicApiAnalyzers" Version="\d+\.\d+\.\d+" />') -and $buildProps.Contains('<PackageReference Include="Microsoft.CodeAnalysis.PublicApiAnalyzers"')
        $versionPinned = $buildProps.Contains('Name="ProjectTemplatePinAssemblyVersion"')
        Check "${name}: the public API is tracked and AssemblyVersion pinned to the major version only for a library" ($apiTracked -eq $library -and $versionPinned -eq $library) "$packages | $buildProps"
        $descriptionRequired = $buildProps.Contains('<Target Name="ProjectTemplateRequireDescription" BeforeTargets="GenerateNuspec"') -and $buildProps.Contains('Code="PT0205"')
        Check "${name}: a library's pack, and only a library's, fails with PT0205 on a packable project without a description of its own, and its template rules say so" ($descriptionRequired -eq $library -and $rulesText.Contains('fails with PT0205') -eq $library) $buildProps
        $annotationsPrivate = $buildProps.Contains('<Target Name="ProjectTemplatePrivateAnnotations" BeforeTargets="BeforeBuild"') -and $buildProps.Contains('Code="PT0162"')
        Check "${name}: a library's build, and only a library's, fails with PT0162 on a packable project whose JetBrains.Annotations reference isn't private, and its template rules say so" ($annotationsPrivate -eq $library -and $rulesText.Contains('fails with PT0162') -eq $library) $buildProps
        $versionFile = Join-Path $dest 'version.json'
        $versionJson = if (Test-Path -LiteralPath $versionFile) { Get-Content -LiteralPath $versionFile -Raw | ConvertFrom-Json }
        $nbgvWired = ($packages -match '<PackageVersion Include="Nerdbank\.GitVersioning" Version="\d+\.\d+\.\d+" />') -and $buildProps.Contains('<PackageReference Include="Nerdbank.GitVersioning" PrivateAssets="all" />') -and $buildProps.Contains("Exists('`$(MSBuildThisFileDirectory)../version.json')")
        $versionFileOk = if ($library) { $versionJson -and $versionJson.version -eq '0.1.0' -and $versionJson.assemblyVersion.precision -eq 'major' -and $versionJson.nuGetPackageVersion.semVer -eq 2 -and $versionJson.cloudBuild.setVersionVariables -eq $false -and (@($versionJson.publicReleaseRefSpec) -contains '^refs/tags/v\d+\.\d+\.\d+') } else { $true }
        Check "${name}: a library versions from version.json through Nerdbank.GitVersioning, and only a library" ((Test-Path -LiteralPath $versionFile) -eq $library -and $nbgvWired -eq $library -and $versionFileOk) "$packages | $buildProps"
        Check "${name}: the template rules of a library, and only a library, say a breaking change held for a later bundled major takes no Release line and sets version.json to that major" ($rulesText.Contains('takes no `Release:` line and sets it to the first version of that major') -eq $library) ''
        $agentsText = Get-Content -LiteralPath (Join-Path $dest 'AGENTS.md') -Raw
        Check "${name}: AGENTS.md names the Definition of Done and gates each push with it" ($agentsText.Contains('- Definition of Done: `./build/dod.ps1`') -and $agentsText -match '(?m)^- gate: \./build/dod\.ps1 -Fast\r?$' -and ($agentsText.Contains('./build/Update-PublicApi.ps1') -eq $library)) $agentsText
        # A context's migrations folder named for its class becomes a namespace segment that hides the class (CS0118).
        $efRule = $csharpRules
        $migrationsAdr = Get-Content -LiteralPath (Join-Path $dest 'docs\decisions\project-template\0143-migrations-run-before-the-rollout-and-only-expand.md') -Raw
        $efCommand = 'dotnet ef migrations add InitialCreate --context <Context> --output-dir Migrations/<Name>'
        $efMissing = @(foreach ($doc in @(@{ N = 'rule'; T = $efRule }, @{ N = 'ADR-0143'; T = $migrationsAdr })) { foreach ($t in $efCommand, 'without its `DbContext` or `Context` suffix', '`Migrations/OpenId` for', 'CS0118') { if (-not $doc.T.Contains($t)) { "$($doc.N): $t" } }; if ($doc.T.Contains('Migrations/<Context>')) { "$($doc.N): still Migrations/<Context>" } })
        Check "${name}: the EF Core rule and ADR-0143 keep each context's initial migration in Migrations/<Name>, its class name without the DbContext or Context suffix, so the folder's namespace never hides the class (CS0118)" (-not $efMissing) ($efMissing -join '; ')
        $dropInRule = 'so, from the first stable release, a minor or patch upgrade is a drop-in replacement'
        Check "${name}: the C# conventions make a minor or patch upgrade a drop-in replacement only from the first stable release" ($efRule.Contains($dropInRule) -and $efRule.Contains('any version, a patch included, may change or remove public API')) $dropInRule
        Check "${name}: the template rules and the C# conventions say build/dod.ps1 checks the Markdown links" ($rulesText.Contains('checks the Markdown links as CI') -and $efRule.Contains('checks the Markdown links as CI')) ''
        $locationStage = 'checks that each PowerShell script gives its caller''s location back'
        Check "${name}: the template rules, the C# conventions and CONTRIBUTING.md name the Script locations stage of build/dod.ps1" ($dodBullet.Contains($locationStage) -and $csharpRules.Contains($locationStage) -and (Get-Content -Raw -LiteralPath (Join-Path $dest 'CONTRIBUTING.md')).Contains($locationStage)) $locationStage
        Check "${name}: CONTRIBUTING.md says build/dod.ps1 checks the Markdown links" ((Get-Content -Raw -LiteralPath (Join-Path $dest 'CONTRIBUTING.md')).Contains('checks the Markdown links as CI')) ''
        if ($library) {
            $apiDoc = Get-Content -Raw -LiteralPath (Join-Path $dest 'docs\api-compatibility.md')
            Check "${name}: docs/api-compatibility.md says each extension-block member takes its member line and its static form" ($apiDoc.Contains('then two lines for each member') -and $apiDoc.Contains('static Ns.Class.Member<T>(this Receiver! receiver) -> ReturnType!')) ''
            Check "${name}: docs/api-compatibility.md says an experimental API's entries start with its diagnostic ID, and that adding or removing the attribute replaces the shipped entries" ($apiDoc.Contains('starts with its diagnostic ID in brackets, `[<ID>]`') -and $apiDoc.Contains('adds the new entries and the `*REMOVED*` line of each shipped one they replace')) ''
            Check "${name}: docs/api-compatibility.md says the release change runs Update-PublicApi.ps1 -Release from 1.0.0 on, and that before 1.0 the whole surface may stay in PublicAPI.Unshipped.txt" ($apiDoc.Contains('from 1.0.0 on it also runs `./build/Update-PublicApi.ps1 -Release`') -and $apiDoc.Contains('before 1.0, the whole surface may stay in `PublicAPI.Unshipped.txt`, and the 1.0.0 release moves it')) ''
        }
        $ciFile = '.github\workflows\ci.yml'
        $ciText = Get-Content -LiteralPath (Join-Path $dest $ciFile) -Raw
        Check "${name}: CI runs the Definition of Done for the default commands" ($ciText.Contains('build/dod.ps1') -and -not ($ciText -match '(?m)^\s+(- )?dotnet (build|test)\s*$')) $ciText
        $setupFile = Join-Path $dest '.github\workflows\copilot-setup-steps.yml'
        $historyOk = -not (Test-Path -LiteralPath $setupFile) -or ((Get-Content -LiteralPath $setupFile -Raw).Contains('fetch-depth: 0') -eq $library)
        Check "${name}: a library's builds fetch the full history Nerdbank.GitVersioning needs" $historyOk $ciText
        Check "${name}: CI caches NuGet packages, keyed on the restore's inputs" ($ciText.Contains('uses: actions/cache@') -and $ciText.Contains('path: ~/.nuget/packages') -and $ciText.Contains('key: ${{ runner.os }}-nuget-${{ hashFiles(''Directory.Packages.props'', ''global.json'', ''.config/dotnet-tools.json'', ''**/*.csproj'') }}') -and $ciText.Contains('${{ runner.os }}-nuget-' + "`n")) $ciText
        Check "${name}: CI installs .NET with the install-dotnet action after the checkout and before the build" ([regex]::Matches($ciText, '(?m)^      - uses: \./\.github/actions/install-dotnet\r?$').Count -eq (1 + [int]$library) -and $ciText.IndexOf('uses: actions/checkout@') -lt $ciText.IndexOf('./.github/actions/install-dotnet') -and $ciText.IndexOf('./.github/actions/install-dotnet') -lt $ciText.IndexOf('build/dod.ps1') -and -not $ciText.Contains('actions/setup-dotnet') -and -not $ciText.Contains('Get-TestRuntimes')) $ciText
        Check "${name}: CI checks that the SDK and every target framework are LTS releases Microsoft supports, after the install-dotnet action and before the build" ($ciText -match '(?m)^      - name: Check \.NET support\r?\n        run: \./build/Test-DotnetSupport\.ps1\r?$' -and $ciText.IndexOf('./.github/actions/install-dotnet') -lt $ciText.IndexOf('build/Test-DotnetSupport.ps1') -and $ciText.IndexOf('build/Test-DotnetSupport.ps1') -lt $ciText.IndexOf('build/dod.ps1')) $ciText
        $installAction = Get-Content -LiteralPath (Join-Path $dest '.github\actions\install-dotnet\action.yml') -Raw
        $actionUses = [regex]::Matches($installAction, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
        Check "${name}: the install-dotnet action installs the SDK global.json selects, then the runtimes build/Get-TestRuntimes.ps1 names, with actions/setup-dotnet pinned to a full commit SHA, and names the shell of each command" ($installAction -match '(?m)^runs:\r?\n  using: composite\r?$' -and $actionUses.Count -eq 2 -and -not ($actionUses | Where-Object { $_.Groups[1].Value -ne 'actions/setup-dotnet' -or $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and $installAction.IndexOf('global-json-file: global.json') -gt 0 -and $installAction.IndexOf('global-json-file: global.json') -lt $installAction.IndexOf('./build/Get-TestRuntimes.ps1') -and $installAction.Contains("if: steps.runtimes.outputs.channels != ''") -and $installAction.Contains('dotnet-version: ${{ steps.runtimes.outputs.channels }}') -and [regex]::Matches($installAction, '(?m)^\s+run: ').Count -eq [regex]::Matches($installAction, '(?m)^\s+shell: pwsh\r?$').Count) $installAction
        $runtimesStep = Get-StepScript $installAction 'runtimes'
        $twoChannels = Invoke-RuntimesStep $runtimesStep "'8.0.x'`n'9.0.x'" $Work
        $noChannel = Invoke-RuntimesStep $runtimesStep '' $Work
        Check "${name}: the install-dotnet action's runtimes step passes each channel build/Get-TestRuntimes.ps1 prints to actions/setup-dotnet, and none when it prints none" ($runtimesStep -and $twoChannels -eq "channels<<EOF`n8.0.x`n9.0.x`nEOF`n" -and $noChannel -eq '') "$runtimesStep | $twoChannels | $noChannel"
        Check "${name}: CI keeps the test results, after a failure too, and for a library the packages, as artifacts" ($ciText -match '(?m)^      - name: Upload test results\r?\n        if: always\(\)\r?\n        uses: actions/upload-artifact@[0-9a-f]{40} # v\d+\.\d+\.\d+\r?\n        with:\r?\n          name: test-results\r?\n          path: artifacts/test-results/\r?$' -and $ciText.Contains('if-no-files-found: ignore') -and $ciText.Contains('retention-days: 14') -and ($ciText.Contains('- name: Upload packages') -eq $library) -and -not $ciText.Contains('codecov')) $ciText
        $libraryWrong = @($libraryOnly | Where-Object { [bool](Get-ChildItem -Path (Join-Path $dest $_) -ErrorAction SilentlyContinue) -ne $library })
        Check "${name}: library decisions only for a library" (-not $libraryWrong) ($libraryWrong -join ', ')
        $license = Join-Path $dest 'LICENSE.txt'
        $licenseOk = switch ($wantLicense) {
            'MIT' { (Test-Path -LiteralPath $license) -and (Get-Content -LiteralPath $license -Raw).StartsWith("MIT License`n`nCopyright (c) NCode Group`n") }
            'Apache-2.0' { (Test-Path -LiteralPath $license) -and (Get-Content -LiteralPath $license -Raw).Contains('Apache License') }
            'Proprietary' { (Test-Path -LiteralPath $license) -and (Get-Content -LiteralPath $license -Raw).StartsWith("Copyright $([char]0xA9) NCode Group. All rights reserved.`n") }
            default { -not (Test-Path -LiteralPath $license) }
        }
        Check "${name}: LICENSE.txt for the license answered" $licenseOk
        Check "${name}: COPYRIGHT.txt only for an Apache-2.0 library" ((Test-Path -LiteralPath (Join-Path $dest 'COPYRIGHT.txt')) -eq ($wantLicense -eq 'Apache-2.0'))
        $templateIcon = Join-Path $dest 'NCodeGroup.png'
        Check "${name}: the template's icon only for a library that uses it" ((Test-Path -LiteralPath $templateIcon) -eq ($library -and $icon -eq 'NCodeGroup.png'))
        $editorconfig = Get-Content -LiteralPath (Join-Path $dest '.editorconfig') -Raw
        # Roslyn ends an .editorconfig value at the first ; or #, so the header must hold neither to be read whole: an author_name holding either gets no header.
        $author = if ($case.Data.author_name) { $case.Data.author_name } else { 'NCode Group' }
        $headerLicense = if ($wantLicense -ceq 'Proprietary') { $case.LicenseId } else { $wantLicense }
        $header = "file_header_template = Copyright $([char]0xA9) $author" + $(if ($headerLicense) { '\nSPDX-License-Identifier: ' + $headerLicense } else { '' })
        $headerLines = @($editorconfig -split '\r?\n' | Where-Object { $_.StartsWith('file_header_template') })
        $headerOk = if ($author -match '[;#]') { $headerLines.Count -eq 0 -and $editorconfig.Contains('# No file_header_template: author_name holds a ; or #, where Roslyn would cut the header short.') }
            else { $headerLines.Count -eq 1 -and $headerLines[0] -ceq $header -and $headerLines[0] -notmatch '[;#]' }
        $wantFormatHere = $case.Data.csharp_format -ne 'false'
        $ideSeverity = if ($wantFormatHere -and $author -notmatch '[;#]') { 'warning' } else { 'suggestion' }
        Check "${name}: the C# file header for the license answered" ($headerOk -and $editorconfig.Contains("dotnet_diagnostic.IDE0073.severity = $ideSeverity")) $editorconfig
        $extensionsText = Get-Content -LiteralPath (Join-Path $dest '.vscode\extensions.json') -Raw
        Check "${name}: .editorconfig indents project files and VS Code recommends CSharpier exactly when csharp_format is not false" ($editorconfig.Contains('[*.{csproj,slnx}]') -eq $wantFormatHere -and $extensionsText.Contains('csharpier.csharpier-vscode') -eq $wantFormatHere) $extensionsText
        $publish = Join-Path $dest '.github\workflows\publish.yml'
        $wantsPublish = $library -and -not $case.Data.nuget_publisher
        Check "${name}: the publish workflow only for a library on GitHub" ((Test-Path -LiteralPath $publish) -eq $wantsPublish)
        $provenance = Join-Path $dest '.github\workflows\release-provenance.yml'
        Check "${name}: the release provenance workflow only for a library on GitHub" ((Test-Path -LiteralPath $provenance) -eq $wantsPublish)
        Check "${name}: build/Update-Baseline.ps1 only for a library" ((Test-Path -LiteralPath (Join-Path $dest 'build\Update-Baseline.ps1')) -eq $library)
        $raise = Join-Path $dest '.github\workflows\raise-baseline.yml'
        Check "${name}: the raise-baseline workflow only for a library on GitHub" ((Test-Path -LiteralPath $raise) -eq $wantsPublish)
        Check "${name}: ADR-0151 only for a library on GitHub" ([bool](Get-ChildItem -Path (Join-Path $dest 'docs\decisions\project-template\0151-*.md') -ErrorAction SilentlyContinue) -eq $library)
        if ($wantsPublish) {
            $provenanceText = Get-Content -LiteralPath $provenance -Raw
            $provenanceUses = [regex]::Matches($provenanceText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
            Check "${name}: the release provenance workflow pins each action to a full commit SHA, with its tag in a comment" ($provenanceUses.Count -ge 1 -and -not ($provenanceUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' })) $provenanceText
            $tagLines = @($provenanceText -split '\r?\n' | Where-Object { $_.Contains('inputs.tag') })
            $tagSafe = -not ($tagLines | Where-Object { $_ -notmatch '^\s*TAG:' -and $_ -notmatch '^\s*group: release-provenance-' })
            Check "${name}: the release provenance workflow is called by publish.yml or run by hand, holds no permission by default, attests, checks a backfill's run and versions, and keeps the tag out of scripts" ($provenanceText.Contains('workflow_call:') -and $provenanceText.Contains('workflow_dispatch:') -and -not $provenanceText.Contains('workflow_run') -and $provenanceText.Contains('group: release-provenance-${{ inputs.tag }}') -and $provenanceText.Contains("if: inputs.run-id != ''") -and $provenanceText.Contains("`$run.path -ne '.github/workflows/publish.yml'") -and $provenanceText.Contains("-cnotmatch '^[0-9]+\z'") -and $provenanceText.Contains("`$run.conclusion -ne 'success'") -and $provenanceText.Contains('EndsWith(".$env:VERSION.nupkg"') -and $provenanceText.Contains('ADR-0151') -and $provenanceText -match '(?m)^permissions: \{\}\r?$' -and $provenanceText.Contains('attestations: write') -and $provenanceText.Contains('id-token: write') -and -not $provenanceText.Contains('actions/checkout') -and $provenanceText -notmatch '(?i)nuget(\.exe)?\s+push' -and $tagLines.Count -ge 1 -and $tagSafe -and $provenanceText.Contains('dependency-graph/sbom') -and $provenanceText.Contains('.spdx.json')) $provenanceText
            $raiseText = Get-Content -LiteralPath $raise -Raw
            $raiseUses = [regex]::Matches($raiseText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
            Check "${name}: the raise-baseline workflow pins each action to a full commit SHA, with its tag in a comment" ($raiseUses.Count -ge 1 -and -not ($raiseUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' })) $raiseText
            $raiseTagLines = @($raiseText -split '\r?\n' | Where-Object { $_.Contains('inputs.tag') })
            $raiseTagSafe = -not ($raiseTagLines | Where-Object { $_ -notmatch '^\s*TAG:' })
            Check "${name}: the raise-baseline workflow is called by publish.yml or run by hand, holds no permission by default, keeps no credential after checkout, and keeps the tag out of scripts, and opens an issue with its pull request's link" ($raiseText.Contains('workflow_call:') -and -not $raiseText.Contains('workflow_run') -and $raiseText -match '(?m)^permissions: \{\}\r?$' -and $raiseText.Contains('persist-credentials: false') -and $raiseText.Contains('http.https://github.com/.extraheader') -and $raiseText -match '(?m)^\s*git -c "http\.https://github\.com/\.extraheader=[^"]*" ls-remote --exit-code --heads origin \$branch' -and $raiseText.Contains('./build/Update-Baseline.ps1 -Version $env:VERSION') -and $raiseText.Contains('gh issue create') -and $raiseText.Contains('gh issue edit') -and $raiseText.Contains('quick_pull=1') -and $raiseText.Contains('Closes #$number') -and $raiseText.Contains('contents: write') -and $raiseText.Contains('issues: write') -and -not $raiseText.Contains('gh pr create') -and -not $raiseText.Contains('gh workflow run') -and -not $raiseText.Contains('pull-requests: write') -and -not $raiseText.Contains('actions: write') -and -not $raiseText.Contains('secrets.') -and $raiseTagLines.Count -ge 1 -and $raiseTagSafe) $raiseText
            $workflow = Get-Content -LiteralPath $publish -Raw
            $uses = [regex]::Matches($workflow, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
            Check "${name}: the publish workflow pins each action to a full commit SHA, with its tag in a comment" ($uses.Count -ge 4 -and -not ($uses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' })) $workflow
            Check "${name}: the publish workflow runs on a published release, holds no permission by default, and pushes through trusted publishing in the nuget environment" ($workflow.Contains('types: [published]') -and $workflow -match '(?m)^permissions: \{\}\r?$' -and $workflow.Contains('environment: nuget') -and $workflow.Contains('id-token: write') -and $workflow.Contains('uses: NuGet/login@') -and $workflow.Contains('persist-credentials: false') -and -not $workflow.Contains('secrets.')) $workflow
            Check "${name}: the publish workflow packs only a tag whose commit the default branch holds" ($workflow.Contains('fetch-depth: 0') -and $workflow.Contains('DEFAULT_BRANCH: ${{ github.event.repository.default_branch }}') -and $workflow.Contains('git merge-base --is-ancestor HEAD "origin/$env:DEFAULT_BRANCH"') -and $workflow.IndexOf('merge-base --is-ancestor') -lt $workflow.IndexOf('dotnet pack')) $workflow
            $publishImageForLine = (Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/publish-image.yml.jinja') -Raw) -split '\r?\n' | ForEach-Object { $_.Trim() }
            $publishLineBlock = { param([string[]]$Lines) $first = @(0..($Lines.Count - 1) | Where-Object { $Lines[$_].StartsWith('git merge-base --is-ancestor HEAD') } | Select-Object -First 1); $last = @(0..($Lines.Count - 1) | Where-Object { $Lines[$_].StartsWith('"The tagged commit is on') } | Select-Object -First 1); if ($first.Count -and $last.Count -and $last[0] -ge $first[0]) { $Lines[$first[0]..$last[0]] } else { @() } }
            $inPublish = @(& $publishLineBlock @($workflow -split '\r?\n' | ForEach-Object { $_.Trim() }))
            $inPublishImage = @(& $publishLineBlock @($publishImageForLine))
            Check "${name}: the publish workflow accepts a commit a protected release line holds, with publish-image.yml's lines" ($inPublish.Count -gt 0 -and $inPublish.Count -eq $inPublishImage.Count -and ($inPublish -join "`n") -ceq ($inPublishImage -join "`n") -and $workflow.Contains('GH_TOKEN: ${{ github.token }}') -and $workflow.Contains('WORKFLOW: ${{ github.workflow }}')) $workflow
            Check "${name}: the publish workflow also runs by hand or from the Tag and publish release workflow, with a tag input, and checks out that tag" ($workflow -match '(?m)^  workflow_dispatch:\r?\n    inputs:\r?\n      tag:\r?$' -and $workflow.Contains('TAG: ${{ github.event.release.tag_name || inputs.tag }}') -and $workflow.Contains('ref: refs/tags/${{ steps.version.outputs.tag }}')) $workflow
            Check "${name}: the publish workflow installs .NET with the install-dotnet action once the tagged commit is checked, before testing, and counts only a 404 as unpublished" ($workflow.Contains('      - uses: ./.github/actions/install-dotnet') -and $workflow.IndexOf('git merge-base --is-ancestor') -lt $workflow.IndexOf('./.github/actions/install-dotnet') -and $workflow.IndexOf('./.github/actions/install-dotnet') -lt $workflow.IndexOf('dotnet test') -and -not $workflow.Contains('actions/setup-dotnet') -and -not $workflow.Contains('Get-TestRuntimes') -and $workflow.Contains('-SkipHttpErrorCheck -StatusCodeVariable status') -and $workflow.Contains('$status -eq 404') -and -not $workflow.Contains('catch { $versions = @() }')) $workflow
            Check "${name}: the publish workflow tests and packs a public release, with the tag's version for a library without version.json" ($workflow.Contains('run: dotnet test --configuration Release -p:PublicRelease=true') -and $workflow.Contains('run: dotnet pack --configuration Release --output artifacts/packages -p:PublicRelease=true "-p:Version=$VERSION"')) $workflow
            # A called workflow that asks for more than its caller grants fails the whole run at startup, so the caller's
            # grant must be exactly the permissions the called workflow's jobs declare.
            $permissionsOf = { param([string]$Text) @([regex]::Matches($Text, '(?m)^      ([a-z-]+): (read|write)[ \t]*\r?$') | ForEach-Object { "$($_.Groups[1].Value): $($_.Groups[2].Value)" } | Sort-Object -Unique) -join ', ' }
            $grantOf = { param([string]$Job, [string]$Called) $at = $workflow.IndexOf("`n  ${Job}:"); if ($at -lt 0) { return '' }; $end = $workflow.IndexOf("    uses: ./.github/workflows/$Called", $at); if ($end -lt 0) { '' } else { & $permissionsOf $workflow.Substring($at, $end - $at) } }
            $grants = @{ provenance = (& $grantOf 'provenance' 'release-provenance.yml'); baseline = (& $grantOf 'baseline' 'raise-baseline.yml') }
            $declares = @{ provenance = (& $permissionsOf $provenanceText); baseline = (& $permissionsOf $raiseText) }
            Check "${name}: the publish workflow grants each called workflow exactly the permissions its jobs declare, so neither run fails at startup" ($grants.provenance -and $grants.provenance -eq $declares.provenance -and $grants.baseline -and $grants.baseline -eq $declares.baseline) "provenance grants [$($grants.provenance)], declares [$($declares.provenance)]; baseline grants [$($grants.baseline)], declares [$($declares.baseline)]"
            Check "${name}: the publish workflow calls release-provenance.yml and raise-baseline.yml after its publish job, the baseline for a stable version only" ($workflow.Contains('    uses: ./.github/workflows/release-provenance.yml') -and $workflow.Contains('    uses: ./.github/workflows/raise-baseline.yml') -and [regex]::Matches($workflow, 'needs: \[pack, publish\]').Count -eq 2 -and $workflow.Contains("if: `${{ !contains(needs.pack.outputs.version, '-') }}") -and $workflow.Contains('attestations: write') -and [regex]::Matches($workflow, [regex]::Escape('tag: v${{ needs.pack.outputs.version }}')).Count -eq 2) $workflow
        }
    }
    $wrong = @($githubOnly | Where-Object { -not (Test-Path (Join-Path $dest $_)) }) + @('.gitlab-ci.yml' | Where-Object { Test-Path (Join-Path $dest $_) })
    Check "${name}: the GitHub files, and no .gitlab-ci.yml" (-not $wrong) ($wrong -join ', ')
    $installActionWanted = $case.Stack -eq 'dotnet'
    Check "${name}: the install-dotnet action, and a .github/actions folder, only for a .NET project" ((Test-Path -LiteralPath (Join-Path $dest '.github\actions\install-dotnet\action.yml')) -eq $installActionWanted -and (Test-Path -LiteralPath (Join-Path $dest '.github\actions')) -eq $installActionWanted)
    $ciForIndex = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\ci.yml') -Raw
    Check "${name}: CI checks the decision index" ($ciForIndex.Contains('.template/Test-AdrIndex.ps1')) $ciForIndex
    Check "${name}: CI checks that each PowerShell script gives its caller's location back" ($ciForIndex -match '(?m)^      - name: Check the scripts'' locations\r?\n        run: \./\.template/Test-ScriptLocation\.ps1\r?$') $ciForIndex
    $indexHistory = $ciForIndex -match '(?s)  build-and-test:.*?fetch-depth: 0.*?- name: Check the decision index'
    Check "${name}: CI checks the decision index with the history to tell a new record" $indexHistory $ciForIndex
    # The repository's license: the license answer.
    $licenseAnswer = $wantLicense
    $licensePath = Join-Path $dest 'LICENSE.txt'
    $licenseText = if (Test-Path -LiteralPath $licensePath) { Get-Content -LiteralPath $licensePath -Raw } else { '' }
    $caseAuthor = if ($case.Data -and $case.Data.Contains('author_name')) { $case.Data.author_name } else { 'NCode Group' }
    $licenseRight = switch ($licenseAnswer) { 'MIT' { $licenseText.StartsWith("MIT License`n`nCopyright (c) NCode Group`n") } 'Apache-2.0' { $licenseText.Contains('Apache License') } 'Proprietary' { $licenseText.StartsWith("Copyright $([char]0xA9) $caseAuthor. All rights reserved.`n") -and $licenseText.Replace("`n", ' ').Contains('No license is granted') -and $licenseText.Replace("`n", ' ').Contains("without the written permission of $caseAuthor.") } default { -not $licenseText } }
    Check "${name}: LICENSE.txt for an MIT, Apache-2.0 or Proprietary license, on any stack" $licenseRight $licenseText
    # A Proprietary answer: the documents say every right is reserved, and the SPDX line names LicenseRef-<author>-Proprietary (ADR-0054).
    if ($licenseAnswer -ceq 'Proprietary') {
        $readmeText = Get-Content -LiteralPath (Join-Path $dest 'README.md') -Raw
        $contributingText = Get-Content -LiteralPath (Join-Path $dest 'CONTRIBUTING.md') -Raw
        $governanceText = Get-Content -LiteralPath (Join-Path $dest 'GOVERNANCE.md') -Raw
        $criteriaText = Get-Content -LiteralPath (Join-Path $dest 'docs\best-practices-criteria.md') -Raw
        $proprietaryHeader = -not $contributingText.Contains('SPDX-License-Identifier:') -or $contributingText.Contains("``SPDX-License-Identifier: $($case.LicenseId)``")
        Check "${name}: a Proprietary license is stated in README.md, CONTRIBUTING.md, GOVERNANCE.md and the criteria page, with $($case.LicenseId) as its SPDX identifier" ($readmeText.Contains("is proprietary: $caseAuthor reserves every right, and [LICENSE.txt](LICENSE.txt) grants no license") -and $readmeText.Contains('- [LICENSE.txt](LICENSE.txt): the license.') -and $contributingText.Contains("reserves every right to $caseAuthor, so a contribution is accepted only on terms agreed with $caseAuthor in writing.") -and -not $contributingText.Contains('is licensed under the project''s license') -and $proprietaryHeader -and $governanceText.Contains("belongs to $caseAuthor, which reserves every right to it.") -and $criteriaText.Contains('| `floss_license` | MUST | no | no | **Unmet**: by choice') -and $criteriaText.Contains('- `floss_license` (passing MUST) and `floss_license_osi` (passing SUGGESTED): unmet by choice') -and -not $criteriaText.Contains('SPDX-License-Identifier: Proprietary')) "README: $readmeText"
        # The identifier Copier renders and the one the project's .template/Test-FileHeaders.ps1 -Fix writes are the same.
        $renderedId = [regex]::Match($contributingText + (Get-Content -LiteralPath (Join-Path $dest '.editorconfig') -Raw), 'SPDX-License-Identifier: (LicenseRef-[A-Za-z0-9.-]+)').Groups[1].Value
        $headersRepo = Join-Path $Work "$name-headers"
        New-Item -ItemType Directory -Force $headersRepo | Out-Null
        Copy-Item -LiteralPath (Join-Path $dest '.copier-answers.yml') -Destination $headersRepo
        [IO.File]::WriteAllText((Join-Path $headersRepo 'a.py'), "print('a')`n")
        git -C $headersRepo init -q 2>&1 | Out-Null
        git -C $headersRepo add . 2>&1 | Out-Null
        & pwsh -NoProfile -File (Join-Path $dest '.template\Test-FileHeaders.ps1') -Root $headersRepo -Fix 2>&1 | Out-Null
        $fixedId = [regex]::Match([IO.File]::ReadAllText((Join-Path $headersRepo 'a.py')), 'SPDX-License-Identifier: (\S+)').Groups[1].Value
        Check "${name}: Copier's license_id and Test-FileHeaders.ps1 -Fix name the same identifier, $($case.LicenseId)" ($renderedId -ceq $case.LicenseId -and $fixedId -ceq $case.LicenseId) "rendered=$renderedId fixed=$fixedId"
    }
    # ADR-0020's License row follows the license answer.
    $scorecardRecord = Join-Path $dest 'docs\decisions\project-template\0020-github-projects-are-scored-by-openssf-scorecard.md'
    if (Test-Path -LiteralPath $scorecardRecord) {
        $licenseRow = @(Get-Content -LiteralPath $scorecardRecord | Where-Object { $_.StartsWith('| License |') })
        $licenseRowRight = if ($licenseAnswer -ceq 'Proprietary') {
            $licenseRow.Count -eq 1 -and $licenseRow[0].Contains('reserving every right') -and $licenseRow[0].EndsWith('| Nothing: the check stays below 10 by choice. |')
        } elseif ($licenseAnswer -in 'Apache-2.0', 'MIT') {
            $licenseRow.Count -eq 1 -and $licenseRow[0].Contains("``LICENSE.txt`` ships, for the ``$licenseAnswer`` license") -and $licenseRow[0].EndsWith('| Nothing. |')
        } else {
            $licenseRow.Count -eq 1 -and $licenseRow[0].Contains("-Data @{ license = 'Apache-2.0' }")
        }
        Check "${name}: ADR-0020's License row says whether LICENSE.txt ships" $licenseRowRight ($licenseRow -join ' | ')
        # ADR-0020's Signed-Releases and Packaging rows follow the nuget_package and nuget_publisher answers.
        $scorecardLines = @(Get-Content -LiteralPath $scorecardRecord)
        $scorecardAll = $scorecardLines -join "`n"
        $signedRows = @($scorecardLines | Where-Object { $_.StartsWith('| Signed-Releases |') })
        $packagingRows = @($scorecardLines | Where-Object { $_.StartsWith('| Packaging |') })
        $isLibrary = $case.Stack -eq 'dotnet' -and $case.Data.nuget_package -eq 'true'
        $rowsRight = if ($isLibrary -and $case.Data.nuget_publisher) {
            $signedRows.Count -eq 1 -and $signedRows[0].Contains($case.Data.nuget_publisher) -and $packagingRows.Count -eq 1 -and $packagingRows[0].Contains($case.Data.nuget_publisher)
        } elseif ($isLibrary) {
            $signedRows.Count -eq 1 -and $signedRows[0].Contains('`release-provenance.yml`') -and $signedRows[0].Contains('the releases stay mutable') -and $signedRows[0].Contains('[ADR-0028](') -and $packagingRows.Count -eq 1 -and $packagingRows[0].Contains('`publish.yml` publishes the packages') -and $scorecardAll.Contains('- [ADR-0139](') -and $scorecardAll.Contains('- [ADR-0151](')
        } else {
            $signedRows.Count -eq 1 -and $signedRows[0].Contains('publishes has no assets') -and -not $signedRows[0].Contains('release-provenance.yml') -and $signedRows[0].Contains('[ADR-0028](') -and $packagingRows.Count -eq 1 -and $packagingRows[0].Contains('the template publishes no packages') -and -not $scorecardAll.Contains('- [ADR-0139](')
        }
        Check "${name}: ADR-0020's Signed-Releases and Packaging rows follow the nuget_package and nuget_publisher answers" $rowsRight (($signedRows + $packagingRows) -join ' | ')
    }
    # The Copilot cloud agent's environment: only for a project that uses Copilot.
    $copilotSetup = Join-Path $dest '.github\workflows\copilot-setup-steps.yml'
    $wantsSetup = 'copilot' -in $tools
    Check "${name}: the Copilot setup workflow only for a project that uses Copilot" ((Test-Path -LiteralPath $copilotSetup) -eq $wantsSetup) "exists=$(Test-Path -LiteralPath $copilotSetup) wanted=$wantsSetup"
    if ($wantsSetup) {
        $setup = Get-Content -LiteralPath $copilotSetup -Raw
        $setupUses = [regex]::Matches($setup, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
        $setupCheckouts = [regex]::Matches($setup, '(?m)^\s+- uses: actions/checkout@').Count
        Check "${name}: the Copilot setup workflow has the one job Copilot runs, runs by hand, reads only contents and stops at 59 minutes" ($setup -match '(?m)^jobs:\r?\n  copilot-setup-steps:\r?$' -and [regex]::Matches($setup, '(?m)^    runs-on: ').Count -eq 1 -and $setup.Contains('workflow_dispatch:') -and $setup -match '(?m)^    timeout-minutes: 59\r?$' -and $setup -match '(?m)^    permissions:\r?\n      contents: read\r?$' -and $setup -match '(?m)^permissions:\r?\n  contents: read\r?$' -and -not $setup.Contains(': write')) $setup
        # Its push and pull_request triggers list it and each file of the project its steps run, so a change to any of them runs it.
        $setupLf = $setup -replace '\r\n', "`n"
        $wantPaths = @('.github/workflows/copilot-setup-steps.yml') + @(if ($case.Stack -eq 'dotnet') { '.github/actions/install-dotnet/**', 'build/Get-TestRuntimes.ps1' }) + @(if ($usesNode) { '.node-version' })
        $pathLists = @([regex]::Matches($setupLf, '(?m)^    paths:\n((?:      - .+\n)+)') | ForEach-Object { @($_.Groups[1].Value.TrimEnd("`n") -split "`n" | ForEach-Object { $_.Substring(8) }) -join ',' })
        $missingPaths = @($wantPaths | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dest ($_ -replace '/\*\*$', ''))) })
        Check "${name}: the Copilot setup workflow's push and pull_request triggers list it and each file of the project it runs, for .NET the install-dotnet action and build/Get-TestRuntimes.ps1" ($pathLists.Count -eq 2 -and -not @($pathLists | Where-Object { $_ -ne ($wantPaths -join ',') }) -and -not $missingPaths) "lists: $($pathLists -join ' | '); missing: $($missingPaths -join ', ')"
        Check "${name}: the Copilot setup workflow pins each action to a full commit SHA, with its tag in a comment, and persists no credentials" ($setupUses.Count -gt 0 -and $setupCheckouts -eq 1 -and -not ($setupUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and [regex]::Matches($setup, '(?m)^\s+persist-credentials: false\r?$').Count -eq $setupCheckouts) $setup
        # Copilot ignores a job's defaults, so every run step names its shell.
        Check "${name}: every step of the Copilot setup workflow that runs a command names its shell" ([regex]::Matches($setup, '(?m)^\s+run: ').Count -eq [regex]::Matches($setup, '(?m)^\s+shell: pwsh\r?$').Count -and -not $setup.Contains('defaults:')) $setup
        $setupOk = switch ($case.Stack) {
            'dotnet' { $setup.Contains('      - uses: ./.github/actions/install-dotnet') -and $setup.IndexOf('./.github/actions/install-dotnet') -lt $setup.IndexOf('run: dotnet tool restore') -and -not $setup.Contains('actions/setup-dotnet') -and -not $setup.Contains('./build/Get-TestRuntimes.ps1') -and $setup.Contains('key: ${{ runner.os }}-nuget-${{ hashFiles(''Directory.Packages.props'', ''global.json'', ''.config/dotnet-tools.json'', ''**/*.csproj'') }}') -and $setup.Contains('run: dotnet tool restore') -and $setup.Contains("if: hashFiles('*.sln', '*.slnx') != ''") -and $setup.Contains('run: dotnet restore') }
            'python' { $setup.Contains('uses: actions/setup-python@') -and $setup.Contains('$PSNativeCommandUseErrorActionPreference = $true') -and $setup.Contains('python -m pip install -r requirements.txt') }
            'node' { $pm = if ($case.Data.package_manager) { $case.Data.package_manager } else { 'pnpm' }; $setup.Contains('uses: actions/setup-node@') -and $setup.Contains(@{ npm = 'run: npm ci'; pnpm = 'run: pnpm install --frozen-lockfile'; yarn = 'run: yarn install'; bun = 'run: bun install --frozen-lockfile' }[$pm]) }
            'powershell' { $setup.Contains('Install-Module Pester, PSScriptAnalyzer') }
            default { $setupUses.Count -eq 1 + [int]$usesNode }
        }
        Check "${name}: the Copilot setup workflow installs what CI installs for the stack" $setupOk $setup
        Check "${name}: the Copilot setup workflow sets up Node.js from .node-version exactly when the project uses Node.js" ($setup.Contains('node-version-file: .node-version') -eq $usesNode) $setup
    }
    # The dev container (ADR-0062): one FROM line, the stack's image by tag and digest; each Feature pinned to a version;
    # the setup script, which parses; the Dependabot entries that move them; the pointers in README.md and CONTRIBUTING.md;
    # and, where the render has the Copilot setup, every step of it mirrored in the setup script.
    $devInstructions = @([IO.File]::ReadAllText((Join-Path $dest '.devcontainer/Dockerfile')) -split '\r?\n' | Where-Object { $_.Trim() -and -not $_.StartsWith('#') })
    $wantImage = if ($case.Stack -eq 'python') { 'mcr.microsoft.com/devcontainers/python:3' } else { 'mcr.microsoft.com/devcontainers/base:noble' }
    Check "${name}: .devcontainer/Dockerfile is one FROM line that names $wantImage by its tag and digest" ($devInstructions.Count -eq 1 -and $devInstructions[0] -cmatch "^FROM $([regex]::Escape($wantImage))@sha256:[0-9a-f]{64}$") ($devInstructions -join ' | ')
    # The Dockerfile names its base image's own Ubuntu release, never a runner's (ADR-0924): where the
    # stack has no image of its own, the comment just above FROM names Ubuntu 24.04, the release the noble tag gives,
    # and no line names ubuntu-latest or the label the Copilot setup workflow's runs-on gives, which moves on its own.
    $devLines = @([IO.File]::ReadAllText((Join-Path $dest '.devcontainer/Dockerfile')) -split '\r?\n')
    $devFrom = @(for ($i = 0; $i -lt $devLines.Count; $i++) { if ($devLines[$i].StartsWith('FROM ')) { $i } })
    $devRelease = $case.Stack -eq 'python' -or ($devFrom.Count -eq 1 -and $devFrom[0] -gt 0 -and $devLines[$devFrom[0] - 1] -cmatch '^# Ubuntu 24\.04\b.*\bnoble\b')
    $setupRunners = @(if ($wantsSetup) { [regex]::Matches((Get-Content -LiteralPath $copilotSetup -Raw), '(?m)^    runs-on: (\S+)\r?$') | ForEach-Object { $_.Groups[1].Value } })
    $devRunners = @(@('ubuntu-latest') + $setupRunners | Select-Object -Unique | Where-Object { ($devLines -join "`n").Contains($_) })
    Check "${name}: .devcontainer/Dockerfile names its base image's own Ubuntu release and no runner's label (ADR-0924)" ($devRelease -and -not $devRunners) "release named: $devRelease; runner labels named: $($devRunners -join ', ')"
    $devJson = Get-Content -LiteralPath (Join-Path $dest '.devcontainer/devcontainer.json') -Raw | ConvertFrom-Json -AsHashtable
    $devFeatures = @(if ($devJson.features) { $devJson.features.Keys })
    $devJsonOk = $devJson.build.dockerfile -eq 'Dockerfile' -and $devFeatures.Count -gt 0 -and -not @($devFeatures | Where-Object { $_ -notmatch ':\d+\.\d+\.\d+$' }).Count -and @($devFeatures | Where-Object { $_ -like 'ghcr.io/devcontainers/features/powershell:*' }).Count -eq 1 -and $devJson.postCreateCommand -eq 'pwsh -NoProfile -File .template/Initialize-DevContainer.ps1' -and ($null -ne $devJson.remoteEnv) -eq ($case.Stack -eq 'dotnet')
    Check "${name}: .devcontainer/devcontainer.json builds the Dockerfile, pins each Feature to a version, PowerShell's among them, runs the setup script once the container is created and, for .NET, puts ~/.dotnet on PATH" $devJsonOk ($devFeatures -join ', ')
    $devScriptErrors = $null
    [Management.Automation.Language.Parser]::ParseFile((Join-Path $dest '.template/Initialize-DevContainer.ps1'), [ref]$null, [ref]$devScriptErrors) | Out-Null
    Check "${name}: .template/Initialize-DevContainer.ps1 parses" (-not $devScriptErrors) (($devScriptErrors | ForEach-Object Message) -join '; ')
    $devHelp = [IO.File]::ReadAllText((Join-Path $dest '.template/Initialize-DevContainer.ps1'))
    $devHelp = $devHelp.Substring(0, [Math]::Max(0, $devHelp.IndexOf('#>')))
    $standIns = @(foreach ($standIn in '.template/Initialize-Nvs.ps1', 'build/Install-Dotnet.ps1') { if ($devHelp.Contains($standIn) -ne (Test-Path -LiteralPath (Join-Path $dest $standIn))) { $standIn } })
    Check "${name}: .template/Initialize-DevContainer.ps1's help names .template/Initialize-Nvs.ps1 and build/Install-Dotnet.ps1 only where the render has them" (-not $standIns) ($standIns -join ', ')
    $dependabotEntries = @([IO.File]::ReadAllText((Join-Path $dest '.github/dependabot.yml')) -split '(?m)^  - (?=package-ecosystem: )' | Select-Object -Skip 1)
    $devDockerEntry = @($dependabotEntries | Where-Object { $_.StartsWith("package-ecosystem: docker`n    directory: /.devcontainer`n") })
    $devFeatureEntry = @($dependabotEntries | Where-Object { $_.StartsWith("package-ecosystem: devcontainers`n    directory: /`n") })
    Check "${name}: Dependabot moves the dev container's image, ignoring its major updates, and its Features" ($devDockerEntry.Count -eq 1 -and $devDockerEntry[0].Contains('update-types: ["version-update:semver-major"]') -and $devFeatureEntry.Count -eq 1) "docker: $($devDockerEntry.Count), devcontainers: $($devFeatureEntry.Count)"
    Check "${name}: README.md's Development section and CONTRIBUTING.md's prerequisites point to the dev container" ($readmeText.Contains("## Development`n`nThe quickest way to start is the dev container: ") -and $readmeText.Contains('[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json)') -and $contributingText.Contains('A GitHub Codespace or a dev container has ') -and $contributingText.Contains('[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json) installs them'))
    if ($name -eq 'python') {
        # The rendered setup's Test-HashFiles, dot-sourced from its syntax tree, in a fixture folder of its own.
        $devScript = Join-Path $dest '.template/Initialize-DevContainer.ps1'
        $hashFixture = Join-Path $Work 'devcontainer-hashfiles'
        foreach ($file in 'root.txt', 'src/deep/app.py', 'node_modules/pkg/index.js', '.git/hooks/hook.ps1') {
            New-Item -ItemType Directory -Force (Split-Path -Parent (Join-Path $hashFixture $file)) | Out-Null
            [IO.File]::WriteAllText((Join-Path $hashFixture $file), "x`n")
        }
        $hashCases = [ordered]@{
            "'root.txt'"              = $true
            "'*.txt'"                 = $true
            "'**/*.py'"               = $true
            "'**/*.js'"               = $false
            "'**/*.ps1'"              = $false
            "'app.py'"                = $false
            "'missing.json', '*.sln'" = $false
        }
        $hashGot = & {
            $hashAst = [Management.Automation.Language.Parser]::ParseFile($devScript, [ref]$null, [ref]$null)
            $hashFn = $hashAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-HashFiles' }, $true)
            . ([scriptblock]::Create($hashFn.Extent.Text))
            Push-Location -LiteralPath $hashFixture
            try { foreach ($patterns in $hashCases.Keys) { [pscustomobject]@{ Patterns = $patterns; Got = (& ([scriptblock]::Create("Test-HashFiles $patterns"))) } } }
            finally { Pop-Location }
        }
        $hashWrong = @($hashGot | Where-Object { $_.Got -ne $hashCases[$_.Patterns] } | ForEach-Object { "$($_.Patterns)=$($_.Got)" })
        Check "${name}: the setup's Test-HashFiles matches a root file and wildcard and a nested file under **/, and nothing only under node_modules or .git, nested for a root pattern, or missing" ($hashGot.Count -eq $hashCases.Count -and -not $hashWrong) ($hashWrong -join ', ')
        # The rendered setup, run in a child pwsh, with a stand-in python first on PATH that logs its arguments and exits with STUB_EXIT.
        $runFixture = Join-Path $Work 'devcontainer-run'
        $stubFolder = Join-Path $runFixture 'stub'
        New-Item -ItemType Directory -Force (Join-Path $runFixture 'project/.template'), $stubFolder | Out-Null
        Copy-Item -LiteralPath $devScript -Destination (Join-Path $runFixture 'project/.template/Initialize-DevContainer.ps1')
        if ($IsWindows) { [IO.File]::WriteAllText((Join-Path $stubFolder 'python.cmd'), "@echo %*>>`"%STUB_LOG%`"`r`n@exit /b %STUB_EXIT%`r`n") }
        else { [IO.File]::WriteAllText((Join-Path $stubFolder 'python'), "#!/bin/sh`necho `"`$*`" >> `"`$STUB_LOG`"`nexit `"`$STUB_EXIT`"`n"); chmod +x (Join-Path $stubFolder 'python') }
        $runCases = @(
            @{ Name = 'without a .py file, it runs no step and exits 0'; Files = @(); Exit = '0'; WantLog = @(); WantCode = 0 }
            @{ Name = 'with app.py and requirements.txt, it runs both pip lines and exits 0'; Files = @('app.py', 'requirements.txt'); Exit = '0'; WantLog = @('-m pip install --upgrade pip pytest pytest-cov', '-m pip install -r requirements.txt'); WantCode = 0 }
            @{ Name = 'when a step fails, it stops there and exits non-zero'; Files = @('app.py', 'requirements.txt'); Exit = '3'; WantLog = @('-m pip install --upgrade pip pytest pytest-cov'); WantCode = -1 }
        )
        foreach ($runCase in $runCases) {
            $runProject = Join-Path $runFixture 'project'
            Get-ChildItem -LiteralPath $runProject -File | Remove-Item -Force
            foreach ($file in $runCase.Files) { [IO.File]::WriteAllText((Join-Path $runProject $file), "x`n") }
            $stubLog = Join-Path $runFixture 'python.log'
            if (Test-Path -LiteralPath $stubLog) { Remove-Item -LiteralPath $stubLog -Force }
            $savedEnv = @{ PATH = $env:PATH; STUB_LOG = $env:STUB_LOG; STUB_EXIT = $env:STUB_EXIT }
            try {
                $env:PATH = "$stubFolder$([IO.Path]::PathSeparator)$env:PATH"; $env:STUB_LOG = $stubLog; $env:STUB_EXIT = $runCase.Exit
                $runOutput = & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -File (Join-Path $runProject '.template/Initialize-DevContainer.ps1') 2>&1 | Out-String
                $runCode = $LASTEXITCODE
            }
            finally { foreach ($key in $savedEnv.Keys) { [Environment]::SetEnvironmentVariable($key, $savedEnv[$key]) } }
            $runLog = @(if (Test-Path -LiteralPath $stubLog) { Get-Content -LiteralPath $stubLog | ForEach-Object { $_.Trim() } })
            $codeOk = if ($runCase.WantCode -eq 0) { $runCode -eq 0 } else { $runCode -ne 0 }
            Check "${name}: the setup script, run, $($runCase.Name)" ($codeOk -and ($runLog -join '|') -eq ($runCase.WantLog -join '|')) "exit=$runCode log=[$($runLog -join '|')] $runOutput"
        }
        # Run from a prompt in another folder, on the last case's fixture, the setup gives that folder back.
        $savedEnv = @{ PATH = $env:PATH; STUB_LOG = $env:STUB_LOG; STUB_EXIT = $env:STUB_EXIT; SETUP_SCRIPT = $env:SETUP_SCRIPT }
        try {
            $env:PATH = "$stubFolder$([IO.Path]::PathSeparator)$env:PATH"; $env:STUB_LOG = $stubLog; $env:SETUP_SCRIPT = Join-Path $runProject '.template/Initialize-DevContainer.ps1'
            $promptRuns = @(foreach ($stubExit in '0', '3') {
                    $env:STUB_EXIT = $stubExit
                    & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -WorkingDirectory $stubFolder -Command '$start = (Get-Location).ProviderPath; $end = try { & $env:SETUP_SCRIPT *> $null; "ran" } catch { "threw" }; "$end, back: $((Get-Location).ProviderPath -ceq $start)"'
                })
        }
        finally { foreach ($key in $savedEnv.Keys) { [Environment]::SetEnvironmentVariable($key, $savedEnv[$key]) } }
        Check "${name}: the setup script, run from a prompt in another folder, gives that folder back, also when a step fails" (($promptRuns -join '|') -ceq 'ran, back: True|threw, back: True') ($promptRuns -join '|')
    }
    if (Test-Path -LiteralPath $copilotSetup) {
        $driftOutput = node "$repoRoot/tests/node/check-devcontainer.mjs" $dest 2>&1 | Out-String
        Check "${name}: tests/node/check-devcontainer.mjs finds every step of copilot-setup-steps.yml mirrored in the dev container" ($LASTEXITCODE -eq 0) $driftOutput.Trim()
    }
    # The code review caller: only for a project that asked for it.
    $reviewCaller = Join-Path $dest '.github\workflows\code-review.yml'
    $wantsReview = $case.Data.code_review -eq 'true'
    Check "${name}: the code review caller is there only when asked for" ((Test-Path -LiteralPath $reviewCaller) -eq $wantsReview) "exists=$(Test-Path -LiteralPath $reviewCaller) wanted=$wantsReview"
    Check "${name}: AGENTS.md opens every pull request as a draft exactly when the project runs NCode Review" ((Select-String -LiteralPath (Join-Path $dest 'AGENTS.md') -Pattern '^- draft: yes$' -Quiet) -eq $wantsReview)
    Check "${name}: CONTRIBUTING.md says to comment /review after a push exactly when the project runs NCode Review" ((Get-Content -LiteralPath (Join-Path $dest 'CONTRIBUTING.md') -Raw).Contains('comments `/review` after one') -eq $wantsReview)
    if ($wantsReview) {
        $caller = Get-Content -LiteralPath $reviewCaller -Raw
        $uses = [regex]::Matches($caller, '(?m)^\s+uses: NCodeGroup/code-review@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
        Check "${name}: the code review caller pins one release's full commit SHA in both jobs, with its tag in a comment" ($uses.Count -eq 2 -and $uses[0].Groups[1].Value -match '^[0-9a-f]{40}$' -and $uses[0].Groups[2].Value -match '^# v\d+\.\d+\.\d+$' -and $uses[1].Value.Trim() -eq $uses[0].Value.Trim()) ($uses | ForEach-Object Value)
        Check "${name}: the code review caller runs from the default branch, the review in its environment, with no permissions by default" ($caller.Contains('pull_request_target:') -and [regex]::Matches($caller, 'environment: code-review').Count -eq 1 -and $caller -match '(?m)^permissions: \{\}?$' -and -not $caller.Contains('pull_request:')) $caller
        # The review job, then the outcomes job, which records what became of each finding when a pull request closes.
        $outcomesAt = $caller.IndexOf("`n  outcomes:")
        $reviewJob = if ($outcomesAt -ge 0) { $caller.Substring(0, $outcomesAt) } else { $caller }
        $outcomesJob = if ($outcomesAt -ge 0) { $caller.Substring($outcomesAt) } else { '' }
        Check "${name}: the code review caller's review job leaves a closed pull request alone, a plain /review on one included, and cancels a superseded review" ($caller -match '(?m)^\s+types: \[[^\]\r\n]*\bclosed\b[^\]\r\n]*\]\r?$' -and $reviewJob.Contains("(github.event_name == 'pull_request_target' && github.event.action != 'closed' &&") -and $reviewJob -match "\(github\.event\.issue\.state == 'open' \|\| startsWith\(github\.event\.comment\.body, '/review explain'\) \|\|\s+startsWith\(github\.event\.comment\.body, '/review teach'\)\) &&" -and $reviewJob -match '(?m)^      cancel-in-progress: true\r?$' -and $reviewJob.Contains('id-token: write') -and $reviewJob.Contains('issues: read')) $reviewJob
        Check "${name}: the code review caller reviews a pull request Dependabot opened from the repository when it opens and after each push Dependabot makes, and no other bot's" ($caller -match '(?m)^    types: \[opened, reopened, ready_for_review, synchronize, closed\]\r?$' -and $reviewJob.Contains("!contains(github.event.pull_request.labels.*.name, 'skip-review') &&") -and $reviewJob.Contains("((github.event.action != 'synchronize' && github.event.sender.type != 'Bot') ||") -and $reviewJob.Contains("(github.event.pull_request.user.login == 'dependabot[bot]' && github.event.sender.login == 'dependabot[bot]'))) ||")) $reviewJob
        Check "${name}: the code review caller reviews a fork's pull request once it isn't a draft and records its outcomes, passing review-forks: true to both NCode Review steps of v1.7.0 or later" ($reviewJob.Contains('(github.event.pull_request.head.repo.full_name == github.repository || !github.event.pull_request.draft) &&') -and [regex]::Matches($reviewJob, '(?m)^          review-forks: true\r?$').Count -eq 1 -and [regex]::Matches($outcomesJob, '(?m)^          review-forks: true\r?$').Count -eq 1 -and @($uses | Where-Object { $_.Groups[2].Value -cmatch '^# v([0-9]+)\.([0-9]+)\.[0-9]+\z' -and ([int]$Matches[1] -gt 1 -or ([int]$Matches[1] -eq 1 -and [int]$Matches[2] -ge 7)) }).Count -eq 2) $caller
        $v112Group = '      group: code-review-${{ github.event_name == ''issue_comment'' && !(github.event.comment.body == ''/review'' || startsWith(github.event.comment.body, format(''/review{0}'', fromJSON(''"\n"''))) || startsWith(github.event.comment.body, format(''/review{0}'', fromJSON(''"\r\n"'')))) && format(''command-{0}'', github.event.comment.id) || github.event.pull_request.number || github.event.issue.number }}'
        Check "${name}: the code review caller's review job puts only a comment whose first line is exactly /review in the pull request's concurrency group" ($reviewJob.Contains($v112Group)) $reviewJob
        Check "${name}: the code review caller passes approve: true in the review job alone" ([regex]::Matches($reviewJob, '(?m)^\s+approve: true\r?$').Count -eq 1 -and -not $outcomesJob.Contains('approve:')) $caller
        Check "${name}: the code review caller passes the approver's key from the environment in the review job alone" ($reviewJob.Contains('approver-private-key: ${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}') -and -not $outcomesJob.Contains('approver')) $caller
        Check "${name}: the code review caller's outcomes job runs on every closed pull request, a fork's too, outside the environment, reading contents and pull requests, with only the app key and review-forks and without cancelling a review" ($outcomesJob -match "(?m)^      github\.event_name == 'pull_request_target' && github\.event\.action == 'closed'\r?\n    runs-on: " -and -not $outcomesJob.Contains('head.repo.full_name') -and $outcomesJob -match '(?m)^      group: code-review-\$\{\{ github\.event\.pull_request\.number \}\}\r?\n      cancel-in-progress: false\r?$' -and $outcomesJob -match '(?m)^    permissions:\r?\n      contents: read\r?\n      pull-requests: read\r?\n    steps:\r?$' -and $outcomesJob -notmatch '(?m)^\s+environment:' -and $outcomesJob -notmatch '(?m)^\s+id-token:' -and -not $outcomesJob.Contains('actions/checkout') -and $outcomesJob.Contains('app-private-key: ${{ secrets.NCODE_REVIEW_APP_PRIVATE_KEY }}') -and -not $outcomesJob.Contains('bedrock-api-key')) $outcomesJob
        $checkouts = [regex]::Matches($caller, '(?m)^\s+uses: actions/checkout@').Count
        Check "${name}: the code review caller checks out only the default branch, without persisted credentials, and never the pull request's head" ($checkouts -eq 1 -and [regex]::Matches($caller, '(?m)^\s+persist-credentials: false\r?$').Count -eq 1 -and -not $caller.Contains('refs/pull/') -and -not $caller.Contains('head.sha')) $caller
        $answers = Get-Content -LiteralPath (Join-Path $dest '.copier-answers.yml') -Raw
        Check "${name}: the answer is recorded" ($answers -match '(?m)^code_review: true?$') $answers
    }
    # actionlint's if-cond rule fails a condition that is a constant, such as if: false, so no workflow has one.
    $constantIf = @(foreach ($workflowFile in Get-ChildItem -LiteralPath (Join-Path $dest '.github/workflows') -File -Filter '*.yml') { Get-ConstantCondition $workflowFile.FullName })
    Check "${name}: no workflow has a condition that is a constant, which actionlint fails" (-not $constantIf) ($constantIf -join '; ')
    # The check that loads the NCode Review release a pull request pins: the runner loads the action of a step that never
    # runs too.
    $pinPath = Join-Path $dest '.github\workflows\code-review-pin.yml'
    Check "${name}: code-review-pin.yml is there exactly when the project runs NCode Review" ((Test-Path -LiteralPath $pinPath) -eq $wantsReview) "exists=$(Test-Path -LiteralPath $pinPath) wanted=$wantsReview"
    if ($wantsReview) {
        $pinText = (Get-Content -LiteralPath $pinPath -Raw) -replace "`r", ''
        $pinUses = [regex]::Matches($pinText, '(?m)^\s+(?:- )?uses: (.+)$')
        $callerPin = [regex]::Match((Get-Content -LiteralPath $reviewCaller -Raw), '(?m)^\s+uses: (NCodeGroup/code-review@[^\r\n]+)').Groups[1].Value
        Check "${name}: code-review-pin.yml's one job, Code review pin, names the action at code-review.yml's pin in a step that never runs, on pull_request and merge_group, with no permissions and no secret" ($pinUses.Count -eq 1 -and $callerPin -and $pinUses[0].Groups[1].Value -ceq $callerPin -and $pinText.Contains("        if: github.event_name == 'never'`n        uses: NCodeGroup/code-review@") -and $pinText -match '(?m)^    name: Code review pin$' -and [regex]::Matches($pinText, '(?m)^    runs-on: ').Count -eq 1 -and $pinText -match '(?m)^  pull_request:$' -and $pinText -match '(?m)^  merge_group:$' -and $pinText -match '(?m)^permissions: \{\}$' -and -not $pinText.Contains('secrets.')) $pinText
    }
    $ci = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\ci.yml') -Raw
    Check "${name}: CI sets up Node.js from .node-version exactly when the project uses Node.js" ($ci.Contains('node-version-file: .node-version') -eq $usesNode -and ([regex]::Matches($ci, 'uses: actions/setup-node@').Count -eq [int]$usesNode)) $ci
    Check "${name}: CI runs no commit attribution check, and not on an edit" (-not $ci.Contains('Test-CommitAttribution') -and -not $ci.Contains('commit-attribution:') -and $ci.Contains('merge_group:') -and $ci.Contains('types: [opened, synchronize, reopened]')) $ci
    $wantsReproducible = $case.Stack -eq 'dotnet' -and [bool]$case.Data.nuget_package
    Check "${name}: CI builds a library's packages twice and compares them, and no other project's" ($ci.Contains('reproducible-build:') -eq $wantsReproducible -and (-not $wantsReproducible -or $ci.Contains('./.template/Test-ReproducibleBuild.ps1'))) $ci
    Check "${name}: CI checks a library's README layout only through build/dod.ps1's README stage, with no step of its own" (-not $ci.Contains('Test-Readme') -and (-not $wantsReproducible -or $ci.Contains('build/dod.ps1'))) $ci
    $checkouts = [regex]::Matches($ci, '(?m)^\s+- uses: actions/checkout@').Count
    Check "${name}: CI checkouts set persist-credentials false" ($checkouts -gt 0 -and [regex]::Matches($ci, '(?m)^\s+persist-credentials: false\r?$').Count -eq $checkouts) $ci
    $dependabot = Get-Content -LiteralPath (Join-Path $dest '.github\dependabot.yml') -Raw
    # One pull request per ecosystem: a filter on the update type would give each major update a pull request of its own. The
    # update-types lines are the major ignores of the dev container's image and the .NET SDK: a new major is a planned migration.
    $majorIgnores = [regex]::Matches($dependabot, '(?m)^    ignore:\r?\n      - dependency-name: "\*"\r?\n        update-types: \["version-update:semver-major"\]\r?$').Count
    Check "${name}: Dependabot groups every update of an ecosystem, major ones included, and ignores only the majors of the dev container's image and the .NET SDK" ([regex]::Matches($dependabot, 'update-types').Count -eq $majorIgnores -and $majorIgnores -eq 1 + [int]($case.Stack -eq 'dotnet') -and $dependabot.Contains('patterns: ["*"]')) $dependabot
    # A version published minutes ago waits out the cooldown before it reaches the project.
    $ecosystems = [regex]::Matches($dependabot, '(?m)^  - package-ecosystem: ').Count
    Check "${name}: every Dependabot entry has a cooldown" ($ecosystems -gt 0 -and [regex]::Matches($dependabot, '(?m)^    cooldown:\r?\n      default-days: 3\r?$').Count -eq $ecosystems) $dependabot
    # The commit-msg hook never sees a bot's commit, so the entries set the format ADR-0978 asks of titles and subjects.
    Check "${name}: every Dependabot entry starts its titles and commit subjects with chore and the scope Dependabot gives" ([regex]::Matches($dependabot, '(?m)^    commit-message:\r?\n      prefix: chore\r?\n      include: scope\r?$').Count -eq $ecosystems) $dependabot
    $actionsDirectories = if ($case.Stack -eq 'dotnet') { '    directories: \["/", "/\.github/actions/\*"\]' } else { '    directory: /' }
    Check "${name}: Dependabot moves the actions of the workflows and, for .NET, of the composite actions under .github/actions" ($dependabot -match "(?m)^  - package-ecosystem: github-actions\r?\n(?:    #.*\r?\n)*$actionsDirectories\r?$") $dependabot
    Check "${name}: CI cancels a superseded run, but never a default-branch commit's or a merge queue entry's, whose group holds the commit SHA" ($ci.Contains('  group: ci-${{ github.ref }}-${{ (github.ref == format(''refs/heads/{0}'', github.event.repository.default_branch) || github.event_name == ''merge_group'') && github.sha || ''latest'' }}') -and $ci.Contains('  cancel-in-progress: ${{ github.ref != format(''refs/heads/{0}'', github.event.repository.default_branch) && github.event_name != ''merge_group'' }}')) $ci
    Check "${name}: every CI job has a timeout, 30 minutes for the build" ([regex]::Matches($ci, '(?m)^    runs-on: ').Count -eq [regex]::Matches($ci, '(?m)^    timeout-minutes: \d+\r?$').Count -and $ci -match '(?m)^  build-and-test:\r?\n    runs-on: ubuntu-latest\r?\n    timeout-minutes: 30\r?$') $ci
    $ciUses = [regex]::Matches($ci, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: CI pins each action to a full commit SHA, with its tag in a comment" ($ciUses.Count -gt 0 -and -not ($ciUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' })) $ci
    Check "${name}: CI's Markdown checks job runs .template/check-markdown.mjs in 5 minutes" ($ci -match '(?m)^  markdown:\r?\n    name: Markdown checks\r?\n    runs-on: ubuntu-latest\r?\n    timeout-minutes: 5\r?$' -and $ci.Contains('        run: node .template/check-markdown.mjs')) $ci
    # Security updates arrive as one pull request per ecosystem too.
    $grouped = [regex]::Matches($dependabot, '(?m)^    groups:\r?$').Count
    $securityGroups = [regex]::Matches($dependabot, '(?m)^      [\w-]+-security:\r?\n        applies-to: security-updates\r?\n        patterns: \["\*"\]\r?$').Count
    Check "${name}: Dependabot gives security updates a group of their own in every grouped ecosystem" ($grouped -gt 0 -and $securityGroups -eq $grouped) $dependabot
    # Dependabot puts an update in the first group that matches it: NCode Review's group has to come before the
    # catch-all one, so its bump arrives alone, as code-review-auto-merge.yml needs.
    Check "${name}: Dependabot gives the NCode Review action a group of its own, ahead of the catch-all actions group" ($dependabot -match '(?m)^  - package-ecosystem: github-actions\r?\n(?:    .*\r?\n)*?    groups:\r?\n(?:      #.*\r?\n)*      ncode-review:\r?\n        patterns: \["NCodeGroup/code-review"\]\r?\n      github-actions:\r?\n        patterns: \["\*"\]\r?$' -and [regex]::Matches($dependabot, 'NCodeGroup/code-review"').Count -eq 1) $dependabot
    if ($case.Stack -eq 'python') {
        Check "${name}: a failed pip install fails the CI step" ($ci.Contains('$PSNativeCommandUseErrorActionPreference = $true') -and $ci.IndexOf('$PSNativeCommandUseErrorActionPreference') -lt $ci.IndexOf('python -m pip install')) $ci
    }
    $notice = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\template-update.yml') -Raw
    $uses = [regex]::Matches($notice, '(?m)^\s+- uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the template update workflow runs weekly and by hand, with only contents: read and issues: write, and runs .template/Get-TemplateUpdate.ps1" ($notice.Contains("- cron: '0 7 * * 1'") -and $notice.Contains('workflow_dispatch:') -and $notice -match '(?m)^permissions:\r?\n  contents: read\r?\n\r?\n' -and $notice -match '(?m)^    permissions:\r?\n      contents: read\r?\n      issues: write\r?\n' -and $notice.Contains('GH_TOKEN: ${{ github.token }}') -and $notice.Contains('run: ./.template/Get-TemplateUpdate.ps1')) $notice
    Check "${name}: the template update workflow pins each action to a full commit SHA, with its tag in a comment, and persists no credentials" ($uses.Count -gt 0 -and -not ($uses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and [regex]::Matches($notice, '(?m)^\s+persist-credentials: false\r?$').Count -eq $uses.Count) $notice
    $gate = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\merge-gate.yml') -Raw
    $gateUses = [regex]::Matches($gate, '(?m)^\s+- uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the merge gate workflow runs weekly, on a push to the default branch that changes the workflows, AGENTS.md or the answers, and by hand, with only contents: read and issues: write, and runs .template/Test-MergeGate.ps1 -KeepIssue" ($gate.Contains("- cron: '23 6 * * 2'") -and $gate -match '(?m)^    branches: \[(main|master)\]\r?$' -and $gate.Contains("- '.github/workflows/**'") -and $gate.Contains("- 'AGENTS.md'") -and $gate.Contains("- '.copier-answers.yml'") -and $gate.Contains('workflow_dispatch:') -and $gate -match '(?m)^permissions:\r?\n  contents: read\r?\n\r?\n' -and $gate -match '(?m)^    permissions:\r?\n      contents: read\r?\n      issues: write\r?\n' -and $gate.Contains('GH_TOKEN: ${{ github.token }}') -and $gate.Contains('run: ./.template/Test-MergeGate.ps1 -KeepIssue')) $gate
    Check "${name}: the merge gate workflow pins each action to a full commit SHA, with its tag in a comment, and persists no credentials" ($gateUses.Count -gt 0 -and -not ($gateUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and [regex]::Matches($gate, '(?m)^\s+persist-credentials: false\r?$').Count -eq $gateUses.Count) $gate
    $releaseWorkflow = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\tag-release.yml') -Raw
    $uses = [regex]::Matches($releaseWorkflow, '(?m)^\s+- uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the release workflow pins each action to a full commit SHA, with its tag in a comment" ($uses.Count -gt 0 -and -not ($uses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' })) $releaseWorkflow
    Check "${name}: the release workflow runs CI again before it tags, and CI can be called" ($releaseWorkflow -match '(?m)^    uses: \./\.github/workflows/ci\.yml\r?$' -and $releaseWorkflow -match '(?m)^    needs: \[policy, test\]\r?$' -and $ci.Contains('workflow_call:')) $releaseWorkflow
    Check "${name}: the release workflow signs a public repository's tag with a pinned gitsign" ($releaseWorkflow.Contains('chainguard-dev/actions/setup-gitsign@d496b2ab65497cac13d77ccd5038b8aae7e8c43b # v1.8.2') -and $releaseWorkflow.Contains("if: needs.policy.outputs.public == 'true'") -and $releaseWorkflow.Contains('id-token: write') -and $releaseWorkflow.Contains("-Sign:(`$env:SIGN -eq 'true')")) $releaseWorkflow
    Check "${name}: the release workflow runs every hour exactly when AGENTS.md's release line tags releases" ($releaseWorkflow.Contains("- cron: '17 * * * *'") -eq ($releasePolicy -ne 'none')) $releaseWorkflow
    $hourlyComments = [regex]::Matches($releaseWorkflow, '(?m)^[ \t]*#[^\r\n]*\b(?:hourly|every hour)\b').Count
    Check "${name}: the release workflow's comments name its hourly run exactly when AGENTS.md's release line tags releases, and then say the template renders the trigger only there (#756)" ((($hourlyComments -gt 0) -eq ($releasePolicy -ne 'none')) -and ($releasePolicy -eq 'none' -or $releaseWorkflow -match "(?m)^  # The template renders this trigger only where AGENTS\.md's Landing section tags releases \(the template's ADR-0016\)\.\r?\n  schedule:")) $releaseWorkflow
    Check "${name}: the release workflow tags only the commit its run tests: a run that no push started requires -Find's commit to be its own, and no checkout names another" ($releaseWorkflow.Contains('./.template/Publish-Release.ps1 -Find -RequireCommit -Commit $env:GITHUB_SHA') -and $releaseWorkflow -notmatch '(?m)^\s+ref:') $releaseWorkflow
    # The Scorecard workflow: every GitHub project gets it.
    $scorecard = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\scorecard.yml') -Raw
    $uses = [regex]::Matches($scorecard, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the Scorecard workflow pins each action to a full commit SHA with its tag in a comment, publishes its results with the OIDC and code scanning permissions, and reads contents by default" ($uses.Count -gt 0 -and -not ($uses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and $scorecard.Contains('ossf/scorecard-action@') -and $scorecard.Contains('publish_results: true') -and $scorecard.Contains('id-token: write') -and $scorecard.Contains('security-events: write') -and $scorecard -match '(?m)^permissions:\r?\n  contents: read\r?$') $scorecard
    Check "${name}: the Scorecard workflow runs only in a public repository" ($scorecard -match '(?m)^    if: needs\.visibility\.outputs\.public == ''true''\r?$' -and $scorecard.Contains('gh api "repos/$env:GITHUB_REPOSITORY" --jq .private')) $scorecard
    # The CodeQL workflow: every GitHub project gets it, and it runs on every pull request, a fork's too.
    $codeqlWorkflow = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\codeql.yml') -Raw
    $uses = [regex]::Matches($codeqlWorkflow, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the CodeQL workflow pins each action to a full commit SHA with its tag in a comment, and every checkout persists no credentials" ($uses.Count -gt 0 -and -not ($uses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }) -and [regex]::Matches($codeqlWorkflow, '(?m)^\s+(?:- )?uses: actions/checkout@').Count -gt 0 -and [regex]::Matches($codeqlWorkflow, '(?m)^\s+(?:- )?uses: actions/checkout@').Count -eq [regex]::Matches($codeqlWorkflow, '(?m)^\s+persist-credentials: false\r?$').Count) $codeqlWorkflow
    Check "${name}: the CodeQL workflow reads contents by default and writes security events in its analyze job only" ($codeqlWorkflow -match '(?m)^permissions:\r?\n  contents: read\r?$' -and [regex]::Matches($codeqlWorkflow, 'security-events: write').Count -eq 1) $codeqlWorkflow
    Check "${name}: the CodeQL workflow's Analyze jobs run only in a public repository" ($codeqlWorkflow -match '(?m)^    if: needs\.languages\.outputs\.public == ''true''\r?$' -and $codeqlWorkflow.Contains('gh api "repos/$env:GITHUB_REPOSITORY" --jq .private')) $codeqlWorkflow
    Check "${name}: the CodeQL workflow runs on pull requests and in the merge queue, picks its languages in a CodeQL languages job, and analyzes each with the extended queries and no build" ($codeqlWorkflow.Contains('pull_request:') -and $codeqlWorkflow.Contains('merge_group:') -and $codeqlWorkflow.Contains('queries: security-extended') -and $codeqlWorkflow.Contains('build-mode: none') -and $codeqlWorkflow.Contains('name: CodeQL languages') -and $codeqlWorkflow.Contains('language: ${{ fromJSON(needs.languages.outputs.languages) }}')) $codeqlWorkflow
    Check "${name}: the CodeQL workflow skips its jobs in the merge queue, where the code-scanning rule doesn't apply and the push run analyzes the merge commit, and says why" ($codeqlWorkflow -match '(?m)^  merge_group:\r?\n    types: \[checks_requested\]\r?$' -and $codeqlWorkflow -match '(?m)^    name: CodeQL languages\r?\n(?:    #[^\r\n]*\r?\n)*    if: github\.event_name != ''merge_group''\r?$' -and $codeqlWorkflow -match '(?m)^    needs: languages\r?$' -and $codeqlWorkflow -notmatch 'always\(\)|cancelled\(\)' -and $codeqlWorkflow.Contains("the template's ADR-0084") -and -not $codeqlWorkflow.Contains('The code-scanning rule waits for CodeQL in a merge queue too')) $codeqlWorkflow
    $ciConcurrency = [regex]::Match($ci, '(?m)^concurrency:\r?\n  group: ci-[^\r\n]+\r?\n  cancel-in-progress: [^\r\n]+').Value
    $codeqlConcurrency = [regex]::Match($codeqlWorkflow, '(?m)^concurrency:\r?\n  group: codeql-[^\r\n]+\r?\n  cancel-in-progress: [^\r\n]+').Value
    Check "${name}: the CodeQL workflow has ci.yml's concurrency groups, named codeql-" ([bool]$ciConcurrency -and $codeqlConcurrency -eq $ciConcurrency.Replace('group: ci-', 'group: codeql-')) "ci=[$ciConcurrency] codeql=[$codeqlConcurrency]"
    $installAt = $codeqlWorkflow.IndexOf('uses: ./.github/actions/install-dotnet')
    Check "${name}: the CodeQL workflow installs .NET with the install-dotnet action for C# only, where the project has the action, after the checkout and before CodeQL starts" ([regex]::Matches($codeqlWorkflow, 'uses: \./\.github/actions/install-dotnet').Count -eq 1 -and $codeqlWorkflow.Contains("if: matrix.language == 'csharp' && hashFiles('.github/actions/install-dotnet/action.yml') != ''") -and $installAt -gt $codeqlWorkflow.LastIndexOf('uses: actions/checkout@') -and $installAt -lt $codeqlWorkflow.IndexOf('uses: github/codeql-action/init@')) $codeqlWorkflow
    # The detect step that picks the languages, run once: every GitHub render has the same file.
    if (-not $codeqlDetectRan) {
        $codeqlDetectRan = $true
        $detect = Get-StepScript $codeqlWorkflow 'detect'
        $detectCases = [ordered]@{
            'a tracked C# file and a Python file' = @{ Files = @('src/a.cs', 'tools/b.py', 'README.md'); Expected = 'languages=["actions","csharp","python"]' }
            'no source file' = @{ Files = @('README.md'); Expected = 'languages=["actions"]' }
            'all-languages' = @{ Files = @('src/a.cs', 'src/B.java', 'lib/c.rb', 'lib/d.rs', 'web/e.ts', 'native/f.cpp', 'tools/g.py', 'README.md'); Expected = 'languages=["actions","c-cpp","csharp","java-kotlin","javascript-typescript","python","ruby","rust"]' }
            'needs-a-build' = @{ Files = @('main.go', 'App.swift', 'Main.kt', 'README.md'); Expected = 'languages=["actions"]' }
            'scripts only in dot-folders' = @{ Files = @('.template/check-markdown.mjs', '.github/scripts/b.js', 'README.md'); Expected = 'languages=["actions"]' }
            'a dot-file script outside dot-folders' = @{ Files = @('.template/check-markdown.mjs', 'src/.eslintrc.js', 'README.md'); Expected = 'languages=["actions","javascript-typescript"]' }
        }
        $detectNumber = 0
        foreach ($scenario in $detectCases.Keys) {
            $detectNumber++
            $detectRepo = Join-Path $Work "codeql-detect-$detectNumber"
            New-Item -ItemType Directory -Force $detectRepo | Out-Null
            Push-Location -LiteralPath $detectRepo
            try {
                git init -q
                if ($LASTEXITCODE) { throw 'git init failed.' }
                foreach ($file in $detectCases[$scenario].Files) {
                    $filePath = Join-Path $detectRepo $file
                    New-Item -ItemType Directory -Force (Split-Path -Parent $filePath) | Out-Null
                    Set-Content -LiteralPath $filePath -Value 'x'
                }
                git add -A
                if ($LASTEXITCODE) { throw 'git add failed.' }
                # The step runs in a child process, so a stray exit in it can't end this suite.
                $detectScript = Join-Path $Work "codeql-detect-$detectNumber.ps1"
                Set-Content -LiteralPath $detectScript -Value $detect
                $detectOutput = Join-Path $detectRepo 'github-output.txt'
                $savedGitHubOutput = $env:GITHUB_OUTPUT
                $env:GITHUB_OUTPUT = $detectOutput
                $detectError = ''
                try {
                    $detectLog = & pwsh -NoProfile -File $detectScript 2>&1 | Out-String
                    if ($LASTEXITCODE) { $detectError = "exit=$LASTEXITCODE $detectLog" }
                }
                catch { $detectError = "$_" }
                finally {
                    if ($null -eq $savedGitHubOutput) { Remove-Item Env:GITHUB_OUTPUT -ErrorAction SilentlyContinue } else { $env:GITHUB_OUTPUT = $savedGitHubOutput }
                }
                $detected = if (Test-Path -LiteralPath $detectOutput) { (Get-Content -LiteralPath $detectOutput -Raw).Trim() } else { '' }
                Remove-Item -LiteralPath $detectOutput -Force -ErrorAction SilentlyContinue
            }
            finally { Pop-Location }
            Check "${name}: the CodeQL workflow's detect step picks the languages for $scenario" ($detect -and -not $detectError -and $detected -eq $detectCases[$scenario].Expected) "output=$detected error=$detectError"
        }
    }
    # The dependency review workflow: every GitHub project gets it, and its one job is the merge gate's required check.
    # Its if: conditions are checked as text on purpose: the suite can't evaluate GitHub's expressions, and the workflow's header says when each step runs.
    $dependencyWorkflow = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\dependency-review.yml') -Raw
    $uses = [regex]::Matches($dependencyWorkflow, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the dependency review workflow runs on pull requests and in the merge queue in one Dependency review job that reads only contents, reviews a public repository's pull request failing on a moderate vulnerability, passes a merge group and a private repository with its reason, and pins its one action to a full commit SHA with its tag in a comment" ($dependencyWorkflow -match '(?m)^  pull_request:\r?$' -and $dependencyWorkflow -match '(?m)^  merge_group:\r?\n    types: \[checks_requested\]\r?$' -and $dependencyWorkflow -notmatch '(?m)^\s+(paths|paths-ignore|branches|branches-ignore):' -and -not $dependencyWorkflow.Contains('pull_request_target') -and $dependencyWorkflow -match '(?m)^permissions:\r?\n  contents: read\r?$' -and $dependencyWorkflow -notmatch '(?m)^\s+[a-z-]+: write\r?$' -and [regex]::Matches($dependencyWorkflow, '(?m)^    name: ').Count -eq 1 -and $dependencyWorkflow -match '(?m)^    name: Dependency review\r?$' -and $dependencyWorkflow.Contains('fail-on-severity: moderate') -and $dependencyWorkflow.Contains("if: github.event_name == 'merge_group'") -and $dependencyWorkflow.Contains("steps.visibility.outputs.public != 'true'") -and $dependencyWorkflow.Contains("steps.visibility.outputs.public == 'true'") -and $uses.Count -eq 1 -and $uses[0].Groups[1].Value -eq 'actions/dependency-review-action' -and $uses[0].Groups[2].Value -match '^[0-9a-f]{40}$' -and $uses[0].Groups[3].Value -match '^# v\d+\.\d+\.\d+$') $dependencyWorkflow
    # The container image and Helm chart workflows: rendered only where the answers name a Dockerfile and a chart, and their jobs are required checks.
    $imageWanted = [bool]($case.Data -and $case.Data.container_dockerfile)
    $publishWanted = $imageWanted -and $releasePolicy -ne 'none'
    $chartWanted = [bool]($case.Data -and $case.Data.helm_chart)
    $chartPublishWanted = $chartWanted -and $releasePolicy -ne 'none'
    $imagePath = Join-Path $dest '.github\workflows\container-image.yml'
    $chartPath = Join-Path $dest '.github\workflows\helm-chart.yml'
    Check "${name}: container-image.yml exactly where container_dockerfile names a Dockerfile, and helm-chart.yml exactly where helm_chart names a chart" ((Test-Path -LiteralPath $imagePath) -eq $imageWanted -and (Test-Path -LiteralPath $chartPath) -eq $chartWanted)
    $deployAnswers = Get-Content -LiteralPath (Join-Path $dest '.copier-answers.yml') -Raw
    $answerMisses = @(foreach ($key in 'container_dockerfile', 'container_image', 'container_platforms', 'container_release_workflows', 'helm_chart', 'public_packages', 'e2e_check', 'required_checks', 'mutable_releases') {
        if ($case.Data -and $case.Data.$key) {
            if ($deployAnswers -notmatch ('(?m)^' + $key + ': ' + [regex]::Escape($case.Data.$key) + '\r?$')) { $key }
        }
        elseif ($deployAnswers -match ('(?m)^' + $key + ':')) { $key }
    })
    Check "${name}: .copier-answers.yml records container_dockerfile, container_image, container_platforms, container_release_workflows, helm_chart, public_packages, e2e_check, required_checks and mutable_releases only where they are set" (-not $answerMisses) ($answerMisses -join ', ')
    Check "${name}: SECURITY.md leaves out the immutable-releases paragraph where the mutable_releases answer is set" (-not ($case.Data -and $case.Data.mutable_releases) -or -not $securityText.Contains('Releases are immutable')) $securityText
    if ($imageWanted) {
        $imageText = Get-Content -LiteralPath $imagePath -Raw
        $imageUses = [regex]::Matches($imageText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
        $imagePinned = @($imageUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }).Count -eq 0
        $imageMatrix = @($case.Data.container_dockerfile -split ',' | ForEach-Object { "          - '$($_.Trim())'" }) -join "`n"
        $imagePlatforms = @(($(if ($case.Data.container_platforms) { $case.Data.container_platforms } else { 'linux/amd64' })) -split ',' | ForEach-Object { $_.Trim() })
        $imagePlatformList = @($imagePlatforms | ForEach-Object { "          - '$_'" }) -join "`n"
        $imageInclude = @($imagePlatforms | ForEach-Object { "          - platform: '$_'`n            runner: $(if ($_ -eq 'linux/arm64') { 'ubuntu-24.04-arm' } else { 'ubuntu-latest' })" }) -join "`n"
        Check "${name}: container-image.yml builds and scans each Dockerfile the answer names on each platform's native runner in a run of its own with a pinned Grype, and reports one Container image check that runs whatever their result and passes only when they all did, on pushes, pull requests, the merge queue and by hand, reading only contents, with each action pinned to a full commit SHA and its tag in a comment, and a checkout that keeps no token, reusing layers through the GitHub Actions cache written only on a push" ([regex]::Matches($imageText, '(?m)^    name: Container image\r?$').Count -eq 1 -and ($imageText -replace "`r", '').Contains("      fail-fast: false`n      matrix:`n        dockerfile:`n$imageMatrix`n        platform:`n$imagePlatformList`n        include:`n$imageInclude`n    steps:") -and $imageText.Contains('runs-on: ${{ matrix.runner }}') -and ($imageText.Contains('ubuntu-24.04-arm') -eq ($imagePlatforms -ccontains 'linux/arm64')) -and $imageText.Contains('DOCKERFILE: ${{ matrix.dockerfile }}') -and $imageText.Contains('uses: docker/setup-buildx-action@f87e5991a6d7451dcb8d9637bfbc97413f497069 # v4.4.1') -and $imageText.Contains('uses: docker/build-push-action@c3c9e263c25d99ce0380d002d59b67737d91b0dc # v7.4.0') -and $imageText.Contains('tags: container-image:ci') -and $imageText.Contains('load: true') -and $imageText.Contains('provenance: false') -and $imageText.Contains('sbom: false') -and $imageText.Contains('cache-from: type=gha,scope=${{ matrix.dockerfile }}@${{ matrix.platform }}') -and $imageText.Contains('cache-to: ${{ github.event_name == ''push'' && format(''type=gha,scope={0}@{1},mode=max,ignore-error=true'', matrix.dockerfile, matrix.platform) || '''' }}') -and $imageText -match '(?m)^    needs: build\r?\n    if: \$\{\{ always\(\) \}\}\r?$' -and $imageText.Contains('RESULT: ${{ needs.build.result }}') -and $imageText.Contains('if ($env:RESULT -ne ''success'') { throw') -and $imageText.Contains('grype-version: v0.122.1') -and $imageText.Contains('severity-cutoff: high') -and $imageText.Contains('only-fixed: true') -and $imageText.Contains('pull_request:') -and $imageText.Contains('merge_group:') -and $imageText.Contains('workflow_dispatch:') -and $imageText -match '(?m)^permissions:\r?\n  contents: read\r?$' -and $imageText -notmatch '(?m)^\s+[a-z-]+: write\r?$' -and $imageUses.Count -gt 0 -and $imagePinned -and [regex]::Matches($imageText, 'persist-credentials: false').Count -eq [regex]::Matches($imageText, 'actions/checkout@').Count) $imageText
    }
    $publishImagePath = Join-Path $dest '.github\workflows\publish-image.yml'
    Check "${name}: publish-image.yml exactly where container_dockerfile names a Dockerfile and AGENTS.md's release line isn't none" ((Test-Path -LiteralPath $publishImagePath) -eq $publishWanted)
    if ($publishWanted) {
        $publishImageText = (Get-Content -LiteralPath $publishImagePath -Raw) -replace "`r", ''
        $imageScanText = (Get-Content -LiteralPath $imagePath -Raw) -replace "`r", ''
        $publishImageUses = [regex]::Matches($publishImageText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?$')
        $publishImagePinned = @($publishImageUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }).Count -eq 0
        $scanPattern = '(?m)^\s+(?:- )?uses: anchore/scan-action@.*$|^\s+(grype-version|fail-build|severity-cutoff|only-fixed): .*$'
        $publishScan = (@([regex]::Matches($publishImageText, $scanPattern) | ForEach-Object { $_.Value.Trim() })) -join '|'
        $imageScan = (@([regex]::Matches($imageScanText, $scanPattern) | ForEach-Object { $_.Value.Trim() })) -join '|'
        $eachImage = @('    strategy:', '      fail-fast: false', '      matrix: ${{ fromJSON(needs.check.outputs.matrix) }}')
        # The attest and record jobs' if: conditions are checked as text on purpose: the suite can't evaluate GitHub's
        # expressions offline, and tests/Test-PublishImage.ps1 runs the steps they guard.
        $jobHeaders = @(
            (@('  check:', '    name: Check the release and name the images', '    runs-on: ubuntu-latest', '    timeout-minutes: 10', '    permissions:', '      contents: read') -join "`n"),
            ((@('  build:', '    name: Build and scan ${{ matrix.image }} for ${{ matrix.platform }}', '    needs: check', '    runs-on: ${{ matrix.runner }}', '    timeout-minutes: 30', '    permissions:', '      contents: read', '    strategy:', '      fail-fast: false', '      matrix: ${{ fromJSON(needs.check.outputs.builds) }}')) -join "`n"),
            ((@('  publish:', '    name: Push ${{ matrix.image }}', '    needs: [check, build]', '    runs-on: ubuntu-latest', '    timeout-minutes: 15', '    permissions:', '      packages: write') + $eachImage) -join "`n"),
            ((@('  attest:', '    name: Attest ${{ matrix.image }} for ${{ matrix.platform }}', '    needs: [check, publish]', '    if: ${{ !github.event.repository.private }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 15', '    permissions:', '      attestations: write', '      contents: read', '      id-token: write', '      packages: write', '    strategy:', '      fail-fast: false', '      matrix: ${{ fromJSON(needs.check.outputs.builds) }}')) -join "`n"),
            ((@('  sign:', '    name: Attest and sign ${{ matrix.image }}', '    needs: [check, publish]', '    if: ${{ !github.event.repository.private }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 15', '    permissions:', '      attestations: write', '      contents: read', '      id-token: write', '      packages: write') + $eachImage) -join "`n"),
            (@('  record:', '    name: Record the images on the release', '    needs: [check, publish, attest, sign]', '    if: ${{ !cancelled() && needs.publish.result == ''success'' && (needs.attest.result == ''success'' || needs.attest.result == ''skipped'') && (needs.sign.result == ''success'' || needs.sign.result == ''skipped'') }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 5', '    permissions:', '      contents: write') -join "`n"),
            (@('  dispatch:', '    name: Start the release workflows', '    needs: [check, record]', '    if: ${{ !cancelled() && needs.record.result == ''success'' && needs.check.outputs.workflows != ''[]'' }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 5', '    permissions:', '      actions: write') -join "`n")
        )
        $jobMisses = @($jobHeaders | Where-Object { -not $publishImageText.Contains($_) })
        $publishJob = [regex]::Match($publishImageText, '(?ms)^  publish:\n.*?(?=^  \S)').Value
        $visibilityStep = [regex]::Match($publishJob, '(?ms)^      - name: Warn while a public repository''s package is private\n.*?(?=^      - |\z)').Value
        $visibilityRun = if ($visibilityStep.Contains("run: |`n")) { $visibilityStep.Substring($visibilityStep.IndexOf("run: |`n")) } else { '' }
        # tests/Test-PublishImage.ps1 runs step lines from the .jinja source, so its jobs must render unchanged: the
        # rendered file from its jobs: line on is the source's text between jobs:{% raw %} and the last {% endraw %}.
        $publishImageSource = (Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/publish-image.yml.jinja') -Raw) -replace "`r", ''
        $rawStart = $publishImageSource.IndexOf("`njobs:{% raw %}`n")
        $rawEnd = $publishImageSource.LastIndexOf('{% endraw %}')
        $sourceJobLines = @(if ($rawStart -ge 0 -and $rawEnd -gt $rawStart) { ('jobs:' + $publishImageSource.Substring($rawStart + 15, $rawEnd - $rawStart - 15)).TrimEnd("`n") -split "`n" })
        $renderedJobLines = @([regex]::Match($publishImageText, '(?ms)^jobs:\n.*\z').Value.TrimEnd("`n") -split "`n")
        $jobLineMiss = @(for ($i = 0; $i -lt [Math]::Max($sourceJobLines.Count, $renderedJobLines.Count); $i++) { if ($sourceJobLines[$i] -cne $renderedJobLines[$i]) { "line $($i + 1) from jobs:, rendered: $($renderedJobLines[$i]); source: $($sourceJobLines[$i])"; break } })
        Check "${name}: publish-image.yml renders its jobs exactly as the .jinja source's raw block holds them, so the step lines tests/Test-PublishImage.ps1 runs are the rendered ones" ($sourceJobLines.Count -gt 1 -and -not $jobLineMiss) "$($sourceJobLines.Count) source lines, $($renderedJobLines.Count) rendered; $jobLineMiss"
        Check "${name}: publish-image.yml's publish job warns while a public repository's package is private, in a step that never fails the job" ($visibilityStep.Contains('if: ${{ !github.event.repository.private }}') -and $visibilityRun.Contains('/packages/container/') -and $visibilityRun.Contains('"::warning::$message"') -and $visibilityRun.Contains('::notice::') -and $visibilityRun.Contains('$message >> $env:GITHUB_STEP_SUMMARY') -and -not $visibilityRun.Contains('${{') -and $visibilityRun -notmatch '\bthrow\b|\bexit [1-9]' -and $visibilityRun.TrimEnd().EndsWith('exit 0')) $visibilityStep
        Check "${name}: publish-image.yml's env: holds PUBLIC_PACKAGES, true exactly where the public_packages answer is set" ($publishImageText.Contains("  PUBLIC_PACKAGES: '$(if ($case.Data.public_packages) { 'true' } else { 'false' })'")) $publishImageText
        $wantReleaseWorkflows = (@(@("$($case.Data.container_release_workflows)".Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) + @(if ($case.Data.helm_chart) { '.github/workflows/publish-chart.yml' })) -join ', ')
        Check "${name}: publish-image.yml publishes the images from a release in seven least-privilege jobs, building, pushing, attesting and signing each image in a run of its own, scanning as container-image.yml does, pinning each action, pushing only the version's tag and recording every image on the release" ($publishImageText.Contains('name: Publish container image') -and $publishImageText.Contains("DOCKERFILES: '$($case.Data.container_dockerfile)'") -and $publishImageText.Contains("IMAGE_NAMES: '$($case.Data.container_image)'") -and $publishImageText.Contains('pattern: image-entry-*') -and $publishImageText.Contains('group: publish-image') -and $publishImageText.Contains('group: publish-image-${{ github.event.release.tag_name || inputs.tag }}') -and -not $jobMisses -and $publishImageText.Contains('push-to-registry: true') -and $publishImageText.Contains('gh release upload $env:TAG image.json') -and $publishImageText -match '(?m)^permissions: \{\}$' -and $publishImageText -match '(?m)^  release:\n    types: \[published\]$' -and $publishImageText -match '(?m)^  workflow_dispatch:\n    inputs:\n      tag:$' -and [regex]::Matches($publishImageText, '(?m)^\s+runs-on:').Count -eq 7 -and [regex]::Matches($publishImageText, '(?m)^\s+timeout-minutes:').Count -eq 7 -and $publishImageText.Contains("RELEASE_WORKFLOWS: '$wantReleaseWorkflows'") -and $publishImageUses.Count -eq 15 -and $publishImageText.Contains('IDENTITY: ${{ github.server_url }}/${{ github.workflow_ref }}') -and $publishImageText.Contains('--certificate-oidc-issuer https://token.actions.githubusercontent.com') -and $publishImagePinned -and $publishScan -and $publishScan -ceq $imageScan -and $publishImageText -notmatch '(?<!ubuntu-)latest' -and -not $publishImageText.Contains('--clobber') -and -not $imageScanText.Contains('--clobber')) $publishImageText
        Check "${name}: publish-image.yml's four attest steps push their attestations and write no artifact metadata storage record, so no job holds artifact-metadata: write" ([regex]::Matches($publishImageText, '(?m)^          push-to-registry: true\n          create-storage-record: false$').Count -eq 4 -and [regex]::Matches($publishImageText, '(?m)^\s+push-to-registry:').Count -eq 4 -and [regex]::Matches($publishImageText, '(?m)^\s+create-storage-record:').Count -eq 4 -and $publishImageText -notmatch '(?m)^\s+artifact-metadata:') $publishImageText
    }
    Check "${name}: SECURITY.md says how to verify an image and leaves out the immutable-releases paragraph exactly where container_dockerfile names a Dockerfile" (($securityText.Contains('## Verify an Image') -eq $publishWanted) -and ($securityText.Contains('`image.json` lists each image with its digest') -eq $publishWanted) -and ($securityText.Contains('gh attestation verify oci://ghcr.io/OWNER/IMAGE@<digest> --repo OWNER/REPO') -eq $publishWanted) -and ($securityText.Contains('--predicate-type https://spdx.dev/Document/v2.3') -eq $publishWanted) -and ($securityText.Contains('cosign verify ghcr.io/OWNER/IMAGE@<digest>') -eq $publishWanted) -and (-not $imageWanted -or -not $securityText.Contains('Releases are immutable'))) $securityText
    $rulesImageBullet = [regex]::Match($rulesText, '(?m)^- Container image: .*$').Value
    $imageNames = @(if ($case.Data -and $case.Data.container_image) { $case.Data.container_image -split ',' | ForEach-Object { $_.Trim() } } else { '<repository>' })
    $unnamedImages = @($imageNames | Where-Object { -not $rulesImageBullet.Contains("``ghcr.io/<owner>/${_}:<version>``") })
    Check "${name}: AGENTS.md's Landing section names publish-image.yml, and the template rules have a Container image bullet that names the one Container image check and each image's name exactly where container_dockerfile names a Dockerfile" ($agentsReleaseText.Contains('it also starts `.github/workflows/publish-image.yml`') -and (($rulesText -match '(?m)^- Container image: ') -eq $imageWanted) -and (-not $imageWanted -or ($rulesImageBullet.Contains('reports one `Container image` check') -and -not $unnamedImages.Count -and ($name -ne 'python-images' -or ($rulesImageBullet.Contains('linux/arm64') -and $rulesImageBullet.Contains('publish-charts.yml'))))) -and (-not $imageWanted -or $rulesImageBullet.Contains('ADR-0074'))) $rulesImageBullet
    if ($chartWanted) {
        $chartText = Get-Content -LiteralPath $chartPath -Raw
        $chartUses = [regex]::Matches($chartText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
        $chartPinned = @($chartUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }).Count -eq 0
        $chartMatrix = @($case.Data.helm_chart -split ',' | ForEach-Object { "          - '$($_.Trim())'" }) -join "`n"
        Check "${name}: helm-chart.yml lints and dry-runs each chart the answer names in a run of its own, with each of its ci/*-values.yaml files or its default values, after applying its ci/crds/ folder, on a pinned kind cluster, and reports one Helm chart check that runs whatever their result and passes only when they all did, on pushes, pull requests, the merge queue and by hand, reading only contents, with each action pinned to a full commit SHA and its tag in a comment, and a checkout that keeps no token" ([regex]::Matches($chartText, '(?m)^    name: Helm chart\r?$').Count -eq 1 -and $chartText.Contains('name: Check ${{ matrix.chart }}') -and ($chartText -replace "`r", '').Contains("      fail-fast: false`n      matrix:`n        chart:`n$chartMatrix`n    steps:") -and $chartText.Contains('foreach ($file in $values) { helm lint $env:CHART --values $file;') -and $chartText.Contains('kubectl create namespace helm-chart') -and $chartText.Contains('helm install helm-chart $env:CHART --namespace helm-chart --dry-run=server --values $file;') -and $chartText.Contains('kubectl apply --server-side -f $crds') -and [regex]::Matches($chartText, '(?m)^        shell: pwsh\r?$').Count -eq 4 -and $chartText.Contains('CHART: ${{ matrix.chart }}') -and $chartText -match '(?m)^    needs: chart\r?\n    if: \$\{\{ always\(\) \}\}\r?$' -and $chartText.Contains('RESULT: ${{ needs.chart.result }}') -and $chartText.Contains('if ($env:RESULT -ne ''success'') { throw') -and $chartText.Contains('version: v4.3.2') -and $chartText.Contains('checksum-policy: required') -and $chartText.Contains('version: v0.33.0') -and $chartText.Contains('kubectl_version: v1.37.1') -and $chartText.Contains('pull_request:') -and $chartText.Contains('merge_group:') -and $chartText.Contains('workflow_dispatch:') -and $chartText -match '(?m)^permissions:\r?\n  contents: read\r?$' -and $chartText -notmatch '(?m)^\s+[a-z-]+: write\r?$' -and $chartUses.Count -gt 0 -and $chartPinned -and [regex]::Matches($chartText, 'persist-credentials: false').Count -eq [regex]::Matches($chartText, 'actions/checkout@').Count) $chartText
    }
    $publishChartPath = Join-Path $dest '.github\workflows\publish-chart.yml'
    Check "${name}: publish-chart.yml exactly where helm_chart names a chart and AGENTS.md's release line isn't none" ((Test-Path -LiteralPath $publishChartPath) -eq $chartPublishWanted)
    if ($chartPublishWanted) {
        $publishChartText = (Get-Content -LiteralPath $publishChartPath -Raw) -replace "`r", ''
        $publishChartUses = [regex]::Matches($publishChartText, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?$')
        $publishChartPinned = @($publishChartUses | Where-Object { $_.Groups[2].Value -notmatch '^[0-9a-f]{40}$' -or $_.Groups[3].Value -notmatch '^# v\d+\.\d+\.\d+$' }).Count -eq 0
        $eachChart = @('    strategy:', '      fail-fast: false', '      matrix: ${{ fromJSON(needs.check.outputs.matrix) }}')
        $chartJobHeaders = @(
            (@('  check:', '    name: Check the release and name the charts', '    runs-on: ubuntu-latest', '    timeout-minutes: 10', '    permissions:', '      contents: read') -join "`n"),
            ((@('  package:', '    name: Package ${{ matrix.name }}', '    needs: check', '    runs-on: ubuntu-latest', '    timeout-minutes: 10', '    permissions:', '      contents: read') + $eachChart) -join "`n"),
            ((@('  publish:', '    name: Push ${{ matrix.chart }}', '    needs: [check, package]', '    runs-on: ubuntu-latest', '    timeout-minutes: 15', '    permissions:', '      packages: write') + $eachChart) -join "`n"),
            ((@('  sign:', '    name: Attest and sign ${{ matrix.chart }}', '    needs: [check, publish]', '    if: ${{ !github.event.repository.private }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 15', '    permissions:', '      attestations: write', '      contents: read', '      id-token: write', '      packages: write') + $eachChart) -join "`n"),
            (@('  record:', '    name: Record the charts on the release', '    needs: [check, publish, sign]', '    if: ${{ !cancelled() && needs.publish.result == ''success'' && (needs.sign.result == ''success'' || needs.sign.result == ''skipped'') }}', '    runs-on: ubuntu-latest', '    timeout-minutes: 5', '    permissions:', '      contents: write') -join "`n")
        )
        $chartJobMisses = @($chartJobHeaders | Where-Object { -not $publishChartText.Contains($_) })
        # tests/Test-PublishChart.ps1 runs step lines from the .jinja source, so its jobs must render unchanged, as
        # publish-image.yml's do.
        $publishChartSource = (Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/publish-chart.yml.jinja') -Raw) -replace "`r", ''
        $chartRawStart = $publishChartSource.IndexOf("`njobs:{% raw %}`n")
        $chartRawEnd = $publishChartSource.LastIndexOf('{% endraw %}')
        $chartSourceJobLines = @(if ($chartRawStart -ge 0 -and $chartRawEnd -gt $chartRawStart) { ('jobs:' + $publishChartSource.Substring($chartRawStart + 15, $chartRawEnd - $chartRawStart - 15)).TrimEnd("`n") -split "`n" })
        $chartRenderedJobLines = @([regex]::Match($publishChartText, '(?ms)^jobs:\n.*\z').Value.TrimEnd("`n") -split "`n")
        $chartJobLineMiss = @(for ($i = 0; $i -lt [Math]::Max($chartSourceJobLines.Count, $chartRenderedJobLines.Count); $i++) { if ($chartSourceJobLines[$i] -cne $chartRenderedJobLines[$i]) { "line $($i + 1) from jobs:, rendered: $($chartRenderedJobLines[$i]); source: $($chartSourceJobLines[$i])"; break } })
        Check "${name}: publish-chart.yml renders its jobs exactly as the .jinja source's raw block holds them, so the step lines tests/Test-PublishChart.ps1 runs are the rendered ones" ($chartSourceJobLines.Count -gt 1 -and -not $chartJobLineMiss) "$($chartSourceJobLines.Count) source lines, $($chartRenderedJobLines.Count) rendered; $chartJobLineMiss"
        $chartReleaseTrigger = $publishChartText -match '(?m)^  release:\n    types: \[published\]$'
        Check "${name}: publish-chart.yml publishes each chart in five least-privilege jobs, pinning each action, and starts from a release only where the project builds no image" ($publishChartText.Contains('name: Publish Helm charts') -and $publishChartText.Contains("CHARTS: '$($case.Data.helm_chart)'") -and -not $chartJobMisses -and $publishChartText -match '(?m)^permissions: \{\}$' -and $chartReleaseTrigger -eq (-not $imageWanted) -and $publishChartText -match '(?m)^  workflow_dispatch:\n    inputs:\n      tag:$' -and [regex]::Matches($publishChartText, '(?m)^\s+runs-on:').Count -eq 5 -and [regex]::Matches($publishChartText, '(?m)^\s+timeout-minutes:').Count -eq 5 -and $publishChartUses.Count -gt 0 -and $publishChartPinned -and $publishChartText.Contains('gh release upload $env:TAG chart.json') -and $publishChartText -notmatch '(?<!ubuntu-)latest') $publishChartText
        Check "${name}: publish-chart.yml's env: holds PUBLIC_PACKAGES, true exactly where the public_packages answer is set, and its sign job pulls the chart anonymously only when it is" ($publishChartText.Contains("  PUBLIC_PACKAGES: '$(if ($case.Data.public_packages) { 'true' } else { 'false' })'") -and [regex]::Matches($publishChartText, '(?m)^        if: env\.PUBLIC_PACKAGES == ''true''$').Count -eq 2 -and $publishChartText.Contains('helm pull "oci://$($env:CHART)" --version $env:VERSION --destination $anonymous')) $publishChartText
        Check "${name}: publish-chart.yml's attest step pushes its attestation and writes no artifact metadata storage record, so no job holds artifact-metadata: write" ([regex]::Matches($publishChartText, '(?m)^          push-to-registry: true\n          create-storage-record: false$').Count -eq 1 -and [regex]::Matches($publishChartText, '(?m)^\s+push-to-registry:').Count -eq 1 -and [regex]::Matches($publishChartText, '(?m)^\s+create-storage-record:').Count -eq 1 -and $publishChartText -notmatch '(?m)^\s+artifact-metadata:') $publishChartText
    }
    Check "${name}: SECURITY.md says how to verify a chart, and leaves out the immutable-releases paragraph, exactly where publish-chart.yml renders" (($securityText.Contains('## Verify a Chart') -eq $chartPublishWanted) -and ($securityText.Contains('publish-chart\.yml@refs/tags/v') -eq $chartPublishWanted) -and ($securityText.Contains('`chart.json` lists each chart with its digest') -eq $chartPublishWanted) -and (-not $chartPublishWanted -or -not $securityText.Contains('Releases are immutable'))) $securityText
    # The code review auto-merge workflow: every GitHub project gets it, and it merges nothing where no Dependabot pull
    # request moves the NCode Review pin.
    $autoMerge = Get-Content -LiteralPath (Join-Path $dest '.github\workflows\code-review-auto-merge.yml') -Raw
    $uses = [regex]::Matches($autoMerge, '(?m)^\s+(?:- )?uses: (\S+)@(\S+)[ \t]*(#[^\r\n]*)?\r?$')
    Check "${name}: the code review auto-merge workflow runs from the default branch, only on Dependabot's pull requests from the repository itself, with no permissions but its job's contents: write and pull-requests: write" ($autoMerge -match '(?m)^  pull_request_target:\r?\n    types: \[opened, synchronize, reopened\]\r?$' -and -not $autoMerge.Contains('pull_request:') -and $autoMerge -match '(?m)^permissions: \{\}\r?$' -and $autoMerge.Contains("if: github.event.pull_request.user.login == 'dependabot[bot]' && github.event.pull_request.head.repo.full_name == github.repository") -and $autoMerge -match '(?m)^    permissions:\r?\n      contents: write\r?\n      pull-requests: write\r?\n    steps:\r?$' -and [regex]::Matches($autoMerge, ': write').Count -eq 2 -and $autoMerge -match '(?m)^    timeout-minutes: \d+\r?$') $autoMerge
    Check "${name}: the code review auto-merge workflow checks out nothing and pins its one action, fetch-metadata, to a full commit SHA, with its tag in a comment" ($uses.Count -eq 1 -and $uses[0].Groups[1].Value -eq 'dependabot/fetch-metadata' -and $uses[0].Groups[2].Value -match '^[0-9a-f]{40}$' -and $uses[0].Groups[3].Value -match '^# v\d+\.\d+\.\d+$' -and -not $autoMerge.Contains('actions/checkout')) $autoMerge
    Check "${name}: the code review auto-merge workflow turns on auto-merge, by a method the repository allows, only for a minor or patch bump of NCode Review alone whose every changed line is its pin" ($autoMerge.Contains("steps.metadata.outputs.dependency-names == 'NCodeGroup/code-review'") -and $autoMerge.Contains("steps.metadata.outputs.update-type == 'version-update:semver-minor'") -and $autoMerge.Contains("steps.metadata.outputs.update-type == 'version-update:semver-patch'") -and -not $autoMerge.Contains('semver-major') -and $autoMerge.Contains('uses: NCodeGroup/code-review@[0-9a-f]{40} # v\d+\.\d+\.\d+') -and $autoMerge.Contains('pulls/$env:PR_NUMBER/files') -and $autoMerge.Contains("if: steps.diff.outputs.only-pin == 'true'") -and $autoMerge.Contains('gh pr merge --auto "--$method" --match-head-commit "$env:HEAD_SHA" "$env:PR_URL"') -and $autoMerge -notmatch 'gh pr merge[^\r\n]*--(merge|rebase|squash)\b') $autoMerge
    # The event's values reach the shell through env only: no expression in a run line or a run block.
    $inRun = $false; $runIndent = 0; $runExpressions = 0
    foreach ($line in $autoMerge -split '\r?\n') {
        $indent = $line.Length - $line.TrimStart().Length
        if ($inRun -and $line.Trim() -and $indent -le $runIndent) { $inRun = $false }
        if ($line -match '^(\s+)run: (.*)$') { $runIndent = $Matches[1].Length; $inRun = $Matches[2] -eq '|'; if ($Matches[2].Contains('${{')) { $runExpressions++ }; continue }
        if ($inRun -and $line.Contains('${{')) { $runExpressions++ }
    }
    Check "${name}: the code review auto-merge workflow passes the event's values to its commands through env only" ($runExpressions -eq 0 -and [regex]::Matches($autoMerge, '(?m)^\s+run: ').Count -eq 2) $autoMerge
    # The diff check that decides only-pin, run once: every GitHub render has the same file.
    if (-not $diffCheckRan) {
        $diffCheckRan = $true
        $diffCheck = Get-StepScript $autoMerge 'diff'
        $diffFolder = Join-Path $Work 'auto-merge-diff-check'
        New-Item -ItemType Directory -Force $diffFolder | Out-Null
        $oldPin = '        uses: NCodeGroup/code-review@ee50bafe8c5461196800f219bad6297b25fb3e79 # v0.4.0'
        $newPin = '        uses: NCodeGroup/code-review@0123456789abcdef0123456789abcdef01234567 # v0.5.0'
        $bump = "@@ -60,7 +60,7 @@ jobs:`n       - name: Review`n-$oldPin`n+$newPin`n         with:"
        function New-ChangedFile([string]$Path = '.github/workflows/code-review.yml', [string]$Status = 'modified', $Patch = $bump) {
            $file = @{ filename = $Path; status = $Status }
            if ($null -ne $Patch) { $file.patch = $Patch }
            $file
        }
        $passes = [ordered]@{
            'a clean pin bump' = @(, @((New-ChangedFile)))
            'a clean pin bump in two workflows, on two pages' = @(@((New-ChangedFile)), @((New-ChangedFile '.github/workflows/other.yml' -Patch $bump.Replace('        uses:', '      - uses:'))))
        }
        $refuses = [ordered]@{
            'a bump that also edits another line' = @(, @((New-ChangedFile -Patch "$bump`n+          timeout: 5")))
            'a bump that also changes a line in another step' = @(, @((New-ChangedFile -Patch "$bump`n@@ -80,3 +80,3 @@`n-      - run: echo a`n+      - run: echo b")))
            'a file outside .github/workflows' = @(, @((New-ChangedFile), (New-ChangedFile 'src/app.ps1' -Patch "@@ -1 +1 @@`n-a`n+b")))
            'a workflow in a folder below .github/workflows' = @(, @((New-ChangedFile '.github/workflows/nested/code-review.yml')))
            'an added workflow' = @(, @((New-ChangedFile '.github/workflows/new.yml' 'added' "@@ -0,0 +1 @@`n+$newPin")))
            'a removed workflow' = @(, @((New-ChangedFile '.github/workflows/code-review.yml' 'removed' "@@ -1 +0,0 @@`n-$oldPin")))
            'a renamed workflow' = @(, @((New-ChangedFile '.github/workflows/review.yml' 'renamed')))
            'an empty patch' = @(, @((New-ChangedFile -Patch '')))
            'no patch at all' = @(, @((New-ChangedFile -Patch $null)))
            'a pin removed and none added' = @(, @((New-ChangedFile -Patch "@@ -60,2 +60,1 @@`n-$oldPin`n         with:")))
            'two pins removed and one added' = @(, @((New-ChangedFile -Patch "@@ -60,3 +60,2 @@`n-$oldPin`n-$oldPin`n+$newPin")))
            'no file at all' = @(, @())
        }
        foreach ($scenario in $passes.Keys) {
            $r = Invoke-AutoMergeDiffCheck $diffCheck $passes[$scenario] $diffFolder
            Check "${name}: the auto-merge diff check passes $scenario" ($diffCheck -and -not $r.Error -and $r.Output -eq 'only-pin=true' -and -not $r.Printed -and ($r.Calls -join '|') -eq 'api --paginate --slurp repos/o/r/pulls/7/files') "output=$($r.Output) printed=$($r.Printed) calls=$($r.Calls -join '|') error=$($r.Error)"
        }
        foreach ($scenario in $refuses.Keys) {
            $r = Invoke-AutoMergeDiffCheck $diffCheck $refuses[$scenario] $diffFolder
            Check "${name}: the auto-merge diff check refuses $scenario" ($diffCheck -and -not $r.Error -and $r.Output -eq 'only-pin=false' -and $r.Printed -like 'Left for a person to merge: *') "output=$($r.Output) printed=$($r.Printed) error=$($r.Error)"
        }
        # The merge step that picks the merge method, against fixture repository settings and branch rules.
        $mergeScript = Get-StepScript $autoMerge 'merge'
        $all = @{ mergeCommitAllowed = $true; rebaseMergeAllowed = $true; squashMergeAllowed = $true }
        $noMerge = @{ mergeCommitAllowed = $false; rebaseMergeAllowed = $true; squashMergeAllowed = $true }
        $squashOnly = @{ mergeCommitAllowed = $false; rebaseMergeAllowed = $false; squashMergeAllowed = $true }
        $picks = [ordered]@{
            'a repository that allows every method, with no rule' = @($all, @(, @()), 'merge')
            'a repository without merge commits' = @($noMerge, @(, @()), 'rebase')
            'a squash-only repository' = @($squashOnly, @(, @()), 'squash')
            'a ruleset that allows only squash' = @($all, @(, @(@{ type = 'pull_request'; parameters = @{ allowed_merge_methods = @('squash') } })), 'squash')
            'a ruleset that requires linear history' = @($all, @(, @(@{ type = 'required_linear_history' })), 'rebase')
            'a ruleset that allows merge and rebase, in a repository without merge commits' = @($noMerge, @(, @(@{ type = 'pull_request'; parameters = @{ allowed_merge_methods = @('merge', 'rebase') } })), 'rebase')
            'a pull request rule that lists no merge methods' = @($all, @(, @(@{ type = 'pull_request'; parameters = @{ required_approving_review_count = 0 } })), 'merge')
            'a squash-only repository whose rules, on two pages, require linear history and allow only squash' = @($squashOnly, @(@(@{ type = 'required_linear_history' }), @(@{ type = 'pull_request'; parameters = @{ allowed_merge_methods = @('squash') } })), 'squash')
        }
        $checksRule = @{ type = 'required_status_checks'; parameters = @{ strict_required_status_checks_policy = $true; required_status_checks = @(@{ context = 'build-and-test'; integration_id = 15368 }) } }
        foreach ($scenario in $picks.Keys) {
            $method = $picks[$scenario][2]
            $pages = @($picks[$scenario][1]); $pages[0] = @(@($pages[0]) + @($checksRule))
            $r = Invoke-AutoMergeMethod $mergeScript $picks[$scenario][0] $pages
            Check "${name}: the auto-merge method check picks $method for $scenario" ($mergeScript -and -not $r.Error -and ($r.Calls -join '|') -eq "repo view o/r --json mergeCommitAllowed,rebaseMergeAllowed,squashMergeAllowed|api --paginate --slurp repos/o/r/rules/branches/main|pr merge --auto --$method --match-head-commit 0123456789abcdef0123456789abcdef01234567 https://github.com/o/r/pull/7") "calls=$($r.Calls -join '|') error=$($r.Error)"
        }
        $r = Invoke-AutoMergeMethod $mergeScript $squashOnly @(, @(@{ type = 'pull_request'; parameters = @{ allowed_merge_methods = @('merge') } }, $checksRule))
        Check "${name}: the auto-merge method check turns on nothing for a squash-only repository whose ruleset allows only merge commits" ($mergeScript -and $r.Error -like 'No merge method is allowed by both*' -and -not ($r.Calls -like 'pr merge*')) "calls=$($r.Calls -join '|') error=$($r.Error)"
        $leaves = [ordered]@{
            'rules that require no status check' = @(, @(@{ type = 'pull_request'; parameters = @{ allowed_merge_methods = @('merge') } }))
            'no rule at all' = @(, @())
            'a required status check rule that names no check' = @(, @(@{ type = 'required_status_checks'; parameters = @{ required_status_checks = @() } }))
            'a plan that offers no rulesets' = 'upgrade'
        }
        foreach ($scenario in $leaves.Keys) {
            $r = Invoke-AutoMergeMethod $mergeScript $all $leaves[$scenario]
            $why = if ($scenario -eq 'a plan that offers no rulesets') { $r.Printed -like '*offers no rulesets*' } else { $r.Printed -like '*require no status check*' }
            Check "${name}: the auto-merge method check leaves the pull request for a person, turning on nothing, for $scenario" ($mergeScript -and -not $r.Error -and ($r.Calls -join '|') -eq 'repo view o/r --json mergeCommitAllowed,rebaseMergeAllowed,squashMergeAllowed|api --paginate --slurp repos/o/r/rules/branches/main' -and $r.Printed -like 'Left for a person to merge: *' -and $why) "calls=$($r.Calls -join '|') printed=$($r.Printed) error=$($r.Error)"
        }
        $r = Invoke-AutoMergeMethod $mergeScript $all 'fail'
        Check "${name}: the auto-merge method check fails, turning on nothing, where the rules can't be read for another reason" ($mergeScript -and $r.Error -like "Couldn't read the rules of the main branch:*" -and $r.Printed -notlike 'Left for a person*' -and -not ($r.Calls -like 'pr merge*')) "calls=$($r.Calls -join '|') printed=$($r.Printed) error=$($r.Error)"
        $r = Invoke-AutoMergeMethod $mergeScript $all 'upgrade-not-403'
        Check "${name}: the auto-merge method check fails, turning on nothing, where the rules read asks to upgrade without HTTP 403" ($mergeScript -and $r.Error -like "Couldn't read the rules of the main branch:*" -and $r.Printed -notlike 'Left for a person*' -and -not ($r.Calls -like 'pr merge*')) "calls=$($r.Calls -join '|') printed=$($r.Printed) error=$($r.Error)"
    }
    if ($case.Stack -eq 'node') {
        $pm = if ($case.Data.package_manager) { $case.Data.package_manager } else { 'pnpm' }
        $lint = $case.Data.node_lint -ne 'false'
        $agentsForLint = Get-Content -LiteralPath (Join-Path $dest 'AGENTS.md') -Raw
        Check "${name}: biome.json, the CI lint step and the Landing gate exactly when node_lint is not false" ((Test-Path -LiteralPath (Join-Path $dest 'biome.json')) -eq $lint -and $ci.Contains("$pm run lint") -eq $lint -and ($agentsForLint -match "(?m)^- gate: $([regex]::Escape("if (Test-Path package.json) { $pm run lint }"))\r?$") -eq $lint) $ci
        if ($lint) {
            $biomeText = Get-Content -LiteralPath (Join-Path $dest 'biome.json') -Raw
            $biomeWidth = ($biomeText | ConvertFrom-Json).formatter.lineWidth
            $biomeWide = @($biomeText -split '\r?\n' | Where-Object { $_.Length -gt $biomeWidth })
            Check "${name}: every line of biome.json is within the lineWidth it sets, which Biome's format check of its own configuration needs" ($biomeWidth -gt 0 -and $biomeWide.Count -eq 0) ($biomeWide -join ' | ')
        }
        $install = @{ npm = 'npm ci'; pnpm = 'pnpm install --frozen-lockfile'; yarn = 'yarn install'; bun = 'bun install --frozen-lockfile' }[$pm]
        $setup = @{ npm = ''; pnpm = 'pnpm/action-setup@'; yarn = 'corepack enable yarn'; bun = 'oven-sh/setup-bun@' }[$pm]
        $otherManagers = @('npm', 'pnpm', 'yarn', 'bun') | Where-Object { $_ -ne $pm }
        $managerOk = $ci.Contains($install) -and $ci.Contains($setup) -and ($ci.Contains('corepack') -eq ($pm -eq 'yarn')) -and
            $ci -match "(?<![\w-])$pm run build" -and $ci -match "(?<![\w-])$pm run test" -and -not ($otherManagers | Where-Object { $ci -match "(?<![\w-])$_ (run|ci|install(?! --global))" })
        $ecosystem = if ($pm -eq 'bun') { 'bun' } else { 'npm' }
        $managerOk = $managerOk -and (Get-Content -LiteralPath (Join-Path $dest '.github\dependabot.yml') -Raw).Contains("package-ecosystem: $ecosystem")
        Check "${name}: CI installs and runs with $pm" $managerOk $ci
        Check "${name}: CI reads the Node.js version from .node-version" ($ci.Contains('node-version-file: .node-version') -and -not $ci.Contains('lts/*')) $ci
        $workspace = Join-Path $dest 'pnpm-workspace.yaml'
        Check "${name}: pnpm-workspace.yaml, holding back each version until it is three days old and failing on an unreviewed build script, exactly when the package manager is pnpm" ((Test-Path -LiteralPath $workspace) -eq ($pm -eq 'pnpm') -and ($pm -ne 'pnpm' -or ((Get-Content -LiteralPath $workspace -Raw) -match '(?m)^minimumReleaseAge: 4320\r?$' -and (Get-Content -LiteralPath $workspace -Raw) -match '(?m)^strictDepBuilds: true\r?$'))) $pm
        $contributingText = Get-Content -LiteralPath (Join-Path $dest 'CONTRIBUTING.md') -Raw
        Check "${name}: CONTRIBUTING.md installs pnpm with npm and links ADR-0202 exactly when the package manager is pnpm, and names Corepack only for Yarn" ($contributingText.Contains('`npm install --global pnpm`') -eq ($pm -eq 'pnpm') -and $contributingText.Contains('0202-nodejs-packages-are-installed-with-pnpm.md') -eq ($pm -eq 'pnpm') -and $contributingText.Contains('corepack enable') -eq ($pm -eq 'yarn')) $pm
        Check "${name}: CONTRIBUTING.md has a pnpm project commit pnpm-lock.yaml before it lists a dependency, exactly when the package manager is pnpm" ($contributingText.Contains('Commit `pnpm-lock.yaml`, also while `package.json` lists no dependency') -eq ($pm -eq 'pnpm')) $pm
    }
    else { Check "${name}: no pnpm-workspace.yaml outside a Node.js project" (-not (Test-Path -LiteralPath (Join-Path $dest 'pnpm-workspace.yaml'))) }
    if ($case.Stack -in 'python', 'node', 'powershell') {
        $gate = $case.Data.coverage_gate -ne 'false'
        Check "${name}: CI checks the coverage exactly when coverage_gate is not false" ($ci.Contains('Test-Coverage.ps1') -eq $gate) $ci
    }
    $licensed = -not ($case.Data -and $case.Data.ContainsKey('license') -and $case.Data.license -eq '')
    $wantHeaders = $case.Stack -ne 'dotnet' -and $licensed -and $case.Data.file_headers -ne 'false'
    Check "${name}: CI checks the file headers exactly when file_headers is on" ($ci.Contains('Test-FileHeaders.ps1') -eq $wantHeaders) $ci
    if ($case.Stack -eq 'python') {
        Check "${name}: the default test command writes coverage.xml exactly when coverage_gate is not false" ((Get-Content -Raw -LiteralPath (Join-Path $dest 'AGENTS.md')).Contains('--cov --cov-branch --cov-report=xml') -eq ($case.Data.coverage_gate -ne 'false')) ''
    }
    $wanted = @($tools | ForEach-Object { $toolFiles[$_] } | Select-Object -Unique)
    $unwanted = @($allTools | Where-Object { $_ -notin $tools } | ForEach-Object { $toolFiles[$_] } | Select-Object -Unique | Where-Object { $_ -notin $wanted })
    $wrong = @($wanted | Where-Object { -not (Test-Path (Join-Path $dest $_)) }) + @($unwanted | Where-Object { Test-Path (Join-Path $dest $_) })
    Check "${name}: workflow files for $($tools -join ', ') only" (-not $wrong) ($wrong -join ', ')

    # Text files: an image is copied byte for byte.
    $files = Get-ChildItem -LiteralPath $dest -Recurse -File -Force | Where-Object Extension -NotIn '.png'
    $crlf = $files | Where-Object { $_.Extension -notin '.cmd', '.bat' -and [IO.File]::ReadAllText($_.FullName).Contains("`r") } | ForEach-Object Name
    Check "${name}: LF line endings" (-not $crlf) ($crlf -join ', ')
    $badEnd = $files | Where-Object { $b = [IO.File]::ReadAllBytes($_.FullName); $b.Length -and ($b[-1] -ne 10 -or ($b.Length -gt 1 -and $b[-2] -eq 10)) } | ForEach-Object { $_.FullName.Substring($dest.Length).TrimStart('\', '/') }
    Check "${name}: every text file ends with exactly one newline" (-not $badEnd) ($badEnd -join ', ')
    $jinja = $files | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '(?<!\$)\{\{|\{%' -Quiet } | ForEach-Object Name
    Check "${name}: no leftover Jinja" (-not $jinja) ($jinja -join ', ')
    # A list item joined to the end of the one before it, such as "remains.- Secrets", renders as part of that item.
    $joined = $files | Where-Object Extension -EQ '.md' | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '\S\.- [A-Z"`*\[]' -CaseSensitive -Quiet } | ForEach-Object { $_.FullName.Substring($dest.Length).TrimStart('\', '/') }
    Check "${name}: no Markdown line joins two list items" (-not $joined) ($joined -join ', ')
    $badJson = $files | Where-Object Extension -EQ '.json' | Where-Object {
        try { Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json | Out-Null; $false } catch { $true }
    } | ForEach-Object Name
    Check "${name}: valid JSON" (-not $badJson) ($badJson -join ', ')
    $yamlFiles = @($files | Where-Object Extension -In '.yml', '.yaml' | ForEach-Object FullName)
    $yamlOutput = node "$repoRoot/tests/node/check-yaml.mjs" @yamlFiles 2>&1 | Out-String
    Check "${name}: valid YAML ($($yamlFiles.Count) files)" ($LASTEXITCODE -eq 0) $yamlOutput.Trim()
    $workflowFiles = @($yamlFiles | Where-Object { $_.StartsWith((Join-Path $dest '.github/workflows')) })
    $triggerOutput = node "$repoRoot/tests/node/push-triggers.mjs" (Join-Path $dest '.template/check-default-branch.mjs') @workflowFiles 2>&1 | Out-String
    Check "${name}: every rendered workflow's push trigger is one .template/check-default-branch.mjs can read" ($LASTEXITCODE -eq 0) $triggerOutput.Trim()
    $parseErrors = @(Get-PwshParseError $yamlFiles)
    Check "${name}: every pwsh run: block parses ($($yamlFiles.Count) files)" (-not $parseErrors) ($parseErrors -join '; ')
    $extensions = Get-Content -LiteralPath (Join-Path $dest '.vscode/extensions.json') -Raw
    $settings = Get-Content -LiteralPath (Join-Path $dest '.vscode/settings.json') -Raw
    $local = 'local' -in $tools
    Check "${name}: editor settings for the chosen tools" (($extensions.Contains('ollama.ollama') -eq $local) -and ($settings.Contains('ollama.inferenceTimeoutMinutes') -eq $local) -and ($extensions.Contains('anthropic.claude-code') -eq ('claude' -in $tools)))
    $agents = Get-Content -LiteralPath (Join-Path $dest 'AGENTS.md') -Raw
    $ignore = Get-Content -LiteralPath (Join-Path $dest '.gitignore') -Raw
    $claude = 'claude' -in $tools
    Check "${name}: AGENTS.md and .gitignore for the chosen tools" (($agents.Contains('CLAUDE.md') -eq $claude) -and ($ignore.Contains('CLAUDE.local.md') -eq $claude))
    $claudeRules = Join-Path $dest '.claude/rules/agents.md'
    $claudeImports = if (Test-Path -LiteralPath $claudeRules) { @(Get-Content -LiteralPath $claudeRules | Where-Object { $_.StartsWith('@') }) -join ',' } else { '' }
    $importing = @('AGENTS.md', 'CLAUDE.md' | Where-Object { Test-Path -LiteralPath (Join-Path $dest $_) } | Where-Object { ((Get-Content -LiteralPath (Join-Path $dest $_) -Raw) -replace '(?s)(`+).+?\1', '') -match '(?m)(^|\s)@[\w./~]' })
    Check "${name}: AGENTS.md and CLAUDE.md import no file, and .claude/rules/agents.md imports AGENTS.md and the template rules where the project takes Claude Code" ((-not $importing) -and ($claudeImports -eq $(if ($claude) { '@../../AGENTS.md,@../../.github/instructions/project-template.instructions.md' } else { '' }))) "$($importing -join ', ') | $claudeImports"
    Check "${name}: AGENTS.md starts the project pre-release, and the answers record no pre_release" (($agents -match '(?m)^- pre-release: untracked\r?$') -and ((Get-Content -LiteralPath (Join-Path $dest '.copier-answers.yml') -Raw) -notmatch '(?m)^pre_release:')) $agents
    Check "${name}: .gitignore ignores the plan" ($ignore -match '(?m)^PLAN\.md\r?$')
    Check "${name}: .gitignore ignores the analysis" ($ignore -match '(?m)^ANALYSIS\.md\r?$')
    Check "${name}: .gitignore ignores the plan worktrees" ($ignore -match '(?m)^\.claude/worktrees/\r?$')
    $rules = Get-Content -LiteralPath (Join-Path $dest '.github\instructions\project-template.instructions.md') -Raw
    Check "${name}: the template rules say Node.js finds a package the worktree lacks in the main checkout, so a plan that changes the dependencies proves them outside it" ($rules.Contains('fail in CI, such as with `Cannot find module`') -eq (Test-Path -LiteralPath (Join-Path $dest '.node-version')))
    Check "${name}: the template rules say to list an instruction file without an @ and give it an applyTo, and how Claude Code reads it only where the project takes Claude Code" ($rules.Contains('never with an `@` in front') -and $rules.Contains('Give each one an `applyTo`') -and ($rules.Contains('Claude Code reads it through a `.claude/rules/<name>.md`') -eq $claude))
    Check "${name}: the template rules say a rule goes in the instruction file whose scope it governs, and what .template/check-instructions.mjs bounds" ($rules.Contains('Put a rule in the instruction file whose scope it governs') -and $rules.Contains('an index that names, for each topic file, the change that needs it') -and $rules.Contains('over 65,000 characters') -and $rules.Contains('goes into the instruction file whose scope it governs, or an ADR'))
    Check "${name}: template rules for the chosen tools" (($rules.Contains('.claude/commands/') -eq $claude) -and ($rules.Contains('as `.claude/settings.json` lets it in Claude Code') -eq $claude) -and ($rules.Contains('.github/skills/') -eq ('copilot' -in $tools)) -and $rules.Contains('goes into an issue, of type Task, Story or Epic, in the repository whose files it would change') -and $rules.Contains('An agent never keeps a lesson in a tool''s local memory') -and ($rules.Contains('and `.claude/settings.json` turns Claude Code''s auto memory off') -eq $claude))
    Check "${name}: the template rules say a session reads the epic status comment before it plans a sub-issue, and leaves a story a run started to that run" ($rules.Contains('starts with `Autopilot: epic status`') -and $rules.Contains('a session that run didn''t start leaves the issue to it') -and $rules.Contains('so two sessions don''t plan the same story') -and $rules.Contains('whose author is the session''s own login or has the `author_association` `OWNER`, `MEMBER` or `COLLABORATOR`') -and $rules.Contains('whose `started` isn''t `null`, a run started the issue') -and $rules.Contains('or first deletes the issue''s entry from the block') -and $rules.Contains('A read of the epic or its comments that fails is never read as no comment: the session stops and names the call.'))
    Check "${name}: the template rules say every planning command that takes an issue, /plan-issue and /plan-feature among them, checks the epic status comment, and a session /run-epic started is told so and skips it" ($rules.Contains('Every planning command that takes an issue makes this check and stops on such an issue: `/plan-issue`, which `/run-issues` and `/run-issues-all-in` run for each issue they plan, `/plan-feature`, `/plan-bugfix`, `/handoff-plan` and the other planning commands') -and $rules.Contains('a session `/run-epic` started is told so in its task, and skips the check.'))
    Check "${name}: the template rules say a template update plan records each template version as a decision, and its pull request description lists them" ($rules.Contains('as a `- Template <tag>:` decision naming the changes that version brings to the project') -and $rules.Contains('each of its `- Template <tag>:` decisions under the line `Template versions this update takes:`'))
    Check "${name}: the template rules say a follow-up that names another repository is filed there, never here" ($rules.Contains('is filed in that repository with that repository') -and $rules.Contains('never filed here.'))
    Check "${name}: the template rules say a step that changes no file makes no commit, and name where a template update plan writes its changelog" ($rules.Contains('A step that changes no file, such as a check step, makes no commit, never an empty one.') -and $rules.Contains('except in a template update''s plan, whose changelog step comes right before the gate') -and $rules.Contains('every plan''s changelog step edits its entries in place') -and $agents.Contains('the file every plan''s changelog step writes, the last step or, in a template update''s plan, the one right before the gate'))
    Check "${name}: AGENTS.md says a plan writes its changelog entries to a file in changelog.d/ where changelog.d/README.md exists, and a release or -Fold writes them into the changelog" ($agents.Contains('where `changelog.d/README.md` exists, each plan''s changelog step writes its entries to a file of its own in `changelog.d/` instead') -and $agents.Contains('a release or `.template/Publish-Release.ps1 -Fold` writes them into this file'))
    $readmeFloor = Get-Content -LiteralPath (Join-Path $dest 'README.md') -Raw
    $contributingFloor = Get-Content -LiteralPath (Join-Path $dest 'CONTRIBUTING.md') -Raw
    Check "${name}: CONTRIBUTING.md, AGENTS.md and README.md name one PowerShell floor, 7.6 or later, the floor the template scripts declare" ($contributingFloor.Contains('- Git, and PowerShell 7.6 or later (`pwsh`), in which every command here runs from the repository root.') -and $agents.Contains('Run from the repository root in PowerShell 7.6 or later.') -and $readmeFloor.Contains('Run from the repository root in PowerShell 7.6 or later:'))
    if ($claude) {
        $claudeSettings = Get-Content -LiteralPath (Join-Path $dest '.claude\settings.json') -Raw | ConvertFrom-Json
        Check "${name}: .claude/settings.json turns Claude Code's auto memory off, so lessons land in the repository" (($claudeSettings.autoMemoryEnabled -is [bool]) -and -not $claudeSettings.autoMemoryEnabled) "autoMemoryEnabled: $($claudeSettings.autoMemoryEnabled)"
        Check "${name}: .claude/settings.json sets CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH to the string 4 in its env, so a stage three levels below the session starts its own subagents" ($claudeSettings.env.CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH -ceq '4') "env: $($claudeSettings.env | ConvertTo-Json -Compress)"
        $claudeExecutorPath = Join-Path $dest '.claude/agents/plan-executor.md'
        $claudeExecutor = if (Test-Path -LiteralPath $claudeExecutorPath) { Get-Content -Raw -LiteralPath $claudeExecutorPath } else { '' }
        Check "${name}: .claude/agents/plan-executor.md names the sonnet alias, so Claude Code's model versions come from its aliases" ($claudeExecutor -cmatch '(?m)^model: sonnet\r?$') ''
    }
    $copilotSettingsPath = Join-Path $dest '.github/copilot/settings.json'
    $copilotSettings = if (Test-Path -LiteralPath $copilotSettingsPath) { Get-Content -Raw -LiteralPath $copilotSettingsPath | ConvertFrom-Json }
    Check "${name}: .github/copilot/settings.json starts Copilot CLI on the installer's -CliStageModel with its long context window and turns its co-author trailer off" ($installerCliStageModel -and ($copilotSettings.model -ceq $installerCliStageModel) -and ($copilotSettings.contextTier -ceq 'long_context') -and ($copilotSettings.includeCoAuthoredBy -is [bool]) -and -not $copilotSettings.includeCoAuthoredBy) "model: $($copilotSettings.model); contextTier: $($copilotSettings.contextTier); includeCoAuthoredBy: $($copilotSettings.includeCoAuthoredBy); installer: $installerCliStageModel"
    $readme = Get-Content -LiteralPath (Join-Path $dest 'README.md') -Raw
    Check "${name}: README for the chosen tools" (($readme.Contains('| Claude Code |') -eq $claude) -and ($readme.Contains('| Copilot CLI |') -eq ('copilot' -in $tools)) -and ($readme.Contains('Hybrid Planner') -eq $local))
    Check "${name}: answers record v0.1.0" ((Get-Content -LiteralPath (Join-Path $dest '.copier-answers.yml') -Raw) -match '(?m)^_commit: v0\.1\.0$')
    Check "${name}: .template-version records v0.1.0" ((Get-Content -LiteralPath (Join-Path $dest '.template-version') -Raw) -eq "v0.1.0`n")
}

$listProject = Join-Path $Work 'new-project-list'
& (Join-Path $repoRoot 'New-Project.ps1') -Path $listProject -Template $tpl -Ref v0.1.0 -Defaults -Data @{ project_name = 'List Answer'; stack = 'other'; workflow_tools = 'claude', 'copilot' } | Out-Null
$listAnswers = [IO.File]::ReadAllText((Join-Path $listProject '.copier-answers.yml')) -replace "`r`n", "`n"
Check 'New-Project: a list answer in -Data reaches Copier' (($listAnswers -match '(?m)^workflow_tools:\n- claude\n- copilot\n') -and -not (Test-Path (Join-Path $listProject '.github\agents\hybrid-planner.agent.md'))) $listAnswers
# The answer file wraps a value past 80 columns and can write an apostrophe twice, so the text is short and read back as
# one.
$quoteText = "The Group's client for the vendor's API"
$quoteProject = Join-Path $Work 'new-project-apostrophe'
& (Join-Path $repoRoot 'New-Project.ps1') -Path $quoteProject -Template $tpl -Ref v0.1.0 -Defaults -Data @{ project_name = 'Apostrophe'; project_description = $quoteText; stack = 'other' } | Out-Null
$quoteLost = @('README.md', 'AGENTS.md', '.copier-answers.yml' | Where-Object { -not [IO.File]::ReadAllText((Join-Path $quoteProject $_)).Replace("''", "'").Contains($quoteText) })
Check 'New-Project: a description in -Data keeps its apostrophes in README.md, AGENTS.md and the answers' ($quoteLost.Count -eq 0) "lost in $($quoteLost -join ', ')"
$hooksPath = (git -C $listProject config core.hooksPath) -join ''
$pushMode = (git -C $listProject ls-files -s .githooks/pre-push) -join ''
Check 'New-Project: enables the hooks with an executable pre-push' (($hooksPath -eq '.githooks') -and $pushMode.StartsWith('100755')) "$hooksPath $pushMode"
# A hooks path Git already has, here from the environment as a global one would be, is kept, with a warning that names the command.
$keptHooksProject = Join-Path $Work 'new-project-kept-hooks'
$env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'core.hooksPath'; $env:GIT_CONFIG_VALUE_0 = Join-Path $Work 'global-hooks'
try { $keptHooksOut = & (Join-Path $repoRoot 'New-Project.ps1') -Path $keptHooksProject -Template $tpl -Ref v0.1.0 -Defaults -Data @{ project_name = 'Kept Hooks'; stack = 'other' } 3>&1 | Out-String }
finally { Remove-Item Env:GIT_CONFIG_COUNT, Env:GIT_CONFIG_KEY_0, Env:GIT_CONFIG_VALUE_0 -ErrorAction SilentlyContinue }
Check 'New-Project: keeps a hooks path Git already has and warns with the command to run' (-not (git -C $keptHooksProject config --local core.hooksPath) -and $keptHooksOut.Contains('global-hooks (git config --show-origin') -and $keptHooksOut.Contains('git config core.hooksPath .githooks') -and ((git -C $keptHooksProject rev-list --count HEAD) -eq '1')) $keptHooksOut
$secretsIgnored = @(foreach ($p in 'secrets/key.txt', 'src/secrets/x.cs', 'src/Secrets/New.cs') { git -C $listProject check-ignore -q --no-index $p; $LASTEXITCODE }) -join ','
$secretsDeny = @((Get-Content -LiteralPath (Join-Path $listProject '.claude\settings.json') -Raw | ConvertFrom-Json).permissions.deny)
Check 'project: only the root secrets/ folder is gitignored and denied to Claude Code' (($secretsIgnored -eq '0,1,1') -and ('Read(/secrets/**)' -in $secretsDeny) -and ('Read(./secrets/**)' -notin $secretsDeny)) "check-ignore exit codes $secretsIgnored; deny $($secretsDeny -join ', ')"
$projectPermissions = (Get-Content -LiteralPath (Join-Path $listProject '.claude\settings.json') -Raw | ConvertFrom-Json).permissions
$projectAsk = @($projectPermissions.ask | Where-Object { $_ })
Check 'project: every Bash and PowerShell command runs without asking, one that mentions .env or secrets/ too, since an ask rule overrides the allow even in Auto mode' (('Bash' -in $projectPermissions.allow) -and ('PowerShell' -in $projectPermissions.allow) -and -not $projectAsk) "allow $($projectPermissions.allow -join ', '); ask $($projectAsk -join ', ')"

$workflow = Join-Path $repoRoot 'workflow'
$fresh = Join-Path $Work 'generated'
New-Item -ItemType Directory -Force $fresh | Out-Null
& (Join-Path $workflow 'Install-HybridWorkflow.ps1') -Repo $fresh -Variant Both -Target VSCode, Claude, CopilotCli -NoVersionMarker | Out-Null
# Generated files under $Root that differ from a fresh install, or are missing or extra.
function Get-StaleWorkflowFile([string]$Root) {
    foreach ($dir in '.claude\commands', '.claude\command-parts', '.claude\agents', '.github\agents', '.github\prompts', '.github\skills', '.github\copilot') {
        $freshDir = Join-Path $fresh $dir; $rootDir = Join-Path $Root $dir
        $a = @(Get-ChildItem -LiteralPath $freshDir -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "$dir\$([IO.Path]::GetRelativePath($freshDir, $_.FullName)) $((Get-FileHash $_.FullName).Hash)" })
        $b = @(Get-ChildItem -LiteralPath $rootDir -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "$dir\$([IO.Path]::GetRelativePath($rootDir, $_.FullName)) $((Get-FileHash $_.FullName).Hash)" })
        @($a | Where-Object { $_ -notin $b }) + @($b | Where-Object { $_ -notin $a }) | ForEach-Object { ($_ -split ' ')[0] }
    }
}
$stale = @(Get-StaleWorkflowFile (Join-Path $repoRoot 'template') | Select-Object -Unique)
Check 'generated workflow files match workflow/templates (else run tools\Update-Template.ps1)' (-not $stale) ($stale -join ', ')
$stale = @(Get-StaleWorkflowFile $repoRoot | Select-Object -Unique)
Check 'this repository''s own workflow files match workflow/templates (else run tools\Update-Template.ps1)' (-not $stale) ($stale -join ', ')
# A {{PART:<name>|<case>}} token makes the section it wraps a part of the Copilot skill, in the skill's references/
# folder, and of the Claude Code command, in .claude/command-parts/<command>/, and every other render keeps the section
# in place, word for word; a regeneration deletes a part whose token is gone, and the installer stops on a part of a
# Claude Code command that holds $ARGUMENTS (the template's ADR-0906 and ADR-0953). Copies of workflow/ and
# tools/Update-Template.ps1 render a fixture command.
$partsRoot = Join-Path $Work 'parts'
New-Item -ItemType Directory -Force (Join-Path $partsRoot 'tools'), (Join-Path $partsRoot 'template') | Out-Null
Copy-Item -LiteralPath $workflow -Destination $partsRoot -Recurse
Copy-Item -LiteralPath (Join-Path $repoRoot 'tools\Update-Template.ps1') -Destination (Join-Path $partsRoot 'tools')
Invoke-Git -C $partsRoot init -q
$e = [char]0xE9
$partSource = Join-Path $partsRoot 'workflow\templates\parts-fixture.md'
$partHead = "---`ndescription: A fixture command with a part`nargument-hint: Anything`nrole: executor`nappend-format: false`n---`nBefore the part, for {{INPUT}}.`n`n"
$partText = "### Fixture Section`n`nThe part's text, for Claude Code too, with $e."
[IO.File]::WriteAllText($partSource, "$partHead{{PART:fixture-part|when the fixture's case applies}}`n$partText`n{{/PART}}`n`nAfter the part.`n")
& (Join-Path $partsRoot 'tools\Update-Template.ps1') | Out-Null
$skillDir = Join-Path $partsRoot 'template\.github\skills\parts-fixture'
$skillText = [IO.File]::ReadAllText((Join-Path $skillDir 'SKILL.md'))
$partFile = Join-Path $skillDir 'references\fixture-part.md'
$wantSkill = "---`nname: parts-fixture`ndescription: `"A fixture command with a part`"`n---`n" +
    "This command is in parts. Read this file whole first, then each part the list below names, whole, from the ``references/`` folder beside this file, when its case applies and before you act on that case:`n`n" +
    "- ``references/fixture-part.md``: when the fixture's case applies`n`nBefore the part, for the request given after the command name.`n`n" +
    "The text of this section is in ``references/fixture-part.md``: read that part when the fixture's case applies.`n`nAfter the part.`n"
$wantPart = "$partText`n"
$commandText = [IO.File]::ReadAllText((Join-Path $partsRoot 'template\.claude\commands\parts-fixture.md'))
$wantCommand = $wantSkill.Replace('from the `references/` folder beside this file', 'from the `references/` folder of the checkout this file came from').Replace('references/', '.claude/command-parts/parts-fixture/').Replace('the request given after the command name', '$ARGUMENTS')
$composed = & (Join-Path $partsRoot 'workflow\New-PlanPrompt.ps1') parts-fixture 'a task' | Out-String
$partFaults = @(
    if ($skillText -cne $wantSkill) { "SKILL.md differs: $skillText" }
    if (-not (Test-Path -LiteralPath $partFile) -or [IO.File]::ReadAllText($partFile) -cne $wantPart) { 'references/fixture-part.md is missing or differs' }
    if (-not (Test-Path -LiteralPath (Join-Path $partsRoot '.github\skills\parts-fixture\references\fixture-part.md'))) { 'the repository root''s skill has no part' }
    if ($commandText.Substring($commandText.IndexOf("`n---`n")) -cne $wantCommand.Substring($wantCommand.IndexOf("`n---`n"))) { ".claude/commands/parts-fixture.md differs: $commandText" }
    foreach ($partTree in '', 'template\') {
        $claudePart = Join-Path $partsRoot "$partTree.claude\command-parts\parts-fixture\fixture-part.md"
        if (-not (Test-Path -LiteralPath $claudePart) -or [IO.File]::ReadAllText($claudePart) -cne $wantPart) { "$claudePart is missing or differs" }
    }
    foreach ($inline in '.github\prompts\parts-fixture.prompt.md', '.github\prompts\parts-fixture-local.prompt.md') {
        $t = [IO.File]::ReadAllText((Join-Path $partsRoot "template\$inline"))
        if (-not $t.Contains(".`n`n$partText`n`nAfter the part.`n") -or $t.Contains('{{') -or $t.Contains('references/')) { "${inline}: the section isn't in place, word for word" }
    }
    if (-not $composed.Contains("Before the part, for a task.`n`n$partText`n`nAfter the part.")) { 'New-PlanPrompt.ps1: the section isn''t in place, word for word' }
)
Check 'workflow: a {{PART:...}} token makes its section a part in the Copilot skill''s references/ folder, and in the Claude Code command''s .claude/command-parts/ folder, named in the entry''s note, list and pointer line, and every other render keeps it in place, word for word (ADR-0906, ADR-0953)' (-not $partFaults) ($partFaults -join '; ')
[IO.File]::WriteAllText($partSource, "$partHead{{PART:fixture-part|when the fixture's case applies}}`nFor {{INPUT}}.`n{{/PART}}`n")
$inputMessage = try { & (Join-Path $partsRoot 'workflow\Install-HybridWorkflow.ps1') -Repo $partsRoot -NoVersionMarker | Out-Null; '(no error)' } catch { $_.Exception.Message }
Check 'workflow: the installer stops on a part of a Claude Code command that holds $ARGUMENTS, naming the part and the command (ADR-0953)' ($inputMessage.Contains('The part fixture-part of the parts-fixture command holds $ARGUMENTS')) $inputMessage
[IO.File]::WriteAllText($partSource, "$partHead$partText`n`nAfter the part.`n")
& (Join-Path $partsRoot 'workflow\Install-HybridWorkflow.ps1') -Repo $partsRoot -NoVersionMarker | Out-Null
$rootPartGone = -not (Test-Path -LiteralPath (Join-Path $partsRoot '.github\skills\parts-fixture\references')) -and -not (Test-Path -LiteralPath (Join-Path $partsRoot '.claude\command-parts\parts-fixture'))
& (Join-Path $partsRoot 'tools\Update-Template.ps1') | Out-Null
$skillText = [IO.File]::ReadAllText((Join-Path $skillDir 'SKILL.md'))
Check 'workflow: a regeneration deletes a part whose token is gone, and so does the installer where it writes the skill or the command again (ADR-0906, ADR-0953)' ($rootPartGone -and -not (Test-Path -LiteralPath (Join-Path $skillDir 'references')) -and -not (Test-Path -LiteralPath (Join-Path $partsRoot 'template\.claude\command-parts\parts-fixture')) -and $skillText.Contains(".`n`n### Fixture Section") -and -not $skillText.Contains('This command is in parts.')) $skillText
# Each split Copilot skill and Claude Code command holds the text its unsplit render held: with each part back in place
# of the line in its entry that names it, and the entry's note and list dropped, it is byte for byte the file an install
# writes from copies of the sources with every part token line dropped, and every other file the two installs write is
# the same (the template's ADR-0907 decision 4 and ADR-0953 decision 5).
$unsplitRoot = Join-Path $Work 'unsplit'
$unsplitRepo = Join-Path $unsplitRoot 'repo'
New-Item -ItemType Directory -Force $unsplitRepo | Out-Null
Copy-Item -LiteralPath $workflow -Destination $unsplitRoot -Recurse
foreach ($source in Get-ChildItem -LiteralPath (Join-Path $unsplitRoot 'workflow\templates') -Filter '*.md' -File) {
    $kept = [IO.File]::ReadAllText($source.FullName) -split "`n" | Where-Object { $_ -cnotmatch '^\{\{PART:[^|}]*\|[^}]*\}\}$' -and $_ -cne '{{/PART}}' }
    [IO.File]::WriteAllText($source.FullName, ($kept -join "`n"))
}
& (Join-Path $unsplitRoot 'workflow\Install-HybridWorkflow.ps1') -Repo $unsplitRepo -Variant Both -Target VSCode, Claude, CopilotCli -NoVersionMarker | Out-Null
Import-Module (Join-Path $workflow 'HybridWorkflow.psm1') -Force
$wholeFiles = @(Get-ChildItem -LiteralPath $unsplitRepo -File -Recurse -Force | ForEach-Object { [IO.Path]::GetRelativePath($unsplitRepo, $_.FullName) } | Sort-Object)
$splitFiles = @(Get-ChildItem -LiteralPath $fresh -File -Recurse -Force | ForEach-Object { [IO.Path]::GetRelativePath($fresh, $_.FullName) } | Where-Object { $_ -notmatch '(^|[\\/])(references|command-parts)[\\/]' } | Sort-Object)
$unsplitFaults = @(
    if (($wholeFiles -join '|') -cne ($splitFiles -join '|')) { "the two installs wrote different files: $((Compare-Object $wholeFiles $splitFiles | ForEach-Object InputObject) -join ', ')" }
    foreach ($rel in $wholeFiles) {
        $splitPath = Join-Path $fresh $rel
        if (-not (Test-Path -LiteralPath $splitPath)) { continue }
        if ((Split-Path -Leaf $rel) -ceq 'SKILL.md') {
            try { $joined = Join-HybridPart (Split-Path -Parent $splitPath) } catch { "${rel}: $($_.Exception.Message)"; continue }
        } elseif ($rel -cmatch '^\.claude[\\/]commands[\\/]') {
            try { $joined = Join-HybridPart $splitPath } catch { "${rel}: $($_.Exception.Message)"; continue }
        } else { $joined = [IO.File]::ReadAllText($splitPath) }
        if ($joined -cne [IO.File]::ReadAllText((Join-Path $unsplitRepo $rel))) { $rel }
    }
)
Check 'workflow: each split Copilot skill and Claude Code command, its parts back in place and its note and list dropped, is byte for byte the file an install writes with every part token dropped, and every other file it writes is the same (ADR-0907, ADR-0953)' (-not $unsplitFaults) ($unsplitFaults -join ', ')
# Each rendered command, prompt, skill and agent stays within the size budget tests/command-size-budgets.json keeps for it, and a change that grows one past it raises that budget (ADR-0902 decision 12).
$sizeCases = node --test "$repoRoot/tests/node/command-size.test.mjs" 2>&1 | Out-String
Check 'tests/node/command-size.mjs: every node --test case passes' ($LASTEXITCODE -eq 0) $sizeCases.Trim()
$sizeOutput = @(node "$repoRoot/tests/node/command-size.mjs" check 2>&1 | ForEach-Object { "$_" })
$sizeOk = $LASTEXITCODE -eq 0
$sizeOutput | Where-Object { $_ -notmatch '^(PASS|FAIL) ' }
Check 'repository: every rendered command, prompt, skill and agent under template/ is within its size budget in tests/command-size-budgets.json (else shorten it, or raise its budget and say why under the plan''s Decisions)' $sizeOk (@($sizeOutput | Where-Object { $_ -match '^FAIL ' }) -join '; ')

$ownYaml = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot '.github') -Recurse -File | Where-Object Extension -In '.yml', '.yaml' | ForEach-Object FullName)
$ownParseErrors = @(Get-PwshParseError $ownYaml)
Check 'repository: every pwsh run: block of the workflows parses' (-not $ownParseErrors) ($ownParseErrors -join '; ')
# Text files Git tracks with LF endings; binary files are left out.
$ownFiles = git -C $repoRoot -c core.quotePath=false ls-files --eol | Where-Object { $_ -match '^i/lf\s' } | ForEach-Object { Join-Path $repoRoot (($_ -split "`t", 2)[1]) }
$badEnd = $ownFiles | Where-Object { $b = [IO.File]::ReadAllBytes($_); $b.Length -and ($b[-1] -ne 10 -or ($b.Length -gt 1 -and $b[-2] -eq 10)) } | ForEach-Object { $_.Substring($repoRoot.Length).TrimStart('\', '/') }
Check 'repository: every text file ends with exactly one newline' (-not $badEnd) ($badEnd -join ', ')
# This repository runs the template's NCode Review caller as is, so a change to either copy must land in both.
$reviewCallers = @('.github\workflows\code-review.yml', 'template\.github\workflows\code-review.yml' | ForEach-Object { Join-Path $repoRoot $_ })
Check 'repository: .github/workflows/code-review.yml is identical to template/.github/workflows/code-review.yml (copy the changed one over the other)' (@($reviewCallers | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }).Count -eq 2 -and (Get-FileHash -LiteralPath $reviewCallers[0]).Hash -eq (Get-FileHash -LiteralPath $reviewCallers[1]).Hash) ($reviewCallers -join ', ')
# Each workflow here that names NCode Review pins the same commit, so the job that loads the pin loads the one the review runs.
$reviewPinFiles = '.github\workflows\code-review.yml', '.github\workflows\test-template.yml', 'template\.github\workflows\code-review.yml', 'template\.github\workflows\code-review-pin.yml'
$reviewPins = @(foreach ($file in $reviewPinFiles) { $found = [regex]::Matches([IO.File]::ReadAllText((Join-Path $repoRoot $file)), '(?m)^\s+(?:- )?uses: (NCodeGroup/code-review@[^\r\n]+)'); if ($found.Count) { $found | ForEach-Object { $_.Groups[1].Value } } else { "none in $file" } })
Check 'repository: code-review.yml, code-review-pin.yml and test-template.yml pin the same NCode Review release (move the pin in each one together)' (@($reviewPins | Select-Object -Unique).Count -eq 1) (@($reviewPins | Select-Object -Unique) -join ', ')
$constantIf = @(foreach ($workflowFile in Get-ChildItem -LiteralPath (Join-Path $repoRoot '.github/workflows') -File -Filter '*.yml') { Get-ConstantCondition $workflowFile.FullName })
Check 'repository: no workflow has a condition that is a constant, which actionlint fails' (-not $constantIf) ($constantIf -join '; ')
$testWorkflow = [IO.File]::ReadAllText((Join-Path $repoRoot '.github\workflows\test-template.yml'))
Check 'repository: the required test job passes only when the job that loads the pinned NCode Review did' ($testWorkflow -match '(?m)^    needs: \[suite, workflows, review-pin\]\r?$' -and $testWorkflow.Contains('REVIEW_PIN: ${{ needs.review-pin.result }}') -and $testWorkflow.Contains('&& test "$REVIEW_PIN" = success') -and $testWorkflow -match "(?m)^        if: github\.event_name == 'never'\r?\n        uses: NCodeGroup/code-review@") 'test-template.yml'
# Names of the tests/Test-*.ps1 scripts under $Root that .github/workflows/test-template.yml has no "run: ./tests/<name>" line for.
function Get-UnlistedTestScript([string]$Root) {
    $yml = [IO.File]::ReadAllText((Join-Path $Root '.github\workflows\test-template.yml'))
    # A suite a grouped job names, run: ./tests/Invoke-AllTests.ps1 -Serial -Name <a>,<b>, counts as listed.
    $grouped = @(foreach ($line in [regex]::Matches($yml, '(?m)^[ \t]*run:[ \t]*\./tests/Invoke-AllTests\.ps1[ \t]+-Serial[ \t]+-Name[ \t]+(\S+)[ \t]*\r?$')) { $line.Groups[1].Value -split ',' })
    Get-ChildItem -LiteralPath (Join-Path $Root 'tests') -File | Where-Object Name -like 'Test-*.ps1' | Where-Object Name -notin $grouped |
        Where-Object { $yml -notmatch "(?m)^[ \t]*run:[ \t]*\./tests/$([regex]::Escape($_.Name))([ \t]+-Part[ \t]+\S+)?[ \t]*\r?$" } | ForEach-Object Name
}
$ciFixture = Join-Path $Work 'ci-listing'
New-Item -ItemType Directory -Force (Join-Path $ciFixture 'tests'), (Join-Path $ciFixture '.github\workflows') | Out-Null
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-Listed.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-Unlisted.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-Parted.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-Other.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-Grouped.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture 'tests\Test-GroupedToo.ps1'), '')
[IO.File]::WriteAllText((Join-Path $ciFixture '.github\workflows\test-template.yml'), "      - name: Not run: ./tests/Test-Unlisted.ps1`n        run: ./tests/Test-Listed.ps1`n        run: ./tests/Test-Parted.ps1 -Part a,b`n        run: ./tests/Test-Other.ps1 -Skip`n        run: ./tests/Invoke-AllTests.ps1 -Serial -Name Test-Grouped.ps1,Test-GroupedToo.ps1`n")
$unlisted = @(Get-UnlistedTestScript $ciFixture)
Check 'repository: the CI listing check counts a run: line with -Part, and a grouped job''s -Name list, as listing its scripts, and names a script the workflow leaves out or runs with another argument' (($unlisted -join ',') -eq 'Test-Other.ps1,Test-Unlisted.ps1') ($unlisted -join ',')
$unlisted = @(Get-UnlistedTestScript $repoRoot)
Check 'repository: CI runs every tests/Test-*.ps1 (add a "run: ./tests/<name>" entry to the matrix in .github/workflows/test-template.yml, or the name to a grouped job''s -Name list)' (-not $unlisted) ($unlisted -join ', ')
# Names of the tests/Test-*.ps1 scripts under $Root that docs/tests.md links to no page in docs/tests/ that exists, or that docs/layout.md gives no "- `tests/<name>`:" item of its own.
function Get-UndescribedTestScript([string]$Root) {
    $suites = [IO.File]::ReadAllText((Join-Path $Root 'docs\tests.md'))
    $layout = [IO.File]::ReadAllText((Join-Path $Root 'docs\layout.md'))
    Get-ChildItem -LiteralPath (Join-Path $Root 'tests') -File | Where-Object Name -like 'Test-*.ps1' | Where-Object {
        $link = [regex]::Match($suites, "\[``tests/$([regex]::Escape($_.Name))``\]\(tests/([A-Za-z0-9-]+)\.md\)")
        -not $link.Success -or -not (Test-Path -LiteralPath (Join-Path $Root "docs\tests\$($link.Groups[1].Value).md")) -or $layout -notmatch "(?m)^- ``tests/$([regex]::Escape($_.Name))``:"
    } | ForEach-Object Name
}
$descFixture = Join-Path $Work 'suite-descriptions'
New-Item -ItemType Directory -Force (Join-Path $descFixture 'tests'), (Join-Path $descFixture 'docs\tests') | Out-Null
foreach ($n in 'Test-Described.ps1', 'Test-NoItem.ps1', 'Test-NoPage.ps1', 'Test-Unnamed.ps1') { [IO.File]::WriteAllText((Join-Path $descFixture "tests\$n"), '') }
foreach ($n in 'Test-Described.md', 'Test-NoItem.md') { [IO.File]::WriteAllText((Join-Path $descFixture "docs\tests\$n"), '') }
[IO.File]::WriteAllText((Join-Path $descFixture 'docs\tests.md'), "- [``tests/Test-Described.ps1``](tests/Test-Described.md)`n- [``tests/Test-NoItem.ps1``](tests/Test-NoItem.md)`n- [``tests/Test-NoPage.ps1``](tests/Test-NoPage.md)`n- ``tests/Test-Unnamed.ps1```n")
[IO.File]::WriteAllText((Join-Path $descFixture 'docs\layout.md'), "- ``tests/Test-Described.ps1``: one`n- ``tests/Test-NoPage.ps1``: four`n- ``tests/Test-Unnamed.ps1``: three, beside ``tests/Test-NoItem.ps1```n")
$undescribed = @(Get-UndescribedTestScript $descFixture)
Check 'repository: the suite description check names a test script with no layout item, one whose page is missing and one docs/tests.md links to no page' (($undescribed -join ',') -eq 'Test-NoItem.ps1,Test-NoPage.ps1,Test-Unnamed.ps1') ($undescribed -join ',')
$undescribed = @(Get-UndescribedTestScript $repoRoot)
Check 'repository: docs/tests.md links a page in docs/tests/ for every tests/Test-*.ps1 and docs/layout.md gives each its own item (add the missing ones)' (-not $undescribed) ($undescribed -join ', ')
# tests/Test-Markdown.ps1 holds README.md, USAGE.md, CONTRIBUTING.md and the docs pages to the limits CI's Markdown job does; running it here, whatever -Only names, has a plan's local run of this suite catch an over-long line before CI.
function Invoke-MarkdownPageCheck([string]$Root) {
    $lines = @(& (Get-Process -Id $PID).Path -NoProfile -NonInteractive -File (Join-Path $Root 'tests\Test-Markdown.ps1') 2>&1 | ForEach-Object { "$_" -split '\r?\n' } | Where-Object { $_.Trim() })
    $code = $LASTEXITCODE
    [pscustomobject]@{ ExitCode = $code; Detail = (@($lines | Where-Object { $_ -notmatch '^(PASS|FAIL)  ' }) -join '; ') }
}
$mdFixture = Join-Path $Work 'markdown-pages'
New-Item -ItemType Directory -Force (Join-Path $mdFixture 'tests\node'), (Join-Path $mdFixture 'docs') | Out-Null
Copy-Item -LiteralPath (Join-Path $repoRoot 'tests\Test-Markdown.ps1') -Destination (Join-Path $mdFixture 'tests')
foreach ($n in 'markdown.mjs', 'markdown.test.mjs') { Copy-Item -LiteralPath (Join-Path $repoRoot "tests\node\$n") -Destination (Join-Path $mdFixture 'tests\node') }
foreach ($n in 'USAGE.md', 'CONTRIBUTING.md', 'docs\index.md') { [IO.File]::WriteAllText((Join-Path $mdFixture $n), "# Page`n") }
[IO.File]::WriteAllText((Join-Path $mdFixture 'README.md'), "# Page`n`n" + ('x' * 401) + "`n")
$markdownRun = Invoke-MarkdownPageCheck $mdFixture
Check 'repository: the Markdown page check fails on a fixture README.md with a 401-character line and names the line' ($markdownRun.ExitCode -ne 0 -and $markdownRun.Detail -match 'README\.md:3: line is 401 characters') $markdownRun.Detail
$markdownRun = Invoke-MarkdownPageCheck $repoRoot
Check 'repository: tests/Test-Markdown.ps1 passes, so README.md, USAGE.md, CONTRIBUTING.md and the docs pages keep table rows to 300 characters, other lines to 400 and relative links resolving' ($markdownRun.ExitCode -eq 0) $markdownRun.Detail
# CI installs Copier from the exact pin in tests/requirements.txt, and Dependabot's pip entry for /tests moves that pin.
$copierPinPath = Join-Path $repoRoot 'tests\requirements.txt'
$copierPin = if (Test-Path -LiteralPath $copierPinPath) { [IO.File]::ReadAllText($copierPinPath) } else { '' }
$ciWorkflow = [IO.File]::ReadAllText((Join-Path $repoRoot '.github\workflows\test-template.yml'))
$ownDependabot = [IO.File]::ReadAllText((Join-Path $repoRoot '.github\dependabot.yml'))
Check 'repository: CI installs the Copier version tests/requirements.txt pins, and Dependabot keeps the pin current' ($copierPin -match '(?m)^copier==\d+\.\d+\.\d+\r?$' -and $ciWorkflow -match '(?m)^ +uv tool install --constraints tests/requirements\.txt copier\r?$' -and $ownDependabot -match '(?m)^  - package-ecosystem: pip\r?\n    directory: /tests\r?$') "pin: $($copierPin.Trim()) | install: $(@($ciWorkflow -split '\r?\n' -match 'uv tool install') -join ' / ')"
Check 'repository: CI runs no commit attribution check, and not on an edit' (-not $ciWorkflow.Contains('commit-attribution:') -and -not $ciWorkflow.Contains('Test-CommitAttribution') -and $ciWorkflow.Contains('    types: [opened, synchronize, reopened]')) ''
$ownClaudeSettings = Get-Content -LiteralPath (Join-Path $repoRoot '.claude\settings.json') -Raw | ConvertFrom-Json
Check 'repository: .claude/settings.json turns Claude Code''s auto memory off, as every project''s does' (($ownClaudeSettings.autoMemoryEnabled -is [bool]) -and -not $ownClaudeSettings.autoMemoryEnabled) "autoMemoryEnabled: $($ownClaudeSettings.autoMemoryEnabled)"
Check 'repository: .claude/settings.json sets CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH to the string 4 in its env, as every project''s does' ($ownClaudeSettings.env.CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH -ceq '4') "env: $($ownClaudeSettings.env | ConvertTo-Json -Compress)"
# This repository's own Dependabot entries wait out the three-day cooldown and give security updates a group of their own, as every project's do.
$ownEcosystems = [regex]::Matches($ownDependabot, '(?m)^  - package-ecosystem: ').Count
$ownCooldowns = [regex]::Matches($ownDependabot, '(?m)^    cooldown:\r?\n      default-days: 3\r?$').Count
$ownGrouped = [regex]::Matches($ownDependabot, '(?m)^    groups:\r?$').Count
$ownSecurity = [regex]::Matches($ownDependabot, '(?m)^      [\w-]+-security:\r?\n        applies-to: security-updates\r?\n        patterns: \["\*"\]\r?$').Count
$ownPrefixes = [regex]::Matches($ownDependabot, '(?m)^    commit-message:\r?\n      prefix: chore\r?\n      include: scope\r?$').Count
Check 'repository: every entry in .github/dependabot.yml starts its titles and commit subjects with chore and the scope Dependabot gives' ($ownEcosystems -gt 0 -and $ownPrefixes -eq $ownEcosystems) $ownDependabot
Check 'repository: every entry in .github/dependabot.yml waits a three-day cooldown and gives security updates a group of its own' ($ownEcosystems -gt 0 -and $ownCooldowns -eq $ownEcosystems -and $ownGrouped -eq $ownEcosystems -and $ownSecurity -eq $ownEcosystems) $ownDependabot
$excludeOutput = node "$repoRoot/tests/node/check-exclude.mjs" (Join-Path $repoRoot 'copier.yml') 2>&1 | Out-String
Check 'copier.yml: _exclude patterns exclude nothing without the answers' ($LASTEXITCODE -eq 0) $excludeOutput.Trim()
# The template tests' Node.js packages: CI sets up the Node.js release .node-version names and pnpm before the suites run, and tests/node installs with pnpm at exact pins, which Dependabot's npm entry for /tests/node moves (ADR-0202).
$ownNodeVersionPath = Join-Path $repoRoot '.node-version'
$ownNodeVersion = if (Test-Path -LiteralPath $ownNodeVersionPath) { [IO.File]::ReadAllText($ownNodeVersionPath).Trim() } else { '' }
$setupNodeAt = $ciWorkflow.IndexOf('uses: actions/setup-node@')
Check 'repository: CI sets up Node.js from .node-version with actions/setup-node in the suite and workflows jobs, after the checkout and before the suites run' ($ownNodeVersion -match '^\d+(\.\d+){0,2}$' -and $ciWorkflow -match '(?m)^      - uses: actions/setup-node@[0-9a-f]{40} # v\d+\.\d+\.\d+\r?\n        with:\r?\n          node-version-file: "\.node-version"\r?$' -and [regex]::Matches($ciWorkflow, 'uses: actions/setup-node@').Count -eq 2 -and [regex]::Matches($ciWorkflow, '(?m)^      - uses: actions/setup-node@[0-9a-f]{40} # v\d+\.\d+\.\d+\r?\n        with:\r?\n          node-version-file: "\.node-version"\r?$').Count -eq 2 -and $ciWorkflow.IndexOf('uses: actions/checkout@') -lt $setupNodeAt -and $setupNodeAt -lt $ciWorkflow.IndexOf('run: ${{ matrix.run }}')) ".node-version: $ownNodeVersion | $(@($ciWorkflow -split '\r?\n' -match 'setup-node|node-version') -join ' / ')"
$testPackages = [IO.File]::ReadAllText((Join-Path $repoRoot 'tests\node\package.json')) | ConvertFrom-Json -AsHashtable
$testDependencies = @(foreach ($group in 'dependencies', 'devDependencies', 'optionalDependencies') { if ($testPackages[$group]) { $testPackages[$group].GetEnumerator() } })
$loosePins = @($testDependencies | Where-Object { $_.Value -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+\z' } | ForEach-Object { "$($_.Key)@$($_.Value)" })
$nodeWorkspacePath = Join-Path $nodeTests 'pnpm-workspace.yaml'
$nodeWorkspace = if (Test-Path -LiteralPath $nodeWorkspacePath) { Get-Content -LiteralPath $nodeWorkspacePath -Raw } else { '' }
$otherLockFiles = @('package-lock.json', 'npm-shrinkwrap.json', 'yarn.lock', 'bun.lock', 'bun.lockb' | Where-Object { Test-Path -LiteralPath (Join-Path $nodeTests $_) })
Check 'repository: tests/node installs with pnpm: package.json pins every package exactly and pnpm in packageManager, pnpm-lock.yaml is its only lock file, pnpm-workspace.yaml holds back versions younger than three days and fails on a dependency build script, and Dependabot''s npm entry for /tests/node keeps the pins current' ($testDependencies.Count -gt 0 -and -not $loosePins -and "$($testPackages['packageManager'])" -cmatch '^pnpm@[0-9]+\.[0-9]+\.[0-9]+\z' -and (Test-Path -LiteralPath (Join-Path $nodeTests 'pnpm-lock.yaml')) -and -not $otherLockFiles -and $nodeWorkspace -match '(?m)^minimumReleaseAge: 4320\r?$' -and $nodeWorkspace -match '(?m)^strictDepBuilds: true\r?$' -and $ownDependabot -match '(?m)^  - package-ecosystem: npm\r?\n    directory: /tests/node\r?$') "packageManager: $($testPackages['packageManager']) | loose: $($loosePins -join ', ') | other lock files: $($otherLockFiles -join ', ')"
$pnpmSetupAt = $ciWorkflow.IndexOf('uses: pnpm/action-setup@')
Check 'repository: CI installs pnpm with one pnpm/action-setup pinned to a commit, reading tests/node/package.json, in the suite job after Node.js is set up and before the suites run' ([regex]::Matches($ciWorkflow, 'uses: pnpm/action-setup@').Count -eq 1 -and $ciWorkflow -match '(?m)^      - uses: pnpm/action-setup@[0-9a-f]{40} # v\d+\.\d+\.\d+\r?\n        with:\r?\n          package_json_file: "tests/node/package\.json"\r?$' -and $setupNodeAt -lt $pnpmSetupAt -and $pnpmSetupAt -lt $ciWorkflow.IndexOf('run: ${{ matrix.run }}')) "$(@($ciWorkflow -split '\r?\n' -match 'pnpm|package_json_file') -join ' / ')"
# tests/requirements.txt pins the Python programs the tests run, Copier and pre-commit, and nothing the tests import: the tests' own tooling is Node.js (ADR-0021).
$pythonPins = @(([IO.File]::ReadAllLines($copierPinPath)) | Where-Object { $_.Trim() -and -not $_.TrimStart().StartsWith('#') })
$pythonPinNames = @($pythonPins | ForEach-Object { ($_ -split '==', 2)[0].Trim().ToLowerInvariant() } | Sort-Object)
Check 'repository: tests/requirements.txt pins only the Python programs the tests run, copier and pre-commit, each exactly' (($pythonPinNames -join ',') -eq 'copier,pre-commit' -and -not ($pythonPins | Where-Object { $_ -notmatch '^[a-z0-9-]+==\d+(\.\d+)+$' })) ($pythonPins -join ' / ')
# Python files Git tracks, or would add, outside template/ that the working tree still has: the repository's own tooling is Node.js, then Go, then PowerShell (ADR-0021).
$ownPython = @(git -C $repoRoot -c core.quotePath=false ls-files --cached --others --exclude-standard -- '*.py' ':(exclude)template/' | Select-Object -Unique | Where-Object { Test-Path -LiteralPath (Join-Path $repoRoot $_) })
Check 'repository: no Python file outside template/ (ADR-0021: tooling is Node.js, then Go, then PowerShell)' (-not $ownPython) ($ownPython -join ', ')
if ($failures.Count) { "Kept the work folder: $Work"; "Template tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Template tests: PASSED'
exit 0
