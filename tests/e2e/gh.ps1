<#
.SYNOPSIS
A stand-in for the GitHub CLI that the end-to-end tests put on PATH.

.DESCRIPTION
Run as `gh <args>`. It keeps its state in JSON files in the `host` folder beside it (`issues.json`, `prs.json`,
`comments.json`, optional `threads.json` with the pull requests' review threads, `reviews.json` with their review
summaries, and `origin.txt`), logs each call to `host/calls.log`, and fails on calls it doesn't support (logged as
UNSUPPORTED) or that the workflow must never make (logged as FORBIDDEN): merging a pull request, marking it ready,
closing it, and a GraphQL mutation that resolves a thread, dismisses a review, merges, or changes a pull request or
a branch. `pr view` of a branch with no pull request fails as gh does (logged as NOTFOUND). `pr view <branch>` picks the branch's open pull request, else its newest, and `pr list` without `--state` lists open pull requests, as gh does. An optional `forbidden.txt` names more commands to refuse, one `<command> <subcommand>` per line, such as
`pr edit`. An optional `review-seed.json` holds the review threads, review summaries and top-level comments the first
pull request gets when it is opened. An optional `review-seed-push.json` holds the review a pull request gets on the first
read of its threads, comments or reviews, GraphQL or REST, after a /review comment posted once its branch on origin has moved past the head it was opened at, as NCode Review reviews a push only when a writer asks. Once that seed is given, or without one, a later /review comment on a newer head gets a review with no findings: the stand-in records the commit as reviewed, so its check run completes.
`api repos/<owner>/<repo>/commits/<sha>/check-runs` answers one completed `Code review` check run of the app `ncode-review`, with the conclusion `neutral` and the title `No findings`, or the title `review-title.txt` in its host folder holds, such as `Review skipped`, for a commit whose push review it has given, giving it first when a /review comment asked for it, and evaluates only simple `--jq` paths, the count of completed check runs of one app, and the count of those that are `neutral` with a title that doesn't start with `Review`, which the commands read as a posted review.
`api repos/<owner>/<repo>/issues/comments/<id>` answers a comment it holds by its id, as the commands read a post back
after making it; with `-X PATCH` it saves the `body` field as given, and it refuses an edit of a `/review` comment and
any comment's delete (logged as FORBIDDEN), because the workflow leaves a `/review` comment as it was posted and deletes
no comment. A comment's id is never given again (`last-comment-id.txt`). A comment asks for a review when NCode Review
would read it as `/review`: its first line, once everything from a `---` line on is set aside, is `/review`. An optional
`footer.txt` holds a footer it appends, after a blank line and a `---` line, to each top-level comment and thread reply
it saves, as a Claude Code cloud session's tooling does, so a `/review` comment saved with it still asks for a review.
`api repos/<owner>/<repo>/pulls/comments/<id>` answers a review comment or thread reply by its id, and with `-X PATCH` saves its body as given; it refuses a delete.
An optional footer-pr-only.txt keeps the footer off issue comments, such as a plan snapshot, so the first post that comes back with it is one on the pull request.
On that route it reads the method as gh does, from `-X PATCH`, `-XPATCH`, `-X=PATCH` or `--method=PATCH`, and takes a
call with `-f`, `-F`, `--field`, `--raw-field` or `--input` and no method as the POST gh sends, which it refuses.
`api repos/<owner>/<repo>/pulls?head=<owner>:<branch>&state=all`, `api repos/<owner>/<repo>/issues/<number>` and `api repos/<owner>/<repo>/releases/tags/<tag>` answer the state script's REST calls from `prs.json` and `issues.json`, a release always not found (logged as NOTFOUND).
An optional approver.json, {"login": "ncode-review-approver", "keeps": "<comment>"}, stands for a repository whose default
branch requires an approval that NCode Review's approver app gives: api repos/<owner>/<repo>/rules/branches/<branch> answers a
pull_request rule with one required approval, and each /review comment on a pull request, on its opened head too, gets a
review. A `blocker` or `should-fix` finding of the bot stands while its thread is unresolved and no reply on it starts
with `Autopilot: fixed in`. While one stands, the review approves nothing and, once a thread, answers an `Autopilot:`
reply on it with the keeps text; when none does, the approver's APPROVED review of that head joins reviews.json.
With "holdsFixed": true in approver.json, a fixed finding stands too until its thread is resolved, and gh api graphql takes
the mutation resolveReviewThread.
With a checkRun key, {"summary": "<text>", "text": "<text>"}, review-seed.json also completes the opening review's
check run on the head the pull request opens with, with that output, until the review of a /review comment replaces it.
An optional graphql-refused.txt makes it refuse gh api graphql and the pr, issue, release and repo commands as a Claude Code cloud session's proxy does (logged as GRAPHQL), so a command must use the REST routes below.
api repos/<owner>/<repo>/pulls/<number>, its /ccr/review_threads, /comments and /reviews (the last two paged by per_page and page) answer the pull request and its review threads, comments and reviews from prs.json, threads.json and reviews.json.
api graphql answers a pull request's comments, reviews and reviewThreads one page at a time, by the first: and after:
the query gives each connection, reading after:'s variable from the call's -f or -F field of that name: a page's
endCursor is cursor:<n>, where n counts its connection's nodes through the page's last, or null on an empty page, a
connection without first: answers every node, and a cursor it never gave fails the call (logged as UNSUPPORTED).
api repos/<owner>/<repo>/code-scanning/alerts and api repos/<owner>/<repo>/secret-scanning/alerts, with an alert's number and a secret scanning alert's /locations, answer the alerts of an optional code-scanning-alerts.json or secret-scanning-alerts.json, a list paged by per_page and page; without that file they fail with exit 1 and an HTTP 404 line on stderr (logged as NOTFOUND), as GitHub answers for a repository without code scanning or secret scanning, so a command reaches its rule for a repository that has none of those alerts. A ref= query keeps the code scanning alerts whose most_recent_instance.ref it names, and a state= query those in that state; a code scanning alert with an open_while text is open while the file at its location on the branch of the pull request its ref names, refs/pull/<number>/merge, holds that text on origin, and fixed once a push takes it out, as code scanning's analysis of the push closes it; when that branch isn't on origin, or git can't read it, the call fails (logged as UNSUPPORTED) and never serves the alert as fixed.
An optional alerts-unreadable.txt makes every read of both alert routes, with or without a ref= query, fail with exit 1 and an HTTP 502 line on stderr (logged as UNREADABLE), as an entry's blocked_by_fails does, so a test reaches a command's rule for an alert read that fails.
An optional code-scanning-unanalyzed.txt stands for a repository whose code scanning runs but has no analysis of a pull request's merge ref: a code scanning read with a ref= query fails with exit 1 and an HTTP 404 line, no analysis found, on stderr (logged as NOTFOUND), a read of one alert by its number is not found, and a read without a ref lists no alert, so a test reaches a command's rule for a code scanning read that finds no analysis of the merge ref.
api repos/<owner>/<repo>/pulls/<number>/files and its /commits (paged by per_page and page) list the files the pull request's branch on origin changes from its base branch, each with its filename and status, and its commits, oldest first, each with its sha and parents; when the base or head branch isn't on origin, or git can't read them, the call fails (logged as UNSUPPORTED) and never answers an empty list.
api repos/<owner>/<repo> answers the repository its path names, fixture/app for {owner}/{repo}, with permissions.push true and private as an optional repos.json gives it, {"<owner>/<repo>": {"private": true}}, else false; gh pr create --repo <owner>/<repo> and a POST to api repos/<owner>/<repo>/pulls open a pull request in that repository, from the branch its origin beside the app's holds, and api repos/<owner>/<repo>/pulls?... lists that repository's alone.
That list gives each pull request's author, author_association and head repository: fixture-owner and OWNER unless its
entry's author and authorAssociation keys say otherwise, and someone/app for one with isCrossRepository. Its head.sha is
the entry's headRefOid, else, for an open one that is no fork's, the tip of its branch on origin, or null without one.
api repos/<owner>/<repo>/actions/runs?head_sha=<sha> answers host/runs.json's runs on the commit, or one passed push run of .github/workflows/ci.yml without that file, and api repos/<owner>/<repo>/actions/workflows answers host/workflows.json's workflows, or none, paged by per_page and page.
api repos/<owner>/<repo>/issues/<number>/comments (GET paged, POST a body), pulls/<number>/comments/<id>/replies (POST, to a thread's first comment) save and answer comments and thread replies as the pr comment command and the GraphQL reply do; /ccr resolve, auto-merge and draft routes, and a PATCH of pulls/<number> under forbidden.txt's pr edit, are refused (FORBIDDEN).
That GET gives a comment's created_at and updated_at when comments.json records its time, and lists only the comments
of since= or later, as GitHub does; a comment with no time recorded is listed whatever since= says.
api repos/<owner>/<repo>/issues/<number> also gives an issue's REST id (900000 plus its number, unless its entry in issues.json has an id), its html_url, in the repository its entry's repo key names, such as fixture/lib, else fixture/app, its user.login and author_association from its entry's author and authorAssociation keys, fixture-owner and OWNER by default, its type as type.name from the entry's type key (Epic, Story, Task or Bug, else null), its parent_issue_url from its parent key, in the repository the parent's own entry's repo key names, else fixture/app, its sub_issues_summary, counted over the issues whose parent key is its number, and its issue_dependencies_summary, counted over its blocked_by key, a list of issue numbers; api repos/<owner>/<repo>/issues/<number>/sub_issues and its /dependencies/blocked_by (paged by per_page and page) list those issues, each with its id, number, title, state and html_url; a POST of api repos/<owner>/<repo>/issues/<number>/sub_issues with -F sub_issue_id=<id> sets the parent key of the issue in issues.json whose REST id is <id> to <number> and answers the parent issue as the issue route does, and an <id> no issue has fails with exit 1 and an HTTP 422 line on stderr (logged as UNSUPPORTED); an entry whose blocked_by_fails key is true has its /dependencies/blocked_by read fail with exit 1 and an HTTP 502 line on stderr (logged as UNREADABLE), so a test reaches a command's rule for a read that fails.
api -X GET search/issues answers the open issues of issues.json that carry the query's label:"<name>", for repo:fixture/app only, as the problems-and-lessons section searches for one that covers an item; a POST to api repos/<owner>/<repo>/issues files an issue there, with its title, body, type and labels[] fields, as that section files one.
`issue list` answers the open issues of issues.json in fixture/app that carry every `--label` it names, newest
first, up to `--limit` (30 by default), with the fields `--json` names, and whose title or body holds every plain
word of `--search`, in any case; a `--search` qualifier other than `sort:`, a quote, an operator (AND, OR or NOT) or a
word that starts with `-`, a `--state` other than open, a `--repo` other than fixture/app, a `--limit` that isn't a
whole number from 1, or any `--assignee`, `--author`, `--milestone`, `--mention` or `--app` fails the call (logged as
UNSUPPORTED), since a filter it can't apply would answer the wrong issues. It reads each option as gh does, by its short
name too, in its letter case, such as `-s` for `--state` and `-S` for `--search`, and as `--name=value` or `-xvalue`.
`api repos/<owner>/<repo>/commits/<sha>/pulls` (paged by per_page and page) answers the pull requests of prs.json
whose mergeCommit.oid starts with the commit, or none, as GitHub lists the pull requests that hold a commit.
An optional board.json holds the organization's one GitHub Project, {"owner", "number", "fields", "items", "moves"}, which the REST Projects API routes serve: api orgs/<owner>/projectsV2/<number>/fields answers its fields (a page after the first is empty); a POST of orgs/<owner>/projectsV2/<number>/items with -f type=Issue -f owner=fixture -f repo=app -F number=<an issue in issues.json> adds the issue's item and answers it, or, when the board has it already, fails with exit 1 and `gh: Content already exists in this project (HTTP 422)` on stderr (logged as EXISTS), as GitHub's REST API does; a GET of orgs/<owner>/projectsV2/<number>/items with -f q=<filter> or ?q=<filter> lists the board's items, each with its content's number and repository_url, keeping those whose number the filter names, where the filter holds only repo:fixture/app and issue numbers (another term is unsupported); when board.json's items_fails key is true, that read fails with exit 1 and an HTTP 502 line on stderr (logged as UNREADABLE), as an entry's blocked_by_fails does, so a test reaches a command's rule for a failed items read; and -X PATCH of .../items/<item id> --input <file>, whose first fields entry names the Status field's id and one of its options' id as its value, sets the item's status to that option's name.raw (each option's name is {raw, html}, as GitHub's REST API answers it), appends {number, status} to moves and logs MOVE #<number> <status>. A call for another project, or without board.json, fails as not found (NOTFOUND); any other projectsV2 call, or an edit that names another field or option, is unsupported (UNSUPPORTED).
#>
$ErrorActionPreference = 'Stop'
$script:CallArgs = $args
$hostDir = Join-Path $PSScriptRoot 'host'
New-Item -ItemType Directory -Force $hostDir | Out-Null
$callsLog = Join-Path $hostDir 'calls.log'
. (Join-Path $PSScriptRoot 'StandInLog.ps1')
Add-StandInLog $callsLog "CALL $($args -join ' ')"

function Read-Json([string]$Name, $Default) {
    $file = Join-Path $hostDir $Name
    if (-not (Test-Path -LiteralPath $file)) { return $Default }
    return ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($file)) -AsHashtable
}
function Write-Json([string]$Name, $Value) {
    $text = ConvertTo-Json -InputObject $Value -Depth 10
    [IO.File]::WriteAllText((Join-Path $hostDir $Name), $text.Replace("`r`n", "`n"))
}
function Get-Option([string[]]$Names) {
    $list = @($script:CallArgs)
    for ($i = 0; $i -lt $list.Count; $i++) {
        $arg = "$($list[$i])"
        if ($arg -in $Names) {
            if ($i + 1 -lt $list.Count) { return (@($list[$i + 1]) -join ',') }
            return $null
        }
        foreach ($name in $Names) {
            if ($arg.StartsWith("$name=")) { return $arg.Substring($name.Length + 1) }
        }
    }
    return $null
}
function Test-Flag([string[]]$Names) {
    foreach ($arg in $script:CallArgs) { if ("$arg" -in $Names) { return $true } }
    return $false
}
function Get-Field([string]$Key) {
    $list = @($script:CallArgs)
    for ($i = 0; $i -lt $list.Count - 1; $i++) {
        $flag = "$($list[$i])"
        if ($flag -in '-F', '-f', '--field', '--raw-field') {
            $pair = "$($list[$i + 1])"
            if ($pair.StartsWith("$Key=")) {
                $value = $pair.Substring($Key.Length + 1)
                # As gh does, a typed field (-F) whose value starts with @ is read from that file.
                if ($flag -in '-F', '--field' -and $value.StartsWith('@') -and $value.Length -gt 1) { return [IO.File]::ReadAllText($value.Substring(1)) }
                return $value
            }
        }
    }
    return $null
}
function Write-Result($Value) {
    $fields = Get-Option '--json'
    if ($fields) {
        $keys = $fields -split ','
        $pick = {
            param($item)
            $picked = @{}
            foreach ($key in $keys) { if ($item.ContainsKey($key)) { $picked[$key] = $item[$key] } }
            $picked
        }
        if ($Value -is [hashtable]) { $Value = & $pick $Value }
        elseif ($Value -is [array]) { $Value = @($Value | ForEach-Object { & $pick $_ }) }
    }
    $jq = Get-Option '--jq'
    if ($jq -and $jq -match '^(\.[A-Za-z_]\w*)+$') {
        $current = $Value
        foreach ($key in $jq.Substring(1) -split '\.') {
            if ($current -is [hashtable] -and $current.ContainsKey($key)) { $current = $current[$key] } else { $current = $null; break }
        }
        # A boolean prints as gh and jq print it, true or false, never as PowerShell's True or False.
        if ($current -is [bool]) { "$current".ToLowerInvariant() }
        elseif ($current -is [string] -or $current -is [ValueType]) { "$current" }
        else { ConvertTo-Json -InputObject $current -Depth 10 }
        return
    }
    ConvertTo-Json -InputObject $Value -Depth 10
}
function Stop-Call([string]$Kind, [string]$Message, $CallArgs = $script:CallArgs) {
    Add-StandInLog $callsLog "$Kind $($CallArgs -join ' ')"
    [Console]::Error.WriteLine($Message)
    exit 1
}

