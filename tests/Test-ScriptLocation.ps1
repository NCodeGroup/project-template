<#
.SYNOPSIS
    Test the check every project gets that a PowerShell script gives its caller's location back,
    template/.template/Test-ScriptLocation.ps1.

.DESCRIPTION
    Runs the script with pwsh -NoProfile -File and -Root set to a fixture Git repository, and checks its exit code and
    output. Prints PASS or FAIL per check and exits 1 on any failure.
      cases        One small script per case: the run names each command that no finally block undoes and no comment
                   exempts, by its line, and none of the others.
      files        The run reads the .ps1 and .psm1 files Git tracks or would add, also one whose name isn't ASCII or
                   whose extension is in capitals, and leaves out a file that is ignored, deleted, under node_modules/
                   or vendor/, or listed in .template/template-owned.txt, whose scripts it reads without that list.
      result       It exits 0 and counts the scripts when none fails, and exits 2 with the reason for a folder that
                   doesn't exist or is no Git repository.
      own          Every script of this repository passes, those the template ships and its tests included.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-script-location-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-ScriptLocation.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-script-location-test-$PID"))
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template/.template/Test-ScriptLocation.ps1'
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
# A Git repository that holds the given files, none of them committed.
function New-Fixture([string]$Name, [Collections.IDictionary]$Files) {
    $path = Join-Path $Work $Name
    New-Item -ItemType Directory -Force $path | Out-Null
    git -c core.autocrlf=false init -q $path
    if ($LASTEXITCODE) { throw "git init exited with code $LASTEXITCODE." }
    foreach ($file in $Files.Keys) {
        $full = Join-Path $path $file
        New-Item -ItemType Directory -Force (Split-Path -Parent $full) | Out-Null
        [IO.File]::WriteAllText($full, $Files[$file])
    }
    $path
}
# Runs the check and gives its exit code, its output and each "<path>:<line>" it names.
function Invoke-Location([string]$Root) {
    $out = @(& pwsh -NoProfile -NonInteractive -File $script -Root $Root 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $sites = @($out | Where-Object { $_ -cmatch '^(\S+:[0-9]+): no finally block ' } | ForEach-Object { ($_ -split ': ')[0] })
    [pscustomobject]@{ ExitCode = $code; Output = $out -join "`n"; Sites = $sites }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

# Lines holds the lines the check names, comma-separated, and is blank for a script it passes.
$cases = @(
    @{ Name = 'a bare Set-Location'; Text = "Set-Location a`n./b"; Lines = '1' }
    @{ Name = 'an alias'; Text = 'cd a'; Lines = '1' }
    @{ Name = 'a function that goes up a folder'; Text = 'cd..'; Lines = '1' }
    @{ Name = 'a name with its module'; Text = 'Microsoft.PowerShell.Management\Set-Location a'; Lines = '1' }
    @{ Name = 'a Pop-Location outside a finally block'; Text = "Push-Location a`n./b`nPop-Location"; Lines = '1' }
    @{ Name = 'a try with no finally block'; Text = "Push-Location a`ntry { ./b } catch { Pop-Location }"; Lines = '1' }
    @{ Name = 'a statement between the push and the try'; Text = "Push-Location a`n./b`ntry { ./c } finally { Pop-Location }"; Lines = '1' }
    @{ Name = 'a Set-Location that only a Pop-Location follows'; Text = "Set-Location a`ntry { ./b } finally { Pop-Location }"; Lines = '1' }
    @{ Name = 'a push in a finally block'; Text = 'try { ./b } finally { Push-Location a }'; Lines = '1' }
    @{ Name = 'two pushes and one pop'; Text = "Push-Location a`ntry {`n    Push-Location b`n    ./c`n} finally { Pop-Location }"; Lines = '3' }
    @{ Name = 'a push in a loop and one pop after it'; Text = "try {`n    foreach (`$x in 1, 2) {`n        Push-Location `$x`n    }`n} finally { Pop-Location }"; Lines = '3' }
    @{ Name = 'a push in ForEach-Object and one pop after it'; Text = 'try { 1, 2 | ForEach-Object { Push-Location $_ } } finally { Pop-Location }'; Lines = '1' }
    @{ Name = 'a push on a condition beside one that always runs, and one pop'; Text = "try {`n    Push-Location a`n    if (`$x) { Push-Location b }`n} finally { Pop-Location }"; Lines = '3' }
    @{ Name = 'a push in the ForEach method and one pop after it'; Text = 'try { @(1, 2).ForEach({ Push-Location $_ }) } finally { Pop-Location }'; Lines = '1' }
    @{ Name = 'two pushes with their output assigned and one pop'; Text = "try {`n    `$x = Push-Location a -PassThru`n    `$y = Push-Location b -PassThru`n} finally { Pop-Location }"; Lines = '3' }
    @{ Name = 'an exemption without a reason'; Text = "# Moves the caller:`nSet-Location a"; Lines = '2' }
    @{ Name = 'an exemption a blank line parts from the command'; Text = "# Moves the caller: why`n`nSet-Location a"; Lines = '3' }
    @{ Name = 'an exemption at the end of a line of code'; Text = "./b # Moves the caller: why`nSet-Location a"; Lines = '2' }
    @{ Name = 'a script that does not parse'; Text = "using module NoSuchModule`nif (`$x) { cd a"; Lines = '2' }
    @{ Name = 'two commands'; Text = "cd a`r`n./b`r`ncd c`r`n"; Lines = '1,3' }
    @{ Name = 'a push directly before its try'; Text = "Push-Location a`ntry { ./b } finally { Pop-Location }"; Lines = '' }
    @{ Name = 'a push inside its try'; Text = 'try { Push-Location a; ./b } finally { Pop-Location }'; Lines = '' }
    @{ Name = 'aliases in a function'; Text = 'function F { pushd a; try { ./b } finally { popd } }'; Lines = '' }
    @{ Name = 'a push before a try whose output is assigned'; Text = "Push-Location a`n`$r = try { ./b } finally { Pop-Location }"; Lines = '' }
    @{ Name = 'a push whose output is assigned, directly before its try'; Text = "`$at = Push-Location a -PassThru`ntry { ./b } finally { Pop-Location }"; Lines = '' }
    @{ Name = 'a push with a try of its own in a loop'; Text = "foreach (`$x in 1, 2) {`n    Push-Location `$x`n    try { ./b } finally { Pop-Location }`n}"; Lines = '' }
    @{ Name = 'a push in each branch'; Text = 'try { if ($x) { Push-Location a } else { Push-Location b } } finally { Pop-Location }'; Lines = '' }
    @{ Name = 'two pushes and two pops'; Text = 'try { Push-Location a; Push-Location b } finally { Pop-Location; Pop-Location }'; Lines = '' }
    @{ Name = 'a push on a condition with a pop of its own'; Text = "try {`n    Push-Location a`n    if (`$x) { Push-Location b }`n} finally { if (`$x) { Pop-Location }; Pop-Location }"; Lines = '' }
    @{ Name = 'a push and its try inside another'; Text = "try {`n    Push-Location a`n    Push-Location b`n    try { ./c } finally { Pop-Location }`n} finally { Pop-Location }"; Lines = '' }
    @{ Name = 'a location read first and set again'; Text = "`$old = Get-Location`ntry { if (`$x) { Set-Location a } } finally { Set-Location `$old }"; Lines = '' }
    @{ Name = 'a location set directly before its try'; Text = "`$old = Get-Location`nSet-Location a`ntry { ./b } finally { Set-Location `$old }"; Lines = '' }
    @{ Name = 'a Set-Location after a push that is undone'; Text = "Push-Location a`ntry { Set-Location b } catch { Set-Location c } finally { Pop-Location }"; Lines = '' }
    @{ Name = 'an exemption with its reason'; Text = "# Moves the caller: it opens the plan's folder,`n# where the next command runs.`nSet-Location a"; Lines = '' }
    @{ Name = 'the names in a string and a comment'; Text = "'cd a'`n# cd b"; Lines = '' }
)
$caseFiles = [ordered]@{}
for ($i = 0; $i -lt $cases.Count; $i++) { $caseFiles["case$($i + 1).ps1"] = $cases[$i].Text }
$run = Invoke-Location (New-Fixture 'cases' $caseFiles)
for ($i = 0; $i -lt $cases.Count; $i++) {
    $got = @($run.Sites | Where-Object { $_.StartsWith("case$($i + 1).ps1:") } | ForEach-Object { ($_ -split ':')[1] }) -join ','
    $verb = if ($cases[$i].Lines) { 'names' } else { 'passes' }
    Check "cases: the check $verb $($cases[$i].Name)" ($got -ceq $cases[$i].Lines) "got lines [$got], want [$($cases[$i].Lines)]"
}
Check 'cases: the run fails, says how to fix it and counts the commands' ($run.ExitCode -eq 1 -and $run.Output.Contains('# Moves the caller: <why>') -and $run.Output.EndsWith("Script locations: FAILED ($($run.Sites.Count) commands)")) $run.Output

$named = "$([char]0x00FC)ber.ps1"
$files = @{
    'tracked.ps1'            = 'cd a'
    'gone.ps1'               = 'cd a'
    'untracked.psm1'         = 'cd a'
    'CAPITALS.PS1'           = 'cd a'
    $named                   = 'cd a'
    'ignored.ps1'            = 'cd a'
    'node_modules/pkg/a.ps1' = 'cd a'
    'lib/vendor/b.ps1'       = 'cd a'
    'notes.md'               = 'cd a'
    '.template/Owned.ps1'    = 'cd a'
    '.gitignore'             = "ignored.ps1`n"
}
$project = New-Fixture 'files' $files
git -C $project -c core.autocrlf=false add tracked.ps1 gone.ps1
if ($LASTEXITCODE) { throw "git add exited with code $LASTEXITCODE." }
Remove-Item -LiteralPath (Join-Path $project 'gone.ps1')
$own = @('tracked.ps1:1', 'untracked.psm1:1', 'CAPITALS.PS1:1', "${named}:1" | Sort-Object)
$run = Invoke-Location $project
Check 'files: the check reads each script Git tracks or would add, the template''s too without a list of them, and no ignored, deleted or vendored one' ((@($run.Sites | Sort-Object) -join '|') -ceq (@($own + '.template/Owned.ps1:1' | Sort-Object) -join '|')) $run.Output
[IO.File]::WriteAllText((Join-Path $project '.template/template-owned.txt'), "AGENTS.md`n.template/Owned.ps1`n")
$run = Invoke-Location $project
Check 'files: the check leaves out a script .template/template-owned.txt lists' ((@($run.Sites | Sort-Object) -join '|') -ceq ($own -join '|')) $run.Output

$run = Invoke-Location (New-Fixture 'clean' @{ 'a.ps1' = './b'; 'b.ps1' = "Push-Location a`ntry { ./c } finally { Pop-Location }" })
Check 'result: a run that finds nothing exits 0 and counts the scripts it read' ($run.ExitCode -eq 0 -and $run.Output -ceq 'Script locations: PASSED (2 scripts)') $run.Output
$run = Invoke-Location (Join-Path $Work 'missing')
Check 'result: a folder that does not exist exits 2 with the reason' ($run.ExitCode -eq 2 -and $run.Output.StartsWith('No such folder: ')) $run.Output
$plain = Join-Path $Work 'plain'
New-Item -ItemType Directory -Force $plain | Out-Null
$run = Invoke-Location $plain
Check 'result: a folder that is no Git repository exits 2 with the reason' ($run.ExitCode -eq 2 -and $run.Output.Contains('git ls-files failed with exit code ')) $run.Output

# own: the scripts of this repository, those the template ships and its tests included.
$run = Invoke-Location $repoRoot
Check 'own: every script of this repository gives its caller''s location back, or says why not' ($run.ExitCode -eq 0 -and $run.Output -cmatch '^Script locations: PASSED \([1-9][0-9]+ scripts\)\z') $run.Output

''
if ($failures.Count) { "Kept the work folder: $Work"; "Script location tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Script location tests: PASSED'
exit 0
