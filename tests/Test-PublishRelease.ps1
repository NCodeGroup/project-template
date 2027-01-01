<#
.SYNOPSIS
    Test template\.template\Publish-Release.ps1, which this repository's .github\workflows\release.yml and a project's
    .github\workflows\tag-release.yml, the Tag and publish release workflow, run to tag and publish a release when it
    merges.

.DESCRIPTION
    Runs the script in a clone of a temporary bare repository, with a stand-in for gh that keeps each release it
    publishes as a file. Checks that it tags the commit with the changelog's newest version and publishes that version's
    section as the release notes; that a second run changes nothing; that a run after a tag without a release publishes
    only the release; that it tags nothing when the remote has a newer version tag, publishes no release with release:
    tag, and does nothing with release: none; that it drops the v when the remote's version tags have none, ignoring a
    tag in other Unicode digits; that a release lookup failing other than with a 404 stops it with gh's message; and
    that -WhatIf pushes and publishes nothing. Also checks that the version comes from the merged pull request's
    Release: line: with pre-release: untracked and no release heading it tags the merged commit with that version and
    publishes the [Unreleased] section, it does nothing for another commit's pull request or a description without the
    line, it accepts a line that agrees with the changelog, fails on one that disagrees and reads one in other Unicode
    digits as none, and it stops with gh's message when the pull request lookup fails. The stand-in also accepts the
    call that starts publish.yml. Also checks that it starts publish.yml once, on the tag, after publishing the release
    when publish.yml has a workflow_dispatch trigger, starts nothing on a second run or without a publish.yml, and fails
    naming the trigger when publish.yml has none, and fails naming publish.yml and the tag when starting it fails and
    no run of it appears on the tag; when one does, at once or after a few looks, it passes; and when its runs can't be
    read it fails saying so. Also checks that it starts publish-image.yml the same way, beside publish.yml, and fails
    naming its trigger when it has none. Also checks that, with no publish-image.yml, it starts publish-chart.yml the
    same way and fails naming its trigger when it has none, and that with both it starts publish-image.yml only. Also
    runs publish-image.yml's tag check. Also checks that with a nuget_publisher answer in
    .copier-answers.yml it starts the workflow the answer names instead of publish.yml, with the tag as input only
    when its workflow_dispatch trigger declares a tag input, and fails naming the workflow, the answer and the
    trigger when it has none. It also fails, after starting the others, naming the answer and each workflow it names
    that doesn't exist. Also checks that with pre-release:
    untracked the release notes stop at the link reference definitions and at the next ## heading. Also checks that
    release.yml runs the script on a push to main that changes CHANGELOG.md, with contents: write and the merged commit.
    Also checks that -Policy prints the release policy and does nothing else, and that tag-release.yml is named Tag and
    publish release, reads the policy in a read-only job and runs its write job only for release: tag or tag+release.
    Also checks that a merged pull request without a Release: line, once the changelog's newest section is tagged and
    published, tags nothing, publishes nothing and starts nothing. Also runs the tag and run-id checks of the template's
    publish.yml, release-provenance.yml and raise-baseline.yml in a pwsh process of their own: each accepts v1.2.3 and
    v1.2.3-rc.1, which raise-baseline.yml reads as 1.2.3 and as a prerelease, and refuses a tag with other Unicode
    digits, a final line break, a capital V or the Kelvin sign, and release-provenance.yml accepts only a run id of
    ASCII digits. Also runs raise-baseline.yml's issue step with a stand-in for gh: a new issue gets the type Task and
    its pull request link; when gh refuses the type, the step warns with gh's message, still writes the link and exits
    0; and an open issue from an earlier run is reused, with no new issue and no type call. Also checks, with a
    pre-receive hook in the bare origin standing in for GitHub, that a tag push refused over a workflow file fails
    naming the file and the commands that finish the release, saying in a run that signs that the tag they make is
    unsigned, and leaves no tag, and that a push refused for another reason fails with git's output.
    Also checks, with a stand-in that refuses a description longer than 125,000 characters as GitHub does, that notes of
    exactly 125,000 characters publish unchanged; that longer notes publish in a release drafted with a description that
    links the section at its tag, then given the notes as release-notes-<tag>.md, then published, in a pre-release
    project too; that it reads the repository's address for that link again after a 503, up to three reads, and tags
    nothing when no read gives it or one fails with a 404; and that a failed
    attachment deletes the draft (#728). Also checks that a draft that can't be made, or whose answer isn't a release,
    uploads nothing; that a failed publication deletes the draft; that a draft that can't be deleted after a failure
    says to delete it on the Releases page; that a warning gh writes to stderr stays out of the link; and that notes
    one character past the limit are the long ones (#728).
    Also checks -Find, which a run that no push started uses: it names the merge that landed the changelog's newest
    release, not a later commit, or a rebased pull request's last commit, and the release tags that commit; it names it
    again while its GitHub release is missing, and nothing once it is tagged and published, when a newer version is
    tagged or with release: none, and tags and publishes nothing itself; in a pre-release project it names the newest
    merge whose pull request has a Release: line, and nothing without one or once that version is done; with
    -RequireCommit, it names the release's commit only when it is -Commit itself, and otherwise fails naming the
    version, the commit and the commands that tag it; it fails, naming the error, when GitHub can't answer the release
    lookup or the pull request read, and reads a CRLF changelog the same (#731).
    Prints PASS or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-PublishRelease.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template/.template/Publish-Release.ps1'
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}

$workflow = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.github/workflows/release.yml')
Check 'release.yml runs on a push to main that changes CHANGELOG.md or an entry file in changelog.d' ($workflow -match '(?m)^  push:\r?\n    branches: \[main\]\r?\n    paths: \[CHANGELOG\.md, ''changelog\.d/\*\*''\]')
Check 'release.yml gives its job contents: write and pull-requests: read' ($workflow -match '(?m)^    permissions:\r?\n      contents: write\r?\n(?:      #.*\r?\n)?      pull-requests: read')
Check 'release.yml finds the commit to tag on a run that no push started, then tags and publishes that commit (#731)' ($workflow.Contains('fetch-depth: ${{ github.event_name == ''push'' && 1 || 0 }}') -and $workflow.Contains('./template/.template/Publish-Release.ps1 -Find -Commit $env:GITHUB_SHA') -and $workflow.Contains('if: steps.target.outputs.target != ''''') -and $workflow.Contains('TARGET: ${{ steps.target.outputs.target }}') -and $workflow.Contains('git checkout --quiet --detach $env:TARGET') -and $workflow.Contains('./template/.template/Publish-Release.ps1 -Commit $env:TARGET'))
Check 'release.yml also runs every hour and by hand (#731)' ($workflow -match '(?m)^  schedule:\r?\n    - cron: ''17 \* \* \* \*''\r?$' -and $workflow -match '(?m)^  workflow_dispatch:\r?$')

$templateWorkflow = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/tag-release.yml.jinja')
Check 'tag-release.yml runs on every push to the default branch the default_branch answer names, main unless it names another, and by hand' ($templateWorkflow -match '(?m)^  push:\r?\n    branches: \[\{\{ default_branch \| default\(''main''\) \}\}\]\r?\n  workflow_dispatch:')
Check 'tag-release.yml gives its job contents: write, actions: write and pull-requests: read' ($templateWorkflow -match '(?m)^    permissions:\r?\n      contents: write\r?\n      actions: write\r?\n      pull-requests: read\r?$')
Check 'tag-release.yml runs the template''s script on the merged commit and names no nuget push' ($templateWorkflow.Contains('run: ./.template/Publish-Release.ps1 -Commit $env:GITHUB_SHA') -and $templateWorkflow -notmatch '(?i)\bnuget(?:\.exe)?\s+push\b')
Check 'tag-release.yml is named Tag and publish release, not Release' ($templateWorkflow -match '(?m)^name: Tag and publish release\r?$')
$single = @(foreach ($pair in @(@('release.yml', $workflow), @('tag-release.yml', $templateWorkflow))) { if ($pair[1] -cnotmatch '(?m)^concurrency:\r?\n(?:\{% raw %\})?  group: \$\{\{ github\.workflow \}\}(?:\{% endraw %\})?\r?\n  cancel-in-progress: false\r?\n  queue: max\r?$') { $pair[0] } })
Check 'release.yml and tag-release.yml keep every waiting run: queue: max beside cancel-in-progress: false' (-not $single) ($single -join ', ')
$policyJob = [regex]::Match($templateWorkflow, '(?ms)^  policy:\r?\n.*?(?=^  (?:test|release):\r?$)').Value
Check 'tag-release.yml reads the release policy, the visibility and the commit to tag on the default branch in a job that only reads and keeps no token (#731)' ($policyJob -and $policyJob.Contains("if: github.ref == 'refs/heads/{{ default_branch | default('main') }}'") -and $policyJob -match '(?m)^    permissions:\r?\n      contents: read\r?\n      pull-requests: read\r?$' -and $policyJob -notmatch '(?m)^\s+[a-z-]+: write\s*$' -and $policyJob.Contains('persist-credentials: false') -and $policyJob.Contains('./.template/Publish-Release.ps1 -Policy') -and $policyJob.Contains('release: ${{ steps.policy.outputs.release }}') -and $policyJob.Contains('fetch-depth: ${{ github.event_name == ''push'' && 1 || 0 }}') -and $policyJob.Contains('public: ${{ steps.visibility.outputs.public }}') -and $policyJob.Contains('target: ${{ steps.target.outputs.target }}') -and $policyJob.Contains('./.template/Publish-Release.ps1 -Find -RequireCommit -Commit $env:GITHUB_SHA')) $policyJob
Check 'tag-release.yml runs every hour where AGENTS.md tags releases (#731)' ($templateWorkflow -match "(?m)^  workflow_dispatch:\r?\n\{%- if release_policy != 'none' %\}\r?\n(?:  #[^\r\n]*\r?\n)*  schedule:\r?\n    - cron: '17 \* \* \* \*'\r?\n\{%- endif %\}")
Check 'tag-release.yml runs its one write job after the policy and test jobs, only for release: tag or tag+release and a commit to tag (#731)' ($templateWorkflow -match '(?m)^    needs: \[policy, test\]\r?\n    if: \(needs\.policy\.outputs\.release == ''tag'' \|\| needs\.policy\.outputs\.release == ''tag\+release''\) && needs\.policy\.outputs\.target != ''''\r?$' -and [regex]::Matches($templateWorkflow, '(?m)^\s+contents: write\r?$').Count -eq 1)
Check 'tag-release.yml tests and tags only the run''s own commit, and calls ci.yml with no input (#731)' ($templateWorkflow -match '(?m)^    if: needs\.policy\.outputs\.target != ''''\r?\n    uses: \./\.github/workflows/ci\.yml\r?\n    permissions:' -and $templateWorkflow -notmatch '(?m)^\s+ref:' -and $templateWorkflow -notmatch '(?m)^    with:' -and $templateWorkflow.Contains('run: ./.template/Publish-Release.ps1 -Commit $env:GITHUB_SHA'))
Check 'tag-release.yml signs only where the policy job read the repository as public (#731)' ($templateWorkflow.Contains('if: needs.policy.outputs.public == ''true''') -and $templateWorkflow.Contains('SIGN: ${{ needs.policy.outputs.public }}') -and -not $templateWorkflow.Contains('github.event.repository.private'))
$publishAst = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null)
$updateAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template/.template/Update-Project.ps1'), [ref]$null, [ref]$null)
$isEvents = { param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-WorkflowEvents' }
$eventsCopy = $publishAst.Find($isEvents, $true)
$eventsOriginal = $updateAst.Find($isEvents, $true)
Check 'Publish-Release.ps1''s Get-WorkflowEvents is Update-Project.ps1''s, character for character' ($eventsCopy -and $eventsOriginal -and $eventsCopy.Extent.Text -eq $eventsOriginal.Extent.Text)

$temp = Join-Path ([IO.Path]::GetTempPath()) "publish-release-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $temp | Out-Null
$releases = Join-Path $temp 'releases'
New-Item -ItemType Directory -Path $releases | Out-Null
$standIn = Join-Path $temp 'gh.ps1'
# A stand-in for gh: `api repos/{owner}/{repo}/releases/tags/<tag>` succeeds when the release's file exists and else fails
# printing gh's 404 message, or a 401 one when PUBLISH_RELEASE_TEST_LOOKUP_ERROR is set; `api
# repos/{owner}/{repo}/releases -f tag_name=<tag> ... -F body=@<file>` copies the notes to it, `api
# repos/{owner}/{repo}/commits/<sha>/pulls` prints pulls.json (or [], or a 500 when PUBLISH_RELEASE_TEST_PULLS_ERROR is set),
# a workflow's dispatch succeeds and is logged in runs.log as the workflow's name and ref (or prints a 500 when
# PUBLISH_RELEASE_TEST_DISPATCH_ERROR is set: 'started' logs the run all the same, and 'late' logs it too but has the
# next two reads of the runs answer none), `api
# repos/{owner}/{repo}/actions/workflows/<name>/runs?branch=<tag>&per_page=1` answers total_count, the dispatches
# runs.log holds for that name and tag (or a 500 when PUBLISH_RELEASE_TEST_RUNS_ERROR is set), and every call is
# logged.
# GitHub's limit is mimicked: a release body of more than 125000 characters is refused with gh's 422 message. `api
# repos/{owner}/{repo}` prints the repository's URL, or a 500 when PUBLISH_RELEASE_TEST_REPO_ERROR is set. A release
# created with `-F draft=true` keeps its notes in <tag>.draft, remembers its tag in draft-tag and answers with an upload
# URL; `api <upload url>?name=<name> --input <file>` copies the file to <name> in the releases folder (or prints a 500
# when PUBLISH_RELEASE_TEST_UPLOAD_ERROR is set); `api -X PATCH repos/{owner}/{repo}/releases/<id>` publishes the draft
# by renaming <tag>.draft to <tag>, and `-X DELETE` removes it. PUBLISH_RELEASE_TEST_DRAFT_ERROR makes the
# `draft=true` create print a 500 and fail before it writes anything. PUBLISH_RELEASE_TEST_DRAFT_GARBLED makes it write
# <tag>.draft and draft-tag as usual but print `not json`. PUBLISH_RELEASE_TEST_PATCH_ERROR makes the `-X PATCH`
# handler print a 500 and fail without moving the draft. PUBLISH_RELEASE_TEST_DELETE_ERROR makes the `-X DELETE`
# handler print a 500 and fail without removing the draft. PUBLISH_RELEASE_TEST_STDERR_WARNING makes the
# `repos/{owner}/{repo}` handler and the `draft=true` create each write a warning to stderr before their usual answer.
# PUBLISH_RELEASE_TEST_REPO_FAILURES=<n> makes the first <n> `api repos/{owner}/{repo}` calls print gh's 503 message
# and fail, counting them in repo-failures; PUBLISH_RELEASE_TEST_REPO_ERROR=404 makes every one print a 404 instead.
# PUBLISH_RELEASE_TEST_READ_FAILURES=<pattern>=<n> makes the first <n> calls whose path matches the -like pattern print
# gh's 503 message and fail, counting them in read-failures.
Set-Content -LiteralPath $standIn -Encoding utf8NoBOM -Value @'
$releases = $env:PUBLISH_RELEASE_TEST_RELEASES
Add-Content -LiteralPath (Join-Path $releases 'calls.log') -Value ($args -join ' ')
if ($env:PUBLISH_RELEASE_TEST_READ_FAILURES) {
    $failing, $times = $env:PUBLISH_RELEASE_TEST_READ_FAILURES -split '=', 2
    $failed = Join-Path $releases 'read-failures'
    if ("$($args[1])" -like $failing -and [int]$times -gt @(Get-Content -LiteralPath $failed -ErrorAction SilentlyContinue).Count) {
        Add-Content -LiteralPath $failed -Value 'failed'
        'gh: No server is currently available to service your request (HTTP 503)'; exit 1
    }
}
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/{owner}/{repo}') {
    if ($env:PUBLISH_RELEASE_TEST_REPO_ERROR -eq '404') { 'gh: Not Found (HTTP 404)'; exit 1 }
    if ($env:PUBLISH_RELEASE_TEST_REPO_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
    $repoFailures = Join-Path $releases 'repo-failures'
    if ($env:PUBLISH_RELEASE_TEST_REPO_FAILURES -and [int]$env:PUBLISH_RELEASE_TEST_REPO_FAILURES -gt @(Get-Content -LiteralPath $repoFailures -ErrorAction SilentlyContinue).Count) {
        Add-Content -LiteralPath $repoFailures -Value 'failed'
        'gh: No server is currently available to service your request (HTTP 503)'; exit 1
    }
    if ($env:PUBLISH_RELEASE_TEST_STDERR_WARNING) { Write-Error 'gh: warning: stand-in warning' -ErrorAction Continue }
    'https://github.com/owner/repo'; exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/releases/tags/(?<tag>.+)$') {
    if (Test-Path -LiteralPath (Join-Path $releases $Matches.tag)) { exit 0 }
    if ($env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR) { 'gh: Bad credentials (HTTP 401)'; exit 1 }
    'gh: Not Found (HTTP 404)'; exit 1
}
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/{owner}/{repo}/releases') {
    $tag = ($args -match '^tag_name=')[0] -replace '^tag_name='
    $notes = ($args -match '^body=@')[0] -replace '^body=@'
    if ("$(Get-Content -Raw -LiteralPath $notes)".Length -gt 125000) { 'gh: Validation Failed (HTTP 422)'; exit 1 }
    if ($args -contains 'draft=true') {
        if ($env:PUBLISH_RELEASE_TEST_DRAFT_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
        Copy-Item -LiteralPath $notes -Destination (Join-Path $releases "$tag.draft")
        Set-Content -LiteralPath (Join-Path $releases 'draft-tag') -Value $tag
        if ($env:PUBLISH_RELEASE_TEST_DRAFT_GARBLED) { 'not json'; exit 0 }
        if ($env:PUBLISH_RELEASE_TEST_STDERR_WARNING) { Write-Error 'gh: warning: stand-in warning' -ErrorAction Continue }
        '{"id":1,"upload_url":"https://uploads.github.com/repos/owner/repo/releases/1/assets{?name,label}"}'
        exit 0
    }
    Copy-Item -LiteralPath $notes -Destination (Join-Path $releases $tag)
    exit 0
}
if ($args[0] -eq 'api' -and $args -contains '--input') {
    if ($env:PUBLISH_RELEASE_TEST_UPLOAD_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
    $url = @($args -match '^https://uploads\.github\.com/')[0]
    $name = $url -replace '^.*\?name='
    $file = $args[[array]::IndexOf($args, '--input') + 1]
    Copy-Item -LiteralPath $file -Destination (Join-Path $releases $name)
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -eq '-X' -and $args[3] -match '^repos/\{owner\}/\{repo\}/releases/\d+$') {
    $tag = (Get-Content -LiteralPath (Join-Path $releases 'draft-tag')).Trim()
    if ($args[2] -eq 'PATCH') {
        if ($env:PUBLISH_RELEASE_TEST_PATCH_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
        Move-Item -Force -LiteralPath (Join-Path $releases "$tag.draft") -Destination (Join-Path $releases $tag)
    } elseif ($args[2] -eq 'DELETE') {
        if ($env:PUBLISH_RELEASE_TEST_DELETE_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
        Remove-Item -LiteralPath (Join-Path $releases "$tag.draft")
    }
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/commits/[0-9a-f]+/pulls$') {
    if ($env:PUBLISH_RELEASE_TEST_PULLS_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
    $pulls = Join-Path $releases 'pulls.json'
    if (Test-Path -LiteralPath $pulls) { Get-Content -Raw -LiteralPath $pulls } else { '[]' }
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/actions/workflows/(?<name>[^/]+)/dispatches$') {
    $mode = "$env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR"
    if ($mode -in '', 'started', 'late') { Add-Content -LiteralPath (Join-Path $releases 'runs.log') -Value "$($Matches.name) $(@($args -match '^ref=')[0] -replace '^ref=')" }
    if ($mode -eq 'late') { Set-Content -LiteralPath (Join-Path $releases 'hidden-reads') -Value '2' }
    if ($mode) { 'gh: Server Error (HTTP 500)'; exit 1 }
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/actions/workflows/(?<name>[^/]+)/runs\?branch=(?<tag>[^&]+)&per_page=1$') {
    if ($env:PUBLISH_RELEASE_TEST_RUNS_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
    $hidden = Join-Path $releases 'hidden-reads'
    $left = if (Test-Path -LiteralPath $hidden) { [int](Get-Content -Raw -LiteralPath $hidden) } else { 0 }
    if ($left -gt 0) { Set-Content -LiteralPath $hidden -Value ($left - 1); '{"total_count":0,"workflow_runs":[]}'; exit 0 }
    $runs = Join-Path $releases 'runs.log'
    $count = if (Test-Path -LiteralPath $runs) { @(Get-Content -LiteralPath $runs | Where-Object { $_ -eq "$($Matches.name) $($Matches.tag)" }).Count } else { 0 }
    "{`"total_count`":$count,`"workflow_runs`":[]}"
    exit 0
}
exit 2
'@
$env:PUBLISH_RELEASE_TEST_RELEASES = $releases

$changelog = @'
# Changelog

## [Unreleased]

## [0.2.0] - 2026-11-08

### Added

- The second thing.

## [0.1.0] - 2026-11-01

### Added

- The first thing.

[0.2.0]: https://example.com/compare/v0.1.0...v0.2.0
'@

function New-Clone([string]$Name, [string]$Landing, [string]$Changelog = $changelog, [hashtable]$Files = @{}) {
    $origin = Join-Path $temp "$Name.git"
    $work = Join-Path $temp $Name
    & git -c init.defaultBranch=main init -q --bare $origin
    & git -c init.defaultBranch=main init -q $work
    & git -C $work config user.name 'Test'
    & git -C $work config user.email 'test@example.com'
    & git -C $work config core.hooksPath ''
    & git -C $work remote add origin $origin
    Set-Content -LiteralPath (Join-Path $work 'AGENTS.md') -Encoding utf8NoBOM -Value "# Test`n`n## Landing`n`n$Landing`n`n## Other`n`n- release: tag+release"
    Set-Content -LiteralPath (Join-Path $work 'CHANGELOG.md') -Encoding utf8NoBOM -Value $Changelog
    foreach ($path in $Files.Keys) {
        $target = Join-Path $work $path
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Set-Content -LiteralPath $target -Encoding utf8NoBOM -Value $Files[$path]
    }
    & git -C $work add .
    & git -C $work commit -q -m 'Start'
    & git -C $work push -q origin HEAD:refs/heads/main 2>$null
    $work
}

# Runs the script as the workflow's job attempt $Attempt, as GITHUB_RUN_ATTEMPT numbers it, whatever the attempt of the
# run that runs these tests.
function Invoke-Publish([string]$Work, [string[]]$Extra = @(), [string]$Attempt = '1') {
    Remove-Item -LiteralPath (Join-Path $releases 'calls.log') -ErrorAction SilentlyContinue
    $attemptBefore = $env:GITHUB_RUN_ATTEMPT
    $env:GITHUB_RUN_ATTEMPT = $Attempt
    Push-Location -LiteralPath $Work
    try {
        $output = & pwsh -NoProfile -File $script -Gh $standIn -RetryPause 0 @Extra 2>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = (($output | ForEach-Object { "$_" }) -join "`n") }
    } finally { Pop-Location; $env:GITHUB_RUN_ATTEMPT = $attemptBefore }
}

# Runs -Find in a pwsh of its own as a workflow step does: Found is only what it writes to the success stream.
function Invoke-Find([string]$Work, [string[]]$Extra = @()) {
    Remove-Item -LiteralPath (Join-Path $releases 'calls.log') -ErrorAction SilentlyContinue
    $scriptPath = $script -replace "'", "''"
    $standInPath = $standIn -replace "'", "''"
    $command = "`$ErrorActionPreference = 'Stop'; `$found = @(& '$scriptPath' -Find -Gh '$standInPath' -RetryPause 0 $($Extra -join ' ')); 'found=' + (`$found -join ',')"
    Push-Location -LiteralPath $Work
    try {
        $output = & pwsh -NoProfile -Command $command 2>&1
        $code = $LASTEXITCODE
        $lines = @($output | ForEach-Object { "$_" })
        $foundLine = @($lines | Where-Object { $_.StartsWith('found=') }) | Select-Object -Last 1
        [pscustomobject]@{ Code = $code; Found = $(if ($foundLine) { $foundLine.Substring(6) } else { '' }); Output = ($lines -join "`n") }
    } finally { Pop-Location }
}

function Add-Change([string]$Work, [string]$Message, [string]$Changelog = '', [switch]$Merge, [switch]$NoNewline) {
    if ($Merge) { & git -C $Work checkout -q -b topic }
    if ($Changelog) {
        Set-Content -LiteralPath (Join-Path $Work 'CHANGELOG.md') -Encoding utf8NoBOM -Value $Changelog -NoNewline:$NoNewline
    } else {
        Add-Content -LiteralPath (Join-Path $Work 'notes.txt') -Value $Message
    }
    & git -C $Work add .
    & git -C $Work commit -q -m $Message
    if ($Merge) {
        & git -C $Work checkout -q main
        & git -C $Work merge -q --no-ff -m "Merge $Message" topic
        & git -C $Work branch -q -D topic
    }
    & git -C $Work push -q origin HEAD:refs/heads/main 2>$null
    & git -C $Work rev-parse HEAD
}

function Set-Pulls([string]$Sha, [string]$Body) {
    Set-Content -LiteralPath (Join-Path $releases 'pulls.json') -Encoding utf8NoBOM -Value (ConvertTo-Json -InputObject @(@{ number = 7; merge_commit_sha = $Sha; body = $Body }) -Compress)
}

function Get-OriginTag([string]$Work) { @(& git -C $Work ls-remote --tags --refs origin | ForEach-Object { ($_ -split "`t")[1] -replace '^refs/tags/' }) }
function Get-Calls { $log = Join-Path $releases 'calls.log'; if (Test-Path -LiteralPath $log) { @(Get-Content -LiteralPath $log) } else { @() } }
function Get-Flat([string]$Text) { $Text -replace '\x1b\[[0-9;]*m|[\s|]', '' }
# A pre-receive hook in the bare origin stands in for GitHub refusing the tag push (#653).
function Set-PushRefusal([string]$Name, [string]$Message) {
    $hook = Join-Path $temp "$Name.git/hooks/pre-receive"
    [IO.File]::WriteAllText($hook, "#!/bin/sh`necho '$Message' >&2`nexit 1`n", [Text.UTF8Encoding]::new($false))
    if (-not $IsWindows) { & chmod +x $hook }
}

function Invoke-StepLine([string[]]$Lines, [hashtable]$Variables) {
    $id = [guid]::NewGuid().ToString('N')
    $outputFile = Join-Path $temp "step-output-$id"
    $summaryFile = Join-Path $temp "step-summary-$id"
    New-Item -ItemType File -Path $outputFile, $summaryFile | Out-Null
    $set = @{} + $Variables
    $set['GITHUB_OUTPUT'] = $outputFile
    $set['GITHUB_STEP_SUMMARY'] = $summaryFile
    $saved = @{}
    foreach ($name in $set.Keys) { $saved[$name] = [Environment]::GetEnvironmentVariable($name) }
    try {
        foreach ($name in $set.Keys) { [Environment]::SetEnvironmentVariable($name, $set[$name]) }
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes(($Lines -join [char]10)))
        $output = & pwsh -NoProfile -NonInteractive -EncodedCommand $encoded 2>&1
        [pscustomobject]@{
            Code         = $LASTEXITCODE
            Output       = (($output | ForEach-Object { "$_" }) -join "`n")
            GitHubOutput = "$(Get-Content -Raw -LiteralPath $outputFile)"
            Summary      = "$(Get-Content -Raw -LiteralPath $summaryFile)"
        }
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }
}

try {
    $workflowDir = Join-Path $repoRoot 'template/.github/workflows'
    function Get-WorkflowLine([string]$File, [string[]]$Starts) {
        @(Get-Content -LiteralPath (Join-Path $workflowDir $File) | ForEach-Object { $_.Trim() } | Where-Object { $line = $_; $Starts | Where-Object { $line.StartsWith($_) } })
    }
    $publishTag = @(Get-WorkflowLine 'publish.yml' 'if ($env:TAG -')
    $imageTag = @(Get-WorkflowLine 'publish-image.yml.jinja' 'if ($env:TAG -')
    $provenanceTag = @(Get-WorkflowLine 'release-provenance.yml' 'if ($env:TAG -')
    $provenanceRun = @(Get-WorkflowLine 'release-provenance.yml' 'if ($env:RUN_ID -')
    $baselineTag = @(Get-WorkflowLine 'raise-baseline.yml' 'if ($env:TAG -', 'throw "The tag ''')
    Check 'tag check: the workflows have the lines this test runs' ($publishTag.Count -eq 1 -and $imageTag.Count -eq 1 -and $provenanceTag.Count -eq 1 -and $provenanceRun.Count -eq 1 -and $baselineTag.Count -eq 3) "$($publishTag.Count), $($provenanceTag.Count), $($provenanceRun.Count), $($baselineTag.Count)"

    $tagCases = [ordered]@{
        'v1.2.3'             = 'v1.2.3'
        'v1.2.3-rc.1'        = 'v1.2.3-rc.1'
        'other digits'       = "v$([char]0x0661).2.3"
        'a final line break' = "v1.2.3$([char]10)"
        'a capital V'        = 'V1.2.3'
        'the Kelvin sign'    = "v1.2.3-$([char]0x212A)"
    }
    foreach ($file in 'publish.yml', 'publish-image.yml.jinja', 'release-provenance.yml') {
        $lines = @(switch ($file) { 'publish.yml' { $publishTag } 'publish-image.yml.jinja' { $imageTag } default { $provenanceTag } })
        $wrong = foreach ($case in $tagCases.Keys) {
            $result = Invoke-StepLine ($lines + '"matched=$($Matches[1])"') @{ TAG = $tagCases[$case] }
            $ok = switch ($case) {
                'v1.2.3' { $result.Code -eq 0 -and ($result.Output -split "`n") -contains 'matched=1.2.3' }
                'v1.2.3-rc.1' { $result.Code -eq 0 -and ($result.Output -split "`n") -contains 'matched=1.2.3-rc.1' }
                default { $result.Code -ne 0 }
            }
            if (-not $ok) { $case }
        }
        Check "tag check: $file accepts v1.2.3 and v1.2.3-rc.1 and refuses other digits, a final line break, a capital V and the Kelvin sign" (-not $wrong) (@($wrong) -join ', ')
    }

    $runCases = [ordered]@{ '4242' = $true; "4$([char]0x0662)" = $false; "4242$([char]10)" = $false; '42a' = $false }
    $wrong = foreach ($id in $runCases.Keys) {
        $result = Invoke-StepLine $provenanceRun @{ RUN_ID = $id }
        if (($result.Code -eq 0) -ne $runCases[$id]) { "run id $($id.Length) characters: code $($result.Code)" }
    }
    Check 'tag check: release-provenance.yml accepts a run id of ASCII digits only' (-not $wrong) (@($wrong) -join ', ')

    $wrong = foreach ($case in $tagCases.Keys) {
        $result = Invoke-StepLine $baselineTag @{ TAG = $tagCases[$case] }
        $ok = switch ($case) {
            'v1.2.3' { $result.Code -eq 0 -and $result.GitHubOutput.Trim() -eq 'version=1.2.3' }
            'v1.2.3-rc.1' { $result.Code -eq 0 -and -not $result.GitHubOutput.Trim() -and $result.Summary.Contains('is a prerelease') }
            default { $result.Code -ne 0 }
        }
        if (-not $ok) { $case }
    }
    Check 'tag check: raise-baseline.yml reads v1.2.3 as 1.2.3, calls v1.2.3-rc.1 a prerelease and refuses the rest' (-not $wrong) (@($wrong) -join ', ')

    # The target step of release.yml and tag-release.yml, run where a stand-in Publish-Release.ps1 sits at the path each
    # calls: it exits with FIND_TEST_EXIT, or prints a commit when that is 0 (#761).
    $findStub = Join-Path $temp 'find-stub'
    $stubScript = 'if ($env:FIND_TEST_EXIT -ne ''0'') { exit [int]$env:FIND_TEST_EXIT }; ''0123456789abcdef0123456789abcdef01234567'''
    foreach ($folder in 'template/.template', '.template') {
        New-Item -ItemType Directory -Path (Join-Path $findStub $folder) -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $findStub "$folder/Publish-Release.ps1") -Encoding utf8NoBOM -Value $stubScript
    }
    foreach ($pair in ([ordered]@{ 'release.yml' = $workflow; 'tag-release.yml' = $templateWorkflow }).GetEnumerator()) {
        $lines = @($pair.Value -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_.StartsWith('$target = if ($env:EVENT') -or $_.StartsWith('if ($LASTEXITCODE) { throw "Publish-Release.ps1 -Find') -or $_.StartsWith('"target=$target"') })
        $run = @("Set-Location -LiteralPath '$findStub'") + $lines
        $failed = Invoke-StepLine $run @{ EVENT = 'schedule'; GITHUB_SHA = 'feedc0de'; FIND_TEST_EXIT = '3' }
        $found = Invoke-StepLine $run @{ EVENT = 'schedule'; GITHUB_SHA = 'feedc0de'; FIND_TEST_EXIT = '0' }
        $pushed = Invoke-StepLine $run @{ EVENT = 'push'; GITHUB_SHA = 'feedc0de'; FIND_TEST_EXIT = '3' }
        $detail = "lines: $($lines.Count); failed: $($failed.Code) $($failed.Output) $($failed.GitHubOutput); found: $($found.Code) $($found.GitHubOutput); push: $($pushed.Code) $($pushed.GitHubOutput)"
        Check "$($pair.Key)'s target step fails naming the exit code, before it writes target=, when Publish-Release.ps1 -Find exits non-zero, and writes the commit it finds or a push's own (#761)" ($lines.Count -eq 3 -and $failed.Code -ne 0 -and $failed.Output.Contains('Publish-Release.ps1 -Find failed with exit code 3.') -and -not $failed.GitHubOutput.Trim() -and $found.Code -eq 0 -and $found.GitHubOutput.Trim() -eq 'target=0123456789abcdef0123456789abcdef01234567' -and $pushed.Code -eq 0 -and $pushed.GitHubOutput.Trim() -eq 'target=feedc0de') $detail
    }

    # raise-baseline.yml's issue step, from finding the open issue to the summary line, run in a pwsh process of its own.
    $baselineLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'raise-baseline.yml') | ForEach-Object { $_.Trim() })
    $first = [Array]::FindIndex($baselineLines, [Predicate[string]] { param($l) $l.StartsWith('if ($open.Count)') })
    $last = [Array]::FindIndex($baselineLines, [Predicate[string]] { param($l) $l.StartsWith('"Issue #$number links') })
    $issueStep = if ($first -ge 0 -and $last -gt $first) { @($baselineLines[$first..$last]) } else { @() }
    Check 'issue step: raise-baseline.yml has the lines this test runs, the type call among them' ($issueStep.Count -gt 0 -and @($issueStep | Where-Object { $_.Contains('-f type=Task') }).Count -eq 1) "lines: $($issueStep.Count)"
    # A stand-in for gh that logs every call: `issue create` prints the new issue's URL, `api -X PATCH .../issues/<n>
    # -f type=Task` sets the type or, with RAISE_BASELINE_TEST_TYPE_ERROR set, writes gh's refusal to stderr and exits 1,
    # and `issue edit` succeeds. RAISE_BASELINE_TEST_FAIL set to `create` or `edit` makes that call exit 1.
    $issueGh = Join-Path $temp 'issue-gh.ps1'
    $issueLog = Join-Path $temp 'issue-gh.log'
    Set-Content -LiteralPath $issueGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:RAISE_BASELINE_TEST_LOG -Value ($args -join ' ')
if ($args[0] -eq 'issue' -and $args[1] -eq $env:RAISE_BASELINE_TEST_FAIL) { exit 1 }
if ($args[0] -eq 'issue' -and $args[1] -eq 'create') { 'https://github.com/owner/repo/issues/42'; exit 0 }
if ($args[0] -eq 'api' -and $args[1] -eq '-X' -and $args[2] -eq 'PATCH') {
    if ($env:RAISE_BASELINE_TEST_TYPE_ERROR) { [Console]::Error.WriteLine('gh: Issue type Task not found (HTTP 422)'); exit 1 }
    exit 0
}
if ($args[0] -eq 'issue' -and $args[1] -eq 'edit') { exit 0 }
exit 2
'@
    function Invoke-IssueStep([string]$Open, [hashtable]$Extra = @{}) {
        if (Test-Path -LiteralPath $issueLog) { Remove-Item -LiteralPath $issueLog }
        $prelude = @(
            "function gh { & pwsh -NoProfile -File '$issueGh' @args }"
            "`$open = @($Open)"
            "`$branch = 'baseline-1.2.3'; `$title = 'Raise the package validation baseline to 1.2.3'; `$body = 'Raises it.'"
            "`$issueTitle = 'Open the pull request that raises the package validation baseline to 1.2.3'"
        )
        $variables = @{ GH_REPO = 'owner/repo'; GITHUB_SERVER_URL = 'https://github.com'; DEFAULT_BRANCH = 'main'; VERSION = '1.2.3'; RAISE_BASELINE_TEST_LOG = $issueLog; RAISE_BASELINE_TEST_TYPE_ERROR = ''; RAISE_BASELINE_TEST_FAIL = '' }
        foreach ($name in $Extra.Keys) { $variables[$name] = $Extra[$name] }
        $result = Invoke-StepLine ($prelude + $issueStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $issueLog) { Get-Content -LiteralPath $issueLog })
        $result
    }

    $typed = Invoke-IssueStep ''
    $detail = "exit $($typed.Code); calls: $($typed.Calls -join ' | '); output: $($typed.Output)"
    Check 'issue step: a new issue gets the type Task, no warning, and its pull request link' ($typed.Code -eq 0 -and $typed.Calls -contains 'api -X PATCH repos/owner/repo/issues/42 -f type=Task' -and @($typed.Calls | Where-Object { $_.StartsWith('issue edit 42 --body') }).Count -eq 1 -and -not $typed.Output.Contains('::warning::') -and $typed.Summary.Contains('Issue #42 links the pull request from baseline-1.2.3.')) $detail

    $refused = Invoke-IssueStep '' @{ RAISE_BASELINE_TEST_TYPE_ERROR = '1' }
    $detail = "exit $($refused.Code); calls: $($refused.Calls -join ' | '); output: $($refused.Output)"
    Check 'issue step: a refused type warns with gh''s message, still links the pull request and exits 0' ($refused.Code -eq 0 -and $refused.Output.Contains("::warning::Couldn't give issue #42 the type Task (gh api exited with code 1: gh: Issue type Task not found (HTTP 422)); it is filed without a type.") -and @($refused.Calls | Where-Object { $_.StartsWith('issue edit 42 --body') }).Count -eq 1 -and $refused.Summary.Contains('Issue #42 links the pull request from baseline-1.2.3.')) $detail

    foreach ($call in 'create', 'edit') {
        $failed = Invoke-IssueStep '' @{ RAISE_BASELINE_TEST_FAIL = $call }
        $detail = "exit $($failed.Code); calls: $($failed.Calls -join ' | '); output: $($failed.Output)"
        Check "issue step: a failed gh issue $call stops the step with its exit code and writes no summary line" ($failed.Code -ne 0 -and $failed.Output.Contains("gh issue $call failed with exit code 1.") -and -not $failed.Summary.Contains('links the pull request')) $detail
    }

    $reused = Invoke-IssueStep "[pscustomobject]@{ number = 7; title = 'Open the pull request that raises the package validation baseline to 1.2.3' }"
    $detail = "exit $($reused.Code); calls: $($reused.Calls -join ' | ')"
    Check 'issue step: an open issue from an earlier run is reused, with no new issue and no type call' ($reused.Code -eq 0 -and -not @($reused.Calls | Where-Object { $_.StartsWith('issue create') -or $_.StartsWith('api ') }).Count -and @($reused.Calls | Where-Object { $_.StartsWith('issue edit 7 --body') }).Count -eq 1) $detail

    # raise-baseline.yml's retirement of earlier raises, from its prefix line to the end of the file, run in a pwsh
    # process of its own with stand-ins for gh and git: a raise to 1.2.3 finds issues for 1.2.1, 1.2.2, 1.3.0 and
    # 1.2.x, and branches for 1.0.9, 1.2.1, 1.2.2 and 1.3.0, where 1.2.2's branch has an open pull request.
    $retireFirst = [Array]::FindIndex($baselineLines, [Predicate[string]] { param($l) $l.StartsWith('$prefix = ''Open the pull request that raises') })
    $retireStep = if ($retireFirst -ge 0) { @($baselineLines[$retireFirst..($baselineLines.Count - 1)]) } else { @() }
    $retireGh = Join-Path $temp 'retire-gh.ps1'
    $retireGit = Join-Path $temp 'retire-git.ps1'
    $retireLog = Join-Path $temp 'retire.log'
    Set-Content -LiteralPath $retireGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:RAISE_BASELINE_TEST_LOG -Value ('gh ' + ($args -join ' '))
