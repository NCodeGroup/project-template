<#
.SYNOPSIS
    Test the file header check every project gets, template/.template/Test-FileHeaders.ps1.

.DESCRIPTION
    Runs the script with pwsh -NoProfile -File and -Root set to a fixture Git repository, and checks its exit code,
    output and files. Prints PASS or FAIL per check and exits 1 on any failure (ADR-0024).
      check        A run fails and names the files without the copyright line or the SPDX line, among them .astro and
                   stylesheet files, a tracked .d.ts file, an .astro file whose frontmatter never closes and one whose
                   lines sit outside its frontmatter, and not the files under .template/, a vendor/ folder or a
                   git-ignored folder, the files of other kinds, or the files that have both lines.
      fix          -Fix exits 0, adds the header at the top or after a #! line, inside an .astro file's frontmatter,
                   after the opening --- of one that never closes, or in a --- block of its own, and as /* */
                   comments in a stylesheet, adds the header above a .d.ts
                   file's /// directives, adds only the SPDX line to a file with a copyright line, leaves the other
                   files as they were, and a second run passes.
      endings      -Fix keeps a file's CRLF line endings and its UTF-8 byte order mark.
      template-owned The six build scripts the template owns are skipped, a build script of the project's own is checked.
      no-license   With a blank license answer only the copyright line is required.
      proprietary  A Proprietary answer requires "SPDX-License-Identifier: LicenseRef-<author>-Proprietary", and -Fix
                   adds it.
      no-author    Without an author_name answer there is nothing to check.
      template-scripts Every script the template owns, in template/.template/, template/build/,
                   template/.claude/hooks/ and template/.githooks/, starts with this repository's LICENSE copyright
                   line and "SPDX-License-Identifier: MIT", after any #! or "# shellcheck" line (the template's ADR-0038),
                   a .mjs module carrying them as // comments, each folder holds a script, and a fixture shows the
                   check names a script without the lines.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-file-headers-test-<process ID> in the temp
    folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-FileHeaders.ps1
#>
[CmdletBinding()]
param([string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-file-headers-test-$PID"))
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot 'Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
$ownWork = -not $PSBoundParameters.ContainsKey('Work')
trap { "Kept the work folder: $Work"; break }
$repoRoot = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repoRoot 'template/.template/Test-FileHeaders.ps1'
$failures = [Collections.Generic.List[string]]::new()
$copyright = "Copyright $([char]0x00A9) Test Org"

function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "PASS  $Name" } else { "FAIL  $Name  $Detail"; $failures.Add($Name) }
}
function Write-Fixture([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $Path) | Out-Null
    [IO.File]::WriteAllText($Path, $Text)
}
# A Git repository with .copier-answers.yml and the given files, all committed.
function New-Fixture([string]$Name, [string]$Answers, [hashtable]$Files) {
    $path = Join-Path $Work $Name
    New-Item -ItemType Directory -Force $path | Out-Null
    git -C $path init -q 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw "git init exited with code $LASTEXITCODE." }
    if ($Answers) { Write-Fixture (Join-Path $path '.copier-answers.yml') $Answers }
    foreach ($file in $Files.Keys) { Write-Fixture (Join-Path $path $file) $Files[$file] }
    git -C $path add . 2>&1 | Out-Null
    git -C $path -c user.name=Test -c user.email=test@example.com -c commit.gpgsign=false -c core.hooksPath=NUL commit -q -m fixture 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw "git commit exited with code $LASTEXITCODE." }
    $path
}
function Invoke-Headers([string]$Root, [string[]]$Extra = @()) {
    $out = & pwsh -NoProfile -File $script -Root $Root @Extra 2>&1 | Out-String
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $out }
}
function Read-Text([string]$Root, [string]$Name) { [IO.File]::ReadAllText((Join-Path $Root $Name)) }

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null

