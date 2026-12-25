<#
.SYNOPSIS
    Test the decision index check every project gets as .template\Test-AdrIndex.ps1.

.DESCRIPTION
    Builds one small fixture project per case, runs the check on it and compares the exit code and the output. Also
    checks that every decision record the template ships in docs/decisions/project-template/ is numbered 0001-0999 and
    has a row file of its own, decision-index/<table>/<number>.md, holding its row alone, under every-project only when
    numbered 0001-0099 or 0900-0999, and that the template's index includes each table's row files and lists no row of
    its own out of number order. A fixture repository with the template's index and rows checks that two plans that each
    add a record and its row file, one of them noting an amendment in another record's row file, merge one after the
    other with no conflict, as git merge-tree, the merge GitHub runs, shows, and that neither changes the index. Fixture
    Git repositories check that a record numbered below 1000 that is new since the merge base with origin/main, or with
    -Base, fails, that a renamed older one passes, and that the check is skipped, saying so, without a merge base or in
    a folder that isn't a repository's root. Prints PASS or FAIL per check and exits 1 on any failure. The checks take
    seconds.

.PARAMETER Work
    The scratch folder, deleted and recreated. Defaults to project-template-decision-index-test-<process ID> in the
    temp folder, the run's own: deleted when every check passes, kept when one fails.

.EXAMPLE
    .\tests\Test-DecisionIndex.ps1
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) "project-template-decision-index-test-$PID")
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
# Creates the fixture project $Work\<Name> and writes each file, keyed by its path relative to that root.
function New-Fixture([string]$Name, [hashtable]$Files) {
    $root = Join-Path $Work $Name
    New-Item -ItemType Directory -Force $root | Out-Null
    foreach ($relative in $Files.Keys) {
        $path = Join-Path $root $relative
        New-Item -ItemType Directory -Force (Split-Path -Parent $path) | Out-Null
        [IO.File]::WriteAllText($path, $Files[$relative], [Text.UTF8Encoding]::new($false))
    }
    $root
}
# A fixture repository whose main branch holds 0001-a.md, indexed, and whose checked-out topic branch makes the given changes: a file's text, or $null to delete it. -Origin points origin/main at main, as a full clone has it.
function New-GitFixture([string]$Name, [hashtable]$Changes, [switch]$Origin) {
    $root = New-Fixture $Name @{ 'docs/decisions/0001-a.md' = $record; 'docs/decisions/README.md' = Get-Readme @($rowA) }
    Push-Location -LiteralPath $root
    try {
        Invoke-Git init -q -b main
        Invoke-Git add -A
        Invoke-Git commit -q -m Main
        if ($Origin) { Invoke-Git update-ref refs/remotes/origin/main HEAD }
        Invoke-Git switch -q -c topic
        foreach ($relative in $Changes.Keys) {
            $path = Join-Path $root $relative
            if ($null -eq $Changes[$relative]) { Remove-Item -LiteralPath $path }
            else {
                New-Item -ItemType Directory -Force (Split-Path -Parent $path) | Out-Null
                [IO.File]::WriteAllText($path, $Changes[$relative], [Text.UTF8Encoding]::new($false))
            }
        }
        Invoke-Git add -A
        Invoke-Git commit -q --allow-empty -m Topic
    }
    finally { Pop-Location }
    $root
}
function Invoke-AdrIndex([string]$Root, [string]$Base) {
    $output = & $adrIndex -Path $Root -Base $Base 2>&1 | Out-String
    [pscustomobject]@{ Exit = $LASTEXITCODE; Output = $output }
}
function Get-Readme([string[]]$Rows) {
    (@('| ADR | Decision | Status |', '| --- | --- | --- |') + $Rows) -join "`n"
}
# The decision records in a template folder; most names start with Jinja, so the pattern is not anchored.
function Get-TemplateRecord([string]$Folder) { @(Get-ChildItem -LiteralPath $Folder -File | ForEach-Object { if ($_.Name -cmatch '([0-9]{4})-[^{}%]+?\.md') { [pscustomobject]@{ Number = [int]$Matches[1]; Record = $Matches[0] } } }) }
function Get-OutOfRange([object[]]$Records) { @($Records | Where-Object { $_.Number -lt 1 -or $_.Number -gt 999 } | ForEach-Object Record) }
function Get-SharedNumber([object[]]$Records) { @($Records | Group-Object Number | Where-Object Count -GT 1 | ForEach-Object { '{0:D4}: {1}' -f [int]$_.Name, (($_.Group.Record | Sort-Object) -join ', ') }) }
# Walks the index's lines; a heading starts a table, a row is a number, and anything else, Jinja tags included, is skipped.
function Get-IndexOrderProblem([string]$Text) {
    $section = ''
    $previous = 0
    foreach ($line in $Text -split '\r?\n') {
        if ($line -cmatch '^## (.+?)\s*$') { $section = $Matches[1]; $previous = 0 }
        elseif ($line -cmatch '^\| \[([0-9]{4})\]\(') {
            $number = [int]$Matches[1]
            if ($number -lt $previous) { '{0}: {1:D4} after {2:D4}' -f $section, $number, $previous }
            if ($section -ceq 'Every Project' -and ($number -lt 1 -or ($number -gt 99 -and $number -lt 900) -or $number -gt 999)) { '{0}: {1:D4} is outside 0001-0099 and 0900-0999' -f $section, $number }
            $previous = $number
        }
    }
}
# One line per problem with the row files under $Root, decision-index/<table>/<number>.md: a file not named so, one that
# doesn't hold exactly one row, a row for another number, a number outside its table (every-project holds 0001-0099 and
# 0900-0999, the other tables 0100-0899), a row with no record of its number, two files for one number, and a record of
# $Records with no row file.
function Get-RowFileProblem([string]$Root, [object[]]$Records) {
    $seen = @{}
    foreach ($file in @(Get-ChildItem -LiteralPath $Root -Recurse -File | Sort-Object FullName)) {
        $name = "$($file.Directory.Name)/$($file.Name)"
        if ($file.Name -cnotmatch '^([0-9]{4})\.md\z') { "${name}: not named <number>.md"; continue }
        $number = [int]$Matches[1]
        $rows = @([regex]::Matches([IO.File]::ReadAllText($file.FullName), '(?m)^(?:\{%[^%]*%\})?\| \[([0-9]{4})\]\(([0-9]{4})-[^)]+\.md\) \|'))
        if ($rows.Count -ne 1) { "${name}: holds $($rows.Count) rows, not one"; continue }
        if ([int]$rows[0].Groups[1].Value -ne $number -or [int]$rows[0].Groups[2].Value -ne $number) { "${name}: its row is another number's" }
        if (($file.Directory.Name -eq 'every-project') -ne ($number -le 99 -or ($number -ge 900 -and $number -le 999))) { "${name}: its number belongs in another table" }
        if (-not @($Records | Where-Object Number -EQ $number).Count) { "${name}: no record has its number" }
        if ($seen.ContainsKey($number)) { "${name}: $($seen[$number]) has its number too" } else { $seen[$number] = $name }
    }
    foreach ($record in $Records) { if (-not $seen.ContainsKey($record.Number)) { "$($record.Record): no row file" } }
}

