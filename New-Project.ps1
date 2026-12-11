<#
.SYNOPSIS
    Create a new repository from the project template: ask the template's questions, make the first commit, and
    optionally create the GitHub repository and push it.

.DESCRIPTION
    Runs `copier copy` (Copier from PATH, or through uvx), which asks the template's questions in the terminal —
    project name, description, stack, and build and test commands — and records the
    answers in .copier-answers.yml. -Data answers questions in advance so they aren't asked; -Defaults takes the
    default for every other question and asks nothing (project_name has no default, so pass it in -Data).
    When -Template is a local clone of the template, such as ., the answers name the clone's origin remote as the
    template's address instead of its folder, so the project updates from any PC; a clone without an origin address
    keeps the folder, with a warning. The template is for NCodeGroup's GitHub repositories only (ADR-0040): a -Data
    git_host other than github stops the script before Copier runs.

    Then initializes git on `main`, enables the template's Git hooks (core.hooksPath .githooks) and commits everything
    as the first commit. When Git already has a hooks path for the new repository, such as a global one, or hooks
    from a template folder in .git/hooks, it leaves them and warns, naming the command that runs the template's hooks.
    With -CreateRemote it first checks the folder's name against NCodeGroup's rule for repository names
    (NCodeGroup/.github ADR-1001, ADR-0045): for stack dotnet, the root namespace's PascalCase segments joined by '.',
    without a leading NCode., such as Buffers or Collections.Providers; for every other stack, lowercase kebab case,
    such as qso-viewer. A name that doesn't fit stops the script with an error that names the one that fits; it deletes
    the files Copier wrote and creates nothing on GitHub. When -Data answers stack, the name is checked before Copier
    asks anything. For a name that fits, it runs `gh repo create`, which creates the repository on GitHub, named after
    the destination folder, with the given -Visibility (public unless told otherwise), and pushes. With -Visibility
    private it first sets - protect: hook in the Landing section of the new project's AGENTS.md, before the first
    commit, since a private repository on GitHub Free has no rulesets and the pre-push hook is its only protection
    (the template's ADR-0056). It then runs
    tools/Set-RepositoryBaseline.ps1, which protects the default branch so changes reach it only through a pull
    request and requires the template's CI jobs to pass. -NoBaseline skips it. When it fails, or the signed-in GitHub
    user can't be read, the repository stays and a warning gives the command to run it again.
    With -CreateRemote and -Owner it answers repository with <Owner>/<folder name>, unless -Data answers it: a .NET
    library's README header links its CI, target framework, license and Scorecard badges to it (ADR-0055).
    -Visibility private or internal answers private_repository, so README.md, CONTRIBUTING.md and docs/replies.md say
    the repository is private, not public for transparency (the template's ADR-0052); -Data can answer it instead.

.EXAMPLE
    .\New-Project.ps1 -Path C:\src\qso-viewer                                    # local only
    .\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote                      # public, on GitHub
    .\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote -Visibility private  # private
    .\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote -Owner bixbots       # under a GitHub organization
    .\New-Project.ps1 -Path C:\src\Buffers -CreateRemote -Owner NCodeGroup -Data @{ stack = 'dotnet' }  # .NET: named for the root namespace NCode.Buffers
    .\New-Project.ps1 -Path $env:TEMP\demo -Template . -Defaults -Data @{ project_name = 'Demo'; stack = 'python' }   # asks nothing
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [string]$Template = 'https://github.com/NCodeGroup/project-template.git',
    [string]$Ref,
    [hashtable]$Data = @{},
    [switch]$Defaults,
    [switch]$CreateRemote,
    [switch]$NoBaseline,
    [string]$Owner,
    [ValidateSet('public', 'private', 'internal')][string]$Visibility = 'public'
)
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'tools\adopt\Adoption.psm1') -Force

function Invoke-Copier {
    # Copier keeps a template it reads over a URL, such as the default -Template, as a mirror in the user's cache and
    # adds a worktree of it for each render, so projects created, adopted or updated at once on one PC race on the
    # mirror's worktree entries (#687). This call keeps its mirror in a folder of its own, deleted afterwards, and puts
    # COPIER_CACHE_DIR back.
    $cacheBefore = $env:COPIER_CACHE_DIR
    $cache = Join-Path ([IO.Path]::GetTempPath()) "project-template-new-copier-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
    $env:COPIER_CACHE_DIR = $cache
    try {
        if (Get-Command copier -ErrorAction SilentlyContinue) { & copier @args }
        elseif (Get-Command uvx -ErrorAction SilentlyContinue) { & uvx --from copier copier @args }
        else { throw 'Copier not found. Install it with: uv tool install copier' }
        if ($LASTEXITCODE) { throw "copier exited with code $LASTEXITCODE." }
    }
    finally {
        $env:COPIER_CACHE_DIR = $cacheBefore
        if (Test-Path -LiteralPath $cache) { Remove-Item -LiteralPath $cache -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $cache) { Write-Warning "Couldn't delete Copier's cache folder for this project; delete it by hand: $cache" }
    }
}