# check and fix: a project with an MIT license.
$answers = "author_name: Test Org`nlicense: MIT`n"
$files = @{
    'src/ok.py'            = "# $copyright`n# SPDX-License-Identifier: MIT`n`nprint('ok')`n"
    'src/no-header.ts'     = "export const x = 1;`n"
    'run.sh'               = "#!/bin/sh`necho hi`n"
    'src/half.ps1'         = "# $copyright`n`nWrite-Output 'half'`n"
    'src/Card.astro'       = "---`nconst { title } = Astro.props;`n---`n<h1>{title}</h1>`n"
    'src/Plain.astro'      = "<p>plain</p>`n"
    'src/Empty.astro'      = "---`n---`n<p>empty</p>`n"
    'src/Unclosed.astro'   = "---`n<p>unclosed</p>`n"
    'src/Outside.astro'    = "---`nconst a = 1;`n---`n// $copyright`n// SPDX-License-Identifier: MIT`n<p>{a}</p>`n"
    'src/Ok.astro'         = "---`n// $copyright`n// SPDX-License-Identifier: MIT`n`nconst a = 1;`n---`n<p>{a}</p>`n"
    'styles/site.css'      = "body { margin: 0; }`n"
    'styles/ok.scss'       = "/* $copyright */`n/* SPDX-License-Identifier: MIT */`n`n`$gap: 1rem;`n"
    'styles/half.less'     = "/* $copyright */`n`n@gap: 1rem;`n"
    'vendor/lib/fonts.css' = "@font-face { font-family: Lib; }`n"
    'web/vendor/lib.js'    = "export const lib = 1;`n"
    'src/env.d.ts'         = "/// <reference types=`"astro/client`" />`n"
    'dist/types.d.ts'      = "export declare const x: number;`n"
    '.gitignore'           = "dist/`n"
    '.template/Script.ps1' = "Write-Output 'template'`n"
    'notes.md'             = "# Notes`n"
}
$project = New-Fixture 'project' $answers $files
$run = Invoke-Headers $project
Check 'check: a run fails' ($run.ExitCode -eq 1) $run.Output
Check 'check: names the files without a header' ($run.Output.Contains('src/no-header.ts: no copyright line') -and $run.Output.Contains('run.sh: no copyright line') -and $run.Output.Contains('src/half.ps1: no SPDX-License-Identifier line')) $run.Output
Check 'check: names the Astro and stylesheet files without a header, and an Astro file whose lines sit outside its frontmatter' ($run.Output.Contains('src/Card.astro: no copyright line') -and $run.Output.Contains('src/Plain.astro: no copyright line') -and $run.Output.Contains('src/Unclosed.astro: no copyright line') -and $run.Output.Contains('src/Outside.astro: no copyright line') -and $run.Output.Contains('styles/site.css: no copyright line') -and $run.Output.Contains('styles/half.less: no SPDX-License-Identifier line') -and -not $run.Output.Contains('styles/half.less: no copyright line')) $run.Output
Check 'check: names a tracked declaration file, and not one in a git-ignored folder' ($run.Output.Contains('src/env.d.ts: no copyright line') -and -not $run.Output.Contains('dist/')) $run.Output
Check 'check: leaves out the template files, vendor/ folders, other kinds and the files with both lines' (-not $run.Output.Contains('Script.ps1') -and -not $run.Output.Contains('vendor/') -and -not $run.Output.Contains('notes.md') -and -not $run.Output.Contains('src/ok.py') -and -not $run.Output.Contains('src/Ok.astro') -and -not $run.Output.Contains('styles/ok.scss')) $run.Output
Check 'check: says how to fix and counts the files' ($run.Output.Contains('Run ./.template/Test-FileHeaders.ps1 -Fix to add them.') -and $run.Output.Contains('File headers: FAILED (11 files)')) $run.Output