function Get-Body {
    $file = Get-Option '--body-file', '-F'
    if ($file) { return [IO.File]::ReadAllText($file) }
    $body = Get-Option '--body', '-b'
    if ($null -ne $body) { return $body }
    return ''
}
# Whether a comment's body asks NCode Review for a review, as NCode Review v1.1.2 reads a command: the body without white
# space around it, cut at its first thematic-break line (such as the `---` an agent's footer starts with), has a first
# line that is `/review`, in any letter case, with nothing else on it.
function Test-ReviewCommand([string]$Body) {
    $text = "$Body".Trim()
    $rule = [regex]::Match($text, '(?m)^[ \t]{0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*\r?$')
    if ($rule.Success) { $text = $text.Substring(0, $rule.Index).Trim() }
    return ($text -split '\r?\n', 2)[0].Trim() -match '^/review$'
}
# The body a comment or a thread reply is saved with: with host/footer.txt, the body sent, a blank line, a --- line and
# that footer, as a Claude Code cloud session's tooling appends one to what it posts.
function Get-SavedBody([string]$Body) {
    $footerFile = Join-Path $hostDir 'footer.txt'
    if (-not (Test-Path -LiteralPath $footerFile)) { return $Body }
    return $Body.TrimEnd() + "`n`n---`n" + ([IO.File]::ReadAllText($footerFile)).Trim()
}
# The id a new top-level comment gets: one more than any id given so far, which host/last-comment-id.txt keeps, so a
# deleted comment's id is never given again.
function Get-NextCommentId($Comments) {
    $idFile = Join-Path $hostDir 'last-comment-id.txt'
    $id = 1000
    if (Test-Path -LiteralPath $idFile) { $id = [long]([IO.File]::ReadAllText($idFile)).Trim() }
    foreach ($c in @($Comments)) { if ("$($c.url)" -match '#issuecomment-(\d+)$' -and [long]$Matches[1] -gt $id) { $id = [long]$Matches[1] } }
    $id++
    [IO.File]::WriteAllText($idFile, "$id")
    return $id
}
# The id a new review comment gets: one more than the largest #discussion_r number in threads.json and the one
# host/last-review-comment-id.txt keeps, so ids never collide and a given id is never given again.
function Get-NextReviewCommentId {
    $idFile = Join-Path $hostDir 'last-review-comment-id.txt'
    $id = 2000
    if (Test-Path -LiteralPath $idFile) { $id = [long]([IO.File]::ReadAllText($idFile)).Trim() }
    foreach ($t in @(Read-Json 'threads.json' @())) {
        foreach ($c in @($t.comments)) { if ("$($c.url)" -match '#discussion_r(\d+)$' -and [long]$Matches[1] -gt $id) { $id = [long]$Matches[1] } }
    }
    $id++
    [IO.File]::WriteAllText($idFile, "$id")
    return $id
}
function Get-NextNumber {
    $max = 0
    foreach ($key in (Read-Json 'issues.json' @{}).Keys) { if ([int]$key -gt $max) { $max = [int]$key } }
    foreach ($pr in @(Read-Json 'prs.json' @())) { if ([int]$pr.number -gt $max) { $max = [int]$pr.number } }
    return $max + 1
}
# The bare origin a repository's branches are read from: host/origin.txt names fixture/app's, and any other repository
# is a sibling, whose origin is <owner>/<name>.git in the github.com folder that holds the app's.
function Get-OriginPath([string]$Repo) {
    $path = ([IO.File]::ReadAllText((Join-Path $hostDir 'origin.txt'))).Trim()
    if ($Repo -ne 'fixture/app') { $path = Join-Path (Split-Path -Parent (Split-Path -Parent $path)) "$Repo.git" }
    return $path
}
# A pull request's head commit: its entry's headRefOid, else, for an open one that is no fork's, the tip of its branch on
# origin, so a fixture can seed a pull request before its branch has a commit. $null when neither gives one.
function Get-HeadOid($Pr, [string]$Repo) {
    if ("$($Pr.headRefOid)") { return "$($Pr.headRefOid)" }
    if ($Pr.state -ne 'OPEN' -or $Pr.isCrossRepository -or -not (Test-Path -LiteralPath (Join-Path $hostDir 'origin.txt'))) { return $null }
    $oid = git --git-dir=$(Get-OriginPath $Repo) rev-parse --verify -q "refs/heads/$($Pr.headRefName)" 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return "$oid"
}
# A time as GitHub writes it. ConvertFrom-Json reads such a text back as a date, so an answer formats it again; no time
# is one before any run.
function Get-Timestamp($Time) {
    if (-not $Time) { return '2026-01-01T00:00:00Z' }
    return ([datetime]$Time).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ', [cultureinfo]::InvariantCulture)
}
function Add-Comment([string]$Kind, [int]$Number, [string]$Path, [string]$Body) {
    $comments = @(Read-Json 'comments.json' @())
    $id = Get-NextCommentId $comments
    $url = "https://github.com/fixture/app/$Path/$Number#issuecomment-$id"
    $body = $Body
    if (-not ($Kind -eq 'issue' -and (Test-Path -LiteralPath (Join-Path $hostDir 'footer-pr-only.txt')))) { $body = Get-SavedBody $body }
    $comments += @{ kind = $Kind; number = $Number; body = $body; url = $url; author = @{ login = 'fixture-owner' }; authorAssociation = 'OWNER'; created_at = (Get-Timestamp ([datetime]::UtcNow)) }
    Write-Json 'comments.json' $comments
    return $url
}
# Gives the first pull request opened the review in host/review-seed.json, then deletes the seed: threads, with the
# earlier replies a seed thread lists and its isResolved, false by default, go to threads.json, review summaries to
# reviews.json and top-level comments to comments.json.
# Each keeps the authorAssociation the seed gives it, and has none when the seed gives none.
function Add-ReviewSeed([int]$Number, [string]$PrUrl, [string]$SeedName = 'review-seed.json') {
    $seedFile = Join-Path $hostDir $SeedName
    if (-not (Test-Path -LiteralPath $seedFile)) { return }
    $seed = Read-Json $SeedName @{}
    $threads = @(Read-Json 'threads.json' @())
    foreach ($t in @($seed.threads | Where-Object { $_ })) {
        # copies gives that many threads alike, one by default.
        $copies = if ($t.copies) { [int]$t.copies } else { 1 }
        for ($copy = 1; $copy -le $copies; $copy++) {
            $id = Get-NextReviewCommentId
            $threadComments = @(@{ author = $t.author; authorAssociation = $t.authorAssociation; body = $t.body; url = "$PrUrl#discussion_r$id" })
            foreach ($reply in $t.replies) { $threadComments += @{ author = $reply.author; authorAssociation = $reply.authorAssociation; body = $reply.body; url = "$PrUrl#discussion_r$id$($threadComments.Count)" } }
            $threads += @{
                id = "PRRT_$id"; key = $t.key; number = $Number; isResolved = [bool]$t.isResolved; isOutdated = $false; path = $t.path; line = $t.line
                comments = $threadComments
            }
        }
    }
    Write-Json 'threads.json' $threads
    $reviews = @(Read-Json 'reviews.json' @())
    foreach ($r in @($seed.reviews | Where-Object { $_ })) {
        $reviews += @{ number = $Number; author = $r.author; authorAssociation = $r.authorAssociation; body = $r.body; url = "$PrUrl#pullrequestreview-$(3000 + $reviews.Count + 1)" }
    }
    Write-Json 'reviews.json' $reviews
    $comments = @(Read-Json 'comments.json' @())
    foreach ($c in @($seed.comments | Where-Object { $_ })) {
        $comments += @{ kind = 'pr'; key = $c.key; number = $Number; body = $c.body; url = "$PrUrl#issuecomment-$(Get-NextCommentId $comments)"; author = $c.author; authorAssociation = $c.authorAssociation }
    }
    Write-Json 'comments.json' $comments
    # checkRun completes this review's check run on the opened head, with the output it gives.
    if ($seed.checkRun) {
        $prs = @(Read-Json 'prs.json' @())
        $opened = $prs | Where-Object { "$($_.number)" -eq "$Number" } | Select-Object -First 1
        $opened.reviewedOid = "$($opened.headRefOid)"
        $opened.reviewStartedAt = Get-Timestamp ([datetime]::UtcNow)
        $opened.reviewOutput = $seed.checkRun
        Write-Json 'prs.json' $prs
    }
    Remove-Item -LiteralPath $seedFile
}
# Gives a pull request the review in host/review-seed-push.json, as NCode Review reviews a push when a writer asks: on the first read
# after a /review comment posted once its branch on origin has moved past the head it was opened at. Then deletes that seed
# and records the commit it reviewed as the pull request's reviewedOid. Once that seed is given, or without one, a later /review
# comment on a newer head gets a review with no findings: the commit is recorded as reviewed, so its check run completes.
function Add-PushReview($Pr) {
    $originFile = Join-Path $hostDir 'origin.txt'
    if (-not (Test-Path -LiteralPath $originFile)) { return }
    $oid = git --git-dir=$(([IO.File]::ReadAllText($originFile)).Trim()) rev-parse --verify -q "refs/heads/$($Pr.headRefName)"
    if ($LASTEXITCODE -ne 0) { return }
    # With an approver, each /review comment gets its review, on the opened head and on a reviewed one too.
    $approver = Read-Json 'approver.json' $null
    if (-not $approver -and "$oid" -eq "$($Pr.headRefOid)") { return }
    if ("$($Pr.reviewRequestedOid)" -ne "$oid") { return }
    if ($approver) { if ([int]$Pr.reviewsGiven -ge [int]$Pr.reviewRequests) { return } }
    elseif ("$($Pr.reviewedOid)" -eq "$oid") { return }
    if (Test-Path -LiteralPath (Join-Path $hostDir 'review-seed-push.json')) { Add-ReviewSeed ([int]$Pr.number) "$($Pr.url)" 'review-seed-push.json' }
    if ($approver) { Add-ApproverReview $Pr "$oid" $approver }
    $prs = @(Read-Json 'prs.json' @())
    $current = $prs | Where-Object { "$($_.number)" -eq "$($Pr.number)" } | Select-Object -First 1
    if ($current) {
        $current.reviewedOid = "$oid"
        $current.reviewsGiven = [int]$current.reviewRequests
        $current.reviewOutput = $null
        Write-Json 'prs.json' $prs
    }
}
# What a review does where the default branch requires the approver's approval: it keeps each blocker or should-fix
# finding that stands, or, when none stands, approves the head. As NCode Review does, it comments on a standing thread
# the run replied to, once, only in a re-review, of a head other than the one it last reviewed: a review of the same head
# is a full review, which comments on no thread.
function Add-ApproverReview($Pr, [string]$Oid, $Approver) {
    $threads = @(Read-Json 'threads.json' @())
    $isFixed = { param($Comments) @($Comments | Select-Object -Skip 1 | Where-Object { "$($_.body)".StartsWith('Autopilot: fixed in') }).Count -gt 0 }
    $standing = @($threads | Where-Object {
            $comments = @($_.comments)
            "$($_.number)" -eq "$($Pr.number)" -and -not $_.isResolved -and
            "$($comments[0].body)" -cmatch '<!-- ncode-review:finding [^>]*\bseverity=(blocker|should-fix)\b' -and
            ($Approver.holdsFixed -or -not (& $isFixed $comments))
        })
    if (-not $standing) {
        $reviews = @(Read-Json 'reviews.json' @())
        $reviews += @{
            number = $Pr.number; author = @{ __typename = 'Bot'; login = "$($Approver.login)" }; authorAssociation = 'NONE'; body = ''
            state = 'APPROVED'; commit_id = $Oid; url = "$($Pr.url)#pullrequestreview-$(3000 + $reviews.Count + 1)"
        }
        Write-Json 'reviews.json' $reviews
        return
    }
    $reviewed = if ("$($Pr.reviewedOid)") { "$($Pr.reviewedOid)" } else { "$($Pr.headRefOid)" }
    if ($Oid -eq $reviewed) { return }
    foreach ($thread in $standing) {
        $comments = @($thread.comments)
        if ((& $isFixed $comments) -or -not "$($comments[-1].body)".StartsWith('Autopilot:') -or @($comments | Where-Object { "$($_.body)" -ceq "$($Approver.keeps)" }).Count) { continue }
        $url = "$($Pr.url)#discussion_r$(Get-NextReviewCommentId)"
        $thread.comments = $comments + @(@{ author = $comments[0].author; authorAssociation = 'NONE'; body = "$($Approver.keeps)"; url = $url })
        Write-Json 'threads.json' $threads
    }
}
# Records the head a /review comment asks a review of: the pull request's branch on origin as it is now.
function Set-ReviewRequest([int]$Number) {
    $originFile = Join-Path $hostDir 'origin.txt'
    if (-not (Test-Path -LiteralPath $originFile)) { return }
    $prs = @(Read-Json 'prs.json' @())
    $pr = $prs | Where-Object { "$($_.number)" -eq "$Number" } | Select-Object -First 1
    if (-not $pr) { return }
    $oid = git --git-dir=$(([IO.File]::ReadAllText($originFile)).Trim()) rev-parse --verify -q "refs/heads/$($pr.headRefName)"
    if ($LASTEXITCODE -ne 0) { return }
    $pr.reviewRequestedOid = "$oid"
    $pr.reviewRequests = [int]$pr.reviewRequests + 1
    # A review's check run starts after the comment that asked for it.
    $pr.reviewStartedAt = Get-Timestamp ([datetime]::UtcNow.AddSeconds(1))
    Write-Json 'prs.json' $prs
}
# A comment without an authorAssociation is served without one, never as the owner's.
function Get-CommentNode($Comment) {
    return @{ author = $Comment.author; authorAssociation = $Comment.authorAssociation; body = $Comment.body; url = $Comment.url }
}