$adrIndex = Join-Path $repoRoot 'template\.template\Test-AdrIndex.ps1'
$record = '# x'
$rowA = '| [0001](0001-a.md) | A | Accepted |'
$rowB = '| [0002](0002-b.md) | B | Accepted |'
$row1000 = '| [1000](1000-a.md) | A | Accepted |'
$row1001 = '| [1001](1001-b.md) | B | Accepted |'
$allIndexed = 'Decision index: 2 records, all indexed.'

# Each case: a name, the files of the fixture project, the expected exit code and the text the output must contain.
$cases = @(
    @{ Name = 'no docs/decisions folder passes'; Files = @{}; Exit = 0; Text = 'Decision index: no docs/decisions/ folder.' }
    @{
        Name  = 'records from 0001 pass'
        Files = @{
            'docs/decisions/0000-template.md' = $record
            'docs/decisions/0001-a.md'        = $record
            'docs/decisions/0002-b.md'        = $record
            'docs/decisions/README.md'        = Get-Readme @($rowA, $rowB)
        }
        Exit  = 0
        Text  = $allIndexed
    }
    @{
        Name  = 'records from 1000 pass'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/1001-b.md' = $record
            'docs/decisions/README.md' = Get-Readme @($row1000, $row1001)
        }
        Exit  = 0
        Text  = $allIndexed
    }
    @{
        Name  = 'records below and from 1000 together pass'
        Files = @{
            'docs/decisions/0003-a.md' = $record
            'docs/decisions/1000-b.md' = $record
            'docs/decisions/README.md' = Get-Readme @('| [0003](0003-a.md) | A | Accepted |', '| [1000](1000-b.md) | B | Accepted |')
        }
        Exit  = 0
        Text  = $allIndexed
    }
    @{
        Name  = "the template's records are not counted"
        Files = @{
            'docs/decisions/project-template/0001-a.md' = $record
            'docs/decisions/project-template/README.md' = Get-Readme @($rowA)
            'docs/decisions/1000-b.md'                  = $record
            'docs/decisions/README.md'                  = Get-Readme @('| [1000](1000-b.md) | B | Accepted |')
        }
        Exit  = 0
        Text  = 'Decision index: 1 records, all indexed.'
    }
    @{
        Name  = 'an unindexed record fails'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/README.md' = Get-Readme @()
        }
        Exit  = 1
        Text  = "Not in docs/decisions/README.md's index: 1000-a.md"
    }
    @{
        Name  = 'a link to a missing record fails'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/README.md' = Get-Readme @($row1000, '| [1001](1001-gone.md) | Gone | Accepted |')
        }
        Exit  = 1
        Text  = "links a record that doesn't exist: 1001-gone.md"
    }
    @{
        Name  = 'two records with one number fail'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/1000-b.md' = $record
            'docs/decisions/README.md' = Get-Readme @($row1000, '| [1000](1000-b.md) | B | Accepted |')
        }
        Exit  = 1
        Text  = 'Two records share the number 1000'
    }
    @{
        Name  = 'a row showing another number fails'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/README.md' = Get-Readme @('| [1001](1000-a.md) | A | Accepted |')
        }
        Exit  = 1
        Text  = "shows another number than its record's"
    }
    @{
        Name  = 'a row with the ADR- prefix passes'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/README.md' = Get-Readme @('| [ADR-1000](1000-a.md) | A | Accepted |')
        }
        Exit  = 0
        Text  = 'Decision index: 1 records, all indexed.'
    }
    @{
        Name  = 'a row with the ADR- prefix showing another number fails'
        Files = @{
            'docs/decisions/1000-a.md' = $record
            'docs/decisions/README.md' = Get-Readme @('| [ADR-1001](1000-a.md) | A | Accepted |')
        }
        Exit  = 1
        Text  = "shows another number than its record's"
    }
)

