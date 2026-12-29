<#
.SYNOPSIS
    Test the runner that runs every test suite, on small fixture suites.

.DESCRIPTION
    Writes fixture folders of tiny Test-*.ps1 scripts, runs tests/Invoke-AllTests.ps1 on each in a child process, and
    checks the result lines, the summary line, the exit code, the logs and the -SkipDotnetBuild forwarding, that suites
    run at the same time at -ThrottleLimit 2 and print in name order, not the order they finish, that -Serial and
    -ThrottleLimit 1 run one at a time, and that two runs at once without -Work log to folders of their own, deleted
    when the run passes. Also checks that the runner runs each -SetupOnly line of the workflow in the parent of -Path
    after the suites, in the workflow's order, fails the run for a setup that fails, skips a line without -SetupOnly,
    gives each setup a log and a -Work folder of its own, and finds the workflow for a relative -Path.
    Also checks that tests/Remove-TestWork.ps1 deletes a work folder or says it couldn't, that
    tests/Remove-OldTestWork.ps1 deletes only an old run's default folder, and that every suite with
    -Work defaults to a folder of its own, kept on a failure and deleted through it on a pass, and, through a trap
    line, kept with its path printed when the suite stops with an error, and that every such suite that builds a
    template snapshot keeps Copier's mirrors in its work folder, not the user's cache. Also checks that
    tests/Measure-Suites.ps1 times a suite, prints the median of -Repeat runs, and fails the run for a suite that
    fails, is missing or is slower than -MaxSeconds, and passes -SkipDotnetBuild to a suite that takes it, and that
    tests/Measure-SuiteParts.ps1 runs a suite's parts at once, counts each part's PASS lines and fails a part that
    fails or is slower than -MaxSeconds, and a total other than -ExpectedPass. Also runs
    tests/node/ci-timing.test.mjs, the cases of the script that times a CI run's jobs. Needs Node.js. Prints PASS
    or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-all-tests-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-InvokeAllTests.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-all-tests-test-$PID"))
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$runner = Join-Path $PSScriptRoot 'Invoke-AllTests.ps1'
$pwsh = (Get-Process -Id $PID).Path
$failures = [Collections.Generic.List[string]]::new()
$trapLine = 'trap { "Kept the work folder: $Work"; break }'

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function New-Fixture([string]$Folder, [hashtable]$Files) {
    New-Item -ItemType Directory -Force $Folder | Out-Null
    foreach ($name in $Files.Keys) { [IO.File]::WriteAllText((Join-Path $Folder $name), $Files[$name]) }
}
function Invoke-Runner([string]$Folder, [string[]]$RunnerArgs = @(), [switch]$DefaultWork) {
    $lines = [Collections.Generic.List[string]]::new()
    $workArgs = if ($DefaultWork) { @() } else { @('-Work', (Join-Path $Folder 'logs')) }
    & $pwsh -NoProfile -NonInteractive -File $runner -Path $Folder @workArgs @RunnerArgs 2>&1 | ForEach-Object { $lines.Add("$_") }
    [pscustomobject]@{ Lines = $lines.ToArray(); ExitCode = $LASTEXITCODE; Text = ($lines -join "`n") }
}
function Invoke-Measure([string[]]$MeasureArgs) {
    $lines = [Collections.Generic.List[string]]::new()
    & $pwsh -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Measure-Suites.ps1') -Path $measure @MeasureArgs 2>&1 | ForEach-Object { $lines.Add("$_") }
    [pscustomobject]@{ Lines = $lines.ToArray(); ExitCode = $LASTEXITCODE; Text = ($lines -join "`n") }
}

