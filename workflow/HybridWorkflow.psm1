# Shared helpers for the plan-and-execute workflow: read prompt templates, expand includes, fill inputs.
$script:TemplateDir = Join-Path $PSScriptRoot 'templates' | Resolve-Path | Select-Object -ExpandProperty Path

function Get-HybridTemplateDir { $script:TemplateDir }

# Splits a template file into its front-matter fields and body.
function Read-HybridTemplateFile([string]$Path) {
    $raw = [IO.File]::ReadAllText($Path) -replace "`r`n", "`n"
    $meta = [ordered]@{}
    $body = $raw
    $front = ''
    if ($raw -match '(?s)^---\n(.*?)\n---\n(.*)$') {
        $front = $Matches[1]
        $body = $Matches[2]
        foreach ($line in $front -split "`n") {
            if ($line -match '^([A-Za-z-]+):\s*(.*)$') { $meta[$Matches[1]] = $Matches[2].Trim() }
        }
    }
    [pscustomobject]@{ Meta = $meta; Body = $body.Trim() + "`n"; FrontMatter = $front }
}

# Prompt templates are the .md files with a "role" field; excludes agents, the plan format, the example and the README. Targets lists the installer targets a template goes to: its "targets" field, or all three. Command is the name it installs as: its "command" field, or its file name.
function Get-HybridTemplateList {
    $list = @(Get-ChildItem (Get-HybridTemplateDir) -Filter '*.md' -File |
        Where-Object { $_.Name -notlike '*.agent.md' -and $_.Name -notlike '_*' -and $_.Name -notin 'README.md', 'PLAN.example.md' } |
        ForEach-Object {
            $t = Read-HybridTemplateFile $_.FullName
            if ($t.Meta.role) {
                $targets = if ($t.Meta.targets) { @($t.Meta.targets -split '\s*,\s*') } else { @('VSCode', 'Claude', 'CopilotCli') }
                $unknown = @($targets | Where-Object { $_ -notin 'VSCode', 'Claude', 'CopilotCli' })
                if ($unknown) { throw "Template '$($_.BaseName)' has unknown targets: $($unknown -join ', '). Use VSCode, Claude or CopilotCli." }
                [pscustomobject]@{
                    Name         = $_.BaseName
                    Command      = if ($t.Meta.command) { $t.Meta.command } else { $_.BaseName }
                    Role         = $t.Meta.role
                    Description  = $t.Meta.description
                    ArgumentHint = $t.Meta.'argument-hint'
                    AppendFormat = $t.Meta.'append-format' -eq 'true'
                    Worktree     = $t.Meta.worktree
                    Targets      = $targets
                    Body         = $t.Body
                }
            }
        } | Sort-Object Role, Name)
    foreach ($target in 'VSCode', 'Claude', 'CopilotCli') {
        $clash = @($list | Where-Object { $target -in $_.Targets } | Group-Object Command | Where-Object { $_.Count -gt 1 })
        foreach ($c in $clash) {
            throw "Templates $($c.Group.Name -join ' and ') both install as '$($c.Name)' for $target. Give one another command or other targets."
        }
    }
    $list
}

function Get-HybridTemplate([string]$Name) {
    $t = Get-HybridTemplateList | Where-Object Name -EQ $Name
    if (-not $t) { throw "Unknown template '$Name'. Run New-PlanPrompt.ps1 -List to see the templates." }
    $t
}

# Replaces {{PROMPT:name|input}} with that template's body (plus the plan format when it appends one), and {{BODY:name|input}} with its body alone. A fragment's own includes are expanded too. Part tokens stay, except in a {{PROMPT:name|input}} include of a prompt, which keeps each part's text in place, as an agent does.
function Expand-HybridInclude([string]$Text) {
    [regex]::Replace($Text, '\{\{(PROMPT|BODY):([A-Za-z0-9_-]+)(?:\|([^}]*))?\}\}', {
            param($m)
            $kind = $m.Groups[1].Value
            $name = $m.Groups[2].Value
            $inputText = $m.Groups[3].Value
            if ($name.StartsWith('_')) { return (Expand-HybridInclude (Read-HybridTemplateFile (Join-Path (Get-HybridTemplateDir) "$name.md")).Body).Trim() }
            if ($kind -eq 'BODY') { return (Expand-HybridInclude (Get-HybridTemplate $name).Body.Replace('{{INPUT}}', $inputText)).Trim() }
            (Get-HybridPromptText -Name $name -Placeholder $inputText).Trim()
        })
}

