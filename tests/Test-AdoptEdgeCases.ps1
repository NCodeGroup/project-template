<#
.SYNOPSIS
    Test adopting repositories with edge cases: a rollback, CI and a hooks path of their own, catch-all attributes,
    Copilot-only agents, a failing build, Node.js without build or test scripts, and a publish.yml of
    their own without a workflow_dispatch trigger, a library whose publish.yml doesn't call the release follow-ups,
    and a library whose publish.yml calls both.

.DESCRIPTION
    Adopts eight small fixture repositories from a tagged snapshot of the working tree, which
    tests/New-TemplateSnapshot.ps1 builds. They run apart from tests/Test-Adoption.ps1, which adopts the plain and
    scaffold fixtures, so a parallel tests/Invoke-AllTests.ps1 run ends sooner. Prints PASS or FAIL per check and exits
    1 on any failure. A library's kept publish.yml that doesn't call release-provenance.yml and raise-baseline.yml gets
    the warning Update-Project.ps1 prints, word for word (ADR-0151). A kept ci.yml without a workflow_call trigger and with a job that asks for id-token: write gets both of the update's ci.yml notes, and the template's own ci.yml gets neither.
    A repository whose own workflow runs on a release event gets Update-Project.ps1's note on SECURITY.md's immutable-releases paragraph (ADR-0028).
    A library whose kept AGENTS.md has no release line gets Update-Project.ps1's note with the one-line change to
    - release: tag+release; a library whose AGENTS.md the template writes, with release: tag+release, doesn't.
    A .NET repository named gaps gets a note naming Gaps, the name NCodeGroup's rule gives it (ADR-0045), and a Node.js repository named notes gets none.
    A repository whose own workflow runs CodeQL gets no codeql.yml and no follow-up to reconcile that workflow, and one without gets codeql.yml.
    A repository with a dev container of its own, a root .devcontainer.json, gets neither of the template's dev container
    files and no README note, and the report says so; one without gets both, and a note that points its own README.md to
    the dev container (ADR-0062).
    An adoption that adds codeql.yml prints the update's note on turning CodeQL's default setup off before the pull
    request merges, with the origin's commands, and one that keeps a CodeQL workflow of its own prints none.
    An adoption from the snapshot's URL, which Copier clones through its mirror, runs with COPIER_CACHE_DIR at an empty
    folder, which it must leave empty, and must put the variable back (#687).

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-adopt-edge-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-AdoptEdgeCases.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-adopt-edge-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
. (Join-Path $PSScriptRoot 'AdoptionFixtures.ps1')

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
New-Item -ItemType Directory -Force $Work | Out-Null
$tpl = Join-Path $Work 'template-repo'
$tplUrl = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl
$adopt = Join-Path $repoRoot 'Adopt-Project.ps1'

$broken = New-Fixture 'broken' @{
    'App.csproj'            = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net10.0</TargetFramework></PropertyGroup></Project>'
    'Directory.Build.props' = 'this is not xml'
} 'https://github.com/example/broken.git'
$brokenMessage = try { & $adopt -Path $broken -Template $tpl -Ref v0.1.0 -NoVerify | Out-Null } catch { $_.Exception.Message }
$brokenStatus = git -C $broken status --porcelain
$brokenCount = git -C $broken rev-list --count HEAD
Check 'broken: a failure after Copier rolls the repository back' ("$brokenMessage".Contains('rolled back') -and -not $brokenStatus -and -not (Test-Path -LiteralPath (Join-Path $broken '.copier-answers.yml')) -and $brokenCount -eq '1') "$brokenMessage | $brokenStatus | $brokenCount"

$ciExisting = New-Fixture 'ci-existing' @{
    'README.md'                   = "# Ci Existing`n"
    '.github/workflows/ci.yml'    = "name: CI`non:`n  push:`njobs:`n  codecov:`n    runs-on: ubuntu-latest`n    permissions:`n      id-token: write`n    steps:`n      - run: echo upload`n"
    '.github/workflows/frontend.yml' = "name: Frontend`n"
    '.github/workflows/publish.yml' = "name: Publish`non:`n  release:`n    types: [published]`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n        type: string`njobs: {}`n"
} 'https://github.com/example/ci-existing.git'
Invoke-Git -C $ciExisting config core.hooksPath .husky
$ciOut = & $adopt -Path $ciExisting -Template $tpl -Ref v0.1.0 -NoVerify 3>&1 | Out-String
Check 'ci-existing: keeps a hooks path of its own and warns with the command to run' ((((git -C $ciExisting config --local core.hooksPath) -join '') -eq '.husky') -and $ciOut.Contains('core.hooksPath is already .husky') -and $ciOut.Contains('git config core.hooksPath .githooks')) $ciOut
Check 'ci-existing: no reconcile follow-up when the repository already had ci.yml' (-not $ciOut.Contains('reconcile .github/workflows')) $ciOut
Check 'ci-existing: asks for no commit attribution job' (-not $ciOut.Contains('commit-attribution job')) $ciOut
Check 'ci-existing: the baseline command needs only the repository, its own CI too' ($ciOut.Contains('-Repo example/ci-existing') -and -not $ciOut.Contains('-Repo ci-existing -Owner') -and -not $ciOut.Contains('-RequireChecks')) $ciOut
Check 'ci-existing: says it left local out and how to add it' ($ciOut.Contains("workflow_tools: [claude, copilot], the template's default") -and $ciOut.Contains("-Data @{ workflow_tools = 'claude', 'copilot', 'local' }")) $ciOut
Check 'ci-existing: a kept publish.yml with workflow_dispatch gets no warning' (-not $ciOut.Contains('has no workflow_dispatch trigger')) $ciOut
Check 'ci-existing: notes, as the update does, that the kept ci.yml has no workflow_call trigger' ($ciOut.Contains('.github/workflows/ci.yml is missing or has no workflow_call trigger.')) $ciOut
Check 'ci-existing: notes, as the update does, that a job of the kept ci.yml asks for more than contents: read' ($ciOut.Contains('.github/workflows/ci.yml asks for more than contents: read: job codecov asks for id-token: write.')) $ciOut
Check 'ci-existing: says to delete SECURITY.md''s immutable-releases paragraph, since publish.yml runs on a release event' ($ciOut.Contains('SECURITY.md says releases are immutable, but .github/workflows/publish.yml run on a release event or upload release assets') -and $ciOut.Contains('Delete the paragraph of its Verify a Release section')) $ciOut

# A .NET repository with catch-all .gitattributes rules, a global.json with a partial SDK version, an image, its own
# workflow and a publish.yml of its own without a workflow_dispatch trigger: four gaps found by adopting NCodeGroup's
# libraries. It answers the code review question (code_review = 'true' in -Data), so the template adds its own
# code-review.yml beside the repository's main.yml, and the report must ask to reconcile only main.yml with ci.yml.
$gaps = New-Fixture 'gaps' @{
    'README.md'                = "# Gaps`n"
    'Gaps.csproj'              = "<Project Sdk=""Microsoft.NET.Sdk"">`n  <PropertyGroup>`n    <TargetFramework>net10.0</TargetFramework>`n  </PropertyGroup>`n</Project>`n"
    '.gitattributes'           = "* text=auto`n* text eol=lf`n*.cs text diff=csharp`n"
    'global.json'              = "{`n  ""sdk"": {`n    ""version"": ""10.0.0"",`n    ""rollForward"": ""latestMinor""`n  }`n}`n"
    'logo.png'                 = $png
    '.github/workflows/main.yml' = "name: main`non: [push]`njobs:`n  build:`n    runs-on: ubuntu-latest`n    steps:`n      - run: echo hi`n"
    '.github/workflows/publish.yml' = "name: Publish`non:`n  release:`n    types: [published]`njobs:`n  publish:`n    runs-on: ubuntu-latest`n    steps:`n      - run: echo publish`n"
    '.github/workflows/codeql.yml' = "name: CodeQL`non: [pull_request]`njobs:`n  analyze:`n    runs-on: ubuntu-latest`n    steps:`n      - run: echo codeql`n"
} 'https://github.com/example/gaps.git'
$gapsOut = & $adopt -Path $gaps -Template $tpl -Ref v0.1.0 -Data @{ workflow_tools = 'claude', 'copilot'; code_review = 'true' } -NoVerify | Out-String
$gapsAttributes = Get-Content -Raw -LiteralPath (Join-Path $gaps '.gitattributes')
$pngText = (git -C $gaps check-attr text -- logo.png) -join ''
Check 'gaps: a catch-all text rule of the repository does not override the template''s binary rules' ($pngText -like '*: text: unset' -and $gapsAttributes -notmatch '(?s)# Kept from.*\n\* text') "$pngText | $gapsAttributes"
Check 'gaps: the repository''s other attribute lines are kept, and the report says what was left out' ($gapsAttributes.Contains('*.cs text diff=csharp') -and $gapsOut.Contains('left out its catch-all text rule')) $gapsOut
$gapsGlobal = Get-Content -Raw -LiteralPath (Join-Path $gaps 'global.json')
Check 'gaps: a partial SDK version in global.json is replaced by the template''s, which setup-dotnet accepts' ($gapsGlobal -match '"version":\s*"\d+\.\d+\.\d{3}"' -and -not $gapsGlobal.Contains('"10.0.0"') -and $gapsOut.Contains('isn''t a full version')) "$gapsGlobal | $gapsOut"
Check 'gaps: the code review and release workflows, scorecard.yml and release-provenance.yml, merge-gate.yml, template-update.yml and dependency-review.yml are not asked to be reconciled with ci.yml, but the repository''s own workflow is' ($gapsOut.Contains('reconcile .github/workflows/main.yml with ci.yml') -and -not $gapsOut.Contains('code-review.yml with ci.yml') -and -not $gapsOut.Contains('code-review-pin.yml with ci.yml') -and -not $gapsOut.Contains('code-review-auto-merge.yml with ci.yml') -and -not $gapsOut.Contains('tag-release.yml with ci.yml') -and -not $gapsOut.Contains('scorecard.yml with ci.yml') -and -not $gapsOut.Contains('codeql.yml with ci.yml') -and -not $gapsOut.Contains('release-provenance.yml with ci.yml') -and -not $gapsOut.Contains('merge-gate.yml with ci.yml') -and -not $gapsOut.Contains('template-update.yml with ci.yml') -and -not $gapsOut.Contains('dependency-review.yml with ci.yml')) $gapsOut
Check 'gaps: notes that the name gaps doesn''t fit a .NET repository, naming Gaps and what a rename touches' ($gapsOut.Contains("The repository's name, 'gaps', doesn't fit NCodeGroup's rule for repository names") -and $gapsOut.Contains("The name that fits is 'Gaps'.") -and $gapsOut.Contains('nuget.org trusted publishing policy')) $gapsOut
# Update-Project.ps1's warning for a publish.yml without workflow_dispatch, which adoption prints word for word.
$updateScript = [IO.File]::ReadAllText((Join-Path $repoRoot 'template/.template/Update-Project.ps1'))
$dispatchWarning = [regex]::Match($updateScript, "(?m)^\s*'(\.github/workflows/publish\.yml has no workflow_dispatch trigger\.(?:[^']|'')*)'\s*$").Groups[1].Value.Replace("''", "'")
Check 'gaps: warns, word for word as the update does, that the kept publish.yml has no workflow_dispatch trigger' ($dispatchWarning.Length -gt 100 -and $gapsOut.Contains($dispatchWarning)) $gapsOut
Check 'gaps: the workflow_dispatch warning points at the template''s publish.yml and ADR-0137, not at one release''s changelog section' ($dispatchWarning.EndsWith('as the publish.yml the project template gives a .NET library on GitHub does (the template''s ADR-0137, which such a library has in docs/decisions/project-template/).') -and $dispatchWarning -notmatch '\d+\.\d+\.\d+|CHANGELOG') $dispatchWarning
Check 'gaps: a codeql.yml of its own, which the adoption keeps, gets no note on turning the default setup off' (-not $gapsOut.Contains('code-scanning/default-setup -f state=not-configured')) $gapsOut
Check 'gaps: without a dev container of its own, it gets the template''s, and a note points its own README.md to it' ((Test-Path -LiteralPath (Join-Path $gaps '.devcontainer/devcontainer.json')) -and (Test-Path -LiteralPath (Join-Path $gaps '.devcontainer/Dockerfile')) -and $gapsOut.Contains('This adds a dev container, .devcontainer/devcontainer.json,') -and -not $gapsOut.Contains('Skipped .devcontainer/')) $gapsOut

# A library that keeps a publish.yml of its own, which doesn't call the release follow-ups the adoption adds (ADR-0151).
$libraryPublish = New-Fixture 'library-publish' @{
    'README.md'                     = "# Library Publish`n"
    'Lib.csproj'                    = "<Project Sdk=""Microsoft.NET.Sdk"">`n  <PropertyGroup>`n    <TargetFramework>net10.0</TargetFramework>`n  </PropertyGroup>`n</Project>`n"
    '.github/workflows/publish.yml' = "name: Publish`non:`n  release:`n    types: [published]`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n        type: string`njobs: {}`n"
} 'https://github.com/example/library-publish.git'
$libraryOut = & $adopt -Path $libraryPublish -Template $tpl -Ref v0.1.0 -Data @{ workflow_tools = @('claude'); nuget_package = 'true'; license = 'MIT' } -NoVerify | Out-String
# Update-Project.ps1's warning for a publish.yml that doesn't call the release follow-ups, which adoption prints word for word.
$followUpWarning = [regex]::Match($updateScript, "(?m)^\s*'(\.github/workflows/publish\.yml doesn''t call (?:[^']|'')*)'\s*$").Groups[1].Value.Replace("''", "'")
Check 'library-publish: warns, word for word as the update does, that the kept publish.yml doesn''t call the release follow-ups' ($followUpWarning.Length -gt 100 -and $libraryOut.Contains($followUpWarning)) $libraryOut
Check 'ci-existing: a repository that isn''t a library gets no follow-up warning' (-not $ciOut.Contains('doesn''t call .github/workflows/release-provenance.yml')) $ciOut
Check 'ci-existing: without a CodeQL workflow of its own, the repository gets codeql.yml' (Test-Path -LiteralPath (Join-Path $ciExisting '.github/workflows/codeql.yml'))
Check 'ci-existing: an adoption that adds codeql.yml says to turn the default setup off before its pull request merges, for its origin' ($ciOut.Contains('gh api -X PATCH repos/example/ci-existing/code-scanning/default-setup -f state=not-configured') -and $ciOut.Contains('Before you merge that pull request')) $ciOut
$libraryCalls = New-Fixture 'library-calls' @{
    'README.md'                     = "# Library Calls`n"
    'Lib.csproj'                    = "<Project Sdk=""Microsoft.NET.Sdk"">`n  <PropertyGroup>`n    <TargetFramework>net10.0</TargetFramework>`n  </PropertyGroup>`n</Project>`n"
    'AGENTS.md'                     = "# Library Calls`n`nOwn rules.`n"
    '.github/workflows/publish.yml' = "name: Publish`non:`n  release:`n    types: [published]`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n        type: string`njobs:`n  provenance:`n    uses: ./.github/workflows/release-provenance.yml`n  baseline:`n    uses: ./.github/workflows/raise-baseline.yml`n"
} 'https://github.com/example/library-calls.git'
$callsOut = & $adopt -Path $libraryCalls -Template $tpl -Ref v0.1.0 -Data @{ workflow_tools = @('claude'); nuget_package = 'true'; license = 'MIT' } -NoVerify | Out-String
Check 'library-calls: a kept publish.yml that calls both release follow-ups gets no follow-up warning' (-not $callsOut.Contains('doesn''t call .github/workflows/release-provenance.yml')) $callsOut
Check 'library-calls: a kept AGENTS.md without a release line gets the update''s note with the one-line change to release: tag+release' ($callsOut.Contains("AGENTS.md's Landing section says release: none,") -and $callsOut.Contains("`n  - release: tag+release")) $callsOut
Check 'library-publish: the AGENTS.md the template writes says release: tag+release, so no release-line note' (-not $libraryOut.Contains("AGENTS.md's Landing section says release:")) $libraryOut

# Copilot agents and no Hybrid ones, like a public repository: the adoption leaves out the local model's files.
$copilotOnly = New-Fixture 'copilot-only' @{
    'README.md'                                   = "# Copilot Only`n"
    '.github/agents/copilot-implementer.agent.md' = "old`n"
    '.github/agents/plan-executor.agent.md'       = "old`n"
} 'https://github.com/example/copilot-only.git'
$coOut = & $adopt -Path $copilotOnly -Template $tpl -Ref v0.1.0 -NoVerify | Out-String
Check 'copilot-only: no workflow runs on a release event, so no immutable-releases note' (-not $coOut.Contains('releases are immutable, but')) $coOut
$coAnswers = Get-Content -Raw -LiteralPath (Join-Path $copilotOnly '.copier-answers.yml')
$coSettings = Get-Content -Raw -LiteralPath (Join-Path $copilotOnly '.vscode\settings.json')
$coLocal = @('.github\agents\hybrid-planner.agent.md', '.github\agents\local-implementer.agent.md', '.github\prompts\execute-step-local.prompt.md' | Where-Object { Test-Path -LiteralPath (Join-Path $copilotOnly $_) })
Check 'copilot-only: works out workflow_tools without local' ($coAnswers -match '(?m)^workflow_tools:\r?\n- claude\r?\n- copilot\r?\n(?!- )' -and -not $coLocal -and -not $coSettings.Contains('ollama') -and (Test-Path -LiteralPath (Join-Path $copilotOnly '.github\skills\plan-feature\SKILL.md')) -and -not $coOut.Contains("the template's default")) "$coAnswers | $($coLocal -join ', ') | $coOut"
$coAgents = Get-Content -Raw -LiteralPath (Join-Path $copilotOnly 'AGENTS.md')
Check 'copilot-only: the AGENTS.md the template writes for an adopted repository says pre-release: tracked' (($coAgents -match '(?m)^- pre-release: tracked\b') -and ($coAgents -notmatch '(?m)^- pre-release: untracked')) $coAgents
Check 'copilot-only: pre_release reaches only the render, and .copier-answers.yml records none' ($coAnswers -notmatch '(?m)^pre_release:') $coAnswers

$failing = New-Fixture 'failing' @{ 'README.md' = "# Failing`n" } 'https://github.com/example/failing.git'
$failOut = & $adopt -Path $failing -Template $tpl -Ref v0.1.0 -Data @{ stack = 'other'; build_command = 'exit 3'; test_command = '' } | Out-String
$failExit = $LASTEXITCODE
$failCount = git -C $failing rev-list --count HEAD
$failStaged = git -C $failing diff --cached --name-only
Check 'failing: a failed build stages the adoption and commits nothing' ($failExit -eq 1 -and $failCount -eq '1' -and '.copier-answers.yml' -in $failStaged -and $failOut.Contains('"exit 3" fails after adopting')) "$failExit | $failCount | $failOut"

# Node.js only for tooling: a package.json without build or test scripts.
$notes = New-Fixture 'notes' @{
    'README.md'    = "# Notes`n"
    'package.json' = '{"name":"notes","private":true,"packageManager":"yarn@4.14.1","scripts":{"diagram:export":"echo export"}}' + "`n"
    'yarn.lock'    = "`n"
    '.github/workflows/codeql-analysis.yml' = "name: CodeQL`non:`n  pull_request:`njobs:`n  analyze:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: github/codeql-action/analyze@v4`n"
    '.devcontainer.json' = '{ "image": "mcr.microsoft.com/devcontainers/javascript-node" }' + "`n"
} 'https://github.com/example/notes.git'
$notesOut = & $adopt -Path $notes -Template $tpl -Ref v0.1.0 | Out-String
$notesAnswers = Get-Content -Raw -LiteralPath (Join-Path $notes '.copier-answers.yml')
$notesCi = Get-Content -Raw -LiteralPath (Join-Path $notes '.github\workflows\ci.yml')
$notesSubject = git -C $notes log -1 --format=%s
Check 'notes: a Node.js repository without build or test scripts commits without running a command' ($notesSubject -eq 'Adopt project-template v0.1.0' -and $notesAnswers -match '(?m)^stack: node\s*$' -and $notesAnswers -match "(?m)^build_command: ''\s*$" -and $notesAnswers -match "(?m)^test_command: ''\s*$" -and -not $notesOut.Contains('Running ') -and -not $notesCi.Contains('run build') -and -not $notesCi.Contains('npm test')) "$notesSubject | $notesAnswers | $notesOut | $notesCi"
Check 'notes: CI installs with the package manager package.json names' ($notesAnswers -match '(?m)^package_manager: yarn\s*$' -and $notesCi.Contains('corepack enable yarn') -and $notesCi.Contains('yarn install') -and -not $notesCi.Contains('npm ci')) "$notesAnswers | $notesCi"
Check 'notes: the template''s own ci.yml gets neither ci.yml note' (-not $notesOut.Contains('has no workflow_call trigger') -and -not $notesOut.Contains('asks for more than contents: read')) $notesOut
Check 'notes: a name that fits gets no name note' (-not $notesOut.Contains("doesn't fit NCodeGroup's rule for repository names")) $notesOut
Check 'notes: a workflow of its own that runs CodeQL keeps codeql.yml out, the report says so, and no follow-up asks to reconcile it' (-not (Test-Path -LiteralPath (Join-Path $notes '.github/workflows/codeql.yml')) -and (Test-Path -LiteralPath (Join-Path $notes '.github/workflows/codeql-analysis.yml')) -and $notesOut.Contains('Skipped .github/workflows/codeql.yml') -and $notesOut.Contains('.github/workflows/codeql-analysis.yml already run CodeQL') -and -not $notesOut.Contains('reconcile .github/workflows/codeql-analysis.yml')) $notesOut
Check 'notes: a dev container of its own keeps the template''s out, the report says so, and no note points README.md to it' (-not (Test-Path -LiteralPath (Join-Path $notes '.devcontainer/devcontainer.json')) -and -not (Test-Path -LiteralPath (Join-Path $notes '.devcontainer/Dockerfile')) -and (Test-Path -LiteralPath (Join-Path $notes '.devcontainer.json')) -and $notesOut.Contains('Skipped .devcontainer/devcontainer.json and .devcontainer/Dockerfile') -and $notesOut.Contains('the repository''s own dev container, .devcontainer.json, stays as it is') -and -not $notesOut.Contains('This adds a dev container')) $notesOut
Check 'notes: a workflow of its own that runs CodeQL gets no note on turning the default setup off' (-not $notesOut.Contains('code-scanning/default-setup -f state=not-configured')) $notesOut
# Copier clones the snapshot's URL through its mirror; the adoption runs with COPIER_CACHE_DIR at a folder it must
# leave empty, since each run keeps its own mirror (#687).
$runnerCache = $env:COPIER_CACHE_DIR
$sharedCache = Join-Path $Work 'shared-copier-cache'
$ownCache = New-Fixture 'own-cache' @{ 'README.md' = "# Own Cache`n" } 'https://github.com/example/own-cache.git'
$env:COPIER_CACHE_DIR = $sharedCache
try { $ownCacheOut = & $adopt -Path $ownCache -Template $tplUrl -Ref v0.1.0 -Data @{ stack = 'other'; build_command = ''; test_command = '' } -NoVerify 3>&1 | Out-String; $cacheAfter = $env:COPIER_CACHE_DIR }
finally { $env:COPIER_CACHE_DIR = $runnerCache }
$shared = @(if (Test-Path -LiteralPath $sharedCache) { Get-ChildItem -LiteralPath $sharedCache -Force })
Check 'own-cache: an adoption from the snapshot''s URL commits' ((git -C $ownCache log -1 --format=%s) -eq 'Adopt project-template v0.1.0') $ownCacheOut
Check 'own-cache: the adoption keeps Copier''s mirror out of the COPIER_CACHE_DIR it was given, and restores the variable (#687)' (-not $shared -and $cacheAfter -eq $sharedCache) "shared=$($shared.Name -join ',') after=$cacheAfter"
''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Adopt edge-case tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Adopt edge-case tests: PASSED'
exit 0