function Invoke-MeasureParts([string[]]$MeasureArgs) {
    $lines = [Collections.Generic.List[string]]::new()
    & $pwsh -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Measure-SuiteParts.ps1') -Path $partsFixture -Suite Test-Parts.ps1 @MeasureArgs 2>&1 | ForEach-Object { $lines.Add("$_") }
    [pscustomobject]@{ Lines = $lines.ToArray(); ExitCode = $LASTEXITCODE; Text = ($lines -join "`n") }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$mixed = Join-Path $Work 'mixed'
$dotnet = Join-Path $Work 'dotnet'
$empty = Join-Path $Work 'empty'
$where = Join-Path $Work 'where'
$passScript = "'Pass tests: PASSED'; exit 0`n"
New-Fixture $mixed @{
    'Test-Pass.ps1'  = $passScript
    'Test-Fail.ps1'  = "'PASS  one'; 'FAIL  two  detail'; 'Fail tests: FAILED (1)'; exit 1`n"
    'Test-Throw.ps1' = "`$ErrorActionPreference = 'Stop'; throw 'boom'`n"
    'Helper.ps1'     = "exit 1`n"
}
New-Fixture $dotnet @{
    'Test-Pass.ps1'   = $passScript
    'Test-Dotnet.ps1' = "param([switch]`$SkipDotnetBuild) `"skip: `$SkipDotnetBuild`"; exit 0`n"
}
New-Item -ItemType Directory -Force $empty | Out-Null
# Each suite records the runner's default log folder, by the runner's process ID, whether it exists during the run, and
# whether the other run had started too: it marks itself ready and waits, up to a deadline, for the other's mark.
New-Fixture $where @{
    'Test-Where.ps1' = @'
$runnerId = (Get-Process -Id $PID).Parent.Id
$logs = Join-Path ([IO.Path]::GetTempPath()) "project-template-all-tests-$runnerId"
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "ready-$runnerId.txt"), '')
$deadline = [DateTime]::UtcNow.AddSeconds(60)
while (@(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'ready-*.txt').Count -lt 2 -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 50 }
$both = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'ready-*.txt').Count -eq 2
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "where-$runnerId.txt"), "$logs|$(Test-Path -LiteralPath $logs)|$both")
exit 0
'@
}
$measure = Join-Path $Work 'measure'
New-Fixture $measure @{
    'Test-Quick.ps1'  = "exit 0`n"
    'Test-Broken.ps1' = "exit 1`n"
    'Test-Dotnet.ps1' = "param([switch]`$SkipDotnetBuild) if (`$SkipDotnetBuild) { exit 0 } else { exit 1 }`n"
}
# A suite with parts: each name in -Part, which may be several comma-separated, prints two PASS lines, and "bad" fails.
$partsFixture = Join-Path $Work 'parts'
New-Fixture $partsFixture @{ 'Test-Parts.ps1' = "param([string]`$Part)`n`$names = `$Part -split ','`nforeach (`$n in `$names) { 1..2 | ForEach-Object { `"PASS  `$n `$_`" } }`nif (`$names -contains 'bad') { 'FAIL  bad'; exit 1 }`nexit 0`n" }
$copierFixture = Join-Path $Work 'copier'
New-Fixture $copierFixture @{ 'Test-Cache.ps1' = "`"cache: `$env:COPIER_CACHE_DIR`"; exit 0`n" }
# Two copies of one suite record when they ran: each marks itself ready and waits up to 5 s for the other's mark, so they
# overlap when run at once. Test-A then waits 500 ms more, so it finishes last. Run one at a time, the wait times out.
$pair = Join-Path $Work 'pair'
$pairScript = @'
$start = [DateTime]::UtcNow.Ticks
$name = [IO.Path]::GetFileNameWithoutExtension($PSCommandPath)
$other = if ($name -eq 'Test-A') { 'Test-B' } else { 'Test-A' }
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "ready-$name.txt"), '')
$deadline = [DateTime]::UtcNow.AddSeconds(5)
while (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot "ready-$other.txt")) -and [DateTime]::UtcNow -lt $deadline) { Start-Sleep -Milliseconds 50 }
if ($name -eq 'Test-A') { Start-Sleep -Milliseconds 500 }
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "span-$name.txt"), "$start|$([DateTime]::UtcNow.Ticks)")
exit 0
'@
New-Fixture $pair @{ 'Test-A.ps1' = $pairScript; 'Test-B.ps1' = $pairScript }
function Invoke-PairRunner([string[]]$RunnerArgs = @()) {
    Get-ChildItem -LiteralPath $pair -File | Where-Object { $_.Name -like 'ready-*' -or $_.Name -like 'span-*' } | Remove-Item -Force
    $r = Invoke-Runner $pair $RunnerArgs
    $spans = foreach ($name in 'A', 'B') {
        $file = Join-Path $pair "span-Test-$name.txt"
        if (Test-Path -LiteralPath $file) {
            $start, $end = [IO.File]::ReadAllText($file) -split '\|'
            [pscustomobject]@{ Start = [long]$start; End = [long]$end }
        }
    }
    [pscustomobject]@{ Runner = $r; Spans = @($spans) }
}

$p = Invoke-PairRunner @('-ThrottleLimit', '2')
$ok = ($p.Spans.Count -eq 2) -and ($p.Runner.ExitCode -eq 0)
$a, $b = $p.Spans
Check 'parallel: suites run at the same time' ($ok -and ($a.Start -lt $b.End) -and ($b.Start -lt $a.End)) $p.Runner.Text
$printedA = [array]::IndexOf($p.Runner.Lines, ($p.Runner.Lines -match '^PASS  Test-A\.ps1  ')[0])
$printedB = [array]::IndexOf($p.Runner.Lines, ($p.Runner.Lines -match '^PASS  Test-B\.ps1  ')[0])
Check 'parallel: results print in name order, not the order suites finish' ($ok -and ($a.End -gt $b.End) -and ($printedA -ge 0) -and ($printedA -lt $printedB)) $p.Runner.Text

$p = Invoke-PairRunner @('-Serial')
$a, $b = $p.Spans
Check 'serial: -Serial runs one suite at a time' (($p.Spans.Count -eq 2) -and ($p.Runner.ExitCode -eq 0) -and ($a.End -le $b.Start)) $p.Runner.Text

$p = Invoke-PairRunner @('-ThrottleLimit', '1')
$a, $b = $p.Spans
Check 'throttle: -ThrottleLimit 1 runs one suite at a time' (($p.Spans.Count -eq 2) -and ($p.Runner.ExitCode -eq 0) -and ($a.End -le $b.Start)) $p.Runner.Text

$r = Invoke-Runner $mixed
Check 'mixed: exits 1 and ends with the failed count' (($r.ExitCode -eq 1) -and ($r.Lines[-1] -eq 'All tests: FAILED (2)')) $r.Text
Check 'mixed: prints a PASS line for the passing suite' ($r.Lines -match '^PASS  Test-Pass\.ps1  \d+:\d\d$').Count $r.Text
Check 'mixed: prints a FAIL line for the failing suite' ($r.Lines -match '^FAIL  Test-Fail\.ps1  \d+:\d\d$').Count $r.Text
Check 'mixed: prints a FAIL line for the suite that throws' ($r.Lines -match '^FAIL  Test-Throw\.ps1  \d+:\d\d$').Count $r.Text
Check 'mixed: shows the failed suite''s FAIL line indented' ($r.Lines -contains '  FAIL  two  detail') $r.Text
Check 'mixed: runs only Test-*.ps1 scripts' (-not $r.Text.Contains('Helper.ps1')) $r.Text
$log = Join-Path $mixed 'logs\Test-Fail.log'
Check 'mixed: writes the suite output to its log' ((Test-Path -LiteralPath $log) -and ([IO.File]::ReadAllText($log).Contains('Fail tests: FAILED (1)'))) $r.Text
Check 'mixed: prints the run''s wall-clock time before the summary' ((@($r.Lines -match '^Time: \d+:\d\d$').Count -eq 1) -and ($r.Lines[-3] -match '^Time: \d+:\d\d$')) $r.Text

$r = Invoke-Runner $dotnet @('-SkipDotnetBuild')
$log = Join-Path $dotnet 'logs\Test-Dotnet.log'
Check 'dotnet: -SkipDotnetBuild passes and reaches only the suite that takes it' (($r.ExitCode -eq 0) -and ($r.Lines[-1] -eq 'All tests: PASSED') -and (Test-Path -LiteralPath $log) -and ([IO.File]::ReadAllText($log).Contains('skip: True'))) $r.Text

$r = Invoke-Runner $empty
Check 'empty: exits 1 and says no suites were found' (($r.ExitCode -eq 1) -and ($r.Lines -match '^No Test-\*\.ps1 scripts in').Count) $r.Text

# The runner runs the -SetupOnly lines of the workflow in the parent of -Path, after the suites.
$setups = Join-Path $Work 'setups'
New-Fixture (Join-Path $setups 'tests') @{ 'Test-Pass.ps1' = $passScript }
New-Fixture (Join-Path $setups 'tests/e2e') @{
    'Test-Setup.ps1' = @'
param([string]$Work, [switch]$SetupOnly, [string]$Scenario = 'a')
New-Item -ItemType Directory -Force $Work | Out-Null
"setup: $Scenario $SetupOnly $Work"
if ($Scenario -eq 'b') { 'FAIL  b broke'; exit 1 }
exit 0
'@ + "`n"
}
New-Fixture (Join-Path $setups '.github/workflows') @{
    'test-template.yml' = @'
jobs:
  test:
    steps:
      - name: Test the suite
        run: ./tests/Test-Pass.ps1
      - name: Set up the fixture
        run: ./tests/e2e/Test-Setup.ps1 -SetupOnly
      - name: Set up the fixture for a failing scenario
        run: ./tests/e2e/Test-Setup.ps1 -SetupOnly -Scenario b
      - name: Run the fixture
        run: ./tests/e2e/Test-Setup.ps1 -Scenario c
'@ + "`n"
}
$r = Invoke-Runner (Join-Path $setups 'tests')
$logs = Join-Path $setups 'tests/logs'
$printedSuite = [array]::IndexOf($r.Lines, ($r.Lines -match '^PASS  Test-Pass\.ps1  \d+:\d\d$')[0])
$printedFirst = [array]::IndexOf($r.Lines, ($r.Lines -match '^PASS  e2e/Test-Setup\.ps1 -SetupOnly  \d+:\d\d$')[0])
$printedSecond = [array]::IndexOf($r.Lines, ($r.Lines -match '^FAIL  e2e/Test-Setup\.ps1 -SetupOnly -Scenario b  \d+:\d\d$')[0])
Check 'setups: runs each -SetupOnly line of the workflow after the suites, in the workflow''s order' (($printedSuite -ge 0) -and ($printedSuite -lt $printedFirst) -and ($printedFirst -lt $printedSecond)) $r.Text
Check 'setups: a failed setup fails the run and shows its FAIL line' (($r.ExitCode -eq 1) -and ($r.Lines[-1] -eq 'All tests: FAILED (1)') -and ($r.Lines -contains '  FAIL  b broke')) $r.Text
Check 'setups: skips a workflow line without -SetupOnly' (-not $r.Text.Contains('Scenario c')) $r.Text
$logA = Join-Path $logs 'e2e-Test-Setup-SetupOnly.log'
$logB = Join-Path $logs 'e2e-Test-Setup-SetupOnly-Scenario-b.log'
$okLogs = (Test-Path -LiteralPath $logA) -and (Test-Path -LiteralPath $logB) -and
([IO.File]::ReadAllText($logA).Contains("setup: a True $(Join-Path $logs 'e2e-1')")) -and
([IO.File]::ReadAllText($logB).Contains("setup: b True $(Join-Path $logs 'e2e-2')"))
Check 'setups: each setup logs and works in a -Work folder of its own in the run''s folder' $okLogs $r.Text
Push-Location $setups; try { $rel = Invoke-Runner 'tests' } finally { Pop-Location }
# With -Name the runner runs only the suites it names, none of the workflow's setups, and a name no suite has stops it.
New-Fixture (Join-Path $setups 'tests') @{ 'Test-Other.ps1' = $passScript }
$named = Invoke-Runner (Join-Path $setups 'tests') @('-Name', 'Test-Other.ps1')
$unknownName = Invoke-Runner (Join-Path $setups 'tests') @('-Name', 'Test-None.ps1')
Check '-Name runs only the suites it names and no fixture setup, and a name no suite has stops the run' (
    $named.ExitCode -eq 0 -and @($named.Lines -match '^PASS  Test-Other\.ps1  \d+:\d\d$').Count -eq 1 -and -not $named.Text.Contains('Test-Pass.ps1') -and
    -not $named.Text.Contains('e2e/') -and $unknownName.ExitCode -eq 1 -and $unknownName.Text.Contains('No Test-*.ps1 script in') -and
    -not $unknownName.Text.Contains('PASS  ')) "$($named.Text) | $($unknownName.Text)"
# A list as one comma-joined argument, as pwsh -File passes a,b, runs each suite it names and no other.
New-Fixture (Join-Path $setups 'tests') @{ 'Test-Unnamed.ps1' = $passScript }
$joined = Invoke-Runner (Join-Path $setups 'tests') @('-Name', 'Test-Other.ps1,Test-Pass.ps1')
Check '-Name takes a comma-joined list and runs each suite it names and no other' (
    $joined.ExitCode -eq 0 -and @($joined.Lines -match '^PASS  Test-Other\.ps1  \d+:\d\d$').Count -eq 1 -and
    @($joined.Lines -match '^PASS  Test-Pass\.ps1  \d+:\d\d$').Count -eq 1 -and @($joined.Lines -match '^(PASS|FAIL)  ').Count -eq 2 -and
    -not $joined.Text.Contains('Test-Unnamed.ps1') -and -not $joined.Text.Contains('e2e/')) $joined.Text
Check 'setups: a relative -Path finds the workflow in its parent' (($rel.Lines -contains '  FAIL  b broke') -and ($rel.Lines[-1] -eq 'All tests: FAILED (1)')) $rel.Text

# Two runs at once without -Work, as from two worktrees: each must log to a folder of its own and delete it.
$runs = foreach ($n in 1, 2) {
    $run = Start-Process -FilePath $pwsh -ArgumentList '-NoProfile', '-NonInteractive', '-File', "`"$runner`"", '-Path', "`"$where`"" -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work "where-$n.out") -RedirectStandardError (Join-Path $Work "where-$n.err")
    # Reading the handle keeps ExitCode available after the process exits.
    $null = $run.Handle
    $run
}
foreach ($run in $runs) { $run.WaitForExit() }
$outputs = (1, 2 | ForEach-Object { Get-Content -Raw -LiteralPath (Join-Path $Work "where-$_.out") }) -join "`n"
$found = @(Get-ChildItem -LiteralPath $where -Filter 'where-*.txt' | ForEach-Object {
        $folder, $existed, $both = [IO.File]::ReadAllText($_.FullName) -split '\|'
        [pscustomobject]@{ Folder = $folder; Existed = $existed -eq 'True'; Both = $both -eq 'True' }
    })
$foundText = ($found | ForEach-Object { "$($_.Folder) existed: $($_.Existed) both running: $($_.Both)" }) -join "`n"
$folders = @($found.Folder | Sort-Object -Unique)
Check 'default: two runs at once pass' (@($runs | Where-Object ExitCode -NE 0).Count -eq 0) "exit codes $($runs.ExitCode -join ', ')`n$outputs"
Check 'default: the two runs overlap' (($found.Count -eq 2) -and @($found | Where-Object { -not $_.Both }).Count -eq 0) $foundText
Check 'default: two runs at once log to two different folders' (($found.Count -eq 2) -and ($folders.Count -eq 2)) $foundText
Check 'default: each run''s log folder exists while it runs' (($found.Count -eq 2) -and @($found | Where-Object { -not $_.Existed }).Count -eq 0) $foundText
Check 'default: a run that passes deletes its log folder' (($folders.Count -eq 2) -and @($folders | Where-Object { Test-Path -LiteralPath $_ }).Count -eq 0) $foundText

$r = Invoke-Runner $mixed -DefaultWork
$kept = @($r.Lines -match '^  log: ' | ForEach-Object { Split-Path -Parent $_.Substring(7) } | Sort-Object -Unique)
Check 'default: a run that fails keeps its log folder, in the temp folder' (($r.ExitCode -eq 1) -and ($kept.Count -eq 1) -and (Test-Path -LiteralPath $kept[0]) -and ((Split-Path -Leaf $kept[0]) -match '^project-template-all-tests-\d+$')) $r.Text
foreach ($folder in $kept) { if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force } }

