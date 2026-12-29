<#
.SYNOPSIS
    Deletes the work folders that failed or killed test runs left in the temporary folder more than a day ago.

.DESCRIPTION
    A run that passes deletes its own work folder through tests/Remove-TestWork.ps1. One that fails keeps it for a look,
    and one that is killed leaves it, so on a machine that runs the suites often they pile up until the temporary folder
    has no inodes left. tests/Invoke-Unsigned.ps1 and tests/Invoke-AllTests.ps1 call this script as a run starts.
    Deletes a folder there only when its name is a default work folder's, as the -Work parameters of the scripts in
    tests and tests/e2e give it, project-template-<suite>-<process ID>, when nothing was added to or removed from it for
    -Days days, and when no process has that ID now. Leaves every other folder, one named with -Work included, and a
    link. Prints nothing but a warning that names each folder it can't delete, and goes on past it.

.PARAMETER Path
    The folder to look in. Defaults to the temporary folder.

.PARAMETER Days
    How many days a folder is kept. Defaults to 1.

.EXAMPLE
    & (Join-Path $PSScriptRoot 'Remove-OldTestWork.ps1')
#>
[CmdletBinding()]
param([string]$Path = [IO.Path]::GetTempPath(), [ValidateRange(1, 365)][int]$Days = 1)
$ErrorActionPreference = 'Stop'
$names = @(Get-ChildItem -LiteralPath $PSScriptRoot, (Join-Path $PSScriptRoot 'e2e') -File -Filter '*.ps1' -ErrorAction SilentlyContinue |
        Select-String -Pattern '\[string\]\$Work = .*"(project-template-[a-z0-9-]+)-\$PID"' |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique)
$before = [DateTime]::UtcNow.AddDays(-$Days)
foreach ($folder in @(Get-ChildItem -LiteralPath $Path -Directory -Filter 'project-template-*' -ErrorAction SilentlyContinue)) {
    if ($folder.Name -cnotmatch '\A(?<name>.+)-(?<id>[0-9]{1,9})\z') { continue }
    $id = [int]$Matches.id
    if ($Matches.name -cnotin $names -or $folder.LinkType -or $folder.LastWriteTimeUtc -gt $before) { continue }
    if (Get-Process -Id $id -ErrorAction SilentlyContinue) { continue }
    Remove-Item -LiteralPath $folder.FullName -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $folder.FullName) { Write-Warning "Couldn't delete the old work folder: $($folder.FullName)" }
}
