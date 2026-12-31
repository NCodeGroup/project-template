<#
.SYNOPSIS
    Test the merge gate check, .template\Test-MergeGate.ps1.

.DESCRIPTION
    A stand-in for gh serves one repository, NCodeGroup/sample, or the one its state names, such as NCodeGroup/.github, from a state file: its settings, its files on the
    default branch, its rulesets, the secret of NCode Review's approver, and its issues and labels; it records every call
    and keeps what a write changes. The test first checks that `gh` resolves to it. It runs the script against a complete
    public .NET library and checks that every part is present and the exit code is 0, then breaks one part at a time and
    checks that the part is missing, the summary says the gate is incomplete and the exit code is 1. It checks merge:
    person (and no AGENTS.md, and a value that is neither person nor auto), an AGENTS.md it can't read, a repository
    whose plan gives it no ruleset (unenforceable), rulesets it can't read, a ruleset answer without bypass_actors, a
    private repository, and a ruleset that is not active or does not apply to the default branch.
    It checks that release: none with a container_dockerfile answer warns that no release publishes the images, that one
    with a helm_chart answer warns the same for the charts, and that answers it can't read warn that it can't say (the
    exit code unchanged each time), and that release: tag+release warns nothing.
    It checks -Merge auto, which checks the gate as merge: auto without reading AGENTS.md, and refuses it with -Landing
    or -KeepIssue or with any other value.
    It checks -Landing -PullRequest: where the approver's secret can't be read, the approver is present only when the
    newest review by ncode-review-approver[bot], a Bot, approves the pull request's head; any other review, a review of
    an older commit, a person with that login, and a read that fails leave it not readable, a secret answered 404 stays
    missing, and -PullRequest without -Landing, or below 1, is refused.
    It checks that the description's Release: line is present when it names the version version.json holds at the head,
    missing when it names another or starts with a version that isn't major.minor.patch alone, also without a
    version.json, not required without a line, for a major.minor.patch line without a version.json or under release:
    none, and not readable when a read fails. It checks that the landing is refused while another landing pull request,
    one in the merge queue included, names the same release.
    Prints PASS or FAIL per check and exits 1 on any failure. The checks take seconds.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-merge-gate-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-MergeGate.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-merge-gate-test-$PID")
)
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Text([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n"), [Text.UTF8Encoding]::new($false))
}

if (Test-Path -LiteralPath $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$bin = Join-Path $Work 'bin'
New-Item -ItemType Directory -Force $bin | Out-Null

# The stand-in for gh. It serves repos/NCodeGroup/sample, or the repository that repo below names, from state.json and records every call in calls.log.
#   repo              the repository it serves, owner/name; NCodeGroup/sample when not set
#   info              the repository's answer
#   files             file name -> text, fail:<code> or notbase64 (an answer that isn't base64); a file not in it is a 404
#   headFiles         the same for a read whose ref is a commit's hash, such as a pull request's head
#   rulesets          a list of rulesets (ids 101, 102, ...), 'upgrade' (HTTP 403, as for a plan without rulesets) or fail:<code>
#   rulesetsCut       true leaves the end off the list of rulesets
#   rulesetFail       fail:<code> refuses every read of one ruleset
#   secret            present, missing or fail:<code>: the approver's secret in the code-review environment
#   issues            the repository's issues, or fail:<code> for the read of the open ones
#   issuesCut         true leaves the end off the list of open issues
#   labelExists       whether the merge-gate label exists
#   issueCreateFail   fail:<code> refuses a new issue
#   issueCreateWarn   true writes a warning to stderr before a new issue is answered
#   pulls             pull request number -> @{ head = <sha>; body = <description>; reviews = <list> }, whose reviews
#                     are a list, notjson, cut (a list whose end is missing) or fail:<code>, or
#                     fail:<code>; a number not in it is a 404
#   openPulls         the list of open pull requests, notalist, brokenlist (a body that starts as a list and isn't
#                     JSON), cutlist (a list whose end is missing) or fail:<code>; none when not set
#   events            pull request number -> the names of its events, oldest first, or fail:<code>
# Writes persist to state.json. -f k=v, -F k=v and -F k=@file give fields; k[]=v makes a list.
Write-Text (Join-Path $bin 'gh.ps1') @'
$log = Join-Path $PSScriptRoot 'calls.log'
Add-Content -LiteralPath $log -Value ($args -join ' ')
$stateFile = Join-Path $PSScriptRoot 'state.json'
$state = Get-Content -Raw -LiteralPath $stateFile | ConvertFrom-Json -AsHashtable
function Save { Set-Content -LiteralPath $stateFile -Value (ConvertTo-Json -InputObject $state -Depth 20) }
$include = $false; $method = $null; $path = $null; $fields = [ordered]@{}
$i = 1
while ($i -lt $args.Count) {
    $a = "$($args[$i])"
    if ($a -ceq '--include') { $include = $true }
    elseif ($a -ceq '-X') { $i++; $method = "$($args[$i])" }
    elseif ($a -ceq '-f' -or $a -ceq '-F') {
        $i++
        $k, $v = "$($args[$i])" -split '=', 2
        if ($a -ceq '-F' -and $v.StartsWith('@')) { $v = Get-Content -Raw -LiteralPath $v.Substring(1) }
        if ($k.EndsWith('[]')) {
            $k = $k.Substring(0, $k.Length - 2)
            $fields[$k] = if ($fields.Contains($k)) { @($fields[$k]) + $v } else { @($v) }
        }
        else { $fields[$k] = $v }
    }
    else { $path = $a }
    $i++
}
if (-not $method) { $method = if ($fields.Count) { 'POST' } else { 'GET' } }
# Answers with a status and a body; with --include the status line and a header come first, as gh prints them. A status
# of 300 or more exits 1, as gh does.
function Out-Answer([int]$Status, $Body) {
    if ($include) { "HTTP/2.0 $Status Status"; 'Content-Type: application/json'; '' }
    if ($null -ne $Body) { if ($Body -is [string]) { if ($Body) { $Body } } else { ConvertTo-Json -InputObject $Body -Depth 20 -Compress } }
    if ($Status -ge 300) { exit 1 }
    exit 0
}
function Get-FailCode($Value) { if ("$Value" -match '^fail:(\d+)$') { [int]$Matches[1] } else { 0 } }
# A list of objects as JSON without the bracket that ends it.
function Get-CutList($List) { (ConvertTo-Json -InputObject @($List) -Depth 20 -Compress).TrimEnd(']') }
function Out-Fail([int]$Code) { Out-Answer $Code @{ message = "Stand-in refused with $Code" } }
$base = "repos/$(if ($state.repo) { $state.repo } else { 'NCodeGroup/sample' })"
$pathOnly, $query = "$path" -split '\?', 2
if ($pathOnly -eq $base -and $method -eq 'GET') {
    $code = Get-FailCode $state.info
    if ($code) { Out-Fail $code }
    Out-Answer 200 $state.info
}
if ($pathOnly -like "$base/contents/*" -and $method -eq 'GET') {
    $file = $pathOnly.Substring("$base/contents/".Length)
    $held = if ("$query" -cmatch '(^|&)ref=[0-9a-f]{40}(&|$)') { $state.headFiles } else { $state.files }
    $text = if ($held) { $held[$file] }
    if ($null -eq $text) { Out-Answer 404 @{ message = 'Not Found' } }
    $code = Get-FailCode $text
    if ($code) { Out-Fail $code }
    if ($text -eq 'notbase64') { Out-Answer 200 @{ type = 'file'; encoding = 'none'; content = '' } }
    Out-Answer 200 @{ type = 'file'; encoding = 'base64'; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text)) }
}
if ($pathOnly -eq "$base/rulesets" -and $method -eq 'GET') {
    if ("$($state.rulesets)" -eq 'upgrade') { Out-Answer 403 @{ message = 'Upgrade to GitHub Pro or make this repository public to enable this feature.' } }
    $code = Get-FailCode $state.rulesets
    if ($code) { Out-Fail $code }
    $list = @(for ($n = 0; $n -lt @($state.rulesets).Count; $n++) { @{ id = 101 + $n; name = @($state.rulesets)[$n].name } })
    if ($state.rulesetsCut) { Out-Answer 200 (Get-CutList $list) }
    Out-Answer 200 $list
}
if ($pathOnly -match "^$base/rulesets/(\d+)$" -and $method -eq 'GET') {
    $code = Get-FailCode $state.rulesetFail
    if ($code) { Out-Fail $code }
    $index = [int]$Matches[1] - 101
    if ($index -lt 0 -or $index -ge @($state.rulesets).Count) { Out-Answer 404 @{ message = 'Not Found' } }
    Out-Answer 200 @($state.rulesets)[$index]
}
if ($pathOnly -eq "$base/environments/code-review/secrets/NCODE_REVIEW_APPROVER_PRIVATE_KEY" -and $method -eq 'GET') {
    $code = Get-FailCode $state.secret
    if ($code) { Out-Fail $code }
    if ($state.secret -eq 'present') { Out-Answer 200 @{ name = 'NCODE_REVIEW_APPROVER_PRIVATE_KEY' } }
    Out-Answer 404 @{ message = 'Not Found' }
}
if ($pathOnly -eq "$base/pulls" -and $method -eq 'GET') {
    $code = Get-FailCode $state.openPulls
    if ($code) { Out-Fail $code }
    if ("$($state.openPulls)" -ceq 'notalist') { Out-Answer 200 @{ message = 'No list' } }
    if ("$($state.openPulls)" -ceq 'brokenlist') { Out-Answer 200 '[not JSON' }
    if ("$($state.openPulls)" -ceq 'cutlist') { Out-Answer 200 '[{"number": 11' }
    $page = if ("$query" -match '(^|&)page=(\d+)') { [int]$Matches[2] } else { 1 }
    $all = @($state.openPulls | Where-Object { $_ })
    Out-Answer 200 @($all | Select-Object -Skip (($page - 1) * 100) -First 100)
}
if ($pathOnly -match "^$base/issues/(\d+)/events$" -and $method -eq 'GET') {
    $events = if ($state.events) { $state.events[$Matches[1]] }
    $code = Get-FailCode $events
    if ($code) { Out-Fail $code }
    $page = if ("$query" -match '(^|&)page=(\d+)') { [int]$Matches[2] } else { 1 }
    $all = @($events | Where-Object { $_ } | ForEach-Object { @{ event = $_ } })
    Out-Answer 200 @($all | Select-Object -Skip (($page - 1) * 100) -First 100)
}
if ($pathOnly -match "^$base/pulls/(\d+)$" -and $method -eq 'GET') {
    $pulls = $state.pulls
    $code = Get-FailCode $pulls
    if ($code) { Out-Fail $code }
    $pull = if ($pulls) { $pulls[$Matches[1]] }
    if (-not $pull) { Out-Answer 404 @{ message = 'Not Found' } }
    Out-Answer 200 @{ number = [int]$Matches[1]; body = $pull.body; head = @{ sha = $pull.head } }
}
if ($pathOnly -match "^$base/pulls/(\d+)/reviews$" -and $method -eq 'GET') {
    $pull = if ($state.pulls) { $state.pulls[$Matches[1]] }
    if (-not $pull) { Out-Answer 404 @{ message = 'Not Found' } }
    $code = Get-FailCode $pull.reviews
    if ($code) { Out-Fail $code }
    if ("$($pull.reviews)" -ceq 'notjson') { Out-Answer 200 'not json' }
    if ("$($pull.reviews)" -ceq 'cut') { Out-Answer 200 '[{"state": "COMMENTED"' }
    $page = if ("$query" -match '(^|&)page=(\d+)') { [int]$Matches[2] } else { 1 }
    $all = @($pull.reviews)
    Out-Answer 200 @($all | Select-Object -Skip (($page - 1) * 100) -First 100)
}
if ($pathOnly -eq "$base/labels/merge-gate" -and $method -eq 'GET') {
    if ($state.labelExists) { Out-Answer 200 @{ name = 'merge-gate' } }
    Out-Answer 404 @{ message = 'Not Found' }
}
if ($pathOnly -eq "$base/issues" -and $method -eq 'GET') {
    $code = Get-FailCode $state.issues
    if ($code) { Out-Fail $code }
    $open = @($state.issues | Where-Object { $_.state -eq 'open' })
    if ($state.issuesCut) { Out-Answer 200 (Get-CutList $open) }
    Out-Answer 200 $open
}
if ($pathOnly -eq "$base/labels" -and $method -eq 'POST') {
    $state.labelExists = $true; Save
    Out-Answer 201 @{ name = "$($fields['name'])" }
}
if ($pathOnly -eq "$base/issues" -and $method -eq 'POST') {
    $code = Get-FailCode $state.issueCreateFail
    if ($code) { Out-Fail $code }
    if ($state.issueCreateWarn) { Write-Error 'warning: the stand-in wrote to stderr' -ErrorAction Continue }
    $number = 6
    foreach ($existing in @($state.issues)) { if ($existing.number -gt $number) { $number = $existing.number } }
    $number++
    $issue = @{
        number = $number; title = "$($fields['title'])"; body = "$($fields['body'])"; state = 'open'
        labels = @(@($fields['labels']) | Where-Object { $_ } | ForEach-Object { @{ name = $_ } })
        html_url = "https://github.com/NCodeGroup/sample/issues/$number"; comments = @()
    }
    $state.issues = @($state.issues) + $issue; Save
    Out-Answer 201 $issue
}
if ($pathOnly -match "^$base/issues/(\d+)$" -and $method -eq 'PATCH') {
    $number = [int]$Matches[1]
    $issue = @($state.issues | Where-Object { $_.number -eq $number })[0]
    if (-not $issue) { Out-Answer 404 @{ message = 'Not Found' } }
    foreach ($key in $fields.Keys) { $issue[$key] = $fields[$key] }
    Save
    Out-Answer 200 $issue
}
if ($pathOnly -match "^$base/issues/(\d+)/comments$" -and $method -eq 'POST') {
    $number = [int]$Matches[1]
    $issue = @($state.issues | Where-Object { $_.number -eq $number })[0]
    if (-not $issue) { Out-Answer 404 @{ message = 'Not Found' } }
    $issue.comments = @($issue.comments) + "$($fields['body'])"
    Save
    Out-Answer 201 @{ body = "$($fields['body'])" }
}
Out-Answer 404 @{ message = 'Not Found' }
'@