$run = Start-Process -FilePath $pwsh -ArgumentList '-NoProfile', '-NonInteractive', '-File', "`"$runner`"", '-Path', "`"$empty`"" -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'empty-default.out') -RedirectStandardError (Join-Path $Work 'empty-default.err')
# Reading the handle keeps ExitCode available after the process exits.
$null = $run.Handle
$run.WaitForExit()
$emptyLogs = Join-Path ([IO.Path]::GetTempPath()) "project-template-all-tests-$($run.Id)"
$output = Get-Content -Raw -LiteralPath (Join-Path $Work 'empty-default.out')
Check 'default: a run that finds no suites exits 1 and deletes its log folder' (($run.ExitCode -eq 1) -and $output.Contains('No Test-*.ps1 scripts in') -and -not (Test-Path -LiteralPath $emptyLogs)) "$emptyLogs`n$output"

# tests/Remove-TestWork.ps1 deletes a passing run's own folder, and only says so when it can't.
$cleanup = Join-Path $PSScriptRoot 'Remove-TestWork.ps1'
$gone = Join-Path $Work 'cleanup-gone'
New-Fixture (Join-Path $gone 'sub') @{ 'file.txt' = 'x' }
$out = @(& $cleanup $gone)
Check 'cleanup: deletes the work folder and prints nothing' ((-not (Test-Path -LiteralPath $gone)) -and ($out.Count -eq 0)) ($out -join "`n")

