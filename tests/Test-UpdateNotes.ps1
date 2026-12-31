<#
.SYNOPSIS
    Test what .template\Update-Project.ps1 adds to an update: the opt-in answers it gives an existing project, and the
    notes it prints.

.DESCRIPTION
    Needs no template snapshot, Copier or network. Prints PASS or FAIL per check and exits 1 on any failure (ADR-0024).
      opt-in    Invoke-TemplateRender, with a stand-in Copier that records its arguments, passes <answer>=false for
                each opt-in answer the answers file lacks and -Data doesn't set, and nothing for one it has.
      render-fallback Invoke-TemplateRender, with a stand-in Copier that refuses a -Data value, renders the version
                again with the answers recorded before the update, without that value and keeping the update's own
                answers, and says so in one warning; it renders again only when -Data gave a value.
      adopt     Get-AdoptionAnswers answers node_lint = $false for a Node.js repository, and coverage_gate = $false
                and file_headers = $false for every repository.
      ci-call   Get-CiCallNote says to add workflow_call to ci.yml when tag-release.yml calls it and it lacks the
                 trigger, and says nothing when it has the trigger or the project has no tag-release.yml;
                tools\adopt\Adoption.psm1's copy prints the same.
      ci-job    Get-CiJobNote says to rename the job that builds and tests to build-and-test, the check the merge gate
                requires, and to require the new name before merging the rename, when ci.yml defines no job of that
                id or name, and says nothing when it does or without ci.yml; tools\adopt\Adoption.psm1's copy prints
                the same.
      release-follower Get-ReleaseFollowerNote names each workflow other than tag-release.yml that follows it through
                workflow_run and never names its Tag and publish job, and says nothing for one that reads the job, one
                that follows another workflow or a project without tag-release.yml.
      release-line-docs Get-ReleaseLineDocNote names GOVERNANCE.md and docs/assurance-case.md, with the sentence to
                change, when beside publish.yml they still say a package publishes only from a commit the default
                branch holds, also across a line break, and says nothing for the protected-release-line sentences or a
                project without publish.yml.
      ci-perms  Get-CiPermissionNote names each job of ci.yml, or its top-level permissions, that asks for more than
                contents: read when tag-release.yml calls it, and says nothing for contents: read, none or no tag-release.yml;
                tools\adopt\Adoption.psm1's copy prints the same.
      called-perms The update's permission notes name each job that calls a workflow of its own repository and grants
                less than a job of that workflow asks for, such as a .NET library's publish.yml without the
                pull-requests: read that raise-baseline.yml asks for, and say nothing for the template's own
                publish.yml, a caller whose workflow-level permissions grant enough, a caller that sets no permissions
                or tag-release.yml's call of ci.yml, which ci-perms covers.
                They read workflows with LF or CRLF line endings alike.
      gitversioning Get-GitVersioningWorkflowNote names each job of a workflow other than publish.yml that builds,
                packs, tests without --no-build or pushes packages with an actions/checkout step without
                fetch-depth: 0 or with a -p:Version argument when version.json exists, and says nothing for a checkout
                whose folder holds no build step's working directory (its working-directory:, else the job's
                defaults:, else the workflow's; a path: or working-directory: may be quoted or start with ./ or
                ${{ github.workspace }}/), for full history, a flow mapping, --no-build, a job that doesn't build,
                publish.yml or a project without version.json.
                tools\adopt\Adoption.psm1's copy prints the same.
      gitversioning-reference Get-GitVersioningReference names the files that reference Nerdbank.GitVersioning
                themselves only when build/ProjectTemplate.props references it too, as a library's does, and nothing
                when build/ProjectTemplate.props doesn't reference it or is missing.
                tools\adopt\Adoption.psm1's Remove-GitVersioningReference drops the same files.
      publisher Get-NuGetPublisherAnswer names the workflows other than publish.yml that run nuget push, joined with
                ", ", when the library has no publish.yml, and is blank beside a publish.yml, without such a workflow or
                without .github/workflows.
      codeql-workflow Get-CodeQLWorkflow names the workflows other than codeql.yml that run on pull_request and use github/codeql-action/analyze@ on a line that isn't a comment, with LF or CRLF line endings, and nothing for codeql.yml alone, a comment, upload-sarif, a workflow that runs only on push or a schedule, one on pull_request_target or no .github/workflows; tools\adopt\Adoption.psm1's copy names the same.
                Neither names one whose analyze steps all upload nothing, and Test-CodeQLUpload, which reads that, is
                the same in the four scripts that hold it.
      devcontainer Get-DevContainerLeftOut names the project's dev container configurations, .devcontainer.json and
                each devcontainer.json in .devcontainer/ or a folder of it, and, beside one, the template's two dev container
                files the project lacks and didn't delete; nothing without a configuration, beside the template's two files or
                for a deleted Dockerfile. tools\adopt\Adoption.psm1's copy gives the same.
      devcontainer-note Get-DevContainerNote prints the paragraph that points README.md to the dev container when the
                update adds .devcontainer/devcontainer.json and README.md is missing or doesn't name .devcontainer, and
                nothing when README.md names it, the file is modified or another file is added.
      powershell-floor-note Get-PowerShellFloorNote names CONTRIBUTING.md, AGENTS.md and README.md, with each line that
                says PowerShell 7 alone, in the template's words or their own, also across a line break or with CRLF, and
                nothing once they name 7.6 or later, for a line that names the dev container, or without them.
      changelog-entries-note Get-ChangelogEntriesNote prints the paragraph that says plans now write changelog.d/ entry
                files, citing ADR-0081, when the update adds changelog.d/README.md, and nothing when the file is
                modified or another file is added, and, under release: none or without AGENTS.md, how to fold and
                release by hand. It also names the project's own scripts and workflows that read
                [Unreleased], leaving out .template/, the template's files and Markdown.
      command-parts-note Get-CommandPartsNote names the project's own files that name .claude/commands and not
                .claude/command-parts, leaving out .template/, the template's files and Markdown, and nothing without
                the parts' folder.
      release-policy Get-ReleasePolicyAnswer reads the release line of AGENTS.md's Landing section, with or without
                double quotes, none without the line or outside that section, and nothing for a value
                .template\Publish-Release.ps1 refuses or without AGENTS.md. tools\adopt\Adoption.psm1's copy answers the same.
      pre-release-answer Get-PreReleaseAnswer reads the last pre-release line of AGENTS.md's Landing section, in
                backticks or double quotes and by its first word, with LF or CRLF line endings: untracked only when it
                says untracked, else tracked, also without the line, outside that section or without AGENTS.md. It is
                the only reader of that line in .template\Update-Project.ps1 and in tools\adopt\Adoption.psm1, whose
                copy is the same and answers the same.
      publisher-dispatch Get-PublisherDispatchNote names each workflow the nuget_publisher answer names that has no workflow_dispatch trigger, in a block or a flow sequence, or doesn't exist, when AGENTS.md says release: tag+release and tag-release.yml exists, and nothing with release: none or without the answer.
      release-workflows Get-ReleaseWorkflowNote names each workflow the container_release_workflows answer names that doesn't exist, or has no workflow_dispatch trigger or no tag input, and nothing without the answer or for a good workflow; Update-Project.ps1's Test-DispatchTagInput is Publish-Release.ps1's, character for character.
      release-note Get-ReleasePolicyNote names the change to - release: tag+release for a .NET library on GitHub, or a project with the container_dockerfile answer, whose AGENTS.md says release: none or tag or has no release line, citing ADR-0071 and publish-image.yml for an image and ADR-0137 only for a library, in one note for a library that also builds an image, and, for an image under release: none without publish-image.yml, saying the template renders none until the line says tag+release and an update adds it (ADR-0074), the same for a project whose helm_chart answer names charts and publish-chart.yml (ADR-0076, with its own noun and workflow in a note that also covers an image), and nothing with tag+release, without nuget_package or container_dockerfile, without tag-release.yml, under release: tag without publish-image.yml, or with a nuget_publisher workflow or publish-image.yml that has no workflow_dispatch trigger or, under release: tag, doesn't exist.
      publish-dispatch The condition of the publish.yml workflow_dispatch warning, in Update-Project.ps1 and in Adopt-Project.ps1, holds for a publish.yml without the trigger and not for one with it, in a block or a flow sequence, and the two agree.
      badge     Get-BadgeReminder prints the badge line to add when best_practices_project is set and README.md lacks
                the badge, and nothing when README.md has it or the answer is unset.
      code-review Get-CodeReviewNote names a code-review.yml that pins NCodeGroup/code-review before v1.5.0, passes
                no approve: true or passes it without approver-private-key, and an AGENTS.md Landing section that
                doesn't say draft: yes, unless it says merge: auto, tells what to do about each of those alone,
                without naming ADR-0009's cooldown, and says nothing
                for a current setup, a pin whose version is in other Unicode digits, or a project without
                code-review.yml. Against a stand-in for gh, it says nothing where GitHub refuses the origin's
                rulesets with HTTP 403 and asks for an upgrade, asks GitHub nothing when the setup is complete, and
                names what is missing for any other answer, no answer, no repository or no gh; its Invoke-HostApi is
                workflow/Get-PlanState.ps1's, character for character.
      codeql    Get-CodeQLWorkflowNote names codeql.yml, the languages, the gh api command that turns the default setup
                off for the origin's repository, or <owner>/<name>, before the merge, the re-run, the baseline command
                tools/Set-RepositoryBaseline.ps1 -Repo with that same <owner>/<name> and no -Owner, and 'Enabled with
                advanced setup allowed' when the update adds codeql.yml, and says nothing when it modifies it or adds
                another file.
      codeql-visibility Get-CodeQLVisibilityNote names the template's change when the project's codeql.yml has
                no condition that skips the Analyze jobs, unless GitHub says the repository is public, and nothing
                for the template's codeql.yml, a public repository or without codeql.yml.
      immutable Get-ImmutableReleaseNote says to delete or leave out SECURITY.md's "Releases are immutable" paragraph
                when a workflow runs on a release event or uploads release assets, or .copier-answers.yml answers
                mutable_releases: true, and nothing otherwise, such as for an upload named only in a comment line, a
                workflow that attaches files to a draft release before it publishes it, or answers without
                mutable_releases; the answer gives the note without a .github/workflows folder.
      github-repository Get-GitHubRepository in Update-Project.ps1 and tools\adopt\Adoption.psm1's copy give the same
                Owner/Name for the same addresses, https with or without credentials or .git, scp-style SSH and ssh://, and
                nothing for another host, a host in other letter case, a name with a space, a deeper path or a second line;
                the two functions are character for character the same.
      default-branch Get-DefaultBranch in Update-Project.ps1 and tools\adopt\Adoption.psm1's copy give master and main for
                clones whose origin's HEAD is master or main, and nothing without origin/HEAD or for a branch name with
                a /; the two functions are character for character the same.
      visibility Get-RepositoryVisibility in Update-Project.ps1 and tools\adopt\Adoption.psm1's copy, against a stand-in
                for gh, read true as private and false as public, also when gh warns on stderr, and give no answer, with
                the reason, for another answer, a failed gh, with its stderr line, a blank repository and no gh; Get-VisibilityNote names the files and the reason, and
                both functions are character for character the same in the two files.
      copies    Get-WorkflowEvents and Test-ReleaseAssetWorkflow in Update-Project.ps1 are character for character
                the ones in tools/Set-RepositoryBaseline.ps1, and Adopt-Project.ps1's copies of those,
                Get-ImmutableReleaseNote, Get-PublisherDispatchNote, Get-ReleasePolicyNote, Get-CodeQLWorkflowNote and
                Get-DevContainerNote are the ones in Update-Project.ps1.
      kept-edit Test-EditKept is true when the update keeps every line the project changed in a template-owned file:
                each line the project adds to the current version's render is in the file the update leaves at least
                as often as in the project's copy, such as a pin the new version also bumps beside changes of its own,
                and a line the project deletes is there no more often than in that copy, such as a deleted line the
                update also deletes. It is false when an added line is there fewer times, such as an added } or blank
                line the update drops that also appears elsewhere, when a deleted line is brought back, for a binary
                file, and when the project's copy changes no line.
      newer-pin Restore-NewerPin writes back each action pin the project moved past the target's pin of the same action,
                every line of it, keeping CR LF, and returns the file, action and both versions, in the order the file
                pins them, also for two actions in one file; it changes nothing when the target pins as new or newer,
                the project moved the pin back, pins the action to two SHAs, pins another action, writes the version in
                other Unicode digits, or Git lists the file as conflicted; it throws, naming the file, when Git can't
                read the project's changes; Test-EditKept then finds the edit kept.
      newest-tag Get-NewestTag picks the newest version tag and ignores a tag in other Unicode digits.
      package-license The update, run offline against a template clone without tags, takes a blank license answer from package_license, says so and goes on to read the template's tags; without package_license it still stops on the license, and -Data's license wins.
      template-clone The update, run offline from the folder that holds a tagged template clone, reads a relative
                -TemplateClone from that folder, as it reads an absolute one, and stops, naming -TemplateClone, for
                one that names no folder.

      held-hunks Get-UnheldHunk leaves out a hunk of the template's change the project's file already has, marks one
                whose change the file holds, by a count of its lines, in another order or place, and gives any other
                as it is.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-update-notes-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-UpdateNotes.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-update-notes-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

# opt-in: Invoke-TemplateRender with a stand-in Copier that records its arguments.
$optIns = 'csharp_format', 'node_lint', 'coverage_gate', 'file_headers'
$optInRender = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'ConvertTo-CopierValue', 'Get-PreReleaseAnswer', 'Get-Answer', 'Get-OptInData', 'Get-LicenseData', 'Invoke-TemplateRender') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $recorded = [Collections.Generic.List[string]]::new()
    function Invoke-Copier { $recorded.Clear(); foreach ($a in $args) { $recorded.Add("$a") } }
    # Set-Variable: only the loaded functions read TemplateClone, Data and project, which the script analyzer can't see.
    Set-Variable -Name TemplateClone -Value (Join-Path $Work 'template-repo')
    $allTrue = (($optIns | ForEach-Object { "${_}: true" }) -join "`n") + "`n"
    $cases = [ordered]@{
        'lacking'  = @{ Answers = "stack: node`n"; Data = @{}; Want = ($optIns | ForEach-Object { "$_=false" }) }
        'recorded' = @{ Answers = "stack: node`n$allTrue"; Data = @{}; Want = @() }
        'data-on'  = @{ Answers = "stack: node`n"; Data = @{ node_lint = $true }; Want = ($optIns | ForEach-Object { if ($_ -eq 'node_lint') { "$_=True" } else { "$_=false" } }) }
    }
    foreach ($name in $cases.Keys) {
        $folder = Join-Path $Work "render-$name"
        $null = New-Item -ItemType Directory -Path $folder -Force
        Set-Variable -Name project -Value $folder
        Set-Variable -Name Data -Value $cases[$name].Data
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $cases[$name].Answers)
        Push-Location $folder
        try { $null = Invoke-TemplateRender v0.1.0 (Join-Path $folder 'out') }
        finally { Pop-Location }
        $got = (@($recorded | Where-Object { $_ -match "^($($optIns -join '|'))=" }) | Sort-Object) -join ','
        $want = (@($cases[$name].Want) | Sort-Object) -join ','
        Check "opt-in: $name" ($got -eq $want) "got [$got], want [$want]"
    }
}
$optInRender

# render-fallback: Invoke-TemplateRender with a stand-in Copier that refuses a -Data value an older version doesn't
# take.
$renderFallback = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'ConvertTo-CopierValue', 'Get-PreReleaseAnswer', 'Get-Answer', 'Get-OptInData', 'Get-LicenseData', 'Invoke-TemplateRender') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    # Set-Variable: only the loaded functions read TemplateClone, Data, project, requestedData and answersBefore,
    # which the script analyzer can't see.
    Set-Variable -Name TemplateClone -Value (Join-Path $Work 'template-repo')
    $calls = [Collections.Generic.List[string]]::new()
    function Invoke-Copier { $calls.Add(@($args | ForEach-Object { "$_" }) -join '|'); if ($refuse -eq 'all' -or ($refuse -eq 'list' -and $args -contains 'helm_chart=charts/a, charts/b')) { throw 'copier copy exited with code 1.' } }
    $cases = [ordered]@{
        'refused'       = @{ Data = @{ helm_chart = 'charts/a, charts/b'; repository = 'o/r' }; Requested = @('helm_chart'); Refuse = 'list' }
        'refused-again' = @{ Data = @{ helm_chart = 'charts/a, charts/b'; repository = 'o/r' }; Requested = @('helm_chart'); Refuse = 'all' }
        'no-data'       = @{ Data = @{}; Requested = @(); Refuse = 'all' }
        'accepted'      = @{ Data = @{ helm_chart = 'charts/a' }; Requested = @('helm_chart'); Refuse = 'list' }
        'target'        = @{ Data = @{ helm_chart = 'charts/a, charts/b'; repository = 'o/r' }; Requested = @('helm_chart'); Refuse = 'list' }
    }
    foreach ($name in $cases.Keys) {
        $folder = Join-Path $Work "render-fallback-$name"
        $null = New-Item -ItemType Directory -Path $folder -Force
        $answersBefore = Join-Path $folder 'answers-before.yml'
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), "helm_chart: charts/a, charts/b`n")
        [IO.File]::WriteAllText($answersBefore, "helm_chart: charts/a`n")
        Set-Variable -Name project -Value $folder
        Set-Variable -Name Data -Value $cases[$name].Data
        Set-Variable -Name requestedData -Value $cases[$name].Requested
        Set-Variable -Name answersBefore -Value $answersBefore
        $refuse = $cases[$name].Refuse
        $calls.Clear()
        $fallbackArgs = if ($name -eq 'target') { @{} } else { @{ AllowAnswerFallback = $true } }
        Push-Location $folder
        try { $out = @(Invoke-TemplateRender v0.160.0 (Join-Path $folder 'out') @fallbackArgs 3>&1) }
        finally { Pop-Location }
        $ok = @($out | Where-Object { $_ -is [bool] })
        $warn = @($out | Where-Object { $_ -is [Management.Automation.WarningRecord] } | ForEach-Object Message) -join "`n"
        $detail = "ok [$($ok -join ',')], calls [$($calls -join ' ;; ')], warning [$warn]"
        switch ($name) {
            'refused' {
                Check "render-fallback: refused: an older version that refuses a -Data value renders again with the answers recorded before the update, without that value, keeping the update's own answers, and says so in one warning" ($ok.Count -eq 1 -and $ok[0] -eq $true -and $calls.Count -eq 2 -and $calls[1].Contains("--data-file|$answersBefore") -and -not $calls[1].Contains('helm_chart=') -and $calls[1].Contains('repository=o/r') -and $warn.Contains('helm_chart') -and $warn.Contains('recorded before the update') -and -not $warn.Contains('copier copy exited')) $detail
            }
            'refused-again' {
                Check "render-fallback: refused-again: when the second render fails too, the render is false with the first failure's warning" ($ok[0] -eq $false -and $calls.Count -eq 2 -and $warn.StartsWith("Copier couldn't render template v0.160.0 with this project's answers")) $detail
            }
            'no-data' {
                Check "render-fallback: no-data: a render that fails without -Data's answers isn't tried again" ($ok[0] -eq $false -and $calls.Count -eq 1) $detail
            }
            'accepted' {
                Check "render-fallback: accepted: a render that succeeds runs once, with no warning" ($ok[0] -eq $true -and $calls.Count -eq 1 -and -not $warn) $detail
            }
            'target' {
                Check "render-fallback: target: without -AllowAnswerFallback, as the target version's render calls it, a refused -Data value fails the render with no second try" ($ok[0] -eq $false -and $calls.Count -eq 1 -and $warn.StartsWith("Copier couldn't render template v0.160.0")) $detail
            }
        }
    }
}
$renderFallback