# Copier reads --data values as YAML, so a list answer goes as a flow sequence: [claude, copilot].
function ConvertTo-CopierValue($Value) {
    if ($Value -is [Collections.IList]) { '[' + ($Value -join ', ') + ']' } else { "$Value" }
}

function Get-Answer([string[]]$Lines, [string]$Key) {
    $match = $Lines | Select-String "^${Key}:\s*(\S+)" | Select-Object -First 1
    if ($match) { $match.Matches[0].Groups[1].Value }
}

# A private repository on GitHub Free has no rulesets, so .githooks/pre-push is its default branch's only protection (the template's ADR-0056).
# .githooks/pre-push and Read-ProtectHook in tools/Set-RepositoryBaseline.ps1 read the same line of the Landing section; a change to how one finds it changes the others.
function Set-ProtectHook([string]$Root) {
    $file = Join-Path $Root 'AGENTS.md'
    $lines = @(if (Test-Path -LiteralPath $file) { Get-Content -LiteralPath $file })
    $index = -1
    $inLanding = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^## Landing\s*$') { $inLanding = $true }
        elseif ($lines[$i] -match '^## ') { $inLanding = $false }
        elseif ($inLanding -and $lines[$i] -match '^- protect:') { $index = $i; break }
    }
    if ($index -lt 0) {
        Write-Warning "AGENTS.md has no protect line in its ## Landing section. Add - protect: hook to it, so .githooks/pre-push refuses a push to main, the only protection a private repository on GitHub Free can have (the template's ADR-0056)."
        return
    }
    $lines[$index] = '- protect: hook'
    [IO.File]::WriteAllText($file, (($lines -join "`n") + "`n"))
    "AGENTS.md says - protect: hook: a private repository on GitHub Free can't have rulesets, so .githooks/pre-push is what refuses a push to main (the template's ADR-0056)."
}