# Full prompt text for a template; {{INPUT}} becomes $Placeholder (literal task text, $ARGUMENTS, ${input:...}), {{STATE_SCRIPT}} becomes the command that runs Get-PlanState.ps1 and {{CHECK_SCRIPT}} the path of the check-default-branch.mjs beside it. With -TemplateFeedback, a template whose role isn't executor ends with _template-feedback.md; includes never pass it, so a command holds the section once. A template whose role is orchestrator opens with _coordinator-model.md. With -KeepParts, each part token stays, for the installer to split a Copilot skill or a Claude Code command by; without it, each part's text stays in place.
# {{WATCH_SCRIPT}} becomes the watch-pull-requests.mjs beside the check: $CheckScript with its file name changed. A
# $CheckScript of another file name throws, since the watcher's path would then be the check's own.
function Get-HybridPromptText([string]$Name, [string]$Placeholder, [string]$StateScript = 'pwsh -NoProfile -File .template/Get-PlanState.ps1', [string]$CheckScript = '.template/check-default-branch.mjs', [switch]$TemplateFeedback, [switch]$KeepParts) {
    if ($CheckScript -notmatch 'check-default-branch\.mjs\z') { throw "Get-HybridPromptText: -CheckScript names no check-default-branch.mjs, beside which the watcher is written: $CheckScript" }
    $t = Get-HybridTemplate $Name
    $text = $t.Body
    if ($t.Role -eq 'orchestrator') { $text = (Read-HybridTemplateFile (Join-Path (Get-HybridTemplateDir) '_coordinator-model.md')).Body.TrimEnd() + "`n`n" + $text }
    if ($t.AppendFormat) { $text = $text.TrimEnd() + "`n`n" + (Read-HybridTemplateFile (Join-Path (Get-HybridTemplateDir) '_plan-format.md')).Body }
    if ($TemplateFeedback -and $t.Role -ne 'executor') { $text = $text.TrimEnd() + "`n`n" + (Read-HybridTemplateFile (Join-Path (Get-HybridTemplateDir) '_template-feedback.md')).Body }
    $text = $text.Replace('{{INPUT}}', $Placeholder)
    $text = (Expand-HybridInclude $text).Replace('{{STATE_SCRIPT}}', $StateScript).Replace('{{CHECK_SCRIPT}}', $CheckScript).Replace('{{WATCH_SCRIPT}}', ($CheckScript -replace 'check-default-branch\.mjs\z', 'watch-pull-requests.mjs'))
    if ($KeepParts) { $text } else { Expand-HybridPart $text }
}

