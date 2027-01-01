# Builds the project -Project names, a folder of src, or every project without it: each of its scripts must parse.
param([string]$Project)
$ErrorActionPreference = 'Stop'
$folder = if ($Project) { Join-Path 'src' $Project } else { 'src' }
$failed = 0
foreach ($file in Get-ChildItem -LiteralPath $folder -Filter '*.ps1' -File -Recurse) {
    $errors = $null
    $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
    if ($errors) { "$($file.Name): $($errors[0].Message)"; $failed++ }
}
if ($failed) { exit 1 }
exit 0
