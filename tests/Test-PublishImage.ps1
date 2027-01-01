<#
.SYNOPSIS
    Test the steps of the template's container-image.yml and publish-image.yml, run from their lines with stand-ins.

.DESCRIPTION
    Runs, with stand-ins for gh, docker, crane, cosign and the registry, these steps of publish-image.yml and
    container-image.yml, each from its lines:
    - The images step: pairs each Dockerfile with its name, the repository's for one unnamed image, lowercased and
      sorted by name in ordinal order, refuses a missing or empty entry, a name twice and one the registry doesn't take,
      and writes the matrix, the builds (one per image and platform, with its native runner) and the platforms, refusing
      a platform no runner hosts, one in another case, an empty one and one twice.
    - The record step: uploads one image.json that lists every image's entry, with its index digest and its platforms,
      in the matrix's order, and one image as a list of one; uploads nothing for a release that holds the same record;
      fails without rewriting another record, before reading the release on a missing or wrong entry, naming a failed
      upload, a failed release lookup and a failed read of the held image.json.
    - The visibility step: a public package gets no warning, a private one a warning and a summary line naming its page
      under orgs/ or users/, and a failed read, an answer without visibility or one that isn't JSON a notice naming
      the call, each exiting 0.
    - The gates: the version step passes a run on the tag and refuses one on a branch; in a temporary repository, the
      default-branch check passes a tag on main, writing the commit it checked, refuses one off it, naming main, as
      publish.yml's does, and its release-line check passes a protected line's tag and refuses on a failed rules read,
      and names git merge-base's exit code when git can't compare; the commit check passes a tag a protected release
      line holds, naming the line and reading its rules, refuses one on a branch whose rules don't protect it,
      refuses naming the branch when the rules can't be read, and reads no rules for a tag on main; the release check
      passes a mutable release and refuses an immutable or missing one.
    - The push step: pushes each platform's image by digest and then one index under the version tag only after a 404,
      pushes nothing for a tag the registry holds, writes the index's digest and the platforms it reads, and fails,
      writing no digest, on any other status, a tag missing from five reads after the push, a digest that isn't sha256,
      a failed crane push, index creation, docker load, login or tag, and an index that misses a platform, has an extra
      image or is a plain manifest. A tag the registry lists only at a later read after the push passes.
    - The digest steps: the publish job's hands the entry's digest and its platforms' digests on, and the attest job's
      the index's and the platform's, each refusing an entry for another image or without a sha256 digest.
    - The attest pre-check and verify steps: attested=true or attested=false from gh attestation verify, exiting 0
      either way, and a failure naming gh attestation verify.
    - The SBOM steps: the same for the SPDX predicate type https://spdx.dev/Document/v2.3, verifying the platform's and
      the index's digest.
    - The cosign steps: the sign step signs only the digests that don't verify yet, with --yes, and names a failed
      cosign sign; the verify step checks the index and every platform and names the cosign verify that failed. With
      PUBLIC_PACKAGES true, an anonymous verify that fails fails the step, naming each digest and the answer, and one
      that passes ends with "verified anonymously too".
    - The image check step, the same lines in both workflows: no <Dockerfile>.test.ps1 passes, one that exits 0 gets
      -Image and -Platform, and one that exits non-zero fails naming it and its exit code.
    - The release workflows step: a blank answer writes workflows=[], a workflow with a workflow_dispatch trigger and a
      tag input is listed in the answer's order, and a missing file, no trigger, no tag input, publish-image.yml, a path
      outside .github/workflows/ and a name twice are refused; the dispatch step starts each on the tag with the tag
      as input, and lets the next start when one fails, then fails naming it, unless one of six looks, ten seconds
      apart, finds more runs of it on the tag than before its dispatch; it says unknown when the runs can't be read.
    - container-image.yml's Container image step, which passes only for a Build and scan result of success and fails
      naming failure, cancelled or skipped.
    It doesn't run publish-image.yml's if: conditions, which only GitHub evaluates; tests/Test-Template.ps1 checks
    them as text. Also runs publish.yml's default-branch and release-line check, which shares the fixture. Prints PASS
    or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-PublishImage.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}