# tests/Remove-OldTestWork.ps1 deletes only an old default work folder whose process has ended. No process has the ID
# 999999999: Linux's and Windows's stay far below it.
$sweepRoot = Join-Path $Work 'sweep'
$old = [DateTime]::UtcNow.AddDays(-2)
$sweepFolders = [ordered]@{
    'project-template-test-999999999'         = $old
    'project-template-all-tests-999999999'    = $old
    'project-template-evals-999999999'        = [DateTime]::UtcNow
    "project-template-test-$PID"              = $old
    'project-template-my-own-work-999999999'  = $old
    'project-template-test-kept'              = $old
}
foreach ($name in $sweepFolders.Keys) {
    New-Fixture (Join-Path $sweepRoot "$name/sub") @{ 'file.txt' = 'x' }
    (Get-Item -LiteralPath (Join-Path $sweepRoot $name)).LastWriteTimeUtc = $sweepFolders[$name]
}
$out = @(& (Join-Path $PSScriptRoot 'Remove-OldTestWork.ps1') -Path $sweepRoot)
$left = @(Get-ChildItem -LiteralPath $sweepRoot -Directory | ForEach-Object Name | Sort-Object)
$expected = @('project-template-evals-999999999', 'project-template-my-own-work-999999999', "project-template-test-$PID", 'project-template-test-kept' | Sort-Object)
Check 'cleanup: Remove-OldTestWork.ps1 deletes an old default work folder whose process has ended, and leaves a new one, a running one''s and any other name' ((($left -join ',') -ceq ($expected -join ',')) -and ($out.Count -eq 0)) "left: $($left -join ', ')`n$($out -join "`n")"
# Both scripts sweep the temporary folder as a run starts: each runs here with an empty suite and a temporary folder
# of its own.
$sweepEmpty = Join-Path $Work 'sweep-empty'
New-Fixture $sweepEmpty @{ 'Test-Empty.ps1' = "exit 0`n" }
$savedTemp = $env:TMPDIR, $env:TMP, $env:TEMP
$m = @(foreach ($run in @('Invoke-Unsigned.ps1', (Join-Path $sweepEmpty 'Test-Empty.ps1')), @('Invoke-AllTests.ps1', '-Path', $sweepEmpty)) {
        $temp = Join-Path $Work "sweep-$($run[0])"
        $stale = Join-Path $temp 'project-template-test-999999999'
        New-Fixture $stale @{ 'file.txt' = 'x' }
        (Get-Item -LiteralPath $stale).LastWriteTimeUtc = $old
        try {
            $env:TMPDIR = $env:TMP = $env:TEMP = $temp
            $null = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $PSScriptRoot $run[0]) @($run | Select-Object -Skip 1) 2>&1
            if ($LASTEXITCODE) { "$($run[0]): exited $LASTEXITCODE" }
        }
        finally { $env:TMPDIR, $env:TMP, $env:TEMP = $savedTemp }
        if (Test-Path -LiteralPath $stale) { "$($run[0]): left $stale" }
    })
