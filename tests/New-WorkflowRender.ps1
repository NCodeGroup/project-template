<#
.SYNOPSIS
    Render one of the two projects ADR-0077 analyzes with CodeQL.

.DESCRIPTION
    Builds a tagged snapshot of the working tree (tests/New-TemplateSnapshot.ps1) and renders a project from it with
    Copier into -Path. The two cases between them render every workflow the template owns: library, a .NET library
    with open contributions, claim replies and code review, and deployable, a Python project with two images on two
    platforms, a release workflow and a Helm chart. The template's CI analyzes each render (ADR-0077).

.PARAMETER Case
    The project to render: library or deployable.

.PARAMETER Path
    The folder to render the project into.

.EXAMPLE
    ./tests/New-WorkflowRender.ps1 -Case deployable -Path rendered
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('library', 'deployable')][string]$Case,
    [Parameter(Mandatory)][string]$Path
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$Path = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)

$answers = switch ($Case) {
    'library' {
        @{
            stack = 'dotnet'
            data = @('nuget_package=true', 'license=MIT', 'contributions=open', 'claim_replies=true', 'code_review=true')
        }
    }
    'deployable' {
        @{
            stack = 'python'
            data = @(
                'code_review=true'
                'container_dockerfile=src/api/Dockerfile, src/worker/Dockerfile'
                'container_image=api, worker'
                'container_platforms=linux/amd64, linux/arm64'
                'container_release_workflows=.github/workflows/publish-charts.yml'
                'helm_chart=charts/api, charts/worker'
            )
        }
    }
}

$copierCommand = @(if (Get-Command copier -ErrorAction SilentlyContinue) { 'copier' } elseif (Get-Command uvx -ErrorAction SilentlyContinue) { 'uvx', '--from', 'copier', 'copier' } else { throw 'Copier not found. Install it with: uv tool install copier' })
$exe = $copierCommand[0]
$prefix = @($copierCommand | Select-Object -Skip 1)

$snapshot = Join-Path ([IO.Path]::GetTempPath()) "workflow-render-$PID"
try {
    $url = & (Join-Path $PSScriptRoot 'New-TemplateSnapshot.ps1') $snapshot
    $dataArgs = @('--data', 'project_name=Workflow', '--data', "stack=$($answers.stack)", '--data', 'workflow_tools=[claude, copilot, local]')
    foreach ($entry in $answers.data) { $dataArgs += '--data', $entry }
    $output = & $exe @prefix copy --defaults --quiet --vcs-ref v0.1.0 @dataArgs $url $Path 2>&1 | Out-String
    if ($LASTEXITCODE) { throw "copier copy for the $Case project exited with code ${LASTEXITCODE}: $($output.Trim())" }
}
finally { Remove-Item -LiteralPath $snapshot -Recurse -Force -ErrorAction SilentlyContinue }