$temp = Join-Path ([IO.Path]::GetTempPath()) "publish-image-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $temp | Out-Null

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
    # publish-image.yml's images step, from reading the answers to writing the matrix, run in a pwsh process of its own.
    $imageLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish-image.yml.jinja') | ForEach-Object { $_.Trim() })
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$dockerfiles = @(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"platforms=') })
    $imagesStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'images step: publish-image.yml has the lines this test runs' ($imagesStep.Count -gt 0 -and @($imagesStep | Where-Object { $_.StartsWith('[Array]::Sort(') }).Count -eq 1) "lines: $($imagesStep.Count)"
    # The three lines the step writes for the given entries, each a key, an image and a Dockerfile, and platforms: the
    # matrix, the builds (image by image, then platform by platform) and the platforms.
    function Get-MatrixLine([string[][]]$Entries, [string[]]$Platforms = @('linux/amd64')) {
        $matrix = 'matrix={"include":[' + (@($Entries | ForEach-Object { '{"key":"' + $_[0] + '","image":"' + $_[1] + '","dockerfile":"' + $_[2] + '"}' }) -join ',') + ']}'
        $builds = 'builds={"include":[' + (@(foreach ($e in $Entries) { foreach ($p in $Platforms) {
            '{"key":"' + $e[0] + '","arch":"' + $p.Split('/')[1] + '","image":"' + $e[1] + '","dockerfile":"' + $e[2] + '","platform":"' + $p + '","runner":"' + $(if ($p -ceq 'linux/arm64') { 'ubuntu-24.04-arm' } else { 'ubuntu-latest' }) + '"}' } }) -join ',') + ']}'
        (@($matrix, $builds, "platforms=$($Platforms -join ',')")) -join "`n"
    }
    $imageCases = @(
        @{ Name = 'repository name'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'Project.Template' }; Output = Get-MatrixLine (, @('1', 'ghcr.io/ncodegroup/project.template', 'Dockerfile')) }
        @{ Name = 'container_image answer'; Vars = @{ DOCKERFILES = 'src/api/Dockerfile'; IMAGE_NAMES = 'platform/api'; REPOSITORY_NAME = 'Project.Template' }; Output = Get-MatrixLine (, @('1', 'ghcr.io/ncodegroup/platform/api', 'src/api/Dockerfile')) }
        @{ Name = 'two images'; Vars = @{ DOCKERFILES = 'src/worker/Dockerfile, src/api/Dockerfile'; IMAGE_NAMES = 'worker, Platform/API'; REPOSITORY_NAME = 'r' }; Output = Get-MatrixLine @(@('1', 'ghcr.io/ncodegroup/platform/api', 'src/api/Dockerfile'), @('2', 'ghcr.io/ncodegroup/worker', 'src/worker/Dockerfile')) }
        @{ Name = 'ordinal order'; Vars = @{ DOCKERFILES = 'a/Dockerfile, b/Dockerfile'; IMAGE_NAMES = 'tools_x, tools1'; REPOSITORY_NAME = 'r' }; Output = Get-MatrixLine @(@('1', 'ghcr.io/ncodegroup/tools1', 'b/Dockerfile'), @('2', 'ghcr.io/ncodegroup/tools_x', 'a/Dockerfile')) }
        @{ Name = 'two images on two platforms'; Vars = @{ DOCKERFILES = 'src/worker/Dockerfile, src/api/Dockerfile'; IMAGE_NAMES = 'worker, api'; REPOSITORY_NAME = 'r'; PLATFORMS = 'linux/amd64, linux/arm64' }; Output = Get-MatrixLine @(@('1', 'ghcr.io/ncodegroup/api', 'src/api/Dockerfile'), @('2', 'ghcr.io/ncodegroup/worker', 'src/worker/Dockerfile')) @('linux/amd64', 'linux/arm64') }
        @{ Name = 'one arm64 platform'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r'; PLATFORMS = 'linux/arm64' }; Output = Get-MatrixLine (, @('1', 'ghcr.io/ncodegroup/r', 'Dockerfile')) @('linux/arm64') }
        @{ Name = 'a platform no runner hosts'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r'; PLATFORMS = 'linux/s390x' }; Refused = 'names ''linux/s390x''' }
        @{ Name = 'a platform in another case'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r'; PLATFORMS = 'Linux/AMD64' }; Refused = 'names ''Linux/AMD64''' }
        @{ Name = 'an empty platform'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r'; PLATFORMS = 'linux/amd64,' }; Refused = 'name linux/amd64, linux/arm64 or both' }
        @{ Name = 'a platform twice'; Vars = @{ DOCKERFILES = 'Dockerfile'; IMAGE_NAMES = ''; REPOSITORY_NAME = 'r'; PLATFORMS = 'linux/arm64, linux/arm64' }; Refused = 'names a platform twice' }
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
        $vars = @{ OWNER = 'NCodeGroup'; PLATFORMS = '' }
        foreach ($name in $case.Vars.Keys) { $vars[$name] = $case.Vars[$name] }
        $result = Invoke-StepLine $imagesStep $vars
        $ok = if ($case.Output) { $result.Code -eq 0 -and $result.GitHubOutput.Trim().Replace("`r`n", "`n") -ceq $case.Output }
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
    $apiPlatforms = '[{"platform":"linux/amd64","digest":"sha256:' + ('1' * 64) + '"},{"platform":"linux/arm64","digest":"sha256:' + ('2' * 64) + '"}]'
    $workerPlatforms = '[{"platform":"linux/amd64","digest":"sha256:' + ('3' * 64) + '"},{"platform":"linux/arm64","digest":"sha256:' + ('4' * 64) + '"}]'
    $apiEntry = '{"image":"ghcr.io/o/api","tag":"1.2.3","digest":"' + $digest + '","platforms":' + $apiPlatforms + '}'
    $workerEntry = '{"image":"ghcr.io/o/worker","tag":"1.2.3","digest":"' + $workerDigest + '","platforms":' + $workerPlatforms + '}'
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
            GH_REPO = 'o/r'; TAG = 'v1.2.3'; VERSION = '1.2.3'; MATRIX = $Matrix; IMAGE_PLATFORMS = 'linux/amd64,linux/arm64'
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
    Check 'record step: a release without image.json gets one upload of every image''s entry, in the matrix''s order, as one compact list, with a summary line for each' ($recorded.Code -eq 0 -and (& $uploads $recorded) -eq 1 -and $recorded.Uploaded -ceq $expected -and $recorded.Summary.Contains("Recorded ghcr.io/o/api:1.2.3 at $digest for linux/amd64 and linux/arm64 on the release v1.2.3.") -and $recorded.Summary.Contains("Recorded ghcr.io/o/worker:1.2.3 at $workerDigest for linux/amd64 and linux/arm64 on the release v1.2.3.")) "$detail; uploaded: $($recorded.Uploaded)"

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
        'platforms missing'          = @{ '1' = $apiEntry; '2' = $workerEntry.Replace(',"platforms":' + $workerPlatforms, '') }
        'one platform missing'       = @{ '1' = $apiEntry; '2' = $workerEntry.Replace(',{"platform":"linux/arm64","digest":"sha256:' + ('4' * 64) + '"}', '') }
        'platforms in another order' = @{ '1' = $apiEntry; '2' = $workerEntry.Replace($workerPlatforms, '[{"platform":"linux/arm64","digest":"sha256:' + ('4' * 64) + '"},{"platform":"linux/amd64","digest":"sha256:' + ('3' * 64) + '"}]') }
        'a platform digest not sha256' = @{ '1' = $apiEntry; '2' = $workerEntry.Replace('sha256:' + ('4' * 64), 'sha512:' + ('4' * 64)) }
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
    $ancestryEnd = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"The tagged commit is on') })
    $ancestryStep = if ($at -ge 0 -and $ancestryEnd -gt $at) { @($imageLines[$at..$ancestryEnd]) } else { @() }
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($release.immutable -eq $true)') })
    $releaseStep = if ($at -ge 2 -and $imageLines[$at - 2].StartsWith('$release = gh api')) { @($imageLines[($at - 2)..$at]) } else { @() }
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$path = $env:IMAGE.Substring(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"platforms=$(ConvertTo-Json') })
    $pushStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    $ancestryHasRules = $ancestryStep.Count -ge 2 -and $ancestryStep[0].StartsWith('git merge-base --is-ancestor HEAD') -and @($ancestryStep | Where-Object { $_.StartsWith('$types = @(gh api "repos/$env:GH_REPO/rules/branches/') }).Count -ge 1
    Check 'image gates: publish-image.yml has the lines this test runs' ($ancestryHasRules -and $ancestryStep[-1].StartsWith('"The tagged commit is on') -and $releaseStep.Count -eq 3 -and @($pushStep | Where-Object { $_.StartsWith('docker buildx imagetools create ') }).Count -eq 1) "lines: $($ancestryStep.Count), $($releaseStep.Count), $($pushStep.Count)"
    $stop = '$ErrorActionPreference = ''Stop'''

    # The version step's tag check and the line after it, which refuses a run that isn't on the tag.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($env:TAG -cnotmatch ') })
    $refStep = if ($at -ge 0 -and $imageLines[$at + 1].StartsWith('if ($env:REF -cne ')) { @($imageLines[$at..($at + 1)]) } else { @() }
    $onTag = Invoke-StepLine (@($stop) + $refStep) @{ TAG = 'v1.2.3'; REF = 'refs/tags/v1.2.3' }
    $onBranch = Invoke-StepLine (@($stop) + $refStep) @{ TAG = 'v1.2.3'; REF = 'refs/heads/main' }
    Check 'image gates: the version step passes a run on the tag and refuses one on a branch, saying to set Use workflow from to the tag' ($refStep.Count -eq 2 -and $onTag.Code -eq 0 -and $onBranch.Code -ne 0 -and $onBranch.Output.Contains('Use workflow from set to the tag')) "lines: $($refStep.Count); exit $($onTag.Code), $($onBranch.Code); output: $($onTag.Output) | $($onBranch.Output)"

    # A temporary repository whose tag v1.0.0 is on main, as origin/main, and whose tag v1.0.1 is on a commit after it.
    $ancestry = Join-Path $temp 'ancestry'
    & git -c init.defaultBranch=main init -q $ancestry
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'On main'
    & git -C $ancestry tag v1.0.0
    & git -C $ancestry update-ref refs/remotes/origin/main HEAD
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'Off main'
    & git -C $ancestry tag v1.0.1
    # v1.0.2 is on release/v1.0, branched from v1.0.0, and v1.0.3 on feature/x; both are remote branches of the clone.
    & git -C $ancestry switch -q -c release/v1.0 v1.0.0
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'On a release line'
    & git -C $ancestry tag v1.0.2
    & git -C $ancestry update-ref refs/remotes/origin/release/v1.0 HEAD
    & git -C $ancestry switch -q -c feature/x v1.0.0
    & git -C $ancestry -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'On a feature branch'
    & git -C $ancestry tag v1.0.3
    & git -C $ancestry update-ref refs/remotes/origin/feature/x HEAD
    function Invoke-AncestryStep([string]$Tag, [string]$Branch = 'main', [string[]]$Lines = $ancestryStep, [hashtable]$Extra = @{}) {
        & git -C $ancestry checkout -q --detach $Tag
        Push-Location -LiteralPath $ancestry
        try { Invoke-StepLine (@($stop) + $Lines) (@{ DEFAULT_BRANCH = $Branch } + $Extra) } finally { Pop-Location }
    }
    $onMain = Invoke-AncestryStep 'v1.0.0'
    Check 'image gates: the default-branch check passes a tag whose commit main holds' ($onMain.Code -eq 0 -and $onMain.Output.Trim() -ceq 'The tagged commit is on main.') "exit $($onMain.Code); output: $($onMain.Output)"
    $offMain = Invoke-AncestryStep 'v1.0.1'
    Check 'image gates: the default-branch check refuses a tag whose commit main doesn''t hold, naming main' ($offMain.Code -ne 0 -and $offMain.Output.Contains('names a commit that isn''t on main')) "exit $($offMain.Code); output: $($offMain.Output)"
    $noBranch = Invoke-AncestryStep 'v1.0.0' 'gone'
    Check 'image gates: the default-branch check fails naming git merge-base and its exit code when git can''t compare' ($noBranch.Code -ne 0 -and $noBranch.Output.Contains('git merge-base failed with exit code 128') -and -not $noBranch.Output.Contains('isn''t on')) "exit $($noBranch.Code); output: $($noBranch.Output)"
    # A stand-in for gh that answers a branch's rules from PUBLISH_IMAGE_TEST_RULES, a JSON object of rule types by
    # encoded branch name, or fails when PUBLISH_IMAGE_TEST_RULES_FAIL is set; it logs each call.
    $rulesGh = Join-Path $temp 'rules-gh.ps1'
    $rulesLog = Join-Path $temp 'rules-log'
    Set-Content -LiteralPath $rulesGh -Encoding utf8NoBOM -Value @'
$prefix = 'repos/o/r/rules/branches/'
if ($args[0] -eq 'api' -and "$($args[1])".StartsWith($prefix) -and $args[2] -eq '--jq' -and $args[3] -eq '.[].type') {
    Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value ($args -join ' ')
    if ($env:PUBLISH_IMAGE_TEST_RULES_FAIL) {
        [Console]::Error.WriteLine('gh: Server Error (HTTP 500)')
        exit 1
    }
    $branch = $args[1].Substring($prefix.Length)
    $rules = ConvertFrom-Json $env:PUBLISH_IMAGE_TEST_RULES -AsHashtable
    if ($rules.ContainsKey($branch)) { $rules[$branch] }
    exit 0
}
exit 2
'@
    $rulesJson = '{"release%2Fv1.0":["deletion","non_fast_forward","pull_request"],"feature%2Fx":["deletion"]}'
    function Invoke-RulesStep([string]$Tag, [string]$Fail = '', [string[]]$Lines = $ancestryStep) {
        Remove-Item -LiteralPath $rulesLog -ErrorAction SilentlyContinue
        $prelude = @("function gh { & pwsh -NoProfile -File '$rulesGh' @args }")
        $result = Invoke-AncestryStep $Tag 'main' ($prelude + $Lines) @{ GH_REPO = 'o/r'; PUBLISH_IMAGE_TEST_RULES = $rulesJson; PUBLISH_IMAGE_TEST_RULES_FAIL = $Fail; PUBLISH_IMAGE_TEST_LOG = $rulesLog }
        $result | Add-Member -NotePropertyName Log -NotePropertyValue "$(if (Test-Path -LiteralPath $rulesLog) { Get-Content -Raw -LiteralPath $rulesLog })"
        $result
    }
    $onLine = Invoke-RulesStep 'v1.0.2'
    Check 'image gates: the commit check passes a tag a protected release line holds, naming the line' ($onLine.Code -eq 0 -and $onLine.Output.Trim() -ceq 'The tagged commit is on release/v1.0.' -and $onLine.Log.Contains('rules/branches/release%2Fv1.0')) "exit $($onLine.Code); output: $($onLine.Output); log: $($onLine.Log)"
    $onFeature = Invoke-RulesStep 'v1.0.3'
    Check 'image gates: the commit check refuses a tag on a branch whose rules don''t protect it' ($onFeature.Code -ne 0 -and $onFeature.Output.Contains('isn''t on main or on a protected release line')) "exit $($onFeature.Code); output: $($onFeature.Output); log: $($onFeature.Log)"
    $unreadRules = Invoke-RulesStep 'v1.0.2' '1'
    Check 'image gates: the commit check refuses when the rules can''t be read, naming the branch' ($unreadRules.Code -ne 0 -and $unreadRules.Output.Contains('couldn''t read the rules of the branch release/v1.0')) "exit $($unreadRules.Code); output: $($unreadRules.Output)"
    $mainRules = Invoke-RulesStep 'v1.0.0'
    Check 'image gates: the commit check reads no rules for a tag on main' ($mainRules.Code -eq 0 -and -not $mainRules.Log.Trim()) "exit $($mainRules.Code); output: $($mainRules.Output); log: $($mainRules.Log)"
    # The check's first lines read the tag's commit and refuse one that isn't the run's own commit, GITHUB_SHA; its last
    # line hands that commit to anything that reads it.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('git merge-base --is-ancestor HEAD') })
    $tagLines = @(if ($at -ge 3 -and $imageLines[$at - 3].StartsWith('$tagCommit = ') -and $imageLines[$at - 1].StartsWith('if ($tagCommit -cne $env:GITHUB_SHA)')) { $imageLines[($at - 3)..($at - 1)] })
    $commitLine = @(if ($at -ge 0) { $imageLines | Where-Object { $_.StartsWith('"commit=') } })
    $onMainCommit = (& git -C $ancestry rev-parse v1.0.0) -join ''
    $offMainCommit = (& git -C $ancestry rev-parse v1.0.1) -join ''
    $checked = Invoke-AncestryStep 'v1.0.0' 'main' ($tagLines + $ancestryStep + $commitLine) @{ TAG = 'v1.0.0'; GITHUB_SHA = $onMainCommit }
    Check 'image gates: the default-branch check passes a tag on the run''s own commit and writes that commit' ($tagLines.Count -eq 3 -and $commitLine.Count -eq 1 -and $checked.Code -eq 0 -and $checked.GitHubOutput.Trim() -ceq "commit=$onMainCommit") "exit $($checked.Code); output: $($checked.Output); GITHUB_OUTPUT: $($checked.GitHubOutput)"
    $moved = Invoke-AncestryStep 'v1.0.0' 'main' ($tagLines + $ancestryStep + $commitLine) @{ TAG = 'v1.0.1'; GITHUB_SHA = $onMainCommit }
    Check 'image gates: the default-branch check refuses a tag that names another commit than the run''s, naming both, and writes no commit' ($moved.Code -ne 0 -and $moved.Output.Contains("now names $offMainCommit, not this run's commit $onMainCommit") -and $moved.Output.Contains('ADR-0073') -and -not $moved.GitHubOutput.Contains('commit=')) "exit $($moved.Code); output: $($moved.Output); GITHUB_OUTPUT: $($moved.GitHubOutput)"
    $noTag = Invoke-AncestryStep 'v1.0.0' 'main' ($tagLines + $ancestryStep + $commitLine) @{ TAG = 'v9.9.9'; GITHUB_SHA = $onMainCommit }
    Check 'image gates: the default-branch check fails naming git rev-parse for a tag the clone lacks' ($noTag.Code -ne 0 -and $noTag.Output.Contains('git rev-parse failed') -and -not $noTag.GitHubOutput.Contains('commit=')) "exit $($noTag.Code); output: $($noTag.Output)"
    # publish.yml, which packs a .NET library's packages, has the same default-branch and release-line check.
    $publishLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish.yml') | ForEach-Object { $_.Trim() })
    $at = [Array]::FindIndex($publishLines, [Predicate[string]] { param($l) $l.StartsWith('git merge-base --is-ancestor HEAD') })
    $publishEnd = [Array]::FindIndex($publishLines, [Predicate[string]] { param($l) $l.StartsWith('"The tagged commit is on') })
    $publishAncestry = if ($at -ge 0 -and $publishEnd -gt $at) { @($publishLines[$at..$publishEnd]) } else { @() }
    $publishHasRules = $publishAncestry.Count -ge 2 -and $publishAncestry[0].StartsWith('git merge-base --is-ancestor HEAD') -and @($publishAncestry | Where-Object { $_.StartsWith('$types = @(gh api "repos/$env:GH_REPO/rules/branches/') }).Count -ge 1
    $publishOffMain = Invoke-AncestryStep 'v1.0.1' 'main' $publishAncestry
    Check 'publish gates: publish.yml''s default-branch check refuses a tag whose commit main doesn''t hold, naming main' ($publishHasRules -and $publishOffMain.Code -ne 0 -and $publishOffMain.Output.Contains('names a commit that isn''t on main')) "lines: $($publishAncestry.Count); exit $($publishOffMain.Code); output: $($publishOffMain.Output)"
    $publishOnLine = Invoke-RulesStep 'v1.0.2' '' $publishAncestry
    Check 'publish gates: publish.yml''s commit check passes a tag a protected release line holds, naming the line' ($publishOnLine.Code -eq 0 -and $publishOnLine.Output.Trim() -ceq 'The tagged commit is on release/v1.0.' -and $publishOnLine.Log.Contains('rules/branches/release%2Fv1.0')) "exit $($publishOnLine.Code); output: $($publishOnLine.Output); log: $($publishOnLine.Log)"
    $publishUnread = Invoke-RulesStep 'v1.0.2' '1' $publishAncestry
    Check 'publish gates: publish.yml''s commit check refuses, naming the branch, when the rules can''t be read' ($publishUnread.Code -ne 0 -and $publishUnread.Output.Contains('couldn''t read the rules of the branch release/v1.0')) "exit $($publishUnread.Code); output: $($publishUnread.Output)"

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

    # Stand-ins for the registry, docker and crane, defined before the push step's lines: the token request answers a
    # token; each manifest read answers the next status in PUBLISH_IMAGE_TEST_ANSWERS, a comma-separated list, with
    # PUBLISH_IMAGE_TEST_DIGEST as its Docker-Content-Digest; docker exits 1 for the command that
    # PUBLISH_IMAGE_TEST_DOCKER_FAIL names (login, create or inspect) and 0 for the rest, and prints
    # PUBLISH_IMAGE_TEST_INDEX for inspect; crane digest prints PUBLISH_IMAGE_TEST_CRANE_DIGEST or a digest of its
    # platform, and exits 1 for the command PUBLISH_IMAGE_TEST_CRANE_FAIL names and for each of the first
    # PUBLISH_IMAGE_TEST_PUSH_FAILS pushes; Start-Sleep sleeps not at all, and Get-Random gives the largest number it
    # can, so each wait, with its random part, is known; every call is logged to PUBLISH_IMAGE_TEST_LOG.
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
    $sub = if ($args[0] -eq 'buildx') { $args[2] } else { $args[0] }
    $global:LASTEXITCODE = if ($sub -eq $env:PUBLISH_IMAGE_TEST_DOCKER_FAIL) { 1 } else { 0 }
    if ($sub -eq 'inspect') { $env:PUBLISH_IMAGE_TEST_INDEX }
}
$global:pushes = 0
function Start-Sleep([int]$Seconds) { Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "sleep $Seconds" }
function Get-Random([int]$Maximum) { $Maximum - 1 }
function crane {
    Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "crane $($args -join ' ')"
    $global:LASTEXITCODE = if ($args[0] -eq $env:PUBLISH_IMAGE_TEST_CRANE_FAIL) { 1 } else { 0 }
    if ($args[0] -eq 'push' -and $global:pushes++ -lt [int]$env:PUBLISH_IMAGE_TEST_PUSH_FAILS) { $global:LASTEXITCODE = 1 }
    if ($args[0] -eq 'digest') {
        if ($env:PUBLISH_IMAGE_TEST_CRANE_DIGEST) { $env:PUBLISH_IMAGE_TEST_CRANE_DIGEST }
        elseif ("$($args[2])".Contains('-amd64/')) { "sha256:$('a' * 64)" } else { "sha256:$('b' * 64)" }
    }
}
'@ -split "`n"
    $imageDigest = "sha256:$('c' * 64)"
    $amdDigest = "sha256:$('a' * 64)"
    $armDigest = "sha256:$('b' * 64)"
    function New-TestIndex($Manifests, [string]$MediaType = 'application/vnd.oci.image.index.v1+json') {
        ConvertTo-Json -InputObject ([ordered]@{ schemaVersion = 2; mediaType = $MediaType; manifests = @($Manifests) }) -Depth 5 -Compress
    }
    function New-TestManifest([string]$Arch, [string]$Digest, [string]$Os = 'linux') {
        [ordered]@{ mediaType = 'application/vnd.oci.image.manifest.v1+json'; digest = $Digest; size = 1; platform = [ordered]@{ architecture = $Arch; os = $Os } }
    }
    $twoImages = @((New-TestManifest 'amd64' $amdDigest), (New-TestManifest 'arm64' $armDigest))
    $goodIndex = New-TestIndex $twoImages
    function Invoke-PushStep([string]$Answers, [string]$Digest = $imageDigest, [string]$DockerFail = '', [string]$Index = $goodIndex, [string]$CraneFail = '', [string]$CraneDigest = '', [int]$PushFails = 0) {
        if (Test-Path -LiteralPath $pushLog) { Remove-Item -LiteralPath $pushLog }
        $variables = @{
            ACTOR = 'octocat'; TOKEN = 'run-token'; IMAGE = 'ghcr.io/o/platform/api'; VERSION = '1.2.3'
            KEY = 'api'; IMAGE_PLATFORMS = 'linux/amd64,linux/arm64'
            PUBLISH_IMAGE_TEST_LOG = $pushLog; PUBLISH_IMAGE_TEST_ANSWERS = $Answers; PUBLISH_IMAGE_TEST_DIGEST = $Digest
            PUBLISH_IMAGE_TEST_DOCKER_FAIL = $DockerFail; PUBLISH_IMAGE_TEST_INDEX = $Index
            PUBLISH_IMAGE_TEST_CRANE_FAIL = $CraneFail; PUBLISH_IMAGE_TEST_CRANE_DIGEST = $CraneDigest; PUBLISH_IMAGE_TEST_PUSH_FAILS = "$PushFails"
        }
        $result = Invoke-StepLine ($pushStandIns + $pushStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $pushLog) { Get-Content -LiteralPath $pushLog })
        $result
    }
    $callsStarting = { param($r, $prefix) @($r.Calls | Where-Object { $_.StartsWith($prefix) }).Count }
    $manifest = 'Head https://ghcr.io/v2/o/platform/api/manifests/1.2.3'
    $ref = 'ghcr.io/o/platform/api'
    $inspectCall = "docker buildx imagetools inspect --raw $ref@$imageDigest"
    $platformsOutput = "platforms=$(ConvertTo-Json -InputObject @([ordered]@{ platform = 'linux/amd64'; digest = $amdDigest }, [ordered]@{ platform = 'linux/arm64'; digest = $armDigest }) -Compress)"

    $pushed = Invoke-PushStep '404,200'
    $want = @('token https://ghcr.io/token?service=ghcr.io&scope=repository:o/platform/api:pull,push', 'docker login ghcr.io --username octocat --password-stdin', $manifest,
        'crane digest --tarball container-image/container-image-api-amd64/image.tar', 'crane digest --tarball container-image/container-image-api-arm64/image.tar',
        "crane push container-image/container-image-api-amd64/image.tar $ref@$amdDigest", "crane push container-image/container-image-api-arm64/image.tar $ref@$armDigest",
        "docker buildx imagetools create --tag ${ref}:1.2.3 $ref@$amdDigest $ref@$armDigest", $manifest, $inspectCall) -join ' | '
    $detail = "exit $($pushed.Code); calls: $($pushed.Calls -join ' | '); output: $($pushed.Output); GITHUB_OUTPUT: $($pushed.GitHubOutput)"
    Check 'image gates: the push step pushes each platform by digest and then one index under a tag the registry answers 404 for, and writes the digest and platforms' ($pushed.Code -eq 0 -and ($pushed.Calls -join ' | ') -ceq $want -and (@($pushed.GitHubOutput -split "`r?`n" | Where-Object { $_ }) -join '|') -ceq "digest=$imageDigest|$platformsOutput") $detail

    $heldTag = Invoke-PushStep '200'
    $detail = "exit $($heldTag.Code); calls: $($heldTag.Calls -join ' | '); output: $($heldTag.Output); GITHUB_OUTPUT: $($heldTag.GitHubOutput)"
    Check 'image gates: the push step pushes nothing for a tag the registry answers 200 for, reads its index and writes the digest and platforms' ($heldTag.Code -eq 0 -and (& $callsStarting $heldTag 'crane ') -eq 0 -and (& $callsStarting $heldTag 'docker buildx imagetools create') -eq 0 -and (& $callsStarting $heldTag $inspectCall) -eq 1 -and $heldTag.Output.Contains('nothing is pushed') -and (@($heldTag.GitHubOutput -split "`r?`n" | Where-Object { $_ }) -join '|') -ceq "digest=$imageDigest|$platformsOutput") $detail

    $wrong = foreach ($status in '401', '500') {
        $result = Invoke-PushStep $status
        if (-not ($result.Code -ne 0 -and (& $callsStarting $result 'crane ') -eq 0 -and (& $callsStarting $result 'docker buildx') -eq 0 -and $result.Output.Contains("The registry answered HTTP $status") -and -not $result.GitHubOutput.Trim())) { "${status}: exit $($result.Code); calls: $($result.Calls -join ' | '); output: $($result.Output)" }
    }
    Check 'image gates: the push step fails on a 401 or a 500, pushing nothing and writing no digest' (-not $wrong) (@($wrong) -join ' || ')

    $late = Invoke-PushStep '404,404,404,200'
    $detail = "exit $($late.Code); calls: $($late.Calls -join ' | '); output: $($late.Output); GITHUB_OUTPUT: $($late.GitHubOutput)"
    Check 'image gates: the push step reads a tag the registry lists only at a later read after the push again after 5 and then 10 seconds, creating one index, and writes its digest' ($late.Code -eq 0 -and (& $callsStarting $late 'docker buildx imagetools create') -eq 1 -and (& $callsStarting $late 'Head ') -eq 4 -and (@($late.Calls | Where-Object { $_.StartsWith('sleep ') }) -join ',') -ceq 'sleep 5,sleep 10' -and $late.GitHubOutput.Contains("digest=$imageDigest")) $detail

    $unlisted = Invoke-PushStep '404,404,404,404,404,404'
    $detail = "exit $($unlisted.Code); calls: $($unlisted.Calls -join ' | '); output: $($unlisted.Output)"
    Check 'image gates: the push step fails when the registry doesn''t list the tag in five reads after the push, writing no digest' ($unlisted.Code -ne 0 -and (& $callsStarting $unlisted 'docker buildx imagetools create') -eq 1 -and (& $callsStarting $unlisted 'Head ') -eq 6 -and $unlisted.Output.Contains('after the push') -and -not $unlisted.GitHubOutput.Trim()) $detail

    $badDigest = Invoke-PushStep '200' "sha256:$('C' * 64)"
    $detail = "exit $($badDigest.Code); output: $($badDigest.Output); GITHUB_OUTPUT: $($badDigest.GitHubOutput)"
    Check 'image gates: the push step fails on a digest that isn''t sha256 and 64 lowercase hex digits, writing no digest' ($badDigest.Code -ne 0 -and $badDigest.Output.Contains('isn''t a sha256 digest') -and -not $badDigest.GitHubOutput.Trim()) $detail

    $noDigest = Invoke-PushStep '200' ''
    $detail = "exit $($noDigest.Code); calls: $($noDigest.Calls -join ' | '); output: $($noDigest.Output); GITHUB_OUTPUT: $($noDigest.GitHubOutput)"
    Check 'image gates: the push step fails on a 200 without a digest, pushing nothing over the tag and writing no digest' ($noDigest.Code -ne 0 -and (& $callsStarting $noDigest 'crane ') -eq 0 -and $noDigest.Output.Contains('isn''t a sha256 digest') -and $noDigest.Output.Contains('nothing is pushed over a tag') -and -not $noDigest.GitHubOutput.Trim()) $detail

    $badCrane = Invoke-PushStep '404' $imageDigest '' $goodIndex '' 'sha256:nothex'
    $detail = "exit $($badCrane.Code); calls: $($badCrane.Calls -join ' | '); output: $($badCrane.Output)"
    Check 'image gates: the push step fails on a platform digest that isn''t sha256, pushing nothing' ($badCrane.Code -ne 0 -and (& $callsStarting $badCrane 'crane push') -eq 0 -and $badCrane.Output.Contains('isn''t a sha256 digest') -and -not $badCrane.GitHubOutput.Trim()) $detail

    $failedCranePush = Invoke-PushStep '404,404,404' $imageDigest '' $goodIndex 'push'
    $detail = "exit $($failedCranePush.Code); calls: $($failedCranePush.Calls -join ' | '); output: $($failedCranePush.Output)"
    Check 'image gates: the push step fails naming a failed crane push and its platform after three tries, waiting 15 and then 30 seconds and a random part of under 5 between them, creating no index and writing no digest' ($failedCranePush.Code -ne 0 -and $failedCranePush.Output.Contains('crane push failed with exit code 1 for linux/amd64. It failed 3 times.') -and (& $callsStarting $failedCranePush 'crane push') -eq 3 -and $failedCranePush.Calls -ccontains 'sleep 19' -and $failedCranePush.Calls -ccontains 'sleep 34' -and (& $callsStarting $failedCranePush 'docker buildx imagetools create') -eq 0 -and -not $failedCranePush.GitHubOutput.Trim()) $detail

    $failedCreate = Invoke-PushStep '404,404,404' $imageDigest 'create'
    $detail = "exit $($failedCreate.Code); calls: $($failedCreate.Calls -join ' | '); output: $($failedCreate.Output)"
    Check 'image gates: the push step fails naming a failed index creation after three tries, reading the registry before each and writing no digest' ($failedCreate.Code -ne 0 -and $failedCreate.Output.Contains('imagetools create failed with exit code 1. It failed 3 times.') -and @($failedCreate.Calls | Where-Object { $_ -ceq $manifest }).Count -eq 3 -and -not $failedCreate.GitHubOutput.Trim()) $detail

    $retried = Invoke-PushStep '404,404,200' -PushFails 1
    $detail = "exit $($retried.Code); calls: $($retried.Calls -join ' | '); output: $($retried.Output); GITHUB_OUTPUT: $($retried.GitHubOutput)"
    Check 'image gates: the push step tries a failed crane push again once the registry answers 404, saying it reads the registry before try 2 of 3, and writes the index''s digest' ($retried.Code -eq 0 -and (& $callsStarting $retried 'crane push') -eq 3 -and @($retried.Calls | Where-Object { $_ -ceq 'sleep 19' }).Count -eq 1 -and $retried.Output.Contains('Reading the registry again before try 2 of 3.') -and $retried.GitHubOutput.Contains("digest=$imageDigest")) $detail

    $stored = Invoke-PushStep '404,200' -PushFails 1
    $detail = "exit $($stored.Code); calls: $($stored.Calls -join ' | '); output: $($stored.Output); GITHUB_OUTPUT: $($stored.GitHubOutput)"
    Check 'image gates: the push step stops at the digest of a tag a failed push stored' ($stored.Code -eq 0 -and (& $callsStarting $stored 'crane push') -eq 1 -and $stored.Output.Contains('after try 1') -and $stored.GitHubOutput.Contains("digest=$imageDigest")) $detail

    $failedLogin = Invoke-PushStep '404' $imageDigest 'login'
    $detail = "exit $($failedLogin.Code); calls: $($failedLogin.Calls -join ' | '); output: $($failedLogin.Output)"
    Check 'image gates: the push step fails naming a failed docker login, pushing nothing and writing no digest' ($failedLogin.Code -ne 0 -and $failedLogin.Output.Contains('docker login failed with exit code 1') -and (& $callsStarting $failedLogin 'crane ') -eq 0 -and -not $failedLogin.GitHubOutput.Trim()) $detail

    $failedInspect = Invoke-PushStep '404,200' $imageDigest 'inspect'
    $detail = "exit $($failedInspect.Code); calls: $($failedInspect.Calls -join ' | '); output: $($failedInspect.Output); GITHUB_OUTPUT: $($failedInspect.GitHubOutput)"
    Check 'image gates: the push step fails naming a failed imagetools inspect after creating the index, writing no digest or platforms' ($failedInspect.Code -ne 0 -and (& $callsStarting $failedInspect 'docker buildx imagetools create') -eq 1 -and (& $callsStarting $failedInspect $inspectCall) -eq 1 -and $failedInspect.Output.Contains('docker buildx imagetools inspect failed with exit code 1') -and $failedInspect.GitHubOutput -notmatch 'digest=' -and $failedInspect.GitHubOutput -notmatch 'platforms=') $detail

    $failedCraneDigest = Invoke-PushStep '404' $imageDigest '' $goodIndex 'digest'
    $detail = "exit $($failedCraneDigest.Code); calls: $($failedCraneDigest.Calls -join ' | '); output: $($failedCraneDigest.Output); GITHUB_OUTPUT: $($failedCraneDigest.GitHubOutput)"
    Check 'image gates: the push step fails naming a failed crane digest and its platform, pushing nothing, creating no index and writing no digest or platforms' ($failedCraneDigest.Code -ne 0 -and $failedCraneDigest.Output.Contains('crane digest failed with exit code 1 for linux/amd64') -and (& $callsStarting $failedCraneDigest 'crane push') -eq 0 -and (& $callsStarting $failedCraneDigest 'docker buildx imagetools create') -eq 0 -and $failedCraneDigest.GitHubOutput -notmatch 'digest=' -and $failedCraneDigest.GitHubOutput -notmatch 'platforms=') $detail

    $indexCases = @{
        'an index missing a platform'  = @{ Index = (New-TestIndex @($twoImages[0])); Message = 'holds 0 images for linux/arm64' }
        'an index with an extra image' = @{ Index = (New-TestIndex ($twoImages + (New-TestManifest 's390x' "sha256:$('d' * 64)"))); Message = 'more images than the platforms' }
        'a plain manifest'             = @{ Index = (ConvertTo-Json -InputObject ([ordered]@{ schemaVersion = 2; mediaType = 'application/vnd.oci.image.manifest.v1+json' }) -Compress); Message = 'isn''t an image index' }
    }
    $badIndexes = foreach ($case in $indexCases.Keys) {
        $result = Invoke-PushStep '200' $imageDigest '' $indexCases[$case].Index
        if (-not ($result.Code -ne 0 -and $result.Output.Contains($indexCases[$case].Message) -and $result.GitHubOutput -notmatch 'platforms=')) { "${case}: exit $($result.Code); output $($result.Output); GITHUB_OUTPUT $($result.GitHubOutput)" }
    }
    Check 'image gates: the push step fails on an index missing a platform, one with an extra image and a plain manifest, writing no platforms' (-not $badIndexes) (@($badIndexes) -join ' || ')

    # An index can carry an attestation manifest whose platform is unknown/unknown: it isn't an image.
    $attestationIndex = New-TestIndex ($twoImages + (New-TestManifest 'unknown' "sha256:$('e' * 64)" 'unknown'))
    $withAttestation = Invoke-PushStep '200' $imageDigest '' $attestationIndex
    $detail = "exit $($withAttestation.Code); output: $($withAttestation.Output); GITHUB_OUTPUT: $($withAttestation.GitHubOutput)"
    Check 'image gates: the push step doesn''t count an index''s unknown/unknown manifest as an image, writing the two platform digests in order' ($withAttestation.Code -eq 0 -and (@($withAttestation.GitHubOutput -split "`r?`n" | Where-Object { $_ }) -join '|') -ceq "digest=$imageDigest|$platformsOutput") $detail

    # The sign job's digest step, which reads the publish job's entry and hands the index's digest and every platform's
    # to the later steps, and the attest job's, which hands on the index's digest and one platform's, run in a folder
    # that holds the entry, as the job's download leaves it.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"PLATFORM_DIGESTS=') })
    $digestStep = if ($at -ge 4 -and $imageLines[$at - 4].StartsWith('$entry = Get-Content -LiteralPath entry/entry.json') -and $imageLines[$at - 1].StartsWith('"DIGEST=')) { @($imageLines[($at - 4)..$at]) } else { @() }
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"INDEX_DIGEST=') })
    $platformDigestStep = if ($at -ge 3 -and $imageLines[$at - 3].StartsWith('$entry = Get-Content -LiteralPath entry/entry.json') -and $imageLines[$at + 1].StartsWith('"DIGEST=')) { @($imageLines[($at - 3)..($at + 1)]) } else { @() }
    Check 'digest step: publish-image.yml has the lines this test runs' ($digestStep.Count -eq 5 -and $platformDigestStep.Count -eq 5) "lines: $($digestStep.Count), $($platformDigestStep.Count)"
    $digestFolder = Join-Path $temp 'digest-step'
    $digestEnv = Join-Path $temp 'digest-step-env'
    function Invoke-DigestStep([string]$Entry, [string[]]$Lines = $digestStep, [string]$Platform = 'linux/amd64') {
        New-Item -ItemType Directory -Force -Path (Join-Path $digestFolder 'entry') | Out-Null
        Set-Content -LiteralPath (Join-Path $digestFolder 'entry/entry.json') -Value $Entry -NoNewline -Encoding utf8NoBOM
        Set-Content -LiteralPath $digestEnv -Value '' -NoNewline
        Push-Location -LiteralPath $digestFolder
        try { $result = Invoke-StepLine (@($stop) + $Lines) @{ IMAGE = 'ghcr.io/o/api'; PLATFORM = $Platform; GITHUB_ENV = $digestEnv } } finally { Pop-Location }
        $result | Add-Member -NotePropertyName GitHubEnv -NotePropertyValue "$(Get-Content -Raw -LiteralPath $digestEnv)"
        $result
    }
    $read = Invoke-DigestStep $apiEntry
    $expectedEnv = @("DIGEST=$digest", "PLATFORM_DIGESTS=sha256:$('1' * 64) sha256:$('2' * 64)")
    Check 'digest step: the entry''s digest and its platforms'' digests reach the later steps as DIGEST and PLATFORM_DIGESTS' ($read.Code -eq 0 -and (@($read.GitHubEnv -split '\r?\n' | Where-Object { $_ }) -join '|') -ceq ($expectedEnv -join '|')) "exit $($read.Code); output: $($read.Output); GITHUB_ENV: $($read.GitHubEnv)"
    $refusedEntries = [ordered]@{
        'another image'                = $workerEntry
        'a digest in capitals'         = $apiEntry.Replace($digest, "sha256:$('A' * 64)")
        'no digest'                    = '{"image":"ghcr.io/o/api","tag":"1.2.3"}'
        'a platform digest not sha256' = $apiEntry.Replace('sha256:' + ('2' * 64), 'sha512:' + ('2' * 64))
    }
    $handedOn = foreach ($name in $refusedEntries.Keys) {
        $result = Invoke-DigestStep $refusedEntries[$name]
        if (-not ($result.Code -ne 0 -and $result.Output.Contains('names another image or no sha256 digest') -and -not $result.GitHubEnv.Trim())) { "${name}: exit $($result.Code); output: $($result.Output); GITHUB_ENV: $($result.GitHubEnv)" }
    }
    Check 'digest step: an entry for another image or without a sha256 digest fails and hands no digest on' (-not $handedOn) (@($handedOn) -join ' || ')

    $readPlatform = Invoke-DigestStep $apiEntry $platformDigestStep 'linux/arm64'
    $expectedPlatformEnv = @("INDEX_DIGEST=$digest", "DIGEST=sha256:$('2' * 64)")
    Check 'attest digest step: the index''s digest and the platform''s digest reach the later steps as INDEX_DIGEST and DIGEST' ($readPlatform.Code -eq 0 -and (@($readPlatform.GitHubEnv -split '\r?\n' | Where-Object { $_ }) -join '|') -ceq ($expectedPlatformEnv -join '|')) "exit $($readPlatform.Code); output: $($readPlatform.Output); GITHUB_ENV: $($readPlatform.GitHubEnv)"
    $refusedPlatformEntries = [ordered]@{
        'another image'                = $workerEntry
        'no index digest'              = $apiEntry.Replace('"digest":"' + $digest + '",', '')
        'an index digest in capitals'  = $apiEntry.Replace($digest, "sha256:$('A' * 64)")
        'no entry for the platform'    = $apiEntry.Replace('linux/arm64', 'linux/s390x')
        'a platform digest not sha256' = $apiEntry.Replace('sha256:' + ('2' * 64), 'sha512:' + ('2' * 64))
        'no platforms'                 = '{"image":"ghcr.io/o/api","tag":"1.2.3","digest":"' + $digest + '"}'
    }
    $platformHandedOn = foreach ($name in $refusedPlatformEntries.Keys) {
        $result = Invoke-DigestStep $refusedPlatformEntries[$name] $platformDigestStep 'linux/arm64'
        if (-not ($result.Code -ne 0 -and $result.Output.Contains('names another image, no index digest or no sha256 digest for linux/arm64') -and -not $result.GitHubEnv.Trim())) { "${name}: exit $($result.Code); output: $($result.Output); GITHUB_ENV: $($result.GitHubEnv)" }
    }
    Check 'attest digest step: an entry for another image, without an index digest or without the platform''s sha256 digest fails and hands no digest on' (-not $platformHandedOn) (@($platformHandedOn) -join ' || ')

    # The attest job's pre-check, which writes attested=true or attested=false from gh attestation verify, and its verify
    # step, run with a stand-in for gh.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"attested=$(') })
    $precheckStep = @(if ($at -ge 1 -and $imageLines[$at - 1].StartsWith('gh attestation verify ') -and $imageLines[$at + 1] -ceq 'exit 0') { $imageLines[($at - 1)..($at + 1)] })
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($LASTEXITCODE) { throw "gh attestation verify failed') })
    $verifyStep = @(if ($at -ge 1 -and $imageLines[$at - 1].StartsWith('gh attestation verify ')) { $imageLines[($at - 1)..$at] })
    Check 'attest steps: publish-image.yml has the lines this test runs' ($precheckStep.Count -eq 3 -and $verifyStep.Count -eq 2) "lines: $($precheckStep.Count), $($verifyStep.Count)"
    # The attest and sign jobs hold these steps twice, as identical lines: the test above takes the first occurrence.
    $precheckAt = @(0..($imageLines.Count - 1) | Where-Object { $imageLines[$_].StartsWith('"attested=$(') })
    $verifyAt = @(0..($imageLines.Count - 1) | Where-Object { $imageLines[$_].StartsWith('if ($LASTEXITCODE) { throw "gh attestation verify failed') })
    $sameLines = $precheckAt.Count -eq 2 -and $verifyAt.Count -eq 2 -and (($imageLines[($precheckAt[0] - 1)..($precheckAt[0] + 1)]) -join "`n") -ceq (($imageLines[($precheckAt[1] - 1)..($precheckAt[1] + 1)]) -join "`n") -and (($imageLines[($verifyAt[0] - 1)..$verifyAt[0]]) -join "`n") -ceq (($imageLines[($verifyAt[1] - 1)..$verifyAt[1]]) -join "`n")
    Check 'attest steps: the attest and sign jobs hold the same pre-check and verify lines' $sameLines "pre-check lines at $($precheckAt -join ', '); verify lines at $($verifyAt -join ', ')"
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

    # The attest job's SBOM pre-check and its SBOM verify step, run with the same stand-in for gh. The verify step reads
    # the platform's digest in DIGEST and the index's in INDEX_DIGEST.
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"sbom-attested=$(') })
    $sbomPrecheckStep = @(if ($at -ge 1 -and $imageLines[$at - 1].StartsWith('gh attestation verify ') -and $imageLines[$at - 1].Contains('--predicate-type https://spdx.dev/Document/v2.3') -and $imageLines[$at + 1] -ceq 'exit 0') { $imageLines[($at - 1)..($at + 1)] })
    $at = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('foreach ($subject in $env:DIGEST, $env:INDEX_DIGEST) {') })
    $sbomVerifyStep = @(if ($at -ge 0 -and $imageLines[$at + 1].StartsWith('gh attestation verify ') -and $imageLines[$at + 2].StartsWith('if ($LASTEXITCODE) { throw "gh attestation verify --predicate-type') -and $imageLines[$at + 3] -ceq '}') { $imageLines[$at..($at + 3)] })
    Check 'sbom steps: publish-image.yml has the lines this test runs' ($sbomPrecheckStep.Count -eq 3 -and $sbomVerifyStep.Count -eq 4) "lines: $($sbomPrecheckStep.Count), $($sbomVerifyStep.Count)"
    $sbomCall = "attestation verify oci://ghcr.io/o/api@sha256:$('a' * 64) --repo o/r --predicate-type https://spdx.dev/Document/v2.3"
    $sbomVerified = Invoke-AttestStep $sbomPrecheckStep
    Check 'sbom steps: the pre-check writes sbom-attested=true when gh attestation verify passes for the SBOM predicate type, and exits 0' ($sbomVerified.Code -eq 0 -and $sbomVerified.GitHubOutput.Trim() -ceq 'sbom-attested=true' -and ($sbomVerified.Calls -join '|') -ceq $sbomCall) "exit $($sbomVerified.Code); calls $($sbomVerified.Calls -join ' | '); output $($sbomVerified.Output); GITHUB_OUTPUT $($sbomVerified.GitHubOutput)"
    $sbomUnverified = Invoke-AttestStep $sbomPrecheckStep '1'
    Check 'sbom steps: the pre-check writes sbom-attested=false when gh attestation verify fails, and still exits 0' ($sbomUnverified.Code -eq 0 -and $sbomUnverified.GitHubOutput.Trim() -ceq 'sbom-attested=false') "exit $($sbomUnverified.Code); calls $($sbomUnverified.Calls -join ' | '); output $($sbomUnverified.Output); GITHUB_OUTPUT $($sbomUnverified.GitHubOutput)"
    $sbomIndexLine = '$env:INDEX_DIGEST = ''sha256:' + ('b' * 64) + ''''
    $sbomIndexCall = "attestation verify oci://ghcr.io/o/api@sha256:$('b' * 64) --repo o/r --predicate-type https://spdx.dev/Document/v2.3"
    $sbomVerifyPass = Invoke-AttestStep (@($sbomIndexLine) + $sbomVerifyStep)
    Check 'sbom steps: the verify step verifies the platform''s and the index''s digest with the SBOM predicate type' ($sbomVerifyPass.Code -eq 0 -and ($sbomVerifyPass.Calls -join '|') -ceq (@($sbomCall, $sbomIndexCall) -join '|')) "exit $($sbomVerifyPass.Code); calls $($sbomVerifyPass.Calls -join ' | '); output $($sbomVerifyPass.Output)"
    $sbomVerifyFail = Invoke-AttestStep (@($sbomIndexLine) + $sbomVerifyStep) '1'
    Check 'sbom steps: the verify step fails naming gh attestation verify and the predicate type when an SBOM doesn''t verify' ($sbomVerifyFail.Code -ne 0 -and $sbomVerifyFail.Output.Contains('gh attestation verify --predicate-type https://spdx.dev/Document/v2.3 failed with exit code 1')) "exit $($sbomVerifyFail.Code); calls $($sbomVerifyFail.Calls -join ' | '); output $($sbomVerifyFail.Output)"

    # The sign job's two cosign steps, run with a stand-in for cosign that logs every call to PUBLISH_IMAGE_TEST_LOG:
    # `verify` exits 1 for the digests in PUBLISH_IMAGE_TEST_UNSIGNED, `sign` exits 1 when PUBLISH_IMAGE_TEST_SIGN_FAIL
    # is set.
    $foreachAt = @(0..($imageLines.Count - 1) | Where-Object { $imageLines[$_] -ceq 'foreach ($subject in @($env:DIGEST) + @($env:PLATFORM_DIGESTS.Split('' ''))) {' })
    $cosignSignStep = @(if ($foreachAt.Count -eq 3 -and $imageLines[$foreachAt[0] + 1].StartsWith('$verify = cosign verify ') -and $imageLines[$foreachAt[0] + 1].EndsWith('2>&1') -and $imageLines[$foreachAt[0] + 2].StartsWith('if (-not $LASTEXITCODE) {') -and $imageLines[$foreachAt[0] + 3].StartsWith('cosign sign --yes ') -and $imageLines[$foreachAt[0] + 5] -ceq '}') { $imageLines[$foreachAt[0]..($foreachAt[0] + 5)] })
    $verifyEnd = @(0..($imageLines.Count - 1) | Where-Object { $imageLines[$_].StartsWith('if ($unverified.Count) { "::warning::') })
    $cosignVerifyStep = @(if ($foreachAt.Count -eq 3 -and $verifyEnd.Count -eq 1 -and $verifyEnd[0] -gt $foreachAt[2] -and $imageLines[$foreachAt[1] + 1].StartsWith('cosign verify ') -and -not $imageLines[$foreachAt[1] + 1].EndsWith('*> $null') -and $imageLines[$foreachAt[1] + 2].StartsWith('if ($LASTEXITCODE) { throw "cosign verify failed') -and $imageLines[$foreachAt[1] + 3] -ceq '}' -and $imageLines[$foreachAt[2] + 1].StartsWith('$out = cosign verify ') -and $imageLines[$foreachAt[2] + 1].EndsWith('2>&1') -and $imageLines[$foreachAt[2] + 2].Contains('$said += ') -and $imageLines[$foreachAt[1]..$verifyEnd[0]] -contains '$env:DOCKER_CONFIG = $anonymous') { $imageLines[$foreachAt[1]..$verifyEnd[0]] })
    Check 'cosign steps: publish-image.yml has the lines this test runs' ($cosignSignStep.Count -eq 6 -and $cosignVerifyStep.Count -gt 4) "lines: $($cosignSignStep.Count), $($cosignVerifyStep.Count)"
    $cosignStub = Join-Path $temp 'cosign-stub.ps1'
    $cosignLog = Join-Path $temp 'cosign-stub.log'
    Set-Content -LiteralPath $cosignStub -Encoding utf8NoBOM -Value @'
$anonymous = $env:DOCKER_CONFIG -and $env:DOCKER_CONFIG.StartsWith($env:RUNNER_TEMP)
Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value (($args -join ' ') + $(if ($anonymous) { ' (anonymous)' }))
if ($args[0] -eq 'verify') {
    $subject = $args[1].Substring($args[1].IndexOf('@') + 1)
    if ($anonymous -and $env:PUBLISH_IMAGE_TEST_PRIVATE -and @(Get-ChildItem -LiteralPath $env:DOCKER_CONFIG).Count -eq 0) { 'denied: the package is private'; exit 1 }
    if (@($env:PUBLISH_IMAGE_TEST_UNSIGNED.Split(' ')) -contains $subject) { 'no signatures found'; exit 1 }
    exit 0
}
if ($args[0] -eq 'sign') {
    if ($env:PUBLISH_IMAGE_TEST_SIGN_FAIL) { exit 1 }
    exit 0
}
exit 2
'@
    function Invoke-CosignStep([string[]]$Lines, [string[]]$Unsigned = @(), [string]$SignFail = '', [switch]$Private, [switch]$Public) {
        if (Test-Path -LiteralPath $cosignLog) { Remove-Item -LiteralPath $cosignLog }
        $variables = @{
            IMAGE = 'ghcr.io/o/api'; DIGEST = "sha256:$('a' * 64)"; PLATFORM_DIGESTS = "sha256:$('b' * 64) sha256:$('c' * 64)"
            IDENTITY = 'https://github.com/o/r/.github/workflows/publish-image.yml@refs/tags/v1.2.3'
            PUBLISH_IMAGE_TEST_LOG = $cosignLog; PUBLISH_IMAGE_TEST_UNSIGNED = ($Unsigned -join ' '); PUBLISH_IMAGE_TEST_SIGN_FAIL = $SignFail
            PUBLISH_IMAGE_TEST_PRIVATE = $(if ($Private) { '1' } else { '' }); RUNNER_TEMP = $temp
            PUBLIC_PACKAGES = $(if ($Public) { 'true' } else { 'false' })
        }
        $result = Invoke-StepLine (@($stop, "function cosign { & pwsh -NoProfile -File '$cosignStub' @args }") + $Lines) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $cosignLog) { Get-Content -LiteralPath $cosignLog })
        $result
    }
    $subjectA = "sha256:$('a' * 64)"; $subjectB = "sha256:$('b' * 64)"; $subjectC = "sha256:$('c' * 64)"
    $signTwo = Invoke-CosignStep $cosignSignStep @($subjectA, $subjectC)
    $signCalls = @($signTwo.Calls | Where-Object { $_.StartsWith('sign ') })
    Check 'cosign steps: of three subjects with two unsigned, the sign step signs those two with --yes and not the signed one' ($signTwo.Code -eq 0 -and $signCalls.Count -eq 2 -and $signCalls[0] -ceq "sign --yes ghcr.io/o/api@$subjectA" -and $signCalls[1] -ceq "sign --yes ghcr.io/o/api@$subjectC") "exit $($signTwo.Code); calls $($signTwo.Calls -join ' | '); output $($signTwo.Output)"
    $signNone = Invoke-CosignStep $cosignSignStep
    Check 'cosign steps: when every subject is signed already, the sign step signs none' ($signNone.Code -eq 0 -and @($signNone.Calls | Where-Object { $_.StartsWith('sign ') }).Count -eq 0 -and $signNone.Calls.Count -eq 3) "exit $($signNone.Code); calls $($signNone.Calls -join ' | '); output $($signNone.Output)"
    $signFail = Invoke-CosignStep $cosignSignStep @($subjectA) '1'
    Check 'cosign steps: a failed signing fails the step naming cosign sign' ($signFail.Code -ne 0 -and $signFail.Output.Contains('cosign sign failed with exit code 1') -and $signFail.Output.Contains('cosign verify said: no signatures found')) "exit $($signFail.Code); calls $($signFail.Calls -join ' | '); output $($signFail.Output)"
    $cosignVerifyPass = Invoke-CosignStep $cosignVerifyStep
    Check 'cosign steps: the verify step passes when the index and every platform verify' ($cosignVerifyPass.Code -eq 0 -and $cosignVerifyPass.Calls.Count -eq 6 -and $cosignVerifyPass.Output -notmatch '::warning::' -and $cosignVerifyPass.Output.Contains('verified anonymously too')) "exit $($cosignVerifyPass.Code); calls $($cosignVerifyPass.Calls -join ' | '); output $($cosignVerifyPass.Output)"
    $cosignVerifyFail = Invoke-CosignStep $cosignVerifyStep @($subjectB)
    $anonymousWarn = Invoke-CosignStep $cosignVerifyStep -Private
    $anonymousCalls = @($anonymousWarn.Calls)
    Check 'cosign steps: when the anonymous verify fails, the verify step still passes with one warning naming every subject, after the logged-in verify' ($anonymousWarn.Code -eq 0 -and @([regex]::Matches($anonymousWarn.Output, '::warning::')).Count -eq 1 -and $anonymousWarn.Output.Contains("ghcr.io/o/api@$subjectA") -and $anonymousWarn.Output.Contains("ghcr.io/o/api@$subjectB") -and $anonymousWarn.Output.Contains("ghcr.io/o/api@$subjectC") -and $anonymousCalls.Count -eq 6 -and @($anonymousCalls[0..2] | Where-Object { $_.EndsWith('(anonymous)') }).Count -eq 0 -and @($anonymousCalls[3..5] | Where-Object { $_.EndsWith('(anonymous)') }).Count -eq 3) "exit $($anonymousWarn.Code); calls $($anonymousWarn.Calls -join ' | '); output $($anonymousWarn.Output)"
    $anonymousFail = Invoke-CosignStep $cosignVerifyStep -Private -Public
    Check 'cosign steps: with public_packages, when the anonymous verify fails, the verify step fails naming every subject and the answer' ($anonymousFail.Code -ne 0 -and $anonymousFail.Output.Contains('the public_packages answer says') -and $anonymousFail.Output.Contains('cosign verify said: ') -and $anonymousFail.Output.Contains('denied: the package is private') -and $anonymousFail.Output.Contains("ghcr.io/o/api@$subjectA") -and $anonymousFail.Output.Contains("ghcr.io/o/api@$subjectB") -and $anonymousFail.Output.Contains("ghcr.io/o/api@$subjectC") -and $anonymousFail.Output -notmatch '::warning::') "exit $($anonymousFail.Code); calls $($anonymousFail.Calls -join ' | '); output $($anonymousFail.Output)"
    $anonymousPublic = Invoke-CosignStep $cosignVerifyStep -Public
    Check 'cosign steps: with public_packages, the verify step passes when every signature verifies anonymously' ($anonymousPublic.Code -eq 0 -and $anonymousPublic.Output.Contains('verified anonymously too')) "exit $($anonymousPublic.Code); calls $($anonymousPublic.Calls -join ' | '); output $($anonymousPublic.Output)"
    $loggedInFail = Invoke-CosignStep $cosignVerifyStep @($subjectB) -Private
    Check 'cosign steps: when the logged-in verify fails, the verify step fails before the anonymous one' ($loggedInFail.Code -ne 0 -and @($loggedInFail.Calls | Where-Object { $_.EndsWith('(anonymous)') }).Count -eq 0) "exit $($loggedInFail.Code); calls $($loggedInFail.Calls -join ' | '); output $($loggedInFail.Output)"
    Check 'cosign steps: the verify step fails naming cosign verify and the digest that doesn''t verify' ($cosignVerifyFail.Code -ne 0 -and $cosignVerifyFail.Output.Contains('cosign verify failed with exit code 1') -and $cosignVerifyFail.Output.Contains($subjectB)) "exit $($cosignVerifyFail.Code); calls $($cosignVerifyFail.Calls -join ' | '); output $($cosignVerifyFail.Output)"

    # The merge gate's Container image job runs its step from container-image.yml.jinja's lines, which hold no Jinja.
    $scanLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'container-image.yml.jinja') | ForEach-Object { $_.Trim() })
    $at = -1
    for ($i = 0; $i -lt $scanLines.Count; $i++) { if ($scanLines[$i].StartsWith('if ($env:RESULT -ne ''success'')')) { $at = $i; break } }
    $gateStep = @(if ($at -ge 0 -and $scanLines[$at + 1] -ceq '''Every image built and passed its checks and its scan on every platform.''') { $scanLines[$at..($at + 1)] })
    Check 'container image gate: container-image.yml has the lines this test runs' ($gateStep.Count -eq 2) "lines: $($gateStep.Count)"
    $gateWrong = @()
    foreach ($gateResult in 'success', 'failure', 'cancelled', 'skipped') {
        $gate = Invoke-StepLine (@($stop) + $gateStep) @{ RESULT = $gateResult }
        $gateOk = if ($gateResult -ceq 'success') { $gate.Code -eq 0 -and $gate.Output.Contains('Every image built and passed its checks and its scan on every platform.') } else { $gate.Code -ne 0 -and $gate.Output.Contains("the Build and scan jobs ended with $gateResult") }
        if (-not $gateOk) { $gateWrong += "${gateResult}: exit $($gate.Code); output $($gate.Output)" }
    }
    Check 'container image gate: the Container image step passes only for a Build and scan result of success, and fails naming failure, cancelled or skipped' (-not $gateWrong) (@($gateWrong) -join ' || ')

    # The image's own check step, in both build jobs: the same lines, run in a temporary folder.
    function Get-CheckStep([string[]]$Lines) {
        $from = [Array]::FindIndex($Lines, [Predicate[string]] { param($l) $l -ceq '$check = "$env:DOCKERFILE.test.ps1"' })
        $to = [Array]::FindIndex($Lines, [Predicate[string]] { param($l) $l.StartsWith('"$check passed for') })
        if ($from -ge 0 -and $to -gt $from) { @($Lines[$from..$to]) } else { @() }
    }
    $checkStep = Get-CheckStep $scanLines
    $releaseCheckStep = Get-CheckStep $imageLines
    Check 'image check: both workflows run the same lines' ($checkStep.Count -eq 5 -and ($checkStep -join "`n") -ceq ($releaseCheckStep -join "`n")) "lines: $($checkStep.Count) and $($releaseCheckStep.Count)"
    $checkDir = Join-Path $temp 'image-check'
    New-Item -ItemType Directory -Path (Join-Path $checkDir 'src') | Out-Null
    $checkArgs = Join-Path $checkDir 'args.txt'
    $checkVars = @{ DOCKERFILE = 'src/Dockerfile'; PLATFORM = 'linux/arm64'; IMAGE = 'container-image:ci' }
    Push-Location $checkDir
    try {
        $noCheck = Invoke-StepLine (@($stop) + $checkStep) $checkVars
        Set-Content -LiteralPath (Join-Path $checkDir 'src/Dockerfile.test.ps1') -Value @('param([string]$Image, [string]$Platform)', "Set-Content -LiteralPath '$checkArgs' -Value `"`$Image `$Platform`"", 'exit 0')
        $passes = Invoke-StepLine (@($stop) + $checkStep) $checkVars
        Set-Content -LiteralPath (Join-Path $checkDir 'src/Dockerfile.test.ps1') -Value @('param([string]$Image, [string]$Platform)', 'exit 3')
        $fails = Invoke-StepLine (@($stop) + $checkStep) $checkVars
    } finally { Pop-Location }
    Check 'image check: no check file passes, saying there is nothing to check' ($noCheck.Code -eq 0 -and $noCheck.Output.Contains('nothing to check')) "exit $($noCheck.Code); output $($noCheck.Output)"
    $passedArgs = if (Test-Path -LiteralPath $checkArgs) { (Get-Content -LiteralPath $checkArgs -Raw).Trim() } else { '' }
    Check 'image check: a check that exits 0 passes and gets -Image and -Platform' ($passes.Code -eq 0 -and $passedArgs -ceq 'container-image:ci linux/arm64' -and $passes.Output.Contains('passed for')) "exit $($passes.Code); args $passedArgs; output $($passes.Output)"
    Check 'image check: a check that exits 3 fails naming it and the exit code' ($fails.Code -ne 0 -and $fails.Output.Contains('src/Dockerfile.test.ps1 failed with exit code 3')) "exit $($fails.Code); output $($fails.Output)"

    # publish-image.yml's release workflows check, run in a temporary folder that holds the workflows each case gives,
    # and its dispatch step, run with a stand-in for gh that logs its calls, fails the dispatch of each workflow
    # PUBLISH_IMAGE_TEST_FAIL names, separated by commas, and answers each read of a workflow's runs from
    # PUBLISH_IMAGE_TEST_RUNS, such as a.yml=0,error,1;b.yml=2: a count for each read in turn, the last one again for
    # every later read, 0 for a workflow it doesn't name, and error for a read that fails.
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('function Test-DispatchTagInput(') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('"workflows=') })
    $workflowsStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l -ceq '- name: Start each release workflow on the tag' })
    if ($first -ge 0) { $first = [Array]::FindIndex($imageLines, $first, [Predicate[string]] { param($l) $l -ceq 'run: |' }) + 1 }
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('if ($failed.Count) {') })
    $dispatchStep = if ($first -gt 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'release workflows: publish-image.yml has the lines this test runs' ($workflowsStep.Count -gt 0 -and $dispatchStep.Count -gt 0) "lines: $($workflowsStep.Count) and $($dispatchStep.Count)"
    $functionLines = {
        param([string[]]$Lines)
        $start = [Array]::FindIndex($Lines, [Predicate[string]] { param($l) $l.StartsWith('function Test-DispatchTagInput(') })
        if ($start -lt 0) { return @() }
        # Lines are trimmed, so the function ends where its braces balance.
        $depth = 0
        for ($end = $start; $end -lt $Lines.Count; $end++) {
            $depth += ([regex]::Matches($Lines[$end], '\{')).Count - ([regex]::Matches($Lines[$end], '\}')).Count
            if ($depth -le 0) { break }
        }
        @($Lines[$start..$end])
    }
    $releaseScriptLines = @(Get-Content -LiteralPath (Join-Path $repoRoot 'template/.template/Publish-Release.ps1') | ForEach-Object { $_.Trim() })
    $workflowFunction = @(& $functionLines $imageLines)
    $scriptFunction = @(& $functionLines $releaseScriptLines)
    Check 'release workflows: the workflow''s Test-DispatchTagInput is Publish-Release.ps1''s, line for line' ($workflowFunction.Count -gt 5 -and ($workflowFunction -join "`n") -ceq ($scriptFunction -join "`n")) "workflow: $($workflowFunction.Count) lines; script: $($scriptFunction.Count) lines"
    $withTrigger = "on:`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n"
    function Invoke-WorkflowsStep([string]$Answer, [hashtable]$Files) {
        $folder = Join-Path $temp "workflows-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path (Join-Path $folder '.github/workflows') | Out-Null
        foreach ($file in $Files.Keys) { Set-Content -LiteralPath (Join-Path $folder $file) -Value $Files[$file] -NoNewline }
        Push-Location -LiteralPath $folder
        try { Invoke-StepLine (@($stop) + $workflowsStep) @{ RELEASE_WORKFLOWS = $Answer } } finally { Pop-Location }
    }
    $blank = Invoke-WorkflowsStep '' @{}
    Check 'release workflows: a blank answer writes workflows=[]' ($blank.Code -eq 0 -and $blank.GitHubOutput.Trim() -ceq 'workflows=[]') "exit $($blank.Code); $($blank.GitHubOutput); $($blank.Output)"
    $good = Invoke-WorkflowsStep '.github/workflows/publish-charts.yml' @{ '.github/workflows/publish-charts.yml' = $withTrigger }
    Check 'release workflows: a workflow with a workflow_dispatch trigger and a tag input is written as a list of its file name' ($good.Code -eq 0 -and $good.GitHubOutput.Trim() -ceq 'workflows=["publish-charts.yml"]') "exit $($good.Code); $($good.GitHubOutput); $($good.Output)"
    $goodCrlf = Invoke-WorkflowsStep '.github/workflows/publish-charts.yml' @{ '.github/workflows/publish-charts.yml' = ($withTrigger -replace "`n", "`r`n") }
    Check 'release workflows: a workflow written with CRLF line endings is accepted' ($goodCrlf.Code -eq 0 -and $goodCrlf.GitHubOutput.Trim() -ceq 'workflows=["publish-charts.yml"]') "exit $($goodCrlf.Code); $($goodCrlf.GitHubOutput); $($goodCrlf.Output)"
    $noInputCrlf = Invoke-WorkflowsStep '.github/workflows/a.yml' @{ '.github/workflows/a.yml' = ("on:`n  workflow_dispatch:`n" -replace "`n", "`r`n") }
    Check 'release workflows: a CRLF workflow with no tag input is refused, writing nothing' ($noInputCrlf.Code -ne 0 -and -not $noInputCrlf.GitHubOutput.Trim() -and $noInputCrlf.Output.Contains('no workflow_dispatch trigger with a tag input')) "exit $($noInputCrlf.Code); $($noInputCrlf.GitHubOutput); $($noInputCrlf.Output)"
    $two = Invoke-WorkflowsStep '.github/workflows/a.yml, .github/workflows/b.yaml' @{ '.github/workflows/a.yml' = $withTrigger; '.github/workflows/b.yaml' = $withTrigger }
    Check 'release workflows: two workflows are written in the answer''s order' ($two.Code -eq 0 -and $two.GitHubOutput.Trim() -ceq 'workflows=["a.yml","b.yaml"]') "exit $($two.Code); $($two.GitHubOutput); $($two.Output)"
    $refusals = @(
        @{ Name = 'a missing file'; Answer = '.github/workflows/gone.yml'; Files = @{}; Said = 'isn''t in the tagged commit' }
        @{ Name = 'no trigger'; Answer = '.github/workflows/a.yml'; Files = @{ '.github/workflows/a.yml' = "on:`n  push:`n" }; Said = 'no workflow_dispatch trigger with a tag input' }
        @{ Name = 'no tag input'; Answer = '.github/workflows/a.yml'; Files = @{ '.github/workflows/a.yml' = "on:`n  workflow_dispatch:`n" }; Said = 'no workflow_dispatch trigger with a tag input' }
        @{ Name = 'a tag input outside the workflow_dispatch block'; Answer = '.github/workflows/a.yml'; Files = @{ '.github/workflows/a.yml' = "on:`n  workflow_dispatch:`njobs:`n  a:`n    steps:`n      - uses: x/y@v1`n        with:`n          tag: v1`n" }; Said = 'a.yml, which the container_release_workflows answer names, has no workflow_dispatch trigger with a tag input' }
        @{ Name = 'publish-image.yml'; Answer = '.github/workflows/publish-image.yml'; Files = @{ '.github/workflows/publish-image.yml' = $withTrigger }; Said = 'other than publish-image.yml and container-image.yml' }
        @{ Name = 'a path outside .github/workflows/'; Answer = 'scripts/a.yml'; Files = @{}; Said = 'name workflows in .github/workflows/' }
        @{ Name = 'a name twice'; Answer = '.github/workflows/a.yml, .github/workflows/a.yml'; Files = @{ '.github/workflows/a.yml' = $withTrigger }; Said = 'names a workflow twice' }
        @{ Name = 'an empty entry'; Answer = '.github/workflows/a.yml,,.github/workflows/b.yml'; Files = @{ '.github/workflows/a.yml' = $withTrigger; '.github/workflows/b.yml' = $withTrigger }; Said = 'has an empty entry' }
    )
    $notRefused = foreach ($case in $refusals) {
        $result = Invoke-WorkflowsStep $case.Answer $case.Files
        if ($result.Code -eq 0 -or $result.GitHubOutput.Trim() -or -not $result.Output.Contains($case.Said)) { "$($case.Name): exit $($result.Code); $($result.GitHubOutput.Trim()); $($result.Output)" }
    }
    Check 'release workflows: a missing file, no trigger, no tag input, publish-image.yml, a path outside .github/workflows/ and a name twice are refused, writing nothing' (-not $notRefused) ($notRefused -join ' || ')

    $dispatchGh = Join-Path $temp 'dispatch-gh.ps1'
    $dispatchLog = Join-Path $temp 'dispatch-gh.log'
    Set-Content -LiteralPath $dispatchGh -Encoding utf8NoBOM -Value @'
if ("$($args[1])" -notmatch '/actions/workflows/(?<name>[^/]+)/(?<kind>dispatches|runs)(\?|$)') { exit 1 }
$name = $Matches.name
$kind = $Matches.kind
$reads = @(Get-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -ErrorAction Ignore | Where-Object { $_.Contains("/workflows/$name/runs?") }).Count
Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value ($args -join ' ')
if ($kind -ceq 'dispatches') {
    if ("$env:PUBLISH_IMAGE_TEST_FAIL".Split(',') -ccontains $name) { exit 1 }
    exit 0
}
$counts = @('0')
foreach ($entry in "$env:PUBLISH_IMAGE_TEST_RUNS".Split(';')) {
    $key, $list = $entry.Split('=')
    if ($key -ceq $name) { $counts = @($list.Split(',')) }
}
$count = $counts[[Math]::Min($reads, $counts.Count - 1)]
if ($count -ceq 'error') { '{"message":"Server Error"}'; exit 1 }
$count
exit 0
'@
    # The step's lines run as GitHub runs them, with its own last line, which hands on the last command's exit code, and
    # with a Start-Sleep that only logs. Calls holds the dispatches, Reads the reads of runs and Sleeps the pauses.
    function Invoke-DispatchStep([string]$Fail = '', [string]$Runs = '') {
        if (Test-Path -LiteralPath $dispatchLog) { Remove-Item -LiteralPath $dispatchLog }
        $variables = @{ GH_REPO = 'o/r'; TAG = 'v1.2.3'; WORKFLOWS = '["a.yml","b.yml"]'; PUBLISH_IMAGE_TEST_LOG = $dispatchLog; PUBLISH_IMAGE_TEST_FAIL = $Fail; PUBLISH_IMAGE_TEST_RUNS = $Runs }
        $standIns = @(
            "function gh { & pwsh -NoProfile -File '$dispatchGh' @args }"
            'function Start-Sleep([int]$Seconds) { Add-Content -LiteralPath $env:PUBLISH_IMAGE_TEST_LOG -Value "sleep $Seconds" }'
        )
        $result = Invoke-StepLine (@($stop) + $standIns + $dispatchStep + 'if ((Test-Path -LiteralPath variable:\LASTEXITCODE)) { exit $LASTEXITCODE }') $variables
        $log = @(if (Test-Path -LiteralPath $dispatchLog) { Get-Content -LiteralPath $dispatchLog })
        $result | Add-Member -NotePropertyMembers @{
            Calls  = @($log | Where-Object { $_.Contains('/dispatches ') })
            Reads  = @($log | Where-Object { $_.Contains('/runs?') })
            Sleeps = @($log | Where-Object { $_.StartsWith('sleep ') })
        }
        $result
    }
    $started = Invoke-DispatchStep
    $callA = 'api repos/o/r/actions/workflows/a.yml/dispatches -f ref=v1.2.3 -f inputs[tag]=v1.2.3 --silent'
    $callB = $callA.Replace('a.yml', 'b.yml')
    Check 'dispatch step: two workflows start once each on the tag with the tag as input, each named in the summary' ($started.Code -eq 0 -and $started.Calls.Count -eq 2 -and $started.Calls[0] -ceq $callA -and $started.Calls[1] -ceq $callB -and $started.Summary.Contains('Started a.yml on v1.2.3.') -and $started.Summary.Contains('Started b.yml on v1.2.3.')) "exit $($started.Code); calls: $($started.Calls -join ' | '); $($started.Output)"
    $oneFails = Invoke-DispatchStep 'a.yml'
    Check 'dispatch step: a workflow that fails to start still lets the next start, then the step fails naming it' ($oneFails.Code -ne 0 -and $oneFails.Calls.Count -eq 2 -and $oneFails.Calls[1] -ceq $callB -and $oneFails.Output.Contains('Starting a.yml on v1.2.3 failed') -and -not $oneFails.Output.Contains('a.yml, b.yml') -and $oneFails.Summary.Contains('Started b.yml on v1.2.3.') -and -not $oneFails.Summary.Contains('Started a.yml')) "exit $($oneFails.Code); calls: $($oneFails.Calls -join ' | '); $($oneFails.Output)"
    $shows = Invoke-DispatchStep 'a.yml' 'a.yml=1,1,2'
    Check 'dispatch step: a failed dispatch whose run shows later passes' ($shows.Code -eq 0 -and $shows.Calls.Count -eq 2 -and $shows.Summary.Contains('Started a.yml on v1.2.3, though GitHub answered its dispatch with an error.') -and $shows.Summary.Contains('Started b.yml on v1.2.3.')) "named as failed: $($shows.Output.Contains('Starting a.yml on v1.2.3 failed')); exit $($shows.Code); calls: $($shows.Calls -join ' | '); summary: $($shows.Summary); $($shows.Output)"
    $read = 'api repos/o/r/actions/workflows/a.yml/runs?branch=v1.2.3&event=workflow_dispatch&per_page=1 --jq .total_count'
    Check 'dispatch step: the runs on the tag are counted once before each dispatch, and a dispatch that succeeds waits for nothing' ($started.Reads.Count -eq 2 -and $started.Reads[0] -ceq $read -and $started.Reads[1] -ceq $read.Replace('a.yml', 'b.yml') -and $started.Sleeps.Count -eq 0) "reads: $($started.Reads -join ' | '); sleeps: $($started.Sleeps -join ' | ')"
    # Each case fails a.yml's dispatch, b.yml's too where Fail names it. Looks is how many times the step pauses and
    # looks, Unknown whether its error says that a start is unknown. No case may dispatch a workflow twice.
    $lookCases = @(
        @{ Name = 'only the runs of an earlier attempt'; Fail = 'a.yml'; Runs = 'a.yml=3'; Passes = $false; Looks = 6; Unknown = $false }
        @{ Name = 'a run that shows at the last look'; Fail = 'a.yml'; Runs = 'a.yml=0,0,0,0,0,0,1'; Passes = $true; Looks = 6; Unknown = $false }
        @{ Name = 'a run that shows after the last look'; Fail = 'a.yml'; Runs = 'a.yml=0,0,0,0,0,0,0,1'; Passes = $false; Looks = 6; Unknown = $false }
        @{ Name = 'one failed read between two looks'; Fail = 'a.yml'; Runs = 'a.yml=0,error,1'; Passes = $true; Looks = 2; Unknown = $false }
        @{ Name = 'every look a failed read'; Fail = 'a.yml'; Runs = 'a.yml=0,error'; Passes = $false; Looks = 6; Unknown = $true }
        @{ Name = 'an answer without a count'; Fail = 'a.yml'; Runs = 'a.yml=0,null'; Passes = $false; Looks = 6; Unknown = $true }
        @{ Name = 'a failed read before the dispatch'; Fail = 'a.yml'; Runs = 'a.yml=error,1'; Passes = $false; Looks = 6; Unknown = $true }
        @{ Name = 'two failed dispatches that share the looks'; Fail = 'a.yml,b.yml'; Runs = 'a.yml=0,1;b.yml=2,2,3'; Passes = $true; Looks = 2; Unknown = $false }
    )
    $wrong = foreach ($case in $lookCases) {
        $run = Invoke-DispatchStep $case.Fail $case.Runs
        # PowerShell wraps a long error over lines that start with a bar.
        $text = $run.Output -replace '\s*\n\s*\|?\s*', ' '
        $named = $text.Contains('Starting a.yml on v1.2.3 failed')
        $summed = $run.Summary.Contains('Started a.yml on v1.2.3, though GitHub answered its dispatch with an error.')
        $ok = ($run.Code -eq 0) -eq $case.Passes -and $named -ne $case.Passes -and $summed -eq $case.Passes -and $run.Calls.Count -eq 2 -and
            $run.Sleeps.Count -eq $case.Looks -and -not ($run.Sleeps -cne 'sleep 10') -and $text.Contains('Whether a.yml started anyway is unknown') -eq $case.Unknown
        if (-not $ok) { "$($case.Name): exit $($run.Code); calls: $($run.Calls.Count); sleeps: $($run.Sleeps -join ' | '); summary: $($run.Summary.Trim()); $text" }
    }
    Check 'dispatch step: a failed dispatch counts as started only once a look finds more runs than before it, says unknown when the runs can''t be read, and is never sent twice' (-not $wrong) ($wrong -join ' || ')

    # The publish job's Install crane step, run with a stand-in Invoke-WebRequest that copies a local archive, so nothing
    # is downloaded: the pinned SHA-256 refuses another archive, and the archive that matches it is unpacked.
    $first = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l.StartsWith('$archive = Join-Path $env:RUNNER_TEMP') })
    $last = [Array]::FindIndex($imageLines, [Predicate[string]] { param($l) $l -ceq '$folder >> $env:GITHUB_PATH' })
    $craneStep = if ($first -ge 0 -and $last -gt $first) { @($imageLines[$first..$last]) } else { @() }
    Check 'install crane step: publish-image.yml has the lines this test runs' ($craneStep.Count -gt 0 -and @($craneStep | Where-Object { $_ -match "[0-9a-f]{64}" }).Count -eq 1) "lines: $($craneStep.Count)"
    $craneSource = Join-Path $temp 'crane-source'
    New-Item -ItemType Directory -Path $craneSource | Out-Null
    Set-Content -LiteralPath (Join-Path $craneSource 'crane') -Value 'not the real crane'
    $craneArchive = Join-Path $temp 'crane-fixture.tar.gz'
    tar -czf $craneArchive -C $craneSource crane
    $archiveHash = (Get-FileHash -LiteralPath $craneArchive -Algorithm SHA256).Hash.ToLowerInvariant()
    $craneStandIn = @('$ErrorActionPreference = ''Stop''', 'function Invoke-WebRequest([int]$TimeoutSec, [string]$OutFile, [string]$Uri) { Copy-Item -LiteralPath $env:PUBLISH_IMAGE_TEST_ARCHIVE -Destination $OutFile }')
    function Invoke-CraneStep([string[]]$Lines) {
        $runnerTemp = Join-Path $temp "runner-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $runnerTemp | Out-Null
        $githubPath = Join-Path $temp "github-path-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType File -Path $githubPath | Out-Null
        $result = Invoke-StepLine ($craneStandIn + $Lines) @{ RUNNER_TEMP = $runnerTemp; GITHUB_PATH = $githubPath; PUBLISH_IMAGE_TEST_ARCHIVE = $craneArchive }
        $result | Add-Member -NotePropertyName RunnerTemp -NotePropertyValue $runnerTemp
        $result | Add-Member -NotePropertyName PathFile -NotePropertyValue "$(Get-Content -Raw -LiteralPath $githubPath)"
        $result
    }
    $otherArchive = Invoke-CraneStep $craneStep
    Check 'install crane step: an archive whose SHA-256 isn''t the pinned one fails naming the pin and adds nothing to the path' ($otherArchive.Code -ne 0 -and $otherArchive.Output.Contains('not the one this workflow pins') -and -not $otherArchive.PathFile.Trim()) "exit $($otherArchive.Code); path: $($otherArchive.PathFile); $($otherArchive.Output)"
    $pinnedArchive = Invoke-CraneStep @($craneStep | ForEach-Object { $_ -replace '[0-9a-f]{64}', $archiveHash })
    $craneFolder = Join-Path $pinnedArchive.RunnerTemp 'crane'
    Check 'install crane step: the archive that matches the pin is unpacked and its folder added to the path' ($pinnedArchive.Code -eq 0 -and $pinnedArchive.PathFile.Trim() -ceq $craneFolder -and (Test-Path -LiteralPath (Join-Path $craneFolder 'crane'))) "exit $($pinnedArchive.Code); path: $($pinnedArchive.PathFile); $($pinnedArchive.Output)"
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) { "Tests: FAILED ($($failures.Count))"; exit 1 }
'Tests: PASSED'
# The last git or pwsh call above may have failed on purpose; a caller that reads $LASTEXITCODE, as CI's pwsh shell does, sees 0.
exit 0
