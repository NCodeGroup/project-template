<#
.SYNOPSIS
    Update .NET libraries with their own .template\Update-Project.ps1: the license a NuGet package needs, a second
    NuGet publisher, an assembly version to keep and the contributions answer a project from before the question gets.

.DESCRIPTION
    Tests a committed, tagged (v0.1.0) snapshot of the current working tree in the work folder (-Work), without the
    license question's validator, so a library can have no license answer; v0.2.0 is the working tree's copier.yml.
    Renders three libraries (nuget_package) from v0.1.0 and updates each to v0.2.0:
      unlicensed     No license answer, and a release.yml beside a publish.yml without a workflow_dispatch trigger;
                     release.yml runs dotnet nuget push. The update stops before it changes anything, exits 1 and
                     prints the -Data that gives a license; with -Data @{ license = 'MIT' } it updates, warns that
                     both workflows publish, and warns that publish.yml has no workflow_dispatch trigger. Its publish.yml
                     also lacks the provenance and baseline jobs, so the update warns that publish.yml doesn't call the
                     release follow-ups.
      own-publisher  A release.yml that runs dotnet nuget push and no publish.yml, and a v2.3.0 tag on a commit
                     without build/ProjectTemplate.props. The update leaves publish.yml out and says so, without a
                     workflow_dispatch warning. It adds version.json at the patch after v2.3.0 (2.3.1), with the
                     assemblyVersion 2.3 (precision minor) that v2.3.0 shipped, and says so; v0.1.0 predates version.json.
                     Its release.yml has a shallow actions/checkout and builds with /p:Version, so the update names both,
                     which Nerdbank.GitVersioning breaks. It deletes release-provenance.yml and raise-baseline.yml,
                     records nuget_publisher in .copier-answers.yml and says so. Its AGENTS.md says release: tag+release,
                     so the update says release.yml has no workflow_dispatch trigger. It also has a CodeQL workflow of
                     its own, codeql-analysis.yml, on pull_request, and no codeql.yml: the update leaves codeql.yml out
                     and says so. Its dev container of its own is a root .devcontainer.json, without .devcontainer/: the
                     update leaves the template's two dev container files out and says so (ADR-0062).
      headerless     A C# file without the header .editorconfig sets, and one with it. Turning csharp_format on with
                     -Data counts the first, names it, and not the second.
      headerless-ordinary  The same two files, and an AGENTS.md that says release: none; an ordinary update prints no
                     header note, and names the change to - release: tag+release, and so does a second update,
                     already up to date.
      with-trigger   The template's own publish.yml, with its workflow_dispatch trigger. The update adds tag-release.yml
                     and prints no workflow_dispatch warning, and none for the release follow-ups, which that
                     publish.yml calls. It keeps release-provenance.yml and records no nuget_publisher.
                     Its AGENTS.md says release: tag+release, so it gets no release-line note. Without a CodeQL workflow
                     of its own, it keeps codeql.yml, and with the template's dev container, it leaves none of it out.
                     Its answers lack the contributions question, so the update records curated, a library's default,
                     never open, and says so; headerless-ordinary, which has the answer, gets no such note.
      chosen-open    A library without the contributions answer, updated with -Data @{ contributions = 'open' }: the
                     update records open and prints no contribution policy note.
      not-library    Three projects that aren't libraries, without the contributions answer or docs/replies.md, and with a
                     GitHub origin: the update records maintainers, the note names it, and, with a stand-in for gh, it asks
                     GitHub whether each is private and writes docs/replies.md: public for transparency when it answers
                     false, private when it answers true (not-library-private), and public with a Visibility: note naming
                     the file and gh's failure when it fails (not-library-unknown). It records no private_repository answer,
                     and chosen-open, whose policy is open, asks GitHub nothing. not-library-data, updated with
                     -Data @{ private_repository = $true }, says it is private and asks GitHub nothing; not-library-deleted,
                     whose docs/replies.md was committed and then deleted, keeps it deleted and asks GitHub nothing; and
                     library-maintainers, a library updated with -Data @{ contributions = 'maintainers' }, asks GitHub and
                     says it is private.
    Prints PASS or FAIL per check and exits 1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-library-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdateLibrary.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-library-test-$PID"))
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
# Render a library from v0.1.0 into the work folder; $Data adds Copier --data answers.
function New-Library([string]$Name, [string[]]$Data) {
    $folder = Join-Path $Work $Name
    $dataArgs = foreach ($d in $Data) { '--data', $d }
    Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data "project_name=Test $Name" --data stack=dotnet --data 'workflow_tools=[claude]' --data nuget_package=true @dataArgs $tpl $folder
    $folder
}
# Run a project's own update script with &, collecting its output and its exit code, or -1 when it throws.
function Invoke-Update([string]$Project, [hashtable]$Data = @{}) {
    $lines = [Collections.Generic.List[string]]::new()
    try { & (Join-Path $Project '.template\Update-Project.ps1') -Data $Data 2>&1 | ForEach-Object { $lines.Add("$_") }; $code = $LASTEXITCODE } catch { $lines.Add("THROWN: $_"); $code = -1 }
    [pscustomobject]@{ ExitCode = $code; Output = $lines -join "`n" }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
# A direct run keeps its Copier mirror in its own work folder, not in the user's cache; under tests\Invoke-AllTests.ps1 it keeps the runner's folder.
$copierCache = $env:COPIER_CACHE_DIR
if (-not $copierCache) { $env:COPIER_CACHE_DIR = Join-Path $Work 'copier-cache' }
$tpl = Join-Path $Work 'template-repo'
$repoRoot = Split-Path -Parent $PSScriptRoot
$validator = '(?m)^  validator: "\{% if \(nuget_package[^\n]*\n'
$null = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $tpl -BeforeCommit {
    $text = [IO.File]::ReadAllText((Join-Path (Get-Location) 'copier.yml'))
    if ($text -notmatch $validator) { throw "copier.yml has no license validator." }
    [IO.File]::WriteAllText((Join-Path (Get-Location) 'copier.yml'), [regex]::Replace($text, $validator, ''))
    # v0.1.0 predates version.json, so an update adds it.
    Remove-Item -LiteralPath (Join-Path (Get-Location) 'template/version.json')
}
Copy-Item -LiteralPath (Join-Path $repoRoot 'copier.yml') -Destination (Join-Path $tpl 'copier.yml') -Force
Copy-Item -LiteralPath (Join-Path $repoRoot 'template\version.json') -Destination (Join-Path $tpl 'template\') -Force
Push-Location $tpl
try { Invoke-Git add -A; Invoke-Git commit -q -m 'Require a license for a NuGet package, and version from version.json'; Invoke-Git tag v0.2.0 }
finally { Pop-Location }

$release = "name: release`non: release`njobs:`n  push:`n    runs-on: ubuntu-latest`n    steps:`n      - run: dotnet nuget push out/*.nupkg`n"

# unlicensed: no license answer, and a workflow of its own that publishes beside publish.yml.
$unlicensed = New-Library 'unlicensed' 'license='
Push-Location $unlicensed
try {
    [IO.File]::WriteAllText((Join-Path $unlicensed '.github/workflows/release.yml'), $release)
    $publishYml = Join-Path $unlicensed '.github/workflows/publish.yml'
    [IO.File]::WriteAllText($publishYml, [regex]::Replace([regex]::Replace([IO.File]::ReadAllText($publishYml), '(?m)^  workflow_dispatch:\r?\n(?:    .*\r?\n)*', '').Replace(' -p:PublicRelease=true', ''), '(?ms)^  provenance:\r?\n.*\z', ''))
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
    Check 'fixture: unlicensed has no license answer, and publish.yml' (-not (Select-String -LiteralPath .copier-answers.yml -Pattern '^license: *[^\s'']' -Quiet) -and (Test-Path -LiteralPath .github/workflows/publish.yml))
    $head = git rev-parse HEAD
    # The exit code of a run in its own process, and the message from a run with &, which PowerShell's error view doesn't wrap.
    $update = Join-Path $unlicensed '.template\Update-Project.ps1'
    $null = pwsh -NoProfile -NonInteractive -File $update 2>&1
    $code = $LASTEXITCODE
    $message = try { & $update | Out-Null; 'no stop' } catch { $_.Exception.Message }
    Check 'unlicensed: the update stops with exit code 1 and names the -Data that gives a license' ($code -eq 1 -and $message.Contains('A NuGet package needs a license') -and $message.Contains("-Data @{ license = '<SPDX expression, such as MIT or Apache-2.0>' }")) "exit=$code $message"
    Check 'unlicensed: the update changes nothing' (((git rev-parse HEAD) -eq $head) -and -not (git status --porcelain --untracked-files=all)) (git status --porcelain --untracked-files=all | Out-String)
    $result = Invoke-Update $unlicensed @{ license = 'MIT' }
    Check 'unlicensed: with -Data @{ license = ''MIT'' } the update commits v0.2.0 and records the license' ($result.ExitCode -eq 0 -and (git log -1 --format=%s) -eq 'Update from project-template v0.2.0' -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^license: MIT$' -Quiet) -and -not (git status --porcelain)) $result.Output
    Check 'unlicensed: the update warns that publish.yml and release.yml both push NuGet packages' ($result.Output.Contains('Both .github/workflows/publish.yml and .github/workflows/release.yml push NuGet packages') -and (Test-Path -LiteralPath .github/workflows/publish.yml)) $result.Output
    Check 'unlicensed: the update warns that publish.yml has no workflow_dispatch trigger' ($result.Output.Contains('.github/workflows/publish.yml has no workflow_dispatch trigger') -and (Test-Path -LiteralPath .github/workflows/tag-release.yml)) $result.Output
    Check 'unlicensed: the update warns that publish.yml packs without -p:PublicRelease=true' ($result.Output.Contains('.github/workflows/publish.yml packs without -p:PublicRelease=true')) $result.Output
    Check 'unlicensed: the update warns that publish.yml doesn''t call the release follow-ups' ($result.Output.Contains('.github/workflows/publish.yml doesn''t call .github/workflows/release-provenance.yml')) $result.Output
}
finally { Pop-Location }

# own-publisher: a release tagged on a commit without build/ProjectTemplate.props, and a workflow of its own that publishes, without publish.yml.
$ownPublisher = New-Library 'own-publisher' 'license=MIT'
Push-Location $ownPublisher
try {
    Invoke-Git init -q -b main; Invoke-Git commit -q --allow-empty -m 'Release 2.3.0'; Invoke-Git tag v2.3.0
    Remove-Item -LiteralPath .github/workflows/publish.yml
    [IO.File]::WriteAllText((Join-Path $ownPublisher '.github/workflows/release.yml'), "name: release`non: release`njobs:`n  push:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: actions/checkout@v4`n      - run: dotnet build --configuration Release /p:Version=`"`${BUILD_VERSION}`"`n      - run: dotnet nuget push out/*.nupkg`n")
    [IO.File]::WriteAllText((Join-Path $ownPublisher 'legacy.sln'), "Microsoft Visual Studio Solution File, Format Version 12.00`n")
    # A CodeQL workflow of its own, on pull_request, in place of the template's codeql.yml (the template's ADR-0047).
    Remove-Item -LiteralPath .github/workflows/codeql.yml
    [IO.File]::WriteAllText((Join-Path $ownPublisher '.github/workflows/codeql-analysis.yml'), "name: CodeQL`non:`n  pull_request:`njobs:`n  analyze:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: github/codeql-action/analyze@v4`n")
    # A dev container of its own, at the root, in place of the template's .devcontainer/ (the template's ADR-0062).
    Remove-Item -LiteralPath .devcontainer -Recurse -Force
    [IO.File]::WriteAllText((Join-Path $ownPublisher '.devcontainer.json'), "{ `"image`": `"mcr.microsoft.com/devcontainers/dotnet:10.0`" }`n")
    Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
    $result = Invoke-Update $ownPublisher
    Check 'own-publisher: the update names the stale legacy.sln and asks for a /plan-migration' ($result.ExitCode -eq 0 -and $result.Output.Contains('Stale NuGet logistics') -and $result.Output.Contains('legacy.sln is a .sln') -and ($result.Output -match '(?m)^\s*/plan-migration .*\bsolution\b|(?m)^\s*/plan-migration .*\bSolution\b')) $result.Output
    $versionJson = Get-Content -Raw -LiteralPath version.json | ConvertFrom-Json
    Check 'own-publisher: the update leaves publish.yml out beside release.yml, and says so' ($result.ExitCode -eq 0 -and -not (Test-Path -LiteralPath .github/workflows/publish.yml) -and $result.Output.Contains('Left out .github/workflows/publish.yml: .github/workflows/release.yml already push NuGet packages')) $result.Output
    Check 'own-publisher: the update leaves codeql.yml out beside its own CodeQL workflow, and says so' ($result.ExitCode -eq 0 -and -not (Test-Path -LiteralPath .github/workflows/codeql.yml) -and (Test-Path -LiteralPath .github/workflows/codeql-analysis.yml) -and $result.Output.Contains('Left out .github/workflows/codeql.yml: .github/workflows/codeql-analysis.yml already run CodeQL')) $result.Output
    Check 'own-publisher: the update leaves the template''s dev container out beside its own .devcontainer.json, and says so' ($result.ExitCode -eq 0 -and -not (Test-Path -LiteralPath .devcontainer/devcontainer.json) -and -not (Test-Path -LiteralPath .devcontainer/Dockerfile) -and (Test-Path -LiteralPath .devcontainer.json) -and $result.Output.Contains('Left out .devcontainer/devcontainer.json and .devcontainer/Dockerfile: the project''s own dev container, .devcontainer.json, stays as it is')) $result.Output
    Check 'own-publisher: without publish.yml, no workflow_dispatch warning' (-not $result.Output.Contains('.github/workflows/publish.yml has no workflow_dispatch trigger')) $result.Output
    Check 'own-publisher: with release: tag+release, the update says release.yml, its own publishing workflow, has no workflow_dispatch trigger' ($result.Output.Contains('.github/workflows/release.yml publishes this library''s NuGet packages (the nuget_publisher answer) and has no workflow_dispatch trigger')) $result.Output
    Check 'own-publisher: the update adds version.json at the patch after v2.3.0, with the AssemblyVersion v2.3.0 shipped, and says so' (($versionJson.version -eq '2.3.1') -and ($versionJson.assemblyVersion.version -eq '2.3') -and ($versionJson.assemblyVersion.precision -eq 'minor') -and $result.Output.Contains('Added version.json') -and $result.Output.Contains('the patch after v2.3.0') -and -not $result.Output.Contains('<PropertyGroup><AssemblyVersion>')) $result.Output
    Check 'own-publisher: the update names release.yml''s shallow checkout and its /p:Version, which Nerdbank.GitVersioning breaks' ($result.Output.Contains('.github/workflows/release.yml, job push: actions/checkout without fetch-depth: 0') -and $result.Output.Contains('.github/workflows/release.yml, job push: /p:Version="${BUILD_VERSION}"')) $result.Output
    Check 'own-publisher: the update deletes release-provenance.yml and raise-baseline.yml, records nuget_publisher and says so' (-not (Test-Path -LiteralPath .github/workflows/release-provenance.yml) -and -not (Test-Path -LiteralPath .github/workflows/raise-baseline.yml) -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^nuget_publisher: \.github/workflows/release\.yml\s*$' -Quiet) -and $result.Output.Contains('The update also leaves out release-provenance.yml and raise-baseline.yml')) $result.Output
}
finally { Pop-Location }

# headerless, headerless-ordinary: a C# file without the header .editorconfig sets, and one with it. Turning csharp_format on counts the first and names it; an ordinary update prints no note. headerless gets one update, since a second one at the same version stops with "Already up to date"; headerless-ordinary gets that second one, which still names the change to release: tag+release.
$headerless = New-Library 'headerless' 'license=MIT'
$plain = New-Library 'headerless-ordinary' 'license=MIT'
foreach ($fixture in $headerless, $plain) {
    Push-Location $fixture
    try {
        Invoke-Git init -q -b main
        $null = New-Item -ItemType Directory -Path src/Demo -Force
        [IO.File]::WriteAllText((Join-Path $fixture 'src/Demo/Plain.cs'), "namespace Demo;`n")
        if ($fixture -eq $headerless) {
            foreach ($n in 1..5) { [IO.File]::WriteAllText((Join-Path $fixture "src/Demo/Extra$n.cs"), "namespace Demo;`n") }
        }
        $editorconfig = [IO.File]::ReadAllText((Join-Path $fixture '.editorconfig'))
        if ($editorconfig -notmatch '(?m)^file_header_template\s*=\s*(.+?)\r?$') { throw "$fixture/.editorconfig has no file_header_template." }
        $header = (($Matches[1] -split '\\n') | ForEach-Object { "// $_" }) -join "`n"
        [IO.File]::WriteAllText((Join-Path $fixture 'src/Demo/Headed.cs'), "$header`nnamespace Demo;`n")
        # headerless-ordinary's AGENTS.md says release: none, so its update names the change to tag+release.
        if ($fixture -eq $plain) {
            $agentsFile = Join-Path $fixture 'AGENTS.md'
            [IO.File]::WriteAllText($agentsFile, ([IO.File]::ReadAllText($agentsFile) -replace '(?m)^- release: tag\+release(?=\r?$)', '- release: none'))
        }
        Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
        if ($fixture -eq $headerless) {
            $on = Invoke-Update $headerless @{ csharp_format = 'true' }
            Check 'headerless: turning csharp_format on counts six files and names five of them, then ", ..."' ($on.ExitCode -eq 0 -and $on.Output.Contains('csharp_format is on, and 6 C# files don''t start with the header') -and (@('Extra1','Extra2','Extra3','Extra4','Extra5','Plain') | Where-Object { $on.Output.Contains("src/Demo/$_.cs") }).Count -eq 5 -and $on.Output.Contains(', ...') -and -not $on.Output.Contains('Headed.cs')) $on.Output
        }
        else {
            $ordinary = Invoke-Update $plain
            Check 'headerless-ordinary: an ordinary update prints no header note' ($ordinary.ExitCode -eq 0 -and -not $ordinary.Output.Contains('csharp_format is on')) $ordinary.Output
            Check 'headerless-ordinary: a project that has a contributions answer keeps it, with no contribution policy note' ((Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions: curated$' -Quiet) -and -not $ordinary.Output.Contains('Contribution policy:')) $ordinary.Output
            Check 'headerless-ordinary: with release: none, the update names the change to release: tag+release' ($ordinary.Output.Contains("AGENTS.md's Landing section says release: none,") -and $ordinary.Output.Contains("`n  - release: tag+release")) $ordinary.Output
            # A second update finds nothing to change, and still names the change, as the license warning does.
            $again = Invoke-Update $plain
            Check 'headerless-ordinary: an update that is already up to date still names the change to release: tag+release' ($again.ExitCode -eq 0 -and $again.Output.Contains('Already up to date') -and $again.Output.Contains("AGENTS.md's Landing section says release: none,")) $again.Output
        }
    }
    finally { Pop-Location }
}

# with-trigger: the template's publish.yml keeps its workflow_dispatch trigger, so no publish.yml warning; its Directory.Build.props references Nerdbank.GitVersioning and sets AssemblyVersion, which the update warns about.
$withTrigger = New-Library 'with-trigger' 'license=MIT'
Push-Location $withTrigger
try {
    $buildProps = Join-Path $withTrigger 'Directory.Build.props'
    [IO.File]::WriteAllText($buildProps, [IO.File]::ReadAllText($buildProps).Replace('</Project>', '<PropertyGroup><AssemblyVersion>1.2.0.0</AssemblyVersion></PropertyGroup><ItemGroup><PackageReference Include="Nerdbank.GitVersioning" PrivateAssets="all" /></ItemGroup></Project>'))
    # A library from before the contributions question: its answers lack it, so the update records a default (ADR-0052, fourth decision).
    $answersFile = Join-Path $withTrigger '.copier-answers.yml'
    [IO.File]::WriteAllText($answersFile, ([IO.File]::ReadAllText($answersFile) -replace '(?m)^contributions:[^\n]*\n', ''))
    Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
    Check 'fixture: with-trigger has no contributions answer' (-not (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions:' -Quiet))
    $result = Invoke-Update $withTrigger
    Check 'with-trigger: a library without a contributions answer records curated, never open, and the update says which default it took and how to choose another, and that only an open project uses the community labels' ($result.ExitCode -eq 0 -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions: curated$' -Quiet) -and $result.Output.Contains('Contribution policy: the project had no contributions answer, so the update recorded the default, curated (issues and discussion are welcome, code by invitation). The default is never open') -and ($result.Output -replace '\s+', ' ').Contains('Only an open project labels issues good first issue or help wanted, which offer them to anyone: remove those labels from the open issues, or choose open. A curated project invites a pull request in a comment on its issue (the template''s ADR-0059).') -and $result.Output.Contains(".\.template\Update-Project.ps1 -Data @{ contributions = '<open|curated|maintainers>' }")) $result.Output
    Check 'with-trigger: a publish.yml with workflow_dispatch gets no warning' ($result.ExitCode -eq 0 -and (Test-Path -LiteralPath .github/workflows/publish.yml) -and (Test-Path -LiteralPath .github/workflows/tag-release.yml) -and -not $result.Output.Contains('has no workflow_dispatch trigger')) $result.Output
    Check 'with-trigger: the template''s publish.yml, which calls the release follow-ups, gets no such warning' ($result.ExitCode -eq 0 -and -not $result.Output.Contains('.github/workflows/publish.yml doesn''t call')) $result.Output
    Check 'with-trigger: a library with no stale file gets no stale NuGet logistics block' ($result.ExitCode -eq 0 -and -not $result.Output.Contains('Stale NuGet logistics')) $result.Output
    Check 'with-trigger: the update adds version.json, has no PublicRelease warning, and names the file that references Nerdbank.GitVersioning' ($result.Output.Contains('Added version.json') -and $result.Output.Contains('Its version is 0.1.0') -and -not $result.Output.Contains('packs without -p:PublicRelease=true') -and $result.Output.Contains('These files reference Nerdbank.GitVersioning') -and $result.Output.Contains('which build/ProjectTemplate.props references too, as a library''s does once version.json exists') -and $result.Output.Contains('Directory.Build.props')) $result.Output
    Check 'with-trigger: the update says to delete the AssemblyVersion that Directory.Build.props sets' ($result.Output.Contains('Directory.Build.props sets AssemblyVersion') -and $result.Output.Contains('delete it from Directory.Build.props')) $result.Output
    Check 'with-trigger: a library that publishes through publish.yml keeps the release follow-ups and records no nuget_publisher' ((Test-Path -LiteralPath .github/workflows/release-provenance.yml) -and -not (Select-String -LiteralPath .copier-answers.yml -Pattern '^nuget_publisher:' -Quiet)) $result.Output
    Check 'with-trigger: with release: tag+release, no release-line note' ($result.ExitCode -eq 0 -and -not $result.Output.Contains("AGENTS.md's Landing section says release:")) $result.Output
    Check 'with-trigger: without a CodeQL workflow of its own, the update keeps codeql.yml' ((Test-Path -LiteralPath .github/workflows/codeql.yml) -and -not $result.Output.Contains('Left out .github/workflows/codeql.yml')) $result.Output
    Check 'with-trigger: with the template''s dev container, the update leaves nothing of it out' ((Test-Path -LiteralPath .devcontainer/devcontainer.json) -and (Test-Path -LiteralPath .devcontainer/Dockerfile) -and -not $result.Output.Contains('Left out .devcontainer/')) $result.Output
}
finally { Pop-Location }

# chosen-open, not-library: more projects from before the contributions question. The update records the answer
# -Data gives, open, without the note, and a project that isn't a library takes maintainers, which the note names.
# The three that aren't libraries lack docs/replies.md, which the update writes, so it asks GitHub, here a stand-in
# for gh, whether the repository is private: not-library answers false, not-library-private true, and
# not-library-unknown fails (the template's ADR-0052). not-library-data answers private_repository with -Data, so the update
# asks nothing; not-library-deleted deleted its docs/replies.md, which stays deleted, so the update asks nothing; and
# library-maintainers, a library whose -Data answers contributions maintainers, asks GitHub, which answers true.
$chosenOpen = New-Library 'chosen-open' 'license=MIT'
$notLibraries = foreach ($name in 'not-library', 'not-library-private', 'not-library-unknown', 'not-library-data', 'not-library-deleted') {
    $folder = Join-Path $Work $name
    Invoke-Copier copy --defaults --quiet --vcs-ref v0.1.0 --data "project_name=Test $name" --data stack=dotnet --data 'workflow_tools=[claude]' --data nuget_package=false --data license=MIT $tpl $folder
    $folder
}
$notLibraries += New-Library 'library-maintainers' 'license=MIT'
$ghBin = Join-Path $Work 'gh-bin'
$ghCalls = Join-Path $Work 'gh-calls.log'
New-Item -ItemType Directory -Force $ghBin | Out-Null
[IO.File]::WriteAllText((Join-Path $ghBin 'gh.ps1'), @'
Add-Content -LiteralPath $env:UPDATE_LIBRARY_GH_CALLS -Value ($args -join ' ')
if ($env:UPDATE_LIBRARY_GH -eq 'fail') { [Console]::Error.WriteLine('gh: Not Found (HTTP 404)'); exit 1 }
$env:UPDATE_LIBRARY_GH
exit 0
'@)
$ghSaved = @{}
foreach ($savedName in 'PATH', 'UPDATE_LIBRARY_GH', 'UPDATE_LIBRARY_GH_CALLS') { $ghSaved[$savedName] = [Environment]::GetEnvironmentVariable($savedName) }
$env:PATH = $ghBin + [IO.Path]::PathSeparator + $env:PATH
$env:UPDATE_LIBRARY_GH_CALLS = $ghCalls
$ghAnswers = @{ 'not-library' = 'false'; 'not-library-private' = 'true'; 'not-library-unknown' = 'fail'; 'not-library-data' = 'false'; 'not-library-deleted' = 'true'; 'library-maintainers' = 'true' }
$updateData = @{ 'not-library-data' = @{ private_repository = $true }; 'library-maintainers' = @{ contributions = 'maintainers' } }
try {
    foreach ($fixture in @($chosenOpen) + $notLibraries) {
        $fixtureName = Split-Path -Leaf $fixture
        Push-Location $fixture
        try {
            $answersFile = Join-Path $fixture '.copier-answers.yml'
            [IO.File]::WriteAllText($answersFile, ([IO.File]::ReadAllText($answersFile) -replace '(?m)^contributions:[^\n]*\n', ''))
            if ($fixture -ne $chosenOpen -and $fixtureName -ne 'not-library-deleted') { Remove-Item -LiteralPath (Join-Path $fixture 'docs/replies.md') }
            Invoke-Git init -q -b main; Invoke-Git add -A; Invoke-Git commit -q -m 'Create project'
            if ($fixtureName -eq 'not-library-deleted') { Invoke-Git rm -q docs/replies.md; Invoke-Git commit -q -m 'Delete replies' }
            if ($fixture -ne $chosenOpen) { Invoke-Git remote add origin "https://github.com/example/$fixtureName.git" }
            Check "fixture: $fixtureName has no contributions answer" (-not (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions:' -Quiet))
            if ($fixture -eq $chosenOpen) {
                $result = Invoke-Update $chosenOpen @{ contributions = 'open' }
                Check 'chosen-open: an answer -Data gives is recorded as it is, open, with no contribution policy note' ($result.ExitCode -eq 0 -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions: open$' -Quiet) -and -not $result.Output.Contains('Contribution policy:')) $result.Output
                Check 'chosen-open: an open project asks GitHub nothing' (-not (Test-Path -LiteralPath $ghCalls)) "$(if (Test-Path -LiteralPath $ghCalls) { Get-Content -Raw -LiteralPath $ghCalls })"
                continue
            }
            $env:UPDATE_LIBRARY_GH = $ghAnswers[$fixtureName]
            if (Test-Path -LiteralPath $ghCalls) { Remove-Item -LiteralPath $ghCalls -Force }
            $fixtureData = if ($updateData.ContainsKey($fixtureName)) { $updateData[$fixtureName] } else { @{} }
            $result = Invoke-Update $fixture $fixtureData
            $replies = if (Test-Path -LiteralPath docs/replies.md) { Get-Content -Raw -LiteralPath docs/replies.md } else { '' }
            $calls = if (Test-Path -LiteralPath $ghCalls) { (Get-Content -Raw -LiteralPath $ghCalls).Trim() } else { '' }
            $flat = $result.Output -replace '\s+', ' '
            if ($fixtureName -eq 'not-library-data') {
                Check 'not-library-data: -Data answers private_repository, so docs/replies.md says the repository is private, GitHub is asked nothing and no note is printed' ($result.ExitCode -eq 0 -and $replies.Contains('This repository is private and') -and -not $calls -and -not $flat.Contains('Visibility:')) "calls=$calls | $replies | $($result.Output)"
                continue
            }
            if ($fixtureName -eq 'not-library-deleted') {
                Check 'not-library-deleted: a docs/replies.md the project deleted stays deleted, and GitHub is asked nothing' ($result.ExitCode -eq 0 -and -not (Test-Path -LiteralPath docs/replies.md) -and -not $calls -and -not $flat.Contains('Visibility:')) "calls=$calls | $($result.Output)"
                continue
            }
            if ($fixtureName -eq 'library-maintainers') {
                Check 'library-maintainers: -Data''s contributions maintainers wins over a library''s curated default, so the update asks GitHub and docs/replies.md says the repository is private' ($result.ExitCode -eq 0 -and $calls -ceq 'api repos/example/library-maintainers --jq .private' -and $replies.Contains('This repository is private and') -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions: maintainers$' -Quiet)) "calls=$calls | $replies | $($result.Output)"
                continue
            }
            Check "${fixtureName}: a project that isn't a library records maintainers, and the note names it and the community labels" ($result.ExitCode -eq 0 -and (Select-String -LiteralPath .copier-answers.yml -Pattern '^contributions: maintainers$' -Quiet) -and $flat.Contains('Contribution policy: the project had no contributions answer, so the update recorded the default, maintainers (no outside contributions). The default is never open') -and $flat.Contains('Only an open project labels issues good first issue or help wanted, which offer them to anyone: remove those labels from the open issues, or choose open. A curated project invites a pull request in a comment on its issue (the template''s ADR-0059).')) $result.Output
            Check "${fixtureName}: the update asks GitHub whether the repository is private, since it writes docs/replies.md, and records no private_repository answer" ($calls -ceq "api repos/example/$fixtureName --jq .private" -and -not (Select-String -LiteralPath .copier-answers.yml -Pattern '^private_repository:' -Quiet)) "calls=$calls"
            if ($fixtureName -eq 'not-library-private') {
                Check 'not-library-private: GitHub answers private, so docs/replies.md says the repository is private' ($replies.Contains('This repository is private and') -and -not $replies.Contains('public for transparency') -and -not $flat.Contains('Visibility:')) "$replies | $($result.Output)"
            }
            elseif ($fixtureName -eq 'not-library') {
                Check 'not-library: GitHub answers public, so docs/replies.md says the repository is public for transparency, with no note' ($replies.Contains('This repository is public for transparency and') -and -not $flat.Contains('Visibility:')) "$replies | $($result.Output)"
            }
            else {
                Check 'not-library-unknown: GitHub can''t say, so docs/replies.md keeps the public wording, and the note names it and gh''s failure' ($replies.Contains('This repository is public for transparency and') -and $flat.Contains('Visibility: GitHub couldn''t say whether this repository is private (gh api repos/example/not-library-unknown --jq .private failed') -and $flat.Contains('"public for transparency": docs/replies.md.')) "$replies | $($result.Output)"
            }
        }
        finally { Pop-Location }
    }
}
finally {
    foreach ($savedName in $ghSaved.Keys) { [Environment]::SetEnvironmentVariable($savedName, $ghSaved[$savedName]) }
}

''
$env:COPIER_CACHE_DIR = $copierCache
if ($failures.Count) { "Kept the work folder: $Work"; "Library update tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Library update tests: PASSED'
exit 0
