<#
.SYNOPSIS
    Test how template\.template\Publish-Release.ps1 releases and folds the changelog entry files of the template's
    ADR-0081.

.DESCRIPTION
    Runs the script in a clone of a temporary bare repository that has changelog.d/README.md and a v0.2.0 tag, with a
    stand-in for gh that keeps each release it publishes as a file. Checks that the harness gives a clone with entry
    files and a v0.2.0 tag on origin. Later checks cover a push that adds entry files, two plans that merge one after the
    other, a release's section, a pre-release project, -Find and -Fold, a project with entry files and no changelog,
    -Fold under release: none, -Notes, which writes a version's notes, the order a release lists several entry files
    in, in a shallow and a full clone, and a merge with nothing to publish, which exits 0 before it reads the remote's
    tags.
    Prints PASS or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-ChangelogEntries.ps1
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

$temp = Join-Path ([IO.Path]::GetTempPath()) "changelog-entries-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $temp | Out-Null
$releases = Join-Path $temp 'releases'
New-Item -ItemType Directory -Path $releases | Out-Null
$standIn = Join-Path $temp 'gh.ps1'
# A stand-in for gh: `api repos/{owner}/{repo}/releases/tags/<tag>` succeeds when the release's file exists and else
# fails printing gh's 404 message; `api repos/{owner}/{repo}/releases -f tag_name=<tag> ... -F body=@<file>` copies the
# notes to it; `api repos/{owner}/{repo}/commits/<sha>/pulls` prints pulls.json, or []; every call is logged.
Set-Content -LiteralPath $standIn -Encoding utf8NoBOM -Value @'
$releases = $env:CHANGELOG_ENTRIES_TEST_RELEASES
Add-Content -LiteralPath (Join-Path $releases 'calls.log') -Value ($args -join ' ')
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/releases/tags/(?<tag>.+)$') {
    if (Test-Path -LiteralPath (Join-Path $releases $Matches.tag)) { exit 0 }
    'gh: Not Found (HTTP 404)'; exit 1
}
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/{owner}/{repo}/releases') {
    $tag = ($args -match '^tag_name=')[0] -replace '^tag_name='
    $notes = ($args -match '^body=@')[0] -replace '^body=@'
    Copy-Item -LiteralPath $notes -Destination (Join-Path $releases $tag)
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -match '^repos/\{owner\}/\{repo\}/commits/[0-9a-f]+/pulls$') {
    $pulls = Join-Path $releases 'pulls.json'
    if (Test-Path -LiteralPath $pulls) { Get-Content -Raw -LiteralPath $pulls } else { '[]' }
    exit 0
}
"unexpected gh call: $($args -join ' ')"; exit 1
'@
$env:CHANGELOG_ENTRIES_TEST_RELEASES = $releases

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

# Output is plain text: the ANSI color codes a CI runner's pwsh writes are stripped.
function Invoke-Publish([string]$Work, [string[]]$Extra = @()) {
    Remove-Item -LiteralPath (Join-Path $releases 'calls.log') -ErrorAction SilentlyContinue
    Push-Location -LiteralPath $Work
    try {
        $output = & pwsh -NoProfile -File $script -Gh $standIn @Extra 2>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = ((($output | ForEach-Object { "$_" }) -join "`n") -replace '\x1b\[[0-9;?]*[A-Za-z]', '') }
    } finally { Pop-Location }
}

# Runs -Find in a pwsh of its own as a workflow step does: Found is only what it writes to the success stream.
function Invoke-Find([string]$Work, [string[]]$Extra = @()) {
    Remove-Item -LiteralPath (Join-Path $releases 'calls.log') -ErrorAction SilentlyContinue
    $scriptPath = $script -replace "'", "''"
    $standInPath = $standIn -replace "'", "''"
    $command = "`$ErrorActionPreference = 'Stop'; `$found = @(& '$scriptPath' -Find -Gh '$standInPath' $($Extra -join ' ')); 'found=' + (`$found -join ',')"
    Push-Location -LiteralPath $Work
    try {
        $output = & pwsh -NoProfile -Command $command 2>&1
        $code = $LASTEXITCODE
        $lines = @($output | ForEach-Object { "$_" })
        $foundLine = @($lines | Where-Object { $_.StartsWith('found=') }) | Select-Object -Last 1
        [pscustomobject]@{ Code = $code; Found = $(if ($foundLine) { $foundLine.Substring(6) } else { '' }); Output = ($lines -join "`n") }
    } finally { Pop-Location }
}

function Set-Pulls([string]$Sha, [string]$Body) {
    Set-Content -LiteralPath (Join-Path $releases 'pulls.json') -Encoding utf8NoBOM -Value (ConvertTo-Json -InputObject @(@{ number = 7; merge_commit_sha = $Sha; body = $Body }) -Compress)
}

function Get-OriginTag([string]$Work) { @(& git -C $Work ls-remote --tags --refs origin | ForEach-Object { ($_ -split "`t")[1] -replace '^refs/tags/' }) }

# A clone with changelog.d/README.md whose v0.2.0 is tagged on origin and published.
function New-EntryClone([string]$Name) {
    Get-ChildItem -LiteralPath $releases -File | Where-Object Name -ne 'calls.log' | Remove-Item -Force
    Set-Content -LiteralPath (Join-Path $releases 'v0.2.0') -Value ''
    $work = New-Clone $Name '- release: tag+release' -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    & git -C $work tag -a v0.2.0 -m 'v0.2.0'
    & git -C $work push -q origin refs/tags/v0.2.0 2>$null
    $work
}

# Writes the files, commits them and pushes to main; returns the commit.
function Add-Commit([string]$Work, [hashtable]$Files, [string]$Message) {
    foreach ($path in $Files.Keys) {
        $target = Join-Path $Work $path
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Set-Content -LiteralPath $target -Encoding utf8NoBOM -Value $Files[$path]
    }
    & git -C $Work add .
    & git -C $Work commit -q -m $Message
    & git -C $Work push -q origin HEAD:refs/heads/main 2>$null
    & git -C $Work rev-parse HEAD
}

