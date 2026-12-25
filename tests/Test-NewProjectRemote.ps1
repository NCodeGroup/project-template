<#
.SYNOPSIS
    Test the baseline calls New-Project.ps1 -CreateRemote makes once it has created and pushed the repository.

.DESCRIPTION
    Runs a copy of New-Project.ps1, with tools\adopt, from a work-folder template whose baseline script is a stand-in
    that records its arguments, with stand-ins for copier and gh, so it needs no network.
    Checks that the real baseline script takes the parameters New-Project.ps1 passes it. It checks that
    after gh repo create the baseline gets the repository, the signed-in user and the template's required checks; that
    -Owner names the owner and the signed-in user isn't read; that -NoBaseline creates the repository and runs no
    baseline; and that a baseline that fails warns with the command to run it again and the run succeeds.
    It checks that copier gets no git_host answer, and that -Data @{ git_host = 'gitlab' } stops
    the script before copier runs.
    It also checks that a local clone of the template as -Template has the first commit name the clone's origin remote
    as _src_path.
    It checks Get-RepositoryNameRefusal (ADR-0045) on names that fit and names that don't, for .NET and other stacks,
    and the name each refusal gives. It checks Get-RepositoryNameWarning, the note Adopt-Project.ps1 prints, on the same
    names.
    It checks that -CreateRemote gives a fitting .NET or Python name to gh repo create, and that a name that doesn't
    fit stops with the fitting name, calls no gh and leaves no folder, before copier runs when -Data answers stack.
    It also checks that a refusal in an existing empty folder leaves the folder empty, that a -Path that ends in a
    separator names the repository without it, and that -Data answering stack dotnet with a fitting name runs copier
    and gh repo create.
    It checks that -Visibility private writes - protect: hook into the Landing section of AGENTS.md before the first
    commit, and that a public repository keeps protect: none. It checks that -Visibility private and internal pass copier
    private_repository=true, that a public repository passes no such answer, and that -Data @{ private_repository = 'false' }
    beside -Visibility private passes false, once (ADR-0052).
    It checks that a public project with .github/workflows/codeql.yml creates the repository without --push, turns
    CodeQL's default setup off, then pushes main, that a refused turn-off still pushes and warns with gh's error and
    the way to turn it off, with and without -NoBaseline, and that a private project with that file keeps gh repo
    create --push and makes no default-setup call.
    It checks that copier runs with a COPIER_CACHE_DIR of the run's own, not the one it was given, which the run
    deletes, and that a run in this process puts the variable back (#687).
    Prints PASS or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-new-project-remote-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-NewProjectRemote.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-new-project-remote-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Text([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n")) }
# Lets a check hold however the console wraps a warning or cases a drive letter.
function Compress([string]$Text) { ($Text -replace '[\s|]', '').ToLowerInvariant() }
# Compress without lowercasing, for a case-sensitive check.
function Squeeze([string]$Text) { $Text -replace '[\s|]', '' }

if (Test-Path -LiteralPath $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$bin = Join-Path $Work 'bin'
$template = Join-Path $Work 'template'
New-Item -ItemType Directory -Force $bin | Out-Null
New-Item -ItemType Directory -Force (Join-Path $template 'tools') | Out-Null
Copy-Item -LiteralPath (Join-Path $repoRoot 'New-Project.ps1') -Destination $template
Copy-Item -LiteralPath (Join-Path $repoRoot 'tools/adopt') -Destination (Join-Path $template 'tools') -Recurse

# The baseline stand-in.
$baselineStandIn = @'
Add-Content -LiteralPath $env:NEW_PROJECT_TEST_CALLS -Value ("<name> " + ($args -join ' '))
if ($env:NEW_PROJECT_TEST_FAIL -eq 'baseline') { throw 'Stand-in baseline failed.' }
if ($env:NEW_PROJECT_TEST_FAIL -eq 'baseline-exit') { exit 1 }
'@
Write-Text (Join-Path $template 'tools/Set-RepositoryBaseline.ps1') $baselineStandIn.Replace('<name>', 'Set-RepositoryBaseline')
# The stand-in for copier. It records its arguments and writes the answers file the host test asks for. It also records
# the COPIER_CACHE_DIR it sees and makes that folder, as Copier makes its mirror there.
Write-Text (Join-Path $bin 'copier.ps1') @'
Add-Content -LiteralPath $env:NEW_PROJECT_TEST_CALLS -Value ("copier " + ($args -join ' '))
Add-Content -LiteralPath "$env:NEW_PROJECT_TEST_CALLS.cache" -Value "$env:COPIER_CACHE_DIR"
if ($env:COPIER_CACHE_DIR) { New-Item -ItemType Directory -Force $env:COPIER_CACHE_DIR | Out-Null }
$dest = $args[-1]
New-Item -ItemType Directory -Force $dest | Out-Null
[IO.File]::WriteAllText((Join-Path $dest '.copier-answers.yml'), "_commit: v0.1.0`n_src_path: $($args[-2])`ngit_host: $env:NEW_PROJECT_TEST_HOST`nstack: $env:NEW_PROJECT_TEST_STACK`n")
$agentsText = "# Demo`n`n## Landing`n`n- integrate: pull-request`n- protect: none`n`n## Conventions`n`n- protect: none`n"
if ($env:NEW_PROJECT_TEST_FAIL -eq 'no-protect-line') { $agentsText = "# Demo`n`n## Landing`n`n- integrate: pull-request`n`n## Conventions`n" }
if ($env:NEW_PROJECT_TEST_CODEQL) {
    New-Item -ItemType Directory -Force (Join-Path $dest '.github/workflows') | Out-Null
    [IO.File]::WriteAllText((Join-Path $dest '.github/workflows/codeql.yml'), "name: CodeQL`n")
}
[IO.File]::WriteAllText((Join-Path $dest 'AGENTS.md'), $agentsText)
exit 0
'@
# The stand-in for gh. It records its arguments, answers the signed-in user, and fails reading it, or prints nothing and succeeds, when asked to.
Write-Text (Join-Path $bin 'gh.ps1') @'
Add-Content -LiteralPath $env:NEW_PROJECT_TEST_CALLS -Value ("gh " + ($args -join ' '))
if ($args[0] -eq 'api' -and $args[1] -eq 'user') {
    if ($env:NEW_PROJECT_TEST_FAIL -eq 'user') { [Console]::Error.WriteLine('gh: not signed in'); exit 1 }
    if ($env:NEW_PROJECT_TEST_FAIL -eq 'user-empty') { exit 0 }
    'tester'
}
if ($args[0] -eq 'api' -and $args -contains 'PATCH' -and $env:NEW_PROJECT_TEST_FAIL -eq 'default-setup') {
    # As gh does: the answer on stdout and the error on stderr, from a process of its own, which 2>&1 captures.
    pwsh -NoProfile -NonInteractive -Command "'stand-in answer'; [Console]::Error.WriteLine('gh: stand-in refusal (HTTP 403)')"
    exit 1
}
if ($args[0] -eq 'repo' -and $args[1] -eq 'create' -and $args -notcontains '--push') {
    $bare = Join-Path $env:NEW_PROJECT_TEST_REMOTES "$($args[2] -replace '/', '-').git"
    git init -q --bare $bare
    git remote add origin $bare
}
exit 0
'@

$newProject = Join-Path $template 'New-Project.ps1'
$calls = Join-Path $Work 'calls.log'

# Runs the copy of New-Project.ps1 in a child pwsh, as a person would, and returns its output, exit code and the calls
# the stand-ins recorded.
function Invoke-NewProject([string]$Name, [string]$GitHost, [string]$Fail = '', [string[]]$Extra = @(), [string]$Template = 'stand-in', [string]$Stack = 'python') {
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    if (Test-Path -LiteralPath "$calls.cache") { Remove-Item -LiteralPath "$calls.cache" -Force }
    $dest = Join-Path $Work $Name
    $env:NEW_PROJECT_TEST_HOST = $GitHost
    $env:NEW_PROJECT_TEST_FAIL = $Fail
    $env:NEW_PROJECT_TEST_STACK = $Stack
    $output = & pwsh -NoProfile -File $newProject -Path $dest -Template $Template -CreateRemote @Extra 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    [pscustomobject]@{
        Output   = $output
        ExitCode = $exitCode
        Calls    = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
        Path     = $dest
    }
}

$repositoryParameters = (Get-Command (Join-Path $repoRoot 'tools/Set-RepositoryBaseline.ps1')).Parameters
Check 'stand-ins: the real baseline script takes the parameters New-Project.ps1 passes' ($repositoryParameters.ContainsKey('Repo') -and $repositoryParameters.ContainsKey('Owner') -and $repositoryParameters.ContainsKey('RequireChecks')) "repository=$($repositoryParameters.Keys -join ',')"

Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
foreach ($case in @(
        ('Buffers', 'dotnet', ''),
        ('Collections.Providers', 'dotnet', ''),
        ('buffers', 'dotnet', 'Buffers'),
        ('Ncode.Buffers', 'dotnet', 'Buffers'),
        ('ncode.collections.providers', 'dotnet', 'Collections.Providers'),
        ('password-generator', 'dotnet', 'PasswordGenerator'),
        ('qso-viewer', 'python', ''),
        ('QsoViewer', 'node', 'qso-viewer'),
        ('QSO_Viewer', 'other', 'qso-viewer'),
        ('XMLParser', 'powershell', 'xml-parser'),
        ('.github', 'other', ''))) {
    $name, $stack, $expected = $case
    $refusal = Get-RepositoryNameRefusal $name $stack
    if ($expected -eq '') {
        Check "name rule: '$name' fits a $stack repository" ($null -eq $refusal) "refusal=$refusal"
    }
    else {
        Check "name rule: '$name' doesn't fit a $stack repository, and the refusal names '$expected'" ([bool]$refusal -and $refusal.Contains("Name the folder '$expected'.") -and $refusal.Contains('ADR-1001')) "refusal=$refusal"
    }
    $warning = Get-RepositoryNameWarning $name $stack
    if ($expected -eq '') {
        Check "name warning: '$name' fits a $stack repository, so no note" ($null -eq $warning) "warning=$warning"
    }
    else {
        Check "name warning: '$name' gets a note that names '$expected' and what a rename touches" ([bool]$warning -and $warning.Contains("The repository's name, '$name', doesn't fit") -and $warning.Contains("The name that fits is '$expected'.") -and $warning.Contains('1001-a-dotnet-repository-is-named-for-its-root-namespace') -and $warning.Contains('nuget.org trusted publishing policy') -and -not $warning.Contains('New-Project.ps1')) "warning=$warning"
    }
}
$refusal = Get-RepositoryNameRefusal '2fa' 'dotnet'
Check "name rule: '2fa' doesn't fit a dotnet repository, and the refusal names no folder that doesn't fit either" ([bool]$refusal -and -not $refusal.Contains('Name the folder')) "refusal=$refusal"
$warning = Get-RepositoryNameWarning '2fa' 'dotnet'
Check "name warning: '2fa' gets a note that names no name that doesn't fit either" ([bool]$warning -and -not $warning.Contains('The name that fits')) "warning=$warning"
foreach ($case in @(("Buffers`n", 'dotnet'), ("qso-viewer`n", 'python'))) {
    $name, $stack = $case
    Check "name rule: a name that ends in a line break doesn't fit a $stack repository" ($null -ne (Get-RepositoryNameRefusal $name $stack))
}

$savedNames = 'PATH', 'NEW_PROJECT_TEST_CALLS', 'NEW_PROJECT_TEST_HOST', 'NEW_PROJECT_TEST_FAIL', 'NEW_PROJECT_TEST_STACK', 'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0', 'GIT_CONFIG_KEY_1', 'GIT_CONFIG_VALUE_1', 'COPIER_CACHE_DIR'
$saved = @{}
foreach ($savedName in $savedNames) { $saved[$savedName] = [Environment]::GetEnvironmentVariable($savedName) }
try {
    $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
    $env:NEW_PROJECT_TEST_CALLS = $calls
    $env:GIT_CONFIG_COUNT = '2'
    $env:GIT_CONFIG_KEY_0 = 'user.name'
    $env:GIT_CONFIG_VALUE_0 = 'template-test'
    $env:GIT_CONFIG_KEY_1 = 'user.email'
    $env:GIT_CONFIG_VALUE_1 = 'template-test@example.invalid'
    # Each run must keep Copier's mirror in a folder of its own, not in the COPIER_CACHE_DIR it was given (#687).
    $sharedCache = Join-Path $Work 'shared-copier-cache'
    $env:COPIER_CACHE_DIR = $sharedCache

    # 1. GitHub.
    $r = Invoke-NewProject 'gh-app' 'github'
    $expected = @('gh repo create gh-app --public --source . --remote origin --push', 'gh api user --jq .login', "Set-RepositoryBaseline -Repo tester/gh-app") -join '|'
    Check 'github: after gh repo create, the baseline gets the repository, the signed-in user and the template''s checks' ($r.ExitCode -eq 0 -and (($r.Calls | Select-Object -Skip 1) -join '|') -eq $expected) "calls=$($r.Calls -join '|') output=$($r.Output)"
    Check 'github: copier gets no git_host answer, since copier.yml asks no host question' (-not [bool]($r.Calls[0] -like '*git_host*')) "calls=$($r.Calls -join '|')"
    $seen = "$(if (Test-Path -LiteralPath "$calls.cache") { Get-Content -LiteralPath "$calls.cache" | Select-Object -First 1 })"
    Check 'github: copier runs with a COPIER_CACHE_DIR of the run''s own, not the one it was given, and the run deletes it (#687)' ($r.ExitCode -eq 0 -and $seen -and $seen -ne $sharedCache -and -not (Test-Path -LiteralPath $seen) -and -not (Test-Path -LiteralPath $sharedCache)) "seen=$seen shared=$sharedCache"
    $agents = (git -C $r.Path show HEAD:AGENTS.md) -join "`n"
    Check 'github public: AGENTS.md keeps protect: none' ($agents.Contains("- integrate: pull-request`n- protect: none")) "agents=$agents"
    Check 'github public: copier gets no private_repository answer, so the files say the repository is public for transparency (ADR-0052)' (-not $r.Calls[0].Contains('private_repository')) "calls=$($r.Calls -join '|')"
    $r = Invoke-NewProject 'gh-private' 'github' '' @('-Visibility', 'private', '-NoBaseline')
    $agents = (git -C $r.Path show HEAD:AGENTS.md) -join "`n"
    Check 'github private: the first commit''s AGENTS.md says protect: hook in its Landing section, and nowhere else changes' ($r.ExitCode -eq 0 -and $r.Calls -ccontains 'gh repo create gh-private --private --source . --remote origin --push' -and $agents.Contains("- integrate: pull-request`n- protect: hook") -and $agents.Contains("## Conventions`n`n- protect: none") -and (Compress $r.Output).Contains((Compress 'AGENTS.md says - protect: hook'))) "calls=$($r.Calls -join '|') agents=$agents output=$($r.Output)"
    Check 'github private: copier gets private_repository=true, so the files say the repository is private (ADR-0052)' ($r.Calls[0].Contains('--data private_repository=true')) "calls=$($r.Calls -join '|')"
    $r = Invoke-NewProject 'gh-internal' 'github' '' @('-Visibility', 'internal', '-NoBaseline')
    Check 'github internal: copier gets private_repository=true, since GitHub reports an internal repository as private (ADR-0052)' ($r.ExitCode -eq 0 -and $r.Calls[0].Contains('--data private_repository=true') -and $r.Calls -ccontains 'gh repo create gh-internal --internal --source . --remote origin --push') "calls=$($r.Calls -join '|') output=$($r.Output)"
    # -Data answers private_repository over -Visibility; pwsh -File can't pass a hashtable, so this run goes through -Command.
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    $env:NEW_PROJECT_TEST_HOST = 'github'
    $env:NEW_PROJECT_TEST_FAIL = ''
    $env:NEW_PROJECT_TEST_STACK = 'python'
    $dataOutput = & pwsh -NoProfile -Command "& '$newProject' -Path '$(Join-Path $Work 'gh-private-data')' -Template stand-in -CreateRemote -Visibility private -NoBaseline -Data @{ private_repository = 'false' }" 2>&1 | Out-String
    $dataCalls = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
    $copierCall = "$($dataCalls | Where-Object { $_.StartsWith('copier ') } | Select-Object -First 1)"
    Check 'github private with -Data: -Data''s private_repository false wins over -Visibility private, once, with no private_repository=true (ADR-0052)' ($LASTEXITCODE -eq 0 -and ([regex]::Matches($copierCall, 'private_repository=')).Count -eq 1 -and $copierCall.Contains('--data private_repository=false')) "calls=$($dataCalls -join '|') output=$dataOutput"
    $r = Invoke-NewProject 'gh-private-noline' 'github' 'no-protect-line' @('-Visibility', 'private', '-NoBaseline')
    $agents = (git -C $r.Path show HEAD:AGENTS.md) -join "`n"
    Check 'github private: an AGENTS.md without a protect line gets the warning, and the run goes on' ($r.ExitCode -eq 0 -and (Compress $r.Output).Contains((Compress 'AGENTS.md has no protect line in its ## Landing section')) -and $agents -ceq "# Demo`n`n## Landing`n`n- integrate: pull-request`n`n## Conventions") "exit=$($r.ExitCode) agents=$agents output=$($r.Output)"
    $r = Invoke-NewProject 'gh-owner' 'github' '' @('-Owner', 'org')
    $expected = @('gh repo create org/gh-owner --public --source . --remote origin --push', "Set-RepositoryBaseline -Repo org/gh-owner") -join '|'
    Check 'github owner: -Owner names the owner, and the signed-in user isn''t read' ($r.ExitCode -eq 0 -and (($r.Calls | Select-Object -Skip 1) -join '|') -eq $expected) "calls=$($r.Calls -join '|') output=$($r.Output)"
    # A public project with its own CodeQL workflow turns CodeQL's default setup off between creating the repository and its first push.
    $env:NEW_PROJECT_TEST_CODEQL = '1'
    $savedRemotes = $env:NEW_PROJECT_TEST_REMOTES
    $env:NEW_PROJECT_TEST_REMOTES = Join-Path $Work 'remotes'
    try {
        $r = Invoke-NewProject 'gh-codeql' 'github' '' @('-NoBaseline')
        $warned = Invoke-NewProject 'gh-codeql-warn' 'github' 'default-setup' @('-NoBaseline')
        $warnedBaseline = Invoke-NewProject 'gh-codeql-warn-baseline' 'github' 'default-setup'
    }
    finally {
        $env:NEW_PROJECT_TEST_CODEQL = $null
        $env:NEW_PROJECT_TEST_REMOTES = $savedRemotes
    }
    Check 'github codeql: the check puts NEW_PROJECT_TEST_REMOTES back as it was, so no later check runs with its remotes folder' ($env:NEW_PROJECT_TEST_REMOTES -eq $savedRemotes) "remotes=$env:NEW_PROJECT_TEST_REMOTES"
    $codeqlRemote = Join-Path $Work 'remotes/gh-codeql.git'
    $warnRemote = Join-Path $Work 'remotes/gh-codeql-warn.git'
    $pushed = "$(git --git-dir=$codeqlRemote rev-parse --verify -q main 2>$null)".Trim()
    $warnPushed = "$(git --git-dir=$warnRemote rev-parse --verify -q main 2>$null)".Trim()
    $expected = @('gh repo create gh-codeql --public --source . --remote origin', 'gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup -f state=not-configured') -join '|'
    Check 'github codeql: a public project with .github/workflows/codeql.yml creates the repository, turns CodeQL''s default setup off, then pushes main, and a refused turn-off warns and still pushes' ($r.ExitCode -eq 0 -and (($r.Calls | Select-Object -Skip 1) -join '|') -eq $expected -and $pushed -and $warned.ExitCode -eq 0 -and (Compress $warned.Output).Contains((Compress "Couldn't turn CodeQL's default setup off")) -and $warnPushed) "calls=$($r.Calls -join '|') pushed=$pushed warned=$($warned.Output) output=$($r.Output)"
    # A refused turn-off's warning names the call and gh's error, not its answer, and how the setting gets turned off.
    $refused = Compress "Couldn't turn CodeQL's default setup off before the first push: gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup failed (gh: stand-in refusal (HTTP 403))."
    $byHand = Compress 'with: gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup -f state=not-configured; a failed CodeQL default-setup run'
    $warnText = Compress $warned.Output
    Check 'github codeql -NoBaseline: a refused turn-off warns with the call and gh''s error, not its answer, and gives the call to turn it off by hand' ($warnText.Contains($refused) -and $warnText.Contains((Compress '-NoBaseline skips tools/Set-RepositoryBaseline.ps1, so turn it off by hand, from')) -and $warnText.Contains($byHand) -and -not $warnText.Contains((Compress 'stand-in answer'))) "warned=$($warned.Output)"
    $baselineText = Compress $warnedBaseline.Output
    Check 'github codeql baseline: a refused turn-off warns with the call and gh''s error, and says the baseline, which runs next, turns it off' ($warnedBaseline.ExitCode -eq 0 -and $baselineText.Contains($refused) -and $baselineText.Contains((Compress 'tools/Set-RepositoryBaseline.ps1, which runs next, turns it off; a failed CodeQL default-setup run')) -and -not $baselineText.Contains((Compress 'turn it off by hand')) -and -not $baselineText.Contains((Compress 'stand-in answer')) -and $warnedBaseline.Calls -ccontains 'Set-RepositoryBaseline -Repo tester/gh-codeql-warn-baseline') "calls=$($warnedBaseline.Calls -join '|') output=$($warnedBaseline.Output)"
    # A private project keeps gh repo create --push beside its own CodeQL workflow: the turn-off is for a public project's first push.
    $env:NEW_PROJECT_TEST_CODEQL = '1'
    try { $r = Invoke-NewProject 'gh-codeql-private' 'github' '' @('-Visibility', 'private', '-NoBaseline') }
    finally { $env:NEW_PROJECT_TEST_CODEQL = $null }
    Check 'github codeql: a private project with .github/workflows/codeql.yml creates the repository with --push and makes no CodeQL default-setup call' ($r.ExitCode -eq 0 -and $r.Calls -ccontains 'gh repo create gh-codeql-private --private --source . --remote origin --push' -and -not [bool]($r.Calls -like '*default-setup*')) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'gh-none' 'github' '' @('-NoBaseline')
    Check 'github -NoBaseline: the repository is created and the baseline isn''t run' ($r.ExitCode -eq 0 -and [bool]($r.Calls -like 'gh repo create gh-none *') -and -not [bool]($r.Calls -like 'Set-*') -and -not [bool]($r.Calls -like 'gh api *')) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'gh-exit' 'github' 'baseline-exit'
    Check 'github exit 1: a baseline that exits 1 warns with the command to run it again and the run succeeds' ($r.ExitCode -eq 0 -and (Compress $r.Output).Contains((Compress "Couldn't protect the default branch:")) -and (Compress $r.Output).Contains((Compress 'Run it again with:'))) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'gh-fail' 'github' 'baseline'
    Check 'github failed: a baseline that fails warns with the command to run it again and the run succeeds' ($r.ExitCode -eq 0 -and (Compress $r.Output).Contains((Compress "Couldn't protect the default branch: Stand-in baseline failed. Run it again with:")) -and (Compress $r.Output).Contains((Compress "Set-RepositoryBaseline.ps1 -Repo tester/gh-fail"))) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'gh-user' 'github' 'user'
    Check 'github no user: a signed-in user gh can''t read warns with the command to run, naming the owner to fill in, and the run succeeds' ($r.ExitCode -eq 0 -and -not [bool]($r.Calls -like 'Set-*') -and (Compress $r.Output).Contains((Compress "Couldn't protect the default branch: Couldn't read the signed-in GitHub user. Run it again with:")) -and (Compress $r.Output).Contains((Compress "Set-RepositoryBaseline.ps1 -Repo <owner>/gh-user"))) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'gh-user-empty' 'github' 'user-empty'
    Check 'github empty user: a gh that prints no signed-in user warns with the command to run, naming the owner to fill in, and the run succeeds' ($r.ExitCode -eq 0 -and -not [bool]($r.Calls -like 'Set-*') -and (Compress $r.Output).Contains((Compress "Couldn't protect the default branch: Couldn't read the signed-in GitHub user. Run it again with:")) -and (Compress $r.Output).Contains((Compress "Set-RepositoryBaseline.ps1 -Repo <owner>/gh-user-empty"))) "calls=$($r.Calls -join '|') output=$($r.Output)"

    # 2. Any host but GitHub.
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    $message = try { & $newProject -Path (Join-Path $Work 'gl-app') -Template 'stand-in' -CreateRemote -Data @{ git_host = 'gitlab' }; '' } catch { $_.Exception.Message }
    $recorded = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
    Check 'gitlab: -Data git_host gitlab stops the script with the GitHub-only message' $message.Contains('NCodeGroup''s GitHub repositories only') "message=$message"
    Check 'gitlab: the script stops before copier runs, so no folder is made' (-not (Test-Path -LiteralPath (Join-Path $Work 'gl-app'))) "message=$message"
    Check 'gitlab: no stand-in is called' ($recorded.Count -eq 0) "calls=$($recorded -join '|')"

    # 3. A local clone of the template.
    $clone = Join-Path $Work 'template-clone'
    git init -q $clone
    git -C $clone remote add origin https://example.invalid/fork/project-template.git
    $r = Invoke-NewProject 'gh-clone' 'github' '' @('-NoBaseline') $clone
    $answers = (git -C $r.Path show HEAD:.copier-answers.yml) -join "`n"
    Check 'local clone: the first commit names the clone''s origin as the template''s address' ($r.ExitCode -eq 0 -and $answers.Contains('_src_path: https://example.invalid/fork/project-template.git') -and (Compress $r.Output).Contains((Compress 'the origin remote of'))) "answers=$answers output=$($r.Output)"

    # 4. The repository's name (ADR-0045).
    foreach ($fit in @(
            ('Buffers', 'dotnet', 'a .NET project named Buffers is created on GitHub'),
            ('Collections.Providers', 'dotnet', 'a .NET project named Collections.Providers is created on GitHub'),
            ('qso-viewer', 'python', 'a Python project named qso-viewer is created on GitHub'))) {
        $fitName, $fitStack, $fitTitle = $fit
        $r = Invoke-NewProject $fitName 'github' '' @('-NoBaseline') 'stand-in' $fitStack
        Check "name: $fitTitle" ($r.ExitCode -eq 0 -and $r.Calls -ccontains "gh repo create $fitName --public --source . --remote origin --push") "calls=$($r.Calls -join '|') output=$($r.Output)"
    }
    foreach ($misfit in @(
            ('password-generator', 'dotnet', 'PasswordGenerator', 'a .NET project named password-generator stops after copier, naming PasswordGenerator, with no gh call and no folder left'),
            ('QsoViewer', 'python', 'qso-viewer', 'a Python project named QsoViewer stops after copier, naming qso-viewer, with no gh call and no folder left'))) {
        $misfitName, $misfitStack, $suggested, $misfitTitle = $misfit
        $r = Invoke-NewProject $misfitName 'github' '' @('-NoBaseline') 'stand-in' $misfitStack
        Check "name: $misfitTitle" ($r.ExitCode -ne 0 -and (Squeeze $r.Output).Contains((Squeeze "Name the folder '$suggested'.")) -and -not [bool]($r.Calls -like 'gh *') -and [bool]($r.Calls -like 'copier *') -and -not (Test-Path -LiteralPath $r.Path)) "calls=$($r.Calls -join '|') output=$($r.Output)"
    }
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    $message = try { & $newProject -Path (Join-Path $Work 'NCode.Disposables') -Template 'stand-in' -CreateRemote -Data @{ stack = 'dotnet' }; '' } catch { $_.Exception.Message }
    $recorded = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
    Check 'name: -Data stack dotnet with NCode.Disposables stops before copier runs, naming Disposables' ($message.Contains("Name the folder 'Disposables'. Nothing was created.") -and $recorded.Count -eq 0 -and -not (Test-Path -LiteralPath (Join-Path $Work 'NCode.Disposables'))) "message=$message calls=$($recorded -join '|')"
    New-Item -ItemType Directory -Force (Join-Path $Work 'existing-buffers') | Out-Null
    $r = Invoke-NewProject 'existing-buffers' 'github' '' @('-NoBaseline') 'stand-in' 'dotnet'
    Check 'name: a .NET project in an existing empty folder named existing-buffers stops after copier, naming ExistingBuffers, with no gh call, and leaves the folder empty' ($r.ExitCode -ne 0 -and (Squeeze $r.Output).Contains((Squeeze "Name the folder 'ExistingBuffers'.")) -and -not [bool]($r.Calls -like 'gh *') -and [bool]($r.Calls -like 'copier *') -and (Test-Path -LiteralPath $r.Path -PathType Container) -and -not (Get-ChildItem -LiteralPath $r.Path -Force)) "calls=$($r.Calls -join '|') output=$($r.Output)"
    $r = Invoke-NewProject 'trailing-separator/' 'github' '' @('-NoBaseline') 'stand-in' 'python'
    Check 'name: a -Path that ends in a separator names the repository trailing-separator' ($r.ExitCode -eq 0 -and $r.Calls -ccontains 'gh repo create trailing-separator --public --source . --remote origin --push') "calls=$($r.Calls -join '|') output=$($r.Output)"
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    $env:NEW_PROJECT_TEST_HOST = 'github'
    $env:NEW_PROJECT_TEST_FAIL = ''
    $env:NEW_PROJECT_TEST_STACK = 'dotnet'
    $message = try { & $newProject -Path (Join-Path $Work 'Disposables') -Template 'stand-in' -CreateRemote -NoBaseline -Data @{ stack = 'dotnet' } *>&1 | Out-Null; '' } catch { $_.Exception.Message }
    $recorded = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
    Check 'name: -Data stack dotnet with Disposables runs copier and creates Disposables on GitHub' ($message -eq '' -and [bool]($recorded -like 'copier *stack=dotnet*') -and $recorded -ccontains 'gh repo create Disposables --public --source . --remote origin --push') "message=$message calls=$($recorded -join '|')"
    Check 'cache: a run in this process puts COPIER_CACHE_DIR back as it was (#687)' ($env:COPIER_CACHE_DIR -eq $sharedCache) "after=$env:COPIER_CACHE_DIR"
}
finally {
    foreach ($savedName in $savedNames) { [Environment]::SetEnvironmentVariable($savedName, $saved[$savedName]) }
}

''
if ($failures.Count) { "Kept the work folder: $Work"; "New-Project remote tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'New-Project remote tests: PASSED'
exit 0