function Set-GateState($State) { Write-Text (Join-Path $bin 'state.json') (ConvertTo-Json -InputObject $State -Depth 20) }

# A complete public .NET library's merge gate.
function New-GateRuleset([string]$Name = 'Protect main') {
    @{
        name = $Name; target = 'branch'; enforcement = 'active'
        conditions = @{ ref_name = @{ include = @('~DEFAULT_BRANCH'); exclude = @() } }
        bypass_actors = @()
        rules = @(
            @{ type = 'deletion' }
            @{ type = 'non_fast_forward' }
            @{ type = 'pull_request'; parameters = @{
                    required_approving_review_count = 1; require_last_push_approval = $true
                    dismiss_stale_reviews_on_push = $true; required_review_thread_resolution = $true
                    require_code_owner_review = $false
                }
            }
            @{ type = 'merge_queue'; parameters = @{
                    merge_method = 'MERGE'; grouping_strategy = 'ALLGREEN'; check_response_timeout_minutes = 60
                    max_entries_to_build = 5; max_entries_to_merge = 5; min_entries_to_merge = 1; min_entries_to_merge_wait_minutes = 5
                }
            }
            @{ type = 'required_status_checks'; parameters = @{
                    strict_required_status_checks_policy = $true
                    required_status_checks = @(
                        @{ context = 'build-and-test'; integration_id = 15368 }
                        @{ context = 'Markdown checks'; integration_id = 15368 }
                        @{ context = 'Dependency review'; integration_id = 15368 }
                        @{ context = 'reproducible-build'; integration_id = 15368 }
                        @{ context = 'Check sign-off'; integration_id = 15368 }
                    )
                }
            }
            @{ type = 'code_scanning'; parameters = @{ code_scanning_tools = @(@{ tool = 'CodeQL'; alerts_threshold = 'errors'; security_alerts_threshold = 'high_or_higher' }) } }
        )
    }
}
function New-GateState {
    @{
        info = @{
            default_branch = 'main'; private = $false; allow_auto_merge = $true
            security_and_analysis = @{ secret_scanning = @{ status = 'enabled' }; secret_scanning_push_protection = @{ status = 'enabled' } }
        }
        files = @{
            'AGENTS.md' = "# Sample`n`n## Landing`n`n- merge: auto`n"
            '.copier-answers.yml' = "# Written by Copier`n_commit: v0.1.0`nstack: dotnet`nnuget_package: true`ncontributions: open`n"
            '.github/workflows/code-review.yml' = "name: Code review`njobs:`n  review:`n    steps:`n      - uses: example/code-review@v1`n        with:`n          approve: true`n          approver-private-key: `${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}`n"
        }
        secret = 'present'
        rulesets = @(New-GateRuleset)
        issues = @()
        labelExists = $false
    }
}
function Remove-Rule($State, [string]$Type) { $State.rulesets[0].rules = @($State.rulesets[0].rules | Where-Object { $_.type -ne $Type }) }
function Get-Rule($State, [string]$Type) { @($State.rulesets[0].rules | Where-Object { $_.type -eq $Type })[0] }

