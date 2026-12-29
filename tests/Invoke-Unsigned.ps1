<#
.SYNOPSIS
    Run a test script with Git's signing turned off, so a user whose Git config signs commits and tags can run it.

.DESCRIPTION
    Each script in tests that commits or tags in a fixture starts itself again through this one, with its own
    parameters, unless TEST_GIT_UNSIGNED says it already did. Points GIT_CONFIG_GLOBAL at a new file in the temp folder
    that includes the user's global Git config and sets commit.gpgSign, tag.gpgSign and tag.forceSignAnnotated to false,
    for the script and every process it starts. When the script ends, also with an error, it puts both variables back
    and deletes the file, with a warning that names it when it is still there, so a run in the user's own session leaves
    their signing as it was. Changes no Git config of the user's. Ends with the script's exit code.
    First deletes the work folders that failed or killed runs left more than a day ago, with Remove-OldTestWork.ps1.

.PARAMETER Path
    The test script to run.

.PARAMETER Parameters
    The parameters to run it with, as its $PSBoundParameters holds them.

.EXAMPLE
    & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path, [Collections.IDictionary]$Parameters = @{})
$ErrorActionPreference = 'Stop'
$sweep = Join-Path $PSScriptRoot 'Remove-OldTestWork.ps1'
if (Test-Path -LiteralPath $sweep) { & $sweep }
$savedGlobal = $env:GIT_CONFIG_GLOBAL
$savedUnsigned = $env:TEST_GIT_UNSIGNED
$config = Join-Path ([IO.Path]::GetTempPath()) "project-template-unsigned-$([guid]::NewGuid().ToString('N')).gitconfig"
# The global config Git would read without this script: the file GIT_CONFIG_GLOBAL names, else its two default files. Git
# skips an included file that doesn't exist.
$included = if ($savedGlobal) { , $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($savedGlobal) }
else { $(if ($env:XDG_CONFIG_HOME) { "$env:XDG_CONFIG_HOME/git/config" } else { '~/.config/git/config' }), '~/.gitconfig' }
try {
    foreach ($file in $included) {
        & git config --file $config --add include.path $file
        if ($LASTEXITCODE) { throw "git config exited with code $LASTEXITCODE." }
    }
    foreach ($key in 'commit.gpgSign', 'tag.gpgSign', 'tag.forceSignAnnotated') {
        & git config --file $config $key false
        if ($LASTEXITCODE) { throw "git config exited with code $LASTEXITCODE." }
    }
    $env:GIT_CONFIG_GLOBAL = $config
    $env:TEST_GIT_UNSIGNED = '1'
    & $Path @Parameters
}
finally {
    $env:GIT_CONFIG_GLOBAL = $savedGlobal
    $env:TEST_GIT_UNSIGNED = $savedUnsigned
    Remove-Item -LiteralPath $config -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $config) { Write-Warning "Couldn't delete the temporary Git config '$config'. Delete it by hand." }
}
exit $LASTEXITCODE