if (Test-Path $Work) { Remove-Item -LiteralPath $Work -Recurse -Force }
New-Item -ItemType Directory -Force $Work | Out-Null
$caseNumber = 0
foreach ($case in $cases) {
    $caseNumber++
    $root = New-Fixture "case-$caseNumber" $case.Files
    $result = Invoke-AdrIndex $root
    $ok = ($result.Exit -eq $case.Exit) -and $result.Output.Contains($case.Text)
    Check "index: $($case.Name)" $ok "exit $($result.Exit), expected $($case.Exit); expected output to contain: $($case.Text); output: $($result.Output)"
}

# A new record below 1000 is one the default branch lacks; each fixture is a Git repository with a topic branch.
$rowC = '| [1000](1000-c.md) | C | Accepted |'
$newRecords = @{
    'docs/decisions/0002-b.md' = $record
    'docs/decisions/1000-c.md' = $record
    'docs/decisions/README.md' = Get-Readme @($rowA, $rowB, $rowC)
}
$skipped = "Decision numbers: didn't check for new records numbered below 1000"

$root = New-GitFixture 'git-new' $newRecords -Origin
$result = Invoke-AdrIndex $root
$ok = ($result.Exit -eq 1) -and $result.Output.Contains("New record numbered below 1000, the template's range: 0002-b.md") -and -not $result.Output.Contains('range: 0001-a.md') -and -not $result.Output.Contains('range: 1000-c.md')
Check 'new record: a record numbered below 1000 that the default branch lacks fails' $ok "exit $($result.Exit); output: $($result.Output)"

$root = New-GitFixture 'git-renamed' @{
    'docs/decisions/0001-a.md'       = $null
    'docs/decisions/0001-renamed.md' = $record
    'docs/decisions/README.md'       = Get-Readme @('| [0001](0001-renamed.md) | A | Accepted |')
} -Origin
$result = Invoke-AdrIndex $root
$ok = ($result.Exit -eq 0) -and $result.Output.Contains('Decision index: 1 records, all indexed.') -and -not $result.Output.Contains($skipped)
Check 'new record: a record the default branch has, under a new title, passes' $ok "exit $($result.Exit); output: $($result.Output)"

