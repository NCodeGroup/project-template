<#
.SYNOPSIS
    Test Get-ChangelogBackfill, the check in .template\Update-Project.ps1 and tools\adopt\Adoption.psm1 that names the version tags the changelog has no section for.

.DESCRIPTION
    Builds a fixture repository with the tags v0.1.0, v0.2.0 and v0.3.0 on main, a prerelease tag v0.4.0-rc.1, and a tag
    v0.9.0 on a side branch that main doesn't contain. Then, for the copy of Get-ChangelogBackfill in
    .template\Update-Project.ps1 and the one in tools\adopt\Adoption.psm1, writes changelogs of different shapes and
    checks the changelog file and the range of version tags without a section that the function returns, including a
    project whose Landing section's last pre-release line says untracked, in double quotes or followed by more words,
    which needs no section for a tag below 1.0.0, nor does a changelog whose oldest release section is a stable version,
    while a changelog that also has a section below 1.0.0 needs one for each such tag, and a changelog heading whose
    version is in other Unicode digits, which is no section, and a fixture whose v0.2.0 tag has changelog.d/README.md in
    its tree, which needs no section (only v0.1.0 is named). Prints PASS or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-changelog-backfill-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-ChangelogBackfill.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-changelog-backfill-test-$PID")
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}
function Write-Text([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text, [Text.UTF8Encoding]::new($false))
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
$repo = Join-Path $Work 'repo'
$empty = Join-Path $Work 'empty'
$entryRepo = Join-Path $Work 'entries'
New-Item -ItemType Directory -Force $repo, $empty, $entryRepo | Out-Null
Push-Location $repo
try {
    Invoke-Git init -q -b main
    foreach ($tag in 'v0.1.0', 'v0.2.0', 'v0.3.0') {
        Invoke-Git commit -q --allow-empty -m "Release $tag"
        Invoke-Git tag $tag
    }
    Invoke-Git tag v0.4.0-rc.1
    Invoke-Git switch -q -c side
    Invoke-Git commit -q --allow-empty -m 'Release v0.9.0'
    Invoke-Git tag v0.9.0
    Invoke-Git switch -q main
}
finally { Pop-Location }
Push-Location $empty
try {
    Invoke-Git init -q -b main
    Invoke-Git commit -q --allow-empty -m 'Start'
}
finally { Pop-Location }
Push-Location $entryRepo
try {
    Invoke-Git init -q -b main
    Invoke-Git commit -q --allow-empty -m 'Release v0.1.0'
    Invoke-Git tag v0.1.0
    Write-Text (Join-Path $entryRepo 'changelog.d\README.md') "# Changelog entries`n"
    Invoke-Git add changelog.d/README.md
    Invoke-Git commit -q -m 'Entry files'
    Invoke-Git tag v0.2.0
}
finally { Pop-Location }

$updateFunctions = @([Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null).FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in 'Get-PreReleaseAnswer', 'Get-ChangelogBackfill' }, $true))
Import-Module (Join-Path $repoRoot 'tools\adopt\Adoption.psm1') -Force
$sources = [ordered]@{
    update = { if (@($updateFunctions | Where-Object Name -EQ 'Get-ChangelogBackfill').Count) { foreach ($definition in $updateFunctions) { . ([scriptblock]::Create($definition.Extent.Text)) }; Get-ChangelogBackfill } }
    adopt  = { if ((Get-Module Adoption).ExportedFunctions.ContainsKey('Get-ChangelogBackfill')) { Adoption\Get-ChangelogBackfill } }
}
$cases = [ordered]@{
    'no tags gives -'                                       = @{ Folder = $empty; Files = @{}; File = 'CHANGELOG.md'; Range = '-' }
    'no changelog names every tag merged into HEAD'         = @{ Folder = $repo; Files = @{}; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.3.0' }
    'an Unreleased section alone names every tag'           = @{ Folder = $repo; Files = @{ 'CHANGELOG.md' = "# Changelog`n`n## [Unreleased]`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.3.0' }
    'every tag with a section gives -'                      = @{ Folder = $repo; Files = @{ 'CHANGELOG.md' = "## [Unreleased]`n`n## [0.3.0] - 2026-01-03`n`n## v0.2.0`n`n## [0.1.0] - 2026-01-01 [YANKED]`n`n" }; File = 'CHANGELOG.md'; Range = '-' }
    'a changelog started mid-history names the older tags'  = @{ Folder = $repo; Files = @{ 'CHANGELOG.md' = "## [0.3.0] - 2026-01-03`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.2.0' }
    'one tag without a section is named alone'              = @{ Folder = $repo; Files = @{ 'CHANGELOG.md' = "## [0.3.0] - 2026-01-03`n`n## [0.2.0] - 2026-01-02`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0' }
    'the Landing section names the changelog'               = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- changelog: ``docs/CHANGES.md```n"; 'docs/CHANGES.md' = "# Changes`n`n## 0.3.0`n`n## 0.2.0`n`n## 0.1.0`n" }; File = 'docs/CHANGES.md'; Range = '-' }
    'a pre-release project needs no section for a tag below 1.0.0' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: untracked`n" }; File = 'CHANGELOG.md'; Range = '-' }
    'a tracked project names its tags below 1.0.0'          = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: tracked`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.3.0' }
    'a changelog whose oldest release section is a stable version needs no section for a tag below 1.0.0, also when tracked' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: tracked`n"; 'CHANGELOG.md' = "## [Unreleased]`n`n## [1.0.0] - 2026-02-01`n" }; File = 'CHANGELOG.md'; Range = '-' }
    'a changelog with a stable section and one below 1.0.0 names the tags below 1.0.0 it has no section for' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: tracked`n"; 'CHANGELOG.md' = "## [Unreleased]`n`n## [1.0.0] - 2026-02-01`n`n## [0.3.0] - 2026-01-03`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.2.0' }
    'the Landing section names the changelog and pre-release' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- changelog: ``docs/CHANGES.md```n- pre-release: ``untracked```n" }; File = 'docs/CHANGES.md'; Range = '-' }
    'pre-release as Get-PreReleaseAnswer reads it: untracked in double quotes needs no section for a tag below 1.0.0' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: `"untracked`"`n" }; File = 'CHANGELOG.md'; Range = '-' }
    'pre-release as Get-PreReleaseAnswer reads it: untracked followed by more words needs no section for a tag below 1.0.0' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: untracked until 1.0`n" }; File = 'CHANGELOG.md'; Range = '-' }
    'pre-release as Get-PreReleaseAnswer reads it: a later tracked line names the tags below 1.0.0' = @{ Folder = $repo; Files = @{ 'AGENTS.md' = "# Fixture`n`n## Landing`n`n- pre-release: untracked`n- pre-release: tracked`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.3.0' }
    'a heading in other digits is no section'               = @{ Folder = $repo; Files = @{ 'CHANGELOG.md' = "## [0.3.0] - 2026-01-03`n`n## [$([char]0x0661).2.0] - 2026-01-02`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0..v0.2.0' }
    'a tag whose release kept its entries in files needs no section' = @{ Folder = $entryRepo; Files = @{ 'CHANGELOG.md' = "## [Unreleased]`n" }; File = 'CHANGELOG.md'; Range = 'v0.1.0' }
}
foreach ($source in $sources.Keys) {
    foreach ($name in $cases.Keys) {
        $case = $cases[$name]
        Push-Location $case.Folder
        try {
            foreach ($leftover in 'CHANGELOG.md', 'AGENTS.md', 'docs') {
                if (Test-Path -LiteralPath $leftover) { Remove-Item -LiteralPath $leftover -Recurse -Force }
            }
            foreach ($file in $case.Files.Keys) { Write-Text (Join-Path $case.Folder $file) $case.Files[$file] }
            $result = try { & $sources[$source] } catch { [pscustomobject]@{ File = 'threw'; Range = "$_" } }
        }
        finally { Pop-Location }
        Check "${source}: $name" ($null -ne $result -and $result.File -eq $case.File -and $result.Range -eq $case.Range) "File '$($result.File)', Range '$($result.Range)'; expected '$($case.File)', '$($case.Range)'"
    }
}

''
if ($failures.Count) { "Kept the work folder: $Work"; "Changelog backfill tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Changelog backfill tests: PASSED'
exit 0
