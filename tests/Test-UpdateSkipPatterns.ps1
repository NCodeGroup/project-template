<#
.SYNOPSIS
    Test that an update brings a nested file up to date when a skip pattern without a / used to match it.

.DESCRIPTION
    Renders a project from a v0.1.0 whose copier.yml lists README.md under _skip_if_exists without a leading /, which
    Copier reads like a .gitignore pattern and so also matches docs/decisions/project-template/README.md, and whose
    decision index lacks the 0014 row. The project's copy of the index also lacks the 0013 row and has a line of its
    own. Updates it to a v0.2.0 with the repository's own copier.yml and index plus a change to the template's
    README.md. The update must commit without a conflict, bring the index up to the target version and list it as
    refreshed, saying its local edit is discarded, not as a discarded local edit, and leave the project's own
    README.md as it is while showing the template's change to it. A second project's update renames it to a name only
    v0.2.0 accepts, which v0.1.0 refuses: the update must render v0.1.0 with the answers recorded before the update,
    warn that it did, refresh the index and still reach v0.2.0. A third project's index already matches v0.2.0's: the
    update must list it neither as refreshed nor as a discarded local edit (#432). Also checks that Test-CopierPattern
    reads file patterns as Copier does and that every _skip_if_exists entry in copier.yml starts with /. Prints PASS or
    FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-skip-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdateSkipPatterns.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-skip-test-$PID"))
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
function Edit-File([string]$Path, [string]$Old, [string]$New) {
    $full = (Resolve-Path -LiteralPath $Path).Path
    $text = [IO.File]::ReadAllText($full)
    if (-not $text.Contains($Old)) { throw "'$Old' not found in $full." }
    [IO.File]::WriteAllText($full, $text.Replace($Old, $New))
}
function Invoke-Git {
    git -c user.name=template-test -c user.email=template-test@example.invalid @args
    if ($LASTEXITCODE) { throw "git $($args -join ' ') failed." }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'

$repoRoot = Split-Path -Parent $PSScriptRoot
$indexSource = 'template/docs/decisions/project-template/README.md.jinja'
$rowSource = 'decision-index/every-project/0014.md'

$updateAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
$fn = $updateAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-CopierPattern' }, $true)
if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
Check 'unit: Test-CopierPattern reads file patterns as Copier does' ([bool](Get-Command Test-CopierPattern -CommandType Function -ErrorAction SilentlyContinue) -and
    (Test-CopierPattern 'docs/decisions/project-template/README.md' @('README.md')) -eq $true -and
    (Test-CopierPattern 'docs/decisions/project-template/README.md' @('/README.md')) -eq $false -and
    (Test-CopierPattern 'README.md' @('/README.md')) -eq $true -and
    (Test-CopierPattern 'docs/decisions/README.md' @('/docs/decisions/README.md')) -eq $true -and
    (Test-CopierPattern 'docs/decisions/README.md' @('docs/decisions/README.md')) -eq $true -and
    (Test-CopierPattern 'x/docs/decisions/README.md' @('docs/decisions/README.md')) -eq $false -and
    (Test-CopierPattern 'readme.md' @('/README.md')) -eq $false)

$skip = @(
    $inList = $false
    foreach ($line in Get-Content -LiteralPath (Join-Path $repoRoot 'copier.yml')) {
        if ($line -match '^_skip_if_exists:') { $inList = $true; continue }
        if ($inList -and $line -match '^\s+-\s+(.+?)\s*$') { $Matches[1].Trim("'", '"') }
        elseif ($inList -and $line -match '^\S') { break }
    }
)
Check 'repository: every _skip_if_exists entry in copier.yml starts with /' (($skip.Count -ge 15) -and -not @($skip | Where-Object { -not $_.StartsWith('/') -or $_ -match '[*?\[]' }).Count) ($skip -join ',')

# v0.1.0 lists the skip entries without a leading / and has no 0014 row in the decision index.
# It also rejects a project name that v0.2.0 accepts, so Copier can't render v0.1.0 for a project renamed by the update.
$validator = 'validator: "{% if not project_name.strip() %}Required{% endif %}"'
$strictValidator = 'validator: "{% if not project_name.strip() %}Required{% elif project_name == ''Renamed'' %}Not yet{% endif %}"'
$null = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl -BeforeCommit {
    $yml = Join-Path (Get-Location) 'copier.yml'
    $ymlText = [IO.File]::ReadAllText($yml)
    if (-not $ymlText.Contains($validator)) { throw "'$validator' not found in $yml." }
    [IO.File]::WriteAllText($yml, ($ymlText -replace '(?m)^  - /', '  - ').Replace($validator, $strictValidator))
    Remove-Item -LiteralPath (Join-Path (Get-Location) $rowSource)
}
Copy-Item -LiteralPath (Join-Path $repoRoot 'copier.yml') -Destination (Join-Path $tpl 'copier.yml') -Force
Copy-Item -LiteralPath (Join-Path $repoRoot $indexSource) -Destination (Join-Path $tpl $indexSource) -Force
Copy-Item -LiteralPath (Join-Path $repoRoot $rowSource) -Destination (Join-Path $tpl $rowSource) -Force
Push-Location (Join-Path $tpl 'template')
try { Edit-File README.md.jinja "`n## Development`n" "`n## Development and Tests`n" }
finally { Pop-Location }
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'Anchor skip patterns, add the 0014 row, change README.md'; Invoke-Git tag v0.2.0 }
finally { Pop-Location }

$path = Join-Path $Work 'skip'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data 'project_name=Skip' --data stack=python --data 'workflow_tools=[claude]' $tpl $path | Out-Null
$nested = Join-Path $path 'docs/decisions/project-template/README.md'
# An earlier version wrote the index without the 0013 row.
[IO.File]::WriteAllText($nested, ([IO.File]::ReadAllText($nested) -replace '(?m)^\| \[0013\]\(.*\r?\n', ''))
# The project also added a line of its own to the index, which the refresh discards.
[IO.File]::AppendAllText($nested, "Local note the refresh discards.`n")
Push-Location $path
try { Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Render project-template v0.1.0' }
finally { Pop-Location }
$readmeHash = (Get-FileHash -LiteralPath (Join-Path $path 'README.md')).Hash

function Invoke-Update([hashtable]$Data, [string]$Project = $path) {
    $lines = [Collections.Generic.List[string]]::new()
    $exitCode = 0
    try {
        if ($Data) { & (Join-Path $Project '.template\Update-Project.ps1') -Data $Data *>&1 | ForEach-Object { $lines.Add("$_") } }
        else { & (Join-Path $Project '.template\Update-Project.ps1') *>&1 | ForEach-Object { $lines.Add("$_") } }
        $exitCode = $LASTEXITCODE
    }
    catch { $lines.Add("THROWN: $_"); $exitCode = -1 }
    [pscustomobject]@{ ExitCode = $exitCode; Output = ($lines -join "`n") }
}

Push-Location $path
try {
    $r = Invoke-Update $null
    $status = git status --porcelain
    $index = [IO.File]::ReadAllText($nested)
    $detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
    Check 'update: commits without a conflict' (($r.ExitCode -eq 0) -and $r.Output.Contains('Committed "Update from project-template v0.2.0"') -and -not $status) $detail
    Check 'update: brings docs/decisions/project-template/README.md up to the target version' ($index.Contains('| [0013](0013-') -and $index.Contains('| [0014](0014-')) $detail
    Check 'update: lists the decision index as refreshed, not as a discarded local edit' (($r.Output -match '(?m)^Refreshed — .*\r?\n  docs/decisions/project-template/README\.md\r?$') -and -not $r.Output.Contains('Local edits discarded')) $detail
    Check 'update: says that refreshing the decision index discards its local edit' ((-not $index.Contains('Local note the refresh discards.')) -and $r.Output.Contains('a local edit to one is discarded, so make the change in a project file instead:')) $detail
    Check "update: leaves the project's own README.md untouched and shows the template's change to it" (((Get-FileHash -LiteralPath (Join-Path $path 'README.md')).Hash -eq $readmeHash) -and ($r.Output -match '(?m)^  README\.md:\r?$') -and $r.Output.Contains('+## Development and Tests')) $detail
}
finally { Pop-Location }

# A third project whose index already matches v0.2.0's: the refresh resets it to v0.1.0's and the update brings it back, so it is listed neither as refreshed nor as discarded (#432).
$currentIndex = [IO.File]::ReadAllText($nested)
$samePath = Join-Path $Work 'skip-same'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data 'project_name=Skip' --data stack=python --data 'workflow_tools=[claude]' $tpl $samePath | Out-Null
$sameNested = Join-Path $samePath 'docs/decisions/project-template/README.md'
[IO.File]::WriteAllText($sameNested, $currentIndex)
Push-Location $samePath
try {
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Render project-template v0.1.0'
    $r = Invoke-Update $null $samePath
    $detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
    Check 'update: lists an index that already matches the target version neither as refreshed nor as a discarded local edit (#432)' (($r.ExitCode -eq 0) -and $r.Output.Contains('Committed "Update from project-template v0.2.0"') -and ([IO.File]::ReadAllText($sameNested) -eq $currentIndex) -and $r.Output -notmatch '(?m)^Refreshed ' -and -not $r.Output.Contains('Local edits discarded')) $detail
}
finally { Pop-Location }

# A second project, renamed by its update to a name only v0.2.0 accepts: v0.1.0 refuses the -Data value, so the update
# renders v0.1.0 with the answers recorded before the update and still refreshes the index.
$renderPath = Join-Path $Work 'skip-render'
Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data 'project_name=Skip' --data stack=python --data 'workflow_tools=[claude]' $tpl $renderPath | Out-Null
$renderNested = Join-Path $renderPath 'docs/decisions/project-template/README.md'
[IO.File]::WriteAllText($renderNested, ([IO.File]::ReadAllText($renderNested) -replace '(?m)^\| \[0013\]\(.*\r?\n', ''))
[IO.File]::AppendAllText($renderNested, "Local note the refresh discards.`n")
Push-Location $renderPath
try {
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Render project-template v0.1.0'
    # The update, which may still stop on a conflict, renders v0.1.0 with the answers recorded before the update. What
    # is checked is the warning, the refreshed index without its local line, and the target version in
    # .copier-answers.yml.
    $r = Invoke-Update @{ project_name = 'Renamed' } $renderPath
    $index = [IO.File]::ReadAllText($renderNested)
    $detail = "exit $($r.ExitCode)`n$($r.Output.Trim())"
    $finished = (($r.ExitCode -eq 0 -and $r.Output.Contains('Committed "Update from project-template v0.2.0"')) -or ($r.ExitCode -eq 1 -and $r.Output.Contains('file(s) conflict'))) -and [bool](Select-String -LiteralPath (Join-Path $renderPath '.copier-answers.yml') -Pattern '^_commit: v0\.2\.0\s*$')
    # The fixture's v0.1.0 skips README.md by a name without a /, so changelog.d/README.md is stale as well.
    Check 'render fallback: warns that template v0.1.0 refused the -Data value and renders it with the answers recorded before the update' ($r.Output.Contains("Template v0.1.0 refused a value this run's -Data gives (project_name)") -and -not $r.Output.Contains("Copier couldn't render template v0.1.0") -and -not $r.Output.Contains('Skipped refreshing')) $detail
    Check 'render fallback: refreshes the stale index, dropping its local line, and still reaches v0.2.0' ((-not $index.Contains('Local note the refresh discards.')) -and $finished) $detail
}
finally { Pop-Location }
''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Update skip-pattern tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Update skip-pattern tests: PASSED'
exit 0