# adopt: a Node.js repository is adopted with node_lint off, and every repository with coverage_gate off.
Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
$adoptNode = Join-Path $Work 'adopt-node'
New-Item -ItemType Directory -Force $adoptNode | Out-Null
[IO.File]::WriteAllText((Join-Path $adoptNode 'package.json'), '{"name":"adopt-node","scripts":{"test":"node --test"}}', [Text.UTF8Encoding]::new($false))
$adoptAnswers = Get-AdoptionAnswers $adoptNode
Check 'adopt: a Node.js repository is adopted with node_lint off' ($adoptAnswers.node_lint -eq $false) ($adoptAnswers | ConvertTo-Json -Compress)
Check 'adopt: a Node.js repository is adopted with coverage_gate off' ($adoptAnswers.coverage_gate -eq $false) ($adoptAnswers | ConvertTo-Json -Compress)
Check 'adopt: a Node.js repository is adopted with file_headers off' ($adoptAnswers.file_headers -eq $false) ($adoptAnswers | ConvertTo-Json -Compress)
$adoptPython = Join-Path $Work 'adopt-python'
New-Item -ItemType Directory -Force $adoptPython | Out-Null
[IO.File]::WriteAllText((Join-Path $adoptPython 'requirements.txt'), "pytest`n", [Text.UTF8Encoding]::new($false))
$pythonAnswers = Get-AdoptionAnswers $adoptPython
Check 'adopt: a Python repository is adopted with coverage_gate off' ($pythonAnswers.stack -eq 'python' -and $pythonAnswers.coverage_gate -eq $false) ($pythonAnswers | ConvertTo-Json -Compress)
Check 'adopt: a Python repository is adopted with file_headers off' ($pythonAnswers.file_headers -eq $false) ($pythonAnswers | ConvertTo-Json -Compress)

# github-repository: Get-GitHubRepository and its copy in tools/adopt/Adoption.psm1 read the same addresses the same way.
$githubRepository = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-GitHubRepository' }, $true)
    $adoptAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'tools\adopt\Adoption.psm1'), [ref]$null, [ref]$null)
    $adoptFn = $adoptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-GitHubRepository' }, $true)
    Check 'github-repository: the two copies of Get-GitHubRepository are character for character the same' ($fn -and $adoptFn -and $fn.Extent.Text -ceq $adoptFn.Extent.Text) ''
    . ([scriptblock]::Create($fn.Extent.Text))
    # Pairs, not a hashtable: its keys ignore case, and two addresses differ only in it.
    $urls = @(
        , @('https://github.com/NCodeGroup/Demo.git', 'NCodeGroup/Demo')
        , @('https://github.com/NCodeGroup/Demo', 'NCodeGroup/Demo')
        , @('https://token@github.com/NCodeGroup/Demo.git/', 'NCodeGroup/Demo')
        , @('git@github.com:NCodeGroup/Demo.git', 'NCodeGroup/Demo')
        , @('ssh://git@github.com/NCodeGroup/Demo.git', 'NCodeGroup/Demo')
        , @('https://github.com/NCodeGroup/NCode.Buffers.git', 'NCodeGroup/NCode.Buffers')
        , @('https://gitlab.com/NCodeGroup/Demo.git', '')
        , @('https://GitHub.com/NCodeGroup/Demo.git', '')
        , @('https://github.com/NCodeGroup/De mo.git', '')
        , @('https://github.com/NCodeGroup/Demo/extra', '')
        , @("https://github.com/NCodeGroup/Demo.git`nx", '')
    )
    foreach ($pair in $urls) {
        $url, $want = $pair
        $got = "$(Get-GitHubRepository $url)"
        $adoptGot = "$(Adoption\Get-GitHubRepository $url)"
        Check "github-repository: $($url.Replace("`n", '\n')) gives '$want' in both copies" ($got -ceq $want -and $adoptGot -ceq $want) "update=$got adopt=$adoptGot"
    }
}
$githubRepository

# default-branch: Get-DefaultBranch and its copy in tools/adopt/Adoption.psm1 read origin/HEAD of the same clones the same way.
$defaultBranch = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-DefaultBranch' }, $true)
    $adoptAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'tools\adopt\Adoption.psm1'), [ref]$null, [ref]$null)
    $adoptFn = $adoptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-DefaultBranch' }, $true)
    Check 'default-branch: the two copies of Get-DefaultBranch are character for character the same' ($fn -and $adoptFn -and $fn.Extent.Text -ceq $adoptFn.Extent.Text) ''
    . ([scriptblock]::Create($fn.Extent.Text))
    $cases = [ordered]@{ master = 'master'; main = 'main'; 'release/1' = ''; none = '' }
    foreach ($branchName in $cases.Keys) {
        $source = Join-Path $Work "default-branch-source-$($branchName.Replace('/', '-'))"
        $clone = Join-Path $Work "default-branch-clone-$($branchName.Replace('/', '-'))"
        if ($branchName -eq 'none') {
            git init -q -b main $clone
        }
        else {
            git init -q -b $branchName $source
            git -C $source -c user.name=Test -c user.email=test@example.com commit -q --allow-empty -m 'Create'
            git clone -q $source $clone 2>$null
        }
        Push-Location -LiteralPath $clone
        try {
            $got = "$(Get-DefaultBranch)"
            $adoptGot = "$(Adoption\Get-DefaultBranch)"
        }
        finally { Pop-Location }
        $want = $cases[$branchName]
        Check "default-branch: a clone whose origin's HEAD is $branchName gives '$want' in both copies" ($got -ceq $want -and $adoptGot -ceq $want) "update=$got adopt=$adoptGot"
    }
}
$defaultBranch
# visibility: Get-RepositoryVisibility and Get-VisibilityNote, and their copies in tools/adopt/Adoption.psm1, against a stand-in for gh.
$visibility = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $adoptAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'tools\adopt\Adoption.psm1'), [ref]$null, [ref]$null)
    $same = foreach ($fnName in 'Get-RepositoryVisibility', 'Get-VisibilityNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        $adoptFn = $adoptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
        [bool]($fn -and $adoptFn -and $fn.Extent.Text -ceq $adoptFn.Extent.Text)
    }
    Check 'visibility: the two copies of Get-RepositoryVisibility and Get-VisibilityNote are character for character the same' (-not ($same -contains $false)) ''
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $bin = Join-Path $Work 'visibility-bin'
    $empty = Join-Path $Work 'visibility-empty'
    $calls = Join-Path $Work 'visibility-calls.log'
    New-Item -ItemType Directory -Force $bin, $empty | Out-Null
    # The stand-in for gh: it records its arguments and answers as VISIBILITY_TEST_GH says, failing as gh does for a repository it can't read.
    [IO.File]::WriteAllText((Join-Path $bin 'gh.ps1'), @'
Add-Content -LiteralPath $env:VISIBILITY_TEST_CALLS -Value ($args -join ' ')
switch ($env:VISIBILITY_TEST_GH) {
    'fail' { [Console]::Error.WriteLine('gh: Not Found (HTTP 404)'); exit 1 }
    'warn' { Write-Error 'A new release of gh is available' -ErrorAction Continue; 'true' }
    'fail-stderr' { Write-Error 'gh: HTTP 403: Resource not accessible' -ErrorAction Continue; exit 1 }
    default { $env:VISIBILITY_TEST_GH }
}
exit 0
'@)
    $saved = @{}
    foreach ($savedName in 'PATH', 'VISIBILITY_TEST_GH', 'VISIBILITY_TEST_CALLS') { $saved[$savedName] = [Environment]::GetEnvironmentVariable($savedName) }
    try {
        $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
        $env:VISIBILITY_TEST_CALLS = $calls
        $cases = [ordered]@{
            'true'  = @{ Repository = 'example/demo'; Private = $true; Reason = ''; Call = $true }
            'false' = @{ Repository = 'example/demo'; Private = $false; Reason = ''; Call = $true }
            'maybe' = @{ Repository = 'example/demo'; Private = $null; Reason = 'gh api repos/example/demo --jq .private answered: maybe'; Call = $true }
            'fail'  = @{ Repository = 'example/demo'; Private = $null; Reason = 'gh api repos/example/demo --jq .private failed'; Call = $true }
            'warn'  = @{ Repository = 'example/demo'; Private = $true; Reason = ''; Call = $true }
            'fail-stderr' = @{ Repository = 'example/demo'; Private = $null; Reason = 'gh api repos/example/demo --jq .private failed: gh: HTTP 403: Resource not accessible'; Call = $true }
            'blank' = @{ Repository = ''; Private = $null; Reason = 'the origin remote names no GitHub repository'; Call = $false }
        }
        foreach ($name in $cases.Keys) {
            $case = $cases[$name]
            $env:VISIBILITY_TEST_GH = $name
            foreach ($copy in 'update', 'adopt') {
                if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
                $got = if ($copy -eq 'update') { Get-RepositoryVisibility $case.Repository } else { Adoption\Get-RepositoryVisibility $case.Repository }
                $logged = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
                $privateOk = if ($null -eq $case.Private) { $null -eq $got.Private } else { $got.Private -is [bool] -and $got.Private -eq $case.Private }
                $callOk = if ($case.Call) { ($logged -join '|') -ceq 'api repos/example/demo --jq .private' } else { -not $logged.Count }
                Check "visibility: $name, in the $copy copy" ($privateOk -and $got.Reason.Contains($case.Reason) -and ($case.Reason -or -not $got.Reason) -and $callOk) "private=$($got.Private) reason=$($got.Reason) calls=$($logged -join '|')"
            }
        }
        $env:PATH = $empty
        $got = Get-RepositoryVisibility 'example/demo'
        $adoptGot = Adoption\Get-RepositoryVisibility 'example/demo'
        Check 'visibility: without gh, both copies say GitHub can''t say, and why' ($null -eq $got.Private -and $null -eq $adoptGot.Private -and $got.Reason.Contains('isn''t installed') -and $adoptGot.Reason -ceq $got.Reason) "update=$($got.Reason) adopt=$($adoptGot.Reason)"
    }
    finally {
        foreach ($savedName in $saved.Keys) { [Environment]::SetEnvironmentVariable($savedName, $saved[$savedName]) }
    }
    $note = @(Get-VisibilityNote 'why' @('CONTRIBUTING.md', 'docs/replies.md'))
    $adoptNote = @(Adoption\Get-VisibilityNote 'why' @('CONTRIBUTING.md', 'docs/replies.md'))
    Check 'visibility: Get-VisibilityNote names the files and the reason, and the adoption''s copy prints the same lines' ($note.Count -eq 2 -and $note[0] -eq '' -and $note[1].StartsWith('Visibility: GitHub couldn''t say whether this repository is private (why), so the files the run wrote keep') -and $note[1].Contains('"public for transparency": CONTRIBUTING.md, docs/replies.md.') -and ($note -join "`n") -ceq ($adoptNote -join "`n")) ($note -join ' | ')
}
$visibility

# ci-call: Get-CiCallNote, run from inside each fixture folder.
$ciCallNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CiCallNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $callsCi = "jobs:`n  test:`n    uses: ./.github/workflows/ci.yml`n"
    $ciCases = [ordered]@{
        'no workflow_call'  = @{ Release = $callsCi; Ci = "on:`n  push:`n"; Note = $true }
        'has workflow_call' = @{ Release = $callsCi; Ci = "on:`n  push:`n  workflow_call:`n"; Note = $false }
        'no tag-release'    = @{ Release = $null; Ci = "on:`n  push:`n"; Note = $false }
    }
    foreach ($name in $ciCases.Keys) {
        $folder = Join-Path $Work "ci-call-$($name -replace ' ', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $workflows 'ci.yml'), $ciCases[$name].Ci)
        if ($ciCases[$name].Release) { [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), $ciCases[$name].Release) }
        Push-Location $folder
        try { $note = (Get-CiCallNote) -join "`n"; $adoptNote = (Adoption\Get-CiCallNote) -join "`n" }
        finally { Pop-Location }
        $has = $note.Contains('has no workflow_call trigger')
        $nothing = -not $note.Trim()
        Check "ci-call: $name" ($(if ($ciCases[$name].Note) { $has } else { $nothing })) "got [$note]"
        Check "ci-call: ${name}: the adoption prints the same note" ($adoptNote -eq $note) "update [$note], adopt [$adoptNote]"
    }
}
$ciCallNote

# ci-job: Get-CiJobNote, run from inside each fixture folder.
$ciJobNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CiJobNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $jobCases = [ordered]@{
        'a job named test'           = @{ Ci = "on:`n  pull_request:`njobs:`n  test:`n    runs-on: ubuntu-latest`n"; Note = $true }
        'a build-and-test job'       = @{ Ci = "on:`n  pull_request:`njobs:`n  build-and-test:`n    runs-on: ubuntu-latest`n"; Note = $false }
        'a job named build-and-test' = @{ Ci = "on:`r`n  pull_request:`r`njobs:`r`n  build:`r`n    name: build-and-test`r`n    runs-on: ubuntu-latest`r`n"; Note = $false }
        'no ci.yml'                  = @{ Ci = $null; Note = $false }
    }
    foreach ($name in $jobCases.Keys) {
        $folder = Join-Path $Work "ci-job-$($name -replace ' ', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        if ($null -ne $jobCases[$name].Ci) { [IO.File]::WriteAllText((Join-Path $workflows 'ci.yml'), $jobCases[$name].Ci) }
        Push-Location $folder
        try { $note = (Get-CiJobNote) -join "`n"; $adoptNote = (Adoption\Get-CiJobNote) -join "`n" }
        finally { Pop-Location }
        $has = $note.Contains('defines no job named build-and-test') -and $note.Contains('require build-and-test in the ruleset before merging that change')
        $nothing = -not $note.Trim()
        Check "ci-job: $name" ($(if ($jobCases[$name].Note) { $has } else { $nothing })) "got [$note]"
        Check "ci-job: ${name}: the adoption prints the same note" ($adoptNote -eq $note) "update [$note], adopt [$adoptNote]"
    }
}
$ciJobNote

# release-follower: Get-ReleaseFollowerNote, run from inside each fixture folder.
$releaseFollowerNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-ReleaseFollowerNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $tagRelease = "name: Tag and publish release`n"
    $follower = "on:`n  workflow_run:`n    workflows: [Tag and publish release]`n    types: [completed]`njobs:`n  publish:`n    if: github.event.workflow_run.event == 'push'`n    runs-on: ubuntu-latest`n"
    $readsJob = "    steps:`n      - run: gh api repos/o/r/actions/runs/1/jobs --jq '.jobs[] | select(.name == ""Tag and publish"") | .conclusion'`n"
    $followerCases = [ordered]@{
        'push only'      = @{ Release = $tagRelease; Follower = $follower; Note = $true }
        'reads job'      = @{ Release = $tagRelease; Follower = $follower + $readsJob; Note = $false }
        'other workflow' = @{ Release = $tagRelease; Follower = $follower.Replace('Tag and publish release', 'CI'); Note = $false }
        'no tag-release' = @{ Release = $null; Follower = $follower; Note = $false }
    }
    foreach ($name in $followerCases.Keys) {
        $folder = Join-Path $Work "release-follower-$($name -replace ' ', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $workflows 'publish-dispatch.yml'), $followerCases[$name].Follower)
        if ($followerCases[$name].Release) { [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), $followerCases[$name].Release) }
        Push-Location $folder
        try { $note = (Get-ReleaseFollowerNote) -join "`n" }
        finally { Pop-Location }
        $has = $note.Contains('never read its Tag and publish job: .github/workflows/publish-dispatch.yml.') -and $note.Contains('schedule and workflow_dispatch')
        $nothing = -not $note.Trim()
        Check "release-follower: $name" ($(if ($followerCases[$name].Note) { $has } else { $nothing })) "got [$note]"
    }
}
$releaseFollowerNote

# release-line-docs: Get-ReleaseLineDocNote, run from inside each fixture folder.
$releaseLineDocNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-ReleaseLineDocNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $publish = "name: Publish packages`n"
    $staleGovernance = "Packages reach nuget.org from a release tag whose commit the default branch holds, through the ``nuget`` environment.`n"
    $staleAssurance = "  ``publish.yml`` builds them from a tagged commit the default`n  branch holds and pushes them through`n"
    $currentGovernance = $staleGovernance.Replace('the default branch holds', 'the default branch or a protected release line holds')
    $currentAssurance = $staleAssurance.Replace("the default`n  branch holds", "the default`n  branch or a protected release line holds")
    $lineCases = [ordered]@{
        'stale'           = @{ Publish = $publish; Governance = $staleGovernance; Assurance = $staleAssurance; Note = $true }
        'current'         = @{ Publish = $publish; Governance = $currentGovernance; Assurance = $currentAssurance; Note = $false }
        'no publish.yml'  = @{ Publish = $null; Governance = $staleGovernance; Assurance = $staleAssurance; Note = $false }
    }
    foreach ($name in $lineCases.Keys) {
        $folder = Join-Path $Work "release-line-docs-$($name -replace '[ .]', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $docs = Join-Path $folder 'docs'
        $null = New-Item -ItemType Directory -Path $workflows, $docs -Force
        [IO.File]::WriteAllText((Join-Path $folder 'GOVERNANCE.md'), $lineCases[$name].Governance)
        [IO.File]::WriteAllText((Join-Path $docs 'assurance-case.md'), $lineCases[$name].Assurance)
        if ($lineCases[$name].Publish) { [IO.File]::WriteAllText((Join-Path $workflows 'publish.yml'), $lineCases[$name].Publish) }
        Push-Location $folder
        try { $note = (Get-ReleaseLineDocNote) -join "`n" }
        finally { Pop-Location }
        $has = $note.Contains("  GOVERNANCE.md: 'from a release tag whose commit the default branch holds'") -and $note.Contains("  docs/assurance-case.md: 'from a tagged commit the default branch holds'")
        $nothing = -not $note.Trim()
        Check "release-line-docs: $name" ($(if ($lineCases[$name].Note) { $has } else { $nothing })) "got [$note]"
    }
}
$releaseLineDocNote