$fix = Invoke-Headers $project @('-Fix')
Check 'fix: exits 0 and reports each file' ($fix.ExitCode -eq 0 -and $fix.Output.Contains('src/no-header.ts: header added')) $fix.Output
Check 'fix: a file gets the header at its top' ((Read-Text $project 'src/no-header.ts') -eq "// $copyright`n// SPDX-License-Identifier: MIT`n`nexport const x = 1;`n") (Read-Text $project 'src/no-header.ts')
Check 'fix: a #! line stays first and the header follows it' ((Read-Text $project 'run.sh') -eq "#!/bin/sh`n# $copyright`n# SPDX-License-Identifier: MIT`n`necho hi`n") (Read-Text $project 'run.sh')
Check 'fix: a file with a copyright line gets only the SPDX line after it' ((Read-Text $project 'src/half.ps1') -eq "# $copyright`n# SPDX-License-Identifier: MIT`n`nWrite-Output 'half'`n") (Read-Text $project 'src/half.ps1')
Check 'fix: an Astro file gets the header right after its opening --- line' ((Read-Text $project 'src/Card.astro') -eq "---`n// $copyright`n// SPDX-License-Identifier: MIT`n`nconst { title } = Astro.props;`n---`n<h1>{title}</h1>`n") (Read-Text $project 'src/Card.astro')
Check 'fix: an Astro file without frontmatter gets a --- block that holds the header' ((Read-Text $project 'src/Plain.astro') -eq "---`n// $copyright`n// SPDX-License-Identifier: MIT`n---`n<p>plain</p>`n") (Read-Text $project 'src/Plain.astro')
Check 'fix: an Astro frontmatter that never closes gets the header after its opening --- line' ((Read-Text $project 'src/Unclosed.astro') -eq "---`n// $copyright`n// SPDX-License-Identifier: MIT`n`n<p>unclosed</p>`n") (Read-Text $project 'src/Unclosed.astro')
Check 'fix: an empty Astro frontmatter gets the header and no blank line before its closing ---' ((Read-Text $project 'src/Empty.astro') -eq "---`n// $copyright`n// SPDX-License-Identifier: MIT`n---`n<p>empty</p>`n") (Read-Text $project 'src/Empty.astro')
Check 'fix: a stylesheet gets the header as /* */ comments' ((Read-Text $project 'styles/site.css') -eq "/* $copyright */`n/* SPDX-License-Identifier: MIT */`n`nbody { margin: 0; }`n") (Read-Text $project 'styles/site.css')
Check 'fix: a stylesheet with a copyright line gets only the SPDX line after it' ((Read-Text $project 'styles/half.less') -eq "/* $copyright */`n/* SPDX-License-Identifier: MIT */`n`n@gap: 1rem;`n") (Read-Text $project 'styles/half.less')
Check 'fix: a declaration file gets the header above its directives' ((Read-Text $project 'src/env.d.ts') -eq "// $copyright`n// SPDX-License-Identifier: MIT`n`n/// <reference types=`"astro/client`" />`n") (Read-Text $project 'src/env.d.ts')
Check 'fix: other files are left as they were' ((Read-Text $project 'notes.md') -eq $files['notes.md'] -and (Read-Text $project '.template/Script.ps1') -eq $files['.template/Script.ps1'] -and (Read-Text $project 'vendor/lib/fonts.css') -eq $files['vendor/lib/fonts.css'] -and (Read-Text $project 'web/vendor/lib.js') -eq $files['web/vendor/lib.js'] -and (Read-Text $project 'dist/types.d.ts') -eq $files['dist/types.d.ts'] -and (Read-Text $project 'src/ok.py') -eq $files['src/ok.py'] -and (Read-Text $project 'src/Ok.astro') -eq $files['src/Ok.astro'] -and (Read-Text $project 'styles/ok.scss') -eq $files['styles/ok.scss'])
$again = Invoke-Headers $project
Check 'fix: a second run passes' ($again.ExitCode -eq 0 -and $again.Output.Contains('File headers: PASSED')) $again.Output

# endings: a file with CRLF line endings and a byte order mark.
$crlf = New-Fixture 'crlf' $answers @{ 'src/win.js' = "$([char]0xFEFF)const a = 1;`r`nconst b = 2;`r`n" }
$crlfFix = Invoke-Headers $crlf @('-Fix')
$bytes = [IO.File]::ReadAllBytes((Join-Path $crlf 'src/win.js'))
$expected = [Text.UTF8Encoding]::new($true).GetPreamble() + [Text.UTF8Encoding]::new($false).GetBytes("// $copyright`r`n// SPDX-License-Identifier: MIT`r`n`r`nconst a = 1;`r`nconst b = 2;`r`n")
Check 'endings: -Fix keeps CRLF and the byte order mark' ($crlfFix.ExitCode -eq 0 -and ($bytes -join ',') -eq ($expected -join ',')) ($bytes -join ',')

# template-owned: the six build scripts the template owns aren't checked, a build script of the project's own is.
$owned = New-Fixture 'template-owned' $answers @{ 'build/dod.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/Update-PublicApi.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/Get-TestRuntimes.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/Install-Dotnet.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/Test-DotnetSupport.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/Update-Baseline.ps1' = "<#`n.SYNOPSIS`n#>`n"; 'build/gate.ps1' = "Write-Output 'gate'`n" }
$ownedRun = Invoke-Headers $owned
Check 'template-owned: the build scripts the template owns pass without a header, a build script of the project''s own fails' ($ownedRun.ExitCode -eq 1 -and $ownedRun.Output.Contains('build/gate.ps1: no copyright line') -and $ownedRun.Output.Contains('File headers: FAILED (1 files)') -and -not $ownedRun.Output.Contains('build/dod.ps1') -and -not $ownedRun.Output.Contains('Update-PublicApi') -and -not $ownedRun.Output.Contains('Get-TestRuntimes') -and -not $ownedRun.Output.Contains('Install-Dotnet') -and -not $ownedRun.Output.Contains('Test-DotnetSupport') -and -not $ownedRun.Output.Contains('Update-Baseline')) $ownedRun.Output

# no-license: a blank license answer.
$unlicensed = New-Fixture 'no-license' "author_name: Test Org`nlicense: ''`n" @{ 'a.py' = "# $copyright`nprint('a')`n"; 'b.py' = "print('b')`n" }
$unlicensedRun = Invoke-Headers $unlicensed
Check 'no-license: only the copyright line is required' ($unlicensedRun.ExitCode -eq 1 -and $unlicensedRun.Output.Contains('b.py: no copyright line') -and -not $unlicensedRun.Output.Contains('a.py') -and -not $unlicensedRun.Output.Contains('SPDX')) $unlicensedRun.Output

# proprietary: a Proprietary license answer names LicenseRef-<author>-Proprietary, the author's letters, digits and dots
# kept and each run of anything else made one - (the template's ADR-0054).
$proprietary = New-Fixture 'proprietary' "author_name: 'Test Org, Inc.'`nlicense: Proprietary`n" @{ 'a.py' = "# Copyright $([char]0x00A9) Test Org, Inc.`n# SPDX-License-Identifier: LicenseRef-Test-Org-Inc.-Proprietary`nprint('a')`n"; 'b.py' = "# Copyright $([char]0x00A9) Test Org, Inc.`n# SPDX-License-Identifier: Proprietary`nprint('b')`n"; 'c.py' = "print('c')`n" }
$proprietaryRun = Invoke-Headers $proprietary
Check 'proprietary: the SPDX line must name LicenseRef-<author>-Proprietary, not Proprietary' ($proprietaryRun.ExitCode -eq 1 -and $proprietaryRun.Output.Contains('b.py: no SPDX-License-Identifier line') -and $proprietaryRun.Output.Contains('c.py: no copyright line') -and -not $proprietaryRun.Output.Contains('a.py')) $proprietaryRun.Output
$proprietaryFix = Invoke-Headers $proprietary @('-Fix')
$fixedC = Read-Text $proprietary 'c.py'
Check 'proprietary: -Fix adds the LicenseRef line' ($proprietaryFix.ExitCode -eq 0 -and $fixedC.StartsWith("# Copyright $([char]0x00A9) Test Org, Inc.`n# SPDX-License-Identifier: LicenseRef-Test-Org-Inc.-Proprietary`n") -and (Invoke-Headers $proprietary).ExitCode -eq 0) "$($proprietaryFix.Output) | $fixedC"

# no-author: no author_name answer.
$noAuthor = New-Fixture 'no-author' "license: MIT`n" @{ 'a.py' = "print('a')`n" }
$noAuthorRun = Invoke-Headers $noAuthor
Check 'no-author: nothing to check' ($noAuthorRun.ExitCode -eq 0 -and $noAuthorRun.Output.Contains('No author_name answer, so there is no header to check.')) $noAuthorRun.Output

# template-scripts: every script the template owns carries the template's copyright line, from LICENSE, and its SPDX line.
$templateCopyright = "# $((Select-String -LiteralPath (Join-Path $repoRoot 'LICENSE') -Pattern '^Copyright ' | Select-Object -First 1).Line)"
$templateSpdx = '# SPDX-License-Identifier: MIT'
# The .ps1, .sh and .mjs files in each folder under $Root, and every file in a .githooks folder: how many, the folders
# that hold none, and those whose first lines, after any #! or "# shellcheck" line, aren't the template's two lines,
# which a .mjs module writes as // comments.
function Get-TemplateScriptHeader([string]$Root, [string[]]$Folders) {
    $empty = [Collections.Generic.List[string]]::new()
    $unheaded = [Collections.Generic.List[string]]::new()
    $count = 0
    foreach ($folder in $Folders) {
        $scripts = @(Get-ChildItem -File -Force -LiteralPath (Join-Path $Root $folder) | Where-Object { $_.Extension -in '.ps1', '.sh', '.mjs' -or $_.Directory.Name -eq '.githooks' })
        if (-not $scripts.Count) { $empty.Add($folder) }
        $count += $scripts.Count
        foreach ($file in $scripts) {
            $head = @(Get-Content -LiteralPath $file.FullName -TotalCount 4)
            $at = if ($head[0] -like '#!*' -or $head[0] -like '# shellcheck *') { 1 } else { 0 }
            $want = if ($file.Extension -eq '.mjs') { ($templateCopyright -replace '^#', '//'), ($templateSpdx -replace '^#', '//') } else { $templateCopyright, $templateSpdx }
            if ($head[$at] -cne $want[0] -or $head[$at + 1] -cne $want[1]) { $unheaded.Add("$folder/$($file.Name)") }
        }
    }
    [pscustomobject]@{ Count = $count; Empty = @($empty); Unheaded = @($unheaded) }
}
$scriptsFixture = Join-Path $Work 'template-scripts'
Write-Fixture (Join-Path $scriptsFixture 'tools/bare.ps1') "<#`n.SYNOPSIS`n#>`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/bare.mjs') "// A module.`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/ok.mjs') "$($templateCopyright -replace '^#', '//')`n$($templateSpdx -replace '^#', '//')`n`n// A module.`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/notes.txt') "notes`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/ok.ps1') "$templateCopyright`n$templateSpdx`n`n<#`n.SYNOPSIS`n#>`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/ok.sh') "#!/usr/bin/env bash`n$templateCopyright`n$templateSpdx`n#`necho ok`n"
Write-Fixture (Join-Path $scriptsFixture 'tools/sourced.sh') "# shellcheck shell=bash`n$templateCopyright`n$templateSpdx`n#`n"
Write-Fixture (Join-Path $scriptsFixture '.githooks/pre-push') "#!/bin/sh`n#`nexit 0`n"
New-Item -ItemType Directory -Force (Join-Path $scriptsFixture 'empty') | Out-Null
$scriptsRun = Get-TemplateScriptHeader $scriptsFixture 'tools', '.githooks', 'empty'
Check 'template-scripts: a fixture names the scripts without the lines, a .githooks hook among them, and a folder without scripts' ($scriptsRun.Count -eq 7 -and ($scriptsRun.Unheaded -join ',') -ceq 'tools/bare.mjs,tools/bare.ps1,.githooks/pre-push' -and ($scriptsRun.Empty -join ',') -ceq 'empty') "$($scriptsRun.Count) scripts; folders without scripts: $($scriptsRun.Empty -join ', '); without the lines: $($scriptsRun.Unheaded -join ', ')"
$templateRun = Get-TemplateScriptHeader $repoRoot 'template/.template', 'template/build', 'template/.claude/hooks', 'template/.githooks'
Check 'template-scripts: every script the template owns starts with the template''s copyright and SPDX lines, after any #! or shellcheck line' (-not $templateRun.Empty.Count -and -not $templateRun.Unheaded.Count) "$($templateRun.Count) scripts; folders without scripts: $($templateRun.Empty -join ', '); without the lines: $($templateRun.Unheaded -join ', ')"

''
if ($failures.Count) { "Kept the work folder: $Work"; "File headers tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'File headers tests: PASSED'
exit 0