Check 'cleanup: Invoke-Unsigned.ps1 and Invoke-AllTests.ps1 delete an old work folder as a run starts' (-not $m.Count) ($m -join ', ')

# A file held open (Windows) or a folder without write permission (elsewhere) keeps the folder from being deleted.
$heldRoot = Join-Path $Work 'cleanup-held'
$held = Join-Path $heldRoot 'project-template-test-999999999'
$heldDir = Join-Path $held 'locked'
New-Fixture $heldDir @{ 'held.txt' = 'x' }
(Get-Item -LiteralPath $held).LastWriteTimeUtc = $old
if (-not $IsWindows -and (id -u) -eq '0') { 'SKIP  cleanup: a folder it can''t delete (root can delete any file)' }
else {
    $handle = $null
    if ($IsWindows) { $handle = [IO.File]::Open((Join-Path $heldDir 'held.txt'), 'Open', 'Read', 'None') } else { chmod 555 $heldDir }
    $threw = ''
    try {
        $swept = @(& (Join-Path $PSScriptRoot 'Remove-OldTestWork.ps1') -Path $heldRoot 3>&1)
        $out = @(& $cleanup $held)
    }
    catch { $threw = "$_" }
    finally { if ($handle) { $handle.Dispose() } else { chmod 755 $heldDir } }
    Check 'cleanup: Remove-OldTestWork.ps1 warns of an old work folder it can''t delete, naming it, and goes on' ((-not $threw) -and ($swept.Count -eq 1) -and ("$($swept[0])" -ceq "Couldn't delete the old work folder: $held")) "$threw$($swept -join "`n")"
    Check 'cleanup: a folder it can''t delete prints its path and doesn''t fail the run' ((-not $threw) -and ($out -contains "Couldn't delete the work folder: $held") -and (Test-Path -LiteralPath $held)) "$threw$($out -join "`n")"
}

