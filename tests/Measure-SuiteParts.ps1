<#
.SYNOPSIS
    Run the parts of one test suite at the same time, as CI's jobs do, time each part and count its PASS lines.

.DESCRIPTION
    Runs the suite once for each group in -Groups, each in a PowerShell process of its own, all at once, with that group
    as the suite's -Part argument. Prints one line per group: "FAIL" with the first non-zero exit code when the run
    failed, "SLOW" when it took longer than -MaxSeconds, else "PASS", each followed by the time in seconds and the
    number of PASS lines the run printed. Then prints the sum of those counts and the wall-clock time of all the runs
    together.
    Ends with "Measure: PASSED" and exit code 0, or "Measure: FAILED (<n>)" and exit code 1, which a sum other than
    -ExpectedPass counts as one failure: it shows a part that no group runs, or that two groups run.

    This script is deliberately not named Test-*.ps1, so that Invoke-AllTests.ps1 does not run it as a suite.

.PARAMETER Suite
    The file name of the suite, such as Test-RepositoryBaseline.ps1, in -Path. It takes -Part.

.PARAMETER Groups
    The groups to run, separated by semicolons, so that pwsh -File passes them as one argument: each is one -Part
    argument for the suite, such as 'rulesets;gate,manifest'.

.PARAMETER Path
    The folder with the suite. Defaults to the folder of this script.

.PARAMETER MaxSeconds
    The longest time in seconds one group may take before it counts as failed. 0, the default, sets no limit.

.PARAMETER ExpectedPass
    The number of PASS lines all the groups print together. 0, the default, sets none.

.EXAMPLE
    .\tests\Measure-SuiteParts.ps1 -Suite Test-RepositoryBaseline.ps1 `
        -Groups 'rulesets;all;contribution;gate,manifest;fork,codeql,real,private' -MaxSeconds 330
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Suite,
    [Parameter(Mandatory)][string]$Groups,
    [string]$Path = $PSScriptRoot,
    [ValidateRange(0, 3600)][double]$MaxSeconds = 0,
    [ValidateRange(0, 100000)][int]$ExpectedPass = 0
)
$ErrorActionPreference = 'Stop'
$pwsh = (Get-Process -Id $PID).Path
$culture = [Globalization.CultureInfo]::InvariantCulture
function Format-Seconds([double]$Seconds) { [string]::Format($culture, '{0:0.0}', $Seconds) }

$file = Join-Path $Path $Suite
if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { "FAIL  $Suite  not found in $Path"; 'Measure: FAILED (1)'; exit 1 }

$wall = [Diagnostics.Stopwatch]::StartNew()
$groupList = @($Groups -split ';' | Where-Object { $_ })
$runs = @($groupList | ForEach-Object -ThrottleLimit $groupList.Count -Parallel {
        $stopwatch = [Diagnostics.Stopwatch]::StartNew()
        $output = @(& $using:pwsh -NoProfile -NonInteractive -File $using:file -Part $_ 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
        $stopwatch.Stop()
        [pscustomobject]@{ Part = $_; Code = $code; Seconds = $stopwatch.Elapsed.TotalSeconds; Passed = @($output | Where-Object { $_ -match '^PASS  ' }).Count }
    })
$wall.Stop()

$failed = 0
$passed = 0
foreach ($run in $groupList | ForEach-Object { $name = $_; $runs | Where-Object Part -eq $name }) {
    $passed += $run.Passed
    $seconds = Format-Seconds $run.Seconds
    if ($run.Code -ne 0) { "FAIL  $($run.Part)  ${seconds}s  exit $($run.Code)  $($run.Passed) PASS"; $failed++ }
    elseif ($MaxSeconds -gt 0 -and $run.Seconds -gt $MaxSeconds) { "SLOW  $($run.Part)  ${seconds}s  limit $([string]::Format($culture, '{0}', $MaxSeconds))s  $($run.Passed) PASS"; $failed++ }
    else { "PASS  $($run.Part)  ${seconds}s  $($run.Passed) PASS" }
}
"Total: $passed PASS, wall $(Format-Seconds $wall.Elapsed.TotalSeconds)s"
if ($ExpectedPass -gt 0 -and $passed -ne $ExpectedPass) { "FAIL  the groups print $passed PASS lines, not $ExpectedPass"; $failed++ }
''
if ($failed) { "Measure: FAILED ($failed)"; exit 1 }
'Measure: PASSED'
exit 0
