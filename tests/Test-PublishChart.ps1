<#
.SYNOPSIS
    Test the steps of the template's publish-chart.yml and helm-chart.yml, run from their lines with stand-ins.

.DESCRIPTION
    Runs, with stand-ins for gh, these steps of publish-chart.yml and helm-chart.yml, each from its lines:
    - The copies: publish-chart.yml's version, commit and release checks are publish-image.yml's lines, equal.
    - The images step: where the project has no publish-image.yml it passes without calling gh; where it has one, a
      release whose assets include image.json passes, one without fails naming has no image.json yet, and a failed gh
      call fails naming gh api.
    - The charts step: names each chart from its Chart.yaml, sorted by name in ordinal order, and writes the matrix
      with each chart's key, name, folder and reference under the lowercased owner; refuses an empty entry, a folder
      without a Chart.yaml, a name no OCI repository takes and a name twice.
    - The package step: with a stand-in for helm, the right api-1.2.3.tgz passes; another file fails naming what helm
      wrote, and a failed helm package fails naming it.
    - The push step: with stand-ins for the registry and helm, a version the registry answers 404 for is pushed once to
      oci://ghcr.io/<owner>/charts and its digest is written; a 200 pushes nothing and writes the held digest; a 401 or
      a 500, a failed login, a failed push, a version missing from five reads after the push and a digest that isn't
      sha256 each fail and write no digest. A version the registry lists only at a later read after the push passes.
    - The record step: with a stand-in for gh, two entries upload one compact chart.json in the matrix's order, with a
      summary line each; a release holding the same record uploads nothing; one holding another fails without
      uploading; a missing entry fails before the release is read; a failed upload fails naming gh release upload.
    - The sign job's anonymous step: with stand-ins for helm and cosign, a chart pulled and verified with no registry
      login passes; a failed helm pull fails naming helm pull and verifies nothing; a failed cosign verify fails naming it.
    - helm-chart.yml's lint, CRD and dry-run steps, with stand-ins for helm and kubectl: the lint and the dry run take
      each ci/*-values.yaml file in name order, or the chart's default values when it has none, and fail naming the
      values file; the CRD step applies the ci/crds/ folder and waits for its CRDs, or does nothing without the folder,
      and fails naming kubectl apply.
    - helm-chart.yml's Helm chart step, which passes only for a Check result of success and fails naming failure,
      cancelled or skipped.
    It doesn't run the workflows' if: conditions, which only GitHub evaluates; tests/Test-Template.ps1 checks them as
    text. Prints PASS or FAIL per check and exits 1 on any failure.

.EXAMPLE
    .\tests\Test-PublishChart.ps1
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}

$temp = Join-Path ([IO.Path]::GetTempPath()) "publish-chart-$([guid]::NewGuid().ToString('N'))"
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

# The lines from the first one that starts with $From through the first one at or after it that starts with $To.
function Get-Block([string[]]$Lines, [string]$From, [string]$To) {
    $first = [Array]::FindIndex($Lines, [Predicate[string]] { param($l) $l.StartsWith($From) })
    if ($first -lt 0) { return @() }
    $last = -1
    for ($i = $first; $i -lt $Lines.Count; $i++) { if ($Lines[$i].StartsWith($To)) { $last = $i; break } }
    if ($last -lt 0) { return @() }
    @($Lines[$first..$last])
}

try {
    $workflowDir = Join-Path $repoRoot 'template/.github/workflows'
    $chartLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish-chart.yml.jinja') | ForEach-Object { $_.Trim() })
    $imageLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'publish-image.yml.jinja') | ForEach-Object { $_.Trim() })
    $stop = '$ErrorActionPreference = ''Stop'''

    # The version, commit and release checks are copies of publish-image.yml's, so one fix reaches both.
    $copies = @(
        @('if ($env:TAG -cnotmatch ', '"tag=$env:TAG" >> $env:GITHUB_OUTPUT'),
        @('$tagCommit = ', '"commit=$env:GITHUB_SHA" >> $env:GITHUB_OUTPUT'),
        @('$release = gh api "repos/$env:GH_REPO/releases/tags/$env:TAG"', 'if ($release.immutable -eq $true)')
    )
    # Each workflow names its own record, chart.json or image.json; every other character is the same.
    $unequal = foreach ($copy in $copies) {
        $inChart = @(Get-Block $chartLines $copy[0] $copy[1] | ForEach-Object { $_.Replace('chart.json', 'image.json') })
        $inImage = Get-Block $imageLines $copy[0] $copy[1]
        if (-not ($inChart.Count -gt 0 -and $inImage.Count -gt 0 -and ($inChart -join "`n") -ceq ($inImage -join "`n"))) { "$($copy[0]): $($inChart.Count) lines in publish-chart.yml, $($inImage.Count) in publish-image.yml" }
    }
    Check 'copies: publish-chart.yml''s version, commit and release checks are publish-image.yml''s lines' (-not $unequal) (@($unequal) -join ' | ')

    # The images step, from its Test-Path line to the image.json throw, run in a temporary folder with a stand-in for
    # gh that answers the asset names in PUBLISH_CHART_TEST_ASSETS, or fails when PUBLISH_CHART_TEST_FAIL is set; it
    # logs each call.
    $imagesStep = Get-Block $chartLines 'if (-not (Test-Path -LiteralPath .github/workflows/publish-image.yml' 'if ($names -cnotcontains ''image.json'')'
    Check 'images step: publish-chart.yml has the lines this test runs' ($imagesStep.Count -eq 4) "lines: $($imagesStep.Count)"
    $assetsGh = Join-Path $temp 'assets-gh.ps1'
    $assetsLog = Join-Path $temp 'assets-log'
    Set-Content -LiteralPath $assetsGh -Encoding utf8NoBOM -Value @'
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/o/r/releases/tags/v1.2.3' -and $args[2] -eq '--jq' -and $args[3] -eq '.assets[].name') {
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value ($args -join ' ')
    if ($env:PUBLISH_CHART_TEST_FAIL) { [Console]::Error.WriteLine('gh: Server Error (HTTP 500)'); exit 1 }
    $env:PUBLISH_CHART_TEST_ASSETS -split ','
    exit 0
}
exit 2
'@
    function Invoke-ImagesStep([bool]$HasImageWorkflow, [string]$Assets = '', [string]$Fail = '') {
        $folder = Join-Path $temp "images-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path (Join-Path $folder '.github/workflows') | Out-Null
        if ($HasImageWorkflow) { Set-Content -LiteralPath (Join-Path $folder '.github/workflows/publish-image.yml') -Value 'name: Publish container image' }
        Remove-Item -LiteralPath $assetsLog -ErrorAction SilentlyContinue
        $prelude = @($stop, "function gh { & pwsh -NoProfile -File '$assetsGh' @args }")
        Push-Location -LiteralPath $folder
        try { $result = Invoke-StepLine ($prelude + $imagesStep) @{ GH_REPO = 'o/r'; TAG = 'v1.2.3'; PUBLISH_CHART_TEST_ASSETS = $Assets; PUBLISH_CHART_TEST_FAIL = $Fail; PUBLISH_CHART_TEST_LOG = $assetsLog } } finally { Pop-Location }
        $result | Add-Member -NotePropertyName Log -NotePropertyValue "$(if (Test-Path -LiteralPath $assetsLog) { Get-Content -Raw -LiteralPath $assetsLog })"
        $result
    }
    $noImages = Invoke-ImagesStep $false
    Check 'images step: a project without publish-image.yml passes without calling gh' ($noImages.Code -eq 0 -and $noImages.Output.Contains('The project builds no container image') -and -not $noImages.Log.Trim()) "exit $($noImages.Code); output: $($noImages.Output); log: $($noImages.Log)"
    $recorded = Invoke-ImagesStep $true 'other.json,image.json'
    Check 'images step: a release whose assets include image.json passes' ($recorded.Code -eq 0 -and $recorded.Log.Contains('releases/tags/v1.2.3')) "exit $($recorded.Code); output: $($recorded.Output); log: $($recorded.Log)"
    $unrecorded = Invoke-ImagesStep $true 'other.json'
    Check 'images step: a release without image.json fails naming has no image.json yet' ($unrecorded.Code -ne 0 -and $unrecorded.Output.Contains('has no image.json yet')) "exit $($unrecorded.Code); output: $($unrecorded.Output)"
    $unread = Invoke-ImagesStep $true 'image.json' '1'
    Check 'images step: a failed gh call fails naming gh api' ($unread.Code -ne 0 -and $unread.Output.Contains('gh api couldn''t read the assets of the release v1.2.3 (exit code 1)')) "exit $($unread.Code); output: $($unread.Output)"

    # The charts step, from reading the answer to writing the matrix, run in temporary folders that hold the Chart.yaml
    # files each case gives.
    $chartsStep = Get-Block $chartLines '$folders = @(' '"matrix='
    Check 'charts step: publish-chart.yml has the lines this test runs' ($chartsStep.Count -gt 0 -and @($chartsStep | Where-Object { $_.StartsWith('[Array]::Sort(') }).Count -eq 1) "lines: $($chartsStep.Count)"
    function Invoke-ChartsStep([string]$Answer, [hashtable]$Files) {
        $folder = Join-Path $temp "charts-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $folder | Out-Null
        foreach ($path in $Files.Keys) {
            $chartFolder = Join-Path $folder $path
            New-Item -ItemType Directory -Force -Path $chartFolder | Out-Null
            Set-Content -LiteralPath (Join-Path $chartFolder 'Chart.yaml') -Value $Files[$path]
        }
        Push-Location -LiteralPath $folder
        try { Invoke-StepLine (@($stop) + $chartsStep) @{ CHARTS = $Answer; OWNER = 'NCodeGroup' } } finally { Pop-Location }
    }
    $two = Invoke-ChartsStep 'charts/worker, charts/api' @{ 'charts/worker' = @('apiVersion: v2', 'name: worker', 'version: 0.1.0'); 'charts/api' = @('apiVersion: v2', 'name: api', 'version: 0.1.0') }
    $twoMatrix = 'matrix={"include":[{"key":"1","name":"api","folder":"charts/api","chart":"ghcr.io/ncodegroup/charts/api"},{"key":"2","name":"worker","folder":"charts/worker","chart":"ghcr.io/ncodegroup/charts/worker"}]}'
    Check 'charts step: two charts are named from their Chart.yaml, sorted by name, under the lowercased owner' ($two.Code -eq 0 -and $two.GitHubOutput.Trim().Replace("`r`n", "`n") -ceq $twoMatrix) "exit $($two.Code); output: $($two.Output); GITHUB_OUTPUT: $($two.GitHubOutput)"
    $one = Invoke-ChartsStep 'chart' @{ 'chart' = @('apiVersion: v2', 'name: "my-chart" # the name', 'version: 0.1.0') }
    Check 'charts step: one chart is a list of one, and a quoted name with a comment is read' ($one.Code -eq 0 -and $one.GitHubOutput.Trim() -ceq 'matrix={"include":[{"key":"1","name":"my-chart","folder":"chart","chart":"ghcr.io/ncodegroup/charts/my-chart"}]}') "exit $($one.Code); output: $($one.Output); GITHUB_OUTPUT: $($one.GitHubOutput)"
    $api = @('apiVersion: v2', 'name: api')
    $refused = @(
        @{ Name = 'an empty entry'; Answer = 'charts/api,'; Files = @{ 'charts/api' = $api }; Says = 'has an empty entry' }
        @{ Name = 'a folder without Chart.yaml'; Answer = 'charts/api, charts/worker'; Files = @{ 'charts/api' = $api }; Says = 'charts/worker/Chart.yaml' }
        @{ Name = 'a name an OCI repository can''t take'; Answer = 'charts/api'; Files = @{ 'charts/api' = @('apiVersion: v2', 'name: My_Chart') }; Says = 'charts/api/Chart.yaml' }
        @{ Name = 'a name twice'; Answer = 'charts/api, charts/other'; Files = @{ 'charts/api' = $api; 'charts/other' = $api }; Says = 'hold one name twice' }
    )
    $wrong = foreach ($case in $refused) {
        $result = Invoke-ChartsStep $case.Answer $case.Files
        if (-not ($result.Code -ne 0 -and -not $result.GitHubOutput.Trim() -and $result.Output.Contains($case.Says))) { "$($case.Name): exit $($result.Code); output: $($result.Output); GITHUB_OUTPUT: $($result.GitHubOutput)" }
    }
    Check 'charts step: an empty entry, a folder without Chart.yaml, a name an OCI repository can''t take and a name twice are refused, writing no matrix' (-not $wrong) (@($wrong) -join ' | ')

    # The package step, from creating the folder to the .tgz check, run in a temporary folder with a stand-in for helm
    # that writes package/<NAME>-<VERSION>.tgz, or package/wrong.tgz, or exits 1, as PUBLISH_CHART_TEST_HELM says.
    $packageStep = Get-Block $chartLines 'New-Item -ItemType Directory -Force -Path package' 'if ($packages.Count -ne 1'
    Check 'package step: publish-chart.yml has the lines this test runs' ($packageStep.Count -eq 5 -and @($packageStep | Where-Object { $_.StartsWith('helm package ') }).Count -eq 1) "lines: $($packageStep.Count)"
    $packageStandIn = @'
function helm {
    $global:LASTEXITCODE = 0
    if ($env:PUBLISH_CHART_TEST_HELM -ceq 'fail') { $global:LASTEXITCODE = 1; return }
    $file = if ($env:PUBLISH_CHART_TEST_HELM -ceq 'wrong') { 'wrong.tgz' } else { "$env:NAME-$env:VERSION.tgz" }
    Set-Content -LiteralPath "package/$file" -Value 'chart'
}
'@ -split "`n"
    function Invoke-PackageStep([string]$Helm) {
        $folder = Join-Path $temp "package-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $folder | Out-Null
        Push-Location -LiteralPath $folder
        try { Invoke-StepLine (@($stop) + $packageStandIn + $packageStep) @{ FOLDER = 'charts/api'; NAME = 'api'; VERSION = '1.2.3'; PUBLISH_CHART_TEST_HELM = $Helm } } finally { Pop-Location }
    }
    $packaged = Invoke-PackageStep 'right'
    Check 'package step: helm writing api-1.2.3.tgz passes' ($packaged.Code -eq 0) "exit $($packaged.Code); output: $($packaged.Output)"
    $wrongFile = Invoke-PackageStep 'wrong'
    Check 'package step: helm writing another file fails naming what it wrote' ($wrongFile.Code -ne 0 -and $wrongFile.Output.Contains('helm package wrote wrong.tgz for charts/api, not api-1.2.3.tgz')) "exit $($wrongFile.Code); output: $($wrongFile.Output)"
    $failedPackage = Invoke-PackageStep 'fail'
    Check 'package step: a failed helm package fails naming helm package' ($failedPackage.Code -ne 0 -and $failedPackage.Output.Contains('helm package failed with exit code 1 for charts/api')) "exit $($failedPackage.Code); output: $($failedPackage.Output)"

    # The push step, from the repository path to the digest line, run with stand-ins for the registry and helm, defined
    # before its lines: the token request answers a token; each manifest read answers the next status in
    # PUBLISH_CHART_TEST_ANSWERS, a comma-separated list, with PUBLISH_CHART_TEST_DIGEST as its Docker-Content-Digest;
    # helm exits 1 for the command that PUBLISH_CHART_TEST_HELM_FAIL names (registry or push), and for each of the first
    # PUBLISH_CHART_TEST_PUSH_FAILS pushes; Start-Sleep sleeps not at all, and Get-Random gives the largest number it
    # can, so each wait, with its random part, is known; every call is logged to PUBLISH_CHART_TEST_LOG.
    $pushStep = Get-Block $chartLines '$path = $env:CHART.Substring(' '"digest=$digest"'
    Check 'push step: publish-chart.yml has the lines this test runs' ($pushStep.Count -gt 0 -and @($pushStep | Where-Object { $_.StartsWith('helm push ') }).Count -eq 1) "lines: $($pushStep.Count)"
    $pushLog = Join-Path $temp 'push.log'
    $pushStandIns = @'
$ErrorActionPreference = 'Stop'
$global:answers = @($env:PUBLISH_CHART_TEST_ANSWERS -split ',')
$global:reads = 0
function Invoke-RestMethod([int]$TimeoutSec, [hashtable]$Headers, [string]$Uri) {
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "token $Uri"
    [pscustomobject]@{ token = 'registry-token' }
}
function Invoke-WebRequest([string]$Method, [int]$TimeoutSec, [switch]$SkipHttpErrorCheck, [string]$Uri, [hashtable]$Headers) {
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "$Method $Uri"
    $status = [int]$global:answers[$global:reads]
    $global:reads++
    [pscustomobject]@{ StatusCode = $status; Headers = @{ 'Docker-Content-Digest' = @($env:PUBLISH_CHART_TEST_DIGEST) } }
}
$global:pushes = 0
function helm {
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "helm $($args -join ' ')"
    $global:LASTEXITCODE = if ($args[0] -eq $env:PUBLISH_CHART_TEST_HELM_FAIL) { 1 } else { 0 }
    if ($args[0] -eq 'push' -and $global:pushes++ -lt [int]$env:PUBLISH_CHART_TEST_PUSH_FAILS) { $global:LASTEXITCODE = 1 }
}
function Start-Sleep([int]$Seconds) { Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "sleep $Seconds" }
function Get-Random([int]$Maximum) { $Maximum - 1 }
'@ -split "`n"
    $chartDigest = "sha256:$('c' * 64)"
    function Invoke-PushStep([string]$Answers, [string]$Digest = $chartDigest, [string]$HelmFail = '', [int]$PushFails = 0) {
        if (Test-Path -LiteralPath $pushLog) { Remove-Item -LiteralPath $pushLog }
        $variables = @{
            ACTOR = 'octocat'; TOKEN = 'run-token'; CHART = 'ghcr.io/ncodegroup/charts/api'; NAME = 'api'; VERSION = '1.2.3'
            PUBLISH_CHART_TEST_LOG = $pushLog; PUBLISH_CHART_TEST_ANSWERS = $Answers; PUBLISH_CHART_TEST_DIGEST = $Digest
            PUBLISH_CHART_TEST_HELM_FAIL = $HelmFail; PUBLISH_CHART_TEST_PUSH_FAILS = "$PushFails"
        }
        $result = Invoke-StepLine ($pushStandIns + $pushStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $pushLog) { Get-Content -LiteralPath $pushLog })
        $result
    }
    $callsStarting = { param($r, $prefix) @($r.Calls | Where-Object { $_.StartsWith($prefix) }).Count }
    $manifest = 'Head https://ghcr.io/v2/ncodegroup/charts/api/manifests/1.2.3'
    $login = 'helm registry login ghcr.io --username octocat --password-stdin'
    $digestLine = "digest=$chartDigest"

    $pushed = Invoke-PushStep '404,200'
    $want = @('token https://ghcr.io/token?service=ghcr.io&scope=repository:ncodegroup/charts/api:pull,push', $login, $manifest, 'helm push package/api-1.2.3.tgz oci://ghcr.io/ncodegroup/charts', $manifest) -join ' | '
    $detail = "exit $($pushed.Code); calls: $($pushed.Calls -join ' | '); output: $($pushed.Output); GITHUB_OUTPUT: $($pushed.GitHubOutput)"
    Check 'push step: a version the registry answers 404 for is pushed once to oci://ghcr.io/ncodegroup/charts, and its digest is written' ($pushed.Code -eq 0 -and ($pushed.Calls -join ' | ') -ceq $want -and $pushed.GitHubOutput.Trim() -ceq $digestLine) $detail

    $heldVersion = Invoke-PushStep '200'
    $detail = "exit $($heldVersion.Code); calls: $($heldVersion.Calls -join ' | '); output: $($heldVersion.Output); GITHUB_OUTPUT: $($heldVersion.GitHubOutput)"
    Check 'push step: a version the registry answers 200 for pushes nothing, says so and writes the held digest' ($heldVersion.Code -eq 0 -and (& $callsStarting $heldVersion 'helm push') -eq 0 -and $heldVersion.Output.Contains('nothing is pushed') -and $heldVersion.GitHubOutput.Trim() -ceq $digestLine) $detail

    $wrong = foreach ($status in '401', '500') {
        $result = Invoke-PushStep $status
        if (-not ($result.Code -ne 0 -and (& $callsStarting $result 'helm push') -eq 0 -and $result.Output.Contains("The registry answered HTTP $status") -and -not $result.GitHubOutput.Trim())) { "${status}: exit $($result.Code); calls: $($result.Calls -join ' | '); output: $($result.Output)" }
    }
    Check 'push step: a 401 or a 500 fails, pushing nothing and writing no digest' (-not $wrong) (@($wrong) -join ' || ')

    $failedLogin = Invoke-PushStep '404,200' -HelmFail 'registry'
    $detail = "exit $($failedLogin.Code); calls: $($failedLogin.Calls -join ' | '); output: $($failedLogin.Output)"
    Check 'push step: a failed helm registry login fails naming it, reading and pushing nothing and writing no digest' ($failedLogin.Code -ne 0 -and $failedLogin.Output.Contains('helm registry login failed with exit code 1') -and (& $callsStarting $failedLogin 'helm push') -eq 0 -and (& $callsStarting $failedLogin 'Head ') -eq 0 -and -not $failedLogin.GitHubOutput.Trim()) $detail

    $failedPush = Invoke-PushStep '404,404,404' -HelmFail 'push'
    $detail = "exit $($failedPush.Code); calls: $($failedPush.Calls -join ' | '); output: $($failedPush.Output)"
    Check 'push step: a helm push that fails three times fails naming it and the chart, after waiting 15 and then 30 seconds and a random part of under 5 and reading the registry before each later try, writing no digest' ($failedPush.Code -ne 0 -and $failedPush.Output.Contains('helm push failed with exit code 1 for ghcr.io/ncodegroup/charts/api:1.2.3, 3 times.') -and (& $callsStarting $failedPush 'helm push') -eq 3 -and (& $callsStarting $failedPush 'Head ') -eq 3 -and $failedPush.Calls -ccontains 'sleep 19' -and $failedPush.Calls -ccontains 'sleep 34' -and -not $failedPush.GitHubOutput.Trim()) $detail

    $retried = Invoke-PushStep '404,404,200' -PushFails 1
    $detail = "exit $($retried.Code); calls: $($retried.Calls -join ' | '); output: $($retried.Output); GITHUB_OUTPUT: $($retried.GitHubOutput)"
    Check 'push step: a helm push that fails once is tried again once the registry answers 404, saying it reads the registry before try 2 of 3, and its digest is written' ($retried.Code -eq 0 -and (& $callsStarting $retried 'helm push') -eq 2 -and @($retried.Calls | Where-Object { $_ -ceq 'sleep 19' }).Count -eq 1 -and $retried.Output.Contains('reading the registry again before try 2 of 3.') -and $retried.GitHubOutput.Trim() -ceq $digestLine) $detail

    $stored = Invoke-PushStep '404,200' -PushFails 1
    $detail = "exit $($stored.Code); calls: $($stored.Calls -join ' | '); output: $($stored.Output); GITHUB_OUTPUT: $($stored.GitHubOutput)"
    Check 'push step: a failed push that stored the version stops at the registry''s digest' ($stored.Code -eq 0 -and (& $callsStarting $stored 'helm push') -eq 1 -and $stored.Output.Contains('after try 1') -and $stored.GitHubOutput.Trim() -ceq $digestLine) $detail

    $late = Invoke-PushStep '404,404,404,200'
    $detail = "exit $($late.Code); calls: $($late.Calls -join ' | '); output: $($late.Output); GITHUB_OUTPUT: $($late.GitHubOutput)"
    Check 'push step: a version the registry lists only at a later read after the push is read again after 5 and then 10 seconds, pushed once, and its digest is written' ($late.Code -eq 0 -and (& $callsStarting $late 'helm push') -eq 1 -and (& $callsStarting $late 'Head ') -eq 4 -and (@($late.Calls | Where-Object { $_.StartsWith('sleep ') }) -join ',') -ceq 'sleep 5,sleep 10' -and $late.GitHubOutput.Trim() -ceq $digestLine) $detail

    $unlisted = Invoke-PushStep '404,404,404,404,404,404'
    $detail = "exit $($unlisted.Code); calls: $($unlisted.Calls -join ' | '); output: $($unlisted.Output)"
    Check 'push step: a version the registry doesn''t list in five reads after the push fails, writing no digest' ($unlisted.Code -ne 0 -and (& $callsStarting $unlisted 'helm push') -eq 1 -and (& $callsStarting $unlisted 'Head ') -eq 6 -and $unlisted.Output.Contains('after the push') -and -not $unlisted.GitHubOutput.Trim()) $detail

    $badDigest = Invoke-PushStep '200' "sha256:$('C' * 64)"
    $detail = "exit $($badDigest.Code); output: $($badDigest.Output); GITHUB_OUTPUT: $($badDigest.GitHubOutput)"
    Check 'push step: a 200 with a digest that isn''t sha256 and 64 lowercase hex digits fails, writing no digest' ($badDigest.Code -ne 0 -and $badDigest.Output.Contains('isn''t a sha256 digest') -and -not $badDigest.GitHubOutput.Trim()) $detail

    # The record step, from reading the publish job's entries to the summary lines, run with a stand-in for gh in a
    # folder that holds the entries each case gives, as the step's download leaves them. The stand-in logs every call to
    # PUBLISH_CHART_TEST_LOG: the release lookup prints PUBLISH_CHART_TEST_RELEASE, reading asset 77 prints
    # PUBLISH_CHART_TEST_HELD, and `release upload` copies the file to PUBLISH_CHART_TEST_UPLOADED.
    $recordStep = Get-Block $chartLines '$charts = @(foreach ($want in ' 'foreach ($chart in $charts) { "Recorded '
    Check 'record step: publish-chart.yml has the lines this test runs' ($recordStep.Count -gt 0 -and @($recordStep | Where-Object { $_.StartsWith('gh release upload') }).Count -eq 1) "lines: $($recordStep.Count)"
    $recordGh = Join-Path $temp 'record-gh.ps1'
    $recordLog = Join-Path $temp 'record-gh.log'
    $recordUploaded = Join-Path $temp 'record-uploaded.json'
    Set-Content -LiteralPath $recordGh -Encoding utf8NoBOM -Value @'
Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value ($args -join ' ')
if ($args[0] -eq 'api' -and $args[1] -eq 'repos/o/r/releases/tags/v1.2.3') {
    $env:PUBLISH_CHART_TEST_RELEASE
    exit 0
}
if ($args[0] -eq 'api' -and $args[1] -eq '-H' -and $args[3] -eq 'repos/o/r/releases/assets/77') {
    $env:PUBLISH_CHART_TEST_HELD
    exit 0
}
if ($args[0] -eq 'release' -and $args[1] -eq 'upload') {
    if ($env:PUBLISH_CHART_TEST_UPLOAD_FAIL) { exit 1 }
    Copy-Item -LiteralPath $args[3] -Destination $env:PUBLISH_CHART_TEST_UPLOADED
    exit 0
}
exit 2
'@
    $recordFolder = Join-Path $temp 'record-step'
    $apiDigest = "sha256:$('a' * 64)"
    $workerDigest = "sha256:$('b' * 64)"
    $apiEntry = '{"chart":"ghcr.io/o/charts/api","version":"1.2.3","digest":"' + $apiDigest + '"}'
    $workerEntry = '{"chart":"ghcr.io/o/charts/worker","version":"1.2.3","digest":"' + $workerDigest + '"}'
    $bothEntries = @{ '1' = $apiEntry; '2' = $workerEntry }
    $twoCharts = '{"include":[{"key":"1","name":"api","folder":"charts/api","chart":"ghcr.io/o/charts/api"},{"key":"2","name":"worker","folder":"charts/worker","chart":"ghcr.io/o/charts/worker"}]}'
    $expected = '{"charts":[' + $apiEntry + ',' + $workerEntry + ']}'
    function Invoke-RecordStep([string]$Release, [hashtable]$Entries = $bothEntries, [string]$Held = '', [string]$UploadFail = '') {
        foreach ($file in $recordLog, $recordUploaded) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file } }
        if (Test-Path -LiteralPath $recordFolder) { Remove-Item -LiteralPath $recordFolder -Recurse -Force }
        New-Item -ItemType Directory -Path $recordFolder | Out-Null
        foreach ($key in $Entries.Keys) {
            $entryFolder = New-Item -ItemType Directory -Force -Path (Join-Path $recordFolder "entries/chart-entry-$key")
            Set-Content -LiteralPath (Join-Path $entryFolder 'entry.json') -Value $Entries[$key] -NoNewline -Encoding utf8NoBOM
        }
        $variables = @{
            GH_REPO = 'o/r'; TAG = 'v1.2.3'; VERSION = '1.2.3'; MATRIX = $twoCharts
            PUBLISH_CHART_TEST_LOG = $recordLog; PUBLISH_CHART_TEST_RELEASE = $Release; PUBLISH_CHART_TEST_HELD = $Held
            PUBLISH_CHART_TEST_UPLOAD_FAIL = $UploadFail; PUBLISH_CHART_TEST_UPLOADED = $recordUploaded
        }
        Push-Location -LiteralPath $recordFolder
        try { $result = Invoke-StepLine (@($stop, "function gh { & pwsh -NoProfile -File '$recordGh' @args }") + $recordStep) $variables } finally { Pop-Location }
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $recordLog) { Get-Content -LiteralPath $recordLog })
        $result | Add-Member -NotePropertyName Uploaded -NotePropertyValue $(if (Test-Path -LiteralPath $recordUploaded) { Get-Content -Raw -LiteralPath $recordUploaded })
        $result
    }
    $uploads = { param($r) @($r.Calls | Where-Object { $_.StartsWith('release upload') }).Count }

    $recorded = Invoke-RecordStep '{"assets":[]}'
    $detail = "exit $($recorded.Code); calls: $($recorded.Calls -join ' | '); output: $($recorded.Output); summary: $($recorded.Summary); uploaded: $($recorded.Uploaded)"
    Check 'record step: a release without chart.json gets one upload of every chart''s entry, in the matrix''s order, as one compact list, with a summary line for each' ($recorded.Code -eq 0 -and (& $uploads $recorded) -eq 1 -and $recorded.Uploaded -ceq $expected -and $recorded.Summary.Contains("Recorded ghcr.io/o/charts/api:1.2.3 at $apiDigest on the release v1.2.3.") -and $recorded.Summary.Contains("Recorded ghcr.io/o/charts/worker:1.2.3 at $workerDigest on the release v1.2.3.")) $detail

    $held = Invoke-RecordStep '{"assets":[{"id":77,"name":"chart.json"}]}' -Held $expected
    $detail = "exit $($held.Code); calls: $($held.Calls -join ' | '); output: $($held.Output)"
    Check 'record step: a release that holds the same record uploads nothing and says there is nothing to record' ($held.Code -eq 0 -and (& $uploads $held) -eq 0 -and $held.Output.Contains('nothing to record')) $detail

    $other = Invoke-RecordStep '{"assets":[{"id":77,"name":"chart.json"}]}' -Held $expected.Replace($workerDigest, "sha256:$('c' * 64)")
    $detail = "exit $($other.Code); calls: $($other.Calls -join ' | '); output: $($other.Output)"
    Check 'record step: a release that holds another record fails, uploads nothing and says the record is never rewritten' ($other.Code -ne 0 -and (& $uploads $other) -eq 0 -and $other.Output.Contains('never rewritten')) $detail

    $missingEntry = Invoke-RecordStep '{"assets":[]}' @{ '1' = $apiEntry }
    $detail = "exit $($missingEntry.Code); calls: $($missingEntry.Calls -join ' | '); output: $($missingEntry.Output)"
    Check 'record step: a missing entry fails naming the chart and the entry''s file before reading the release' ($missingEntry.Code -ne 0 -and -not $missingEntry.Calls.Count -and $missingEntry.Output.Contains('left no entry for ghcr.io/o/charts/worker:1.2.3') -and $missingEntry.Output.Contains('entries/chart-entry-2/entry.json')) $detail

    $failedUpload = Invoke-RecordStep '{"assets":[]}' -UploadFail '1'
    $detail = "exit $($failedUpload.Code); calls: $($failedUpload.Calls -join ' | '); output: $($failedUpload.Output)"
    Check 'record step: a failed upload fails the step and says gh release upload failed' ($failedUpload.Code -ne 0 -and $failedUpload.Output.Contains('gh release upload failed')) $detail

    # The sign job's anonymous step, from the folder without a registry login to the success line, run with stand-ins
    # for helm and cosign that log each call to PUBLISH_CHART_TEST_LOG, marked (anonymous) when DOCKER_CONFIG (and, for
    # helm, HELM_REGISTRY_CONFIG) point under RUNNER_TEMP, and that exit 1 when PUBLISH_CHART_TEST_ANONYMOUS names them
    # (pull for helm, verify for cosign).
    $anonymousStep = Get-Block $chartLines '$anonymous = Join-Path $env:RUNNER_TEMP' '"$($env:CHART):$($env:VERSION) pulled'
    Check 'anonymous step: publish-chart.yml has the lines this test runs' ($anonymousStep.Count -eq 9 -and @($anonymousStep | Where-Object { $_.StartsWith('helm pull ') }).Count -eq 1 -and @($anonymousStep | Where-Object { $_.StartsWith('cosign verify ') }).Count -eq 1) "lines: $($anonymousStep.Count)"
    $anonymousStandIns = @'
function helm {
    $global:LASTEXITCODE = 0
    $mark = if ("$env:DOCKER_CONFIG".StartsWith($env:RUNNER_TEMP) -and "$env:HELM_REGISTRY_CONFIG".StartsWith($env:RUNNER_TEMP)) { ' (anonymous)' } else { '' }
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "helm $($args -join ' ')$mark"
    if ($env:PUBLISH_CHART_TEST_ANONYMOUS -ceq 'pull') { $global:LASTEXITCODE = 1 }
}
function cosign {
    $global:LASTEXITCODE = 0
    $mark = if ("$env:DOCKER_CONFIG".StartsWith($env:RUNNER_TEMP)) { ' (anonymous)' } else { '' }
    Add-Content -LiteralPath $env:PUBLISH_CHART_TEST_LOG -Value "cosign $($args -join ' ')$mark"
    if ($env:PUBLISH_CHART_TEST_ANONYMOUS -ceq 'verify') { $global:LASTEXITCODE = 1 }
}
'@ -split "`n"
    $anonymousLog = Join-Path $temp 'anonymous.log'
    $anonymousDigest = "sha256:$('a' * 64)"
    function Invoke-AnonymousStep([string]$Case = '') {
        if (Test-Path -LiteralPath $anonymousLog) { Remove-Item -LiteralPath $anonymousLog }
        $variables = @{
            CHART = 'ghcr.io/o/charts/api'; VERSION = '1.2.3'; DIGEST = $anonymousDigest
            IDENTITY = 'https://github.com/o/r/.github/workflows/publish-chart.yml@refs/tags/v1.2.3'; RUNNER_TEMP = $temp
            PUBLISH_CHART_TEST_ANONYMOUS = $Case; PUBLISH_CHART_TEST_LOG = $anonymousLog
        }
        $result = Invoke-StepLine (@($stop) + $anonymousStandIns + $anonymousStep) $variables
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $anonymousLog) { Get-Content -LiteralPath $anonymousLog })
        $result
    }
    $anonymousPass = Invoke-AnonymousStep
    $detail = "exit $($anonymousPass.Code); calls: $($anonymousPass.Calls -join ' | '); output: $($anonymousPass.Output)"
    Check 'anonymous step: a chart that pulls and verifies with no registry login passes, pulling before verifying, both calls made anonymously' ($anonymousPass.Code -eq 0 -and $anonymousPass.Calls.Count -eq 2 -and $anonymousPass.Calls[0].StartsWith('helm pull oci://ghcr.io/o/charts/api --version 1.2.3') -and $anonymousPass.Calls[0].EndsWith(' (anonymous)') -and $anonymousPass.Calls[1].StartsWith("cosign verify ghcr.io/o/charts/api@sha256:") -and $anonymousPass.Calls[1].EndsWith(' (anonymous)') -and $anonymousPass.Output.Contains('verified anonymously')) $detail
    $anonymousPullFail = Invoke-AnonymousStep 'pull'
    $detail = "exit $($anonymousPullFail.Code); calls: $($anonymousPullFail.Calls -join ' | '); output: $($anonymousPullFail.Output)"
    Check 'anonymous step: a failed helm pull fails naming the chart and helm pull, and verifies nothing' ($anonymousPullFail.Code -ne 0 -and $anonymousPullFail.Calls.Count -eq 1 -and $anonymousPullFail.Output.Contains('can''t pull ghcr.io/o/charts/api:1.2.3') -and $anonymousPullFail.Output.Contains('helm pull exited with code 1')) $detail
    $anonymousVerifyFail = Invoke-AnonymousStep 'verify'
    $detail = "exit $($anonymousVerifyFail.Code); calls: $($anonymousVerifyFail.Calls -join ' | '); output: $($anonymousVerifyFail.Output)"
    Check 'anonymous step: a failed cosign verify fails naming the chart''s digest and cosign verify' ($anonymousVerifyFail.Code -ne 0 -and $anonymousVerifyFail.Output.Contains('can''t verify the signature of ghcr.io/o/charts/api@sha256:') -and $anonymousVerifyFail.Output.Contains('cosign verify exited with code 1')) $detail

    # The merge gate's Helm chart job runs its step from helm-chart.yml.jinja's lines, which hold no Jinja.
    $helmLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'helm-chart.yml.jinja') | ForEach-Object { $_.Trim() })

    # The lint, CRD and dry-run steps, from their lines, run in a new folder holding charts/api/Chart.yaml and the
    # case's files, with stand-ins for helm and kubectl that log each call to HELM_CHART_TEST_LOG and exit 1 when
    # HELM_CHART_TEST_FAIL is set and the call's arguments contain it.
    $lintStep = Get-Block $helmLines '$values = @(Get-ChildItem' 'foreach ($file in $values) { helm lint'
    $crdStep = Get-Block $helmLines '$crds = "$env:CHART/ci/crds"' 'if ($LASTEXITCODE) { throw "The CRDs in'
    $dryRunStep = Get-Block $helmLines 'kubectl create namespace helm-chart' 'foreach ($file in $values) { helm install'
    Check 'helm steps: helm-chart.yml has the lines this test runs' ($lintStep.Count -eq 3 -and $crdStep.Count -eq 6 -and $dryRunStep.Count -eq 5 -and $lintStep[0] -ceq $dryRunStep[2]) "lines: lint $($lintStep.Count), crds $($crdStep.Count), dry run $($dryRunStep.Count); values lines equal: $($lintStep.Count -gt 0 -and $dryRunStep.Count -gt 2 -and $lintStep[0] -ceq $dryRunStep[2])"
    $helmStandIns = @'
function helm {
    $global:LASTEXITCODE = 0
    $joined = $args -join ' '
    Add-Content -LiteralPath $env:HELM_CHART_TEST_LOG -Value "helm $joined"
    if ($env:HELM_CHART_TEST_FAIL -and $joined.Contains($env:HELM_CHART_TEST_FAIL)) { $global:LASTEXITCODE = 1 }
}
function kubectl {
    $global:LASTEXITCODE = 0
    $joined = $args -join ' '
    Add-Content -LiteralPath $env:HELM_CHART_TEST_LOG -Value "kubectl $joined"
    if ($env:HELM_CHART_TEST_FAIL -and $joined.Contains($env:HELM_CHART_TEST_FAIL)) { $global:LASTEXITCODE = 1 }
}
'@ -split "`n"
    $helmLog = Join-Path $temp 'helm-steps.log'
    function Invoke-HelmStep([string[]]$Step, [string[]]$Files = @(), [string]$Fail = '') {
        $folder = Join-Path $temp "helm-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path (Join-Path $folder 'charts/api') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $folder 'charts/api/Chart.yaml') -Value 'name: api'
        foreach ($file in $Files) {
            $path = Join-Path $folder "charts/api/$file"
            New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
            Set-Content -LiteralPath $path -Value 'x: 1'
        }
        if (Test-Path -LiteralPath $helmLog) { Remove-Item -LiteralPath $helmLog }
        Push-Location -LiteralPath $folder
        try { $result = Invoke-StepLine (@($stop) + $helmStandIns + $Step) @{ CHART = 'charts/api'; HELM_CHART_TEST_LOG = $helmLog; HELM_CHART_TEST_FAIL = $Fail } } finally { Pop-Location }
        $result | Add-Member -NotePropertyName Calls -NotePropertyValue @(if (Test-Path -LiteralPath $helmLog) { Get-Content -LiteralPath $helmLog })
        $result
    }
    $valuesFiles = 'ci/b-values.yaml', 'ci/a-values.yaml', 'ci/other.yaml'

    $lintDefault = Invoke-HelmStep $lintStep
    $detail = "exit $($lintDefault.Code); calls: $($lintDefault.Calls -join ' | '); output: $($lintDefault.Output)"
    Check 'helm steps: lint without ci values calls exactly helm lint charts/api' ($lintDefault.Code -eq 0 -and ($lintDefault.Calls -join ' | ') -ceq 'helm lint charts/api') $detail
    $lintValues = Invoke-HelmStep $lintStep $valuesFiles
    $detail = "exit $($lintValues.Code); calls: $($lintValues.Calls -join ' | '); output: $($lintValues.Output)"
    Check 'helm steps: lint with ci values lints each *-values.yaml file in name order and no other file' ($lintValues.Code -eq 0 -and ($lintValues.Calls -join ' | ') -ceq 'helm lint charts/api --values charts/api/ci/a-values.yaml | helm lint charts/api --values charts/api/ci/b-values.yaml') $detail
    $lintFail = Invoke-HelmStep $lintStep $valuesFiles 'b-values'
    $detail = "exit $($lintFail.Code); calls: $($lintFail.Calls -join ' | '); output: $($lintFail.Output)"
    Check 'helm steps: a failed lint fails naming the chart and the values file' ($lintFail.Code -ne 0 -and $lintFail.Output.Contains('helm lint failed with exit code 1 for charts/api with charts/api/ci/b-values.yaml')) $detail

    $crdNone = Invoke-HelmStep $crdStep
    $detail = "exit $($crdNone.Code); calls: $($crdNone.Calls -join ' | '); output: $($crdNone.Output)"
    Check 'helm steps: CRDs without a ci/crds folder install nothing and say so' ($crdNone.Code -eq 0 -and $crdNone.Calls.Count -eq 0 -and $crdNone.Output.Contains('has no ci/crds folder')) $detail
    $crdApplied = Invoke-HelmStep $crdStep @('ci/crds/cert-manager.yaml')
    $detail = "exit $($crdApplied.Code); calls: $($crdApplied.Calls -join ' | '); output: $($crdApplied.Output)"
    Check 'helm steps: CRDs in ci/crds are applied server-side, then waited for until established' ($crdApplied.Code -eq 0 -and ($crdApplied.Calls -join ' | ') -ceq 'kubectl apply --server-side -f charts/api/ci/crds | kubectl wait --for condition=established --timeout=120s crd --all') $detail
    $crdFail = Invoke-HelmStep $crdStep @('ci/crds/cert-manager.yaml') 'apply'
    $detail = "exit $($crdFail.Code); calls: $($crdFail.Calls -join ' | '); output: $($crdFail.Output)"
    Check 'helm steps: a failed kubectl apply fails naming the folder, and waits for nothing' ($crdFail.Code -ne 0 -and $crdFail.Calls.Count -eq 1 -and $crdFail.Output.Contains('kubectl apply failed with exit code 1 for charts/api/ci/crds')) $detail

    $dryDefault = Invoke-HelmStep $dryRunStep
    $detail = "exit $($dryDefault.Code); calls: $($dryDefault.Calls -join ' | '); output: $($dryDefault.Output)"
    Check 'helm steps: the dry run without ci values creates the namespace and installs the default values once' ($dryDefault.Code -eq 0 -and ($dryDefault.Calls -join ' | ') -ceq 'kubectl create namespace helm-chart | helm install helm-chart charts/api --namespace helm-chart --dry-run=server') $detail
    $dryValues = Invoke-HelmStep $dryRunStep $valuesFiles
    $detail = "exit $($dryValues.Code); calls: $($dryValues.Calls -join ' | '); output: $($dryValues.Output)"
    Check 'helm steps: the dry run with ci values installs once for each *-values.yaml file in name order' ($dryValues.Code -eq 0 -and ($dryValues.Calls -join ' | ') -ceq 'kubectl create namespace helm-chart | helm install helm-chart charts/api --namespace helm-chart --dry-run=server --values charts/api/ci/a-values.yaml | helm install helm-chart charts/api --namespace helm-chart --dry-run=server --values charts/api/ci/b-values.yaml') $detail
    $dryFail = Invoke-HelmStep $dryRunStep $valuesFiles 'a-values'
    $detail = "exit $($dryFail.Code); calls: $($dryFail.Calls -join ' | '); output: $($dryFail.Output)"
    Check 'helm steps: a failed dry run fails naming the chart and the values file, and installs no later values' ($dryFail.Code -ne 0 -and $dryFail.Output.Contains('helm install --dry-run=server failed with exit code 1 for charts/api with charts/api/ci/a-values.yaml') -and -not ($dryFail.Calls -join ' | ').Contains('b-values')) $detail

    $at = [Array]::FindIndex($helmLines, [Predicate[string]] { param($l) $l.StartsWith('if ($env:RESULT -ne ''success'')') })
    $gateStep = @(if ($at -ge 0 -and $helmLines[$at + 1] -ceq '''Every chart passed its lint and its dry run.''') { $helmLines[$at..($at + 1)] })
    Check 'helm gate: helm-chart.yml has the lines this test runs' ($gateStep.Count -eq 2) "lines: $($gateStep.Count)"
    $gateWrong = @()
    foreach ($gateResult in 'success', 'failure', 'cancelled', 'skipped') {
        $gate = Invoke-StepLine (@($stop) + $gateStep) @{ RESULT = $gateResult }
        $gateOk = if ($gateResult -ceq 'success') { $gate.Code -eq 0 -and $gate.Output.Contains('Every chart passed its lint and its dry run.') } else { $gate.Code -ne 0 -and $gate.Output.Contains("the Check jobs ended with $gateResult") }
        if (-not $gateOk) { $gateWrong += "${gateResult}: exit $($gate.Code); output $($gate.Output)" }
    }
    Check 'helm gate: the Helm chart step passes only for a Check result of success, and fails naming failure, cancelled or skipped' (-not $gateWrong) (@($gateWrong) -join ' || ')
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) { "Tests: FAILED ($($failures.Count))"; exit 1 }
'Tests: PASSED'
# The last git or pwsh call above may have failed on purpose; a caller that reads $LASTEXITCODE, as CI's pwsh shell does, sees 0.
exit 0