# ci-permissions: Get-CiPermissionNote, run from inside each fixture folder.
$ciPermissionNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CiPermissionNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $callsCi = "jobs:`n  test:`n    uses: ./.github/workflows/ci.yml`n"
    $codecov = "name: CI`non:`n  push:`n  workflow_call:`npermissions:`n  contents: read`njobs:`n  build:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: ./x`n        with:`n          permissions: write-all`n  codecov:`n    if: github.event_name == 'push'`n    runs-on: ubuntu-latest`n    permissions:`n      contents: read`n      id-token: write # Codecov's OIDC upload`n    steps:`n      - run: echo upload`n"
    $permissionCases = [ordered]@{
        'a job asks for id-token'  = @{ Release = $callsCi; Ci = $codecov; Want = 'job codecov asks for id-token: write.' }
        'top-level read-all'       = @{ Release = $callsCi; Ci = "on:`n  workflow_call:`npermissions: read-all`njobs:`n  build:`n    runs-on: ubuntu-latest`n"; Want = 'its top-level permissions ask for read-all.' }
        'a flow mapping'           = @{ Release = $callsCi; Ci = "on:`n  workflow_call:`njobs:`n  a:`n    permissions: { contents: write, pull-requests: read }`n    runs-on: ubuntu-latest`n"; Want = 'job a asks for contents: write, pull-requests: read.' }
        'contents read and none'   = @{ Release = $callsCi; Ci = "on:`n  workflow_call:`npermissions:`n  contents: read`njobs:`n  build:`n    permissions: {}`n    runs-on: ubuntu-latest`n  lint:`n    permissions:`n      contents: none`n      checks: 'none'`n    runs-on: ubuntu-latest`n"; Want = $null }
        'quoted flow values'       = @{ Release = $callsCi; Ci = "on:`n  workflow_call:`njobs:`n  a:`n    permissions: { contents: 'read', checks: ""none"" }`n    runs-on: ubuntu-latest`n"; Want = $null }
        'no tag-release'           = @{ Release = $null; Ci = $codecov; Want = $null }
    }
    foreach ($name in $permissionCases.Keys) {
        $folder = Join-Path $Work "ci-permissions-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $workflows 'ci.yml'), $permissionCases[$name].Ci)
        if ($permissionCases[$name].Release) { [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), $permissionCases[$name].Release) }
        Push-Location $folder
        try { $note = (Get-CiPermissionNote) -join "`n"; $adoptNote = (Adoption\Get-CiPermissionNote) -join "`n" }
        finally { Pop-Location }
        $want = $permissionCases[$name].Want
        $ok = if ($want) { $note.Contains($want) -and $note.Contains('grants it only contents: read') } else { -not $note.Trim() }
        Check "ci-permissions: $name" $ok "got [$note]"
        Check "ci-permissions: ${name}: the adoption prints the same note" ($adoptNote -eq $note) "update [$note], adopt [$adoptNote]"
    }
}
$ciPermissionNote

# called-permissions: every permission note of the update, run from inside each fixture folder.
$calledPermissionNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $loaded = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -match '^(Get-\w+PermissionNote|Get-WorkflowPermission)$' }, $true))
    foreach ($fn in $loaded) { . ([scriptblock]::Create($fn.Extent.Text)) }
    $notes = @($loaded | ForEach-Object Name | Where-Object { $_ -like '*Note' })
    $templateWorkflows = Join-Path $repoRoot 'template\.github\workflows'
    $publish = Get-Content -LiteralPath (Join-Path $templateWorkflows 'publish.yml') -Raw
    $raise = Get-Content -LiteralPath (Join-Path $templateWorkflows 'raise-baseline.yml') -Raw
    $provenance = Get-Content -LiteralPath (Join-Path $templateWorkflows 'release-provenance.yml') -Raw
    $skipped = $publish -replace '(?m)^      pull-requests: read\r?\n', ''
    $called = "on:`n  workflow_call:`npermissions:`n  contents: write`njobs:`n  a:`n    runs-on: ubuntu-latest`n  b:`n    permissions: read-all`n    runs-on: ubuntu-latest`n"
    $writer = "on:`n  workflow_call:`njobs:`n  a:`n    permissions:`n      contents: write`n    runs-on: ubuntu-latest`n"
    $calledCases = [ordered]@{
        'publish without pull-requests read' = @{ Files = @{ 'publish.yml' = $skipped; 'raise-baseline.yml' = $raise; 'release-provenance.yml' = $provenance }; Want = @('  .github/workflows/publish.yml, job baseline: add pull-requests: read for .github/workflows/raise-baseline.yml', 'refuses the whole run'); Not = @('job provenance') }
        'publish without pull-requests read, CRLF' = @{ Files = @{ 'publish.yml' = ($skipped -replace '\r?\n', "`r`n"); 'raise-baseline.yml' = ($raise -replace '\r?\n', "`r`n"); 'release-provenance.yml' = ($provenance -replace '\r?\n', "`r`n") }; Want = @('  .github/workflows/publish.yml, job baseline: add pull-requests: read for .github/workflows/raise-baseline.yml', 'refuses the whole run'); Not = @('job provenance') }
        'the template''s own publish.yml' = @{ Files = @{ 'publish.yml' = $publish; 'raise-baseline.yml' = $raise; 'release-provenance.yml' = $provenance }; Want = @() }
        'workflow-level write-all' = @{ Files = @{ 'caller.yml' = "on: push`npermissions: write-all`njobs:`n  call:`n    uses: ./.github/workflows/called.yml`n"; 'called.yml' = $called }; Want = @() }
        'caller sets no permissions' = @{ Files = @{ 'caller.yml' = "on: push`njobs:`n  call:`n    uses: ./.github/workflows/called.yml`n"; 'called.yml' = $called }; Want = @() }
        'read granted where write is asked' = @{ Files = @{ 'caller.yml' = "on: push`njobs:`n  call:`n    permissions: { contents: read }`n    uses: './.github/workflows/called.yml' # reusable`n"; 'called.yml' = $called }; Want = @('  .github/workflows/caller.yml, job call: add contents: write, read-all for .github/workflows/called.yml') }
        'read granted where write is asked, CRLF' = @{ Files = @{ 'caller.yml' = "on: push`r`njobs:`r`n  call:`r`n    permissions: { contents: read }`r`n    uses: './.github/workflows/called.yml' # reusable`r`n"; 'called.yml' = ($called -replace '\r?\n', "`r`n") }; Want = @('  .github/workflows/caller.yml, job call: add contents: write, read-all for .github/workflows/called.yml') }
        'uses path differs in case' = @{ Files = @{ 'caller.yml' = "on: push`njobs:`n  call:`n    permissions: { contents: read }`n    uses: ./.GitHub/workflows/called.yml`n"; 'called.yml' = $called }; Want = @() }
        'workflow-level read where write is asked' = @{ Files = @{ 'caller.yml' = "on: push`npermissions:`n  contents: read`njobs:`n  call:`n    uses: ./.github/workflows/writer.yml`n"; 'writer.yml' = $writer }; Want = @('  .github/workflows/caller.yml, job call: add contents: write for .github/workflows/writer.yml') }
        'job grants less than its workflow' = @{ Files = @{ 'caller.yml' = "on: push`npermissions: write-all`njobs:`n  call:`n    permissions:`n      contents: read`n    uses: ./.github/workflows/writer.yml`n"; 'writer.yml' = $writer }; Want = @('  .github/workflows/caller.yml, job call: add contents: write for .github/workflows/writer.yml') }
        'called workflow is missing' = @{ Files = @{ 'caller.yml' = "on: push`njobs:`n  call:`n    permissions:`n      contents: read`n    uses: ./.github/workflows/missing.yml`n" }; Want = @() }
        'tag-release calls ci' = @{ Files = @{ 'tag-release.yml' = "jobs:`n  test:`n    permissions:`n      contents: read`n    uses: ./.github/workflows/ci.yml`n"; 'ci.yml' = "on:`n  workflow_call:`njobs:`n  codecov:`n    permissions:`n      id-token: write`n    runs-on: ubuntu-latest`n" }; Want = @('grants it only contents: read'); Not = @('refuses the whole run') }
    }
    Check 'called-permissions: the fixture drops the baseline job''s pull-requests: read' ($skipped.Length -lt $publish.Length)
    Check 'called-permissions: the CRLF fixtures end every line with CRLF' (-not @($calledCases.Keys | Where-Object { $_ -like '*, CRLF' } | ForEach-Object { $calledCases[$_].Files.Values } | Where-Object { $_ -match '(?<!\r)\n' -or -not $_.Contains("`r`n") }).Count)
    foreach ($name in $calledCases.Keys) {
        $case = $calledCases[$name]
        $workflows = Join-Path $Work "called-permissions-$($name -replace '\W+', '-')\.github\workflows"
        $null = New-Item -ItemType Directory -Path $workflows -Force
        foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        Push-Location (Split-Path -Parent (Split-Path -Parent $workflows))
        try { $note = @(foreach ($n in $notes) { & $n }) -join "`n" }
        finally { Pop-Location }
        $ok = if ($case.Want.Count) { -not @($case.Want | Where-Object { -not $note.Contains($_) }).Count -and -not @($case.Not | Where-Object { $_ -and $note.Contains($_) }).Count } else { -not $note.Trim() }
        Check "called-permissions: $name" $ok "got [$note]"
    }
    $printed = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-CalledWorkflowPermissionNote' }, $true)).Count
    Check 'called-permissions: the update prints Get-CalledWorkflowPermissionNote' ($printed -ge 1) "calls: $printed"
}
$calledPermissionNote

# gitversioning: Get-GitVersioningWorkflowNote, run from inside each fixture folder, which is also the project.
$gitVersioningNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-GitVersioningWorkflowNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $head = "on: push`njobs:`n  build:`n    runs-on: ubuntu-latest`n    steps:`n"
    $shallow = $head + "      - uses: actions/checkout@v4`n      - run: dotnet build --configuration Release /p:Version=`"`${BUILD_VERSION}`"`n      - run: dotnet nuget push out/*.nupkg`n"
    $versionCases = [ordered]@{
        'shallow and version'    = @{ Text = $shallow; Want = @('.github/workflows/main.yml, job build: actions/checkout without fetch-depth: 0', '.github/workflows/main.yml, job build: /p:Version="${BUILD_VERSION}"', 'Shallow clone lacks the objects') }
        'full history'           = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          fetch-depth: 0`n      - run: dotnet pack -c Release`n"; Want = @() }
        'flow mapping'           = @{ Text = $head + "      - uses: actions/checkout@v4`n        with: { fetch-depth: 0 }`n      - run: dotnet build`n"; Want = @() }
        'named step'             = @{ Text = $head + "      - name: Check out`n        uses: actions/checkout@v4`n        with:`n          persist-credentials: false`n      - run: dotnet test`n"; Want = @('job build: actions/checkout without fetch-depth: 0') }
        'tests without a build'  = @{ Text = $head + "      - uses: actions/checkout@v4`n      - run: dotnet test --no-build`n"; Want = @() }
        'other job'              = @{ Text = "on: push`njobs:`n  lint:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: actions/checkout@v4`n      - run: npm run lint`n  pack:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: actions/checkout@v4`n        with:`n          fetch-depth: 0`n      - run: dotnet pack`n"; Want = @() }
        'checkout no build runs in'            = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n          persist-credentials: false`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - name: Rebuild`n        working-directory: rebuild`n        run: dotnet pack --configuration Release`n      - run: ./current/build/Compare-Packages.ps1`n"; Want = @() }
        'build in a nested checkout'           = @{ Text = $head + "      - uses: actions/checkout@v4`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - working-directory: rebuild`n        run: dotnet build`n"; Want = @() }
        'job default working directory'        = @{ Text = "on: push`njobs:`n  build:`n    runs-on: ubuntu-latest`n    defaults:`n      run:`n        working-directory: ./rebuild/`n    steps:`n      - uses: actions/checkout@v4`n        with: { path: current }`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - run: dotnet pack`n"; Want = @() }
        'workflow default working directory'   = @{ Text = "on: push`ndefaults:`n  run:`n    working-directory: rebuild`njobs:`n  build:`n    runs-on: ubuntu-latest`n    steps:`n      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - run: dotnet pack`n"; Want = @() }
        'shallow checkout a build runs in'     = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n          fetch-depth: 0`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n      - working-directory: rebuild/src`n        run: dotnet build`n"; Want = @('.github/workflows/main.yml, job build: actions/checkout (path: rebuild) without fetch-depth: 0'); Not = @('(path: current)') }
        'build outside every checkout'         = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - run: dotnet build rebuild/x.sln`n"; Want = @('job build: actions/checkout (path: current) without fetch-depth: 0') }
        'working directory from an expression' = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n          fetch-depth: 0`n      - working-directory: `${{ inputs.folder }}`n        run: dotnet build`n"; Want = @('job build: actions/checkout (path: current) without fetch-depth: 0') }
        'job default over workflow default'    = @{ Text = "on: push`ndefaults:`n  run:`n    working-directory: current`njobs:`n  build:`n    runs-on: ubuntu-latest`n    defaults:`n      run:`n        working-directory: rebuild`n    steps:`n      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n      - run: dotnet pack`n"; Want = @('.github/workflows/main.yml, job build: actions/checkout (path: rebuild) without fetch-depth: 0'); Not = @('(path: current)') }
        'step directory over job default'      = @{ Text = "on: push`njobs:`n  build:`n    runs-on: ubuntu-latest`n    defaults:`n      run:`n        working-directory: current`n    steps:`n      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: rebuild`n      - working-directory: rebuild`n        run: dotnet build`n"; Want = @('.github/workflows/main.yml, job build: actions/checkout (path: rebuild) without fetch-depth: 0'); Not = @('(path: current)') }
        'quoted ./ checkout path'              = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: './rebuild/'`n      - working-directory: rebuild`n        run: dotnet build`n"; Want = @('.github/workflows/main.yml, job build: actions/checkout (path: rebuild) without fetch-depth: 0'); Not = @('(path: current)') }
        'directory under github.workspace'     = @{ Text = $head + "      - uses: actions/checkout@v4`n        with:`n          path: current`n      - uses: actions/checkout@v4`n        with:`n          path: `"rebuild`"`n      - working-directory: '`${{ github.workspace }}/rebuild/src'`n        run: dotnet build`n"; Want = @('.github/workflows/main.yml, job build: actions/checkout (path: rebuild) without fetch-depth: 0'); Not = @('(path: current)') }
        'publish.yml'            = @{ Text = $shallow; File = 'publish.yml'; Want = @() }
        'no version.json'        = @{ Text = $shallow; VersionJson = $false; Want = @() }
    }
    foreach ($name in $versionCases.Keys) {
        $case = $versionCases[$name]
        $folder = Join-Path $Work "gitversioning-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        if ($case.VersionJson -ne $false) { [IO.File]::WriteAllText((Join-Path $folder 'version.json'), '{}') }
        [IO.File]::WriteAllText((Join-Path $workflows $(if ($case.File) { $case.File } else { 'main.yml' })), $case.Text)
        Push-Location $folder
        try { $note = (Get-GitVersioningWorkflowNote) -join "`n"; $adoptNote = (Adoption\Get-GitVersioningWorkflowNote) -join "`n" }
        finally { Pop-Location }
        if ($case.Want.Count) {
            $missing = @($case.Want | Where-Object { -not $note.Contains($_) })
            $unwanted = @($case.Not | Where-Object { $_ -and $note.Contains($_) })
            Check "gitversioning: $name" (-not $missing.Count -and -not $unwanted.Count) "missing [$($missing -join '], [')], unwanted [$($unwanted -join '], [')] in [$note]"
        }
        else { Check "gitversioning: $name" (-not $note.Trim()) "got [$note]" }
        Check "gitversioning: ${name}: the adoption prints the same note" ($adoptNote -eq $note) "update [$note], adopt [$adoptNote]"
    }
}
$gitVersioningNote

# gitversioning-reference: Get-GitVersioningReference, run from inside each fixture folder, a Git repository whose files are staged, which is also the project.
$gitVersioningReference = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-GitVersioningReference' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $reference = '<PackageReference Include="Nerdbank.GitVersioning" PrivateAssets="all" />'
    $referenceCases = [ordered]@{
        'library'           = @{ Template = "<Project>`n  <ItemGroup>`n    $reference`n  </ItemGroup>`n</Project>`n"; Want = 'Directory.Build.props' }
        'not a library'     = @{ Template = "<Project>`n  <PropertyGroup>`n    <Nullable>enable</Nullable>`n  </PropertyGroup>`n</Project>`n"; Want = '' }
        'no template props' = @{ Template = $null; Want = '' }
    }
    foreach ($name in $referenceCases.Keys) {
        $case = $referenceCases[$name]
        $folder = Join-Path $Work "gitversioning-reference-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path (Join-Path $folder 'build') -Force
        [IO.File]::WriteAllText((Join-Path $folder 'version.json'), '{}')
        [IO.File]::WriteAllText((Join-Path $folder 'Directory.Build.props'), "<Project>`n  <ItemGroup>`n    $reference`n  </ItemGroup>`n</Project>`n")
        if ($null -ne $case.Template) { [IO.File]::WriteAllText((Join-Path $folder 'build/ProjectTemplate.props'), $case.Template) }
        git -C $folder init -q -b main
        git -C $folder -c core.autocrlf=false add .
        Push-Location $folder
        try { $got = @(Get-GitVersioningReference) -join ', ' }
        finally { Pop-Location }
        Check "gitversioning-reference: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
        $dropped = @(Remove-GitVersioningReference $folder | ForEach-Object File) -join ', '
        Check "gitversioning-reference: $name (tools\adopt\Adoption.psm1's copy)" ($dropped -eq $case.Want) "got [$dropped], want [$($case.Want)]"
    }
}
$gitVersioningReference

# publisher: Get-NuGetPublisherAnswer, run from inside each fixture folder, which is also the project.
$publisherAnswer = & {
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-NuGetPublisher', 'Get-NuGetPublisherAnswer') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $push = "jobs:`n  push:`n    steps:`n      - run: dotnet nuget push out/*.nupkg`n"
    $publisherCases = [ordered]@{
        'own workflow'      = @{ Files = @{ 'release.yml' = $push }; Want = '.github/workflows/release.yml' }
        'two workflows'     = @{ Files = @{ 'a.yml' = "      - run: nuget push x.nupkg`n"; 'b.yaml' = $push }; Want = '.github/workflows/a.yml, .github/workflows/b.yaml' }
        'beside publish.yml' = @{ Files = @{ 'publish.yml' = "on: release`n"; 'release.yml' = $push }; Want = '' }
        'no publisher'      = @{ Files = @{ 'ci.yml' = "      - run: dotnet build`n" }; Want = '' }
        'no workflows'      = @{ Files = $null; Want = '' }
    }
    foreach ($name in $publisherCases.Keys) {
        $case = $publisherCases[$name]
        $folder = Join-Path $Work "publisher-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($case.Files) {
            $workflows = Join-Path $folder '.github/workflows'
            $null = New-Item -ItemType Directory -Path $workflows -Force
            foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        }
        Push-Location $folder
        try { $got = "$(Get-NuGetPublisherAnswer)"; $adoptGot = "$(Adoption\Get-NuGetPublisherAnswer)" }
        finally { Pop-Location }
        Check "publisher: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
        Check "publisher: ${name}: the adoption answers the same" ($adoptGot -eq $got) "update [$got], adopt [$adoptGot]"
    }
}
$publisherAnswer