$root = New-GitFixture 'git-no-origin' $newRecords
$result = Invoke-AdrIndex $root
$ok = ($result.Exit -eq 0) -and $result.Output.Contains($skipped) -and $result.Output.Contains('Decision index: 3 records, all indexed.')
Check 'new record: without a merge base the check is skipped, saying so' $ok "exit $($result.Exit); output: $($result.Output)"

$unrelated = New-GitFixture 'git-unrelated-origin' $newRecords
Push-Location -LiteralPath $unrelated
try {
    $orphan = git commit-tree 'HEAD^{tree}' -m Unrelated
    Invoke-Git update-ref refs/remotes/origin/main $orphan
}
finally { Pop-Location }
$result = Invoke-AdrIndex $unrelated
$ok = ($result.Exit -eq 0) -and $result.Output.Contains($skipped) -and $result.Output.Contains('has no merge base') -and $result.Output.Contains('Decision index: 3 records, all indexed.')
Check 'new record: a default branch with no shared history skips the check, saying so' $ok "exit $($result.Exit); output: $($result.Output)"

$result = Invoke-AdrIndex $root 'main'
$ok = ($result.Exit -eq 1) -and $result.Output.Contains('range: 0002-b.md')
Check 'new record: -Base names the commit to compare with' $ok "exit $($result.Exit); output: $($result.Output)"

$null = New-GitFixture 'git-outer' @{} -Origin
$inner = New-Fixture 'git-outer/inner' @{ 'docs/decisions/0002-b.md' = $record; 'docs/decisions/README.md' = Get-Readme @($rowB) }
$result = Invoke-AdrIndex $inner
$ok = ($result.Exit -eq 0) -and $result.Output.Contains("isn't the root of a Git repository")
Check 'new record: a folder inside another repository is skipped, not compared with it' $ok "exit $($result.Exit); output: $($result.Output)"

# A fixture folder of template records shows each repository check's building blocks working, and failing.
$fixtureRoot = New-Fixture 'template-records' @{
    '0001-a.md'                                     = $record
    "{% if stack == 'dotnet' %}0100-b.md{% endif %}" = $record
    '0100-c.md'                                     = $record
    '1000-D.md'                                     = $record
    'README.md.jinja'                               = $record
}
$fixtureRecords = Get-TemplateRecord $fixtureRoot
$found = ($fixtureRecords.Record | Sort-Object) -join ','
Check 'template records: the pattern finds plain, Jinja-named and capitalised names' ($found -eq '0001-a.md,0100-b.md,0100-c.md,1000-D.md') "found: $found"
$fixtureOutside = (Get-OutOfRange $fixtureRecords) -join ','
Check 'template records: a record numbered 1000 is out of range' ($fixtureOutside -eq '1000-D.md') "out of range: $fixtureOutside"
$fixtureShared = (Get-SharedNumber $fixtureRecords) -join ';'
Check 'template records: two records with one number are named' ($fixtureShared -eq '0100: 0100-b.md, 0100-c.md') "shared: $fixtureShared"

$fixtureIndex = @(
    '## Every Project', '', '| ADR | Decision |', '| --- | --- |', '| [0001](0001-a.md) | A |', '| [0099](0099-i.md) | I |', '| [0153](0153-b.md) | B |', '| [0899](0899-j.md) | J |',
    '| [0900](0900-f.md) | F |', '| [0999](0999-g.md) | G |', '| [1000](1000-h.md) | H |', "{%- if stack == 'dotnet' %}", '| [0002](0002-c.md) | C |', '{%- endif %}', '',
    '## Libraries', '', '| ADR | Decision |', '| --- | --- |', '| [0130](0130-d.md) | D |', '| [0135](0135-e.md) | E |'
) -join "`n"
$fixtureOrder = (Get-IndexOrderProblem $fixtureIndex) -join '; '
Check 'index order: a row below the one before it and an Every Project row outside 0001-0099 and 0900-0999 are named' ($fixtureOrder -eq 'Every Project: 0153 is outside 0001-0099 and 0900-0999; Every Project: 0899 is outside 0001-0099 and 0900-0999; Every Project: 1000 is outside 0001-0099 and 0900-0999; Every Project: 0002 after 1000') "problems: $fixtureOrder"

