<#
.SYNOPSIS
    Test the template's Git hooks: .githooks/pre-push refusing a push to the default branch under protect: hook, the note the update and adoption scripts warn with when they can't enable .githooks, and the update's note on the removed Commit attribution check.

.DESCRIPTION
    Checks that pre-commit runs at the version tests/requirements.txt pins, through uvx. Checks, for the copy of
    Get-GitHooksSetup in .template\Update-Project.ps1 and the one in tools\adopt\Adoption.psm1, whether .githooks is
    enabled and which note it returns for the script to warn with in a clone with other hooks, with only .sample hooks,
    with pre-commit's hooks or config, with a hooks path of its own (local or global) or on a .githooks folder, and
    with none. Then checks the note .template\Update-Project.ps1 prints when an update removes the Commit attribution
    check. Then pushes from a fixture clone to a local bare remote and checks that .githooks/pre-push refuses a push to
    main only while AGENTS.md's Landing section says protect: hook, and lets a branch and a tag through, and refuses
    the push when awk is missing, run directly with a PATH without it. Then checks that the wrapper saved as
    pre-push.legacy in a clone with pre-commit's pre-push hook refuses a push to main after the same commits were
    pushed as a branch. Then runs workflow\Get-PlanState.ps1 in fixture clones and checks that its protected line is
    hook only when the Landing section says protect: hook and Git runs .githooks/pre-push. Prints PASS or FAIL per
    check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-hooks-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-GitHooks.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-hooks-test-$PID")
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()
# pre-commit runs at the exact version tests/requirements.txt pins, which Dependabot's pip entry for /tests moves, not the newest release.
$preCommitPin = @([IO.File]::ReadAllLines((Join-Path $repoRoot 'tests\requirements.txt')) -match '^pre-commit==\d+(\.\d+)+$')[0]
if (-not $preCommitPin) { throw 'tests/requirements.txt must pin pre-commit exactly, such as pre-commit==4.7.0.' }

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}
# A failing hook is the result under test, so this doesn't check the exit code; the caller reads $LASTEXITCODE.
function Invoke-PreCommit {
    $ErrorActionPreference = 'Continue'
    if (-not (Get-Command uvx -ErrorAction SilentlyContinue)) { throw 'uvx not found. Install uv: https://docs.astral.sh/uv/getting-started/installation/' }
    & uvx --from $preCommitPin pre-commit @args
}
# A refused push is the result under test, so this doesn't check the exit code; the caller reads $LASTEXITCODE.
function Invoke-Push {
    $ErrorActionPreference = 'Continue'
    git push -q origin @args 2>&1 | Out-String
}
# Runs the hook as git does, with $Path as the whole PATH and a push of main on stdin; the caller reads $LASTEXITCODE.
function Invoke-PrePushHook([string]$Path) {
    $ErrorActionPreference = 'Continue'
    $savedHookPath = $env:PATH
    $env:PATH = $Path
    try { "refs/heads/main $zero refs/heads/main $zero`n" | & $sh (Join-Path $pushHooks 'pre-push') origin $pushRemote 2>&1 | Out-String }
    finally { $env:PATH = $savedHookPath }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# Git puts its own usr\bin, which has sh, on PATH when it runs a hook; this session doesn't have it.
# Elsewhere sh, awk and grep come from the system: the folder with awk stands in for Git's usr\bin.
$gitUsrBin = if ($IsWindows) { Join-Path (Split-Path (Split-Path (Get-Command git).Source)) 'usr\bin' } else { Split-Path (Get-Command awk).Source }
$preCommitVersion = (Invoke-PreCommit --version 2>$null | Out-String).Trim()
Check 'pre-commit: runs at the version tests/requirements.txt pins' ($preCommitPin -and $preCommitVersion -eq "pre-commit $(($preCommitPin -split '==')[1])") "pin: $preCommitPin; ran: $preCommitVersion"

$updateFunction = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-GitHooksSetup' }, $true) | Select-Object -First 1
Import-Module (Join-Path $repoRoot 'tools\adopt\Adoption.psm1') -Force
$sources = [ordered]@{
    update = { if ($updateFunction) { . ([scriptblock]::Create($updateFunction.Extent.Text)); Get-GitHooksSetup } }
    adopt  = { if ((Get-Module Adoption).ExportedFunctions.ContainsKey('Get-GitHooksSetup')) { Adoption\Get-GitHooksSetup } }
}
$attributionFunction = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-AttributionCheckNote' }, $true) | Select-Object -First 1
$preCommitHook = "#!/usr/bin/env bash`n# File generated by pre-commit: https://pre-commit.com`n"
$protectAgents = "# Fixture`n`n## Landing`n`n- integrate: pull-request`n- protect: hook`n`n## Conventions`n"
$wrapper = "#!/usr/bin/env sh`nexec .githooks/pre-push `"`$@`"`n"
$emptyConfig = "repos: []`n"
$cases = [ordered]@{
    'other hooks in .git/hooks get the run-both note'                            = @{ Hook = "#!/bin/sh`n"; HooksPath = $false; Note = @('has hooks of its own in .git/hooks (pre-commit)', 'call .githooks/pre-push from your pre-push hook') }
    'pre-commit hooks get no note'                                               = @{ Hook = $preCommitHook; HooksPath = $false; Note = @() }
    'a pre-commit config without hooks installed gets no note'                   = @{ Config = $emptyConfig; HooksPath = $false; Note = @() }
    'no hooks enables core.hooksPath'                                            = @{ HooksPath = $true; Note = @() }
    'only .sample hooks in .git/hooks enable core.hooksPath'                     = @{ Sample = "#!/bin/sh`n"; HooksPath = $true; Note = @() }
    'protect: hook with pre-commit gets the pre-push wrapper to add'             = @{ Hook = $preCommitHook; Config = $emptyConfig; Agents = $protectAgents; HooksPath = $false; Note = @('says protect: hook', '.git/hooks/pre-push and', '#!/usr/bin/env sh', 'exec .githooks/pre-push "$@"') }
    'protect: hook with pre-commit''s pre-push hook gets the legacy wrapper'     = @{ Hook = $preCommitHook; Config = $emptyConfig; Agents = $protectAgents; PushHook = $preCommitHook; HooksPath = $false; Note = @('.git/hooks/pre-push.legacy', 'exec .githooks/pre-push "$@"') }
    'protect: hook with the wrapper in place gets no note'                       = @{ Hook = $preCommitHook; Config = $emptyConfig; Agents = $protectAgents; PushHook = $wrapper; HooksPath = $false; Note = @() }
    'protect: none with pre-commit gets no pre-push note'                        = @{ Hook = $preCommitHook; Config = $emptyConfig; Agents = $protectAgents.Replace('- protect: hook', '- protect: none'); HooksPath = $false; Note = @() }
    'other hooks with protect: hook get the pre-push wrapper to add'             = @{ Hook = "#!/bin/sh`n"; Agents = $protectAgents; HooksPath = $false; Note = @('has hooks of its own in .git/hooks (pre-commit)', 'exec .githooks/pre-push "$@"') }
    'an own pre-push hook with protect: hook gets the call to add'               = @{ PushHook = "#!/bin/sh`n"; Agents = $protectAgents; HooksPath = $false; Note = @('Call .githooks/pre-push from .git/hooks/pre-push') }
    'protect: hook with pre-commit and an own pre-push.legacy gets the call to add' = @{ Hook = $preCommitHook; Config = $emptyConfig; Agents = $protectAgents; PushHook = $preCommitHook; LegacyHook = "#!/bin/sh`n"; HooksPath = $false; Note = @('Call .githooks/pre-push from .git/hooks/pre-push.legacy') }
    'core.hooksPath on .githooks already gets no note'                           = @{ SetHooksPath = '.githooks'; PrePush = $true; HooksPath = $false; Note = @() }
    'another core.hooksPath is kept and gets the command to run'                 = @{ SetHooksPath = '.husky'; HooksPath = $false; Note = @('core.hooksPath is already .husky', 'call .githooks/pre-push from .husky/pre-push', 'run: git config core.hooksPath .githooks') }
    'another core.hooksPath with a pre-commit config is kept and gets the command to run' = @{ Hook = $preCommitHook; Config = $emptyConfig; SetHooksPath = '.husky'; HooksPath = $false; Note = @('core.hooksPath is already .husky', 'run: git config core.hooksPath .githooks') }
    'another core.hooksPath with protect: hook gets the pre-push call too'       = @{ SetHooksPath = '.husky'; Agents = $protectAgents; HooksPath = $false; Note = @('core.hooksPath is already .husky', '.githooks/pre-push from .husky/pre-push', 'run: git config core.hooksPath .githooks') }
    'core.hooksPath on template/.githooks gets no note'                          = @{ SetHooksPath = 'template/.githooks'; PrePush = $true; HooksPath = $false; Note = @() }
    'core.hooksPath on template/.githooks/ with a trailing slash gets no note'   = @{ SetHooksPath = 'template/.githooks/'; PrePush = $true; HooksPath = $false; Note = @() }
    'core.hooksPath on an absolute .githooks folder gets no note'                = @{ SetHooksPath = (Join-Path $Work 'shared\.githooks\'); PrePush = $true; HooksPath = $false; Note = @() }
    'core.hooksPath on a .githooks folder that doesn''t exist gets the note that no pre-push runs'          = @{ SetHooksPath = '.githooks'; HooksPath = $false; Note = @('core.hooksPath is .githooks', "a folder that doesn't exist", 'so Git runs no pre-push hook from it', 'run: git config core.hooksPath .githooks') }
    'core.hooksPath on an absolute .githooks folder that doesn''t exist gets the note that no pre-push runs' = @{ SetHooksPath = (Join-Path $Work 'gone\.githooks'); HooksPath = $false; Note = @("a folder that doesn't exist", 'so Git runs no pre-push hook from it', 'run: git config core.hooksPath .githooks') }
    'core.hooksPath on a .githooks folder without pre-push gets the note that no pre-push runs'             = @{ SetHooksPath = '.githooks'; HooksFolder = $true; HooksPath = $false; Note = @('a folder that holds no pre-push', 'so Git runs no pre-push hook from it', 'run: git config core.hooksPath .githooks') }
    'core.hooksPath on .githooks-old is kept and gets the command to run'        = @{ SetHooksPath = '.githooks-old'; HooksPath = $false; Note = @('core.hooksPath is already .githooks-old', 'run: git config core.hooksPath .githooks') }
    'a global core.hooksPath is kept and gets the command to run'                = @{ GlobalHooksPath = (Join-Path $Work 'global-hooks'); HooksPath = $false; Note = @('global-hooks (git config --show-origin', 'run: git config core.hooksPath .githooks') }
}
$n = 0
foreach ($name in $cases.Keys) {
    $case = $cases[$name]
    $n++
    $folder = Join-Path $Work "setup-$n"
    New-Item -ItemType Directory -Force $folder | Out-Null
    Push-Location $folder
    try {
        Invoke-Git init -q
        if ($case.Hook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\pre-commit'), $case.Hook, [Text.UTF8Encoding]::new($false)) }
        if ($case.Sample) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\commit-msg.sample'), $case.Sample, [Text.UTF8Encoding]::new($false)) }
        if ($case.Config) { [IO.File]::WriteAllText((Join-Path $folder '.pre-commit-config.yaml'), $case.Config, [Text.UTF8Encoding]::new($false)) }
        if ($case.Agents) { [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $case.Agents, [Text.UTF8Encoding]::new($false)) }
        if ($case.PushHook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\pre-push'), $case.PushHook, [Text.UTF8Encoding]::new($false)) }
        if ($case.LegacyHook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\pre-push.legacy'), $case.LegacyHook, [Text.UTF8Encoding]::new($false)) }
        if ($case.SetHooksPath) { Invoke-Git config core.hooksPath $case.SetHooksPath }
        # A hooks path runs the template's hooks only when its folder holds pre-push.
        if ($case.PrePush -or $case.HooksFolder) {
            $hooksFolder = if ([IO.Path]::IsPathRooted($case.SetHooksPath)) { $case.SetHooksPath } else { Join-Path $folder $case.SetHooksPath }
            New-Item -ItemType Directory -Force $hooksFolder | Out-Null
            if ($case.PrePush) { [IO.File]::WriteAllText((Join-Path $hooksFolder 'pre-push'), "#!/bin/sh`n", [Text.UTF8Encoding]::new($false)) }
        }
        # A global hooks path, set through the environment as Git reads it from any config file.
        if ($case.GlobalHooksPath) { $env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'core.hooksPath'; $env:GIT_CONFIG_VALUE_0 = $case.GlobalHooksPath }
        foreach ($source in $sources.Keys) {
            $setup = & $sources[$source]
            $note = "$($setup.Note)"
            $ok = [bool]$setup -and ($setup.HooksPath -eq $case.HooksPath)
            if ($ok) {
                if ($case.Note.Count) { foreach ($part in $case.Note) { if (-not $note.Contains($part)) { $ok = $false } } }
                else { $ok = ($note -eq '') }
            }
            Check "${source}: $name" $ok "HooksPath $($setup.HooksPath); note: $note"
        }
    }
    finally {
        Pop-Location
        Remove-Item Env:GIT_CONFIG_COUNT, Env:GIT_CONFIG_KEY_0, Env:GIT_CONFIG_VALUE_0 -ErrorAction SilentlyContinue
    }
}

# Get-AttributionCheckNote: the note an update prints when it removes the Commit attribution check.
$deletedCheck = [pscustomobject]@{ Kind = 'deleted'; File = '.template/Test-CommitAttribution.ps1' }
$attributionCases = [ordered]@{
    'attribution note: says nothing when the update removes no check'                    = @{ Change = [pscustomobject]@{ Kind = 'modified'; File = '.template/Test-CommitAttribution.ps1' }; Expect = @(); Absent = @(); Empty = $true }
    'attribution note: names the required check to drop'                                 = @{ Change = $deletedCheck; Expect = @('Commit attribution', 'Set-RepositoryBaseline.ps1'); Absent = @('still call') }
    'attribution note: names a pre-commit config that still calls the hook'             = @{ Change = $deletedCheck; Config = "repos:`n  - repo: local`n    hooks:`n      - entry: .githooks/commit-msg`n"; Expect = @('still call .githooks/commit-msg', '.pre-commit-config.yaml'); Absent = @() }
    'attribution note: names a Git hook that still calls it'                             = @{ Change = $deletedCheck; Hook = "#!/bin/sh`nexec .githooks/commit-msg `"`$@`"`n"; Expect = @('.git/hooks/commit-msg'); Absent = @() }
}
$n = 0
foreach ($name in $attributionCases.Keys) {
    $case = $attributionCases[$name]
    $n++
    $folder = Join-Path $Work "attribution-note-$n"
    New-Item -ItemType Directory -Force $folder | Out-Null
    Push-Location $folder
    try {
        Invoke-Git init -q
        if ($case.Config) { [IO.File]::WriteAllText((Join-Path $folder '.pre-commit-config.yaml'), $case.Config, [Text.UTF8Encoding]::new($false)) }
        if ($case.Hook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\commit-msg'), $case.Hook, [Text.UTF8Encoding]::new($false)) }
        $noteOutput = if ($attributionFunction) { . ([scriptblock]::Create($attributionFunction.Extent.Text)); @(Get-AttributionCheckNote @($case.Change)) } else { @() }
        $noteText = $noteOutput -join "`n"
        $ok = [bool]$attributionFunction
        if ($case.Empty) { $ok = $ok -and ($noteOutput.Count -eq 0) }
        else {
            foreach ($part in $case.Expect) { if (-not $noteText.Contains($part)) { $ok = $false } }
            foreach ($part in $case.Absent) { if ($noteText.Contains($part)) { $ok = $false } }
        }
        Check $name $ok "note: $noteText"
    }
    finally { Pop-Location }
}

# pre-push: refuses a push to the default branch only when AGENTS.md's Landing section says protect: hook.
$pushHooks = Join-Path $Work 'push-hooks'
$pushRemote = Join-Path $Work 'push-remote.git'
$pushClone = Join-Path $Work 'push-clone'
New-Item -ItemType Directory -Force $pushHooks, $pushRemote, $pushClone | Out-Null
Copy-Item -LiteralPath (Join-Path $repoRoot 'template\.githooks\pre-push') -Destination $pushHooks
if (-not $IsWindows) { chmod +x (Join-Path $pushHooks 'pre-push') }
Invoke-Git init -q --bare -b main $pushRemote
Push-Location $pushClone
try {
    Invoke-Git init -q -b main
    Invoke-Git config core.hooksPath $pushHooks
    Invoke-Git remote add origin $pushRemote
    $agents = "# Fixture`n`n## Landing`n`n- integrate: pull-request`n- protect: hook`n`n## Conventions`n"
    [IO.File]::WriteAllText((Join-Path $pushClone 'AGENTS.md'), $agents, [Text.UTF8Encoding]::new($false))
    Invoke-Git add AGENTS.md
    Invoke-Git commit -q -m 'Protect main'
    $mainOut = Invoke-Push HEAD:refs/heads/main; $mainCode = $LASTEXITCODE
    $branchOut = Invoke-Push HEAD:refs/heads/feature; $branchCode = $LASTEXITCODE
    Invoke-Git tag -a v1.0.0 -m v1.0.0
    $tagOut = Invoke-Push refs/tags/v1.0.0; $tagCode = $LASTEXITCODE
    [IO.File]::WriteAllText((Join-Path $pushClone 'AGENTS.md'), $agents.Replace('- protect: hook', '- protect: none'), [Text.UTF8Encoding]::new($false))
    Invoke-Git commit -q -am 'Open main'
    $openOut = Invoke-Push HEAD:refs/heads/main; $openCode = $LASTEXITCODE
}
finally { Pop-Location }

# Run the hook directly, as git does but with a PATH that lacks Git's usr\bin, which a real push can't reproduce.
$sh = if ($IsWindows) { Join-Path $gitUsrBin 'sh.exe' } else { (Get-Command sh).Source }
# Git's cmd folder has git but no awk or grep. Not the folder git came from: a GitHub runner finds Git's bin folder first, which sh reads as /bin, Git's usr\bin.
# Elsewhere git sits next to awk and grep, so a folder with only a link to git stands in for it.
if ($IsWindows) { $gitDir = Join-Path (Split-Path (Split-Path (Get-Command git).Source)) 'cmd' }
else {
    $gitDir = Join-Path $Work 'git-only'
    New-Item -ItemType Directory -Force $gitDir | Out-Null
    New-Item -ItemType SymbolicLink -Path (Join-Path $gitDir 'git') -Target (Get-Command git).Source | Out-Null
}
$zero = '0' * 40
Push-Location $pushClone
try {
    [IO.File]::WriteAllText((Join-Path $pushClone 'AGENTS.md'), $agents, [Text.UTF8Encoding]::new($false))
    $noAwkOut = Invoke-PrePushHook $gitDir; $noAwkCode = $LASTEXITCODE
    [IO.File]::WriteAllText((Join-Path $pushClone 'AGENTS.md'), $agents.Replace("`n", "`r`n"), [Text.UTF8Encoding]::new($false))
    $crlfOut = Invoke-PrePushHook ($gitUsrBin + [IO.Path]::PathSeparator + $gitDir); $crlfCode = $LASTEXITCODE
}
finally { Pop-Location }


# The wrapper as pre-push.legacy, run by the pre-push hook pre-commit installed, refuses a push to main even after the same commits were pushed as a branch.
$legacyClone = Join-Path $Work 'push-legacy'
$legacyRemote = Join-Path $Work 'push-legacy.git'
New-Item -ItemType Directory -Force $legacyClone, $legacyRemote | Out-Null
Invoke-Git init -q --bare -b main $legacyRemote
$savedLegacyPath = $env:PATH
if (Test-Path $gitUsrBin) { $env:PATH = $gitUsrBin + [IO.Path]::PathSeparator + $env:PATH }
Push-Location $legacyClone
try {
    Invoke-Git init -q -b main
    Invoke-Git remote add origin $legacyRemote
    New-Item -ItemType Directory -Force (Join-Path $legacyClone '.githooks') | Out-Null
    Copy-Item -LiteralPath (Join-Path $repoRoot 'template\.githooks\pre-push') -Destination (Join-Path $legacyClone '.githooks')
    if (-not $IsWindows) { chmod +x .githooks/pre-push }
    [IO.File]::WriteAllText((Join-Path $legacyClone 'AGENTS.md'), $protectAgents, [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText((Join-Path $legacyClone '.pre-commit-config.yaml'), "repos: []`n", [Text.UTF8Encoding]::new($false))
    Invoke-Git add .githooks/pre-push AGENTS.md .pre-commit-config.yaml
    Invoke-Git commit -q -m 'Protect main'
    Invoke-PreCommit install --hook-type pre-push | Out-Null
    [IO.File]::WriteAllText((Join-Path $legacyClone '.git\hooks\pre-push.legacy'), $wrapper, [Text.UTF8Encoding]::new($false))
    if (-not $IsWindows) { chmod +x .git/hooks/pre-push.legacy }
    $legacyBranchOut = Invoke-Push HEAD:refs/heads/feature; $legacyBranchCode = $LASTEXITCODE
    $legacyMainOut = Invoke-Push HEAD:refs/heads/main; $legacyMainCode = $LASTEXITCODE
}
finally {
    Pop-Location
    $env:PATH = $savedLegacyPath
}

Check 'pre-push: refuses a push to main when the Landing section says protect: hook' (($mainCode -ne 0) -and $mainOut.Contains('says protect: hook')) "exit $mainCode; $mainOut"
Check 'pre-push: lets a branch and a tag through' (($branchCode -eq 0) -and ($tagCode -eq 0)) "branch exit $branchCode; $branchOut; tag exit $tagCode; $tagOut"
Check 'pre-push: lets a push to main through without protect: hook' ($openCode -eq 0) "exit $openCode; $openOut"
Check 'pre-push: refuses the push when awk is missing' ((Test-Path (Join-Path $gitDir 'awk.exe')) -eq $false -and ($noAwkCode -ne 0) -and $noAwkOut.Contains('awk is missing')) "exit $noAwkCode; $noAwkOut"
Check 'pre-push: refuses a push to main when AGENTS.md has CRLF line endings' (($crlfCode -ne 0) -and $crlfOut.Contains('says protect: hook')) "exit $crlfCode; $crlfOut"
Check 'pre-push: the wrapper in pre-push.legacy refuses a push to main under pre-commit, after the commits were pushed as a branch' (($legacyBranchCode -eq 0) -and ($legacyMainCode -ne 0) -and $legacyMainOut.Contains('says protect: hook')) "branch exit $legacyBranchCode; $legacyBranchOut; main exit $legacyMainCode; $legacyMainOut"

# The state script: protected is hook only when the Landing section says protect: hook and Git runs .githooks/pre-push.
$runCases = [ordered]@{
    'pre-commit''s pre-push hook alone'                              = @{ PushHook = $preCommitHook; Protect = 'hook'; Expected = $false }
    'the wrapper as pre-push'                                        = @{ PushHook = $wrapper; Protect = 'hook'; Expected = $true }
    'pre-commit''s pre-push hook and the wrapper as pre-push.legacy' = @{ PushHook = $preCommitHook; LegacyHook = $wrapper; Protect = 'hook'; Expected = $true }
    'pre-commit''s pre-push hook and an own pre-push.legacy'         = @{ PushHook = $preCommitHook; LegacyHook = "#!/bin/sh`n"; Protect = 'hook'; Expected = $false }
    'core.hooksPath .githooks'                                       = @{ HooksPath = '.githooks'; Protect = 'hook'; Expected = $true }
    'core.hooksPath template/.githooks'                              = @{ HooksPath = 'template/.githooks'; Protect = 'hook'; Expected = $true }
    'core.hooksPath naming a missing .githooks folder'               = @{ HooksPath = '.githooks'; HooksFolder = 'missing'; Protect = 'hook'; Expected = $false }
    'core.hooksPath naming a .githooks folder without pre-push'      = @{ HooksPath = '.githooks'; HooksFolder = 'empty'; Protect = 'hook'; Expected = $false }
    'no pre-push hook'                                               = @{ Protect = 'hook'; Expected = $false }
    'the wrapper as pre-push under protect: none'                    = @{ PushHook = $wrapper; Protect = 'none'; Expected = $false }
}
$n = 0
foreach ($name in $runCases.Keys) {
    $case = $runCases[$name]
    $n++
    $folder = Join-Path $Work "state-script-$n"
    New-Item -ItemType Directory -Force $folder | Out-Null
    Push-Location $folder
    try {
        Invoke-Git init -q
        $agentsText = if ($case.Protect -eq 'none') { $protectAgents.Replace('- protect: hook', '- protect: none') } else { $protectAgents }
        [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $agentsText, [Text.UTF8Encoding]::new($false))
        if ($case.PushHook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\pre-push'), $case.PushHook, [Text.UTF8Encoding]::new($false)) }
        if ($case.LegacyHook) { [IO.File]::WriteAllText((Join-Path $folder '.git\hooks\pre-push.legacy'), $case.LegacyHook, [Text.UTF8Encoding]::new($false)) }
        if ($case.HooksPath) {
            $hooksFolder = Join-Path $folder $case.HooksPath
            if ($case.HooksFolder -ne 'missing') { New-Item -ItemType Directory -Force $hooksFolder | Out-Null }
            if (-not $case.HooksFolder) { Copy-Item -LiteralPath (Join-Path $repoRoot 'template\.githooks\pre-push') -Destination $hooksFolder }
            Invoke-Git config core.hooksPath $case.HooksPath
        }
        $line = & pwsh -NoProfile -File (Join-Path $repoRoot 'workflow\Get-PlanState.ps1') -Path $folder -NoFetch 2>$null | Where-Object { "$_" -like 'protected: *' } | Select-Object -First 1
        $result = ("$line" -eq 'protected: hook')
        Check "state script: protected is hook with $name" ($result -eq $case.Expected) "line: $line"
    }
    finally { Pop-Location }
}

''
if ($failures.Count) { "Kept the work folder: $Work"; "Git hooks tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Git hooks tests: PASSED'
exit 0