# codeql-workflow: Get-CodeQLWorkflow, both copies, run from inside each fixture folder, which is also the project.
$codeqlWorkflow = & {
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Test-CodeQLUpload', 'Get-CodeQLWorkflow') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $uploadCopies = foreach ($copy in 'template/.template/Update-Project.ps1', 'tools/Set-RepositoryBaseline.ps1', 'tools/Get-AdoptionChecklist.ps1', 'tools/adopt/Adoption.psm1') {
        $copyAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot $copy), [ref]$null, [ref]$null)
        "$($copyAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-CodeQLUpload' }, $true).Extent.Text)".Replace("`r`n", "`n")
    }
    Check 'copies: Test-CodeQLUpload is the same in Update-Project.ps1, Set-RepositoryBaseline.ps1, Get-AdoptionChecklist.ps1 and Adoption.psm1' ($uploadCopies[0] -and @($uploadCopies | Select-Object -Unique).Count -eq 1)
    $analyze = "on:`n  pull_request:`njobs:`n  analyze:`n    steps:`n      - uses: github/codeql-action/analyze@v4`n"
    $codeqlWorkflowCases = [ordered]@{
        'own workflow'      = @{ Files = @{ 'codeql-analysis.yml' = $analyze }; Want = '.github/workflows/codeql-analysis.yml' }
        'two workflows'     = @{ Files = @{ 'a.yml' = $analyze; 'b.yaml' = "on: [push, pull_request]`njobs:`n  go:`n    steps:`n      - name: Analyze`n        uses: 'github/codeql-action/analyze@abc'`n" }; Want = '.github/workflows/a.yml, .github/workflows/b.yaml' }
        'codeql.yml alone'  = @{ Files = @{ 'codeql.yml' = $analyze }; Want = '' }
        'in a comment'      = @{ Files = @{ 'old.yml' = "on:`n  pull_request:`njobs:`n  analyze:`n    steps:`n      # - uses: github/codeql-action/analyze@v4`n" }; Want = '' }
        'upload-sarif only' = @{ Files = @{ 'scorecard.yml' = "jobs:`n  a:`n    steps:`n      - uses: github/codeql-action/upload-sarif@v4`n" }; Want = '' }
        'push only'         = @{ Files = @{ 'codeql-push.yml' = "on:`n  push:`n    branches: [main]`n  schedule:`n    - cron: '0 3 * * 1'`njobs:`n  analyze:`n    steps:`n      - uses: github/codeql-action/analyze@v4`n" }; Want = '' }
        'pull_request_target only' = @{ Files = @{ 'target.yml' = "on:`n  pull_request_target:`njobs:`n  analyze:`n    steps:`n      - uses: github/codeql-action/analyze@v4`n" }; Want = '' }
        'CRLF'              = @{ Files = @{ 'crlf.yml' = "on: pull_request`r`njobs:`r`n  analyze:`r`n    steps:`r`n      - uses: github/codeql-action/analyze@v4`r`n"; 'crlf-comment.yml' = "on:`r`n  pull_request:`r`njobs:`r`n  analyze:`r`n    steps:`r`n      # - uses: github/codeql-action/analyze@v4`r`n" }; Want = '.github/workflows/crlf.yml' }
        'no workflows'      = @{ Files = $null; Want = '' }
    }
    # An analyze step counts only when it uploads its results (ADR-0951): the lines below the step's uses: line.
    $uploadCases = [ordered]@{
        'upload never'                 = @{ With = "        with:`n          category: /language:actions`n          upload: never`n"; Counts = $false }
        'upload false'                 = @{ With = "        with:`n          upload: false`n"; Counts = $false }
        'upload failure-only'          = @{ With = "        with:`n          upload: failure-only`n"; Counts = $false }
        'a quoted never and a comment' = @{ With = "        with:`n          upload: 'never' # the job reads the file`n"; Counts = $false }
        'never in braces'              = @{ With = "        with: { category: x, upload: `"never`" }`n"; Counts = $false }
        'upload always'                = @{ With = "        with:`n          upload: always`n"; Counts = $true }
        'an expression'                = @{ With = "        with:`n          upload: `${{ inputs.upload }}`n"; Counts = $true }
        'no upload line'               = @{ With = "        with:`n          category: /language:actions`n"; Counts = $true }
        'upload never in a comment'    = @{ With = "        with:`n          # upload: never`n          output: results`n"; Counts = $true }
        'never as an env value'        = @{ With = "        env:`n          upload: never`n"; Counts = $true }
        'a later step that never uploads'      = @{ With = "      - uses: actions/upload-artifact@v7`n        with:`n          upload: never`n"; Counts = $true }
        'two analyze steps, one that uploads'  = @{ With = "        with:`n          upload: never`n      - uses: github/codeql-action/analyze@v4`n        with:`n          output: results`n"; Counts = $true }
        'two analyze steps, none that uploads' = @{ With = "        with:`n          upload: never`n      - uses: github/codeql-action/analyze@v4`n        with:`n          upload: false`n"; Counts = $false }
    }
    foreach ($name in $uploadCases.Keys) {
        $want = if ($uploadCases[$name].Counts) { '.github/workflows/own.yml' } else { '' }
        $codeqlWorkflowCases[$name] = @{ Files = @{ 'own.yml' = $analyze + $uploadCases[$name].With }; Want = $want }
        $codeqlWorkflowCases["$name, CRLF"] = @{ Files = @{ 'own.yml' = ($analyze + $uploadCases[$name].With).Replace("`n", "`r`n") }; Want = $want }
    }
    # with: may stand above uses: in the same step.
    $codeqlWorkflowCases['upload never above uses'] = @{ Files = @{ 'own.yml' = $analyze.Replace('- uses:', "- name: Analyze`n        with:`n          upload: never`n        uses:") }; Want = '' }
    foreach ($name in $codeqlWorkflowCases.Keys) {
        $case = $codeqlWorkflowCases[$name]
        $folder = Join-Path $Work "codeql-workflow-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($case.Files) {
            $workflows = Join-Path $folder '.github/workflows'
            $null = New-Item -ItemType Directory -Path $workflows -Force
            foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        }
        Push-Location $folder
        try { $got = @(Get-CodeQLWorkflow) -join ', '; $adoptGot = @(Adoption\Get-CodeQLWorkflow) -join ', ' }
        finally { Pop-Location }
        Check "codeql-workflow: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
        Check "codeql-workflow: ${name}: the adoption names the same" ($adoptGot -eq $got) "update [$got], adopt [$adoptGot]"
    }
}
$codeqlWorkflow

# devcontainer: Get-DevContainerLeftOut, both copies, run from inside each fixture folder, which is also the project.
$devContainerLeftOut = & {
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-DevContainerLeftOut' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $both = '.devcontainer/devcontainer.json, .devcontainer/Dockerfile'
    $devContainerCases = [ordered]@{
        'no dev container'                               = @{ Files = @(); Configs = ''; LeftOut = '' }
        'a .devcontainer.json at the root'               = @{ Files = @('.devcontainer.json'); Configs = '.devcontainer.json'; LeftOut = $both }
        'a configuration in a folder'                    = @{ Files = @('.devcontainer/python/devcontainer.json', '.devcontainer/node/devcontainer.json'); Configs = '.devcontainer/node/devcontainer.json, .devcontainer/python/devcontainer.json'; LeftOut = $both }
        'its own devcontainer.json without a Dockerfile' = @{ Files = @('.devcontainer/devcontainer.json'); Configs = '.devcontainer/devcontainer.json'; LeftOut = '.devcontainer/Dockerfile' }
        'the template''s two files'                      = @{ Files = @('.devcontainer/devcontainer.json', '.devcontainer/Dockerfile'); Configs = '.devcontainer/devcontainer.json'; LeftOut = '' }
        'a Dockerfile the project deleted'               = @{ Files = @('.devcontainer/devcontainer.json'); Deleted = @('.devcontainer/Dockerfile'); Configs = '.devcontainer/devcontainer.json'; LeftOut = '' }
        'a Dockerfile without a configuration'           = @{ Files = @('.devcontainer/Dockerfile'); Configs = ''; LeftOut = '' }
    }
    foreach ($name in $devContainerCases.Keys) {
        $case = $devContainerCases[$name]
        $folder = Join-Path $Work "devcontainer-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        foreach ($file in $case.Files) {
            $null = New-Item -ItemType Directory -Path (Split-Path -Parent (Join-Path $folder $file)) -Force
            [IO.File]::WriteAllText((Join-Path $folder $file), "{}`n")
        }
        $deleted = @($case.Deleted | Where-Object { $_ })
        Push-Location $folder
        try { $got = Get-DevContainerLeftOut $deleted; $adoptGot = Adoption\Get-DevContainerLeftOut $deleted }
        finally { Pop-Location }
        $gotText = "$($got.Configs -join ', ') | $($got.Files -join ', ')"
        $adoptText = "$($adoptGot.Configs -join ', ') | $($adoptGot.Files -join ', ')"
        Check "devcontainer: $name" ($gotText -eq "$($case.Configs) | $($case.LeftOut)") "got [$gotText], want [$($case.Configs) | $($case.LeftOut)]"
        Check "devcontainer: ${name}: the adoption's copy gives the same" ($adoptText -eq $gotText) "update [$gotText], adopt [$adoptText]"
    }
}
$devContainerLeftOut

# devcontainer-note: Get-DevContainerNote takes the update's changes and reads README.md in the current folder.
$devContainerNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-DevContainerNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $added = [pscustomobject]@{ Kind = 'added'; File = '.devcontainer/devcontainer.json' }
    $noteCases = [ordered]@{
        'added, README.md without it' = @{ Change = $added; Readme = "# Demo`n`n## Development`n"; Want = $true }
        'added, no README.md'         = @{ Change = $added; Readme = $null; Want = $true }
        'added, README.md names it'   = @{ Change = $added; Readme = "# Demo`n`nOpen it in [the dev container](.devcontainer/devcontainer.json).`n"; Want = $false }
        'modified'                    = @{ Change = [pscustomobject]@{ Kind = 'modified'; File = '.devcontainer/devcontainer.json' }; Readme = "# Demo`n"; Want = $false }
        'another file added'          = @{ Change = [pscustomobject]@{ Kind = 'added'; File = '.devcontainer/Dockerfile' }; Readme = "# Demo`n"; Want = $false }
    }
    foreach ($name in $noteCases.Keys) {
        $case = $noteCases[$name]
        $folder = Join-Path $Work "devcontainer-note-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($null -ne $case.Readme) { [IO.File]::WriteAllText((Join-Path $folder 'README.md'), $case.Readme) }
        Push-Location $folder
        try { $note = (Get-DevContainerNote @($case.Change)) -join "`n" }
        finally { Pop-Location }
        $ok = if ($case.Want) { $note.Contains('This adds a dev container, .devcontainer/devcontainer.json,') -and $note.Contains('ADR-0062') -and $note.Contains('[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json)') } else { -not $note }
        Check "devcontainer-note: $name" $ok "[$note]"
    }
}
$devContainerNote

# powershell-floor-note: Get-PowerShellFloorNote reads CONTRIBUTING.md, AGENTS.md and README.md in the current folder.
$powerShellFloorNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-PowerShellFloorNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $noteCases = [ordered]@{
        'all three say PowerShell 7 alone'    = @{
            Files = @{
                'CONTRIBUTING.md' = "- Git, and PowerShell 7 (``pwsh``): every command here runs from the repository root in PowerShell 7.`n"
                'AGENTS.md'       = "Run from the repository root in PowerShell 7.`n"
                'README.md'       = "Run from the repository root in PowerShell 7:`n"
            }
            Want  = @('CONTRIBUTING.md', 'AGENTS.md', 'README.md')
        }
        'AGENTS.md says more after PowerShell 7' = @{
            Files = @{ 'AGENTS.md' = "Run from the repository root in PowerShell 7, after . ./.template/Use-Node.ps1`n" }
            Want  = @('AGENTS.md')
        }
        'all three name 7.6 or later'         = @{
            Files = @{
                'CONTRIBUTING.md' = "- Git, and PowerShell 7.6 or later (``pwsh``): every command here runs from the repository root in PowerShell 7.6 or later.`n"
                'AGENTS.md'       = "Run from the repository root in PowerShell 7.6 or later.`n"
                'README.md'       = "Run from the repository root in PowerShell 7.6 or later:`n"
            }
            Want  = @()
        }
        'CONTRIBUTING.md names 7.6 or later, then PowerShell 7' = @{ Files = @{ 'CONTRIBUTING.md' = "- Git, and PowerShell 7.6 or later (``pwsh``): every command here runs from the repository root in PowerShell 7.`r`n" }; Want = @('CONTRIBUTING.md'); Line = 'in which every command here runs from the repository root.' }
        'README.md says it in its own words, across a line break' = @{ Files = @{ 'README.md' = "Without it, install Git and PowerShell`n7. Run every command from the repository root in PowerShell 7; see below.`n" }; Want = @('README.md'); Line = '    line 1: Without it, install Git and PowerShell' }
        'README.md says it in its own words, with CRLF' = @{ Files = @{ 'README.md' = "# Demo`r`n`r`nFrom the repository root, in PowerShell 7:`r`n" }; Want = @('README.md'); Line = '    line 3: From the repository root, in PowerShell 7:' }
        'only the dev container sentences and a floor in parentheses' = @{ Files = @{ 'README.md' = "The dev container installs PowerShell 7 and the project's tools.`nRun from the repository root in PowerShell 7.6 or later:`n"; 'CONTRIBUTING.md' = "A dev container has Git and PowerShell 7 and Node.js.`n- Install PowerShell 7 (7.6 or later).`n" }; Want = @() }
        'a dev container sentence in its own words' = @{ Files = @{ 'CONTRIBUTING.md' = "A GitHub Codespace or a dev container has Git, PowerShell 7 and Node.js: [.devcontainer/devcontainer.json](.devcontainer/devcontainer.json) installs them when it is created.`n"; 'README.md' = "[.devcontainer/devcontainer.json](.devcontainer/devcontainer.json) sets up PowerShell 7 and Node.js.`nRun from the repository root in PowerShell 7.6 or later:`n" }; Want = @() }
        'none of the files'                   = @{ Files = @{}; Want = @() }
    }
    foreach ($name in $noteCases.Keys) {
        $case = $noteCases[$name]
        $folder = Join-Path $Work "powershell-floor-note-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $folder $file), $case.Files[$file]) }
        Push-Location $folder
        try { $note = (Get-PowerShellFloorNote) -join "`n" }
        finally { Pop-Location }
        $named = @('CONTRIBUTING.md', 'AGENTS.md', 'README.md' | Where-Object { $note.Contains("  - ${_}: ") })
        $ok = (($named -join ',') -eq ($case.Want -join ',')) -and ([bool]$note -eq [bool]$case.Want.Count) -and (-not $note -or $note.Contains('PowerShell 7.6 or later')) -and (-not $case.Line -or $note.Contains($case.Line))
        Check "powershell-floor-note: $name" $ok "[$note]"
    }
}
$powerShellFloorNote

