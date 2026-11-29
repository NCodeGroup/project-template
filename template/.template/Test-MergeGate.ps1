# Copyright (c) 2026 Marcin Polewski
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
    Check, part by part, that a merge: auto repository's merge gate is complete.

.DESCRIPTION
    A repository whose AGENTS.md Landing section says merge: auto can land through auto-merge only while its merge gate
    (the template's ADR-0064) is complete. This script reads the gate and prints one line per part, as
    "merge gate: <part>: <state>", with " (<detail>)" when there is one. The parts, in order: pull requests required,
    force pushes refused, deletion refused, stale approvals dismissed on push, every conversation resolved, one approval,
    of the last push, no bypass actor, merge queue, required checks on an up-to-date branch, one required check per job
    the template renders, code scanning by CodeQL, the review bot's approver, secret scanning, secret scanning push
    protection and allow auto-merge. Each part is present, missing, not readable (the token can't see it) or not required (a private repository runs no
    CodeQL).

    The last line is the summary: "merge gate: complete", "merge gate: incomplete (<n> missing: <parts>[; <m> not
    readable: <parts>])", "merge gate: unreadable (<why>)", "merge gate: unenforceable (<why>)" for a repository whose
    plan gives it no ruleset, or "merge gate: not required (<why>)" under merge: person, the default. The exit code is 0
    for complete or not required, 1 for incomplete or unenforceable, and 2 for unreadable: nothing missing, but
    something not readable.

    It only reads. It reads every file from the default branch through gh's REST API, so GH_TOKEN or a gh login must
    reach the repository; the rulesets of the organization that apply to the default branch count too.

.PARAMETER Repository
    The repository as owner/name. Defaults to GH_REPO, then to the clone's origin remote.

.PARAMETER WithoutAutoMerge
    Leaves out the allow auto-merge part, for tools/Set-RepositoryBaseline.ps1, which turns it on once every other part
    is present.

.PARAMETER Landing
    For the landing stage, before it turns on auto-merge: exits 1 unless the gate is complete, whatever else it finds,
    and adds the part no open merge-gate issue.

.EXAMPLE
    ./.template/Test-MergeGate.ps1 -Repository NCodeGroup/Buffers
#>

[CmdletBinding()]
param([string]$Repository = $env:GH_REPO, [switch]$WithoutAutoMerge, [switch]$Landing)

$ErrorActionPreference = 'Stop'

# With -Landing, every exit that isn't 0 is 1.
function Get-ExitCode([int]$Code) { if ($Landing -and $Code) { 1 } else { $Code } }

# Calls GitHub's REST API through gh and returns the HTTP status and the body, read from the response's own status line
# (--include), so stderr stays out of the body. A call that got no response has no status.
# tools/Set-RepositoryBaseline.ps1 has the same function; a change to one belongs in both.
function Invoke-HostApi([string]$Path) {
    $lines = @(& gh api --include $Path 2>$null)
    $status = $null
    if ($lines.Count -and $lines[0] -match '^HTTP/\S+\s+(\d{3})\b') { $status = [int]$Matches[1] }
    $blank = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $lines[$i].Trim()) { $blank = $i; break } }
    $body = if ($blank -ge 0 -and $blank -lt $lines.Count - 1) { $lines[($blank + 1)..($lines.Count - 1)] -join "`n" } else { '' }
    [pscustomobject]@{ Status = $status; Body = $body }
}

# Why a call failed: the status and, when the answer has one, the API's message.
function Get-FailureReason($Response) {
    if ($null -eq $Response.Status) { return 'no response' }
    $message = try { "$(($Response.Body | ConvertFrom-Json -ErrorAction Stop).message)" } catch { '' }
    "HTTP $($Response.Status)$(if ($message) { ": $message" })"
}

# The text of a file as the contents API answers it; $null when it isn't base64 UTF-8 text.
function Get-ContentText([string]$Body) {
    try {
        $answer = $Body | ConvertFrom-Json -ErrorAction Stop
        if ($answer.encoding -ne 'base64' -or $null -eq $answer.content) { return $null }
        [Text.UTF8Encoding]::new($false, $true).GetString([Convert]::FromBase64String(($answer.content -replace '\s', '')))
    }
    catch { $null }
}