if ((Test-Path $Path) -and (Get-ChildItem -LiteralPath $Path -Force | Select-Object -First 1)) { throw "$Path exists and is not empty." }
if ($Defaults -and -not $Data.project_name) { throw "-Defaults asks nothing, and project_name has no default. Add it: -Data @{ project_name = '<name>' }" }
if ($Data.ContainsKey('git_host') -and "$($Data['git_host'])" -ne 'github') { throw (Get-GitHubOnlyMessage "-Data answers git_host '$($Data['git_host'])'.") }
$fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path).TrimEnd([char]'\', [char]'/')
$repositoryName = Split-Path -Leaf $fullPath
$pathExisted = Test-Path -LiteralPath $fullPath
# NCodeGroup's rule for the repository's name (ADR-0045): checked before Copier when -Data answers stack, so nothing is asked or written.
if ($CreateRemote -and $Data.ContainsKey('stack')) {
    $refusal = Get-RepositoryNameRefusal $repositoryName "$($Data['stack'])"
    if ($refusal) { throw "$refusal Nothing was created." }
}
foreach ($key in 'user.name', 'user.email') {
    if (-not (git config $key)) { throw "Git has no $key. Set it with: git config --global $key ""<value>""" }
}
if ($Template -eq '.') { $Template = $PSScriptRoot }

$copierArgs = @('copy')
if ($Ref) { $copierArgs += '--vcs-ref', $Ref }
if ($Defaults) { $copierArgs += '--defaults' }
foreach ($k in $Data.Keys) { $copierArgs += '--data', "$k=$(ConvertTo-CopierValue $Data[$k])" }
# A library's README header links its badges to the repository -CreateRemote makes (ADR-0055).
if ($CreateRemote -and $Owner -and -not $Data.ContainsKey('repository')) { $copierArgs += '--data', "repository=$Owner/$repositoryName" }
# A private repository's README.md, CONTRIBUTING.md and docs/replies.md say it is private, not public for transparency (the template's ADR-0052); GitHub reports an internal one as private too.
if ($Visibility -ne 'public' -and -not $Data.ContainsKey('private_repository')) { $copierArgs += '--data', 'private_repository=true' }
$copierArgs += $Template, $Path
Invoke-Copier @copierArgs
if ($CreateRemote) {
    $refusal = Get-RepositoryNameRefusal $repositoryName (Get-Answer (Get-Content -LiteralPath (Join-Path $fullPath '.copier-answers.yml')) 'stack')
    if ($refusal) {
        # Deleted so the folder can be named again, also where only its case changes on a file system that ignores case.
        if ($pathExisted) { Get-ChildItem -LiteralPath $fullPath -Force | Remove-Item -Recurse -Force } else { Remove-Item -LiteralPath $fullPath -Recurse -Force }
        throw "$refusal The files Copier wrote are deleted, and nothing was created on GitHub."
    }
}
Set-TemplateSource (Resolve-Path -LiteralPath $Path).Path $Template

if ($CreateRemote -and $Visibility -eq 'private') { Set-ProtectHook $fullPath }

Push-Location $Path
try {
    $answers = Get-Content -LiteralPath .copier-answers.yml
    $message = ('Create project from project-template ' + (Get-Answer $answers '_commit')).TrimEnd()
    git init -b main | Out-Null
    # The template's versioned hooks, such as pre-push, unless Git
    # already runs other hooks here, such as a global hooks path (Get-GitHooksSetup): then a warning says how to run them.
    if (Test-Path -LiteralPath .githooks) {
        $hooksSetup = Get-GitHooksSetup
        if ($hooksSetup.HooksPath) { git config core.hooksPath .githooks }
        elseif ($hooksSetup.Note) { Write-Warning $hooksSetup.Note }
    }
    git add -A
    # Executable on Linux and macOS; Windows doesn't record the bit on its own.
    if (Test-Path -LiteralPath .githooks/pre-push) { git update-index --chmod=+x .githooks/pre-push }
    git commit -q -m $message
    if ($LASTEXITCODE) { throw 'The first commit failed.' }
    "Committed the new project in $((Get-Location).Path)."

    if ($CreateRemote) {
        $name = $repositoryName
        $fullName = if ($Owner) { "$Owner/$name" } else { $name }
        # A public project with its own CodeQL workflow turns CodeQL's default setup off before its first push: an
        # organization's security configuration can turn it on for a new repository, and its run on the first commit
        # fails beside the workflow's and can't be re-run, which holds a failed run on the default branch.
        if ($Visibility -eq 'public' -and (Test-Path -LiteralPath .github/workflows/codeql.yml)) {
            gh repo create $fullName "--$Visibility" --source . --remote origin
            if ($LASTEXITCODE) { throw 'Creating the remote repository failed.' }
            $turnOff = @(gh api -X PATCH 'repos/{owner}/{repo}/code-scanning/default-setup' -f state=not-configured 2>&1)
            if ($LASTEXITCODE) {
                # gh's error lines alone, which 2>&1 brings in as error records, not the answer it prints beside them.
                $why = (@($turnOff | Where-Object { $_ -is [Management.Automation.ErrorRecord] }) -join ' ').Trim()
                if (-not $why) { $why = 'gh printed no error' }
                $then = if ($NoBaseline) {
                    "-NoBaseline skips tools/Set-RepositoryBaseline.ps1, so turn it off by hand, from $((Get-Location).Path), with: gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup -f state=not-configured"
                }
                else { 'tools/Set-RepositoryBaseline.ps1, which runs next, turns it off' }
                Write-Warning "Couldn't turn CodeQL's default setup off before the first push: gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup failed ($why). $then; a failed CodeQL default-setup run on the first commit then needs deleting by hand."
            }
            git push -u origin main
            if ($LASTEXITCODE) { throw 'Pushing to the remote repository failed.' }
        }
        else {
            gh repo create $fullName "--$Visibility" --source . --remote origin --push
            if ($LASTEXITCODE) { throw 'Creating or pushing the remote repository failed.' }
        }

        if (-not $NoBaseline) {
            # The repository exists by now, so a failure here warns and says how to rerun instead of throwing it away.
            $baseline = Join-Path $PSScriptRoot 'tools/Set-RepositoryBaseline.ps1'
            $owner = $Owner
            try {
                if (-not $owner) {
                    $owner = "$(gh api user --jq .login)".Trim()
                    if ($LASTEXITCODE -or -not $owner) { $owner = '<owner>'; throw "Couldn't read the signed-in GitHub user." }
                }
                & $baseline -Repo "$owner/$name"
                if ($LASTEXITCODE) { throw "It failed for $name, as its output above says." }
            }
            catch {
                Write-Warning "Couldn't protect the default branch: $($_.Exception.Message) Run it again with: $baseline -Repo $owner/$name"
            }
        }
    }
}
finally { Pop-Location }