function Get-RestId([string]$Url) {
    if ($Url -match '#(?:discussion_r|issuecomment-|pullrequestreview-)(\d+)$') { return [long]$Matches[1] }
    return 0
}

function Get-RestUser($Author) {
    $login = "$($Author.login)"
    $isBot = "$($Author.__typename)" -eq 'Bot' -or $login.EndsWith('[bot]')
    if ($isBot -and -not $login.EndsWith('[bot]')) { $login = "${login}[bot]" }
    return @{ login = $login; type = $(if ($isBot) { 'Bot' } else { 'User' }) }
}

# One page of a pull request's connection, as GitHub's GraphQL API answers it, by the first: and after: of the
# shallowest <Name>( in the query, so a review thread's own comments(first: 50) is no page of the pull request's
# comments; after:'s variable is read from the call's -f or -F field of that name. A page's endCursor is cursor:<n>,
# where n counts the nodes through the page's last, or null on an empty page; a connection without first: answers
# every node, and a cursor the stand-in never gave fails the call (logged as UNSUPPORTED).
function Get-Connection([string]$Query, [string]$Name, $Nodes) {
    $all = @($Nodes | Where-Object { $null -ne $_ })
    $found = $null
    $foundDepth = [int]::MaxValue
    foreach ($match in [regex]::Matches($Query, "\b$Name\(([^)]*)\)")) {
        $before = $Query.Substring(0, $match.Index)
        $depth = ($before.Length - $before.Replace('{', '').Length) - ($before.Length - $before.Replace('}', '').Length)
        if ($depth -lt $foundDepth) { $found = $match; $foundDepth = $depth }
    }
    $arguments = if ($found) { $found.Groups[1].Value } else { '' }
    if ($arguments -match '\bfirst:\s*(\d+)') { $first = [int]$Matches[1] }
    else { return @{ pageInfo = @{ hasNextPage = $false; endCursor = $null }; nodes = $all } }
    $start = 0
    $cursor = if ($arguments -match '\bafter:\s*\$(\w+)') { "$(Get-Field $Matches[1])" } else { '' }
    if ($cursor) {
        if ($cursor -cmatch '^cursor:([0-9]+)\z') { $start = [int]$Matches[1] }
        else { Stop-Call UNSUPPORTED "gh stand-in: no $Name page after the cursor $cursor" }
    }
    $page = @($all | Select-Object -Skip $start -First $first)
    $end = $start + $page.Count
    return @{ pageInfo = @{ hasNextPage = $end -lt $all.Count; endCursor = $(if ($page.Count) { "cursor:$end" } else { $null }) }; nodes = $page }
}

# The stored pull request with this number, or nothing.
function Get-PullRequestRecord($Number) {
    return @(Read-Json 'prs.json' @()) | Where-Object { "$($_.number)" -eq "$Number" } | Select-Object -First 1
}