$r = Invoke-Runner $copierFixture
$cacheLine = [IO.File]::ReadAllText((Join-Path $copierFixture 'logs/Test-Cache.log')).Trim()
Check 'copier: suites see COPIER_CACHE_DIR in the run''s own folder' (($r.ExitCode -eq 0) -and ($cacheLine -eq "cache: $(Join-Path (Join-Path $copierFixture 'logs') 'copier-cache')")) "$cacheLine | $($r.Text)"
$r = Invoke-Measure @('-Name', 'Test-Quick.ps1', '-Repeat', '3')
Check 'measure: times a passing suite, prints the median of -Repeat runs and passes' (($r.ExitCode -eq 0) -and (@($r.Lines -match '^PASS  Test-Quick\.ps1  \d+\.\ds  runs: \d+\.\d \d+\.\d \d+\.\d$').Count -eq 1) -and ($r.Lines[-1] -eq 'Measure: PASSED')) $r.Text
$r = Invoke-Measure @('-Name', 'Test-Quick.ps1', '-MaxSeconds', '0.001')
Check 'measure: a suite slower than -MaxSeconds is SLOW and fails the run' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^SLOW  Test-Quick\.ps1  ').Count -eq 1) -and ($r.Lines[-1] -eq 'Measure: FAILED (1)')) $r.Text
$r = Invoke-Measure @('-Name', 'Test-Broken.ps1')
Check 'measure: a failing suite fails the run with its exit code' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^FAIL  Test-Broken\.ps1  \d+\.\ds  exit 1$').Count -eq 1)) $r.Text
$r = Invoke-Measure @('-Name', 'Test-Missing.ps1')
Check 'measure: a suite that is not there fails the run' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^FAIL  Test-Missing\.ps1  not found in ').Count -eq 1)) $r.Text
$r = Invoke-Measure @('-Name', 'Test-Dotnet.ps1', '-SkipDotnetBuild')
Check 'measure: -SkipDotnetBuild reaches a suite that takes it' ($r.ExitCode -eq 0) $r.Text

$r = Invoke-MeasureParts @('-Groups', 'a;b,c', '-ExpectedPass', '6')
Check 'parts: runs each group, counts its PASS lines and passes when the total is the expected one' (($r.ExitCode -eq 0) -and (@($r.Lines -match '^PASS  a  \d+\.\ds  2 PASS$').Count -eq 1) -and (@($r.Lines -match '^PASS  b,c  \d+\.\ds  4 PASS$').Count -eq 1) -and (@($r.Lines -match '^Total: 6 PASS, wall \d+\.\ds$').Count -eq 1) -and ($r.Lines[-1] -eq 'Measure: PASSED')) $r.Text
$r = Invoke-MeasureParts @('-Groups', 'a;bad')
Check 'parts: a group that fails fails the run with its exit code' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^FAIL  bad  \d+\.\ds  exit 1  2 PASS$').Count -eq 1)) $r.Text
$r = Invoke-MeasureParts @('-Groups', 'a', '-ExpectedPass', '3')
Check 'parts: a total other than -ExpectedPass fails the run' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^FAIL  the groups print 2 PASS lines, not 3$').Count -eq 1)) $r.Text
$r = Invoke-MeasureParts @('-Groups', 'a', '-MaxSeconds', '0.001')
Check 'parts: a group slower than -MaxSeconds is SLOW and fails the run' (($r.ExitCode -eq 1) -and (@($r.Lines -match '^SLOW  a  ').Count -eq 1)) $r.Text
$r = @(& $pwsh -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Measure-SuiteParts.ps1') -Path $partsFixture -Suite Test-Missing.ps1 -Groups a 2>&1 | ForEach-Object { "$_" })
Check 'parts: a suite that is not there fails the run' (($LASTEXITCODE -eq 1) -and (@($r -match '^FAIL  Test-Missing\.ps1  not found in ').Count -eq 1)) ($r -join "`n")
$r = @(& $pwsh -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Test-RepositoryBaseline.ps1') -Part gatee 2>&1 | ForEach-Object { "$_" })
Check 'parts: the baseline suite stops with exit code 2 for a -Part name that is no part, running no check' (($LASTEXITCODE -eq 2) -and (@($r -match '^Unknown -Part gatee: the parts are ').Count -eq 1) -and -not @($r -match '^PASS  ').Count) ($r -join "`n")

# A suite that stops with an error keeps its folder and says where, through the trap line every suite has.
$crash = Join-Path $Work 'crash'
$crashWork = Join-Path $crash 'work'
New-Fixture $crash @{ 'Test-Crash.ps1' = "param([string]`$Work)`n`$ErrorActionPreference = 'Stop'`n$trapLine`nNew-Item -ItemType Directory -Force `$Work | Out-Null`nthrow 'boom'`n" }
$lines = @(& $pwsh -NoProfile -NonInteractive -File (Join-Path $crash 'Test-Crash.ps1') -Work $crashWork 2>&1 | ForEach-Object { "$_" })
$code = $LASTEXITCODE
Check 'crash: a suite that stops with an error keeps its folder and prints its path' (($code -ne 0) -and ($lines -contains "Kept the work folder: $crashWork") -and (Test-Path -LiteralPath $crashWork)) ($lines -join "`n")

# Every suite with -Work works in a folder of its own
# by default, keeps it and says where when a check fails or the suite stops with an error (the trap line), and deletes
# it through Remove-TestWork.ps1 when all pass.
$suites = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'Test-*.ps1' | ForEach-Object {
        $ast = [Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$null)
        $param = $ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'Work' }
        if ($param) { [pscustomobject]@{ Name = $_.Name; Default = "$($param.DefaultValue)"; Text = [IO.File]::ReadAllText($_.FullName) } }
    })
