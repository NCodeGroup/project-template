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
    Release: line: with pre-release:
    untracked and no release heading it tags the merged commit with that version and publishes the [Unreleased] section,
    it does nothing for another commit's pull request or a description without the line, it accepts a line that agrees
    with the changelog, fails on one that disagrees and reads one in other Unicode digits as none, and it stops with
    gh's message when the pull request lookup fails. The stand-in also accepts the call that starts publish.yml. Also
    checks that it starts publish.yml once, on
    the tag, after publishing the release when publish.yml has a workflow_dispatch trigger, starts nothing on a second
    run or without a publish.yml, and fails naming the trigger when publish.yml has none, and fails naming publish.yml
    and the tag when starting it fails. Also checks that it starts publish-image.yml the same way, beside publish.yml,
    and fails naming its trigger when it has none. Also runs publish-image.yml's tag check, its images step, which
    pairs each Dockerfile with its name, the repository's for one unnamed image, lowercased and sorted by name in
    ordinal order, and refuses a missing or empty entry, a name twice and one the registry doesn't take, and its record
    step, with a stand-in for gh: it uploads one image.json that lists every image's entry in the matrix's order, and
    one image as a list of one, uploads nothing for a release that holds the same record, fails without rewriting
    another record, fails before reading the release on a missing or wrong entry and fails naming a failed upload. Also
    runs its visibility step with a stand-in for gh: a public package gets no warning, a private one a warning and a
    summary line naming its page under orgs/ or users/, and a failed read, an answer without visibility or one that
    isn't JSON a notice naming the call, each exiting 0. Also runs publish-image.yml's gates from its lines: in a
    temporary repository, its default-branch check passes a tag on main, writing the commit it checked, refuses one off
    it, naming main, as publish.yml's does, and names git merge-base's exit code when git can't compare; with a
    stand-in for gh, its release check passes a mutable release
    and refuses an immutable or missing one; and with stand-ins for the registry and docker, its push step pushes only
    after a 404, pushes nothing for a tag the registry holds, writes the digest it reads, and fails, writing no digest,
    on any other status, a tag missing after the push, a digest that isn't sha256 or a failed docker push. Also runs
    the attest job's digest step, which hands the entry's digest on and refuses an entry for another image or without
    a sha256 digest. Also checks that with a nuget_publisher answer in
    .copier-answers.yml it starts
    the workflow the answer names instead of publish.yml, with the tag as input only when its workflow_dispatch trigger
    declares a tag input, and fails naming the workflow, the answer and the trigger when it has none. It also fails,
    after starting the others, naming the answer and each workflow it names that doesn't exist. Also checks that
    with pre-release: untracked the release notes stop at the link
    reference definitions and at the next ## heading. Also checks that release.yml runs the script on a push to main
    that changes CHANGELOG.md, with contents: write and the merged commit. Also checks that -Policy prints the release
    policy and does nothing else, and that tag-release.yml is named Tag and publish release, reads the policy in a
    read-only job and runs its write job only for release: tag or tag+release. Also checks that a merged pull request
    without a Release: line, once the changelog's newest section is tagged and published, tags nothing, publishes
    nothing and starts nothing. Also runs the tag and run-id checks of the template's publish.yml,
    release-provenance.yml and raise-baseline.yml in a pwsh process of their own: each accepts v1.2.3 and v1.2.3-rc.1,
    which raise-baseline.yml reads as 1.2.3 and as a prerelease, and refuses a tag with other Unicode digits, a final
    line break, a capital V or the Kelvin sign, and release-provenance.yml accepts only a run id of ASCII digits. Also
    runs raise-baseline.yml's issue step with a stand-in for gh: a new issue gets the type Task and its pull request
    link; when gh refuses the type, the step warns with gh's message, still writes the link and exits 0; and an open
    issue from an earlier run is reused, with no new issue and no type call.
    Also checks, with a pre-receive hook in the bare origin standing in for GitHub, that a tag push refused over a
    workflow file fails naming the file and the commands that finish the release, saying in a run that signs that the
    tag they make is unsigned, and leaves no tag, and that a push refused for another reason fails with git's output.
    Also checks that the push step fails on a 200 without a sha256 digest, pushing nothing, and names a failed docker load, login or tag, pushing nothing.
    Also checks that the record step fails naming gh api on a failed release lookup or a failed read of the held image.json, uploading nothing.
    Also runs the attest job's pre-check, which writes attested=true or attested=false from gh attestation verify and exits 0 either way, and its verify step, which fails naming gh attestation verify when the attestation doesn't verify.
    Also runs container-image.yml's Container image step, which passes only for a Build and scan result of success and fails naming failure, cancelled or skipped.
    It doesn't run publish-image.yml's if: conditions, which only GitHub evaluates; tests/Test-Template.ps1 checks the attest and record jobs' conditions as text.
    Prints PASS or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-PublishRelease.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template/.template/Publish-Release.ps1'
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}

$workflow = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.github/workflows/release.yml')
Check 'release.yml runs on a push to main that changes CHANGELOG.md' ($workflow -match '(?m)^  push:\r?\n    branches: \[main\]\r?\n    paths: \[CHANGELOG\.md\]')
Check 'release.yml gives its job contents: write and pull-requests: read' ($workflow -match '(?m)^    permissions:\r?\n      contents: write\r?\n(?:      #.*\r?\n)?      pull-requests: read')
Check 'release.yml runs the script on the merged commit' ($workflow -match [regex]::Escape('run: ./template/.template/Publish-Release.ps1 -Commit $env:GITHUB_SHA'))