# A part token marks a section of a template's text as a part (the template's ADR-0906): a line {{PART:<name>|<case>}},
# the section's lines, then a line {{/PART}}. <name> is lowercase ASCII letters and digits in words joined by single
# hyphens; <case> says when a reader needs the section, such as "when the kind of plan is bugfix" or "every run".
# Returns the text's lines and parts in order (Items) and the parts by name (Parts), each with its Name, Case and Lines.
# Throws on a token not alone on its line, a part inside a part, a {{/PART}} that closes none, a part never closed, a
# name used twice, a name or case of the wrong shape, and a part that is empty or starts or ends with a blank line.
# A token line counts wherever it stands, inside a fenced code block too, so a template never shows a token's text.
function Get-HybridPartSection([string]$Text) {
    $items = [Collections.Generic.List[object]]::new()
    $parts = [ordered]@{}
    $open = $null
    foreach ($line in $Text -split "`n") {
        if ($line -cmatch '^\{\{PART:([^|}]*)\|([^}]*)\}\}$') {
            $name = $Matches[1]
            $case = $Matches[2].Trim()
            if ($open) { throw "Part '$($open.Name)' holds another part, '$name': a part names no other part." }
            if ($name -cnotmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { throw "Part name '$name' isn't lowercase ASCII letters and digits in words joined by single hyphens." }
            if (-not $case) { throw "Part '$name' names no case." }
            if ($parts.Contains($name)) { throw "Part '$name' is named twice." }
            $open = [pscustomobject]@{ Name = $name; Case = $case; Lines = [Collections.Generic.List[string]]::new() }
            $parts[$name] = $open
        }
        elseif ($line -ceq '{{/PART}}') {
            if (-not $open) { throw '{{/PART}} closes no part.' }
            if ($open.Lines.Count -eq 0 -or -not $open.Lines[0].Trim() -or -not $open.Lines[$open.Lines.Count - 1].Trim()) { throw "Part '$($open.Name)' is empty, or starts or ends with a blank line." }
            $items.Add($open)
            $open = $null
        }
        elseif ($line.Contains('{{PART:') -or $line.Contains('{{/PART}}')) { throw "A part token stands alone on its line: $line" }
        elseif ($open) { $open.Lines.Add($line) }
        else { $items.Add($line) }
    }
    if ($open) { throw "Part '$($open.Name)' has no {{/PART}} line." }
    [pscustomobject]@{ Items = $items; Parts = $parts }
}

# The line a split command's entry holds where a part's text stood (the template's ADR-0906 decision 5). $Folder is the
# folder the entry names its parts by: references/ for a Copilot skill, .claude/command-parts/<name>/ or
# ~/.claude/command-parts/<name>/ for a Claude Code command (the template's ADR-0953).
function Get-HybridPartPointer([string]$Name, [string]$Case, [string]$Folder = 'references/') {
    'The text of this section is in `{0}{1}.md`: read that part {2}.' -f $Folder, $Name, $Case
}

# The note and the list of parts that open a split command's entry, right after its front matter (the template's
# ADR-0906 decision 5). $Parts is Split-HybridPart's Parts, and $Folder is as Get-HybridPartPointer takes it. A Claude
# Code command in a repository says which checkout's folder it means, since its session can move to a plan's worktree.
function Get-HybridPartNote($Parts, [string]$Folder = 'references/') {
    $list = foreach ($name in $Parts.Keys) { '- `{0}{1}.md`: {2}' -f $Folder, $name, $Parts[$name].Case }
    $where = if ($Folder -ceq 'references/') { ' beside this file' } elseif (-not $Folder.StartsWith('~')) { ' of the checkout this file came from' } else { '' }
    "This command is in parts. Read this file whole first, then each part the list below names, whole, from the ``$Folder`` folder$where, when its case applies and before you act on that case:" + "`n`n" + ($list -join "`n")
}

# $Text with each part token line dropped, so each part's text stays in place, word for word: what every render but a
# Copilot skill and a Claude Code command gets. Text without a part comes back as it is.
function Expand-HybridPart([string]$Text) {
    $read = Get-HybridPartSection $Text
    if ($read.Parts.Count -eq 0) { return $Text }
    @(foreach ($item in $read.Items) { if ($item -is [string]) { $item } else { $item.Lines } }) -join "`n"
}

# Splits $Text for a Copilot skill or a Claude Code command: Body is the text with each part's lines replaced by the
# line that names it, by $Folder as Get-HybridPartPointer takes it, and Parts holds each part by name, in the order they
# stand, with its Case and Text.
function Split-HybridPart([string]$Text, [string]$Folder = 'references/') {
    $read = Get-HybridPartSection $Text
    $parts = [ordered]@{}
    foreach ($p in $read.Parts.Values) { $parts[$p.Name] = [pscustomobject]@{ Case = $p.Case; Text = $p.Lines -join "`n" } }
    $body = @(foreach ($item in $read.Items) { if ($item -is [string]) { $item } else { Get-HybridPartPointer $item.Name $item.Case $Folder } }) -join "`n"
    [pscustomobject]@{ Body = $body; Parts = $parts }
}

# The text a split command held before its split, as ADR-0907 decision 4 in the template's decision records checks it:
# its entry without the note and the list of parts that open its body, with each line that names a part replaced by that
# part's text. $Path is a Copilot skill's folder, whose entry is its SKILL.md and whose parts are in its references
# folder, or a Claude Code command's file, commands/<name>.md, whose parts are in command-parts/<name> beside its
# folder. An entry with no parts folder is given as it is. Throws when the entry doesn't open with the note and a list,
# a listed part has no file or no line that names it exactly once, or the parts folder holds a file the list doesn't
# name.
function Join-HybridPart([string]$Path) {
    $isCommand = [IO.Path]::GetExtension($Path) -ceq '.md'
    $entry = if ($isCommand) { $Path } else { Join-Path $Path 'SKILL.md' }
    $folder = if ($isCommand) { Join-Path (Split-Path -Parent (Split-Path -Parent $Path)) "command-parts/$([IO.Path]::GetFileNameWithoutExtension($Path))" } else { Join-Path $Path 'references' }
    $text = [IO.File]::ReadAllText($entry)
    if (-not (Test-Path -LiteralPath $folder)) { return $text }
    $lines = $text -split "`n"
    $close = [Array]::IndexOf($lines, '---', 1)
    $named = if ($isCommand) { [regex]::Match("$($lines[$close + 1])", '`((?:~/)?\.claude/command-parts/[^`/]+/)`').Groups[1].Value } else { 'references/' }
    $note = ((Get-HybridPartNote ([ordered]@{}) $named) -split "`n")[0]
    if ($lines[0] -cne '---' -or $close -lt 1 -or $lines[$close + 1] -cne $note -or $lines[$close + 2] -cne '') { throw "$entry doesn't open with the note on its parts." }
    $pointers = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $i = $close + 3
    while ($i -lt $lines.Count -and $lines[$i] -cmatch ('^- `' + [regex]::Escape($named) + '([a-z0-9]+(?:-[a-z0-9]+)*)\.md`: (.+)$')) {
        $pointers[(Get-HybridPartPointer $Matches[1] $Matches[2] $named)] = $Matches[1]
        $i++
    }
    if ($pointers.Count -eq 0 -or $i -ge $lines.Count -or $lines[$i] -cne '') { throw "$entry lists no part, or no blank line follows its list." }
    $listed = @($pointers.Values | ForEach-Object { "$_.md" })
    $unlisted = @(Get-ChildItem -LiteralPath $folder -Force | Where-Object { $_.Name -cnotin $listed } | ForEach-Object Name)
    if ($unlisted) { throw "$folder holds $($unlisted -join ', '), which the list of parts doesn't name." }
    $seen = @{}
    $joined = @(
        $lines[0..$close]
        foreach ($line in $lines | Select-Object -Skip ($i + 1)) {
            if (-not $pointers.ContainsKey($line)) { $line; continue }
            $name = $pointers[$line]
            $seen[$name] = 1 + [int]$seen[$name]
            $file = Join-Path $folder "$name.md"
            if (-not (Test-Path -LiteralPath $file)) { throw "$entry lists $name, which has no file in $(Split-Path -Leaf $folder)." }
            [IO.File]::ReadAllText($file).TrimEnd("`n")
        }
    )
    $unseen = @($pointers.Values | Where-Object { $seen[$_] -ne 1 })
    if ($unseen) { throw "$entry doesn't name each of these parts exactly once where its text stood: $($unseen -join ', ')." }
    $joined -join "`n"
}

Export-ModuleMember -Function Get-HybridTemplateDir, Read-HybridTemplateFile, Get-HybridTemplateList, Get-HybridTemplate, Expand-HybridInclude, Get-HybridPromptText, Expand-HybridPart, Split-HybridPart, Get-HybridPartNote, Join-HybridPart