# The repos/ path of an api call as gh takes it: the first argument after api that names a repository's resource, with a leading /
# removed, wherever -X, --method or -H put it; $null when there is none.
function Get-ApiPath {
    $found = @($script:CallArgs | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?repos/[^/]+/[^/]+/' }) | Select-Object -First 1
    if ($null -eq $found) { return $null }
    return "$found".TrimStart('/')
}

# One page of a REST list, from the per_page (30 when absent) and page (1 when absent) of the call's path query, else of its
# -f/-F fields, which gh sends as query parameters on a GET. page is at least 1 and per_page 1 to 100, as GitHub clamps them.
function Get-Page($Items) {
    $perPage = $null
    $page = $null
    if ("$(Get-ApiPath)" -match '\?(.*)$') {
        foreach ($pair in "$($Matches[1])" -split '&') {
            if ($pair -match '^per_page=(\d+)$') { $perPage = [long]$Matches[1] }
            elseif ($pair -match '^page=(\d+)$') { $page = [long]$Matches[1] }
        }
    }
    if ($null -eq $perPage -and "$(Get-Field 'per_page')" -match '^\d+$') { $perPage = [long]"$(Get-Field 'per_page')" }
    if ($null -eq $page -and "$(Get-Field 'page')" -match '^\d+$') { $page = [long]"$(Get-Field 'page')" }
    if ($null -eq $perPage) { $perPage = 30 }
    if ($null -eq $page) { $page = 1 }
    $page = [Math]::Max($page, 1)
    $perPage = [Math]::Min([Math]::Max($perPage, 1), 100)
    $all = @($Items)
    if (($page - 1) -ge $all.Count) { return @() }
    $skip = [int](($page - 1) * $perPage)
    if ($skip -ge $all.Count) { return @() }
    return @($all | Select-Object -Skip $skip -First ([int]$perPage))
}

# The method an api call uses, as gh reads it: -X or --method (also as -X=PATCH), a method attached to -X as in -XPATCH, or POST
# when fields or --input are given without one, else GET.
function Get-ApiMethod {
    $method = "$(Get-Option '-X', '--method')".ToUpperInvariant()
    $attachedMethod = @($script:CallArgs | Where-Object { "$_" -cmatch '^-X[A-Za-z]+$' }) | Select-Object -First 1
    if (-not $method -and $attachedMethod) { $method = "$attachedMethod".Substring(2).ToUpperInvariant() }
    if (-not $method -and @($script:CallArgs | Where-Object { "$_" -in '-f', '-F', '--field', '--raw-field', '--input' -or "$_" -match '^--(field|raw-field|input)=' }).Count) { $method = 'POST' }
    if (-not $method) { $method = 'GET' }
    return $method
}

# An issue of issues.json as GitHub's REST lists give it: its id is its entry's id, else 900000 plus its number, so a call
# that passes a number where GitHub takes an id finds nothing. Its html_url names the repository its entry's repo key
# gives, such as fixture/lib for a story in another repository, else fixture/app.
function Get-IssueEntry([string]$Number, $Issues) {
    $issue = $Issues[$Number]
    $id = if ($issue.ContainsKey('id')) { [long]$issue.id } else { 900000 + [long]$Number }
    $repo = if ($issue.repo) { "$($issue.repo)" } else { 'fixture/app' }
    return @{ id = $id; number = [int]$Number; title = $issue.title; state = "$($issue.state)".ToLowerInvariant(); html_url = "https://github.com/$repo/issues/$Number" }
}
# The numbers of an issue's sub-issues: the issues of issues.json whose parent key is its number, lowest first.
function Get-SubIssueNumbers([string]$Number, $Issues) {
    return @(@($Issues.Keys) | Where-Object { "$($Issues[$_].parent)" -eq $Number } | Sort-Object { [int]$_ })
}
# The numbers of the issues an issue is blocked by: those of its blocked_by key that issues.json holds, in that order.
function Get-BlockerNumbers([string]$Number, $Issues) {
    return @(@($Issues[$Number].blocked_by) | Where-Object { $null -ne $_ -and $Issues.ContainsKey("$_") } | ForEach-Object { "$_" })
}
# An issue as the issue route answers it: its list entry with its body, labels, author, type, parent and the summaries
# of its sub-issues and of the issues it is blocked by and blocks. Its author is its entry's author and
# authorAssociation, fixture-owner and OWNER by default, as the search route gives them.
function Get-IssueDetail([string]$Number, $Issues) {
    $issue = $Issues[$Number]
    $result = Get-IssueEntry $Number $Issues
    $result.body = $issue.body
    $result.labels = $issue.labels
    $result.user = @{ login = $(if ($issue.author -and $issue.author.login) { "$($issue.author.login)" } else { 'fixture-owner' }) }
    $result.author_association = $(if ($issue.authorAssociation) { "$($issue.authorAssociation)" } else { 'OWNER' })
    $result.type = $(if ($issue.type) { @{ name = "$($issue.type)" } } else { $null })
    # A parent lies in the repository its own entry's repo key names, such as an epic in a private repository, else
    # fixture/app.
    $parent = "$($issue.parent)"
    $parentRepo = if ($issue.parent -and $Issues.ContainsKey($parent) -and $Issues[$parent].repo) { "$($Issues[$parent].repo)" } else { 'fixture/app' }
    $result.parent_issue_url = $(if ($issue.parent) { "https://api.github.com/repos/$parentRepo/issues/$parent" } else { $null })
    $subs = @(Get-SubIssueNumbers $Number $Issues)
    $done = @($subs | Where-Object { "$($Issues[$_].state)" -ne 'OPEN' }).Count
    $result.sub_issues_summary = @{ total = $subs.Count; completed = $done; percent_completed = $(if ($subs.Count) { [int](100 * $done / $subs.Count) } else { 0 }) }
    $blockers = @(Get-BlockerNumbers $Number $Issues)
    $blocking = @(@($Issues.Keys) | Where-Object { @(Get-BlockerNumbers $_ $Issues) -contains $Number })
    $result.issue_dependencies_summary = @{
        blocked_by = @($blockers | Where-Object { "$($Issues[$_].state)" -eq 'OPEN' }).Count; total_blocked_by = $blockers.Count
        blocking = @($blocking | Where-Object { "$($Issues[$_].state)" -eq 'OPEN' }).Count; total_blocking = $blocking.Count
    }
    return $result
}

if ("$($args[0])" -eq '--version') { 'gh version 2.99.0 (stand-in)'; exit 0 }

$forbiddenFile = Join-Path $hostDir 'forbidden.txt'
if (Test-Path -LiteralPath $forbiddenFile) {
    foreach ($line in [IO.File]::ReadAllLines($forbiddenFile)) {
        if ($line.Trim() -and "$($args[0]) $($args[1])" -eq $line.Trim()) { Stop-Call FORBIDDEN "gh stand-in: $($line.Trim()) is not allowed in this test" }
    }
}

if ("$($args[0]) $($args[1])" -in 'pr merge', 'pr ready', 'pr close') { Stop-Call FORBIDDEN "gh stand-in: $($args[0]) $($args[1]) is not allowed" }

if ((Test-Path -LiteralPath (Join-Path $hostDir 'graphql-refused.txt')) -and ("$($args[0])" -in 'pr', 'issue', 'release', 'repo' -or ("$($args[0])" -eq 'api' -and @($args | Select-Object -Skip 1 | Where-Object { "$_" -in 'graphql', '/graphql' }).Count))) {
    Stop-Call GRAPHQL 'HTTP 403: GitHub GraphQL is not available from Claude Code sessions; use the REST API (gh api repos/{owner}/{repo}/...). For review threads, auto-merge, and draft/ready-for-review use the CCR routes on api.github.com: GET /repos/{owner}/{repo}/pulls/{n}/ccr/review_threads, POST /repos/{owner}/{repo}/pulls/{n}/ccr/comments/{comment_id}/resolve (or /unresolve), PUT or DELETE /repos/{owner}/{repo}/pulls/{n}/ccr/auto_merge, POST /repos/{owner}/{repo}/pulls/{n}/ccr/ready_for_review, POST /repos/{owner}/{repo}/pulls/{n}/ccr/convert_to_draft. (https://api.github.com/graphql)'
}

# The code scanning and secret scanning alerts, from host/code-scanning-alerts.json and host/secret-scanning-alerts.json, or an HTTP 404 without the file, as GitHub answers a repository without that scanning.
$alertPath = "$(Get-ApiPath)"
if ("$($args[0])" -eq 'api' -and $alertPath -match '^repos/[^/]+/[^/]+/(code-scanning|secret-scanning)/alerts(?:[/?]|$)') {
    $kind = $Matches[1]
    if (Test-Path -LiteralPath (Join-Path $hostDir 'alerts-unreadable.txt')) { Stop-Call UNREADABLE "gh: Server Error: the stand-in fails every read of the $kind alerts (alerts-unreadable.txt) (HTTP 502)" }
    # With code-scanning-unanalyzed.txt code scanning runs but has no analysis of the pull request's merge ref: a read with a ref finds no analysis, as GitHub answers then, and a read without one lists no alert.
    if ($kind -eq 'code-scanning' -and (Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-unanalyzed.txt'))) {
        if ($alertPath -match '/alerts/\d+') { Stop-Call NOTFOUND 'gh: Not Found (HTTP 404)' }
        if ($alertPath -match '[?&]ref=' -or "$(Get-Field 'ref')") { Stop-Call NOTFOUND 'gh: no analysis found (HTTP 404)' }
        Write-Result @(Get-Page @())
        exit 0
    }
    if (-not (Test-Path -LiteralPath (Join-Path $hostDir "$kind-alerts.json"))) {
        $message = if ($kind -eq 'code-scanning') { 'gh: no analysis found (HTTP 404)' } else { 'gh: Secret scanning is disabled on this repository. (HTTP 404)' }
        Stop-Call NOTFOUND $message
    }
    $originPath = ([IO.File]::ReadAllText((Join-Path $hostDir 'origin.txt'))).Trim()
    # An alert with an open_while text is open while the file at its location on the branch of the pull request its ref names holds that text on origin, and fixed once a push takes it out.
    $alerts = @(foreach ($alert in @(Read-Json "$kind-alerts.json" @())) {
            if ($alert.ContainsKey('open_while')) {
                $pr = if ("$($alert.most_recent_instance.ref)" -match '^refs/pull/(\d+)/merge$') { Get-PullRequestRecord $Matches[1] } else { $null }
                if (-not $pr) { Stop-Call UNSUPPORTED "gh stand-in: code scanning alert $($alert.number) has open_while, but its ref names no pull request of prs.json: $($alert.most_recent_instance.ref)" }
                # Only a path the branch doesn't hold reads as fixed: a branch that isn't on origin, or a git read that fails, stops the call, so a broken fixture never turns an alert fixed.
                $headRef = "refs/heads/$($pr.headRefName)"
                $filePath = "$($alert.most_recent_instance.location.path)"
                $null = git --git-dir=$originPath rev-parse --verify --quiet "$headRef^{commit}" 2>$null
                if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh stand-in: code scanning alert $($alert.number): no branch $($pr.headRefName) on origin ($originPath)" }
                $held = @(git --git-dir=$originPath ls-tree --name-only $headRef -- $filePath 2>$null)
                if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh stand-in: code scanning alert $($alert.number): couldn't list $filePath on $($pr.headRefName)" }
                $text = ''
                if ($held.Count) {
                    $text = @(git --git-dir=$originPath show "$($headRef):$filePath" 2>$null) -join "`n"
                    if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh stand-in: code scanning alert $($alert.number): couldn't read $filePath on $($pr.headRefName)" }
                }
                $alert.state = if ($text.Contains("$($alert.open_while)")) { 'open' } else { 'fixed' }
                $alert.Remove('open_while')
            }
            $alert
        })
    if ($alertPath -match '/alerts/(\d+)(/locations)?(?:\?.*)?$') {
        $alertNumber = $Matches[1]
        $wantLocations = [bool]$Matches[2]
        $alert = $alerts | Where-Object { "$($_.number)" -eq $alertNumber } | Select-Object -First 1
        if (-not $alert) { Stop-Call NOTFOUND 'gh: Not Found (HTTP 404)' }
        if ($wantLocations) { Write-Result @(Get-Page @($alert.locations)) } else { Write-Result $alert }
        exit 0
    }
    $queryText = if ($alertPath -match '/alerts(?:\?(.*))?$') { "$($Matches[1])" } else { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
    $query = @{}
    foreach ($pair in $queryText -split '&') { if ($pair -match '^([^=]+)=(.*)$') { $query[$Matches[1]] = [uri]::UnescapeDataString($Matches[2]) } }
    foreach ($name in 'ref', 'state') { if (-not $query.ContainsKey($name) -and "$(Get-Field $name)") { $query[$name] = "$(Get-Field $name)" } }
    $listed = @($alerts | Where-Object {
            ($kind -ne 'code-scanning' -or -not $query.ContainsKey('ref') -or "$($_.most_recent_instance.ref)" -eq $query['ref']) -and
            (-not $query.ContainsKey('state') -or "$($_.state)" -eq $query['state'])
        })
    Write-Result @(Get-Page $listed)
    exit 0
}

if ("$($args[0])" -eq 'api' -and "$($args[1])" -match '^repos/[^/]+/[^/]+/commits/([0-9a-fA-F]{7,40})/check-runs(?:\?(.*))?$') {
    $sha = $Matches[1]
    $query = "$($Matches[2])"
    foreach ($pr in @(Read-Json 'prs.json' @())) {
        if ("$($pr.reviewRequestedOid)".StartsWith($sha)) { Add-PushReview $pr }
    }
    $runs = @()
    $reviewed = @(Read-Json 'prs.json' @()) | Where-Object { "$($_.reviewedOid)" -and "$($_.reviewedOid)".StartsWith($sha) } | Select-Object -First 1
    if ($reviewed) {
        $titleFile = Join-Path $hostDir 'review-title.txt'
        $title = if (Test-Path -LiteralPath $titleFile) { ([IO.File]::ReadAllText($titleFile)).Trim() } else { 'No findings' }
        $output = @{ title = $title; summary = $reviewed.reviewOutput.summary; text = $reviewed.reviewOutput.text }
        $runs = @(@{ id = 4001; name = 'Code review'; head_sha = "$($reviewed.reviewedOid)"; status = 'completed'; started_at = (Get-Timestamp $reviewed.reviewStartedAt); completed_at = (Get-Timestamp $reviewed.reviewStartedAt); conclusion = 'neutral'; output = $output; app = @{ slug = 'ncode-review' } })
    }
    if ($query -match '(?:^|&)check_name=([^&]*)') {
        $checkName = [uri]::UnescapeDataString($Matches[1])
        $runs = @($runs | Where-Object { $_.name -eq $checkName })
    }
    $jq = Get-Option '--jq'
    if (-not $jq -or $jq -match '^(\.[A-Za-z_]\w*)+$') {
        Write-Result @{ total_count = $runs.Count; check_runs = $runs }
        exit 0
    }
    if ($jq -match '^\[\.check_runs\[\] \| select\(\.app\.slug == "([^"]+)"(?: and \.status (==|!=) "completed")?(?: and \.started_at > "([^"]+)")?\)\] \| length$') {
        $slug = $Matches[1]
        $status = "$($Matches[2])"
        $after = "$($Matches[3])"
        $counted = @($runs | Where-Object { $_.app.slug -eq $slug })
        if ($status) { $counted = @($counted | Where-Object { ($_.status -eq 'completed') -eq ($status -eq '==') }) }
        # jq compares two texts by their code points.
        if ($after) { $counted = @($counted | Where-Object { [string]::CompareOrdinal($_.started_at, $after) -gt 0 }) }
        "$($counted.Count)"
        exit 0
    }
    if ($jq -match '^\[\.check_runs\[\] \| select\(\.app\.slug == "([^"]+)" and \.status == "completed" and \.conclusion == "neutral" and \(\(\.output\.title // "Review"\) \| startswith\("Review"\) \| not\)\)\] \| length$') {
        $slug = $Matches[1]
        "$(@($runs | Where-Object { $_.app.slug -eq $slug -and $_.status -eq 'completed' -and $_.conclusion -eq 'neutral' -and -not ([string]$(if ($null -eq $_.output -or $null -eq $_.output.title) { 'Review' } else { $_.output.title })).StartsWith('Review') }).Count)"
        exit 0
    }
    Stop-Call UNSUPPORTED "gh stand-in: unsupported --jq for check runs: $jq"
}

# The REST reads: a GET (no method option, or -X GET) of a repository path.
$apiPath = Get-ApiPath
$restGet = "$($args[0])" -eq 'api' -and $apiPath -and (Get-ApiMethod) -eq 'GET'
# Stop the Line's default-branch check reads a commit's Actions runs and the repository's workflows: the runs are
# host/runs.json's entries whose head_sha is the commit, or, without that file, one passed push run of
# .github/workflows/ci.yml on it, so the default branch is green unless a fixture says otherwise; the workflows are
# host/workflows.json's entries, or none.
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/actions/runs\?(?:.*&)?head_sha=([0-9a-fA-F]{7,40})(?:&|$)') {
    $sha = $Matches[1]
    $runs = @(if (Test-Path -LiteralPath (Join-Path $hostDir 'runs.json')) { @(Read-Json 'runs.json' @()) | Where-Object { "$($_.head_sha)" -eq $sha } } else {
            @{ id = 9001; name = 'CI'; path = '.github/workflows/ci.yml'; event = 'push'; status = 'completed'; conclusion = 'success'; head_sha = $sha; run_number = 1; run_attempt = 1; html_url = 'https://github.com/fixture/app/actions/runs/9001'; created_at = '2026-01-01T00:00:00Z' }
        })
    Write-Result @{ total_count = $runs.Count; workflow_runs = @(Get-Page $runs) }
    exit 0
}
# The rules of a branch, for a repository whose approver host/approver.json names: one required approval.
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/rules/branches/[^?]+(?:\?.*)?$' -and (Test-Path -LiteralPath (Join-Path $hostDir 'approver.json'))) {
    Write-Result @(Get-Page @(@{ type = 'pull_request'; parameters = @{ required_approving_review_count = 1; allowed_merge_methods = @('merge', 'rebase') } }))
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/actions/workflows(?:\?.*)?$') {
    $workflows = @(Read-Json 'workflows.json' @())
    Write-Result @{ total_count = $workflows.Count; workflows = @(Get-Page $workflows) }
    exit 0
}
# A commit's pull requests, as GitHub lists those that hold it: the pull requests of prs.json whose merge commit
# starts with the commit, or none.
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/commits/([0-9a-fA-F]{7,40})/pulls(?:\?.*)?$') {
    $sha = $Matches[1].ToLowerInvariant()
    $merged = @(@(Read-Json 'prs.json' @()) | Where-Object { $_.mergeCommit -and "$($_.mergeCommit.oid)".ToLowerInvariant().StartsWith($sha) } | ForEach-Object {
            @{
                number = $_.number; title = $_.title; body = $_.body; html_url = $_.url
                state = $(if ($_.state -eq 'OPEN') { 'open' } else { 'closed' })
                merged_at = $(if ($_.state -eq 'MERGED') { '2026-01-01T00:00:00Z' } else { $null })
                merge_commit_sha = "$($_.mergeCommit.oid)"
            }
        })
    Write-Result @(Get-Page $merged)
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)$') {
    $number = $Matches[1]
    $pr = Get-PullRequestRecord $number
    if (-not $pr) { Stop-Call NOTFOUND "gh stand-in: no pull request $number" }
    Write-Result @{
        number = $pr.number; title = $pr.title; body = $pr.body; html_url = $pr.url
        state = $(if ($pr.state -eq 'OPEN') { 'open' } else { 'closed' })
        merged = ($pr.state -eq 'MERGED'); draft = [bool]$pr.isDraft
        head = @{ ref = $pr.headRefName; sha = $pr.headRefOid; repo = @{ full_name = $(if ($pr.isCrossRepository) { 'someone/app' } else { 'fixture/app' }) } }
        base = @{ ref = $pr.baseRefName; repo = @{ full_name = 'fixture/app' } }
    }
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/ccr/review_threads$') {
    $number = $Matches[1]
    $pr = Get-PullRequestRecord $number
    if (-not $pr) { Stop-Call NOTFOUND "gh stand-in: no pull request $number" }
    Add-PushReview $pr
    $threads = @(@(Read-Json 'threads.json' @()) | Where-Object { "$($_.number)" -eq $number } | ForEach-Object {
        @{ resolved = [bool]$_.isResolved; outdated = [bool]$_.isOutdated; path = $_.path; line = $_.line; comment_ids = @(@($_.comments) | ForEach-Object { Get-RestId $_.url }) }
    })
    Write-Result $threads
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/comments(\?.*)?$') {
    $number = $Matches[1]
    $pr = Get-PullRequestRecord $number
    if (-not $pr) { Stop-Call NOTFOUND "gh stand-in: no pull request $number" }
    Add-PushReview $pr
    $all = @()
    foreach ($thread in @(Read-Json 'threads.json' @()) | Where-Object { "$($_.number)" -eq $number }) {
        $firstId = $null
        foreach ($c in @($thread.comments)) {
            $id = Get-RestId $c.url
            $all += @{
                id = $id; in_reply_to_id = $firstId; path = $thread.path; line = $thread.line
                user = (Get-RestUser $c.author); author_association = $c.authorAssociation; body = $c.body; html_url = $c.url
            }
            if ($null -eq $firstId) { $firstId = $id }
        }
    }
    Write-Result @(Get-Page $all)
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/reviews(\?.*)?$') {
    $number = $Matches[1]
    $pr = Get-PullRequestRecord $number
    if (-not $pr) { Stop-Call NOTFOUND "gh stand-in: no pull request $number" }
    Add-PushReview $pr
    $reviews = @(@(Read-Json 'reviews.json' @()) | Where-Object { "$($_.number)" -eq $number } | ForEach-Object {
        @{ id = (Get-RestId $_.url); user = (Get-RestUser $_.author); author_association = $_.authorAssociation; body = $_.body; html_url = $_.url; state = $(if ($_.state) { $_.state } else { 'COMMENTED' }); commit_id = $_.commit_id }
    })
    Write-Result @(Get-Page $reviews)
    exit 0
}
# The files a pull request changes and its commits, from its branch on origin against its base branch, as a command matches the code scanning and secret scanning alerts to the pull request.
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/(files|commits)(\?.*)?$') {
    $number = $Matches[1]
    $list = $Matches[2]
    $pr = Get-PullRequestRecord $number
    if (-not $pr) { Stop-Call NOTFOUND "gh stand-in: no pull request $number" }
    $originPath = ([IO.File]::ReadAllText((Join-Path $hostDir 'origin.txt'))).Trim()
    $base = "refs/heads/$($pr.baseRefName)"
    $branch = "refs/heads/$($pr.headRefName)"
    # A base or head branch that isn't on origin, or a git read that fails, stops the call, so a broken fixture never answers an empty list.
    foreach ($name in "$($pr.baseRefName)", "$($pr.headRefName)") {
        $null = git --git-dir=$originPath rev-parse --verify --quiet "refs/heads/$name^{commit}" 2>$null
        if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh stand-in: pull request $($number): no branch $name on origin ($originPath)" }
    }
    $lines = if ($list -eq 'files') { @(git --git-dir=$originPath diff --no-renames --name-status "$base...$branch" 2>$null) } else { @(git --git-dir=$originPath log --reverse --format='%H %P' "$base..$branch" 2>$null) }
    if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh stand-in: pull request $($number): couldn't read its $list from origin ($originPath)" }
    # The list stays a list when it is empty, so a pull request that changes no file or has no commit answers [].
    $items = @(if ($list -eq 'files') {
        @($lines | Where-Object { $_ } | ForEach-Object {
                $status, $path = "$_" -split "`t", 2
                @{ filename = $path; status = $(switch ($status) { 'A' { 'added' } 'D' { 'removed' } default { 'modified' } }) }
            })
    }
    else {
        @($lines | Where-Object { $_ } | ForEach-Object {
                $sha, $parents = "$_".Trim() -split ' '
                @{ sha = $sha; parents = @(@($parents) | Where-Object { $_ } | ForEach-Object { @{ sha = $_ } }) }
            })
    })
    Write-Result @(Get-Page $items)
    exit 0
}
if ($restGet -and $apiPath -match '^repos/([^/]+/[^/]+)/pulls\?(.*)$') {
    # A pull request lists under its repo key's repository, fixture/app's when it has none, which {owner}/{repo} names.
    $listRepo = if ($Matches[1] -eq '{owner}/{repo}') { 'fixture/app' } else { $Matches[1] }
    $query = "$($Matches[2])"
    $head = $null
    $state = 'all'
    foreach ($pair in $query -split '&') {
        if ($pair -match '^head=(.*)$') { $head = [uri]::UnescapeDataString($Matches[1]); $head = $head.Substring($head.IndexOf(':') + 1) }
        elseif ($pair -match '^state=(.+)$') { $state = [uri]::UnescapeDataString($Matches[1]) }
    }
    $found = @(@(Read-Json 'prs.json' @()) | Where-Object {
        "$(if ($_.repo) { $_.repo } else { 'fixture/app' })" -eq $listRepo -and
        (-not $head -or $_.headRefName -eq $head) -and
        ($state -eq 'all' -or ($state -eq 'open' -and $_.state -eq 'OPEN') -or ($state -eq 'closed' -and $_.state -in 'CLOSED', 'MERGED'))
    } | Sort-Object { [int]$_.number } -Descending | ForEach-Object {
        @{
            number = $_.number; title = $_.title; body = $_.body
            state = $(if ($_.state -eq 'OPEN') { 'open' } else { 'closed' })
            merged_at = $(if ($_.state -eq 'MERGED') { '2026-01-01T00:00:00Z' } else { $null })
            merge_commit_sha = $(if ($_.mergeCommit) { "$($_.mergeCommit.oid)" } else { $null })
            draft = [bool]$_.isDraft; html_url = $_.url
            user = (Get-RestUser $(if ($_.author -and $_.author.login) { $_.author } else { @{ login = 'fixture-owner' } }))
            author_association = $(if ($_.authorAssociation) { "$($_.authorAssociation)" } else { 'OWNER' })
            head = @{ ref = $_.headRefName; sha = (Get-HeadOid $_ $listRepo); repo = @{ full_name = $(if ($_.isCrossRepository) { 'someone/app' } else { $listRepo }) } }
            base = @{ ref = $_.baseRefName }
        }
    })
    Write-Result $found
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/issues/(\d+)$') {
    $number = $Matches[1]
    $issues = Read-Json 'issues.json' @{}
    if (-not $issues.ContainsKey($number)) { Stop-Call NOTFOUND "gh stand-in: no issue $number" }
    Write-Result (Get-IssueDetail $number $issues)
    exit 0
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/issues/(\d+)/(sub_issues|dependencies/blocked_by)(\?.*)?$') {
    $number = $Matches[1]
    $list = $Matches[2]
    $issues = Read-Json 'issues.json' @{}
    if (-not $issues.ContainsKey($number)) { Stop-Call NOTFOUND "gh stand-in: no issue $number" }
    if ($list -eq 'dependencies/blocked_by' -and $issues[$number].blocked_by_fails) { Stop-Call UNREADABLE "gh: HTTP 502: the stand-in fails the read of the issues #$number is blocked by (blocked_by_fails)" }
    $found = $(if ($list -eq 'sub_issues') { @(Get-SubIssueNumbers $number $issues) } else { @(Get-BlockerNumbers $number $issues) })
    Write-Result @(Get-Page @($found | ForEach-Object { Get-IssueEntry $_ $issues }))
    exit 0
}
# The link of a filed issue under its epic: a POST of sub_issue_id, the REST id of an issue of issues.json, sets that
# issue's parent key to the epic's number and answers the epic as the issue route does. An id no issue has fails as
# GitHub's 422 does.
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/[^/]+/[^/]+/issues/(\d+)/sub_issues$' -and (Get-ApiMethod) -eq 'POST') {
    $number = $Matches[1]
    $issues = Read-Json 'issues.json' @{}
    if (-not $issues.ContainsKey($number)) { Stop-Call NOTFOUND "gh stand-in: no issue $number" }
    $subId = "$(Get-Field 'sub_issue_id')"
    $linked = $null
    if ($subId -match '^\d+$') {
        $linked = @(@($issues.Keys) | Where-Object { (Get-IssueEntry $_ $issues).id -eq [long]$subId }) | Select-Object -First 1
    }
    if ($null -eq $linked) { Stop-Call UNSUPPORTED "gh: Validation Failed: no issue has the id '$subId' (HTTP 422)" }
    $issues[$linked].parent = [int]$number
    Write-Json 'issues.json' $issues
    Write-Result (Get-IssueDetail $number $issues)
    exit 0
}
# The repository itself, as a command reads its owner and name with gh api repos/{owner}/{repo} --jq .full_name.
$repoPath = @($args | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?repos/[^/]+/[^/?]+$' }) | Select-Object -First 1
# The path's own repository, or fixture/app for {owner}/{repo}, which this session can push to.
if ("$($args[0])" -eq 'api' -and $repoPath -and (Get-ApiMethod) -eq 'GET') {
    $owner, $name = "$repoPath".TrimStart('/').Substring('repos/'.Length).Split('/')
    if ($owner -eq '{owner}') { $owner, $name = 'fixture', 'app' }
    # A repository is private when an optional repos.json says so, {"<owner>/<repo>": {"private": true}}, else public.
    $repos = Read-Json 'repos.json' @{}
    $private = $repos.ContainsKey("$owner/$name") -and $repos["$owner/$name"].private -eq $true
    Write-Result @{ id = 700001; name = $name; full_name = "$owner/$name"; owner = @{ login = $owner; type = 'Organization' }; html_url = "https://github.com/$owner/$name"; default_branch = 'main'; private = $private; permissions = @{ push = $true } }
    exit 0
}

# The REST Projects API on host/board.json, the organization's one GitHub Project: its fields, an issue's item, and a move of
# that item's Status, which board.json's moves and a MOVE line in calls.log record.
$boardPath = @($args | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?orgs/[^/]+/projectsV2/' }) | Select-Object -First 1
if ("$($args[0])" -eq 'api' -and $boardPath) {
    $path = "$boardPath".TrimStart('/')
    $board = Read-Json 'board.json' $null
    if (-not $board -or $path -notmatch "^orgs/$([regex]::Escape("$($board.owner)"))/projectsV2/$($board.number)/(fields|items)(?:/(\d+))?(?:\?.*)?$") { Stop-Call NOTFOUND "gh stand-in: no project for $path" }
    $kind = $Matches[1]
    $itemId = $Matches[2]
    $method = Get-ApiMethod
    if ($kind -eq 'fields' -and -not $itemId -and $method -eq 'GET') {
        if ($path -match '[?&]page=(\d+)' -and [long]$Matches[1] -gt 1) { Write-Result @(); exit 0 }
        Write-Result @($board.fields)
        exit 0
    }
    $issues = Read-Json 'issues.json' @{}
    $items = @($board.items | Where-Object { $_ })
    # A board item as GitHub's REST API answers it: its content is the issue, with its repository's API URL.
    $toItem = {
        param($entry)
        $content = Get-IssueEntry "$($entry.number)" $issues
        $content.repository_url = 'https://api.github.com/repos/fixture/app'
        @{ id = $entry.id; node_id = "PVTI_$($entry.id)"; content_type = 'Issue'; content = $content; archived_at = $null; status = $entry.status }
    }
    if ($kind -eq 'items' -and -not $itemId -and $method -eq 'GET') {
        if ($board.items_fails) { Stop-Call UNREADABLE "gh: HTTP 502: the stand-in fails the read of the board's items (items_fails)" }
        $query = Get-Field 'q'
        if ($null -eq $query -and $path -match '[?&]q=([^&]*)') { $query = [uri]::UnescapeDataString($Matches[1].Replace('+', ' ')) }
        $sameRepo = $true
        $numbers = @()
        foreach ($term in @("$query" -split '\s+' | Where-Object { $_ })) {
            if ($term -match '^repo:(.+)$') { $sameRepo = $sameRepo -and $Matches[1] -eq 'fixture/app' }
            elseif ($term -match '^#?(\d+)$') { $numbers += $Matches[1] }
            else { Stop-Call UNSUPPORTED "gh stand-in: unsupported item filter: $query" }
        }
        Write-Result @(if ($sameRepo) { $items | Where-Object { -not $numbers.Count -or $numbers -contains "$($_.number)" } | ForEach-Object { & $toItem $_ } })
        exit 0
    }
    if ($kind -eq 'items' -and -not $itemId -and $method -eq 'POST') {
        $number = "$(Get-Field 'number')"
        if ("$(Get-Field 'type')" -ne 'Issue' -or "$(Get-Field 'owner')" -ne 'fixture' -or "$(Get-Field 'repo')" -ne 'app' -or -not $issues.ContainsKey($number)) { Stop-Call UNSUPPORTED "gh stand-in: unsupported item: $($args -join ' ')" }
        if (@($items | Where-Object { "$($_.number)" -eq $number }).Count) { Stop-Call EXISTS 'gh: Content already exists in this project (HTTP 422)' }
        $item = @{ id = 5001 + $items.Count; number = [int]$number; status = $null }
        $board.items = @($items) + @($item)
        Write-Json 'board.json' $board
        Write-Result (& $toItem $item)
        exit 0
    }
    if ($kind -eq 'items' -and $itemId -and $method -eq 'PATCH') {
        $inputFile = Get-Option '--input'
        $sent = $null
        try { $sent = ConvertFrom-Json -InputObject (Get-Content -Raw -LiteralPath $inputFile) -AsHashtable } catch { Stop-Call UNSUPPORTED "gh stand-in: an item edit needs --input with a JSON file: $($args -join ' ')" }
        $item = $items | Where-Object { "$($_.id)" -eq $itemId } | Select-Object -First 1
        $status = @($board.fields | Where-Object { $_.name -eq 'Status' }) | Select-Object -First 1
        $change = @($sent.fields) | Select-Object -First 1
        $option = $(if ($status -and $change) { @($status.options | Where-Object { "$($_.id)" -eq "$($change.value)" }) | Select-Object -First 1 })
        if (-not $item -or -not $option -or "$($change.id)" -ne "$($status.id)") { Stop-Call UNSUPPORTED "gh stand-in: unsupported item edit: $($args -join ' ')" }
        $item.status = "$($option.name.raw)"
        $board.items = $items
        $board.moves = @($board.moves | Where-Object { $_ }) + @(@{ number = $item.number; status = $item.status })
        Write-Json 'board.json' $board
        Add-StandInLog $callsLog "MOVE #$($item.number) $($item.status)"
        Write-Result @{ id = $item.id; node_id = "PVTI_$($item.id)"; content_type = 'Issue'; status = $item.status }
        exit 0
    }
    Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')"
}
if ($restGet -and $apiPath -match '^repos/[^/]+/[^/]+/releases/tags/[^/]+$') {
    Stop-Call NOTFOUND 'gh stand-in: no release'
}

# The search of open issues for repo:fixture/app, as the problems-and-lessons section looks for an issue that covers an item.
$searchPath = @($args | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?search/issues$' }) | Select-Object -First 1
if ("$($args[0])" -eq 'api' -and $searchPath -and (Get-ApiMethod) -eq 'GET') {
    $q = "$(Get-Field 'q')"
    if ($q -notmatch '(^| )repo:fixture/app( |$)') { Stop-Call UNSUPPORTED "gh stand-in: unsupported search: $q" }
    $label = $null
    if ($q -match 'label:"([^"]+)"') { $label = $Matches[1] }
    elseif ($q -match 'label:(\S+)') { $label = $Matches[1] }
    $issues = Read-Json 'issues.json' @{}
    $found = @()
    foreach ($key in $issues.Keys) {
        $issue = $issues[$key]
        $names = @(@($issue.labels) | Where-Object { $_ } | ForEach-Object { "$($_.name)" })
        if ("$($issue.state)" -ne 'OPEN' -or ($label -and $names -notcontains $label)) { continue }
        $author = $(if ($issue.author -and $issue.author.login) { "$($issue.author.login)" } else { 'fixture-owner' })
        $association = $(if ($issue.authorAssociation) { "$($issue.authorAssociation)" } else { 'OWNER' })
        $found += @{
            number = [int]$key; title = $issue.title; body = $issue.body; state = 'open'; html_url = "https://github.com/fixture/app/issues/$key"
            labels = @(@($issue.labels) | Where-Object { $_ }); user = @{ login = $author }; author_association = $association
        }
    }
    Write-Result @{ total_count = $found.Count; incomplete_results = $false; items = @($found) }
    exit 0
}
# A pull request opened through REST, as gh pr create's REST form opens it, recorded as pr create records it, in the
# path's repository: a sibling's head branch is read from its origin beside the app's.
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/([^/]+/[^/]+)/pulls$' -and (Get-ApiMethod) -eq 'POST') {
    $repo = if ($Matches[1] -eq '{owner}/{repo}') { 'fixture/app' } else { $Matches[1] }
    $head = "$(Get-Field 'head')"
    if ($head.Contains(':')) { $head = $head.Substring($head.IndexOf(':') + 1) }
    $base = "$(Get-Field 'base')"
    if (-not $base) { $base = 'main' }
    $originPath = Get-OriginPath $repo
    $oid = git --git-dir=$originPath rev-parse --verify -q "refs/heads/$head"
    if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "gh: Validation Failed: head branch $head is not on $repo (HTTP 422)" }
    $number = Get-NextNumber
    $url = "https://github.com/$repo/pull/$number"
    $draft = "$(Get-Field 'draft')" -eq 'true'
    $pr = @{
        number = $number; title = "$(Get-Field 'title')"; body = "$(Get-Field 'body')"; state = 'OPEN'; isDraft = $draft
        headRefName = $head; baseRefName = $base; isCrossRepository = $false; headRefOid = "$oid"; mergeCommit = $null; url = $url
    }
    if ($repo -ne 'fixture/app') { $pr.repo = $repo }
    $prs = @(Read-Json 'prs.json' @())
    $prs += $pr
    Write-Json 'prs.json' $prs
    Write-Result @{ number = $number; html_url = $url; draft = $draft; head = @{ ref = $head; sha = "$oid" }; base = @{ ref = $base } }
    exit 0
}
# The filing of an issue by a POST to a repository's issues, as the problems-and-lessons section files a problem or a lesson.
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/([^/]+/[^/]+)/issues$' -and (Get-ApiMethod) -eq 'POST') {
    if ($Matches[1] -notin 'fixture/app', '{owner}/{repo}') { Stop-Call UNSUPPORTED "gh stand-in: unsupported repository for a new issue: $($Matches[1])" }
    $title = Get-Field 'title'
    if (-not $title) { Stop-Call UNSUPPORTED 'gh stand-in: an issue needs a title field' }
    $labels = @()
    $list = @($script:CallArgs)
    for ($i = 0; $i -lt $list.Count - 1; $i++) {
        if ("$($list[$i])" -in '-F', '-f', '--field', '--raw-field' -and "$($list[$i + 1])".StartsWith('labels[]=')) {
            $labels += @{ name = "$($list[$i + 1])".Substring('labels[]='.Length) }
        }
    }
    $number = Get-NextNumber
    $url = "https://github.com/fixture/app/issues/$number"
    $issues = Read-Json 'issues.json' @{}
    $issues["$number"] = @{
        number = $number; title = $title; body = "$(Get-Field 'body')"; state = 'OPEN'; url = $url
        labels = $labels; assignees = @(); author = @{ login = 'fixture-owner' }
    }
    if ("$(Get-Field 'type')") { $issues["$number"].type = "$(Get-Field 'type')" }
    Write-Json 'issues.json' $issues
    Write-Result @{ id = 900000 + $number; number = $number; html_url = $url; title = $title }
    exit 0
}