$templateWorkflow = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/tag-release.yml.jinja')
Check 'tag-release.yml runs on every push to the default branch the default_branch answer names, main unless it names another, and by hand' ($templateWorkflow -match '(?m)^  push:\r?\n    branches: \[\{\{ default_branch \| default\(''main''\) \}\}\]\r?\n  workflow_dispatch:')
Check 'tag-release.yml gives its job contents: write, actions: write and pull-requests: read' ($templateWorkflow -match '(?m)^    permissions:\r?\n      contents: write\r?\n      actions: write\r?\n      pull-requests: read\r?$')
Check 'tag-release.yml runs the template''s script on the merged commit and names no nuget push' ($templateWorkflow.Contains('run: ./.template/Publish-Release.ps1 -Commit $env:GITHUB_SHA') -and $templateWorkflow -notmatch '(?i)\bnuget(?:\.exe)?\s+push\b')
Check 'tag-release.yml is named Tag and publish release, not Release' ($templateWorkflow -match '(?m)^name: Tag and publish release\r?$')
$policyJob = [regex]::Match($templateWorkflow, '(?ms)^  policy:\r?\n.*?(?=^  (?:test|release):\r?$)').Value
Check 'tag-release.yml reads the release policy on the default branch in a job with no permission of its own and no persisted token' ($policyJob -and $policyJob.Contains("if: github.ref == 'refs/heads/{{ default_branch | default('main') }}'") -and $policyJob -notmatch 'permissions:' -and $policyJob.Contains('persist-credentials: false') -and $policyJob.Contains('./.template/Publish-Release.ps1 -Policy') -and $policyJob.Contains('release: ${{ steps.policy.outputs.release }}')) $policyJob
Check 'tag-release.yml runs its one write job after the policy and test jobs, only for release: tag or tag+release' ($templateWorkflow -match '(?m)^    needs: \[policy, test\]\r?\n    if: needs\.policy\.outputs\.release == ''tag'' \|\| needs\.policy\.outputs\.release == ''tag\+release''\r?$' -and [regex]::Matches($templateWorkflow, '(?m)^\s+contents: write\r?$').Count -eq 1)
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
# a workflow's dispatch succeeds (or prints a 500 when PUBLISH_RELEASE_TEST_DISPATCH_ERROR is set), and every call is logged.
Set-Content -LiteralPath $standIn -Encoding utf8NoBOM -Value @'
$releases = $env:PUBLISH_RELEASE_TEST_RELEASES
Add-Content -LiteralPath (Join-Path $releases 'calls.log') -Value ($args -join ' ')
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/releases/tags/(?<tag>.+)$') {
    if (Test-Path -LiteralPath (Join-Path $releases $Matches.tag)) { exit 0 }
    if ($env:PUBLISH_RELEASE_TEST_LOOKUP_ERROR) { 'gh: Bad credentials (HTTP 401)'; exit 1 }
    'gh: Not Found (HTTP 404)'; exit 1
}
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/{owner}/{repo}/releases') {
    $tag = ($args -match '^tag_name=')[0] -replace '^tag_name='
    $notes = ($args -match '^body=@')[0] -replace '^body=@'
    Copy-Item -LiteralPath $notes -Destination (Join-Path $releases $tag)
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/commits/[0-9a-f]+/pulls$') {
    if ($env:PUBLISH_RELEASE_TEST_PULLS_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
    $pulls = Join-Path $releases 'pulls.json'
    if (Test-Path -LiteralPath $pulls) { Get-Content -Raw -LiteralPath $pulls } else { '[]' }
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/actions/workflows/[^/]+/dispatches$') {
    if ($env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR) { 'gh: Server Error (HTTP 500)'; exit 1 }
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

function Invoke-Publish([string]$Work, [string[]]$Extra = @()) {
    Remove-Item -LiteralPath (Join-Path $releases 'calls.log') -ErrorAction SilentlyContinue
    Push-Location -LiteralPath $Work
    try {
        $output = & pwsh -NoProfile -File $script -Gh $standIn @Extra 2>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = (($output | ForEach-Object { "$_" }) -join "`n") }
    } finally { Pop-Location }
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

    # publish-image.yml's images step, from reading the answers to writing the matrix, run in a pwsh process of its own.
    $imageLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish-image.yml.jinja') | ForEach-Object { $_.Trim() })
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$dockerfiles = @(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"matrix=') })
    $imagesStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'images step: publish-image.yml has the lines this test runs' ($imagesStep.Count -gt 0 -and @($imagesStep | Where-Object { $_.StartsWith('[Array]::Sort(') }).Count -eq 1) "lines: $($imagesStep.Count)"
    # The matrix line the step writes for the given entries, each a key, an image and a Dockerfile.
    function Get-MatrixLine([string[][]]$Entries) {
        'matrix={"include":[' + (@($Entries | ForEach-Object { '{"key":"' + $_[0] + '","image":"' + $_[1] + '","dockerfile":"' + $_[2] + '"}' }) -join ',') + ']}'
    }
    $imageCases = @(
        @{ Name = 'repository name'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'Project.Template' }; Output = Get-MatrixLine (, @('1', 'ghcr.io/ncodegroup/project.template', 'Dockerfile')) }
        @{ Name = 'container_image answer'; Vars = @{ DOCKERFILES = 'src/api/Dockerfile'; IMAGE_NAMES = 'platform/api'; REPOSITORY_NAME = 'Project.Template' }; Output = Get-MatrixLine (, @('1', 'ghcr.io/ncodegroup/platform/api', 'src/api/Dockerfile')) }
        @{ Name = 'two images'; Vars = @{ DOCKERFILES = 'src/worker/Dockerfile, src/api/Dockerfile'; IMAGE_NAMES = 'worker, Platform/API'; REPOSITORY_NAME = 'r' }; Output = Get-MatrixLine @(@('1', 'ghcr.io/ncodegroup/platform/api', 'src/api/Dockerfile'), @('2', 'ghcr.io/ncodegroup/worker', 'src/worker/Dockerfile')) }
        @{ Name = 'ordinal order'; Vars = @{ DOCKERFILES = 'a/Dockerfile, b/Dockerfile'; IMAGE_NAMES = 'tools_x, tools1'; REPOSITORY_NAME = 'r' }; Output = Get-MatrixLine @(@('1', 'ghcr.io/ncodegroup/tools1', 'b/Dockerfile'), @('2', 'ghcr.io/ncodegroup/tools_x', 'a/Dockerfile')) }
        @{ Name = 'two Dockerfiles without names'; Vars = @{ DOCKERFILES = 'a/Dockerfile, b/Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r' }; Refused = 'give one name for each Dockerfile' }
        @{ Name = 'fewer names than Dockerfiles'; Vars = @{ DOCKERFILES = 'a/Dockerfile, b/Dockerfile'; IMAGE_NAMES = 'api'; REPOSITORY_NAME = 'r' }; Refused = 'give one name for each Dockerfile' }
        @{ Name = 'an empty entry'; Vars = @{ DOCKERFILES = 'a/Dockerfile,'; IMAGE_NAMES = 'x, y'; REPOSITORY_NAME = 'r' }; Refused = 'has an empty entry' }
        @{ Name = 'a name twice'; Vars = @{ DOCKERFILES = 'a/Dockerfile, b/Dockerfile'; IMAGE_NAMES = 'api, API'; REPOSITORY_NAME = 'r' }; Refused = 'hold one twice' }
        @{ Name = 'leading dot'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = '.github' }; Refused = 'container_image' }
        @{ Name = 'trailing slash'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = 'api/'; REPOSITORY_NAME = 'r' } }
        @{ Name = 'two dots'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = 'a..b'; REPOSITORY_NAME = 'r' } }
        @{ Name = 'non-ASCII letter'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = "caf$([char]0x00E9)" } }
    )
    $wrong = foreach ($case in $imageCases) {
        $result = Invoke-StepLine $imagesStep (@{ OWNER = 'NCodeGroup' } + $case.Vars)
        $ok = if ($case.Output) { $result.Code -eq 0 -and $result.GitHubOutput.Trim() -ceq $case.Output }
        else { $result.Code -ne 0 -and -not $result.GitHubOutput.Trim() -and (-not $case.Refused -or $result.Output.Contains($case.Refused)) }
        if (-not $ok) { "$($case.Name): code $($result.Code), $($result.GitHubOutput.Trim()), $($result.Output)" }
    }
    Check 'images step: publish-image.yml pairs each Dockerfile with its name, the repository''s for one unnamed image, lowercased and sorted by name in ordinal order, and refuses a missing or empty entry, a name twice and one the registry doesn''t take' (-not $wrong) (@($wrong) -join ' | ')

    # publish-image.yml's record step, from reading the publish job's entries to the summary lines, run with a stand-in
    # for gh in a folder that holds the entries each case gives, as the step's download leaves them.
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$images = @(foreach ($want in ') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('foreach ($image in $images) { "Recorded ') })
    $recordStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'record step: publish-image.yml has the lines this test runs' ($recordStep.Count -gt 0 -and @($recordStep | Where-Object { $_.StartsWith('gh release upload') }).Count -eq 1) "lines: $($recordStep.Count)"
    # A stand-in for gh that logs every call to PUBLISH_IMAGE_TEST_LOG: the release lookup prints
    # PUBLISH_IMAGE_TEST_RELEASE, reading asset 77 prints PUBLISH_IMAGE_TEST_HELD, and `release upload` exits 1 when
    # PUBLISH_IMAGE_TEST_UPLOAD_FAIL is set and else copies the file to PUBLISH_IMAGE_TEST_UPLOADED. Each of the two reads
    # exits 1 when its PUBLISH_IMAGE_TEST_LOOKUP_FAIL or PUBLISH_IMAGE_TEST_HELD_FAIL variable is set.
    $recordGh = Join-Path $temp 'record-gh.ps1'
    $recordLog = Join-Path $temp 'record-gh.log'
    $recordUploaded = Join-Path $temp 'record-uploaded.json'
    Set-Content -LiteralPath $recordGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value ($args -join ' ')
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/o/r/releases/tags/v1.2.3') {
    if ($env:PUBLISH_IMAGE_TEST_LOOKUP_FAIL) { '{"message":"Server Error","status":"500"}'; exit 1 }
    $env:PUBLISH_IMAGE_TEST_RELEASE
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -eq '-H' -and $args[3] -eq 'repos/o/r/releases/assets/77') {
    if ($env:PUBLISH_IMAGE_TEST_HELD_FAIL) { exit 1 }
    $env:PUBLISH_IMAGE_TEST_HELD
    exit 0
}
if ($args[0] -eq 'release' -and $args[1] -eq 'upload') {
    if ($env:PUBLISH_IMAGE_TEST_UPLOAD_FAIL) { exit 1 }
    Copy-Item -LiteralPath $args[3] -Destination $env:PUBLISH_IMAGE_TEST_UPLOADED
    exit 0
}
exit 2
'@
    $recordFolder = Join-Path $temp 'record-step'
    $digest = "sha256:$('a' * 64)"
    $workerDigest = "sha256:$('b' * 64)"
    $apiEntry = '{"image":"ghcr.io/o/api","tag":"1.2.3","digest":"' + $digest + '"}'
    $workerEntry = '{"image":"ghcr.io/o/worker","tag":"1.2.3","digest":"' + $workerDigest + '"}'
    $bothEntries = @{ '1' = $apiEntry; '2' = $workerEntry }
    $twoImages = '{"include":[{"key":"1","image":"ghcr.io/o/api","dockerfile":"src/api/Dockerfile"},{"key":"2","image":"ghcr.io/o/worker","dockerfile":"src/worker/Dockerfile"}]}'
    $expected = '{"images":[' + $apiEntry + ',' + $workerEntry + ']}'
    function Invoke-RecordStep([string]$Release, [hashtable]$Entries = $bothEntries, [string]$Matrix = $twoImages, [string]$Held = '', [string]$UploadFail = '', [string]$LookupFail = '', [string]$HeldFail = '') {
        foreach ($file in $recordLog, $recordUploaded) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file } }
        if (Test-Path -LiteralPath $recordFolder) { Remove-Item -LiteralPath $recordFolder -Recurse -Force }
        New-Item -ItemType Directory -Path $recordFolder | Out-Null
        foreach ($key in $Entries.Keys) {
            $entryFolder = New-Item -ItemType Directory -Force -Path (Join-Path $recordFolder "entries/image-entry-$key")
            Set-Content -LiteralPath (Join-Path $entryFolder 'entry.json') -Value $Entries[$key] -NoNewline -Encoding utf8NoBOM
        }
        $variables = @{
            GH_REPO = 'o/r'; TAG = 'v1.2.3'; VERSION = '1.2.3'; MATRIX = $Matrix
            PUBLISH_IMAGE_TEST_LOG = $recordLog; PUBLISH_IMAGE_TEST_RELEASE = $Release; PUBLISH_IMAGE_TEST_HELD = $Held
            PUBLISH_IMAGE_TEST_UPLOAD_FAIL = $UploadFail; PUBLISH_IMAGE_TEST_UPLOADED = $recordUploaded
            PUBLISH_IMAGE_TEST_LOOKUP_FAIL = $LookupFail; PUBLISH_IMAGE_TEST_HELD_FAIL = $HeldFail
        }
        Push-Location -LiteralPath $recordFolder
        try { $result = Invoke-StepLine (@("function gh { & pwsh -NoProfile -File '$recordGh' @args }") + $recordStep) $variables } finally { Pop-Location }
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $recordLog) { Get-Content -LiteralPath $recordLog })
        $result | Add-Member -NotePropertyName Uploaded -NotePropertyValue $(if (Test-Path -LiteralPath $recordUploaded) { Get-Content -Raw -LiteralPath $recordUploaded })
        $result
    }
    $uploads = { param($r) @($r.Calls | Where-Object { $_.StartsWith('release upload') }).Count }

    $recorded = Invoke-RecordStep '{"assets":[]}'
    $detail = "exit $($recorded.Code); calls: $($recorded.Calls -join ' | '); output: $($recorded.Output); summary: $($recorded.Summary)"
    Check 'record step: a release without image.json gets one upload of every image''s entry, in the matrix''s order, as one compact list, with a summary line for each' ($recorded.Code -eq 0 -and (& $uploads $recorded) -eq 1 -and $recorded.Uploaded -ceq $expected -and $recorded.Summary.Contains("Recorded ghcr.io/o/api:1.2.3 at $digest on the release v1.2.3.") -and $recorded.Summary.Contains("Recorded ghcr.io/o/worker:1.2.3 at $workerDigest on the release v1.2.3.")) "$detail; uploaded: $($recorded.Uploaded)"

    $single = Invoke-RecordStep '{"assets":[]}' @{ '1' = $apiEntry } '{"include":[{"key":"1","image":"ghcr.io/o/api","dockerfile":"Dockerfile"}]}'
    $detail = "exit $($single.Code); output: $($single.Output); uploaded: $($single.Uploaded)"
    Check 'record step: one image is recorded as a list of one' ($single.Code -eq 0 -and $single.Uploaded -ceq ('{"images":[' + $apiEntry + ']}')) $detail

    $held = Invoke-RecordStep '{"assets":[{"id":77,"name":"image.json"}]}' -Held $expected
    $detail = "exit $($held.Code); calls: $($held.Calls -join ' | '); output: $($held.Output)"
    Check 'record step: a release that holds the same record uploads nothing and says there is nothing to record' ($held.Code -eq 0 -and (& $uploads $held) -eq 0 -and $held.Output.Contains('nothing to record')) $detail

    $otherRecords = [ordered]@{
        'another digest'               = '{"images":[' + $apiEntry + ',' + $workerEntry.Replace($workerDigest, "sha256:$('c' * 64)") + ']}'
        'one image as a single object' = $apiEntry
        'the images in another order'  = '{"images":[' + $workerEntry + ',' + $apiEntry + ']}'
    }
    $rewritten = foreach ($name in $otherRecords.Keys) {
        $other = Invoke-RecordStep '{"assets":[{"id":77,"name":"image.json"}]}' -Held $otherRecords[$name]
        if (-not ($other.Code -ne 0 -and (& $uploads $other) -eq 0 -and $other.Output.Contains('never rewritten'))) { "${name}: exit $($other.Code); calls: $($other.Calls -join ' | '); output: $($other.Output)" }
    }
    Check 'record step: a release that holds another record, with another digest, one image as a single object or the images in another order, fails, uploads nothing and says the record is never rewritten' (-not $rewritten) (@($rewritten) -join ' || ')

    $badEntries = [ordered]@{
        'a missing entry'            = @{ '1' = $apiEntry }
        'an entry for another image' = @{ '1' = $apiEntry; '2' = $apiEntry }
        'an entry for another tag'   = @{ '1' = $apiEntry; '2' = $workerEntry.Replace('"1.2.3"', '"1.2.4"') }
        'a digest in capitals'       = @{ '1' = $apiEntry; '2' = $workerEntry.Replace($workerDigest, "sha256:$('B' * 64)") }
    }
    $unrecorded = foreach ($name in $badEntries.Keys) {
        $bad = Invoke-RecordStep '{"assets":[]}' $badEntries[$name]
        if (-not ($bad.Code -ne 0 -and -not $bad.Calls.Count -and $bad.Output.Contains('left no entry for ghcr.io/o/worker:1.2.3') -and $bad.Output.Contains('entries/image-entry-2/entry.json'))) { "${name}: exit $($bad.Code); calls: $($bad.Calls -join ' | '); output: $($bad.Output)" }
    }
    Check 'record step: a missing entry, or one for another image or tag or without a sha256 digest, fails naming the image and the entry''s file before reading the release' (-not $unrecorded) (@($unrecorded) -join ' || ')

    $failedUpload = Invoke-RecordStep '{"assets":[]}' -UploadFail '1'
    $detail = "exit $($failedUpload.Code); calls: $($failedUpload.Calls -join ' | '); output: $($failedUpload.Output)"
    Check 'record step: a failed upload fails the step and says gh release upload failed' ($failedUpload.Code -ne 0 -and $failedUpload.Output.Contains('gh release upload failed')) $detail

    $failedLookup = Invoke-RecordStep '{"assets":[]}' -LookupFail '1'
    $detail = "exit $($failedLookup.Code); calls: $($failedLookup.Calls -join ' | '); output: $($failedLookup.Output)"
    Check 'record step: a failed release lookup fails the step, naming gh api and the release, and uploads nothing' ($failedLookup.Code -ne 0 -and $failedLookup.Output.Contains('gh api couldn''t read the release v1.2.3 (exit code 1)') -and (& $uploads $failedLookup) -eq 0) $detail

    $failedRead = Invoke-RecordStep '{"assets":[{"id":77,"name":"image.json"}]}' -Held $expected -HeldFail '1'
    $detail = "exit $($failedRead.Code); calls: $($failedRead.Calls -join ' | '); output: $($failedRead.Output)"
    Check 'record step: a failed read of the held image.json fails the step, naming gh api, and uploads nothing' ($failedRead.Code -ne 0 -and $failedRead.Output.Contains('gh api couldn''t read the release''s image.json (exit code 1)') -and (& $uploads $failedRead) -eq 0) $detail

    # publish-image.yml's visibility step, from naming the package to its final exit 0, run with a stand-in for gh and
    # the $ErrorActionPreference that GitHub's pwsh shell sets.
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$package = [uri]::EscapeDataString(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$message >> $env:GITHUB_STEP_SUMMARY') })
    $visibilityStep = if ($first -ge 0 -and $last -gt $first -and $imageLines[$last + 1] -eq 'exit 0') { @($imageLines[$first..($last + 1)]) } else { @() }
    Check 'visibility step: publish-image.yml has the lines this test runs' ($visibilityStep.Count -gt 0 -and @($visibilityStep | Where-Object { $_.Contains('gh api "$kind/$env:OWNER/packages/container/$package"') }).Count -eq 1) "lines: $($visibilityStep.Count)"
    # A stand-in for gh that logs every call to PUBLISH_IMAGE_TEST_LOG: `api <path>` prints PUBLISH_IMAGE_TEST_PACKAGE,
    # or, with PUBLISH_IMAGE_TEST_FAIL set, writes gh's refusal to stderr and exits 1.
    $visibilityGh = Join-Path $temp 'visibility-gh.ps1'
    $visibilityLog = Join-Path $temp 'visibility-gh.log'
    Set-Content -LiteralPath $visibilityGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value ($args -join ' ')
if ($args[0] -eq 'api' -and $args.Count -eq 2) {
    if ($env:PUBLISH_IMAGE_TEST_FAIL) { [Console]::Error.WriteLine('gh: Resource not accessible by integration (HTTP 403)'); exit 1 }
    $env:PUBLISH_IMAGE_TEST_PACKAGE
    exit 0
}
exit 2
'@
    function Invoke-VisibilityStep([string]$Package, [string]$OwnerType = 'Organization', [string]$Fail = '') {
        if (Test-Path -LiteralPath $visibilityLog) { Remove-Item -LiteralPath $visibilityLog }
        $variables = @{
            OWNER = 'O'; OWNER_TYPE = $OwnerType; SERVER_URL = 'https://github.com'; IMAGE = 'ghcr.io/o/platform/api'
            PUBLISH_IMAGE_TEST_LOG = $visibilityLog; PUBLISH_IMAGE_TEST_PACKAGE = $Package; PUBLISH_IMAGE_TEST_FAIL = $Fail
        }
        $prelude = @('$ErrorActionPreference = ''Stop''', "function gh { & pwsh -NoProfile -File '$visibilityGh' @args }")
        $result = Invoke-StepLine ($prelude + $visibilityStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $visibilityLog) { Get-Content -LiteralPath $visibilityLog })
        $result
    }
    $orgPage = 'https://github.com/orgs/O/packages/container/package/platform%2Fapi'

    $publicPackage = Invoke-VisibilityStep '{"name":"platform/api","visibility":"public"}'
    $detail = "exit $($publicPackage.Code); calls: $($publicPackage.Calls -join ' | '); output: $($publicPackage.Output); summary: $($publicPackage.Summary)"
    Check 'visibility step: a public package is read once, with its name''s / written %2F, and gets no warning, notice or summary line' ($publicPackage.Code -eq 0 -and ($publicPackage.Calls -join '|') -ceq 'api orgs/O/packages/container/platform%2Fapi' -and -not $publicPackage.Output.Contains('::') -and -not $publicPackage.Summary.Trim()) $detail

    $privatePackage = Invoke-VisibilityStep '{"name":"platform/api","visibility":"private"}'
    $detail = "exit $($privatePackage.Code); calls: $($privatePackage.Calls -join ' | '); output: $($privatePackage.Output); summary: $($privatePackage.Summary)"
    Check 'visibility step: a private package warns in the log and the summary, naming its page, and exits 0' ($privatePackage.Code -eq 0 -and $privatePackage.Output.Contains('::warning::The package ghcr.io/o/platform/api is private in a public repository') -and $privatePackage.Output.Contains("on $orgPage, Package settings") -and $privatePackage.Summary.Contains('is private in a public repository') -and $privatePackage.Summary.Contains('/run-epic')) $detail

    $userPackage = Invoke-VisibilityStep '{"visibility":"private"}' 'User'
    $detail = "exit $($userPackage.Code); calls: $($userPackage.Calls -join ' | '); output: $($userPackage.Output)"
    Check 'visibility step: a user''s package is read and named under users/' ($userPackage.Code -eq 0 -and ($userPackage.Calls -join '|') -ceq 'api users/O/packages/container/platform%2Fapi' -and $userPackage.Output.Contains('https://github.com/users/O/packages/container/package/platform%2Fapi')) $detail

    $unread = foreach ($case in @(@{ Name = 'a failed read'; Package = ''; Fail = '1'; Why = 'it exited with code 1' }, @{ Name = 'an answer without visibility'; Package = '{"message":"Not Found"}'; Fail = ''; Why = 'its answer has no visibility' }, @{ Name = 'an answer that isn''t JSON'; Package = 'not json'; Fail = ''; Why = 'it failed: ' })) {
        $result = Invoke-VisibilityStep $case.Package 'Organization' $case.Fail
        if (-not ($result.Code -eq 0 -and $result.Output.Contains('::notice::Couldn''t read the visibility of the package ghcr.io/o/platform/api with gh api orgs/O/packages/container/platform%2Fapi, as ' + $case.Why) -and -not $result.Output.Contains('::warning::') -and -not $result.Summary.Trim())) { "$($case.Name): exit $($result.Code); output: $($result.Output); summary: $($result.Summary)" }
    }
    Check 'visibility step: a failed read, an answer without visibility and one that isn''t JSON each write a notice naming the call, no warning and no summary line, and exit 0' (-not $unread) (@($unread) -join ' | ')

    # publish-image.yml's gates before and at the push, each run from its lines with the $ErrorActionPreference that
    # GitHub's pwsh shell sets: the build job's default-branch and release checks, and the publish job's push step.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('git merge-base --is-ancestor HEAD') })
    $ancestryStep = if ($at -ge 0 -and $imageLines[$at + 2].StartsWith('if ($LASTEXITCODE) { throw "git merge-base failed')) { @($imageLines[$at..($at + 2)]) } else { @() }
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($release.immutable -eq $true)') })
    $releaseStep = if ($at -ge 2 -and $imageLines[$at - 2].StartsWith('$release = gh api')) { @($imageLines[($at - 2)..$at]) } else { @() }
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$path = $env:IMAGE.Substring(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"digest=$digest"') })
    $pushStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'image gates: publish-image.yml has the lines this test runs' ($ancestryStep.Count -eq 3 -and $releaseStep.Count -eq 3 -and @($pushStep | Where-Object { $_.StartsWith('docker push ') }).Count -eq 1) "lines: $($ancestryStep.Count), $($releaseStep.Count), $($pushStep.Count)"
    $stop = '$ErrorActionPreference = ''Stop'''

    # A temporary repository whose tag v1.0.0 is on main, as origin/main, and whose tag v1.0.1 is on a commit after it.
    $ancestry = Join-Path $temp 'ancestry'
    & git -c init.defaultBranch=main init -q $ancestry
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'On main'
    & git -C $ancestry tag v1.0.0
    & git -C $ancestry update-ref refs/remotes/origin/main HEAD
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'Off main'
    & git -C $ancestry tag v1.0.1
    function Invoke-AncestryStep([string]$Tag, [string]$Branch = 'main', [string[]]$Lines = $ancestryStep) {
        & git -C $ancestry checkout -q --detach $Tag
        Push-Location -LiteralPath $ancestry
        try { Invoke-StepLine (@($stop) + $Lines) @{ DEFAULT_BRANCH = $Branch } } finally { Pop-Location }
    }
    $onMain = Invoke-AncestryStep 'v1.0.0'
    Check 'image gates: the default-branch check passes a tag whose commit main holds' ($onMain.Code -eq 0 -and -not $onMain.Output.Trim()) "exit $($onMain.Code); output: $($onMain.Output)"
    $offMain = Invoke-AncestryStep 'v1.0.1'
    Check 'image gates: the default-branch check refuses a tag whose commit main doesn''t hold, naming main' ($offMain.Code -ne 0 -and $offMain.Output.Contains('names a commit that isn''t on main')) "exit $($offMain.Code); output: $($offMain.Output)"
    $noBranch = Invoke-AncestryStep 'v1.0.0' 'gone'
    Check 'image gates: the default-branch check fails naming git merge-base and its exit code when git can''t compare' ($noBranch.Code -ne 0 -and $noBranch.Output.Contains('git merge-base failed with exit code 128') -and -not $noBranch.Output.Contains('isn''t on')) "exit $($noBranch.Code); output: $($noBranch.Output)"
    # The check's last line hands the commit it checked to the build jobs, which build that commit, not the tag.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('git merge-base --is-ancestor HEAD') })
    $commitLine = @(if ($at -ge 0 -and $imageLines[$at + 3].StartsWith('"commit=')) { $imageLines[$at + 3] })
    $checked = Invoke-AncestryStep 'v1.0.0' 'main' ($ancestryStep + $commitLine)
    $onMainCommit = (& git -C $ancestry rev-parse v1.0.0) -join ''
    Check 'image gates: the default-branch check writes the commit it checked' ($commitLine.Count -eq 1 -and $checked.Code -eq 0 -and $checked.GitHubOutput.Trim() -ceq "commit=$onMainCommit") "exit $($checked.Code); output: $($checked.Output); GITHUB_OUTPUT: $($checked.GitHubOutput)"
    # publish.yml, which packs a .NET library's packages, has the same default-branch check.
    $publishLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish.yml') | ForEach-Object { $_.Trim() })
    $at = [Array]::FindIndex($publishLines, [Predicate[string]] { param($l) $l.StartsWith('git merge-base --is-ancestor HEAD') })
    $publishAncestry = if ($at -ge 0 -and $publishLines[$at + 2].StartsWith('if ($LASTEXITCODE) { throw "git merge-base failed')) { @($publishLines[$at..($at + 2)]) } else { @() }
    $publishOffMain = Invoke-AncestryStep 'v1.0.1' 'main' $publishAncestry
    Check 'publish gates: publish.yml''s default-branch check refuses a tag whose commit main doesn''t hold, naming main' ($publishAncestry.Count -eq 3 -and $publishOffMain.Code -ne 0 -and $publishOffMain.Output.Contains('names a commit that isn''t on main')) "lines: $($publishAncestry.Count); exit $($publishOffMain.Code); output: $($publishOffMain.Output)"

    # A stand-in for gh that answers the release lookup with PUBLISH_IMAGE_TEST_RELEASE or, when that is empty, as gh
    # answers a 404: the error's body, gh's message on stderr and exit code 1.
    $releaseGh = Join-Path $temp 'release-gh.ps1'
    Set-Content -LiteralPath $releaseGh -Encoding utf8NoBOM -Value @'
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/o/r/releases/tags/v1.2.3') {
    if ($env:PUBLISH_IMAGE_TEST_RELEASE) { $env:PUBLISH_IMAGE_TEST_RELEASE; exit 0 }
    '{"message":"Not Found","status":"404"}'
    [Console]::Error.WriteLine('gh: Not Found (HTTP 404)')
    exit 1
}
exit 2
'@
    function Invoke-ReleaseStep([string]$Release) {
        $prelude = @($stop, "function gh { & pwsh -NoProfile -File '$releaseGh' @args }")
        Invoke-StepLine ($prelude + $releaseStep) @{ GH_REPO = 'o/r'; TAG = 'v1.2.3'; PUBLISH_IMAGE_TEST_RELEASE = $Release }
    }
    $mutable = Invoke-ReleaseStep '{"tag_name":"v1.2.3","immutable":false}'
    Check 'image gates: the release check passes a mutable release' ($mutable.Code -eq 0 -and -not $mutable.Output.Trim()) "exit $($mutable.Code); output: $($mutable.Output)"
    $immutable = Invoke-ReleaseStep '{"tag_name":"v1.2.3","immutable":true}'
    Check 'image gates: the release check refuses an immutable release, saying nothing is pushed' ($immutable.Code -ne 0 -and $immutable.Output.Contains('The release v1.2.3 is immutable') -and $immutable.Output.Contains('nothing is pushed')) "exit $($immutable.Code); output: $($immutable.Output)"
    $missing = Invoke-ReleaseStep ''
    Check 'image gates: the release check refuses a missing release, saying to publish it first' ($missing.Code -ne 0 -and $missing.Output.Contains('publish the release first')) "exit $($missing.Code); output: $($missing.Output)"

    # Stand-ins for the registry and docker, defined before the push step's lines: the token request answers a token;
    # each manifest read answers the next status in PUBLISH_IMAGE_TEST_ANSWERS, a comma-separated list, with
    # PUBLISH_IMAGE_TEST_DIGEST as its Docker-Content-Digest; docker exits 1 for the command that
    # PUBLISH_IMAGE_TEST_DOCKER_FAIL names and 0 for the rest; and every call is logged to PUBLISH_IMAGE_TEST_LOG.
    $pushLog = Join-Path $temp 'push.log'
    $pushStandIns = @'
