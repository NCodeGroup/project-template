<#
.SYNOPSIS
    Test that the package icon is the one a release of NCodeGroup/brand ships.

.DESCRIPTION
    Checks that `node vendor-brand.mjs --check` passes on the committed files, so template/NCodeGroup.png and
    vendor-brand.mjs hold the SHA-256 that brand.lock.json pins: the blue NuGet tile and the vendoring script of the
    NCodeGroup/brand release the lock names. Then copies the lock and the icon into a scratch folder and checks that
    the check fails, naming the file, once the icon is removed or holds something else. Prints PASS or FAIL per check
    and exits 1 on any failure.
    Needs the Node.js release .node-version names on PATH, and no packages. It reads nothing from the network.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-brand-icon-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-BrandIcon.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-brand-icon-test-$PID")
)
$ErrorActionPreference = 'Stop'
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$failures = [Collections.Generic.List[string]]::new()
$icon = 'template/NCodeGroup.png'

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
# Runs vendor-brand.mjs --check against the lock, and returns its exit code and output.
function Invoke-VendorCheck([string]$Lock) {
    $output = & node (Join-Path $repoRoot 'vendor-brand.mjs') --check --lock $Lock 2>&1 | Out-String
    [pscustomobject]@{ Code = $LASTEXITCODE; Output = $output }
}

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node.js not found: install the release .node-version names, see CONTRIBUTING.md.' }
if (Test-Path -LiteralPath $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

$lockPath = Join-Path $repoRoot 'brand.lock.json'
$lock = Get-Content -LiteralPath $lockPath -Raw | ConvertFrom-Json -AsHashtable
Check "brand.lock.json pins $icon to the blue NuGet tile" ($lock.files[$icon].source -eq 'logo/ncode/nuget/ncode-nuget-tile-blue.png' -and $lock.files[$icon].sha256 -match '^[0-9a-f]{64}$') ($lock.files[$icon] | ConvertTo-Json -Compress)

$committed = Invoke-VendorCheck $lockPath
Check 'vendor-brand.mjs --check passes on the committed files (run node vendor-brand.mjs --update <version> and commit what it writes)' ($committed.Code -eq 0) $committed.Output.Trim()

# A copy of the lock with the icon alone, in a folder of its own, so the failing cases change no committed file.
$copyLock = Join-Path $Work 'brand.lock.json'
$copyIcon = Join-Path $Work $icon
New-Item -ItemType Directory -Force (Split-Path -Parent $copyIcon) | Out-Null
@{ version = $lock.version; files = @{ $icon = $lock.files[$icon] } } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $copyLock
Copy-Item -LiteralPath (Join-Path $repoRoot $icon) -Destination $copyIcon
$copied = Invoke-VendorCheck $copyLock
Check 'the check passes on a copy of the icon' ($copied.Code -eq 0) $copied.Output.Trim()

$bytes = [IO.File]::ReadAllBytes($copyIcon)
$bytes[$bytes.Length - 1] = $bytes[$bytes.Length - 1] -bxor 1
[IO.File]::WriteAllBytes($copyIcon, $bytes)
$drift = Invoke-VendorCheck $copyLock
Check 'the check fails, naming the icon, once it holds something else' ($drift.Code -eq 1 -and $drift.Output.Contains($icon)) $drift.Output.Trim()

Remove-Item -LiteralPath $copyIcon
$missing = Invoke-VendorCheck $copyLock
Check 'the check fails, naming the icon, once it is removed' ($missing.Code -eq 1 -and $missing.Output.Contains($icon)) $missing.Output.Trim()
Check 'the check writes nothing' (-not (Test-Path -LiteralPath $copyIcon))

if ($failures.Count) { "Kept the work folder: $Work"; "Brand icon tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Brand icon tests: PASSED'
exit 0