$gate = Join-Path $repoRoot 'template/.template/Test-MergeGate.ps1'
$calls = Join-Path $bin 'calls.log'
# Runs the script on the state last set and returns its lines, exit code and the calls it made.
function Invoke-GateAt([string]$Script, [string[]]$Arguments = @()) {
    if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
    $lines = @(& pwsh -NoProfile -File $Script @Arguments 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{
        Lines = $lines
        Output = $lines -join "`n"
        ExitCode = $LASTEXITCODE
        Calls = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
    }
}
function Invoke-Gate([string[]]$Arguments = @()) { Invoke-GateAt $gate (@('-Repository', 'NCodeGroup/sample') + $Arguments) }
function Test-Line($Run, [string]$Prefix) { [bool]@($Run.Lines | Where-Object { $_.StartsWith($Prefix) }).Count }
function Test-Summary($Run, [string]$Prefix) { $Run.Lines.Count -gt 0 -and $Run.Lines[-1].StartsWith($Prefix) }
function Test-Read($Run, [string]$What) { [bool]@($Run.Calls | Where-Object { $_ -like "*$What*" }).Count }

# Each part broken alone, in a fresh complete state: the part's label, and what breaks it.
$bypassActor = @{ actor_id = 5; actor_type = 'RepositoryRole'; bypass_mode = 'always' }
$missingCases = [ordered]@{
    'pull requests required' = { param($s) Remove-Rule $s 'pull_request' }
    'force pushes refused' = { param($s) Remove-Rule $s 'non_fast_forward' }
    'deletion refused' = { param($s) Remove-Rule $s 'deletion' }
    'stale approvals dismissed on push' = { param($s) (Get-Rule $s 'pull_request').parameters.dismiss_stale_reviews_on_push = $false }
    'every conversation resolved' = { param($s) (Get-Rule $s 'pull_request').parameters.required_review_thread_resolution = $false }
    'one approval, of the last push' = { param($s) (Get-Rule $s 'pull_request').parameters.require_last_push_approval = $false }
    'no bypass actor' = { param($s) $s.rulesets[0].bypass_actors = @($bypassActor) }
    'merge queue' = { param($s) Remove-Rule $s 'merge_queue' }
    'required checks on an up-to-date branch' = { param($s) (Get-Rule $s 'required_status_checks').parameters.strict_required_status_checks_policy = $false }
    'code scanning by CodeQL' = { param($s) Remove-Rule $s 'code_scanning' }
    'required check build-and-test' = { param($s) $p = (Get-Rule $s 'required_status_checks').parameters; $p.required_status_checks = @($p.required_status_checks | Where-Object { $_.context -ne 'build-and-test' }) }
    'required check Markdown checks' = { param($s) $p = (Get-Rule $s 'required_status_checks').parameters; $p.required_status_checks = @($p.required_status_checks | Where-Object { $_.context -ne 'Markdown checks' }) }
    'required check Dependency review' = { param($s) $p = (Get-Rule $s 'required_status_checks').parameters; $p.required_status_checks = @($p.required_status_checks | Where-Object { $_.context -ne 'Dependency review' }) }
    'required check Check sign-off' = { param($s) (@((Get-Rule $s 'required_status_checks').parameters.required_status_checks | Where-Object { $_.context -eq 'Check sign-off' })[0]).integration_id = $null }
    'the review bot''s approver' = { param($s) $s.secret = 'missing' }
    'secret scanning' = { param($s) $s.info.security_and_analysis.secret_scanning.status = 'disabled' }
    'secret scanning push protection' = { param($s) $s.info.security_and_analysis.secret_scanning_push_protection.status = 'disabled' }
    'allow auto-merge' = { param($s) $s.info.allow_auto_merge = $false }
}

$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
    # The script runs `gh`; it must reach the stand-in, never a real gh with the runner's credentials.
    $gh = Get-Command gh -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $gh -or $gh.Source -ne (Join-Path $bin 'gh.ps1')) { throw "gh resolves to $(if ($gh) { $gh.Source } else { 'nothing' }), not the stand-in in $bin." }

    # 1. A complete gate.
    Set-GateState (New-GateState)
    $r = Invoke-Gate
    $partLines = @($r.Lines | Select-Object -SkipLast 1)
    Check 'complete: exits 0 and the last line says the gate is complete' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    Check 'complete: every part line ends present' ($partLines.Count -ge 10 -and @($partLines | Where-Object { $_ -notmatch '^merge gate: .+: present$' }).Count -eq 0) $r.Output
    Check 'complete: the parts come in order' ($partLines[0] -ceq 'merge gate: pull requests required: present' -and $partLines[6] -ceq 'merge gate: no bypass actor: present' -and $partLines[7] -ceq 'merge gate: merge queue: present') $r.Output

    # 2. Each part broken alone.
    foreach ($label in $missingCases.Keys) {
        $s = New-GateState
        & $missingCases[$label] $s
        Set-GateState $s
        $r = Invoke-Gate
        Check "missing: $label" ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: ${label}: missing") -and (Test-Summary $r 'merge gate: incomplete (')) $r.Output
    }
    $s = New-GateState; Remove-Rule $s 'pull_request'; Set-GateState $s
    $r = Invoke-Gate
    Check 'missing: the summary names every missing part' ($r.Lines[-1] -match '^merge gate: incomplete \(\d+ missing: pull requests required, stale approvals dismissed on push, every conversation resolved, one approval, of the last push\)$') $r.Output
    Check 'missing: a part says how to set it' (Test-Line $r 'merge gate: pull requests required: missing (no active ruleset on main has it; tools/Set-RepositoryBaseline.ps1 sets it)') $r.Output
    $s = New-GateState; (Get-Rule $s 'pull_request').parameters.require_last_push_approval = $false; Set-GateState $s
    $r = Invoke-Gate
    Check 'missing: the approval part names NCode Review''s approver' (Test-Line $r "merge gate: one approval, of the last push: missing (no active ruleset on main has it; tools/Set-RepositoryBaseline.ps1 requires it once NCode Review's approver is set up)") $r.Output
    $s = New-GateState; $s.rulesets[0].bypass_actors = @($bypassActor); Set-GateState $s
    $r = Invoke-Gate
    Check 'missing: the bypass part names the ruleset and the number of actors' (Test-Line $r "merge gate: no bypass actor: missing ('Protect main' lets 1 actor(s) bypass it)") $r.Output
    # A merge queue that merges one pull request at a time stands in for the up-to-date requirement (ADR-0904).
    $s = New-GateState; (Get-Rule $s 'required_status_checks').parameters.strict_required_status_checks_policy = $false; (Get-Rule $s 'merge_queue').parameters.max_entries_to_merge = 1; Set-GateState $s
    $r = Invoke-Gate
    Check 'up to date: a merge queue that merges one pull request at a time stands in for the up-to-date requirement' ($r.ExitCode -eq 0 -and (Test-Line $r 'merge gate: required checks on an up-to-date branch: present') -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState; (Get-Rule $s 'required_status_checks').parameters.strict_required_status_checks_policy = $false; Set-GateState $s
    $r = Invoke-Gate
    Check 'up to date: a merge queue that merges groups doesn''t stand in for it' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: required checks on an up-to-date branch: missing')) $r.Output
    # A repository not made from the template: its answers file has neither _src_path nor stack, and names its checks.
    $ownFile = "# Written for the baseline alone.`ncontributions: maintainers`nrequired_checks: Tests passed`n"
    $require = { param($s, $context, $id) (Get-Rule $s 'required_status_checks').parameters.required_status_checks += @(@{ context = $context; integration_id = $id }) }
    foreach ($case in @(
            @{ Says = 'needs only the check its answers name, beside others the ruleset still requires'; Id = 15368; Exit = 0; Line = 'merge gate: required check Tests passed: present' }
            @{ Says = 'whose named check another app reports is missing it'; Id = 99; Exit = 1; Line = 'merge gate: required check Tests passed: missing (required from app 99)' }
            @{ Says = 'whose named check the ruleset requires from any app is missing it'; Id = $null; Exit = 1; Line = 'merge gate: required check Tests passed: missing (required from any app, not GitHub Actions)' })) {
        foreach ($text in $ownFile, $ownFile.Replace("`n", "`r`n")) {
            $s = New-GateState; $s.files['.copier-answers.yml'] = $text; & $require $s 'Tests passed' $case.Id; Set-GateState $s
            $r = Invoke-Gate
            Check "own answers: a repository not made from the template $($case.Says)$(if ($text.Contains("`r")) { ', from a CRLF file' })" ($r.ExitCode -eq $case.Exit -and @($r.Lines -ceq $case.Line).Count -eq 1 -and @($r.Lines -clike 'merge gate: required check *').Count -eq 1) $r.Output
        }
    }
    $s = New-GateState; $s.files['.copier-answers.yml'] = $ownFile; Set-GateState $s
    $r = Invoke-Gate
    Check 'own answers: a named check the ruleset doesn''t require is missing' ($r.ExitCode -eq 1 -and @($r.Lines -clike 'merge gate: required check Tests passed: missing (not required; *').Count -eq 1) $r.Output
    $s = New-GateState; $s.files['.copier-answers.yml'] = "contributions: open`ncontainer_dockerfile: Dockerfile`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'own answers: a file that names no check makes the required checks part missing, and implies no job of the template' ($r.ExitCode -eq 1 -and @($r.Lines -ceq 'merge gate: required checks: missing (.copier-answers.yml names no check: name them in its required_checks answer)').Count -eq 1 -and @($r.Lines -clike 'merge gate: required check *: *' | Where-Object { $_ -cnotlike 'merge gate: required checks*' }).Count -eq 0) $r.Output
    # A file that lost only one of the two lines keeps the template's jobs: a damaged file drops no required check.
    foreach ($text in "_src_path: gh:NCodeGroup/project-template`nrequired_checks: Tests passed`n", "stack: python`nrequired_checks: Tests passed`n") {
        $s = New-GateState; $s.files['.copier-answers.yml'] = $text; & $require $s 'Tests passed' 15368; Set-GateState $s
        $r = Invoke-Gate
        Check "own answers: a file with $(($text -split ':')[0]) alone keeps the jobs the template renders" ($r.ExitCode -eq 0 -and (Test-Line $r 'merge gate: required check build-and-test: present') -and (Test-Line $r 'merge gate: required check Tests passed: present')) $r.Output
    }
    foreach ($template in $false, $true) {
        $s = New-GateState; $s.files.Remove('.copier-answers.yml'); if ($template) { $s.files['copier.yml'] = "_subdirectory: template`n" }; Set-GateState $s
        $r = Invoke-Gate
        Check "required checks: a repository without .copier-answers.yml$(if ($template) { ', the template''s own too,' }) has the part not readable, saying why" ($r.ExitCode -eq 2 -and @($r.Lines -ceq 'merge gate: required checks: not readable (no .copier-answers.yml names the repository''s checks, so the gate can''t tell which it needs)').Count -eq 1) $r.Output
    }
    Check 'up to date: the gate script names ADR-0904, the mark tools/Set-RepositoryBaseline.ps1 looks for' ((Get-Content -Raw -LiteralPath $gate).Contains('ADR-0904')) $gate

    # 3. Rules count from every active ruleset that applies.
    $s = New-GateState
    $second = New-GateRuleset 'Organization rules'
    $second.rules = @(Get-Rule $s 'merge_queue')
    Remove-Rule $s 'merge_queue'
    $s.rulesets = @($s.rulesets[0], $second)
    Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: a rule in a second ruleset counts' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState; $s.rulesets[0].enforcement = 'evaluate'; Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: one in evaluate enforcement counts for nothing' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: pull requests required: missing') -and (Test-Line $r 'merge gate: no bypass actor: missing')) $r.Output
    $s = New-GateState; $s.rulesets[0].conditions.ref_name.include = @('refs/heads/other'); Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: one on another branch only counts for nothing' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: pull requests required: missing')) $r.Output
    $s = New-GateState; $s.rulesets[0].conditions.ref_name.include = @('refs/heads/main'); Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: one that names the default branch counts' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState; $s.rulesets[0].conditions.ref_name.include = @('~ALL'); $s.rulesets[0].conditions.ref_name.exclude = @('refs/heads/main'); Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: one that excludes the default branch counts for nothing' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: pull requests required: missing')) $r.Output
    $s = New-GateState; $s.rulesets = @(); Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: none at all misses every part' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: no bypass actor: missing') -and (Test-Line $r 'merge gate: merge queue: missing')) $r.Output

    # 4. The merge key.
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: ``auto```n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: a value in backticks is read' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`r`n`r`n## Landing`r`n`r`n- merge: auto`r`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: a file with CRLF line ends is read' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- integrate: pull-request`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: no merge line is person: not required, exit 0, no ruleset read' ($r.ExitCode -eq 0 -and $r.Output -ceq "merge gate: not required (AGENTS.md's Landing section says merge: person)" -and -not (Test-Read $r 'rulesets')) $r.Output
    $s = New-GateState; $s.files.Remove('AGENTS.md'); Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: no AGENTS.md is person too' ($r.ExitCode -eq 0 -and $r.Output -ceq "merge gate: not required (AGENTS.md's Landing section says merge: person)" -and -not (Test-Read $r 'rulesets')) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: merge: person is not required' ($r.ExitCode -eq 0 -and (Test-Summary $r "merge gate: not required (AGENTS.md's Landing section says merge: person)")) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: Auto`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: Auto is neither person nor auto, so not required' ($r.ExitCode -eq 0 -and $r.Output.Contains('merge: Auto, which is neither person nor auto, so the repository lands as under merge: person)') -and $r.Lines[-1].StartsWith('merge gate: not required (')) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate
    Check 'merge key: an AGENTS.md it can''t read is unreadable, exit 2' ($r.ExitCode -eq 2 -and (Test-Summary $r "merge gate: unreadable (couldn't read AGENTS.md: HTTP 500")) $r.Output
    $s = New-GateState
    $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n- release: none`n"
    $s.files['.copier-answers.yml'] += "container_dockerfile: Dockerfile`n"
    Set-GateState $s
    $r = Invoke-Gate
    Check 'release none: answers that name a Dockerfile warn that no image publishes, naming tag+release, and the exit code stays 0' ($r.ExitCode -eq 0 -and $r.Output.Contains('no release publishes the container images') -and $r.Output.Contains('- release: tag+release')) $r.Output
    $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n- release: tag+release`n"
    Set-GateState $s
    $r = Invoke-Gate
    Check 'release tag+release: answers that name a Dockerfile warn nothing' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('WARNING')) $r.Output
    $s = New-GateState
    $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n- release: none`n"
    $s.files['.copier-answers.yml'] += "helm_chart: charts/api`n"
    Set-GateState $s
    $r = Invoke-Gate
    Check 'release none: answers that name a Helm chart warn that no chart publishes, naming publish-chart.yml and tag+release, and the exit code stays 0' ($r.ExitCode -eq 0 -and $r.Output.Contains('no release publishes the Helm charts') -and $r.Output.Contains('publish-chart.yml') -and $r.Output.Contains('- release: tag+release')) $r.Output
    $s = New-GateState
    $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n- release: none`n"
    $s.files['.copier-answers.yml'] = 'fail:500'
    Set-GateState $s
    $r = Invoke-Gate
    Check 'release none: answers it can''t read warn that it can''t say, and the exit code stays 0' ($r.ExitCode -eq 0 -and $r.Output.Contains(".copier-answers.yml couldn't be read")) $r.Output

    # 5. A repository it can't read, rulesets it can't read, and a plan without rulesets.
    $s = New-GateState; $s.info = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate
    Check 'repository: an answer that is not the repository is unreadable, exit 2' ($r.ExitCode -eq 2 -and (Test-Summary $r 'merge gate: unreadable (couldn''t read repos/NCodeGroup/sample')) $r.Output
    $s = New-GateState; $s.rulesets = 'upgrade'; Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: a plan without rulesets is unenforceable, exit 1' ($r.ExitCode -eq 1 -and (Test-Summary $r 'merge gate: unenforceable (HTTP 403: Upgrade to GitHub')) $r.Output
    Check 'rulesets: unenforceable reads nothing else' (-not (Test-Read $r 'rulesets/') -and -not (Test-Read $r 'issues')) ($r.Calls -join ' | ')
    $s = New-GateState; $s.rulesets = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: a refused list makes part 1 not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: pull requests required: not readable (couldn't read the rulesets: HTTP 500") -and (Test-Summary $r 'merge gate: unreadable (')) $r.Output
    $s = New-GateState; $s.rulesetsCut = $true; Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: a list cut short is not readable, never a whole list, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: pull requests required: not readable (couldn't read the rulesets: an answer that is not JSON)")) $r.Output
    $s = New-GateState; $s.rulesetFail = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate
    Check 'rulesets: a refused ruleset makes the parts not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: merge queue: not readable (couldn't read ruleset 101: HTTP 500")) $r.Output
    $s = New-GateState; $s.rulesets[0].Remove('bypass_actors'); Set-GateState $s
    $r = Invoke-Gate
    Check 'bypass: a ruleset without bypass_actors makes part 7 not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: no bypass actor: not readable (GitHub shows a ruleset's bypass actors only to someone who can edit it)") -and -not (Test-Line $r 'merge gate: no bypass actor: present')) $r.Output
    $s = New-GateState; $s.rulesets[0].Remove('bypass_actors'); Remove-Rule $s 'merge_queue'; Set-GateState $s
    $r = Invoke-Gate
    Check 'bypass: a missing part and a part not readable together exit 1 and name both' ($r.ExitCode -eq 1 -and $r.Lines[-1] -ceq 'merge gate: incomplete (1 missing: merge queue; 1 not readable: no bypass actor)') $r.Output

    # 6. A private repository runs no CodeQL.
    $s = New-GateState; $s.info.private = $true; Remove-Rule $s 'code_scanning'; Set-GateState $s
    $r = Invoke-Gate
    Check 'private: CodeQL is not required, exit 0' ($r.ExitCode -eq 0 -and (Test-Line $r 'merge gate: code scanning by CodeQL: not required') -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output

    # 7. The required checks, the approver, secret scanning and auto-merge.
    $s = New-GateState; $s.files['.copier-answers.yml'] = "stack: python`ncontributions: curated`n"
    $ruleChecks = (Get-Rule $s 'required_status_checks').parameters
    $ruleChecks.required_status_checks = @($ruleChecks.required_status_checks | Where-Object { $_.context -in 'build-and-test', 'Markdown checks', 'Dependency review' }); Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a Python project with curated contributions needs build-and-test, Markdown checks and Dependency review only' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete' -and -not (Test-Line $r 'merge gate: required check reproducible-build') -and -not (Test-Line $r 'merge gate: required check Check sign-off')) $r.Output
    $s = New-GateState; $s.files['.copier-answers.yml'] = "stack: python`ncode_review: true`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a project whose answers say code_review: true needs Code review pin' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: required check Code review pin: missing')) $r.Output
    $s = New-GateState; $s.files['.copier-answers.yml'] = "stack: python`ncode_review: false`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a project whose answers say code_review: false needs no Code review pin' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('Code review pin')) $r.Output
    $extraAnswers = "stack: dotnet`nnuget_package: true`ncontributions: open`ncontainer_dockerfile: src/api/Dockerfile`nhelm_chart: charts/api`ne2e_check: End-to-end tests`n"
    $s = New-GateState; $s.files['.copier-answers.yml'] = $extraAnswers; Set-GateState $s
    $r = Invoke-Gate
    $fixCommand = "merge gate: required check Container image: missing (not required; run tools/Set-RepositoryBaseline.ps1 -Repo NCodeGroup/sample from a project-template clone, which requires each check .copier-answers.yml implies once its job is on main"
    Check 'checks: a Dockerfile, a Helm chart and an end-to-end check in the answers each add a required check, and the command names every context' ($r.ExitCode -eq 1 -and (Test-Line $r $fixCommand) -and (Test-Line $r 'merge gate: required check Helm chart: missing') -and (Test-Line $r 'merge gate: required check End-to-end tests: missing')) $r.Output
    Check 'checks: a missing required check says to rename the job when CI runs it under another name, and to require the new name first' (Test-Line $r ($fixCommand + "; when CI runs that job under another name, rename the job to Container image, and require Container image before merging the rename, since its pull request can't report the old name)")) ($r.Lines -join "`n")
    $s = New-GateState; $s.files['.copier-answers.yml'] = $extraAnswers
    $extraChecks = (Get-Rule $s 'required_status_checks').parameters
    $extraChecks.required_status_checks = @($extraChecks.required_status_checks) + @(@{ context = 'Container image'; integration_id = 15368 }, @{ context = 'Helm chart'; integration_id = 15368 }, @{ context = 'End-to-end tests'; integration_id = 15368 }); Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: the image, chart and end-to-end checks, once required, complete the gate' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    # Each check the required_checks answer names is a required check, after the template's and once each.
    $ownAnswers = (New-GateState).files['.copier-answers.yml'] + "required_checks: Reference tests (ubuntu-latest), Benchmark gate, build-and-test`n"
    $s = New-GateState; $s.files['.copier-answers.yml'] = $ownAnswers; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: each check the required_checks answer names is a required check, missing until a ruleset requires it, and one the template renders is listed once' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: required check Reference tests (ubuntu-latest): missing') -and (Test-Line $r 'merge gate: required check Benchmark gate: missing') -and @($r.Lines | Where-Object { $_.StartsWith('merge gate: required check build-and-test:') }).Count -eq 1) $r.Output
    $lfChecks = @($r.Lines | Where-Object { $_.StartsWith('merge gate: required check ') })
    $s = New-GateState; $s.files['.copier-answers.yml'] = $ownAnswers.Replace("`n", "`r`n"); Set-GateState $s
    $r = Invoke-Gate
    $crlfChecks = @($r.Lines | Where-Object { $_.StartsWith('merge gate: required check ') })
    Check 'checks: a CRLF answers file names the same required checks as an LF one, the required_checks answer''s too' ($r.ExitCode -eq 1 -and $lfChecks.Count -gt 0 -and ($crlfChecks -join '|') -ceq ($lfChecks -join '|')) $r.Output
    $s = New-GateState; $s.files['.copier-answers.yml'] = $ownAnswers
    $ownChecks = (Get-Rule $s 'required_status_checks').parameters
    $ownChecks.required_status_checks = @($ownChecks.required_status_checks) + @(@{ context = 'Reference tests (ubuntu-latest)'; integration_id = 15368 }, @{ context = 'Benchmark gate'; integration_id = 15368 }); Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: the checks the required_checks answer names, once required, complete the gate' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    # A comma written twice in the required_checks answer is a comma in a check's name.
    $s = New-GateState; $s.files['.copier-answers.yml'] = (New-GateState).files['.copier-answers.yml'] + "required_checks: Test the baseline,, the rulesets, Benchmark gate`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a comma written twice in the required_checks answer is a comma in a check''s name, which is required whole' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: required check Test the baseline, the rulesets: missing') -and (Test-Line $r 'merge gate: required check Benchmark gate: missing') -and -not (Test-Line $r 'merge gate: required check Test the baseline: ') -and -not (Test-Line $r 'merge gate: required check the rulesets: ')) $r.Output
    # Copier folds a long required_checks answer onto an indented second line, which is part of the answer.
    $s = New-GateState; $s.files['.copier-answers.yml'] = (New-GateState).files['.copier-answers.yml'] + "required_checks: Reference tests (ubuntu-latest), Benchmark gate, Test the baseline,,`n    the rulesets`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a required_checks answer Copier folds onto an indented second line is read whole' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: required check Benchmark gate: missing') -and (Test-Line $r 'merge gate: required check Test the baseline, the rulesets: missing')) $r.Output
    $s = New-GateState; $s.files['.copier-answers.yml'] = "stack: dotnet`nnuget_package: true`ncontributions: open`ncontainer_dockerfile: ''`nhelm_chart: `"`"`ne2e_check: ''`n"; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: blank answers add no check' ($r.ExitCode -eq 0 -and -not (Test-Line $r 'merge gate: required check Container image') -and -not (Test-Line $r 'merge gate: required check Helm chart') -and -not (Test-Line $r 'merge gate: required check End-to-end tests')) $r.Output
    $s = New-GateState; (@((Get-Rule $s 'required_status_checks').parameters.required_status_checks | Where-Object { $_.context -eq 'Check sign-off' })[0]).integration_id = 99; Set-GateState $s
    $r = Invoke-Gate
    Check 'checks: a check required from another app names the app' (Test-Line $r 'merge gate: required check Check sign-off: missing (required from app 99)') $r.Output
    $s = New-GateState; $s.files.Remove('.github/workflows/code-review.yml'); Set-GateState $s
    $r = Invoke-Gate
    Check 'approver: no code-review.yml is missing' ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: the review bot's approver: missing (no .github/workflows/code-review.yml)")) $r.Output
    $s = New-GateState; $s.files['.github/workflows/code-review.yml'] = $s.files['.github/workflows/code-review.yml'].Replace('approve: true', 'approve: false'); Set-GateState $s
    $r = Invoke-Gate
    Check 'approver: approve: false is missing' ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: the review bot's approver: missing (code-review.yml doesn't pass approve: true")) $r.Output
    $approverMissing = "merge gate: the review bot's approver: missing (code-review.yml doesn't pass approve: true and approver-private-key)"
    $keyLine = 'approver-private-key: ${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}'
    $keyCases = [ordered]@{
        'an empty approver-private-key followed by another input' = @{ From = $keyLine; To = "approver-private-key:`n          model: sonnet" }
        'an approver-private-key that is only a comment'          = @{ From = $keyLine; To = 'approver-private-key: # none' }
        'an approver-private-key of two quotes'                   = @{ From = $keyLine; To = "approver-private-key: ''" }
        'approve: with true on the next line'                     = @{ From = 'approve: true'; To = "approve:`n            true" }
    }
    foreach ($case in $keyCases.Keys) {
        $s = New-GateState; $s.files['.github/workflows/code-review.yml'] = $s.files['.github/workflows/code-review.yml'].Replace($keyCases[$case].From, $keyCases[$case].To); Set-GateState $s
        $r = Invoke-Gate
        Check "approver: $case is missing" ($r.ExitCode -eq 1 -and (Test-Line $r $approverMissing)) $r.Output
    }
    $s = New-GateState; $s.files['.github/workflows/code-review.yml'] = $s.files['.github/workflows/code-review.yml'].Replace("`n", "`r`n"); Set-GateState $s
    $r = Invoke-Gate
    Check 'approver: a code-review.yml with CRLF line ends passes both inputs' ($r.ExitCode -eq 0 -and $r.Output.TrimEnd().EndsWith('merge gate: complete')) $r.Output
    $s = New-GateState; $s.secret = 'fail:403'; Set-GateState $s
    $r = Invoke-Gate
    Check 'approver: a secret it can''t read is not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: the review bot's approver: not readable")) $r.Output
    $s = New-GateState; $s.files['.github/workflows/code-review.yml'] = 'notbase64'; Set-GateState $s
    $r = Invoke-Gate
    Check 'files: a contents answer that isn''t base64 makes its part not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r "merge gate: the review bot's approver: not readable (couldn't read .github/workflows/code-review.yml: the contents API sent no base64 UTF-8 text)")) $r.Output
    $s = New-GateState; $s.info.Remove('security_and_analysis'); Set-GateState $s
    $r = Invoke-Gate
    Check 'secret scanning: no security_and_analysis makes both parts not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r 'merge gate: secret scanning: not readable (GitHub shows it to an admin only)') -and (Test-Line $r 'merge gate: secret scanning push protection: not readable')) $r.Output
    $s = New-GateState; $s.info.Remove('allow_auto_merge'); Set-GateState $s
    $r = Invoke-Gate
    Check 'auto-merge: no allow_auto_merge makes the part not readable, exit 2' ($r.ExitCode -eq 2 -and (Test-Line $r 'merge gate: allow auto-merge: not readable (GitHub shows it only to someone who may change it)')) $r.Output
    $s = New-GateState; $s.info.allow_auto_merge = $false; Set-GateState $s
    $r = Invoke-Gate @('-WithoutAutoMerge')
    Check '-WithoutAutoMerge: auto-merge off still exits 0 and prints no allow auto-merge line' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete' -and -not (Test-Line $r 'merge gate: allow auto-merge')) $r.Output

    # 8. -Landing: the same gate, refused unless complete, with no open merge-gate issue.
    foreach ($label in $missingCases.Keys) {
        $s = New-GateState
        & $missingCases[$label] $s
        Set-GateState $s
        $r = Invoke-Gate @('-Landing')
        Check "landing: $label missing refuses" ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: ${label}: missing")) $r.Output
    }
    Set-GateState (New-GateState)
    $r = Invoke-Gate @('-Landing')
    Check 'landing: a complete gate with no open merge-gate issue exits 0' ($r.ExitCode -eq 0 -and (Test-Line $r 'merge gate: no open merge-gate issue: present') -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s = New-GateState
    $s.issues = @(@{ number = 7; title = 'The merge gate is incomplete'; state = 'open'; html_url = 'https://github.com/NCodeGroup/sample/issues/7'; labels = @(@{ name = 'merge-gate' }) })
    Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: an open merge-gate issue refuses' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: no open merge-gate issue: missing (#7 is open')) $r.Output
    $s.issues = @(@{ number = 7; title = 'A pull request'; state = 'open'; html_url = 'https://github.com/NCodeGroup/sample/pull/7'; pull_request = @{ url = 'x' }; labels = @(@{ name = 'merge-gate' }) })
    Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: an open item with pull_request set counts as none' ($r.ExitCode -eq 0 -and (Test-Line $r 'merge gate: no open merge-gate issue: present')) $r.Output
    $s = New-GateState; $s.issuesCut = $true
    $s.issues = @(@{ number = 7; title = 'A pull request'; state = 'open'; html_url = 'https://github.com/NCodeGroup/sample/pull/7'; pull_request = @{ url = 'x' }; labels = @(@{ name = 'merge-gate' }) })
    Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: a list of issues cut short is not readable, never a whole list, exit 1' ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: no open merge-gate issue: not readable (couldn't read the open merge-gate issues: an answer that is not JSON)")) $r.Output
    $s = New-GateState; $s.issues = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: issues it can''t read exit 1' ($r.ExitCode -eq 1 -and (Test-Line $r 'merge gate: no open merge-gate issue: not readable') -and (Test-Line $r "merge gate: no open merge-gate issue: not readable (couldn't read the open merge-gate issues: HTTP 500")) $r.Output
    $s = New-GateState; $s.rulesets[0].Remove('bypass_actors'); Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: a ruleset without bypass_actors exits 1' ($r.ExitCode -eq 1) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- integrate: pull-request`n"; Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: no merge line exits 1 and says nothing lands outside merge: auto' ($r.ExitCode -eq 1 -and $r.Lines[-1].EndsWith('; nothing lands through auto-merge outside merge: auto)')) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: an AGENTS.md it can''t read exits 1' ($r.ExitCode -eq 1) $r.Output
    $s = New-GateState; $s.rulesets = 'upgrade'; Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'landing: a plan without rulesets exits 1' ($r.ExitCode -eq 1) $r.Output

    # 8a. -Landing -PullRequest: the approver's approval of the head stands in for a secret that can't be read.
    $head = 'a' * 40
    $older = 'b' * 40
    function New-Review([string]$State, [string]$Commit, [string]$Login = 'ncode-review-approver[bot]', [string]$Type = 'Bot') {
        @{ state = $State; commit_id = $Commit; user = @{ login = $Login; type = $Type } }
    }
    $approverLine = "merge gate: the review bot's approver: present (ncode-review-approver[bot] approved #12's head aaaaaaa; the secret couldn't be read: HTTP 403"
    $s = New-GateState; $s.secret = 'fail:403'; $s.pulls = @{ '12' = @{ head = $head; reviews = @((New-Review 'COMMENTED' $head 'ncode-review[bot]'), (New-Review 'APPROVED' $head)) } }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'approval: the approver''s approval of the head makes it present, and the gate complete' ($r.ExitCode -eq 0 -and (Test-Line $r $approverLine) -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
    $s.secret = 'present'; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'approval: a secret it can read is present without reading the pull request''s reviews' ($r.ExitCode -eq 0 -and (Test-Line $r "merge gate: the review bot's approver: present") -and -not (Test-Read $r 'pulls/12/reviews')) $r.Output
    $s.secret = 'fail:403'; Set-GateState $s
    $r = Invoke-Gate @('-Landing')
    Check 'approval: without -PullRequest a secret it can''t read stays not readable, exit 1' ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: the review bot's approver: not readable (couldn't read the approver's secret: HTTP 403") -and -not (Test-Read $r 'pulls/')) $r.Output
    # Each case, and the reason the part gives for it after the secret's own.
    $notReadable = @{
        'an approval of an older commit' = @({ @{ '12' = @{ head = $head; reviews = @(New-Review 'APPROVED' $older) } } }, "ncode-review-approver[bot]'s newest review of #12 is APPROVED at bbbbbbb, not an approval of its head aaaaaaa")
        'a newer review that isn''t an approval' = @({ @{ '12' = @{ head = $head; reviews = @((New-Review 'APPROVED' $head), (New-Review 'DISMISSED' $head)) } } }, "ncode-review-approver[bot]'s newest review of #12 is DISMISSED at aaaaaaa, not an approval of its head aaaaaaa")
        'a person with the approver''s login' = @({ @{ '12' = @{ head = $head; reviews = @(New-Review 'APPROVED' $head 'ncode-review-approver[bot]' 'User') } } }, "ncode-review-approver[bot] hasn't reviewed #12")
        'another bot''s approval' = @({ @{ '12' = @{ head = $head; reviews = @(New-Review 'APPROVED' $head 'other-approver[bot]') } } }, "ncode-review-approver[bot] hasn't reviewed #12")
        'no review' = @({ @{ '12' = @{ head = $head; reviews = @() } } }, "ncode-review-approver[bot] hasn't reviewed #12")
        'reviews it can''t read' = @({ @{ '12' = @{ head = $head; reviews = 'fail:500' } } }, "couldn't read #12's reviews: HTTP 500: Stand-in refused with 500")
        'reviews that aren''t JSON' = @({ @{ '12' = @{ head = $head; reviews = 'notjson' } } }, "#12's reviews aren't JSON")
        'a list of reviews cut short' = @({ @{ '12' = @{ head = $head; reviews = 'cut' } } }, "#12's reviews aren't JSON")
        'a pull request with no head' = @({ @{ '12' = @{ head = $null; reviews = @(New-Review 'APPROVED' $head) } } }, "#12's answer names no head commit")
        'a head in capitals' = @({ @{ '12' = @{ head = 'A' * 40; reviews = @(New-Review 'APPROVED' ('A' * 40)) } } }, "#12's answer names no head commit")
        'a head with a line break after it' = @({ @{ '12' = @{ head = "$head`n"; reviews = @(New-Review 'APPROVED' "$head`n") } } }, "#12's answer names no head commit")
        'a pull request it can''t read' = @({ 'fail:500' }, "couldn't read #12: HTTP 500: Stand-in refused with 500")
        'a pull request that isn''t there' = @({ @{} }, "couldn't read #12: HTTP 404: Not Found")
    }
    foreach ($case in $notReadable.Keys) {
        $pulls, $why = $notReadable[$case]
        $s = New-GateState; $s.secret = 'fail:403'; $s.pulls = & $pulls; Set-GateState $s
        $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
        Check "approval: $case leaves the approver not readable, exit 1" ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: the review bot's approver: not readable (couldn't read the approver's secret: HTTP 403: Stand-in refused with 403; $why)")) $r.Output
    }
    $hundred = @(for ($n = 0; $n -lt 99; $n++) { New-Review 'COMMENTED' $older 'ncode-review[bot]' }) + @(New-Review 'APPROVED' $head)
    $s = New-GateState; $s.secret = 'fail:403'; $s.pulls = @{ '12' = @{ head = $head; reviews = $hundred } }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'approval: an approval last on a full first page counts, after an empty second page' ($r.ExitCode -eq 0 -and (Test-Line $r $approverLine) -and (Test-Read $r 'reviews?per_page=100&page=2') -and -not (Test-Read $r 'reviews?per_page=100&page=3')) $r.Output
    $many = @(for ($n = 0; $n -lt 100; $n++) { New-Review 'COMMENTED' $older 'ncode-review[bot]' }) + @(New-Review 'APPROVED' $head)
    $s = New-GateState; $s.secret = 'fail:403'; $s.pulls = @{ '12' = @{ head = $head; reviews = $many } }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'approval: an approval on the second page of reviews counts' ($r.ExitCode -eq 0 -and (Test-Line $r $approverLine) -and (Test-Read $r 'reviews?per_page=100&page=2')) $r.Output
    $s = New-GateState; $s.secret = 'missing'; $s.pulls = @{ '12' = @{ head = $head; reviews = @(New-Review 'APPROVED' $head) } }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'approval: a secret answered 404 stays missing whatever the reviews' ($r.ExitCode -eq 1 -and (Test-Line $r "merge gate: the review bot's approver: missing")) $r.Output
    Set-GateState (New-GateState)
    $r = Invoke-Gate @('-PullRequest', '12')
    Check 'approval: -PullRequest without -Landing is refused' ($r.ExitCode -ne 0 -and $r.Output.Contains('Pass -PullRequest with -Landing only')) $r.Output
    $r = Invoke-Gate @('-Landing', '-PullRequest', '0')
    Check 'approval: -PullRequest below 1 is refused' ($r.ExitCode -ne 0 -and $r.Output.Contains('-PullRequest takes a pull request number, 1 or more.')) $r.Output

    # 8b. -Landing -PullRequest: the description's Release: line and version.json at the head.
    $releasePart = "merge gate: the pull request's Release: line"
    $landing = "# Sample`n`n## Landing`n`n- merge: auto`n- release: tag+release`n"
    # Each case: the description, version.json at the head ($null for none), and how the part's line goes on.
    $releaseCases = [ordered]@{
        'the version the file holds' = @("Text.`n`nRelease: v1.2.3`n`nCloses #1", '{ "version": "1.2.3" }', 'present', 0)
        'a CRLF description without a v' = @("Text.`r`nRelease: 1.2.3`r`nCloses #1", '{ "version": "1.2.3" }', 'present', 0)
        'another version' = @("Release: v1.3.0`n", '{ "version": "1.2.4" }', "missing (#12's description says Release: v1.3.0, but version.json at its head aaaaaaa holds 1.2.4: ", 1)
        'a file with a prerelease label' = @("Release: v1.3.0`n", '{ "version": "1.3.0-alpha" }', "missing (#12's description says Release: v1.3.0, but version.json at its head aaaaaaa holds 1.3.0-alpha: ", 1)
        'a line with a prerelease label' = @("Release: v1.3.0-alpha`n", '{ "version": "1.3.0-alpha" }', "missing (#12's description says Release: v1.3.0-alpha, a version with a prerelease label", 1)
        'a lower-case line with a capital V' = @("release: V1.2.3`n", '{ "version": "1.2.3" }', 'present', 0)
        'a line with two numbers' = @("Release: 1.2`n", '{ "version": "1.2.0" }', "missing (#12's description says Release: 1.2, which the release workflow reads as no Release: line: ", 1)
        'a line with one number after a v' = @("Release: v2`n", '{ "version": "2.0.0" }', "missing (#12's description says Release: v2, which the release workflow reads as no Release: line: ", 1)
        'a CRLF line with words after the version' = @("Release: 1.2.3 (patch)`r`nCloses #1", '{ "version": "1.2.3" }', "missing (#12's description says Release: 1.2.3 (patch), which the release workflow reads as no Release: line: ", 1)
        'a line with two numbers and no version.json' = @("Release: 1.2`n", $null, "missing (#12's description says Release: 1.2, which the release workflow reads as no Release: line: ", 1)
        'a line with a prerelease label and no version.json' = @("Release: v1.3.0-alpha`n", $null, "missing (#12's description says Release: v1.3.0-alpha, a version with a prerelease label", 1)
        'a line of prose' = @("Release: 2 fixes, as 1.2.3 had.`n", '{ "version": "1.2.3" }', "not required (#12's description has no Release: line)", 0)
        'no line' = @("Text that says Release: v9.9.9 mid-line.`n", '{ "version": "1.2.3" }', "not required (#12's description has no Release: line)", 0)
        'no description' = @($null, '{ "version": "1.2.3" }', "not required (#12's description has no Release: line)", 0)
        'no version.json' = @("Release: v1.2.3`n", $null, "not required (#12's head aaaaaaa has no version.json)", 0)
        'a version.json it can''t read' = @("Release: v1.2.3`n", 'fail:500', "not readable (couldn't read version.json at #12's head aaaaaaa: HTTP 500: Stand-in refused with 500)", 1)
        'a version.json refused with a 404 that isn''t Not Found' = @("Release: v1.2.3`n", 'fail:404', "not readable (couldn't read version.json at #12's head aaaaaaa: HTTP 404: Stand-in refused with 404)", 1)
        'a version.json that isn''t JSON' = @("Release: v1.2.3`n", 'not json', "not readable (version.json at #12's head aaaaaaa names no version)", 1)
        'a version.json without a version' = @("Release: v1.2.3`n", '{ }', "not readable (version.json at #12's head aaaaaaa names no version)", 1)
    }
    foreach ($case in $releaseCases.Keys) {
        $body, $held, $says, $code = $releaseCases[$case]
        $s = New-GateState; $s.files['AGENTS.md'] = $landing; $s.pulls = @{ '12' = @{ head = $head; body = $body; reviews = @() } }
        $s.headFiles = @{}; if ($null -ne $held) { $s.headFiles['version.json'] = $held }
        Set-GateState $s
        $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
        $state = $says -replace ' \(.*$'
        Check "release line: $case is $state, exit $code" ($r.ExitCode -eq $code -and (Test-Line $r "${releasePart}: $says")) $r.Output
    }
    $s = New-GateState; $s.files['AGENTS.md'] = $landing; $s.pulls = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'release line: a pull request it can''t read is not readable, exit 1' ($r.ExitCode -eq 1 -and (Test-Line $r "${releasePart}: not readable (couldn't read #12: HTTP 500: Stand-in refused with 500)")) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = $landing; $s.pulls = @{ '12' = @{ head = 'a' * 39; body = "Release: v1.2.3`n"; reviews = @() } }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'release line: a head that isn''t a 40-digit hash is not readable, exit 1' ($r.ExitCode -eq 1 -and (Test-Line $r "${releasePart}: not readable (#12's answer names no head commit)")) $r.Output
    $s = New-GateState; $s.pulls = @{ '12' = @{ head = $head; body = "Release: v1.3.0`n"; reviews = @() } }; $s.headFiles = @{ 'version.json' = '{ "version": "1.2.4" }' }; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'release line: a repository that releases nothing needs none, exit 0' ($r.ExitCode -eq 0 -and (Test-Line $r "${releasePart}: not required (AGENTS.md's Landing section says release: none)")) $r.Output
    $r = Invoke-Gate @('-Landing')
    Check 'release line: without -PullRequest the part isn''t there' ($r.ExitCode -eq 0 -and -not (Test-Line $r $releasePart)) $r.Output

    # 8c. -Landing -PullRequest: another landing pull request that names the same release.
    $samePart = 'merge gate: no other landing pull request with the same release'
    function New-OpenPull([int]$Number, [string]$Body = "Release: v1.2.3`n", [bool]$AutoMerge = $false, [string]$Base = 'main') {
        @{ number = $Number; body = $Body; base = @{ ref = $Base }; auto_merge = $(if ($AutoMerge) { @{ merge_method = 'merge' } }) }
    }
    $own = New-OpenPull 12 "Release: v1.2.3`n" $true
    $labels = @('labeled') * 100
    # Each case: the open pull requests, the queue events of #11, how the part's line goes on and the exit code.
    $sameCases = [ordered]@{
        'the pull request alone, with auto-merge on' = @(@($own), $null, 'present', 0)
        'one with auto-merge on' = @(@($own, (New-OpenPull 11 "Text.`r`nRelease: 1.2.3`r`n" $true)), $null, "missing (#11 has auto-merge on and names the release v1.2.3 too: ", 1)
        'one in the merge queue' = @(@($own, (New-OpenPull 11)), @('added_to_merge_queue'), "missing (#11 is in the merge queue and names the release v1.2.3 too: ", 1)
        'one taken out of the merge queue' = @(@($own, (New-OpenPull 11)), @('added_to_merge_queue', 'removed_from_merge_queue'), 'present', 0)
        'one queued again on the second page of its events' = @(@($own, (New-OpenPull 11)), (@('removed_from_merge_queue') + $labels + @('added_to_merge_queue')), 'missing (#11 is in the merge queue', 1)
        'one that isn''t landing' = @(@($own, (New-OpenPull 11)), @('labeled'), 'present', 0)
        'one that lands another version' = @(@($own, (New-OpenPull 11 "Release: v1.2.30`n" $true)), $null, 'present', 0)
        'one into another branch' = @(@($own, (New-OpenPull 11 "Release: v1.2.3`n" $true 'next')), $null, 'present', 0)
        'one on the second page' = @((@(1..100 | ForEach-Object { New-OpenPull (100 + $_) 'Text.' $true }) + @(New-OpenPull 11 "Release: v1.2.3`n" $true)), $null, 'missing (#11 has auto-merge on', 1)
        'a list it can''t read' = @('fail:500', $null, "not readable (couldn't read the open pull requests: HTTP 500: Stand-in refused with 500)", 1)
        'an answer that is no list' = @('notalist', $null, "not readable (couldn't read the open pull requests: an answer that is no list)", 1)
        'a list that isn''t JSON' = @('brokenlist', $null, "not readable (couldn't read the open pull requests: an answer that isn't JSON)", 1)
        'a list cut short' = @('cutlist', $null, "not readable (couldn't read the open pull requests: an answer that isn't JSON)", 1)
        'events it can''t read' = @(@($own, (New-OpenPull 11)), 'fail:500', "not readable (couldn't read #11's events: HTTP 500: Stand-in refused with 500)", 1)
    }
    foreach ($case in $sameCases.Keys) {
        $openPulls, $events, $says, $code = $sameCases[$case]
        $s = New-GateState; $s.files['AGENTS.md'] = $landing; $s.pulls = @{ '12' = @{ head = $head; body = "Release: v1.2.3`n"; reviews = @() } }
        $s.openPulls = $openPulls; $s.events = @{ '11' = $events }
        Set-GateState $s
        $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
        $state = $says -replace ' \(.*$'
        Check "same release: $case is $state, exit $code" ($r.ExitCode -eq $code -and (Test-Line $r "${samePart}: $says")) $r.Output
    }
    $s = New-GateState; $s.files['AGENTS.md'] = $landing; $s.pulls = @{ '12' = @{ head = $head; body = 'Text.'; reviews = @() } }; $s.openPulls = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate @('-Landing', '-PullRequest', '12')
    Check 'release line: a description without one makes no read of the other pull requests, exit 0' ($r.ExitCode -eq 0 -and -not (Test-Line $r $samePart)) $r.Output

    # 9. -KeepIssue: one open merge-gate issue while a part is missing, none otherwise.
    function Get-SavedState { Get-Content -Raw -LiteralPath (Join-Path $bin 'state.json') | ConvertFrom-Json -AsHashtable }
    function Test-Wrote($Run) { [bool]@($Run.Calls | Where-Object { $_ -match ' -[fFX] ' }).Count }
    $s = New-GateState; Remove-Rule $s 'merge_queue'; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $saved = Get-SavedState
    $issue = @($saved.issues)[0]
    Check 'keep: a missing part with no issue and no label creates the label and opens one issue, exit 0' ($r.ExitCode -eq 0 -and $saved.labelExists -and @($saved.issues).Count -eq 1 -and $issue.title -ceq 'The merge gate is incomplete' -and @($issue.labels)[0].name -ceq 'merge-gate' -and $issue.body.Contains('- merge queue: no active ruleset') -and $r.Output.Contains('Opened https://github.com/NCodeGroup/sample/issues/7.')) "$($r.Output) $($issue.body)"
    Check 'keep: the body has the missing and the not readable sections' ($issue.body.Contains('## Missing') -and $issue.body.Contains("## Not readable with the workflow's token") -and $issue.body.Contains('tools/Set-RepositoryBaseline.ps1 -Repo NCodeGroup/sample -WhatIf') -and -not $issue.body.Contains(' -Owner ')) "$($issue.body)"
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: a second run with the same gaps writes nothing' ($r.ExitCode -eq 0 -and -not (Test-Wrote $r) -and $r.Output.Contains('#7 already lists what is missing.')) ($r.Calls -join ' | ')
    $s = New-GateState; Remove-Rule $s 'merge_queue'; Remove-Rule $s 'deletion'; $s.issues = $saved.issues; $s.labelExists = $true; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: another missing part patches the body' ($r.ExitCode -eq 0 -and $r.Output.Contains('Updated #7.') -and $after.body.Contains('- deletion refused') -and $after.state -eq 'open') "$($r.Output) $($after.body)"
    $s = New-GateState; $s.issues = (Get-SavedState).issues; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: a complete gate comments and closes the issue' ($r.ExitCode -eq 0 -and $r.Output.Contains('Closed #7.') -and $after.state -eq 'closed' -and $after.state_reason -eq 'completed' -and @($after.comments)[0].StartsWith('The merge gate is complete, so this issue is done.')) "$($r.Output) $(ConvertTo-Json -InputObject $after -Depth 5 -Compress)"
    Set-GateState (New-GateState)
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: a complete gate with no issue says so and writes nothing' ($r.ExitCode -eq 0 -and $r.Output.Contains('No merge-gate issue is open.') -and -not (Test-Wrote $r)) $r.Output
    $open = @{ number = 7; title = 'The merge gate is incomplete'; body = 'old'; state = 'open'; html_url = 'https://github.com/NCodeGroup/sample/issues/7'; labels = @(@{ name = 'merge-gate' }); comments = @() }
    $s = New-GateState; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n"; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: merge: person closes an open issue' ($r.ExitCode -eq 0 -and $after.state -eq 'closed' -and @($after.comments)[0].StartsWith("AGENTS.md's Landing section doesn't say merge: auto")) "$($r.Output)"
    $s = New-GateState; $s.rulesets[0].Remove('bypass_actors'); $s.info.Remove('security_and_analysis'); $s.info.Remove('allow_auto_merge'); $s.secret = 'fail:403'; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: parts only the workflow''s token can''t see close the issue' ($r.ExitCode -eq 0 -and $r.Output.Contains('Closed #7.') -and $after.state -eq 'closed') "$($r.Output)"
    $leaves = @(
        ,@('a rulesets list it can''t read', { param($s) $s.rulesets = 'fail:500' })
        ,@('a ruleset it can''t read', { param($s) $s.rulesetFail = 'fail:500' })
        ,@('a code-review.yml it can''t read', { param($s) $s.files['.github/workflows/code-review.yml'] = 'fail:500' })
        ,@('no .copier-answers.yml', { param($s) $s.files.Remove('.copier-answers.yml') })
    )
    foreach ($case in $leaves) {
        $s = New-GateState; & ($case[1]) $s; $s.issues = @($open); Set-GateState $s
        $r = Invoke-Gate @('-KeepIssue')
        $after = @((Get-SavedState).issues)[0]
        Check "keep: $($case[0]) leaves an open issue as it is and exits 1" ($r.ExitCode -eq 1 -and -not (Test-Wrote $r) -and $after.state -eq 'open' -and $r.Output.Contains('Left any open merge-gate issue as it is')) "$($r.Output)"
    }
    $s = New-GateState; $s.secret = 'fail:500'; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: an approver''s secret read that fails is one the token can''t see and closes the issue' ($r.ExitCode -eq 0 -and $r.Output.Contains('Closed #7.') -and $after.state -eq 'closed') "$($r.Output)"
    $s = New-GateState; $s.secret = 'missing'; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    $after = @((Get-SavedState).issues)[0]
    Check 'keep: an approver''s secret read that answers 404 is one the token can''t see, opens no issue and closes an open one' ($r.ExitCode -eq 0 -and (Test-Line $r "merge gate: the review bot's approver: not readable") -and @((Get-SavedState).issues).Count -eq 1 -and $after.state -eq 'closed') "$($r.Output)"
    $s = New-GateState; $s.secret = 'missing'; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: an approver''s secret read that answers 404 with no issue open creates none' ($r.ExitCode -eq 0 -and (Test-Line $r "merge gate: the review bot's approver: not readable") -and @((Get-SavedState).issues).Count -eq 0 -and -not (Test-Wrote $r)) "$($r.Output)"
    $s = New-GateState; $s.files['AGENTS.md'] = 'fail:500'; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: an AGENTS.md it can''t read exits 1 and writes nothing' ($r.ExitCode -eq 1 -and -not (Test-Wrote $r)) $r.Output
    $s = New-GateState; Remove-Rule $s 'merge_queue'; $s.issueCreateFail = 'fail:403'; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: a refused new issue exits 1' ($r.ExitCode -eq 1) $r.Output
    $s = New-GateState; $s.rulesets = 'upgrade'; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: an unenforceable gate opens an issue' ($r.ExitCode -eq 0 -and @((Get-SavedState).issues).Count -eq 1 -and @((Get-SavedState).issues)[0].body.Contains('- HTTP 403: Upgrade to GitHub')) $r.Output
    Set-GateState (New-GateState)
    $r = Invoke-Gate @('-Landing', '-KeepIssue')
    Check 'keep: -Landing with -KeepIssue fails' ($r.ExitCode -ne 0 -and $r.Output.Contains('Pass -Landing or -KeepIssue, not both.')) $r.Output
    $s = New-GateState; $s.issues = 'fail:500'; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: an issue read that fails on a complete gate exits 1 and writes nothing' ($r.ExitCode -eq 1 -and -not (Test-Wrote $r)) $r.Output
    $s = New-GateState; $s.files['.github/workflows/code-review.yml'] = 'notbase64'; $s.issues = @($open); Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: a contents answer that isn''t base64 leaves an open issue as it is' ($r.ExitCode -eq 1 -and -not (Test-Wrote $r)) $r.Output
    $s = New-GateState; Remove-Rule $s 'merge_queue'; $s.issueCreateWarn = $true; Set-GateState $s
    $r = Invoke-Gate @('-KeepIssue')
    Check 'keep: a warning on stderr leaves the new issue''s URL readable' ($r.ExitCode -eq 0 -and $r.Output.Contains('Opened https://github.com/NCodeGroup/sample/issues/7.')) $r.Output

    # 10. The merge key reads the same in every script.
    $mergeFiles = 'template/.template/Test-MergeGate.ps1', 'tools/Set-RepositoryBaseline.ps1', 'tools/Get-AdoptionChecklist.ps1'
    $definitions = [ordered]@{}
    foreach ($file in $mergeFiles) {
        $parsed = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot $file), [ref]$null, [ref]$null)
        $found = $parsed.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-MergeValue' }, $true)
        $definitions[$file] = if ($found) { $found.Extent.Text } else { $null }
    }
    $allFound = @($definitions.Values | Where-Object { $null -ne $_ }).Count -eq $mergeFiles.Count
    Check 'merge key: Test-MergeGate.ps1, Set-RepositoryBaseline.ps1 and Get-AdoptionChecklist.ps1 hold the same Get-MergeValue' ($allFound -and $definitions[0] -ceq $definitions[1] -and $definitions[1] -ceq $definitions[2]) (($definitions.Keys | Where-Object { $null -eq $definitions[$_] }) -join ', ')
    $contextFiles = 'template/.template/Test-MergeGate.ps1', 'tools/Set-RepositoryBaseline.ps1'
    $contextDefinitions = foreach ($file in $contextFiles) {
        $parsed = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot $file), [ref]$null, [ref]$null)
        $found = $parsed.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-RequiredContexts' }, $true)
        if ($found) { $found.Extent.Text } else { $null }
    }
    $contextDefinitions = @($contextDefinitions)
    Check 'required contexts: Test-MergeGate.ps1 and Set-RepositoryBaseline.ps1 hold the same Get-RequiredContexts' ($null -ne $contextDefinitions[0] -and $null -ne $contextDefinitions[1] -and $contextDefinitions[0] -ceq $contextDefinitions[1]) (($contextFiles | Where-Object { $null -eq $contextDefinitions[[array]::IndexOf($contextFiles, $_)] }) -join ', ')
    # The Release: patterns of a script's function, in order, without the options each starts with.
    function Get-ReleasePattern([string]$File, [string]$Function) {
        $parsed = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot $File), [ref]$null, [ref]$null)
        $found = $parsed.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Function }, $true)
        if (-not $found) { return }
        $found.FindAll({ param($n) $n -is [Management.Automation.Language.StringConstantExpressionAst] -and $n.Value.Contains('^Release:') }, $true) | ForEach-Object { $_.Value -creplace '^\(\?[a-z]+\)' }
    }
    $releasePatterns = @(Get-ReleasePattern 'template/.template/Publish-Release.ps1' 'Get-PlannedRelease')
    $gatePatterns = @(Get-ReleasePattern 'template/.template/Test-MergeGate.ps1' 'Add-ReleaseLinePart')
    Check 'release line: Test-MergeGate.ps1 reads a line with a label and one without by the patterns Publish-Release.ps1 has' ($releasePatterns.Count -eq 2 -and $gatePatterns.Count -ge 2 -and $gatePatterns[0] -ceq $releasePatterns[0] -and $gatePatterns[1] -ceq $releasePatterns[1]) "Publish-Release.ps1: $($releasePatterns -join ' and '); Test-MergeGate.ps1: $($gatePatterns -join ' and ')"
    $sample = { param($Line) "# Sample`n`n## Landing`n`n$Line`n" }
    $mergeTexts = @(
        @{ Text = (& $sample '- merge: auto'); Want = 'auto' }
        @{ Text = (& $sample '- merge: `auto`'); Want = 'auto' }
        @{ Text = (& $sample '- merge: "auto"'); Want = 'auto' }
        @{ Text = (& $sample '- merge: auto"'); Want = 'auto"' }
        @{ Text = (& $sample '- merge: Auto'); Want = 'Auto' }
        @{ Text = (& $sample '- merge: auto').Replace("`n", "`r`n"); Want = 'auto' }
        @{ Text = (& $sample "- merge: person`n- merge: auto"); Want = 'auto' }
        @{ Text = "# Sample`n`n## Conventions`n`n- merge: auto`n`n## Landing`n`n- integrate: pull-request`n"; Want = 'person' }
        @{ Text = ''; Want = 'person' }
    )
    $mismatches = @(foreach ($file in $mergeFiles) {
            if ($null -eq $definitions[$file]) { continue }
            foreach ($case in $mergeTexts) {
                $got = & { param($Definition, $Text) . ([scriptblock]::Create($Definition)); Get-MergeValue $Text } $definitions[$file] $case.Text
                if ($got -cne $case.Want) { "${file}: $($case.Text -replace '\r?\n', ' / ') gave $got" }
            }
        })
    Check 'merge key: every copy of Get-MergeValue reads the last merge line of the Landing section, strips one pair of backticks or quotes and keeps its case, as Get-PlanState.ps1 does' ($allFound -and -not $mismatches) ($mismatches -join '; ')

    # 11. The repository: -Repository, GH_REPO, then the clone's origin remote.
    $clone = Join-Path $Work 'clone'
    New-Item -ItemType Directory -Force (Join-Path $clone '.template') | Out-Null
    $cloneGate = Join-Path $clone '.template/Test-MergeGate.ps1'
    Copy-Item -LiteralPath $gate -Destination $cloneGate
    git -C $clone init -q
    git -C $clone remote add origin https://github.com/NCodeGroup/sample.git
    $savedRepo = $env:GH_REPO
    Remove-Item Env:GH_REPO -ErrorAction SilentlyContinue
    try {
        Set-GateState (New-GateState)
        $r = Invoke-GateAt $cloneGate
        Check 'repository: with no -Repository and no GH_REPO, the clone''s https origin names it' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete' -and (Test-Read $r 'repos/NCodeGroup/sample')) $r.Output
        git -C $clone remote set-url origin git@github.com:NCodeGroup/sample.git
        $r = Invoke-GateAt $cloneGate
        Check 'repository: an ssh origin names it too' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete' -and (Test-Read $r 'repos/NCodeGroup/sample')) $r.Output
        git -C $clone remote set-url origin https://example.com/NCodeGroup/sample.git
        $r = Invoke-GateAt $cloneGate
        Check 'repository: an origin that isn''t GitHub stops it' ($r.ExitCode -ne 0 -and $r.Output.Contains('Pass -Repository <owner/name>.')) $r.Output
        $r1 = Invoke-GateAt $gate @('-Repository', 'NCodeGroup/sam ple')
        $r2 = Invoke-GateAt $gate @('-Repository', '-bad/name')
        Check 'repository: a malformed -Repository stops it' ($r1.ExitCode -ne 0 -and $r1.Output.Contains('Pass -Repository <owner/name>.') -and $r2.ExitCode -ne 0 -and $r2.Output.Contains('Pass -Repository <owner/name>.')) "$($r1.Output) | $($r2.Output)"
        git -C $clone remote set-url origin https://github.com/NCodeGroup/.github
        $s = New-GateState; $s.repo = 'NCodeGroup/.github'; $s.files['AGENTS.md'] = "# Sample`n`n## Landing`n`n- merge: person`n"; $s.issues = @(@{ number = 7; title = 'The merge gate is incomplete'; body = 'old'; state = 'open'; html_url = 'https://github.com/NCodeGroup/.github/issues/7'; labels = @(@{ name = 'merge-gate' }); comments = @() }); Set-GateState $s
        $r = Invoke-GateAt $cloneGate @('-KeepIssue')
        $after = @((Get-SavedState).issues)[0]
        Check 'repository: a clone whose origin names a repository that starts with a dot, such as .github, closes an open merge-gate issue under merge: person' ($r.ExitCode -eq 0 -and $r.Output.Contains('Closed #7.') -and $after.state -eq 'closed' -and (Test-Read $r 'repos/NCodeGroup/.github')) $r.Output
        $s = New-GateState; $s.repo = 'NCodeGroup/.github'; Set-GateState $s
        $r = Invoke-GateAt $gate @('-Repository', 'NCodeGroup/.github')
        Check 'repository: a -Repository that starts with a dot reads the gate' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete') $r.Output
        $r1 = Invoke-GateAt $gate @('-Repository', 'NCodeGroup/.')
        $r2 = Invoke-GateAt $gate @('-Repository', 'NCodeGroup/..')
        Check 'repository: a name of . or .. stops it' ($r1.ExitCode -ne 0 -and $r1.Output.Contains('Pass -Repository <owner/name>.') -and $r2.ExitCode -ne 0 -and $r2.Output.Contains('Pass -Repository <owner/name>.')) "$($r1.Output) | $($r2.Output)"
        $r = Invoke-GateAt $gate @('-Repository', "`u{212A}anban-org/sample")
        Check 'repository: a -Repository with a letter outside ASCII, such as the Kelvin sign, stops it' ($r.ExitCode -ne 0 -and $r.Output.Contains('Pass -Repository <owner/name>.')) $r.Output
    }
    finally {
        if ($savedRepo) { $env:GH_REPO = $savedRepo }
    }

    # 12. -Merge auto: the gate as merge: auto, whatever AGENTS.md says.
    $person = "# Sample`n`n## Landing`n`n- merge: person`n"
    $s = New-GateState; $s.files['AGENTS.md'] = $person; Set-GateState $s
    $r = Invoke-Gate @('-Merge', 'auto')
    Check 'merge override: -Merge auto checks the gate of a merge: person repository as merge: auto, without reading AGENTS.md' ($r.ExitCode -eq 0 -and $r.Lines[-1] -ceq 'merge gate: complete' -and -not (Test-Read $r 'contents/AGENTS.md')) $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = $person; Remove-Rule $s 'merge_queue'; Set-GateState $s
    $r = Invoke-Gate @('-Merge', 'auto')
    Check 'merge override: -Merge auto names the missing merge queue of a merge: person repository' ($r.ExitCode -eq 1 -and $r.Lines[-1] -ceq 'merge gate: incomplete (1 missing: merge queue)') $r.Output
    $s = New-GateState; $s.files['AGENTS.md'] = $person; Set-GateState $s
    $r1 = Invoke-Gate @('-Merge', 'auto', '-Landing')
    $r2 = Invoke-Gate @('-Merge', 'auto', '-KeepIssue')
    Check 'merge override: -Merge auto with -Landing or -KeepIssue stops the run' (
        $r1.ExitCode -ne 0 -and $r2.ExitCode -ne 0 -and
        $r1.Output.Contains('Pass -Merge without -Landing and -KeepIssue') -and $r2.Output.Contains('Pass -Merge without -Landing and -KeepIssue') -and
        $r1.Calls.Count -eq 0 -and $r2.Calls.Count -eq 0) "$($r1.Output) | $($r2.Output)"
    $s = New-GateState; $s.files['AGENTS.md'] = $person; Set-GateState $s
    $r = Invoke-Gate @('-Merge', 'person')
    Check 'merge override: -Merge takes auto only' ($r.ExitCode -ne 0 -and $r.Output.Contains('-Merge takes auto only.')) $r.Output
}
finally {
    $env:PATH = $savedPath
}

''
if ($failures.Count) { "Kept the work folder: $Work"; "Merge gate tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Merge gate tests: PASSED'
exit 0