# changelog-entries-note: Get-ChangelogEntriesNote takes the update's changes and the template's files, and reads the
# tracked files in the current folder, which is also the project.
$changelogEntriesNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-ReleasePolicyAnswer', 'Get-ChangelogNotesReader', 'Get-ChangelogEntriesNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $addedReadme = [pscustomobject]@{ Kind = 'added'; File = 'changelog.d/README.md' }
    $noteCases = [ordered]@{
        'added'              = @{ Change = $addedReadme; Agents = "## Landing`n`n- release: tag+release`n"; Files = @{}; Want = @('This adds changelog.d/README.md:', 'Release: line names', 'ADR-0081'); Not = @('These files of the project''s own') }
        'a reader'           = @{
            Change = $addedReadme
            Agents = "## Landing`n`n- release: tag`n"
            Files  = @{
                'tools/release-notes.mjs'     = "const start = '## [Unreleased]';`n"
                '.template/Release-Notes.ps1' = "'## [Unreleased]'`n"
                'build/Update-Baseline.ps1'   = "'## [Unreleased]'`n"
                'docs/releasing.md'           = "Move ## [Unreleased] into a section.`n"
                'tools/other.mjs'             = "export {};`n"
            }
            Want   = @('lacks the entries in changelog.d/: tools/release-notes.mjs. Where one', '-Notes <version> -OutFile <file>')
            Not    = @()
        }
        'files can''t be listed' = @{ Change = $addedReadme; Agents = "## Landing`n`n- release: tag`n"; Files = @{}; NoGit = $true; Want = @('couldn''t be listed (git ls-files exited', '-Notes <version> -OutFile <file>'); Not = @('These files of the project''s own') }
        'release: none'      = @{ Change = $addedReadme; Agents = "## Landing`n`n- release: none`n"; Files = @{}; Want = @('release: none', '-Fold', '[Unreleased]', '-Notes <version> -OutFile <file>', 'tag the default branch''s commit first', 'ADR-0087'); Not = @('Release: line names') }
        'no AGENTS.md'       = @{ Change = $addedReadme; Agents = $null; Files = @{}; Want = @('release: none', '-Notes <version> -OutFile <file>'); Not = @('Release: line names') }
        'modified'           = @{ Change = [pscustomobject]@{ Kind = 'modified'; File = 'changelog.d/README.md' }; Agents = $null; Files = @{}; Want = @(); Not = @() }
        'another file added' = @{ Change = [pscustomobject]@{ Kind = 'added'; File = 'changelog.d/other.md' }; Agents = $null; Files = @{}; Want = @(); Not = @() }
    }
    foreach ($name in $noteCases.Keys) {
        $case = $noteCases[$name]
        $folder = Join-Path $Work "changelog-entries-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($case.NoGit) { [IO.File]::WriteAllText((Join-Path $folder '.git'), "gitdir: nowhere`n") }
        else { & git -C $folder init -q }
        if ($null -ne $case.Agents) { [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $case.Agents) }
        foreach ($path in $case.Files.Keys) {
            $file = Join-Path $folder $path
            $null = New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force
            [IO.File]::WriteAllText($file, $case.Files[$path])
        }
        if (-not $case.NoGit) { & git -C $folder add . }
        Push-Location $folder
        try { $note = (Get-ChangelogEntriesNote @($case.Change) @('build/Update-Baseline.ps1')) -join "`n" }
        finally { Pop-Location }
        if ($case.Want.Count) {
            $missing = @($case.Want | Where-Object { -not $note.Contains($_) })
            $extra = @($case.Not | Where-Object { $note.Contains($_) })
            Check "changelog-entries-note: $name" (-not $missing.Count -and -not $extra.Count) "missing [$($missing -join '], [')], extra [$($extra -join '], [')] in [$note]"
        }
        else { Check "changelog-entries-note: $name" (-not $note.Trim()) "got [$note]" }
    }
}
$changelogEntriesNote
# command-parts-note: Get-CommandPartsNote takes the template's files and reads the tracked files in the current folder,
# which is also the project.
$commandPartsNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CommandPartsNote' }, $true)
    if (-not $fn) { Check 'command-parts-note: Update-Project.ps1 has Get-CommandPartsNote' $false; return }
    . ([scriptblock]::Create($fn.Extent.Text))
    $part = @{ '.claude/command-parts/ship-plan/task-1.md' = "Text.`n" }
    $skips = @{
        'tools/adr-index.mjs'       = "const skip = ['.claude/commands/'];`n"
        'build/Check.ps1'           = '$skip = ''\.claude\\commands''' + "`n"
        '.prettierignore'           = ".claude/commands`n"
        'tools/both.mjs'            = "const skip = ['.claude/commands/', '.claude/command-parts/'];`n"
        'tools/list.ps1'            = "# .claude/commands and the rest are in .template/template-owned.txt`n"
        '.template/Own.ps1'         = "'.claude/commands'`n"
        'build/Update-Baseline.ps1' = "'.claude/commands'`n"
        'docs/tools.md'             = "See .claude/commands.`n"
    }
    $noteCases = [ordered]@{
        'the project''s own checks' = @{ Files = $part + $skips; Want = 'commands and not .claude/command-parts, which holds the rest of each long command: .prettierignore, build/Check.ps1, tools/adr-index.mjs. Where one skips' }
        'no parts'                  = @{ Files = $skips; Want = '' }
        'no such file'              = @{ Files = $part + @{ 'tools/a.mjs' = "export {};`n" }; Want = '' }
        'files can''t be listed'    = @{ Files = $part; NoGit = $true; Want = 'couldn''t be listed (git ls-files exited' }
    }
    foreach ($name in $noteCases.Keys) {
        $case = $noteCases[$name]
        $folder = Join-Path $Work "command-parts-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($case.NoGit) { [IO.File]::WriteAllText((Join-Path $folder '.git'), "gitdir: nowhere`n") }
        else { & git -C $folder init -q }
        foreach ($path in $case.Files.Keys) {
            $file = Join-Path $folder $path
            $null = New-Item -ItemType Directory -Path (Split-Path -Parent $file) -Force
            [IO.File]::WriteAllText($file, $case.Files[$path])
        }
        if (-not $case.NoGit) { & git -C $folder -c core.autocrlf=false add . }
        Push-Location $folder
        try { $note = (Get-CommandPartsNote @('build/Update-Baseline.ps1')) -join "`n" }
        finally { Pop-Location }
        $ok = if ($case.Want) { $note.Contains($case.Want) } else { -not $note.Trim() }
        Check "command-parts-note: $name" $ok "want [$($case.Want)], got [$note]"
    }
}
$commandPartsNote
# release-policy: Get-ReleasePolicyAnswer, run from inside each fixture folder, which is also the project.
$releasePolicyAnswer = & {
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-ReleasePolicyAnswer' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $policyCases = [ordered]@{
        'tag+release'     = @{ Agents = "## Landing`n`n- release: tag+release`n"; Want = 'tag+release' }
        'none'            = @{ Agents = "## Landing`n`n- release: none`n"; Want = 'none' }
        'quoted'          = @{ Agents = "## Landing`n`n- release: `"tag`"`n"; Want = 'tag' }
        'no line'         = @{ Agents = "## Landing`n`n- draft: no`n"; Want = 'none' }
        'outside landing' = @{ Agents = "## Other`n`n- release: tag`n`n## Landing`n`n- draft: no`n"; Want = 'none' }
        'unknown value'   = @{ Agents = "## Landing`n`n- release: sometimes`n"; Want = '' }
        'no AGENTS.md'    = @{ Agents = $null; Want = '' }
    }
    foreach ($name in $policyCases.Keys) {
        $case = $policyCases[$name]
        $folder = Join-Path $Work "release-policy-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($null -ne $case.Agents) { [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $case.Agents) }
        Push-Location $folder
        try { $got = "$(Get-ReleasePolicyAnswer)"; $adoptGot = "$(Adoption\Get-ReleasePolicyAnswer)" }
        finally { Pop-Location }
        Check "release-policy: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
        Check "release-policy: ${name}: the adoption answers the same" ($adoptGot -eq $got) "update [$got], adopt [$adoptGot]"
    }
}
$releasePolicyAnswer
# pre-release-answer: Get-PreReleaseAnswer, the one reader of the Landing section's pre-release line in
# .template\Update-Project.ps1 and tools\adopt\Adoption.psm1, run from inside each fixture folder, which is also the
# project.
$preReleaseAnswer = & {
    Import-Module (Join-Path $repoRoot 'tools/adopt/Adoption.psm1') -Force
    $updateText = [IO.File]::ReadAllText((Join-Path $repoRoot 'template\.template\Update-Project.ps1'))
    $adoptText = [IO.File]::ReadAllText((Join-Path $repoRoot 'tools\adopt\Adoption.psm1'))
    $updateAst = [Management.Automation.Language.Parser]::ParseInput($updateText, [ref]$null, [ref]$null)
    $adoptAst = [Management.Automation.Language.Parser]::ParseInput($adoptText, [ref]$null, [ref]$null)
    $fn = $updateAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-PreReleaseAnswer' }, $true)
    $adoptFn = $adoptAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-PreReleaseAnswer' }, $true)
    $readerPattern = [regex]::Escape('^- pre-release:')
    Check 'pre-release-answer: the two copies of Get-PreReleaseAnswer are character for character the same' ($fn -and $adoptFn -and $fn.Extent.Text -ceq $adoptFn.Extent.Text) ''
    Check 'pre-release-answer: .template\Update-Project.ps1 reads the pre-release line only in Get-PreReleaseAnswer' (($fn -and [regex]::Matches($updateText, $readerPattern).Count -eq 1 -and $fn.Extent.Text.Contains('^- pre-release:')) -eq $true) ''
    Check 'pre-release-answer: tools\adopt\Adoption.psm1 reads the pre-release line only in Get-PreReleaseAnswer' (($adoptFn -and [regex]::Matches($adoptText, $readerPattern).Count -eq 1 -and $adoptFn.Extent.Text.Contains('^- pre-release:')) -eq $true) ''
    if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
    $untrackedText = "## Landing`n`n- pre-release: untracked`n"
    $answerCases = [ordered]@{
        'untracked'                = @{ Agents = $untrackedText; Want = 'untracked' }
        'backticks'                = @{ Agents = "## Landing`n`n- pre-release: ``untracked```n"; Want = 'untracked' }
        'double quotes'            = @{ Agents = "## Landing`n`n- pre-release: `"untracked`"`n"; Want = 'untracked' }
        'more words'               = @{ Agents = "## Landing`n`n- pre-release: untracked until 1.0`n"; Want = 'untracked' }
        'later tracked line wins'  = @{ Agents = "## Landing`n`n- pre-release: untracked`n- pre-release: tracked`n"; Want = 'tracked' }
        'later untracked line wins' = @{ Agents = "## Landing`n`n- pre-release: tracked`n- pre-release: untracked`n"; Want = 'untracked' }
        'tracked'                  = @{ Agents = "## Landing`n`n- pre-release: tracked`n"; Want = 'tracked' }
        'unknown value'            = @{ Agents = "## Landing`n`n- pre-release: sometimes`n"; Want = 'tracked' }
        'no line'                  = @{ Agents = "## Landing`n`n- draft: no`n"; Want = 'tracked' }
        'outside landing'          = @{ Agents = "## Other`n`n- pre-release: untracked`n`n## Landing`n`n- draft: no`n"; Want = 'tracked' }
        'CRLF'                     = @{ Agents = $untrackedText -replace "`n", "`r`n"; Want = 'untracked' }
        'no AGENTS.md'             = @{ Agents = $null; Want = 'tracked' }
    }
    foreach ($name in $answerCases.Keys) {
        $case = $answerCases[$name]
        $folder = Join-Path $Work "pre-release-answer-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        if ($null -ne $case.Agents) { [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $case.Agents) }
        Push-Location $folder
        try {
            $got = try { "$(Get-PreReleaseAnswer)" } catch { "threw: $_" }
            $adoptGot = if ((Get-Module Adoption).ExportedFunctions.ContainsKey('Get-PreReleaseAnswer')) { try { "$(Adoption\Get-PreReleaseAnswer)" } catch { "threw: $_" } } else { 'MISSING' }
        }
        finally { Pop-Location }
        Check "pre-release-answer: $name" ($got -ceq $case.Want) "got [$got], want [$($case.Want)]"
        Check "pre-release-answer: ${name}: the adoption answers the same" ($adoptGot -ceq $got) "update [$got], adopt [$adoptGot]"
    }
}
$preReleaseAnswer

# publisher-dispatch: Get-PublisherDispatchNote, run from inside each fixture folder, which is also the project.
$publisherDispatchNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-ReleasePolicyAnswer', 'Get-WorkflowEvents', 'Get-PublisherDispatchNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $noTrigger = "on:`n  release:`n    types: [published]`n"
    $dispatchCases = [ordered]@{
        'no trigger'         = @{ Release = 'tag+release'; Publisher = '.github/workflows/release.yml'; Files = @{ 'release.yml' = $noTrigger }; Want = @('.github/workflows/release.yml') }
        'block trigger'      = @{ Release = 'tag+release'; Publisher = '.github/workflows/release.yml'; Files = @{ 'release.yml' = "$noTrigger  workflow_dispatch:`n" }; Want = @() }
        'flow trigger'       = @{ Release = 'tag+release'; Publisher = '.github/workflows/release.yml'; Files = @{ 'release.yml' = "on: [release, workflow_dispatch]`n" }; Want = @() }
        'release: none'      = @{ Release = 'none'; Publisher = '.github/workflows/release.yml'; Files = @{ 'release.yml' = $noTrigger }; Want = @() }
        'two workflows'      = @{ Release = 'tag+release'; Publisher = '.github/workflows/a.yml, .github/workflows/b.yml'; Files = @{ 'a.yml' = "$noTrigger  workflow_dispatch:`n"; 'b.yml' = $noTrigger }; Want = @('.github/workflows/b.yml') }
        'no nuget_publisher' = @{ Release = 'tag+release'; Publisher = ''; Files = @{ 'release.yml' = $noTrigger }; Want = @() }
        'missing workflow'   = @{ Release = 'tag+release'; Publisher = '.github/workflows/gone.yml'; Files = @{}; Want = @(); Missing = @('.github/workflows/gone.yml') }
    }
    foreach ($name in $dispatchCases.Keys) {
        $case = $dispatchCases[$name]
        $folder = Join-Path $Work "publisher-dispatch-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), "## Landing`n`n- release: $($case.Release)`n")
        $answers = "nuget_package: true`n"
        if ($case.Publisher) { $answers += "nuget_publisher: $($case.Publisher)`n" }
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $answers)
        [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), "name: Tag and publish release`n")
        foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        Push-Location $folder
        try { $note = (Get-PublisherDispatchNote) -join "`n" }
        finally { Pop-Location }
        $named = @([regex]::Matches($note, '(?m)^(\S+) publishes this library''s NuGet packages \(the nuget_publisher answer\) and has no workflow_dispatch trigger\.') | ForEach-Object { $_.Groups[1].Value })
        $missingNamed = @([regex]::Matches($note, '(?m)^(\S+), which the nuget_publisher answer names as this library''s publishing workflow, doesn''t exist\.') | ForEach-Object { $_.Groups[1].Value })
        Check "publisher-dispatch: $name" ((($named -join ',') -eq ($case.Want -join ',')) -and (($missingNamed -join ',') -eq (@($case.Missing) -join ','))) "got [$note]"
    }
}
$publisherDispatchNote

# release-workflows: Get-ReleaseWorkflowNote, run from inside each fixture folder, which is also the project.
$releaseWorkflowNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-WorkflowEvents', 'Test-DispatchTagInput', 'Get-ReleaseWorkflowNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $good = "on:`n  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n        type: string`n"
    $noTrigger = "on:`n  release:`n    types: [published]`n"
    $noInput = "on:`n  workflow_dispatch:`n    inputs:`n      other:`n        type: string`n"
    $releaseCases = [ordered]@{
        'no answer'        = @{ Answer = ''; Files = @{ 'release.yml' = $noTrigger }; NoTrigger = @(); Missing = @() }
        'good workflow'    = @{ Answer = '.github/workflows/release.yml'; Files = @{ 'release.yml' = $good }; NoTrigger = @(); Missing = @() }
        'no trigger'       = @{ Answer = '.github/workflows/release.yml'; Files = @{ 'release.yml' = $noTrigger }; NoTrigger = @('.github/workflows/release.yml'); Missing = @() }
        'no tag input'     = @{ Answer = '.github/workflows/release.yml'; Files = @{ 'release.yml' = $noInput }; NoTrigger = @('.github/workflows/release.yml'); Missing = @() }
        'good workflow, CRLF'   = @{ Answer = '.github/workflows/release.yml'; Files = @{ 'release.yml' = ($good -replace "`n", "`r`n") }; NoTrigger = @(); Missing = @() }
        'no tag input, CRLF'    = @{ Answer = '.github/workflows/release.yml'; Files = @{ 'release.yml' = ($noInput -replace "`n", "`r`n") }; NoTrigger = @('.github/workflows/release.yml'); Missing = @() }
        'missing workflow' = @{ Answer = '.github/workflows/gone.yml'; Files = @{}; NoTrigger = @(); Missing = @('.github/workflows/gone.yml') }
        'two workflows'   = @{ Answer = '.github/workflows/a.yml, .github/workflows/b.yml'; Files = @{ 'a.yml' = $good; 'b.yml' = $noTrigger }; NoTrigger = @('.github/workflows/b.yml'); Missing = @() }
    }
    foreach ($name in $releaseCases.Keys) {
        $case = $releaseCases[$name]
        $folder = Join-Path $Work "release-workflows-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        $answers = "container_dockerfile: Dockerfile`n"
        if ($case.Answer) { $answers += "container_release_workflows: $($case.Answer)`n" }
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $answers)
        foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        Push-Location $folder
        try { $note = (Get-ReleaseWorkflowNote) -join "`n" }
        finally { Pop-Location }
        $named = @([regex]::Matches($note, '(?m)^(\S+), which the container_release_workflows answer names, has no workflow_dispatch trigger with a tag input\.') | ForEach-Object { $_.Groups[1].Value })
        $missingNamed = @([regex]::Matches($note, '(?m)^(\S+), which the container_release_workflows answer names, doesn''t exist\.') | ForEach-Object { $_.Groups[1].Value })
        Check "release-workflows: $name" ((($named -join ',') -eq ($case.NoTrigger -join ',')) -and (($missingNamed -join ',') -eq ($case.Missing -join ','))) "got [$note]"
    }
    $publishAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Publish-Release.ps1'), [ref]$null, [ref]$null)
    $isTagInput = { param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-DispatchTagInput' }
    $tagInputCopy = $ast.Find($isTagInput, $true)
    $tagInputOriginal = $publishAst.Find($isTagInput, $true)
    Check 'release-workflows: Update-Project.ps1''s Test-DispatchTagInput is Publish-Release.ps1''s, character for character' ($tagInputCopy -and $tagInputOriginal -and $tagInputCopy.Extent.Text -eq $tagInputOriginal.Extent.Text)
}
$releaseWorkflowNote

# release-note: Get-ReleasePolicyNote, run from inside each fixture folder, which is also the project.
$releasePolicyNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-ReleasePolicyAnswer', 'Get-WorkflowEvents', 'Get-ReleasePolicyNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $noTrigger = "on:`n  release:`n    types: [published]`n"
    $library = "nuget_package: true`n"
    $own = $library + "nuget_publisher: .github/workflows/release.yml`n"
    $imageAnswers = "stack: python`ncontainer_dockerfile: Dockerfile`n"
    $imageFiles = @{ 'publish-image.yml' = "$noTrigger  workflow_dispatch:`n" }
    $chartAnswers = "stack: python`nhelm_chart: charts/api`n"
    $chartFiles = @{ 'publish-chart.yml' = "$noTrigger  workflow_dispatch:`n" }
    $noteCases = [ordered]@{
        'release: none'                = @{ Landing = '- release: none'; Answers = $library; Want = @("AGENTS.md's Landing section says release: none,", 'tags nothing, publishes no GitHub release', '  - release: tag+release', '.github/workflows/publish.yml, which publishes the packages', 'ADR-0016 and ADR-0137', 'already tagged and has its GitHub release', './.template/Publish-Release.ps1 -Policy then prints tag+release', 'as the template''s ADR-0032 item 2 says', "`n  - Merging a release's pull request now tags the release") }
        'no release line'              = @{ Landing = '- integrate: pull-request'; Answers = $library; Want = @('says release: none,', '  - release: tag+release') }
        'release: tag'                 = @{ Landing = '- release: tag'; Answers = $library; Want = @('says release: tag,', 'tags the release but publishes no GitHub release') }
        'release: tag+release'         = @{ Landing = '- release: tag+release'; Answers = $library }
        'own publisher with trigger'   = @{ Landing = '- release: none'; Answers = $own; Files = @{ 'release.yml' = "$noTrigger  workflow_dispatch:`n" }; Want = @(".github/workflows/release.yml, this library's own publishing workflow"); Not = @('publish.yml') }
        'own publisher, no trigger'    = @{ Landing = '- release: none'; Answers = $own; Files = @{ 'release.yml' = $noTrigger } }
        'own publisher missing'        = @{ Landing = '- release: none'; Answers = $own }
        'not a library'                = @{ Landing = '- release: none'; Answers = "stack: python`n" }
        'no tag-release.yml'           = @{ Landing = '- release: none'; Answers = $library; NoTagRelease = $true }
        'image, release: none'         = @{ Landing = '- release: none'; Answers = $imageAnswers; Files = $imageFiles; Want = @("AGENTS.md's Landing section says release: none,", 'The template gives a project that builds a container image release: tag+release', 'then starts .github/workflows/publish-image.yml, which pushes the container image to the GitHub container registry and records it on the release', '(the template''s ADR-0016 and ADR-0071,', '  - release: tag+release', 'starts the publishing workflow for it', 'the template gives a project with release: tag+release', 'starts the image publishing (release: tag+release in AGENTS.md)'); Not = @('ADR-0137', 'library', 'nuget', 'publish.yml,') }
        'image, release: tag'          = @{ Landing = '- release: tag'; Answers = $imageAnswers; Files = $imageFiles; Want = @('says release: tag,', 'tags the release but publishes no GitHub release', 'then starts .github/workflows/publish-image.yml, which pushes'); Not = @('renders no .github/workflows/publish-image.yml') }
        'image, release: tag+release'  = @{ Landing = '- release: tag+release'; Answers = $imageAnswers; Files = $imageFiles }
        'image, no publish-image.yml'  = @{ Landing = '- release: none'; Answers = $imageAnswers; Want = @("AGENTS.md's Landing section says release: none,", 'the template renders no .github/workflows/publish-image.yml', '(the template''s ADR-0074)') }
        'image, release: tag, no publish-image.yml' = @{ Landing = '- release: tag'; Answers = $imageAnswers }
        'image, no trigger'            = @{ Landing = '- release: none'; Answers = $imageAnswers; Files = @{ 'publish-image.yml' = $noTrigger } }
        'library and image'            = @{ Landing = '- release: none'; Answers = $library + "container_dockerfile: Dockerfile`n"; Files = $imageFiles; Want = @('The template gives a .NET library on GitHub, and a project that builds a container image, release: tag+release', 'then starts .github/workflows/publish.yml, which publishes the packages to nuget.org through trusted publishing, and .github/workflows/publish-image.yml, which pushes the container image', '(the template''s ADR-0016, ADR-0071 and ADR-0137,', 'starts the publishing workflows for it', 'the template gives a library with release: tag+release', 'starts the package and image publishing'); Once = @("AGENTS.md's Landing section says release:", "`n  - release: tag+release`n", "`n  - Merging a release's pull request") }
        'chart, release: none'         = @{ Landing = '- release: none'; Answers = $chartAnswers; Want = @("AGENTS.md's Landing section says release: none,", 'The template gives a project that publishes Helm charts release: tag+release', '.github/workflows/publish-chart.yml, which pushes the Helm charts', 'the template renders no .github/workflows/publish-chart.yml', '(the template''s ADR-0016 and ADR-0076', 'starts the chart publishing') }
        'chart, release: tag'          = @{ Landing = '- release: tag'; Answers = $chartAnswers; Files = $chartFiles; Want = @('says release: tag,', '.github/workflows/publish-chart.yml, which pushes the Helm charts'); Not = @('the template renders no') }
        'chart, release: tag, no publish-chart.yml' = @{ Landing = '- release: tag'; Answers = $chartAnswers }
        'image and chart'              = @{ Landing = '- release: none'; Answers = $imageAnswers + "helm_chart: charts/api`n"; Files = $imageFiles; Want = @('The template gives a project that builds a container image, and a project that publishes Helm charts, release: tag+release', 'once every image is recorded, .github/workflows/publish-chart.yml', '(the template''s ADR-0016, ADR-0071 and ADR-0076', 'the template renders no .github/workflows/publish-chart.yml') }
    }
    foreach ($name in $noteCases.Keys) {
        $case = $noteCases[$name]
        $folder = Join-Path $Work "release-note-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), "## Landing`n`n$($case.Landing)`n")
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $case.Answers)
        if (-not $case.NoTagRelease) { [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), "name: Tag and publish release`n") }
        foreach ($file in $case.Files.Keys) { [IO.File]::WriteAllText((Join-Path $workflows $file), $case.Files[$file]) }
        Push-Location $folder
        try { $note = (Get-ReleasePolicyNote) -join "`n" }
        finally { Pop-Location }
        if ($case.Want.Count) {
            $missing = @($case.Want | Where-Object { -not $note.Contains($_) })
            $unwanted = @($case.Not | Where-Object { $note.Contains($_) })
            $repeated = @($case.Once | Where-Object { $_ -and [regex]::Matches($note, [regex]::Escape($_)).Count -ne 1 })
            Check "release-note: $name" (-not $missing.Count -and -not $unwanted.Count -and -not $repeated.Count) "missing [$($missing -join '], [')], unwanted [$($unwanted -join '], [')], not once [$($repeated -join '], [')] in [$note]"
        }
        else { Check "release-note: $name" (-not $note.Trim()) "got [$note]" }
    }
}
$releasePolicyNote