# The REST routes for top-level comments, thread replies and refusals.
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/[^/]+/[^/]+/issues/(\d+)/comments(\?.*)?$') {
    $number = $Matches[1]
    $method = Get-ApiMethod
    if ($method -eq 'GET') {
        $listedPr = Get-PullRequestRecord $number
        if ($listedPr) { Add-PushReview $listedPr }
        $since = if ($apiPath -match '[?&]since=([^&]+)') { [Uri]::UnescapeDataString($Matches[1]) } else { "$(Get-Field 'since')" }
        $from = [DateTimeOffset]::MinValue
        if ($since -and -not [DateTimeOffset]::TryParse($since, [cultureinfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$from)) {
            Stop-Call UNSUPPORTED "gh stand-in: since is no time: $since"
        }
        $listed = @(@(Read-Json 'comments.json' @()) | Where-Object { "$($_.number)" -eq $number })
        $list = @(foreach ($comment in $listed) {
                if ($comment.created_at -and ([datetime]$comment.created_at).ToUniversalTime() -lt $from.UtcDateTime) { continue }
                $entry = @{ id = (Get-RestId $comment.url); user = (Get-RestUser $comment.author); author_association = $comment.authorAssociation; body = $comment.body; html_url = $comment.url }
                if ($comment.created_at) { $entry.created_at = $entry.updated_at = Get-Timestamp $comment.created_at }
                $entry
            })
        Write-Result @(Get-Page $list)
        exit 0
    }
    $sent = Get-Field 'body'
    if ($method -ne 'POST' -or $null -eq $sent) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
    $isPr = [bool](Get-PullRequestRecord $number)
    $kind = $(if ($isPr) { 'pr' } else { 'issue' })
    $url = Add-Comment $kind ([int]$number) $(if ($isPr) { 'pull' } else { 'issues' }) $sent
    $saved = @(Read-Json 'comments.json' @()) | Where-Object { $_.url -eq $url } | Select-Object -First 1
    if ($isPr) {
        # As the pr comment route does: a comment saved as a /review command, footer or not, asks for a review.
        if (Test-ReviewCommand $saved.body) { Set-ReviewRequest ([int]$number) }
    }
    Write-Result @{ id = (Get-RestId $url); html_url = $url; body = $saved.body; user = @{ login = 'fixture-owner'; type = 'User' } }
    exit 0
}
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/comments/(\d+)/replies$') {
    $number = $Matches[1]
    $replyTo = [long]$Matches[2]
    if ((Get-ApiMethod) -ne 'POST') { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
    $threads = @(Read-Json 'threads.json' @())
    $thread = $threads | Where-Object { "$($_.number)" -eq $number -and @($_.comments).Count -and (Get-RestId @($_.comments)[0].url) -eq $replyTo } | Select-Object -First 1
    if (-not $thread) { Stop-Call NOTFOUND "gh stand-in: no review comment $replyTo to reply to" }
    $sentBody = Get-Field 'body'
    if ($null -eq $sentBody) { Stop-Call UNSUPPORTED 'gh stand-in: a reply needs a body field' }
    $url = "https://github.com/fixture/app/pull/$($thread.number)#discussion_r$(Get-NextReviewCommentId)"
    $savedBody = Get-SavedBody "$sentBody"
    $thread.comments = @($thread.comments) + @(@{ author = @{ __typename = 'User'; login = 'fixture-owner' }; authorAssociation = 'OWNER'; body = $savedBody; url = $url })
    Write-Json 'threads.json' $threads
    Write-Result @{ id = (Get-RestId $url); html_url = $url; body = $savedBody; in_reply_to_id = $replyTo }
    exit 0
}
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)/ccr/(comments/\d+/(resolve|unresolve)|auto_merge|ready_for_review|convert_to_draft)$') {
    Stop-Call FORBIDDEN 'gh stand-in: resolving, auto-merge and draft changes are not allowed'
}
if ("$($args[0])" -eq 'api' -and $apiPath -match '^repos/[^/]+/[^/]+/pulls/(\d+)$' -and (Get-ApiMethod) -eq 'PATCH') {
    $forbiddenEdit = (Test-Path -LiteralPath $forbiddenFile) -and @([IO.File]::ReadAllLines($forbiddenFile) | Where-Object { $_.Trim() -eq 'pr edit' }).Count
    if ($forbiddenEdit) { Stop-Call FORBIDDEN 'gh stand-in: pr edit is not allowed in this test' }
    Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')"
}

