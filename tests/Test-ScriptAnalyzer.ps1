<#
.SYNOPSIS
    Run PSScriptAnalyzer on every PowerShell script in the repository, with PSScriptAnalyzerSettings.psd1, and fail on
    any warning or error.

.DESCRIPTION
    The scripts the template ships (template/.template/*.ps1, the workflow scripts and the tools) and this repository's
    own run on people's machines and in their CI, so a warning is treated as an error. The settings file turns off the
    rules that don't fit these scripts, each with its reason; a finding that can't be fixed is suppressed where it is,
    with [Diagnostics.CodeAnalysis.SuppressMessageAttribute] and a justification. Installs the pinned PSScriptAnalyzer
    for the current user from the PowerShell Gallery when it is missing, so the first run needs the network; offline,
    Install-Module fails with its own error before any analysis. Prints each finding, then PASS or FAIL, and exits 1 on
    any finding.

    Before it analyzes the repository, it runs itself on a folder holding one file with a known warning, and fails unless
    that run reports the warning and exits 1: a pass then shows the whole gate works, the settings and the exit code too.
    The control fixture also has a file with the same warning in a folder whose name starts with a dot, which must be
    reported, and one under .claude/worktrees, which must not.

.PARAMETER Path
    The folder to analyze, the repository by default. The control run uses it for its fixture folder.

.PARAMETER NoControl
    Skips the control run; the control run itself passes it.

.EXAMPLE
    .\tests\Test-ScriptAnalyzer.ps1
#>
param(
    [string]$Path,
    [switch]$NoControl
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $Path) { $Path = $repoRoot }
$version = '1.25.0'

if (-not (Get-Module -ListAvailable PSScriptAnalyzer | Where-Object { $_.Version -eq [version]$version })) {
    Install-Module PSScriptAnalyzer -RequiredVersion $version -Scope CurrentUser -Force -AcceptLicense
}
Import-Module PSScriptAnalyzer -RequiredVersion $version

$settings = Join-Path $repoRoot 'PSScriptAnalyzerSettings.psd1'

if (-not $NoControl) {
    # The control: this script, run on a folder with one known warning, must print a FAIL line for it and exit 1.
    $fixture = Join-Path ([IO.Path]::GetTempPath()) "script-analyzer-control-$PID"
    New-Item -ItemType Directory -Force $fixture | Out-Null
    try {
        $controlText = "function Get-Control {`n    `$unused = 1`n}`n"
        [IO.File]::WriteAllText((Join-Path $fixture 'Control.ps1'), $controlText)
        # A help line that starts with a dot and a word is read as an unknown help keyword, so Get-Help shows no help.
        $helpText = "<#`n.SYNOPSIS`n    A control script.`n`n.DESCRIPTION`n    Its next line starts with a dot and a word.`n    .gitignore names it.`n#>`nparam()`n"
        [IO.File]::WriteAllText((Join-Path $fixture 'Help.ps1'), $helpText)
        # A help block a function follows with no param() between them is the function's, in tests/ too; the eval
        # fixtures' scripts, in a folder under tests/evals/, and those under node_modules/ carry none and are left
        # out.
        $helperText = "<#`n.SYNOPSIS`n    A helper.`n`n.DESCRIPTION`n    Its help is its first function's.`n#>`n`nfunction Get-Helper { 1 }`n"
        New-Item -ItemType Directory -Force (Join-Path $fixture 'tests') | Out-Null
        [IO.File]::WriteAllText((Join-Path $fixture 'tests/Helper.ps1'), $helperText)
        # A script directly in tests/evals/, not in a fixture's folder under it, is checked like any other.
        New-Item -ItemType Directory -Force (Join-Path $fixture 'tests/evals') | Out-Null
        [IO.File]::WriteAllText((Join-Path $fixture 'tests/evals/Direct.ps1'), $helperText)
        foreach ($skipped in 'tests/evals/case/src/Skipped.ps1', 'tests/node/node_modules/.bin/Skipped.ps1') {
            New-Item -ItemType Directory -Force (Split-Path -Parent (Join-Path $fixture $skipped)) | Out-Null
            [IO.File]::WriteAllText((Join-Path $fixture $skipped), "Write-Output 'no help'`n")
        }
        # A folder whose name starts with a dot is hidden on Linux and macOS, and its scripts are checked all the same.
        New-Item -ItemType Directory -Force (Join-Path $fixture '.template') | Out-Null
        [IO.File]::WriteAllText((Join-Path $fixture '.template/Dotted.ps1'), $controlText)
        # The same warning under .claude/worktrees must not be reported.
        $other = Join-Path $fixture '.claude/worktrees/other'
        New-Item -ItemType Directory -Force $other | Out-Null
        [IO.File]::WriteAllText((Join-Path $other 'Other.ps1'), $controlText)
        $controlOutput = & pwsh -NoProfile -File $PSCommandPath -Path $fixture -NoControl 2>&1 | Out-String
        $controlExit = $LASTEXITCODE
    }
    finally { Remove-Item -LiteralPath $fixture -Recurse -Force }
    if ($controlExit -ne 1 -or $controlOutput -notmatch 'FAIL  Control\.ps1:2 PSUseDeclaredVarsMoreThanAssignments' -or $controlOutput -notmatch 'FAIL  \.template[\\/]Dotted\.ps1:2 PSUseDeclaredVarsMoreThanAssignments' -or $controlOutput -notmatch 'FAIL  Help\.ps1: Get-Help shows no description' -or $controlOutput -notmatch 'FAIL  tests[\\/]Helper\.ps1: Get-Help shows no description' -or $controlOutput -notmatch 'FAIL  tests[\\/]evals[\\/]Direct\.ps1: Get-Help shows no description' -or $controlOutput -match 'Skipped\.ps1: Get-Help' -or $controlOutput -match 'Other\.ps1') {
        Write-Host "FAIL  run on a file with a known warning, the gate printed no FAIL line for it, didn't exit 1, missed a script in a folder whose name starts with a dot or directly in tests/evals/, or reported a file under .claude/worktrees or the help of a script under tests/evals/<folder>/ or node_modules/ (exit $controlExit)"
        Write-Host $controlOutput
        Write-Host "`nScript analyzer: FAILED"
        exit 1
    }
    Write-Host 'PASS  the gate reports a known warning in a control file, in a folder whose name starts with a dot too, and the scripts whose help Get-Help can''t read, in tests/ too, exits 1, and skips .claude/worktrees and the help of the eval fixtures'' scripts and node_modules'
}

# Claude Code's plan worktrees under .claude/worktrees are other checkouts, not this one's scripts; the path is tested relative to -Path, since this checkout can be a worktree itself.
# -Force lists the hidden folders too: on Linux and macOS, each whose name starts with a dot, such as .template.
$files = @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -Include *.ps1, *.psm1, *.psd1 |
    Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' -and [IO.Path]::GetRelativePath($Path, $_.FullName) -notmatch '^\.claude[\\/]worktrees[\\/]' })
if (-not $files.Count) {
    Write-Host "FAIL  no PowerShell files under $Path"
    Write-Host "`nScript analyzer: FAILED"
    exit 1
}
$findings = @($files | ForEach-Object { Invoke-ScriptAnalyzer -Path $_.FullName -Settings $settings })

foreach ($f in $findings) {
    $relative = [IO.Path]::GetRelativePath($Path, $f.ScriptPath)
    Write-Host "FAIL  ${relative}:$($f.Line) $($f.RuleName): $($f.Message)"
}
# Comment-based help Get-Help can't read, such as a help line that starts with a dot and a word, which PowerShell
# takes for an unknown keyword, or a block a function follows with no param() between them, which PowerShell gives
# to the function, shows a reader none of the help: every script gives Get-Help a description, but the eval
# fixtures' scripts, in a folder under tests/evals/, which a fixture's project holds as its own code, and the
# scripts npm writes under node_modules/.
$helpFaults = @(foreach ($file in $files) {
        $relative = [IO.Path]::GetRelativePath($Path, $file.FullName)
        if ($file.Extension -ne '.ps1' -or $relative -match '^tests[\\/]evals[\\/][^\\/]+[\\/]' -or $relative -match '(^|[\\/])node_modules[\\/]') { continue }
        if (-not "$((Get-Help $file.FullName -ErrorAction SilentlyContinue).Description | Out-String)".Trim()) { $relative }
    })
foreach ($relative in $helpFaults) { Write-Host "FAIL  ${relative}: Get-Help shows no description, so its help block doesn't parse or is its first function's; start no help line with a dot and a word, and put param() after a help block a function follows" }
if ($findings.Count -or $helpFaults.Count) {
    Write-Host "`nScript analyzer: FAILED ($($findings.Count) finding(s) and $($helpFaults.Count) script(s) whose help doesn't parse, in $($files.Count) files)"
    exit 1
}
Write-Host "PASS  $($files.Count) files, no warnings or errors"
Write-Host "`nScript analyzer: PASSED"
exit 0