# publish-dispatch: the condition of the publish.yml workflow_dispatch warning, taken from each script's text and run from
# inside each fixture folder, which is also the project.
$publishDispatch = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-WorkflowEvents') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $conditionPattern = '(?m)^\s*if \((\(Test-Path -LiteralPath \.github/workflows/tag-release\.yml\) -and \(Test-Path -LiteralPath \.github/workflows/publish\.yml\) -and [^\r\n]*)\) \{\r?$'
    $updateCondition = [regex]::Match((Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'template\.template\Update-Project.ps1')), $conditionPattern).Groups[1].Value
    $adoptCondition = [regex]::Match((Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'Adopt-Project.ps1')), $conditionPattern).Groups[1].Value
    Check 'publish-dispatch: Update-Project.ps1 and Adopt-Project.ps1 each have the condition of the publish.yml workflow_dispatch warning' ($updateCondition -and $adoptCondition) "update [$updateCondition], adopt [$adoptCondition]"
    if (-not ($updateCondition -and $adoptCondition)) { return }
    $updateWarns = [scriptblock]::Create($updateCondition)
    $adoptWarns = [scriptblock]::Create($adoptCondition)
    $noTrigger = "name: Publish`non:`n  release:`n    types: [published]`n"
    $publishCases = [ordered]@{
        'no trigger'    = @{ Publish = $noTrigger; Want = $true }
        'block trigger' = @{ Publish = "$noTrigger  workflow_dispatch:`n    inputs:`n      tag:`n        required: true`n"; Want = $false }
        'flow trigger'  = @{ Publish = "name: Publish`non: [release, workflow_dispatch]`n"; Want = $false }
    }
    foreach ($name in $publishCases.Keys) {
        $case = $publishCases[$name]
        $folder = Join-Path $Work "publish-dispatch-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $workflows 'tag-release.yml'), "name: Tag and publish release`n")
        [IO.File]::WriteAllText((Join-Path $workflows 'publish.yml'), $case.Publish)
        Push-Location $folder
        try { $got = [bool](& $updateWarns); $adoptGot = [bool](& $adoptWarns) }
        finally { Pop-Location }
        Check "publish-dispatch: $name" ($got -eq $case.Want) "warns [$got], want [$($case.Want)]"
        Check "publish-dispatch: ${name}: the adoption warns the same" ($adoptGot -eq $got) "update [$got], adopt [$adoptGot]"
    }
}
$publishDispatch

# badge: Get-BadgeReminder, run from inside each fixture folder, which is also the project.
$badgeReminder = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-BadgeReminder') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $line = '[![OpenSSF Best Practices](https://www.bestpractices.dev/projects/16752/badge)](https://www.bestpractices.dev/projects/16752)'
    $badgeCases = [ordered]@{
        'registered, no badge'   = @{ Answers = "best_practices_project: '16752'`n"; Readme = "# Title`n"; Line = $true }
        'registered, has badge'  = @{ Answers = "best_practices_project: '16752'`n"; Readme = "$line`n# Title`n"; Line = $false }
        'not registered'         = @{ Answers = "stack: node`n"; Readme = "# Title`n"; Line = $false }
    }
    foreach ($name in $badgeCases.Keys) {
        $folder = Join-Path $Work "badge-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $badgeCases[$name].Answers)
        [IO.File]::WriteAllText((Join-Path $folder 'README.md'), $badgeCases[$name].Readme)
        # Set-Variable: only the loaded function reads project, which the script analyzer can't see.
        Set-Variable -Name project -Value $folder
        Push-Location $folder
        try { $note = (Get-BadgeReminder) -join "`n" }
        finally { Pop-Location }
        if ($badgeCases[$name].Line) { Check "badge: $name" ($note.Contains($line)) "got [$note]" }
        else { Check "badge: $name" (-not $note.Trim()) "got [$note]" }
    }
}
$badgeReminder

# code-review: Get-CodeReviewNote, run from inside each fixture folder, which is also the project.
$codeReviewNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    # Invoke-HostApi and Get-RulesetAnswer are loaded only when the script has them, so a missing one fails its cases
    # below instead of stopping the run.
    foreach ($fnName in 'Invoke-HostApi', 'Get-RulesetAnswer', 'Get-CodeReviewNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
    }
    $pin = 'NCodeGroup/code-review@0123456789abcdef0123456789abcdef01234567'
    $review = { param([string]$Tag, [bool]$Approve) "jobs:`n  review:`n    steps:`n      - uses: $pin # $Tag`n        with:`n$(if ($Approve) { "          approve: true`n          approver-private-key: `${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}`n" })" }
    $reviewCases = [ordered]@{
        'old pin, no approve, draft no' = @{ Workflow = (& $review 'v1.3.0' $false); Agents = "# P`n`n## Landing`n`n- draft: no`n"; Want = @('pins NCodeGroup/code-review v1.3.0', 'passes no approve: true', 'says draft: no', 'Set-RepositoryBaseline.ps1 again', 'pin v1.5.0 or later and pass approve: true and approver-private-key:', 'set - draft: yes'); Not = @('cooldown', 'commented exception', '2026-11-2') }
        'current'                       = @{ Workflow = (& $review 'v1.5.0' $true); Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @(); Not = @() }
        'newer, two jobs'               = @{ Workflow = (& $review 'v1.10.0' $true) + "      - uses: $pin # v1.12.1`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @(); Not = @() }
        'no draft line'                 = @{ Workflow = (& $review 'v1.5.0' $true); Agents = "# P`n`n## Landing`n`n- integrate: pull-request`n"; Want = @('has no draft line', 'set - draft: yes'); Not = @('pins', 'passes no approve', 'pin v1.5.0', 'Enable-CodeReview.ps1', 'Set-RepositoryBaseline.ps1') }
        'draft no alone'                = @{ Workflow = (& $review 'v1.9.0' $true); Agents = "# P`n`n## Landing`n`n- draft: no`n- merge: person`n"; Want = @('says draft: no', 'set - draft: yes'); Not = @('pin v1.5.0', 'pass approve', 'Enable-CodeReview.ps1', 'Set-RepositoryBaseline.ps1') }
        'draft no under merge: auto'    = @{ Workflow = (& $review 'v1.9.0' $true); Agents = "# P`n`n## Landing`n`n- draft: no`n- merge: auto`n"; Want = @(); Not = @() }
        'tag pin, no comment'           = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: NCodeGroup/code-review@v1.3.0`n        with:`n          approve: true`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('pins NCodeGroup/code-review v1.3.0'); Not = @('passes no approve', 'says draft', 'has no draft line') }
        'approve without approver key'  = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: $pin # v1.5.0`n        with:`n          approve: true`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('has no approver-private-key input', 'Enable-CodeReview.ps1 -ApproverPrivateKeyPath', 'pass approver-private-key:'); Not = @('pins', 'passes no approve: true', 'pass approve: true', 'pin v1.5.0', 'draft: yes') }
        'empty approver key before another input' = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: $pin # v1.5.0`n        with:`n          approve: true`n          approver-private-key:`n          model: sonnet`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('has no approver-private-key input'); Not = @('pins', 'passes no approve: true') }
        'approver key of only a comment' = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: $pin # v1.5.0`n        with:`n          approve: true`n          approver-private-key: # none`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('has no approver-private-key input'); Not = @('pins', 'passes no approve: true') }
        'approve with true on the next line' = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: $pin # v1.5.0`n        with:`n          approve:`n            true`n          approver-private-key: `${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('passes no approve: true'); Not = @('has no approver-private-key input', 'pins') }
        'pin before the approver'       = @{ Workflow = (& $review 'v1.4.0' $true); Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @('pins NCodeGroup/code-review v1.4.0', 'pin v1.5.0 or later', 'Set-RepositoryBaseline.ps1 again'); Not = @('has no approver-private-key input', 'pass approve', 'Enable-CodeReview.ps1') }
        'pin comment in other digits'   = @{ Workflow = (& $review "v$([char]0x0661).3.0" $true); Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @(); Not = @() }
        'tag pin in other digits'       = @{ Workflow = "jobs:`n  review:`n    steps:`n      - uses: NCodeGroup/code-review@v$([char]0x0661).3.0`n        with:`n          approve: true`n          approver-private-key: `${{ secrets.NCODE_REVIEW_APPROVER_PRIVATE_KEY }}`n"; Agents = "# P`n`n## Landing`n`n- draft: yes`n"; Want = @(); Not = @() }
        'no code-review.yml'            = @{ Workflow = $null; Agents = "# P`n`n## Landing`n`n- draft: no`n"; Want = @(); Not = @() }
    }
    foreach ($name in $reviewCases.Keys) {
        $case = $reviewCases[$name]
        $folder = Join-Path $Work "code-review-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), $case.Agents)
        if ($case.Workflow) { [IO.File]::WriteAllText((Join-Path $workflows 'code-review.yml'), $case.Workflow) }
        Push-Location $folder
        try { $note = (Get-CodeReviewNote) -join "`n" }
        finally { Pop-Location }
        if ($case.Want.Count) {
            $missing = @($case.Want | Where-Object { -not $note.Contains($_) })
            $unwanted = @($case.Not | Where-Object { $note.Contains($_) })
            Check "code-review: $name" (-not $missing.Count -and -not $unwanted.Count) "missing [$($missing -join '], [')], unwanted [$($unwanted -join '], [')] in [$note]"
        }
        else { Check "code-review: $name" (-not $note.Trim()) "got [$note]" }
    }
    # Invoke-HostApi is a copy of workflow/Get-PlanState.ps1's, which projects get on its own; the copies must match.
    $bodies = foreach ($file in (Join-Path $repoRoot 'template/.template/Update-Project.ps1'), (Join-Path $repoRoot 'workflow/Get-PlanState.ps1')) {
        $copyAst = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
        $copy = $copyAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-HostApi' }, $true)
        if ($copy) { $copy.Extent.Text -replace '\r\n', "`n" } else { '' }
    }
    Check 'code-review: Invoke-HostApi is character for character the one in workflow/Get-PlanState.ps1' ($bodies[0] -and $bodies[0] -ceq $bodies[1]) 'the two functions differ, or one is missing'
    # Each of the update's calls passes the origin's repository, so a project whose rulesets GitHub refuses never gets
    # the note.
    $callSites = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Get-CodeReviewNote' }, $true))
    $wrongSites = @($callSites | Where-Object { $_.CommandElements.Count -ne 2 -or $_.CommandElements[1].Extent.Text -cne '$originRepository' })
    Check 'code-review: each of the update''s calls passes $originRepository' ($callSites.Count -ge 2 -and -not $wrongSites.Count) "calls [$(($callSites | ForEach-Object { $_.Extent.Text }) -join '|')]"
    # Where GitHub refuses the repository's rulesets and asks for an upgrade, as for a private repository on GitHub Free,
    # no ruleset can require the approval (ADR-0056, ADR-0064), so the note is left out. Where the read gives no answer,
    # the note says that its fix may not apply. A stand-in for gh records its arguments and answers the rulesets read as
    # CODE_REVIEW_TEST_GH says.
    $bin = Join-Path $Work 'code-review-bin'
    $empty = Join-Path $Work 'code-review-empty'
    $calls = Join-Path $Work 'code-review-calls.log'
    New-Item -ItemType Directory -Force $bin, $empty | Out-Null
    [IO.File]::WriteAllText((Join-Path $bin 'gh.ps1'), @'
Add-Content -LiteralPath $env:CODE_REVIEW_TEST_CALLS -Value ($args -join ' ')
switch ($env:CODE_REVIEW_TEST_GH) {
    'upgrade' { 'HTTP/2.0 403 Forbidden'; 'Content-Type: application/json; charset=utf-8'; ''; '{"message":"Upgrade to GitHub Pro or make this repository public to enable this feature.","status":"403"}'; exit 1 }
    'forbidden' { 'HTTP/2.0 403 Forbidden'; ''; '{"message":"Resource not accessible by integration","status":"403"}'; exit 1 }
    'not-json' { 'HTTP/2.0 403 Forbidden'; ''; 'Upgrade to GitHub Pro or make this repository public to enable this feature.'; exit 1 }
    'readable' { 'HTTP/2.0 200 OK'; ''; '[]' }
    'silent' { exit 1 }
}
exit 0
'@)
    $saved = @{}
    foreach ($savedName in 'PATH', 'CODE_REVIEW_TEST_GH', 'CODE_REVIEW_TEST_CALLS') { $saved[$savedName] = [Environment]::GetEnvironmentVariable($savedName) }
    try {
        $env:CODE_REVIEW_TEST_CALLS = $calls
        $incomplete = & $review 'v1.5.0' $false
        $complete = & $review 'v1.5.0' $true
        $rulesetCases = [ordered]@{
            'rulesets refused'                    = @{ Gh = 'upgrade'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $false; Call = $true }
            'rulesets refused, setup complete'    = @{ Gh = 'upgrade'; Repository = 'example/demo'; Workflow = $complete; Draft = 'yes'; Note = $false; Call = $false }
            'rulesets readable'                   = @{ Gh = 'readable'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $false; Call = $true }
            'rulesets refused for another reason' = @{ Gh = 'forbidden'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $true; Call = $true }
            'refusal without JSON'                = @{ Gh = 'not-json'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $true; Call = $true }
            'gh answers nothing'                  = @{ Gh = 'silent'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $true; Call = $true }
            'no GitHub repository'                = @{ Gh = 'upgrade'; Repository = ''; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $true; Call = $false }
            'no gh'                               = @{ Gh = 'none'; Repository = 'example/demo'; Workflow = $incomplete; Draft = 'no'; Note = $true; Maybe = $true; Call = $false }
        }
        foreach ($name in $rulesetCases.Keys) {
            $case = $rulesetCases[$name]
            $folder = Join-Path $Work "code-review-$($name -replace '\W+', '-')"
            $null = New-Item -ItemType Directory -Path (Join-Path $folder '.github/workflows') -Force
            [IO.File]::WriteAllText((Join-Path $folder 'AGENTS.md'), "# P`n`n## Landing`n`n- draft: $($case.Draft)`n")
            [IO.File]::WriteAllText((Join-Path $folder '.github/workflows/code-review.yml'), $case.Workflow)
            if (Test-Path -LiteralPath $calls) { Remove-Item -LiteralPath $calls -Force }
            $env:CODE_REVIEW_TEST_GH = $case.Gh
            $env:PATH = if ($case.Gh -eq 'none') { $empty } else { $bin + [IO.Path]::PathSeparator + $saved['PATH'] }
            $resolved = (Get-Command gh -ErrorAction SilentlyContinue | Select-Object -First 1).Source
            if ($case.Gh -ne 'none' -and -not ($resolved -and $resolved.StartsWith($bin))) {
                $env:PATH = $saved['PATH']
                Check "code-review: $name" $false "gh resolves to [$resolved], not the stand-in in $bin"
                continue
            }
            Push-Location $folder
            try { $note = (Get-CodeReviewNote $case.Repository) -join "`n" }
            finally { Pop-Location; $env:PATH = $saved['PATH'] }
            $logged = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls })
            $callOk = if ($case.Call) { ($logged -join '|') -ceq 'api --include repos/example/demo/rulesets' } else { -not $logged.Count }
            $noteOk = if ($case.Note) { $note.Contains('passes no approve: true') -and $note.Contains('Set-RepositoryBaseline.ps1 again') } else { -not $note.Trim() }
            Check "code-review: $name" ($noteOk -and $callOk) "calls [$($logged -join '|')], note [$note]"
            if ($case.Note) {
                $maybe = $note.Contains('Where it is a private repository on GitHub Free, no ruleset can require the approval, so change nothing') -and $note.Contains('Otherwise, to fix it, ')
                Check "code-review: $name, the note $(if ($case.Maybe) { 'says when to change nothing' } else { 'asks for the change without a condition' })" ($maybe -eq $case.Maybe) "note [$note]"
            }
        }
    }
    finally {
        foreach ($savedName in $saved.Keys) { [Environment]::SetEnvironmentVariable($savedName, $saved[$savedName]) }
    }
}
$codeReviewNote