# Get-RowFileProblem names each kind of problem in a fixture folder of row files.
$rowFixture = New-Fixture 'row-files' @{
    'every-project/0001.md' = "| [0001](0001-a.md) | A |`n"
    'every-project/0002.md' = "No row`n"
    'every-project/0150.md' = "| [0150](0150-e.md) | E |`n"
    'dotnet/0100.md'        = "| [0101](0101-x.md) | X |`n"
    'dotnet/0800.md'        = "{% if stack == 'dotnet' %}| [0800](0800-z.md) | Z |{% endif %}`n"
    'every-project/0901.md' = "| [0901](0901-f.md) | F |`n"
    'dotnet/0950.md'        = "| [0950](0950-g.md) | G |`n"
    'every-project/0899.md' = "| [0899](0899-h.md) | H |`n"
    'every-project/0900.md' = "| [0900](0900-i.md) | I |`n"
    'every-project/0999.md' = "| [0999](0999-j.md) | J |`n"
    'every-project/1000.md' = "| [1000](1000-k.md) | K |`n"
}
$rowRecords = @(@{ Number = 1; Record = '0001-a.md' }, @{ Number = 2; Record = '0002-b.md' }, @{ Number = 3; Record = '0003-c.md' }, @{ Number = 100; Record = '0100-d.md' }, @{ Number = 150; Record = '0150-e.md' }, @{ Number = 901; Record = '0901-f.md' }, @{ Number = 950; Record = '0950-g.md' }, @{ Number = 899; Record = '0899-h.md' }, @{ Number = 900; Record = '0900-i.md' }, @{ Number = 999; Record = '0999-j.md' }, @{ Number = 1000; Record = '1000-k.md' }) | ForEach-Object { [pscustomobject]$_ }
$rowFound = (@(Get-RowFileProblem $rowFixture $rowRecords) | Sort-Object) -join '; '
$rowWanted = (@('0002-b.md: no row file', '0003-c.md: no row file', 'dotnet/0100.md: its row is another number''s', 'dotnet/0800.md: no record has its number', 'dotnet/0950.md: its number belongs in another table', 'every-project/0002.md: holds 0 rows, not one', 'every-project/0150.md: its number belongs in another table', 'every-project/0899.md: its number belongs in another table', 'every-project/1000.md: its number belongs in another table') | Sort-Object) -join '; '
Check 'row files: a row for another number, a row in another table, a file with no row, a row with no record and a record with no row file are named, and every-project takes 0900-0999 too' ($rowFound -ceq $rowWanted) "found: $rowFound"

# The template's own records, in the folder every template update replaces.
$templateFolder = Join-Path $repoRoot 'template\docs\decisions\project-template'
$templateRecords = Get-TemplateRecord $templateFolder
$outside = Get-OutOfRange $templateRecords
Check 'repository: every template decision record is numbered 0001-0999' (($templateRecords.Count -gt 0) -and -not $outside) "records: $($templateRecords.Count); outside 0001-0999: $($outside -join ', ')"

