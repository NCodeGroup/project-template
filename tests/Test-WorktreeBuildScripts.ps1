<#
.SYNOPSIS
    Test that template/build/dod.ps1 and template/build/Update-PublicApi.ps1 work from a plan's worktree, offline.

.DESCRIPTION
    Copies both scripts into fixture repositories and runs each in this process with stand-ins for dotnet, pwsh and
    node, so that nothing builds. Run from a plan's worktree, under .claude/worktrees/, dod.ps1 finds the test project
    and runs the Coverage stage, and Update-PublicApi.ps1 records the packable project's API. dod.ps1 runs the Markdown
    stage, fails there on a broken link or when .template/Use-Node.ps1 throws, takes Node.js from that script when it
    isn't on PATH, and skips it without Node.js or outside a Git working tree. It runs the Script locations stage before
    it, fails there when a script moves its caller, and skips it outside a Git working tree. With -Serial it tests each
    project of the solution in turn. While it collects coverage on Linux or macOS, it gives the tests a temp folder of
    the run's own and deletes the coverage collector's files there, and no other run's.
    Run in a repository whose own .claude, bin, obj and artifacts folders hold projects, dod.ps1 skips the test
    projects in all four and Update-PublicApi.ps1 the projects in .claude, bin and obj. In a Git repository that
    ignores a folder holding a project, Update-PublicApi.ps1 skips that project, and takes it when -Project names it.
    When Git can't read that repository, Update-PublicApi.ps1 warns with Git's error and takes every project, and
    outside a Git work tree it takes every project without a warning.
    With two packable projects, one referencing the other, Update-PublicApi.ps1 lists each RS0017 symbol under the
    project that reported it.
    When dotnet format rewrites PublicAPI.Unshipped.txt without lines it held, Update-PublicApi.ps1 keeps them.
    Prints PASS or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-worktree-build-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-WorktreeBuildScripts.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-worktree-build-test-$PID")
)
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Text([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}
function New-Fixture([string]$Root, [string[]]$Projects) {
    foreach ($name in 'dod.ps1', 'Update-PublicApi.ps1') {
        New-Item -ItemType Directory -Force (Join-Path $Root 'build') | Out-Null
        Copy-Item -LiteralPath (Join-Path $repoRoot "template/build/$name") -Destination (Join-Path $Root "build/$name")
    }
    Write-Text (Join-Path $Root '.copier-answers.yml') "coverage_gate: true`n"
    Write-Text (Join-Path $Root 'Demo.slnx') "<Solution />`n"
    foreach ($relative in $Projects) { Write-Text (Join-Path $Root $relative) "<Project />`n" }
}
function Invoke-Stubbed {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidOverwritingBuiltInCmdlets', '', Justification = 'Stand-ins for the build tools, seen only by the script this function runs.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Build', Justification = 'dotnet, a nested stand-in, runs it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Format', Justification = 'dotnet, a nested stand-in, runs it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'NodeExit', Justification = 'node, a nested stand-in, reads it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'LocationExit', Justification = 'pwsh, a nested stand-in, reads it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Test', Justification = 'dotnet, a nested stand-in, runs it.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Solution', Justification = 'dotnet, a nested stand-in, runs it.')]
    param([string]$Script, [scriptblock]$Build, [int]$NodeExit = 0, [int]$LocationExit = 0, [switch]$NoNode, [hashtable]$ScriptArgs = @{}, [scriptblock]$Format, [scriptblock]$Test, [scriptblock]$Solution)
    $calls = [Collections.Generic.List[string]]::new()
    function dotnet {
        $calls.Add("dotnet $args")
        $code = 0
        if ($args[0] -eq 'msbuild') { 'true' }
        elseif ($args[0] -eq 'sln' -and $Solution) { $lines = @(& $Solution); $lines; if ($lines -match '^error') { $code = 1 } }
        elseif ($args[0] -eq 'test' -and $Test) { $lines = @(& $Test $args[1]); $lines; if ($lines -match '^Failed!') { $code = 1 } }
        elseif ($args[0] -eq 'test') { 'Total: 1' }
        elseif ($args[0] -eq 'build' -and $Build) { $lines = @(& $Build $args[1]); $lines; if (@($lines -match ': error ').Count) { $code = 1 } }
        elseif ($args[0] -eq 'format' -and $Format) { & $Format $args[2] }
        $global:LASTEXITCODE = $code
    }
    function pwsh { $calls.Add("pwsh $args"); $global:LASTEXITCODE = if ("$args".EndsWith('Test-ScriptLocation.ps1')) { $LocationExit } else { 0 } }
    if (-not $NoNode) { function node { $calls.Add("node $args"); $global:LASTEXITCODE = $NodeExit } }
    $path = $env:PATH
    if ($NoNode) { $env:PATH = '' }
    try { $output = & $Script @ScriptArgs 2>&1 3>&1 | Out-String; $code = $LASTEXITCODE } finally { $env:PATH = $path }
    [pscustomobject]@{ Output = $output; Calls = @($calls); ExitCode = $code }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

$worktree = Join-Path $Work 'repo/.claude/worktrees/wt'
New-Fixture $worktree @('src/Demo/Demo.csproj', 'tests/Demo.Tests/Demo.Tests.csproj')
New-Item -ItemType Directory -Force (Join-Path $worktree '.git') | Out-Null
$plain = Join-Path $Work 'plain'
New-Fixture $plain @(
    'src/Demo/Demo.csproj',
    '.claude/worktrees/other/src/Other/Other.csproj',
    '.claude/worktrees/other/tests/Other.Tests/Other.Tests.csproj',
    'src/Demo/bin/Debug/Copy.csproj',
    'src/Demo/obj/Gen.csproj',
    'artifacts/Old.Tests/Old.Tests.csproj'
)

$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1')
Check 'dod.ps1 from a worktree: finds the test project and runs the Coverage stage' `
($run.Output.Contains('== Coverage') -and ($run.Calls -join "`n").Contains('--collect Code Coverage;Format=cobertura')) $run.Output

$run = Invoke-Stubbed (Join-Path $plain 'build/dod.ps1')
Check "dod.ps1 outside a worktree: skips test projects under the repository's own .claude, bin, obj and artifacts folders" `
($run.Output.Contains('Definition of Done: PASSED') -and -not $run.Output.Contains('== Coverage') -and -not ($run.Calls -join "`n").Contains('--collect')) $run.Output
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1')
Check 'dod.ps1 checks the Markdown links with .template/check-markdown.mjs before the build' ($run.Calls -contains 'node .template/check-markdown.mjs' -and $run.Output.IndexOf('== Markdown') -ge 0 -and $run.Output.IndexOf('== Markdown') -lt $run.Output.IndexOf('== Build')) $run.Output
Check 'dod.ps1 checks that the scripts give their caller''s location back before the build, as CI does' ($run.Calls -contains 'pwsh -NoProfile -File .template/Test-ScriptLocation.ps1' -and $run.Output.IndexOf('== Script locations') -ge 0 -and $run.Output.IndexOf('== Script locations') -lt $run.Output.IndexOf('== Build')) $run.Output
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -LocationExit 1
Check 'dod.ps1 fails at the Script locations stage when a script moves its caller' ($run.ExitCode -eq 1 -and $run.Output.Contains('Definition of Done: FAILED at Script locations') -and -not $run.Output.Contains('== Build')) $run.Output
$run = Invoke-Stubbed (Join-Path $plain 'build/dod.ps1')
Check 'dod.ps1 skips the Script locations stage, saying so, outside a Git working tree' ($run.Output.Contains('it has no scripts Git lists') -and -not ($run.Calls -match 'Test-ScriptLocation') -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
$library = Join-Path $Work 'library'
New-Fixture $library @('src/Demo/Demo.csproj')
Write-Text (Join-Path $library '.copier-answers.yml') "coverage_gate: true`nnuget_package: true`n"
$run = Invoke-Stubbed (Join-Path $library 'build/dod.ps1')
Check 'dod.ps1 checks a library''s README layout with .template/Test-Readme.ps1 before the build, as CI does' ($run.Calls -contains 'pwsh -NoProfile -File .template/Test-Readme.ps1' -and $run.Output.IndexOf('== README') -ge 0 -and $run.Output.IndexOf('== README') -lt $run.Output.IndexOf('== Build')) $run.Output
$run = Invoke-Stubbed (Join-Path $plain 'build/dod.ps1')
Check 'dod.ps1 runs no README stage for a project that is no library' (-not $run.Output.Contains('== README')) $run.Output
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -NodeExit 1
Check 'dod.ps1 fails at the Markdown stage when check-markdown.mjs finds a broken link' ($run.Output.Contains('Definition of Done: FAILED at Markdown') -and -not $run.Output.Contains('== Build')) $run.Output
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -NoNode
Check 'dod.ps1 skips the Markdown stage, saying so, without Node.js on PATH' ($run.Output.Contains('Node.js is not on PATH') -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
$run = Invoke-Stubbed (Join-Path $plain 'build/dod.ps1')
Check 'dod.ps1 skips the Markdown stage, saying so, outside a Git working tree' ($run.Output.Contains('not a Git working tree') -and -not @($run.Calls -match '^node ').Count -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ SkipCoverage = $true }
Check 'dod.ps1 -SkipCoverage runs the tests without collecting coverage and skips the Coverage stage' ($run.Output.Contains('== Test') -and -not $run.Output.Contains('== Coverage') -and -not ($run.Calls -join "`n").Contains('--collect') -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
if (-not $IsWindows) {
    # The coverage collector leaves CodeCoverage.* files in the temp folder, which another run's can lie in too, and a
    # .NET process that lives on or was killed leaves its diagnostics files there.
    $temp = Join-Path $Work 'temp'
    Write-Text (Join-Path $temp 'CodeCoverage.other-run') '1'
    $callerTemp = $env:TMPDIR
    $env:TMPDIR = $temp
    try {
        $collect = {
            $folder = [IO.Path]::GetTempPath()
            foreach ($file in 'CodeCoverage.this-run', 'dotnet-diagnostic-1-2-socket', 'clr-debug-pipe-1-2-in') { [IO.File]::WriteAllText((Join-Path $folder $file), '1') }
            New-Item -ItemType Directory -Path (Join-Path $folder 'CodeCoverage.this-run-folder/inner'), (Join-Path $folder 'empty') | Out-Null
        }
        $passing = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -Test { & $collect; 'Total: 1' }
        $left = @(Get-ChildItem -LiteralPath $temp -Force | ForEach-Object Name)
        Check 'dod.ps1 deletes the files the coverage collector and a killed .NET process leave in the temp folder, and no other run''s' ($passing.ExitCode -eq 0 -and $passing.Output.Contains('Definition of Done: PASSED') -and ($left -join ',') -ceq 'CodeCoverage.other-run' -and $env:TMPDIR -ceq $temp) "left: $($left -join ', '); $($passing.Output)"
        Get-ChildItem -LiteralPath $temp -Force | Where-Object Name -CNE 'CodeCoverage.other-run' | Remove-Item -Recurse -Force
        $failing = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -Test { & $collect; 'Failed!  - Total: 1' }
        $left = @(Get-ChildItem -LiteralPath $temp -Force | ForEach-Object Name)
        Check 'dod.ps1 deletes those files after a failed test too, and fails at the Test stage' ($failing.ExitCode -eq 1 -and $failing.Output.Contains('Definition of Done: FAILED at Test') -and ($left -join ',') -ceq 'CodeCoverage.other-run' -and $env:TMPDIR -ceq $temp) "left: $($left -join ', '); $($failing.Output)"
        Get-ChildItem -LiteralPath $temp -Force | Where-Object Name -CNE 'CodeCoverage.other-run' | Remove-Item -Recurse -Force
        $keeping = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -Test { & $collect; [IO.File]::WriteAllText((Join-Path ([IO.Path]::GetTempPath()) 'evidence.txt'), 'x'); 'Total: 1' }
        $left = @(Get-ChildItem -LiteralPath $temp -Recurse -Force -File | ForEach-Object Name | Sort-Object)
        Check 'dod.ps1 keeps a file the tests themselves left in the run''s temp folder, naming the folder' ($keeping.ExitCode -eq 0 -and ($left -join ',') -ceq 'CodeCoverage.other-run,evidence.txt' -and $keeping.Output.Contains('the tests left files there')) "left: $($left -join ', '); $($keeping.Output)"
    }
    finally { $env:TMPDIR = $callerTemp }
}
# dotnet sln list prints a heading and a rule above the projects.
$threeProjects = { 'Project(s)'; '----------'; 'src/Demo/Demo.csproj'; 'tests/A.Tests/A.Tests.csproj'; 'tests/B.Tests/B.Tests.csproj'; 'src/Shared/Shared.shproj'; 'docker-compose.dcproj' }
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true } -Solution $threeProjects
$tested = @($run.Calls | Where-Object { $_.StartsWith('dotnet test ') })
Check 'dod.ps1 -Serial runs dotnet test for each .NET project of the solution in turn, with the arguments one run takes, and reads the coverage once after them' ($run.ExitCode -eq 0 -and $tested.Count -eq 3 -and $tested[0].StartsWith('dotnet test src/Demo/Demo.csproj ') -and $tested[1].StartsWith('dotnet test tests/A.Tests/A.Tests.csproj ') -and $tested[2].StartsWith('dotnet test tests/B.Tests/B.Tests.csproj ') -and @($tested | Where-Object { $_.EndsWith(' --configuration Release --no-build --nologo --logger trx --results-directory artifacts/test-results --collect Code Coverage;Format=cobertura') }).Count -eq 3 -and @($run.Calls -match 'Test-Coverage\.ps1').Count -eq 1 -and $run.Output.Contains('Definition of Done: PASSED')) ($run.Output + ($run.Calls -join "`n"))
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true } -Solution $threeProjects -Test { param($Project) if ($Project -like '*A.Tests*') { 'Failed!  - Total: 2' } else { 'Total: 1' } }
Check 'dod.ps1 -Serial runs the projects after one that fails too, and then fails at the Test stage, naming the failed one' ($run.ExitCode -eq 1 -and @($run.Calls | Where-Object { $_.StartsWith('dotnet test ') }).Count -eq 3 -and $run.Output.Contains('1 of 3 projects failed: tests/A.Tests/A.Tests.csproj') -and $run.Output.Contains('Definition of Done: FAILED at Test')) $run.Output
$oneMatch = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true; Filter = 'Name~X' } -Solution $threeProjects -Test { param($Project) if ($Project -like '*A.Tests*') { 'Total: 2' } else { 'No test matches' } }
$noMatch = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true; Filter = 'Name~X' } -Solution $threeProjects -Test { 'No test matches' }
Check 'dod.ps1 -Serial -Filter passes when the filter matches a test of any project and fails when it matches none' ($oneMatch.ExitCode -eq 0 -and $noMatch.ExitCode -eq 1 -and $noMatch.Output.Contains("The filter 'Name~X' matches no test.")) "$($oneMatch.Output) | $($noMatch.Output)"
$unread = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true } -Solution { 'error: no solution' }
$none = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Serial = $true } -Solution { 'No projects found in the solution.' }
Check 'dod.ps1 -Serial fails at the Test stage when dotnet sln list fails or names no .NET project' ($unread.ExitCode -eq 1 -and $unread.Output.Contains('error: no solution') -and $unread.Output.Contains('Definition of Done: FAILED at Test') -and $none.ExitCode -eq 1 -and $none.Output.Contains('dotnet sln list named no C#, F# or VB project') -and $none.Output.Contains('Definition of Done: FAILED at Test')) "$($unread.Output) | $($none.Output)"
$run = Invoke-Stubbed (Join-Path $worktree 'build/dod.ps1') -ScriptArgs @{ Fast = $true }
Check 'dod.ps1 -Fast runs the Markdown stage too' ($run.Calls -contains 'node .template/check-markdown.mjs' -and $run.Output.Contains('== Markdown') -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
$withSetup = Join-Path $Work 'with-use-node'
New-Fixture $withSetup @('src/Demo/Demo.csproj')
New-Item -ItemType Directory -Force (Join-Path $withSetup '.git') | Out-Null
Write-Text (Join-Path $withSetup '.template/Use-Node.ps1') "function node { `$calls.Add(`"node `$args`"); `$global:LASTEXITCODE = 0 }`n"
$run = Invoke-Stubbed (Join-Path $withSetup 'build/dod.ps1') -NoNode
Check 'dod.ps1 takes Node.js from .template/Use-Node.ps1 when it is not on PATH' ($run.Calls -contains 'node .template/check-markdown.mjs' -and $run.Output.Contains('Definition of Done: PASSED')) $run.Output
Write-Text (Join-Path $withSetup '.template/Use-Node.ps1') "throw 'nvs is not installed'`n"
$run = Invoke-Stubbed (Join-Path $withSetup 'build/dod.ps1') -NoNode
Check 'dod.ps1 fails at the Markdown stage when .template/Use-Node.ps1 throws' ($run.Output.Contains('Definition of Done: FAILED at Markdown') -and $run.Output.Contains('nvs is not installed') -and -not $run.Output.Contains('== Build')) $run.Output

$run = Invoke-Stubbed (Join-Path $worktree 'build/Update-PublicApi.ps1')
Check "Update-PublicApi.ps1 from a worktree: records the packable project's API" `
($run.Output.Contains('src/Demo/Demo.csproj: added 0 entries to PublicAPI.Unshipped.txt.') -and (Test-Path -LiteralPath (Join-Path $worktree 'src/Demo/PublicAPI.Shipped.txt'))) $run.Output

$run = Invoke-Stubbed (Join-Path $plain 'build/Update-PublicApi.ps1')
$msbuildCalls = @($run.Calls | Where-Object { $_.StartsWith('dotnet msbuild ') })
Check "Update-PublicApi.ps1 outside a worktree: skips projects under the repository's own .claude, bin and obj folders" `
($msbuildCalls.Count -eq 1 -and $run.Output.Contains('src/Demo/Demo.csproj: added 0 entries') -and $run.Output -notmatch 'Other|Copy\.csproj|Gen\.csproj') ($run.Output + ($run.Calls -join "`n"))

# A script of the repository can leave a generated project in a folder Git ignores, such as artifacts.
$ignoring = Join-Path $Work 'ignoring'
New-Fixture $ignoring @('src/Demo/Demo.csproj', 'artifacts/xml-examples/Examples.csproj')
Write-Text (Join-Path $ignoring '.gitignore') "artifacts/`n"
git -c init.defaultBranch=main init --quiet $ignoring
$run = Invoke-Stubbed (Join-Path $ignoring 'build/Update-PublicApi.ps1') -ScriptArgs @{ Release = $true }
$named = Invoke-Stubbed (Join-Path $ignoring 'build/Update-PublicApi.ps1') -ScriptArgs @{ Release = $true; Project = (Join-Path $ignoring 'artifacts/xml-examples/Examples.csproj') }
Check 'Update-PublicApi.ps1 skips a project Git ignores, such as one a script left under artifacts, and takes one -Project names' `
($run.ExitCode -eq 0 -and $run.Output.Contains('src/Demo/Demo.csproj') -and -not $run.Output.Contains('Examples.csproj') -and $named.Output.Contains('artifacts/xml-examples/Examples.csproj')) "$($run.Output) | $($named.Output)"

# Git exits with the same code for a repository whose config it can't parse as outside a work tree.
Write-Text (Join-Path $ignoring '.git/config') "[core`n"
$unread = Invoke-Stubbed (Join-Path $ignoring 'build/Update-PublicApi.ps1') -ScriptArgs @{ Release = $true }
$outside = Invoke-Stubbed (Join-Path $plain 'build/Update-PublicApi.ps1') -ScriptArgs @{ Release = $true }
$warning = "Couldn't ask Git which projects it ignores"
Check 'Update-PublicApi.ps1 warns with Git''s error and takes every project when Git can''t read the repository, and warns of nothing outside a Git work tree' `
($unread.ExitCode -eq 0 -and $unread.Output.Contains($warning) -and $unread.Output.Contains('.git/config') -and $unread.Output.Contains('artifacts/xml-examples/Examples.csproj: moved') -and $outside.ExitCode -eq 0 -and $outside.Output.Contains('src/Demo/Demo.csproj: moved') -and -not $outside.Output.Contains($warning)) "$($unread.Output) | $($outside.Output)"

# Building B builds A, which B references: MSBuild ends each error line with the project that reported it.
$two = Join-Path $Work 'two'
New-Fixture $two @('src/A/A.csproj', 'src/B/B.csproj')
$twoBuild = {
    param($Project)
    $src = Split-Path -Parent (Split-Path -Parent $Project)
    "$(Join-Path $src 'A' 'PublicAPI.Unshipped.txt')(2,1): error RS0017: Symbol 'A.Gone() -> void' is part of the declared API, but is either not public or could not be found [$(Join-Path $src 'A' 'A.csproj')::TargetFramework=net10.0]"
    if ((Split-Path -Leaf $Project) -eq 'B.csproj') { "$(Join-Path $src 'B' 'PublicAPI.Unshipped.txt')(2,1): error RS0017: Symbol 'B.Gone() -> void' is part of the declared API, but is either not public or could not be found [$Project]" }
}
$run = Invoke-Stubbed (Join-Path $two 'build/Update-PublicApi.ps1') $twoBuild
$listed = 'listed but no longer public, remove it or mark it *REMOVED*:'
Check 'Update-PublicApi.ps1 with two projects, one referencing the other: lists each RS0017 symbol only under the project whose build reported it, and names the project whose errors stopped the other''s build' `
($run.Output.Contains("src/A/A.csproj: $listed A.Gone() -> void") -and $run.Output.Contains("src/B/B.csproj: $listed B.Gone() -> void") -and -not $run.Output.Contains("src/B/B.csproj: $listed A.Gone() -> void") -and $run.Output.Contains('src/B/B.csproj: the build stopped on errors in src/A/A.csproj') -and -not $run.Output.Contains('src/A/A.csproj: the build stopped on errors')) $run.Output
Check 'Update-PublicApi.ps1 exits 2 when it lists a symbol to remove or a project whose errors stopped a build' ($run.ExitCode -eq 2) "Exit code $($run.ExitCode): $($run.Output)"
$run = Invoke-Stubbed (Join-Path $two 'build/Update-PublicApi.ps1') { param($Project) "Build succeeded: $Project" }
Check 'Update-PublicApi.ps1 exits 0 when each project builds with its updated API files' ($run.ExitCode -eq 0) "Exit code $($run.ExitCode): $($run.Output)"
$run = Invoke-Stubbed (Join-Path $two 'build/Update-PublicApi.ps1') { param($Project) "$(Join-Path (Split-Path -Parent $Project) 'Class1.cs')(3,1): error CS1002: ; expected [$Project]" }
Check 'Update-PublicApi.ps1 exits 1 when a build fails for another reason, naming the project' ($run.ExitCode -eq 1 -and $run.Output.Contains("src/A/A.csproj: the build fails on errors other than its API files: run dotnet build src/A/A.csproj to see them.")) "Exit code $($run.ExitCode): $($run.Output)"

# dotnet format's RS0016 fix can rewrite PublicAPI.Unshipped.txt without lines it held, as it does for the earlier
# members of a C# 14 extension block.
$merge = Join-Path $Work 'merge'
New-Fixture $merge @('src/Ext/Ext.csproj')
$block = 'Ext.Extensions.extension(Microsoft.Extensions.DependencyInjection.IServiceCollection! services)'
$firstMember = 'static Ext.Extensions.extension(Microsoft.Extensions.DependencyInjection.IServiceCollection! services).AddFirst() -> Microsoft.Extensions.DependencyInjection.IServiceCollection!'
$secondMember = $firstMember.Replace('AddFirst', 'AddSecond')
Write-Text (Join-Path $merge 'src/Ext/PublicAPI.Shipped.txt') "#nullable enable`n"
Write-Text (Join-Path $merge 'src/Ext/PublicAPI.Unshipped.txt') "#nullable enable`n$block`n$firstMember`n"
$mergeFormat = { param($Project) Write-Text (Join-Path (Split-Path -Parent $Project) 'PublicAPI.Unshipped.txt') "#nullable enable`r`n$block`r`n$secondMember`r`n" }
$run = Invoke-Stubbed (Join-Path $merge 'build/Update-PublicApi.ps1') -Format $mergeFormat
$apiLines = @(Get-Content -LiteralPath (Join-Path $merge 'src/Ext/PublicAPI.Unshipped.txt'))
Check 'Update-PublicApi.ps1 keeps every line PublicAPI.Unshipped.txt held when dotnet format rewrites it without them, as for the earlier members of an extension block' ($apiLines.Count -eq 4 -and $apiLines -ccontains $block -and $apiLines -ccontains $firstMember -and $apiLines -ccontains $secondMember -and $run.Output.Contains('src/Ext/Ext.csproj: added 1 entries to PublicAPI.Unshipped.txt.')) ($run.Output + ($apiLines -join "`n"))

# An ExperimentalAttribute's diagnostic ID prefixes each entry it covers: an entry that gains it, or loses it,
# replaces the shipped entry, which gets its *REMOVED* line.
$experimental = Join-Path $Work 'experimental'
New-Fixture $experimental @('src/Exp/Exp.csproj')
Write-Text (Join-Path $experimental 'src/Exp/PublicAPI.Shipped.txt') "#nullable enable`nExp.Widget.Run() -> void`n[EXP001]Exp.Widget.Stop() -> void`n"
Write-Text (Join-Path $experimental 'src/Exp/PublicAPI.Unshipped.txt') "#nullable enable`n"
$experimentalFormat = { param($Project) Write-Text (Join-Path (Split-Path -Parent $Project) 'PublicAPI.Unshipped.txt') "#nullable enable`n[EXP001]Exp.Widget.Run() -> void`nExp.Widget.Stop() -> void`n" }
$run = Invoke-Stubbed (Join-Path $experimental 'build/Update-PublicApi.ps1') -Format $experimentalFormat
$apiLines = @(Get-Content -LiteralPath (Join-Path $experimental 'src/Exp/PublicAPI.Unshipped.txt'))
Check 'Update-PublicApi.ps1 marks a shipped entry *REMOVED* when an experimental ID prefix is added to it or dropped from it' ($apiLines -ccontains '*REMOVED*Exp.Widget.Run() -> void' -and $apiLines -ccontains '*REMOVED*[EXP001]Exp.Widget.Stop() -> void' -and $apiLines -ccontains '[EXP001]Exp.Widget.Run() -> void' -and $apiLines -ccontains 'Exp.Widget.Stop() -> void' -and $run.Output.Contains('src/Exp/Exp.csproj: marked 2 shipped entries *REMOVED*')) ($run.Output + ($apiLines -join "`n"))

if ($failures.Count) { "Kept the work folder: $Work"; "Worktree build script tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Worktree build script tests: PASSED'
exit 0
