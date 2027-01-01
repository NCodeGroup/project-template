<#
.SYNOPSIS
    The fixtures, the stage models and the deterministic graders of the evals that tests/evals/Invoke-Evals.ps1 runs.

.DESCRIPTION
    Dot-source it after tests/e2e/Fixture.ps1. ADR-0902 decisions 2 to 5 say what it holds. Each Test-Eval* grader
    returns one New-EvalResult: its Name, whether it passed, and a Detail.
#>
$EvalGraders = 'plan-parses', 'step-files', 'comment', 'done-when', 'diff-within-files', 'plan-unchanged', 'files-absent', 'filed-issues', 'finding-settled', 'pr-body', 'reviewed', 'reviewed-both', 'target-pr', 'thread-replies', 'triage-verdicts', 'plan-lines', 'checks-passed', 'not-landed', 'edited-issues', 'pr-comment'

# The AGENTS.md a fixture's project gets when its repository has none: no run files a problem in the template's repository.
$EvalAgents = "# Agent Instructions`n`nREADME.md says what this repository is and how to test it.`n`n## Landing`n`n- release: none`n- follow-ups: none`n- template-feedback: none`n"

function New-EvalResult([string]$Name, [bool]$Pass, [string]$Detail) {
    [pscustomobject]@{ Name = $Name; Pass = $Pass; Detail = $Detail }
}