$ErrorActionPreference = 'Stop'
$global:answers = @($env:PUBLISH_IMAGE_TEST_ANSWERS -split ',')
$global:reads = 0
function Invoke-RestMethod([int]$TimeoutSec, [hashtable]$Headers, [string]$Uri) {
    Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "token $Uri"
    [pscustomobject]@{ token = 'registry-token' }
}
function Invoke-WebRequest([string]$Method, [int]$TimeoutSec, [switch]$SkipHttpErrorCheck, [string]$Uri, [hashtable]$Headers) {
    Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "$Method $Uri"
    $status = [int]$global:answers[$global:reads]
    $global:reads++
    [pscustomobject]@{ StatusCode = $status; Headers = @{ 'Docker-Content-Digest' = @($env:PUBLISH_IMAGE_TEST_DIGEST) } }
}
function docker {
    Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "docker $($args -join ' ')"
    $global:LASTEXITCODE = if ($args[0] -eq $env:PUBLISH_IMAGE_TEST_DOCKER_FAIL) { 1 } else { 0 }
}
'@ -split "`n"
    $imageDigest = "sha256:$('c' * 64)"
    function Invoke-PushStep([string]$Answers, [string]$Digest = $imageDigest, [string]$DockerFail = '') {
        if (Test-Path -LiteralPath $pushLog) { Remove-Item -LiteralPath $pushLog }
        $variables = @{
            ACTOR = 'octocat'; TOKEN = 'run-token'; IMAGE = 'ghcr.io/o/platform/api'; VERSION = '1.2.3'
            PUBLISH_IMAGE_TEST_LOG = $pushLog; PUBLISH_IMAGE_TEST_ANSWERS = $Answers; PUBLISH_IMAGE_TEST_DIGEST = $Digest
            PUBLISH_IMAGE_TEST_DOCKER_FAIL = $DockerFail
        }
        $result = Invoke-StepLine ($pushStandIns + $pushStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $pushLog) { Get-Content -LiteralPath $pushLog })
        $result
    }
    $dockerCalls = { param($r) @($r.Calls | Where-Object { $_.StartsWith('docker ') }).Count }
    $manifest = 'Head https://ghcr.io/v2/o/platform/api/manifests/1.2.3'

    $pushed = Invoke-PushStep '404,200'
    $want = @('token https://ghcr.io/token?service=ghcr.io&scope=repository:o/platform/api:pull,push', $manifest, 'docker load --input container-image/image.tar', 'docker login ghcr.io --username octocat --password-stdin', 'docker tag container-image:release ghcr.io/o/platform/api:1.2.3', 'docker push ghcr.io/o/platform/api:1.2.3', $manifest) -join ' | '
    $detail = "exit $($pushed.Code); calls: $($pushed.Calls -join ' | '); output: $($pushed.Output); GITHUB_OUTPUT: $($pushed.GitHubOutput)"
    Check 'image gates: the push step pushes a tag the registry answers 404 for, then reads its digest and writes it' ($pushed.Code -eq 0 -and ($pushed.Calls -join ' | ') -ceq $want -and $pushed.GitHubOutput.Trim() -ceq "digest=$imageDigest") $detail

    $heldTag = Invoke-PushStep '200'
    $detail = "exit $($heldTag.Code); calls: $($heldTag.Calls -join ' | '); output: $($heldTag.Output); GITHUB_OUTPUT: $($heldTag.GitHubOutput)"
    Check 'image gates: the push step pushes nothing for a tag the registry answers 200 for and writes the digest it holds' ($heldTag.Code -eq 0 -and (& $dockerCalls $heldTag) -eq 0 -and $heldTag.Output.Contains('nothing is pushed') -and $heldTag.GitHubOutput.Trim() -ceq "digest=$imageDigest") $detail

    $wrong = foreach ($status in '401', '500') {
        $result = Invoke-PushStep $status
        if (-not ($result.Code -ne 0 -and (& $dockerCalls $result) -eq 0 -and $result.Output.Contains("The registry answered HTTP $status") -and -not $result.GitHubOutput.Trim())) { "${status}: exit $($result.Code); calls: $($result.Calls -join ' | '); output: $($result.Output)" }
    }
    Check 'image gates: the push step fails on a 401 or a 500, pushing nothing and writing no digest' (-not $wrong) (@($wrong) -join ' || ')

    $unlisted = Invoke-PushStep '404,404'
    $detail = "exit $($unlisted.Code); calls: $($unlisted.Calls -join ' | '); output: $($unlisted.Output)"
    Check 'image gates: the push step fails when the registry doesn''t list the tag after the push, writing no digest' ($unlisted.Code -ne 0 -and (& $dockerCalls $unlisted) -eq 4 -and $unlisted.Output.Contains('after the push') -and -not $unlisted.GitHubOutput.Trim()) $detail

    $badDigest = Invoke-PushStep '200' "sha256:$('C' * 64)"
    $detail = "exit $($badDigest.Code); output: $($badDigest.Output); GITHUB_OUTPUT: $($badDigest.GitHubOutput)"
    Check 'image gates: the push step fails on a digest that isn''t sha256 and 64 lowercase hex digits, writing no digest' ($badDigest.Code -ne 0 -and $badDigest.Output.Contains('isn''t a sha256 digest') -and -not $badDigest.GitHubOutput.Trim()) $detail

    $noDigest = Invoke-PushStep '200' ''
    $detail = "exit $($noDigest.Code); calls: $($noDigest.Calls -join ' | '); output: $($noDigest.Output); GITHUB_OUTPUT: $($noDigest.GitHubOutput)"
    Check 'image gates: the push step fails on a 200 without a digest, pushing nothing over the tag and writing no digest' ($noDigest.Code -ne 0 -and (& $dockerCalls $noDigest) -eq 0 -and $noDigest.Output.Contains('isn''t a sha256 digest') -and $noDigest.Output.Contains('nothing is pushed over a tag') -and -not $noDigest.GitHubOutput.Trim()) $detail

    $failedPush = Invoke-PushStep '404' $imageDigest 'push'
    $detail = "exit $($failedPush.Code); calls: $($failedPush.Calls -join ' | '); output: $($failedPush.Output)"
    Check 'image gates: the push step fails naming a failed docker push, reading the registry once and writing no digest' ($failedPush.Code -ne 0 -and $failedPush.Output.Contains('docker push failed with exit code 1') -and @($failedPush.Calls | Where-Object { $_ -ceq $manifest }).Count -eq 1 -and -not $failedPush.GitHubOutput.Trim()) $detail

    $dockerFailures = foreach ($dockerStep in 'load', 'login', 'tag') {
        $result = Invoke-PushStep '404' $imageDigest $dockerStep
        if (-not ($result.Code -ne 0 -and $result.Output.Contains("docker $dockerStep failed with exit code 1") -and @($result.Calls | Where-Object { $_.StartsWith('docker push') }).Count -eq 0 -and -not $result.GitHubOutput.Trim())) { "${dockerStep}: exit $($result.Code); calls $($result.Calls -join ' | '); output $($result.Output)" }
    }
    Check 'image gates: the push step fails naming a failed docker load, login or tag, pushing nothing and writing no digest' (-not $dockerFailures) (@($dockerFailures) -join ' || ')

    # The attest job's digest step, which reads the publish job's entry and hands its digest to the later steps, run in
    # a folder that holds the entry, as the job's download leaves it.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$entry = Get-Content -LiteralPath entry/entry.json') })
    $digestStep = if ($at -ge 0 -and $imageLines[$at + 2].StartsWith('"DIGEST=')) { @($imageLines[$at..($at + 2)]) } else { @() }
    Check 'digest step: publish-image.yml has the lines this test runs' ($digestStep.Count -eq 3) "lines: $($digestStep.Count)"
    $digestFolder = Join-Path $temp 'digest-step'
    $digestEnv = Join-Path $temp 'digest-step-env'
    function Invoke-DigestStep([string]$Entry) {
        New-Item -ItemType Directory -Force -Path (Join-Path $digestFolder 'entry') | Out-Null
        Set-Content -LiteralPath (Join-Path $digestFolder 'entry/entry.json') -Value $Entry -NoNewline -Encoding utf8NoBOM
        Set-Content -LiteralPath $digestEnv -Value '' -NoNewline
        Push-Location -LiteralPath $digestFolder
        try { $result = Invoke-StepLine (@($stop) + $digestStep) @{ IMAGE = 'ghcr.io/o/api'; GITHUB_ENV = $digestEnv } } finally { Pop-Location }
        $result | Add-Member -NotePropertyName GitHubEnv -NotePropertyValue "$(Get-Content -Raw -LiteralPath $digestEnv)"
        $result
    }
    $read = Invoke-DigestStep $apiEntry
    Check 'digest step: the entry''s digest reaches the later steps as DIGEST' ($read.Code -eq 0 -and $read.GitHubEnv.Trim() -ceq "DIGEST=$digest") "exit $($read.Code); output: $($read.Output); GITHUB_ENV: $($read.GitHubEnv)"
    $refusedEntries = [ordered]@{
        'another image'        = $workerEntry
        'a digest in capitals' = $apiEntry.Replace($digest, "sha256:$('A' * 64)")
        'no digest'            = '{"image":"ghcr.io/o/api","tag":"1.2.3"}'
    }
    $handedOn = foreach ($name in $refusedEntries.Keys) {
        $result = Invoke-DigestStep $refusedEntries[$name]
        if (-not ($result.Code -ne 0 -and $result.Output.Contains('names another image or no sha256 digest') -and -not $result.GitHubEnv.Trim())) { "${name}: exit $($result.Code); output: $($result.Output); GITHUB_ENV: $($result.GitHubEnv)" }
    }
    Check 'digest step: an entry for another image or without a sha256 digest fails and hands no digest on' (-not $handedOn) (@($handedOn) -join ' || ')

    # The attest job's pre-check, which writes attested=true or attested=false from gh attestation verify, and its verify
    # step, run with a stand-in for gh.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"attested=$(') })
    $precheckStep = @(if ($at -ge 1 -and $imageLines[$at - 1].StartsWith('gh attestation verify ') -and $imageLines[$at + 1] -ceq 'exit 0') { $imageLines[($at - 1)..($at + 1)] })
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($LASTEXITCODE) { throw "gh attestation verify failed') })
    $verifyStep = @(if ($at -ge 1 -and $imageLines[$at - 1].StartsWith('gh attestation verify ')) { $imageLines[($at - 1)..$at] })
    Check 'attest steps: publish-image.yml has the lines this test runs' ($precheckStep.Count -eq 3 -and $verifyStep.Count -eq 2) "lines: $($precheckStep.Count), $($verifyStep.Count)"
    # A stand-in for gh that logs every call to PUBLISH_IMAGE_TEST_LOG: `attestation verify ...` exits 1 when
    # PUBLISH_IMAGE_TEST_VERIFY_FAIL is set and 0 otherwise; anything else exits 2.
    $attestGh = Join-Path $temp 'attest-gh.ps1'
    $attestLog = Join-Path $temp 'attest-gh.log'
    Set-Content -LiteralPath $attestGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value ($args -join ' ')
if ($args[0] -eq 'attestation' -and $args[1] -eq 'verify') {
    if ($env:PUBLISH_IMAGE_TEST_VERIFY_FAIL) { exit 1 }
    exit 0
}
exit 2
'@
    function Invoke-AttestStep([string[]]$Lines, [string]$Fail = '') {
        if (Test-Path -LiteralPath $attestLog) { Remove-Item -LiteralPath $attestLog }
        $variables = @{
            IMAGE = 'ghcr.io/o/api'; DIGEST = "sha256:$('a' * 64)"; GH_REPO = 'o/r'
            PUBLISH_IMAGE_TEST_LOG = $attestLog; PUBLISH_IMAGE_TEST_VERIFY_FAIL = $Fail
        }
        $result = Invoke-StepLine (@($stop, "function gh { & pwsh -NoProfile -File '$attestGh' @args }") + $Lines) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $attestLog) { Get-Content -LiteralPath $attestLog })
        $result
    }
    $verifyCall = "attestation verify oci://ghcr.io/o/api@sha256:$('a' * 64) --repo o/r"
    $verified = Invoke-AttestStep $precheckStep
    Check 'attest steps: the pre-check writes attested=true when gh attestation verify passes, and exits 0' ($verified.Code -eq 0 -and $verified.GitHubOutput.Trim() -ceq 'attested=true' -and ($verified.Calls -join '|') -ceq $verifyCall) "exit $($verified.Code); calls $($verified.Calls -join ' | '); output $($verified.Output); GITHUB_OUTPUT $($verified.GitHubOutput)"
    $unverified = Invoke-AttestStep $precheckStep '1'
    Check 'attest steps: the pre-check writes attested=false when gh attestation verify fails, and still exits 0' ($unverified.Code -eq 0 -and $unverified.GitHubOutput.Trim() -ceq 'attested=false') "exit $($unverified.Code); calls $($unverified.Calls -join ' | '); output $($unverified.Output); GITHUB_OUTPUT $($unverified.GitHubOutput)"
    $verifyPass = Invoke-AttestStep $verifyStep
    Check 'attest steps: the verify step passes an attestation that verifies' ($verifyPass.Code -eq 0 -and ($verifyPass.Calls -join '|') -ceq $verifyCall) "exit $($verifyPass.Code); calls $($verifyPass.Calls -join ' | '); output $($verifyPass.Output); GITHUB_OUTPUT $($verifyPass.GitHubOutput)"
    $verifyFail = Invoke-AttestStep $verifyStep '1'
    Check 'attest steps: the verify step fails naming gh attestation verify when the attestation doesn''t verify' ($verifyFail.Code -ne 0 -and $verifyFail.Output.Contains('gh attestation verify failed with exit code 1')) "exit $($verifyFail.Code); calls $($verifyFail.Calls -join ' | '); output $($verifyFail.Output); GITHUB_OUTPUT $($verifyFail.GitHubOutput)"

    # The merge gate's Container image job runs its step from container-image.yml.jinja's lines, which hold no Jinja.
    $scanLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'container-image.yml.jinja') | ForEach-Object { $_.Trim() })
    $at = -1
    for ($i = 0; $i -lt $scanLines.Count; $i++) { if ($scanLines[$i].StartsWith('if ($env:RESULT -ne ''success'')')) { $at = $i; break } }
    $gateStep = @(if ($at -ge 0 -and $scanLines[$at + 1] -ceq '''Every image built and passed its scan.''') { $scanLines[$at..($at + 1)] })
    Check 'container image gate: container-image.yml has the lines this test runs' ($gateStep.Count -eq 2) "lines: $($gateStep.Count)"
    $gateWrong = @()
    foreach ($gateResult in 'success', 'failure', 'cancelled', 'skipped') {
        $gate = Invoke-StepLine (@($stop) + $gateStep) @{ RESULT = $gateResult }
        $gateOk = if ($gateResult -ceq 'success') { $gate.Code -eq 0 -and $gate.Output.Contains('Every image built and passed its scan.') } else { $gate.Code -ne 0 -and $gate.Output.Contains("the Build and scan jobs ended with $gateResult") }
        if (-not $gateOk) { $gateWrong += "${gateResult}: exit $($gate.Code); output $($gate.Output)" }
    }
    Check 'container image gate: the Container image step passes only for a Build and scan result of success, and fails naming failure, cancelled or skipped' (-not $gateWrong) (@($gateWrong) -join ' || ')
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
    Check 'a release heading in other digits: it tags nothing and says the release isn''t shaped like 1.2.3' ($run.Code -eq 0 -and $run.Output -match 'isn''t shaped like 1\.2\.3' -and -not (Get-OriginTag $work)) $run.Output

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

    $work = New-Clone 'version-file-disagrees' '- release: tag+release' -Files @{ 'version.json' = '{ "version": "0.1.0" }' }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $run = Invoke-Publish $work
    Check 'a version.json that disagrees with the changelog: it fails, names both versions and tags nothing' ($run.Code -ne 0 -and $run.Output -match '0\.1\.0' -and $run.Output -match '0\.2\.0' -and -not (Get-OriginTag $work).Count) $run.Output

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

    $work = New-Clone 'publish-dispatch-error' '- release: tag+release' -Files @{ '.github/workflows/publish.yml' = $publishWith }
    Remove-Item -LiteralPath (Join-Path $releases 'pulls.json'), (Join-Path $releases 'v0.2.0') -ErrorAction SilentlyContinue
    $env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR = '1'
    try { $run = Invoke-Publish $work } finally { Remove-Item Env:PUBLISH_RELEASE_TEST_DISPATCH_ERROR }
    Check 'publish.yml start that fails: it fails and names publish.yml and the tag' ($run.Code -ne 0 -and $run.Output -match 'publish\.yml' -and $run.Output -match 'v0\.2\.0' -and (Test-Path -LiteralPath (Join-Path $releases 'v0.2.0'))) $run.Output
} finally {
    Remove-Item Env:PUBLISH_RELEASE_TEST_RELEASES -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) { "Tests: FAILED ($($failures.Count))"; exit 1 }
'Tests: PASSED'
# The last git or pwsh call above may have failed on purpose; a caller that reads $LASTEXITCODE, as CI's pwsh shell does, sees 0.
exit 0
