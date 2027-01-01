# Copyright (c) 2026 Marcin Polewski
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
    Fail on a PowerShell script that doesn't leave its caller in the folder the caller started in.

.DESCRIPTION
    From the project template; template updates replace this file (the template's ADR-0982). A script run from a
    PowerShell prompt shares the prompt's location, so a Set-Location it doesn't undo leaves the caller in another
    folder, and the next command typed there fails. In each .ps1 and .psm1 file Git tracks or would add, every
    Push-Location and Set-Location, under an alias or a name such as cd.. too, needs a finally block that gives the
    location back, so it comes back on success and on failure alike: the command is in that block's try statement, or
    is the statement directly before it, also where the command's output or the try statement's is assigned. For a
    Push-Location, that block runs Pop-Location, once for each push that
    always runs, and a push that runs only on a condition needs a Pop-Location besides those; a Set-Location there
    gives the location back too. A push in a loop inside the try, ForEach-Object and the .ForEach() method included,
    needs a try of its own, since one Pop-Location undoes one push. For a Set-Location, the block runs Set-Location,
    such as with the location the script read first, or the Pop-Location of a Push-Location that came before.
    A command that moves the caller on purpose is exempt when the comment directly above it says why, as
    "# Moves the caller: <why>". So is one that runs in a session of its own, such as in a job's script block, which
    this check can't tell from the script's own.
    It reads the script's syntax, so it doesn't see a location changed another way, such as by Invoke-Expression, by a
    command named in a variable or in a script it dot-sources. Nor does it see where a Set-Location in a finally block
    goes, which it takes as giving the location back, that a switch runs a clause once for each item of a collection, or
    that two pushes on conditions can both run, for which it takes one Pop-Location.
    A script that doesn't parse is read as far as PowerShell's parser gets.
    It leaves out files in a node_modules/ or vendor/ folder, which hold other authors' code, and the files
    .template/template-owned.txt lists, which the template's own tests check; before the first template update writes
    that list, it reads the template's scripts too.
    Prints each command it finds as "<path>:<line>: ..." and exits 1 when there is one, else 0. Exits 2 with the
    reason for a folder that doesn't exist or is no Git repository, and stops with the error on a file it can't read.

.PARAMETER Root
    The repository root. Defaults to the folder above this script's.

.EXAMPLE
    ./.template/Test-ScriptLocation.ps1
#>
[CmdletBinding()]
param([string]$Root = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'

$pushNames = 'Push-Location', 'pushd'
$popNames = 'Pop-Location', 'popd'
# PowerShell defines the last three as functions that call Set-Location.
$setNames = 'Set-Location', 'sl', 'cd', 'chdir', 'cd..', 'cd\', 'cd~'

# Whether a command goes by one of the names, with or without the module's.
function Test-Named($Command, [string[]]$Names) {
    ("$($Command.GetCommandName())" -replace '^Microsoft\.PowerShell\.Management\\') -in $Names
}

# The commands under a syntax tree node that go by one of the names.
function Get-NamedCommand($Ast, [string[]]$Names) {
    $Ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) | Where-Object { Test-Named $_ $Names }
}

# The statements next to one in its block, as Before and After; $null where there is none.
function Get-Neighbor($Statement) {
    $siblings = @(if ($Statement.Parent.PSObject.Properties['Statements']) { $Statement.Parent.Statements })
    $at = [array]::IndexOf($siblings, $Statement)
    [pscustomobject]@{
        Before = if ($at -gt 0) { $siblings[$at - 1] }
        After = if ($at -ge 0 -and $at + 1 -lt $siblings.Count) { $siblings[$at + 1] }
    }
}

# The statement a try statement or a command's pipeline stands as: the assignment of its output, where there is one.
function Get-Statement($Node) {
    if ($Node.Parent -is [Management.Automation.Language.AssignmentStatementAst]) { $Node.Parent } else { $Node }
}

# The try statement a statement is, or assigns the output of; $null for any other.
function Get-TryOf($Statement) {
    if ($Statement -is [Management.Automation.Language.AssignmentStatementAst]) { $Statement = $Statement.Right }
    $Statement -as [Management.Automation.Language.TryStatementAst]
}

# The pushes a try statement's finally block undoes that always run, in order: the one that is the statement directly
# before the try, and each one that is a statement of the try block itself.
function Get-SurePush($Try) {
    foreach ($statement in @((Get-Neighbor (Get-Statement $Try)).Before) + @($Try.Body.Statements)) {
        $pipeline = $statement -is [Management.Automation.Language.AssignmentStatementAst] ? $statement.Right : $statement
        if ($pipeline -isnot [Management.Automation.Language.PipelineAst]) { continue }
        $push = @(Get-NamedCommand $pipeline $pushNames | Where-Object { $_.Parent -eq $pipeline })
        # A push directly before a try of its own inside the block belongs to that one.
        $next = Get-TryOf (Get-Neighbor $statement).After
        if ($push -and $next -and $next -ne $Try -and $next.Finally -and (Get-NamedCommand $next.Finally $popNames)) { continue }
        $push
    }
}

# Whether the finally block of a try statement the command is in, or stands directly before, gives the location back.
function Test-Restored($Command, [bool]$IsPush) {
    $inLoop = $false
    for ($child = $Command; $null -ne $child.Parent; $child = $child.Parent) {
        $parent = $child.Parent
        $isForEach = $parent -is [Management.Automation.Language.CommandAst] -and (Test-Named $parent 'ForEach-Object', 'foreach', '%')
        if ($parent -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $parent.Member.Extent.Text -eq 'ForEach') { $isForEach = $true }
        if ($isForEach -or $parent -is [Management.Automation.Language.LoopStatementAst]) { $inLoop = $true }
        $try = if ($parent -is [Management.Automation.Language.TryStatementAst]) {
            # A Set-Location in a finally block is what gives the location back.
            if ($child -eq $parent.Finally -and -not $IsPush) { return $true }
            if ($child -ne $parent.Finally) { $parent }
        }
        elseif ($child -eq (Get-Statement $Command.Parent)) { Get-TryOf (Get-Neighbor $child).After }
        if (-not $try -or -not $try.Finally) { continue }
        if (Get-NamedCommand $try.Finally $setNames) { return $true }
        $pops = @(Get-NamedCommand $try.Finally $popNames).Count
        if (-not $pops) { continue }
        $sure = @(Get-SurePush $try)
        if (-not $IsPush) {
            if ($sure | Where-Object { $_.Extent.StartOffset -lt $Command.Extent.StartOffset }) { return $true }
            continue
        }
        $order = [array]::IndexOf($sure, $Command)
        # A push on a condition needs a pop that no push which always runs takes.
        if ($order -lt 0 ? -not $inLoop -and $pops -gt $sure.Count : $order -lt $pops) { return $true }
    }
    $false
}

# Whether the comment lines directly above a line give the exemption and its reason.
function Test-Exempt([string[]]$Lines, [int]$Line) {
    for ($at = $Line - 2; $at -ge 0 -and $Lines[$at] -match '^\s*#'; $at--) {
        if ($Lines[$at] -cmatch '^\s*#\s*Moves the caller: \S') { return $true }
    }
    $false
}

if (-not (Test-Path -LiteralPath $Root -PathType Container)) { "No such folder: $Root"; exit 2 }
$Root = (Resolve-Path -LiteralPath $Root).ProviderPath
$ownedList = Join-Path $Root '.template/template-owned.txt'
$owned = @(if (Test-Path -LiteralPath $ownedList) { Get-Content -LiteralPath $ownedList })

# Git quotes no path with -z, and writes each in UTF-8, which the console's own encoding on Windows may not be.
$encoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $listed = git -C $Root ls-files -z --cached --others --exclude-standard -- ':(icase)*.ps1' ':(icase)*.psm1'
    $code = $LASTEXITCODE
}
finally { [Console]::OutputEncoding = $encoding }
if ($code) { "git ls-files failed with exit code $code in $Root."; exit 2 }
$paths = @("$($listed -join '')" -split "`0" | Where-Object { $_ -and $_ -notmatch '(^|/)(node_modules|vendor)/' -and $_ -cnotin $owned } | Sort-Object -Unique)

$checked = 0
$found = 0
foreach ($path in $paths) {
    $file = Join-Path $Root $path
    # A tracked file that is deleted and not committed yet has nothing to read.
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { continue }
    $checked++
    $ast = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
    $lines = @($ast.Extent.Text -split '\r?\n')
    foreach ($command in @(Get-NamedCommand $ast ($pushNames + $setNames))) {
        $isPush = Test-Named $command $pushNames
        $line = $command.Extent.StartLineNumber
        if ((Test-Restored $command $isPush) -or (Test-Exempt $lines $line)) { continue }
        $found++
        "${path}:${line}: no finally block gives the caller's location back after $($command.GetCommandName())"
    }
}
if ($found) {
    "Use Push-Location, then try { ... } finally { Pop-Location }, or say why in a comment directly above the command: # Moves the caller: <why>"
    "Script locations: FAILED ($found commands)"
    exit 1
}
"Script locations: PASSED ($checked scripts)"
exit 0