$p = 'Open the pull request that raises the package validation baseline to '
if ($args[0] -eq 'issue' -and $args[1] -eq 'list') { ConvertTo-Json -Compress -InputObject @(@{ number = 3; title = "${p}1.2.1" }, @{ number = 4; title = "${p}1.2.2" }, @{ number = 5; title = "${p}1.3.0" }, @{ number = 6; title = "${p}1.2.x" }); exit 0 }
if ($args[0] -eq 'pr' -and $args[1] -eq 'list') { if ($args -contains 'baseline-1.2.2') { '[{"number":9}]' } else { '[]' }; exit 0 }
if ($args[0] -eq 'issue' -and $args[1] -eq 'close') { exit 0 }
exit 2
'@
    Set-Content -LiteralPath $retireGit -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:RAISE_BASELINE_TEST_LOG -Value ('git ' + ($args -join ' '))
if ($args -contains 'ls-remote') { foreach ($v in '1.0.9', '1.2.1', '1.2.2', '1.3.0') { "0123456`trefs/heads/baseline-$v" } }
exit 0
'@
    if (Test-Path -LiteralPath $retireLog) { Remove-Item -LiteralPath $retireLog }
    $retirePrelude = @(
        "function gh { & pwsh -NoProfile -File '$retireGh' @args }"
        "function git { & pwsh -NoProfile -File '$retireGit' @args }"
        "`$number = 42; `$auth = 'eA=='"
    )
    $retired = Invoke-StepLine ($retirePrelude + $retireStep) @{ VERSION = '1.2.3'; RAISE_BASELINE_TEST_LOG = $retireLog }
    $retireCalls = @(if (Test-Path -LiteralPath $retireLog) { Get-Content -LiteralPath $retireLog })
    $closed = @($retireCalls | Where-Object { $_.StartsWith('gh issue close ') })
    $deleted = @($retireCalls | Where-Object { $_ -match ' push origin --delete (\S+)$' } | ForEach-Object { ($_ -split ' ')[-1] } | Sort-Object)
    $detail = "exit $($retired.Code); calls: $($retireCalls -join ' | '); output: $($retired.Output); summary: $($retired.Summary)"
    Check 'retire step: a new raise closes the open issue of each earlier raise whose branch has no open pull request, naming the new issue, and deletes its branch, leaving a later raise and one with an open pull request alone' ($retireStep.Count -gt 0 -and $retired.Code -eq 0 -and $closed.Count -eq 1 -and $closed[0].StartsWith('gh issue close 3 --comment Replaced by #42,') -and ($deleted -join ',') -eq 'baseline-1.0.9,baseline-1.2.1' -and $retired.Summary.Contains('baseline-1.2.2 keeps its issue and branch')) $detail

    $work = New-Clone 'full' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    $run = Invoke-Publish $work
    Check 'a new version: the script exits 0' ($run.Code -eq 0) $run.Output
    Check 'a new version: origin gets the tag v0.2.0' ((Get-OriginTag $work) -ccontains 'v0.2.0') ((Get-OriginTag $work) -join ', ')
    Check 'a new version: the tag is annotated and names the commit' ((& git -C $work cat-file -t 'refs/tags/v0.2.0') -eq 'tag' -and (& git -C $work rev-parse 'v0.2.0^{commit}') -eq $head)
    Check 'a new version: without -Sign the tag carries no signature' (-not ((& git -C $work cat-file -p 'refs/tags/v0.2.0') -join "`n").Contains('-----BEGIN')) ''
    $notesPath = Join-Path $releases 'v0.2.0'
    $notes = if (Test-Path -LiteralPath $notesPath) { (Get-Content -Raw -LiteralPath $notesPath).Trim() } else { '' }
    Check 'a new version: the release has the section without its heading or the link references' ($notes -eq "### Added`n`n- The second thing.") $notes
    Check 'a new version: the release is named with the version and created once' ((@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f tag_name=v0\.2\.0 -f name=v0\.2\.0 -F body=@').Count -eq 1) ((Get-Calls) -join ' | ')
    Check 'no publish.yml: it starts nothing' (-not (@(Get-Calls) -match 'dispatches')) ((Get-Calls) -join ' | ')

    $run = Invoke-Publish $work
    Check 'a second run: it exits 0 and publishes nothing' ($run.Code -eq 0 -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) ((Get-Calls) -join ' | ')
    Check 'a second run: it says both are there' ($run.Output -match 'has the tag v0\.2\.0 already' -and $run.Output -match 'has the release v0\.2\.0 already') $run.Output

    Remove-Item -LiteralPath $notesPath
    $run = Invoke-Publish $work
    Check 'a tag without its release: it publishes only the release' ($run.Code -eq 0 -and (Test-Path -LiteralPath $notesPath) -and $run.Output -match 'has the tag v0\.2\.0 already') $run.Output

    $work = New-Clone 'newer' '- release: tag+release'
    & git -C $work tag v0.3.0
    & git -C $work push -q origin refs/tags/v0.3.0 2>$null
    $run = Invoke-Publish $work
    Check 'a newer version tag on origin: it tags and publishes nothing' ($run.Code -eq 0 -and -not ((Get-OriginTag $work) -ccontains 'v0.2.0') -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases')) $run.Output

    $work = New-Clone 'tag-only' '- release: tag'
    $run = Invoke-Publish $work
    Check 'release: tag: it pushes the tag and publishes no release' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.2.0' -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases')) $run.Output

    $work = New-Clone 'other-digits' '- release: tag+release' $changelog.Replace('## [0.2.0] - 2026-11-08', "## [$([char]0x0661).3.0] - 2026-11-15")
    $run = Invoke-Publish $work
    Check 'a release heading in other digits: it tags nothing and says the release isn''t a release version such as 1.2.3' ($run.Code -eq 0 -and $run.Output -match 'isn''t a release version such as 1\.2\.3' -and -not (Get-OriginTag $work)) $run.Output

    $work = New-Clone 'prerelease-heading' '- release: tag+release' $changelog.Replace('## [0.2.0] - 2026-11-08', '## [0.2.0-alpha] - 2026-12-02')
    $run = Invoke-Publish $work
    Check 'a release heading with a prerelease label: it tags nothing and says the release isn''t a release version such as 1.2.3' ($run.Code -eq 0 -and $run.Output -match 'isn''t a release version such as 1\.2\.3' -and $run.Output -match 'prerelease label' -and -not (Get-OriginTag $work)) $run.Output

    $work = New-Clone 'signed' '- release: tag+release'
    # A stand-in for the signing program: it reads the tag's text, reports a signature on Git's status file descriptor and prints one.
    $signer = Join-Path $temp 'fake-sign'
    $signerLines = @(
        '#!/bin/sh',
        'cat >/dev/null',
        "printf '\n[GNUPG:] SIG_CREATED \n' >&2",
        "printf '%s\n' '-----BEGIN SIGNED MESSAGE-----' 'c3RhbmQtaW4=' '-----END SIGNED MESSAGE-----'"
    )
    [IO.File]::WriteAllText($signer, (($signerLines -join "`n") + "`n"), [Text.UTF8Encoding]::new($false))
    if (-not $IsWindows) { & chmod +x $signer }
    & git -C $work config gpg.format x509
    & git -C $work config gpg.x509.program ($signer -replace '\\', '/')
    $run = Invoke-Publish $work @('-Sign')
    Check '-Sign: the script exits 0' ($run.Code -eq 0) $run.Output
    Check '-Sign: origin gets the tag v0.2.0' ((Get-OriginTag $work) -ccontains 'v0.2.0') ((Get-OriginTag $work) -join ', ')
    Check '-Sign: the tag holds the signature' (((& git -C $work cat-file -p 'refs/tags/v0.2.0') -join "`n").Contains('-----BEGIN SIGNED MESSAGE-----')) ((& git -C $work cat-file -p 'refs/tags/v0.2.0') -join "`n")

    foreach ($case in @(
            @{ Name = 'release: none'; Landing = '- release: none' },
            @{ Name = 'no release line'; Landing = '- integrate: pull-request' })) {
        $work = New-Clone ($case.Name -replace '[^a-z]', '') $case.Landing
        $run = Invoke-Publish $work
        Check "$($case.Name): it tags and publishes nothing" ($run.Code -eq 0 -and -not (Get-OriginTag $work).Count -and -not (Get-Calls).Count) $run.Output
    }

    $work = New-Clone 'no-prefix' '- release: tag+release' ($changelog -replace '0\.2\.0', '1.1.0')
    & git -C $work tag 1.0.0
    & git -C $work push -q origin refs/tags/1.0.0 2>$null
    $run = Invoke-Publish $work
    Check 'version tags without a v: it tags 1.1.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains '1.1.0') ((Get-OriginTag $work) -join ', ')

    $work = New-Clone 'no-prefix-other-digits' '- release: tag+release' ($changelog -replace '0\.2\.0', '1.1.0')
    & git -C $work tag 1.0.0
    & git -C $work tag "v$([char]0x0661).0.0"
    & git -C $work push -q origin refs/tags/1.0.0 "refs/tags/v$([char]0x0661).0.0" 2>$null
    $run = Invoke-Publish $work
    Check 'version tags without a v beside a tag in other digits: it tags 1.1.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains '1.1.0' -and -not ((Get-OriginTag $work) -ccontains 'v1.1.0')) $run.Output

    $work = New-Clone 'what-if' '- release: tag+release'
    $run = Invoke-Publish $work @('-WhatIf')
    Check '-WhatIf: it pushes and publishes nothing' ($run.Code -eq 0 -and -not (Get-OriginTag $work).Count -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f') -and -not (& git -C $work tag --list)) $run.Output

    $work = New-Clone 'workflow-refusal' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-PushRefusal 'workflow-refusal' 'refusing to allow a GitHub App to create or update workflow `.github/workflows/codeql.yml` without `workflows` permission'
    $run = Invoke-Publish $work
    $flat = Get-Flat $run.Output
    Check 'a tag push GitHub refuses over a workflow file: it fails naming the file and the commands that finish the release (#653)' ($run.Code -ne 0 -and $flat.Contains((Get-Flat 'GitHub refused the tag v0.2.0')) -and $flat.Contains('.github/workflows/codeql.yml') -and $flat.Contains((Get-Flat "git tag -a v0.2.0 -m v0.2.0 $head")) -and $flat.Contains((Get-Flat 'git push origin refs/tags/v0.2.0')) -and $flat.Contains((Get-Flat 'Re-run failed jobs')) -and $flat.Contains('/ship-plan') -and -not $flat.Contains((Get-Flat 'That tag is unsigned'))) $run.Output
    Check 'a tag push GitHub refuses over a workflow file: it leaves no tag and publishes nothing (#653)' ($run.Code -ne 0 -and -not (& git -C $work tag --list) -and -not (Get-OriginTag $work).Count -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) $run.Output

    $work = New-Clone 'workflow-refusal-signed' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    & git -C $work config gpg.format x509
    & git -C $work config gpg.x509.program ($signer -replace '\\', '/')
    Set-PushRefusal 'workflow-refusal-signed' 'refusing to allow a GitHub App to create or update workflow `.github/workflows/codeql.yml` without `workflows` permission'
    $run = Invoke-Publish $work @('-Sign')
    $flat = Get-Flat $run.Output
    Check 'a tag push GitHub refuses over a workflow file in a run that signs: it says the tag it gives is unsigned (#653)' ($run.Code -ne 0 -and $flat.Contains((Get-Flat 'That tag is unsigned, though this run would have signed it.')) -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'workflow-refusal-unnamed' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-PushRefusal 'workflow-refusal-unnamed' 'refusing to allow a GitHub App to create or update workflow without workflows permission'
    $run = Invoke-Publish $work
    $flat = Get-Flat $run.Output
    Check 'a tag push GitHub refuses over a workflow file it doesn''t name: it says a workflow file and still gives the commands (#653)' ($run.Code -ne 0 -and $flat.Contains((Get-Flat 'changes a workflow file')) -and $flat.Contains((Get-Flat 'git push origin refs/tags/v0.2.0')) -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'other-refusal' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-PushRefusal 'other-refusal' 'denied by a test hook'
    $run = Invoke-Publish $work
    $flat = Get-Flat $run.Output
    Check 'a tag push refused for another reason: it fails with git''s output and no workflow-file advice (#653)' ($run.Code -ne 0 -and $flat.Contains((Get-Flat 'Pushing the tag v0.2.0 to origin failed')) -and $flat.Contains('deniedbyatesthook') -and -not $flat.Contains((Get-Flat 'Re-run failed jobs'))) $run.Output

    $work = New-Clone 'lookup-error' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR }
    Check 'a release lookup that fails other than 404: it fails with gh''s message and publishes nothing' ($run.Code -ne 0 -and $run.Output -match 'HTTP 401' -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) $run.Output

    $work = New-Clone 'bad-policy' '- release: always'
    $run = Invoke-Publish $work
    Check 'an unknown release value: it fails and names it' ($run.Code -ne 0 -and $run.Output -match 'release: always') $run.Output

    $policyCases = @(
        @{ Landing = '- release: tag+release'; Want = 'tag+release' },
        @{ Landing = '- release: tag'; Want = 'tag' },
        @{ Landing = '- release: none'; Want = 'none' },
        @{ Landing = '- integrate: pull-request'; Want = 'none' })
    for ($i = 0; $i -lt $policyCases.Count; $i++) {
        $case = $policyCases[$i]
        $work = New-Clone "policy-$i" $case.Landing
        $run = Invoke-Publish $work @('-Policy')
        Check "-Policy prints $($case.Want) for '$($case.Landing)', tags nothing and calls no gh" ($run.Code -eq 0 -and $run.Output.Trim() -ceq $case.Want -and -not (Get-OriginTag $work).Count -and -not (Get-Calls).Count) $run.Output
    }
    $work = New-Clone 'policy-no-agents' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $work 'AGENTS.md')
    $run = Invoke-Publish $work @('-Policy')
    Check '-Policy prints none without AGENTS.md' ($run.Code -eq 0 -and $run.Output.Trim() -ceq 'none') $run.Output
    $work = New-Clone 'policy-bad' '- release: always'
    $run = Invoke-Publish $work @('-Policy')
    Check '-Policy fails on an unknown release value and names it' ($run.Code -ne 0 -and $run.Output -match 'release: always') $run.Output

    $untrackedLanding = "- release: tag+release`n- pre-release: untracked"
    $untrackedChangelog = "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- The product does a thing.`n"
    $body030 = "Summary.`n`nRelease: v0.3.0`nCloses #5"

    $work = New-Clone 'untracked-release' $untrackedLanding $untrackedChangelog
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    Set-Pulls $head $body030
    $run = Invoke-Publish $work
    Check 'pre-release: untracked with a Release: line: it tags the merged commit with v0.3.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.3.0' -and (& git -C $work cat-file -t 'refs/tags/v0.3.0') -eq 'tag' -and (& git -C $work rev-parse 'v0.3.0^{commit}') -eq $head) $run.Output
    $notesPath = Join-Path $releases 'v0.3.0'
    $notes = if (Test-Path -LiteralPath $notesPath) { (Get-Content -Raw -LiteralPath $notesPath).Trim() } else { '' }
    Check 'pre-release: untracked with a Release: line: the release notes are the [Unreleased] section' ($notes -eq "### Added`n`n- The product does a thing.") $notes

    $work = New-Clone 'untracked-other-pull' $untrackedLanding $untrackedChangelog
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    Set-Pulls ('0' * 40) $body030
    $run = Invoke-Publish $work
    Check 'pre-release: untracked, another commit''s pull request: it tags and publishes nothing' ($run.Code -eq 0 -and -not (Get-OriginTag $work).Count -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) $run.Output

    $work = New-Clone 'untracked-no-line' $untrackedLanding $untrackedChangelog
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    Set-Pulls $head "Summary.`n`nCloses #5"
    $run = Invoke-Publish $work
    Check 'pre-release: untracked, no Release: line: it tags and publishes nothing' ($run.Code -eq 0 -and -not (Get-OriginTag $work).Count -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) $run.Output

    $work = New-Clone 'line-agrees' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-Pulls $head "Summary.`n`nRelease: v0.2.0`nCloses #5"
    $run = Invoke-Publish $work
    Check 'a Release: line that agrees with the changelog: it tags v0.2.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.2.0') $run.Output

    $work = New-Clone 'line-disagrees' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-Pulls $head $body030
    $run = Invoke-Publish $work
    Check 'a Release: line that disagrees with the changelog: it fails, names both versions and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'v0\.3\.0' -and $run.Output -match '0\.2\.0' -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'line-other-digits' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-Pulls $head "Summary.`n`nRelease: v$([char]0x0661).3.0`nCloses #5"
    $run = Invoke-Publish $work
    Check 'a Release: line in other digits is no version: it tags the changelog''s v0.2.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.2.0') $run.Output

    $work = New-Clone 'line-prerelease-label' '- release: tag+release'
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    Set-Pulls $head "Summary.`n`nRelease: v0.2.0-alpha`nCloses #5"
    $run = Invoke-Publish $work
    Check 'a Release: line with a prerelease label: it fails, names the label and ADR-0075, and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'v0\.2\.0-alpha' -and $run.Output -match 'ADR-0075' -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'version-file-disagrees' '- release: tag+release' -Files @{ 'version.json' = '{ "version": "0.1.0" }' }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'a version.json that disagrees with the changelog: it fails, names both versions and tags nothing' ($run.Code -ne 0 -and $run.Output -match '0\.1\.0' -and $run.Output -match '0\.2\.0' -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'version-file-label' '- release: tag+release' -Files @{ 'version.json' = '{ "version": "0.2.0-alpha" }' }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'a version.json with a prerelease label: it fails naming ADR-0075 and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'ADR-0075' -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'version-file-agrees' '- release: tag+release' -Files @{ 'version.json' = '{ "version": "0.2.0" }' }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'a version.json that agrees with the changelog: it tags v0.2.0' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.2.0') $run.Output

    $work = New-Clone 'version-file-unreadable' '- release: tag+release' -Files @{ 'version.json' = 'not json' }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'a version.json that isn''t JSON: it fails and tags nothing' ($run.Code -ne 0 -and -not (Get-OriginTag $work).Count) $run.Output

    $work = New-Clone 'pulls-error' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_PULLS_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_PULLS_ERROR }
    Check 'a pull request lookup that fails: it fails with gh''s message and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'HTTP 500' -and -not (Get-OriginTag $work).Count) $run.Output

    $publishWith = "name: Publish packages`non:`n  release:`n    types: [published]`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n        type: string`njobs: {}`n"
    $publishWithout = "name: Publish packages`non:`n  release:`n    types: [published]`njobs: {}`n"

    $work = New-Clone 'publish-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish.yml with workflow_dispatch: it starts publish.yml once, on the tag, with the tag as input' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))
    $run = Invoke-Publish $work
    Check 'publish.yml with workflow_dispatch: a second run starts nothing' ($run.Code -eq 0 -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    # A re-run of the job after its dispatch failed, which GitHub numbers as a later attempt: it starts each publishing
    # workflow that has no run on the tag, once.
    $work = New-Clone 'publish-dispatch-rerun' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'runs.log') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR = '1'
    try { $failed = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR }
    $rerun = Invoke-Publish $work -Attempt '2'
    $rerunCalls = @(Get-Calls)
    $again = Invoke-Publish $work -Attempt '3'
    Check 'publish.yml whose dispatch failed: a re-run of the job starts it once, and a later attempt starts nothing' ($failed.Code -ne 0 -and $rerun.Code -eq 0 -and @($rerunCalls -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish\.yml/dispatches -f ref=v0\.2\.0').Count -eq 1 -and $again.Code -eq 0 -and -not (@(Get-Calls) -match 'dispatches')) ($rerun.Output + ' | ' + ($rerunCalls -join ' | ') + ' | ' + $again.Output)
    $env:PUBLISH_RELEASE_TEST_RUNS_ERROR = '1'
    try { $broken = Invoke-Publish $work -Attempt '4' } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_RUNS_ERROR }
    Check 'publish.yml on a re-run whose read of its runs fails: it fails with gh''s message and starts nothing' ($broken.Code -ne 0 -and $broken.Output -match 'HTTP 500' -and -not (@(Get-Calls) -match 'dispatches')) $broken.Output

    # A merged pull request without a Release: line, such as a plan's that changes nothing a release ships, after the newest section's release: it tags nothing, publishes nothing and starts nothing (#439).
    $work = New-Clone 'no-release-line' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $null = Invoke-Publish $work
    Set-Content -LiteralPath (Join-Path $work 'CHANGELOG.md') -Encoding utf8NoBOM -Value ($changelog -replace '(?m)^## \[Unreleased\]\r?$', "## [Unreleased]`n`n### Changed`n`n- The site's pages read better.")
    & git -C $work commit -q -am 'Change only the site'
    & git -C $work push -q origin HEAD:refs/heads/main 2>$null
    $head = (& git -C $work rev-parse HEAD)
    Set-Pulls $head "Summary.`n`nCloses #5"
    $run = Invoke-Publish $work
    Check 'a pull request without a Release: line after the newest section''s release: it tags nothing, publishes nothing and starts nothing (#439)' ($run.Code -eq 0 -and @(Get-OriginTag $work).Count -eq 1 -and (& git -C $work rev-parse 'v0.2.0^{commit}') -ne $head -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f|dispatches') -and $run.Output -match 'has the tag v0\.2\.0 already' -and $run.Output -match 'has the release v0\.2\.0 already') ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'publish-no-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWithout }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish.yml without workflow_dispatch: it publishes the release, then fails and names the trigger' ($run.Code -ne 0 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and $run.Output -match 'workflow_dispatch' -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $publisherAnswers = "nuget_publisher: .github/workflows/main.yml`n"
    $mainNoInputs = "name: Release`non:`n  release:`n    types: [published]`n  workflow_dispatch:`njobs: {}`n"

    $work = New-Clone 'publisher-dispatch' '- release: tag+release' -Files @{ '.copier-answers.yml' = $publisherAnswers; '.github/workflows/main.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'nuget_publisher with a tag input: it starts the workflow the answer names once, on the tag, with the tag as input, and not publish.yml' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/main\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0 --silent$').Count -eq 1 -and -not (@(Get-Calls) -match 'publish\.yml/dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'publisher-no-inputs' '- release: tag+release' -Files @{ '.copier-answers.yml' = $publisherAnswers; '.github/workflows/main.yml' = $mainNoInputs }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'nuget_publisher without a tag input: it starts the workflow once, on the tag, with no input' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/main\.yml/dispatches -f ref=v0\.2\.0 --silent$').Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'publisher-no-dispatch' '- release: tag+release' -Files @{ '.copier-answers.yml' = $publisherAnswers; '.github/workflows/main.yml' = $publishWithout }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'nuget_publisher without workflow_dispatch: it publishes the release, then fails and names the workflow, the answer and the trigger' ($run.Code -ne 0 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and $run.Output -match 'main\.yml' -and $run.Output -match 'nuget_publisher' -and $run.Output -match 'workflow_dispatch' -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'publisher-missing' '- release: tag+release' -Files @{ '.copier-answers.yml' = "nuget_publisher: .github/workflows/main.yml, .github/workflows/gone.yml`n"; '.github/workflows/main.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'nuget_publisher naming a missing workflow: it starts the one that exists, publishes the release, then fails and names the missing one and the answer' ($run.Code -ne 0 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and (@(Get-Calls) -match 'actions/workflows/main\.yml/dispatches').Count -eq 1 -and -not (@(Get-Calls) -match 'gone\.yml') -and $run.Output -match 'gone\.yml' -and $run.Output -match 'nuget_publisher' -and $run.Output -match 'doesn''t exist') ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $imageWith = $publishWith.Replace('Publish packages', 'Publish container image')
    $imageWithout = $publishWithout.Replace('Publish packages', 'Publish container image')

    $work = New-Clone 'image-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish-image.yml' = $imageWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish-image.yml with workflow_dispatch: it starts publish-image.yml once, on the tag, with the tag as input' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish-image\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))
    $run = Invoke-Publish $work
    Check 'publish-image.yml with workflow_dispatch: a second run starts nothing' ($run.Code -eq 0 -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'image-and-packages' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith; '.github/workflows/publish-image.yml' = $imageWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish.yml and publish-image.yml: it starts each once' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish-image\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'image-no-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish-image.yml' = $imageWithout }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish-image.yml without workflow_dispatch: it publishes the release, then fails and names the workflow and the trigger' ($run.Code -ne 0 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and $run.Output -match 'publish-image\.yml' -and $run.Output -match 'workflow_dispatch' -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $chartWith = $publishWith.Replace('Publish packages', 'Publish Helm charts')
    $chartWithout = $publishWithout.Replace('Publish packages', 'Publish Helm charts')

    $work = New-Clone 'chart-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish-chart.yml' = $chartWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish-chart.yml with workflow_dispatch and no publish-image.yml: it starts publish-chart.yml once, on the tag, with the tag as input' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish-chart\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'chart-after-image' '- release: tag+release' -Files @{ '.github/workflows/publish-image.yml' = $imageWith; '.github/workflows/publish-chart.yml' = $chartWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish-chart.yml beside publish-image.yml: it starts publish-image.yml only, which starts publish-chart.yml itself' ($run.Code -eq 0 -and (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/actions/workflows/publish-image\.yml/dispatches -f ref=v0\.2\.0 -f inputs\[tag\]=v0\.2\.0').Count -eq 1 -and -not (@(Get-Calls) -match 'publish-chart\.yml')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'chart-no-dispatch' '- release: tag+release' -Files @{ '.github/workflows/publish-chart.yml' = $chartWithout }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'publish-chart.yml without workflow_dispatch: it publishes the release, then fails and names the workflow and the trigger' ($run.Code -ne 0 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and $run.Output -match 'publish-chart\.yml' -and $run.Output -match 'workflow_dispatch' -and -not (@(Get-Calls) -match 'dispatches')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $notesChangelogBase = "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- The product does a thing.`n`n"
    $stopCases = @(
        @{ Name = 'pre-release: untracked, the release notes stop at the link reference definitions'; Dir = 'untracked-notes-links'; Changelog = $notesChangelogBase + "[unreleased]: https://example.com/compare/v0.2.0...HEAD`n" }
        @{ Name = 'pre-release: untracked, the release notes stop at the next ## heading'; Dir = 'untracked-notes-heading'; Changelog = $notesChangelogBase + "## Notes`n`n- Not part of the release.`n" }
    )
    foreach ($case in $stopCases) {
        $work = New-Clone $case.Dir $untrackedLanding $case.Changelog
        $head = (& git -C $work rev-parse HEAD)
        Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
        Set-Pulls $head $body030
        $run = Invoke-Publish $work
        $notesPath = Join-Path $releases 'v0.3.0'
        $notes = if (Test-Path -LiteralPath $notesPath) { (Get-Content -Raw -LiteralPath $notesPath).Trim() } else { '' }
        Check $case.Name ($run.Code -eq 0 -and $notes -eq "### Added`n`n- The product does a thing.") ($run.Output + ' | ' + $notes)
    }

    # GitHub refuses a release description longer than 125,000 characters; the stand-in does too (#728).
    $limitEntry = '- ' + ('x' * 124987)
    $longEntry = '- ' + ('x' * 124988)
    function Get-CallIndex([string]$Pattern) { $calls = @(Get-Calls); for ($i = 0; $i -lt $calls.Count; $i++) { if ($calls[$i] -match $Pattern) { return $i } }; -1 }
    function Get-ReleaseText([string]$Name) { $path = Join-Path $releases $Name; if (Test-Path -LiteralPath $path) { Get-Content -Raw -LiteralPath $path } else { '' } }

    $work = New-Clone 'body-at-limit' '- release: tag+release' $changelog.Replace('- The second thing.', $limitEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'release notes of exactly 125,000 characters: it publishes them unchanged, with no draft and no attachment (#728)' ($run.Code -eq 0 -and (Get-ReleaseText 'v0.2.0') -ceq "### Added`n`n$limitEntry" -and -not (@(Get-Calls) -match 'draft=true|uploads\.github\.com')) $run.Output

    $work = New-Clone 'body-too-long' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    $wantBody = 'The notes for v0.2.0 are longer than the 125,000 characters GitHub allows in a release''s description, so they are in [the 0.2.0 section of CHANGELOG.md at v0.2.0](https://github.com/owner/repo/blob/v0.2.0/CHANGELOG.md#020---2026-11-08) and in the attached release-notes-v0.2.0.md.'
    $drafted = Get-CallIndex '^api repos/\{owner\}/\{repo\}/releases -f tag_name=v0\.2\.0 -f name=v0\.2\.0 -F body=@.+ -F draft=true$'
    $attached = Get-CallIndex '^api --method POST -H Content-Type: text/markdown https://uploads\.github\.com/repos/owner/repo/releases/1/assets\?name=release-notes-v0\.2\.0\.md --input .+ --silent$'
    $published = Get-CallIndex '^api -X PATCH repos/\{owner\}/\{repo\}/releases/1 -F draft=false --silent$'
    Check 'release notes longer than 125,000 characters: it tags, drafts the release with a description that links the section at its tag, attaches the notes, then publishes it (#728)' ($run.Code -eq 0 -and (Get-OriginTag $work) -ccontains 'v0.2.0' -and (Get-ReleaseText 'v0.2.0') -ceq $wantBody -and (Get-ReleaseText 'release-notes-v0.2.0.md') -ceq "### Added`n`n$longEntry" -and $drafted -ge 0 -and $drafted -lt $attached -and $attached -lt $published) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'untracked-too-long' $untrackedLanding "# Changelog`n`n## [Unreleased]`n`n### Added`n`n$longEntry`n"
    $head = (& git -C $work rev-parse HEAD)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.3.0'), (Join-Path $releases 'v0.3.0.draft'), (Join-Path $releases 'release-notes-v0.3.0.md') -ErrorAction SilentlyContinue
    Set-Pulls $head $body030
    $run = Invoke-Publish $work
    Check 'pre-release: untracked, notes longer than 125,000 characters: the description links the [Unreleased] section at the tag (#728)' ($run.Code -eq 0 -and (Get-ReleaseText 'v0.3.0').Contains('[the Unreleased section of CHANGELOG.md at v0.3.0](https://github.com/owner/repo/blob/v0.3.0/CHANGELOG.md#unreleased)') -and (Get-ReleaseText 'release-notes-v0.3.0.md') -ceq "### Added`n`n$longEntry") $run.Output

    $work = New-Clone 'too-long-no-address' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_REPO_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_REPO_ERROR }
    $reads = @(Get-Calls | Where-Object { $_ -ceq 'api repos/{owner}/{repo} --jq .html_url' }).Count
    Check 'release notes longer than 125,000 characters when the repository''s address can''t be read in three reads: it fails and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'HTTP 500' -and $reads -eq 3 -and -not (Get-OriginTag $work).Count -and -not (@(Get-Calls) -match '^api repos/\{owner\}/\{repo\}/releases -f')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-address-503' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md'), (Join-Path $releases 'repo-failures') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_REPO_FAILURES = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_REPO_FAILURES }
    $reads = @(Get-Calls | Where-Object { $_ -ceq 'api repos/{owner}/{repo} --jq .html_url' }).Count
    Check 'release notes too long and the address read fails once with HTTP 503: it reads it again, tags and publishes' ($run.Code -eq 0 -and $reads -eq 2 -and (Get-OriginTag $work) -ccontains 'v0.2.0' -and (Get-ReleaseText 'v0.2.0') -ceq $wantBody) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-address-404' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_REPO_ERROR = '404'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_REPO_ERROR }
    $reads = @(Get-Calls | Where-Object { $_ -ceq 'api repos/{owner}/{repo} --jq .html_url' }).Count
    Check 'release notes too long and the address read fails with HTTP 404: it reads it once, fails and tags nothing' ($run.Code -ne 0 -and $run.Output -match 'HTTP 404' -and $reads -eq 1 -and -not (Get-OriginTag $work).Count) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    # Each other read of GitHub is made again after a 503, up to three reads: a merged pull request's, a release's and a
    # workflow's runs'.
    $workflowFile = @{ '.github/workflows/publish.yml' = "on:`n  workflow_dispatch:`n" }
    $retryCases = [ordered]@{
        'a merged pull request'          = @{ Pattern = '*/commits/*/pulls'; Attempt = '1' }
        'a release'                      = @{ Pattern = '*/releases/tags/*'; Attempt = '1' }
        'a workflow''s runs in a re-run' = @{ Pattern = '*/actions/workflows/*/runs[?]*'; Attempt = '2' }
    }
    foreach ($name in $retryCases.Keys) {
        $case = $retryCases[$name]
        $results = foreach ($failures503 in 2, 3) {
            $work = New-Clone "retry-$($name -replace '\W+', '-')-$failures503" '- release: tag+release' $changelog $workflowFile
            Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'runs.log'), (Join-Path $releases 'read-failures') -ErrorAction SilentlyContinue
            # A re-run reads the runs only of a release an earlier attempt published.
            if ($case.Attempt -ne '1') { $null = Invoke-Publish $work; Remove-Item -LiteralPath (Join-Path $releases 'runs.log') -ErrorAction SilentlyContinue }
            $env:PUBLISH_RELEASE_TEST_READ_FAILURES = "$($case.Pattern)=$failures503"
            try { $run = Invoke-Publish $work -Attempt $case.Attempt } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_READ_FAILURES }
            [pscustomobject]@{ Code = $run.Code; Output = $run.Output; Started = Test-Path -LiteralPath (Join-Path $releases 'runs.log'); Reads = @(Get-Calls | Where-Object { ($_ -split ' ')[1] -like $case.Pattern }).Count }
        }
        Check "retry: the read of $name that fails twice with HTTP 503 is made a third time, and one that fails three times stops the run" ($results[0].Code -eq 0 -and $results[0].Started -and $results[0].Reads -eq 3 -and $results[1].Code -ne 0 -and $results[1].Reads -eq 3 -and $results[1].Output -match 'HTTP 503') ($results | ConvertTo-Json -Compress)
    }
    $work = New-Clone 'retry-4xx' '- release: tag+release'
    Remove-Item -LiteralPath (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR }
    Check 'retry: a read that fails with a 4xx status is made once' ($run.Code -ne 0 -and $run.Output -match 'HTTP 401' -and @(Get-Calls | Where-Object { $_ -like '*/releases/tags/*' }).Count -eq 1) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-upload-error' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_UPLOAD_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_UPLOAD_ERROR }
    Check 'release notes longer than 125,000 characters whose attachment fails: it deletes the draft, publishes nothing and fails naming the file (#728)' ($run.Code -ne 0 -and $run.Output -match 'release-notes-v0\.2\.0\.md' -and (@(Get-Calls) -contains 'api -X DELETE repos/{owner}/{repo}/releases/1 --silent') -and -not (@(Get-Calls) -match '-X PATCH') -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0.draft'))) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-draft-error' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DRAFT_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DRAFT_ERROR }
    Check 'release notes longer than 125,000 characters whose draft can''t be made: it fails, uploads and publishes nothing (#728)' ($run.Code -ne 0 -and $run.Output -match 'Drafting the GitHub release v0\.2\.0 failed' -and -not (@(Get-Calls) -match 'uploads\.github\.com|-X PATCH|-X DELETE')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-draft-garbled' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DRAFT_GARBLED = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DRAFT_GARBLED }
    Check 'release notes longer than 125,000 characters whose draft answer isn''t a release: it fails, names the Releases page and uploads nothing (#728)' ($run.Code -ne 0 -and $run.Output -match 'Releases page' -and -not (@(Get-Calls) -match 'uploads\.github\.com|-X PATCH')) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-patch-error' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_PATCH_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_PATCH_ERROR }
    Check 'release notes longer than 125,000 characters whose publication fails: it deletes the draft and fails (#728)' ($run.Code -ne 0 -and $run.Output -match 'Publishing the draft release v0\.2\.0 failed' -and $run.Output -match 'The draft is deleted' -and (@(Get-Calls) -contains 'api -X DELETE repos/{owner}/{repo}/releases/1 --silent') -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0')) -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0.draft'))) ($run.Output + ' | ' + ((Get-Calls) -join ' | '))

    $work = New-Clone 'too-long-delete-error' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_UPLOAD_ERROR = '1'
    $env:PUBLISH_RELEASE_TEST_DELETE_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_UPLOAD_ERROR, Env:PUBLISH_RELEASE_TEST_DELETE_ERROR }
    Check 'release notes longer than 125,000 characters whose draft can''t be deleted after a failure: it fails and says to delete it on the Releases page (#728)' ($run.Code -ne 0 -and $run.Output -match 'failed too' -and $run.Output -match 'Releases page' -and $run.Output -notmatch 'The draft is deleted') $run.Output

    $work = New-Clone 'too-long-stderr-warning' '- release: tag+release' $changelog.Replace('- The second thing.', $longEntry)
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.2.0.draft'), (Join-Path $releases 'release-notes-v0.2.0.md') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_STDERR_WARNING = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_STDERR_WARNING }
    Check 'release notes longer than 125,000 characters when gh also warns on stderr: the warning stays out of the link and the draft''s answer (#728)' ($run.Code -eq 0 -and (Get-ReleaseText 'v0.2.0') -ceq $wantBody) ($run.Output + ' | ' + (Get-ReleaseText 'v0.2.0'))

    $work = New-Clone 'publish-dispatch-error' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR }
    $runReads = @(@(Get-Calls) -match '/actions/workflows/publish\.yml/runs').Count
    Check 'publish.yml start that fails: it fails and names publish.yml and the tag, once six looks found no run on it' ($run.Code -ne 0 -and $run.Output -match 'publish\.yml' -and $run.Output -match 'v0\.2\.0' -and $runReads -eq 6 -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0'))) "looks: $runReads; $($run.Output)"
    # GitHub can answer a dispatch with a 500 and start the run all the same, which the runs may show only a moment later.
    foreach ($case in @(@{ Mode = 'started'; Looks = 1 }, @{ Mode = 'late'; Looks = 3 })) {
        $work = New-Clone "publish-dispatch-$($case.Mode)" '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
        Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'runs.log'), (Join-Path $releases 'hidden-reads') -ErrorAction SilentlyContinue
        $env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR = $case.Mode
        try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR }
        $calls = @(Get-Calls)
        $looks = @($calls -match '/actions/workflows/publish\.yml/runs').Count
        Check "publish.yml start that fails but took effect ($($case.Mode)): it finds the run on the tag, passes and starts nothing again" ($run.Code -eq 0 -and $run.Output -match 'publish\.yml has a run on the tag v0\.2\.0' -and $looks -eq $case.Looks -and @($calls -match '/dispatches').Count -eq 1) "looks: $looks; $($run.Output)"
    }
    $work = New-Clone 'publish-dispatch-unread' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'runs.log') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR = '1'
    $env:PUBLISH_RELEASE_TEST_RUNS_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR, Env:PUBLISH_RELEASE_TEST_RUNS_ERROR }
    Check 'publish.yml start that fails with runs that can''t be read: it fails, says that is unknown and names the read' ($run.Code -ne 0 -and $run.Output -match 'started anyway is unknown' -and $run.Output -match 'tell whether publish\.yml ran') $run.Output

    $changelog030 = $changelog -replace '(?m)^## \[Unreleased\]\r?$', "## [Unreleased]`n`n## [0.3.0] - 2026-12-02`n`n### Fixed`n`n- The third thing."
    $body = "Summary.`n`nRelease: v0.3.0`nCloses #9"
    $createdCall = '^api repos/\{owner\}/\{repo\}/releases -f'

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-merge' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    Set-Pulls $merge $body
    $later = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work
    Check 'find: a release whose push never ran: it names the merge that landed it, not the default branch''s newest commit (#731)' ($find.Code -eq 0 -and $find.Found -eq $merge -and $merge -ne $later) "exit $($find.Code); found $($find.Found); merge $merge; later $later; $($find.Output)"
    Check 'find: it tags and publishes nothing itself (#731)' ($find.Code -eq 0 -and -not ((Get-OriginTag $work) -ccontains 'v0.3.0') -and -not (@(Get-Calls) -match $createdCall)) "$($find.Output) | $((Get-Calls) -join ' | ')"
    if ($find.Found) { & git -C $work checkout -q --detach $find.Found }
    $run = Invoke-Publish $work @('-Commit', $(if ($find.Found) { $find.Found } else { 'HEAD' }))
    & git -C $work checkout -q main
    Check 'find: the release job tags the commit it names: v0.3.0 is on the merge (#731)' ($run.Code -eq 0 -and $find.Found -and (& git -C $work rev-parse 'v0.3.0^{commit}') -eq $merge -and (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0'))) $run.Output
    $find = Invoke-Find $work
    Check 'find: a release tagged and published: it names no commit and changes nothing (#731)' ($find.Code -eq 0 -and -not $find.Found -and -not (@(Get-Calls) -match $createdCall)) "$($find.Output) | $((Get-Calls) -join ' | ')"
    Remove-Item -LiteralPath (Join-Path $releases 'v0.3.0')
    $find = Invoke-Find $work
    Check 'find: a tag without its release: it names the merge again (#731)' ($find.Code -eq 0 -and $find.Found -eq $merge) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-rebase' '- release: tag+release'
    $null = Invoke-Publish $work
    $first = Add-Change $work 'Add the 0.3.0 section' $changelog030
    $last = Add-Change $work 'Fix after the review'
    Set-Pulls $last $body
    $null = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work
    Check 'find: a pull request rebased onto main: it names the pull request''s last commit, not the one that added the section (#731)' ($find.Code -eq 0 -and $find.Found -eq $last -and $first -ne $last) "exit $($find.Code); found $($find.Found); first $first; last $last; $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-newer' '- release: tag+release'
    $null = Invoke-Publish $work
    $null = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    & git -C $work tag v0.4.0
    & git -C $work push -q origin refs/tags/v0.4.0 2>$null
    $find = Invoke-Find $work
    Check 'find: a newer version tag: it names no commit (#731)' ($find.Code -eq 0 -and -not $find.Found) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-none' '- release: none'
    $find = Invoke-Find $work
    Check 'find: release: none: it names no commit and calls nothing (#731)' ($find.Code -eq 0 -and -not $find.Found -and @(Get-Calls).Count -eq 0) "exit $($find.Code); found $($find.Found); $($find.Output) | $((Get-Calls) -join ' | ')"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-lookup-error' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    Set-Pulls $merge $body
    $null = Add-Change $work 'A later change' -Merge
    Remove-Item -LiteralPath (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    & git -C $work tag -a v0.3.0 -m v0.3.0 $merge
    $env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR = '1'
    try { $find = Invoke-Find $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR }
    Check 'find: a release lookup GitHub answers with another error than 404: it fails, names the error and names no commit (#731)' ($find.Code -ne 0 -and -not $find.Found -and $find.Output -match 'HTTP 401' -and -not ((Get-OriginTag $work) -ccontains 'v0.3.0')) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-pulls-error' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    Set-Pulls $merge $body
    $null = Add-Change $work 'A later change' -Merge
    Remove-Item -LiteralPath (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_PULLS_ERROR = '1'
    try { $find = Invoke-Find $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_PULLS_ERROR }
    Check 'find: the merged pull requests can''t be read: it fails and names no commit (#731)' ($find.Code -ne 0 -and -not $find.Found -and $find.Output -match 'pull request') "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-crlf' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' ($changelog030 -replace "`r?`n", "`r`n") -Merge -NoNewline
    Set-Pulls $merge $body
    $null = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work
    Check 'find: a changelog with CRLF line endings: it names the merge that landed the release (#731)' ($find.Code -eq 0 -and $find.Found -eq $merge) "exit $($find.Code); found $($find.Found); merge $merge; $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-untracked' $untrackedLanding $untrackedChangelog
    $merge = Add-Change $work 'A capability' -Merge
    Set-Pulls $merge $body030
    $null = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work
    Check 'find, pre-release: it names the newest merge whose pull request has a Release: line, not the newest commit (#731)' ($find.Code -eq 0 -and $find.Found -eq $merge) "exit $($find.Code); found $($find.Found); merge $merge; $($find.Output)"
    if ($find.Found) { & git -C $work checkout -q --detach $find.Found }
    $run = Invoke-Publish $work @('-Commit', $(if ($find.Found) { $find.Found } else { 'HEAD' }))
    & git -C $work checkout -q main
    Check 'find, pre-release: the release job tags v0.3.0 on that merge (#731)' ($run.Code -eq 0 -and $find.Found -and (& git -C $work rev-parse 'v0.3.0^{commit}') -eq $merge) $run.Output
    $find = Invoke-Find $work
    Check 'find, pre-release: once v0.3.0 is tagged and published, it names no commit (#731)' ($find.Code -eq 0 -and -not $find.Found) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'find-untracked-no-line' $untrackedLanding $untrackedChangelog
    $merge = Add-Change $work 'A capability' -Merge
    Set-Pulls $merge "Summary.`n`nCloses #5"
    $find = Invoke-Find $work
    Check 'find, pre-release: with no Release: line since the newest version tag, it names no commit (#731)' ($find.Code -eq 0 -and -not $find.Found) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'require-later' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    Set-Pulls $merge $body
    $null = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work @('-RequireCommit')
    $flat = Get-Flat $find.Output
    $names = @('v0.3.0', $merge, "git tag -a v0.3.0 -m v0.3.0 $merge", 'git push origin refs/tags/v0.3.0', '/ship-plan')
    Check 'find, one commit: the default branch moved on: it fails naming the version, the merge and the commands that tag it, and tags nothing (#731)' ($find.Code -ne 0 -and -not $find.Found -and -not @($names | Where-Object { -not $flat.Contains((Get-Flat $_)) }).Count -and -not ((Get-OriginTag $work) -ccontains 'v0.3.0')) "exit $($find.Code); found $($find.Found); $($find.Output)"

    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0'), (Join-Path $releases 'v0.3.0') -ErrorAction SilentlyContinue
    $work = New-Clone 'require-tip' '- release: tag+release'
    $null = Invoke-Publish $work
    $merge = Add-Change $work 'Release 0.3.0' $changelog030 -Merge
    Set-Pulls $merge $body
    $find = Invoke-Find $work @('-RequireCommit')
    Check 'find, one commit: the release''s merge is the newest commit: it names it (#731)' ($find.Code -eq 0 -and $find.Found -eq $merge) "exit $($find.Code); found $($find.Found); merge $merge; $($find.Output)"
    $null = Invoke-Publish $work @('-Commit', $merge)
    $null = Add-Change $work 'A later change' -Merge
    $find = Invoke-Find $work @('-RequireCommit')
    Check 'find, one commit: once the release is tagged and published, a later commit fails nothing and names no commit (#731)' ($find.Code -eq 0 -and -not $find.Found) "exit $($find.Code); found $($find.Found); $($find.Output)"
} finally {
    Remove-Item Env:PUBLISH_RELEASE_TEST_RELEASES -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) { "Tests: FAILED ($($failures.Count))"; exit 1 }
'Tests: PASSED'
# The last git or pwsh call above may have failed on purpose; a caller that reads $LASTEXITCODE, as CI's pwsh shell does, sees 0.
exit 0