Check 'suites: finds the suites that take -Work' ($suites.Name -contains 'Test-Template.ps1') ($suites.Name -join ', ')
foreach ($suite in $suites) {
    $missing = @(
        if ($suite.Default -notmatch '-\$PID"\)$') { "a default named for its process ID ($($suite.Default))" }
        if (-not $suite.Text.Contains('$ownWork = -not $PSBoundParameters.ContainsKey(''Work'')')) { '$ownWork' }
        if ($suite.Text -notmatch '(?m)^if \(\$failures\.Count\) \{ "Kept the work folder: \$Work"; ') { 'Kept the work folder' }
        if (-not $suite.Text.Contains('if ($ownWork) { & (Join-Path $PSScriptRoot ''Remove-TestWork.ps1'') $Work }')) { 'Remove-TestWork.ps1' }
        if (-not $suite.Text.Contains($trapLine)) { 'trap' }
    )
    Check "suites: $($suite.Name) keeps its own folder on a failure or an error and deletes it on a pass" ($missing.Count -eq 0) "missing: $($missing -join ', ')"
}
# Every suite that builds a template snapshot keeps Copier's mirrors out of the user's cache when it runs on its own:
# Copier keeps a mirror of each template URL that isn't a local path, and a snapshot's URL is new on every run.
# Test-Template.ps1 sets the cache on each render's process instead.
$snapshotCall = "Join-Path `$PSScriptRoot 'New-TemplateSnapshot.ps1'"
$cacheSet = "if (-not `$copierCache) { `$env:COPIER_CACHE_DIR = Join-Path `$Work 'copier-cache' }"
$cacheRestore = "`$env:COPIER_CACHE_DIR = `$copierCache"
$renderCache = "`$start.Environment['COPIER_CACHE_DIR']"
$snapshotSuites = @($suites | Where-Object { $_.Text.Contains($snapshotCall) })
Check 'suites: finds the suites that build a template snapshot' ($snapshotSuites.Name -contains 'Test-ProjectUpdate.ps1') ($snapshotSuites.Name -join ', ')
foreach ($suite in $snapshotSuites) {
    Check "suites: $($suite.Name) keeps Copier's mirrors in its work folder, not the user's cache" (($suite.Text.Contains($cacheSet) -and $suite.Text.Contains($cacheRestore)) -or $suite.Text.Contains($renderCache))
}

# Every script that commits or tags in a fixture runs through Invoke-Unsigned.ps1, so a user whose Git config signs both
# can run it. This suite only names such scripts, and the helpers run inside the suites that call them.
$unsignedLine = "if (-not `$env:TEST_GIT_UNSIGNED) { & (Join-Path `$PSScriptRoot '{0}Invoke-Unsigned.ps1') `$PSCommandPath `$PSBoundParameters; exit `$LASTEXITCODE }"
$committing = 'Invoke-Git|\bgit [^''"\r\n]*\bcommit |(?:New-TemplateSnapshot|AdoptionFixtures|Fixture|New-Project)\.ps1'''
$signers = @(foreach ($folder in @{ Path = '.'; Up = '' }, @{ Path = 'e2e'; Up = '../' }, @{ Path = 'evals'; Up = '../' }) {
        foreach ($file in Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot $folder.Path) -File -Filter '*.ps1') {
            if ($file.Name -in 'Test-InvokeAllTests.ps1', 'New-TemplateSnapshot.ps1', 'AdoptionFixtures.ps1', 'Fixture.ps1', 'Evals.ps1') { continue }
            $text = [IO.File]::ReadAllText($file.FullName)
            if ($text -match $committing) { [pscustomobject]@{ Name = $file.Name; Text = $text; Line = $unsignedLine.Replace('{0}', $folder.Up) } }
        }
    })
Check 'signing: finds the scripts that commit or tag in a fixture' (-not @('Test-PlanState.ps1', 'Test-RunIssues.ps1', 'Invoke-Evals.ps1' | Where-Object { $signers.Name -notcontains $_ }).Count) ($signers.Name -join ', ')
$m = @($signers | Where-Object { -not $_.Text.Contains($_.Line) } | ForEach-Object Name)
Check 'signing: every script that commits or tags in a fixture runs through Invoke-Unsigned.ps1' (-not $m.Count) ($m -join ', ')