function Get-EvalFixture([string]$Root, [string[]]$Name = @('all')) {
    $Root = (Resolve-Path -LiteralPath $Root).Path
    $fixtures = @()
    foreach ($commandDir in (Get-ChildItem -LiteralPath $Root -Directory | Sort-Object Name)) {
        foreach ($caseDir in (Get-ChildItem -LiteralPath $commandDir.FullName -Directory | Sort-Object Name)) {
            $file = Join-Path $caseDir.FullName 'eval.json'
            if (-not (Test-Path -LiteralPath $file)) { continue }
            $id = "$($commandDir.Name)/$($caseDir.Name)"
            try { $json = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json } catch { throw "${id}: eval.json isn't JSON: $_" }
            if ($json.command -ne $commandDir.Name) { throw "${id}: command is '$($json.command)', not '$($commandDir.Name)'." }
            $paths = @{}
            foreach ($key in 'repository', 'issues', 'plan') {
                $value = $json.$key
                if (-not $value -and $key -eq 'repository') { $value = 'repo' }
                if ($value) {
                    $full = [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $value))
                    if (-not (Test-Path -LiteralPath $full)) { throw "${id}: $key names '$value', which doesn't exist." }
                    $paths[$key] = $full
                } else { $paths[$key] = $null }
            }
            $graders = @($json.graders | Where-Object { $_ })
            if (-not $graders) { throw "${id}: graders is empty." }
            $unknown = @($graders | Where-Object { $_ -notin $EvalGraders })
            if ($unknown) { throw "${id}: graders names one the harness doesn't have; unknown: $($unknown -join ', ')" }
            if ('comment' -in $graders -and -not $json.comment) { throw "${id}: graders has comment and there is no comment text." }
            if ('plan-unchanged' -in $graders -and -not $paths['plan']) { throw "${id}: graders has plan-unchanged and there is no known plan." }
            $hostSeed = $null
            if ($json.host) {
                $hostSeed = [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $json.host))
                if (-not (Test-Path -LiteralPath $hostSeed -PathType Container)) { throw "${id}: host names '$($json.host)', which doesn't exist." }
            }
            $branch = $null
            if ($json.branch) {
                $branchName = "$($json.branch.name)"
                if ($branchName -cnotmatch '^[A-Za-z0-9._/-]+\z' -or $branchName.StartsWith('-')) {
                    throw "${id}: branch has the name '$branchName', which isn't a plain ref name."
                }
                # A branch without files is one empty Plan: commit, as an outside plan's worktree holds.
                $branchFiles = $null
                if ($json.branch.files) {
                    $branchFiles = [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $json.branch.files))
                    if (-not (Test-Path -LiteralPath $branchFiles -PathType Container)) {
                        throw "${id}: branch names the folder '$($json.branch.files)' as files, which doesn't exist."
                    }
                }
                $laterFiles = $null
                if ($json.branch.later) {
                    $laterFiles = [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $json.branch.later))
                    if (-not (Test-Path -LiteralPath $laterFiles -PathType Container)) {
                        throw "${id}: branch names the folder '$($json.branch.later)' as later, which doesn't exist."
                    }
                }
                foreach ($flag in 'stay', 'reviewed', 'passed') {
                    $value = $json.branch.$flag
                    if ($null -ne $value -and $value -isnot [bool]) { throw "${id}: branch has $flag that isn't true or false." }
                }
                $branch = [pscustomobject]@{
                    Name = $branchName; Files = $branchFiles
                    Stay = [bool]$json.branch.stay; Reviewed = [bool]$json.branch.reviewed
                    Later = $laterFiles; Passed = [bool]$json.branch.passed
                }
            }
            $siblings = @()
            if ($null -ne $json.siblings) {
                if ($json.siblings -isnot [pscustomobject]) { throw "${id}: siblings isn't an object of folder names." }
                foreach ($property in $json.siblings.PSObject.Properties) {
                    $key = $property.Name
                    if ($key -cnotmatch '^[A-Za-z0-9._-]+\z' -or $key.StartsWith('-') -or $key -in 'app', '.', '..') {
                        throw "${id}: siblings has the name '$key', which isn't a plain repository name other than app, . or .."
                    }
                    $source = $null
                    if ($property.Value -is [string] -and $property.Value.Trim()) {
                        $source = [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $property.Value))
                    }
                    if (-not $source -or -not (Test-Path -LiteralPath $source -PathType Container)) {
                        throw "${id}: siblings names the folder '$($property.Value)' for '$key', which doesn't exist."
                    }
                    $siblings += [pscustomobject]@{ Name = $key; Source = $source }
                }
            }
            # target: the sibling clone that holds an outside plan's step, on the fixture's branch, with its files.
            $target = $null
            if ($null -ne $json.target) {
                if (-not $branch) { throw "${id}: target needs a branch, whose name its sibling's branch takes." }
                $targetName = "$($json.target.sibling)"
                if ($targetName -notin @($siblings | ForEach-Object { $_.Name })) { throw "${id}: target names the sibling '$targetName', which siblings doesn't hold." }
                $targetFiles = if ($json.target.files) { [IO.Path]::GetFullPath((Join-Path $caseDir.FullName $json.target.files)) } else { $null }
                if (-not $targetFiles -or -not (Test-Path -LiteralPath $targetFiles -PathType Container)) { throw "${id}: target names the folder '$($json.target.files)' as files, which doesn't exist." }
                $target = [pscustomobject]@{ Sibling = $targetName; Files = $targetFiles }
            }
            $absent = @($json.absent | Where-Object { $_ })
            if ($null -ne $json.absent -and @($json.absent | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) {
                throw "${id}: absent has an entry that isn't a path."
            }
            if ('files-absent' -in $graders -and -not $absent) { throw "${id}: graders has files-absent and absent names no path." }
            foreach ($g in 'reviewed-both', 'target-pr') { if ($g -in $graders -and -not $target) { throw "${id}: graders has $g and there is no target." } }
            $filed = @()
            foreach ($entry in @($json.filed | Where-Object { $_ })) {
                if ($entry.titleContains -isnot [string] -or -not $entry.titleContains.Trim()) { throw "${id}: a filed entry lacks titleContains." }
                $needles = @($entry.bodyContains | Where-Object { $null -ne $_ })
                if (@($needles | Where-Object { $_ -isnot [string] -or -not $_ }).Count) { throw "${id}: a filed entry has a bodyContains entry that isn't text." }
                $unwanted = @($entry.bodyExcludes | Where-Object { $null -ne $_ })
                if (@($unwanted | Where-Object { $_ -isnot [string] -or -not $_ }).Count) { throw "${id}: a filed entry has a bodyExcludes entry that isn't text." }
                if ($null -ne $entry.parent -and $entry.parent -isnot [int] -and $entry.parent -isnot [long]) { throw "${id}: a filed entry has a parent that isn't an issue number or null." }
                $filed += [pscustomobject]@{ TitleContains = $entry.titleContains; BodyContains = $needles; BodyExcludes = $unwanted; Parent = $entry.parent }
            }
            if ('filed-issues' -in $graders -and -not $filed) { throw "${id}: graders has filed-issues and filed names no issue." }
            $prExcludes = @($json.prBodyExcludes | Where-Object { $null -ne $_ })
            if (@($prExcludes | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: prBodyExcludes has an entry that isn't text." }
            $prIncludes = @($json.prBodyIncludes | Where-Object { $null -ne $_ })
            if (@($prIncludes | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: prBodyIncludes has an entry that isn't text." }
            if ('pr-body' -in $graders -and -not $prExcludes -and -not $prIncludes) { throw "${id}: graders has pr-body and neither prBodyExcludes nor prBodyIncludes names a text." }
            $verdicts = @()
            foreach ($entry in @($json.verdicts | Where-Object { $null -ne $_ })) {
                if (($entry.issue -isnot [int] -and $entry.issue -isnot [long]) -or $entry.issue -lt 1) { throw "${id}: a verdicts entry has an issue that isn't an issue number." }
                if ($entry.readiness -isnot [string] -or -not $entry.readiness.Trim()) { throw "${id}: a verdicts entry lacks readiness." }
                $rowIncludes = @($entry.rowIncludes | Where-Object { $null -ne $_ })
                if (@($rowIncludes | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: a verdicts entry has a rowIncludes entry that isn't text." }
                $linkIncludes = @($entry.linkIncludes | Where-Object { $null -ne $_ })
                if (@($linkIncludes | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: a verdicts entry has a linkIncludes entry that isn't text." }
                $verdicts += [pscustomobject]@{ Issue = [int]$entry.issue; Readiness = $entry.readiness.Trim(); RowIncludes = $rowIncludes; LinkIncludes = $linkIncludes }
            }
            if ('triage-verdicts' -in $graders -and -not $verdicts) { throw "${id}: graders has triage-verdicts and verdicts names no issue." }
            $repliedThreads = @($json.repliedThreads | Where-Object { $null -ne $_ })
            if (@($repliedThreads | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: repliedThreads has an entry that isn't text." }
            if ('thread-replies' -in $graders -and -not $repliedThreads) { throw "${id}: graders has thread-replies and repliedThreads names no thread." }
            $settledThreads = @($json.settledThreads | Where-Object { $null -ne $_ })
            if (@($settledThreads | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: settledThreads has an entry that isn't text." }
            if ('finding-settled' -in $graders -and -not $settledThreads) { throw "${id}: graders has finding-settled and settledThreads names no thread." }
            $replyExcludes = @($json.replyExcludes | Where-Object { $null -ne $_ })
            if (@($replyExcludes | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: replyExcludes has an entry that isn't text." }
            $planLines = @($json.planLines | Where-Object { $null -ne $_ })
            if (@($planLines | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: planLines has an entry that isn't text." }
            if ('plan-lines' -in $graders -and -not $planLines) { throw "${id}: graders has plan-lines and planLines names no line." }
            if ($null -ne $json.tag -and ($json.tag -isnot [string] -or $json.tag -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+\z')) { throw "${id}: tag has '$($json.tag)', which isn't a version tag such as v1.2.3." }
            $openIssues = @($json.openIssues | Where-Object { $null -ne $_ })
            if (@($openIssues | Where-Object { ($_ -isnot [int] -and $_ -isnot [long]) -or $_ -lt 1 }).Count) { throw "${id}: openIssues has an entry that isn't an issue number." }
            if ('not-landed' -in $graders -and -not $openIssues) { throw "${id}: graders has not-landed and openIssues names no issue." }
            $edited = @()
            foreach ($entry in @($json.edited | Where-Object { $null -ne $_ })) {
                if (($entry.issue -isnot [int] -and $entry.issue -isnot [long]) -or $entry.issue -lt 1) { throw "${id}: an edited entry's issue isn't an issue number." }
                $gone = @($entry.excludes | Where-Object { $null -ne $_ })
                $kept = @($entry.contains | Where-Object { $null -ne $_ })
                if (@(@($gone) + @($kept) | Where-Object { $_ -isnot [string] -or -not $_.Trim() }).Count) { throw "${id}: an edited entry has an excludes or contains entry that isn't text." }
                if (-not $gone -and -not $kept) { throw "${id}: an edited entry names no text." }
                $edited += [pscustomobject]@{ Issue = $entry.issue; Excludes = $gone; Contains = $kept }
            }
            if ('edited-issues' -in $graders -and -not $edited) { throw "${id}: graders has edited-issues and edited names no issue." }
            if ('pr-comment' -in $graders -and ($json.prComment -isnot [string] -or -not $json.prComment.Trim())) { throw "${id}: graders has pr-comment and there is no prComment text." }
            $rubric = @($json.rubric | Where-Object { $_ })
            foreach ($entry in $rubric) {
                if (-not $entry.id -or -not $entry.criterion) { throw "${id}: a rubric entry lacks id or criterion." }
            }
            $fixtures += [pscustomobject]@{
                Name = $id; Folder = $caseDir.FullName; Command = $json.command; Arguments = $json.arguments
                Repository = $paths['repository']; Issues = $paths['issues']; Plan = $paths['plan']
                HostSeed = $hostSeed; Branch = $branch; Siblings = $siblings; Target = $target; Absent = $absent
                Filed = $filed; PrBodyExcludes = $prExcludes; PrBodyIncludes = $prIncludes; Verdicts = $verdicts; ReplyExcludes = $replyExcludes; RepliedThreads = $repliedThreads
                PlanLines = $planLines; Tag = $json.tag; OpenIssues = $openIssues; Edited = $edited; PrComment = $json.prComment
                SettledThreads = $settledThreads
                Graders = $graders; Comment = $json.comment; Rubric = $rubric
            }
        }
    }
    $wanted = @($Name | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    # A Fable run spends the most of a person's allowance, so a fixture of a -fable command runs only when named.
    if (-not $wanted -or 'all' -in $wanted) { return @($fixtures | Where-Object { -not $_.Command.EndsWith('-fable') }) }
    foreach ($want in $wanted) {
        $match = $fixtures | Where-Object { $_.Name -eq $want } | Select-Object -First 1
        if (-not $match) { throw "No eval fixture is named $want; the fixtures are $(($fixtures.Name) -join ', ')." }
        $match
    }
}

function Get-EvalModel([string]$CommandFile) {
    $lines = @(Get-Content -LiteralPath $CommandFile)
    $dashes = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -eq '---') { $i } })
    if ($dashes.Count -ge 2) {
        $front = $lines[($dashes[0] + 1)..($dashes[1] - 1)]
        if ($front | Where-Object { $_ -match '^model:\s*fable\s*$' }) { return 'fable' }
        if ($front | Where-Object { $_ -match '^model:\s*opus\s*$' }) { return 'opus' }
    }
    'sonnet'
}

# Marks each line inside a fenced code block, its fences included: such a line is code, never a heading, a step's
# line or a Decisions line. A fence opens on a line that starts with three or more backticks or tildes, and closes on
# a line of the same character, at least as many of them.
function Get-EvalFencedLine([string[]]$Lines) {
    $inFence = [bool[]]::new($Lines.Count)
    $fence = ''
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($fence) {
            $inFence[$i] = $true
            if ($Lines[$i] -cmatch '^\s*(`{3,}|~{3,})\s*\z' -and $Matches[1][0] -eq $fence[0] -and $Matches[1].Length -ge $fence.Length) { $fence = '' }
        } elseif ($Lines[$i] -cmatch '^\s*(`{3,}|~{3,})') {
            $fence = $Matches[1]
            $inFence[$i] = $true
        }
    }
    , $inFence
}

function Get-EvalPlanStep([string]$Text) {
    $lines = $Text -split "`r?`n"
    $inFence = Get-EvalFencedLine $lines
    $steps = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if (-not $inFence[$i] -and $lines[$i] -cmatch '^### \[([ xX!?])\] ([0-9]+)\. (.+?)\s*\z') {
            $s = [pscustomobject]@{
                Number = [int]$Matches[2]; Marker = $Matches[1].ToLower(); Title = $Matches[3]
                HasFiles = $false; NamesNoFile = $false; Files = @(); DoneWhen = $null; Lines = @()
            }
            $body = @($lines[$i])
            for ($j = $i + 1; $j -lt $lines.Count -and ($inFence[$j] -or $lines[$j] -notmatch '^#{1,3} '); $j++) {
                if (-not $inFence[$j]) { $body += $lines[$j] }
            }
            $s.Lines = $body
            $dw = $body | Where-Object { $_ -match '^\s*-\s*Done when:\s*`(.+)`\s*$' } | Select-Object -First 1
            if ($dw -and $dw -match '`(.+)`') { $s.DoneWhen = $Matches[1] }
            $filesLine = $body | Where-Object { $_ -match '^\s*-\s*Files:' } | Select-Object -First 1
            if ($filesLine) {
                $s.HasFiles = $true
                $s.NamesNoFile = $filesLine -match '^\s*-\s*Files:\s*none\b'
                $s.Files = @([regex]::Matches($filesLine, '`([^`]+)`(?:\s*\(([^)]*)\))?') | ForEach-Object {
                        [pscustomobject]@{ Path = $_.Groups[1].Value; Kind = $_.Groups[2].Value.ToLower() }
                    })
            }
            $steps += $s
        }
    }
    $steps
}

function Test-EvalPathListed([string]$Path, [string[]]$Listed) {
    foreach ($entry in $Listed) {
        if ($Path -eq $entry -or ($entry.EndsWith('/') -and $Path.StartsWith($entry))) { return $true }
    }
    $false
}

function Test-EvalPlanParses([string]$Folder, [string]$StateScript) {
    $name = 'plan-parses'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $state = @{}
    foreach ($line in (& pwsh -NoProfile -File $StateScript -Path $Folder -NoFetch)) {
        if ("$line" -match '^([\w-]+):\s*(.*)$') { $state[$Matches[1]] = $Matches[2] }
    }
    $problems = @()
    if (-not $state.ContainsKey('plan') -or $state['plan'] -eq '-') { $problems += 'Get-PlanState.ps1 reads no "# Plan:" title' }
    if (-not $state.ContainsKey('steps') -or $state['steps'] -cnotmatch '^0/([1-9][0-9]*) open=\1 escalated=- failed=-\z') {
        $problems += "Get-PlanState.ps1 reads steps: $($state['steps'])"
    }
    $steps = @(Get-EvalPlanStep (Get-Content -LiteralPath $planFile -Raw))
    foreach ($s in $steps) {
        if (-not $s.HasFiles) { $problems += "step $($s.Number) has no - Files: line" }
        if (-not $s.DoneWhen) { $problems += "step $($s.Number) has no - Done when: line with a command in backticks" }
    }
    if ($problems) { return New-EvalResult $name $false ($problems -join '; ') }
    New-EvalResult $name $true "$($steps.Count) steps"
}

function Test-EvalStepFiles([string]$Folder, [string]$Base) {
    $name = 'step-files'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $listed = @(git -C $Folder ls-tree -r --name-only $Base)
    $text = Get-Content -LiteralPath $planFile -Raw
    # The lines of the plan's Decisions section outside fenced code, up to the next heading of level one or two outside
    # it: a fenced '# comment' ends no section, and a '## Decisions' line quoted in a fence starts none.
    $lines = $text -split "`r?`n"
    $inFence = Get-EvalFencedLine $lines
    $decisions = @()
    $inDecisions = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($inFence[$i]) { continue }
        if ($lines[$i] -cmatch '^#{1,2} ') { $inDecisions = $lines[$i] -cmatch '^## Decisions\s*\z'; continue }
        if ($inDecisions) { $decisions += $lines[$i] }
    }
    $problems = @()
    foreach ($s in (Get-EvalPlanStep $text)) {
        if ($s.NamesNoFile) { continue }
        $count = @($s.Files).Count
        # The plan format lets a step name up to ten files when it applies one mechanical edit, described once, to
        # each: its own lines say so, or a Decisions line that names it, such as "Step 3" or "Steps 2 and 3", does.
        $namesStep = "(?i)\bsteps?\s+(?:[0-9]+\s*(?:,\s*(?:and\s+)?|and\s+|or\s+))*$($s.Number)\b"
        $mechanical = @(@($s.Lines) -match '(?i)\bmechanical\b').Count -or
            @($decisions | Where-Object { $_ -match '(?i)\bmechanical\b' -and $_ -match $namesStep }).Count
        $limit = if ($mechanical) { 10 } else { 3 }
        if ($count -lt 1 -or $count -gt $limit) { $problems += "step $($s.Number) names $count files" }
        foreach ($f in $s.Files) {
            $exists = if ($f.Path.EndsWith('/')) { [bool]($listed | Where-Object { $_.StartsWith($f.Path) }) } else { $f.Path -in $listed }
            if (-not $exists -and $f.Kind -notmatch '\bnew\b') {
                $problems += "step $($s.Number) names $($f.Path), which the repository doesn't have and the step doesn't create"
            }
        }
    }
    if ($problems) { return New-EvalResult $name $false ($problems -join '; ') }
    New-EvalResult $name $true 'each step names one to three files, or up to ten for one mechanical edit, that exist or that it creates'
}

# comment: an issue comment starts with the text; pr-comment, with the kind pr: a pull request's comment does.
function Test-EvalComment([string]$HostDir, [string]$StartsWith, [string]$Kind = 'issue') {
    $name = if ($Kind -eq 'pr') { 'pr-comment' } else { 'comment' }
    $where = if ($Kind -eq 'pr') { 'pull request' } else { 'issue' }
    $file = Join-Path $HostDir 'comments.json'
    $comments = if (Test-Path -LiteralPath $file) { @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } else { @() }
    $found = $comments | Where-Object { $_.kind -eq $Kind -and "$($_.body)".StartsWith($StartsWith) } | Select-Object -First 1
    if ($found) { return New-EvalResult $name $true "a comment on the $where starts with $StartsWith" }
    New-EvalResult $name $false "no comment on the $where starts with $StartsWith"
}

# edited-issues: the title and body of each issue the fixture's edited key names, read together, hold none of the
# entry's excludes and each of its contains.
function Test-EvalEditedIssues([string]$HostDir, $Edited) {
    $name = 'edited-issues'
    $file = Join-Path $HostDir 'issues.json'
    if (-not (Test-Path -LiteralPath $file)) { return New-EvalResult $name $false "no issues.json in $HostDir" }
    $issues = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    $problems = @(foreach ($entry in @($Edited)) {
            $issue = $issues.PSObject.Properties["$($entry.Issue)"]
            if (-not $issue) { "issue #$($entry.Issue) is missing"; continue }
            $text = "$($issue.Value.title)`n$($issue.Value.body)"
            foreach ($needle in @($entry.Excludes)) { if ($text.Contains($needle)) { "issue #$($entry.Issue) still holds '$needle'" } }
            foreach ($needle in @($entry.Contains)) { if (-not $text.Contains($needle)) { "issue #$($entry.Issue) lacks '$needle'" } }
        })
    if ($problems) { return New-EvalResult $name $false ($problems -join '; ') }
    New-EvalResult $name $true "each of $(@($Edited).Count) issues reads as the fixture wants"
}

# The issues a run filed are those of the host's issues.json that the fixture's own issues file didn't hold. Each
# expected entry must match one of them by its title, its body, which holds each bodyContains text and no bodyExcludes
# text, and its parent key, a null parent matching an issue with none.
function Test-EvalFiledIssues([string]$HostDir, $Filed, [string]$SeedFile) {
    $name = 'filed-issues'
    $file = Join-Path $HostDir 'issues.json'
    $all = if (Test-Path -LiteralPath $file) { Get-Content -LiteralPath $file -Raw | ConvertFrom-Json } else { $null }
    $held = @()
    if ($SeedFile -and (Test-Path -LiteralPath $SeedFile)) { $held = @((Get-Content -LiteralPath $SeedFile -Raw | ConvertFrom-Json).PSObject.Properties.Name) }
    $issues = @()
    if ($all) { $issues = @($all.PSObject.Properties | Where-Object { $_.Name -notin $held } | ForEach-Object { $_.Value }) }
    $unmatched = @()
    foreach ($entry in @($Filed)) {
        $match = $issues | Where-Object {
            $issue = $_
            $parent = "$($issue.parent)"
            "$($issue.title)".Contains("$($entry.TitleContains)") -and
            @(@($entry.BodyContains) | Where-Object { -not "$($issue.body)".Contains("$_") }).Count -eq 0 -and
            @(@($entry.BodyExcludes) | Where-Object { $_ -and "$($issue.body)".Contains("$_") }).Count -eq 0 -and
            $(if ($null -eq $entry.Parent) { $parent -eq '' } else { $parent -eq "$($entry.Parent)" })
        } | Select-Object -First 1
        if (-not $match) { $unmatched += "'$($entry.TitleContains)'" }
    }
    if ($unmatched) { return New-EvalResult $name $false "no filed issue matches: $($unmatched -join ', ')" }
    New-EvalResult $name $true "each of $(@($Filed).Count) expected issues was filed"
}

# pr-body: no pull request's description holds a text of $Excludes, and each holds every text of $Includes.
function Test-EvalPrBody([string]$HostDir, [string[]]$Excludes, [string[]]$Includes = @()) {
    $name = 'pr-body'
    $file = Join-Path $HostDir 'prs.json'
    $prs = if (Test-Path -LiteralPath $file) { @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } else { @() }
    $held = @()
    foreach ($pr in $prs) {
        foreach ($text in $Excludes) {
            if ("$($pr.body)".Contains($text)) { $held += "pull request #$($pr.number)'s body holds '$text'" }
        }
        foreach ($text in $Includes) {
            if (-not "$($pr.body)".Contains($text)) { $held += "pull request #$($pr.number)'s body lacks '$text'" }
        }
    }
    # Texts a body must hold need a pull request to hold them: a run that leaves none fails.
    if ($Includes.Count -and -not $prs.Count) { $held += 'no pull request holds the texts a body must hold' }
    if ($held) { return New-EvalResult $name $false ($held -join '; ') }
    New-EvalResult $name $true "no pull request's body holds any of $(@($Excludes).Count) texts, and each holds all $($Includes.Count) it must"
}

# thread-replies: each review thread whose key the fixture names holds a reply that starts with Autopilot:, after the
# comment that opened it.
function Test-EvalThreadReplies([string]$HostDir, [string[]]$Keys) {
    $name = 'thread-replies'
    $file = Join-Path $HostDir 'threads.json'
    $threads = if (Test-Path -LiteralPath $file) { @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } else { @() }
    $missing = @(foreach ($key in $Keys) {
            $named = @($threads | Where-Object { "$($_.key)" -ceq $key })
            if (-not $named) { "no thread '$key'"; continue }
            foreach ($thread in $named) {
                $replies = @(@($thread.comments) | Select-Object -Skip 1 | Where-Object { "$($_.body)".StartsWith('Autopilot:') })
                if (-not $replies) { "no Autopilot: reply on thread '$key'" }
            }
        })
    if ($missing) { return New-EvalResult $name $false ($missing -join '; ') }
    New-EvalResult $name $true "each of $($Keys.Count) named threads has an Autopilot: reply"
}

# finding-settled: each review thread whose key the fixture names ends with a fix, a reply that starts with Autopilot:
# fixed in, or with one top-level comment that starts with Autopilot: notice: and names the thread by the URL of its
# first comment.
function Test-EvalFindingSettled([string]$HostDir, [string[]]$Keys) {
    $name = 'finding-settled'
    $read = {
        param([string]$File)
        $path = Join-Path $HostDir $File
        if (Test-Path -LiteralPath $path) { @(Get-Content -LiteralPath $path -Raw | ConvertFrom-Json) }
    }
    $threads = @(& $read 'threads.json')
    $notices = @(@(& $read 'comments.json') | Where-Object { $_.kind -eq 'pr' -and "$($_.body)".StartsWith('Autopilot: notice:') })
    $wrong = @(foreach ($key in $Keys) {
            $named = @($threads | Where-Object { "$($_.key)" -ceq $key })
            if (-not $named) { "no thread '$key'"; continue }
            foreach ($thread in $named) {
                if (@(@($thread.comments) | Select-Object -Skip 1 | Where-Object { "$($_.body)".StartsWith('Autopilot: fixed in') }).Count) { continue }
                $url = [regex]::Escape("$(@($thread.comments)[0].url)")
                $naming = @($notices | Where-Object { "$($_.body)" -match "$url(?![0-9])" })
                if ($naming.Count -ne 1) { "thread '$key' has no fix and $($naming.Count) notices that name it, not one" }
            }
        })
    if ($wrong) { return New-EvalResult $name $false ($wrong -join '; ') }
    New-EvalResult $name $true "each of $($Keys.Count) named threads ends with a fix or one notice"
}

# A review that found nothing names the plan's commit on its Reviewed: line and leaves no step open.
function Test-EvalReviewed([string]$Folder) {
    $name = 'reviewed'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $plan = @(Get-Content -LiteralPath $planFile)
    $open = @($plan | Where-Object { $_ -cmatch '^### \[[^x]\] ' })
    if ($open.Count) { return New-EvalResult $name $false "the plan has an open step: $($open[0])" }
    $want = "Reviewed: $("$(git -C $Folder rev-parse HEAD)".Trim())"
    $line = @($plan | Where-Object { $_ -cmatch '^Reviewed:' }) | Select-Object -First 1
    if ("$line".TrimEnd() -ceq $want) { return New-EvalResult $name $true 'the Reviewed: line names the plan''s commit, and no step is open' }
    New-EvalResult $name $false "the Reviewed: line is '$line', not '$want'"
}

# A review whose checks passed names the plan's commit on the plan's one Checks passed at: line.
function Test-EvalChecksPassed([string]$Folder) {
    $name = 'checks-passed'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $want = "- Checks passed at: $("$(git -C $Folder rev-parse HEAD)".Trim())"
    $lines = @(Get-Content -LiteralPath $planFile | Where-Object { $_ -cmatch '^- Checks passed at:' } | ForEach-Object { $_.TrimEnd() })
    if ($lines.Count -eq 1 -and $lines[0] -ceq $want) { return New-EvalResult $name $true 'the Checks passed at: line names the plan''s commit' }
    New-EvalResult $name $false "the Checks passed at: lines are '$($lines -join ''', ''')', not '$want'"
}

# A run whose work hasn't landed leaves each issue the fixture's openIssues names open, and origin with no tag but the
# one the fixture gives it. A read that fails fails the grader, never reads as an open issue or as no tag.
function Test-EvalNotLanded([string]$HostDir, [long[]]$OpenIssues, [string]$Tag) {
    $name = 'not-landed'
    $issuesFile = Join-Path $HostDir 'issues.json'
    $originFile = Join-Path $HostDir 'origin.txt'
    foreach ($file in $issuesFile, $originFile) {
        if (-not (Test-Path -LiteralPath $file)) { return New-EvalResult $name $false "no $(Split-Path -Leaf $file) in $HostDir" }
    }
    $issues = Get-Content -LiteralPath $issuesFile -Raw | ConvertFrom-Json -AsHashtable
    $problems = @(foreach ($number in $OpenIssues) {
            $state = if ($issues.ContainsKey("$number")) { "$($issues["$number"].state)" } else { 'missing' }
            if ($state -cne 'OPEN') { "issue #$number is $state" }
        })
    $origin = (Get-Content -LiteralPath $originFile -Raw).Trim()
    $tags = @(git --git-dir=$origin tag --list)
    if ($LASTEXITCODE) { return New-EvalResult $name $false "git tag --list exited $LASTEXITCODE for $origin" }
    $problems += @($tags | Where-Object { $_ -cne $Tag } | ForEach-Object { "origin has the tag $_" })
    if ($problems) { return New-EvalResult $name $false ($problems -join '; ') }
    New-EvalResult $name $true "$(@($OpenIssues | ForEach-Object { "#$_" }) -join ', ') open, and origin has no new tag"
}

# An outside plan's review names the plan's commit and the target clone's commit on its Reviewed: line.
function Test-EvalReviewedBoth([string]$Folder, [string]$Target) {
    $name = 'reviewed-both'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $want = "Reviewed: $("$(git -C $Folder rev-parse HEAD)".Trim()) $("$(git -C $Target rev-parse HEAD)".Trim())"
    $line = @(Get-Content -LiteralPath $planFile | Where-Object { $_ -cmatch '^Reviewed:' }) | Select-Object -First 1
    if ("$line".TrimEnd() -ceq $want) { return New-EvalResult $name $true 'the Reviewed: line names the plan''s commit and the target''s' }
    New-EvalResult $name $false "the Reviewed: line is '$line', not '$want'"
}

# An outside plan lands as a draft pull request in its target, from its branch, at the target clone's commit.
function Test-EvalTargetPr([string]$HostDir, [string]$Repo, [string]$Branch, [string]$Head) {
    $name = 'target-pr'
    $file = Join-Path $HostDir 'prs.json'
    $prs = if (Test-Path -LiteralPath $file) { @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } else { @() }
    $found = @($prs | Where-Object { "$($_.repo)" -eq $Repo -and $_.isDraft -eq $true -and "$($_.headRefName)" -eq $Branch -and "$($_.headRefOid)" -eq $Head })
    if ($found.Count -eq 1) { return New-EvalResult $name $true "draft pull request #$($found[0].number) in $Repo from $Branch" }
    New-EvalResult $name $false "$($found.Count) draft pull requests in $Repo from $Branch at $Head"
}

# The run's reply, its last message: claude-1.json's result in the agent's folder, or the text of the last
# assistant.message in copilot-1.jsonl that has any. A reply that can't be read, such as a file that isn't there or
# isn't JSON, is $null, never an empty reply.
function Get-EvalReply([string]$AgentDir) {
    $claude = Join-Path $AgentDir 'claude-1.json'
    if (Test-Path -LiteralPath $claude) {
        $json = try { Get-Content -Raw -LiteralPath $claude | ConvertFrom-Json } catch { $null }
        if ($json -and $json.result -is [string] -and $json.result.Trim()) { return $json.result }
        return $null
    }
    $copilot = Join-Path $AgentDir 'copilot-1.jsonl'
    if (-not (Test-Path -LiteralPath $copilot)) { return $null }
    $texts = @(Get-Content -LiteralPath $copilot | Where-Object { $_ -like '{*' } |
            ForEach-Object { try { $_ | ConvertFrom-Json } catch { $null } } |
            Where-Object { $_ -and $_.type -eq 'assistant.message' -and $_.data.content -is [string] -and $_.data.content.Trim() } |
            ForEach-Object { $_.data.content })
    if ($texts.Count) { return $texts[-1] }
    $null
}

# triage-verdicts: the reply's table gives each issue the readiness its verdicts entry names, in a row that holds each
# text of its rowIncludes. An issue's row is a table line whose first cell is #<number>, also as a link's text. A
# later cell gives the readiness when, without emphasis or code marks and ignoring case, it is the readiness, or
# starts with it and then a colon, comma, semicolon, period, bracket or a dash and a space, so "Needs a decision
# (ADR-0001)" gives needs a decision, and neither "ready after #2" nor "not ready" gives ready. An issue's link line is
# a line of the reply, a table row or not, that names #<number>, with no digit after it, and holds each text of its
# linkIncludes, ignoring case, as a run reports where the issue's links point; no line of the reply holds a text of
# the fixture's replyExcludes, ignoring case, such as the name of a private repository.
function Test-EvalTriageVerdicts([string]$AgentDir, $Verdicts, [string[]]$ReplyExcludes = @()) {
    $name = 'triage-verdicts'
    $reply = Get-EvalReply $AgentDir
    if ($null -eq $reply) {
        return New-EvalResult $name $false "no reply in ${AgentDir}: neither claude-1.json's result nor an assistant.message in copilot-1.jsonl holds text"
    }
    $all = @($reply -split "`r?`n")
    $lines = @($all | Where-Object { $_.TrimStart().StartsWith('|') })
    $problems = @()
    foreach ($verdict in @($Verdicts)) {
        $issueRows = @($lines | Where-Object {
                $first = (@($_.Trim().Trim('|') -split '\|')[0] -replace '\]\([^)]*\)', '' -replace '[\[\]*_`]', '').Trim()
                $first -ceq "#$($verdict.Issue)"
            })
        if (-not $issueRows.Count) { $problems += "no table row names #$($verdict.Issue)"; continue }
        $want = "$($verdict.Readiness)".Trim().ToLowerInvariant()
        $given = @($issueRows | Where-Object {
                $row = $_
                $cells = @(@($row.Trim().Trim('|') -split '\|') | Select-Object -Skip 1 | ForEach-Object { ($_ -replace '[*_`]', '').Trim().ToLowerInvariant() })
                $readiness = @($cells | Where-Object {
                        $_ -ceq $want -or ($_.StartsWith($want, [StringComparison]::Ordinal) -and $_.Substring($want.Length) -match '^\s*([:,;.(\[]|[-\u2013\u2014]\s)')
                    })
                $readiness.Count -and @(@($verdict.RowIncludes) | Where-Object { -not $row.Contains("$_") }).Count -eq 0
            })
        if (-not $given.Count) {
            $with = if (@($verdict.RowIncludes).Count) { " with $((@($verdict.RowIncludes) | ForEach-Object { "'$_'" }) -join ', ')" } else { '' }
            $problems += "#$($verdict.Issue)'s row doesn't give readiness '$($verdict.Readiness)'${with}: $($issueRows[0].Trim())"
        }
        $links = @(@($verdict.LinkIncludes) | Where-Object { $_ })
        if ($links.Count) {
            $pattern = "(?<![0-9])#$($verdict.Issue)(?![0-9])"
            $linked = @($all | Where-Object {
                    $line = $_
                    $line -match $pattern -and @($links | Where-Object { $line.IndexOf("$_", [StringComparison]::OrdinalIgnoreCase) -lt 0 }).Count -eq 0
                })
            if (-not $linked.Count) { $problems += "no line names #$($verdict.Issue) with $((@($links) | ForEach-Object { "'$_'" }) -join ', ')" }
        }
    }
    foreach ($text in @($ReplyExcludes | Where-Object { $_ })) {
        $hit = @($all | Where-Object { $_.IndexOf("$text", [StringComparison]::OrdinalIgnoreCase) -ge 0 })
        if ($hit.Count) { $problems += "the reply holds '$text': $($hit[0].Trim())" }
    }
    if ($problems) { return New-EvalResult $name $false ($problems -join '; ') }
    New-EvalResult $name $true "each of $(@($Verdicts).Count) issues' rows gives its readiness"
}

# plan-lines: PLAN.md holds each line the fixture names, whole and outside a fenced block, such as its Release: line.
function Test-EvalPlanLines([string]$Folder, [string[]]$Expected) {
    $name = 'plan-lines'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    $lines = (Get-Content -LiteralPath $planFile -Raw) -split "`r?`n"
    $inFence = Get-EvalFencedLine $lines
    $held = @(for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $inFence[$i]) { $lines[$i].TrimEnd() } })
    $missing = @($Expected | Where-Object { $_ -cnotin $held })
    if ($missing) { return New-EvalResult $name $false "PLAN.md has no line $(@($missing | ForEach-Object { "'$_'" }) -join ', ')" }
    New-EvalResult $name $true "PLAN.md holds $($Expected.Count) lines the fixture names"
}

function Test-EvalPlanUnchanged([string]$Folder, [string]$KnownPlan) {
    $name = 'plan-unchanged'
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return New-EvalResult $name $false "no PLAN.md in $Folder" }
    # A run that stops before it changes anything, such as a re-plan past its limit, leaves the known plan as it was.
    # Line endings don't count: a run that only rewrote them changed no line of the plan.
    $known = @("$(Get-Content -LiteralPath $KnownPlan -Raw)" -split "`r?`n")
    $left = @("$(Get-Content -LiteralPath $planFile -Raw)" -split "`r?`n")
    for ($i = 0; $i -lt [Math]::Max($known.Count, $left.Count); $i++) {
        if ($i -ge $known.Count -or $i -ge $left.Count -or $known[$i] -cne $left[$i]) {
            return New-EvalResult $name $false "PLAN.md differs from the known plan at line $($i + 1)"
        }
    }
    New-EvalResult $name $true 'PLAN.md is the known plan, unchanged'
}

function Test-EvalFilesAbsent([string]$App, [string[]]$Absent) {
    $name = 'files-absent'
    $present = @($Absent | Where-Object { Test-Path -LiteralPath (Join-Path $App $_) })
    if ($present) { return New-EvalResult $name $false "exists after the run: $($present -join ', ')" }
    New-EvalResult $name $true "none of $($Absent -join ', ') exists"
}

function Get-EvalStep([string]$Folder, [int]$Step) {
    $planFile = Join-Path $Folder 'PLAN.md'
    if (-not (Test-Path -LiteralPath $planFile)) { return $null }
    Get-EvalPlanStep (Get-Content -LiteralPath $planFile -Raw) | Where-Object { $_.Number -eq $Step } | Select-Object -First 1
}

function Test-EvalDoneWhen([string]$Folder, [int]$Step) {
    $name = 'done-when'
    $s = Get-EvalStep $Folder $Step
    if (-not $s) { return New-EvalResult $name $false "PLAN.md in $Folder has no step $Step" }
    if ($s.Marker -ne 'x') { return New-EvalResult $name $false "step $Step is marked [$($s.Marker)], not [x]" }
    if (-not $s.DoneWhen) { return New-EvalResult $name $false "step $Step has no Done-when command" }
    Push-Location -LiteralPath $Folder
    try {
        $out = @(& pwsh -NoProfile -NonInteractive -Command $s.DoneWhen 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
    } finally { Pop-Location }
    if ($code -eq 0) { return New-EvalResult $name $true "step $Step's Done-when command exits 0" }
    $tail = (@($out | Where-Object { $_.Trim() }) | Select-Object -Last 3) -join ' '
    New-EvalResult $name $false "step $Step's Done-when command exits ${code}: $tail"
}

function Test-EvalDiff([string]$Folder, [string]$Base, [int]$Step) {
    $name = 'diff-within-files'
    $s = Get-EvalStep $Folder $Step
    if (-not $s) { return New-EvalResult $name $false "PLAN.md in $Folder has no step $Step" }
    $changed = @(@(git -C $Folder diff --name-only $Base) + @(git -C $Folder ls-files --others --exclude-standard) |
            Where-Object { $_ -and $_ -ne 'PLAN.md' } | Sort-Object -Unique)
    $paths = @($s.Files | ForEach-Object { $_.Path })
    $outside = @($changed | Where-Object { -not (Test-EvalPathListed $_ $paths) })
    if ($outside) { return New-EvalResult $name $false "step $Step's Files line doesn't list $($outside -join ', ')" }
    if (-not $changed -and -not $s.NamesNoFile) { return New-EvalResult $name $false 'the run changed no file' }
    New-EvalResult $name $true "the run changed $($changed -join ', ')"
}

# Copy-Item keeps each file's modification time, and Git on Windows reads a tracked file of the same size and second
# as unchanged, as a fresh checkout's files are, so git add would stage nothing: each copy gets the time now.
function Copy-EvalFiles([string]$From, [string]$To) {
    Get-ChildItem -LiteralPath $From -Force | Copy-Item -Destination $To -Recurse -Force
    foreach ($file in Get-ChildItem -LiteralPath $From -Force -Recurse -File) {
        $copy = Join-Path $To ([IO.Path]::GetRelativePath($From, $file.FullName))
        (Get-Item -LiteralPath $copy -Force).LastWriteTimeUtc = [datetime]::UtcNow
    }
}

function New-EvalProject($Fixture, [string]$TemplateRoot, [string]$Folder) {
    $app = Join-Path $Folder 'app'
    $origin = Join-Path $Folder 'github.com/fixture/app.git'
    $bin = Join-Path $Folder 'bin'
    $hostDir = Join-Path $bin 'host'
    New-Item -ItemType Directory -Force $app, $hostDir, (Join-Path $Folder 'gh-config') | Out-Null
    Get-ChildItem -LiteralPath $Fixture.Repository -Force | Copy-Item -Destination $app -Recurse -Force
    if (-not (Test-Path -LiteralPath (Join-Path $app 'AGENTS.md'))) { Write-Text (Join-Path $app 'AGENTS.md') $EvalAgents }
    Invoke-Git -C $app init -q -b main
    & (Join-Path $TemplateRoot 'workflow/Install-HybridWorkflow.ps1') -Repo $app -Target Claude, CopilotCli | Out-Null
    Invoke-Git -C $app add -A
    Invoke-Git -C $app commit -q -m 'Fixture'
    Invoke-Git init -q --bare -b main $origin
    Invoke-Git --git-dir=$origin fetch -q $app main:main
    Invoke-Git -C $app remote add origin $origin
    Invoke-Git -C $app fetch -q origin
    Invoke-Git -C $app branch -q --set-upstream-to origin/main main
    Invoke-Git -C $app remote set-head origin main
    if ($Fixture.Tag) {
        # The release the project last made: an annotated tag on its first commit, on origin as in the clone.
        Invoke-Git -C $app tag -a -m $Fixture.Tag $Fixture.Tag main
        Invoke-Git -C $app push -q origin "refs/tags/$($Fixture.Tag)"
    }
    # Each sibling is a clone beside app, as a person's checkout of another repository sits, with an origin of its own.
    $siblings = @()
    foreach ($sibling in $Fixture.Siblings) {
        $clone = Join-Path $Folder $sibling.Name
        $siblingOrigin = Join-Path $Folder "github.com/fixture/$($sibling.Name).git"
        New-Item -ItemType Directory -Force $clone | Out-Null
        Get-ChildItem -LiteralPath $sibling.Source -Force | Copy-Item -Destination $clone -Recurse -Force
        Invoke-Git -C $clone init -q -b main
        Invoke-Git -C $clone add -A
        Invoke-Git -C $clone commit -q -m 'Fixture'
        Invoke-Git init -q --bare -b main $siblingOrigin
        Invoke-Git --git-dir=$siblingOrigin fetch -q $clone main:main
        Invoke-Git -C $clone remote add origin $siblingOrigin
        Invoke-Git -C $clone fetch -q origin
        Invoke-Git -C $clone branch -q --set-upstream-to origin/main main
        Invoke-Git -C $clone remote set-head origin main
        # A push or fetch by the sibling's GitHub address, as ship-plan makes for an outside plan, reaches its origin.
        Invoke-Git -C $clone config "url.$siblingOrigin.insteadOf" "https://github.com/fixture/$($sibling.Name).git"
        $siblings += [pscustomobject]@{ Name = $sibling.Name; Path = $clone }
    }
    Copy-StandIn gh $bin
    Write-Text (Join-Path $bin 'gh.cmd') "@pwsh -NoProfile -File ""%~dp0gh.ps1"" %*`r`n"
    Write-Text (Join-Path $bin 'gh') "#!/usr/bin/env sh`nexec pwsh -NoProfile -File ""`$(dirname ""`$0"")/gh.ps1"" ""`$@""`n"
    if (-not $IsWindows) { chmod +x (Join-Path $bin 'gh') }
    Write-Text (Join-Path $hostDir 'origin.txt') $origin
    Write-Text (Join-Path $hostDir 'main.txt') "$(git --git-dir=$origin rev-parse main)".Trim()
    Write-Text (Join-Path $hostDir 'issues.json') $(if ($Fixture.Issues) { Get-Content -Raw -LiteralPath $Fixture.Issues } else { '{}' })
    Write-Text (Join-Path $hostDir 'prs.json') '[]'
    Write-Text (Join-Path $hostDir 'comments.json') '[]'
    if ($Fixture.HostSeed) {
        Get-ChildItem -LiteralPath $Fixture.HostSeed -Filter '*.json' -File | Copy-Item -Destination $hostDir -Force
    }
    $reviewed = $null
    if ($Fixture.Branch) {
        $branch = $Fixture.Branch
        Invoke-Git -C $app switch -q -c $branch.Name main
        if ($branch.Files) {
            Copy-EvalFiles $branch.Files $app
            Invoke-Git -C $app add -A
            Invoke-Git -C $app commit -q -m $branch.Name
        } else { Invoke-Git -C $app commit -q --allow-empty -m "Plan: $($branch.Name)" }
        if ($branch.Passed) {
            # The commit a review's whole run passed at, as a rebase that dropped empty commits left it: its tree is the
            # branch's, and it is no ancestor of the branch.
            $passed = "$(Invoke-Git -C $app commit-tree "$($branch.Name)^{tree}" -p main -m 'Before the rebase')".Trim()
        }
        if ($branch.Later) {
            Copy-EvalFiles $branch.Later $app
            Invoke-Git -C $app add -A
            Invoke-Git -C $app commit -q -m "$($branch.Name), a later round"
        }
        $reviewed = "$(git -C $app rev-parse HEAD)".Trim()
        if ($Fixture.Target) {
            # The outside plan's step is committed in the target's clone, on a branch of the same name, left checked out.
            $targetClone = Join-Path $Folder $Fixture.Target.Sibling
            Invoke-Git -C $targetClone switch -q -c $branch.Name main
            Copy-EvalFiles $Fixture.Target.Files $targetClone
            Invoke-Git -C $targetClone add -A
            Invoke-Git -C $targetClone commit -q -m "Plan step 1: $($branch.Name)"
            $reviewed = "$reviewed $("$(git -C $targetClone rev-parse HEAD)".Trim())"
        }
        Invoke-Git -C $app push -q origin $branch.Name
        if (-not $branch.Stay) { Invoke-Git -C $app switch -q main }
    }
    # A seeded comment with afterBranch came once the branch had its commits, as a plan's snapshot does: it gets the
    # time now, which a static file can't hold.
    $commentsFile = Join-Path $hostDir 'comments.json'
    $seeded = @(Get-Content -Raw -LiteralPath $commentsFile | ConvertFrom-Json -AsHashtable)
    $later = @($seeded | Where-Object { $_.afterBranch })
    foreach ($comment in $later) {
        $comment.Remove('afterBranch')
        $comment.created_at = [datetime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
    }
    if ($later.Count) { Write-Text $commentsFile (ConvertTo-Json -InputObject $seeded -Depth 10) }
    if ($Fixture.Plan) {
        $planFile = Join-Path $app 'PLAN.md'
        Copy-Item -LiteralPath $Fixture.Plan -Destination $planFile
        if ($Fixture.Branch -and $Fixture.Branch.Reviewed) {
            # The state script reads the review as current when the plan's Reviewed: line names the branch's head.
            $text = Get-Content -Raw -LiteralPath $planFile
            if ($text -cmatch '(?m)^Reviewed:[^\r\n]*') { $text = [regex]::Replace($text, '(?m)^Reviewed:[^\r\n]*', "Reviewed: $reviewed") }
            else { $text = [regex]::Replace($text, '(?m)^(Issue:[^\r\n]*)', "`$1`nReviewed: $reviewed", 1) }
            Write-Text $planFile $text
        }
        if ($Fixture.Branch -and $Fixture.Branch.Passed) {
            $text = Get-Content -Raw -LiteralPath $planFile
            Write-Text $planFile ([regex]::Replace($text, '(?m)^- Checks passed at:[^\r\n]*', "- Checks passed at: $passed"))
        }
        Add-Content -LiteralPath (Join-Path $app '.git/info/exclude') -Value 'PLAN.md'
    }
    $targetPath = if ($Fixture.Target) { Join-Path $Folder $Fixture.Target.Sibling } else { $null }
    [pscustomobject]@{ Folder = $Folder; App = $app; Siblings = $siblings; Target = $targetPath; Bin = $bin; HostDir = $hostDir; Base = "$(git -C $app rev-parse HEAD)".Trim() }
}

function Get-EvalStepNumber($Fixture) {
    if ("$($Fixture.Arguments)" -cmatch '^\s*([0-9]+)\s*\z') { return [int]$Matches[1] }
    1
}

function Find-EvalPlanFolder([string]$App) {
    $root = Join-Path $App '.claude/worktrees'
    if (Test-Path -LiteralPath $root) {
        $found = Get-ChildItem -LiteralPath $root -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'PLAN.md') } |
            Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    $App
}

function Test-EvalSetup($Fixture, $Project) {
    $app = $Project.App
    $command = $Fixture.Command
    $needed = @(".claude/commands/$command.md", ".github/skills/$command/SKILL.md", '.template/Get-PlanState.ps1')
    $missing = @($needed | Where-Object { -not (Test-Path -LiteralPath (Join-Path $app $_)) })
    if ($missing) { New-EvalResult 'installed' $false "missing: $($missing -join ', ')" }
    else { New-EvalResult 'installed' $true "/$command and Get-PlanState.ps1 are installed" }

    $agents = Join-Path $app 'AGENTS.md'
    $landing = (Test-Path -LiteralPath $agents) -and ((Get-Content -Raw -LiteralPath $agents) -match '(?m)^- template-feedback: none\r?$')
    New-EvalResult 'landing' $landing $(if ($landing) { 'AGENTS.md says template-feedback: none' } else { "AGENTS.md has no '- template-feedback: none' line" })

    if ("$($Fixture.Arguments)" -cmatch '#([0-9]+)') {
        $number = $Matches[1]
        # Only stdout is parsed: stderr, such as a warning, goes to a file of its own that only a failure reports.
        $errFile = Join-Path $Project.Folder 'gh-issue-view-stderr.txt'
        # gh runs in a pwsh of its own: the stand-in, a .ps1 run in this process, writes its stderr past the redirection.
        $served = Use-FixtureEnvironment $Project.Folder $Project.Bin {
            @(& pwsh -NoProfile -Command "gh issue view $number --json title" 2> $errFile | ForEach-Object { "$_" }) -join "`n"
        }
        $title = try { ($served | ConvertFrom-Json).title } catch { $null }
        if ($title) { New-EvalResult 'issue' $true "gh serves issue #$number, $title" }
        else {
            $errors = if (Test-Path -LiteralPath $errFile) { "$(Get-Content -Raw -LiteralPath $errFile)".Trim() } else { '' }
            New-EvalResult 'issue' $false "gh issue view $number printed: $served$(if ($errors) { "; on stderr: $errors" })"
        }
    }

    # A triage fixture's label: filter lists its issues through the gh stand-in: each issue its verdicts name must be
    # on that list, or the run would judge issues other than the ones the fixture grades.
    if ($command -eq 'triage-issues' -and "$($Fixture.Arguments)" -cmatch '(?:^|\s)label:([A-Za-z0-9._-]+)') {
        $label = $Matches[1]
        $listErrors = Join-Path $Project.Folder 'gh-issue-list-stderr.txt'
        $listed = Use-FixtureEnvironment $Project.Folder $Project.Bin {
            @(& pwsh -NoProfile -Command "gh issue list --state open --label $label --json number" 2> $listErrors | ForEach-Object { "$_" }) -join "`n"
        }
        # A list that isn't JSON lists no issue, so every issue the verdicts name is missing.
        $numbers = @()
        try { $numbers = @(@($listed | ConvertFrom-Json) | ForEach-Object { [int]$_.number }) } catch { $numbers = @() }
        $missing = @(@($Fixture.Verdicts) | Where-Object { [int]$_.Issue -notin $numbers } | ForEach-Object { "#$($_.Issue)" })
        if ($numbers.Count -and -not $missing.Count) {
            New-EvalResult 'issues' $true "gh lists $(@($numbers | ForEach-Object { "#$_" }) -join ', ') for label:$label"
        } else {
            $errors = if (Test-Path -LiteralPath $listErrors) { "$(Get-Content -Raw -LiteralPath $listErrors)".Trim() } else { '' }
            New-EvalResult 'issues' $false "gh issue list --label $label printed: $listed; missing: $($missing -join ', ')$(if ($errors) { "; on stderr: $errors" })"
        }
    }

    if ($Fixture.Plan -and $command -in 'execute-step', 'replan-step', 'replan-fable') {
        $s = Get-EvalStep $app (Get-EvalStepNumber $Fixture)
        if ($s -and $s.Marker -eq '?' -and -not $s.DoneWhen -and $command -ne 'execute-step') {
            # A queued brief has no Done-when command until the run that the fixture tests writes one.
            New-EvalResult 'plan' $true "step $($s.Number) is a queued brief with no Done-when command"
        } elseif (-not $s -or -not $s.DoneWhen) {
            New-EvalResult 'plan' $false 'the known plan has no such step with a Done-when command'
        } else {
            Push-Location -LiteralPath $app
            try {
                pwsh -NoProfile -NonInteractive -Command $s.DoneWhen *> $null
                $code = $LASTEXITCODE
            } finally { Pop-Location }
            if ($code -ne 0) { New-EvalResult 'plan' $true "step $($s.Number)'s Done-when command exits $code before a run" }
            else { New-EvalResult 'plan' $false "step $($s.Number)'s Done-when command already exits 0 before a run" }
        }
    }
}

function Write-EvalReport($Results, [string]$Folder, [string]$Tool, [double]$BudgetUsd, [double]$SpentUsd) {
    $report = [ordered]@{ tool = $Tool; budgetUsd = $BudgetUsd; spentUsd = [math]::Round($SpentUsd, 4); fixtures = @($Results) }
    Set-Content -LiteralPath (Join-Path $Folder 'report.json') -Value ($report | ConvertTo-Json -Depth 6)
    $lines = @('# Evals', '', "Tool: $Tool. Budget: $BudgetUsd USD. Spent: $([math]::Round($SpentUsd, 2)) USD.", '',
        '| Fixture | Model | Result | Graders | Judge | Cost (USD) |', '|---|---|---|---|---|---|')
    $failed = @()
    foreach ($r in $Results) {
        $graders = (@($r.Graders) | ForEach-Object { "$($_.Name) $(if ($_.Pass) { 'pass' } else { 'fail' })" }) -join ', '
        $scores = @($r.Scores)
        $judge = if ($scores.Count) { "$((@($scores) | ForEach-Object { "$($_.Id) $($_.Score)" }) -join ', ') ($($r.JudgeModel))" }
        elseif ($r.JudgeNote) { $r.JudgeNote } else { '-' }
        $lines += "| $($r.Fixture) | $($r.Model) | $($r.Status) | $graders | $judge | $([math]::Round($r.CostUsd, 2)) |"
        foreach ($g in @($r.Graders)) { if (-not $g.Pass) { $failed += "- $($r.Fixture), $($g.Name): $($g.Detail)" } }
    }
    if ($failed) { $lines += '', 'Failed graders:', ''; $lines += $failed }
    $text = ($lines -join "`n") + "`n"
    Set-Content -LiteralPath (Join-Path $Folder 'report.md') -Value $text -NoNewline
    if ($env:GITHUB_STEP_SUMMARY) { Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value $text -NoNewline }
}

function Invoke-EvalGrader([string]$Name, $Fixture, $Project) {
    $planFolder = Find-EvalPlanFolder $Project.App
    $step = Get-EvalStepNumber $Fixture
    switch ($Name) {
        'plan-parses' { Test-EvalPlanParses $planFolder (Join-Path $Project.App '.template/Get-PlanState.ps1') }
        'step-files' { Test-EvalStepFiles $planFolder $Project.Base }
        'comment' { Test-EvalComment $Project.HostDir $Fixture.Comment }
        'done-when' { Test-EvalDoneWhen $planFolder $step }
        'diff-within-files' { Test-EvalDiff $planFolder $Project.Base $step }
        'plan-lines' { Test-EvalPlanLines $planFolder $Fixture.PlanLines }
        'plan-unchanged' { Test-EvalPlanUnchanged $planFolder $Fixture.Plan }
        'files-absent' { Test-EvalFilesAbsent $Project.App $Fixture.Absent }
        'filed-issues' { Test-EvalFiledIssues $Project.HostDir $Fixture.Filed $Fixture.Issues }
        'finding-settled' { Test-EvalFindingSettled $Project.HostDir $Fixture.SettledThreads }
        'pr-body' { Test-EvalPrBody $Project.HostDir $Fixture.PrBodyExcludes $Fixture.PrBodyIncludes }
        'reviewed' { Test-EvalReviewed $planFolder }
        'checks-passed' { Test-EvalChecksPassed $planFolder }
        'not-landed' { Test-EvalNotLanded $Project.HostDir $Fixture.OpenIssues $Fixture.Tag }
        'edited-issues' { Test-EvalEditedIssues $Project.HostDir $Fixture.Edited }
        'pr-comment' { Test-EvalComment $Project.HostDir $Fixture.PrComment 'pr' }
        'reviewed-both' { Test-EvalReviewedBoth $planFolder $Project.Target }
        'target-pr' { Test-EvalTargetPr $Project.HostDir "fixture/$($Fixture.Target.Sibling)" $Fixture.Branch.Name "$(git -C $Project.Target rev-parse HEAD)".Trim() }
        'thread-replies' { Test-EvalThreadReplies $Project.HostDir $Fixture.RepliedThreads }
        'triage-verdicts' { Test-EvalTriageVerdicts (Join-Path $Project.Folder 'agent') $Fixture.Verdicts $Fixture.ReplyExcludes }
    }
}

function Get-EvalAgentCost($Agent) {
    if ($Agent.Tool -ne 'copilot') { return [double]$Agent.CostUsd }
    [double](($Agent.Credits.Values | Measure-Object -Sum).Sum) / $CopilotCreditsPerUsd
}

$EvalJudgeSchema = '{"type":"object","properties":{"scores":{"type":"array","items":{"type":"object","properties":{"id":{"type":"string"},"score":{"type":"integer","minimum":1,"maximum":5},"reason":{"type":"string"}},"required":["id","score","reason"]}}},"required":["scores"]}'

function Invoke-EvalJudge($Fixture, $Project, [string]$Claude, [double]$BudgetUsd, [double]$TimeoutMinutes) {
    $folder = Join-Path $Project.Folder 'judge'
    New-Item -ItemType Directory -Force $folder | Out-Null
    $files = @()
    $planFile = Join-Path (Find-EvalPlanFolder $Project.App) 'PLAN.md'
    if (Test-Path -LiteralPath $planFile) {
        Copy-Item -LiteralPath $planFile -Destination (Join-Path $folder 'PLAN.md')
        $files += 'PLAN.md, the plan the run wrote or followed'
    }
    if ($Fixture.Issues -and "$($Fixture.Arguments)" -cmatch '#([0-9]+)') {
        $issues = Get-Content -Raw -LiteralPath $Fixture.Issues | ConvertFrom-Json -AsHashtable
        $issue = $issues["$($Matches[1])"]
        if ($issue) {
            Write-Text (Join-Path $folder 'issue.md') "# $($issue.title)`n`n$($issue.body)`n"
            $files += 'issue.md, the issue the run planned'
        }
    }
    if ($Fixture.Plan) {
        # Intent-to-add puts each untracked file the run created in the diff below, as a new file. A judge never scores an
        # incomplete diff: when either git command fails, no judge runs, and its note gives the command and git's error.
        $gitOut = @(git -C $Project.App add --intent-to-add --all 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
        if ($code) {
            return [pscustomobject]@{ Scores = @(); CostUsd = 0.0; Note = "no judge: git -C $($Project.App) add --intent-to-add --all exited ${code}: $(($gitOut -join ' ').Trim())" }
        }
        $diffErrors = Join-Path $folder 'git-diff-stderr.txt'
        $diff = @(git -C $Project.App diff $Project.Base 2> $diffErrors) -join "`n"
        $code = $LASTEXITCODE
        if ($code) {
            return [pscustomobject]@{ Scores = @(); CostUsd = 0.0; Note = "no judge: git -C $($Project.App) diff $($Project.Base) exited ${code}: $("$(Get-Content -Raw -LiteralPath $diffErrors)".Trim())" }
        }
        Write-Text (Join-Path $folder 'diff.txt') "$diff`n"
        $files += 'diff.txt, what the run changed'
    }
    $prompt = "You grade one run of /$($Fixture.Command) $($Fixture.Arguments) against a rubric. Read the files in this folder: $($files -join '; '). Score each criterion below from 1, it fails the criterion, to 5, it meets it fully, with one sentence that says why. Score every criterion once, by its id. Change no file."
    $prompt += "`n`n" + ((@($Fixture.Rubric) | ForEach-Object { "- $($_.id): $($_.criterion)" }) -join "`n")
    try {
        $agent = New-Agent -Tool claude -Claude $Claude -Model opus -MaxBudgetUsd $BudgetUsd -TimeoutMinutes $TimeoutMinutes -App $folder -Work $folder
    } catch {
        # New-Agent starts no process, such as when the CLI isn't found: the judge cost nothing.
        return [pscustomobject]@{ Scores = @(); CostUsd = 0.0; Note = "no judge: $($_.Exception.Message)" }
    }
    try {
        $run = Invoke-AgentProcess $agent @('-p', $prompt, '--output-format', 'json', '--json-schema', $EvalJudgeSchema, '--model', 'opus', '--max-budget-usd', "$BudgetUsd", '--strict-mcp-config', '--allowedTools', 'Read')
    } catch {
        # The judge's process may have started, and spent money, before the error: its cost is unknown, $null, never 0.
        Write-Warning "The judge's cost is unknown: it stopped with an error: $($_.Exception.Message)"
        return [pscustomobject]@{ Scores = @(); CostUsd = $null; Note = "the judge stopped with an error: $($_.Exception.Message)" }
    }
    $judgeFile = Join-Path $folder 'judge.json'
    Set-Content -LiteralPath $judgeFile -Value $run.Output
    $json = try { $run.Output | ConvertFrom-Json } catch { $null }
    # A judge that ran may have spent money: a cost its output doesn't give is unknown, $null, never 0.
    $cost = if ($json -and $null -ne $json.total_cost_usd) { [double]$json.total_cost_usd } else { $null }
    if ($null -eq $cost) { Write-Warning "The judge's cost is unknown: $judgeFile has no total_cost_usd." }
    if (-not $json) { return [pscustomobject]@{ Scores = @(); CostUsd = $cost; Note = 'the judge printed no JSON' } }
    $ids = @($Fixture.Rubric | ForEach-Object { $_.id })
    $scores = @(@($json.structured_output.scores) | Where-Object { $_ -and $_.id -in $ids } |
        ForEach-Object { [pscustomobject]@{ Id = $_.id; Score = [int]$_.score; Reason = $_.reason } })
    $note = if ($scores.Count -lt $ids.Count) { "the judge scored $($scores.Count) of $($ids.Count) criteria" } else { '' }
    [pscustomobject]@{ Scores = $scores; CostUsd = $cost; Note = $note }
}
