<#
.SYNOPSIS
    Test that an update replaces a library's NCodeGroup.png with the template's current icon.

.DESCRIPTION
    Renders .NET libraries (nuget_package, author NCode Group, so package_icon is NCodeGroup.png) from a v0.1.0 whose
    copier.yml lists /NCodeGroup.png under _skip_if_exists and whose icon is an older one, and updates each to a v0.2.0
    with the repository's own copier.yml, where the icon is template-owned, and its own template/NCodeGroup.png.
    A library that kept v0.1.0's icon, and one with an icon of its own, must each commit the update without a conflict
    and end with v0.2.0's icon byte for byte; the first lists NCodeGroup.png as modified, as any template-owned file
    the template changed, and the second as refreshed, since its own icon is discarded. A library that names
    NCodeGroup.png in its project_owned_files answer must keep its own icon. Prints PASS or FAIL per check and exits 1 on any failure.
    Needs Copier, on PATH or through uvx, and Git.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-icon-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdatePackageIcon.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-icon-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Invoke-Copier {
    if (Get-Command copier -ErrorAction SilentlyContinue) { & copier @args }
    elseif (Get-Command uvx -ErrorAction SilentlyContinue) { & uvx --from copier copier @args }
    else { throw 'Copier not found. Install it with: uv tool install copier' }
    if ($LASTEXITCODE) { throw "copier $($args[0]) exited with code $LASTEXITCODE." }
}
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}
# Bytes that stand for an icon other than the template's: the template's own with its last byte changed.
function Get-OtherIcon([byte[]]$Icon, [byte]$Mask) {
    $other = [byte[]]$Icon.Clone()
    $other[$other.Length - 1] = $other[$other.Length - 1] -bxor $Mask
    , $other
}
function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path).Hash }

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'
$repoRoot = Split-Path -Parent $PSScriptRoot
$currentIcon = [IO.File]::ReadAllBytes((Join-Path $repoRoot 'template/NCodeGroup.png'))
$oldIcon = Get-OtherIcon $currentIcon 1
$ownIcon = Get-OtherIcon $currentIcon 2

$skipLine = '  - /COPYRIGHT.txt'
Check 'repository: copier.yml lists /NCodeGroup.png under neither _skip_if_exists nor _merged_files' (-not (Select-String -LiteralPath (Join-Path $repoRoot 'copier.yml') -Pattern '^  - /NCodeGroup\.png\s*$' -Quiet))

# v0.1.0 keeps the icon project-owned, as template versions before this one did, and ships an older icon.
$null = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl -BeforeCommit {
    $yml = Join-Path (Get-Location) 'copier.yml'
    $ymlText = [IO.File]::ReadAllText($yml)
    if (-not $ymlText.Contains("`n$skipLine`n")) { throw "'$skipLine' not found in $yml." }
    [IO.File]::WriteAllText($yml, $ymlText.Replace("`n$skipLine`n", "`n$skipLine`n  - /NCodeGroup.png`n"))
    [IO.File]::WriteAllBytes((Join-Path (Get-Location) 'template/NCodeGroup.png'), $oldIcon)
}
Copy-Item -LiteralPath (Join-Path $repoRoot 'copier.yml') -Destination (Join-Path $tpl 'copier.yml') -Force
[IO.File]::WriteAllBytes((Join-Path $tpl 'template/NCodeGroup.png'), $currentIcon)
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'Make NCodeGroup.png template-owned, with a newer icon'; Invoke-Git tag v0.2.0 }
finally { Pop-Location }

# Renders a library from v0.1.0, gives it the icon, and commits it.
function New-Library([string]$Name, [byte[]]$Icon) {
    $folder = Join-Path $Work $Name
    Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data "project_name=Test $Name" --data stack=dotnet --data 'workflow_tools=[claude]' --data nuget_package=true --data 'author_name=NCode Group' --data csharp_format=false $tpl $folder | Out-Null
    if ($Icon) { [IO.File]::WriteAllBytes((Join-Path $folder 'NCodeGroup.png'), $Icon) }
    Push-Location $folder
    try { Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Render project-template v0.1.0' }
    finally { Pop-Location }
    $folder
}
# Runs a project's own update script, collecting its output and its exit code, or -1 when it throws.
function Invoke-Update([string]$Project, [hashtable]$Data = @{}) {
    $lines = [Collections.Generic.List[string]]::new()
    Push-Location $Project
    try { & (Join-Path $Project '.template\Update-Project.ps1') -Data $Data *>&1 | ForEach-Object { $lines.Add("$_") }; $code = $LASTEXITCODE }
    catch { $lines.Add("THROWN: $_"); $code = -1 }
    finally { Pop-Location }
    [pscustomobject]@{ ExitCode = $code; Output = ($lines -join "`n"); Status = (git -C $Project status --porcelain) }
}
$refreshedIcon = '(?m)^Refreshed — .*(\r?\n  \S+)*\r?\n  NCodeGroup\.png\r?$'

$kept = New-Library 'kept' $null
Check "setup: a library rendered from v0.1.0 has v0.1.0's icon" ([Linq.Enumerable]::SequenceEqual([IO.File]::ReadAllBytes((Join-Path $kept 'NCodeGroup.png')), $oldIcon))
$r = Invoke-Update $kept
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check "update: a library that kept v0.1.0's icon commits the update without a conflict" ($r.ExitCode -eq 0 -and $r.Output.Contains('Committed "Update from project-template v0.2.0"') -and -not $r.Status) $detail
Check "update: replaces v0.1.0's icon with v0.2.0's" ((Get-Hash (Join-Path $kept 'NCodeGroup.png')) -eq (Get-Hash (Join-Path $tpl 'template/NCodeGroup.png'))) $detail
Check 'update: lists NCodeGroup.png as modified, not as refreshed' ($r.Output -match '(?m)^  modified  NCodeGroup\.png\r?$' -and $r.Output -notmatch $refreshedIcon) $detail

$own = New-Library 'own' $ownIcon
$r = Invoke-Update $own
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'update: a library with an icon of its own commits the update without a conflict' ($r.ExitCode -eq 0 -and $r.Output.Contains('Committed "Update from project-template v0.2.0"') -and -not $r.Status) $detail
Check "update: replaces the library's own icon with v0.2.0's and lists it as refreshed" (((Get-Hash (Join-Path $own 'NCodeGroup.png')) -eq (Get-Hash (Join-Path $tpl 'template/NCodeGroup.png'))) -and $r.Output -match $refreshedIcon) $detail

$owned = New-Library 'owned' $ownIcon
$ownHash = Get-Hash (Join-Path $owned 'NCodeGroup.png')
$r = Invoke-Update $owned @{ project_owned_files = 'NCodeGroup.png' }
$detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
Check 'update: a library that owns NCodeGroup.png through project_owned_files commits the update' ($r.ExitCode -eq 0 -and $r.Output.Contains('Committed "Update from project-template v0.2.0"') -and -not $r.Status) $detail
Check 'update: keeps the icon the library owns, and lists it as neither refreshed nor discarded' (((Get-Hash (Join-Path $owned 'NCodeGroup.png')) -eq $ownHash) -and $r.Output -notmatch $refreshedIcon -and $r.Output -notmatch '(?m)^  NCodeGroup\.png\r?$') $detail

''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Update package icon tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Update package icon tests: PASSED'
exit 0