# codeql: Get-CodeQLWorkflowNote takes the update's changes and reads no folder.
$codeqlNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CodeQLWorkflowNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $codeqlCases = [ordered]@{
        'added'                       = @{ Change = [pscustomobject]@{ Kind = 'added'; File = '.github/workflows/codeql.yml' }; Repository = 'NCodeGroup/brand'; Want = $true }
        'added, origin not on GitHub' = @{ Change = [pscustomobject]@{ Kind = 'added'; File = '.github/workflows/codeql.yml' }; Repository = ''; Want = $true }
        'modified'                    = @{ Change = [pscustomobject]@{ Kind = 'modified'; File = '.github/workflows/codeql.yml' }; Repository = 'NCodeGroup/brand'; Want = $false }
        'another file added'          = @{ Change = [pscustomobject]@{ Kind = 'added'; File = '.github/workflows/ci.yml' }; Repository = 'NCodeGroup/brand'; Want = $false }
    }
    foreach ($name in $codeqlCases.Keys) {
        $case = $codeqlCases[$name]
        $note = (Get-CodeQLWorkflowNote @($case.Change) $case.Repository) -join "`n"
        if ($case.Want) {
            # The default setup goes off before the pull request merges, or its Analyze jobs can't pass (ADR-0044): the
            # languages are listed first, since the setup lists none once it is off.
            $commands = if ($case.Repository) {
                'gh api -X PATCH repos/NCodeGroup/brand/code-scanning/default-setup -f state=not-configured', 'tools/Set-RepositoryBaseline.ps1 -Repo NCodeGroup/brand from the template''s clone'
            }
            else { 'gh api -X PATCH repos/<owner>/<name>/code-scanning/default-setup -f state=not-configured', 'tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name> from the template''s clone' }
            $missing = @(@('.github/workflows/codeql.yml', 'Set-RepositoryBaseline.ps1', 'Enabled with advanced setup allowed', 'Before you merge', '--jq .languages', 'Re-run the pull request''s failed Analyze jobs') + $commands | Where-Object { -not $note.Contains($_) })
            $ordered = $note.IndexOf('--jq .languages') -ge 0 -and $note.IndexOf('--jq .languages') -lt $note.IndexOf('state=not-configured')
            Check "codeql: $name" (-not $missing.Count -and $ordered -and -not $note.Contains('once this update merges, you run') -and -not $note.Contains(' -Owner ')) "missing [$($missing -join '], [')], languages before the switch: $ordered, in [$note]"
        }
        else { Check "codeql: $name" (-not $note.Trim()) "got [$note]" }
    }
}
$codeqlNote

# baseline: Get-BaselineNote takes the origin's Owner/Name and the repository answer, and reads no folder.
$baselineNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-BaselineNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    $note = (Get-BaselineNote 'NCodeGroup/Buffers') -join "`n"
    Check 'baseline: an update names the baseline command with the origin''s Owner/Name' $note.Contains('tools/Set-RepositoryBaseline.ps1 -Repo NCodeGroup/Buffers.') "got [$note]"
    $none = (Get-BaselineNote '') -join "`n"
    Check 'baseline: no GitHub origin, no note' (-not $none.Trim()) "got [$none]"
    $renamed = (Get-BaselineNote 'Owner/Old' 'Owner/New') -join "`n"
    Check 'baseline: an update that sets another repository answer names that Owner/Name, not the origin''s' $renamed.Contains('tools/Set-RepositoryBaseline.ps1 -Repo Owner/New.') "got [$renamed]"
}
$baselineNote

# codeql-visibility: Get-CodeQLVisibilityNote, run from inside each fixture folder.
$codeqlVisibilityNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-CodeQLVisibilityNote' }, $true)
    . ([scriptblock]::Create($fn.Extent.Text))
    function Get-RepositoryVisibility([string]$Repository) { [pscustomobject]@{ Private = $case.Private; Reason = 'the stub says so' } }
    $templateCodeql = Get-Content -LiteralPath (Join-Path $repoRoot 'template/.github/workflows/codeql.yml.jinja') -Raw
    $visibilityCases = [ordered]@{
        'no condition'            = @{ Text = "jobs:`n  analyze:`n    runs-on: ubuntu-latest`n"; Private = $null; Want = $true }
        'the read only in a comment' = @{ Text = "jobs:`n  analyze:`n    # gh api repos/x --jq .private`n    runs-on: ubuntu-latest`n"; Private = $null; Want = $true }
        'the template''s codeql.yml' = @{ Text = $templateCodeql; Private = $null; Want = $false }
        'no codeql.yml'           = @{ Text = $null; Private = $null; Want = $false }
        'a public repository'     = @{ Text = "jobs:`n  analyze:`n    runs-on: ubuntu-latest`n"; Private = $false; Want = $false }
        'a private repository'    = @{ Text = "jobs:`n  analyze:`n    runs-on: ubuntu-latest`n"; Private = $true; Want = $true }
    }
    foreach ($name in $visibilityCases.Keys) {
        $case = $visibilityCases[$name]
        $folder = Join-Path $Work "codeql-visibility-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $workflows -Force
        if ($null -ne $case.Text) { Set-Content -LiteralPath (Join-Path $workflows 'codeql.yml') -Value $case.Text -NoNewline }
        Push-Location $folder
        try { $note = (Get-CodeQLVisibilityNote 'owner/name') -join "`n" }
        finally { Pop-Location }
        if ($case.Want) {
            $who = if ($case.Private) { 'this repository is private' } else { 'couldn''t say whether this repository is private (the stub says so)' }
            $missing = @('if: needs.languages.outputs.public', 'ADR-0056', 'ADR-0047', $who | Where-Object { -not $note.Contains($_) })
            Check "codeql-visibility: $name" (-not $missing.Count) "missing [$($missing -join '], [')] in [$note]"
        }
        else { Check "codeql-visibility: $name" (-not $note.Trim()) "got [$note]" }
    }
}
$codeqlVisibilityNote

# immutable: Get-ImmutableReleaseNote, run from inside each fixture folder, which is also the project.
$immutableNote = & {
    $updateScript = Join-Path $repoRoot 'template\.template\Update-Project.ps1'
    $ast = [Management.Automation.Language.Parser]::ParseFile($updateScript, [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-WorkflowEvents', 'Test-ReleaseAssetWorkflow', 'Get-ImmutableReleaseNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $paragraph = "## Verify a Release`n`nReleases are immutable: once one is published.`n"
    $releaseEvent = "on:`n  release:`n    types: [published]`n"
    $draftPublish = "on:`n  workflow_dispatch:`njobs:`n  attach:`n    runs-on: x`n    steps:`n      - run: |`n          gh release create v1.0.0 --draft --verify-tag`n          if (`$LASTEXITCODE) { throw `"gh release create failed.`" }`n          gh release upload v1.0.0 dist/app.tgz --clobber`n          gh release edit v1.0.0 --draft=false`n"
    $immutableCases = [ordered]@{
        'paragraph, release workflow'    = @{ Security = $paragraph; File = 'publish.yml'; Workflow = $releaseEvent; Offered = $false; Want = @('SECURITY.md says', '.github/workflows/publish.yml', 'Delete the paragraph') }
        'offered, upload workflow'       = @{ Security = "# Security`n"; File = 'attach.yml'; Workflow = "on: workflow_dispatch`njobs:`n  a:`n    steps:`n      - run: gh release upload v1.0.0 dist/app.tgz`n"; Offered = $true; Want = @('The template''s change to SECURITY.md above', 'Leave out the paragraph') }
        'paragraph, no release workflow' = @{ Security = $paragraph; File = 'tag-release.yml'; Workflow = "on:`n  push:`njobs:`n  release:`n    runs-on: x`n"; Offered = $false; Want = @() }
        'no paragraph'                   = @{ Security = "# Security`n"; File = 'publish.yml'; Workflow = $releaseEvent; Offered = $false; Want = @() }
        'paragraph, upload in a comment' = @{ Security = $paragraph; File = 'notes.yml'; Workflow = "on: workflow_dispatch`njobs:`n  a:`n    runs-on: x`n    steps:`n      # gh release upload runs in attach.yml`n      - run: echo hi`n"; Offered = $false; Want = @() }
        'paragraph, draft-then-publish workflow' = @{ Security = $paragraph; File = 'publish.yml'; Workflow = $draftPublish; Offered = $false; Want = @() }
        'paragraph, mutable_releases answer' = @{ Security = $paragraph; File = 'ci.yml'; Workflow = "on:`n  push:`njobs:`n  build:`n    runs-on: x`n"; Answers = "stack: python`nmutable_releases: true`n"; Offered = $false; Want = @('SECURITY.md says releases are immutable, but the mutable_releases answer in .copier-answers.yml is true, so', 'ADR-0028 and ADR-0903', 'Delete the paragraph') }
        'paragraph, release workflow and mutable_releases answer' = @{ Security = $paragraph; File = 'publish.yml'; Workflow = $releaseEvent; Answers = "mutable_releases: true`n"; Offered = $false; Want = @('.github/workflows/publish.yml run on a release event or upload release assets, which an immutable release refuses once it is published, and the mutable_releases answer in .copier-answers.yml is true', 'Delete the paragraph') }
        'no paragraph, mutable_releases answer' = @{ Security = "# Security`n"; File = 'ci.yml'; Workflow = "on:`n  push:`n"; Answers = "mutable_releases: true`n"; Offered = $false; Want = @() }
        'paragraph, answers without mutable_releases' = @{ Security = $paragraph; File = 'ci.yml'; Workflow = "on:`n  push:`n"; Answers = "stack: python`n"; Offered = $false; Want = @() }
        'paragraph, mutable_releases answer, no workflows folder' = @{ Security = $paragraph; Answers = "mutable_releases: true`n"; Offered = $false; Want = @('SECURITY.md says releases are immutable, but the mutable_releases answer in .copier-answers.yml is true, so', 'Delete the paragraph') }
        'paragraph, no workflows folder' = @{ Security = $paragraph; Offered = $false; Want = @() }
    }
    foreach ($name in $immutableCases.Keys) {
        $case = $immutableCases[$name]
        $folder = Join-Path $Work "immutable-$($name -replace '\W+', '-')"
        $workflows = Join-Path $folder '.github/workflows'
        $null = New-Item -ItemType Directory -Path $folder -Force
        [IO.File]::WriteAllText((Join-Path $folder 'SECURITY.md'), $case.Security)
        if ($case.File) {
            $null = New-Item -ItemType Directory -Path $workflows -Force
            [IO.File]::WriteAllText((Join-Path $workflows $case.File), $case.Workflow)
        }
        if ($case.Answers) { [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $case.Answers) }
        Push-Location $folder
        try { $note = (Get-ImmutableReleaseNote $case.Offered) -join "`n" }
        finally { Pop-Location }
        if ($case.Want.Count) {
            $missing = @($case.Want | Where-Object { -not $note.Contains($_) })
            Check "immutable: $name" (-not $missing.Count) "missing [$($missing -join '], [')] in [$note]"
        }
        else { Check "immutable: $name" (-not $note.Trim()) "got [$note]" }
    }

    # copies: the two functions copied into Update-Project.ps1 match the ones in tools/Set-RepositoryBaseline.ps1.
    $baselineAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'tools\Set-RepositoryBaseline.ps1'), [ref]$null, [ref]$null)
    $differ = foreach ($fnName in 'Get-WorkflowEvents', 'Test-ReleaseAssetWorkflow') {
        $isFn = { param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }
        $copy = $ast.Find($isFn, $true)
        $original = $baselineAst.Find($isFn, $true)
        if (-not $copy -or -not $original -or $copy.Extent.Text -ne $original.Extent.Text) { $fnName }
    }
    Check 'copies: Get-WorkflowEvents and Test-ReleaseAssetWorkflow match tools/Set-RepositoryBaseline.ps1''s' (-not $differ) "differ: [$($differ -join ', ')]"
    $adoptAst = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'Adopt-Project.ps1'), [ref]$null, [ref]$null)
    $adoptDiffer = foreach ($fnName in 'Get-WorkflowEvents', 'Test-ReleaseAssetWorkflow', 'Get-ImmutableReleaseNote', 'Get-PublisherDispatchNote', 'Get-ReleasePolicyNote', 'Get-CodeQLWorkflowNote', 'Get-DevContainerNote') {
        $isFn = { param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }
        $copy = $adoptAst.Find($isFn, $true)
        $original = $ast.Find($isFn, $true)
        if (-not $copy -or -not $original -or $copy.Extent.Text -ne $original.Extent.Text) { $fnName }
    }
    Check 'copies: Adopt-Project.ps1''s Get-WorkflowEvents, Test-ReleaseAssetWorkflow, Get-ImmutableReleaseNote, Get-PublisherDispatchNote, Get-ReleasePolicyNote, Get-CodeQLWorkflowNote and Get-DevContainerNote match Update-Project.ps1''s' (-not $adoptDiffer) "differ: [$($adoptDiffer -join ', ')]"
}
$immutableNote

# package-license: Update-Project.ps1, run offline against a template clone without tags, on a committed project.
$packageLicense = & {
    $tpl = Join-Path $Work 'package-license-template'
    $null = New-Item -ItemType Directory -Path $tpl -Force
    git -C $tpl init -q
    $update = Join-Path $repoRoot 'template\.template\Update-Project.ps1'
    $licenseCases = [ordered]@{
        'carried over'       = @{ Answers = "license: ''`npackage_license: Apache-2.0`n"; Data = @{} }
        'no package_license' = @{ Answers = "license: ''`n"; Data = @{} }
        '-Data license wins' = @{ Answers = "license: ''`npackage_license: Apache-2.0`n"; Data = @{ license = 'MIT' } }
    }
    foreach ($name in $licenseCases.Keys) {
        $case = $licenseCases[$name]
        $folder = Join-Path $Work "package-license-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), "_commit: v0.1.0`n_src_path: $($tpl -replace '\\', '/')`nnuget_package: true`n" + $case.Answers)
        git -C $folder init -q -b main
        git -C $folder add -A
        git -C $folder -c user.name=template-test -c user.email=template-test@example.invalid -c core.hooksPath= commit -q -m 'Create project'
        $lines = [Collections.Generic.List[string]]::new()
        try { & $update -Path $folder -TemplateClone $tpl -Data $case.Data 2>&1 | ForEach-Object { $lines.Add("$_") } }
        catch { $lines.Add("THROWN: $($_.Exception.Message)") }
        $output = $lines -join "`n"
        $ok = switch ($name) {
            'carried over' { $output.Contains('The license answer is blank: the update takes Apache-2.0 from package_license') -and $output.Contains('has no version tags') -and -not $output.Contains('A NuGet package needs a license') }
            'no package_license' { $output.Contains('THROWN: A NuGet package needs a license') -and -not $output.Contains('from package_license') }
            default { $output.Contains('has no version tags') -and -not $output.Contains('from package_license') }
        }
        Check "package-license: $name" $ok $output
    }
}
$packageLicense

# template-clone: Update-Project.ps1, run offline from the folder that holds a tagged template clone, on a committed
# project whose origin/main makes main its default branch, so it stops, naming the version it read, before Copier runs.
$templateClone = & {
    $tpl = Join-Path $Work 'relative-clone-template'
    $null = New-Item -ItemType Directory -Path $tpl -Force
    git -C $tpl init -q -b main
    git -C $tpl -c user.name=template-test -c user.email=template-test@example.invalid -c core.hooksPath= commit -q --allow-empty -m 'Template'
    git -C $tpl tag v0.2.0
    $folder = Join-Path $Work 'relative-clone-project'
    $null = New-Item -ItemType Directory -Path $folder -Force
    [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), "_commit: v0.1.0`n_src_path: $($tpl -replace '\\', '/')`n")
    git -C $folder init -q -b main
    git -C $folder config core.autocrlf false
    git -C $folder add -A
    git -C $folder -c user.name=template-test -c user.email=template-test@example.invalid -c core.hooksPath= commit -q -m 'Create project'
    git -C $folder update-ref refs/remotes/origin/main HEAD
    $update = Join-Path $repoRoot 'template\.template\Update-Project.ps1'
    $outputs = @(foreach ($clone in './relative-clone-template', './missing-clone') {
            $lines = [Collections.Generic.List[string]]::new()
            Push-Location -LiteralPath $Work
            try { & $update -Path $folder -TemplateClone $clone 2>&1 | ForEach-Object { $lines.Add("$_") } }
            catch { $lines.Add("THROWN: $($_.Exception.Message)") }
            finally { Pop-Location }
            $lines -join "`n"
        })
    $ok = $outputs[0].Contains('git switch -c build/project-template-v0.2.0') -and $outputs[1].Contains('THROWN: -TemplateClone names ./missing-clone, which is no folder')
    Check 'template-clone: a relative -TemplateClone is read from the folder the update starts in, and one that names no folder stops the update' $ok ($outputs -join ' || ')
}
$templateClone