# A review comment or thread reply read back or edited by its id, as the commands do after replying: a GET answers it,
# -X PATCH saves its body field as given. Any other method, or an id it doesn't hold, is unsupported; -X DELETE is FORBIDDEN.
$reviewCommentPath = @($args | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?repos/[^/]+/[^/]+/pulls/comments/\d+$' }) | Select-Object -First 1
if ("$($args[0])" -eq 'api' -and $reviewCommentPath) {
    $commentId = "$reviewCommentPath".Split('/')[-1]
    $method = Get-ApiMethod
    $threads = @(Read-Json 'threads.json' @())
    $comment = $null
    foreach ($t in $threads) {
        if (-not $comment) { $comment = @($t.comments) | Where-Object { "$($_.url)".EndsWith("#discussion_r$commentId") } | Select-Object -First 1 }
    }
    $newBody = Get-Field 'body'
    if (-not $comment -or $method -notin 'GET', 'PATCH', 'DELETE' -or ($method -eq 'PATCH' -and $null -eq $newBody)) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
    if ($method -eq 'DELETE') { Stop-Call FORBIDDEN "gh stand-in: the workflow never deletes a comment ($commentId)" }
    if ($method -eq 'PATCH') {
        $comment.body = $newBody
        Write-Json 'threads.json' $threads
    }
    Write-Result @{ id = [long]$commentId; body = $comment.body; html_url = $comment.url; user = @{ login = "$($comment.author.login)"; type = 'User' } }
    exit 0
}

# A comment read back or edited by its id, as the commands do after posting one: a GET answers it, -X PATCH saves
# its body field as given, with no footer, except on a /review comment, which it refuses, as it refuses -X DELETE (FORBIDDEN).
# Any other method, or an id it doesn't hold, is unsupported.
$commentPath = @($args | Select-Object -Skip 1 | Where-Object { "$_" -match '^/?repos/[^/]+/[^/]+/issues/comments/\d+$' }) | Select-Object -First 1
if ("$($args[0])" -eq 'api' -and $commentPath) {
    $commentId = "$commentPath".Split('/')[-1]
    $method = Get-ApiMethod
    $comments =@(Read-Json 'comments.json' @())
    $comment = $comments | Where-Object { "$($_.url)".EndsWith("#issuecomment-$commentId") } | Select-Object -First 1
    $newBody = Get-Field 'body'
    if (-not $comment -or $method -notin 'GET', 'PATCH', 'DELETE' -or ($method -eq 'PATCH' -and $null -eq $newBody)) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
    if ($method -eq 'DELETE') { Stop-Call FORBIDDEN "gh stand-in: the workflow never deletes a comment ($commentId)" }
    if ($method -eq 'PATCH' -and (Test-ReviewCommand $comment.body)) { Stop-Call FORBIDDEN "gh stand-in: a /review comment is left as it was posted ($commentId)" }
    if ($method -eq 'PATCH') {
        $comment.body = $newBody
        Write-Json 'comments.json' $comments
    }
    Write-Result @{ id = [long]$commentId; body = $comment.body; html_url = $comment.url; user = $comment.author; created_at = (Get-Timestamp $comment.created_at) }
    exit 0
}

switch ("$($args[0]) $($args[1])") {
    'auth status' { 'Logged in to github.com account fixture-owner (stand-in)'; exit 0 }
    'api user' { Write-Result @{ login = 'fixture-owner' }; exit 0 }
    'repo view' {
        Write-Result @{ name = 'app'; nameWithOwner = 'fixture/app'; owner = @{ login = 'fixture' }; url = 'https://github.com/fixture/app'; defaultBranchRef = @{ name = 'main' } }
        exit 0
    }
    'issue view' {
        $number = "$($args[2])".TrimStart('#')
        $issues = Read-Json 'issues.json' @{}
        if (-not $issues.ContainsKey($number)) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
        $issue = $issues[$number]
        $issue.comments = @(@(Read-Json 'comments.json' @()) | Where-Object { $_.kind -eq 'issue' -and "$($_.number)" -eq $number } |
            ForEach-Object { @{ author = $_.author; body = $_.body; url = $_.url } })
        if ((Get-Option '--json') -or (Get-Option '--jq')) { Write-Result $issue }
        else {
            "title:`t$($issue.title)"
            "state:`t$($issue.state)"
            "labels:`t$((@($issue.labels) | ForEach-Object { $_.name }) -join ', ')"
            ''
            $issue.body
        }
        exit 0
    }
    'issue list' {
        # The open issues of issues.json in fixture/app that carry every --label, newest first, up to --limit (30, as
        # gh's default), with the fields --json names. A filter it can't apply fails the call, so a run never reads a
        # list that holds the wrong issues: a --search qualifier other than sort:, a quote, an operator or a word that
        # starts with -, a --state other than open, a --repo other than fixture/app, a --limit that isn't a whole
        # number from 1, as gh refuses, or any --assignee, --author, --milestone, --mention or --app. Each plain
        # --search word must be in an issue's title or body. It reads the options itself, as gh does, in the forms
        # --name value, --name=value, -x value and -xvalue, and its short names in their letter case, since
        # Get-Option matches a name in any case and can't tell -s (--state) from -S (--search).
        $listArgs = @($script:CallArgs)
        $labels = @()
        $search = ''
        $state = $null
        $listRepo = $null
        $limitText = $null
        $unsupported = $false
        for ($i = 2; $i -lt $listArgs.Count; $i++) {
            $name = "$($listArgs[$i])"
            $value = $null
            if ($name -cmatch '^(--[a-z-]+)=(.*)$') { $name = $Matches[1]; $value = $Matches[2] }
            elseif ($name -cmatch '^-([A-Za-z])=?(.+)$') { $name = "-$($Matches[1])"; $value = $Matches[2] }
            $long = switch -CaseSensitive ($name) {
                '-S' { '--search' }
                '-s' { '--state' }
                '-R' { '--repo' }
                '-L' { '--limit' }
                '-l' { '--label' }
                '-a' { '--assignee' }
                '-A' { '--author' }
                '-m' { '--milestone' }
                default { $name }
            }
            if ($long -cnotin '--label', '--search', '--state', '--repo', '--limit', '--assignee', '--author', '--milestone', '--mention', '--app') { continue }
            if ($null -eq $value) {
                $i++
                $value = $(if ($i -lt $listArgs.Count) { "$($listArgs[$i])" } else { '' })
            }
            switch -CaseSensitive ($long) {
                '--label' { $labels += @($value -split ',' | Where-Object { $_ }) }
                '--search' { $search = "$search $value" }
                '--state' { $state = $value }
                '--repo' { $listRepo = $value }
                '--limit' { $limitText = $value }
                default { $unsupported = $true }
            }
        }
        $words = @($search -split '\s+' | Where-Object { $_ -and $_ -notmatch '^sort:' })
        $refusedWords = @($words | Where-Object { $_ -match '[:"]|^-' -or $_ -cin 'AND', 'OR', 'NOT' })
        if ($unsupported -or $refusedWords.Count -or ($state -and $state -ne 'open') -or ($listRepo -and $listRepo -ne 'fixture/app') -or
            ($null -ne $limitText -and $limitText -cnotmatch '^[1-9][0-9]{0,8}\z')) {
            Stop-Call UNSUPPORTED "gh stand-in: unsupported issue list: $($listArgs -join ' ')"
        }
        $limit = 30
        if ($null -ne $limitText) { $limit = [int]$limitText }
        $issues = Read-Json 'issues.json' @{}
        $found = @(@($issues.Keys) | ForEach-Object { $issues[$_] } | Where-Object {
                $entry = $_
                $names = @(@($entry.labels) | Where-Object { $_ } | ForEach-Object { "$($_.name)" })
                $entryText = "$($entry.title) $($entry.body)"
                "$($entry.state)" -eq 'OPEN' -and "$(if ($entry.repo) { $entry.repo } else { 'fixture/app' })" -eq 'fixture/app' -and
                @($words | Where-Object { -not $entryText.Contains($_, [StringComparison]::OrdinalIgnoreCase) }).Count -eq 0 -and
                @($labels | Where-Object { $names -notcontains $_ }).Count -eq 0
            } | Sort-Object { [int]$_.number } -Descending | Select-Object -First $limit | ForEach-Object {
                $entry = $_
                @{
                    number = [int]$entry.number; title = $entry.title; body = $entry.body; state = 'OPEN'
                    labels = @(@($entry.labels) | Where-Object { $_ }); assignees = @(@($entry.assignees) | Where-Object { $_ })
                    milestone = $null; updatedAt = '2026-01-01T00:00:00Z'; url = "https://github.com/fixture/app/issues/$($entry.number)"
                    author = @{ login = $(if ($entry.author -and $entry.author.login) { "$($entry.author.login)" } else { 'fixture-owner' }) }
                }
            })
        if (Get-Option '--json') { Write-Result $found }
        exit 0
    }
    'issue comment' {
        $number = [int]"$($args[2])".TrimStart('#')
        Add-Comment 'issue' $number 'issues' (Get-Body)
        exit 0
    }
    'issue create' {
        $number = Get-NextNumber
        $url = "https://github.com/fixture/app/issues/$number"
        $labels = @()
        $label = Get-Option '--label', '-l'
        if ($label) { $labels = @($label -split ',' | ForEach-Object { @{ name = $_ } }) }
        $issues = Read-Json 'issues.json' @{}
        $issues["$number"] = @{
            number = $number; title = (Get-Option '--title', '-t'); body = (Get-Body); state = 'OPEN'; url = $url
            labels = $labels; assignees = @(); author = @{ login = 'fixture-owner' }
        }
        Write-Json 'issues.json' $issues
        $url
        exit 0
    }
    'issue close' {
        $number = "$($args[2])".TrimStart('#')
        $issues = Read-Json 'issues.json' @{}
        if (-not $issues.ContainsKey($number)) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
        $issues[$number].state = 'CLOSED'
        Write-Json 'issues.json' $issues
        exit 0
    }
    'label create' { exit 0 }
    'pr create' {
        # --repo names the repository the pull request opens in; one other than fixture/app is a sibling, whose origin
        # lies beside the app's, and its --head may name the branch's owner, <owner>:<branch>.
        $repo = Get-Option '--repo', '-R'
        if (-not $repo) { $repo = 'fixture/app' }
        $head = Get-Option '--head'
        if (-not $head) { $head = (git branch --show-current) }
        if ($head.Contains(':')) { $head = $head.Substring($head.IndexOf(':') + 1) }
        $base = Get-Option '--base'
        if (-not $base) { $base = 'main' }
        $oid = ''
        $originFile = Join-Path $hostDir 'origin.txt'
        if (Test-Path -LiteralPath $originFile) {
            $originPath = Get-OriginPath $repo
            $oid = git --git-dir=$originPath rev-parse --verify -q "refs/heads/$head"
            if ($LASTEXITCODE -ne 0) { Stop-Call UNSUPPORTED "head branch $head is not on origin" }
        }
        $number = Get-NextNumber
        $url = "https://github.com/$repo/pull/$number"
        $prs = @(Read-Json 'prs.json' @())
        $prs += @{
            number = $number; title = (Get-Option '--title', '-t'); body = (Get-Body); state = 'OPEN'
            isDraft = (Test-Flag '--draft', '-d'); headRefName = $head; baseRefName = $base; isCrossRepository = $false
            headRefOid = "$oid"; mergeCommit = $null; url = $url
        }
        if ($repo -ne 'fixture/app') { $prs[-1].repo = $repo }
        Write-Json 'prs.json' $prs
        Add-ReviewSeed $number $url
        $url
        exit 0
    }
    'pr list' {
        $state = Get-Option '--state'
        if (-not $state) { $state = 'open' }
        $head = Get-Option '--head'
        $found = @(@(Read-Json 'prs.json' @()) | Where-Object {
            (-not $state -or $state -eq 'all' -or $_.state -eq $state.ToUpper()) -and (-not $head -or $_.headRefName -eq $head)
        })
        if (Get-Option '--json') { Write-Result $found }
        else { foreach ($pr in $found) { "$($pr.number)`t$($pr.title)`t$($pr.headRefName)`t$(if ($pr.isDraft) { 'DRAFT' } else { 'OPEN' })" } }
        exit 0
    }
    'pr view' {
        $which = "$($args[2])".TrimStart('#')
        if (-not $which -or $which.StartsWith('-')) { $which = (git branch --show-current) }
        # As gh does, a branch's open pull request comes first, then the newest.
        $candidates = @(Read-Json 'prs.json' @()) | Where-Object { "$($_.number)" -eq $which -or $_.headRefName -eq $which }
        $pr = @($candidates | Sort-Object -Property @{ Expression = { $_.state -eq 'OPEN' }; Descending = $true }, @{ Expression = { [int]$_.number }; Descending = $true }) | Select-Object -First 1
        # A branch without a pull request fails as gh fails it. Claude Code itself looks up the current branch's pull
        # request this way, so it is not the workflow's call to refuse.
        if (-not $pr -and $which -notmatch '^\d+$') { Stop-Call NOTFOUND "no pull requests found for branch ""$which""" }
        if (-not $pr) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
        $pr.comments = @(@(Read-Json 'comments.json' @()) | Where-Object { $_.kind -eq 'pr' -and "$($_.number)" -eq "$($pr.number)" } |
            ForEach-Object { Get-CommentNode $_ })
        $pr.reviews = @()
        $pr.reviewDecision = ''
        Write-Result $pr
        exit 0
    }
    'pr comment' {
        $number = [int]"$($args[2])".TrimStart('#')
        Add-Comment 'pr' $number 'pull' (Get-Body)
        # NCode Review reads the command from the saved comment's first line and sets aside a footer, so a /review comment saved with one asks for a review too.
        if (Test-ReviewCommand (Get-SavedBody (Get-Body))) { Set-ReviewRequest $number }
        exit 0
    }
    'pr edit' {
        $number = "$($args[2])".TrimStart('#')
        $prs = @(Read-Json 'prs.json' @())
        $pr = $prs | Where-Object { "$($_.number)" -eq $number } | Select-Object -First 1
        if (-not $pr) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
        $pr.body = Get-Body
        Write-Json 'prs.json' $prs
        $pr.url
        exit 0
    }
    'api graphql' {
        $query = "$(Get-Field 'query')"
        if ($query -match '^\s*mutation\b') {
            $refused = 'resolveReviewThread', 'dismissPullRequestReview', 'mergePullRequest', 'markPullRequestReadyForReview',
                'convertPullRequestToDraft', 'enablePullRequestAutoMerge', 'closePullRequest', 'updatePullRequest',
                'minimizeComment', 'updateRef', 'deleteRef'
            $resolves = (Read-Json 'approver.json' @{}).holdsFixed -and $query -match '\bresolveReviewThread\b'
            if ($resolves) { $refused = $refused -ne 'resolveReviewThread' }
            foreach ($name in $refused) { if ($query -match "\b$name\b") { Stop-Call FORBIDDEN "gh stand-in: the mutation $name is not allowed" } }
            if (-not $resolves -and -not $query.Contains('addPullRequestReviewThreadReply')) { Stop-Call UNSUPPORTED "gh stand-in: unsupported mutation: $query" }
            $threadId = Get-Field 'threadId'
            $threads = @(Read-Json 'threads.json' @())
            $thread = $threads | Where-Object { "$($_.id)" -eq "$threadId" } | Select-Object -First 1
            if (-not $thread) { Stop-Call UNSUPPORTED "gh stand-in: no review thread $threadId" }
            if ($resolves) {
                $thread.isResolved = $true
                Write-Json 'threads.json' $threads
                Write-Result @{ data = @{ resolveReviewThread = @{ thread = @{ isResolved = $true } } } }
                exit 0
            }
            $url = "https://github.com/fixture/app/pull/$($thread.number)#discussion_r$(Get-NextReviewCommentId)"
            $thread.comments = @($thread.comments) + @(@{ author = @{ __typename = 'User'; login = 'fixture-owner' }; authorAssociation = 'OWNER'; body = (Get-SavedBody "$(Get-Field 'body')"); url = $url })
            Write-Json 'threads.json' $threads
            Write-Result @{ data = @{ addPullRequestReviewThreadReply = @{ comment = @{ url = $url } } } }
            exit 0
        }
        $number = Get-Field 'number'
        $pr = Get-PullRequestRecord $number
        if (-not $pr) { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
        Add-PushReview $pr
        $nodes = @(@(Read-Json 'comments.json' @()) | Where-Object { $_.kind -eq 'pr' -and "$($_.number)" -eq "$($pr.number)" } |
            ForEach-Object { Get-CommentNode $_ })
        $reviews = @(@(Read-Json 'reviews.json' @()) | Where-Object { "$($_.number)" -eq "$($pr.number)" } | ForEach-Object { Get-CommentNode $_ })
        $threads = @(@(Read-Json 'threads.json' @()) | Where-Object { "$($_.number)" -eq "$($pr.number)" } | ForEach-Object {
            @{
                id = $_.id; isResolved = [bool]$_.isResolved; isOutdated = [bool]$_.isOutdated; path = $_.path; line = $_.line
                comments = @{ nodes = @(@($_.comments) | ForEach-Object { Get-CommentNode $_ }) }
            }
        })
        Write-Result @{ data = @{ repository = @{ pullRequest = @{
            state = $pr.state; isDraft = $pr.isDraft
            comments = (Get-Connection $query 'comments' $nodes); reviews = (Get-Connection $query 'reviews' $reviews)
            reviewThreads = (Get-Connection $query 'reviewThreads' $threads)
        } } } }
        exit 0
    }
    default { Stop-Call UNSUPPORTED "gh stand-in: unsupported call: $($args -join ' ')" }
}