try {
    $harness = New-EntryClone 'harness'
    Check 'harness: a clone with entry files and a v0.2.0 tag on origin' ((Test-Path -LiteralPath (Join-Path $harness 'changelog.d/README.md')) -and ((Get-OriginTag $harness) -contains 'v0.2.0')) (@(Get-OriginTag $harness) -join ', ')

    # A push that adds entry files is released under the version its merge settles, with the files' notes.
    $push = New-EntryClone 'push'
    $shaA = Add-Commit $push @{ 'changelog.d/plan-a.md' = "### Added`n`n- A thing.`n" } 'Plan A'
    Set-Pulls $shaA 'Release: v0.3.0'
    $run = Invoke-Publish $push @('-Commit', $shaA)
    $notesA = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    $tagA = (& git -C $push ls-remote origin "refs/tags/v0.3.0^{}") -replace "`t.*$"
    Check 'push: the Release: version is tagged on the commit and published with the entry files' ($run.Code -eq 0 -and $tagA -eq $shaA -and $notesA -match '### Added' -and $notesA -match '- A thing\.' -and $notesA -notmatch 'The second thing\.' -and $notesA -notmatch 'Changelog Entries') "$($run.Output) | tag=$tagA | $notesA"

    $run = Invoke-Publish $push @('-Commit', $shaA)
    Check 'push: a second run finds the tag' ($run.Code -eq 0 -and $run.Output -match 'has the tag v0\.3\.0 already') $run.Output

    $shaB = Add-Commit $push @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- B fix.`n" } 'Plan B'
    Set-Pulls $shaB 'Release: v0.3.0'
    $run = Invoke-Publish $push @('-Commit', $shaB)
    $tagB = (& git -C $push ls-remote origin "refs/tags/v0.4.0^{}") -replace "`t.*$"
    $notesB = if (Test-Path -LiteralPath (Join-Path $releases 'v0.4.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.4.0') } else { '' }
    Check 'push: a version another plan took is raised to the next minor, with only the new entry file' ($run.Code -eq 0 -and $tagB -eq $shaB -and $notesB -match '- B fix\.' -and $notesB -notmatch '- A thing\.') "$($run.Output) | tag=$tagB | $notesB"

    $shaC = Add-Commit $push @{ 'changelog.d/plan-c.md' = "### Fixed`n`n- C fix.`n" } 'Plan C'
    Set-Pulls $shaC 'Release: v0.3.1'
    $run = Invoke-Publish $push @('-Commit', $shaC)
    $tagC = (& git -C $push ls-remote origin "refs/tags/v0.4.1^{}") -replace "`t.*$"
    Check 'push: a patch version another plan took is raised to the next patch' ($run.Code -eq 0 -and $tagC -eq $shaC) "$($run.Output) | tag=$tagC"

    $oldStyle = $changelog -replace '## \[Unreleased\]', "## [Unreleased]`n`n### Changed`n`n- Old-style entry."
    $shaD = Add-Commit $push @{ 'CHANGELOG.md' = $oldStyle; 'changelog.d/plan-d.md' = "### Changed`n`n- D change.`n" } 'Plan D'
    Set-Pulls $shaD 'Release: v0.5.0'
    $run = Invoke-Publish $push @('-Commit', $shaD)
    $notesD = if (Test-Path -LiteralPath (Join-Path $releases 'v0.5.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.5.0') } else { '' }
    Check 'push: a line that [Unreleased] gained joins the entry files under one heading' ($run.Code -eq 0 -and ([regex]::Matches($notesD, '### Changed')).Count -eq 1 -and $notesD.IndexOf('- Old-style entry.') -ge 0 -and $notesD.IndexOf('- Old-style entry.') -lt $notesD.IndexOf('- D change.')) "$($run.Output) | $notesD"

    # A merge whose own run never tagged it, and that a later release's commit contains, gets no tag of its own (the
    # template's ADR-0963): neither a full clone nor a shallow one of the older merge offers a version above it.
    $late = New-EntryClone 'late'
    $shaLateA = Add-Commit $late @{ 'changelog.d/plan-a.md' = "### Added`n`n- Late A.`n" } 'Plan A'
    $lateShallow = Join-Path $temp 'late-shallow'
    & git clone -q --depth 1 --branch main ('file:///' + ((Join-Path $temp 'late.git') -replace '\\', '/')) $lateShallow 2>$null
    $shaLateB = Add-Commit $late @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- Late B.`n" } 'Plan B'
    Set-Pulls $shaLateB 'Release: v0.3.1'
    $null = Invoke-Publish $late @('-Commit', $shaLateB)
    $lateNotes = Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.1')
    Set-Pulls $shaLateA 'Release: v0.3.0'
    $runs = @(foreach ($clone in $late, $lateShallow) { foreach ($more in @(), @('-WhatIf')) { Invoke-Publish $clone (@('-Commit', $shaLateA) + $more) } })
    $wrong = @($runs | Where-Object { $_.Code -ne 0 -or -not $_.Output.Contains("The release v0.3.1 contains $shaLateA, so it is this merge's release: nothing to tag.") } | ForEach-Object { "exit $($_.Code): $($_.Output)" })
    Check 'later release: a merge it contains gets no tag, in a full clone and a shallow one, with and without -WhatIf' (-not $wrong -and $lateNotes.Contains('- Late A.') -and $lateNotes.Contains('- Late B.') -and ((Get-OriginTag $late) -join ' ') -ceq 'v0.2.0 v0.3.1') "$($wrong -join ' | ') | $((Get-OriginTag $late) -join ' ') | $lateNotes"

    Remove-Item -LiteralPath (Join-Path $releases 'v0.3.1') -Force
    $run = Invoke-Publish $late @('-Commit', $shaLateA)
    $lateAgain = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.1')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.1') } else { '' }
    Check 'later release: its missing GitHub release is published with its own notes, those of every merge it holds' ($run.Code -eq 0 -and $lateAgain -ceq $lateNotes) "exit $($run.Code): $($run.Output) | $lateAgain"

    $run = Invoke-Publish $late @('-Commit', $shaLateA)
    $calls = Get-Content -Raw -LiteralPath (Join-Path $releases 'calls.log')
    Check 'later release: one GitHub has already is published no second time' ($run.Code -eq 0 -and $run.Output.Contains('GitHub has the release v0.3.1 already.') -and -not $run.Output.Contains('has the tag v0.3.1 already') -and $calls -notmatch 'tag_name=') "exit $($run.Code): $($run.Output) | $calls"

    # Under release: tag the script asks GitHub for no release, missing or not.
    Remove-Item -LiteralPath (Join-Path $releases 'v0.3.1') -Force
    $lateAgents = Join-Path $late 'AGENTS.md'
    $lateLanding = Get-Content -Raw -LiteralPath $lateAgents
    Set-Content -LiteralPath $lateAgents -Encoding utf8NoBOM -Value "# Test`n`n## Landing`n`n- release: tag"
    $run = Invoke-Publish $late @('-Commit', $shaLateA)
    $calls = Get-Content -Raw -LiteralPath (Join-Path $releases 'calls.log')
    Check 'later release: under release: tag nothing is published' ($run.Code -eq 0 -and $run.Output.Contains("The release v0.3.1 contains $shaLateA") -and $calls -notmatch '/releases' -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.3.1'))) "exit $($run.Code): $($run.Output) | $calls"
    Set-Content -LiteralPath $lateAgents -Encoding utf8NoBOM -NoNewline -Value $lateLanding

    # A later release whose commit's changelog names another version, which has no tag, as newest: v0.3.0 is the
    # lowest tag that contains the merge now.
    $shaLateC = Add-Commit $late @{ 'CHANGELOG.md' = $changelog -replace '## \[Unreleased\]', "## [Unreleased]`n`n## [0.7.0] - 2026-11-20`n`n### Added`n`n- Late C." } 'Plan C'
    & git -C $late push -q origin "${shaLateC}:refs/tags/v0.3.0" 2>$null
    $run = Invoke-Publish $late @('-Commit', $shaLateA)
    Check 'later release: one whose changelog names another version as newest stops the script' ($run.Code -ne 0 -and ($run.Output -replace '\s*\n[\s|]*', ' ').Contains('v0.3.0 has no GitHub release, and CHANGELOG.md at its commit') -and -not (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0'))) "exit $($run.Code): $($run.Output)"

    # Each read that tells whether a later release contains the merge stops the script when it fails, with its own
    # message. A version tag on a tree is one git merge-base can't read, and one the clone lacks, so the script
    # fetches it. A stand-in for git upload-pack fails one call to the remote: the first two read its tags, the
    # third its newest commit and the fourth the history.
    & git -C $late push -q origin 'HEAD^{tree}:refs/tags/v0.2.5' 2>$null
    $lateTags = (Get-OriginTag $late) -join ' '
    $uploadPack = (Join-Path $temp 'upload-pack.sh') -replace '\\', '/'
    [IO.File]::WriteAllText($uploadPack, "echo call >> `"`$0.calls`"`n[ `$(wc -l < `"`$0.calls`") -eq `"`$LATE_FAILS_AT`" ] && exit 1`nexec git upload-pack `"`$@`"`n")
    & git -C $late config remote.origin.uploadpack "sh '$uploadPack'"
    $wrong = @(foreach ($case in @(1, "Can't read the tags of origin"), @(2, "Can't read the tags of origin"), @(3, "Can't read the newest commit of origin"), @(4, "Can't fetch the history of origin"), @(0, "Can't tell whether the release v0.2.5 contains $shaLateA")) {
            Remove-Item -LiteralPath "$uploadPack.calls" -ErrorAction SilentlyContinue
            $env:LATE_FAILS_AT = $case[0]
            try { $run = Invoke-Publish $late @('-Commit', $shaLateA) } finally { $env:LATE_FAILS_AT = $null }
            if ($run.Code -eq 0 -or -not ($run.Output -replace '\s*\n[\s|]*', ' ').Contains($case[1])) { "call $($case[0]): exit $($run.Code): $($run.Output)" }
        })
    & git -C $late config --unset remote.origin.uploadpack
    $lateTagsNow = (Get-OriginTag $late) -join ' '
    Check 'later release: a failed read of the tags, the newest commit, the history or a tag''s commit stops the script, saying which, and tags nothing' (-not $wrong -and $lateTagsNow -ceq $lateTags) "$($wrong -join ' | ') | $lateTags, then $lateTagsNow"

    # Without entry files, the later release's notes are its section of the changelog at its commit.
    $section = New-Clone 'late-section' '- release: tag+release'
    $shaSectionA = Add-Commit $section @{ 'a.txt' = 'a' } 'Plan A'
    $shaSectionB = Add-Commit $section @{ 'CHANGELOG.md' = $changelog -replace '## \[Unreleased\]', "## [Unreleased]`n`n## [0.3.0] - 2026-11-20`n`n### Added`n`n- Section B." } 'Plan B'
    & git -C $section push -q origin "${shaSectionB}:refs/tags/v0.3.0" 2>$null
    Set-Pulls $shaSectionA 'Release: v0.3.0'
    $run = Invoke-Publish $section @('-Commit', $shaSectionA)
    $sectionNotes = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    Check 'later release: without entry files, its missing GitHub release is published with its changelog section' ($run.Code -eq 0 -and $sectionNotes.Contains('- Section B.') -and -not $sectionNotes.Contains('The second thing.')) "exit $($run.Code): $($run.Output) | $sectionNotes"

    # Several entry files in one release come in the order they reached the branch, not by name, also in a
    # shallow clone like the release workflow's.
    $order = New-EntryClone 'order'
    $null = Add-Commit $order @{ 'changelog.d/zz-first.md' = "### Added`n`n- Z first.`n" } 'A plan without a Release: line'
    $shaO = Add-Commit $order @{ 'changelog.d/aa-second.md' = "### Added`n`n- A second.`n" } 'Plan with a Release: line'
    Set-Pulls $shaO 'Release: v0.3.0'
    $shallow = Join-Path $temp 'order-shallow'
    & git clone -q --depth 1 --branch main ('file:///' + ((Join-Path $temp 'order.git') -replace '\\', '/')) $shallow 2>$null
    & git -C $shallow config user.name 'Test'
    & git -C $shallow config user.email 'test@example.com'
    & git -C $shallow config core.hooksPath ''
    $shallowBefore = (& git -C $shallow rev-parse --is-shallow-repository)
    $run = Invoke-Publish $shallow @('-Commit', $shaO)
    $notesO = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    Check 'order: a shallow clone''s release lists the entry files of several merges in the order they reached the branch, not by name' ($run.Code -eq 0 -and $shallowBefore -eq 'true' -and $notesO.IndexOf('- Z first.') -ge 0 -and $notesO.IndexOf('- Z first.') -lt $notesO.IndexOf('- A second.')) "$($run.Output) | shallow=$shallowBefore | $notesO"
    Remove-Item -LiteralPath (Join-Path $releases 'v0.3.0') -Force
    & git -C $order push -q origin --delete refs/tags/v0.3.0 2>$null
    $run = Invoke-Publish $order @('-Commit', $shaO)
    $notesO = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    Check 'order: a full clone''s release lists them in that order too' ($run.Code -eq 0 -and $notesO.IndexOf('- Z first.') -ge 0 -and $notesO.IndexOf('- Z first.') -lt $notesO.IndexOf('- A second.')) "$($run.Output) | $notesO"

    # A merge with nothing to publish exits before it reads the remote's tags.
    $early = New-Clone 'early' '- release: tag+release' "# Changelog`n`n## [Unreleased]`n"
    & git -C $early remote set-url origin (Join-Path $temp 'missing.git')
    Set-Pulls (& git -C $early rev-parse HEAD) 'No release line.'
    $run = Invoke-Publish $early @('-Commit', (& git -C $early rev-parse HEAD))
    Check 'early exit: a merge with nothing to publish exits 0 before it reads the remote''s tags' ($run.Code -eq 0 -and $run.Output -match 'has no release section yet: nothing to publish') "$($run.Code) | $($run.Output)"

    # Two plans branch from one commit, each with an entry file of its own; they merge one after the other with no
    # merge or renumber step, and the second release takes the next free version.
    $two = New-EntryClone 'two'
    & git -C $two checkout -q -b plan-a main
    Set-Content -LiteralPath (Join-Path $two 'changelog.d/plan-a.md') -Encoding utf8NoBOM -Value "### Added`n`n- Plan A's feature.`n"
    Set-Content -LiteralPath (Join-Path $two 'a.txt') -Encoding utf8NoBOM -Value 'a'
    & git -C $two add .
    & git -C $two commit -q -m 'Plan A'
    & git -C $two checkout -q -b plan-b main
    Set-Content -LiteralPath (Join-Path $two 'changelog.d/plan-b.md') -Encoding utf8NoBOM -Value "### Fixed`n`n- Plan B's fix.`n"
    Set-Content -LiteralPath (Join-Path $two 'b.txt') -Encoding utf8NoBOM -Value 'b'
    & git -C $two add .
    & git -C $two commit -q -m 'Plan B'
    & git -C $two checkout -q main

    & git -C $two merge -q --no-ff -m 'Merge plan-a' plan-a
    & git -C $two push -q origin main 2>$null
    $mergeA = & git -C $two rev-parse HEAD
    Set-Pulls $mergeA 'Release: v0.3.0'
    $runA = Invoke-Publish $two @('-Commit', $mergeA)

    & git -C $two merge-tree --write-tree main plan-b | Out-Null
    $treeCode = $LASTEXITCODE
    & git -C $two merge -q --no-ff -m 'Merge plan-b' plan-b
    $mergeCode = $LASTEXITCODE
    & git -C $two push -q origin main 2>$null
    $mergeB = & git -C $two rev-parse HEAD
    Set-Pulls $mergeB 'Release: v0.3.0'
    $runB = Invoke-Publish $two @('-Commit', $mergeB)

    $twoA = (& git -C $two ls-remote origin 'refs/tags/v0.3.0^{}') -replace "`t.*$"
    $twoB = (& git -C $two ls-remote origin 'refs/tags/v0.4.0^{}') -replace "`t.*$"
    $twoNotesA = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    $twoNotesB = if (Test-Path -LiteralPath (Join-Path $releases 'v0.4.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.4.0') } else { '' }
    $changelogMain = (& git -C $two show 'main:CHANGELOG.md') -join "`n"
    $changelogTag = (& git -C $two show 'v0.2.0:CHANGELOG.md') -join "`n"
    Check 'two plans: the second branch merges with no conflict after the first landed' ($treeCode -eq 0 -and $mergeCode -eq 0) "merge-tree=$treeCode merge=$mergeCode"
    Check 'two plans: the first merge is released as v0.3.0 with only its own entry' ($runA.Code -eq 0 -and $twoA -eq $mergeA -and $twoNotesA -match "- Plan A's feature\." -and $twoNotesA -notmatch "Plan B's fix\.") "$($runA.Output) | tag=$twoA | $twoNotesA"
    Check 'two plans: the second merge is released as v0.4.0 with only its own entry' ($runB.Code -eq 0 -and $twoB -eq $mergeB -and $twoNotesB -match "- Plan B's fix\." -and $twoNotesB -notmatch "Plan A's feature\.") "$($runB.Output) | tag=$twoB | $twoNotesB"
    Check 'two plans: CHANGELOG.md is the same after both releases' ($changelogMain -ceq $changelogTag) 'CHANGELOG.md differs from v0.2.0'

    # A changelog section an older plan wrote, with no tag yet, is released with the entry files merged since the previous tag.
    $section = New-EntryClone 'section'
    Add-Commit $section @{ 'changelog.d/plan-e.md' = "### Fixed`n`n- E fix.`n" } 'Plan E' | Out-Null
    $withSection = $changelog -replace '## \[Unreleased\]', "## [Unreleased]`n`n## [0.3.0] - 2026-12-01`n`n### Added`n`n- Section thing."
    $shaSection = Add-Commit $section @{ 'CHANGELOG.md' = $withSection } 'Section 0.3.0'
    Set-Pulls $shaSection 'Release: v0.3.0'
    $run = Invoke-Publish $section @('-Commit', $shaSection)
    $sectionTag = (& git -C $section ls-remote origin 'refs/tags/v0.3.0^{}') -replace "`t.*$"
    $sectionFile = Join-Path $releases 'v0.3.0'
    $sectionNotes = if (Test-Path -LiteralPath $sectionFile) { Get-Content -Raw -LiteralPath $sectionFile } else { '' }
    Check 'section: an older plan''s untagged section is released with the entry files merged since the previous tag' ($run.Code -eq 0 -and $sectionTag -eq $shaSection -and $sectionNotes -match '- Section thing\.' -and $sectionNotes -match '- E fix\.') "$($run.Output) | tag=$sectionTag | $sectionNotes"

    $tagsBefore = @(Get-OriginTag $section) -join ','
    $shaF = Add-Commit $section @{ 'changelog.d/plan-f.md' = "### Fixed`n`n- F fix.`n" } 'Plan F'
    Set-Pulls $shaF 'No release line.'
    $run = Invoke-Publish $section @('-Commit', $shaF)
    $sectionAfter = if (Test-Path -LiteralPath $sectionFile) { Get-Content -Raw -LiteralPath $sectionFile } else { '' }
    $releaseFiles = @(Get-ChildItem -LiteralPath $releases -File | Where-Object { $_.Name -like 'v*' } | ForEach-Object Name) -join ','
    Check 'section: a merge without a Release: line after a tagged section publishes nothing' ($run.Code -eq 0 -and (@(Get-OriginTag $section) -join ',') -ceq $tagsBefore -and $releaseFiles -ceq 'v0.2.0,v0.3.0' -and $sectionAfter -ceq $sectionNotes) "$($run.Output) | tags=$(@(Get-OriginTag $section) -join ',') | files=$releaseFiles"

    # A pre-release project's release is all of [Unreleased] and every entry file, the catalog.
    Get-ChildItem -LiteralPath $releases -File | Where-Object Name -ne 'calls.log' | Remove-Item -Force
    $catalog = "# Changelog`n`n## [Unreleased]`n`n### Added`n`n- Catalog entry.`n"
    $pre = New-Clone 'pre' "- release: tag+release`n- pre-release: untracked" -Changelog $catalog -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    $shaG = Add-Commit $pre @{ 'changelog.d/plan-g.md' = "### Added`n`n- G thing.`n" } 'Plan G'
    Set-Pulls $shaG 'Release: v0.1.0'
    $run = Invoke-Publish $pre @('-Commit', $shaG)
    $preTag = (& git -C $pre ls-remote origin 'refs/tags/v0.1.0^{}') -replace "`t.*$"
    $preFile = Join-Path $releases 'v0.1.0'
    $preNotes = if (Test-Path -LiteralPath $preFile) { Get-Content -Raw -LiteralPath $preFile } else { '' }
    Check 'pre-release: the first release has the catalog and the entry file under one heading' ($run.Code -eq 0 -and $preTag -eq $shaG -and ([regex]::Matches($preNotes, '### Added')).Count -eq 1 -and $preNotes -match '- Catalog entry\.' -and $preNotes -match '- G thing\.') "$($run.Output) | tag=$preTag | $preNotes"

    $shaH = Add-Commit $pre @{ 'changelog.d/plan-h.md' = "### Added`n`n- H thing.`n" } 'Plan H'
    Set-Pulls $shaH 'Release: v0.2.0'
    $run = Invoke-Publish $pre @('-Commit', $shaH)
    $preFileH = Join-Path $releases 'v0.2.0'
    $preNotesH = if (Test-Path -LiteralPath $preFileH) { Get-Content -Raw -LiteralPath $preFileH } else { '' }
    Check 'pre-release: the next release has every entry' ($run.Code -eq 0 -and $preNotesH -match '- Catalog entry\.' -and $preNotesH -match '- G thing\.' -and $preNotesH -match '- H thing\.') "$($run.Output) | $preNotesH"

    # -Find names an entry release that no push started, and finds nothing once it is tagged and published.
    $find = New-EntryClone 'find'
    $shaFindA = Add-Commit $find @{ 'changelog.d/plan-a.md' = "### Added`n`n- A thing.`n" } 'Plan A'
    Set-Pulls $shaFindA 'Release: v0.3.0'
    $found = Invoke-Find $find
    Check 'find: an untagged entry release is named' ($found.Code -eq 0 -and $found.Found -ceq $shaFindA) "$($found.Output) | found=$($found.Found)"

    $null = Invoke-Publish $find @('-Commit', $shaFindA)
    $found = Invoke-Find $find
    Check 'find: nothing is named once the release is tagged and published' ($found.Code -eq 0 -and $found.Found -ceq '') "$($found.Output) | found=$($found.Found)"

    $shaFindB = Add-Commit $find @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- B fix.`n" } 'Plan B'
    Set-Pulls $shaFindB 'Release: v0.3.0'
    $found = Invoke-Find $find
    $run = Invoke-Publish $find @('-Commit', $shaFindB)
    $findTag = (& git -C $find ls-remote origin 'refs/tags/v0.4.0^{}') -replace "`t.*$"
    Check 'find: a later entry release whose version another plan took is named and tagged with the next version' ($found.Code -eq 0 -and $found.Found -ceq $shaFindB -and $run.Code -eq 0 -and $findTag -eq $shaFindB) "$($found.Output) | found=$($found.Found) | $($run.Output) | tag=$findTag"

    # A release whose merge a later commit on the default branch reverted before it was tagged is skipped, not failed,
    # even by a run that tags only the commit it tested.
    $reverted = New-EntryClone 'find-reverted'
    $shaRevertedA = Add-Commit $reverted @{ 'changelog.d/plan-a.md' = "### Added`n`n- A thing.`n" } 'Plan A'
    Set-Pulls $shaRevertedA 'Release: v0.3.0'
    & git -C $reverted revert --no-edit $shaRevertedA 2>&1 | Out-Null
    & git -C $reverted push -q origin HEAD:refs/heads/main 2>$null
    $found = Invoke-Find $reverted @('-RequireCommit')
    Check 'find: a release that a later commit reverted before it was tagged is skipped, not failed, and the run says so' ($found.Code -eq 0 -and $found.Found -ceq '' -and $found.Output -match 'reverted it on the default branch') "$($found.Output) | found=$($found.Found)"

    # A project with entry files and no changelog releases from its entry files, and -Find names the release.
    $noLog = New-EntryClone 'no-changelog'
    & git -C $noLog rm -q CHANGELOG.md
    $shaNoLog = Add-Commit $noLog @{ 'changelog.d/plan-a.md' = "### Added`n`n- No-log A.`n" } 'Plan A'
    Set-Pulls $shaNoLog 'Release: v0.3.0'
    $found = Invoke-Find $noLog
    Check 'no changelog: -Find names an untagged entry release' ($found.Code -eq 0 -and $found.Found -ceq $shaNoLog) "$($found.Output) | found=$($found.Found)"
    $run = Invoke-Publish $noLog @('-Commit', $shaNoLog)
    $noLogTag = (& git -C $noLog ls-remote origin 'refs/tags/v0.3.0^{}') -replace "`t.*$"
    $noLogNotes = if (Test-Path -LiteralPath (Join-Path $releases 'v0.3.0')) { Get-Content -Raw -LiteralPath (Join-Path $releases 'v0.3.0') } else { '' }
    Check 'no changelog: the entry release is tagged on its commit and published with its entry files' ($run.Code -eq 0 -and $noLogTag -eq $shaNoLog -and $noLogNotes -match '- No-log A\.') "$($run.Output) | tag=$noLogTag | $noLogNotes"
    $plainNoLog = New-Clone 'no-changelog-plain' '- release: tag+release'
    & git -C $plainNoLog rm -q CHANGELOG.md
    $shaPlain = Add-Commit $plainNoLog @{ 'a.txt' = 'a' } 'A plan without entry files'
    Set-Pulls $shaPlain 'Release: v0.3.0'
    $run = Invoke-Publish $plainNoLog @('-Commit', $shaPlain)
    Check 'no changelog and no entry files: nothing to publish' ($run.Code -eq 0 -and $run.Output -match 'CHANGELOG\.md is missing: nothing to publish') $run.Output

    # -Fold moves the entries of published releases into the changelog: one section per tag that has none, the link
    # lines, and the files and [Unreleased] lines it took in removed.
    $fold = New-EntryClone 'fold'
    $withLinks = ($changelog -replace '\[0\.2\.0\]: ', "[unreleased]: https://example.com/compare/v0.2.0...HEAD`n[0.2.0]: ")
    Add-Commit $fold @{ 'CHANGELOG.md' = $withLinks } 'Links' | Out-Null
    $withOld = $withLinks -replace '## \[Unreleased\]', "## [Unreleased]`n`n### Changed`n`n- Old entry."
    $env:GIT_AUTHOR_DATE = '2026-12-01T12:00:00'
    $shaFoldA = Add-Commit $fold @{ 'CHANGELOG.md' = $withOld; 'changelog.d/plan-a.md' = "### Added`n`n- A.`n" } 'Plan A'
    $env:GIT_AUTHOR_DATE = '2026-12-02T12:00:00'
    $shaFoldB = Add-Commit $fold @{ 'changelog.d/plan-b.md' = "### Added`n`n- B.`n" } 'Plan B'
    Remove-Item Env:GIT_AUTHOR_DATE -ErrorAction SilentlyContinue
    Add-Commit $fold @{ 'changelog.d/plan-c.md' = "### Added`n`n- C.`n" } 'Plan C' | Out-Null
    & git -C $fold tag -a v0.3.0 -m 'v0.3.0' $shaFoldA
    & git -C $fold tag -a v0.4.0 -m 'v0.4.0' $shaFoldB
    & git -C $fold push -q origin refs/tags/v0.3.0 refs/tags/v0.4.0 2>$null
    $changelogPath = Join-Path $fold 'CHANGELOG.md'
    $foldBefore = Get-Content -Raw -LiteralPath $changelogPath

    $run = Invoke-Publish $fold @('-Fold', '-WhatIf')
    $status = @(& git -C $fold status --porcelain)
    Check 'fold: -WhatIf names the releases and files and changes nothing' ($run.Code -eq 0 -and $run.Output -match 'v0\.3\.0, v0\.4\.0' -and $run.Output -match 'changelog\.d/plan-a\.md' -and (Get-Content -Raw -LiteralPath $changelogPath) -ceq $foldBefore -and -not $status.Count -and (Test-Path -LiteralPath (Join-Path $fold 'changelog.d/plan-a.md'))) "$($run.Output) | status=$($status -join ',')"

    $run = Invoke-Publish $fold @('-Fold')
    $text = Get-Content -Raw -LiteralPath $changelogPath
    $order = @([regex]::Matches($text, '(?m)^## \[(?<n>[^\]]+)\](?: - (?<d>\S+))?') | ForEach-Object { "$($_.Groups['n'].Value) $($_.Groups['d'].Value)".Trim() }) -join ', '
    Check 'fold: the sections come newest first, with the tags'' dates' ($run.Code -eq 0 -and $run.Output -match 'Folded 2 release' -and $order -ceq 'Unreleased, 0.4.0 2026-12-02, 0.3.0 2026-12-01, 0.2.0 2026-11-08, 0.1.0 2026-11-01') "$($run.Output) | $order"

    $section030 = if ($text -match '(?s)## \[0\.3\.0\] - 2026-12-01\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { '' }
    Check 'fold: a release''s section has its entry file and the [Unreleased] line it took in' ($section030 -match '- A\.' -and $section030 -match '- Old entry\.' -and $section030 -notmatch '- B\.') $section030

    $unreleased = if ($text -match '(?s)## \[Unreleased\]\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { 'no section' }
    Check 'fold: [Unreleased] loses the line and its heading' ($unreleased -notmatch 'Old entry' -and $unreleased -notmatch '### ') $unreleased

    Check 'fold: the entry files taken in are deleted and the others stay' ((-not (Test-Path -LiteralPath (Join-Path $fold 'changelog.d/plan-a.md'))) -and -not (Test-Path -LiteralPath (Join-Path $fold 'changelog.d/plan-b.md')) -and (Test-Path -LiteralPath (Join-Path $fold 'changelog.d/plan-c.md')) -and (Test-Path -LiteralPath (Join-Path $fold 'changelog.d/README.md'))) ((Get-ChildItem -LiteralPath (Join-Path $fold 'changelog.d') | ForEach-Object Name) -join ', ')

    $linkLines = @($text -split '\r?\n' | Where-Object { $_ -match '^\[[^\]]+\]:' }) -join ' | '
    $expectedLinks = '[unreleased]: https://example.com/compare/v0.4.0...HEAD | [0.4.0]: https://example.com/compare/v0.3.0...v0.4.0 | [0.3.0]: https://example.com/compare/v0.2.0...v0.3.0 | [0.2.0]: https://example.com/compare/v0.1.0...v0.2.0'
    Check 'fold: the link lines follow the new sections' ($linkLines -ceq $expectedLinks) $linkLines

    $run = Invoke-Publish $fold @('-Fold')
    Check 'fold: a second fold has nothing to do' ($run.Code -eq 0 -and $run.Output -match 'Nothing to fold\.' -and (Get-Content -Raw -LiteralPath $changelogPath) -ceq $text) $run.Output

    # An entry file stays until a fold, so an edit after its release reaches the fold, while the release's notes stay as
    # published; a file that is gone is read at the tag.
    $foldEdited = New-EntryClone 'fold-edited'
    $shaEdited = Add-Commit $foldEdited @{ 'changelog.d/plan-a.md' = "### Added`n`n- As published.`n"; 'changelog.d/plan-b.md' = "### Fixed`n`n- Deleted later.`n" } 'Plans A and B'
    & git -C $foldEdited tag -a v0.3.0 -m 'v0.3.0' $shaEdited
    Add-Commit $foldEdited @{ 'changelog.d/plan-a.md' = "### Changed`n`n- As corrected.`n" } 'Correct A' | Out-Null
    & git -C $foldEdited rm -q changelog.d/plan-b.md
    & git -C $foldEdited commit -q -m 'Delete B'
    $notesFile = Join-Path $temp 'edited-notes.md'
    $noted = Invoke-Publish $foldEdited @('-Notes', 'v0.3.0', '-OutFile', $notesFile)
    $notesText = "$(Get-Content -Raw -LiteralPath $notesFile -ErrorAction SilentlyContinue)"
    $run = Invoke-Publish $foldEdited @('-Fold')
    $text = Get-Content -Raw -LiteralPath (Join-Path $foldEdited 'CHANGELOG.md')
    $section = if ($text -match '(?s)## \[0\.3\.0\][^\n]*\n(?<body>.*?)\r?\n## ') { $Matches.body } else { '' }
    Check 'fold: an entry file edited after its release is folded with its edited text, and one already deleted with its text at the tag' ($run.Code -eq 0 -and $section -match '### Changed\r?\n\r?\n- As corrected\.' -and $section -match '- Deleted later\.' -and $section -notmatch 'As published' -and $noted.Code -eq 0 -and $notesText -match '- As published\.' -and $notesText -notmatch 'As corrected' -and -not (Test-Path -LiteralPath (Join-Path $foldEdited 'changelog.d/plan-a.md'))) "$($run.Output) | $section | $notesText"

    # A project with entry files and no changelog: -Fold creates it, with the preamble and [Unreleased] the planning
    # commands give a new changelog, and folds each release into it.
    $foldNoLog = New-EntryClone 'fold-no-changelog'
    & git -C $foldNoLog rm -q CHANGELOG.md
    $shaNoLogFold = Add-Commit $foldNoLog @{ 'changelog.d/plan-a.md' = "### Added`n`n- Fold A.`n" } 'Plan A'
    & git -C $foldNoLog tag -a v0.3.0 -m 'v0.3.0' $shaNoLogFold
    $run = Invoke-Publish $foldNoLog @('-Fold')
    $createdLog = Join-Path $foldNoLog 'CHANGELOG.md'
    $text = if (Test-Path -LiteralPath $createdLog) { Get-Content -Raw -LiteralPath $createdLog } else { '' }
    Check 'fold: a project with entry files and no changelog gets one, with its preamble, [Unreleased] and each release''s section' ($run.Code -eq 0 -and $text.StartsWith("# Changelog`n`nAll notable changes to this project will be documented in this file.`n") -and $text -match '(?m)^## \[Unreleased\]\r?$' -and $text -match '(?s)## \[0\.3\.0\] - \S+\r?\n\r?\n### Added\r?\n\r?\n- Fold A\.' -and -not (Test-Path -LiteralPath (Join-Path $foldNoLog 'changelog.d/plan-a.md'))) "$($run.Output) | $text"

    # -Notes writes a version's notes by ADR-0081's rule and tags and publishes nothing (the template's ADR-0087).
    $notes = New-EntryClone 'notes'
    $shaNA = Add-Commit $notes @{ 'changelog.d/plan-a.md' = "### Added`n`n- Notes A.`n" } 'Plan A'
    & git -C $notes tag -a v0.3.0 -m 'v0.3.0' $shaNA
    $null = Add-Commit $notes @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- Notes B.`n" } 'Plan B'
    $tagsBefore = @(Get-OriginTag $notes) -join ','
    $notesFile = Join-Path $temp 'notes-030.md'
    $run = Invoke-Publish $notes @('-Notes', 'v0.3.0', '-OutFile', $notesFile)
    $text = if (Test-Path -LiteralPath $notesFile) { Get-Content -Raw -LiteralPath $notesFile } else { '' }
    Check 'notes: a tagged version''s notes are the entry files its tag added, read at the tag though HEAD moved on, with no gh call and no tag pushed' ($run.Code -eq 0 -and $text -match '### Added' -and $text -match '- Notes A\.' -and $text -notmatch 'Notes B' -and $text -notmatch 'The second thing' -and -not (Test-Path -LiteralPath (Join-Path $releases 'calls.log')) -and (@(Get-OriginTag $notes) -join ',') -ceq $tagsBefore) "$($run.Output) | $text"

    $notesFile = Join-Path $temp 'notes-040.md'
    $run = Invoke-Publish $notes @('-Notes', '0.4.0', '-OutFile', $notesFile)
    $text = if (Test-Path -LiteralPath $notesFile) { Get-Content -Raw -LiteralPath $notesFile } else { '' }
    Check 'notes: an untagged version''s notes, at -Commit, are the entry files since the newest tag below it' ($run.Code -eq 0 -and $text -match '- Notes B\.' -and $text -notmatch 'Notes A') "$($run.Output) | $text"

    $notesFile = Join-Path $temp 'notes-020.md'
    $run = Invoke-Publish $notes @('-Notes', 'v0.2.0', '-OutFile', $notesFile)
    $text = if (Test-Path -LiteralPath $notesFile) { Get-Content -Raw -LiteralPath $notesFile } else { '' }
    Check 'notes: a version with a changelog section has that section' ($run.Code -eq 0 -and $text -match '- The second thing\.' -and $text -notmatch 'The first thing') "$($run.Output) | $text"
    $bytes = if (Test-Path -LiteralPath $notesFile) { [IO.File]::ReadAllBytes($notesFile) } else { [byte[]]@() }
    Check 'notes: the notes file has LF line endings alone and ends with one line feed' ($bytes.Count -gt 1 -and $bytes -notcontains 13 -and $bytes[-1] -eq 10 -and $bytes[-2] -ne 10) "bytes: $($bytes.Count), carriage returns: $(@($bytes | Where-Object { $_ -eq 13 }).Count)"

    $preNotes = New-Clone 'notes-pre' "- release: none`n- pre-release: untracked" -Changelog $catalog -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n"; 'changelog.d/plan-g.md' = "### Added`n`n- G thing.`n" }
    $notesFile = Join-Path $temp 'notes-pre.md'
    $run = Invoke-Publish $preNotes @('-Notes', 'v0.1.0', '-OutFile', $notesFile)
    $text = if (Test-Path -LiteralPath $notesFile) { Get-Content -Raw -LiteralPath $notesFile } else { '' }
    Check 'notes: under release: none, a pre-release project''s notes are the catalog and every entry file' ($run.Code -eq 0 -and $text -match '- Catalog entry\.' -and $text -match '- G thing\.' -and ([regex]::Matches($text, '### Added')).Count -eq 1) "$($run.Output) | $text"

    $notesFile = Join-Path $temp 'notes-bad.md'
    $run = Invoke-Publish $notes @('-Notes', 'v1.2', '-OutFile', $notesFile)
    Check 'notes: a version that isn''t major.minor.patch fails and writes nothing' ($run.Code -ne 0 -and $run.Output -match '-Notes takes a release version' -and -not (Test-Path -LiteralPath $notesFile)) $run.Output

    $run = Invoke-Publish $notes @('-Notes', 'v0.3.0')
    Check 'notes: -Notes without -OutFile fails' ($run.Code -ne 0 -and $run.Output -match '-Notes needs -OutFile') $run.Output

    $plain = New-Clone 'notes-plain' '- release: tag'
    $notesFile = Join-Path $temp 'notes-none.md'
    $run = Invoke-Publish $plain @('-Notes', 'v0.9.0', '-OutFile', $notesFile)
    # The error view wraps a long message onto lines that start with "|", which the match joins again.
    Check 'notes: a version with no section and no entry files fails and writes nothing' ($run.Code -ne 0 -and (($run.Output -replace '\r?\n\s*\|\s*', ' ') -replace '\s+', ' ') -match 'there are no notes to write' -and -not (Test-Path -LiteralPath $notesFile)) $run.Output

    $blank = New-Clone 'notes-blank' '- release: tag' -Changelog ($changelog -replace '## \[0\.2\.0\]', "## [0.3.0] - 2026-01-01`n`n## [0.2.0]")
    $notesFile = Join-Path $temp 'notes-blank.md'
    $run = Invoke-Publish $blank @('-Notes', 'v0.3.0', '-OutFile', $notesFile)
    Check 'notes: a version whose section is blank fails and writes nothing' ($run.Code -ne 0 -and (($run.Output -replace '\r?\n\s*\|\s*', ' ') -replace '\s+', ' ') -match 'are empty: nothing to write' -and -not (Test-Path -LiteralPath $notesFile)) $run.Output

    $notesFile = Join-Path $temp 'notes-capital.md'
    $run = Invoke-Publish $notes @('-Notes', 'V0.3.0', '-OutFile', $notesFile)
    Check 'notes: a version with a capital V fails' ($run.Code -ne 0 -and $run.Output -match '-Notes takes a release version' -and -not (Test-Path -LiteralPath $notesFile)) $run.Output

    # Under release: none no merge releases an entry file, so -Fold also folds the ones no release published into [Unreleased] (the template's ADR-0087).
    $noneLog = $changelog -replace '## \[Unreleased\]', "## [Unreleased]`n`n### Changed`n`n- Old entry."
    $none = New-Clone 'fold-none' '- release: none' -Changelog $noneLog -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    $null = Add-Commit $none @{ 'changelog.d/plan-b.md' = "### Changed`n`n- B change.`n" } 'Plan B'
    $null = Add-Commit $none @{ 'changelog.d/plan-a.md' = "### Added`n`n- A thing.`n" } 'Plan A'
    $nonePath = Join-Path $none 'CHANGELOG.md'
    $noneBefore = Get-Content -Raw -LiteralPath $nonePath

    $run = Invoke-Publish $none @('-Fold', '-WhatIf')
    $status = @(& git -C $none status --porcelain)
    Check 'fold under release: none: -WhatIf names the entry files in the order they reached the branch and changes nothing' ($run.Code -eq 0 -and $run.Output -match 'release: none' -and $run.Output -match 'changelog\.d/plan-b\.md, changelog\.d/plan-a\.md' -and (Get-Content -Raw -LiteralPath $nonePath) -ceq $noneBefore -and -not $status.Count) "$($run.Output) | status=$($status -join ',')"

    $run = Invoke-Publish $none @('-Fold')
    $text = Get-Content -Raw -LiteralPath $nonePath
    $unreleased = if ($text -match '(?s)## \[Unreleased\]\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { 'no section' }
    Check 'fold under release: none: [Unreleased] holds every entry, one heading per group' ($run.Code -eq 0 -and $run.Output -match 'Folded 2 entry file' -and ([regex]::Matches($unreleased, '### Changed')).Count -eq 1 -and $unreleased.IndexOf('### Added') -ge 0 -and $unreleased.IndexOf('### Added') -lt $unreleased.IndexOf('### Changed') -and $unreleased.IndexOf('- Old entry.') -ge 0 -and $unreleased.IndexOf('- Old entry.') -lt $unreleased.IndexOf('- B change.') -and $unreleased -match '- A thing\.') "$($run.Output) | $unreleased"

    Check 'fold under release: none: the entry files are deleted, README.md stays and no release section is added' ((-not (Test-Path -LiteralPath (Join-Path $none 'changelog.d/plan-a.md'))) -and -not (Test-Path -LiteralPath (Join-Path $none 'changelog.d/plan-b.md')) -and (Test-Path -LiteralPath (Join-Path $none 'changelog.d/README.md')) -and ([regex]::Matches($text, '(?m)^## \[')).Count -eq 3 -and $text.Contains('[0.2.0]: https://example.com/compare/v0.1.0...v0.2.0')) $text

    $run = Invoke-Publish $none @('-Fold')
    Check 'fold under release: none: a second fold has nothing to do' ($run.Code -eq 0 -and $run.Output -match 'Nothing to fold\.' -and (Get-Content -Raw -LiteralPath $nonePath) -ceq $text) $run.Output

    $hand = New-Clone 'fold-hand' '- release: none' -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    & git -C $hand tag -a v0.2.0 -m 'v0.2.0'
    $shaHand = Add-Commit $hand @{ 'changelog.d/plan-a.md' = "### Added`n`n- Hand A.`n" } 'Plan A'
    & git -C $hand tag -a v0.3.0 -m 'v0.3.0' $shaHand
    $null = Add-Commit $hand @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- Hand B.`n" } 'Plan B'
    $run = Invoke-Publish $hand @('-Fold')
    $text = Get-Content -Raw -LiteralPath (Join-Path $hand 'CHANGELOG.md')
    $section030 = if ($text -match '(?s)## \[0\.3\.0\] - \S+\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { 'no section' }
    $unreleased = if ($text -match '(?s)## \[Unreleased\]\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { 'no section' }
    Check 'fold under release: none: a hand release''s tag becomes its section and a later entry file goes to [Unreleased]' ($run.Code -eq 0 -and $section030 -match '- Hand A\.' -and $section030 -notmatch 'Hand B' -and $unreleased -match '- Hand B\.' -and $unreleased -notmatch 'Hand A' -and (-not (Test-Path -LiteralPath (Join-Path $hand 'changelog.d/plan-a.md'))) -and -not (Test-Path -LiteralPath (Join-Path $hand 'changelog.d/plan-b.md'))) "$($run.Output) | $text"

    $preNone = New-Clone 'fold-none-pre' "- release: none`n- pre-release: untracked" -Changelog $catalog -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    $shaPre = Add-Commit $preNone @{ 'changelog.d/plan-a.md' = "### Added`n`n- Pre A.`n" } 'Plan A'
    & git -C $preNone tag -a v0.3.0 -m v0.3.0 $shaPre
    $null = Add-Commit $preNone @{ 'changelog.d/plan-b.md' = "### Fixed`n`n- Pre B.`n" } 'Plan B'
    $run = Invoke-Publish $preNone @('-Fold')
    $text = Get-Content -Raw -LiteralPath (Join-Path $preNone 'CHANGELOG.md')
    $unreleased = if ($text -match '(?s)## \[Unreleased\]\r?\n(?<body>.*?)(\r?\n## |\z)') { $Matches.body } else { 'no section' }
    Check 'fold under release: none: a pre-release: untracked project''s v0.x tag doesn''t count, so every entry file goes to [Unreleased]' ($run.Code -eq 0 -and $unreleased -match '- Catalog entry\.' -and $unreleased -match '- Pre A\.' -and $unreleased -match '- Pre B\.' -and $text -notmatch '(?m)^## \[0\.3\.0\]' -and (-not (Test-Path -LiteralPath (Join-Path $preNone 'changelog.d/plan-a.md'))) -and -not (Test-Path -LiteralPath (Join-Path $preNone 'changelog.d/plan-b.md'))) "$($run.Output) | $text"

    # A changelog whose oldest release section is a stable version: a tag below 1.0.0 whose tree has entry files gets no
    # section, also under pre-release: tracked.
    $stableFirst = New-Clone 'fold-stable-first' "- release: tag+release`n- pre-release: tracked" -Changelog "# Changelog`n`n## [Unreleased]`n`n## [1.0.0] - 2026-11-20`n`n### Added`n`n- Everything.`n" -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    $shaStable = Add-Commit $stableFirst @{ 'changelog.d/plan-a.md' = "### Added`n`n- Stable A.`n" } 'Plan A'
    & git -C $stableFirst tag -a v0.3.0 -m v0.3.0 $shaStable
    $run = Invoke-Publish $stableFirst @('-Fold')
    Check 'fold: once the oldest release section is a stable version, a tag below 1.0.0 gets no section, also under pre-release: tracked' ($run.Code -eq 0 -and $run.Output -match 'Nothing to fold\.') $run.Output

    # Without AGENTS.md, -Notes and -Fold run as under release: none (the template's ADR-0087).
    $bare = New-Clone 'no-agents' '- release: none' -Files @{ 'changelog.d/README.md' = "# Changelog Entries`n" }
    $null = Add-Commit $bare @{ 'changelog.d/plan-a.md' = "### Added`n`n- Bare A.`n" } 'Plan A'
    Remove-Item -LiteralPath (Join-Path $bare 'AGENTS.md')

    $notesBare = Join-Path $temp 'notes-bare.md'
    $run = Invoke-Publish $bare @('-Notes', 'v0.3.0', '-OutFile', $notesBare)
    Check 'no AGENTS.md: -Notes writes the entry files'' notes' ($run.Code -eq 0 -and (Test-Path -LiteralPath $notesBare) -and (Get-Content -Raw -LiteralPath $notesBare).Contains('- Bare A.')) $run.Output

    $run = Invoke-Publish $bare
    Check 'no AGENTS.md: a plain run still publishes nothing' ($run.Code -eq 0 -and $run.Output -match 'AGENTS\.md is missing' -and -not (Test-Path -LiteralPath (Join-Path $releases 'calls.log'))) $run.Output

    $run = Invoke-Publish $bare @('-Fold')
    $text = Get-Content -Raw -LiteralPath (Join-Path $bare 'CHANGELOG.md')
    $unreleased = if ($text -match '(?s)## \[Unreleased\]\r?\n(?<body>.*?)\r?\n## ') { $Matches.body } else { 'no section' }
    Check 'no AGENTS.md: -Fold writes the entry files into [Unreleased]' ($run.Code -eq 0 -and $run.Output -match 'Folded 1 entry file' -and $unreleased -match '- Bare A\.' -and -not (Test-Path -LiteralPath (Join-Path $bare 'changelog.d/plan-a.md'))) "$($run.Output) | $text"
} finally {
    Remove-Item Env:CHANGELOG_ENTRIES_TEST_RELEASES -ErrorAction SilentlyContinue
    Remove-Item Env:GIT_AUTHOR_DATE -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) { "Changelog entry tests: FAILED ($($failures.Count))"; exit 1 }
'Changelog entry tests: PASSED'
# The last git or pwsh call above may have failed on purpose; a caller that reads $LASTEXITCODE, as CI's pwsh shell does, sees 0.
exit 0