$templateIndex = [IO.File]::ReadAllText((Join-Path $templateFolder 'README.md.jinja'))
# The index's tables include their rows from decision-index/<table>/<number>.md, one file per record.
$rowRoot = Join-Path $repoRoot 'decision-index'
$rowFiles = @(Get-ChildItem -LiteralPath $rowRoot -Recurse -File -Filter '*.md')
$rowText = ($rowFiles | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
$unlinked = @($templateRecords | Where-Object { -not $rowText.Contains("($($_.Record))") } | ForEach-Object Record)
Check "repository: the template's decision index links every template record" (($templateRecords.Count -gt 0) -and -not $unlinked) "records: $($templateRecords.Count); not linked: $($unlinked -join ', ')"

$orderProblems = @(Get-IndexOrderProblem $templateIndex)
Check "repository: the template's decision index lists each table in number order, and only 0001-0099 and 0900-0999 under Every Project" ($orderProblems.Count -eq 0) "problems: $($orderProblems -join '; ')"

$rowProblems = @(Get-RowFileProblem $rowRoot $templateRecords)
Check 'repository: each row file in decision-index holds its record''s row alone, in its number''s table, one per template record' (($rowFiles.Count -gt 0) -and $rowProblems.Count -eq 0) "problems: $($rowProblems -join '; ')"

$tables = @(Get-ChildItem -LiteralPath $rowRoot -Directory | ForEach-Object Name)
$notIncluded = @($tables | Where-Object { -not $templateIndex.Contains("{% include 'decision-index/$_/%04d.md' % n ignore missing %}") })
Check 'repository: the template''s decision index includes the row files of each table in decision-index' (($tables.Count -gt 0) -and $notIncluded.Count -eq 0) "tables: $($tables.Count); not included: $($notIncluded -join ', ')"

$shared = Get-SharedNumber $templateRecords
Check 'repository: no two template decision records share a number' (($templateRecords.Count -gt 0) -and -not $shared) "records: $($templateRecords.Count); sharing a number: $($shared -join '; ')"

# Two plans that each add a decision record and its row file, from a copy of the template's index and rows, merge one
# after the other with no conflict, also when one of them notes an amendment in another record's row file.
$plans = Join-Path $Work 'two-plans'
$plansIndex = Join-Path $plans 'template/docs/decisions/project-template'
$plansRows = Join-Path $plans 'decision-index/every-project'
New-Item -ItemType Directory -Force $plansIndex, $plansRows | Out-Null
Copy-Item -LiteralPath (Join-Path $templateFolder 'README.md.jinja') -Destination $plansIndex
Copy-Item -Path (Join-Path $repoRoot 'decision-index/every-project/*.md') -Destination $plansRows
$next = 1 + [int](@(Get-ChildItem -LiteralPath $plansRows -File | ForEach-Object { [int]$_.Name.Substring(0, 4) }) | Measure-Object -Maximum).Maximum
Push-Location -LiteralPath $plans
try {
    Invoke-Git init -q -b main
    Invoke-Git add -A
    Invoke-Git commit -q -m Main
    $mainCommit = (git rev-parse HEAD)
    foreach ($plan in @{ Branch = 'plan-a'; Number = $next }, @{ Branch = 'plan-b'; Number = $next + 1 }) {
        $n = '{0:D4}' -f $plan.Number
        Invoke-Git switch -q -c $plan.Branch main
        [IO.File]::WriteAllText((Join-Path $plansIndex "$n-$($plan.Branch).md"), "# $n. $($plan.Branch)`n")
        $note = if ($plan.Branch -eq 'plan-a') { ' (amends 0001)' } else { '' }
        [IO.File]::WriteAllText((Join-Path $plansRows "$n.md"), "| [$n]($n-$($plan.Branch).md) | $($plan.Branch)$note |`n")
        $first = Join-Path $plansRows '0001.md'
        if ($note) { [IO.File]::WriteAllText($first, ([IO.File]::ReadAllText($first) -replace ' \|\r?\n$', " (amended by $n) |`n")) }
        Invoke-Git add -A
        Invoke-Git commit -q -m $plan.Branch
    }
    Invoke-Git switch -q main
    Invoke-Git merge -q --no-ff -m 'Merge plan-a' plan-a
    $null = git merge-tree --write-tree main plan-b 2>&1
    Check 'two plans: a plan that adds a record and its row file merges with no conflict after another plan that added one and amended a third landed' ($LASTEXITCODE -eq 0) "git merge-tree exited $LASTEXITCODE"
    Invoke-Git merge -q --no-ff -m 'Merge plan-b' plan-b
    $indexSame = -not (git diff --name-only $mainCommit main -- 'template/docs/decisions/project-template/README.md.jinja')
    $both = (Test-Path -LiteralPath (Join-Path $plansRows ('{0:D4}.md' -f $next))) -and (Test-Path -LiteralPath (Join-Path $plansRows ('{0:D4}.md' -f ($next + 1))))
    Check 'two plans: neither plan changes the index, and both rows are files of their own' ($indexSame -and $both) "index unchanged: $indexSame; both row files: $both"
}
finally { Pop-Location }

if ($failures.Count) { "Kept the work folder: $Work"; "Decision index tests: FAILED ($($failures.Count))"; exit 1 }
if ($ownWork) { & (Join-Path $PSScriptRoot 'Remove-TestWork.ps1') $Work }
'Decision index tests: PASSED'
exit 0