# kept-edit: Test-EditKept, run from inside each fixture folder, a Git repository, which is also the project.
$keptEdit = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Test-EditKept' }, $true)
    if (-not $fn) { Check 'kept-edit: Update-Project.ps1 defines Test-EditKept' $false; return }
    . ([scriptblock]::Create($fn.Extent.Text))
    $keptCases = [ordered]@{
        'a pin the target also bumps, beside changes of its own' = @{ Current = "a`nuses: x@OLD # v2.5.0`nb`n"; Project = "a`nuses: x@NEW # v2.6.0`nb`n"; Target = "# exception`r`na`r`nuses: x@NEW # v2.6.0`r`nb2`r`n"; Want = $true }
        'an edit the target lacks'                               = @{ Current = "a`nuses: x@OLD # v2.5.0`nb`n"; Project = "a`nuses: x@NEW # v2.6.0`nb`n"; Target = "a`nuses: x@OLD # v2.5.0`nb2`n"; Want = $false }
        'a deleted line the target brings back'                  = @{ Current = "a`nb`nc`n"; Project = "a`nc`n"; Target = "a2`nb`nc`n"; Want = $false }
        'a deleted line the target also deletes'                 = @{ Current = "a`nb`nc`n"; Project = "a`nc`n"; Target = "a2`nc`n"; Want = $true }
        'a binary file'                                          = @{ Current = "a`0b"; Project = "a`0c"; Target = "a`0c"; Want = $false }
        'an added copy of a line the target has once'            = @{ Current = "a`n}`nb`n"; Project = "a`n}`n}`nb`n"; Target = "a`n}`nb2`n"; Want = $false }
        'an added blank line the target drops'                   = @{ Current = "a`n`nb`n"; Project = "a`n`n`nb`n"; Target = "a`n`nb2`n"; Want = $false }
        'an added copy of a line the target keeps both of'       = @{ Current = "a`n}`nb`n"; Project = "a`n}`n}`nb`n"; Target = "a`n}`n}`nb2`n"; Want = $true }
        'a deleted copy of a line the target has elsewhere'      = @{ Current = "a`n}`n}`nb`n"; Project = "a`n}`nb`n"; Target = "a`n}`nb2`n"; Want = $true }
        'no changed line'                                        = @{ Current = "a`nb`n"; Project = "a`nb`n"; Target = "a`nb2`n"; Want = $false }
    }
    $identity = '-c', 'user.name=template-test', '-c', 'user.email=template-test@example.invalid', '-c', 'commit.gpgsign=false'
    foreach ($name in $keptCases.Keys) {
        $case = $keptCases[$name]
        $folder = Join-Path $Work "kept-edit-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        $file = Join-Path $folder 'f.yml'
        git -C $folder init -q -b main
        git -C $folder config core.autocrlf false
        [IO.File]::WriteAllText($file, $case.Project)
        git -C $folder add f.yml
        git -C $folder @identity commit -q -m 'Project'
        $head = git -C $folder rev-parse HEAD
        [IO.File]::WriteAllText($file, $case.Current)
        git -C $folder @identity commit -q --allow-empty -am 'Reset template-owned files'
        $reset = git -C $folder rev-parse HEAD
        git -C $folder update-ref HEAD $head
        [IO.File]::WriteAllText($file, $case.Target)
        # Set-Variable: only the loaded function reads project, which the script analyzer can't see.
        Set-Variable -Name project -Value $folder
        Push-Location $folder
        try { $got = Test-EditKept 'f.yml' $reset $head }
        finally { Pop-Location }
        Check "kept-edit: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
    }
}
$keptEdit

# newer-pin: Restore-NewerPin, run from inside each fixture folder, a Git repository, which is also the project.
$newerPin = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Restore-NewerPin', 'Test-EditKept') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if (-not $fn) { Check "newer-pin: Update-Project.ps1 defines $fnName" $false; return }
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $sa, $sb, $sc, $sd = ('a' * 40), ('b' * 40), ('c' * 40), ('d' * 40)
    function L($sha, $ver) { "      - uses: github/codeql-action/upload-sarif@$sha # $ver" }
    function C($sha, $ver) { "      - uses: actions/checkout@$sha # $ver" }
    $K = 'f.yml github/codeql-action/upload-sarif'
    $current = "a`n$(L $sa v4.39.3)`nb`n"
    $project1 = "a`n$(L $sb v4.39.4)`nb`n"
    $target1 = "a2`n$(L $sa v4.39.3)`nb`n"
    $current5 = "a`n$(L $sa v4.39.3)`n$(L $sa v4.39.3)`n"
    $target5 = "a2`r`n$(L $sa v4.39.3)`r`n$(L $sa v4.39.3)`r`n"
    $conflicted = "<<<<<<< ours`n$(L $sa v4.39.3)`n=======`n$(L $sa v4.39.3)`n>>>>>>> theirs`nb`n"
    $pinCases = [ordered]@{
        'a pin the project moved past the target''s'          = @{ Current = $current; Project = $project1; Target = $target1; Want = "a2`n$(L $sb v4.39.4)`nb`n"; Kept = "$K v4.39.4 v4.39.3"; EditKept = $true }
        'a pin the target moves further'                      = @{ Current = $current; Project = $project1; Target = "a2`n$(L $sc v4.40.0)`nb`n"; Want = "a2`n$(L $sc v4.40.0)`nb`n"; Kept = '' }
        'a pin the target also moves'                         = @{ Current = $current; Project = $project1; Target = "a2`n$(L $sb v4.39.4)`nb`n"; Want = "a2`n$(L $sb v4.39.4)`nb`n"; Kept = '' }
        'a pin the project moved back'                        = @{ Current = $current; Project = "a`n$(L $sd v4.39.2)`nb`n"; Target = $target1; Want = $target1; Kept = '' }
        'every pin of the action, with CR LF line ends'       = @{ Current = $current5; Project = "a`n$(L $sb v4.39.4)`n$(L $sb v4.39.4)`n"; Target = $target5; Want = "a2`r`n$(L $sb v4.39.4)`r`n$(L $sb v4.39.4)`r`n"; Kept = "$K v4.39.4 v4.39.3" }
        'an action the project pins to two SHAs'              = @{ Current = $current5; Project = "a`n$(L $sb v4.39.4)`n$(L $sc v4.40.0)`n"; Target = "a2`n$(L $sa v4.39.3)`n$(L $sa v4.39.3)`n"; Want = "a2`n$(L $sa v4.39.3)`n$(L $sa v4.39.3)`n"; Kept = '' }
        'another action''s pin'                               = @{ Current = $current; Project = $project1; Target = "a2`n      - uses: actions/checkout@$sa # v4.39.3`nb`n"; Want = "a2`n      - uses: actions/checkout@$sa # v4.39.3`nb`n"; Kept = '' }
        'a version with only a major'                         = @{ Current = $current; Project = "a`n$(L $sb v5)`nb`n"; Target = $target1; Want = "a2`n$(L $sb v5)`nb`n"; Kept = "$K v5 v4.39.3" }
        'a version in other Unicode digits'                   = @{ Current = $current; Project = "a`n$(L $sb "v4.$([char]0x0663)9.4")`nb`n"; Target = $target1; Want = $target1; Kept = '' }
        'two actions in one file, each moved past the target' = @{ Current = "a`n$(C $sa v5.0.0)`n$(L $sa v4.39.3)`n"; Project = "a`n$(C $sb v5.0.1)`n$(L $sb v4.39.4)`n"; Target = "a2`n$(C $sa v5.0.0)`n$(L $sa v4.39.3)`n"; Want = "a2`n$(C $sb v5.0.1)`n$(L $sb v4.39.4)`n"; Kept = "f.yml actions/checkout v5.0.1 v5.0.0;$K v4.39.4 v4.39.3" }
        'a file Git lists as conflicted'                      = @{ Current = $current; Project = $project1; Target = $conflicted; Want = $conflicted; Kept = ''; Unmerged = $true }
        'a diff Git fails to read'                            = @{ Current = $current; Project = $project1; Target = $target1; Want = $target1; Kept = ''; Throws = $true }
    }
    $identity = '-c', 'user.name=template-test', '-c', 'user.email=template-test@example.invalid', '-c', 'commit.gpgsign=false'
    foreach ($name in $pinCases.Keys) {
        $case = $pinCases[$name]
        $folder = Join-Path $Work "newer-pin-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        $file = Join-Path $folder 'f.yml'
        git -C $folder init -q -b main
        git -C $folder config core.autocrlf false
        [IO.File]::WriteAllText($file, $case.Project)
        git -C $folder add f.yml
        git -C $folder @identity commit -q -m 'Project'
        $head = git -C $folder rev-parse HEAD
        [IO.File]::WriteAllText($file, $case.Current)
        git -C $folder @identity commit -q --allow-empty -am 'Reset template-owned files'
        $reset = git -C $folder rev-parse HEAD
        git -C $folder update-ref HEAD $head
        [IO.File]::WriteAllText($file, $case.Target)
        if ($case.ContainsKey('Unmerged')) {
            $blob = git -C $folder hash-object -w -- f.yml
            $info = "0 $('0' * 40)`tf.yml`n" + (-join (1..3 | ForEach-Object { "100644 $blob $_`tf.yml`n" }))
            # Bytes, so PowerShell adds no CR LF to the lines Git reads.
            , [Text.Encoding]::UTF8.GetBytes($info) | git -C $folder update-index --index-info
        }
        # Set-Variable: only the loaded functions read project, which the script analyzer can't see.
        Set-Variable -Name project -Value $folder
        Push-Location $folder
        $thrown = ''
        try {
            try { $got = @(Restore-NewerPin 'f.yml' $(if ($case.ContainsKey('Throws')) { 'e' * 40 } else { $reset }) $head) }
            catch { $got = @(); $thrown = "$_" }
            $kept = if ($case.ContainsKey('EditKept')) { Test-EditKept 'f.yml' $reset $head }
        }
        finally { Pop-Location }
        $text = [IO.File]::ReadAllText($file)
        $listed = (@($got | ForEach-Object { "$($_.File) $($_.Action) $($_.Kept) $($_.Template)" }) -join ';')
        $thrownOk = if ($case.ContainsKey('Throws')) { $thrown -match 'f\.yml' } else { -not $thrown }
        Check "newer-pin: $name" (($text -ceq $case.Want) -and ($listed -eq $case.Kept) -and $thrownOk) "got [$($text -replace "`r", '\r' -replace "`n", '\n')] and [$listed] and error [$thrown], want [$($case.Want -replace "`r", '\r' -replace "`n", '\n')] and [$($case.Kept)]"
        if ($case.ContainsKey('EditKept')) { Check 'newer-pin: Test-EditKept then finds the edit kept' ($kept -eq $true) "got [$kept]" }
    }
}
$newerPin

# newest-tag: Get-NewestTag, which picks the template version an update goes to.
$newestTag = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-NewestTag' }, $true)
    if (-not $fn) { Check 'newest-tag: Update-Project.ps1 defines Get-NewestTag' $false; return }
    . ([scriptblock]::Create($fn.Extent.Text))
    $identity = '-c', 'user.name=template-test', '-c', 'user.email=template-test@example.invalid', '-c', 'commit.gpgsign=false'
    $folder = Join-Path $Work 'newest-tag'
    $null = New-Item -ItemType Directory -Path $folder -Force
    git -C $folder init -q -b main
    git -C $folder @identity commit -q --allow-empty -m one
    git -C $folder tag v0.1.0
    git -C $folder @identity commit -q --allow-empty -m two
    git -C $folder tag v0.2.0
    git -C $folder tag "v$([char]0x0661).3.0"
    $got = try { Get-NewestTag $folder } catch { "threw: $_" }
    Check 'newest-tag: a tag in other digits is no version' ($got -eq 'v0.2.0') "got [$got]"
}
$newestTag

# manager-commands: Get-ManagerCommandAnswer moves build_command and test_command that hold the old manager's defaults.
$managerCommands = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-PackageManagerMove', 'Get-ManagerCommandAnswer') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if (-not $fn) { Check "manager-commands: Update-Project.ps1 defines $fnName" $false; return }
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $npmDefaults = "stack: node`nbuild_command: npm run build`ntest_command: npm run test`n"
    $cases = [ordered]@{
        'npm defaults move to pnpm'      = @{ Answers = $npmDefaults; Given = @{ package_manager = 'pnpm' }; Want = 'build_command=pnpm run build,test_command=pnpm run test' }
        'only a default moves'           = @{ Answers = "stack: node`npackage_manager: yarn`nbuild_command: yarn run build`ntest_command: yarn test`n"; Given = @{ package_manager = 'pnpm' }; Want = 'build_command=pnpm run build' }
        'a command -Data sets stays'     = @{ Answers = $npmDefaults; Given = @{ package_manager = 'pnpm'; build_command = 'make' }; Want = 'test_command=pnpm run test' }
        'the same manager moves nothing' = @{ Answers = "stack: node`npackage_manager: pnpm`nbuild_command: pnpm run build`ntest_command: pnpm run test`n"; Given = @{ package_manager = 'pnpm' }; Want = '' }
        'no package_manager in -Data'    = @{ Answers = $npmDefaults; Given = @{}; Want = '' }
        'another stack'                  = @{ Answers = "stack: python`nbuild_command: npm run build`n"; Given = @{ package_manager = 'pnpm' }; Want = '' }
    }
    foreach ($name in $cases.Keys) {
        $case = $cases[$name]
        $folder = Join-Path $Work "manager-commands-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $case.Answers)
        Push-Location $folder
        try { $moved = Get-ManagerCommandAnswer $case.Given }
        finally { Pop-Location }
        $got = @($moved.Keys | ForEach-Object { "$_=$($moved[$_])" }) -join ','
        Check "manager-commands: $name" ($got -eq $case.Want) "got [$got], want [$($case.Want)]"
    }
}
$managerCommands

# package-manager-note: Get-PackageManagerNote names each answer that still runs the old manager and, for pnpm, the
# lock file to commit.
$packageManagerNote = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template\.template\Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Get-Answer', 'Get-PackageManagerMove', 'Get-PackageManagerNote') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if (-not $fn) { Check "package-manager-note: Update-Project.ps1 defines $fnName" $false; return }
        . ([scriptblock]::Create($fn.Extent.Text))
    }
    $pnpmAnswers = "stack: node`npackage_manager: pnpm`nbuild_command: pnpm run build`ntest_command: pnpm run test`n"
    $cases = [ordered]@{
        'moved to pnpm without a lock file' = @{ Answers = $pnpmAnswers; Before = ''; Data = @{ package_manager = 'pnpm' }; Lock = $false; Want = @('Run pnpm install and commit pnpm-lock.yaml'); Not = @('still run') }
        'a command that still runs npm'     = @{ Answers = "stack: node`npackage_manager: pnpm`nbuild_command: npm run compile`ntest_command: pnpm run test`n"; Before = 'npm'; Data = @{ package_manager = 'pnpm' }; Lock = $true; Want = @('these answers still run npm', '  - build_command: npm run compile'); Not = @('test_command', 'pnpm install') }
        'the same manager'                  = @{ Answers = $pnpmAnswers; Before = 'pnpm'; Data = @{ package_manager = 'pnpm' }; Lock = $false; Want = @(); Not = @() }
        'no package_manager in -Data'       = @{ Answers = $pnpmAnswers; Before = 'npm'; Data = @{}; Lock = $false; Want = @(); Not = @() }
        'moved to yarn'                     = @{ Answers = "stack: node`npackage_manager: yarn`nbuild_command: yarn run build`ntest_command: yarn run test`n"; Before = 'npm'; Data = @{ package_manager = 'yarn' }; Lock = $false; Want = @(); Not = @() }
    }
    foreach ($name in $cases.Keys) {
        $case = $cases[$name]
        $folder = Join-Path $Work "package-manager-note-$($name -replace '\W+', '-')"
        $null = New-Item -ItemType Directory -Path $folder -Force
        [IO.File]::WriteAllText((Join-Path $folder '.copier-answers.yml'), $case.Answers)
        if ($case.Lock) { [IO.File]::WriteAllText((Join-Path $folder 'pnpm-lock.yaml'), "lockfileVersion: '9.0'`n") }
        # Set-Variable: only the loaded function reads Data, which the script analyzer can't see.
        Set-Variable -Name Data -Value $case.Data
        Push-Location $folder
        try { $note = (Get-PackageManagerNote $case.Before) -join "`n" }
        finally { Pop-Location }
        $ok = ([bool]$note -eq [bool]$case.Want.Count) -and -not @($case.Want | Where-Object { -not $note.Contains($_) }) -and -not @($case.Not | Where-Object { $note.Contains($_) })
        Check "package-manager-note: $name" $ok "[$note]"
    }
}
$packageManagerNote

# held-hunks: Get-UnheldHunk, on a hunk of the template's change and a project's file in a Git repository of its own.
$heldHunks = & {
    $ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'template/.template/Update-Project.ps1'), [ref]$null, [ref]$null)
    foreach ($fnName in 'Test-HunkApplied', 'Test-HunkHeld', 'Get-UnheldHunk') {
        $fn = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fnName }, $true)
        if ($fn) { . ([scriptblock]::Create($fn.Extent.Text)) }
        else { function Get-UnheldHunk { 'missing' } }
    }
    $project = Join-Path $Work 'held-hunks'
    $null = New-Item -ItemType Directory -Path $project -Force
    git -c init.defaultBranch=main init --quiet $project
    # The template adds c and d after b and drops x; the file it renders now holds e twice.
    $hunk = '@@ -1,3 +1,4 @@', ' b', '-x', '+c', '+d', ' e'
    $rendered = Join-Path $Work 'held-hunks-rendered.txt'
    [IO.File]::WriteAllText($rendered, "b`nc`nd`ne`ne`n")
    $mark = '(by a count of its lines, the file already holds this hunk''s change in another order or place: compare it before you copy)'
    $cases = [ordered]@{
        'taken as the template has it is left out'               = @{ File = "b`nc`nd`ne`ne`n"; Want = @() }
        'taken in another order is marked'                       = @{ File = "d`nother`nc`nb`n"; Want = @($mark) + $hunk }
        'taken in another order with CRLF line endings is marked' = @{ File = "d`r`nother`r`nc`r`nb`r`n"; Want = @($mark) + $hunk }
        'not taken is shown as it is'                            = @{ File = "b`nx`ne`n"; Want = $hunk }
        'taken in part is shown as it is'                        = @{ File = "d`nother`nb`n"; Want = $hunk }
        'taken with the old line left is shown as it is'         = @{ File = "d`nx`nc`nb`n"; Want = $hunk }
        'whose lines differ only in case is shown as it is'      = @{ File = "D`nother`nC`nb`n"; Want = $hunk }
        'in a file the project deleted is shown as it is'        = @{ File = $null; Want = $hunk }
    }
    Push-Location $project
    try {
        foreach ($name in $cases.Keys) {
            $path = Join-Path $project 'file.txt'
            if ($null -eq $cases[$name].File) { Remove-Item -LiteralPath $path } else { [IO.File]::WriteAllText($path, $cases[$name].File) }
            $got = @(Get-UnheldHunk 'file.txt' $hunk $Work $rendered)
            Check "held-hunks: a hunk $name" (($got -join "`n") -ceq (@($cases[$name].Want) -join "`n")) "got [$($got -join '|')]"
        }
        # A line the rendered file holds more often than the project's says nothing about the hunk that adds one more.
        $common = '@@ -4,1 +4,2 @@', ' d', '+e'
        [IO.File]::WriteAllText((Join-Path $project 'file.txt'), "e`nother`n")
        $got = @(Get-UnheldHunk 'file.txt' $common $Work $rendered)
        Check 'held-hunks: a hunk whose added line the file holds less often than the template''s is shown as it is' (($got -join "`n") -ceq ($common -join "`n")) "got [$($got -join '|')]"
        $blank = '@@ -4,1 +4,2 @@', ' q', '+'
        $got = @(Get-UnheldHunk 'file.txt' $blank $Work $rendered)
        Check 'held-hunks: a hunk that only adds an empty line is shown as it is' (($got -join "`n") -ceq ($blank -join "`n")) "got [$($got -join '|')]"
        $got = @(Get-UnheldHunk 'file.txt' $hunk $Work (Join-Path $Work 'held-hunks-not-rendered.txt'))
        Check 'held-hunks: a hunk of a file the template no longer renders is shown as it is' (($got -join "`n") -ceq ($hunk -join "`n")) "got [$($got -join '|')]"
    }
    finally { Pop-Location }
}
$heldHunks

''
if ($failures.Count) { "Kept the work folder: $Work"; "Update notes tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Update notes tests: PASSED'
exit 0