# The fixture suite commits and tags under a config whose signing always fails, with a GIT_CONFIG_COUNT of its own.
$signing = Join-Path $Work 'signing'
New-Fixture $signing @{
    'Test-Signing.ps1' = "param([string]`$Name, [switch]`$Throw, [switch]`$Keep)`n`$ErrorActionPreference = 'Stop'`n$($unsignedLine.Replace('{0}', ''))`n" + @'
$env:GIT_CONFIG_COUNT = '1'; $env:GIT_CONFIG_KEY_0 = 'core.autocrlf'; $env:GIT_CONFIG_VALUE_0 = 'false'
if ($Throw) { throw 'boom' }
if ($Keep) { function global:Remove-Item { } }
$repo = Join-Path $PSScriptRoot $Name
& git init -q $repo
& git -C $repo commit -q --allow-empty -m Start 2>&1 | Out-Null
"commit: $LASTEXITCODE"
& git -C $repo tag v0.1.0 2>&1 | Out-Null
"tag: $LASTEXITCODE"
& git -C $repo tag -a v0.2.0 -m v0.2.0 2>&1 | Out-Null
"annotated: $LASTEXITCODE"
"user: $(& git -C $repo config user.name)"
exit 3
'@
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') -Destination $signing
$signConfig = Join-Path $signing 'signing.gitconfig'
[IO.File]::WriteAllText($signConfig, "[user]`n`tname = Signer`n`temail = signer@example.invalid`n[commit]`n`tgpgSign = true`n[tag]`n`tgpgSign = true`n[gpg]`n`tprogram = no-such-gpg`n")
# Runs the fixture suite with & in one session, as a user does at a prompt, then prints what the session has left.
function Invoke-Signing([string]$Arguments, [string]$Unsigned) {
    $names = 'GIT_CONFIG_GLOBAL', 'TEST_GIT_UNSIGNED', 'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0'
    $saved = @{}
    foreach ($n in $names) { $saved[$n] = [Environment]::GetEnvironmentVariable($n); [Environment]::SetEnvironmentVariable($n, $null) }
    try {
        $env:GIT_CONFIG_GLOBAL = $signConfig
        $env:TEST_GIT_UNSIGNED = $Unsigned
        $script = (Join-Path $signing 'Test-Signing.ps1').Replace("'", "''")
        @(& $pwsh -NoProfile -NonInteractive -Command "try { & '$script' $Arguments } catch { `"threw: `$_`" }; `"exit: `$LASTEXITCODE`"; `"left: `$env:GIT_CONFIG_GLOBAL|`$env:TEST_GIT_UNSIGNED`"" 2>&1 | ForEach-Object { "$_" })
    }
    finally { foreach ($n in $names) { [Environment]::SetEnvironmentVariable($n, $saved[$n]) } }
}
$signed = @(Invoke-Signing '-Name signed' '1')
Check 'signing: without Invoke-Unsigned.ps1 the fixture''s commit and tag fail under a config that signs' ($signed.Count -eq 6 -and $signed[0] -cne 'commit: 0' -and $signed[1] -cne 'tag: 0') ($signed -join '; ')
$unsigned = @(Invoke-Signing '-Name unsigned' '')
Check 'signing: Invoke-Unsigned.ps1 runs a suite with its parameters, the user''s config and no signing, keeps its exit code and leaves the session''s config as it was' (($unsigned -join '; ') -ceq "commit: 0; tag: 0; annotated: 0; user: Signer; exit: 3; left: $signConfig|") ($unsigned -join '; ')
$thrown = @(Invoke-Signing '-Name thrown -Throw' '')
Check 'signing: a suite that stops with an error still stops, and leaves the session''s config as it was' (($thrown -contains 'threw: boom') -and ($thrown -ccontains "left: $signConfig|")) ($thrown -join '; ')

# With a Remove-Item that deletes nothing, as when another process holds the file, the file stays and is named.
$kept = @(Invoke-Signing '-Name kept -Keep' '')
$keptConfig = [regex]::Match(($kept -join "`n"), "Couldn't delete the temporary Git config '([^']+)'").Groups[1].Value
Check 'signing: a temporary Git config that can''t be deleted is named in a warning, and the exit code stays' ($keptConfig -and (Test-Path -LiteralPath $keptConfig) -and ($kept -ccontains 'exit: 3')) ($kept -join '; ')
if ($keptConfig) { Remove-Item -LiteralPath $keptConfig -Force -ErrorAction SilentlyContinue }

# tests/node/ci-timing.mjs times a CI run's jobs, which a change to the workflow's matrix is held to.
if (Get-Command node -ErrorAction SilentlyContinue) {
    $timing = & node --test (Join-Path (Split-Path -Parent $PSScriptRoot) 'tests/node/ci-timing.test.mjs') 2>&1 | Out-String
    Check 'timing: tests/node/ci-timing.mjs passes its node --test cases' ($LASTEXITCODE -eq 0) $timing
}
else { Check 'timing: Node.js is on PATH, to run the cases of tests/node/ci-timing.mjs' $false 'Node.js not found: install the Node.js release that .node-version names.' }

''
if ($failures.Count) { "Kept the work folder: $Work"; "Runner tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Runner tests: PASSED'
exit 0