# A file of the default branch: Missing for a 404, else its Text, or Why when it can't be read.
function Get-RepositoryFile([string]$File) {
    $read = Invoke-HostApi "repos/$Repository/contents/${File}?ref=$branch"
    if ($read.Status -eq 404) { return @{ Missing = $true; Text = $null; Why = $null } }
    if ($read.Status -ne 200) { return @{ Missing = $false; Text = $null; Why = "couldn't read ${File}: $(Get-FailureReason $read)" } }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return @{ Missing = $false; Text = $null; Why = "couldn't read ${File}: the contents API sent no base64 UTF-8 text" } }
    @{ Missing = $false; Text = $text; Why = $null }
}

# The Landing section's merge value, read as Get-LandingValue in workflow/Get-PlanState.ps1 does: the first word, with
# backticks or double quotes stripped. person without a line.
function Get-MergeValue([string]$Text) {
    $inLanding = $false
    foreach ($line in $Text -split '\r?\n') {
        if ($line -match '^## Landing\s*$') { $inLanding = $true; continue }
        if ($inLanding -and $line -match '^## ') { break }
        if ($inLanding -and $line -match '^- merge:\s*(\S.*)$') {
            $value = $Matches[1].Trim()
            if ($value -match '^`(.+)`$' -or $value -match '^"(.+)"$') { $value = $Matches[1].Trim() }
            return ($value -split '\s+')[0]
        }
    }
    'person'
}

# Whether an active branch ruleset applies to the default branch: it names ~DEFAULT_BRANCH, ~ALL or the branch, and its
# exclude doesn't name the branch (the template's ADR-0064).
function Test-OnBranch($Ruleset, [string]$Branch) {
    if ($Ruleset.target -ne 'branch' -or $Ruleset.enforcement -ne 'active') { return $false }
    $include = @($Ruleset.conditions.ref_name.include)
    $exclude = @($Ruleset.conditions.ref_name.exclude)
    if ($exclude -contains "refs/heads/$Branch" -or $exclude -contains '~DEFAULT_BRANCH') { return $false }
    [bool]($include -contains '~DEFAULT_BRANCH' -or $include -contains '~ALL' -or $include -contains "refs/heads/$Branch")
}

if (-not $Repository) {
    $remote = "$(git -C (Split-Path -Parent $PSScriptRoot) remote get-url origin 2>$null)".Trim()
    if ($remote -match 'github\.com[/:]([^/]+/[^/]+?)(?:\.git)?/?$') { $Repository = $Matches[1] }
}
if (-not $Repository -or $Repository -notmatch '^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_][A-Za-z0-9._-]{0,99}\z') { throw 'Pass -Repository <owner/name>.' }

$infoRead = Invoke-HostApi "repos/$Repository"
$info = if ($infoRead.Status -eq 200) { try { $infoRead.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null } }
if (-not $info -or -not $info.default_branch) {
    $why = if ($infoRead.Status -eq 200) { 'an answer that is not JSON with a default branch' } else { Get-FailureReason $infoRead }
    Write-Output "merge gate: unreadable (couldn't read repos/${Repository}: $why)"
    exit (Get-ExitCode 2)
}
$branch = "$($info.default_branch)"

$agents = Get-RepositoryFile 'AGENTS.md'
if ($agents.Why) { Write-Output "merge gate: unreadable ($($agents.Why))"; exit (Get-ExitCode 2) }
$merge = if ($agents.Missing) { 'person' } else { Get-MergeValue $agents.Text }
if ($merge -cne 'auto') {
    $says = if ($merge -ceq 'person') { 'merge: person' } else { "merge: $merge, which is neither person nor auto, so the repository lands as under merge: person" }
    $outside = if ($Landing) { '; nothing lands through auto-merge outside merge: auto' } else { '' }
    Write-Output "merge gate: not required (AGENTS.md's Landing section says $says$outside)"
    exit $(if ($Landing) { 1 } else { 0 })
}

