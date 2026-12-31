<#
.SYNOPSIS
    Test that tools\Set-RepositoryBaseline.ps1 gives a repository the baseline ruleset and leaves protected ones alone.

.DESCRIPTION
    Runs the script against a stand-in for gh that serves canned repositories and rulesets and records what it is asked
    to change. Checks that -WhatIf changes nothing; that a repository with no ruleset gets "Protect main" on its default
    branch, with no deletion, no force push, a pull request with no approvals, merge-commit and rebase merges only and
    no bypass, and delete-branch-on-merge; that -RequireChecks adds required status checks; that a repository whose
    default branch already requires pull requests, or already has this ruleset, is left alone, but gets conversation
    resolution turned on, with a PUT of its rules alone, where it is off, shown by -WhatIf and reported when refused,
    and that -RequireChecks updates the ruleset the script made; that a ruleset that already has a code-scanning rule keeps it and its
    thresholds, its repository's suite is never switched, and a notice, with -WhatIf too, says when the default setup
    runs a suite other than extended and how to switch it by hand, while a setup it can't read is reported without
    failing the run, also beside a ruleset of the owner's; that a default setup counts as configured only while its
    answer lists a language, which the summary names: one configured with none, word for word as NCodeGroup/docs and
    NCodeGroup/brand answered on 2026-11-16, or whose answer lists none, gets no code-scanning rule and no switch to the
    extended suite, with the reason, also with -WhatIf, and a kept rule that requires CodeQL on such a setup gets a
    warning that names both fixes in place of the suite notice, also with -RequireChecks, with -WhatIf and beside a
    ruleset of the owner's, while a kept rule that requires another tool alone, or one on a setup that isn't configured,
    gets none, and a setup that isn't configured gets no notice that it analyzes no language;
    that approval of the last push is never on with no required approval: a Protect main ruleset that has it, alone,
    beside a ruleset of the owner's, with other changes or on -RequireChecks, gets it turned off and says so, also with
    -WhatIf and when GitHub refuses it, one that requires approvals keeps it, and a ruleset of the owner's gets it
    turned off too, in a PUT of its rules alone, also with -WhatIf, unless code-review.yml approves and a second person
    can write, and a refusal there prints a notice with a command that parses and is written to nothing;
    that with one writer, as the collaborators list says, the ruleset requires no approval and no last-push approval,
    even with approve: true, an earlier one has both turned off (plain run, -RequireChecks, -WhatIf, a refusal), an
    owner's has both turned off too (with one writer only) and keeps its approvals with two writers or a list it
    can't read, a refusal gets a notice with the command, a list it can't read or that is not JSON is named, an empty
    list or one with a bot counts as one writer, and a public one has tools/Dismiss-ScorecardAlerts.ps1 run for it,
    whose dismissals, refusals and unreadable alerts the run reports;
    that where NCode Review's approver is set up (the input and the code-review environment's secret), the ruleset requires one
    approval, of the last push, with one writer too, an earlier one is raised, and a missing or unreadable secret is named and
    requires none;
    that -RequireChecks auto requires the GitHub Actions checks that passed on the
    latest merged pull request, found on any page of closed pull requests, reading every page of its check runs and
    workflow runs, Commit attribution among them, leaves out the review bot's Code review and its job, CodeQL and its
    Analyze jobs, push-only jobs, jobs no workflow run accounts for, other apps' checks and skipped, neutral, failed or
    unfinished ones, lists them with -WhatIf with a command that names them, quoted so it parses, gives each repository
    its own checks with -All, and skips a repository with no merged pull request or no check to require; that every
    repository it doesn't skip, one whose default branch it leaves alone too, gets a "Protect release tags" ruleset on
    v* tags with no deletion, no update and no bypass, which -WhatIf shows, unless it has one of that name, whatever its
    state, or an active tag ruleset that refuses both already; that it turns on, in order, the read-only workflow token
    with Actions not approving pull requests, whether or not the default branch has raise-baseline.yml (ADR-0036),
    secret scanning, its push protection, Dependabot alerts, Dependabot
    security updates and private vulnerability reporting, each with the call and body the API takes, and only where it
    is off, reports each as set, already set, would set or not available, leaves secret scanning out of a repository
    that isn't public, and reports a setting the API won't read or refuses without failing the run; that it allows
    auto-merge, with a PATCH that changes nothing else, where it is off, on a repository whose default branch it leaves
    alone too, and reports an answer without it or a refusal; that a public repository with either code-review workflow
    gets, last, an active Actions event policy for those two files alone allowing pull_request_target, issue_comment
    and every other event their top-level on: keys name, which Get-WorkflowEvents reads in each form on: takes, which
    -WhatIf shows, unless it isn't public, has neither file, or has an active policy, its own or its organization's,
    that already allows each of those events for its files, read by its id when the list leaves its rules out; that a policy of
    that name is updated in place, keeping its other events, when it isn't active, misses an event or doesn't cover
    both files, says why, also with -WhatIf and when refused, and is left alone when it does its job; that a file or
    policy it can't read, or a refusal, is reported without failing the run, and an organization read that fails
    other than with HTTP 403 or 404 is named in the policy's line; that
    -OrganizationPolicy also sets the organization's default workflow token to read-only with Actions not approving pull
    requests where it is off, leaves it where it is set, shows it with -WhatIf and exits 1 when that is refused while
    still creating the policy; it posts the same policy, on every repository, to the organization alone, prints its body with
    -WhatIf, updates one of that name in place, keeping its other events, when it isn't active, misses an event or
    doesn't cover both files on every repository, says why, also with -WhatIf and when refused, and leaves alone one
    that does or one that already allows both events on every repository, exits 1 when it can't read the
    policies or is refused, says for a refusal that asks to upgrade the organization's plan that it needs GitHub Team or
    above and to run it per repository, and otherwise names the admin:org scope, takes no -Repo, -All or -RequireChecks;
    that -OrganizationPolicy names each organization code security configuration that enables CodeQL's default setup
    without allowing advanced setup, and reports a refused read, writing nothing; that it then reports the
    organization's hardening, each control on, off or not readable, lists the apps, outside collaborators and blocked
    users, and names each public repository, archived ones and forks aside, without a contribution policy, a SECURITY.md,
    its own or the organization's, or the baseline's pull request rule, writing nothing and leaving the exit code;
    that immutable releases stay off, with the reason, where a workflow runs on a release event or uploads release
    assets, can't be read, or -SkipImmutableReleases is given; that a repository whose releases are already
    immutable has them turned off where a workflow uploads files to a published release, and gets a notice with the
    command where a workflow may work with them;
    that -All skips archived repositories and forks;
    that a workflow that runs CodeQL on pull requests gets the code-scanning rule and CodeQL's default setup turned
    off before the ruleset is written, a refusal failing the repository with nothing changed, while a ruleset left
    alone gets the turn-off reported as set, already set, would set or not available without failing the run, a
    CodeQL workflow that runs only on push, or whose analyze steps upload nothing, counts for nothing, and
    -RequireChecks auto leaves out CodeQL languages;
    and that bad parameters stop it; and that the approval policy for fork pull request workflows is set to
    first_time_contributors_new_to_github, on a repository and, with -OrganizationPolicy, on the organization, where
    first_time_contributors is raised with a PUT of that policy alone, shown by -WhatIf without a write, each with a
    notice to keep the stricter policy where a self-hosted runner or a pull_request workflow that uses secrets runs,
    while it and the stricter all_external_contributors are left alone, and an unknown, unreadable or refused policy is
    reported and left as it is, the organization's failing the run; and that the contribution policy (ADR-0052) is read
    from the default branch's .copier-answers.yml, or, without one, from the contribution-policy property, mirrored into
    that property where it differs, enforced for maintainers with an interaction limit set on every run whose expiry is
    printed, and for maintainers and curated with fork approval for every outside contributor, while an open repository
    keeps ADR-0039's approval and its limit, a CRLF answers file reads as an LF one, a repository with no answer, an
    unknown or mis-cased answer, or neither an answers file nor a known property is enforced as maintainers, with the
    reason and its property unwritten, and maintainers' setting steps without sign-off, while an answers file or a
    property that can't be read keeps its property and limit, with ADR-0039's approval and the reason, a refused limit
    not failing the run, -WhatIf writing nothing and reading the limit; and that
    -OrganizationPolicy creates or rewrites the organization's contribution-policy property, leaves a matching one
    alone, shows it with -WhatIf and fails the run on an unreadable or refused property. Section 12 pins the answers a
    real -All -Owner NCodeGroup run met on 2026-11-28: an empty custom property list, with no answers file, is enforced
    as maintainers, and with one an answer is mirrored into the property, also with -WhatIf, and an empty rulesets list
    is read as none, while answers that are not JSON are still reported as such; a security advisory's temporary private
    fork, private and named <parent>-ghsa-xxxx-xxxx-xxxx beside its <parent>, is left alone with one line by -All and
    -Repo, and a public or parentless lookalike isn't; and NCodeGroup/brand's publish.yml, which attaches files to a
    draft release before publishing it, gets immutable releases and no notice, while a
    release: published trigger still gets the notice. Section 13 runs a private repository whose rulesets GitHub refuses
    for its plan. It gets every other setting, each reported, delete branch on merge among them, but auto-merge, which
    it reports as not available and off and writes nothing for, with -WhatIf too, and the merge gate as unenforceable,
    the protect: hook fix or the hook's protection read from its AGENTS.md, and the CodeQL and Scorecard line. A ruleset
    403 that asks for no upgrade still fails. Section 14 runs the merge gate (ADR-0064): under merge: auto the baseline
    adds a merge queue that merges with a merge commit, never drops one, gives an owner's ruleset the queue and the
    up-to-date requirement in place, its queue merging as that ruleset allows, and turns on allow auto-merge only once
    template/.template/Test-MergeGate.ps1 finds every other part present, while merge: person changes nothing, and that
    -Merge auto, only with -Repo, does what merge: auto does whatever AGENTS.md says, which -WhatIf shows, and that once
    the gate is complete it starts merge-gate.yml where a merge-gate issue is open. Prints PASS or FAIL per check and
    exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-baseline-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.PARAMETER ForkApprovalOnly
    Runs only the fork workflow approval policy checks, which take seconds where the whole suite takes minutes.

.PARAMETER CodeQLWorkflowOnly
    Runs only the CodeQL workflow checks (section 10); the organization code security configuration checks (section 7g)
    run only without it. They take seconds where the whole suite takes minutes.

.PARAMETER ContributionPolicyOnly
    Runs only the contribution policy checks (section 11), an open repository's sign-off among them, which take seconds where the whole suite takes minutes.

.PARAMETER RealRunOnly
    Runs only section 12, the checks built from the answers a real -All -Owner NCodeGroup run met on 2026-11-28, which take seconds where the whole suite takes minutes.

.PARAMETER PrivateFreeOnly
    Runs only section 13, a private repository on GitHub Free, which takes seconds where the whole suite takes minutes.

.PARAMETER MergeGateOnly
    Runs only section 14, the merge queue and "Allow auto-merge" under merge: auto and merge: person, which takes about
    four minutes on Windows, where the whole suite takes longer.

.PARAMETER ManifestOnly
    Runs only section 15, the required checks the repository's manifest implies, which takes seconds where the whole suite takes minutes.

.PARAMETER Part
    Runs only the parts it names, one name or several, as a list or comma-separated: rulesets (sections 1 to 6), all
    (sections 7 and 8), fork (9), codeql (10), contribution (11), real (12), private (13), gate (14) and manifest (15).
    Each -...Only switch names its own part, and a switch and -Part together run the parts of both. With none named,
    every part runs. CI runs the parts in jobs of their own, so the whole suite's time is not one job's.
    A name that is no part stops the run with exit code 2.

.EXAMPLE
    .\tests\Test-RepositoryBaseline.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-baseline-test-$PID"), [switch]$ForkApprovalOnly, [switch]$CodeQLWorkflowOnly, [switch]$ContributionPolicyOnly, [switch]$RealRunOnly, [switch]$PrivateFreeOnly, [switch]$MergeGateOnly, [switch]$ManifestOnly, [string[]]$Part = @())
$ErrorActionPreference = 'Stop'
$partNames = 'rulesets', 'all', 'fork', 'codeql', 'contribution', 'real', 'private', 'gate', 'manifest'
$wanted = @(@($Part | ForEach-Object { "$_" -split ',' } | Where-Object { $_ }) + @(
        if ($ForkApprovalOnly) { 'fork' }
        if ($CodeQLWorkflowOnly) { 'codeql' }
        if ($ContributionPolicyOnly) { 'contribution' }
        if ($RealRunOnly) { 'real' }
        if ($PrivateFreeOnly) { 'private' }
        if ($MergeGateOnly) { 'gate' }
        if ($ManifestOnly) { 'manifest' }))
$unknown = @($wanted | Where-Object { $_ -notin $partNames })
if ($unknown) { "Unknown -Part $($unknown -join ', '): the parts are $($partNames -join ', ')."; exit 2 }
function Test-Part([string]$Name) { -not $wanted -or $Name -in $wanted }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Text([string]$Path, [string]$Text) { [IO.File]::WriteAllText($Path, $Text.Replace("`r`n", "`n")) }

if (Test-Path -LiteralPath $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$bin = Join-Path $Work 'bin'
New-Item -ItemType Directory -Force $bin | Out-Null

# The stand-in for gh. It serves repos.json (repository name -> repository, rulesets and their full forms, and its
# security settings), records every call in calls.log, and keeps the body of every change in bodies.log.
Write-Text (Join-Path $bin 'gh.ps1') @'
# The script runs this in its own session, so a -WhatIf run would reach it as $WhatIfPreference, and its log would stay
# empty: it has to record the calls of a -WhatIf run too, to show that they change nothing.
$WhatIfPreference = $false
$log = Join-Path $PSScriptRoot 'calls.log'
Add-Content -LiteralPath $log -Value ($args -join ' ')
$data = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'repos.json') | ConvertFrom-Json -AsHashtable
if ($args[0] -eq 'repo' -and $args[1] -eq 'list') { ConvertTo-Json -InputObject @($data.list) -Depth 5; exit 0 }
if ($args[0] -ne 'api') { exit 1 }
$method = 'GET'
$rest = @($args[1..($args.Count - 1)] | Where-Object { $_ -notin '--include', '--paginate', '--slurp' })
$include = $args -contains '--include'
# Lists come in pages of 5 here, so a few check runs already span pages. --paginate --slurp answers every page, as an
# array; without it only the first page comes back. Without $Key a page is a bare array, as GitHub pages pull requests.
$paginate = $args -contains '--paginate' -and $args -contains '--slurp'
function Out-Pages([string]$Key, $Items) {
    $pages = @(for ($i = 0; $i -lt [Math]::Max(1, $Items.Count); $i += 5) {
        $page = @($Items | Select-Object -Skip $i -First 5)
        if ($Key) { @{ total_count = $Items.Count; $Key = $page } } else { , $page }
    })
    if ($paginate) { ConvertTo-Json -InputObject $pages -Depth 8 } else { ConvertTo-Json -InputObject $pages[0] -Depth 8 }
}
# Answers with a status and a body; with --include the status line and a header come first, as gh prints them. A status
# of 300 or more exits 1, as gh does. $Link is the Link header of an answer that has a next page.
function Out-Answer([int]$Status, [string]$Body, [string]$Link = '') {
    if ($include) { "HTTP/2.0 $Status Status"; 'Content-Type: application/json'; if ($Link) { "Link: $Link" }; '' }
    if ($Body) { $Body }
    if ($Status -ge 300) { exit 1 }
    exit 0
}
if ($rest[0] -eq '-X') { $method = $rest[1]; $rest = @($rest[2..($rest.Count - 1)]) }
$path = $rest[0]
# GraphQL, which reads and sets who may create issues: creation.issues is ALL or COLLABORATORS_ONLY, error for an answer
# with an errors list, missing for one without the policy, or fail:<code>. A query leaves no BODY line, since it changes
# nothing. writeFails.issueCreationPolicy refuses the mutation: a status, error for an errors list, or stuck for an
# answer that still gives the old policy.
if ($path -eq 'graphql') {
    $sent = Get-Content -Raw -LiteralPath $rest[[array]::IndexOf($rest, '--input') + 1] | ConvertFrom-Json -AsHashtable
    $change = $sent.query.StartsWith('mutation')
    $name = if ($change) { "$($sent.variables.id)".Substring(2) } else { $sent.variables.name }
    $repo = $data.repos[$name]
    $state = "$($repo.creation.issues)"
    if ($change) {
        Add-Content -LiteralPath (Join-Path $PSScriptRoot 'bodies.log') -Value (ConvertTo-Json -Compress -Depth 20 -InputObject @{ method = $method; path = "graphql $name"; body = $sent })
        Add-Content -LiteralPath $log -Value "BODY $method graphql $name"
        $fails = "$($repo.writeFails.issueCreationPolicy)"
        $state = if ($fails -eq 'error') { $fails } elseif ($fails -eq 'stuck') { $state } elseif ($fails) { "fail:$fails" } else { $sent.variables.policy }
    }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused the query"}' }
    if ($state -eq 'error') { Out-Answer 200 '{"data":{"repository":null},"errors":[{"type":"FORBIDDEN","message":"Stand-in has no access"}]}' }
    $found = @{ id = "R_$name"; issueCreationPolicy = if ($state -eq 'missing') { $null } else { $state } }
    Out-Answer 200 (ConvertTo-Json -Compress -Depth 5 -InputObject @{ data = if ($change) { @{ updateRepository = @{ repository = $found } } } else { @{ repository = $found } } })
}
if ($method -ne 'GET') {
    # A change. A body sent with --input is logged as BODY <method> <path> and kept in bodies.log, one JSON line each.
    # writeFails (what is changed -> status) refuses it: the key is the path after the repository's, for a
    # security_and_analysis change the feature's name, or allow_auto_merge.
    $repo = $null; $key = ''
    if ($path -match '^repos/[^/]+/([^/]+)/?(.*)$') { $repo = $data.repos[$Matches[1]]; $key = $Matches[2] }
    if ($rest -contains '--input') {
        $file = $rest[[array]::IndexOf($rest, '--input') + 1]
        $sent = Get-Content -Raw -LiteralPath $file | ConvertFrom-Json -AsHashtable
        Add-Content -LiteralPath (Join-Path $PSScriptRoot 'bodies.log') -Value (ConvertTo-Json -Compress -Depth 20 -InputObject @{ method = $method; path = $path; body = $sent })
        Add-Content -LiteralPath $log -Value "BODY $method $path"
        if ($sent.security_and_analysis) { $key = @($sent.security_and_analysis.Keys)[0] }
        elseif ($sent.ContainsKey('allow_auto_merge')) { $key = 'allow_auto_merge' }
        elseif ($sent.ContainsKey('web_commit_signoff_required')) { $key = 'web_commit_signoff_required' }
        elseif ($sent.ContainsKey('pull_request_creation_policy')) { $key = 'pull_request_creation_policy' }
    }
    if ($key -eq 'code-scanning/default-setup' -and $repo.switchFails) { exit 1 }
    $org = if ($path -match '^orgs/([^/]+)/') { $data.orgs[$Matches[1]] }
    $refused = if ($org -and $path -like '*/properties/schema/*') { $org.propertyWriteFail } elseif ($org -and $path -like '*/code-security/configurations/*') { $org.codeSecurityWriteFail } elseif ($repo -and $repo.writeFails) { $repo.writeFails[$key] } elseif ($org -and $path -like '*/actions/permissions/workflow') { $org.workflowWriteFail } elseif ($org -and $path -like '*/actions/permissions/fork-pr-contributor-approval') { $org.forkApprovalWriteFail } elseif ($org) { $org.writeFail }
    $message = if ($org.message) { $org.message } else { "Stand-in refused $key" }
    if ($refused) { Out-Answer ([int]$refused) (ConvertTo-Json -Compress -InputObject @{ message = $message }) }
    if ($key -eq 'interaction-limits') { Out-Answer 200 '{"limit":"collaborators_only","origin":"repository","expires_at":"2027-05-28T12:00:00Z"}' }
    if ($rest -contains '--input') { Out-Answer 200 '{}' } else { Out-Answer 204 '' }
}
# The security settings' reads: on, off, readApproves (the workflow token read-only, but Actions may approve pull
# requests), enforced (immutable releases the organization enforces) or fail:<code>, as GitHub answers each.
if ($path -match '^repos/[^/]+/([^/]+)/(actions/permissions/workflow|actions/permissions/fork-pr-contributor-approval|vulnerability-alerts|automated-security-fixes|private-vulnerability-reporting|immutable-releases)$') {
    $key = $Matches[2]
    $state = "$($data.repos[$Matches[1]].security[$key])"
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    $on = $state -eq 'on'
    switch ($key) {
        'actions/permissions/workflow' { Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ default_workflow_permissions = if ($on -or $state -eq 'readApproves') { 'read' } else { 'write' }; can_approve_pull_request_reviews = -not $on }) }
        'actions/permissions/fork-pr-contributor-approval' { if ($state -eq 'notjson') { Out-Answer 200 'not json' }; if ($state -eq 'none') { Out-Answer 200 '{}' }; Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ approval_policy = $state }) }
        'vulnerability-alerts' { if ($on) { Out-Answer 204 '' } else { Out-Answer 404 '{"message":"Vulnerability alerts are disabled."}' } }
        'automated-security-fixes' { if ($on) { Out-Answer 200 '{"enabled":true,"paused":false}' } else { Out-Answer 404 '{"message":"Not Found"}' } }
        'immutable-releases' { Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ enabled = $on -or $state -eq 'enforced'; enforced_by_owner = $state -eq 'enforced' }) }
        default { Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ enabled = $on }) }
    }
}
# The limit on open pull requests: creation.cap is its answer, or notjson, empty or fail:<code>.
if ($path -match '^repos/[^/]+/([^/]+)/interaction-limits/pulls/creation-cap$') {
    $cap = $data.repos[$Matches[1]].creation.cap
    if ("$cap".StartsWith('fail:')) { Out-Answer ([int]"$cap".Substring(5)) '{"message":"Stand-in refused to read it"}' }
    if ($cap -eq 'notjson') { Out-Answer 200 'not json' }
    if ($cap -eq 'empty') { Out-Answer 200 '{}' }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject $cap)
}
# An organization's default workflow token: workflow is on (read-only, Actions not approving; the default), write (a
# write token), readApproves (read-only, but Actions may approve pull requests) or fail:<code>; one not in orgs is 404.
if ($path -match '^orgs/([^/]+)/actions/permissions/workflow$') {
    $org = $data.orgs[$Matches[1]]
    if (-not $org) { Out-Answer 404 '{"message":"Not Found"}' }
    $state = if ($org.workflow) { "$($org.workflow)" } else { 'on' }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ default_workflow_permissions = if ($state -eq 'write') { 'write' } else { 'read' }; can_approve_pull_request_reviews = $state -ne 'on' })
}
# An organization's fork pull request approval policy: forkApproval is the policy it answers
# (first_time_contributors_new_to_github unless it says otherwise), notjson, none (an answer without the field) or
# fail:<code>; one not in orgs is 404.
if ($path -match '^orgs/([^/]+)/actions/permissions/fork-pr-contributor-approval$') {
    $org = $data.orgs[$Matches[1]]
    if (-not $org) { Out-Answer 404 '{"message":"Not Found"}' }
    $state = if ($org.forkApproval) { "$($org.forkApproval)" } else { 'first_time_contributors_new_to_github' }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    if ($state -eq 'notjson') { Out-Answer 200 'not json' }
    if ($state -eq 'none') { Out-Answer 200 '{}' }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ approval_policy = $state })
}
# A repository's interaction limit: limit is collaborators_only for the limit the baseline sets, another limit such as
# existing_users, organization for collaborators_only set by the organization, noexpiry for the repository's own
# collaborators_only limit with no expires_at, notjson, fail:<code>, or empty for none, which GitHub answers as an empty
# object.
if ($path -match '^repos/[^/]+/([^/]+)/interaction-limits$') {
    $limit = "$($data.repos[$Matches[1]].limit)"
    if ($limit.StartsWith('fail:')) { Out-Answer ([int]$limit.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    # ends:<hours> is the repository's own collaborators_only limit that ends that many hours from now.
    if ($limit.StartsWith('ends:')) { Out-Answer 200 "{`"limit`":`"collaborators_only`",`"origin`":`"repository`",`"expires_at`":`"$([DateTime]::UtcNow.AddHours([int]$limit.Substring(5)).ToString('yyyy-MM-ddTHH:mm:ssZ'))`"}" }
    switch ($limit) {
        '' { Out-Answer 200 '{}' }
        'notjson' { Out-Answer 200 'not json' }
        'noexpiry' { Out-Answer 200 '{"limit":"collaborators_only","origin":"repository"}' }
        'organization' { Out-Answer 200 '{"limit":"collaborators_only","origin":"organization","expires_at":"2027-05-28T12:00:00Z"}' }
        default { Out-Answer 200 "{`"limit`":`"$limit`",`"origin`":`"repository`",`"expires_at`":`"2027-05-28T12:00:00Z`"}" }
    }
}
# A repository's custom property values: properties is the contribution-policy value it answers ($null for none) or
# fail:<code>; empty answers an empty list, as GitHub does for a repository with no values set, and notjson a 200 whose
# body is not JSON.
if ($path -match '^repos/[^/]+/([^/]+)/properties/values$') {
    $value = $data.repos[$Matches[1]].properties
    if ($value -is [string] -and $value.StartsWith('fail:')) { Out-Answer ([int]$value.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    if ($value -eq 'empty') { Out-Answer 200 '[]' }
    if ($value -eq 'notjson') { Out-Answer 200 'not json' }
    $answer = @(if ($value) { @{ property_name = 'contribution-policy'; value = $value } }; @{ property_name = 'team'; value = 'core' })
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject $answer)
}
# An organization's contribution-policy property: contributionSchema is match (the default: the single select the
# script makes), missing (404), drift (open and maintainers only) or fail:<code>.
if ($path -match '^orgs/([^/]+)/properties/schema/contribution-policy$') {
    $org = $data.orgs[$Matches[1]]
    $state = if ($org.contributionSchema) { "$($org.contributionSchema)" } else { 'match' }
    if ($state -eq 'missing') { Out-Answer 404 '{"message":"Not Found"}' }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    $values = if ($state -eq 'drift') { @('open', 'maintainers') } else { @('open', 'curated', 'maintainers') }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ property_name = 'contribution-policy'; value_type = 'single_select'; allowed_values = $values })
}
# The organization's .github repository, which gives its community files to every repository without its own:
# defaultFiles lists the paths it has, per organization, since the repositories here belong to no owner, or is
# fail:<code>, which refuses every read.
if ($path -match '^repos/([^/]+)/\.github/contents/([^?]+)') {
    $defaults = $data.orgs[$Matches[1]].defaultFiles
    if ($defaults -is [string] -and $defaults.StartsWith('fail:')) { Out-Answer ([int]$defaults.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    if (@($defaults) -contains $Matches[2]) { Out-Answer 200 '{"type":"file"}' }
    Out-Answer 404 '{"message":"Not Found"}'
}
# The rules that apply to a branch: branchRules lists their types, fail:<code> refuses the read, and a repository not in
# repos answers 404.
if ($path -match '^repos/[^/]+/([^/]+)/rules/branches/') {
    $repo = $data.repos[$Matches[1]]
    if (-not $repo) { Out-Answer 404 '{"message":"Not Found"}' }
    $rules = $repo.branchRules
    if ($rules -is [string] -and $rules.StartsWith('fail:')) { Out-Answer ([int]$rules.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject @(@($rules | Where-Object { $_ }) | ForEach-Object { @{ type = $_ } }))
}
# A file on the default branch: 200 when the repository's workflows list names it, 404 when it doesn't, or, for a
# list of fail:<code>, that status for every file. A file with text in workflowText comes as base64 with line breaks, as
# GitHub sends it. A file workflowText maps to $null comes without content, as a file over 1 MB does, and any other file as on: pull_request_target.
# A folder that holds listed files answers their list, as GitHub does.
if ($path -match '^repos/[^/]+/([^/]+)/contents/([^?]+)') {
    $files = @($data.repos[$Matches[1]].workflows | Where-Object { $_ }); $file = $Matches[2]
    $texts = $data.repos[$Matches[1]].workflowText
    if ($files.Count -and "$($files[0])".StartsWith('fail:')) { Out-Answer ([int]"$($files[0])".Substring(5)) '{"message":"Stand-in refused to read it"}' }
    $listed = @($files | Where-Object { "$_".StartsWith("$file/") -and "$_".Substring($file.Length + 1) -notmatch '/' })
    if ($files -notcontains $file -and $listed.Count) {
        Out-Answer 200 (ConvertTo-Json -Compress -InputObject @($listed | ForEach-Object { @{ name = Split-Path -Leaf $_; path = "$_"; type = 'file' } }))
    }
    if ($files -contains $file) {
        if ($texts -and $texts.ContainsKey($file) -and $null -eq $texts[$file]) { Out-Answer 200 '{"type":"file"}' }
        # A text of fail:<code> refuses the read of that file alone.
        if ($texts -and $texts.ContainsKey($file) -and "$($texts[$file])".StartsWith('fail:')) { Out-Answer ([int]"$($texts[$file])".Substring(5)) '{"message":"Stand-in refused to read it"}' }
        $text = if ($texts -and $texts.ContainsKey($file)) { $texts[$file] } else { "on:`n  pull_request_target:`n" }
        Out-Answer 200 (ConvertTo-Json -Compress -InputObject @{ type = 'file'; encoding = 'base64'; content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text), [Base64FormattingOptions]::InsertLineBreaks) })
    } else { Out-Answer 404 '{"message":"Not Found"}' }
}
# Actions policies: a repository's list is an object whose policies holds them, an organization's a bare array, the
# two shapes the script reads. A policy marked summaryOnly is listed without its conditions and rules, which a read by
# its id gives. fail:<code> refuses the read; an organization not in orgs answers 404. An organization's message, when it has one, is the message of a refused read or write, as GitHub's "Upgrade to GitHub Team" refusal.
if ($path -match '^(repos/[^/]+/([^/]+)|orgs/([^/]+))/actions/policies(/(\d+))?(\?.*)?$') {
    $isOrg = [bool]$Matches[3]; $id = $Matches[5]
    $owner = if ($isOrg) { $data.orgs[$Matches[3]] } else { $data.repos[$Matches[2]] }
    if (-not $owner) { Out-Answer 404 '{"message":"Not Found"}' }
    $message = if ($owner.message) { $owner.message } else { 'Stand-in refused to read them' }
    if ($owner.policies -is [string]) { Out-Answer ([int]$owner.policies.Substring(5)) (ConvertTo-Json -Compress -InputObject @{ message = $message }) }
    $all = @($owner.policies | Where-Object { $_ } | ForEach-Object { $c = $_.Clone(); $c.Remove('summaryOnly'); @{ full = $c; summary = [bool]$_.summaryOnly } })
    if ($id) { $one = $all | Where-Object { "$($_.full.id)" -eq $id } | Select-Object -First 1; if (-not $one) { Out-Answer 404 '{"message":"Not Found"}' }; Out-Answer 200 (ConvertTo-Json -InputObject $one.full -Depth 10 -Compress) }
    $listed = @($all | ForEach-Object { if ($_.summary) { @{ id = $_.full.id; name = $_.full.name; enforcement = $_.full.enforcement } } else { $_.full } })
    if ($isOrg) { Out-Answer 200 (ConvertTo-Json -InputObject $listed -Depth 10 -Compress) } else { Out-Answer 200 (ConvertTo-Json -InputObject @{ total_count = $listed.Count; policies = $listed } -Depth 10 -Compress) }
}
if ($path -match '^repos/[^/]+/([^/]+)/code-scanning/default-setup$') {
    # codeql is a state, 404 for not found, fail:<code> for another status, fail:none for no response at all, or
    # raw:<text> for a body sent as it is, such as one that isn't JSON. An empty suite leaves query_suite out of the
    # answer, and languages, the languages the setup analyzes, $null leaves languages out. With --include, the answer
    # starts with the status line and a header.
    $repo = $data.repos[$Matches[1]]
    $codeql = "$($repo.codeql)"
    $answer = @{ state = $codeql }
    if ("$($repo.suite)") { $answer.query_suite = "$($repo.suite)" }
    if ($null -ne $repo.languages) { $answer.languages = @($repo.languages) }
    # languagesAfter lists the setup's languages from the second read after a change that names languages.
    $calls = @(Get-Content -LiteralPath $log)
    $at = [array]::IndexOf($calls, "BODY PATCH $path")
    if ($repo.languagesAfter -and $at -ge 0 -and @($calls[$at..($calls.Count - 1)] | Where-Object { $_ -like "api*$path" -and $_ -notlike '*-X*' }).Count -ge 2) { $answer.languages = @($repo.languagesAfter) }
    $status = 200; $body = ConvertTo-Json -InputObject $answer
    if ($codeql -eq 'fail:none') { exit 1 }
    if ($codeql -eq '404') { $status = 404; $body = '{"message":"Not Found"}' }
    elseif ($codeql.StartsWith('fail:')) { $status = [int]$codeql.Substring(5); $body = '{"message":"Error"}' }
    elseif ($codeql.StartsWith('raw:')) { $body = $codeql.Substring(4) }
    if ($include) { "HTTP/2.0 $status Status"; 'Content-Type: application/json'; '' }
    $body
    if ($status -ne 200) { exit 1 }
    exit 0
}
# Who can write: writers lists the logins with push access or more (a lone login may arrive as a string; bot:<login> is a Bot), fail:<code> refuses the read, and notjson answers text that is not JSON.
if ($path -match '^repos/[^/]+/([^/]+)/collaborators\?') {
    $writers = $data.repos[$Matches[1]].writers
    if ($writers -is [string] -and $writers.StartsWith('fail:')) { Out-Answer ([int]$writers.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    if ($writers -is [string] -and $writers -eq 'notjson') { Out-Answer 200 'not json' }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject @(@($writers | Where-Object { $_ }) | ForEach-Object { if ($_.StartsWith('bot:')) { @{ login = $_.Substring(4); type = 'Bot'; role_name = 'write' } } else { @{ login = $_; type = 'User'; role_name = 'write' } } }))
}
# The languages GitHub finds in a repository: repoLanguages is a list of names (none when it has no such field),
# fail:<code>, or list, an answer that is a list instead of an object.
if ($path -match '^repos/[^/]+/([^/]+)/languages$') {
    $found = $data.repos[$Matches[1]].repoLanguages
    if ($found -is [string] -and $found.StartsWith('fail:')) { Out-Answer ([int]$found.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    if ($found -is [string] -and $found -eq 'list') { Out-Answer 200 '["C#"]' }
    $answer = [ordered]@{}
    foreach ($name in @($found | Where-Object { $_ })) { $answer[$name] = 1000 }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject $answer)
}
# A repository's open Scorecard alerts: scorecardAlerts is a list of alert numbers and check names, <number>:<check>, or
# fail:<code>.
if ($path -match '^repos/[^/]+/([^/]+)/code-scanning/alerts\?') {
    $alerts = $data.repos[$Matches[1]].scorecardAlerts
    if ($alerts -is [string] -and $alerts.StartsWith('fail:')) { Out-Answer ([int]$alerts.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    Out-Answer 200 (ConvertTo-Json -Compress -Depth 5 -InputObject @(@($alerts | Where-Object { $_ }) | ForEach-Object { $number, $check = "$_" -split ':', 2; @{ number = [int]$number; rule = @{ name = $check } } }))
}
# The approver's secret in the code-review environment: approverSecret is present (200), missing (404) or fail:<code>.
if ($path -match '^repos/[^/]+/([^/]+)/environments/code-review/secrets/NCODE_REVIEW_APPROVER_PRIVATE_KEY$') {
    $state = "$($data.repos[$Matches[1]].approverSecret)"
    if ($state -eq 'present') { Out-Answer 200 '{"name":"NCODE_REVIEW_APPROVER_PRIVATE_KEY"}' }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    Out-Answer 404 '{"message":"Not Found"}'
}
# rulesetReadFail (list:<code> or detail:<code>) refuses a read made with --include, as Invoke-HostApi reads, and answers the
# script's first reads, which go through Invoke-GhJson without it; list:notjson answers such a read of the list with a 200
# whose body is not JSON.
if ($path -match '^repos/[^/]+/([^/]+)/rulesets(/(\d+))?$') {
    $repo = $data.repos[$Matches[1]]; $id = $Matches[3]
    # rulesetRefusal answers every read of the list, with or without --include, with HTTP 403: upgrade with the message
    # GitHub Free gives a private repository, forbidden with one that asks for no upgrade. transient answers the read made
    # without --include with HTTP 502, as a bad gateway, and the read made with --include with 200 and an empty list.
    $refusal = @{ upgrade = 'Upgrade to GitHub Pro or make this repository public to enable this feature.'; forbidden = 'Resource not accessible by integration' }["$($repo.rulesetRefusal)"]
    if (-not $id -and $refusal) { Out-Answer 403 (ConvertTo-Json -Compress -InputObject @{ message = $refusal }) }
    if (-not $id -and "$($repo.rulesetRefusal)" -eq 'transient') { if ($include) { Out-Answer 200 '[]' } else { Out-Answer 502 '{"message":"Stand-in bad gateway"}' } }
    $fail ="$($repo.rulesetReadFail)"
    if ($include -and $fail -match "^$(if ($id) { 'detail' } else { 'list' }):(\d+)$") { Out-Answer ([int]$Matches[1]) '{"message":"Stand-in refused to read them"}' }
    if ($include -and -not $id -and $fail -eq 'list:notjson') { Out-Answer 200 'not json' }
    if ($id) { Out-Answer 200 (ConvertTo-Json -InputObject $repo.full["$id"] -Depth 10) }
    Out-Answer 200 (ConvertTo-Json -InputObject @($repo.rulesets) -Depth 5)
}
# Pull requests, and the check runs and workflow runs of a commit, for -RequireChecks auto.
if ($path -match '^repos/[^/]+/([^/]+)/pulls\?') { Out-Pages '' @($data.repos[$Matches[1]].pulls | Where-Object { $_ }); exit 0 }
if ($path -match '^repos/[^/]+/([^/]+)/commits/([^/]+)/check-runs\?') {
    Out-Pages 'check_runs' @($data.repos[$Matches[1]].checkRuns[$Matches[2]] | Where-Object { $_ }); exit 0
}
if ($path -match '^repos/[^/]+/([^/]+)/actions/runs\?head_sha=([^&]+)') {
    Out-Pages 'workflow_runs' @($data.repos[$Matches[1]].workflowRuns[$Matches[2]] | Where-Object { $_ }); exit 0
}
# An organization's code security configurations: codeSecurity is the list it answers (none when it has no such field),
# fail:<code>, notjson (a 200 whose body is not JSON) or object (an object where a list belongs); one not in orgs is
# 404. As GitHub does, it pages the list by cursor alone: the Link header of a page that has a next one gives that
# page's cursor, any other cursor is refused with 422, and a page number changes nothing. codeSecurityNext, when set,
# is what goes wrong after the first page: fail:<code> refuses the next one, nocursor leaves its cursor out, and repeat
# names the page it is on as the next one, up to ten times, after which it names none, so a reader that follows it ends.
if ($path -match '^orgs/([^/]+)/code-security/configurations(\?.*)?$') {
    $org = $data.orgs[$Matches[1]]
    $query = "$($Matches[2])"
    if (-not $org) { Out-Answer 404 '{"message":"Not Found"}' }
    $state = $org.codeSecurity
    if ($state -is [string] -and $state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    if ($state -is [string] -and $state -eq 'notjson') { Out-Answer 200 'not json' }
    if ($state -is [string] -and $state -eq 'object') { Out-Answer 200 '{"name":"Everything"}' }
    $items = @($state | Where-Object { $_ })
    $size = if ($query -cmatch '[?&]per_page=([0-9]+)(&|\z)') { [int]$Matches[1] } else { 30 }
    $start = if ($query -cmatch '[?&]after=cursor%3A([0-9]+)%3D(&|\z)') { [int]$Matches[1] } elseif ($query -cmatch '[?&]after=') { -1 } else { 0 }
    if ($start -lt 0) { Out-Answer 422 '{"message":"Stand-in knows no such cursor"}' }
    $next = "$($org.codeSecurityNext)"
    if ($start -and $next.StartsWith('fail:')) { Out-Answer ([int]$next.Substring(5)) '{"message":"Stand-in refused the next page"}' }
    if ($start -and $next -eq 'repeat') {
        $asked = @(Get-Content -LiteralPath $log | Where-Object { $_ -match 'code-security/configurations\?' }).Count
        $repeats = if ($asked -le 10) { "<https://api.github.com/organizations/1/code-security/configurations?per_page=$size&after=cursor%3A$start%3D>; rel=`"next`"" } else { '' }
        Out-Answer 200 '[]' $repeats
    }
    $after = if ($next -ne 'nocursor') { "&after=cursor%3A$($start + $size)%3D" }
    $url = 'https://api.github.com/organizations/1/code-security/configurations?per_page='
    $links = @(if ($start) { "<$url$size&before=cursor%3A$start%3D>; rel=`"prev`"" }; if ($start + $size -lt $items.Count) { "<$url$size$after>; rel=`"next`"" })
    Out-Answer 200 (ConvertTo-Json -InputObject @($items | Select-Object -Skip $start -First $size) -Depth 10 -Compress) ($links -join ', ')
}
# One configuration by its id: as the list has it, or, once a change to it was sent, with that change in it and with the
# fields codeSecurityAfter gives, or fail:<code> or notjson there.
if ($path -match '^orgs/([^/]+)/code-security/configurations/([0-9]+)$') {
    $org = $data.orgs[$Matches[1]]; $id = [int]$Matches[2]
    $config = @($org.codeSecurity | Where-Object { $_.id -eq $id })[0]
    if (-not $config) { Out-Answer 404 '{"message":"Not Found"}' }
    $after = $org.codeSecurityAfter
    if ("$after".StartsWith('fail:')) { Out-Answer ([int]"$after".Substring(5)) '{"message":"Stand-in refused to read it"}' }
    if ($after -eq 'notjson') { Out-Answer 200 'not json' }
    $bodies = Join-Path $PSScriptRoot 'bodies.log'
    $sent = @(if (Test-Path -LiteralPath $bodies) { Get-Content -LiteralPath $bodies | ForEach-Object { $_ | ConvertFrom-Json -AsHashtable } | Where-Object { $_.path -eq $path } })
    foreach ($change in $sent) { foreach ($field in $change.body.Keys) { $config[$field] = $change.body[$field] } }
    if ($after) { foreach ($field in $after.Keys) { $config[$field] = $after[$field] } }
    Out-Answer 200 (ConvertTo-Json -InputObject $config -Depth 10 -Compress)
}
# The organization's hardening reads. Each key is the answer's data: installations (app slugs), outside and blocks (logins),
# actions and selectedActions (the answer's fields), publicRepos (name, archived, fork and default_branch each),
# properties (repository name -> contribution-policy value, in order), fail:<code>, notjson (a 200 whose body is not
# JSON), nokey (an installations answer without its list) or object (an object where a list belongs); a key it lacks,
# or an organization not in orgs, answers 404. A list answers the page its page and per_page ask for, 30 by default,
# as GitHub does.
if ($path -match '^orgs/([^/]+)/(installations|outside_collaborators|actions/permissions|actions/permissions/selected-actions|repos|properties/values|blocks)(\?.*)?$') {
    $org = $data.orgs[$Matches[1]]
    $query = "$($Matches[3])"
    $key = @{ 'installations' = 'installations'; 'outside_collaborators' = 'outside'; 'actions/permissions' = 'actions'; 'actions/permissions/selected-actions' = 'selectedActions'; 'repos' = 'publicRepos'; 'properties/values' = 'properties'; 'blocks' = 'blocks' }[$Matches[2]]
    if (-not $org -or -not $org.ContainsKey($key)) { Out-Answer 404 '{"message":"Not Found"}' }
    $value = $org[$key]
    if ($value -is [string] -and $value.StartsWith('fail:')) { Out-Answer ([int]$value.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    if ($value -is [string] -and $value -eq 'notjson') { Out-Answer 200 'not json' }
    if ($value -is [string] -and $value -eq 'nokey') { Out-Answer 200 '{"total_count":0}' }
    if ($value -is [string] -and $value -eq 'object') { Out-Answer 200 '{"login":"someone"}' }
    $size = if ($query -cmatch '[?&]per_page=([0-9]+)(&|\z)') { [int]$Matches[1] } else { 30 }
    $page = if ($query -cmatch '[?&]page=([0-9]+)(&|\z)') { [int]$Matches[1] } else { 1 }
    if ($key -in 'actions', 'selectedActions') { Out-Answer 200 (ConvertTo-Json -Compress -Depth 8 -InputObject $value) }
    if ($key -eq 'installations') { $items = @(@($value | Where-Object { $_ }) | ForEach-Object { @{ app_slug = $_ } }) }
    elseif ($key -in 'outside', 'blocks') { $items = @(@($value | Where-Object { $_ }) | ForEach-Object { @{ login = $_ } }) }
    elseif ($key -eq 'publicRepos') { $items = @($value | Where-Object { $_ }) }
    else { $items = @(@($value.Keys) | ForEach-Object { @{ repository_name = $_; properties = @(@{ property_name = 'contribution-policy'; value = $value[$_] }) } }) }
    $slice = @($items | Select-Object -Skip (($page - 1) * $size) -First $size)
    $answer = if ($key -eq 'installations') { @{ total_count = $items.Count; installations = $slice } } else { , $slice }
    Out-Answer 200 (ConvertTo-Json -Compress -Depth 8 -InputObject $answer)
}
# The organization itself: twoFactor is true or false (two_factor_requirement_enabled), absent (an answer without the
# field, as a non-owner gets), notjson (a 200 whose body is not JSON) or fail:<code>.
if ($path -match '^orgs/([^/]+)$') {
    $org = $data.orgs[$Matches[1]]
    $state = "$($org.twoFactor)"
    if (-not $org) { Out-Answer 404 '{"message":"Not Found"}' }
    if ($state -eq 'notjson') { Out-Answer 200 'not json' }
    if ($state.StartsWith('fail:')) { Out-Answer ([int]$state.Substring(5)) '{"message":"Stand-in refused to read it"}' }
    $answer = @{ login = $Matches[1] }
    if ($state -in 'true', 'false') { $answer.two_factor_requirement_enabled = $state -eq 'true' }
    # settings adds fields of the organization's answer, such as default_repository_permission.
    if ($org.settings) { foreach ($name in $org.settings.Keys) { $answer[$name] = $org.settings[$name] } }
    Out-Answer 200 (ConvertTo-Json -Compress -InputObject $answer)
}
# The open merge-gate issues of a repository: its gateIssues (issues, each with a number), fail:<code>, or notjson.
if ($path -match '^repos/[^/]+/([^/]+)/issues\?') {
    $repo = $data.repos[$Matches[1]]
    if (-not $repo) { Out-Answer 404 '{"message":"Not Found"}' }
    $issues = $repo.gateIssues
    if ($issues -is [string] -and $issues -eq 'notjson') { Out-Answer 200 'not json' }
    if ($issues -is [string] -and $issues.StartsWith('fail:')) { Out-Answer ([int]$issues.Substring(5)) '{"message":"Stand-in refused to read them"}' }
    Out-Answer 200 (ConvertTo-Json -Compress -Depth 5 -InputObject @(@($issues | Where-Object { $_ })))
}
# A repository: with --include, as Invoke-HostApi reads, its status too, 404 for one not in repos, and infoReadFail, a
# status, refuses such a read.
if ($path -match '^repos/[^/]+/([^/]+)$') {
    $repo = $data.repos[$Matches[1]]
    if ($include) {
        if (-not $repo) { Out-Answer 404 '{"message":"Not Found"}' }
        if ($repo.infoReadFail) { Out-Answer ([int]$repo.infoReadFail) '{"message":"Stand-in refused to read it"}' }
        Out-Answer 200 (ConvertTo-Json -Compress -Depth 5 -InputObject $repo.info)
    }
    ConvertTo-Json -InputObject $repo.info -Depth 5; exit 0
}
exit 1
'@

# A bare_required_status_checks type is a required_status_checks rule without parameters. A code_scanning rule requires $ScanTool's results, CodeQL's unless it says otherwise, as GitHub reports such a rule.
function New-Ruleset([string]$Name, [string[]]$Types = @('deletion', 'non_fast_forward', 'pull_request'), [string]$Include = '~DEFAULT_BRANCH', [bool]$Threads = $true, [bool]$Stale = $true, [bool]$LastPush = $false, [bool]$CodeOwner = $false, [string]$ScanTool = 'CodeQL', [int]$Approvals = 0, [string[]]$Checks = @()) {
    @{ name = $Name; target = 'branch'; enforcement = 'active'
        conditions = @{ ref_name = @{ include = @($Include); exclude = @() } }
        bypass_actors = @()
        rules = @($Types | ForEach-Object {
                if ($_ -eq 'pull_request') { @{ type = $_; parameters = @{ required_approving_review_count = $Approvals; required_review_thread_resolution = $Threads; dismiss_stale_reviews_on_push = $Stale; require_last_push_approval = $LastPush; require_code_owner_review = $CodeOwner } } }
                elseif ($_ -eq 'bare_required_status_checks') { @{ type = 'required_status_checks' } }
                elseif ($_ -eq 'required_status_checks') { @{ type = $_; parameters = @{ strict_required_status_checks_policy = $true; do_not_enforce_on_create = $false; required_status_checks = @($Checks | ForEach-Object { @{ context = $_; integration_id = 15368 } }) } } }
                elseif ($_ -eq 'code_scanning') { @{ type = $_; parameters = @{ code_scanning_tools = @(@{ tool = $ScanTool; alerts_threshold = 'errors_and_warnings'; security_alerts_threshold = 'all' }) } } }
                else { @{ type = $_ } }
            }) }
}
function New-TagRuleset([string]$Name, [string[]]$Types = @('deletion', 'update'), [string]$Include = 'refs/tags/v*', [string]$Enforcement = 'active') {
    @{ name = $Name; target = 'tag'; enforcement = $Enforcement
        conditions = @{ ref_name = @{ include = @($Include); exclude = @() } }
        rules = @($Types | ForEach-Object { @{ type = $_ } }) }
}
function New-EventPolicy([string]$Name, [string[]]$Events = @('pull_request_target', 'issue_comment'), [string[]]$Paths = @(), [string[]]$Repos = @(), [string]$Enforcement = 'active', [bool]$SummaryOnly = $false) {
    $conditions = @{}
    if ($Paths.Count) { $conditions.workflow_path = @{ include = @($Paths); exclude = @() } }
    if ($Repos.Count) { $conditions.repository_name = @{ include = @($Repos); exclude = @() } }
    @{ name = $Name; enforcement = $Enforcement; conditions = $conditions
        rules = @(@{ type = 'restrict_action_events'; parameters = @{ allowed_events = @($Events) } }); summaryOnly = $SummaryOnly }
}
# $Security sets the state the stand-in reads for a setting, by its path after the repository's (on, off, readApproves
# or fail:<code>): every one is off unless it says otherwise. $WriteFails refuses a change with a status (see the
# stand-in). Secret scanning and its push protection are read from the repository itself, as GitHub reports them, and
# so is auto-merge: $AutoMerge $null leaves it out of the answer, as GitHub does for someone who can't change it.
# $Workflows lists the files on the default branch, or fail:<code>; $Policies the repository's Actions policies
# (New-EventPolicy), or fail:<code>. $WorkflowText maps a workflow file to its text, which the contents API answers as base64.
# $Languages lists the languages CodeQL's default setup analyzes, those of NCodeGroup/Buffers unless it says otherwise:
# @() for none, and $null leaves languages out of the answer.
# $Properties is the repository's contribution-policy value, or fail:<code>; a .copier-answers.yml goes in $Workflows
# and $WorkflowText like a workflow.
# $Writers lists the logins with write access, two unless it says otherwise, or fail:<code>. $ApproverSecret is the state of
# the code-review environment's NCODE_REVIEW_APPROVER_PRIVATE_KEY: present, missing or fail:<code>.
# $RulesetRefusal makes the stand-in refuse every read of the rulesets list with HTTP 403: upgrade for the message GitHub
# Free gives a private repository, forbidden for one that asks for no upgrade. $DeleteBranch is the repository's
# delete_branch_on_merge, off unless it says otherwise. $Creation says who may create issues (issues) and pull requests
# (pulls, '' to leave it out of the answer) and gives the limit on open pull requests (cap), as a new repository has
# them unless it says otherwise: everyone, and no limit.
function New-Repo([string]$Branch = 'main', [bool]$Archived = $false, [bool]$Fork = $false, $Rulesets = @(), [string]$CodeQL = 'configured', [string]$Suite = 'default', $Languages = @('actions', 'csharp'), [bool]$SwitchFails = $false, $Pulls = @(), [hashtable]$CheckRuns = @{}, [hashtable]$WorkflowRuns = @{},
    [string]$Visibility = 'public', [string]$SecretScanning = 'disabled', [string]$PushProtection = 'disabled', [hashtable]$Security = @{}, [hashtable]$WriteFails = @{}, $AutoMerge = $false, [string[]]$Workflows = @(), [hashtable]$WorkflowText = @{}, $Policies = @(), [string]$OwnerType = '', $Writers = @('maintainer', 'collaborator'), [string]$ApproverSecret = 'missing', [string]$Properties = '', $WebSignOff = $false, [string]$RulesetReadFail = '', [AllowNull()]$HasIssues = $null, [string]$Limit = '', [string]$RulesetRefusal = '', [bool]$DeleteBranch = $false, $UpdateBranch = $false, $GateIssues = @(), [hashtable]$Creation = @{}) {
    $creationNow = @{ issues = 'ALL'; pulls = 'all'; cap = @{ enabled = $false; max_open_pull_requests = 1; include_drafts = $false } }
    foreach ($key in $Creation.Keys) { $creationNow[$key] = $Creation[$key] }
    $full = @{}
    $summaries = @()
    $id = 100
    foreach ($ruleset in $Rulesets) { $id++; $ruleset.id = $id; $full["$id"] = $ruleset; $summaries += @{ id = $id; name = $ruleset.name } }
    if ($Policies -isnot [string]) { $policyId = 200; foreach ($policy in $Policies) { $policyId++; $policy.id = $policyId } }
    $settings = @{ 'actions/permissions/workflow' = 'off'; 'actions/permissions/fork-pr-contributor-approval' = 'first_time_contributors_new_to_github'; 'vulnerability-alerts' = 'off'; 'automated-security-fixes' = 'off'; 'private-vulnerability-reporting' = 'off'; 'immutable-releases' = 'off' }
    foreach ($key in $Security.Keys) { $settings[$key] = $Security[$key] }
    $analysis = @{ secret_scanning = @{ status = $SecretScanning }; secret_scanning_push_protection = @{ status = $PushProtection } }
    $info = @{ default_branch = $Branch; archived = $Archived; fork = $Fork; private = $Visibility -ne 'public'; visibility = $Visibility; security_and_analysis = $analysis }
    if ($null -ne $AutoMerge) { $info.allow_auto_merge = $AutoMerge }
    if ($null -ne $WebSignOff) { $info.web_commit_signoff_required = $WebSignOff }
    $info.delete_branch_on_merge = $DeleteBranch
    if ($null -ne $UpdateBranch) { $info.allow_update_branch = [bool]$UpdateBranch }
    if ($creationNow.pulls) { $info.pull_request_creation_policy = $creationNow.pulls }
    if ($OwnerType) { $info.owner = @{ type = $OwnerType } }
    if ($null -ne $HasIssues) { $info.has_issues = [bool]$HasIssues }
    @{ info = $info
        rulesets = $summaries; full = $full; codeql = $CodeQL; suite = $Suite; languages = $Languages; switchFails = $SwitchFails
        pulls = @($Pulls); checkRuns = $CheckRuns; workflowRuns = $WorkflowRuns; security = $settings; writeFails = $WriteFails
        workflows = @($Workflows); workflowText = $WorkflowText; policies = if ($Policies -is [string]) { $Policies } else { @($Policies) }
        writers = if ($Writers -is [string]) { $Writers } else { @($Writers) }; approverSecret = $ApproverSecret; properties = $Properties; rulesetReadFail = $RulesetReadFail; rulesetRefusal = $RulesetRefusal; limit = $Limit; gateIssues = $GateIssues; creation = $creationNow }
}
$mfCi = "name: CI`non:`n  pull_request:`njobs:`n  build-and-test:`n    runs-on: ubuntu-latest`n  markdown:`n    name: Markdown checks`n    runs-on: ubuntu-latest`n"
$mfReview = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/dependency-review.yml')
$mfBuild = "on:`n  pull_request:`njobs:`n  build:`n    runs-on: ubuntu-latest`n"
$mfAnswers = "stack: python`ncontributions: curated`n"
# A repository for section 15: .copier-answers.yml (a Python stack with curated contributions) and the $Files, each a
# workflow path mapped to its text; $Rulesets passes to New-Repo.
function New-ManifestRepo([hashtable]$Files = @{}, $Rulesets = @()) {
    $texts = @{ '.copier-answers.yml' = $mfAnswers }
    foreach ($key in $Files.Keys) { $texts[$key] = $Files[$key] }
    New-Repo -Workflows @($texts.Keys) -WorkflowText $texts -Rulesets $Rulesets
}
# A repository whose .copier-answers.yml answers contributions with $Answer ($null for an answers file without it), its
# fork approval policy $Fork; the rest passes to New-Repo.
# $Crlf writes the file with CRLF line endings. $SignOff puts the template's .github/workflows/sign-off.yml on the default branch too;
# $SignOffRead fail:<code> refuses its read. $RulesetReadFail, $Limit and $Creation pass to New-Repo.
function New-ContributionRepo([AllowNull()][string]$Answer, [string]$Fork = 'first_time_contributors_new_to_github', [string]$Properties = '', [hashtable]$WriteFails = @{}, [string]$OwnerType = '', [switch]$Crlf, $Rulesets = @(), [switch]$SignOff, $WebSignOff = $false, [string]$SignOffRead = '', [string]$RulesetReadFail = '', [AllowNull()]$HasIssues = $null, [string]$Limit = '', [hashtable]$ExtraWorkflows = @{}, [string]$CodeQL = 'configured', [hashtable]$Creation = @{}) {
    $text = "# Written by Copier; never edit by hand.`n_commit: v0.130.0`nauthor_name: NCode Group`n$(if ($Answer) { "contributions: $Answer`n" })stack: dotnet`n"
    if ($Crlf) { $text = $text.Replace("`n", "`r`n") }
    $files = @('.copier-answers.yml') + @(if ($SignOff) { '.github/workflows/sign-off.yml' }) + @($ExtraWorkflows.Keys)
    $texts = @{ '.copier-answers.yml' = $text }
    foreach ($key in $ExtraWorkflows.Keys) { $texts[$key] = $ExtraWorkflows[$key] }
    if ($SignOff) { $texts['.github/workflows/sign-off.yml'] = if ($SignOffRead) { $SignOffRead } else { Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/sign-off.yml') } }
    New-Repo -Workflows $files -WorkflowText $texts -Security @{ 'actions/permissions/fork-pr-contributor-approval' = $Fork } -Properties $Properties -WriteFails $WriteFails -OwnerType $OwnerType -Rulesets $Rulesets -WebSignOff $WebSignOff -RulesetReadFail $RulesetReadFail -HasIssues $HasIssues -Limit $Limit -Creation $Creation -CodeQL $CodeQL -Languages $(if ($CodeQL -eq 'configured') { @('actions', 'csharp') } else { @() })
}
$allSecurityOn = @{ 'actions/permissions/workflow' = 'on'; 'vulnerability-alerts' = 'on'; 'automated-security-fixes' = 'on'; 'private-vulnerability-reporting' = 'on'; 'immutable-releases' = 'on' }
# The complete "Protect main" of section 14, with a merge queue unless -NoQueue: every part of the merge gate that a Python
# stack with curated contributions needs (the required checks are build-and-test, Markdown checks and Dependency review).
function New-GateRuleset([switch]$NoQueue) {
    New-Ruleset 'Protect main' -Types (@('deletion', 'non_fast_forward', 'pull_request', 'required_status_checks', 'code_scanning') + @(if (-not $NoQueue) { 'merge_queue' })) -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'
}
# A repository for section 14, whose gate script the baseline runs as a child process: AGENTS.md's Landing section with the
# $Merge line (none for ''), a Python stack with curated contributions, a code-review.yml that passes approve: true and the
# approver's key, the approver's secret, and both secret scanning settings on. $Rulesets is the complete one unless it says
# otherwise; $AgentsText replaces AGENTS.md's text, or is fail:<code>.
function New-GateRepo([string]$Merge = '- merge: auto', $Rulesets = @(New-GateRuleset), [string]$Visibility = 'public', [string]$RulesetRefusal = '', $AutoMerge = $false, $AgentsText = $null, [string]$ReviewText = $approverYaml, $GateIssues = @(), [hashtable]$WriteFails = @{}, [switch]$Reader) {
    $agents = if ($null -ne $AgentsText) { $AgentsText } else { "# Sample`n`n## Landing`n`n- integrate: pull-request`n$Merge`n" }
    $texts = @{ 'AGENTS.md' = $agents; '.copier-answers.yml' = "stack: python`ncontributions: curated`n"; '.github/workflows/code-review.yml' = $ReviewText; '.github/workflows/ci.yml' = $mfCi.Replace("  pull_request:`n", "  pull_request:`n  merge_group:`n"); '.github/workflows/dependency-review.yml' = $mfReview }
    if ($Reader) { $texts['.template/Test-MergeGate.ps1'] = "# Counts a merge queue in place of the up-to-date requirement (the template's ADR-0904).`n" }
    New-Repo -Workflows (@('AGENTS.md', '.copier-answers.yml', '.github/workflows/code-review.yml', '.github/workflows/ci.yml', '.github/workflows/dependency-review.yml') + @(if ($Reader) { '.template/Test-MergeGate.ps1' })) -WorkflowText $texts -Rulesets $Rulesets -Visibility $Visibility -RulesetRefusal $RulesetRefusal -AutoMerge $AutoMerge -ApproverSecret 'present' -SecretScanning 'enabled' -PushProtection 'enabled' -Security $allSecurityOn -Writers @('maintainer') -GateIssues $GateIssues -WriteFails $WriteFails
}
function New-LackingRuleset {
    $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Legacy check'
    @($set.rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks += @{ context = 'Vendor check'; integration_id = 4242 }
    $set
}
# A public merge: person repository whose gate counts a merge queue and whose "Protect main" has none and requires
# $Checks: New-GateRepo's, with one workflow more, $File, whose text is $Text.
function New-NamedCheckRepo([string[]]$Checks, [string]$File, [string]$Text) {
    $repo = New-GateRepo -Merge '' -Reader -Rulesets @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks $Checks)
    $repo.workflows += $File
    $repo.workflowText[$File] = $Text
    $repo
}
function New-Pull([int]$Number, [string]$Sha, [string]$MergedAt) { @{ number = $Number; head = @{ sha = $Sha }; merged_at = if ($MergedAt) { $MergedAt } else { $null } } }
function New-CheckRun([long]$Id, [string]$Name, [string]$Conclusion = 'success', [long]$Suite = 1, [long]$App = 15368, [string]$Slug = 'github-actions', [string]$Status = 'completed') {
    @{ id = $Id; name = $Name; status = $Status; conclusion = if ($Status -eq 'completed') { $Conclusion } else { $null }; app = @{ id = $App; slug = $Slug }; check_suite = @{ id = $Suite } }
}
# The workflow runs on a pull request's head commit: its CI (suite 1), the review bot's job (suite 2), CodeQL's default
# setup (suite 3), a push-only workflow (suite 4) and scheduled runs, as GitHub reports them. CI comes last, on the
# second page.
$prWorkflowRuns = @(
    @{ check_suite_id = 2; name = 'Code review'; event = 'pull_request_target' },
    @{ check_suite_id = 3; name = 'PR #9'; event = 'dynamic' },
    @{ check_suite_id = 4; name = 'Deploy'; event = 'push' },
    @{ check_suite_id = 5; name = 'Nightly'; event = 'schedule' },
    @{ check_suite_id = 6; name = 'Nightly'; event = 'schedule' },
    @{ check_suite_id = 1; name = 'CI'; event = 'pull_request' })
# The latest merged pull request (#9) is neither the first one listed nor the latest one closed (#10, not merged).
$autoPulls = @((New-Pull 7 'sha7' '2026-10-01T10:00:00Z'), (New-Pull 10 'sha10' ''), (New-Pull 9 'sha9' '2026-10-20T10:00:00Z'))
$autoRuns = @{
    sha7 = @((New-CheckRun 70 'old-job'))
    sha9 = @(
        (New-CheckRun 1 'build-and-test'),
        (New-CheckRun 2 'Commit attribution'),
        (New-CheckRun 3 'lint' 'skipped'),
        (New-CheckRun 4 'docs' 'neutral'),
        (New-CheckRun 5 'broken' 'failure'),
        (New-CheckRun 6 'flaky' 'failure'),
        (New-CheckRun 16 'flaky'),
        (New-CheckRun 7 'slow' -Status 'in_progress'),
        (New-CheckRun 8 'Code review' 'neutral' -Suite 50 -App 5534990 -Slug 'ncode-review'),
        (New-CheckRun 9 'review' -Suite 2),
        (New-CheckRun 10 'CodeQL' -Suite 60 -App 57789 -Slug 'github-advanced-security'),
        (New-CheckRun 11 'Analyze (csharp)' -Suite 3),
        (New-CheckRun 12 'external' -Suite 70 -App 999 -Slug 'other-ci'),
        (New-CheckRun 13 'Analyze (python)'),
        (New-CheckRun 14 'deploy' -Suite 4),
        (New-CheckRun 15 'orphan' -Suite 80))
}
$autoWorkflowRuns = @{ sha7 = $prWorkflowRuns; sha9 = $prWorkflowRuns }
$scanTypes = @('deletion', 'non_fast_forward', 'pull_request', 'code_scanning')
$looseRuleset = New-Ruleset 'Protect main' @('deletion', 'non_fast_forward', 'pull_request')
$looseRuleset.rules += @{ type = 'code_scanning'; parameters = @{ code_scanning_tools = @(@{ tool = 'CodeQL'; alerts_threshold = 'errors'; security_alerts_threshold = 'high_or_higher' }) } }
$bareRuleset = New-Ruleset 'owner rules' -Threads $false
$bareRuleset.rules[2].Remove('parameters')
$reviewWorkflows = @('.github/workflows/code-review.yml', '.github/workflows/code-review-auto-merge.yml')
$dispatchYaml = "name: Code review`n`non:`n  pull_request_target:`n    types: [opened, reopened, ready_for_review, closed]`n  issue_comment:`n    types: [created]`n  workflow_dispatch:`n`npermissions: {}`n`njobs:`n  review:`n    runs-on: ubuntu-latest`n"
$approveYaml = "on:`n  pull_request_target:`njobs:`n  review:`n    steps:`n      - uses: NCodeGroup/code-review@x`n        with:`n          approve: true`n"
$approverYaml = $approveYaml + "          approver-private-key: `${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}`n"
$codeqlYaml = "on:`n  push:`n    branches: [main]`n  pull_request:`njobs:`n  analyze:`n    steps:`n      - uses: github/codeql-action/analyze@x`n"
# NCodeGroup/brand's .github/workflows/publish.yml at 7857f431 (2026-11-16), trimmed to its trigger and the step that
# creates the release as a draft, attaches its files and only then publishes it, which the real run flagged.
$brandPublishYaml = @'
name: Publish release archive

on:
  workflow_dispatch:
    inputs:
      tag:
        description: The release tag to publish, such as v1.2.3
        required: true
        type: string

permissions: {}

jobs:
  attach:
    name: Attest and attach
    runs-on: ubuntu-latest
    environment: release
    permissions:
      contents: write
    steps:
      - name: Create the draft release, attach the archive and its attestation, and publish it
        shell: pwsh
        env:
          GH_TOKEN: ${{ github.token }}
          GH_REPO: ${{ github.repository }}
          TAG: ${{ needs.pack.outputs.tag }}
          VERSION: ${{ needs.pack.outputs.version }}
          BUNDLE: ${{ steps.attest.outputs.bundle-path }}
        run: |
          Copy-Item -LiteralPath $env:BUNDLE -Destination "$env:TAG.intoto.jsonl"
          $releases = gh release list --limit 1000 --json tagName,isDraft | ConvertFrom-Json
          if ($LASTEXITCODE) { throw "gh release list failed with exit code $LASTEXITCODE." }
          $existing = $releases | Where-Object tagName -eq $env:TAG
          if ($existing -and -not $existing.isDraft) { throw "The release $env:TAG is published, and an immutable release takes no asset: tag a new version." }
          if (-not $existing) {
            gh release create $env:TAG --draft --verify-tag --title $env:TAG --notes-file dist/release-notes.md
            if ($LASTEXITCODE) { throw "gh release create failed with exit code $LASTEXITCODE." }
          }
          gh release upload $env:TAG "dist/brand-$env:VERSION.tar.gz" "$env:TAG.intoto.jsonl" --clobber
          if ($LASTEXITCODE) { throw "gh release upload failed with exit code $LASTEXITCODE." }
          gh release edit $env:TAG --draft=false
          if ($LASTEXITCODE) { throw "gh release edit failed with exit code $LASTEXITCODE." }
'@
$uploadAfterPublish = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --draft`n          gh release edit v1.0.0 --draft=false`n          gh release upload v1.0.0 dist/app.tgz`n"
$draftOnPublished = "on:`n  release:`n    types: [published]`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --draft`n          gh release upload v1.0.0 dist/app.tgz`n          gh release edit v1.0.0 --draft=false`n"
$draftNeverPublished = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --draft`n          gh release upload v1.0.0 dist/app.tgz`n"
$publishedThenUpload = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --title v1.0.0`n          gh release upload v1.0.0 dist/app.tgz`n          gh release edit v1.0.0 --draft=false`n"
# Each creates a draft, so its upload reaches no published release: the flag on a continuation line or in its short
# form, the draft created when none is there yet, and the upload's words in a step's name.
$draftContinued = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 \`n            --draft`n          gh release upload v1.0.0 dist/app.tgz`n"
$draftShortFlag = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 -d`n          gh release upload v1.0.0 dist/app.tgz`n"
$draftCreatedIfMissing = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release view v1.0.0 || gh release create v1.0.0 --draft`n          gh release upload v1.0.0 dist/app.tgz`n"
$uploadInStepName = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - name: A draft, so never gh release upload after publishing`n        run: echo done`n"
# Flags from a variable may hold --draft, so these uploads may go to a draft too.
$draftFromArray = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create `"`$TAG`" `"`${flags[@]}`"`n          gh release upload `"`$TAG`" dist/app.tgz`n"
$draftFromVariable = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --draft=`"`$DRAFT`"`n          gh release upload v1.0.0 dist/app.tgz`n"
$draftFromWord = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create `"`$TAG`" `$FLAGS`n          gh release upload `"`$TAG`" dist/app.tgz`n"
# An upload a condition runs, to a release published with a title from a variable.
$uploadBehindIf = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create `$TAG --title `$TITLE`n          if ! gh release upload `$TAG dist/app.tgz; then exit 1; fi`n"
# An open repository's limit on open pull requests, as the baseline sets it, for one that needs no change there.
$cappedAtTwo = @{ cap = @{ enabled = $true; max_open_pull_requests = 2; include_drafts = $true } }
$repos = @{
    # Open by its property, so its fork approval policy and interaction limit are ADR-0039's and left alone, with
    # web sign-off already on (ADR-0053); a repository without a policy is closed, as cpNoFile shows.
    fresh = New-Repo -Creation $cappedAtTwo -Properties 'open' -WebSignOff $true
    freshApprover = New-Repo -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    freshNotApprover = New-Repo -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml.Replace('approve: true', 'approve: false') }
    extendedAlready = New-Repo -Suite 'extended'
    suiteUnreported = New-Repo -Suite ''
    switchRefused = New-Repo -SwitchFails $true
    # A setup that isn't configured lists no language, as where CodeQL runs through the repository's own workflow.
    noCodeQL = New-Repo -CodeQL 'not-configured' -Languages @()
    setupNotFound = New-Repo -CodeQL '404'
    setupFailed = New-Repo -CodeQL 'fail:403'
    setupNoResponse = New-Repo -CodeQL 'fail:none'
    setupUnreadable = New-Repo -CodeQL 'raw:<html>Bad Gateway</html>'
    oursCodeQL404 = New-Repo -CodeQL '404' -Rulesets @((New-Ruleset 'Protect main' @('deletion', 'non_fast_forward', 'pull_request', 'code_scanning')))
    oursWithoutCodeQL = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' @('deletion', 'non_fast_forward', 'pull_request', 'code_scanning')))
    oursScanDefault = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanExtended = New-Repo -Suite 'extended' -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanUnreported = New-Repo -Suite '' -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanUnreadable = New-Repo -CodeQL 'fail:403' -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanNoResponse = New-Repo -CodeQL 'fail:none' -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanNotJson = New-Repo -CodeQL 'raw:<html>Bad Gateway</html>' -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    oursScanLoose = New-Repo -Rulesets @($looseRuleset)
    # CodeQL's default setup configured with a language, and with none: NCodeGroup/docs and NCodeGroup/brand gave
    # noLanguage's answer, word for word, on 2026-11-16, while their code-scanning rule blocked every pull request.
    oneLanguage = New-Repo -Languages @('actions')
    noLanguage = New-Repo -CodeQL 'raw:{"state":"configured","languages":[],"query_suite":"extended","threat_model":"remote","updated_at":null,"schedule":null,"runner_type":"standard","runner_label":""}'
    noLanguageListed = New-Repo -Languages $null
    noLanguageSwitch = New-Repo -Languages @()
    # A setup with no language in a repository that has some CodeQL supports: it lists them after the change, never
    # lists them, GitHub refuses the change, or the repository's languages or workflows can't be read; and one CodeQL
    # supports none of.
    setLanguages = (New-Repo -Languages @() -Workflows @('.github/workflows/ci.yml')) + @{ repoLanguages = @('C#', 'TypeScript', 'JavaScript', 'HTML'); languagesAfter = @('actions', 'csharp', 'javascript-typescript') }
    setLanguagesNever = (New-Repo -Languages @()) + @{ repoLanguages = @('Python') }
    setLanguagesRefused = (New-Repo -Languages @() -WriteFails @{ 'code-scanning/default-setup' = 403 }) + @{ repoLanguages = @('Go') }
    setLanguagesUnreadable = (New-Repo -Languages @()) + @{ repoLanguages = 'fail:500' }
    setLanguagesNoWorkflows = (New-Repo -Languages @() -Workflows @('fail:500')) + @{ repoLanguages = @('Go') }
    setLanguagesList = (New-Repo -Languages @()) + @{ repoLanguages = 'list' }
    setLanguagesOther = (New-Repo -Languages @()) + @{ repoLanguages = @('HTML', 'Rust') }
    oursSetLanguages = (New-Repo -Languages @() -Rulesets @((New-Ruleset 'Protect main' $scanTypes))) + @{ repoLanguages = @('Ruby'); languagesAfter = @('ruby') }
    oursScanNoLanguage = New-Repo -Languages @() -Rulesets @((New-Ruleset 'Protect main' $scanTypes))
    ownedThenOursScanNoLanguage = New-Repo -Languages @() -Rulesets @((New-Ruleset 'owner rules'), (New-Ruleset 'Protect main' $scanTypes))
    # A kept rule that requires another tool's results alone, on a setup with no language: it waits for none of
    # CodeQL's.
    oursScanOtherToolNoLanguage = New-Repo -Languages @() -Rulesets @((New-Ruleset 'Protect main' $scanTypes -ScanTool 'Semgrep'))
    # A Protect main with a code-scanning rule beside a ruleset of the owner's, on a setup that runs the default suite,
    # and on one it can't read.
    ownedThenOursScanDefault = New-Repo -Rulesets @((New-Ruleset 'owner rules'), (New-Ruleset 'Protect main' $scanTypes))
    ownedThenOursScanUnreadable = New-Repo -CodeQL 'fail:403' -Rulesets @((New-Ruleset 'owner rules'), (New-Ruleset 'Protect main' $scanTypes))
    legacy = New-Repo -Branch master
    owned = New-Repo -Rulesets @((New-Ruleset 'main'))
    ours = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main'))
    # A Protect main without a code-scanning rule, with CodeQL's default setup configured: a rewrite adds the rule (section 5's update check).
    oursUpdate = New-Repo -Rulesets @((New-Ruleset 'Protect main'))
    oursCodeOwner = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -CodeOwner $true))
    oursBlocked = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $true))
    ownedBlocked = New-Repo -Rulesets @((New-Ruleset 'owner rules' -LastPush $true))
    ownedBlockedRefused = New-Repo -Rulesets @((New-Ruleset 'owner rules' -LastPush $true)) -WriteFails @{ 'rulesets/101' = 403 }
    ownedBlockedApprover = New-Repo -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml } -Rulesets @((New-Ruleset 'owner rules' -LastPush $true))
    oursBlockedLoose = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -Threads $false -Stale $false -LastPush $true))
    oursBlockedRefused = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $true)) -WriteFails @{ 'rulesets/101' = 403 }
    ownedThenOursBlocked = New-Repo -Rulesets @((New-Ruleset 'owner rules' -LastPush $true), (New-Ruleset 'Protect main' -LastPush $true))
    oursApproved = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $true -Approvals 2))
    oursApprovedOff = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $false -Approvals 2))
    oursOneApproval = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $true -Approvals 1))
    oursOneApprovalOff = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -LastPush $false -Approvals 1))
    ownedLoose = New-Repo -Rulesets @((New-Ruleset 'main' -Threads $false))
    oursLoose = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -Threads $false))
    oursStaleLoose = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main' -Threads $true -Stale $false))
    ownedStaleLoose = New-Repo -Rulesets @((New-Ruleset 'owner rules' -Threads $true -Stale $false))
    ownedThenOursStaleLoose = New-Repo -Rulesets @((New-Ruleset 'owner rules' -Threads $true -Stale $false), (New-Ruleset 'Protect main' -Threads $true -Stale $false))
    oursApprover = New-Repo -CodeQL 'not-configured' -Languages @() -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml } -Rulesets @((New-Ruleset 'Protect main'))
    oursBlockedApprover = New-Repo -CodeQL 'not-configured' -Languages @() -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml } -Rulesets @((New-Ruleset 'Protect main' -LastPush $true))
    ownedApprover = New-Repo -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml } -Rulesets @((New-Ruleset 'owner rules'))
    # One person with write access (ADR-0034): GitHub counts no approval from the author or from NCode Review.
    soleApprover = New-Repo -Writers @('maintainer') -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    soleOursApproved = New-Repo -CodeQL 'not-configured' -Languages @() -Writers @('maintainer') -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml } -Rulesets @((New-Ruleset 'Protect main' -LastPush $true -Approvals 1))
    soleOursTwo = New-Repo -CodeQL 'not-configured' -Languages @() -Writers @('maintainer') -Rulesets @((New-Ruleset 'Protect main' -Approvals 2))
    soleOursRefused = New-Repo -CodeQL 'not-configured' -Languages @() -Writers @('maintainer') -Rulesets @((New-Ruleset 'Protect main' -LastPush $true -Approvals 1)) -WriteFails @{ 'rulesets/101' = 403 }
    soleOwned = New-Repo -Writers @('maintainer') -Rulesets @((New-Ruleset 'owner rules' -Approvals 1))
    soleOwnedRefused = New-Repo -Writers @('maintainer') -Rulesets @((New-Ruleset 'owner rules' -Approvals 1)) -WriteFails @{ 'rulesets/101' = 403 }
    writersUnreadable = New-Repo -Writers 'fail:403' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    writersUnreadableOurs = New-Repo -CodeQL 'not-configured' -Languages @() -Writers 'fail:403' -Rulesets @((New-Ruleset 'Protect main' -LastPush $true -Approvals 1))
    solePrivate = New-Repo -Writers @('maintainer') -Visibility 'private'
    # Open Scorecard alerts of a public repository with one writer: two one person can't clear and one the project can,
    # alerts that can't be read, and one whose dismissal GitHub refuses.
    soleAlerts = (New-Repo -Writers @('maintainer')) + @{ scorecardAlerts = @('3:Branch-Protection', '5:Pinned-Dependencies', '8:Contributors') }
    soleAlertsUnreadable = (New-Repo -Writers @('maintainer')) + @{ scorecardAlerts = 'fail:403' }
    soleAlertsRefused = (New-Repo -Writers @('maintainer') -WriteFails @{ 'code-scanning/alerts/3' = 403 }) + @{ scorecardAlerts = @('3:Branch-Protection') }
    twoOwnedApproval = New-Repo -Rulesets @((New-Ruleset 'owner rules' -Approvals 1))
    twoOwnedLastPush = New-Repo -Rulesets @((New-Ruleset 'owner rules' -Approvals 1 -LastPush $true))
    unreadableOwned = New-Repo -Writers 'fail:403' -Rulesets @((New-Ruleset 'owner rules' -Approvals 1 -LastPush $true))
    # NCode Review's approver app is set up (ADR-0036): one writer, the input, and the secret, missing or unreadable.
    approverWritersUnreadable = New-Repo -Writers 'fail:403' -ApproverSecret 'present' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approverYaml }
    approverSole = New-Repo -Writers @('maintainer') -ApproverSecret 'present' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approverYaml }
    approverSoleOurs = New-Repo -Writers @('maintainer') -ApproverSecret 'present' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approverYaml } -Rulesets @((New-Ruleset 'Protect main'))
    approverNoSecret = New-Repo -Writers @('maintainer') -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approverYaml }
    approverSecretFails = New-Repo -Writers @('maintainer') -ApproverSecret 'fail:500' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approverYaml }
    writersNone = New-Repo -Writers @() -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    soleWithBot = New-Repo -Writers @('maintainer', 'bot:release-app') -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    writersNotJson = New-Repo -Writers 'notjson' -Workflows @('.github/workflows/code-review.yml') -WorkflowText @{ '.github/workflows/code-review.yml' = $approveYaml }
    looseRefused = New-Repo -Rulesets @((New-Ruleset 'main' -Threads $false)) -WriteFails @{ 'rulesets/101' = 403 }
    ownedBare = New-Repo -Rulesets @($bareRuleset)
    twoOwnedLoose = New-Repo -Rulesets @((New-Ruleset 'owner rules' -Threads $false), (New-Ruleset 'team rules' -Threads $false))
    ownedThenOursLoose = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'owner rules' -Threads $false), (New-Ruleset 'Protect main' -Threads $false))
    tags = New-Repo -Rulesets @((@{ name = 'release-tags'; target = 'tag'; enforcement = 'active'; conditions = @{ ref_name = @{ include = @('refs/tags/v*'); exclude = @() } }; rules = @(@{ type = 'deletion' }) }))
    noPullRequest = New-Repo -Rulesets @((New-Ruleset 'no force push' @('non_fast_forward')))
    old = New-Repo -Archived $true
    forked = New-Repo -Fork $true
    autoChecks = New-Repo -Pulls $autoPulls -CheckRuns $autoRuns -WorkflowRuns $autoWorkflowRuns
    oursAuto = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main')) -Pulls $autoPulls -CheckRuns $autoRuns -WorkflowRuns $autoWorkflowRuns
    noMergedPull = New-Repo -Pulls @((New-Pull 4 'sha4' ''))
    nothingPassed = New-Repo -Pulls @((New-Pull 5 'sha5' '2026-10-02T10:00:00Z')) -CheckRuns @{ sha5 = @((New-CheckRun 1 'lint' 'skipped'), (New-CheckRun 2 'Code review' 'neutral' -Suite 50 -App 5534990 -Slug 'ncode-review'), (New-CheckRun 3 'CodeQL' -Suite 60 -App 57789 -Slug 'github-advanced-security')) } -WorkflowRuns @{ sha5 = $prWorkflowRuns }
    noCheckRuns = New-Repo -Pulls @((New-Pull 8 'sha8' '2026-10-05T10:00:00Z')) -CheckRuns @{ sha8 = @() } -WorkflowRuns @{ sha8 = @() }
    # Job names the printed command has to quote, or can't name at all.
    oddNames = New-Repo -Pulls @((New-Pull 6 'sha6' '2026-10-03T10:00:00Z')) -CheckRuns @{ sha6 = @((New-CheckRun 1 "it's fine"), (New-CheckRun 2 'a, b'), (New-CheckRun 3 'plain')) } -WorkflowRuns @{ sha6 = $prWorkflowRuns }
    # A curly apostrophe, which PowerShell also reads as a single quote.
    curlyName = New-Repo -Pulls @((New-Pull 6 'sha6' '2026-10-03T10:00:00Z')) -CheckRuns @{ sha6 = @((New-CheckRun 1 "it$([char]0x2019)s curly"), (New-CheckRun 2 'plain')) } -WorkflowRuns @{ sha6 = $prWorkflowRuns }
    # A second repository with checks of its own, for -All -RequireChecks auto.
    autoOther = New-Repo -Pulls @((New-Pull 3 'sha3' '2026-10-04T10:00:00Z')) -CheckRuns @{ sha3 = @((New-CheckRun 1 'other-build')) } -WorkflowRuns @{ sha3 = $prWorkflowRuns }
    # Seven closed pull requests, five to a page: the latest merged one (#30) is on the second page.
    # Release tags: a ruleset of this name, turned off, is still left alone; so is another active one on v* tags, or on
    # every tag, that refuses both deletion and update.
    tagsOurs = New-Repo -Rulesets @((New-TagRuleset 'Protect release tags' -Enforcement 'disabled'))
    tagsOwned = New-Repo -Rulesets @((New-TagRuleset 'release-tags'))
    tagsAll = New-Repo -Rulesets @((New-TagRuleset 'every tag' -Include '~ALL'))
    tagsInactive = New-Repo -Rulesets @((New-TagRuleset 'release-tags' -Enforcement 'evaluate'))
    # Security settings: every one on already; a private repository, where private vulnerability reporting can't be
    # read; settings the API refuses to change; a workflow token setting it won't read; and some on, some off. complete
    # and partial are open by their property, with web sign-off on, so only the settings these tests name change.
    complete = New-Repo -Creation $cappedAtTwo -CodeQL 'not-configured' -Languages @() -Properties 'open' -WebSignOff $true -Rulesets @((New-Ruleset 'Protect main'), (New-TagRuleset 'Protect release tags')) -SecretScanning 'enabled' -PushProtection 'enabled' -Security $allSecurityOn -AutoMerge $true
    private = New-Repo -Visibility 'private' -Security @{ 'private-vulnerability-reporting' = 'fail:422' }
    refused = New-Repo -WriteFails @{ 'actions/permissions/workflow' = 409; 'secret_scanning_push_protection' = 422; 'automated-security-fixes' = 422; 'allow_auto_merge' = 403 }
    workflowUnreadable = New-Repo -Security @{ 'actions/permissions/workflow' = 'fail:403' }
    baselineRaiser = New-Repo -Workflows @('.github/workflows/raise-baseline.yml')
    baselineRaiserSet = New-Repo -Workflows @('.github/workflows/raise-baseline.yml') -Security @{ 'actions/permissions/workflow' = 'on' }
    provenance = New-Repo -Workflows @('.github/workflows/release-provenance.yml')
    # Workflows that run on a release event or upload release assets, one that only has a job named release, and one the
    # contents API sends without text.
    releaseAssets = New-Repo -Workflows @('.github/workflows/ci.yml', '.github/workflows/publish.yml') -WorkflowText @{
        '.github/workflows/ci.yml' = "on:`n  push:`n"
        '.github/workflows/publish.yml' = "on:`n  release:`n    types: [published]`n  workflow_dispatch:`n" }
    releaseUpload = New-Repo -Workflows @('.github/workflows/attach.yml') -WorkflowText @{
        '.github/workflows/attach.yml' = "on: workflow_dispatch`njobs:`n  a:`n    steps:`n      - run: gh release upload v1.0.0 dist/app.tgz`n" }
    releaseJobOnly = New-Repo -Workflows @('.github/workflows/tag-release.yml') -WorkflowText @{
        '.github/workflows/tag-release.yml' = (Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/tag-release.yml.jinja')) }
    releaseUnreadable = New-Repo -Workflows @('.github/workflows/big.yml') -WorkflowText @{ '.github/workflows/big.yml' = $null }
    # Immutable releases already on, beside a workflow on a release event, beside one the contents API sends without text, and where .github/workflows can't be listed.
    releaseUploadEnforced = New-Repo -Security @{ 'immutable-releases' = 'enforced' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $uploadAfterPublish }
    releaseUploadRefused = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $uploadAfterPublish } -WriteFails @{ 'immutable-releases' = 409 }
    releaseActionImmutable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = "on:`n  push:`n    tags: ['v*']`njobs:`n  a:`n    runs-on: x`n    steps:`n      - uses: softprops/action-gh-release@v2`n" }
    releaseActionOnRelease = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = "on:`r`n  release:`r`n    types: [published]`r`njobs:`r`n  a:`r`n    runs-on: x`r`n    steps:`r`n      - uses: softprops/action-gh-release@v2`r`n" }
    releaseAssetsImmutable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/publish.yml') -WorkflowText @{ '.github/workflows/publish.yml' = "on:`n  release:`n    types: [published]`n" }
    immutableUnreadable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/big.yml') -WorkflowText @{ '.github/workflows/big.yml' = $null }
    immutableListUnreadable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('fail:500')
    partial = New-Repo -Creation $cappedAtTwo -Properties 'open' -WebSignOff $true -SecretScanning 'enabled' -Security @{ 'actions/permissions/workflow' = 'readApproves'; 'vulnerability-alerts' = 'on'; 'private-vulnerability-reporting' = 'on' } -AutoMerge $true
    # Auto-merge: an answer that leaves allow_auto_merge out, as GitHub's does for someone who can't change it.
    autoMergeUnread = New-Repo -AutoMerge $null
    autoPaged = New-Repo -Pulls @((New-Pull 21 'sha21' '2026-10-01T10:00:00Z'), (New-Pull 22 'sha22' '2026-10-02T10:00:00Z'), (New-Pull 23 'sha23' ''), (New-Pull 24 'sha24' '2026-10-03T10:00:00Z'), (New-Pull 25 'sha25' '2026-10-04T10:00:00Z'), (New-Pull 26 'sha26' ''), (New-Pull 30 'sha30' '2026-10-25T10:00:00Z')) -CheckRuns @{ sha25 = @((New-CheckRun 1 'first-page-job')); sha30 = @((New-CheckRun 1 'paged-build')) } -WorkflowRuns @{ sha25 = $prWorkflowRuns; sha30 = $prWorkflowRuns }
    # The code-review workflows and Actions event policies.
    reviewed = New-Repo -Workflows $reviewWorkflows
    autoMergeOnly = New-Repo -Workflows @('.github/workflows/code-review-auto-merge.yml')
    reviewedPrivate = New-Repo -Visibility 'private' -Workflows $reviewWorkflows
    reviewedAllowed = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'review workflows' -Paths @('.github/workflows/*')))
    reviewedAllowedAll = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'every workflow' -SummaryOnly $true))
    reviewedOurs = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'Allow pull_request_target for code review' -Enforcement 'disabled'))
    reviewedOursActive = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'Allow pull_request_target for code review' -Paths $reviewWorkflows))
    reviewedOursEvaluate = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'Allow pull_request_target for code review' -Paths @('.github/workflows/code-review.yml') -Events @('pull_request_target', 'push') -Enforcement 'evaluate'))
    reviewedOursRefused = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'Allow pull_request_target for code review' -Enforcement 'disabled')) -WriteFails @{ 'actions/policies/201' = 403 }
    reviewedDispatch = New-Repo -Workflows $reviewWorkflows -WorkflowText @{ '.github/workflows/code-review.yml' = $dispatchYaml }
    reviewedOursDispatch = New-Repo -Workflows $reviewWorkflows -WorkflowText @{ '.github/workflows/code-review.yml' = $dispatchYaml } -Policies @((New-EventPolicy 'Allow pull_request_target for code review' -Paths $reviewWorkflows))
    reviewedTemplate = New-Repo -Workflows $reviewWorkflows -WorkflowText @{ '.github/workflows/code-review.yml' = (Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/code-review.yml')); '.github/workflows/code-review-auto-merge.yml' = (Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/code-review-auto-merge.yml')) }
    reviewedNoContent = New-Repo -Workflows $reviewWorkflows -WorkflowText @{ '.github/workflows/code-review.yml' = $null }
    reviewedNarrow = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'one file' -Paths @('.github/workflows/code-review.yml')))
    reviewedInactive = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'review workflows' -Paths @('.github/workflows/*') -Enforcement 'evaluate'))
    reviewedOtherEvents = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'push only' -Events @('push')))
    reviewedPullOnly = New-Repo -Workflows $reviewWorkflows -Policies @((New-EventPolicy 'pull only' -Paths @('.github/workflows/*') -Events @('pull_request_target')))
    reviewedPartial = New-Repo -Workflows $reviewWorkflows -WorkflowText @{ '.github/workflows/code-review.yml' = $dispatchYaml } -Policies @((New-EventPolicy 'review workflows' -Paths @('.github/workflows/*')))
    reviewedUnreadable = New-Repo -Workflows $reviewWorkflows -Policies 'fail:403'
    reviewedRefused = New-Repo -Workflows $reviewWorkflows -WriteFails @{ 'actions/policies' = 403 }
    workflowsUnreadable = New-Repo -Workflows @('fail:500')
    # Fork pull request workflow approval: the policy to raise, the stricter one, one this script doesn't know, answers it
    # can't read, and a refused change. Each is open by its property, since ADR-0039's policy is an open repository's.
    forkDrift = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'first_time_contributors' }
    forkStrict = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'all_external_contributors' }
    forkUnknown = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'brand_new_policy' }
    forkUnreadable = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'fail:403' }
    forkNotJson = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'notjson' }
    forkNoPolicy = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'none' }
    forkRefused = New-Repo -Properties 'open' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'first_time_contributors' } -WriteFails @{ 'actions/permissions/fork-pr-contributor-approval' = 403 }
    orgOwned = New-Repo -OwnerType 'Organization'
    userOwned = New-Repo -OwnerType 'User'
    # A workflow that runs CodeQL on pull requests (ADR-0044), beside a ruleset of ours, one of the owner's, and the setup's states.
    codeqlOurs = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes)) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    codeqlOursRefused = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes)) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -WriteFails @{ 'code-scanning/default-setup' = 422 }
    codeqlOursOff = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes)) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -CodeQL 'not-configured' -Languages @()
    codeqlOwned = New-Repo -Rulesets @((New-Ruleset 'owner rules')) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    # No ruleset yet, so the baseline writes one: the rule comes from the workflow, whatever the default setup says.
    codeqlFresh = New-Repo -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    codeqlFreshNoLanguage = New-Repo -Languages @() -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    codeqlFreshOff = New-Repo -CodeQL 'not-configured' -Languages @() -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    codeqlFreshRefused = New-Repo -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -WriteFails @{ 'code-scanning/default-setup' = 422 }
    codeqlPushOnly = New-Repo -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml.Replace("  pull_request:`n", '') }
    # A workflow whose analyze steps never upload, and one with a second analyze step that does (ADR-0951).
    codeqlNoUpload = New-Repo -Workflows @('.github/workflows/check.yml') -WorkflowText @{ '.github/workflows/check.yml' = $codeqlYaml + "        with:`n          upload: never`n" }
    codeqlOneUpload = New-Repo -Workflows @('.github/workflows/check.yml') -WorkflowText @{ '.github/workflows/check.yml' = $codeqlYaml + "        with:`n          upload: never`n      - uses: github/codeql-action/analyze@x`n" }
    codeqlAuto = New-Repo -Pulls @((New-Pull 3 'sha3' '2026-10-20T10:00:00Z')) -CheckRuns @{ sha3 = @((New-CheckRun 1 'build-and-test'), (New-CheckRun 2 'CodeQL languages')) } -WorkflowRuns @{ sha3 = @(@{ check_suite_id = 1; name = 'CI'; event = 'pull_request' }) }
    # Workflows that can't be listed, so the default setup decides the rule, and a ruleset of ours with the rule, rewritten.
    codeqlUnreadable = New-Repo -Workflows @('fail:500')
    codeqlOursChecks = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes)) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
    # A default setup that can't be read (HTTP 403), beside a ruleset of ours that is left alone and with no ruleset.
    codeqlOursUnreadable = New-Repo -Rulesets @((New-Ruleset 'Protect main' $scanTypes)) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -CodeQL 'fail:403'
    codeqlFreshUnreadable = New-Repo -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -CodeQL 'fail:403'
    # The contribution policy (ADR-0052): an answer in .copier-answers.yml, or the property without one.
    cpMaintainers = New-ContributionRepo 'maintainers'
    cpMaintainersSet = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors'
    cpCurated = New-ContributionRepo "'curated'  # quoted, with a comment"
    cpOpen = New-ContributionRepo 'open'
    cpOpenDrift = New-ContributionRepo 'open' -Properties 'maintainers' -Fork 'first_time_contributors'
    cpNoAnswer = New-ContributionRepo $null
    cpUnknown = New-ContributionRepo 'everyone'
    cpNoFile = New-Repo
    cpFromProperty = New-Repo -Properties 'maintainers'
    cpPropertyUnknown = New-Repo -Properties 'sometimes'
    cpPropertyUnreadable = New-ContributionRepo 'maintainers' -Properties 'fail:403'
    cpLimitRefused = New-ContributionRepo 'maintainers' -WriteFails @{ 'interaction-limits' = 409 }
    cpForkUnknown = New-ContributionRepo 'curated' -Fork 'brand_new_policy'
    cpUserOwned = New-ContributionRepo 'curated' -OwnerType 'User'
    cpUnreadLoose = New-Repo -Properties 'fail:403' -Security @{ 'actions/permissions/fork-pr-contributor-approval' = 'first_time_contributors' }
    cpNoAnswerProperty = New-ContributionRepo $null -Properties 'maintainers'
    # An answers file without the answer is closed even where the property says open: the answer is the source of truth.
    cpNoAnswerOpenProperty = New-ContributionRepo $null -Properties 'open'
    cpUserNoFile = New-Repo -OwnerType 'User'
    # A maintainers repository's interaction limit as -WhatIf reads it: in place, another limit, the organization's,
    # an answer that is not JSON, and one it can't read.
    cpMaintainersLimited = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors' -Limit 'collaborators_only'
    cpLimitOther = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors' -Limit 'existing_users'
    cpLimitOrg = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors' -Limit 'organization'
    cpLimitNotJson = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors' -Limit 'notjson'
    cpLimitUnread = New-ContributionRepo 'maintainers' -Properties 'maintainers' -Fork 'all_external_contributors' -Limit 'fail:403'
    # A curated or open repository's interaction limit, which the baseline never lifts (the template's ADR-0052): its own
    # collaborators_only limit, with and without an expiry, the organization's, another limit, one it can't read and an
    # answer that isn't JSON.
    cpCuratedLimited = New-ContributionRepo 'curated' -Limit 'ends:4320'
    cpOpenLimited = New-ContributionRepo 'open' -Limit 'ends:745'
    cpCuratedLimitedShort = New-ContributionRepo 'curated' -Limit 'ends:743'
    cpOpenLimitedShort = New-ContributionRepo 'open' -Limit 'ends:24'
    cpCuratedLimitRefused = New-ContributionRepo 'curated' -Limit 'ends:4320' -WriteFails @{ 'interaction-limits' = 403 }
    cpCuratedOrgLimit = New-ContributionRepo 'curated' -Limit 'organization'
    cpCuratedOtherLimit = New-ContributionRepo 'curated' -Limit 'existing_users'
    cpCuratedLimitUnread = New-ContributionRepo 'curated' -Limit 'fail:403'
    cpCuratedLimitNotJson = New-ContributionRepo 'curated' -Limit 'notjson'
    cpCuratedNoExpiry = New-ContributionRepo 'curated' -Limit 'noexpiry'
    cpMiscased = New-ContributionRepo 'Maintainers'
    cpCrlf = New-ContributionRepo 'maintainers' -Crlf
    cpMaintainersNoIssues = New-ContributionRepo 'maintainers' -HasIssues $false
    ccMaintainersSet = New-ContributionRepo 'maintainers' -Creation @{ issues = 'COLLABORATORS_ONLY'; pulls = 'collaborators_only' }
    ccCuratedClosed = New-ContributionRepo 'curated' -Creation @{ issues = 'COLLABORATORS_ONLY' }
    ccOpenClosed = New-ContributionRepo 'open' -Creation @{ issues = 'COLLABORATORS_ONLY'; pulls = 'collaborators_only' }
    ccOpenSet = New-ContributionRepo 'open' -Creation $cappedAtTwo
    ccOpenStricter = New-ContributionRepo 'open' -Creation @{ cap = @{ enabled = $true; max_open_pull_requests = 1; include_drafts = $true } }
    ccOpenLooser = New-ContributionRepo 'open' -Creation @{ cap = @{ enabled = $true; max_open_pull_requests = 3; include_drafts = $true } }
    ccOpenNoDrafts = New-ContributionRepo 'open' -Creation @{ cap = @{ enabled = $true; max_open_pull_requests = 1; include_drafts = $false } }
    ccOpenUnread = New-ContributionRepo 'open' -Creation @{ issues = 'fail:502'; pulls = ''; cap = 'fail:403' }
    ccOpenOddAnswers = New-ContributionRepo 'open' -Creation @{ issues = 'missing'; cap = 'notjson' }
    ccOpenEmptyCap = New-ContributionRepo 'open' -Creation @{ issues = 'error'; cap = 'empty' }
    ccOpenRefused = New-ContributionRepo 'open' -Creation @{ issues = 'COLLABORATORS_ONLY'; pulls = 'collaborators_only' } -WriteFails @{ issueCreationPolicy = 'error'; pull_request_creation_policy = 422; 'interaction-limits/pulls/creation-cap' = 403 }
    ccMaintainersRefused = New-ContributionRepo 'maintainers' -WriteFails @{ issueCreationPolicy = 502 }
    ccMaintainersStuck = New-ContributionRepo 'maintainers' -WriteFails @{ issueCreationPolicy = 'stuck' }
    cpAnswersFailed = New-Repo -Workflows @('fail:500')
    cpAnswersNoText = New-Repo -Workflows @('.copier-answers.yml') -WorkflowText @{ '.copier-answers.yml' = $null }
    cpPropertyFailed = New-Repo -Properties 'fail:403'
    cpForkNotJson = New-ContributionRepo 'curated' -Fork 'notjson'
    cpForkNoPolicy = New-ContributionRepo 'curated' -Fork 'none'
    # An open repository's sign-off (ADR-0053).
    soReady = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -ExtraWorkflows @{ '.github/workflows/build.yml' = $mfBuild } -Rulesets @((New-Ruleset 'Protect main' -Types 'deletion', 'non_fast_forward', 'pull_request', 'required_status_checks' -Checks 'build'))
    soNoChecks = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -Rulesets @((New-Ruleset 'Protect main'))
    soDone = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -WebSignOff $true -ExtraWorkflows @{ '.github/workflows/build.yml' = $mfBuild } -Rulesets @((New-Ruleset 'Protect main' -Types 'deletion', 'non_fast_forward', 'pull_request', 'required_status_checks' -Checks 'build', 'Check sign-off'))
    soNoWorkflow = New-ContributionRepo 'open' -CodeQL 'not-configured' -Rulesets @((New-Ruleset 'Protect main'))
    soOtherRuleset = New-ContributionRepo 'open' -SignOff -Rulesets @((New-Ruleset 'main'))
    soRefused = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -Rulesets @((New-Ruleset 'Protect main')) -WriteFails @{ web_commit_signoff_required = 422; 'rulesets/101' = 403 }
    soUnread = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -WebSignOff $null -Rulesets @((New-Ruleset 'Protect main'))
    soWorkflowUnread = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -SignOffRead 'fail:500' -Rulesets @((New-Ruleset 'Protect main'))
    soRulesetsUnread = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -RulesetReadFail 'list:500' -Rulesets @((New-Ruleset 'Protect main'))
    soRulesetUnread = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -RulesetReadFail 'detail:403' -Rulesets @((New-Ruleset 'Protect main'))
    soBareChecks = New-ContributionRepo 'open' -CodeQL 'not-configured' -SignOff -Rulesets @((New-Ruleset 'Protect main' -Types 'deletion', 'non_fast_forward', 'pull_request', 'bare_required_status_checks'))
    soCurated = New-ContributionRepo 'curated' -CodeQL 'not-configured' -SignOff -Rulesets @((New-Ruleset 'Protect main'))
    soMaintainers = New-ContributionRepo 'maintainers' -CodeQL 'not-configured' -SignOff -Rulesets @((New-Ruleset 'Protect main'))
    # Section 12: the answers of the real run of 2026-11-28.
    rrEmptyProperties = New-Repo -Properties 'empty'
    rrNotJsonProperties = New-Repo -Properties 'notjson'
    rrNoRulesets = New-ContributionRepo 'open' -SignOff
    rrRulesetsNotJson = New-ContributionRepo 'open' -SignOff -RulesetReadFail 'list:notjson' -Rulesets @((New-Ruleset 'Protect main'))
    # Section 13: a private repository on GitHub Free, where GitHub refuses rulesets (#618).
    pfFree = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade'
    pfFreeHook = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -Workflows @('AGENTS.md') -WorkflowText @{ 'AGENTS.md' = "# Planning`n`n## Landing`n`n- integrate: pull-request`n- protect: hook`n`n## Conventions`n" }
    pfFreeHookCrlf = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -Workflows @('AGENTS.md') -WorkflowText @{ 'AGENTS.md' = "# Planning`r`n`r`n## Landing`r`n`r`n- integrate: pull-request`r`n- protect: hook`r`n`r`n## Conventions`r`n" }
    pfFreeAgentsRefused = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -Workflows @('AGENTS.md') -WorkflowText @{ 'AGENTS.md' = 'fail:403' }
    pfFreeAgentsNoText = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -Workflows @('AGENTS.md') -WorkflowText @{ 'AGENTS.md' = $null }
    pfTransient = New-Repo -Visibility 'private' -RulesetRefusal 'transient'
    pfFreeNone = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -Workflows @('AGENTS.md') -WorkflowText @{ 'AGENTS.md' = "# Planning`n`n## Landing`n`n- protect: none`n`n## Conventions`n`n- protect: hook`n" }
    suggestsUpdate = New-Repo -UpdateBranch $true
    updateBranchUnread = New-Repo -UpdateBranch $null
    pfFreeDeleteOn = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -DeleteBranch $true
    pfFreeAutoOn = New-Repo -Visibility 'private' -RulesetRefusal 'upgrade' -AutoMerge $true
    pfForbidden = New-Repo -Visibility 'private' -RulesetRefusal 'forbidden'
    # Section 14: the merge gate under merge: auto and merge: person (the template's ADR-0064).
    mgComplete = New-GateRepo
    mgNoQueue = New-GateRepo -Rulesets @(New-GateRuleset -NoQueue)
    mgNew = New-GateRepo -Rulesets @()
    mgPerson = New-GateRepo -Merge '' -Rulesets @(New-GateRuleset -NoQueue)
    mgPersonQueue = New-GateRepo -Merge ''
    mgQuoted = New-GateRepo -Merge '- merge: auto"'
    mgFree = New-GateRepo -Visibility 'private' -RulesetRefusal 'upgrade'
    mgAgentsFail = New-GateRepo -AgentsText 'fail:500'
    mgOwner = New-GateRepo -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review')
    mgIncompleteOn = New-GateRepo -Rulesets @(New-GateRuleset -NoQueue) -AutoMerge $true
    mgEmptyKey = New-GateRepo -ReviewText ($approveYaml + "          approver-private-key:`n          model: sonnet`n")
    mgApproveNextLine = New-GateRepo -ReviewText $approverYaml.Replace('approve: true', "approve:`n            true")
    mgCompleteIssue = New-GateRepo -GateIssues @(@{ number = 12; title = 'The merge gate is incomplete' })
    mgNoQueueIssue = New-GateRepo -Rulesets @(New-GateRuleset -NoQueue) -GateIssues @(@{ number = 12; title = 'The merge gate is incomplete' })
    mgIssueReadFail = New-GateRepo -GateIssues 'fail:500'
    mgDispatchRefused = New-GateRepo -GateIssues @(@{ number = 12; title = 'The merge gate is incomplete' }) -WriteFails @{ 'actions/workflows/merge-gate.yml/dispatches' = 404 }
    mgIssueNotJson = New-GateRepo -GateIssues 'notjson'
    mgIssueAndPull = New-GateRepo -GateIssues @(@{ number = 12; title = 'The merge gate is incomplete' }, @{ number = 13; title = 'Close the merge gate issue'; pull_request = @{ url = 'https://api.github.com/repos/NCodeGroup/mgIssueAndPull/pulls/13' } })
    # The template's ADR-0904: a gate that counts the queue (-Reader), a queue that squashes groups, and no queue beside
    # no up-to-date requirement.
    mgPersonReader = New-GateRepo -Merge '' -Rulesets @(New-GateRuleset -NoQueue) -Reader
    mgAutoReader = New-GateRepo -Reader
    mgGroupQueue = New-GateRepo -Rulesets @(& { $set = New-GateRuleset -NoQueue; $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'SQUASH'; max_entries_to_merge = 5; min_entries_to_merge = 1 } }; $set })
    mgLoose = New-GateRepo -Merge '' -Rulesets @(& { $set = New-GateRuleset -NoQueue; @($set.rules | Where-Object type -eq 'required_status_checks')[0].parameters.strict_required_status_checks_policy = $false; $set })
    mgLooseQueue = New-GateRepo -Merge '' -Rulesets @(& { $set = New-GateRuleset; @($set.rules | Where-Object type -eq 'required_status_checks')[0].parameters.strict_required_status_checks_policy = $false; $set })
    mgOwnerPerson = New-GateRepo -Merge '' -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review')
    mgOwnerSquash = New-GateRepo -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'SQUASH'; max_entries_to_merge = 5; min_entries_to_merge = 1 } }; $set })
    mgOwnerStrict = New-GateRepo -Reader -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'MERGE'; max_entries_to_merge = 1; min_entries_to_merge = 1 } }; $set })
    mgOwnerSquashOnly = New-GateRepo -Reader -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; @($set.rules | Where-Object type -eq 'pull_request')[0].parameters.allowed_merge_methods = @('squash', 'rebase'); $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'SQUASH'; max_entries_to_merge = 5; min_entries_to_merge = 1 } }; $set })
    mgOwnerLoose = New-GateRepo -Reader -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; @($set.rules | Where-Object type -eq 'required_status_checks')[0].parameters.strict_required_status_checks_policy = $false; $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'MERGE'; max_entries_to_merge = 1; min_entries_to_merge = 1 } }; $set })
    # ci.yml runs on merge_group and defines build-and-test. mgShortNames also requires build and test, which main.yml
    # alone defines, on pull_request; mgNamedCheck requires shared / test, whose caller job ci.yml names whole, and
    # mgPartNamed shared / lint, whose parts it holds only inside longer names.
    mgShortNames = New-NamedCheckRepo @('build-and-test', 'build', 'test') '.github/workflows/main.yml' "on:`n  pull_request:`njobs:`n  build:`n    runs-on: ubuntu-latest`n  test:`n    runs-on: ubuntu-latest`n"
    mgNamedCheck = New-NamedCheckRepo @('build-and-test', 'shared / test') '.github/workflows/shared.yml' "on:`n  merge_group:`njobs:`n  shared:`n    uses: ./.github/workflows/reusable.yml`n"
    mgPartNamed = New-NamedCheckRepo @('build-and-test', 'shared / lint') '.github/workflows/shared.yml' "on:`n  merge_group:`njobs:`n  shared-tools:`n    steps:`n      - run: pnpm lint`n"
    mgOwnerNoGroup = New-GateRepo -Merge '' -Reader -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review', 'Reference tests')
    mgOwnerRebaseOnly = New-GateRepo -Reader -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; @($set.rules | Where-Object type -eq 'pull_request')[0].parameters.allowed_merge_methods = @('rebase'); $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'SQUASH'; max_entries_to_merge = 5; min_entries_to_merge = 1 } }; $set })
    mgOwnerAllMethods = New-GateRepo -Reader -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; @($set.rules | Where-Object type -eq 'pull_request')[0].parameters.allowed_merge_methods = @('squash', 'rebase', 'merge'); $set.rules = @($set.rules) + @{ type = 'merge_queue'; parameters = @{ merge_method = 'SQUASH'; max_entries_to_merge = 5; min_entries_to_merge = 1 } }; $set })
    mgOwnerLooseNoQueue = New-GateRepo -Merge '' -Rulesets @(& { $set = New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'; @($set.rules | Where-Object type -eq 'required_status_checks')[0].parameters.strict_required_status_checks_policy = $false; $set })
    # The template's ADR-0980: a ruleset of the owner's without a check the answers imply. Its Legacy check, which no
    # workflow defines, and its Vendor check, of another app, are its owner's.
    mgOwnerLacks = New-GateRepo -Rulesets @(New-LackingRuleset)
    mgOwnerLacksRefused = New-GateRepo -Rulesets @(New-LackingRuleset) -WriteFails @{ 'rulesets/101' = 403 }
    mgOwnerLacksBare = New-GateRepo -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, bare_required_status_checks, code_scanning -Approvals 1 -LastPush $true)
    mgOwnerNoChecks = New-GateRepo -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, code_scanning -Approvals 1 -LastPush $true)
    mgOwnerTwo = New-GateRepo -Rulesets @((New-Ruleset 'Main rules' -Approvals 1 -LastPush $true), (New-Ruleset 'Check rules' -Types required_status_checks, code_scanning -Checks 'build-and-test', 'Markdown checks', 'Dependency review'))
    mgOwnerLacksPin = & { $repo = New-GateRepo -Rulesets @(New-Ruleset 'Main rules' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Approvals 1 -LastPush $true -Checks 'build-and-test', 'Markdown checks', 'Dependency review'); $repo.workflowText['.copier-answers.yml'] += "code_review: true`n"; $repo }
    mgPrivateReader = New-GateRepo -Merge '' -Visibility 'private' -Rulesets @(New-GateRuleset -NoQueue) -Reader
    # The temporary private fork GitHub made for a Buffers security advisory, private with fork false, as GitHub answers it,
    # beside its parent; a public lookalike, and a private one without a parent repository.
    Buffers = New-Repo
    'Buffers-ghsa-7mw4-65fw-m3xr' = New-Repo -Visibility 'private'
    'Lookalike-ghsa-7mw4-65fw-m3xr' = New-Repo
    'Orphan-ghsa-7mw4-65fw-m3xr' = New-Repo -Visibility 'private'
    # A private one whose parent can't be read.
    Flaky = & { $repo = New-Repo; $repo.infoReadFail = 500; $repo }
    'Flaky-ghsa-7mw4-65fw-m3xr' = New-Repo -Visibility 'private'
    # NCodeGroup/.github on 2026-11-28: an answers file that says maintainers, and no custom property values yet.
    rrAnswerEmptyProperties = New-ContributionRepo 'maintainers' -Properties 'empty'
    # Immutable releases beside brand's publish.yml, off and on; an upload after publishing, and a release: published
    # trigger in the draft order.
    rrDraftUpload = New-Repo -Workflows @('.github/workflows/publish.yml') -WorkflowText @{ '.github/workflows/publish.yml' = $brandPublishYaml }
    rrDraftUploadImmutable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/publish.yml') -WorkflowText @{ '.github/workflows/publish.yml' = $brandPublishYaml }
    rrDraftUploadCrlf = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/publish.yml') -WorkflowText @{ '.github/workflows/publish.yml' = $brandPublishYaml.Replace("`n", "`r`n") }
    rrUploadAfterPublish = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $uploadAfterPublish }
    rrDraftOnPublished = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/publish.yml') -WorkflowText @{ '.github/workflows/publish.yml' = $draftOnPublished }
    # A draft that is never published, and an upload to a release created without --draft.
    rrDraftNeverPublished = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftNeverPublished }
    rrPublishedThenUpload = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $publishedThenUpload }
    rrDraftContinued = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftContinued }
    rrDraftShortFlag = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftShortFlag }
    rrDraftCreatedIfMissing = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftCreatedIfMissing }
    rrUploadInStepName = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $uploadInStepName }
    rrDraftFromArray = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftFromArray }
    rrDraftFromVariable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftFromVariable }
    rrDraftFromWord = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $draftFromWord }
    rrUploadBehindIf = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.github/workflows/attach.yml') -WorkflowText @{ '.github/workflows/attach.yml' = $uploadBehindIf }
}
# An organization whose one code security configuration, enforced, enables CodeQL's default setup with $Options.
# $WriteFail is the status a change to it gets, and $After what a read after the change answers (see the stand-in).
# $Others adds that many configurations with default setup off: before it, or, with $Next, which is what goes wrong
# after the first page (see the stand-in), after it.
function New-ScanningOrg([AllowNull()]$Options = @{ allow_advanced = $false; other = 'kept' }, [string]$TargetType = 'organization', [int]$WriteFail = 0, $After = $null, [int]$Others = 0, [string]$Next = '') {
    $own = @{ id = 7; name = 'Everything'; target_type = $TargetType; enforcement = 'enforced'; code_scanning_default_setup = 'enabled'; code_scanning_options = $Options }
    $off = @(for ($i = 1; $i -le $Others; $i++) { @{ id = 1000 + $i; name = "Configuration $i"; target_type = 'organization'; code_scanning_default_setup = 'disabled' } })
    @{ policies = @(); codeSecurityWriteFail = $WriteFail; codeSecurityAfter = $After; codeSecurityNext = $Next; codeSecurity = if ($Next) { @($own) + $off } else { $off + @($own) } }
}
$orgs = @{
    orgEmpty = @{ policies = @() }
    orgPropertyMissing = @{ policies = @(); contributionSchema = 'missing' }
    orgPropertyDrift = @{ policies = @(); contributionSchema = 'drift' }
    orgPropertyUnreadable = @{ policies = @(); contributionSchema = 'fail:403' }
    orgPropertyRefused = @{ policies = @(); contributionSchema = 'missing'; propertyWriteFail = 403 }
    orgAllows = @{ policies = @((New-EventPolicy 'review everywhere' -Paths @('.github/workflows/*') -Repos @('~ALL'))) }
    orgOurs = @{ policies = @((New-EventPolicy 'Allow pull_request_target for code review' -Enforcement 'disabled')) }
    orgOursActive = @{ policies = @((New-EventPolicy 'Allow pull_request_target for code review' -Paths @('.github/workflows/code-review.yml', '.github/workflows/code-review-auto-merge.yml') -Repos @('~ALL'))) }
    orgOursNarrow = @{ policies = @((New-EventPolicy 'Allow pull_request_target for code review' -Events @('pull_request_target', 'push') -Repos @('some-repo'))) }
    orgOursRefused = @{ policies = @((New-EventPolicy 'Allow pull_request_target for code review' -Enforcement 'disabled')); writeFail = 403 }
    orgOthers = @{ policies = @((New-EventPolicy 'some repositories' -Repos @('someone-else'))) }
    orgUnreadable = @{ policies = 'fail:403' }
    orgBroken = @{ policies = 'fail:500' }
    orgRefuses = @{ policies = @(); writeFail = 403 }
    orgPullOnly = @{ policies = @((New-EventPolicy 'pull only everywhere' -Paths @('.github/workflows/*') -Repos @('~ALL') -Events @('pull_request_target'))) }
    orgTokenWrite = @{ policies = @(); workflow = 'write' }
    orgTokenApproves = @{ policies = @(); workflow = 'readApproves' }
    orgTokenRefused = @{ policies = @(); workflow = 'write'; workflowWriteFail = 403 }
    orgTokenUnreadable = @{ policies = @(); workflow = 'fail:403' }
    orgForkDrift = @{ policies = @(); forkApproval = 'first_time_contributors' }
    orgForkStrict = @{ policies = @(); forkApproval = 'all_external_contributors' }
    orgForkUnknown = @{ policies = @(); forkApproval = 'brand_new_policy' }
    orgForkUnreadable = @{ policies = @(); forkApproval = 'fail:403' }
    orgForkNotJson = @{ policies = @(); forkApproval = 'notjson' }
    orgForkRefused = @{ policies = @(); forkApproval = 'first_time_contributors'; forkApprovalWriteFail = 403 }
    orgScanning = @{ policies = @(); codeSecurity = @(
        @{ name = 'Everything'; enforcement = 'enforced'; code_scanning_default_setup = 'enabled'; code_scanning_options = @{ allow_advanced = $false } }
        @{ name = 'Open'; code_scanning_default_setup = 'enabled'; code_scanning_options = @{ allow_advanced = $true } }
        @{ name = 'Off'; code_scanning_default_setup = 'disabled' }) }
    orgAdvanced = New-ScanningOrg
    orgAdvancedAlready = New-ScanningOrg -Options @{ allow_advanced = $true }
    orgAdvancedNoOptions = New-ScanningOrg -Options $null
    orgAdvancedGlobal = New-ScanningOrg -TargetType 'global'
    orgAdvancedEnterprise = New-ScanningOrg -TargetType 'enterprise'
    orgAdvanced204 = New-ScanningOrg -WriteFail 204
    orgAdvanced400 = New-ScanningOrg -WriteFail 400
    orgAdvanced403 = New-ScanningOrg -WriteFail 403
    orgAdvanced409 = New-ScanningOrg -WriteFail 409
    orgAdvancedSetupChanged = New-ScanningOrg -After @{ code_scanning_default_setup = 'not_set' }
    orgAdvancedEnforcementChanged = New-ScanningOrg -After @{ enforcement = 'unenforced' }
    orgAdvancedIgnored = New-ScanningOrg -After @{ code_scanning_options = @{ allow_advanced = $false } }
    orgAdvancedReadFails = New-ScanningOrg -After 'fail:502'
    orgAdvancedReadNotJson = New-ScanningOrg -After 'notjson'
    orgAdvancedPages = New-ScanningOrg -Others 200
    orgAdvancedPageRefused = New-ScanningOrg -Others 100 -Next 'fail:502'
    orgAdvancedNoCursor = New-ScanningOrg -Others 100 -Next 'nocursor'
    orgAdvancedRepeats = New-ScanningOrg -Others 100 -Next 'repeat'
    orgScanningObject = @{ policies = @(); codeSecurity = 'object' }
    orgScanningNone = @{ policies = @(); codeSecurity = @() }
    orgScanningRefused = @{ policies = @(); codeSecurity = 'fail:403' }
    orgScanningNotJson = @{ policies = @(); codeSecurity = 'notjson' }
    orgScanningMany = @{ policies = @(); codeSecurity = @(1..100 | ForEach-Object { @{ name = "Configuration $_"; code_scanning_default_setup = 'disabled' } }) }
    orgFreeRead = @{ policies = 'fail:403'; message = 'Upgrade to GitHub Team to enable this feature.' }
    orgFreeWrite = @{ policies = @(); writeFail = 403; message = 'Upgrade to GitHub Team to enable this feature.' }
    orgTfaOn = @{ twoFactor = 'true' }
    orgTfaOff = @{ twoFactor = 'false' }
    orgTfaHidden = @{ twoFactor = 'absent' }
    orgTfaRefused = @{ twoFactor = 'fail:403' }
    orgTfaNotJson = @{ twoFactor = 'notjson' }
}
$orgPolicyId = 300
foreach ($org in $orgs.Values) { if ($org.policies -isnot [string]) { foreach ($policy in $org.policies) { $orgPolicyId++; $policy.id = $orgPolicyId } } }
# The organizations and public repositories of the hardening report (section 7h): every control on, every one off,
# none readable, and a mix of unreadable and unusual answers.
$repos.gateFull = @{ workflows = @('SECURITY.md'); branchRules = @('deletion', 'pull_request') }
$repos.gateBare = @{ workflows = @(); branchRules = @('deletion') }
$repos.gateHidden = @{ workflows = @('fail:403'); branchRules = 'fail:403' }
# Section 15: repositories whose manifest names the required checks. mfAdd's "Protect main" also requires codecov/patch,
# a check of another app that no workflow names.
$mfBoth = @{ '.github/workflows/ci.yml' = $mfCi; '.github/workflows/dependency-review.yml' = $mfReview }
$mfAddRuleset = New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks -Checks 'build-and-test'
$mfAddRule = @($mfAddRuleset.rules | Where-Object { $_.type -eq 'required_status_checks' })[0]
$mfAddRule.parameters.required_status_checks = @($mfAddRule.parameters.required_status_checks) + @(@{ context = 'codecov/patch'; integration_id = 999 })
$repos.mfNew = New-ManifestRepo $mfBoth
$repos.mfWaiting = New-ManifestRepo @{ '.github/workflows/dependency-review.yml' = $mfReview }
# mfRenamed: its CI defines the job the answers imply under another name, test, which Protect main requires.
$repos.mfRenamed = New-ManifestRepo @{ '.github/workflows/ci.yml' = $mfCi.Replace('  build-and-test:', '  test:'); '.github/workflows/dependency-review.yml' = $mfReview } @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'test', 'Markdown checks', 'Dependency review')
# mfExpanded: the checks its answers name come from one matrix job whose name: is an expression.
$repos.mfExpanded = New-ManifestRepo @{ '.github/workflows/ci.yml' = "name: CI`non:`n  pull_request:`njobs:`n  checks:`n    name: `${{ matrix.check }}`n    strategy:`n      matrix:`n        check: [build-and-test, Markdown checks]`n    runs-on: x`n"; '.github/workflows/dependency-review.yml' = $mfReview }
$repos.mfSame = New-ManifestRepo $mfBoth @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'build-and-test', 'Markdown checks', 'Dependency review')
$repos.mfAdd = New-ManifestRepo $mfBoth @($mfAddRuleset)
$repos.mfUnreadable = New-ManifestRepo @{ '.github/workflows/ci.yml' = 'fail:500' } @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'build-and-test')
$repos.mfDead = New-ManifestRepo $mfBoth @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks -Checks 'build-and-test', 'Commit attribution')
$mfNoAppRuleset = New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks -Checks 'build-and-test'
$mfNoAppRule = @($mfNoAppRuleset.rules | Where-Object { $_.type -eq 'required_status_checks' })[0]
$mfNoAppRule.parameters.required_status_checks = @($mfNoAppRule.parameters.required_status_checks) + @(@{ context = 'ci/jenkins' })
$repos.mfNoApp = New-ManifestRepo $mfBoth @($mfNoAppRuleset)
$repos.mfMatrix = New-ManifestRepo @{ '.github/workflows/ci.yml' = $mfCi + "  lint:`n    strategy:`n      matrix:`n        os: [ubuntu-latest]`n    runs-on: x`n"; '.github/workflows/dependency-review.yml' = $mfReview } @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'build-and-test', 'Markdown checks', 'Dependency review', 'lint (ubuntu-latest)')
# A plain run adds the code-scanning rule to a "Protect main" without one where CodeQL runs on pull requests: through the
# default setup (mfScan), or through a workflow with the default setup then turned off (mfScanWorkflow).
$repos.mfScan = New-Repo -Rulesets @((New-Ruleset 'Protect main'))
$repos.mfScanNone = New-Repo -CodeQL 'not-configured' -Languages @() -Rulesets @((New-Ruleset 'Protect main'))
$repos.mfScanNoLanguage = New-Repo -Languages @() -Rulesets @((New-Ruleset 'Protect main'))
$repos.mfScanUnreadable = New-Repo -CodeQL 'fail:403' -Rulesets @((New-Ruleset 'Protect main'))
$repos.mfScanWorkflow = New-Repo -Rulesets @((New-Ruleset 'Protect main')) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml }
$repos.mfScanWorkflowRefused = New-Repo -Rulesets @((New-Ruleset 'Protect main')) -Workflows @('.github/workflows/codeql.yml') -WorkflowText @{ '.github/workflows/codeql.yml' = $codeqlYaml } -WriteFails @{ 'code-scanning/default-setup' = 422 }
# No workflow defines a job the answers imply, so mfFallback's checks come from its merged pull request #9: Compile (build.yml)
# passes, Docs (docs.yml, which filters pull_request by paths) is left out, and Check sign-off is left to Set-SignOffCheck.
$mfCompile = "on: pull_request`njobs:`n  compile:`n    name: Compile`n    runs-on: ubuntu-latest`n"
$mfDocs = "on:`n  pull_request:`n    paths: ['docs/**']`njobs:`n  docs:`n    name: Docs`n"
$mfFallbackFiles = @{ '.copier-answers.yml' = $mfAnswers; '.github/workflows/build.yml' = $mfCompile; '.github/workflows/docs.yml' = $mfDocs }
$repos.mfFallback = New-Repo -Workflows @($mfFallbackFiles.Keys) -WorkflowText $mfFallbackFiles -Pulls @(New-Pull 9 'abc' '2026-11-01T00:00:00Z') `
    -CheckRuns @{ abc = @((New-CheckRun 1 'Compile' -Suite 1), (New-CheckRun 2 'Docs' -Suite 7), (New-CheckRun 3 'Check sign-off' -Suite 1)) } `
    -WorkflowRuns @{ abc = @(@{ check_suite_id = 1; name = 'Build'; event = 'pull_request'; path = '.github/workflows/build.yml' }, @{ check_suite_id = 7; name = 'Docs'; event = 'pull_request'; path = '.github/workflows/docs.yml' }) }
$mfFallbackNoneFiles = @{ '.copier-answers.yml' = $mfAnswers; '.github/workflows/build.yml' = $mfCompile }
$repos.mfFallbackNone = New-Repo -Workflows @($mfFallbackNoneFiles.Keys) -WorkflowText $mfFallbackNoneFiles
# The failure branches of the manifest reads: .copier-answers.yml refused or sent without text, a required checks rule without
# parameters, and, with -RequireChecks auto, the path-filter workflow of a passing job refused or sent without text.
$repos.mfAnswersFailed = New-ManifestRepo (@{ '.copier-answers.yml' = 'fail:500' } + $mfBoth) @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'build-and-test')
$repos.mfAnswersNoText = New-ManifestRepo (@{ '.copier-answers.yml' = $null } + $mfBoth) @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning -Checks 'build-and-test')
$repos.mfBareChecks = New-ManifestRepo $mfBoth @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, bare_required_status_checks, code_scanning)
$mfFallbackDocsFailedFiles = @{ '.copier-answers.yml' = $mfAnswers; '.github/workflows/build.yml' = $mfCompile; '.github/workflows/docs.yml' = 'fail:500' }
$repos.mfFallbackDocsFailed = New-Repo -Workflows @($mfFallbackDocsFailedFiles.Keys) -WorkflowText $mfFallbackDocsFailedFiles -Pulls @(New-Pull 9 'abc' '2026-11-01T00:00:00Z') `
    -CheckRuns @{ abc = @((New-CheckRun 1 'Compile' -Suite 1), (New-CheckRun 2 'Docs' -Suite 7), (New-CheckRun 3 'Check sign-off' -Suite 1)) } `
    -WorkflowRuns @{ abc = @(@{ check_suite_id = 1; name = 'Build'; event = 'pull_request'; path = '.github/workflows/build.yml' }, @{ check_suite_id = 7; name = 'Docs'; event = 'pull_request'; path = '.github/workflows/docs.yml' }) }
$mfFallbackDocsNoTextFiles = @{ '.copier-answers.yml' = $mfAnswers; '.github/workflows/build.yml' = $mfCompile; '.github/workflows/docs.yml' = $null }
$repos.mfFallbackDocsNoText = New-Repo -Workflows @($mfFallbackDocsNoTextFiles.Keys) -WorkflowText $mfFallbackDocsNoTextFiles -Pulls @(New-Pull 9 'abc' '2026-11-01T00:00:00Z') `
    -CheckRuns @{ abc = @((New-CheckRun 1 'Compile' -Suite 1), (New-CheckRun 2 'Docs' -Suite 7), (New-CheckRun 3 'Check sign-off' -Suite 1)) } `
    -WorkflowRuns @{ abc = @(@{ check_suite_id = 1; name = 'Build'; event = 'pull_request'; path = '.github/workflows/build.yml' }, @{ check_suite_id = 7; name = 'Docs'; event = 'pull_request'; path = '.github/workflows/docs.yml' }) }
# The required_checks answer names a check whose job reference.yml defines on pull_request, and one no workflow defines yet.
$mfOwnAnswers = $mfAnswers + "required_checks: Reference tests (ubuntu-latest), Benchmark gate`n"
$mfReference = "on:`n  pull_request:`n  merge_group:`njobs:`n  reference:`n    name: Reference tests (ubuntu-latest)`n    runs-on: ubuntu-latest`n"
$repos.mfOwnChecks = New-ManifestRepo (@{ '.copier-answers.yml' = $mfOwnAnswers; '.github/workflows/reference.yml' = $mfReference } + $mfBoth)
$repos.mfOwnChecksCrlf = New-ManifestRepo (@{ '.copier-answers.yml' = $mfOwnAnswers.Replace("`n", "`r`n"); '.github/workflows/reference.yml' = $mfReference } + $mfBoth)
# The required_checks answer writes a comma in a check's name twice: reference.yml defines the job Test the baseline,
# the rulesets on pull_request, and no workflow defines Benchmark gate yet.
$mfCommaReference = $mfReference.Replace('Reference tests (ubuntu-latest)', 'Test the baseline, the rulesets')
$repos.mfCommaCheck = New-ManifestRepo (@{ '.copier-answers.yml' = $mfAnswers + "required_checks: Test the baseline,, the rulesets, Benchmark gate`n"; '.github/workflows/reference.yml' = $mfCommaReference } + $mfBoth)
# The mutable_releases answer keeps immutable releases off, and turns off ones that are on already; where the answers
# can't be read, the run says so.
$mfMutableAnswers = $mfAnswers + "mutable_releases: true`n"
# A repository not made from the template: its answers file has neither _src_path nor stack, and names one check.
$ownAnswersCi = "name: CI`non:`n  pull_request:`njobs:`n  build-and-test:`n    runs-on: ubuntu-latest`n  test:`n    runs-on: ubuntu-latest`n"
$ownAnswers = "# Written for the baseline alone.`ncontributions: maintainers`nrequired_checks: test`n"
$repos.mfOwnAnswers = New-Repo -Workflows @('.copier-answers.yml', '.github/workflows/ci.yml') -WorkflowText @{ '.copier-answers.yml' = $ownAnswers; '.github/workflows/ci.yml' = $ownAnswersCi }
$repos.mfOwnAnswersRuled = New-Repo -Workflows @('.copier-answers.yml', '.github/workflows/ci.yml') -WorkflowText @{ '.copier-answers.yml' = $ownAnswers; '.github/workflows/ci.yml' = $ownAnswersCi } -Rulesets @(New-Ruleset 'Protect main' -Types 'deletion', 'non_fast_forward', 'pull_request', 'required_status_checks' -Checks 'build-and-test')
$repos.mfMutable = New-ManifestRepo @{ '.copier-answers.yml' = $mfMutableAnswers }
$repos.mfMutableCrlf = New-ManifestRepo @{ '.copier-answers.yml' = $mfMutableAnswers.Replace("`n", "`r`n") }
$repos.mfMutableOn = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.copier-answers.yml') -WorkflowText @{ '.copier-answers.yml' = $mfMutableAnswers }
$repos.mfMutableOnBadWorkflow = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.copier-answers.yml', '.github/workflows/big.yml') -WorkflowText @{ '.copier-answers.yml' = $mfMutableAnswers; '.github/workflows/big.yml' = $null }
$repos.mfMutableUnreadable = New-Repo -Workflows @('.copier-answers.yml') -WorkflowText @{ '.copier-answers.yml' = 'fail:500' }
$repos.mfMutableOnUnreadable = New-Repo -Security @{ 'immutable-releases' = 'on' } -Workflows @('.copier-answers.yml') -WorkflowText @{ '.copier-answers.yml' = 'fail:500' }
# The required_checks answer names Reference tests (ubuntu-latest), whose job reference.yml defines on pull_request
# alone in mfNoGroup and in mfNoGroupQueued, whose "Protect main" keeps a merge queue, and on merge_group too in
# mfGroup; ci.yml and the template's dependency-review.yml run on merge_group.
$mfNoGroupFiles = @{ '.copier-answers.yml' = $mfAnswers + "required_checks: Reference tests (ubuntu-latest)`n"; '.github/workflows/ci.yml' = $mfCi.Replace("  pull_request:`n", "  pull_request:`n  merge_group:`n"); '.github/workflows/dependency-review.yml' = $mfReview; '.github/workflows/reference.yml' = $mfReference.Replace("  merge_group:`n", '') }
$repos.mfNoGroup = New-ManifestRepo $mfNoGroupFiles
$repos.mfNoGroupQueued = New-ManifestRepo $mfNoGroupFiles @(New-Ruleset 'Protect main' -Types deletion, non_fast_forward, pull_request, required_status_checks, code_scanning, merge_queue -Checks 'build-and-test', 'Markdown checks', 'Dependency review', 'Reference tests (ubuntu-latest)')
$mfGroupFiles = $mfNoGroupFiles.Clone()
$mfGroupFiles['.github/workflows/reference.yml'] = $mfReference
$repos.mfGroup = New-ManifestRepo $mfGroupFiles
function New-PublicRepo([string]$Name, [bool]$Archived = $false, [bool]$Fork = $false) { @{ name = $Name; archived = $Archived; fork = $Fork; default_branch = 'main' } }
$orgs.orgHardOn = @{ policies = @(); twoFactor = 'true'
    settings = @{ default_repository_permission = 'read'; members_can_create_public_repositories = $false; members_can_change_repo_visibility = $false; members_can_delete_repositories = $false; members_can_invite_outside_collaborators = $false }
    actions = @{ enabled_repositories = 'all'; allowed_actions = 'selected'; sha_pinning_required = $true }
    selectedActions = @{ github_owned_allowed = $true; verified_allowed = $true; patterns_allowed = @('NCodeGroup/*') }
    installations = @('ncode-review', 'claude'); outside = @('helper'); blocks = @('spammer')
    publicRepos = @((New-PublicRepo 'gateFull'), (New-PublicRepo 'gateBare'), (New-PublicRepo 'gateArchived' -Archived $true), (New-PublicRepo 'gateFork' -Fork $true))
    properties = @{ gateFull = 'maintainers' } }
$orgs.orgHardOff = @{ policies = @(); twoFactor = 'false'
    settings = @{ default_repository_permission = 'write'; members_can_create_public_repositories = $true; members_can_change_repo_visibility = $true; members_can_delete_repositories = $true; members_can_invite_outside_collaborators = $true }
    actions = @{ enabled_repositories = 'all'; allowed_actions = 'all'; sha_pinning_required = $false }
    installations = @(); outside = @(); blocks = @()
    publicRepos = @((New-PublicRepo 'gateFull'), (New-PublicRepo 'gateBare'))
    properties = @{ gateFull = 'maintainers' }; defaultFiles = @('SECURITY.md') }
$orgs.orgHardHidden = @{ policies = @(); twoFactor = 'absent'; actions = 'fail:403'; installations = 'fail:403'; outside = 'fail:403'; blocks = 'fail:403'; publicRepos = 'fail:403' }
$orgs.orgHardMixed = @{ policies = @(); settings = @{ default_repository_permission = 'none' }
    actions = @{ enabled_repositories = 'all'; allowed_actions = 'local_only' }
    installations = @(1..101 | ForEach-Object { "app-$_" }); outside = @(); blocks = @()
    publicRepos = @((New-PublicRepo 'gateHidden')); properties = 'fail:403' }
$orgs.orgHardSelected = @{ policies = @(); actions = @{ enabled_repositories = 'all'; allowed_actions = 'selected'; sha_pinning_required = $false }; selectedActions = 'fail:403'; publicRepos = @() }
$orgs.orgHardActionsOff = @{ policies = @(); actions = @{ enabled_repositories = 'none' } }
# Lists longer than a page of 100: the public repositories' second page holds gateBare, and the property values' second
# page holds gateFull's policy, so each is read only by reading on.
$pagedValues = [ordered]@{}
foreach ($i in 1..149) { $pagedValues["filler-$i"] = 'open' }
$pagedValues.gateFull = 'maintainers'
$orgs.orgHardPaged = @{ policies = @(); outside = @(1..101 | ForEach-Object { "user-$_" }); blocks = @(1..101 | ForEach-Object { "spam-$_" })
    publicRepos = @(@(1..99 | ForEach-Object { New-PublicRepo "gateOld-$_" -Archived $true }) + @((New-PublicRepo 'gateFull'), (New-PublicRepo 'gateBare')))
    properties = $pagedValues }
# Answers of the wrong shape, and an unknown allowed_actions.
$orgs.orgHardShapes = @{ policies = @(); installations = 'nokey'; outside = 'object'; blocks = 'notjson'; publicRepos = 'notjson'; actions = @{ enabled_repositories = 'all' } }
$orgs.orgHardUnknown = @{ policies = @(); actions = @{ enabled_repositories = 'all'; allowed_actions = 'brand_new' } }
# An organization whose default SECURITY.md can't be read.
$orgs.orgHardDefaultHidden = @{ policies = @(); publicRepos = @((New-PublicRepo 'gateBare')); properties = @{ gateBare = 'maintainers' }; defaultFiles = 'fail:403' }
Write-Text (Join-Path $bin 'repos.json') (ConvertTo-Json -Depth 12 -InputObject @{
    repos = $repos
    orgs = $orgs
    list = @(
        foreach ($name in 'fresh', 'old', 'forked', 'owned', 'autoChecks', 'autoOther', 'Buffers-ghsa-7mw4-65fw-m3xr') {
            @{ name = $name; isArchived = $repos[$name].info.archived; isFork = $repos[$name].info.fork }
        })
})

$script = Join-Path $repoRoot 'tools/Set-RepositoryBaseline.ps1'
$calls = Join-Path $bin 'calls.log'
$bodyLog = Join-Path $bin 'bodies.log'
# A run: its output and exit code, its changes in order (a call with a body as its BODY line, without --include), every
# body it sent with its method and path, and the bodies of the last "Protect main" and "Protect release tags" it sent.
function Invoke-Baseline([string[]]$Arguments) {
    foreach ($file in $calls, $bodyLog) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
    $output = & pwsh -NoProfile -File $script -SetupPause 0 @Arguments 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    $log = if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls } else { @() }
    $sent = @(if (Test-Path -LiteralPath $bodyLog) { Get-Content -LiteralPath $bodyLog | ForEach-Object { $_ | ConvertFrom-Json } })
    [pscustomobject]@{
        Output = $output
        ExitCode = $exitCode
        Changes = @($log | Where-Object { $_ -like 'BODY *' -or ($_ -like '*-X *' -and $_ -notlike '*--input*') } | ForEach-Object { $_ -replace ' --include', '' })
        Bodies = $sent
        Body = ($sent | Where-Object { $_.body.name -eq 'Protect main' } | Select-Object -Last 1).body
        TagBody = ($sent | Where-Object { $_.body.name -eq 'Protect release tags' } | Select-Object -Last 1).body
    }
}
# The command a -RequireChecks auto -WhatIf run prints, parsed: the line, the parse errors, the command, the names it
# passes to -RequireChecks and the script path.
function Read-PrintedCommand([string]$Output) {
    $line = ($Output -split "`r?`n" | Where-Object { $_ -like '*to require them by name: *' } | Select-Object -First 1) -replace '^.*to require them by name: ', ''
    $errors = $null
    $command = [Management.Automation.Language.Parser]::ParseInput("$line", [ref]$null, [ref]$errors).Find({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true)
    $elements = if ($command) { @($command.CommandElements) } else { @() }
    $at = [array]::FindIndex([object[]]$elements, [Predicate[object]] { param($e) $e -is [Management.Automation.Language.CommandParameterAst] -and $e.ParameterName -eq 'RequireChecks' })
    $named = if ($at -ge 0 -and $at + 1 -lt $elements.Count) { $elements[$at + 1].SafeGetValue() } else { $null }
    $path = if ($elements.Count) { $elements[0].SafeGetValue() } else { $null }
    [pscustomobject]@{ Line = $line; Errors = $errors; Command = $command; Named = $named; Path = $path }
}

# CI runs the parts in jobs of their own, one "run: ./tests/Test-RepositoryBaseline.ps1 -Part <names>" line each, so a
# part no line names would run nowhere and no check would fail. This one runs with every part.
function Get-CiPart([string]$WorkflowText) {
  @([regex]::Matches($WorkflowText, '(?m)^[ \t]*run:[ \t]*\./tests/Test-RepositoryBaseline\.ps1[ \t]+-Part[ \t]+(\S+)[ \t]*\r?$') | ForEach-Object { $_.Groups[1].Value -split ',' })
}
$fixtureParts = @(Get-CiPart ("        run: ./tests/Test-RepositoryBaseline.ps1 -Part a,b`r`n        run: ./tests/Test-RepositoryBaseline.ps1 -Part c -Skip`n        run: ./tests/Test-RepositoryBaseline.ps1 -Part`n        d`n        run: ./tests/Test-RepositoryBaseline.ps1`n        run: ./tests/Test-Other.ps1 -Part e`n"))
Check 'ci: a run: line counts for the parts it names, whatever its line ending, and for no other line' (($fixtureParts -join ',') -eq 'a,b') ($fixtureParts -join ',')
$workflowText = [IO.File]::ReadAllText((Join-Path $repoRoot '.github/workflows/test-template.yml'))
$inCi = @(Get-CiPart $workflowText)
$notInCi = @($partNames | Where-Object { $_ -notin $inCi })
Check 'ci: every part of this suite is named in a run: line of .github/workflows/test-template.yml' (-not $notInCi) ($notInCi -join ', ')
$savedPath = $env:PATH
$env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
try {
  if (Test-Part 'rulesets') {
    # 1. -WhatIf.
    $r = Invoke-Baseline @('-Repo', 'fresh', '-WhatIf')
    Check 'whatif: changes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output -match "would: fresh \(main\): create 'Protect main'") "changes=$($r.Changes -join '|') output=$($r.Output)"
    Check 'whatif: shows the release tags ruleset it would create' ($r.Output -match [regex]::Escape("would: fresh: create 'Protect release tags' on v* tags: no deletion, no update")) $r.Output
    foreach ($label in 'read-only workflow token, and Actions not approving pull requests', 'secret scanning', 'secret scanning push protection', 'Dependabot alerts', 'Dependabot security updates', 'private vulnerability reporting', 'immutable releases') {
        Check "whatif: shows the security setting it would turn on ($label)" ($r.Output -match [regex]::Escape("fresh: ${label}: would set")) $r.Output
    }
    Check 'whatif: shows that it would allow auto-merge' ($r.Output -match [regex]::Escape('fresh: allow auto-merge: would set')) $r.Output

    # Organization two-factor requirement: reported for an organization's repository, never written, never fails the run.
    foreach ($case in @(@('orgTfaOn', 'required'), @('orgTfaOff', 'not required'))) {
        foreach ($whatIf in $false, $true) {
            $tfaArgs = @('-Repo', 'orgOwned', '-Owner', $case[0]); if ($whatIf) { $tfaArgs += '-WhatIf' }
            $r = Invoke-Baseline $tfaArgs
            Check "two-factor: $($case[0])$(if ($whatIf) { ' with -WhatIf' }) is reported as $($case[1])" ($r.ExitCode -eq 0 -and $r.Output -match "orgOwned: organization two-factor requirement: $($case[1])\r?\n") "$($r.ExitCode) $($r.Output)"
            Check "two-factor: $($case[0])$(if ($whatIf) { ' with -WhatIf' }) makes no write call for it" (-not @($r.Changes | Where-Object { $_ -match 'orgs/orgTfa' }).Count) ($r.Changes -join '|')
        }
    }
    foreach ($case in @('orgTfaRefused', 'orgTfaHidden')) {
        $r = Invoke-Baseline @('-Repo', 'orgOwned', '-Owner', $case)
        Check "two-factor: $case is reported as not available, and the run goes on" ($r.ExitCode -eq 0 -and $r.Output -match 'orgOwned: organization two-factor requirement: not available \(' -and $r.Output -notmatch 'FAILED' -and $r.Output -match 'done: orgOwned') "$($r.ExitCode) $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'orgOwned', '-Owner', 'orgTfaRefused')
    Check 'two-factor: a refused read says why' ($r.Output.Contains('organization two-factor requirement: not available (HTTP 403')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'orgOwned', '-Owner', 'orgTfaNotJson')
    Check 'two-factor: an answer that is not JSON is reported as such, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains('organization two-factor requirement: not available (an answer that is not JSON)')) "$($r.ExitCode) $($r.Output)"
    Check 'two-factor: an answer that is not JSON makes no write call for it' (-not @($r.Changes | Where-Object { $_ -match 'orgs/orgTfa' }).Count) ($r.Changes -join '|')
    $r = Invoke-Baseline @('-Repo', 'userOwned', '-Owner', 'orgTfaOn')
    Check 'two-factor: a repository a user owns gets no line' ($r.Output -notmatch 'two-factor' -and -not @((Get-Content -LiteralPath $calls) | Where-Object { $_ -match 'api (--include )?orgs/orgTfaOn$' }).Count) $r.Output

    # 2. A repository with no ruleset.
    $r = Invoke-Baseline @('-Repo', 'fresh')
    $types = @($r.Body.rules.type)
    Check 'create: switches CodeQL to the extended suite first, then posts one ruleset and turns on delete-branch-on-merge' (($r.Changes[0..2] -join '|') -eq 'api -X PATCH repos/NCodeGroup/fresh/code-scanning/default-setup -f query_suite=extended|BODY POST repos/NCodeGroup/fresh/rulesets|api -X PATCH repos/NCodeGroup/fresh -F delete_branch_on_merge=true' -and $r.Bodies[0].body.name -eq 'Protect main') ($r.Changes -join '|')
    Check 'create: then the release tags ruleset, then each security setting, Dependabot alerts before its security updates, then auto-merge' (($r.Changes[3..($r.Changes.Count - 1)] -join '|') -eq 'BODY POST repos/NCodeGroup/fresh/rulesets|BODY PUT repos/NCodeGroup/fresh/actions/permissions/workflow|BODY PATCH repos/NCodeGroup/fresh|BODY PATCH repos/NCodeGroup/fresh|api -X PUT repos/NCodeGroup/fresh/vulnerability-alerts|api -X PUT repos/NCodeGroup/fresh/automated-security-fixes|api -X PUT repos/NCodeGroup/fresh/private-vulnerability-reporting|api -X PUT repos/NCodeGroup/fresh/immutable-releases|BODY PATCH repos/NCodeGroup/fresh') ($r.Changes -join '|')
    Check 'create: the summary says CodeQL moves to the extended suite' ($r.Output -match 'switch CodeQL from the default query suite to extended') $r.Output
    Check 'create: protects the default branch and cannot be bypassed' (($r.Body.name -eq 'Protect main') -and ($r.Body.target -eq 'branch') -and ($r.Body.enforcement -eq 'active') -and ($r.Body.conditions.ref_name.include -contains '~DEFAULT_BRANCH') -and ($r.Body.bypass_actors.Count -eq 0))
    Check 'create: no deletion, no force push, a pull request, a code-scanning rule, and nothing more' (($types -join ',') -eq 'deletion,non_fast_forward,pull_request,code_scanning') ($types -join ',')
    $scan = @(($r.Body.rules | Where-Object type -eq 'code_scanning').parameters.code_scanning_tools)
    Check 'create: the code-scanning rule blocks CodeQL alerts at warning level or above and security alerts of any severity' (($scan.Count -eq 1) -and ($scan[0].tool -eq 'CodeQL') -and ($scan[0].alerts_threshold -eq 'errors_and_warnings') -and ($scan[0].security_alerts_threshold -eq 'all')) ($scan | ConvertTo-Json -Compress)
    $pr = $r.Body.rules | Where-Object type -eq 'pull_request'
    Check 'create: no approvals, and merge-commit or rebase merges only, never squash' (($pr.parameters.required_approving_review_count -eq 0) -and ((@($pr.parameters.allowed_merge_methods) -join ',') -eq 'merge,rebase')) ($pr.parameters | ConvertTo-Json -Compress)
    Check 'create: every conversation must be resolved before a merge' ($pr.parameters.required_review_thread_resolution -eq $true) ($pr.parameters | ConvertTo-Json -Compress)
    # A stand-in can't show what GitHub enforces: on 2026-11-15 NCodeGroup/Buffers#62 was BLOCKED, "Approval required", with require_last_push_approval on and no approval required, and CLEAN once it was off (#385).
    Check 'create: stale reviews are dismissed on push, and the last push needs no approval while no approval is required' (($pr.parameters.dismiss_stale_reviews_on_push -eq $true) -and ($pr.parameters.require_last_push_approval -eq $false) -and ($pr.parameters.required_approving_review_count -eq 0)) ($pr.parameters | ConvertTo-Json -Compress)

    # Where code-review.yml passes approve: true, NCode Review's approval is the one required (ADR-0022).
    foreach ($case in @(@('freshApprover', 1, $true), @('freshNotApprover', 0, $false), @('reviewedTemplate', 1, $true))) {
        $r = Invoke-Baseline @('-Repo', $case[0])
        $ap = ($r.Body.rules | Where-Object type -eq 'pull_request').parameters
        Check "approval: $($case[0]) creates the ruleset with $($case[1]) required approval(s) and last-push approval $($case[2])" (($ap.required_approving_review_count -eq $case[1]) -and ($ap.require_last_push_approval -eq $case[2]) -and ($ap.dismiss_stale_reviews_on_push -eq $true) -and ($r.Output.Contains('one required approval') -eq $case[2])) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'workflowsUnreadable')
    $ap = ($r.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'approval: a code-review.yml it can''t read is named, and the ruleset requires no approval' (($ap.required_approving_review_count -eq 0) -and $r.Output.Contains("workflowsUnreadable: couldn't read .github/workflows/code-review.yml to see whether NCode Review approves (HTTP 500")) "$($ap | ConvertTo-Json -Compress) $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'extendedAlready')
    Check 'create: a setup already on the extended suite is not changed' (($r.Changes -join '|') -notmatch 'default-setup' -and $r.Output -notmatch 'query suite') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'suiteUnreported')
    Check 'create: a configured setup that names no query suite is switched to extended, and the summary says so' ((($r.Changes -join '|') -match [regex]::Escape('api -X PATCH repos/NCodeGroup/suiteUnreported/code-scanning/default-setup -f query_suite=extended')) -and $r.Output -match 'switch CodeQL from a query suite it did not report to extended') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'switchRefused')
    Check 'create: a refused switch to the extended suite reports the repository as failed, and says nothing else changed' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("switchRefused: FAILED: Couldn't switch CodeQL's default setup to the extended query suite for switchRefused; its ruleset and delete-branch-on-merge were left as they were, so run it again.") -and $r.Output -notmatch 'done: switchRefused') $r.Output
    Check 'create: a refused switch writes no ruleset and leaves delete-branch-on-merge alone, so the next run retries it' (($r.Changes -join '|') -eq 'api -X PATCH repos/NCodeGroup/switchRefused/code-scanning/default-setup -f query_suite=extended') ($r.Changes -join '|')

    # 3. Required checks, as one comma-separated string, which is how pwsh -File passes a list.
    $r = Invoke-Baseline @('-Repo', 'fresh', '-RequireChecks', 'build-and-test,Commit attribution')
    $checks = $r.Body.rules | Where-Object type -eq 'required_status_checks'
    Check 'checks: names the jobs, reported by GitHub Actions' ((@($checks.parameters.required_status_checks.context) -join ',') -eq 'build-and-test,Commit attribution' -and (@($checks.parameters.required_status_checks.integration_id | Select-Object -Unique) -join ',') -eq '15368') ($checks | ConvertTo-Json -Depth 6 -Compress)
    Check 'checks: must pass on a branch that is up to date with the default branch' ($checks.parameters.strict_required_status_checks_policy -eq $true) ($checks | ConvertTo-Json -Depth 6 -Compress)

    # 3c. Two names or more are each one check, as given, so a job name that holds a comma can be required.
    foreach ($file in $calls, $bodyLog) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
    $commaOutput = & pwsh -NoProfile -Command { param($s, $c) & $s -Repo fresh -RequireChecks $c } -args $script, @('Test the repository baseline script, the rulesets', 'build-and-test') 2>&1 | Out-String
    $commaBody = (@(Get-Content -LiteralPath $bodyLog | ForEach-Object { $_ | ConvertFrom-Json }) | Where-Object { $_.body.name -eq 'Protect main' } | Select-Object -Last 1).body
    $checks = $commaBody.rules | Where-Object type -eq 'required_status_checks'
    Check 'checks: two names or more are each one check, as given, so a job name that holds a comma is required whole' ((@($checks.parameters.required_status_checks.context) -join '|') -eq 'Test the repository baseline script, the rulesets|build-and-test') "$($checks | ConvertTo-Json -Depth 6 -Compress) $commaOutput"

    # 3b. A repository where CodeQL's default setup isn't configured gets no code-scanning rule, which would wait forever.
    $r = Invoke-Baseline @('-Repo', 'noCodeQL')
    Check 'create: no code-scanning rule where CodeQL is not configured, and says so' (((@($r.Body.rules.type)) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and $r.Output -match [regex]::Escape("no code-scanning rule (CodeQL's default setup is not configured)")) "$(@($r.Body.rules.type) -join ',') $($r.Output)"
    Check 'create: CodeQL that is not configured is not switched to a suite' (($r.Changes -join '|') -notmatch 'default-setup') ($r.Changes -join '|')
    Check 'languages: a setup that is not configured, and lists no language, gets no notice that it analyzes no language' ($r.Body -and $r.Output -notmatch 'analyzes no language') $r.Output

    $r = Invoke-Baseline @('-Repo', 'setupNotFound')
    Check 'create: CodeQL setup not found (404) gets no code-scanning rule' (((@($r.Body.rules.type)) -join ',') -eq 'deletion,non_fast_forward,pull_request') "$(@($r.Body.rules.type) -join ',') $($r.Output)"
    foreach ($name in 'setupFailed', 'setupNoResponse', 'setupUnreadable') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "skip: a CodeQL setup lookup that fails or can't be read changes nothing ($name)" ($r.Changes.Count -eq 0 -and $r.Output -match "${name}: skipped \(couldn't read CodeQL's default setup") "$($r.Changes -join '|') $($r.Output)"
    }

    # 3d. A default setup counts as configured only while it analyzes a language: one configured with none runs CodeQL on
    # no pull request, so a code-scanning rule would block every merge, and a switch to the extended suite, which names no
    # language, would set none up (ADR-0030).
    $r = Invoke-Baseline @('-Repo', 'oneLanguage')
    Check 'languages: a setup configured with a language gets the code-scanning rule and the switch, and the summary names the language' ((@($r.Body.rules.type) -contains 'code_scanning') -and (($r.Changes -join '|') -match [regex]::Escape('api -X PATCH repos/NCodeGroup/oneLanguage/code-scanning/default-setup -f query_suite=extended')) -and $r.Output.Contains("done: oneLanguage (main): create 'Protect main' with 0 required check(s), and a code-scanning rule (CodeQL's default setup analyzes actions); switch CodeQL from the default query suite to extended")) "$(@($r.Body.rules.type) -join ',') $($r.Changes -join '|') $($r.Output)"
    foreach ($name in 'noLanguage', 'noLanguageListed') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "languages: a setup configured with no language gets no code-scanning rule, and the run says why and how to add it ($name)" ((@($r.Body.rules.type) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and $r.Output.Contains("${name}: notice: CodeQL's default setup is configured but analyzes no language, so CodeQL would run on no pull request and a code-scanning rule would block every merge") -and $r.Output.Contains('a later run adds the rule once the setup lists one') -and $r.Output.Contains("${name}: CodeQL's default setup languages: not set (CodeQL supports no language GitHub finds in the repository, and it has no workflow file)") -and $r.Output.Contains("done: $name (main): create 'Protect main' with 0 required check(s), and no code-scanning rule (CodeQL's default setup analyzes no language)")) "$(@($r.Body.rules.type) -join ',') $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'noLanguage', '-WhatIf')
    Check 'languages: -WhatIf says why the rule is left out, and changes nothing' ($r.Changes.Count -eq 0 -and $r.Output.Contains("noLanguage: notice: CodeQL's default setup is configured but analyzes no language") -and $r.Output.Contains("would: noLanguage (main): create 'Protect main' with 0 required check(s), and no code-scanning rule (CodeQL's default setup analyzes no language)")) "$($r.Changes -join '|') $($r.Output)"
    # Such a setup gets the languages CodeQL supports in the repository, and is read again until it lists them.
    $r = Invoke-Baseline @('-Repo', 'setLanguages')
    $sent = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/setLanguages/code-scanning/default-setup' })
    Check 'languages: a setup configured with no language gets those CodeQL supports in the repository, and the ruleset its code-scanning rule in the same run' ($r.ExitCode -eq 0 -and $sent.Count -eq 1 -and $sent[0].method -eq 'PATCH' -and $sent[0].body.state -eq 'configured' -and (@($sent[0].body.languages) -join ',') -eq 'actions,csharp,javascript-typescript' -and (@($r.Body.rules.type) -contains 'code_scanning') -and $r.Output.Contains("setLanguages: CodeQL's default setup languages (actions, csharp, javascript-typescript): set; the setup analyzes actions, csharp, javascript-typescript") -and $r.Output -notmatch 'analyzes no language') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'setLanguagesNever')
    $r2 = Invoke-Baseline @('-Repo', 'setLanguagesRefused')
    Check 'languages: a setup that lists no language after every read, or whose change GitHub refuses, gets no code-scanning rule, and the run says why' ($r.ExitCode -eq 0 -and (@($r.Body.rules.type) -notcontains 'code_scanning') -and $r.Output.Contains("setLanguagesNever: CodeQL's default setup languages (python): sent, but the setup still lists no language") -and $r2.ExitCode -eq 0 -and (@($r2.Body.rules.type) -notcontains 'code_scanning') -and $r2.Output.Contains("setLanguagesRefused: CodeQL's default setup languages (go): not available (HTTP 403")) "$($r.Output) $($r2.Output)"
    $r = Invoke-Baseline @('-Repo', 'setLanguagesUnreadable')
    $r2 = Invoke-Baseline @('-Repo', 'setLanguagesList')
    $r3 = Invoke-Baseline @('-Repo', 'setLanguagesOther')
    Check 'languages: a repository whose languages can''t be read, or with none CodeQL supports, has its setup left as it is, and the run says why' ($r.Output.Contains("setLanguagesUnreadable: CodeQL's default setup languages: not set (couldn't read the repository's languages: HTTP 500") -and $r2.Output.Contains('an answer that is not a JSON object') -and $r3.Output.Contains("setLanguagesOther: CodeQL's default setup languages: not set (CodeQL supports no language") -and -not @(@($r.Changes) + @($r2.Changes) + @($r3.Changes) | Where-Object { $_ -like '*default-setup*' }).Count) "$($r.Output) $($r2.Output) $($r3.Output)"
    $r = Invoke-Baseline @('-Repo', 'setLanguagesNoWorkflows')
    Check 'languages: a repository whose workflows can''t be read has its setup left as it is, and the run says why' ($r.ExitCode -eq 0 -and $r.Output.Contains("setLanguagesNoWorkflows: CodeQL's default setup languages: not set (couldn't read the workflows") -and -not @($r.Changes | Where-Object { $_ -like '*default-setup*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'setLanguages', '-WhatIf')
    Check 'languages: -WhatIf names the languages it would set and changes nothing' ($r.Changes.Count -eq 0 -and $r.Output.Contains("setLanguages: CodeQL's default setup languages (actions, csharp, javascript-typescript): would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursSetLanguages')
    Check 'languages: a kept code-scanning rule on a setup with no language gets the languages set, and then no warning' ($r.ExitCode -eq 0 -and $r.Output.Contains("oursSetLanguages: CodeQL's default setup languages (ruby): set; the setup analyzes ruby") -and $r.Output -notmatch 'warning:' -and -not @($r.Bodies | Where-Object { $_.path -like '*/rulesets/101' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'noLanguageSwitch')
    Check 'languages: a setup configured with no language is not switched to the extended suite, which would set up no language' ($r.Body -and (@($r.Body.rules.type) -notcontains 'code_scanning') -and ($r.Changes -join '|') -notmatch 'default-setup' -and $r.Output -notmatch 'switch CodeQL' -and $r.Output.Contains("the setup's query suite is left as it is, since switching it would set up no language")) "$($r.Changes -join '|') $($r.Output)"

    # 3c. Invoke-HostApi is copied from workflow/Get-PlanState.ps1, which projects get on its own; the copies must match.
    $bodies = foreach ($file in (Join-Path $repoRoot 'tools/Set-RepositoryBaseline.ps1'), (Join-Path $repoRoot 'workflow/Get-PlanState.ps1')) {
        $ast = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-HostApi' }, $true)
        if ($fn) { $fn.Extent.Text -replace '\r\n', "`n" } else { '' }
    }
    Check 'copies: Invoke-HostApi is the same in Set-RepositoryBaseline.ps1 and Get-PlanState.ps1' ($bodies[0] -and $bodies[0] -eq $bodies[1]) 'the two functions differ, or one is missing'

    # 4. A branch other than main.
    $r = Invoke-Baseline @('-Repo', 'legacy')
    Check 'create: works for a default branch that is not main' (($r.Changes -join '|') -like '*BODY POST repos/NCodeGroup/legacy/rulesets*') ($r.Changes -join '|')

    # 5. Repositories left alone.
    # The default branch's ruleset and delete-branch-on-merge are left alone; the release tags ruleset and the security
    # settings still come, so a run brings a repository an older baseline protected up to date.
    $r = Invoke-Baseline @('-Repo', 'owned')
    Check 'alone: a default branch that already requires pull requests' (-not $r.Body -and ($r.Changes -join '|') -notmatch 'delete_branch_on_merge' -and $r.Output -match "owned: left alone \('main' already requires pull requests\)") "$($r.Changes -join '|') $($r.Output)"
    Check 'alone: a default branch that already requires pull requests still gets the release tags ruleset and the security settings' ($r.TagBody -and $r.Output -match "done: owned: create 'Protect release tags'" -and $r.Output -match 'owned: private vulnerability reporting: set') $r.Output
    $r = Invoke-Baseline @('-Repo', 'ours')
    Check 'alone: a repository that already has Protect main' (-not $r.Body -and ($r.Changes -join '|') -notmatch 'delete_branch_on_merge|rulesets/101' -and $r.Output -match "ours: left alone \(already has 'Protect main'\)") "$($r.Changes -join '|') $($r.Output)"
    Check 'alone: a repository that already has Protect main still gets the release tags ruleset and the security settings' ($r.TagBody -and $r.Output -match "done: ours: create 'Protect release tags'" -and $r.Output -match 'ours: secret scanning: set') $r.Output
    $r = Invoke-Baseline @('-Repo', 'tags')
    Check 'create: a tag ruleset does not count as protecting the default branch' (($r.Changes -join '|') -like '*BODY POST repos/NCodeGroup/tags/rulesets*' -and $r.Body) ($r.Changes -join '|')
    Check 'tags: a tag ruleset that refuses deletion but not update gets Protect release tags beside it' ($r.TagBody -and $r.Output -match "done: tags: create 'Protect release tags'") $r.Output
    $r = Invoke-Baseline @('-Repo', 'noPullRequest')
    Check 'create: a ruleset without a pull request rule does not count' (($r.Changes -join '|') -like '*BODY POST repos/NCodeGroup/noPullRequest/rulesets*') ($r.Changes -join '|')

    # 5b. Conversation resolution: a ruleset that requires pull requests but not resolved conversations gets the setting,
    # and nothing else in it changes.
    $r = Invoke-Baseline @('-Repo', 'ownedLoose', '-WhatIf')
    Check 'threads: -WhatIf changes nothing and says it would set it' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("ownedLoose: 'main': require every conversation resolved: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedLoose')
    $put = $r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/ownedLoose/rulesets/101' } | Select-Object -Last 1
    Check 'threads: a ruleset of the owner''s that requires pull requests gets only its rules sent, with every conversation required resolved' ($put -and (@($put.body.PSObject.Properties.Name) -join ',') -eq 'rules' -and (@($put.body.rules.type) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and ($put.body.rules | Where-Object type -eq 'pull_request').parameters.required_review_thread_resolution -eq $true -and $r.Output.Contains("ownedLoose: 'main': require every conversation resolved: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursLoose')
    $put = $r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursLoose/rulesets/101' } | Select-Object -Last 1
    Check 'threads: a Protect main ruleset without it gets the setting too' ($put -and (@($put.body.PSObject.Properties.Name) -join ',') -eq 'rules' -and ($put.body.rules | Where-Object type -eq 'pull_request').parameters.required_review_thread_resolution -eq $true -and $r.Output.Contains("oursLoose: 'Protect main': require every conversation resolved: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'looseRefused')
    Check 'threads: a refused change is reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("looseRefused: 'main': require every conversation resolved: not available (HTTP 403") -and $r.Output -notmatch 'FAILED' -and $r.TagBody) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedBare')
    Check 'threads: a pull request rule without parameters is reported and not written' ($r.ExitCode -eq 0 -and ($r.Changes -join '|') -notmatch 'rulesets/101' -and $r.TagBody -and $r.Output.Contains("ownedBare: 'owner rules': require every conversation resolved: not set (its pull request rule came without parameters")) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    foreach ($name in 'twoOwnedLoose', 'ownedThenOursLoose') {
        $r = Invoke-Baseline @('-Repo', $name)
        $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/*' })
        $sent = $puts.Count -eq 2 -and $puts[0].path -eq "repos/NCodeGroup/$name/rulesets/101" -and $puts[1].path -eq "repos/NCodeGroup/$name/rulesets/102"
        foreach ($put in $puts) { $sent = $sent -and (@($put.body.PSObject.Properties.Name) -join ',') -eq 'rules' -and ($put.body.rules | Where-Object type -eq 'pull_request').parameters.required_review_thread_resolution -eq $true }
        if ($name -eq 'twoOwnedLoose') {
            Check 'threads: every ruleset of the owner''s that requires pull requests gets the setting, in order' ($sent -and $r.Output.Contains("twoOwnedLoose: left alone ('owner rules' ") -and $r.Output.Contains("twoOwnedLoose: left alone ('team rules' ")) "$($r.Changes -join '|') $($r.Output)"
        }
        else {
            Check 'threads: a Protect main ruleset gets the setting beside one of the owner''s, and no ruleset is created' ($sent -and $r.Output.Contains("ownedThenOursLoose: 'Protect main': require every conversation resolved: set") -and -not $r.Body) "$($r.Changes -join '|') $($r.Output)"
        }
    }
    $r = Invoke-Baseline @('-Repo', 'owned')
    Check 'threads: a ruleset that has it already is not written' (($r.Changes -join '|') -notmatch 'rulesets/101') ($r.Changes -join '|')
    $staleLabel = "oursStaleLoose: 'Protect main': dismiss stale reviews on push"
    $r = Invoke-Baseline @('-Repo', 'oursStaleLoose')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursStaleLoose/rulesets/101' })
    $sp = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'stale: a Protect main ruleset without them gets dismissing stale reviews, and no last-push approval, in one PUT' ($puts.Count -eq 1 -and $sp.dismiss_stale_reviews_on_push -eq $true -and $sp.require_last_push_approval -ne $true -and $r.Output.Contains("${staleLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursStaleLoose', '-WhatIf')
    Check 'stale: -WhatIf sends nothing and says it would set them' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("${staleLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedStaleLoose')
    Check 'stale: a ruleset of the owner''s is not written for them' (($r.Changes -join '|') -notmatch 'rulesets/101') ($r.Changes -join '|')
    $r = Invoke-Baseline @('-Repo', 'ownedThenOursStaleLoose')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/*' })
    $sp = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'stale: a Protect main ruleset beside one of the owner''s gets dismissing stale reviews, and no last-push approval, and the owner''s ruleset is not written' ($puts.Count -eq 1 -and $puts[0].path -eq 'repos/NCodeGroup/ownedThenOursStaleLoose/rulesets/102' -and $sp.dismiss_stale_reviews_on_push -eq $true -and $sp.require_last_push_approval -ne $true) "$($r.Changes -join '|') $($r.Output)"

    # 6. -RequireChecks updates the ruleset the script made.
    $r = Invoke-Baseline @('-Repo', 'ours', '-RequireChecks', 'test')
    Check 'update: -RequireChecks changes the ruleset it made, in place' (($r.Changes -join '|') -like '*BODY PUT repos/NCodeGroup/ours/rulesets/101*') ($r.Changes -join '|')
    $r1 = Invoke-Baseline @('-Repo', 'oursBlocked', '-RequireChecks', 'test')
    $kp = ($r1.Body.rules | Where-Object type -eq 'pull_request').parameters
    $r4 = Invoke-Baseline @('-Repo', 'oursApproved', '-RequireChecks', 'test')
    $ap4 = ($r4.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'update: -RequireChecks turns off approval of the last push where no approval is required, and keeps it, and the count, where approvals are' (($kp.require_last_push_approval -eq $false) -and ($kp.required_approving_review_count -eq 0) -and ($kp.dismiss_stale_reviews_on_push -eq $true) -and ($kp.required_review_thread_resolution -eq $true) -and ($ap4.require_last_push_approval -eq $true) -and ($ap4.required_approving_review_count -eq 2)) "$($kp | ConvertTo-Json -Compress) $($ap4 | ConvertTo-Json -Compress)"
    $r3 = Invoke-Baseline @('-Repo', 'oursCodeOwner', '-RequireChecks', 'test')
    $cp = ($r3.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'update: -RequireChecks keeps code-owner review of the ruleset it made' ($cp.require_code_owner_review -eq $true) ($cp | ConvertTo-Json -Compress)
    Check 'last push: -RequireChecks run on a ruleset with last-push approval and no approval says it turns it off, with no notice' ($r1.Output.Contains('done: oursBlocked (main): update ''Protect main'' with 1 required check(s): test') -and $r1.Output.Contains(', and turns off approval of the last push, which blocks every merge while no approval is required') -and $r1.Output -notmatch 'notice:' -and $r4.Output -notmatch 'turns off') "$($r1.Output) $($r4.Output)"
    $r5 = Invoke-Baseline @('-Repo', 'oursApproved')
    Check 'last push: a Protect main that requires approvals keeps approval of the last push, and is not written' (($r5.Changes -join '|') -notmatch 'rulesets/101' -and $r5.Output -notmatch 'notice:|turn off') "$($r5.Changes -join '|') $($r5.Output)"
    # The setting is never turned on without an approval, and a ruleset with one approval or more keeps its setting, on or
    # off (ADR-0031): the boundary is between zero and one, on -RequireChecks and on a plain run.
    $r6 = Invoke-Baseline @('-Repo', 'oursApprovedOff', '-RequireChecks', 'test')
    $p6 = ($r6.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'last push: -RequireChecks on a ruleset with two required approvals and the setting off keeps both, and does not turn it on' ($p6.require_last_push_approval -eq $false -and $p6.required_approving_review_count -eq 2 -and $r6.Output -notmatch 'turns off|notice:') "$($p6 | ConvertTo-Json -Compress) $($r6.Output)"
    $r7 = Invoke-Baseline @('-Repo', 'oursOneApproval', '-RequireChecks', 'test')
    $p7 = ($r7.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'last push: -RequireChecks on a ruleset with one required approval and the setting on keeps both' ($p7.require_last_push_approval -eq $true -and $p7.required_approving_review_count -eq 1 -and $r7.Output -notmatch 'turns off|notice:') "$($p7 | ConvertTo-Json -Compress) $($r7.Output)"
    $r8 = Invoke-Baseline @('-Repo', 'oursOneApprovalOff', '-RequireChecks', 'test')
    $p8 = ($r8.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'last push: -RequireChecks on a ruleset with one required approval and the setting off does not turn it on' ($p8.require_last_push_approval -eq $false -and $p8.required_approving_review_count -eq 1) "$($p8 | ConvertTo-Json -Compress)"
    foreach ($name in 'oursOneApproval', 'oursOneApprovalOff', 'oursApprovedOff') {
        $r9 = Invoke-Baseline @('-Repo', $name)
        Check "last push: a plain run on $name writes no ruleset and prints no notice or turn-off" (-not @($r9.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/*' }).Count -and ($r9.Changes -join '|') -notmatch "$name/rulesets/101" -and $r9.Output -notmatch 'notice:|turn off|turns off') "$($r9.Changes -join '|') $($r9.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'oursUpdate', '-RequireChecks', 'test')
    $scan = @(($r.Body.rules | Where-Object type -eq 'code_scanning').parameters.code_scanning_tools)
    $r2 = Invoke-Baseline @('-Repo', 'oursWithoutCodeQL', '-RequireChecks', 'test')
    Check 'update: a ruleset with a code-scanning rule keeps it, whatever the default setup says (advanced setup runs CodeQL too)' ((@($r2.Body.rules.type) -contains 'code_scanning') -and $r2.Output -match 'keeps its code-scanning rule') "$(@($r2.Body.rules.type) -join ',') $($r2.Output)"
    $r3 = Invoke-Baseline @('-Repo', 'oursCodeQL404', '-RequireChecks', 'test')
    Check 'update: a 404 from the CodeQL setup doesn''t touch the rule a ruleset has' ((@($r3.Body.rules.type) -contains 'code_scanning') -and $r3.Output -match 'keeps its code-scanning rule') "$(@($r3.Body.rules.type) -join ',') $($r3.Output)"
    Check 'update: a ruleset without a code-scanning rule gets one, with the baseline thresholds' (($scan.Count -eq 1) -and ($scan[0].alerts_threshold -eq 'errors_and_warnings') -and ($scan[0].security_alerts_threshold -eq 'all')) (@($r.Body.rules.type) -join ',')

    # 6c. Where code-review.yml passes approve: true, an earlier run's Protect main gets the approval too (ADR-0022).
    $approveLabel = "oursApprover: 'Protect main': require at least one approval, of the last push"
    $r = Invoke-Baseline @('-Repo', 'oursApprover')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursApprover/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approval: an earlier Protect main gets one approval, of the last push, in one PUT' ($puts.Count -eq 1 -and $ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $ap.dismiss_stale_reviews_on_push -eq $true -and $r.Output.Contains("${approveLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursApprover', '-WhatIf')
    Check 'approval: -WhatIf sends nothing and says it would set: require at least one approval, of the last push' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("${approveLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursBlockedApprover')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursBlockedApprover/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approval: a Protect main with last-push approval and no approval gets one approval, and no notice, and the output never says it turns last-push approval off' ($puts.Count -eq 1 -and $ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $r.Output -notmatch 'notice:|turn off' -and $r.Output.Contains("oursBlockedApprover: 'Protect main': require at least one approval, of the last push: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursBlockedApprover', '-RequireChecks', 'test')
    $ap = ($r.Body.rules | Where-Object type -eq 'pull_request').parameters
    Check 'approval: -RequireChecks on that ruleset ends at one approval with last-push approval on, and says nothing about turning it off' ($ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $r.Output -notmatch 'turn off|turns off|notice:') "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedApprover')
    Check 'approval: a ruleset of the owner''s is not written for the approval' (($r.Changes -join '|') -notmatch 'rulesets/101' -and -not @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/101' }).Count) "$($r.Changes -join '|') $($r.Output)"

    # 6d. One person with write access: no approval and no approval of the last push, even with approve: true (ADR-0034).
    $soleLabel = "'Protect main': require no approval and no approval of the last push, which block every merge while one person has write access"
    $r = Invoke-Baseline @('-Repo', 'soleApprover')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: one writer and approve: true create the ruleset with no approval, no last-push approval and stale reviews dismissed, and say why' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $ap.dismiss_stale_reviews_on_push -eq $true -and $r.Output.Contains('soleApprover: code-review.yml passes approve: true, but one person has write access') -and $r.Output -notmatch 'one required approval') "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $log = if (Test-Path -LiteralPath $calls) { @(Get-Content -LiteralPath $calls) } else { @() }
    Check 'writers: the script reads who can write' ($log -contains 'api --include repos/NCodeGroup/soleApprover/collaborators?affiliation=all&permission=push&per_page=100') ($log -join '|')
    $r = Invoke-Baseline @('-Repo', 'soleApprover', '-WhatIf')
    Check 'writers: -WhatIf with one writer writes nothing and shows no approval' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("would: soleApprover (main): create 'Protect main'") -and $r.Output -notmatch 'one required approval') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOursApproved')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/soleOursApproved/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: lower: a plain run turns off both in one PUT of its rules alone, and says so' ($puts.Count -eq 1 -and (@($puts[0].body.PSObject.Properties.Name) -join ',') -eq 'rules' -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $ap.dismiss_stale_reviews_on_push -eq $true -and $ap.required_review_thread_resolution -eq $true -and $r.Output.Contains("soleOursApproved: ${soleLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOursApproved', '-WhatIf')
    Check 'writers: lower: -WhatIf says it would set, and writes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("soleOursApproved: ${soleLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOursTwo')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/soleOursTwo/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: lower: two required approvals without approve: true are lowered too' ($puts.Count -eq 1 -and $ap.required_approving_review_count -eq 0) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOursRefused')
    Check 'writers: lower: a refused change is reported with the command, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("soleOursRefused: ${soleLabel}: not available (HTTP 403") -and $r.TagBody -and $r.Output.Contains("soleOursRefused: notice: 'Protect main' requires an approval while one person has write access") -and $r.Output.Contains('GitHub refused the change, so it still requires one')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOursApproved', '-RequireChecks', 'test')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: -RequireChecks writes the ruleset with neither, and says so' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $r.Output.Contains("done: soleOursApproved (main): update 'Protect main' with 1 required check(s): test") -and $r.Output.Contains(', and requires no approval and no approval of the last push, which block every merge while one person has write access')) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    # A ruleset of the owner's loses both too, the rest of it kept, and a refusal prints the notice (ADR-0926).
    $ownedSoleLabel = "'owner rules': require no approval and no approval of the last push, which block every merge while one person has write access"
    $r = Invoke-Baseline @('-Repo', 'soleOwned')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/soleOwned/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: owner''s: a ruleset of the owner''s that requires an approval has both turned off in one PUT of its rules alone, and says so' ($puts.Count -eq 1 -and (@($puts[0].body.PSObject.Properties.Name) -join ',') -eq 'rules' -and (@($puts[0].body.rules.type) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $ap.dismiss_stale_reviews_on_push -eq $true -and $ap.required_review_thread_resolution -eq $true -and $r.Output.Contains("soleOwned: ${ownedSoleLabel}: set") -and $r.Output -notmatch "notice: 'owner rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOwned', '-WhatIf')
    Check 'writers: owner''s: -WhatIf says it would turn both off in a ruleset of the owner''s, and writes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("soleOwned: ${ownedSoleLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleOwnedRefused')
    Check 'writers: owner''s: a refused change to a ruleset of the owner''s prints the notice with the command, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("soleOwnedRefused: ${ownedSoleLabel}: not available (HTTP 403") -and $r.Output.Contains("soleOwnedRefused: notice: 'owner rules' requires an approval while one person has write access") -and $r.Output.Contains('GitHub refused the change, so it still requires one') -and $r.Output.Contains('gh api -X PUT repos/NCodeGroup/soleOwnedRefused/rulesets/101 --input -')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'twoOwnedApproval')
    Check 'writers: with two writers a ruleset of the owner''s that requires an approval gets no notice' ($r.Output -notmatch 'requires an approval while one person') $r.Output
    # A ruleset of the owner's keeps the approval it requires and its approval of the last push where someone can still
    # give the approval: every PUT it gets leaves both as they were, and the run never says it lowers or turns off
    # either (ADR-0926).
    $keepsApprovals = {
        param($Run, [string]$Repo, [bool]$LastPush)
        $puts = @($Run.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq "repos/NCodeGroup/$Repo/rulesets/101" })
        $lowered = @($puts | Where-Object {
            $p = ($_.body.rules | Where-Object type -eq 'pull_request').parameters
            $p.required_approving_review_count -ne 1 -or $p.require_last_push_approval -ne $LastPush })
        $Run.ExitCode -eq 0 -and -not $lowered.Count -and $Run.Output -notmatch 'require no approval|turn off approval of the last push'
    }
    Check 'writers: owner''s: with two writers a ruleset of the owner''s that requires an approval keeps it, and approval of the last push as it was' (& $keepsApprovals $r 'twoOwnedApproval' $false) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'twoOwnedLastPush')
    Check 'writers: owner''s: with two writers a ruleset of the owner''s that requires an approval and approval of the last push keeps both' (& $keepsApprovals $r 'twoOwnedLastPush' $true) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'unreadableOwned')
    Check 'writers: owner''s: a collaborators list it can''t read lowers no approval in a ruleset of the owner''s, and is named' ((& $keepsApprovals $r 'unreadableOwned' $true) -and $r.Output.Contains("unreadableOwned: couldn't read who has write access (HTTP 403")) "$($r.Changes -join '|') $($r.Output)"
    # 6e. NCode Review's approver app is set up: one approval, of the last push, with one writer too (ADR-0036).
    $r = Invoke-Baseline @('-Repo', 'approverSole')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approver: one writer, the input and the secret create the ruleset with one approval, of the last push' ($r.Body -and $ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $ap.dismiss_stale_reviews_on_push -eq $true -and $r.Output.Contains('approverSole: NCode Review approves as the NCode Review Approver') -and $r.Output -notmatch 'but one person has write access') "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'approverWritersUnreadable')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approver: a collaborators list it can''t read still gets one approval, of the last push, where the approver is set up' ($r.Body -and $ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $r.Output.Contains("approverWritersUnreadable: couldn't read who has write access (HTTP 403")) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'approverSoleOurs')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/approverSoleOurs/rulesets/101' })
    $ap = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approver: an earlier Protect main that requires none is raised to one approval, of the last push' ($puts.Count -eq 1 -and $ap.required_approving_review_count -eq 1 -and $ap.require_last_push_approval -eq $true -and $r.Output -notmatch 'no approval and no approval') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'approverNoSecret')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approver: the input without the secret requires no approval, and names Enable-CodeReview.ps1' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $r.Output.Contains('approverNoSecret: code-review.yml passes approver-private-key, but its code-review environment has no NCODE_REVIEW_APPROVER_PRIVATE_KEY') -and $r.Output.Contains('Enable-CodeReview.ps1 -ApproverPrivateKeyPath')) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'approverSecretFails')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'approver: a secret read that fails is named, and the ruleset requires no approval' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $r.Output.Contains('approverSecretFails: code-review.yml passes approver-private-key, but HTTP 500')) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleApprover')
    Check 'approver: approve: true without the input keeps the one-writer behavior' ($r.Output.Contains('(the template''s ADR-0034 and ADR-0036)') -and $r.Output -notmatch 'NCode Review Approver') $r.Output
    $r = Invoke-Baseline @('-Repo', 'writersNone')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: an empty collaborators list counts as one writer: no approval, even with approve: true' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $r.Output.Contains('writersNone: code-review.yml passes approve: true, but one person has write access')) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleWithBot')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: a bot with write access is not counted, so one person and a bot are one writer' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $ap.require_last_push_approval -eq $false -and $r.Output.Contains('soleWithBot: code-review.yml passes approve: true, but one person has write access')) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'writersNotJson')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'writers: an answer that is not JSON is named, and the ruleset gets no approval' ($r.Body -and $ap.required_approving_review_count -eq 0 -and $r.Output.Contains("writersNotJson: couldn't read who has write access (an answer that is not JSON)")) "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'writersUnreadable')
    $ap = if ($r.Body) { ($r.Body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    $unreadableNew = $r.Body -and $ap.required_approving_review_count -eq 0 -and $r.Output.Contains("writersUnreadable: couldn't read who has write access (HTTP 403")
    $unreadableNewDetail = "$($ap | ConvertTo-Json -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'writersUnreadableOurs')
    Check 'writers: a list it can''t read is named, a new ruleset gets no approval, and an earlier one keeps its approvals' ($unreadableNew -and -not @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/101' }).Count) "$unreadableNewDetail $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleApprover')
    $r2 = Invoke-Baseline @('-Repo', 'soleAlerts')
    $patches = @($r2.Changes | Where-Object { $_ -like '*soleAlerts/code-scanning/alerts/*' })
    Check 'Scorecard: a public repository with one writer gets the alerts one person can''t clear dismissed, and the run names each one' ($r2.ExitCode -eq 0 -and $patches.Count -eq 2 -and $patches[0] -like '*alerts/3 -f state=dismissed*' -and $patches[1] -like '*alerts/8 -f state=dismissed*' -and $r2.Output.Contains("soleAlerts: Scorecard alerts one person can't clear: alert #3 (Branch-Protection): dismissed") -and $r2.Output.Contains('alert #8 (Contributors): dismissed') -and $r2.Output -notmatch 'notice: one person has write access') "$($r2.Changes -join '|') $($r2.Output)"
    $r2 = Invoke-Baseline @('-Repo', 'soleAlerts', '-WhatIf')
    Check 'Scorecard: a run with nothing to dismiss reads already set, and -WhatIf names what it would dismiss and dismisses nothing' ($r.Output.Contains("soleApprover: Scorecard alerts one person can't clear: already set") -and $r2.Changes.Count -eq 0 -and $r2.Output.Contains('alert #3 (Branch-Protection): would dismiss') -and $r2.Output.Contains('alert #8 (Contributors): would dismiss')) "$($r.Output) $($r2.Changes -join '|') $($r2.Output)"
    $r = Invoke-Baseline @('-Repo', 'soleAlertsUnreadable')
    $r2 = Invoke-Baseline @('-Repo', 'soleAlertsRefused')
    Check 'Scorecard: a dismissal GitHub refuses, or alerts it can''t read, is reported and doesn''t fail the run' ($r.ExitCode -eq 0 -and $r.Output.Contains("soleAlertsUnreadable: Scorecard alerts one person can't clear: not available (NCodeGroup/soleAlertsUnreadable: couldn't read its open Scorecard alerts") -and $r2.ExitCode -eq 0 -and $r2.Output.Contains("soleAlertsRefused: Scorecard alerts one person can't clear: not available (NCodeGroup/soleAlertsRefused: alert #3 (Branch-Protection): not dismissed")) "$($r.ExitCode) $($r.Output) $($r2.ExitCode) $($r2.Output)"
    $r = Invoke-Baseline @('-Repo', 'solePrivate')
    $privateOutput = $r.Output
    $r = Invoke-Baseline @('-Repo', 'fresh')
    Check 'Scorecard: a private repository with one writer, and a public one with two, get no dismissal' (-not $privateOutput.Contains('Scorecard alerts') -and -not $r.Output.Contains('Scorecard alerts')) "$privateOutput $($r.Output)"

    # 6b. Approval of the last push with no required approval waits for a reviewer other than the pusher, and GitHub never
    # lets an author approve their own pull request, so with one maintainer it blocks every merge (#385; NCodeGroup/docs on
    # 2026-11-16 stayed BLOCKED with every check green and every thread resolved until it was unticked). The script turns it
    # off in its own Protect main ruleset and in a ruleset of the owner's, and says so (ADR-0031 and ADR-0926).
    $blockedLabel = "oursBlocked: 'Protect main': turn off approval of the last push, which blocks every merge while no approval is required"
    $r = Invoke-Baseline @('-Repo', 'oursBlocked')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursBlocked/rulesets/101' })
    $lp = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'last push: Protect main with last-push approval and no approval gets it turned off, in one PUT of its rules alone, and says so' ($puts.Count -eq 1 -and (@($puts[0].body.PSObject.Properties.Name) -join ',') -eq 'rules' -and (@($puts[0].body.rules.type) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and $lp.require_last_push_approval -eq $false -and $lp.required_approving_review_count -eq 0 -and $lp.dismiss_stale_reviews_on_push -eq $true -and $lp.required_review_thread_resolution -eq $true -and $r.Output.Contains("${blockedLabel}: set") -and $r.Output -notmatch 'notice:') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursBlocked', '-WhatIf')
    Check 'last push: -WhatIf writes nothing and says it would turn off approval of the last push' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("${blockedLabel}: would set") -and $r.Output -notmatch 'notice:') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursBlockedLoose')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/oursBlockedLoose/rulesets/101' })
    $lp = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'last push: with conversations and stale reviews loose too, one PUT sets all three' ($puts.Count -eq 1 -and $lp.require_last_push_approval -eq $false -and $lp.required_review_thread_resolution -eq $true -and $lp.dismiss_stale_reviews_on_push -eq $true -and $r.Output.Contains("oursBlockedLoose: 'Protect main': require every conversation resolved, and dismiss stale reviews on push, and turn off approval of the last push, which blocks every merge while no approval is required: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursBlockedRefused')
    Check 'last push: a refused change is reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("oursBlockedRefused: 'Protect main': turn off approval of the last push, which blocks every merge while no approval is required: not available (HTTP 403") -and $r.TagBody) "$($r.ExitCode) $($r.Output)"
    $line = ($r.Output -split "`r?`n" | Where-Object { $_ -like "*oursBlockedRefused: notice: 'Protect main' requires approval of the last push*" } | Select-Object -First 1)
    $cmd = $line -replace '^.*, or run: ', ''
    $parseErrors = $null
    $null = [Management.Automation.Language.Parser]::ParseInput("$cmd", [ref]$null, [ref]$parseErrors)
    Check 'last push: a refused change also prints the notice, saying GitHub refused it, with a command that parses and names the ruleset' ($line -and $line.Contains('GitHub refused the change, so it is still on') -and $cmd -ne $line -and -not $parseErrors.Count -and $cmd.Contains('repos/NCodeGroup/oursBlockedRefused/rulesets/101')) "$line $($parseErrors -join '; ')"
    $r = Invoke-Baseline @('-Repo', 'ownedThenOursBlocked')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/*' })
    $lps = @($puts | ForEach-Object { ($_.body.rules | Where-Object type -eq 'pull_request').parameters.require_last_push_approval })
    Check 'last push: owner''s: beside a Protect main, both rulesets have it turned off, each in a PUT of its own, with no notice' ($puts.Count -eq 2 -and (@($puts.path) -join ',') -eq 'repos/NCodeGroup/ownedThenOursBlocked/rulesets/101,repos/NCodeGroup/ownedThenOursBlocked/rulesets/102' -and (@($lps) -join ',') -eq 'False,False' -and $r.Output -notmatch "notice: '(owner rules|Protect main)'") "$($r.Changes -join '|') $($r.Output)"
    $ownedBlockedLabel = "ownedBlocked: 'owner rules': turn off approval of the last push, which blocks every merge while no approval is required"
    $r = Invoke-Baseline @('-Repo', 'ownedBlocked')
    $puts = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/ownedBlocked/rulesets/101' })
    $lp = if ($puts.Count) { ($puts[-1].body.rules | Where-Object type -eq 'pull_request').parameters } else { $null }
    Check 'last push: owner''s: a ruleset of the owner''s has it turned off in one PUT of its rules alone, and says so' ($puts.Count -eq 1 -and (@($puts[0].body.PSObject.Properties.Name) -join ',') -eq 'rules' -and (@($puts[0].body.rules.type) -join ',') -eq 'deletion,non_fast_forward,pull_request' -and $lp.require_last_push_approval -eq $false -and $lp.required_approving_review_count -eq 0 -and $r.Output.Contains("${ownedBlockedLabel}: set") -and $r.Output -notmatch "notice: 'owner rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedBlocked', '-WhatIf')
    Check 'last push: owner''s: -WhatIf says it would turn it off in a ruleset of the owner''s, and writes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("${ownedBlockedLabel}: would set") -and $r.Output -notmatch "notice: 'owner rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedBlockedRefused')
    $line = ($r.Output -split "`r?`n" | Where-Object { $_ -like "*ownedBlockedRefused: notice: 'owner rules' requires approval of the last push*" } | Select-Object -First 1)
    $cmd = $line -replace '^.*, or run: ', ''
    $parseErrors = $null
    $null = [Management.Automation.Language.Parser]::ParseInput("$cmd", [ref]$null, [ref]$parseErrors)
    Check 'last push: owner''s: a refused change to a ruleset of the owner''s prints the notice, with a command that parses and names it' ($r.ExitCode -eq 0 -and $r.Output.Contains("ownedBlockedRefused: 'owner rules': turn off approval of the last push, which blocks every merge while no approval is required: not available (HTTP 403") -and $line -and $line.Contains('GitHub refused the change, so it is still on') -and $cmd -ne $line -and -not $parseErrors.Count -and $cmd.Contains('repos/NCodeGroup/ownedBlockedRefused/rulesets/101')) "$line $($parseErrors -join '; ') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedBlockedApprover')
    Check 'last push: owner''s: a ruleset of the owner''s keeps it, with no notice, where code-review.yml approves and a second person can write' (-not @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/101' }).Count -and $r.Output -notmatch "notice: 'owner rules'" -and $r.Output -notmatch 'turn off approval of the last push') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ours')
    Check 'last push: a ruleset without last-push approval prints no notice' ($r.Output -notmatch 'notice:') $r.Output

    # 6a. A ruleset that already has a code-scanning rule: its repository's suite is reported, never switched.
    $r = Invoke-Baseline @('-Repo', 'oursScanDefault')
    Check 'suite: a Protect main with a code-scanning rule is left alone, and its suite is not switched' ($r.Output -match "oursScanDefault: left alone \(already has 'Protect main'\)" -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/101') "$($r.Changes -join '|') $($r.Output)"
    Check 'suite: the notice says which suite the setup runs and how to switch it by hand' ($r.Output.Contains("oursScanDefault: notice: CodeQL's default setup runs the default query suite, not the extended one") -and $r.Output.Contains('gh api -X PATCH repos/NCodeGroup/oursScanDefault/code-scanning/default-setup -f query_suite=extended') -and $r.Output.Contains('may then block merges on them')) $r.Output
    Check 'suite: the notice doesn''t stop the release tags ruleset or the security settings' ($r.TagBody -and $r.Output -match 'oursScanDefault: secret scanning: set') $r.Output
    $r = Invoke-Baseline @('-Repo', 'oursScanDefault', '-WhatIf')
    Check 'suite: -WhatIf prints the notice too, and changes nothing' ($r.Changes.Count -eq 0 -and $r.Output.Contains('oursScanDefault: notice:')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursScanExtended')
    Check 'suite: no notice when the setup already runs the extended suite' ($r.Output -notmatch 'notice:' -and ($r.Changes -join '|') -notmatch 'default-setup') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursScanUnreported')
    Check 'suite: a setup that names no suite gets the notice' ($r.Output.Contains('oursScanUnreported: notice: CodeQL''s default setup runs a query suite it did not report') -and ($r.Changes -join '|') -notmatch 'default-setup') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursScanUnreadable')
    Check 'suite: a setup it can''t read is reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("oursScanUnreadable: couldn't read CodeQL's default setup to check its languages and query suite (HTTP 403)") -and $r.Output -notmatch 'FAILED' -and $r.TagBody) "$($r.ExitCode) $($r.Output)"
    foreach ($case in @(@('oursScanNoResponse', 'no response'), @('oursScanNotJson', 'an answer that is not JSON'))) {
        $r = Invoke-Baseline @('-Repo', $case[0])
        Check "suite: a setup read that gets $($case[1]) is reported with that reason, and the run goes on" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case[0]): couldn't read CodeQL's default setup to check its languages and query suite ($($case[1]))") -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/101' -and $r.TagBody) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'oursScanLoose', '-RequireChecks', 'test')
    $scan = @(($r.Body.rules | Where-Object type -eq 'code_scanning').parameters.code_scanning_tools)
    Check 'suite: -RequireChecks keeps the ruleset''s own code-scanning thresholds and doesn''t switch the suite' ((($r.Changes -join '|') -like '*BODY PUT repos/NCodeGroup/oursScanLoose/rulesets/101*') -and ($r.Changes -join '|') -notmatch 'default-setup' -and ($scan.Count -eq 1) -and ($scan[0].alerts_threshold -eq 'errors') -and ($scan[0].security_alerts_threshold -eq 'high_or_higher') -and $r.Output.Contains('oursScanLoose: notice:')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursWithoutCodeQL', '-RequireChecks', 'test')
    $r2 = Invoke-Baseline @('-Repo', 'oursCodeQL404', '-RequireChecks', 'test')
    Check 'suite: no notice where the default setup is not configured or not found' ($r.Output -notmatch "notice:|couldn't read CodeQL" -and $r2.Output -notmatch "notice:|couldn't read CodeQL") "$($r.Output) $($r2.Output)"

    # A kept code-scanning rule waits for CodeQL's results, which a setup that analyzes no language never sends, so every
    # pull request stays blocked: the warning says so and names both fixes, and the rule stays, since an update never
    # removes it (ADR-0030).
    $warning = "warning: CodeQL's default setup is configured but analyzes no language, so CodeQL runs on no pull request and the code-scanning rule in 'Protect main' waits for its results forever: every pull request stays blocked until the setup lists a language,"
    $fixes = "which the line on its languages above is about, or the code-scanning rule is removed from 'Protect main', which this script never does."
    $r = Invoke-Baseline @('-Repo', 'oursScanNoLanguage')
    Check 'languages: a kept code-scanning rule on a setup with no language gets the warning, which names both fixes, in place of the suite notice, and nothing is written' ($r.ExitCode -eq 0 -and $r.Output.Contains("oursScanNoLanguage: $warning $fixes") -and $r.Output -notmatch 'oursScanNoLanguage: notice:' -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/101' -and $r.TagBody) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursScanNoLanguage', '-RequireChecks', 'test')
    Check 'languages: -RequireChecks keeps the rule on a setup with no language, warns, and doesn''t switch the suite' ((@($r.Body.rules.type) -contains 'code_scanning') -and (($r.Changes -join '|') -like '*BODY PUT repos/NCodeGroup/oursScanNoLanguage/rulesets/101*') -and ($r.Changes -join '|') -notmatch 'default-setup' -and $r.Output.Contains("oursScanNoLanguage: $warning")) "$(@($r.Body.rules.type) -join ',') $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'oursScanNoLanguage', '-WhatIf')
    Check 'languages: -WhatIf prints the warning too, and changes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("oursScanNoLanguage: $warning")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedThenOursScanNoLanguage')
    Check 'languages: a Protect main beside a ruleset of the owner''s gets the warning too, and neither ruleset is written' ($r.Output.Contains("ownedThenOursScanNoLanguage: $warning") -and -not @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -like '*/rulesets/*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    # Where CodeQL runs through the repository's own workflow, default setup reads as not configured: a kept rule there
    # waits for results that do come, so it gets no warning.
    foreach ($arguments in @(@('-Repo', 'oursWithoutCodeQL'), @('-Repo', 'oursWithoutCodeQL', '-RequireChecks', 'test'))) {
        $r = Invoke-Baseline $arguments
        Check "languages: a kept code-scanning rule on a setup that is not configured, and lists no language, gets no warning ($($arguments -join ' '))" ($r.ExitCode -eq 0 -and $r.Output -match 'oursWithoutCodeQL' -and $r.Output -notmatch 'warning:|analyzes no language') $r.Output
    }
    $r = Invoke-Baseline @('-Repo', 'oursScanOtherToolNoLanguage')
    Check 'languages: a kept code-scanning rule that requires another tool alone gets no warning, and no suite notice, on a setup with no language' ($r.ExitCode -eq 0 -and $r.Output -match "oursScanOtherToolNoLanguage: left alone" -and $r.Output -notmatch 'oursScanOtherToolNoLanguage: (warning|notice):' -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/101') "$($r.Changes -join '|') $($r.Output)"

    # Beside a ruleset of the owner's, a Protect main with a code-scanning rule gets the suite notice and the line for a
    # setup it can't read, as it does alone, and nothing is written for it.
    $r = Invoke-Baseline @('-Repo', 'ownedThenOursScanDefault')
    Check 'suite: a Protect main beside a ruleset of the owner''s gets the suite notice, and no ruleset or default setup is written' ($r.ExitCode -eq 0 -and $r.Output.Contains("ownedThenOursScanDefault: notice: CodeQL's default setup runs the default query suite, not the extended one") -and $r.Output -notmatch 'warning:' -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/10[12]' -and -not @($r.Bodies | Where-Object { $_.path -like '*/rulesets*' -and $_.body.name -ne 'Protect release tags' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ownedThenOursScanUnreadable')
    Check 'suite: a Protect main beside a ruleset of the owner''s on a setup it can''t read is reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("ownedThenOursScanUnreadable: couldn't read CodeQL's default setup to check its languages and query suite (HTTP 403)") -and $r.Output -notmatch 'FAILED' -and ($r.Changes -join '|') -notmatch 'default-setup|rulesets/10[12]' -and $r.TagBody) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"

    # 6b. -RequireChecks auto requires the checks that passed on the latest merged pull request.
    $r = Invoke-Baseline @('-Repo', 'autoChecks', '-RequireChecks', 'auto', '-WhatIf')
    Check 'auto: -WhatIf changes nothing' ($r.Changes.Count -eq 0) ($r.Changes -join '|')
    Check 'auto: -WhatIf lists the checks that passed on the latest merged pull request, Commit attribution among them' ($r.Output -match [regex]::Escape('autoChecks: pull request #9 passed: build-and-test, Commit attribution, flaky;') -and $r.Output -match [regex]::Escape("would: autoChecks (main): create 'Protect main' with 3 required check(s): build-and-test, Commit attribution, flaky")) $r.Output
    Check 'auto: -WhatIf prints the command that names them' ($r.Output -match [regex]::Escape("-Repo 'NCodeGroup/autoChecks' -RequireChecks 'build-and-test,Commit attribution,flaky'")) $r.Output
    Check 'auto: -WhatIf says the checks come from one pull request and a path-filtered job would block others' ($r.Output -match [regex]::Escape('autoChecks: these checks come from one pull request. A job whose workflow has paths or branches filters')) $r.Output
    foreach ($leftOut in "Code review (advice the person who merges waits for, as the template's ADR-0019 records)", 'CodeQL (the code-scanning rule covers it)', 'Analyze (csharp) (the code-scanning rule covers it)', 'Analyze (python) (the code-scanning rule covers it)', 'review (ran on pull_request_target, not pull_request)', 'deploy (ran on push, not pull_request)', 'orphan (no workflow run on the commit says what ran it)', 'external (reported by other-ci, not GitHub Actions)', 'lint (skipped)', 'docs (neutral)', 'broken (failure)', 'slow (in_progress)') {
        Check "auto: leaves out $leftOut" ($r.Output -match ('left out: .*' + [regex]::Escape($leftOut))) $r.Output
    }
    Check 'auto: reads the latest merged pull request, not an older one' ($r.Output -notmatch 'old-job') $r.Output
    $r = Invoke-Baseline @('-Repo', 'autoPaged', '-RequireChecks', 'auto', '-WhatIf')
    Check 'auto: reads every page of closed pull requests to find the latest merged one' ($r.Output -match [regex]::Escape('autoPaged: pull request #30 passed: paged-build;')) $r.Output

    # The printed command has to run as it is: parse it, and read back the script path and the names it passes.
    $r = Invoke-Baseline @('-Repo', 'oddNames', '-RequireChecks', 'auto', '-WhatIf')
    $p = Read-PrintedCommand $r.Output
    Check 'auto: the printed command parses, with the script path quoted' (-not $p.Errors.Count -and $p.Command.InvocationOperator -eq 'Ampersand' -and $p.Path -and [IO.Path]::GetFullPath($p.Path) -eq [IO.Path]::GetFullPath($script)) $p.Line
    Check 'auto: the printed command passes a name with a quote as it is' ($p.Named -eq "it's fine,plain") "$($p.Named) | $($p.Line)"
    Check 'auto: a name with a comma is left out of the command, and listed' ($r.Output -match [regex]::Escape('left out of that command, since -RequireChecks splits a name at its comma: a, b')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'oddNames', '-RequireChecks', 'auto')
    $checks = $r.Body.rules | Where-Object type -eq 'required_status_checks'
    Check 'auto: applied, a name with a quote or a comma is required as one check, as it is' ((@($checks.parameters.required_status_checks.context) -join '|') -eq "a, b|it's fine|plain") ($checks | ConvertTo-Json -Depth 6 -Compress)

    # The run prints a curly quote, so its output is read as UTF-8, also from a Windows console.
    $encoding = [Console]::OutputEncoding
    try {
        try { [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false) } catch { Write-Verbose "Couldn't set the console's output encoding: $_" }
        $r = Invoke-Baseline @('-Repo', 'curlyName', '-RequireChecks', 'auto', '-WhatIf')
    }
    finally { try { [Console]::OutputEncoding = $encoding } catch { Write-Verbose "Couldn't restore the console's output encoding: $_" } }
    $p = Read-PrintedCommand $r.Output
    $curly = "it$([char]0x2019)s curly"
    Check 'auto: the printed command doubles a curly quote and passes the name as it is' ((-not $p.Errors.Count) -and $p.Line.Contains("it$([char]0x2019)$([char]0x2019)s curly") -and ($p.Named -eq "$curly,plain")) "$($p.Named) | $($p.Line)"

    $r = Invoke-Baseline @('-Repo', 'autoChecks', '-RequireChecks', 'auto')
    $checks = $r.Body.rules | Where-Object type -eq 'required_status_checks'
    Check 'auto: requires exactly the checks that passed, reported by GitHub Actions' ((@($checks.parameters.required_status_checks.context) -join ',') -eq 'build-and-test,Commit attribution,flaky' -and (@($checks.parameters.required_status_checks.integration_id | Select-Object -Unique) -join ',') -eq '15368') ($checks | ConvertTo-Json -Depth 6 -Compress)
    Check 'auto: creates the ruleset and says so' (($r.Changes -join '|') -like '*BODY POST repos/NCodeGroup/autoChecks/rulesets*' -and $r.Output -match 'done: autoChecks') $r.Output
    Check 'auto: an applied run says the checks come from one pull request too' ($r.Output -match [regex]::Escape('autoChecks: these checks come from one pull request.')) $r.Output

    $r = Invoke-Baseline @('-Repo', 'oursAuto', '-RequireChecks', 'auto')
    $checks = $r.Body.rules | Where-Object type -eq 'required_status_checks'
    Check 'auto: updates the ruleset it made, in place' (($r.Changes -join '|') -like '*BODY PUT repos/NCodeGroup/oursAuto/rulesets/101*' -and (@($checks.parameters.required_status_checks.context) -join ',') -eq 'build-and-test,Commit attribution,flaky') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'noMergedPull', '-RequireChecks', 'auto')
    Check 'auto: a repository with no merged pull request is skipped, with a clear message' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape('noMergedPull: skipped (-RequireChecks auto found no pull request merged into main to read checks from; name the jobs with -RequireChecks)')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'ours', '-RequireChecks', 'auto')
    Check 'auto: a ruleset it made is left as it was when there is no merged pull request' ($r.Changes.Count -eq 0 -and $r.Output -match 'ours: skipped \(-RequireChecks auto found no pull request') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'nothingPassed', '-RequireChecks', 'auto')
    Check 'auto: a pull request with no check a ruleset can require is skipped, with a clear message' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape('nothingPassed: skipped (no check that passed on pull request #5 can be required; name the jobs with -RequireChecks)')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'noCheckRuns', '-RequireChecks', 'auto')
    Check 'auto: a pull request with no check runs at all is skipped, with a clear message' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape('noCheckRuns: skipped (no check that passed on pull request #8 can be required; name the jobs with -RequireChecks)') -and $r.Output -notmatch 'FAILED') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-All', '-RequireChecks', 'auto', '-WhatIf')
    Check 'auto: works with -All, reading each repository''s own pull request' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match 'fresh: skipped \(-RequireChecks auto found no pull request' -and $r.Output -match 'owned: left alone') $r.Output

    $r = Invoke-Baseline @('-All', '-RequireChecks', 'auto')
    $each = foreach ($name in 'autoChecks', 'autoOther') {
        $body = ($r.Bodies | Where-Object { $_.path -eq "repos/NCodeGroup/$name/rulesets" -and $_.body.name -eq 'Protect main' } | Select-Object -Last 1).body
        "${name}=$(@(($body.rules | Where-Object type -eq 'required_status_checks').parameters.required_status_checks.context) -join ',')"
    }
    Check 'auto: -All gives each repository the checks of its own pull request' (($each -join '|') -eq 'autoChecks=build-and-test,Commit attribution,flaky|autoOther=other-build' -and $r.Output -match 'fresh: skipped \(-RequireChecks auto found no pull request') "$($each -join '|') $($r.Output)"

  }

  if (Test-Part 'all') {
    # 7. -All.
    $r = Invoke-Baseline @('-All')
    # By repository name: an open repository's step names accounts "90 days old".
    Check 'all: skips archived repositories and forks' (($r.Output -notmatch '\bold(:| \()') -and ($r.Output -notmatch '\bforked(:| \()') -and ($r.Output -match 'done: fresh') -and ($r.Output -match 'owned: left alone')) $r.Output

    # 7b. The release tags ruleset.
    $r = Invoke-Baseline @('-Repo', 'fresh')
    $tag = $r.TagBody
    Check 'tags: Protect release tags is on v* tags only, active, and cannot be bypassed' ($tag -and $tag.target -eq 'tag' -and $tag.enforcement -eq 'active' -and (@($tag.conditions.ref_name.include) -join ',') -eq 'refs/tags/v*' -and @($tag.conditions.ref_name.exclude).Count -eq 0 -and @($tag.bypass_actors).Count -eq 0) ($tag | ConvertTo-Json -Depth 6 -Compress)
    Check 'tags: refuses deleting and updating (moving) a tag, and nothing more, so a release can still be tagged' ((@($tag.rules.type) -join ',') -eq 'deletion,update') ($tag | ConvertTo-Json -Depth 6 -Compress)
    Check 'tags: posted to the repository''s rulesets, and the run says so' (@($r.Bodies | Where-Object { $_.body.name -eq 'Protect release tags' -and $_.method -eq 'POST' -and $_.path -eq 'repos/NCodeGroup/fresh/rulesets' }).Count -eq 1 -and $r.Output -match [regex]::Escape("done: fresh: create 'Protect release tags' on v* tags: no deletion, no update (a tag is never moved), no bypass")) $r.Output
    foreach ($case in @(
            @{ Repo = 'tagsOurs'; Says = "tagsOurs: left alone (already has 'Protect release tags')"; What = 'a ruleset of that name, even one turned off' },
            @{ Repo = 'tagsOwned'; Says = "tagsOwned: left alone ('release-tags' already refuses deleting and moving v* tags)"; What = 'an active tag ruleset on v* that refuses deletion and update' },
            @{ Repo = 'tagsAll'; Says = "tagsAll: left alone ('every tag' already refuses deleting and moving v* tags)"; What = 'an active ruleset on every tag that refuses deletion and update' })) {
        $r = Invoke-Baseline @('-Repo', $case.Repo)
        Check "tags: leaves alone $($case.What)" (-not $r.TagBody -and $r.Output.Contains($case.Says) -and $r.Body -and $r.Output -match "done: $($case.Repo) \(main\)") $r.Output
    }
    $r = Invoke-Baseline @('-Repo', 'tagsInactive')
    Check 'tags: a tag ruleset that is not active does not count' ($r.TagBody -and $r.Output -match "done: tagsInactive: create 'Protect release tags'") $r.Output
    $r = Invoke-Baseline @('-Repo', 'tagsOurs', '-WhatIf')
    Check 'tags: -WhatIf says it leaves an existing one alone, and changes nothing' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("tagsOurs: left alone (already has 'Protect release tags')") -and $r.Output -notmatch "would: tagsOurs: create 'Protect release tags'") $r.Output

    # 7c. The security settings.
    $r = Invoke-Baseline @('-Repo', 'fresh')
    $settings = @($r.Bodies | Where-Object { $_.path -ne 'repos/NCodeGroup/fresh/rulesets' })
    $workflow = $settings | Where-Object { $_.path -eq 'repos/NCodeGroup/fresh/actions/permissions/workflow' }
    Check 'security: the workflow token is read-only by default and Actions may not approve pull requests' ($workflow.method -eq 'PUT' -and $workflow.body.default_workflow_permissions -eq 'read' -and $workflow.body.can_approve_pull_request_reviews -eq $false -and @($workflow.body.PSObject.Properties).Count -eq 2) ($workflow | ConvertTo-Json -Depth 6 -Compress)
    $analysis = @($settings | Where-Object { $_.path -eq 'repos/NCodeGroup/fresh' -and $_.method -eq 'PATCH' -and $_.body.security_and_analysis } | ForEach-Object { $_.body.security_and_analysis | ConvertTo-Json -Depth 6 -Compress })
    Check 'security: secret scanning, then its push protection, each turned on in its own PATCH of the repository' (($analysis -join '|') -eq '{"secret_scanning":{"status":"enabled"}}|{"secret_scanning_push_protection":{"status":"enabled"}}') ($analysis -join '|')
    Check 'security: Dependabot alerts, Dependabot security updates and private vulnerability reporting are turned on with a PUT and no body' (@($settings | Where-Object { $_.path -match 'vulnerability-alerts|automated-security-fixes|private-vulnerability-reporting|immutable-releases' }).Count -eq 0 -and (@($r.Changes | Where-Object { $_ -like 'api -X PUT *' }) -join '|') -eq 'api -X PUT repos/NCodeGroup/fresh/vulnerability-alerts|api -X PUT repos/NCodeGroup/fresh/automated-security-fixes|api -X PUT repos/NCodeGroup/fresh/private-vulnerability-reporting|api -X PUT repos/NCodeGroup/fresh/immutable-releases') ($r.Changes -join '|')
    foreach ($label in 'read-only workflow token, and Actions not approving pull requests', 'secret scanning', 'secret scanning push protection', 'Dependabot alerts', 'Dependabot security updates', 'private vulnerability reporting', 'immutable releases') {
        Check "security: reports the setting as set ($label)" ($r.Output -match [regex]::Escape("fresh: ${label}: set")) $r.Output
    }

    $r = Invoke-Baseline @('-Repo', 'complete')
    Check 'security: a repository with everything on already changes nothing' ($r.Changes.Count -eq 0) ($r.Changes -join '|')
    foreach ($label in 'read-only workflow token, and Actions not approving pull requests', 'secret scanning', 'secret scanning push protection', 'Dependabot alerts', 'Dependabot security updates', 'private vulnerability reporting', 'immutable releases') {
        Check "security: reports a setting that is on as already set ($label)" ($r.Output -match [regex]::Escape("complete: ${label}: already set")) $r.Output
    }

    $r = Invoke-Baseline @('-Repo', 'partial')
    Check 'security: only the settings that are off are changed' ((@($r.Changes | Where-Object { $_ -notlike '*rulesets*' -and $_ -notlike '*default-setup*' -and $_ -notlike '*delete_branch_on_merge*' }) -join '|') -eq 'BODY PUT repos/NCodeGroup/partial/actions/permissions/workflow|BODY PATCH repos/NCodeGroup/partial|api -X PUT repos/NCodeGroup/partial/automated-security-fixes|api -X PUT repos/NCodeGroup/partial/immutable-releases') ($r.Changes -join '|')
    Check 'security: a read-only token that may still approve pull requests counts as off' ($r.Output -match [regex]::Escape('partial: read-only workflow token, and Actions not approving pull requests: set')) $r.Output
    Check 'security: with secret scanning on, only its push protection is turned on' ((@($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/partial' } | ForEach-Object { $_.body.security_and_analysis | ConvertTo-Json -Depth 6 -Compress }) -join '|') -eq '{"secret_scanning_push_protection":{"status":"enabled"}}' -and $r.Output -match 'partial: secret scanning: already set') $r.Output

    $r = Invoke-Baseline @('-Repo', 'baselineRaiser')
    $workflow = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/baselineRaiser/actions/permissions/workflow' })
    Check 'security: a repository with raise-baseline.yml keeps Actions from approving pull requests, with a read-only token' ($workflow.Count -eq 1 -and $workflow[0].method -eq 'PUT' -and $workflow[0].body.default_workflow_permissions -eq 'read' -and $workflow[0].body.can_approve_pull_request_reviews -eq $false -and $r.Output -match [regex]::Escape('baselineRaiser: read-only workflow token, and Actions not approving pull requests: set')) "$($workflow | ConvertTo-Json -Depth 6 -Compress) $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'baselineRaiserSet')
    Check 'security: a repository with raise-baseline.yml whose Actions may not approve pull requests already changes nothing there' (@($r.Bodies | Where-Object { $_.path -match 'actions/permissions/workflow' }).Count -eq 0 -and $r.Output -match [regex]::Escape('baselineRaiserSet: read-only workflow token, and Actions not approving pull requests: already set')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'provenance')
    Check 'security: a repository with release-provenance.yml keeps mutable releases, and says why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape('provenance: immutable releases: not available (release-provenance.yml attaches packages')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'workflowsUnreadable')
    Check 'security: a repository whose workflows can''t be read keeps mutable releases, and says why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape("workflowsUnreadable: immutable releases: not available (couldn't read .github/workflows/release-provenance.yml: HTTP 500")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'releaseAssets')
    Check 'security: a repository with a workflow on a release event keeps mutable releases, and names only that file' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape('releaseAssets: immutable releases: not available (these workflows run on a release event') -and $r.Output -match [regex]::Escape('.github/workflows/publish.yml') -and $r.Output -notmatch [regex]::Escape('.github/workflows/ci.yml')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'releaseUpload')
    Check 'security: a repository with a workflow that uploads release assets keeps mutable releases, and names it' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape('releaseUpload: immutable releases: not available (these workflows run on a release event') -and $r.Output -match [regex]::Escape('.github/workflows/attach.yml')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'releaseJobOnly')
    Check 'security: a workflow with only a job and an output named release still gets immutable releases' (($r.Changes -join '|') -match 'immutable-releases') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'releaseUnreadable')
    Check 'security: a workflow the contents API sends without text keeps mutable releases, and says why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape("releaseUnreadable: immutable releases: not available (couldn't read .github/workflows/big.yml: the contents API sent no base64 UTF-8 text")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'fresh', '-SkipImmutableReleases')
    Check 'security: -SkipImmutableReleases leaves releases mutable, and says why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape('fresh: immutable releases: not available (-SkipImmutableReleases leaves them off)')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'releaseAssetsImmutable')
    Check 'security: immutable releases already on beside a workflow on a release event stay on, with a notice and the command that turns them off' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output -match [regex]::Escape('releaseAssetsImmutable: immutable releases: already set') -and $r.Output -match [regex]::Escape('releaseAssetsImmutable: notice: immutable releases are on, and these workflows run on a release event') -and $r.Output -match [regex]::Escape('gh api -X DELETE repos/NCodeGroup/releaseAssetsImmutable/immutable-releases')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'releaseAssetsImmutable', '-WhatIf')
    Check 'security: the notice about immutable releases is printed with -WhatIf too' ($r.Output -match [regex]::Escape('releaseAssetsImmutable: notice: immutable releases are on, and these workflows run on a release event')) "$($r.Changes -join '|') $($r.Output)"

    # Ones a workflow contradicts are turned off (ADR-0930): the line names the workflows, and stands for the state.
    $offLabel = 'immutable releases turned off, since these workflows upload files to a published release, which an immutable release refuses: .github/workflows/attach.yml'
    foreach ($case in @(
            @{ Name = 'rrUploadAfterPublish'; State = 'set'; Sends = $true; Says = 'an upload after the release is published turns them off' }
            @{ Name = 'rrPublishedThenUpload'; State = 'set'; Sends = $true; Says = 'an upload to a release created without --draft turns them off' }
            @{ Name = 'releaseActionOnRelease'; State = 'set'; Sends = $true; Says = 'an upload action a release event starts, in a CRLF file, turns them off' }
            @{ Name = 'rrUploadBehindIf'; State = 'set'; Sends = $true; Says = 'an upload a condition runs turns them off' }
            @{ Name = 'releaseUploadRefused'; State = 'not available (HTTP 409: Stand-in refused immutable-releases)'; Sends = $true; Says = 'a refused turn-off is reported and the run goes on' }
            @{ Name = 'releaseUploadEnforced'; State = 'not available (the organization enforces immutable releases (enforced_by_owner), so an owner changes that in its settings)'; Sends = $false; Says = 'ones the organization enforces are named and nothing is sent' })) {
        $deletes = "api -X DELETE repos/NCodeGroup/$($case.Name)/immutable-releases"
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "mutable releases: $($case.Name): $($case.Says)" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case.Name): ${offLabel}: $($case.State)") -and ($r.Changes -contains $deletes) -eq $case.Sends -and -not $r.Output.Contains("$($case.Name): immutable releases: ") -and -not $r.Output.Contains('notice: immutable releases') -and $r.Output.Contains("$($case.Name): allow auto-merge: ")) "$($r.Changes -join '|') $($r.Output)"
        $r = Invoke-Baseline @('-Repo', $case.Name, '-WhatIf')
        $state = if ($case.Sends) { 'would set' } else { $case.State }
        Check "mutable releases: $($case.Name) -WhatIf sends nothing and says what a run would do" ($r.Changes.Count -eq 0 -and $r.Output.Contains("$($case.Name): ${offLabel}: $state")) "$($r.Changes -join '|') $($r.Output)"
    }
    foreach ($name in 'releaseActionImmutable', 'rrDraftNeverPublished', 'rrDraftContinued', 'rrDraftShortFlag', 'rrDraftCreatedIfMissing', 'rrUploadInStepName', 'rrDraftFromArray', 'rrDraftFromVariable', 'rrDraftFromWord') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "mutable releases: $name, whose upload may go to a draft, keeps immutable releases, with the notice" (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output.Contains("${name}: immutable releases: already set") -and $r.Output.Contains("${name}: notice: immutable releases are on, and these workflows") -and $r.Output.Contains("gh api -X DELETE repos/NCodeGroup/$name/immutable-releases")) "$($r.Changes -join '|') $($r.Output)"
    }

    $r = Invoke-Baseline @('-Repo', 'immutableUnreadable')
    Check 'security: immutable releases already on beside a workflow that can''t be read say so, and the run still succeeds' ($r.ExitCode -eq 0 -and $r.Output -match [regex]::Escape("immutableUnreadable: couldn't read the workflows to check them against its immutable releases (couldn't read .github/workflows/big.yml")) "$($r.ExitCode) $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'immutableListUnreadable')
    Check 'security: immutable releases already on, where .github/workflows can''t be listed, say so' ($r.Output -match [regex]::Escape("immutableListUnreadable: couldn't read the workflows to check them against its immutable releases (couldn't read .github/workflows: ")) "$($r.ExitCode) $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'complete')
    Check 'security: immutable releases already on with no workflows print no notice' ($r.Output -notmatch [regex]::Escape('notice: immutable releases')) $r.Output

    $r = Invoke-Baseline @('-Repo', 'private')
    Check 'security: secret scanning is left out of a repository that is not public, with the reason, since it would be paid there' (@($r.Bodies | Where-Object { $_.body.security_and_analysis }).Count -eq 0 -and $r.Output -match [regex]::Escape("private: secret scanning: not available (the repository isn't public") -and $r.Output -match [regex]::Escape("private: secret scanning push protection: not available (the repository isn't public")) $r.Output
    Check 'security: a setting the API will not read is reported, with its answer, and not written' (($r.Changes -join '|') -notmatch 'private-vulnerability-reporting' -and $r.Output -match [regex]::Escape("private: private vulnerability reporting: not available (couldn't read it: HTTP 422: Stand-in refused to read it)")) "$($r.Changes -join '|') $($r.Output)"
    Check 'security: an unavailable setting does not fail the run' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output -match "done: private \(main\)" -and $r.Output -match 'private: Dependabot security updates: set') $r.Output

    $r = Invoke-Baseline @('-Repo', 'refused')
    foreach ($case in @(
            @{ Label = 'read-only workflow token, and Actions not approving pull requests'; Why = 'HTTP 409: Stand-in refused actions/permissions/workflow' },
            @{ Label = 'secret scanning push protection'; Why = 'HTTP 422: Stand-in refused secret_scanning_push_protection' },
            @{ Label = 'Dependabot security updates'; Why = 'HTTP 422: Stand-in refused automated-security-fixes' })) {
        Check "security: a change the API refuses is reported as not available, with its answer ($($case.Label))" ($r.Output -match [regex]::Escape("refused: $($case.Label): not available ($($case.Why))")) $r.Output
    }
    Check 'security: after a refusal the next settings are still turned on, and the run does not fail' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and ($r.Changes -join '|') -match 'api -X PUT repos/NCodeGroup/refused/private-vulnerability-reporting' -and $r.Output -match 'refused: secret scanning: set' -and $r.Output -match 'refused: private vulnerability reporting: set') $r.Output

    $r = Invoke-Baseline @('-Repo', 'workflowUnreadable')
    Check 'security: a workflow token setting that cannot be read is reported and left as it is' (($r.Changes -join '|') -notmatch 'actions/permissions/workflow' -and $r.Output -match [regex]::Escape("workflowUnreadable: read-only workflow token, and Actions not approving pull requests: not available (couldn't read it: HTTP 403: Stand-in refused to read it)") -and $r.Output -match 'workflowUnreadable: secret scanning: set') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'private', '-WhatIf')
    Check 'security: -WhatIf reads the settings, reports them, and writes nothing' ($r.Changes.Count -eq 0 -and $r.Output -match 'private: Dependabot alerts: would set' -and $r.Output -match [regex]::Escape("private: secret scanning: not available (the repository isn't public")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'setupFailed')
    Check 'security: a repository skipped for its default branch gets no tag ruleset and no setting' ($r.Changes.Count -eq 0 -and $r.Output -notmatch 'Protect release tags|secret scanning|auto-merge') $r.Output

    # 7d. Auto-merge, which the template's code-review-auto-merge.yml needs.
    $r = Invoke-Baseline @('-Repo', 'fresh')
    $autoMerge = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/fresh' -and $null -ne $_.body.allow_auto_merge })
    Check 'auto-merge: allowed with a PATCH of the repository that changes nothing else, and the run says so' ($autoMerge.Count -eq 1 -and $autoMerge[0].method -eq 'PATCH' -and $autoMerge[0].body.allow_auto_merge -eq $true -and @($autoMerge[0].body.PSObject.Properties).Count -eq 1 -and $r.Output -match [regex]::Escape('fresh: allow auto-merge: set')) "$($autoMerge | ConvertTo-Json -Depth 6 -Compress) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'complete')
    Check 'auto-merge: a repository that allows it already is reported and not written' ($r.Output -match [regex]::Escape('complete: allow auto-merge: already set') -and -not @($r.Bodies | Where-Object { $null -ne $_.body.allow_auto_merge }).Count) $r.Output
    $r = Invoke-Baseline @('-Repo', 'owned')
    Check 'auto-merge: a repository whose default branch is left alone still gets it' ($r.Output -match "owned: left alone \('main' already requires pull requests\)" -and $r.Output -match [regex]::Escape('owned: allow auto-merge: set')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'autoMergeUnread')
    Check 'auto-merge: an answer that leaves it out is reported and not written' ($r.Output -match [regex]::Escape("autoMergeUnread: allow auto-merge: not available (couldn't read it: the repository's answer doesn't include it)") -and -not @($r.Bodies | Where-Object { $null -ne $_.body.allow_auto_merge }).Count) $r.Output
    $r = Invoke-Baseline @('-Repo', 'refused')
    Check 'auto-merge: a change the API refuses is reported as not available, with its answer, and does not fail the run' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output -match [regex]::Escape('refused: allow auto-merge: not available (HTTP 403: Stand-in refused allow_auto_merge)')) $r.Output

    # 7e. The Actions event policy that allows pull_request_target for the code-review workflows.
    $label = 'allow pull_request_target for the code-review workflows'
    $policyName = 'Allow pull_request_target for code review'
    $r = Invoke-Baseline @('-Repo', 'reviewed')
    $posts = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/reviewed/actions/policies' })
    Check 'events: a public repository with both code-review workflows gets one policy, and the run says so' ($posts.Count -eq 1 -and $posts[0].method -eq 'POST' -and $r.Changes[-1] -eq 'BODY POST repos/NCodeGroup/reviewed/actions/policies' -and $r.Output -match [regex]::Escape("reviewed: ${label}: set ('$policyName')")) "$($r.Changes -join '|') $($r.Output)"
    $policy = $posts[0].body
    $rules = @($policy.rules)
    Check 'events: the policy is active, targets the two files alone and allows pull_request_target and issue_comment' ($policy.name -eq $policyName -and $policy.enforcement -eq 'active' -and (@($policy.conditions.workflow_path.include) -join ',') -eq ($reviewWorkflows -join ',') -and @($policy.conditions.workflow_path.exclude).Count -eq 0 -and $null -eq $policy.conditions.repository_name -and $rules.Count -eq 1 -and $rules[0].type -eq 'restrict_action_events' -and (@($rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment') ($policy | ConvertTo-Json -Depth 8 -Compress)
    $r = Invoke-Baseline @('-Repo', 'autoMergeOnly')
    $posts = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/autoMergeOnly/actions/policies' })
    Check 'events: a repository with one of the two files gets the policy for both' ($posts.Count -eq 1 -and $posts[0].method -eq 'POST' -and (@($posts[0].body.conditions.workflow_path.include) -join ',') -eq ($reviewWorkflows -join ',')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewed', '-WhatIf')
    Check 'events: -WhatIf says what it would create and writes nothing' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("reviewed: ${label}: would set (create '$policyName'")) "$($r.Changes -join '|') $($r.Output)"
    $cases = @(
        @{ Args = @('-Repo', 'fresh'); Says = "fresh: ${label}: not needed (it has no code-review workflow)" }
        @{ Args = @('-Repo', 'reviewedPrivate'); Says = "reviewedPrivate: ${label}: not needed (the repository isn't public" }
        @{ Args = @('-Repo', 'reviewedAllowed'); Says = "reviewedAllowed: ${label}: already set ('review workflows' allows it)" }
        @{ Args = @('-Repo', 'reviewedAllowedAll'); Says = "reviewedAllowedAll: ${label}: already set ('every workflow' allows it)" }
        @{ Args = @('-Repo', 'reviewedOursActive'); Says = "reviewedOursActive: ${label}: already set ('$policyName' allows it)" }
        @{ Args = @('-Repo', 'reviewedUnreadable'); Says = "reviewedUnreadable: ${label}: not available (couldn't read its Actions policies: HTTP 403" }
        @{ Args = @('-Repo', 'workflowsUnreadable'); Says = "workflowsUnreadable: ${label}: not available (couldn't read .github/workflows/code-review.yml: HTTP 500" }
        @{ Args = @('-Repo', 'reviewed', '-Owner', 'orgAllows'); Says = "reviewed: ${label}: already set (the organization's 'review everywhere' allows it)" })
    foreach ($case in $cases) {
        $r = Invoke-Baseline $case.Args
        Check "events: $($case.Args -join ' ') needs no policy and says so" ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and -not @($r.Changes | Where-Object { $_ -like '*actions/policies*' }).Count -and $r.Output -match [regex]::Escape($case.Says)) "$($r.Changes -join '|') $($r.Output)"
    }
    foreach ($extra in @('-Repo', 'reviewedNarrow'), @('-Repo', 'reviewedInactive'), @('-Repo', 'reviewedOtherEvents'), @('-Repo', 'reviewed', '-Owner', 'orgOthers'), @('-Repo', 'reviewed', '-Owner', 'orgFreeRead')) {
        $r = Invoke-Baseline $extra
        $posted = @($r.Changes | Where-Object { $_ -like 'BODY POST repos/*/actions/policies' })
        Check "events: $($extra -join ' ') still gets the policy, as the one it has doesn't count" ($posted.Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'reviewedRefused')
    Check 'events: a refusal is reported as not available and does not fail the run' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output -match [regex]::Escape("reviewedRefused: ${label}: not available (HTTP 403: Stand-in refused actions/policies)")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'reviewed', '-Owner', 'orgBroken')
    Check 'events: an organization read that fails otherwise is named in the line, and the policy is still created' ($r.ExitCode -eq 0 -and @($r.Changes | Where-Object { $_ -like 'BODY POST repos/*/actions/policies' }).Count -eq 1 -and $r.Output -match [regex]::Escape("reviewed: ${label}: set ('$policyName') (the organization's policies weren't checked: couldn't read its Actions policies: HTTP 500: Stand-in refused to read them)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewed', '-Owner', 'orgBroken', '-WhatIf')
    Check 'events: -WhatIf names a failed organization read too' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("reviewed: ${label}: would set (create '$policyName' for") -and $r.Output -match [regex]::Escape("(the organization's policies weren't checked: couldn't read its Actions policies: HTTP 500")) $r.Output
    foreach ($extra in @('-Repo', 'reviewed', '-Owner', 'orgUnreadable'), @('-Repo', 'reviewed')) {
        $r = Invoke-Baseline $extra
        Check "events: $($extra -join ' ') stays quiet about an organization read refused with 403 or 404" ($r.Output -match [regex]::Escape("reviewed: ${label}: set ('$policyName')") -and $r.Output -notmatch "weren't checked") $r.Output
    }
    $r = Invoke-Baseline @('-Repo', 'reviewedOurs')
    $put = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: a disabled policy of that name is updated in place, and the run says why' ($put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].path -eq 'repos/NCodeGroup/reviewedOurs/actions/policies/201' -and $put[0].body.enforcement -eq 'active' -and $put[0].body.name -eq $policyName -and (@($put[0].body.conditions.workflow_path.include) -join ',') -eq ($reviewWorkflows -join ',') -and (@($put[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment' -and $r.Output -match [regex]::Escape("reviewedOurs: ${label}: set (updated '$policyName', as its enforcement is disabled)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedOursEvaluate', '-WhatIf')
    Check 'events: -WhatIf names every gap of a policy of that name and writes nothing' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("reviewedOursEvaluate: ${label}: would set (update '$policyName', as its enforcement is evaluate; it doesn't allow issue_comment; it doesn't cover .github/workflows/code-review-auto-merge.yml, for .github/workflows/code-review.yml and .github/workflows/code-review-auto-merge.yml, allowing pull_request_target, issue_comment, push)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedOursEvaluate')
    $put = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: the update keeps an event the policy already allowed' ($put.Count -eq 1 -and $put[0].method -eq 'PUT' -and (@($put[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment,push') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedOursRefused')
    Check 'events: a refused update is reported with its gaps and does not fail the run' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output -match [regex]::Escape("reviewedOursRefused: ${label}: not available (couldn't update '$policyName', as its enforcement is disabled: HTTP 403: Stand-in refused actions/policies/201)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedDispatch')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: a trigger the project added to code-review.yml is allowed too' ($post.Count -eq 1 -and $post[0].method -eq 'POST' -and $post[0].path -eq 'repos/NCodeGroup/reviewedDispatch/actions/policies' -and (@($post[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment,workflow_dispatch') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedDispatch', '-WhatIf')
    Check 'events: -WhatIf names every event it would allow' ($r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("reviewedDispatch: ${label}: would set (create '$policyName' for .github/workflows/code-review.yml and .github/workflows/code-review-auto-merge.yml, allowing pull_request_target, issue_comment, workflow_dispatch)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedOursDispatch')
    $put = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: a policy of that name missing a trigger is updated with it' ($put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].path -eq 'repos/NCodeGroup/reviewedOursDispatch/actions/policies/201' -and (@($put[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment,workflow_dispatch' -and $r.Output -match [regex]::Escape("reviewedOursDispatch: ${label}: set (updated '$policyName', as it doesn't allow workflow_dispatch)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedTemplate')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check "events: the template's own workflows add no event" ($post.Count -eq 1 -and $post[0].method -eq 'POST' -and (@($post[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedNoContent')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: a workflow file whose triggers could not be read is named in the line' ($r.ExitCode -eq 0 -and $post.Count -eq 1 -and (@($post[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment' -and $r.Output -match [regex]::Escape("reviewedNoContent: ${label}: set ('$policyName') (the on: key of .github/workflows/code-review.yml wasn't read: the contents API sent no base64 UTF-8 text, such as for a file over 1 MB)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewed')
    Check 'events: files whose triggers were read add no note' ($r.Output -match [regex]::Escape("reviewed: ${label}: set ('$policyName')") -and $r.Output -notmatch "wasn't read") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedPullOnly')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: another policy that allows only pull_request_target does not count' ($post.Count -eq 1 -and $post[0].method -eq 'POST' -and (@($post[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment' -and $r.Output -match [regex]::Escape("reviewedPullOnly: ${label}: set ('$policyName')")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewedPartial')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check 'events: another policy missing a trigger the project added does not count' ($post.Count -eq 1 -and $post[0].method -eq 'POST' -and (@($post[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment,workflow_dispatch' -and $r.Output -match [regex]::Escape("reviewedPartial: ${label}: set ('$policyName')")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'reviewed', '-Owner', 'orgPullOnly')
    $post = @($r.Bodies | Where-Object { $_.path -like '*/actions/policies*' })
    Check "events: an organization policy that allows only pull_request_target does not count" ($post.Count -eq 1 -and $post[0].method -eq 'POST' -and $post[0].path -like 'repos/*/reviewed/actions/policies' -and $r.Output -match [regex]::Escape("reviewed: ${label}: set ('$policyName')")) "$($r.Changes -join '|') $($r.Output)"

    # Get-ContentText and Get-WorkflowEvents are read from the script with the AST, as in section 3c.
    $scriptAst = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-ContentText', 'Get-WorkflowEvents') {
        $fn = $scriptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
    }
    $triggerCases = [ordered]@{
        'a block mapping, with comments, blank lines and the next top-level key' = @("name: x`n# on: push`non:`n  pull_request_target:`n    types: [opened]`n  # a comment`n`n  issue_comment:`n    types: [created]`n  workflow_dispatch:`n`npermissions: {}`njobs:`n  review:`n    runs-on: x`n", 'pull_request_target,issue_comment,workflow_dispatch')
        'a list in brackets, with a quoted name' = @("on: [push, 'pull_request']`n", 'push,pull_request')
        'one event, with a comment and CRLF line ends' = @("on: workflow_dispatch  # by hand`r`njobs: {}`r`n", 'workflow_dispatch')
        'a block sequence' = @("on:`n  - push`n  - `"issue_comment`"`njobs:`n  a:`n    b: c`n", 'push,issue_comment')
        "a quoted 'on' key" = @("'on':`n  issue_comment:`n", 'issue_comment')
        'an on: key that is not top-level' = @("name: none`njobs:`n  x:`n    on: push`n", '')
        'a mapping in braces gives none' = @("on: { push: {} }`n", '')
        'a block sequence at the same indent as on:' = @("on:`n- push`n- 'workflow_dispatch'`njobs:`n  a: b`n", 'push,workflow_dispatch')
        'a block mapping ends at a key at column 0' = @("on:`n  push:`n- x`njobs:`n  a: b`n", 'push')
        "the template's code-review.yml" = @((Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/code-review.yml')), 'pull_request_target,issue_comment')
        "the template's code-review-auto-merge.yml" = @((Get-Content -Raw (Join-Path $repoRoot 'template/.github/workflows/code-review-auto-merge.yml')), 'pull_request_target')
    }
    foreach ($caseName in $triggerCases.Keys) {
        $text = $triggerCases[$caseName][0]
        $got = @(Get-WorkflowEvents $text) -join ','
        Check "triggers: $caseName" ($got -eq $triggerCases[$caseName][1]) "got '$got'"
    }
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(('on: push' + "`n") * 20), [Base64FormattingOptions]::InsertLineBreaks)
    Check 'content: base64 with line breaks is decoded' ((Get-ContentText (ConvertTo-Json -Compress -InputObject @{ type = 'file'; encoding = 'base64'; content = $b64 })) -eq (('on: push' + "`n") * 20)) 'the text differs'
    Check 'content: an answer without content gives no text' ($null -eq (Get-ContentText '{"type":"file"}')) 'got text'
    Check 'content: an answer that is not JSON gives no text' ($null -eq (Get-ContentText '<html>')) 'got text'
    Check 'content: content that is not UTF-8 gives no text' ($null -eq (Get-ContentText (ConvertTo-Json -Compress -InputObject @{ type = 'file'; encoding = 'base64'; content = [Convert]::ToBase64String([byte[]](0xC3, 0x28)) }))) 'got text'
    $e = Get-ContentText '{"type":"file","encoding":"base64","content":""}'
    Check 'content: an empty file gives empty text' ($null -ne $e -and $e -eq '') 'got none'

    # 7f. -OrganizationPolicy: the same policy once, on every repository of the organization.
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgEmpty', '-WhatIf')
    Check 'org: -WhatIf prints the body it would post and writes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("orgEmpty (organization): ${label}: would set (POST orgs/orgEmpty/actions/policies with this body)") -and $r.Output -match [regex]::Escape('"restrict_action_events"')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgEmpty')
    $callLog = if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls } else { @() }
    $touched = @($callLog | Where-Object { $_ -like '*repos/*' -or $_ -like 'repo list*' })
    Check 'org: an organization without the policy gets one POST and no repository is touched' ($r.ExitCode -eq 0 -and ($r.Changes -join '|') -eq 'BODY POST orgs/orgEmpty/actions/policies' -and $r.Output -match [regex]::Escape("orgEmpty (organization): ${label}: set ('$policyName')") -and -not $touched.Count) "$($r.Changes -join '|') $($r.Output) $($touched -join '|')"
    $policy = ($r.Bodies | Where-Object { $_.path -eq 'orgs/orgEmpty/actions/policies' } | Select-Object -Last 1).body
    $rules = @($policy.rules)
    Check 'org: the policy covers every repository and the two files, and allows pull_request_target and issue_comment' ($policy.name -eq $policyName -and $policy.enforcement -eq 'active' -and (@($policy.conditions.repository_name.include) -join ',') -eq '~ALL' -and @($policy.conditions.repository_name.exclude).Count -eq 0 -and (@($policy.conditions.workflow_path.include) -join ',') -eq ($reviewWorkflows -join ',') -and $rules.Count -eq 1 -and $rules[0].type -eq 'restrict_action_events' -and (@($rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment') ($policy | ConvertTo-Json -Depth 8 -Compress)
    $cases = @(
        @{ Owner = 'orgAllows'; Exit = 0; Says = "orgAllows (organization): ${label}: already set ('review everywhere' allows it)" }
        @{ Owner = 'orgOursActive'; Exit = 0; Says = "orgOursActive (organization): ${label}: already set ('$policyName' allows it)" }
        @{ Owner = 'orgUnreadable'; Exit = 1; Says = "orgUnreadable (organization): ${label}: not available (couldn't read its Actions policies: HTTP 403" }
        @{ Owner = 'NCodeGroup'; Exit = 1; Says = "NCodeGroup (organization): ${label}: not available (couldn't read its Actions policies: HTTP 404" })
    foreach ($case in $cases) {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $case.Owner)
        Check "org: $($case.Owner) exits $($case.Exit), writes nothing and says so" ($r.ExitCode -eq $case.Exit -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape($case.Says)) "$($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgOurs')
    $put = @($r.Bodies | Where-Object { $_.path -like 'orgs/orgOurs/actions/policies/*' })
    Check 'org: a disabled policy of that name is updated in place, and the run says why' ($r.ExitCode -eq 0 -and $put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].body.enforcement -eq 'active' -and (@($put[0].body.conditions.repository_name.include) -join ',') -eq '~ALL' -and (@($put[0].body.rules[0].parameters.allowed_events) -join ',') -eq 'pull_request_target,issue_comment' -and $r.Output -match [regex]::Escape("orgOurs (organization): ${label}: set (updated '$policyName', as its enforcement is disabled)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgOursNarrow', '-WhatIf')
    Check 'org: -WhatIf names every gap of a policy of that name, prints the body and writes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("orgOursNarrow (organization): ${label}: would set (update '$policyName', as it doesn't allow issue_comment; it doesn't cover every repository: PUT orgs/orgOursNarrow/actions/policies/") -and $r.Output -match [regex]::Escape('"push"')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgOursRefused')
    Check 'org: a refused update of a policy of that name is reported with its gaps and fails the run' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("orgOursRefused (organization): ${label}: not available (couldn't update '$policyName', as its enforcement is disabled: HTTP 403")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgOthers')
    Check 'org: a policy for some repositories does not count' ($r.ExitCode -eq 0 -and ($r.Changes -join '|') -eq 'BODY POST orgs/orgOthers/actions/policies') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgPullOnly', '-WhatIf')
    Check 'org: an organization policy that allows only pull_request_target does not count' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("orgPullOnly (organization): ${label}: would set (POST orgs/orgPullOnly/actions/policies with this body)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgRefuses')
    Check 'org: a refusal is reported and fails the run' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("orgRefuses (organization): ${label}: not available (HTTP 403") -and $r.Output -notmatch 'GitHub Team') $r.Output
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgUnreadable')
    Check 'org: another refused read still names the owner role and the admin:org scope' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape('HTTP 403: Stand-in refused to read them); run it as an owner of the organization, with a token that has the admin:org scope') -and $r.Output -notmatch 'GitHub Team') $r.Output
    $wfLabel = 'default workflow token read-only, and Actions not approving pull requests'
    foreach ($owner in 'orgTokenWrite', 'orgTokenApproves') {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $owner)
        $put = @($r.Bodies | Where-Object { $_.path -eq "orgs/$owner/actions/permissions/workflow" })
        Check "org: $owner gets its default workflow token PUT read-only, without approvals" ($r.ExitCode -eq 0 -and $put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].body.default_workflow_permissions -eq 'read' -and $put[0].body.can_approve_pull_request_reviews -eq $false -and @($put[0].body.PSObject.Properties).Count -eq 2 -and $r.Output -match [regex]::Escape("organization ${owner}: ${wfLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgEmpty')
    Check 'org: a default workflow token that is already set is left alone' ($r.ExitCode -eq 0 -and -not @($r.Changes | Where-Object { $_ -like '*actions/permissions/workflow*' }).Count -and $r.Output -match [regex]::Escape("organization orgEmpty: ${wfLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgTokenWrite', '-WhatIf')
    Check 'org: -WhatIf shows the default workflow token it would set and writes nothing for it' ($r.ExitCode -eq 0 -and -not @($r.Changes | Where-Object { $_ -like '*actions/permissions/workflow*' }).Count -and $r.Output -match [regex]::Escape("organization orgTokenWrite: ${wfLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgTokenRefused')
    Check 'org: a refused default workflow token fails the run, and the event policy is still created' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("organization orgTokenRefused: ${wfLabel}: not available (HTTP 403") -and ($r.Changes -join '|') -eq 'BODY PUT orgs/orgTokenRefused/actions/permissions/workflow|BODY POST orgs/orgTokenRefused/actions/policies') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgTokenUnreadable')
    Check 'org: an unreadable default workflow token fails the run, and the event policy is still created' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("organization orgTokenUnreadable: ${wfLabel}: not available (couldn't read it: HTTP 403") -and ($r.Changes -join '|') -eq 'BODY POST orgs/orgTokenUnreadable/actions/policies') "$($r.Changes -join '|') $($r.Output)"
    $planHint = 'organization event policies need GitHub Team or above: run it for each repository instead, with -Repo <owner>/<name>, or with -All once its -WhatIf looks right'
    $cases = @(
        @{ Owner = 'orgFreeRead'; Changes = ''; Says = "orgFreeRead (organization): ${label}: not available (couldn't read its Actions policies: HTTP 403: Upgrade to GitHub Team to enable this feature.); $($planHint.Replace('<owner>', 'orgFreeRead'))" }
        @{ Owner = 'orgFreeWrite'; Changes = 'BODY POST orgs/orgFreeWrite/actions/policies'; Says = "orgFreeWrite (organization): ${label}: not available (HTTP 403: Upgrade to GitHub Team to enable this feature.); $($planHint.Replace('<owner>', 'orgFreeWrite'))" })
    foreach ($case in $cases) {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $case.Owner)
        Check "org: $($case.Owner), refused for its plan, exits 1 and says it needs GitHub Team and to run it per repository" ($r.ExitCode -eq 1 -and ($r.Changes -join '|') -eq $case.Changes -and $r.Output -match [regex]::Escape($case.Says) -and $r.Output -notmatch 'admin:org') "$($r.Changes -join '|') $($r.Output)"
    }

    # 7g. -OrganizationPolicy also reads the organization's code security configurations and reports the ones that refuse
    # the turn-off of CodeQL's default setup; without -AllowAdvancedSetup it writes nothing for them and never changes
    # the exit code.
    $scanPrefix = 'organization orgScanning: code security configurations: '
    $scanLine = "${scanPrefix}'Everything' enables CodeQL's default setup and doesn't allow advanced setup (enforcement: enforced)"
    $base = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgEmpty')
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanning')
    Check 'org code scanning: a configuration with default setup and no advanced setup is named, with what an owner sets' ($r.Output.Contains($scanLine) -and $r.Output.Contains('Enabled with advanced setup allowed') -and $r.Output.Contains('tools/Set-RepositoryBaseline.ps1 -Repo orgScanning/<name> again')) $r.Output
    Check 'org code scanning: a configuration that allows advanced setup or leaves default setup off is not named' ($r.Output -notmatch "configurations: '(Open|Off)'") $r.Output
    Check 'org code scanning: the exit code is what it was without the route, and no write goes to a code-security path' ($r.ExitCode -eq $base.ExitCode -and -not @($r.Changes | Where-Object { $_ -match 'code-security' }).Count -and -not @($r.Bodies | Where-Object { $_.path -match 'code-security' }).Count) "$($r.ExitCode) $($r.Changes -join '|')"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanningNone')
    Check 'org code scanning: none to name is said' ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains("organization orgScanningNone: code security configurations: none enables CodeQL's default setup without allowing advanced setup")) $r.Output
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanningRefused')
    Check 'org code scanning: a refused read is reported with the read:org scope and leaves the exit code' ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains('organization orgScanningRefused: code security configurations: not available (HTTP 403') -and $r.Output.Contains('read:org')) $r.Output
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanningNotJson')
    Check 'org code scanning: an answer that is not JSON is reported, leaves the exit code and writes nothing for it' ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains('organization orgScanningNotJson: code security configurations: not available (an answer that is not JSON)') -and -not @($r.Changes | Where-Object { $_ -match 'code-security' }).Count -and -not @($r.Bodies | Where-Object { $_.path -match 'code-security' }).Count) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanningMany')
    $reads = @(Get-Content -LiteralPath $calls | Where-Object { $_ -match 'code-security/configurations' })
    Check 'org code scanning: 100 configurations, a full page with no next one, are read with one call' ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains('organization orgScanningMany: code security configurations: none enables') -and $reads.Count -eq 1 -and $reads[0].EndsWith('?per_page=100')) "$($reads -join ' | ') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgAdvancedPages')
    $reads = @(Get-Content -LiteralPath $calls | Where-Object { $_ -match 'code-security/configurations' } | ForEach-Object { $_ -replace '^.*configurations', '' })
    Check 'org code scanning: every page is read by the cursor the answer before it gives, and a configuration on the last page is named' ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains("organization orgAdvancedPages: code security configurations: 'Everything' enables") -and ($reads -join ' ') -ceq '?per_page=100 ?per_page=100&after=cursor%3A100%3D ?per_page=100&after=cursor%3A200%3D') "$($reads -join ' | ') $($r.Output)"
    foreach ($case in @(
            @{ Name = 'orgAdvancedPageRefused'; Why = 'HTTP 502: Stand-in refused the next page' }
            @{ Name = 'orgAdvancedNoCursor'; Why = 'the answer names a next page without its cursor' }
            @{ Name = 'orgAdvancedRepeats'; Why = 'the answer names a next page it already gave' }
            @{ Name = 'orgScanningObject'; Why = 'the answer is not a list' })) {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $case.Name)
        Check "org code scanning: $($case.Name), whose list can't be read whole, is reported as not available and names no configuration" ($r.ExitCode -eq $base.ExitCode -and $r.Output.Contains("organization $($case.Name): code security configurations: not available ($($case.Why)); run it as") -and -not $r.Output.Contains("'Everything' enables")) $r.Output
    }
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgScanning', '-WhatIf')
    Check 'org code scanning: -WhatIf prints the same line and writes nothing' ($r.ExitCode -eq 0 -and $r.Output.Contains($scanLine) -and $r.Changes.Count -eq 0) "$($r.Changes -join '|') $($r.Output)"

    # With -AllowAdvancedSetup, the run also has each configuration the organization owns allow advanced setup
    # (ADR-0931). Body is what it sends, or $null for nothing; Line follows the label; Exit is the exit code. Named is
    # what the report says of the configurations where nothing is sent.
    $everythingNamed = "'Everything' enables CodeQL's default setup and doesn't allow advanced setup (enforcement: enforced)"
    $noneNamed = "none enables CodeQL's default setup without allowing advanced setup"
    $kept = '{"allow_advanced":true,"other":"kept"}'
    $denied = '; run it as an administrator or security manager of the organization, with a token that has the write:org scope'
    foreach ($case in @(
            @{ Name = 'orgAdvanced'; Body = $kept; Line = 'set'; Exit = 0; Says = 'is set, keeping its other options' }
            @{ Name = 'orgAdvancedPages'; Body = $kept; Line = 'set'; Exit = 0; Says = 'after two full pages is set' }
            @{ Name = 'orgAdvancedNoOptions'; Body = '{"allow_advanced":true}'; Line = 'set'; Exit = 0; Says = 'without options is set' }
            @{ Name = 'orgAdvancedAlready'; Body = $null; Line = $null; Exit = 0; Named = $noneNamed; Says = 'that allows it already gets no write' }
            @{ Name = 'orgAdvancedGlobal'; Body = $null; Line = $null; Exit = 0; Named = $everythingNamed; Says = 'of GitHub''s own is named and not written' }
            @{ Name = 'orgAdvancedEnterprise'; Body = $null; Line = $null; Exit = 0; Named = $everythingNamed; Says = 'of an enterprise is named and not written' }
            @{ Name = 'orgAdvanced204'; Body = $kept; Line = 'set'; Exit = 0; Says = 'GitHub answers with 204 is read again and set' }
            @{ Name = 'orgAdvanced400'; Body = $kept; Line = "not available (HTTP 400: Stand-in refused )$denied"; Exit = 1; Says = 'refused with 400 fails the run' }
            @{ Name = 'orgAdvanced403'; Body = $kept; Line = "not available (HTTP 403: Stand-in refused )$denied"; Exit = 1; Says = 'refused with 403 names the scope and fails the run' }
            @{ Name = 'orgAdvanced409'; Body = $kept; Line = 'not available (HTTP 409: Stand-in refused ); GitHub is still at other configuration work: try again later'; Exit = 1; Says = 'refused with 409 says to try again later and fails the run' }
            @{ Name = 'orgAdvancedSetupChanged'; Body = $kept; Line = "FAILED: the update also changed code_scanning_default_setup from 'enabled' to 'not_set'; set it back in the organization's settings"; Exit = 1; Says = 'whose default setup changed fails the run, naming it' }
            @{ Name = 'orgAdvancedEnforcementChanged'; Body = $kept; Line = "FAILED: the update also changed enforcement from 'enforced' to 'unenforced'; set it back in the organization's settings"; Exit = 1; Says = 'whose enforcement changed fails the run, naming it' }
            @{ Name = 'orgAdvancedIgnored'; Body = $kept; Line = "not available (GitHub took the change and the configuration still doesn't allow it)"; Exit = 1; Says = 'that still doesn''t allow it fails the run' }
            @{ Name = 'orgAdvancedReadFails'; Body = $kept; Line = "sent, but couldn't read the configuration again to check it (HTTP 502: Stand-in refused to read it)"; Exit = 1; Says = 'that can''t be read again fails the run' }
            @{ Name = 'orgAdvancedReadNotJson'; Body = $kept; Line = "sent, but couldn't read the configuration again to check it (an answer that is not JSON)"; Exit = 1; Says = 'read again as no JSON fails the run' })) {
        $label = "organization $($case.Name): advanced setup allowed in the code security configuration 'Everything': "
        $configPath = "orgs/$($case.Name)/code-security/configurations/7"
        $r = Invoke-Baseline @('-OrganizationPolicy', '-AllowAdvancedSetup', '-Owner', $case.Name)
        $sent = @($r.Bodies | Where-Object { $_.path -match 'code-security' })
        $body = if ($sent.Count) { $o = [ordered]@{}; foreach ($p in @($sent[0].body.code_scanning_options.PSObject.Properties | Sort-Object Name)) { $o[$p.Name] = $p.Value }; ConvertTo-Json -Compress -InputObject $o }
        $sentRight = if ($case.Body) { $sent.Count -eq 1 -and $sent[0].method -eq 'PATCH' -and $sent[0].path -eq $configPath -and @($sent[0].body.PSObject.Properties).Count -eq 1 -and $body -ceq $case.Body } else { $sent.Count -eq 0 }
        $said = if ($case.Line) { $r.Output.Contains("${label}$($case.Line)") } else { -not $r.Output.Contains($label) -and $r.Output.Contains("organization $($case.Name): code security configurations: $($case.Named)") }
        Check "advanced setup: $($case.Name), a configuration $($case.Says)" ($r.ExitCode -eq $case.Exit -and $sentRight -and $said -and $r.Output.Contains("organization $($case.Name): hardening: ")) "exit=$($r.ExitCode) body=$body $($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-OrganizationPolicy', '-AllowAdvancedSetup', '-Owner', 'orgAdvanced', '-WhatIf')
    Check 'advanced setup: -WhatIf says would set and writes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output.Contains("organization orgAdvanced: advanced setup allowed in the code security configuration 'Everything': would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgAdvanced')
    Check 'advanced setup: without the switch the configuration is named with the command, and not written' ($r.ExitCode -eq 0 -and -not @($r.Changes | Where-Object { $_ -match 'code-security' }).Count -and $r.Output.Contains('tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy -AllowAdvancedSetup -Owner orgAdvanced')) "$($r.Changes -join '|') $($r.Output)"
    foreach ($name in 'orgScanningRefused', 'orgScanningNotJson', 'orgAdvancedPageRefused', 'orgAdvancedNoCursor', 'orgAdvancedRepeats') {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-AllowAdvancedSetup', '-Owner', $name)
        Check "advanced setup: $name, whose configurations can't be read, fails the run with the switch and writes to none" ($r.ExitCode -eq 1 -and $r.Output.Contains("organization ${name}: code security configurations: not available (") -and -not @($r.Changes | Where-Object { $_ -match 'code-security' }).Count) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    }

    # 7h. -OrganizationPolicy last reports the organization's hardening (ADR-0052): each control on, off or not readable,
    # writing nothing for it and never changing the exit code.
    $hard = 'organization orgHardOn: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardOn')
    $expected = @(
        "${hard}two-factor authentication required: on"
        "${hard}members' base permission read or none: on (read)"
        "${hard}only owners create public repositories: on"
        "${hard}only owners change repository visibility: on"
        "${hard}only owners delete or transfer repositories: on"
        "${hard}only owners invite outside collaborators: on"
        "${hard}owner approval of GitHub App and OAuth app installs: not readable (no REST API reads it; an owner checks Settings > Third-party Access)"
        "${hard}installed GitHub Apps, for the quarterly review: ncode-review, claude"
        "${hard}outside collaborators, for the quarterly review: helper"
        "${hard}Actions limited to GitHub-owned, verified or listed actions: on (selected: GitHub-owned allowed, verified allowed, 1 listed pattern)"
        "${hard}actions pinned to a full-length commit SHA required: on"
        "${hard}visibility gate: gateBare lacks a contribution policy, a SECURITY.md, the baseline's pull request rule"
        "${hard}blocked users: spammer; an owner blocks an account in Settings > Moderation > Blocked users, or with gh api -X PUT orgs/orgHardOn/blocks/<login>")
    $missing = @($expected | Where-Object { -not $r.Output.Contains($_) })
    Check 'org hardening: every control on is reported as on, the apps, outside collaborators and blocked users are listed, and a public repository without a policy, a SECURITY.md or the baseline is named' (-not $missing.Count) "missing: $($missing -join ' | ') OUTPUT: $($r.Output)"
    Check 'org hardening: a public repository with all three, an archived one and a fork are not named' ($r.Output -notmatch 'visibility gate: gate(Full|Archived|Fork)') $r.Output
    Check 'org hardening: the run exits as it would without the report and writes nothing for it' ($r.ExitCode -eq 0 -and ($r.Changes -join '|') -eq 'BODY POST orgs/orgHardOn/actions/policies') "$($r.ExitCode) $($r.Changes -join '|')"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardOn', '-WhatIf')
    $lines = @($r.Output -split "`n" | Where-Object { $_ -like "${hard}*" })
    Check 'org hardening: -WhatIf prints the same report, none of it "would set", and writes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and -not @($expected | Where-Object { -not $r.Output.Contains($_) }).Count -and -not @($lines | Where-Object { $_ -match 'would set' }).Count) "$($r.Changes -join '|') $($r.Output)"

    $hard = 'organization orgHardOff: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardOff')
    $expected = @(
        "${hard}two-factor authentication required: off"
        "${hard}members' base permission read or none: off (write)"
        "${hard}only owners create public repositories: off"
        "${hard}only owners change repository visibility: off"
        "${hard}only owners delete or transfer repositories: off"
        "${hard}only owners invite outside collaborators: off"
        "${hard}installed GitHub Apps, for the quarterly review: none"
        "${hard}outside collaborators, for the quarterly review: none"
        "${hard}Actions limited to GitHub-owned, verified or listed actions: off (all actions)"
        "${hard}actions pinned to a full-length commit SHA required: off"
        "${hard}visibility gate: gateBare lacks a contribution policy, the baseline's pull request rule"
        "${hard}blocked users: none; an owner blocks an account")
    $missing = @($expected | Where-Object { -not $r.Output.Contains($_) })
    Check 'org hardening: every control off is reported as off, empty lists say none, and the organization''s default SECURITY.md covers a repository without its own' (-not $missing.Count -and $r.ExitCode -eq 0) "missing: $($missing -join ' | ') OUTPUT: $($r.Output)"

    $hard = 'organization orgHardHidden: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardHidden')
    $expected = @(
        "${hard}two-factor authentication required: not readable (the answer has no two_factor_requirement_enabled; GitHub shows it to an owner only)"
        "${hard}members' base permission read or none: not readable (the answer has no default_repository_permission"
        "${hard}only owners delete or transfer repositories: not readable (the answer has no members_can_delete_repositories"
        "${hard}installed GitHub Apps, for the quarterly review: not readable (HTTP 403"
        "${hard}outside collaborators, for the quarterly review: not readable (HTTP 403"
        "${hard}Actions limited to GitHub-owned, verified or listed actions: not readable (couldn't read orgs/orgHardHidden/actions/permissions: HTTP 403"
        "${hard}actions pinned to a full-length commit SHA required: not readable (couldn't read orgs/orgHardHidden/actions/permissions: HTTP 403"
        "${hard}visibility gate: not readable (HTTP 403"
        "${hard}blocked users: not readable (HTTP 403")
    $missing = @($expected | Where-Object { -not $r.Output.Contains($_) })
    Check 'org hardening: every control it can''t read is reported as not readable with the reason, and the exit code stays' (-not $missing.Count -and $r.ExitCode -eq 0 -and ($r.Changes -join '|') -eq 'BODY POST orgs/orgHardHidden/actions/policies') "missing: $($missing -join ' | ') $($r.Changes -join '|') OUTPUT: $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgUnknownHardening')
    Check 'org hardening: an organization the API doesn''t find is reported as not readable' ($r.Output.Contains('organization orgUnknownHardening: hardening: two-factor authentication required: not readable (couldn''t read orgs/orgUnknownHardening: HTTP 404')) $r.Output

    $hard = 'organization orgHardMixed: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardMixed')
    $expected = @(
        "${hard}members' base permission read or none: on (none)"
        "${hard}Actions limited to GitHub-owned, verified or listed actions: on (local_only)"
        "${hard}actions pinned to a full-length commit SHA required: not readable (the answer has no sha_pinning_required)"
        "${hard}installed GitHub Apps, for the quarterly review: app-1, app-2"
        "app-99, app-100, app-101"
        "${hard}visibility gate: gateHidden not readable: contribution policy (HTTP 403: Stand-in refused to read it); SECURITY.md (couldn't read SECURITY.md: HTTP 403: Stand-in refused to read it); the baseline (HTTP 403: Stand-in refused to read them)")
    $missing = @($expected | Where-Object { -not $r.Output.Contains($_) })
    Check 'org hardening: a base permission of none and local actions are on, a missing pinning field, an unreadable property, file or rule is named, and apps past a full page are read' (-not $missing.Count -and $r.ExitCode -eq 0 -and $r.Output -notmatch 'read the first') "missing: $($missing -join ' | ') OUTPUT: $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardSelected')
    Check 'org hardening: selected actions whose list can''t be read are on, saying so, and no public repository is said as such' ($r.Output.Contains("organization orgHardSelected: hardening: Actions limited to GitHub-owned, verified or listed actions: on (selected; the list isn't readable: HTTP 403") -and $r.Output.Contains('organization orgHardSelected: hardening: visibility gate: no public repository, archived ones and forks aside')) $r.Output
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardActionsOff')
    Check 'org hardening: Actions off on every repository counts as limited' ($r.Output.Contains('organization orgHardActionsOff: hardening: Actions limited to GitHub-owned, verified or listed actions: on (Actions are off on every repository)')) $r.Output

    $hard = 'organization orgHardPaged: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardPaged')
    $gateLines = @($r.Output -split "`n" | Where-Object { $_ -like "${hard}visibility gate: *" } | ForEach-Object { $_.Trim() })
    Check 'org hardening: every page of public repositories and property values is read, so a repository on the second page is named and a policy on the second page counts' (($gateLines -join '|') -eq "${hard}visibility gate: gateBare lacks a contribution policy, a SECURITY.md, the baseline's pull request rule") "$($gateLines -join ' | ') OUTPUT: $($r.Output)"
    Check 'org hardening: every page of outside collaborators and blocked users is read' ($r.Output.Contains('user-100, user-101') -and $r.Output.Contains('spam-100, spam-101;') -and $r.Output -notmatch 'read the first') $r.Output
    $calls575 = @(Get-Content -LiteralPath $calls | Where-Object { $_ -match 'orgs/orgHardPaged/(repos|properties/values|outside_collaborators|blocks)\?' })
    Check 'org hardening: each list is read in pages of 100, stopping at the first short page' (@($calls575 | Where-Object { $_ -match 'per_page=100&page=2' }).Count -eq 4 -and -not @($calls575 | Where-Object { $_ -match 'page=3' }).Count -and -not @($calls575 | Where-Object { $_ -notmatch 'per_page=100&page=\d' }).Count) ($calls575 -join ' | ')

    $hard = 'organization orgHardShapes: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardShapes')
    $expected = @(
        "${hard}installed GitHub Apps, for the quarterly review: not readable (the answer has no installations)"
        "${hard}outside collaborators, for the quarterly review: not readable (the answer is not a list)"
        "${hard}blocked users: not readable (an answer that is not JSON)"
        "${hard}visibility gate: not readable (an answer that is not JSON)"
        "${hard}Actions limited to GitHub-owned, verified or listed actions: not readable (the answer has no allowed_actions)")
    $missing = @($expected | Where-Object { -not $r.Output.Contains($_) })
    Check 'org hardening: an answer without its list, not a list or not JSON, and one without allowed_actions, are not readable, never an empty list' (-not $missing.Count -and $r.ExitCode -eq 0) "missing: $($missing -join ' | ') OUTPUT: $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardUnknown')
    Check 'org hardening: an allowed_actions it doesn''t know is not readable and named' ($r.Output.Contains("organization orgHardUnknown: hardening: Actions limited to GitHub-owned, verified or listed actions: not readable (an allowed_actions it doesn't know: brand_new)")) $r.Output

    $hard = 'organization orgHardDefaultHidden: hardening: '
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgHardDefaultHidden')
    $gateLines = @($r.Output -split "`n" | Where-Object { $_ -like "${hard}visibility gate: *" } | ForEach-Object { $_.Trim() })
    Check 'org hardening: an unreadable default SECURITY.md is said, and a repository without its own isn''t named for it' (($gateLines -join '|') -eq "${hard}visibility gate: gateBare lacks the baseline's pull request rule|${hard}visibility gate: the organization's default SECURITY.md is not readable (couldn't read SECURITY.md: HTTP 403: Stand-in refused to read it), so a repository without its own isn't named for it") "$($gateLines -join ' | ') OUTPUT: $($r.Output)"

    # 8. Bad parameters.
    $r = Invoke-Baseline @()
    Check 'params: needs -Repo or -All' ($r.ExitCode -ne 0 -and $r.Output -match 'Pass -Repo <name> or -All') $r.Output
    $r = Invoke-Baseline @('-All', '-RequireChecks', 'test')
    Check 'params: -RequireChecks needs -Repo' ($r.ExitCode -ne 0 -and $r.Changes.Count -eq 0 -and $r.Output -match '-RequireChecks needs -Repo') $r.Output
    $r = Invoke-Baseline @('-Repo', 'autoChecks', '-RequireChecks', 'auto,test')
    Check 'params: -RequireChecks auto takes no job names' ($r.ExitCode -ne 0 -and $r.Changes.Count -eq 0 -and $r.Output -match 'pass auto alone') $r.Output
    $r = Invoke-Baseline @('-Repo', 'fresh', '-Owner', 'someone')
    Check 'params: -Owner picks the owner of the repository' (($r.Changes -join '|') -like '*BODY POST repos/someone/fresh/rulesets*') ($r.Changes -join '|')
    foreach ($with in @('-Repo', 'fresh'), @('-All')) {
        $r = Invoke-Baseline (@('-AllowAdvancedSetup') + $with)
        Check "params: -AllowAdvancedSetup is refused with $($with[0]), without -OrganizationPolicy" ($r.ExitCode -ne 0 -and $r.Changes.Count -eq 0 -and $r.Output -match 'pass it with -OrganizationPolicy') $r.Output
    }
    foreach ($extra in @('-Repo', 'fresh'), @('-All'), @('-RequireChecks', 'auto'), @('-SkipImmutableReleases')) {
        $r = Invoke-Baseline (@('-OrganizationPolicy') + $extra)
        Check "params: -OrganizationPolicy takes no $($extra[0])" ($r.ExitCode -ne 0 -and $r.Changes.Count -eq 0 -and $r.Output -match 'sets the organization.s policy alone') $r.Output
    }
  }

  if (Test-Part 'fork') {
    # 9. The approval policy for fork pull request workflows, on a repository and, with -OrganizationPolicy, the organization.
    $forkLabel = 'fork pull request workflows approved only for first-time contributors new to GitHub'
    $forkSegment = 'actions/permissions/fork-pr-contributor-approval'
    $forkRaised = 'first_time_contributors_new_to_github'
    $forkNotice = 'notice: a repository with a self-hosted runner or a pull_request workflow that uses secrets must keep all_external_contributors'
    foreach ($case in @(
            @{ Name = 'forkDrift'; Says = 'set' }
            @{ Name = 'forkRefused'; Says = 'not available (HTTP 403' })) {
        $name = $case.Name
        $r = Invoke-Baseline @('-Repo', $name)
        $get = @(Get-Content -LiteralPath $calls | Where-Object { $_ -like "*api --include repos/NCodeGroup/$name/$forkSegment" })
        $put = @($r.Bodies | Where-Object { $_.path -eq "repos/NCodeGroup/$name/$forkSegment" })
        Check "fork approval: $name reads the repository's policy and PUTs the raised one alone" ($get.Count -eq 1 -and $put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].body.approval_policy -eq $forkRaised -and @($put[0].body.Keys).Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
        Check "fork approval: $name reports '$($case.Says)'$(if ($name -eq 'forkRefused') { ' without failing the run' })" ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output -match [regex]::Escape("${name}: ${forkLabel}: $($case.Says)")) $r.Output
        Check "fork approval: $name prints the notice to keep the stricter policy" ($r.Output.Contains("${name}: $forkNotice")) $r.Output
    }
    $r = Invoke-Baseline @('-Repo', 'forkDrift', '-WhatIf')
    Check 'fork approval: -WhatIf says it would set the policy and writes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output -match [regex]::Escape("forkDrift: ${forkLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'fork approval: -WhatIf prints the notice to keep the stricter policy' ($r.Output.Contains("forkDrift: $forkNotice")) $r.Output
    foreach ($name in 'fresh', 'forkStrict') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "fork approval: $name, already first_time_contributors_new_to_github or stricter, is left alone" ($r.ExitCode -eq 0 -and -not @($r.Changes | Where-Object { $_ -like "*$forkSegment*" }).Count -and $r.Output -match [regex]::Escape("${name}: ${forkLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"
        Check "fork approval: $name prints no notice where it raises nothing" (-not $r.Output.Contains($forkNotice)) $r.Output
    }
    foreach ($case in @(
            @{ Name = 'forkUnknown'; Says = "an approval policy this script doesn't know ('brand_new_policy'), left as it is" }
            @{ Name = 'forkUnreadable'; Says = "couldn't read it: HTTP 403: Stand-in refused to read it" }
            @{ Name = 'forkNotJson'; Says = "couldn't read it: an answer that is not JSON" }
            @{ Name = 'forkNoPolicy'; Says = "couldn't read it: the answer has no approval_policy" })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "fork approval: $($case.Name) is reported as not available and left as it is, without failing the run" ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and -not @($r.Changes | Where-Object { $_ -like "*$forkSegment*" }).Count -and $r.Output -match [regex]::Escape("$($case.Name): ${forkLabel}: not available (") -and $r.Output.Contains($case.Says)) "$($r.Changes -join '|') $($r.Output)"
        Check "fork approval: $($case.Name) prints no notice where it raises nothing" (-not $r.Output.Contains($forkNotice)) $r.Output
    }

    $orgForkLabel = $forkLabel
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgForkDrift')
    $get = @(Get-Content -LiteralPath $calls | Where-Object { $_ -like "*api --include orgs/orgForkDrift/$forkSegment" })
    $put = @($r.Bodies | Where-Object { $_.path -eq "orgs/orgForkDrift/$forkSegment" })
    Check 'fork approval: -OrganizationPolicy reads the organization policy and PUTs the raised one alone' ($r.ExitCode -eq 0 -and $get.Count -eq 1 -and $put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].body.approval_policy -eq $forkRaised -and @($put[0].body.Keys).Count -eq 1 -and $r.Output -match [regex]::Escape("organization orgForkDrift: ${orgForkLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'fork approval: -OrganizationPolicy prints the notice to keep the stricter policy' ($r.Output.Contains("organization orgForkDrift: $forkNotice")) $r.Output
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgForkDrift', '-WhatIf')
    Check 'fork approval: -OrganizationPolicy -WhatIf says it would set the policy and writes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output -match [regex]::Escape("organization orgForkDrift: ${orgForkLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'fork approval: -OrganizationPolicy -WhatIf prints the notice to keep the stricter policy' ($r.Output.Contains("organization orgForkDrift: $forkNotice")) $r.Output
    foreach ($owner in 'orgEmpty', 'orgForkStrict') {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $owner)
        Check "fork approval: $owner, already first_time_contributors_new_to_github or stricter, is left alone" ($r.ExitCode -eq 0 -and -not @($r.Changes | Where-Object { $_ -like "*$forkSegment*" }).Count -and $r.Output -match [regex]::Escape("organization ${owner}: ${orgForkLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"
        Check "fork approval: $owner prints no notice where it raises nothing" (-not $r.Output.Contains($forkNotice)) $r.Output
    }
    foreach ($case in @(
            @{ Owner = 'orgForkUnknown'; Says = "an approval policy this script doesn't know ('brand_new_policy'), left as it is" }
            @{ Owner = 'orgForkUnreadable'; Says = "couldn't read it: HTTP 403" }
            @{ Owner = 'orgForkNotJson'; Says = "couldn't read it: an answer that is not JSON" })) {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $case.Owner)
        Check "fork approval: $($case.Owner) is reported, left as it is and fails the run, and the event policy is still created" ($r.ExitCode -eq 1 -and ($r.Changes -join '|') -eq "BODY POST orgs/$($case.Owner)/actions/policies" -and $r.Output -match [regex]::Escape("organization $($case.Owner): ${orgForkLabel}: not available (") -and $r.Output.Contains($case.Says)) "$($r.Changes -join '|') $($r.Output)"
    }
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgForkRefused')
    Check 'fork approval: a refused organization write fails the run, and the event policy is still created' ($r.ExitCode -eq 1 -and $r.Output -match [regex]::Escape("organization orgForkRefused: ${orgForkLabel}: not available (HTTP 403") -and ($r.Changes -join '|') -eq "BODY PUT orgs/orgForkRefused/$forkSegment|BODY POST orgs/orgForkRefused/actions/policies") "$($r.Changes -join '|') $($r.Output)"
  }

  if (Test-Part 'codeql') {
    # 10. A workflow that runs CodeQL on pull requests (ADR-0044). Where the ruleset is left alone, CodeQL's default setup
    # is turned off and reported like a security setting; a refusal never fails the run.
    $codeqlLabel = "CodeQL's default setup off, so .github/workflows/codeql.yml analyzes every pull request, a fork's too"
    $r = Invoke-Baseline @('-Repo', 'codeqlOurs')
    $put = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/codeqlOurs/code-scanning/default-setup' })
    Check 'codeql workflow: a ruleset left alone gets CodeQL''s default setup turned off with one PATCH, and the languages it analyzed are named' ($r.ExitCode -eq 0 -and $put.Count -eq 1 -and $put[0].method -eq 'PATCH' -and $put[0].body.state -eq 'not-configured' -and $r.Output.Contains("codeqlOurs: ${codeqlLabel}: set (it analyzes actions, csharp;")) "$($r.Changes -join '|') $($r.Output)"
    Check 'codeql workflow: a ruleset left alone gets no notice about the suite, and its repository is not switched' (-not $r.Output.Contains("notice: CodeQL's default setup runs") -and -not @($r.Changes | Where-Object { $_ -like '*query_suite*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOurs', '-WhatIf')
    Check 'codeql workflow: -WhatIf says it would turn the default setup off and changes nothing' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("codeqlOurs: ${codeqlLabel}: would set (it analyzes")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOursRefused')
    Check 'codeql workflow: a refusal is reported with the way out, and never fails the run' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output.Contains("codeqlOursRefused: ${codeqlLabel}: not available (HTTP 422: Stand-in refused code-scanning/default-setup). Where the organization's security configuration")) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOursOff')
    Check 'codeql workflow: a default setup that is off already is reported as already set, with no write for it' ($r.ExitCode -eq 0 -and $r.Output.Contains("codeqlOursOff: ${codeqlLabel}: already set") -and -not @($r.Changes | Where-Object { $_ -like '*default-setup*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOwned')
    Check 'codeql workflow: a ruleset of the owner''s, which is left alone, gets the default setup turned off too' ($r.ExitCode -eq 0 -and $r.Output.Contains("codeqlOwned: ${codeqlLabel}: set")) "$($r.Changes -join '|') $($r.Output)"

    # A ruleset the script writes gets the code-scanning rule from the workflow, and the default setup is turned off first.
    $r = Invoke-Baseline @('-Repo', 'codeqlFresh')
    $types = @($r.Body.rules.type)
    Check 'codeql workflow: a new ruleset follows the default setup''s turn-off, then delete-branch-on-merge' (($r.Changes[0..2] -join '|') -eq 'BODY PATCH repos/NCodeGroup/codeqlFresh/code-scanning/default-setup|BODY POST repos/NCodeGroup/codeqlFresh/rulesets|api -X PATCH repos/NCodeGroup/codeqlFresh -F delete_branch_on_merge=true' -and $r.Bodies[0].body.state -eq 'not-configured') ($r.Changes -join '|')
    Check 'codeql workflow: a new ruleset gets the code-scanning rule, and the suite is not switched' ($types -contains 'code_scanning' -and -not @($r.Changes | Where-Object { $_ -like '*query_suite*' }).Count) "$($types -join ',') $($r.Changes -join '|')"
    Check 'codeql workflow: the summary names the workflow, and says the default setup is turned off and what it analyzed' ($r.Output.Contains("done: codeqlFresh (main): create 'Protect main' with 0 required check(s), and a code-scanning rule (CodeQL runs in .github/workflows/codeql.yml); turn off CodeQL's default setup, which analyzes actions, csharp, so .github/workflows/codeql.yml can upload CodeQL's results")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'codeqlFresh', '-WhatIf')
    Check 'codeql workflow: -WhatIf changes nothing and says it would turn the default setup off' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains('would: codeqlFresh (main)') -and $r.Output.Contains("turn off CodeQL's default setup")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlFreshNoLanguage')
    Check 'codeql workflow: a default setup that analyzes no language still gets the rule and the turn-off, and no notice about it' ($r.ExitCode -eq 0 -and @($r.Body.rules.type) -contains 'code_scanning' -and ($r.Changes -join '|').Contains('BODY PATCH repos/NCodeGroup/codeqlFreshNoLanguage/code-scanning/default-setup') -and $r.Output -notmatch 'analyzes no language') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlFreshOff')
    Check 'codeql workflow: a default setup that is off already gets the rule and no default-setup change' ($r.ExitCode -eq 0 -and @($r.Body.rules.type) -contains 'code_scanning' -and -not @($r.Changes | Where-Object { $_ -like '*default-setup*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlFreshRefused')
    Check 'codeql workflow: a refused turn-off fails the repository, names the way out, and writes nothing else' ($r.ExitCode -eq 1 -and $r.Output.Contains("codeqlFreshRefused: FAILED: Couldn't turn off CodeQL's default setup for codeqlFreshRefused (HTTP 422") -and ($r.Changes -join '|') -eq 'BODY PATCH repos/NCodeGroup/codeqlFreshRefused/code-scanning/default-setup') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlPushOnly')
    Check 'codeql workflow: a workflow that runs only on push counts for nothing, so the default setup decides and is switched' (($r.Changes -join '|').Contains('query_suite=extended') -and -not ($r.Changes -join '|').Contains('BODY PATCH repos/NCodeGroup/codeqlPushOnly/code-scanning/default-setup')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlNoUpload')
    Check 'codeql workflow: a workflow that never uploads its results counts for nothing, so the default setup decides and is switched' (($r.Changes -join '|').Contains('query_suite=extended') -and -not ($r.Changes -join '|').Contains('BODY PATCH repos/NCodeGroup/codeqlNoUpload/code-scanning/default-setup')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOneUpload')
    Check 'codeql workflow: a workflow with one analyze step that uploads counts, so the default setup is turned off' ($r.ExitCode -eq 0 -and ($r.Changes -join '|').Contains('BODY PATCH repos/NCodeGroup/codeqlOneUpload/code-scanning/default-setup') -and @($r.Body.rules.type) -contains 'code_scanning') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlAuto', '-RequireChecks', 'auto', '-WhatIf')
    Check 'codeql workflow: -RequireChecks auto leaves out CodeQL languages' ($r.Output -match ('left out: .*' + [regex]::Escape('CodeQL languages (the code-scanning rule covers it)'))) $r.Output
    $r = Invoke-Baseline @('-Repo', 'codeqlUnreadable')
    Check 'codeql workflow: workflows that can''t be read keep the default setup deciding the rule, with one line saying so' ($r.ExitCode -eq 0 -and $r.Output.Contains("codeqlUnreadable: couldn't read the workflows to look for one that runs CodeQL on pull requests (couldn't read .github/workflows: ") -and $r.Output.Contains("CodeQL's default setup decides the code-scanning rule") -and @($r.Body.rules.type) -contains 'code_scanning' -and ($r.Changes -join '|').Contains('query_suite=extended') -and -not @($r.Changes | Where-Object { $_ -like 'BODY PATCH*default-setup*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOursChecks', '-RequireChecks', 'build-and-test')
    $patch = [array]::IndexOf(@($r.Changes), 'BODY PATCH repos/NCodeGroup/codeqlOursChecks/code-scanning/default-setup')
    $putAt = @($r.Changes | Where-Object { $_ -like 'BODY PUT repos/NCodeGroup/codeqlOursChecks/rulesets/*' })
    $putIndex = if ($putAt.Count) { [array]::IndexOf(@($r.Changes), $putAt[0]) } else { -1 }
    Check 'codeql workflow: -RequireChecks keeps a rewritten ruleset''s code-scanning rule, and turns the default setup off before the write, with no suite switch' ($r.ExitCode -eq 0 -and @($r.Body.rules.type) -contains 'code_scanning' -and $patch -ge 0 -and $putIndex -gt $patch -and -not @($r.Changes | Where-Object { $_ -like '*query_suite*' }).Count -and $r.Output.Contains('and keeps its code-scanning rule') -and $r.Output.Contains("turn off CodeQL's default setup")) "$patch $putIndex $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOursChecks', '-RequireChecks', 'build-and-test', '-WhatIf')
    Check 'codeql workflow: -RequireChecks -WhatIf on a kept rule changes nothing and says what would be done' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains('would: codeqlOursChecks (main)')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlOursUnreadable')
    Check 'codeql workflow: a default setup that can''t be read, beside a ruleset left alone, is reported as not available, with no write and no failure' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output.Contains("codeqlOursUnreadable: ${codeqlLabel}: not available (couldn't read it: HTTP 403") -and -not @($r.Changes | Where-Object { $_ -like '*default-setup*' }).Count -and -not @($r.Bodies | Where-Object { $_.path -like '*default-setup*' }).Count) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'codeqlFreshUnreadable')
    Check 'codeql workflow: a default setup that can''t be read, with no ruleset, skips the repository with the reason and writes nothing' ($r.Output.Contains("codeqlFreshUnreadable: skipped (couldn't read CodeQL's default setup: HTTP 403") -and $r.Output -notmatch 'FAILED' -and $r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0) "$($r.Changes -join '|') $($r.Output)"
  }

  if (Test-Part 'contribution') {
    # 11. The contribution policy (ADR-0052): the property, the interaction limit and the fork approval policy.
    $propertyPath = { param($name) "repos/NCodeGroup/$name/properties/values" }
    $limitPath = { param($name) "repos/NCodeGroup/$name/interaction-limits" }
    $forkPath = { param($name) "repos/NCodeGroup/$name/actions/permissions/fork-pr-contributor-approval" }
    $strictLabel = { param($policy) "fork pull request workflows approved for every outside contributor (the contribution policy is $policy)" }
    $limitLabel = 'interaction limit collaborators_only for six months'
    $forkLabel = 'fork pull request workflows approved only for first-time contributors new to GitHub'
    $sentTo = { param($r, $path) @($r.Bodies | Where-Object { $_.path -eq $path }) }

    $r = Invoke-Baseline @('-Repo', 'cpMaintainers')
    $property = & $sentTo $r (& $propertyPath 'cpMaintainers')
    $limit = & $sentTo $r (& $limitPath 'cpMaintainers')
    $fork = & $sentTo $r (& $forkPath 'cpMaintainers')
    Check 'contribution: maintainers is read from .copier-answers.yml and said' ($r.ExitCode -eq 0 -and $r.Output.Contains('cpMaintainers: contribution policy: maintainers (from its .copier-answers.yml)')) $r.Output
    Check 'contribution: maintainers is mirrored into the property with one PATCH of it alone' ($property.Count -eq 1 -and $property[0].method -eq 'PATCH' -and @($property[0].body.properties).Count -eq 1 -and $property[0].body.properties[0].property_name -eq 'contribution-policy' -and $property[0].body.properties[0].value -eq 'maintainers' -and $r.Output.Contains('cpMaintainers: contribution-policy property maintainers: set')) "$($r.Changes -join '|') $($r.Output)"
    Check 'contribution: maintainers gets the interaction limit collaborators_only for six months, and the new expiry is printed' ($limit.Count -eq 1 -and $limit[0].method -eq 'PUT' -and $limit[0].body.limit -eq 'collaborators_only' -and $limit[0].body.expiry -eq 'six_months' -and $r.Output.Contains("cpMaintainers: ${limitLabel}: set (expires 2027-05-28T12:00:00Z)")) "$($r.Changes -join '|') $($r.Output)"
    Check 'contribution: maintainers raises fork approval to all_external_contributors, with no ADR-0039 notice' ($fork.Count -eq 1 -and $fork[0].body.approval_policy -eq 'all_external_contributors' -and @($fork[0].body.Keys).Count -eq 1 -and $r.Output.Contains("cpMaintainers: $(& $strictLabel 'maintainers'): set") -and -not $r.Output.Contains('must keep all_external_contributors')) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpMaintainers', '-WhatIf')
    Check 'contribution: -WhatIf writes nothing and says what it would set' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains('cpMaintainers: contribution-policy property maintainers: would set') -and $r.Output.Contains("cpMaintainers: ${limitLabel}: would set (every run renews it)") -and $r.Output.Contains("cpMaintainers: $(& $strictLabel 'maintainers'): would set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpMaintainersSet')
    Check 'contribution: a property that already matches and a fork approval already strict get no write' ((& $sentTo $r (& $propertyPath 'cpMaintainersSet')).Count -eq 0 -and (& $sentTo $r (& $forkPath 'cpMaintainersSet')).Count -eq 0 -and $r.Output.Contains('cpMaintainersSet: contribution-policy property maintainers: already set') -and $r.Output.Contains("cpMaintainersSet: $(& $strictLabel 'maintainers'): already set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'contribution: every run renews the interaction limit and prints the new expiry' ((& $sentTo $r (& $limitPath 'cpMaintainersSet')).Count -eq 1 -and $r.Output.Contains("cpMaintainersSet: ${limitLabel}: set (expires 2027-05-28T12:00:00Z)")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpCurated')
    $property = & $sentTo $r (& $propertyPath 'cpCurated')
    Check 'contribution: a quoted answer with a comment reads as curated, and is mirrored into the property' ($r.Output.Contains('cpCurated: contribution policy: curated (from its .copier-answers.yml)') -and $property.Count -eq 1 -and $property[0].body.properties[0].value -eq 'curated') "$($r.Changes -join '|') $($r.Output)"
    Check 'contribution: curated gets no interaction limit, and says why' ((& $sentTo $r (& $limitPath 'cpCurated')).Count -eq 0 -and $r.Output.Contains('cpCurated: interaction limit: left as it is (the contribution policy is curated, which welcomes issues and comments)')) "$($r.Changes -join '|') $($r.Output)"
    Check 'contribution: curated raises fork approval to all_external_contributors' ((& $sentTo $r (& $forkPath 'cpCurated'))[0].body.approval_policy -eq 'all_external_contributors' -and $r.Output.Contains("cpCurated: $(& $strictLabel 'curated'): set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpOpen')
    Check 'contribution: open is mirrored into the property, gets no interaction limit, and keeps ADR-0039''s approval' ((& $sentTo $r (& $propertyPath 'cpOpen'))[0].body.properties[0].value -eq 'open' -and (& $sentTo $r (& $limitPath 'cpOpen')).Count -eq 0 -and (& $sentTo $r (& $forkPath 'cpOpen')).Count -eq 0 -and $r.Output.Contains('cpOpen: interaction limit: left as it is (the contribution policy is open, which takes outside contributions)') -and $r.Output.Contains("cpOpen: ${forkLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'cpOpenDrift')
    Check 'contribution: an open answer rewrites a property that says otherwise, and raises first_time_contributors as ADR-0039 has it' ((& $sentTo $r (& $propertyPath 'cpOpenDrift'))[0].body.properties[0].value -eq 'open' -and (& $sentTo $r (& $forkPath 'cpOpenDrift'))[0].body.approval_policy -eq 'first_time_contributors_new_to_github' -and $r.Output.Contains('cpOpenDrift: contribution-policy property open: set')) "$($r.Changes -join '|') $($r.Output)"

    # A curated or open repository's own collaborators_only limit blocks the issues and comments its policy welcomes
    # (ADR-0930): one that ends more than 31 days away, 744 hours, is lifted, and that line stands for the limit's
    # state. A shorter one, or one without an end, gets a notice with the command, -WhatIf too; no limit, the
    # organization's or another limit gets neither, and a limit it can't read is reported. <date> stands for a date.
    $lifted = { param($policy, $why) "interaction limit collaborators_only (until <date>) lifted, since the contribution policy is $policy, ${why}: " }
    $curatedLifted = & $lifted 'curated' 'which welcomes issues and comments'
    foreach ($case in @(
            @{ Name = 'cpCuratedLimited'; Line = "${curatedLifted}set"; WhatIf = "${curatedLifted}would set"; Says = 'has its own six-month limit lifted' }
            @{ Name = 'cpOpenLimited'; Line = "$(& $lifted 'open' 'which takes outside contributions')set"; WhatIf = "$(& $lifted 'open' 'which takes outside contributions')would set"; Says = 'has its own limit that ends an hour past 31 days lifted' }
            @{ Name = 'cpCuratedLimitRefused'; Line = "${curatedLifted}not available (HTTP 403: Stand-in refused interaction-limits)"; WhatIf = "${curatedLifted}would set"; Says = 'has a refused lift reported, and the run goes on' })) {
        foreach ($whatIf in $false, $true) {
            $r = Invoke-Baseline (@('-Repo', $case.Name) + @(if ($whatIf) { '-WhatIf' }))
            $limitLines = @($r.Output -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match "^$($case.Name): (notice: the )?interaction limit" } | ForEach-Object { $_ -replace '\(until [0-9]{4}-[0-9]{2}-[0-9]{2}\)', '(until <date>)' })
            $want = "$($case.Name): $(if ($whatIf) { $case.WhatIf } else { $case.Line })"
            Check "contribution: $($case.Name)$(if ($whatIf) { ' -WhatIf' }) $($case.Says)$(if ($whatIf) { ', as -WhatIf says without a write' })" ($r.ExitCode -eq 0 -and ($limitLines -join "`n") -ceq $want -and ($r.Changes -contains "api -X DELETE $(& $limitPath $case.Name)") -ne $whatIf -and $r.Output.Contains("$($case.Name): pull request creation for ")) "$($limitLines -join ' | ') $($r.Changes -join '|') OUTPUT: $($r.Output)"
        }
    }
    $liftNotice = { param($name, $policy, $until) "${name}: notice: the interaction limit collaborators_only ($until) blocks the issues and comments its $policy policy welcomes; to lift it, run: gh api -X DELETE repos/NCodeGroup/$name/interaction-limits" }
    foreach ($whatIf in $false, $true) {
        foreach ($case in @(
                @{ Name = 'cpCuratedLimitedShort'; Policy = 'curated'; Line = (& $liftNotice 'cpCuratedLimitedShort' 'curated' 'until <date>'); Says = 'gets the notice for its own limit that ends an hour short of 31 days' }
                @{ Name = 'cpOpenLimitedShort'; Policy = 'open'; Line = (& $liftNotice 'cpOpenLimitedShort' 'open' 'until <date>'); Says = 'gets the notice for its own limit that ends in a day' }
                @{ Name = 'cpCuratedNoExpiry'; Policy = 'curated'; Line = (& $liftNotice 'cpCuratedNoExpiry' 'curated' 'with no expiry in the answer'); Says = 'with its own limit and no expires_at gets the notice, saying the answer gives no expiry' }
                @{ Name = 'cpCurated'; Policy = 'curated'; Line = $null; Says = 'with no limit gets no notice' }
                @{ Name = 'cpCuratedOrgLimit'; Policy = 'curated'; Line = $null; Says = 'with the organization''s limit gets no notice' }
                @{ Name = 'cpCuratedOtherLimit'; Policy = 'curated'; Line = $null; Says = 'with another limit gets no notice' }
                @{ Name = 'cpCuratedLimitUnread'; Policy = 'curated'; Line = "cpCuratedLimitUnread: interaction limit: not available (couldn't read it: HTTP 403: Stand-in refused to read it)"; Says = 'with a limit it can''t read says so and gets no notice' }
                @{ Name = 'cpCuratedLimitNotJson'; Policy = 'curated'; Line = "cpCuratedLimitNotJson: interaction limit: not available (couldn't read it: an answer that is not JSON)"; Says = 'with a limit answer that isn''t JSON says so and gets no notice' })) {
            $r = Invoke-Baseline (@('-Repo', $case.Name) + @(if ($whatIf) { '-WhatIf' }))
            $why = if ($case.Policy -eq 'open') { 'which takes outside contributions' } else { 'which welcomes issues and comments' }
            $kept = "$($case.Name): interaction limit: left as it is (the contribution policy is $($case.Policy), $why)"
            $limitLines = @($r.Output -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_.StartsWith("$($case.Name): interaction limit") -or $_.StartsWith("$($case.Name): notice: the interaction limit") } | ForEach-Object { $_ -replace '\(until [0-9]{4}-[0-9]{2}-[0-9]{2}\)', '(until <date>)' })
            $want = @($kept) + @(if ($case.Line) { $case.Line })
            Check "contribution: $($case.Name)$(if ($whatIf) { ' -WhatIf' }) $($case.Says), and writes no limit" ($r.ExitCode -eq 0 -and ($limitLines -join "`n") -eq ($want -join "`n") -and (& $sentTo $r (& $limitPath $case.Name)).Count -eq 0 -and ($r.Changes -join '|') -notmatch 'interaction-limits(\||$)') "$($limitLines -join ' | ') OUTPUT: $($r.Output)"
        }
    }

    # A repository without a policy is closed (ADR-0052, fourth decision): enforced as maintainers, with the interaction limit and strict
    # fork approval, its property left as it is, and the line saying why.
    foreach ($case in @(
            @{ Name = 'cpNoAnswer'; Why = 'its .copier-answers.yml has no contributions answer' }
            @{ Name = 'cpUnknown'; Why = "its .copier-answers.yml answers contributions with 'everyone', which this script doesn't know" }
            @{ Name = 'cpNoFile'; Why = 'it has no .copier-answers.yml and no contribution-policy property' }
            @{ Name = 'cpPropertyUnknown'; Why = "it has no .copier-answers.yml, and its contribution-policy property is 'sometimes', which this script doesn't know" }
            @{ Name = 'cpNoAnswerProperty'; Why = 'its .copier-answers.yml has no contributions answer' }
            @{ Name = 'cpNoAnswerOpenProperty'; Why = 'its .copier-answers.yml has no contributions answer' }
            @{ Name = 'cpMiscased'; Why = "its .copier-answers.yml answers contributions with 'Maintainers', which this script doesn't know" }
            @{ Name = 'cpUserNoFile'; Why = 'it has no .copier-answers.yml, and a user owns it, so it has no custom property' })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        $limit = & $sentTo $r (& $limitPath $case.Name)
        $fork = & $sentTo $r (& $forkPath $case.Name)
        Check "contribution: $($case.Name) has no policy, so it is enforced as maintainers, says why and writes no property" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case.Name): contribution policy: maintainers, as for every repository without one ($($case.Why)); its contribution-policy property is left as it is, and only an answer of open opens it (the template's ADR-0052)") -and (& $sentTo $r (& $propertyPath $case.Name)).Count -eq 0 -and $limit.Count -eq 1 -and $limit[0].body.limit -eq 'collaborators_only' -and $r.Output.Contains("$($case.Name): ${limitLabel}: set (expires 2027-05-28T12:00:00Z)") -and $fork.Count -eq 1 -and $fork[0].body.approval_policy -eq 'all_external_contributors' -and $r.Output.Contains("$($case.Name): $(& $strictLabel 'maintainers'): set") -and -not $r.Output.Contains('must keep all_external_contributors')) "$($r.Changes -join '|') $($r.Output)"
    }

    # A policy that can't be read is unknown: nothing about it is written, and ADR-0039 decides the fork approval.
    foreach ($case in @(
            @{ Name = 'cpAnswersFailed'; Why = "couldn't read .copier-answers.yml: HTTP 500: Stand-in refused to read it" }
            @{ Name = 'cpAnswersNoText'; Why = "couldn't read .copier-answers.yml: the contents API sent no base64 UTF-8 text" }
            @{ Name = 'cpPropertyFailed'; Why = "it has no .copier-answers.yml, and its contribution-policy property couldn't be read: HTTP 403: Stand-in refused to read them" })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "contribution: $($case.Name)'s policy can't be read, so it says why and writes no property, limit or fork approval" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case.Name): contribution policy: unknown ($($case.Why)); its contribution-policy property and interaction limit are left as they are, and its fork approval policy is ADR-0039's") -and (& $sentTo $r (& $propertyPath $case.Name)).Count -eq 0 -and (& $sentTo $r (& $limitPath $case.Name)).Count -eq 0 -and (& $sentTo $r (& $forkPath $case.Name)).Count -eq 0) "$($r.Changes -join '|') $($r.Output)"
    }

    $r = Invoke-Baseline @('-Repo', 'cpUnreadLoose')
    $fork = & $sentTo $r (& $forkPath 'cpUnreadLoose')
    Check 'contribution: with a policy that can''t be read, ADR-0039 still raises first_time_contributors, with its notice' ($fork.Count -eq 1 -and $fork[0].body.approval_policy -eq 'first_time_contributors_new_to_github' -and $r.Output.Contains("cpUnreadLoose: ${forkLabel}: set") -and $r.Output.Contains('must keep all_external_contributors') -and (& $sentTo $r (& $propertyPath 'cpUnreadLoose')).Count -eq 0 -and (& $sentTo $r (& $limitPath 'cpUnreadLoose')).Count -eq 0) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpNoAnswer', '-WhatIf')
    Check 'contribution: -WhatIf on a repository without a policy says it would set the limit and strict fork approval, and writes nothing' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains('cpNoAnswer: contribution policy: maintainers, as for every repository without one') -and $r.Output.Contains("cpNoAnswer: ${limitLabel}: would set (every run renews it)") -and $r.Output.Contains("cpNoAnswer: $(& $strictLabel 'maintainers'): would set")) "$($r.Changes -join '|') $($r.Output)"
    # -WhatIf reads a maintainers repository's interaction limit and prints exactly one line for it.
    foreach ($case in @(
            @{ Name = 'cpMaintainersLimited'; Line = 'already set (expires 2027-05-28T12:00:00Z; every run renews it)'; Says = 'already set where the repository''s own limit is in place' }
            @{ Name = 'cpLimitOther'; Line = 'would set (every run renews it)'; Says = 'would set where the repository has another limit' }
            @{ Name = 'cpLimitOrg'; Line = 'would set (every run renews it)'; Says = 'would set where the limit is the organization''s' }
            @{ Name = 'cpLimitNotJson'; Line = "not available (couldn't read it: an answer that is not JSON)"; Says = 'not available where the answer is not JSON' }
            @{ Name = 'cpLimitUnread'; Line = "not available (couldn't read it: HTTP 403: Stand-in refused to read it)"; Says = 'not available, with the reason, where the limit can''t be read' })) {
        $r = Invoke-Baseline @('-Repo', $case.Name, '-WhatIf')
        $lines = @($r.Output -split "`n" | Where-Object { $_ -like "*$($case.Name): ${limitLabel}: *" } | ForEach-Object { $_.Trim() })
        Check "contribution: -WhatIf reads the interaction limit and says $($case.Says)" ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $lines.Count -eq 1 -and $lines[0] -eq "$($case.Name): ${limitLabel}: $($case.Line)") "$($lines -join ' | ') OUTPUT: $($r.Output)"
    }
    $r = Invoke-Baseline @('-Repo', 'cpCrlf')
    Check 'contribution: a CRLF answers file reads as maintainers, like an LF one' ($r.Output.Contains('cpCrlf: contribution policy: maintainers (from its .copier-answers.yml)') -and (& $sentTo $r (& $propertyPath 'cpCrlf'))[0].body.properties[0].value -eq 'maintainers' -and (& $sentTo $r (& $limitPath 'cpCrlf')).Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    foreach ($case in @(@{ Name = 'cpForkNotJson'; Says = "couldn't read it: an answer that is not JSON" }, @{ Name = 'cpForkNoPolicy'; Says = "couldn't read it: the answer has no approval_policy" })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "contribution: a fork approval answer that can't be read ($($case.Name)) is reported and not written" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case.Name): $(& $strictLabel 'curated'): not available ($($case.Says))") -and (& $sentTo $r (& $forkPath $case.Name)).Count -eq 0) "$($r.Changes -join '|') $($r.Output)"
    }

    $r = Invoke-Baseline @('-Repo', 'cpFromProperty')
    Check 'contribution: without .copier-answers.yml the property decides, and is not written back' ($r.Output.Contains('cpFromProperty: contribution policy: maintainers (from its contribution-policy property)') -and (& $sentTo $r (& $propertyPath 'cpFromProperty')).Count -eq 0 -and (& $sentTo $r (& $limitPath 'cpFromProperty')).Count -eq 1 -and (& $sentTo $r (& $forkPath 'cpFromProperty'))[0].body.approval_policy -eq 'all_external_contributors') "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'cpPropertyUnreadable')
    Check 'contribution: a property that can''t be read is reported and not written, and the answer is still enforced' ($r.ExitCode -eq 0 -and $r.Output.Contains("cpPropertyUnreadable: contribution-policy property maintainers: not available (couldn't read it: HTTP 403") -and (& $sentTo $r (& $propertyPath 'cpPropertyUnreadable')).Count -eq 0 -and (& $sentTo $r (& $limitPath 'cpPropertyUnreadable')).Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'cpLimitRefused')
    Check 'contribution: a refused interaction limit is reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output.Contains("cpLimitRefused: ${limitLabel}: not available (HTTP 409") -and $r.Output.Contains('cpLimitRefused: allow pull_request_target for the code-review workflows')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'cpForkUnknown')
    Check 'contribution: an approval policy the script doesn''t know is reported and left as it is' ($r.Output.Contains("cpForkUnknown: $(& $strictLabel 'curated'): not available (couldn't read it: an approval policy this script doesn't know ('brand_new_policy'), left as it is)") -and (& $sentTo $r (& $forkPath 'cpForkUnknown')).Count -eq 0) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'cpUserOwned')
    Check 'contribution: a user''s repository has no property to set, which is not reported as unreadable, and is still enforced' ($r.Output.Contains('cpUserOwned: contribution-policy property: none to set (a user owns it, so it has no custom property)') -and $r.Output -notmatch 'cpUserOwned: contribution-policy property[^\r\n]*: (not available|would set)' -and -not @(Get-Content -LiteralPath $calls | Where-Object { $_ -like '*properties/values*' }).Count -and (& $sentTo $r (& $forkPath 'cpUserOwned'))[0].body.approval_policy -eq 'all_external_contributors') "$($r.Changes -join '|') $($r.Output)"

    # An open repository's sign-off (ADR-0053): sign-off of web-based commits, and the sign-off workflow's job as a
    # required check in the baseline's own ruleset once the workflow is on the default branch.
    $webLabel = 'sign-off of web-based commits'
    $checkLabel = "required check 'Check sign-off' in 'Protect main'"
    $repoPath = { param($name) "repos/NCodeGroup/$name" }
    $webSent = { param($r, $name) @(& $sentTo $r (& $repoPath $name) | Where-Object { $_.body.web_commit_signoff_required -eq $true }) }
    $rulesetSent = { param($r, $name) @(& $sentTo $r "repos/NCodeGroup/$name/rulesets/101" | Where-Object { $_.method -eq 'PUT' }) }
    $contexts = { param($put) @($put.body.rules | Where-Object { $_.type -eq 'required_status_checks' } | ForEach-Object { $_.parameters.required_status_checks } | ForEach-Object { $_.context }) }

    $r = Invoke-Baseline @('-Repo', 'soReady')
    $web = & $webSent $r 'soReady'
    $put = & $rulesetSent $r 'soReady'
    $statusRule = @($put[0].body.rules | Where-Object { $_.type -eq 'required_status_checks' })
    Check 'sign-off: open turns on sign-off of web-based commits with one PATCH of it alone' ($r.ExitCode -eq 0 -and $web.Count -eq 1 -and @($web[0].body.Keys).Count -eq 1 -and $r.Output.Contains("soReady: ${webLabel}: set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'sign-off: open adds Check sign-off to Protect main''s required checks, keeping the checks, the strict policy and the other rules it has' ($put.Count -eq 1 -and ((& $contexts $put[0]) -join ',') -eq 'build,Check sign-off' -and $statusRule.Count -eq 1 -and $statusRule[0].parameters.strict_required_status_checks_policy -eq $true -and @($statusRule[0].parameters.required_status_checks | Where-Object { $_.integration_id -ne 15368 }).Count -eq 0 -and ((@($put[0].body.rules | ForEach-Object { $_.type }) | Sort-Object) -join ',') -eq 'deletion,non_fast_forward,pull_request,required_status_checks' -and $r.Output.Contains("soReady: ${checkLabel}: set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soReady', '-WhatIf')
    Check 'sign-off: -WhatIf writes nothing and says what it would set' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("soReady: ${webLabel}: would set") -and $r.Output.Contains("soReady: ${checkLabel}: would set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soNoChecks')
    $put = & $rulesetSent $r 'soNoChecks'
    Check 'sign-off: a Protect main with no required checks gets a strict rule requiring Check sign-off alone' ($put.Count -eq 1 -and ((& $contexts $put[0]) -join ',') -eq 'Check sign-off' -and @($put[0].body.rules | Where-Object { $_.type -eq 'required_status_checks' })[0].parameters.strict_required_status_checks_policy -eq $true -and @($put[0].body.rules | Where-Object { $_.type -eq 'pull_request' }).Count -eq 1) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soDone')
    Check 'sign-off: a repository that has both already gets no write for them' ((& $webSent $r 'soDone').Count -eq 0 -and (& $rulesetSent $r 'soDone').Count -eq 0 -and $r.Output.Contains("soDone: ${webLabel}: already set") -and $r.Output.Contains("soDone: ${checkLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soNoWorkflow')
    Check 'sign-off: without sign-off.yml on the default branch the check is not required yet, and web sign-off still is' ((& $webSent $r 'soNoWorkflow').Count -eq 1 -and (& $rulesetSent $r 'soNoWorkflow').Count -eq 0 -and $r.Output.Contains("soNoWorkflow: required check 'Check sign-off': not yet (.github/workflows/sign-off.yml isn't on main; a run once it is makes it required)")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soOtherRuleset')
    Check 'sign-off: a ruleset of another name is left alone, and the line names the job to add to it' ((& $rulesetSent $r 'soOtherRuleset').Count -eq 0 -and $r.Output.Contains("soOtherRuleset: required check 'Check sign-off': not set (no 'Protect main' ruleset; add the 'Check sign-off' job of .github/workflows/sign-off.yml to the ruleset that protects main)")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soRefused')
    Check 'sign-off: refusals are reported, and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("soRefused: ${webLabel}: not available (HTTP 422: Stand-in refused web_commit_signoff_required)") -and $r.Output.Contains("soRefused: ${checkLabel}: not available (HTTP 403: Stand-in refused rulesets/101)")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'soUnread')
    Check 'sign-off: an answer without the web sign-off field is reported and not written' ((& $webSent $r 'soUnread').Count -eq 0 -and $r.Output.Contains("soUnread: ${webLabel}: not available (the repository's answer doesn't say)")) "$($r.Changes -join '|') $($r.Output)"

    # A read the sign-off step makes that fails, or a rule it can't extend, is reported, sends no ruleset write, and the
    # run goes on to the steps after it.
    foreach ($case in @(
            @{ Name = 'soWorkflowUnread'; Says = "required check 'Check sign-off': not available (couldn't read .github/workflows/sign-off.yml: HTTP 500: Stand-in refused to read it)" }
            @{ Name = 'soRulesetsUnread'; Says = "required check 'Check sign-off': not available (couldn't read the rulesets: HTTP 500: Stand-in refused to read them)" }
            @{ Name = 'soRulesetUnread'; Says = "required check 'Check sign-off': not available (couldn't read 'Protect main': HTTP 403: Stand-in refused to read them)" }
            @{ Name = 'soBareChecks'; Says = "required check 'Check sign-off': not set (its required checks rule came without parameters; add the job in the ruleset's settings on GitHub)" })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "sign-off: $($case.Name) is reported, sends no ruleset write and the run goes on" ($r.ExitCode -eq 0 -and $r.Output -notmatch 'FAILED' -and $r.Output.Contains("$($case.Name): $($case.Says)") -and (& $rulesetSent $r $case.Name).Count -eq 0 -and (& $webSent $r $case.Name).Count -eq 1 -and $r.Output.Contains("$($case.Name): allow pull_request_target for the code-review workflows: ")) "$($r.Changes -join '|') $($r.Output)"
    }

    foreach ($name in 'soCurated', 'soMaintainers') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "sign-off: $name, which isn't open, gets neither, even with sign-off.yml on its default branch" ((& $webSent $r $name).Count -eq 0 -and (& $rulesetSent $r $name).Count -eq 0 -and -not $r.Output.Contains($webLabel) -and -not $r.Output.Contains("'Check sign-off'")) "$($r.Changes -join '|') $($r.Output)"
    }

    # Who may create issues and pull requests, and the limit on open pull requests (ADR-0929). Lines holds what follows
    # the repository's name in each line about them, in order, and Writes the changes sent for them.
    $issues = { param($who) "issue creation for ${who}: " }
    $pulls = { param($who) "pull request creation for ${who}: " }
    $cap = { param($most) "open pull request limit of $most, drafts included, for users without write access: " }
    $closed = 'collaborators only'
    $everyone = 'everyone'
    $creationLines = { param($r, $name) @($r.Output -split '\r?\n' | Where-Object { $_ -match "^${name}: (issue creation|pull request creation|open pull request limit) " } | ForEach-Object { $_.Substring($name.Length + 2).TrimEnd() }) }
    $creationWrites = { param($r, $name) @($r.Bodies | Where-Object { $_.path -eq "graphql $name" -or $_.path -eq "repos/NCodeGroup/$name/interaction-limits/pulls/creation-cap" -or ($_.path -eq "repos/NCodeGroup/$name" -and $_.body.pull_request_creation_policy) } | ForEach-Object {
                if ($_.path -like 'graphql *') { "issues $($_.body.variables.policy)" } elseif ($_.path -like '*/creation-cap') { "$($_.method) cap $($_.body.enabled) $($_.body.max_open_pull_requests) $($_.body.include_drafts)" } else { "$($_.method) pulls $($_.body.pull_request_creation_policy)" } }) }
    foreach ($case in @(
            @{ Name = 'cpMaintainers'; Says = 'maintainers closes both'; Lines = "$(& $issues $closed)set", "$(& $pulls $closed)set"; Writes = 'issues COLLABORATORS_ONLY', 'PATCH pulls collaborators_only' }
            @{ Name = 'ccMaintainersSet'; Says = 'maintainers with both closed writes nothing'; Lines = "$(& $issues $closed)already set", "$(& $pulls $closed)already set"; Writes = @() }
            @{ Name = 'cpMaintainersNoIssues'; Says = 'maintainers with its issues off needs no issue setting'; Lines = "$(& $issues $closed)not needed (the repository's issues are off)", "$(& $pulls $closed)set"; Writes = @('PATCH pulls collaborators_only') }
            @{ Name = 'cpNoAnswer'; Says = 'a repository without a policy is closed as maintainers'; Lines = "$(& $issues $closed)set", "$(& $pulls $closed)set"; Writes = 'issues COLLABORATORS_ONLY', 'PATCH pulls collaborators_only' }
            @{ Name = 'cpNoFile'; Says = 'a repository without an answers file or a property is closed as maintainers'; Lines = "$(& $issues $closed)set", "$(& $pulls $closed)set"; Writes = 'issues COLLABORATORS_ONLY', 'PATCH pulls collaborators_only' }
            @{ Name = 'cpCurated'; Says = 'curated closes pull requests alone'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $closed)set"; Writes = @('PATCH pulls collaborators_only') }
            @{ Name = 'ccCuratedClosed'; Says = 'curated opens issue creation again'; Lines = "$(& $issues $everyone)set", "$(& $pulls $closed)set"; Writes = 'issues ALL', 'PATCH pulls collaborators_only' }
            @{ Name = 'cpOpen'; Says = 'open gets the limit alone where everyone creates both'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $everyone)already set", "$(& $cap 2)set"; Writes = @('PATCH cap True 2 True') }
            @{ Name = 'ccOpenClosed'; Says = 'open opens both again'; Lines = "$(& $issues $everyone)set", "$(& $pulls $everyone)set", "$(& $cap 2)set"; Writes = 'issues ALL', 'PATCH pulls all', 'PATCH cap True 2 True' }
            @{ Name = 'ccOpenSet'; Says = 'open with a limit of two that counts drafts writes nothing'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $everyone)already set", "$(& $cap 2)already set"; Writes = @() }
            @{ Name = 'ccOpenStricter'; Says = 'open keeps a limit of one that counts drafts'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $everyone)already set", "$(& $cap 1)already set"; Writes = @() }
            @{ Name = 'ccOpenLooser'; Says = 'open lowers a limit of three'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $everyone)already set", "$(& $cap 2)set"; Writes = @('PATCH cap True 2 True') }
            @{ Name = 'ccOpenNoDrafts'; Says = 'open has a limit of one count drafts and keeps its number'; Lines = "$(& $issues $everyone)already set", "$(& $pulls $everyone)already set", "$(& $cap 1)set"; Writes = @('PATCH cap True 1 True') }
            @{ Name = 'ccOpenUnread'; Says = 'a setting it can''t read is left alone, with the reason'; Lines = "$(& $issues $everyone)not available (couldn't read it: HTTP 502: Stand-in refused the query)", "$(& $pulls $everyone)not available (the repository's answer doesn't include it)", "$(& $cap 2)not available (couldn't read it: HTTP 403: Stand-in refused to read it)"; Writes = @() }
            @{ Name = 'ccOpenOddAnswers'; Says = 'an answer without the policy or that isn''t JSON changes nothing'; Lines = "$(& $issues $everyone)not available (couldn't read it: the answer doesn't include it)", "$(& $pulls $everyone)already set", "$(& $cap 2)not available (couldn't read it: an answer that is not JSON)"; Writes = @() }
            @{ Name = 'ccOpenEmptyCap'; Says = 'a GraphQL errors list or a limit without enabled changes nothing'; Lines = "$(& $issues $everyone)not available (couldn't read it: GraphQL: Stand-in has no access)", "$(& $pulls $everyone)already set", "$(& $cap 2)not available (couldn't read it: the answer doesn't include it)"; Writes = @() }
            @{ Name = 'ccOpenRefused'; Says = 'a refusal of each is reported and the next one is tried'; Lines = "$(& $issues $everyone)not available (GraphQL: Stand-in has no access)", "$(& $pulls $everyone)not available (HTTP 422: Stand-in refused pull_request_creation_policy)", "$(& $cap 2)not available (HTTP 403: Stand-in refused interaction-limits/pulls/creation-cap)"; Writes = 'issues ALL', 'PATCH pulls all', 'PATCH cap True 2 True' }
            @{ Name = 'ccMaintainersRefused'; Says = 'a mutation refused with a status is reported'; Lines = "$(& $issues $closed)not available (HTTP 502: Stand-in refused the query)", "$(& $pulls $closed)set"; Writes = 'issues COLLABORATORS_ONLY', 'PATCH pulls collaborators_only' }
            @{ Name = 'ccMaintainersStuck'; Says = 'a mutation whose answer still gives the old policy is not said to be set'; Lines = "$(& $issues $closed)not available (GitHub took the change and still answers 'ALL')", "$(& $pulls $closed)set"; Writes = 'issues COLLABORATORS_ONLY', 'PATCH pulls collaborators_only' }
            @{ Name = 'cpAnswersFailed'; Says = 'a policy that can''t be read leaves each as it is'; Lines = @(); Writes = @() })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        $lines = & $creationLines $r $case.Name
        $writes = & $creationWrites $r $case.Name
        Check "who may create: $($case.Name): $($case.Says)" ($r.ExitCode -eq 0 -and ($lines -join "`n") -ceq (@($case.Lines) -join "`n") -and ($writes -join '|') -ceq (@($case.Writes) -join '|')) "lines: $($lines -join ' | ') writes: $($writes -join ' | ') OUTPUT: $($r.Output)"
        if (-not $case.Writes) { continue }
        # -WhatIf says would set for each change a run sends, a refused one too, since only the change is refused.
        $r = Invoke-Baseline @('-Repo', $case.Name, '-WhatIf')
        $lines = & $creationLines $r $case.Name
        Check "who may create: $($case.Name) -WhatIf sends no change and says would set for each" ($r.ExitCode -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Changes.Count -eq 0 -and @($lines | Where-Object { $_.EndsWith(': would set') }).Count -eq @($case.Writes).Count) "$($r.Changes -join '|') $($r.Output)"
    }
    # A repository without a policy never gets the sign-off of an open one.
    foreach ($name in 'cpNoAnswer', 'cpNoFile') {
        $r = Invoke-Baseline @('-Repo', $name)
        Check "contribution: $name, without a policy, gets no sign-off" ($r.ExitCode -eq 0 -and -not $r.Output.Contains("${name}: $webLabel") -and (& $webSent $r $name).Count -eq 0 -and -not $r.Output.Contains("'Check sign-off'")) $r.Output
    }

    # The organization's contribution-policy property.
    $schemaPath = { param($org) "orgs/$org/properties/schema/contribution-policy" }
    $propertyLabel = 'custom property contribution-policy (single select: open, curated, maintainers)'
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgEmpty')
    Check 'contribution: -OrganizationPolicy leaves a matching property alone' ($r.ExitCode -eq 0 -and (& $sentTo $r (& $schemaPath 'orgEmpty')).Count -eq 0 -and $r.Output.Contains("organization orgEmpty: ${propertyLabel}: already set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgPropertyMissing')
    $put = & $sentTo $r (& $schemaPath 'orgPropertyMissing')
    Check 'contribution: -OrganizationPolicy creates the property as a single select of the three answers' ($r.ExitCode -eq 0 -and $put.Count -eq 1 -and $put[0].method -eq 'PUT' -and $put[0].body.value_type -eq 'single_select' -and (@($put[0].body.allowed_values) -join ',') -eq 'open,curated,maintainers' -and $put[0].body.required -eq $false -and $r.Output.Contains("organization orgPropertyMissing: ${propertyLabel}: set (create it)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgPropertyDrift')
    Check 'contribution: -OrganizationPolicy rewrites a property whose values differ, and says how' ($r.ExitCode -eq 0 -and (& $sentTo $r (& $schemaPath 'orgPropertyDrift')).Count -eq 1 -and $r.Output.Contains("organization orgPropertyDrift: ${propertyLabel}: set (update it: its values are open, maintainers)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', 'orgPropertyMissing', '-WhatIf')
    Check 'contribution: -OrganizationPolicy -WhatIf writes nothing and says it would create the property' ($r.ExitCode -eq 0 -and $r.Changes.Count -eq 0 -and $r.Output.Contains("organization orgPropertyMissing: ${propertyLabel}: would set (create it)")) "$($r.Changes -join '|') $($r.Output)"
    foreach ($case in @(@{ Owner = 'orgPropertyUnreadable'; Says = "not available (couldn't read it: HTTP 403" }, @{ Owner = 'orgPropertyRefused'; Says = 'not available (HTTP 403' })) {
        $r = Invoke-Baseline @('-OrganizationPolicy', '-Owner', $case.Owner)
        Check "contribution: -OrganizationPolicy fails the run on $($case.Owner), and says why" ($r.ExitCode -eq 1 -and $r.Output.Contains("organization $($case.Owner): ${propertyLabel}: $($case.Says)")) "$($r.ExitCode) $($r.Output)"
    }
  }

  if (Test-Part 'real') {
    # 12. The answers a real -All -Owner NCodeGroup run met on 2026-11-28.
    $r = Invoke-Baseline @('-Repo', 'rrEmptyProperties')
    Check 'real run: an empty property list with no answers file is enforced as maintainers' ($r.Output.Contains('rrEmptyProperties: contribution policy: maintainers, as for every repository without one (it has no .copier-answers.yml and no contribution-policy property)') -and $r.Changes -contains 'BODY PUT repos/NCodeGroup/rrEmptyProperties/interaction-limits') $r.Output
    $r = Invoke-Baseline @('-Repo', 'rrNotJsonProperties')
    Check 'real run: a property answer that is not JSON is still reported as one' ($r.Output.Contains("rrNotJsonProperties: contribution policy: unknown (it has no .copier-answers.yml, and its contribution-policy property couldn't be read: an answer that is not JSON)")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'rrNoRulesets')
    Check 'real run: an empty rulesets list is read as none' ($r.Output.Contains("rrNoRulesets: required check 'Check sign-off': not set (no 'Protect main' ruleset; add the 'Check sign-off' job of .github/workflows/sign-off.yml to the ruleset that protects main)") -and -not $r.Output.Contains("couldn't read the rulesets")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'rrRulesetsNotJson')
    Check 'real run: a rulesets answer that is not JSON is still reported as one' ($r.Output.Contains("rrRulesetsNotJson: required check 'Check sign-off': not available (couldn't read the rulesets: an answer that is not JSON)")) $r.Output

    $forkLine = "Buffers-ghsa-7mw4-65fw-m3xr: left alone (a security advisory's temporary private fork)"
    $r = Invoke-Baseline @('-All')
    $forkCalls = @(Get-Content -LiteralPath $calls | Where-Object { $_ -like '*repos/NCodeGroup/Buffers-ghsa-7mw4-65fw-m3xr/*' })
    Check 'real run: -All leaves a security advisory''s temporary private fork alone, and names it' ($r.ExitCode -eq 0 -and $r.Output.Contains($forkLine) -and $r.Output -notmatch 'Buffers-ghsa-7mw4-65fw-m3xr: FAILED' -and $forkCalls.Count -eq 0) "$($forkCalls -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'Buffers-ghsa-7mw4-65fw-m3xr')
    $forkCalls = @(Get-Content -LiteralPath $calls | Where-Object { $_ -like '*repos/NCodeGroup/Buffers-ghsa-7mw4-65fw-m3xr/*' })
    Check 'real run: -Repo naming an advisory''s fork says the same line and changes nothing' ($r.Output.Contains($forkLine) -and $r.Changes.Count -eq 0 -and $forkCalls.Count -eq 0) "$($r.Changes -join '|') $($forkCalls -join '|') $($r.Output)"
    foreach ($name in 'Lookalike-ghsa-7mw4-65fw-m3xr', 'Orphan-ghsa-7mw4-65fw-m3xr') {
        $r = Invoke-Baseline @('-Repo', $name, '-WhatIf')
        Check "real run: $name, public or without its parent repository, is not taken for an advisory's fork" (-not $r.Output.Contains('left alone (a security advisory') -and $r.Output.Contains("would: $name (main): create 'Protect main'")) $r.Output
    }
    $r = Invoke-Baseline @('-Repo', 'Flaky-ghsa-7mw4-65fw-m3xr')
    $flakyCalls = @(Get-Content -LiteralPath $calls | Where-Object { $_ -like '*repos/NCodeGroup/Flaky-ghsa-7mw4-65fw-m3xr/*' })
    Check 'real run: an advisory''s fork whose parent can''t be read is left alone, with the reason' ($r.Output.Contains("Flaky-ghsa-7mw4-65fw-m3xr: left alone (named like a security advisory's temporary private fork, and its parent Flaky couldn't be read to tell: HTTP 500: Stand-in refused to read it)") -and $r.Output -notmatch 'FAILED' -and $r.Changes.Count -eq 0 -and $flakyCalls.Count -eq 0) "$($r.Changes -join '|') $($flakyCalls -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'rrAnswerEmptyProperties')
    $sent = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/rrAnswerEmptyProperties/properties/values' })
    Check 'real run: an answer over an empty property list is mirrored into the property' ($r.Output.Contains('rrAnswerEmptyProperties: contribution policy: maintainers (from its .copier-answers.yml)') -and $r.Output.Contains('rrAnswerEmptyProperties: contribution-policy property maintainers: set') -and -not $r.Output.Contains('an answer that is not JSON') -and $sent.Count -eq 1 -and $sent[0].method -eq 'PATCH' -and $sent[0].body.properties[0].value -eq 'maintainers') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'rrAnswerEmptyProperties', '-WhatIf')
    Check 'real run: -WhatIf says it would mirror an answer over an empty property list' ($r.Output.Contains('rrAnswerEmptyProperties: contribution-policy property maintainers: would set') -and $r.Bodies.Count -eq 0) $r.Output

    $immutableNotice = 'notice: immutable releases are on, and these workflows run on a release event or upload release assets, which an immutable release refuses once it is published: '
    $r = Invoke-Baseline @('-Repo', 'rrDraftUpload')
    Check 'real run: brand''s publish.yml, which attaches files to a draft before publishing it, gets immutable releases' ($r.Changes -contains 'api -X PUT repos/NCodeGroup/rrDraftUpload/immutable-releases' -and $r.Output.Contains('rrDraftUpload: immutable releases: set')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'rrDraftUploadImmutable')
    Check 'real run: brand''s publish.yml gets no notice where immutable releases are on' ($r.Output.Contains('rrDraftUploadImmutable: immutable releases: already set') -and -not $r.Output.Contains('rrDraftUploadImmutable: notice: immutable releases')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'rrDraftUploadCrlf')
    Check 'real run: brand''s publish.yml with CRLF line endings gets no notice either' ($r.Output.Contains('rrDraftUploadCrlf: immutable releases: already set') -and -not $r.Output.Contains('rrDraftUploadCrlf: notice: immutable releases')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'rrDraftOnPublished')
    Check 'real run: a release: published trigger still gets the notice, even in the draft order' ($r.Output.Contains("rrDraftOnPublished: $immutableNotice.github/workflows/publish.yml")) $r.Output
  }

  if (Test-Part 'private') {
    # 13. A private repository on GitHub Free (#618).
    $rulesetsLine = "branch and tag rulesets ('Protect main', 'Protect release tags'): not available (HTTP 403: Upgrade to GitHub Pro or make this repository public to enable this feature.; GitHub Free offers no rulesets on a private repository"
    $hookFix = "notice: main can't be protected on GitHub's side"
    $autoMergeLine = "allow auto-merge: not available and off (HTTP 403: Upgrade to GitHub Pro or make this repository public to enable this feature.; GitHub offers auto-merge on a private repository only on a paid plan, so the baseline writes nothing"
    $gateLine = 'merge gate: unenforceable (no ruleset can require any part of it here, so a person merges every pull request'
    $r = Invoke-Baseline @('-Repo', 'pfFree')
    Check 'private free: the rulesets are reported as not available, with the protect: hook fix, and the run goes on' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('FAILED') -and $r.Output.Contains("pfFree: $rulesetsLine") -and $r.Output.Contains("pfFree: $hookFix") -and $r.Output.Contains('- protect: hook') -and -not @($r.Changes | Where-Object { $_ -like '*rulesets*' }).Count) "$($r.Changes -join '|') $($r.Output)"
    $deleteBodies = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/pfFree' -and $_.body.delete_branch_on_merge -eq $true })
    Check 'private free: delete branch on merge is turned on as a setting of its own' ($r.Changes -contains 'BODY PATCH repos/NCodeGroup/pfFree' -and $deleteBodies.Count -eq 1 -and $r.Output.Contains('pfFree: delete branch on merge: set')) "$($r.Changes -join '|') $($r.Output)"
    $missing = @('read-only workflow token, and Actions not approving pull requests: set', "secret scanning: not available (the repository isn't public", "secret scanning push protection: not available (the repository isn't public", 'Dependabot alerts: set', 'Dependabot security updates: set', 'contribution policy: maintainers', 'CodeQL and Scorecard: off in a private repository' | Where-Object { -not $r.Output.Contains("pfFree: $_") })
    Check 'private free: every other setting is applied and reported' ($missing.Count -eq 0) "missing: $($missing -join ' | ') $($r.Output)"
    Check 'private free: auto-merge is reported as not available and off, with no PATCH for it' ($r.Output.Contains("pfFree: $autoMergeLine") -and -not $r.Output.Contains('pfFree: allow auto-merge: set') -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    Check 'private free: the merge gate is reported as unenforceable, so a person merges every pull request' ($r.Output.Contains("pfFree: $gateLine")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeAutoOn')
    Check 'private free: auto-merge that is on is reported as not available and on, with no PATCH for it' ($r.Output.Contains('pfFreeAutoOn: allow auto-merge: not available and on (') -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'pfFree', '-WhatIf')
    Check 'private free: -WhatIf changes nothing and says it would turn on delete branch on merge' ($r.Changes.Count -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("pfFree: $rulesetsLine") -and $r.Output.Contains('pfFree: delete branch on merge: would set')) "$($r.Changes -join '|') $($r.Output)"
    Check 'private free: -WhatIf reports auto-merge as not available and off and the merge gate as unenforceable' ($r.Output.Contains("pfFree: $autoMergeLine") -and $r.Output.Contains("pfFree: $gateLine") -and -not $r.Output.Contains('pfFree: allow auto-merge: would set')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeHook')
    Check 'private free: AGENTS.md saying protect: hook in its Landing section is read as the hook protecting the branch' ($r.Output.Contains("pfFreeHook: main protected by the pre-push hook: AGENTS.md's Landing section says protect: hook") -and -not $r.Output.Contains("pfFreeHook: $hookFix")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeHook', '-Merge', 'auto', '-WhatIf')
    Check 'private free: -Merge auto gets a notice that names -Merge auto, not AGENTS.md' ($r.ExitCode -eq 0 -and $r.Output.Contains("pfFreeHook: notice: -Merge auto asks for merge: auto, which this repository can't hold") -and -not $r.Output.Contains("pfFreeHook: notice: AGENTS.md's Landing section says merge: auto")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeNone')
    Check 'private free: a protect: hook outside the Landing section doesn''t count' ($r.Output.Contains("pfFreeNone: $hookFix")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeHookCrlf')
    Check 'private free: AGENTS.md with CRLF line endings is read as the hook protecting the branch' ($r.Output.Contains("pfFreeHookCrlf: main protected by the pre-push hook: AGENTS.md's Landing section says protect: hook") -and -not $r.Output.Contains("pfFreeHookCrlf: $hookFix")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeAgentsRefused')
    Check 'private free: an AGENTS.md read that is refused prints the notice with the reason and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("pfFreeAgentsRefused: $hookFix") -and $r.Output.Contains("couldn't read AGENTS.md: HTTP 403")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeAgentsNoText')
    Check 'private free: an AGENTS.md answer without text prints the notice with the reason and the run goes on' ($r.ExitCode -eq 0 -and $r.Output.Contains("pfFreeAgentsNoText: $hookFix") -and $r.Output.Contains("couldn't read AGENTS.md: the contents API sent no base64 UTF-8 text")) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfTransient')
    Check 'private free: a failed first read of the rulesets that the second read answers is no failure and no refusal' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('FAILED') -and -not $r.Output.Contains('branch and tag rulesets') -and $r.Output.Contains('pfTransient: Dependabot alerts: set')) $r.Output
    $inProcess = & pwsh -NoProfile -Command "& '$script' -Repo pfFree; exit `$LASTEXITCODE" 2>&1 | Out-String
    Check 'private free: the script leaves $LASTEXITCODE at 0 for a caller that runs it in process' ($LASTEXITCODE -eq 0) "$LASTEXITCODE $inProcess"
    $r = Invoke-Baseline @('-Repo', 'pfFreeDeleteOn')
    Check 'private free: delete branch on merge already on is left alone' ($r.Output.Contains('pfFreeDeleteOn: delete branch on merge: already set') -and -not @($r.Bodies | Where-Object { $_.body.delete_branch_on_merge }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'suggestsUpdate')
    Check 'update branch: a repository that suggests updating pull request branches gets it turned off' ($r.Output.Contains('suggestsUpdate: no suggested pull request branch updates: set') -and @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/suggestsUpdate' -and $_.body.allow_update_branch -eq $false }).Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'suggestsUpdate', '-WhatIf')
    Check 'update branch: -WhatIf reports it as would set and writes nothing' ($r.Output.Contains('suggestsUpdate: no suggested pull request branch updates: would set') -and -not @($r.Bodies | Where-Object { $null -ne $_.body.allow_update_branch }).Count) $r.Output
    $r = Invoke-Baseline @('-Repo', 'updateBranchUnread')
    Check 'update branch: an answer that leaves it out is reported and not written' ($r.Output.Contains("updateBranchUnread: no suggested pull request branch updates: not available (couldn't read it: the repository's answer doesn't include it)") -and -not @($r.Bodies | Where-Object { $null -ne $_.body.allow_update_branch }).Count) $r.Output
    $r = Invoke-Baseline @('-Repo', 'pfFreeDeleteOn')
    Check 'update branch: one that already suggests none is left alone' ($r.Output.Contains('pfFreeDeleteOn: no suggested pull request branch updates: already set') -and -not @($r.Bodies | Where-Object { $null -ne $_.body.allow_update_branch }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'pfForbidden')
    Check 'private free: pfForbidden, a 403 that asks for no upgrade, still fails the repository' ($r.ExitCode -eq 1 -and $r.Output.Contains('pfForbidden: FAILED: gh api repos/NCodeGroup/pfForbidden/rulesets failed') -and -not $r.Output.Contains('pfForbidden: branch and tag rulesets')) $r.Output
  }

  if (Test-Part 'gate') {
    # 14. The merge gate (ADR-0064): the baseline runs template/.template/Test-MergeGate.ps1 as a child process, which
    # finds this stand-in's gh on the same PATH.
    # The last body sent to a ruleset other than "Protect release tags": a create sends the whole ruleset, an update its rules.
    function Get-ProtectBody($Run) { ($Run.Bodies | Where-Object { $_.path -like '*/rulesets*' -and $_.body.name -ne 'Protect release tags' } | Select-Object -Last 1).body }
    $queueLabel = 'add a merge queue that merges with a merge commit (merge: auto)'
    $r = Invoke-Baseline @('-Repo', 'mgComplete')
    $on = @($r.Bodies | Where-Object { $_.path -eq 'repos/NCodeGroup/mgComplete' -and $_.body.allow_auto_merge -eq $true })
    Check 'merge gate: a complete repository under merge: auto prints the complete gate and turns on allow auto-merge' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgComplete: merge gate: complete') -and $r.Output.Contains('mgComplete: allow auto-merge: set') -and $r.Changes -contains 'BODY PATCH repos/NCodeGroup/mgComplete' -and $on.Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgNoQueue')
    $queue = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')
    Check 'merge gate: a ruleset without a merge queue gets one that merges with a merge commit' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.grouping_strategy -eq 'ALLGREEN' -and $r.Output.Contains("mgNoQueue: 'Protect main': $queueLabel`: set")) "$($r.Changes -join '|') $($r.Output)"
    Check 'merge gate: the gate then reports the queue missing, as the stand-in keeps no change, and allow auto-merge stays off' ($r.Output.Contains('mgNoQueue: merge gate: merge queue: missing') -and $r.Output.Contains('mgNoQueue: allow auto-merge: left off') -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgNoQueue', '-WhatIf')
    Check 'merge gate: -WhatIf sends no body and says it would add the merge queue' ($r.Bodies.Count -eq 0 -and $r.Output.Contains("$queueLabel`: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgNew')
    Check 'merge gate: a created Protect main has the merge queue' (@($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -eq 1 -and @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')[0].parameters.merge_method -eq 'MERGE') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPerson', '-RequireChecks', 'build-and-test')
    Check 'merge gate: merge: person prints no gate line, rewrites its ruleset without a merge queue and allows auto-merge' ($r.Output -notmatch 'merge gate:' -and (Get-ProtectBody $r) -and @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -eq 0 -and $r.Output.Contains('mgPerson: allow auto-merge: set')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPersonQueue', '-RequireChecks', 'build-and-test')
    Check 'merge gate: a rewrite under merge: person keeps a merge queue it finds' ((Get-ProtectBody $r) -and @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -eq 1) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgQuoted', '-RequireChecks', 'build-and-test')
    Check 'merge gate: merge: auto" is neither person nor auto, so the baseline adds no merge queue and runs no gate' ($r.Output.Contains("mgQuoted: notice: AGENTS.md's Landing section gives merge a value that is neither person nor auto") -and $r.Output -notmatch 'mgQuoted: merge gate:') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgFree')
    Check 'merge gate: a repository whose plan gives it no ruleset has an unenforceable gate, auto-merge not available and a notice to set merge: person' ($r.Output.Contains('mgFree: merge gate: unenforceable (') -and $r.Output.Contains('mgFree: allow auto-merge: not available and off (') -and $r.Output.Contains("mgFree: notice: AGENTS.md's Landing section says merge: auto, which this repository can't hold") -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgAgentsFail')
    Check 'merge gate: an AGENTS.md that can''t be read leaves allow auto-merge as it is' ($r.Output.Contains("mgAgentsFail: allow auto-merge: left as it is (couldn't read AGENTS.md") -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwner')
    $ownerPut = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/mgOwner/rulesets/101' } | Select-Object -Last 1)
    $queue = @($ownerPut.body.rules | Where-Object type -eq 'merge_queue')
    Check 'merge gate: a ruleset of the owner''s without a merge queue gets one that merges one pull request at a time with a merge commit, and no Protect main' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $r.Output.Contains("mgOwner: 'Main rules': $queueLabel`: set") -and -not @($r.Bodies | Where-Object { $_.body.name -eq 'Protect main' }).Count -and $r.Output -notmatch "mgOwner: notice: .*'Main rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgIncompleteOn')
    Check 'merge gate: allow auto-merge already on is left on, with a notice, while the gate is incomplete' ($r.Output.Contains('mgIncompleteOn: notice: allow auto-merge is on, though the merge gate is not complete') -and -not @($r.Bodies | Where-Object { $_.body.PSObject.Properties['allow_auto_merge'] }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgEmptyKey')
    Check 'merge gate: an empty approver-private-key followed by another input sets up no approver' (-not $r.Output.Contains('mgEmptyKey: NCode Review approves as the NCode Review Approver') -and $r.Output.Contains('mgEmptyKey: code-review.yml passes approve: true, but one person has write access') -and $r.Output.Contains("mgEmptyKey: merge gate: the review bot's approver: missing (code-review.yml doesn't pass approve: true and approver-private-key)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgApproveNextLine')
    Check 'merge gate: approve: with true on the next line passes no approve: true' (-not $r.Output.Contains('mgApproveNextLine: NCode Review approves as the NCode Review Approver') -and -not $r.Output.Contains('mgApproveNextLine: code-review.yml passes approve: true') -and $r.Output.Contains("mgApproveNextLine: merge gate: the review bot's approver: missing (")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPerson', '-Merge', 'auto')
    Check 'merge gate: -Merge auto on a merge: person repository adds the merge queue and checks the gate as merge: auto' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgPerson: merge: auto, as -Merge auto says, though AGENTS.md''s Landing section says merge: person') -and $r.Output.Contains("mgPerson: 'Protect main': $queueLabel`: set") -and $r.Output.Contains('mgPerson: merge gate: merge queue: missing')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPerson', '-Merge', 'auto', '-WhatIf')
    Check 'merge gate: -Merge auto -WhatIf sends no body and shows the missing merge queue before the switch' ($r.Bodies.Count -eq 0 -and $r.Output.Contains("mgPerson: 'Protect main': $queueLabel`: would set") -and $r.Output.Contains('mgPerson: merge gate: incomplete (1 missing: merge queue')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-All', '-Merge', 'auto')
    Check 'merge gate: -Merge without -Repo stops the run' ($r.ExitCode -ne 0 -and $r.Output.Contains('-Merge auto needs -Repo')) $r.Output
    # The template's ADR-0904: the queue for a public repository, and the up-to-date requirement beside it.
    $r = Invoke-Baseline @('-Repo', 'mgPersonReader')
    $queue = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: a public merge: person repository whose gate counts the queue gets one that merges one pull request at a time, and drops the up-to-date requirement' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $false) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPerson')
    Check 'merge queue: a public merge: person repository whose gate doesn''t count the queue gets none, and the run says why' ($r.ExitCode -eq 0 -and -not (Get-ProtectBody $r) -and $r.Output.Contains("mgPerson: merge queue: not added (its .template/Test-MergeGate.ps1 doesn't count a merge queue")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgAutoReader')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: beside a queue its gate counts, a merge: auto repository drops the up-to-date requirement' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $false -and $r.Output.Contains('stop requiring an up-to-date branch, which its merge queue tests in its place: set')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgGroupQueue')
    $queue = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')
    Check 'merge queue: a queue that squashes groups is set to merge one pull request at a time with a merge commit' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.max_entries_to_merge -eq 1) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgLoose')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: with no queue, the up-to-date requirement comes back' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true -and $r.Output.Contains('require an up-to-date branch, since it has no merge queue: set')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgLooseQueue')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: beside a queue its gate doesn''t count, the up-to-date requirement comes back, as a rewrite of the ruleset sets it' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true -and $r.Output.Contains("require an up-to-date branch, since its .template/Test-MergeGate.ps1 doesn't count its merge queue: set")) "$($r.Changes -join '|') $($r.Output)"

    $r = Invoke-Baseline @('-Repo', 'mgPersonReader', '-RequireChecks', 'build-and-test')
    $queue = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: a rewrite of a public merge: person repository''s ruleset whose gate counts the queue adds one and drops the up-to-date requirement' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $false) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNoGroup', '-Merge', 'auto')
    Check 'merge queue: a required check that reports in no merge queue keeps a merge: auto repository from getting one, and the run names it' ($r.ExitCode -eq 0 -and (Get-ProtectBody $r) -and -not @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -and $r.Output.Contains('mfNoGroup: merge queue: not added (these required checks report in no merge queue, since no GitHub Actions workflow on main that defines or names them has merge_group in its on: key: Reference tests (ubuntu-latest)')) "$($r.Changes -join '|') $($r.Output)"
    # A workflow that defines a check's job decides alone whether it reports in the queue; a check no workflow defines
    # counts where a workflow names it whole, so build never matches build-and-test.
    $r = Invoke-Baseline @('-Repo', 'mgShortNames')
    Check 'merge queue: a required check whose job a workflow without merge_group defines keeps the queue out, though its name is part of another in a workflow that runs on merge_group' ($r.ExitCode -eq 0 -and -not @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -and $r.Output.Contains('mgShortNames: merge queue: not added (these required checks report in no merge queue') -and $r.Output.Contains('in its on: key: build, test')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgNamedCheck')
    $partial = Invoke-Baseline @('-Repo', 'mgPartNamed')
    Check 'merge queue: a required check no workflow defines counts for the queue only where a workflow that runs on merge_group names it whole' ($r.ExitCode -eq 0 -and @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue').Count -eq 1 -and $partial.ExitCode -eq 0 -and -not @($(Get-ProtectBody $partial).rules | Where-Object type -eq 'merge_queue').Count -and $partial.Output.Contains('in its on: key: shared / lint')) "$($r.Changes -join '|') $($r.Output) $($partial.Output)"
    # The template's ADR-0921: a ruleset of the owner's gets the queue and the up-to-date requirement Protect main gets,
    # its queue merging as that ruleset lets a pull request merge.
    $ownerPut = { param($run, $name) ($run.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq "repos/NCodeGroup/$name/rulesets/101" } | Select-Object -Last 1).body }
    $r = Invoke-Baseline @('-Repo', 'mgOwnerPerson')
    Check 'merge queue: a public merge: person repository whose own ruleset has no merge queue and whose gate doesn''t count one gets none, and the run says why' ($r.ExitCode -eq 0 -and $r.Output.Contains("mgOwnerPerson: merge queue: not added (its .template/Test-MergeGate.ps1 doesn't count a merge queue") -and -not (& $ownerPut $r 'mgOwnerPerson') -and $r.Output -notmatch "mgOwnerPerson: notice: .*'Main rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerSquash')
    $body = & $ownerPut $r 'mgOwnerSquash'
    $queue = @($body.rules | Where-Object type -eq 'merge_queue')
    $status = @($body.rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: a queue of the owner''s that squashes groups, in a ruleset that allows a merge commit, is set to merge one pull request at a time with one, and keeps the up-to-date requirement its gate needs' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true -and $r.Output.Contains("mgOwnerSquash: 'Main rules': have its merge queue merge one pull request at a time, with a merge commit: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerStrict')
    $status = @((& $ownerPut $r 'mgOwnerStrict').rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: beside a queue its gate counts, a ruleset of the owner''s stops requiring an up-to-date branch' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $false -and $r.Output.Contains("mgOwnerStrict: 'Main rules': stop requiring an up-to-date branch, which its merge queue tests in its place: set") -and $r.Output -notmatch "mgOwnerStrict: notice: .*'Main rules'") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerSquashOnly')
    $body = & $ownerPut $r 'mgOwnerSquashOnly'
    $queue = @($body.rules | Where-Object type -eq 'merge_queue')
    $status = @($body.rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: in a ruleset of the owner''s that allows no merge commit, the queue keeps squashing, merges one pull request at a time, and the up-to-date requirement goes' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'SQUASH' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $false -and $r.Output.Contains("mgOwnerSquashOnly: 'Main rules': have its merge queue merge one pull request at a time, by squashing, and stop requiring an up-to-date branch, which its merge queue tests in its place: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerSquashOnly', '-WhatIf')
    Check 'merge queue: -WhatIf sends no body for a ruleset of the owner''s and says it would set its queue' ($r.Bodies.Count -eq 0 -and $r.Output.Contains("mgOwnerSquashOnly: 'Main rules': have its merge queue merge one pull request at a time, by squashing, and stop requiring an up-to-date branch, which its merge queue tests in its place: would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLoose')
    Check 'merge queue: a ruleset of the owner''s whose up-to-date requirement is already off beside a queue its gate counts is left as it is' ($r.ExitCode -eq 0 -and -not (& $ownerPut $r 'mgOwnerLoose') -and -not @($r.Changes | Where-Object { $_ -like '*mgOwnerLoose/rulesets/101*' }).Count -and -not $r.Output.Contains("mgOwnerLoose: 'Main rules':")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerNoGroup')
    Check 'merge queue: a ruleset of the owner''s that gets no queue, since a required check reports in no merge queue, keeps the up-to-date requirement even where its gate counts one' ($r.ExitCode -eq 0 -and -not (& $ownerPut $r 'mgOwnerNoGroup') -and -not @($r.Changes | Where-Object { $_ -like '*mgOwnerNoGroup/rulesets/101*' }).Count -and -not $r.Output.Contains("mgOwnerNoGroup: 'Main rules':") -and $r.Output.Contains('mgOwnerNoGroup: merge queue: not added (these required checks report in no merge queue') -and $r.Output.Contains('in its on: key: Reference tests')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerRebaseOnly')
    $queue = @((& $ownerPut $r 'mgOwnerRebaseOnly').rules | Where-Object type -eq 'merge_queue')
    Check 'merge queue: in a ruleset of the owner''s that allows only rebasing, the queue merges one pull request at a time by rebasing' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'REBASE' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $r.Output.Contains("mgOwnerRebaseOnly: 'Main rules': have its merge queue merge one pull request at a time, by rebasing, and stop requiring an up-to-date branch, which its merge queue tests in its place: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerAllMethods')
    $queue = @((& $ownerPut $r 'mgOwnerAllMethods').rules | Where-Object type -eq 'merge_queue')
    Check 'merge queue: in a ruleset of the owner''s that names every merge method, the queue merges one pull request at a time with a merge commit' ($r.ExitCode -eq 0 -and $queue.Count -eq 1 -and $queue[0].parameters.merge_method -eq 'MERGE' -and $queue[0].parameters.max_entries_to_merge -eq 1 -and $r.Output.Contains("mgOwnerAllMethods: 'Main rules': have its merge queue merge one pull request at a time, with a merge commit, and stop requiring an up-to-date branch, which its merge queue tests in its place: set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLooseNoQueue')
    $status = @((& $ownerPut $r 'mgOwnerLooseNoQueue').rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: a ruleset of the owner''s with no queue its gate counts gets the up-to-date requirement, also where its owner left it off' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true -and $r.Output.Contains("mgOwnerLooseNoQueue: 'Main rules': require an up-to-date branch, since it has no merge queue: set")) "$($r.Changes -join '|') $($r.Output)"
    # The template's ADR-0980: the baseline adds the required checks a ruleset of the owner's lacks, and only adds.
    $contexts = { param($body) (@(@($body.rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks | Where-Object { $_ } | ForEach-Object { "$($_.context)=$($_.integration_id)" }) -join ',') }
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLacks')
    $body = & $ownerPut $r 'mgOwnerLacks'
    Check 'owner checks: a ruleset of the owner''s gets the required checks it lacks after its own, each kept with its app' ($r.ExitCode -eq 0 -and (& $contexts $body) -ceq 'build-and-test=15368,Legacy check=15368,Vendor check=4242,Markdown checks=15368,Dependency review=15368' -and $r.Output.Contains("mgOwnerLacks: 'Main rules': require Markdown checks, Dependency review: set") -and (@($body.PSObject.Properties.Name) -join ',') -ceq 'rules' -and (@($body.rules.type) -join ',') -ceq 'deletion,non_fast_forward,pull_request,required_status_checks,code_scanning') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLacks', '-WhatIf')
    Check 'owner checks: -WhatIf names the checks it would add and sends nothing' ($r.Bodies.Count -eq 0 -and $r.Output.Contains("mgOwnerLacks: 'Main rules': require Markdown checks, Dependency review: would set")) "$($r.Changes -join '|') $($r.Output)"
    $byHand = { param($name, $checks) "to complete the merge gate, add $checks to the required checks of the ruleset 'Main rules', each from GitHub Actions, at https://github.com/NCodeGroup/$name/settings/rules/101" }
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLacksRefused')
    $last = @($r.Output -split '\r?\n' | Where-Object { $_ -match ': merge gate: ' })[-1]
    Check 'owner checks: a refused write names the ruleset and the change, in a notice and in the merge gate''s incomplete line' ($r.ExitCode -eq 0 -and $r.Output.Contains("mgOwnerLacksRefused: 'Main rules': require Markdown checks, Dependency review: not available (HTTP 403") -and $r.Output.Contains("mgOwnerLacksRefused: notice: $(& $byHand 'mgOwnerLacksRefused' 'Markdown checks, Dependency review')") -and $last -match ': merge gate: incomplete' -and $last.EndsWith((& $byHand 'mgOwnerLacksRefused' 'Markdown checks, Dependency review'))) "$last | $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLacksBare')
    $last = @($r.Output -split '\r?\n' | Where-Object { $_ -match ': merge gate: ' })[-1]
    Check 'owner checks: a required checks rule without parameters gets no check, and the run names the change' ($r.ExitCode -eq 0 -and (& $contexts (& $ownerPut $r 'mgOwnerLacksBare')) -notmatch 'build-and-test' -and $r.Output.Contains('not set (its required checks rule came without parameters; to complete the merge gate, add build-and-test, Markdown checks, Dependency review') -and $last.EndsWith((& $byHand 'mgOwnerLacksBare' 'build-and-test, Markdown checks, Dependency review'))) "$last | $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerNoChecks')
    $body = & $ownerPut $r 'mgOwnerNoChecks'
    $status = @($body.rules | Where-Object type -eq 'required_status_checks')
    Check 'owner checks: a ruleset of the owner''s with no required checks gets the rule, on an up-to-date branch' ($r.ExitCode -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true -and (& $contexts $body) -ceq 'build-and-test=15368,Markdown checks=15368,Dependency review=15368') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerTwo')
    Check 'owner checks: a check another active ruleset on the default branch requires isn''t added again' ($r.ExitCode -eq 0 -and -not (& $contexts (& $ownerPut $r 'mgOwnerTwo')) -and $r.Output -notmatch ": 'Main rules': .*require build-and-test") "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgOwnerLacksPin')
    Check 'owner checks: a check whose workflow isn''t on the default branch yet is named and not added' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgOwnerLacksPin: required checks not added yet, since no workflow on main that runs on pull_request defines their job: Code review pin') -and (& $contexts (& $ownerPut $r 'mgOwnerLacksPin')) -notmatch 'Code review pin') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPrivateReader')
    $privateBody = Get-ProtectBody $r
    Check 'merge queue: a private repository whose gate counts the queue gets none and keeps the up-to-date requirement' ($r.ExitCode -eq 0 -and -not @($privateBody.rules | Where-Object type -eq 'merge_queue').Count -and -not @($privateBody.rules | Where-Object { $_.type -eq 'required_status_checks' -and $_.parameters.strict_required_status_checks_policy -ne $true }).Count -and -not $r.Output.Contains('mgPrivateReader: merge queue: not added')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgPrivateReader', '-RequireChecks', 'build-and-test')
    $queue = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'merge_queue')
    $status = @($(Get-ProtectBody $r).rules | Where-Object type -eq 'required_status_checks')
    Check 'merge queue: a rewrite of a private repository''s ruleset whose gate counts the queue adds none and keeps the up-to-date requirement' ($r.ExitCode -eq 0 -and (Get-ProtectBody $r) -and $queue.Count -eq 0 -and $status.Count -eq 1 -and $status[0].parameters.strict_required_status_checks_policy -eq $true) "$($r.Changes -join '|') $($r.Output)"
    $dispatch = 'actions/workflows/merge-gate.yml/dispatches'
    $r = Invoke-Baseline @('-Repo', 'mgCompleteIssue')
    $started = @($r.Bodies | Where-Object { $_.path -eq "repos/NCodeGroup/mgCompleteIssue/$dispatch" -and $_.body.ref -eq 'main' })
    Check 'merge gate: a complete gate with an open merge-gate issue starts merge-gate.yml on the default branch' ($r.ExitCode -eq 0 -and $started.Count -eq 1 -and $r.Output.Contains('mgCompleteIssue: merge-gate.yml: started, to close #12')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgCompleteIssue', '-WhatIf')
    Check 'merge gate: -WhatIf says it would start merge-gate.yml and sends nothing' ($r.Bodies.Count -eq 0 -and $r.Output.Contains('mgCompleteIssue: merge-gate.yml: would start, to close #12')) "$($r.Changes -join '|') $($r.Output)"
    $r1 = Invoke-Baseline @('-Repo', 'mgComplete')
    $r2 = Invoke-Baseline @('-Repo', 'mgNoQueueIssue')
    Check 'merge gate: no open issue, or a gate still incomplete, starts nothing' (-not @($r1.Bodies | Where-Object { $_.path -like "*/$dispatch" }).Count -and -not @($r2.Bodies | Where-Object { $_.path -like "*/$dispatch" }).Count) "$($r1.Changes -join '|') $($r1.Output) $($r2.Changes -join '|') $($r2.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgIssueReadFail')
    Check 'merge gate: an issue list it can''t read is a notice and starts nothing' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgIssueReadFail: notice: couldn''t read the open merge-gate issues (HTTP 500') -and -not @($r.Bodies | Where-Object { $_.path -like "*/$dispatch" }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgDispatchRefused')
    Check 'merge gate: a refused start is a notice with the command to run' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgDispatchRefused: notice: merge-gate.yml: couldn''t start it to close #12 (HTTP 404') -and $r.Output.Contains('gh workflow run merge-gate.yml --repo NCodeGroup/mgDispatchRefused')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgIssueNotJson')
    Check 'merge gate: an issue list that is not JSON is a notice and starts nothing' ($r.ExitCode -eq 0 -and $r.Output.Contains('mgIssueNotJson: notice: couldn''t read the open merge-gate issues (an answer that is not JSON)') -and -not @($r.Bodies | Where-Object { $_.path -like "*/$dispatch" }).Count) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mgIssueAndPull')
    Check 'merge gate: a pull request in the merge-gate list is not an issue to close' ($r.ExitCode -eq 0 -and @($r.Bodies | Where-Object { $_.path -eq "repos/NCodeGroup/mgIssueAndPull/$dispatch" }).Count -eq 1 -and $r.Output.Contains('mgIssueAndPull: merge-gate.yml: started, to close #12 now') -and -not $r.Output.Contains('#13')) "$($r.Changes -join '|') $($r.Output)"
  }

  if (Test-Part 'manifest') {
    # 15. The repository's manifest (the template's ADR-0068).
    $r = Invoke-Baseline @('-Repo', 'NCodeGroup/fresh', '-WhatIf')
    Check 'manifest: -Repo owner/name reads the repository of that owner' ($r.ExitCode -eq 0 -and $r.Output.Contains('fresh') -and -not $r.Output.Contains('NCodeGroup/NCodeGroup')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'Other/fresh', '-Owner', 'NCodeGroup')
    Check 'manifest: -Repo owner/name with another -Owner stops the run' ($r.ExitCode -ne 0 -and $r.Output.Contains('names the owner Other, but -Owner says NCodeGroup')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', "$([char]0x212A)elvin/fresh")
    Check 'manifest: -Repo owner/name with a letter outside ASCII stops the run' ($r.ExitCode -ne 0 -and $r.Output.Contains('is not <owner>/<name>') -and -not @($r.Changes).Count) "$($r.ExitCode) $($r.Output)"

    # Get-WorkflowEvents and Test-JobDefined are read from the script with the AST, as in section 8.
    $scriptAst = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-WorkflowEvents', 'ConvertTo-NamePattern', 'Expand-JobName', 'Test-JobDefined', 'Test-CheckMentioned', 'Test-PullRequestPathFilter', 'Get-RequiredContexts') {
        $fn = $scriptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
    }
    $dependencyReview = Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/dependency-review.yml') -Raw
    $jobCases = [ordered]@{
        'defines build-and-test by the job id' = @("on:`n  pull_request:`njobs:`n  build-and-test:`n    runs-on: x`n", 'build-and-test', $true)
        'defines Markdown checks by the job name' = @("on:`n  pull_request:`njobs:`n  markdown:`n    name: Markdown checks`n    runs-on: x`n", 'Markdown checks', $true)
        'defines build-and-test by the job id with CRLF line endings' = @("on:`r`n  pull_request:`r`njobs:`r`n  build-and-test:`r`n    runs-on: x`r`n", 'build-and-test', $true)
        'defines Markdown checks by the job name with CRLF line endings' = @("on:`r`n  pull_request:`r`njobs:`r`n  markdown:`r`n    name: Markdown checks`r`n    runs-on: x`r`n", 'Markdown checks', $true)
        'defines Dependency review in the template workflow' = @($dependencyReview, 'Dependency review', $true)
        'defines Code review pin in the template workflow' = @((Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/code-review-pin.yml') -Raw), 'Code review pin', $true)
        "doesn't define Markdown checks for a step's name" = @("on:`n  pull_request:`njobs:`n  markdown:`n    runs-on: x`n    steps:`n      - run: x`n        name: Markdown checks`n", 'Markdown checks', $false)
        "doesn't define compile by the id of a named job" = @("on:`n  pull_request:`njobs:`n  compile:`n    name: Compile`n    runs-on: x`n", 'compile', $false)
        "doesn't define lint by the id of a matrix job" = @("on:`n  pull_request:`njobs:`n  lint:`n    strategy:`n      matrix:`n        os: [a, b]`n    runs-on: x`n", 'lint', $false)
        'defines each name of a matrix job named with an expression (first)' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle (ubuntu-latest)', $true)
        'defines each name of a matrix job named with an expression (second)' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle (windows-latest)', $true)
        'defines each combination of a matrix job with two lists, one a block list' = @("on:`n  pull_request:`njobs:`n  j:`n    name: T `${{ matrix.os }} / node `${{ matrix.node }}`n    strategy:`n      matrix:`n        os: [a, b]`n        node:`n          - 20`n          - 22`n    runs-on: x`n", 'T b / node 22', $true)
        "doesn't define a value the matrix of a name built with an expression lacks" = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle (macos-latest)', $false)
        "doesn't define another job's name for a name built with an expression" = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Lint (ubuntu-latest)', $false)
        'defines a name built with an expression by any text when its matrix is no plain list' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: `${{ fromJson(needs.x.outputs.os) }}`n    runs-on: x`n", 'Oracle (macos-latest)', $true)
        'defines a name built with an expression by any text when its matrix has include:' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        include:`n          - os: macos-latest`n    runs-on: x`n", 'Oracle (macos-latest)', $true)
        "doesn't define a name built with an expression in an on: push workflow" = @("on: push`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle (ubuntu-latest)', $false)
        'defines a name built with an expression by any text when its matrix has exclude:' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest]`n        exclude:`n          - os: ubuntu-latest`n    runs-on: x`n", 'Oracle (macos-latest)', $true)
        'defines a name that mixes another expression with a matrix key by any text' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle `${{ github.event_name }} (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle push (macos-latest)', $true)
        "doesn't define a name that mixes another expression with a matrix key for a check with other literal text" = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle `${{ github.event_name }} (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Lint push (ubuntu-latest)', $false)
        'defines a name whose key the matrix lacks by any text' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.arch }})`n    strategy:`n      matrix:`n        os: [ubuntu-latest, windows-latest]`n    runs-on: x`n", 'Oracle (arm64)', $true)
        'defines a name built from a quoted list value by its exact names' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: ['ubuntu-latest', 'windows-latest']`n    runs-on: x`n", 'Oracle (windows-latest)', $true)
        "doesn't define a name built from a quoted list value for a value it lacks" = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: ['ubuntu-latest', 'windows-latest']`n    runs-on: x`n", 'Oracle (macos-latest)', $false)
        'defines a name whose list value holds an expression by any text' = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: [`${{ vars.os }}]`n    runs-on: x`n", 'Oracle (macos-latest)', $true)
        "doesn't define a name built with an expression by any text for a check with other literal text" = @("on:`n  pull_request:`njobs:`n  j:`n    name: Oracle (`${{ matrix.os }})`n    strategy:`n      matrix:`n        os: `${{ fromJson(needs.x.outputs.os) }}`n    runs-on: x`n", 'Lint (ubuntu-latest)', $false)
        "doesn't define build-and-test in an on: push workflow" = @("on: push`njobs:`n  build-and-test:`n    runs-on: x`n", 'build-and-test', $false)
        "doesn't define anything in a text with no jobs:" = @("on:`n  pull_request:`n", 'build-and-test', $false)
    }
    foreach ($case in $jobCases.Keys) {
        $got = Test-JobDefined $jobCases[$case][0] $jobCases[$case][1]
        Check "manifest: Test-JobDefined $case" ($got -eq $jobCases[$case][2]) "$got"
    }

    # Required checks from the manifest. $contexts lists the contexts of the "Protect main" body's required checks rule.
    $contexts = { param($body) @(@($body.rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks | ForEach-Object { $_.context }) }
    $r = Invoke-Baseline @('-Repo', 'mfNew')
    $rule = @($r.Body.rules | Where-Object type -eq 'required_status_checks')[0]
    Check 'manifest: a repository with no ruleset requires the checks its answers and workflows name' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review' -and @($rule.parameters.required_status_checks | Where-Object { $_.integration_id -ne 15368 }).Count -eq 0) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNew', '-WhatIf')
    Check 'manifest: -WhatIf sends no ruleset and shows the checks it would require' ($r.ExitCode -eq 0 -and $null -eq $r.Body -and $r.Bodies.Count -eq 0 -and $r.Output.Contains("create 'Protect main' with 3 required check(s)")) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNew', '-RequireChecks', 'build-and-test')
    Check 'manifest: -RequireChecks overrides the manifest' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test' -and -not $r.Output.Contains('required checks from')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfExpanded')
    Check 'manifest: checks a matrix job named with an expression reports are required, not waiting' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review' -and -not $r.Output.Contains('not yet')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfWaiting')
    Check 'manifest: a check no workflow defines yet is left out and listed' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'Dependency review' -and $r.Output.Contains('not yet, since no workflow on main that runs on pull_request defines its job: build-and-test, Markdown checks')) "$($r.ExitCode) $($r.Output)"
    Check 'manifest: a check that waits with no other required job its CI defines gets no rename notice' (-not $r.Output.Contains('notice: the merge gate requires')) $r.Output
    $r = Invoke-Baseline @('-Repo', 'mfRenamed')
    Check 'manifest: a check that waits beside a required job of another name that CI defines gets a notice naming both, with the rename as the fix' ($r.ExitCode -eq 0 -and $r.Output.Contains("mfRenamed: notice: the merge gate requires build-and-test, which no workflow on main defines, while CI defines the required check test: if that is the same job under another name, rename it to the name the merge gate requires")) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfSame')
    Check 'manifest: a ruleset that requires every check is left alone' ($r.ExitCode -eq 0 -and $r.Output.Contains("left alone (already has 'Protect main')") -and $null -eq $r.Body) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfAdd')
    $kept = @(@(@($r.Body.rules | Where-Object type -eq 'required_status_checks')[0].parameters.required_status_checks) | Where-Object { $_.context -ceq 'codecov/patch' })
    Check 'manifest: a rewrite adds the missing checks and keeps one of another app' ($r.ExitCode -eq 0 -and $kept.Count -eq 1 -and $kept[0].integration_id -eq 999 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|codecov/patch|Markdown checks|Dependency review' -and $r.Output.Contains('added: Markdown checks, Dependency review')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfUnreadable')
    Check 'manifest: a workflow that can''t be read leaves the required checks as they are' ($r.ExitCode -eq 0 -and $r.Output.Contains('required checks kept as they are (') -and $null -eq $r.Body) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfDead')
    Check 'manifest: a required check no workflow names is dropped (Commit attribution)' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review' -and $r.Output.Contains('removed, since no workflow on main names it: Commit attribution')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNoApp')
    Check 'manifest: a required check with no app is kept' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -contains 'ci/jenkins') -and -not $r.Output.Contains('removed, since')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMatrix')
    Check 'manifest: a matrix check whose job a workflow names is kept' ($r.ExitCode -eq 0 -and $r.Output.Contains("left alone (already has 'Protect main')") -and $null -eq $r.Body) "$($r.ExitCode) $($r.Output)"
    Check 'manifest: Test-CheckMentioned reads a caller / callee name' ((Test-CheckMentioned @("jobs:`n  test:`n") 'build / test') -and -not (Test-CheckMentioned @($mfCi) 'Commit attribution')) 'Test-CheckMentioned'
    $dynamic = "jobs:`n  build:`n    name: Build `${{ matrix.os }}`n    runs-on: x`n"
    Check 'manifest: Test-CheckMentioned reads a job name built with an expression' ((Test-CheckMentioned @($dynamic) 'Build ubuntu-latest') -and -not (Test-CheckMentioned @($dynamic) 'Lint ubuntu-latest')) 'Test-CheckMentioned'
    $r = Invoke-Baseline @('-Repo', 'mfFallback')
    Check 'manifest: the fallback requires the passing jobs, without sign-off or path-filtered ones' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'Compile' -and $r.Output.Contains('Docs (its workflow, .github/workflows/docs.yml, filters pull_request by paths') -and $r.Output.Contains('come from pull request #9')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfFallback', '-RequireChecks', 'auto')
    $autoContexts = @(& $contexts $r.Body)
    Check 'manifest: -RequireChecks auto leaves out a path-filtered job' ($r.ExitCode -eq 0 -and $autoContexts.Count -eq 2 -and $autoContexts -ccontains 'Compile' -and $autoContexts -ccontains 'Check sign-off' -and $autoContexts -cnotcontains 'Docs' -and $r.Output.Contains('filters pull_request by paths')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfFallbackNone')
    Check 'manifest: no merged pull request leaves no required check' ($r.ExitCode -eq 0 -and $r.Output.Contains('required checks: none yet (') -and @($r.Body.rules | Where-Object type -eq 'required_status_checks').Count -eq 0) "$($r.ExitCode) $($r.Output)"
    foreach ($case in @(
            @{ Name = 'mfAnswersFailed'; Why = "couldn't read .copier-answers.yml: HTTP 500: Stand-in refused to read it" }
            @{ Name = 'mfAnswersNoText'; Why = "couldn't read .copier-answers.yml: the contents API sent no base64 UTF-8 text" }
            @{ Name = 'mfBareChecks'; Why = 'its required checks rule came without parameters' })) {
        $r = Invoke-Baseline @('-Repo', $case.Name)
        Check "manifest: $($case.Name) keeps the required checks as they are, and says why" ($r.ExitCode -eq 0 -and $r.Output.Contains("$($case.Name): required checks kept as they are ($($case.Why))") -and $null -eq $r.Body) "$($r.ExitCode) $($r.Output)"
    }
    foreach ($case in @(
            @{ Name = 'mfFallbackDocsFailed'; Why = "couldn't read .github/workflows/docs.yml: HTTP 500: Stand-in refused to read it" }
            @{ Name = 'mfFallbackDocsNoText'; Why = "couldn't read .github/workflows/docs.yml: the contents API sent no base64 UTF-8 text, such as for a file over 1 MB" })) {
        $r = Invoke-Baseline @('-Repo', $case.Name, '-RequireChecks', 'auto')
        $autoContexts = @(& $contexts $r.Body)
        Check "manifest: -RequireChecks auto leaves out a job of a workflow $($case.Name) can not read, and says why" ($r.ExitCode -eq 0 -and $autoContexts.Count -eq 2 -and $autoContexts -ccontains 'Compile' -and $autoContexts -ccontains 'Check sign-off' -and $r.Output.Contains("Docs ($($case.Why))")) "$($r.ExitCode) $($r.Output)"
    }
    $filterCases = [ordered]@{
        'is true for a pull_request with paths' = @($mfDocs, $true)
        'is true for a pull_request with paths with CRLF line endings' = @($mfDocs.Replace("`n", "`r`n"), $true)
        'is true for a flow mapping with paths' = @("on:`n  pull_request: { paths: ['docs/**'] }`n", $true)
        'is true for a flow mapping that goes on past the on: line' = @("on: {`n  pull_request: { paths: ['docs/**'] }`n}`n", $true)
        'is false for a one-line flow mapping without paths' = @("on: { pull_request: {} }`n", $false)
        'is true for quoted pull_request and paths-ignore' = @("on:`n  'pull_request':`n    'paths-ignore': [x]`n", $true)
        'is false for paths on push only' = @("on:`n  push:`n    paths: [x]`n  pull_request:`n", $false)
        'is false for paths on pull_request_target' = @("on:`n  pull_request_target:`n    paths: [x]`n", $false)
        'is false for a list of events' = @("on: [pull_request]`n", $false)
    }
    foreach ($case in $filterCases.Keys) {
        $got = Test-PullRequestPathFilter $filterCases[$case][0]
        Check "manifest: Test-PullRequestPathFilter $case" ($got -eq $filterCases[$case][1]) "$got"
    }
    $r = Invoke-Baseline @('-Repo', 'fresh')
    Check 'manifest: a repository with no .copier-answers.yml reads no manifest' ($r.ExitCode -eq 0 -and -not $r.Output.Contains('required checks from')) "$($r.ExitCode) $($r.Output)"
    # The required_checks answer: the checks of the repository's own workflows (the template's ADR-0903).
    $r = Invoke-Baseline @('-Repo', 'mfOwnChecks')
    Check 'manifest: each check the required_checks answer names is required once a workflow defines its job, and listed as waiting until then' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review|Reference tests (ubuntu-latest)' -and $r.Output.Contains('not yet, since no workflow on main that runs on pull_request defines its job: Benchmark gate')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfOwnChecks', '-RequireChecks', 'build-and-test')
    Check 'manifest: -RequireChecks still overrides the checks the required_checks answer names' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test') "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfOwnChecksCrlf')
    Check 'manifest: a CRLF answers file gives the checks the required_checks answer names, as an LF one does' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review|Reference tests (ubuntu-latest)' -and $r.Output.Contains('not yet, since no workflow on main that runs on pull_request defines its job: Benchmark gate')) "$($r.ExitCode) $($r.Output)"
    $ownContexts = @(Get-RequiredContexts "stack: python`nrequired_checks: Benchmark gate, build-and-test,  Benchmark gate , benchmark gate,`n")
    Check 'manifest: Get-RequiredContexts adds each check the required_checks answer names once, after the template''s, matching case' (($ownContexts -join '|') -ceq 'build-and-test|Markdown checks|Dependency review|Benchmark gate|benchmark gate') ($ownContexts -join '|')
    $reviewContexts = @(Get-RequiredContexts "stack: python`ncode_review: true`n") -join '|'
    $noReviewContexts = @(Get-RequiredContexts "stack: python`ncode_review: false`n") -join '|'
    Check 'manifest: Get-RequiredContexts names Code review pin exactly where the answers say code_review: true' ($reviewContexts -ceq 'build-and-test|Markdown checks|Dependency review|Code review pin' -and $noReviewContexts -ceq 'build-and-test|Markdown checks|Dependency review') "$reviewContexts / $noReviewContexts"
    $r = Invoke-Baseline @('-Repo', 'mfCommaCheck')
    Check 'manifest: a comma written twice in the required_checks answer is a comma in a check''s name, which is required whole once a workflow defines its job' ($r.ExitCode -eq 0 -and ((& $contexts $r.Body) -join '|') -ceq 'build-and-test|Markdown checks|Dependency review|Test the baseline, the rulesets' -and $r.Output.Contains('not yet, since no workflow on main that runs on pull_request defines its job: Benchmark gate')) "$($r.ExitCode) $($r.Output)"
    $commaContexts = @(Get-RequiredContexts "stack: python`nrequired_checks: Test the baseline,, the rulesets, build-and-test,Benchmark gate`n")
    Check 'manifest: Get-RequiredContexts reads a comma written twice in the required_checks answer as a comma in a check''s name, and each other comma as a separator' (($commaContexts -join '|') -ceq 'build-and-test|Markdown checks|Dependency review|Test the baseline, the rulesets|Benchmark gate') ($commaContexts -join '|')
    $foldedAnswers = "stack: python`nrequired_checks: Reference tests (ubuntu-latest), Benchmark gate, Test the baseline,,`n    the rulesets`nmutable_releases: true`n"
    $foldedWanted = 'build-and-test|Markdown checks|Dependency review|Reference tests (ubuntu-latest)|Benchmark gate|Test the baseline, the rulesets'
    $folded = @(Get-RequiredContexts $foldedAnswers) -join '|'
    $foldedCrlf = @(Get-RequiredContexts $foldedAnswers.Replace("`n", "`r`n")) -join '|'
    Check 'manifest: Get-RequiredContexts reads a required_checks answer Copier folds onto an indented second line whole, from an LF or a CRLF answers file' ($folded -ceq $foldedWanted -and $foldedCrlf -ceq $foldedWanted) "$folded / $foldedCrlf"
    # A required check whose job only a workflow without merge_group defines never reports in the merge queue (the
    # template's ADR-0064): the run names it under merge: auto or beside a kept merge queue, and still requires it.
    $noGroupNotice = 'notice: no workflow on main that defines its job runs on merge_group, so each of these required checks never reports in the merge queue and blocks every merge: Reference tests (ubuntu-latest).'
    $r = Invoke-Baseline @('-Repo', 'mfNoGroup', '-Merge', 'auto')
    Check 'manifest: under merge: auto a required check whose workflow doesn''t run on merge_group gets a notice that names it alone, and stays required' ($r.ExitCode -eq 0 -and $r.Output.Contains("mfNoGroup: $noGroupNotice") -and $r.Output.Contains('mfNoGroup: required checks from its .copier-answers.yml: build-and-test, Markdown checks, Dependency review, Reference tests (ubuntu-latest)')) "$($r.ExitCode) $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNoGroupQueued')
    Check 'manifest: beside a merge queue Protect main keeps, a required check whose workflow doesn''t run on merge_group gets the notice' ($r.ExitCode -eq 0 -and $r.Output.Contains("mfNoGroupQueued: $noGroupNotice")) "$($r.ExitCode) $($r.Output)"
    $r1 = Invoke-Baseline @('-Repo', 'mfNoGroup')
    $r2 = Invoke-Baseline @('-Repo', 'mfGroup', '-Merge', 'auto')
    Check 'manifest: merge: person without a merge queue, or a workflow that runs on merge_group, gets no merge_group notice' ($r1.ExitCode -eq 0 -and $r2.ExitCode -eq 0 -and $r2.Output.Contains('mfGroup: required checks from its .copier-answers.yml:') -and -not $r1.Output.Contains('runs on merge_group') -and -not $r2.Output.Contains('runs on merge_group')) "$($r1.Output) $($r2.Output)"

    # A repository not made from the template (ADR-0932).
    $r = Invoke-Baseline @('-Repo', 'mfOwnAnswers')
    $required = @($r.Body.rules | Where-Object type -eq 'required_status_checks' | ForEach-Object { $_.parameters.required_status_checks.context })
    Check 'manifest: answers with neither _src_path nor stack require only the check they name, and wait for no job of the template' ($r.ExitCode -eq 0 -and ($required -join '|') -ceq 'test' -and $r.Output.Contains('mfOwnAnswers: required checks from its .copier-answers.yml: test') -and -not $r.Output.Contains('Markdown checks') -and $r.Output.Contains('mfOwnAnswers: contribution policy: maintainers (from its .copier-answers.yml)')) "$($required -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfOwnAnswersRuled')
    $required = @($r.Body.rules | Where-Object type -eq 'required_status_checks' | ForEach-Object { $_.parameters.required_status_checks.context })
    Check 'manifest: such answers keep a required check a workflow still names beside the one they name' (($required -join '|') -ceq 'build-and-test|test') "$($required -join '|') $($r.Output)"
    foreach ($case in @(
            @{ Text = $ownAnswers; Wants = 'test'; Says = 'neither _src_path nor stack imply only the named check' }
            @{ Text = $ownAnswers.Replace("`n", "`r`n"); Wants = 'test'; Says = 'neither, in a CRLF file, imply only the named check' }
            @{ Text = "contributions: open`ncontainer_dockerfile: Dockerfile`nhelm_chart: charts/a`ne2e_check: E2E`n"; Wants = 'E2E'; Says = 'neither imply no job of the template, and the e2e_check answer''s check' }
            @{ Text = "contributions: maintainers`n"; Wants = ''; Says = 'neither and no named check imply none' }
            @{ Text = "_src_path: gh:NCodeGroup/project-template`n$ownAnswers"; Wants = 'build-and-test|Markdown checks|Dependency review|test'; Says = '_src_path alone keep the template''s jobs' }
            @{ Text = "stack: python`n$ownAnswers"; Wants = 'build-and-test|Markdown checks|Dependency review|test'; Says = 'stack alone keep the template''s jobs' })) {
        $got = @(Get-RequiredContexts $case.Text) -join '|'
        Check "manifest: answers with $($case.Says)" ($got -ceq $case.Wants) $got
    }

    # The mutable_releases answer: the repository's own record of -SkipImmutableReleases (the template's ADR-0903).
    $r = Invoke-Baseline @('-Repo', 'mfMutable')
    Check 'manifest: the mutable_releases answer leaves immutable releases off, and says why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output.Contains('mfMutable: immutable releases: not available (its .copier-answers.yml answers mutable_releases: true, which leaves them off)')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableCrlf')
    Check 'manifest: a CRLF answers file''s mutable_releases answer leaves immutable releases off, as an LF one does' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output.Contains('mfMutableCrlf: immutable releases: not available (its .copier-answers.yml answers mutable_releases: true, which leaves them off)')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfNew')
    Check 'manifest: answers without mutable_releases get immutable releases' (($r.Changes -join '|') -match 'immutable-releases') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableOn')
    $mutableOff = 'immutable releases turned off, since its .copier-answers.yml answers mutable_releases: true: '
    Check 'manifest: immutable releases already on beside the mutable_releases answer are turned off' ($r.ExitCode -eq 0 -and $r.Changes -contains 'api -X DELETE repos/NCodeGroup/mfMutableOn/immutable-releases' -and $r.Output.Contains("mfMutableOn: ${mutableOff}set") -and -not $r.Output.Contains('mfMutableOn: immutable releases: ')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableOn', '-WhatIf')
    Check 'manifest: -WhatIf says it would turn immutable releases off for the mutable_releases answer, and sends nothing' ($r.Changes.Count -eq 0 -and $r.Output.Contains("mfMutableOn: ${mutableOff}would set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableOnBadWorkflow')
    Check 'manifest: the mutable_releases answer turns immutable releases off beside a workflow that can''t be read' ($r.Changes -contains 'api -X DELETE repos/NCodeGroup/mfMutableOnBadWorkflow/immutable-releases' -and $r.Output.Contains("mfMutableOnBadWorkflow: ${mutableOff}set")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableUnreadable')
    Check 'manifest: answers that can''t be read leave immutable releases off, and say why' (($r.Changes -join '|') -notmatch 'immutable-releases' -and $r.Output.Contains("mfMutableUnreadable: immutable releases: not available (couldn't read .copier-answers.yml: HTTP 500: Stand-in refused to read it)")) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfMutableOnUnreadable')
    Check 'manifest: immutable releases already on beside answers that can''t be read say so, and the run still succeeds' ($r.ExitCode -eq 0 -and $r.Output.Contains("mfMutableOnUnreadable: couldn't read .copier-answers.yml to check its mutable_releases answer against its immutable releases (HTTP 500: Stand-in refused to read it)")) "$($r.ExitCode) $($r.Output)"

    # A plain run adds the code-scanning rule to "Protect main" where it has none and CodeQL runs on pull requests, in one
    # PUT of the ruleset's rules, and never switches the query suite.
    $r = Invoke-Baseline @('-Repo', 'mfScan')
    $put = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/mfScan/rulesets/101' })
    $scanRules = if ($put.Count -eq 1) { @($put[0].body.rules | Where-Object type -eq 'code_scanning') } else { @() }
    Check 'manifest: a plain run adds the code-scanning rule to a Protect main without one, in one PUT of its rules and no suite switch' ($r.ExitCode -eq 0 -and $put.Count -eq 1 -and (@($put[0].body.PSObject.Properties.Name) -join '|') -ceq 'rules' -and $scanRules.Count -eq 1 -and $scanRules[0].parameters.code_scanning_tools[0].tool -ceq 'CodeQL' -and $scanRules[0].parameters.code_scanning_tools[0].alerts_threshold -ceq 'errors_and_warnings' -and $scanRules[0].parameters.code_scanning_tools[0].security_alerts_threshold -ceq 'all' -and ($r.Changes -join '|') -notmatch 'query_suite=extended' -and $r.Output.Contains('add the code-scanning rule, since CodeQL runs on pull requests: set')) "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfScan', '-WhatIf')
    Check 'manifest: -WhatIf sends no body and says it would add the code-scanning rule' ($r.ExitCode -eq 0 -and $r.Bodies.Count -eq 0 -and $r.Output.Contains(': would set')) "$($r.Changes -join '|') $($r.Output)"
    $noScan = { param($run, $name) -not @($run.Bodies | Where-Object { $_.path -eq "repos/NCodeGroup/$name/rulesets/101" }).Count }
    $r1 = Invoke-Baseline @('-Repo', 'mfScanNone')
    $r2 = Invoke-Baseline @('-Repo', 'mfScanNoLanguage')
    Check 'manifest: a plain run adds no code-scanning rule where CodeQL is not configured or analyzes no language' ($r1.ExitCode -eq 0 -and $r2.ExitCode -eq 0 -and (& $noScan $r1 'mfScanNone') -and (& $noScan $r2 'mfScanNoLanguage')) "$($r1.Changes -join '|') $($r1.Output) $($r2.Changes -join '|') $($r2.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfScanUnreadable')
    Check 'manifest: a default setup that can''t be read adds no code-scanning rule and says why' ($r.ExitCode -eq 0 -and (& $noScan $r 'mfScanUnreadable') -and $r.Output.Contains("couldn't read CodeQL's default setup to tell whether CodeQL runs on pull requests")) "$($r.ExitCode) $($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfScanWorkflow')
    $patchAt = [array]::IndexOf(@($r.Changes), 'BODY PATCH repos/NCodeGroup/mfScanWorkflow/code-scanning/default-setup')
    $putAt = [array]::IndexOf(@($r.Changes), 'BODY PUT repos/NCodeGroup/mfScanWorkflow/rulesets/101')
    $put = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/mfScanWorkflow/rulesets/101' })
    Check 'manifest: a CodeQL workflow turns the default setup off first, then the rule is added' ($r.ExitCode -eq 0 -and $patchAt -ge 0 -and $putAt -gt $patchAt -and $put.Count -eq 1 -and @($put[0].body.rules.type) -contains 'code_scanning') "$($r.Changes -join '|') $($r.Output)"
    $r = Invoke-Baseline @('-Repo', 'mfScanWorkflowRefused')
    $put = @($r.Bodies | Where-Object { $_.method -eq 'PUT' -and $_.path -eq 'repos/NCodeGroup/mfScanWorkflowRefused/rulesets/101' -and @($_.body.rules.type) -contains 'code_scanning' })
    Check 'manifest: a refused default-setup switch-off adds no code-scanning rule' ($r.ExitCode -eq 0 -and $put.Count -eq 0) "$($r.Changes -join '|') $($r.Output)"
  }
}
finally { $env:PATH = $savedPath }

''
if ($failures.Count) { "Kept the work folder: $Work"; "Repository baseline tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Repository baseline tests: PASSED'
exit 0
