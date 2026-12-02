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
    $unequal = foreach ($copy in $copies) {
        $inChart = Get-Block $chartLines $copy[0] $copy[1]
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

    # The merge gate's Helm chart job runs its step from helm-chart.yml.jinja's lines, which hold no Jinja.
    $helmLines = @(Get-Content -LiteralPath (Join-Path $workflowDir 'helm-chart.yml.jinja') | ForEach-Object { $_.Trim() })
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