# The rulesets: every one read in full, or why they couldn't be.
$rulesetsWhy = $null
$rulesets = @()
$list = Invoke-HostApi "repos/$Repository/rulesets"
if ($list.Status -eq 403 -and (Get-FailureReason $list) -like '*Upgrade to GitHub*') {
    Write-Output "merge gate: unenforceable ($(Get-FailureReason $list); a repository whose plan gives it no ruleset can't require any part of the gate, so it can't say merge: auto, and a person merges its pull requests; the template's ADR-0064 and ADR-0056)"
    exit 1
}
$summaries = @()
if ($list.Status -eq 200) {
    try { $summaries = @($list.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $rulesetsWhy = "couldn't read the rulesets: an answer that is not JSON" }
}
else { $rulesetsWhy = "couldn't read the rulesets: $(Get-FailureReason $list)" }
if (-not $rulesetsWhy) {
    foreach ($summary in $summaries) {
        $one = Invoke-HostApi "repos/$Repository/rulesets/$($summary.id)"
        $full = if ($one.Status -eq 200) { try { $one.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null } }
        if ($full) { $rulesets += $full; continue }
        $rulesetsWhy = "couldn't read ruleset $($summary.id): $(if ($one.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $one })"
        break
    }
}
$applying = @($rulesets | Where-Object { Test-OnBranch $_ $branch })
$rules = @($applying | ForEach-Object { @($_.rules) } | Where-Object { $_ })

$parts = [System.Collections.Generic.List[object]]::new()
function Add-Part([string]$Name, [string]$State, [string]$Detail = '') {
    $parts.Add([pscustomobject]@{ Name = $Name; State = $State; Detail = $Detail })
}
# A ruleset part: not readable when the rulesets weren't, present when $Present, else missing with the usual detail.
function Add-RulesetPart([string]$Name, [bool]$Present, [string]$Fix = 'tools/Set-RepositoryBaseline.ps1 sets it') {
    if ($rulesetsWhy) { Add-Part $Name 'not readable' $rulesetsWhy }
    elseif ($Present) { Add-Part $Name 'present' }
    else { Add-Part $Name 'missing' "no active ruleset on $branch has it; $Fix" }
}
# The jobs the template renders for the repository, from its .copier-answers.yml (D4).
function Get-RequiredContexts([string]$AnswersText) {
    function Read-Answer([string]$Key) {
        $line = [regex]::Match($AnswersText, "(?m)^${Key}:[ \t]*([^\r\n]*?)[ \t]*\r?$")
        if ($line.Success) { ($line.Groups[1].Value -replace '\s+#.*$', '').Trim().Trim('"', "'") }
    }
    $contexts = @('build-and-test')
    if ((Read-Answer 'stack') -ceq 'dotnet' -and (Read-Answer 'nuget_package') -ceq 'true') { $contexts += 'reproducible-build' }
    if ((Read-Answer 'contributions') -ceq 'open') { $contexts += 'Check sign-off' }
    $contexts
}
function Get-RuleParameters([string]$Type) { @($rules | Where-Object { $_.type -eq $Type } | ForEach-Object { $_.parameters }) }

$pullRequests = @(Get-RuleParameters 'pull_request')
Add-RulesetPart 'pull requests required' ([bool]@($rules | Where-Object type -eq 'pull_request').Count)
Add-RulesetPart 'force pushes refused' ([bool]@($rules | Where-Object type -eq 'non_fast_forward').Count)
Add-RulesetPart 'deletion refused' ([bool]@($rules | Where-Object type -eq 'deletion').Count)
Add-RulesetPart 'stale approvals dismissed on push' ([bool]@($pullRequests | Where-Object { $_.dismiss_stale_reviews_on_push -eq $true }).Count)
Add-RulesetPart 'every conversation resolved' ([bool]@($pullRequests | Where-Object { $_.required_review_thread_resolution -eq $true }).Count)
Add-RulesetPart 'one approval, of the last push' ([bool]@($pullRequests | Where-Object { [int]$_.required_approving_review_count -ge 1 -and $_.require_last_push_approval -eq $true }).Count) "tools/Set-RepositoryBaseline.ps1 requires it once NCode Review's approver is set up"

# D5: a ruleset answer without bypass_actors, which GitHub sends to someone who can't edit it, is never present.
if ($rulesetsWhy) { Add-Part 'no bypass actor' 'not readable' $rulesetsWhy }
elseif (-not $applying.Count) { Add-Part 'no bypass actor' 'missing' "no active ruleset on $branch has it; tools/Set-RepositoryBaseline.ps1 sets it" }
else {
    $withActors = @($applying | Where-Object { $_.PSObject.Properties['bypass_actors'] -and @($_.bypass_actors).Count })
    $without = @($applying | Where-Object { -not $_.PSObject.Properties['bypass_actors'] })
    if ($withActors.Count) { Add-Part 'no bypass actor' 'missing' "'$($withActors[0].name)' lets $(@($withActors[0].bypass_actors).Count) actor(s) bypass it" }
    elseif ($without.Count) { Add-Part 'no bypass actor' 'not readable' "GitHub shows a ruleset's bypass actors only to someone who can edit it" }
    else { Add-Part 'no bypass actor' 'present' }
}

Add-RulesetPart 'merge queue' ([bool]@($rules | Where-Object type -eq 'merge_queue').Count)
Add-RulesetPart 'required checks on an up-to-date branch' ([bool]@(Get-RuleParameters 'required_status_checks' | Where-Object { $_.strict_required_status_checks_policy -eq $true }).Count) 'run tools/Set-RepositoryBaseline.ps1 with -RequireChecks'

# Part 10: the jobs the template renders, each required from GitHub Actions (D4).
$answers = Get-RepositoryFile '.copier-answers.yml'
if ($answers.Why) { Add-Part 'required checks' 'not readable' $answers.Why }
elseif ($answers.Missing) { Add-Part 'required checks' 'not readable' "no .copier-answers.yml names the repository's stack, so the gate can't tell which checks it needs" }
else {
    $contexts = @(Get-RequiredContexts $answers.Text)
    $checks = @(Get-RuleParameters 'required_status_checks' | ForEach-Object { @($_.required_status_checks) } | Where-Object { $_ })
    $owner, $repoName = $Repository -split '/', 2
    foreach ($context in $contexts) {
        $name = "required check $context"
        if ($rulesetsWhy) { Add-Part $name 'not readable' $rulesetsWhy; continue }
        $found = @($checks | Where-Object { $_.context -ceq $context })
        if (-not $found.Count) {
            Add-Part $name 'missing' "not required; run tools/Set-RepositoryBaseline.ps1 -Repo $repoName -Owner $owner -RequireChecks '$($contexts -join ',')' from a project-template clone"
        }
        elseif (@($found | Where-Object { $_.integration_id -eq 15368 }).Count) { Add-Part $name 'present' }
        else {
            $id = $found[0].integration_id
            Add-Part $name 'missing' "required from $(if ($null -eq $id) { 'any app, not GitHub Actions' } else { "app $id" })"
        }
    }
}

if ($info.private) { Add-Part 'code scanning by CodeQL' 'not required' "CodeQL runs only in a public repository; the template's ADR-0056" }
else {
    $codeQL = @(Get-RuleParameters 'code_scanning' | Where-Object { @($_.code_scanning_tools | ForEach-Object { $_.tool }) -contains 'CodeQL' })
    Add-RulesetPart 'code scanning by CodeQL' ([bool]$codeQL.Count)
}

# Part 12: the review bot's approver, which needs the workflow's inputs and the environment's secret.
$review = Get-RepositoryFile '.github/workflows/code-review.yml'
if ($review.Why) { Add-Part "the review bot's approver" 'not readable' $review.Why }
elseif ($review.Missing) { Add-Part "the review bot's approver" 'missing' 'no .github/workflows/code-review.yml' }
elseif ($review.Text -notmatch '(?m)^\s+approve:\s*["'']?true["'']?\s*(#.*)?$' -or $review.Text -notmatch '(?m)^\s+approver-private-key:\s*\S') {
    Add-Part "the review bot's approver" 'missing' "code-review.yml doesn't pass approve: true and approver-private-key"
}
else {
    $secret = Invoke-HostApi "repos/$Repository/environments/code-review/secrets/NCODE_REVIEW_APPROVER_PRIVATE_KEY"
    if ($secret.Status -eq 200) { Add-Part "the review bot's approver" 'present' }
    elseif ($secret.Status -eq 404) { Add-Part "the review bot's approver" 'missing' 'its code-review environment has no NCODE_REVIEW_APPROVER_PRIVATE_KEY: run tools/Enable-CodeReview.ps1 -ApproverPrivateKeyPath from NCodeGroup/code-review' }
    else { Add-Part "the review bot's approver" 'not readable' "couldn't read the approver's secret: $(Get-FailureReason $secret)" }
}

# Parts 13 and 14: secret scanning, as the repository's answer shows it to an admin.
$analysis = $info.PSObject.Properties['security_and_analysis']
foreach ($pair in @(@('secret scanning', 'secret_scanning'), @('secret scanning push protection', 'secret_scanning_push_protection'))) {
    $setting = if ($analysis -and $analysis.Value) { $analysis.Value.PSObject.Properties[$pair[1]] }
    if (-not $setting -or -not $setting.Value) { Add-Part $pair[0] 'not readable' 'GitHub shows it to an admin only' }
    elseif ("$($setting.Value.status)" -eq 'enabled') { Add-Part $pair[0] 'present' }
    else { Add-Part $pair[0] 'missing' 'tools/Set-RepositoryBaseline.ps1 turns it on in a public repository' }
}

# Part 15: "Allow auto-merge", which the baseline turns on only once every other part is present.
if (-not $WithoutAutoMerge) {
    $autoMerge = $info.PSObject.Properties['allow_auto_merge']
    if (-not $autoMerge -or $null -eq $autoMerge.Value) { Add-Part 'allow auto-merge' 'not readable' 'GitHub shows it only to someone who may change it' }
    elseif ($autoMerge.Value -eq $true) { Add-Part 'allow auto-merge' 'present' }
    else { Add-Part 'allow auto-merge' 'missing' 'tools/Set-RepositoryBaseline.ps1 turns it on once every other part is present' }
}

# Part 16, only with -Landing: no open merge-gate issue.
if ($Landing) {
    $issuesRead = Invoke-HostApi "repos/$Repository/issues?labels=merge-gate&state=open&per_page=100"
    $open = $null
    if ($issuesRead.Status -eq 200) { try { $open = @($issuesRead.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $open = $null } }
    if ($null -eq $open) {
        $why = if ($issuesRead.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $issuesRead }
        Add-Part 'no open merge-gate issue' 'not readable' "couldn't read the open merge-gate issues: $why"
    }
    else {
        $issues = @($open | Where-Object { $_ -and -not $_.PSObject.Properties['pull_request'] } | Sort-Object { [int]$_.number })
        if ($issues.Count) { Add-Part 'no open merge-gate issue' 'missing' "#$($issues[0].number) is open: $($issues[0].html_url)" }
        else { Add-Part 'no open merge-gate issue' 'present' }
    }
}

foreach ($part in $parts) { Write-Output "merge gate: $($part.Name): $($part.State)$(if ($part.Detail) { " ($($part.Detail))" })" }
$missing = @($parts | Where-Object State -eq 'missing')
$unreadable = @($parts | Where-Object State -eq 'not readable')
if ($missing.Count) {
    $text = "$($missing.Count) missing: $(($missing.Name) -join ', ')"
    if ($unreadable.Count) { $text += "; $($unreadable.Count) not readable: $(($unreadable.Name) -join ', ')" }
    Write-Output "merge gate: incomplete ($text)"
    exit 1
}
if ($unreadable.Count) {
    Write-Output "merge gate: unreadable ($($unreadable.Count) not readable: $(($unreadable.Name) -join ', '))"
    exit (Get-ExitCode 2)
}
Write-Output 'merge gate: complete'
exit 0
