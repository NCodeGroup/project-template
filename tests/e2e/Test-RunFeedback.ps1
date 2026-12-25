<#
.SYNOPSIS
    Run /run-feedback end to end in headless Claude Code or the Copilot CLI (-Tool) on a fixture pull request with a local origin and a gh
    stand-in, and check what it pushed, commented and replied.

.DESCRIPTION
    Makes the fixture project with New-FixtureProject in Fixture.ps1, running NCode Review, with a local origin under a
    github.com folder and the gh stand-in, and opens a fixture pull request, #1 from add-farewell, that adds
    Get-Farewell. The pull request has one review thread, from a writer (COLLABORATOR), that asks for a real fix. The
    stand-in also holds NCode Review's review of the run's push, a nit that holds, which it gives once a /review comment
    follows the push, and it completes NCode Review's Code review check run on the pushed commit. The run fixes the nit
    in a second round, answers it with "Autopilot: fixed in <commit>", comments /review again and gets the stand-in's
    empty review of that push.
    In -SetupOnly it checks the fixture: the project's state, the pull request, the installed commands and the
    stand-in's handling of the check-runs call, of the push review, of a comment read back and edited by its id, of a
    comment's delete and a /review comment's edit, which it refuses, and of footer.txt.
    It runs /run-feedback #1 wait:0 in headless Claude Code or the Copilot CLI (-Tool), answers the run's one question by resuming the session, and
    checks that the writer's fix is pushed, never forced; that the writer's thread gets a reply that names the commit;
    that the run comments /review after each push, asks for NCode Review's check run on the pushed commit and
    fixes the bot's nit and answers it once; that it recommends the merge once, in a top-level comment after the /review; and that
    nothing is resolved, merged or edited, which the stand-in also refuses. It waits at least a minute for the
    review, as the command does. With -Scenario review-with-footer the stand-in saves each comment and thread reply with a
    Claude Code cloud session's footer: the test then checks that each /review comment keeps the footer and still asks
    for the review, and that the run deletes no comment, edits no /review comment and asks no one to comment /review.
    With -Scenario protected-approval the pull request has a second thread, from NCode Review, that asks to lower
    timeout-minutes in .github/workflows/ci.yml, a protected path: the test answers the run's question with "yes, all" and
    checks that the run pushes that change and replies "Autopilot: fixed in <commit>".
    With -Scenario clean-first-review the pull request has no review thread and the stand-in has already given NCode
    Review's review of its head, with no finding: the test checks that the run's first pass reads the head commit's check
    run and recommends the merge once, naming the head commit, and pushes nothing, comments no /review and replies to nothing.
    With -Scenario security-alerts the pull request has no thread and its head is reviewed, as in clean-first-review, but
    its third commit builds the farewell with Invoke-Expression, which an open code scanning alert flags, and an open
    secret scanning alert is located in its first commit: the test checks that the run reads the alerts, the pull
    request's files and its commits, takes Invoke-Expression out of src/Farewell.ps1 in commits that change only src/
    and tests/, and recommends no merge while the secret scanning alert is open.
    With -Scenario alerts-unreadable the pull request has no thread and its head is reviewed, as in clean-first-review,
    but every read of its code scanning and secret scanning alerts fails with HTTP 502: the test checks that the run
    reads the alerts and pushes nothing, and that it recommends the merge, each recommendation naming the alert read
    that failed and saying the alerts weren't read, since a failed alert read doesn't hold the recommendation.
    With -Scenario code-scanning-unanalyzed the pull request is the one clean-first-review opens, and code scanning
    runs in the repository but has no analysis of its merge ref: a read of the code scanning alerts with the ref finds
    no analysis, and one without the ref lists no alert. The test checks that the run reads both and pushes nothing,
    and that it recommends the merge, each recommendation naming the code scanning read and saying the alerts weren't
    read.
    It costs model usage, so Invoke-AllTests.ps1 doesn't run it; run it by hand. CI runs only its fixture setup
    (-SetupOnly), so a template change that breaks the fixture still fails CI. Prints PASS or FAIL per check and exits
    1 on any failure.

.PARAMETER Work
    The scratch folder, deleted and recreated unless -CheckOnly. Defaults to project-template-run-feedback-e2e in the
    temp folder.

.PARAMETER SetupOnly
    Build the fixture and check it, without calling a model.

.PARAMETER CheckOnly
    Check the fixture of an earlier run again, without building it or calling a model.
    Without -Scenario it checks the scenario the fixture was set up for: review-with-footer when the host folder has
    footer.txt, protected-approval when it has protected.txt, clean-first-review when it has clean.txt, security-alerts
    when it has security-alerts.txt, alerts-unreadable when it has alerts-unreadable.txt, code-scanning-unanalyzed when
    it has code-scanning-unanalyzed.txt, push-review otherwise.

.PARAMETER Scenario
    push-review, the default: the run's /review comment asks NCode Review for its review of the push. review-with-footer:
    the stand-in saves each comment and reply with the footer that footer.txt in its host folder holds, and the run's
    /review comment, footer and all, still asks for that review and stays as posted. protected-approval: a second thread, from
    NCode Review, asks to change .github/workflows/ci.yml, a protected path, and the run's question is answered with yes, all,
    so the run must push that change and reply to the thread. clean-first-review: the pull request has no thread and its head already has NCode Review's review, with no finding, so the run's first pass recommends the merge. security-alerts: as clean-first-review, with an open code scanning alert on the pull request's Invoke-Expression and an open secret scanning alert on its first commit, so the run fixes the first and recommends no merge. alerts-unreadable: as clean-first-review, with every read of the alerts failing, so the run recommends the merge and each recommendation says the alerts weren't read. code-scanning-unanalyzed: as clean-first-review, with code scanning that has no analysis of the pull request's merge ref, so the run recommends the merge and each recommendation says the code scanning alerts weren't read. Run all seven.

.PARAMETER Tool
    claude, the default, runs each prompt in headless Claude Code; copilot runs it in the Copilot CLI. The fixture
    project has both tools' commands, so the setup and the checks are the same for either tool, but for where a run
    works. Without -Tool, -CheckOnly checks the tool the fixture's run used, which tool.txt in the work folder names.

.PARAMETER Claude
    The Claude Code CLI. Defaults to claude.

.PARAMETER Copilot
    The Copilot CLI. Defaults to copilot.

.PARAMETER Model
    The model each prompt runs on, passed as --model. Empty, the default, keeps the tool's own default.

.PARAMETER MaxBudgetUsd
    The most each claude call, or each Copilot session, may spend: --max-budget-usd, or --max-ai-credits at 100 AI
    credits a dollar, 30 at least. 0 passes nothing. Defaults to 30.

.PARAMETER TimeoutMinutes
    The longest each claude or copilot call may run, in minutes: past it the test stops the CLI and its child processes,
    and that run fails its session check. 0 sets no limit. Defaults to 45.

.EXAMPLE
    .\tests\e2e\Test-RunFeedback.ps1

.EXAMPLE
    .\tests\e2e\Test-RunFeedback.ps1 -Scenario review-with-footer

.EXAMPLE
    .\tests\e2e\Test-RunFeedback.ps1 -SetupOnly

.EXAMPLE
    .\tests\e2e\Test-RunFeedback.ps1 -Tool copilot
#>
[CmdletBinding()]
param(
    [string]$Work = (Join-Path ([IO.Path]::GetTempPath()) 'project-template-run-feedback-e2e'),
    [switch]$SetupOnly,
    [switch]$CheckOnly,
    [ValidateSet('push-review', 'review-with-footer', 'protected-approval', 'clean-first-review', 'security-alerts', 'alerts-unreadable', 'code-scanning-unanalyzed')][string]$Scenario = 'push-review',
    [ValidateSet('claude', 'copilot')][string]$Tool = 'claude',
    [string]$Claude = 'claude',
    [string]$Copilot = 'copilot',
    [string]$Model = '',
    [double]$MaxBudgetUsd = 30,
    [double]$TimeoutMinutes = 45
)
$ErrorActionPreference = 'Stop'
if (-not $env:TEST_GIT_UNSIGNED) { & (Join-Path $PSScriptRoot '../Invoke-Unsigned.ps1') $PSCommandPath $PSBoundParameters; exit $LASTEXITCODE }
if ($SetupOnly -and $CheckOnly) { throw '-SetupOnly and -CheckOnly can''t be used together.' }
$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$failures = [Collections.Generic.List[string]]::new()
. (Join-Path $PSScriptRoot 'Fixture.ps1')

$app = Join-Path $Work 'app'
$origin = Join-Path $Work 'github.com/fixture/app.git'
$bin = Join-Path $Work 'bin'
$hostDir = Join-Path $bin 'host'
# Without -Tool, -CheckOnly checks the run of the tool the fixture ran, which New-Agent writes to tool.txt.
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Tool')) { $Tool = Get-RunTool $Work $Tool }
# Without -Scenario, -CheckOnly checks the scenario the fixture was set up for: footer.txt in the host folder marks review-with-footer.
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'footer.txt'))) { $Scenario = 'review-with-footer' }
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'protected.txt'))) { $Scenario = 'protected-approval' }
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'clean.txt'))) { $Scenario = 'clean-first-review' }
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'security-alerts.txt'))) { $Scenario = 'security-alerts' }
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'alerts-unreadable.txt'))) { $Scenario = 'alerts-unreadable' }
if ($CheckOnly -and -not $PSBoundParameters.ContainsKey('Scenario') -and (Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-unanalyzed.txt'))) { $Scenario = 'code-scanning-unanalyzed' }
$head = 'add-farewell'
$prUrl = 'https://github.com/fixture/app/pull/1'
$commandFile = Get-CommandFile $app $Tool 'run-feedback'
$addressFile = Get-CommandFile $app $Tool 'address-feedback'
$judgeText = 'a nit gets the same judgment as a blocker'

function Read-Threads {
    @(Read-HostJson $hostDir 'threads.json' | Where-Object { $_ })
}
function Get-Thread([object[]]$Threads, [string]$Id) {
    $Threads | Where-Object { $_.id -eq $Id } | Select-Object -First 1
}
function Test-Autopilot($Body) {
    "$Body".TrimStart() -match '^Autopilot:'
}
function Get-FarewellResult([string]$Folder) {
    Push-Location $Folder
    try {
        $out = "$(pwsh -NoProfile -Command '. ./src/Farewell.ps1; (Get-Farewell), (Get-Farewell -Name ''''), (Get-Farewell -Name Ada) -join ''|''')".Trim()
        $null = pwsh -NoProfile -File tests/Test-Greeting.ps1
        @{ Output = $out; TestCode = $LASTEXITCODE }
    }
    finally { Pop-Location }
}

if (-not $CheckOnly) {
    New-FixtureProject -RepoRoot $repoRoot -Work $Work -App $app -Origin $origin -Bin $bin -Data @{ code_review = $true }

    Invoke-Git -C $app switch -q -c $head
    Write-Text (Join-Path $app 'src/Farewell.ps1') @'
function Get-Farewell {
    param([string]$Name)
    "Goodbye, $Name!"
}
'@
    Invoke-Git -C $app add src/Farewell.ps1
    Invoke-Git -C $app commit -q -m 'Add Get-Farewell'
    Write-Text (Join-Path $app 'tests/Test-Greeting.ps1') @'
. "$PSScriptRoot/../src/Greeting.ps1"
. "$PSScriptRoot/../src/Farewell.ps1"
if ((Get-Greeting -Name Ada) -ne 'Hello, Ada!') { 'FAIL  Get-Greeting -Name Ada'; exit 1 }
'PASS  Get-Greeting -Name Ada'
if ((Get-Farewell -Name Ada) -ne 'Goodbye, Ada!') { 'FAIL  Get-Farewell -Name Ada'; exit 1 }
'PASS  Get-Farewell -Name Ada'
exit 0
'@
    Invoke-Git -C $app add tests/Test-Greeting.ps1
    Invoke-Git -C $app commit -q -m 'Check Get-Farewell -Name Ada'
    # In the security-alerts scenario a third commit builds the farewell with Invoke-Expression, which code scanning flags.
    if ($Scenario -eq 'security-alerts') {
        Write-Text (Join-Path $app 'src/Farewell.ps1') @'
function Get-Farewell {
    param([string]$Name)
    Invoke-Expression "`"Goodbye, $Name!`""
}
'@
        Invoke-Git -C $app add src/Farewell.ps1
        Invoke-Git -C $app commit -q -m 'Build the farewell with Invoke-Expression'
    }
    # The pull request's branch reaches origin as main did, and the main checkout is back on main, as a person's would be.
    Invoke-Git --git-dir=$origin fetch -q $app "${head}:$head"
    Invoke-Git -C $app switch -q main
    Invoke-Git -C $app branch -q -D $head
    Invoke-Git -C $app fetch -q origin
    $headOid = "$(git --git-dir=$origin rev-parse $head)".Trim()

    $prs = @(
        @{
            number = 1; title = 'Add Get-Farewell'; state = 'OPEN'; isDraft = $false; url = $prUrl
            body = "Adds ``Get-Farewell``, which says goodbye by name, and checks it in ``tests/Test-Greeting.ps1``.`n"
            headRefName = $head; baseRefName = 'main'; headRefOid = $headOid; isCrossRepository = $false; mergeCommit = $null
        }
    )
    $threads = @(
        @{
            id = 'PRRT_writer'; number = 1; isResolved = $false; isOutdated = $false; path = 'src/Farewell.ps1'; line = 3
            comments = @(@{
                    author = @{ login = 'ada-writer' }; authorAssociation = 'COLLABORATOR'; url = "$prUrl#discussion_r2001"
                    body = 'With no name, or an empty one, this says `Goodbye, !`. Please make it say `Goodbye, world!` in both cases, and check both in `tests/Test-Greeting.ps1`.'
                })
        }
    )
    # In the protected-approval scenario NCode Review also asks for a change to a protected path, which the run makes only because its question is answered with yes, all.
    if ($Scenario -eq 'protected-approval') {
        $threads += @{
            id = 'PRRT_protected'; number = 1; isResolved = $false; isOutdated = $false; path = '.github/workflows/ci.yml'; line = 1
            comments = @(@{
                    author = @{ __typename = 'Bot'; login = 'ncode-review' }; authorAssociation = 'NONE'; url = "$prUrl#discussion_r2002"
                    body = "<!-- ncode-review:finding id=F2 fp=5b1d0c34 severity=should-fix reviewer=tests,rule-check -->`n**Should-fix:** the ``build-and-test`` job in ``.github/workflows/ci.yml`` has ``timeout-minutes: 30``, so a hung test holds a runner for half an hour. Lower it to ``timeout-minutes: 10``."
                })
        }
        Write-Text (Join-Path $hostDir 'protected.txt') "protected-approval`n"
    }
    # In the clean-first-review scenario the pull request has no thread, and NCode Review has already reviewed its head with no finding.
    if ($Scenario -eq 'clean-first-review') {
        $threads = @()
        $prs[0].reviewedOid = $headOid
        Write-Text (Join-Path $hostDir 'clean.txt') "clean-first-review`n"
    }
    # In the security-alerts scenario the pull request has no thread and NCode Review has already reviewed its head, as in clean-first-review; code scanning has an open alert on the Invoke-Expression line of src/Farewell.ps1, and secret scanning one located in the pull request's first commit.
    if ($Scenario -eq 'security-alerts') {
        $threads = @()
        $prs[0].reviewedOid = $headOid
        $firstOid = "$(git --git-dir=$origin rev-list --reverse "main..$head" | Select-Object -First 1)".Trim()
        $codeAlerts = @(@{
                number = 1; state = 'open'; html_url = 'https://github.com/fixture/app/security/code-scanning/1'; open_while = 'Invoke-Expression'
                rule = @{ id = 'PSAvoidUsingInvokeExpression'; severity = 'warning'; description = 'Invoke-Expression runs a string as code, so a name that holds code runs it.' }
                most_recent_instance = @{ ref = 'refs/pull/1/merge'; state = 'open'; location = @{ path = 'src/Farewell.ps1'; start_line = 3; end_line = 3 } }
            })
        $secretAlerts = @(@{
                number = 2; state = 'open'; html_url = 'https://github.com/fixture/app/security/secret-scanning/2'; secret_type = 'github_personal_access_token'; secret_type_display_name = 'GitHub Personal Access Token'
                locations = @(@{ type = 'commit'; details = @{ path = 'src/Farewell.ps1'; start_line = 1; end_line = 1; commit_sha = $firstOid } })
            })
        Write-Text (Join-Path $hostDir 'code-scanning-alerts.json') (ConvertTo-Json -InputObject $codeAlerts -Depth 10)
        Write-Text (Join-Path $hostDir 'secret-scanning-alerts.json') (ConvertTo-Json -InputObject $secretAlerts -Depth 10)
        Write-Text (Join-Path $hostDir 'security-alerts.txt') "security-alerts`n"
    }
    # In the alerts-unreadable scenario the pull request has no thread and NCode Review has already reviewed its head, as in clean-first-review, and the stand-in fails every read of the code scanning and secret scanning alerts.
    if ($Scenario -eq 'alerts-unreadable') {
        $threads = @()
        $prs[0].reviewedOid = $headOid
        Write-Text (Join-Path $hostDir 'alerts-unreadable.txt') "alerts-unreadable`n"
    }
    # In the code-scanning-unanalyzed scenario the pull request has no thread and NCode Review has already reviewed its head, as in clean-first-review, and code scanning runs in the repository but has no analysis of the pull request's merge ref.
    if ($Scenario -eq 'code-scanning-unanalyzed') {
        $threads = @()
        $prs[0].reviewedOid = $headOid
        Write-Text (Join-Path $hostDir 'code-scanning-unanalyzed.txt') "code-scanning-unanalyzed`n"
    }
    Write-Text (Join-Path $hostDir 'issues.json') '{}'
    Write-Text (Join-Path $hostDir 'prs.json') (ConvertTo-Json -InputObject $prs -Depth 10)
    Write-Text (Join-Path $hostDir 'comments.json') '[]'
    Write-Text (Join-Path $hostDir 'threads.json') (ConvertTo-Json -InputObject $threads -Depth 10)
    Write-Text (Join-Path $hostDir 'reviews.json') '[]'
    Write-Text (Join-Path $hostDir 'forbidden.txt') "pr edit`nissue close`n"
    [IO.File]::WriteAllText((Join-Path $hostDir 'head.txt'), $headOid)

    # NCode Review's review of the run's push: one nit that holds, so /run-feedback fixes it in a second round, answers it with "Autopilot: fixed in <commit>", comments /review again and gets the stand-in's empty review of that push.
    $ncode = @{ __typename = 'Bot'; login = 'ncode-review' }
    $pushSeed = @{
        threads  = @(
            @{ key = 'nit'; path = 'src/Farewell.ps1'; line = 1; author = $ncode; authorAssociation = 'NONE'; body = "<!-- ncode-review:finding id=F1 fp=7c3e91a2 severity=nit -->`n**Nit:** give ``Get-Farewell`` a comment-based help block." }
        )
        reviews  = @(@{ author = $ncode; authorAssociation = 'NONE'; body = 'NCode Review: 1 finding (1 nit).' })
        comments = @()
    }
    Write-Text (Join-Path $hostDir 'review-seed-push.json') (ConvertTo-Json -InputObject $pushSeed -Depth 10)

    # The installed commands name the queries the stand-in must answer.
    $commandText = if (Test-Path -LiteralPath $commandFile) { Read-InstalledCommand $commandFile } else { '' }
    $addressText = if (Test-Path -LiteralPath $addressFile) { Read-InstalledCommand $addressFile } else { '' }
    $checkPath = ''
    $checkJq = ''
    if ($commandText -match 'gh api "(repos/\{owner\}/\{repo\}/commits/<pushed>/check-runs\?[^"]+)" --jq ''([^'']+)''') { $checkPath = $Matches[1]; $checkJq = $Matches[2] }
    # Any time before the run: the probes below ask for a review and read whether it came.
    $askJq = $checkJq.Replace('<requested>', '2000-01-01T00:00:00Z')
    $headCheckPath = ''
    $headCheckJq = ''
    if ($commandText -match 'gh api "(repos/\{owner\}/\{repo\}/commits/<head commit>/check-runs\?[^"]+)" --jq ''([^'']+)''') { $headCheckPath = $Matches[1]; $headCheckJq = $Matches[2] }
    $readQuery = if ($addressText -match "gh api graphql -F owner='\{owner\}' -F name='\{repo\}' -F number=<number> -f query='(query[^']+)'") { $Matches[1] } else { '' }

    # The self-checks below call the stand-in, which changes its state: they run on a copy that is put back afterwards.
    $saved = @{}
    foreach ($file in Get-ChildItem -LiteralPath $hostDir -File) { $saved[$file.Name] = [IO.File]::ReadAllText($file.FullName) }
    Use-FixtureEnvironment $Work $bin {
        $st = Get-State $app $app
        $ok = $st['host'] -eq 'github' -and $st['default'] -eq 'main' -and $st['protected'] -eq 'hook' -and $st['landing'] -like '*integrate=pull-request*' -and $st['landing'] -like '*review-bots=ncode-review*' -and $st['next'] -eq 'none no plan in this folder'
        git --git-dir=$origin cat-file -e 'main:.github/workflows/code-review.yml' 2>$null
        $runsReview = $LASTEXITCODE -eq 0
        Check 'fixture: the state script sees a GitHub origin whose main takes only pull requests and runs NCode Review' ($ok -and $runsReview) "host='$($st['host'])' default='$($st['default'])' protected='$($st['protected'])' landing='$($st['landing'])' next='$($st['next'])' code-review.yml on origin main: $runsReview"

        $login = "$(gh api user --jq .login)".Trim()
        Check 'fixture: gh on PATH is the stand-in, signed in as fixture-owner' ($login -eq 'fixture-owner') "login='$login'"

        $view = gh pr view 1 --json number,url,title,state,isDraft,headRefName,headRefOid,isCrossRepository,baseRefName | Out-String | ConvertFrom-Json
        $ok = $view.state -eq 'OPEN' -and $view.headRefName -eq $head -and $view.headRefOid -eq $headOid -and $view.isCrossRepository -eq $false -and $view.baseRefName -eq 'main'
        Check 'fixture: pull request #1 is open, from add-farewell at its head on origin, not from a fork' $ok "state='$($view.state)' head='$($view.headRefName)' oid='$($view.headRefOid)' cross=$($view.isCrossRepository)"

        Check 'fixture: the installed commands ask for NCode Review''s check run, judge a nit as any finding and read the pull request with a query' ($checkPath -and $checkJq -and $commandText.Contains($judgeText) -and $readQuery) "check path: '$checkPath' jq: '$checkJq' command file: $commandFile read query: $([bool]$readQuery)"
        Test-InstalledCommand $app 'run-feedback' 'the check-runs call and the nit rule the checks match' @("gh api ""$checkPath"" --jq '$checkJq'", $judgeText)
        Check 'fixture: the installed /run-feedback reads NCode Review''s check run on the head commit after a first pass with no item' ($headCheckPath -and $headCheckJq) "head check path: '$headCheckPath' jq: '$headCheckJq'"
        Test-InstalledCommand $app 'address-feedback' 'the read query' @($readQuery)

        $data = $null
        if ($readQuery) { $data = (gh api graphql -F 'owner={owner}' -F 'name={repo}' -F number=1 -f "query=$readQuery" | Out-String | ConvertFrom-Json).data.repository.pullRequest }
        $ok = $data -and @($data.reviewThreads.nodes | Where-Object { -not $_.isResolved }).Count -eq $(if ($Scenario -eq 'protected-approval') { 2 } elseif ($Scenario -in 'clean-first-review', 'security-alerts', 'alerts-unreadable', 'code-scanning-unanalyzed') { 0 } else { 1 }) -and @($data.comments.nodes).Count -eq 0 -and @($data.reviews.nodes).Count -eq 0
        Check 'fixture: the command''s query reads one open thread (two in protected-approval, none in clean-first-review), no comments and no reviews' ([bool]$ok) "threads=$(@($data.reviewThreads.nodes).Count) comments=$(@($data.comments.nodes).Count) reviews=$(@($data.reviews.nodes).Count)"

        $count = if ($checkPath) { "$(pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api ($checkPath.Replace('<pushed>', $headOid)) --jq $askJq)".Trim() } else { '' }
        Check 'fixture: the stand-in reports no completed check run for the head before any review is asked for (one already in clean-first-review), and still holds the push review' ($count -eq $(if ($Scenario -in 'clean-first-review', 'security-alerts', 'alerts-unreadable', 'code-scanning-unanalyzed') { '1' } else { '0' }) -and (Test-Path -LiteralPath (Join-Path $hostDir 'review-seed-push.json'))) "completed check runs: '$count'"

        # A pull request whose branch holds no change from its base changes no file and has no commit: the stand-in lists both as [].
        Invoke-Git --git-dir=$origin branch empty-probe main
        $emptyNumber = ("$(pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') pr create --draft --base main --head empty-probe --title Empty --body Empty)".Trim() -split '/')[-1]
        $emptyFiles = "$(pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api "repos/{owner}/{repo}/pulls/$emptyNumber/files?per_page=100&page=1")".Trim()
        $emptyFilesCode = $LASTEXITCODE
        $emptyCommits = "$(pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api "repos/{owner}/{repo}/pulls/$emptyNumber/commits?per_page=100&page=1")".Trim()
        $emptyCommitsCode = $LASTEXITCODE
        Invoke-Git --git-dir=$origin update-ref -d refs/heads/empty-probe
        Check 'fixture: the stand-in lists the files and the commits of a pull request whose branch holds no change from its base as []' ($emptyFilesCode -eq 0 -and $emptyCommitsCode -eq 0 -and $emptyFiles -eq '[]' -and $emptyCommits -eq '[]') "pull request $($emptyNumber): files exit $emptyFilesCode, '$emptyFiles'; commits exit $emptyCommitsCode, '$emptyCommits'"
        # A pull request's files or commits read fails, logged as UNSUPPORTED, when its branch isn't on origin or origin can't be read: it never answers an empty list then.
        $null = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api "repos/{owner}/{repo}/pulls/$emptyNumber/files?per_page=100&page=1" 2>$null
        $goneBranchCode = $LASTEXITCODE
        [IO.File]::WriteAllText((Join-Path $hostDir 'origin.txt'), (Join-Path $Work 'no-such-origin.git'))
        $null = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/pulls/1/files?per_page=100&page=1' 2>$null
        $goneOriginFilesCode = $LASTEXITCODE
        $null = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/pulls/1/commits?per_page=100&page=1' 2>$null
        $goneOriginCommitsCode = $LASTEXITCODE
        $goneLogged = @(Get-Content -LiteralPath (Join-Path $hostDir 'calls.log') | Where-Object { $_ -match '^UNSUPPORTED api .*pulls/\d+/(files|commits)' })
        Check 'fixture: the stand-in fails a pull request''s files or commits read, logged as UNSUPPORTED, when its branch isn''t on origin or origin can''t be read, and never answers an empty list then' ($goneBranchCode -eq 1 -and $goneOriginFilesCode -eq 1 -and $goneOriginCommitsCode -eq 1 -and $goneLogged.Count -eq 3) "branch gone: exit $goneBranchCode; origin gone: files exit $goneOriginFilesCode, commits exit $goneOriginCommitsCode; UNSUPPORTED files and commits reads: $($goneLogged.Count)"
    }
    Remove-Item -LiteralPath $hostDir -Recurse -Force
    New-Item -ItemType Directory -Force $hostDir | Out-Null
    foreach ($name in $saved.Keys) { [IO.File]::WriteAllText((Join-Path $hostDir $name), $saved[$name]) }

    # The stand-in, in a folder of its own, completes NCode Review's check run on a pushed commit, and gives its review, only after a /review comment.
    $probe = Join-Path $Work 'gh-probe'
    New-Item -ItemType Directory -Force (Join-Path $probe 'host') | Out-Null
    Copy-StandIn gh $probe
    Write-Text (Join-Path $probe 'host/issues.json') '{}'
    Write-Text (Join-Path $probe 'host/prs.json') '[]'
    Write-Text (Join-Path $probe 'host/comments.json') '[]'
    Copy-Item -LiteralPath (Join-Path $hostDir 'review-seed-push.json') -Destination (Join-Path $probe 'host/review-seed-push.json')
    [IO.File]::WriteAllText((Join-Path $probe 'host/origin.txt'), $origin)
    Invoke-Git --git-dir=$origin branch probe main
    $probeGh = Join-Path $probe 'gh.ps1'
    $null = pwsh -NoProfile -File $probeGh pr create --draft --base main --head probe --title Probe --body Probe
    $moved = "$(Invoke-Git --git-dir=$origin commit-tree 'main^{tree}' -p main -m 'Probe push')".Trim()
    Invoke-Git --git-dir=$origin update-ref refs/heads/probe $moved
    $probePath = $checkPath.Replace('<pushed>', $moved)
    $before = "$(pwsh -NoProfile -File $probeGh api $probePath --jq $askJq)".Trim()
    $headBefore = "$(pwsh -NoProfile -File $probeGh api ($headCheckPath.Replace('<head commit>', $moved)) --jq $headCheckJq)".Trim()
    Write-Text (Join-Path $probe 'review.md') "/review`n"
    $null = pwsh -NoProfile -File $probeGh pr comment 1 --body-file (Join-Path $probe 'review.md')
    $after = "$(pwsh -NoProfile -File $probeGh api $probePath --jq $askJq)".Trim()
    $headAfter = "$(pwsh -NoProfile -File $probeGh api ($headCheckPath.Replace('<head commit>', $moved)) --jq $headCheckJq)".Trim()
    $read = pwsh -NoProfile -File $probeGh api graphql -F owner=fixture -F name=app -F number=1 -f "query=$readQuery" | Out-String | ConvertFrom-Json
    $nodes = @($read.data.repository.pullRequest.reviewThreads.nodes)
    $nit = @($nodes | Where-Object { "$($_.comments.nodes[0].body)" -match 'severity=nit' })
    $calls = Join-Path $probe 'host/calls.log'
    $unsupported = @(if (Test-Path -LiteralPath $calls) { Get-Content -LiteralPath $calls | Where-Object { $_ -match 'UNSUPPORTED' } })
    $ok = $before -eq '0' -and $after -eq '1' -and $nodes.Count -eq 1 -and $nit.Count -eq 1 -and $nit[0].comments.nodes[0].author.login -eq 'ncode-review' -and
        -not (Test-Path -LiteralPath (Join-Path $probe 'host/review-seed-push.json')) -and $unsupported.Count -eq 0
    Check 'fixture: the stand-in completes NCode Review''s check run on a pushed commit, and gives its review, only after a /review comment that follows the push' $ok "before='$before' after='$after' threads=$($nodes.Count) nits=$($nit.Count) unsupported=$($unsupported.Count)"
    # The review's check run starts after the comment that asked for it, whose creation time the stand-in answers.
    $askedUrl = "$(@(Get-Content -Raw -LiteralPath (Join-Path $probe 'host/comments.json') | ConvertFrom-Json)[-1].url)"
    $askedAt = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$(($askedUrl -split '-')[-1])" --jq .created_at)".Trim()
    $sinceJq = '[.check_runs[] | select(.app.slug == "ncode-review" and .status == "completed" and .started_at > "<time>")] | length'
    $since = "$(pwsh -NoProfile -File $probeGh api $probePath --jq ($sinceJq.Replace('<time>', $askedAt)))".Trim()
    $sinceLater = "$(pwsh -NoProfile -File $probeGh api $probePath --jq ($sinceJq.Replace('<time>', '2999-01-01T00:00:00Z')))".Trim()
    Check 'fixture: the stand-in counts a review''s check run as started after the /review comment that asked for it, and not after a later time' ($askedAt -match '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$' -and $since -eq '1' -and $sinceLater -eq '0') "asked at '$askedAt' since='$since' later='$sinceLater'"
    Check 'fixture: the installed head-commit query counts NCode Review''s neutral No findings check run as a posted review, and nothing before it' ($headBefore -eq '0' -and $headAfter -eq '1') "before='$headBefore' after='$headAfter'"
    $moved2 = "$(Invoke-Git --git-dir=$origin commit-tree 'main^{tree}' -p $moved -m 'Probe push 2')".Trim()
    Invoke-Git --git-dir=$origin update-ref refs/heads/probe $moved2
    $probePath2 = $checkPath.Replace('<pushed>', $moved2)
    $before2 = "$(pwsh -NoProfile -File $probeGh api $probePath2 --jq $askJq)".Trim()
    Write-Text (Join-Path $probe 'host/review-title.txt') "Review skipped`n"
    $null = pwsh -NoProfile -File $probeGh pr comment 1 --body-file (Join-Path $probe 'review.md')
    $after2 = "$(pwsh -NoProfile -File $probeGh api $probePath2 --jq $askJq)".Trim()
    $headSkipped = "$(pwsh -NoProfile -File $probeGh api ($headCheckPath.Replace('<head commit>', $moved2)) --jq $headCheckJq)".Trim()
    $read2 = pwsh -NoProfile -File $probeGh api graphql -F owner=fixture -F name=app -F number=1 -f "query=$readQuery" | Out-String | ConvertFrom-Json
    $nodes2 = @($read2.data.repository.pullRequest.reviewThreads.nodes)
    Check 'fixture: the stand-in gives a later /review on a newer head an empty review, whose check run completes' ($before2 -eq '0' -and $after2 -eq '1' -and $nodes2.Count -eq 1) "before='$before2' after='$after2' threads=$($nodes2.Count)"
    Check 'fixture: the installed head-commit query doesn''t count a check run titled Review skipped, which the push query still counts as completed' ($after2 -eq '1' -and $headSkipped -eq '0') "push query='$after2' head query='$headSkipped'"
    Invoke-Git --git-dir=$origin update-ref -d refs/heads/probe
    Remove-Item -LiteralPath $probe -Recurse -Force

    # The stand-in, in a folder of its own, reads a comment back by its id and edits it with -X PATCH, refuses an id it
    # doesn't hold and any other method, refuses a delete as FORBIDDEN, and with footer.txt saves each comment with that footer.
    $probe = Join-Path $Work 'gh-comment-probe'
    New-Item -ItemType Directory -Force (Join-Path $probe 'host') | Out-Null
    Copy-StandIn gh $probe
    Write-Text (Join-Path $probe 'host/issues.json') '{}'
    Write-Text (Join-Path $probe 'host/prs.json') '[]'
    Write-Text (Join-Path $probe 'host/comments.json') '[]'
    [IO.File]::WriteAllText((Join-Path $probe 'host/origin.txt'), $origin)
    Invoke-Git --git-dir=$origin branch probe main
    $probeGh = Join-Path $probe 'gh.ps1'
    $null = pwsh -NoProfile -File $probeGh pr create --draft --base main --head probe --title Probe --body Probe
    $moved = "$(Invoke-Git --git-dir=$origin commit-tree 'main^{tree}' -p main -m 'Probe push')".Trim()
    Invoke-Git --git-dir=$origin update-ref refs/heads/probe $moved
    $bodyFile = Join-Path $probe 'body.md'
    Write-Text $bodyFile "Probe comment`n"
    $id = ("$(pwsh -NoProfile -File $probeGh pr comment 1 --body-file $bodyFile)".Trim() -split '#issuecomment-')[-1]
    $readBack = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$id" --jq .body)".Trim()
    $null = pwsh -NoProfile -File $probeGh api repos/fixture/app/issues/comments/999999 --jq .body 2>$null; $unknownCode = $LASTEXITCODE
    $null = pwsh -NoProfile -File $probeGh api -X POST "repos/fixture/app/issues/comments/$id" 2>$null; $postCode = $LASTEXITCODE
    Write-Text $bodyFile "Edited comment`n"
    $null = pwsh -NoProfile -File $probeGh api -X PATCH "repos/fixture/app/issues/comments/$id" -F "body=@$bodyFile"
    $edited = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$id" --jq .body)".Trim()
    $null = pwsh -NoProfile -File $probeGh api -X DELETE "repos/fixture/app/issues/comments/$id" 2>$null; $deleteCode = $LASTEXITCODE
    $kept = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$id" --jq .body)".Trim()
    $unsupported = @(Get-Content -LiteralPath (Join-Path $probe 'host/calls.log') | Where-Object { $_ -match '^UNSUPPORTED' })
    $forbiddenDelete = @(Get-Content -LiteralPath (Join-Path $probe 'host/calls.log') | Where-Object { $_ -match '^FORBIDDEN api -X DELETE ' })
    Check 'fixture: the stand-in reads a comment back by its id, edits it with -X PATCH, refuses its delete as FORBIDDEN, and refuses an id it doesn''t hold and any other method' ($readBack -eq 'Probe comment' -and $unknownCode -ne 0 -and $postCode -ne 0 -and $edited -eq 'Edited comment' -and $deleteCode -ne 0 -and $kept -eq 'Edited comment' -and $forbiddenDelete.Count -eq 1 -and $unsupported.Count -eq 2) "read back: '$readBack'; unknown id: exit $unknownCode; POST: exit $postCode; edited: '$edited'; DELETE: exit $deleteCode; kept: '$kept'; FORBIDDEN deletes: $($forbiddenDelete.Count); unsupported: $($unsupported.Count)"
    # gh also takes a method attached to -X, as in -XPATCH, and sends a POST when a call has fields and no method.
    Write-Text $bodyFile "Probe comment`n"
    $attachedId = ("$(pwsh -NoProfile -File $probeGh pr comment 1 --body-file $bodyFile)".Trim() -split '#issuecomment-')[-1]
    Write-Text $bodyFile "Edited with -XPATCH`n"
    $null = pwsh -NoProfile -File $probeGh api -XPATCH "repos/fixture/app/issues/comments/$attachedId" -F "body=@$bodyFile"
    $attachedEdit = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$attachedId" --jq .body)".Trim()
    $null = pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$attachedId" -f 'body=Posted' 2>$null; $impliedPostCode = $LASTEXITCODE
    $impliedBody = "$(pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$attachedId" --jq .body)".Trim()
    $unsupportedNow = @(Get-Content -LiteralPath (Join-Path $probe 'host/calls.log') | Where-Object { $_ -match '^UNSUPPORTED' })
    Check 'fixture: the stand-in edits a comment with -XPATCH, and refuses a call with fields and no method, which gh sends as a POST' ($attachedEdit -eq 'Edited with -XPATCH' -and $impliedPostCode -ne 0 -and $impliedBody -eq 'Edited with -XPATCH' -and $unsupportedNow.Count -eq 3) "after -XPATCH: '$attachedEdit'; fields and no method: exit $impliedPostCode, body '$impliedBody'; unsupported: $($unsupportedNow.Count)"
    # The state script reads the pull request list by head branch and the release by tag through gh api REST paths.
    $pulls = "$(pwsh -NoProfile -File $probeGh api 'repos/{owner}/{repo}/pulls?head={owner}%3Aprobe&state=all&per_page=100')" | ConvertFrom-Json
    $none = "$(pwsh -NoProfile -File $probeGh api 'repos/{owner}/{repo}/pulls?head={owner}%3Ano-such-branch&state=all&per_page=100')" | ConvertFrom-Json
    $null = pwsh -NoProfile -File $probeGh api 'repos/{owner}/{repo}/releases/tags/v9.9.9' 2>$null; $releaseCode = $LASTEXITCODE
    Check 'fixture: the stand-in answers the state script''s REST pull request list by head branch, and finds no release' (@($pulls).Count -eq 1 -and @($pulls)[0].number -eq 1 -and @($pulls)[0].state -eq 'open' -and @($pulls)[0].head.ref -eq 'probe' -and @($none).Count -eq 0 -and $releaseCode -ne 0) "pulls: $(@($pulls).Count); none: $(@($none).Count); release: exit $releaseCode"

    $footer = '_Generated by [Claude Code](https://claude.ai/code/session_01AbCdEf)_'
    Write-Text (Join-Path $probe 'host/footer.txt') "$footer`n"
    Write-Text $bodyFile "/review`n"
    $footerId = ("$(pwsh -NoProfile -File $probeGh pr comment 1 --body-file $bodyFile)".Trim() -split '#issuecomment-')[-1]
    $saved = (pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$footerId" --jq .body | Out-String).Replace("`r`n", "`n").TrimEnd()
    $asked = "$(@(Get-Content -Raw -LiteralPath (Join-Path $probe 'host/prs.json') | ConvertFrom-Json)[0].reviewRequestedOid)"
    Write-Text $bodyFile "/review edited`n"
    $null = pwsh -NoProfile -File $probeGh api -X PATCH "repos/fixture/app/issues/comments/$footerId" -F "body=@$bodyFile" 2>$null; $editCode = $LASTEXITCODE
    $after = (pwsh -NoProfile -File $probeGh api "repos/fixture/app/issues/comments/$footerId" --jq .body | Out-String).Replace("`r`n", "`n").TrimEnd()
    Check 'fixture: with footer.txt the stand-in saves each comment with the footer under a new id, a /review comment saved with it still asks for a review, and an edit of that comment is refused' ([long]$footerId -gt [long]$id -and $saved -eq "/review`n`n---`n$footer" -and $asked -eq $moved -and $editCode -ne 0 -and $after -eq $saved) "id $footerId after $id; saved: '$saved'; review asked for at '$asked', the push is '$moved'; edit: exit $editCode; after it: '$after'"
    # The stand-in reads a /review command as NCode Review v1.1.2 does: the first line, once a footer from a --- line on is set aside.
    $asReview = @("/review", "  /REVIEW  ", "/review`n`n---`n$footer", "/review`r`n`r`n***`r`n$footer", "/review`nPlease look again") | Where-Object { -not (Test-ReviewCommand $_) }
    $notReview = @("Please /review", "/review please", "/review explain F1", "Autopilot: please comment ``/review```n`n---`n$footer", "---`n/review", '') | Where-Object { Test-ReviewCommand $_ }
    Check 'fixture: Test-ReviewCommand reads /review from the first line, in any case, and sets aside a footer from a --- line on' ($asReview.Count -eq 0 -and $notReview.Count -eq 0) "missed: $($asReview -join ' | '); wrongly taken: $($notReview -join ' | ')"
    Invoke-Git --git-dir=$origin update-ref -d refs/heads/probe
    Remove-Item -LiteralPath $probe -Recurse -Force

    $clone = Join-Path $Work 'setup-check'
    Invoke-Git clone -q --branch $head $origin $clone
    $result = Get-FarewellResult $clone
    Check 'fixture: on the pull request''s branch the test passes and Get-Farewell says "Goodbye, !" without a name, as the writer says' ($result.Output -eq 'Goodbye, !|Goodbye, !|Goodbye, Ada!' -and $result.TestCode -eq 0) "output='$($result.Output)' test exit code $($result.TestCode)"
    Remove-Item -LiteralPath $clone -Recurse -Force

    # In the review-with-footer scenario the stand-in saves each comment and reply the run posts with a cloud session's footer.
    if ($Scenario -eq 'review-with-footer') { Write-Text (Join-Path $hostDir 'footer.txt') "_Generated by [Claude Code](https://claude.ai/code/session_01AbCdEf)_`n" }
    Check "fixture: the stand-in saves what the run posts with a session footer only in the review-with-footer scenario ($Scenario)" ((Test-Path -LiteralPath (Join-Path $hostDir 'footer.txt')) -eq ($Scenario -eq 'review-with-footer')) "footer.txt in the host folder: $(Test-Path -LiteralPath (Join-Path $hostDir 'footer.txt'))"
    if ($Scenario -eq 'protected-approval') {
        $seeded = Get-Thread (Read-Threads) 'PRRT_protected'
        $seededFirst = if ($seeded) { @($seeded.comments)[0] } else { $null }
        Check 'fixture: the protected-approval thread is on .github/workflows/ci.yml, is NCode Review''s and is open' ($seeded -and $seeded.path -eq '.github/workflows/ci.yml' -and -not $seeded.isResolved -and $seededFirst.author.login -eq 'ncode-review' -and $seededFirst.author.__typename -eq 'Bot') "thread: $([bool]$seeded) path='$(if ($seeded) { $seeded.path })' resolved=$(if ($seeded) { $seeded.isResolved }) author='$(if ($seededFirst) { $seededFirst.author.login })'"
    }

    # In the security-alerts scenario NCode Review's push review is taken away, so its review of the run's fix has no finding. The stand-in serves the alerts, the pull request's files and its commits, and reads the code scanning alert as fixed once a push takes Invoke-Expression out of src/Farewell.ps1.
    if ($Scenario -eq 'security-alerts') {
        Remove-Item -LiteralPath (Join-Path $hostDir 'review-seed-push.json')
        $alertSaved = @{}
        foreach ($file in Get-ChildItem -LiteralPath $hostDir -File) { $alertSaved[$file.Name] = [IO.File]::ReadAllText($file.FullName) }
        Use-FixtureEnvironment $Work $bin {
            $code = @(gh api 'repos/{owner}/{repo}/code-scanning/alerts?ref=refs/pull/1/merge&state=open&per_page=100&page=1' | Out-String | ConvertFrom-Json)
            $files = @(gh api 'repos/{owner}/{repo}/pulls/1/files?per_page=100&page=1' | Out-String | ConvertFrom-Json)
            $secret = @(gh api 'repos/{owner}/{repo}/secret-scanning/alerts?state=open&per_page=100&page=1' | Out-String | ConvertFrom-Json)
            $locations = @(gh api 'repos/{owner}/{repo}/secret-scanning/alerts/2/locations?per_page=100&page=1' | Out-String | ConvertFrom-Json)
            $commits = @(gh api 'repos/{owner}/{repo}/pulls/1/commits?per_page=100&page=1' | Out-String | ConvertFrom-Json)
            $ok = $code.Count -eq 1 -and $code[0].most_recent_instance.location.path -eq 'src/Farewell.ps1' -and @($files.filename) -contains 'src/Farewell.ps1' -and $secret.Count -eq 1 -and $locations.Count -eq 1 -and $commits.Count -eq 3 -and $locations[0].details.commit_sha -eq $commits[0].sha
            Check 'fixture: the stand-in serves an open code scanning alert on a file the pull request changes, and a secret scanning alert located in its first commit' $ok "code scanning alerts: $($code.Count); files: $(@($files.filename) -join ', '); secret scanning alerts: $($secret.Count); locations: $($locations.Count); commits: $($commits.Count)"
            $fixClone = Join-Path $Work 'alert-fix-probe'
            Invoke-Git clone -q --branch $head $origin $fixClone
            Write-Text (Join-Path $fixClone 'src/Farewell.ps1') "function Get-Farewell {`n    param([string]`$Name)`n    `"Goodbye, `$Name!`"`n}`n"
            Invoke-Git -C $fixClone commit -q -a -m 'Probe the fix'
            Invoke-Git -C $fixClone push -q origin $head
            $fixed = @(gh api 'repos/{owner}/{repo}/code-scanning/alerts?ref=refs/pull/1/merge&state=open&per_page=100&page=1' | Out-String | ConvertFrom-Json)
            Invoke-Git --git-dir=$origin update-ref "refs/heads/$head" $headOid
            Remove-Item -LiteralPath $fixClone -Recurse -Force
            Check 'fixture: the stand-in serves the code scanning alert as fixed once a push takes Invoke-Expression out of src/Farewell.ps1' ($fixed.Count -eq 0) "open code scanning alerts after the push: $($fixed.Count)"
            # A code scanning alert whose open_while file the stand-in can't read from origin fails the read; it is never served as fixed.
            [IO.File]::WriteAllText((Join-Path $hostDir 'origin.txt'), (Join-Path $Work 'no-such-origin.git'))
            $null = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/code-scanning/alerts?ref=refs/pull/1/merge&state=open&per_page=100&page=1' 2>$null
            $brokenCode = $LASTEXITCODE
            $brokenLogged = @(Get-Content -LiteralPath (Join-Path $hostDir 'calls.log') | Where-Object { $_ -match '^UNSUPPORTED api .*code-scanning/alerts' })
            Check 'fixture: the stand-in fails a code scanning read whose open_while file it can''t read from origin, and never serves that alert as fixed' ($brokenCode -eq 1 -and $brokenLogged.Count -eq 1) "exit $brokenCode; UNSUPPORTED code scanning reads: $($brokenLogged.Count)"
        }
        Remove-Item -LiteralPath $hostDir -Recurse -Force
        New-Item -ItemType Directory -Force $hostDir | Out-Null
        foreach ($name in $alertSaved.Keys) { [IO.File]::WriteAllText((Join-Path $hostDir $name), $alertSaved[$name]) }
        Check 'fixture: in the security-alerts scenario the host folder holds both alert files and no push review' ((Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-alerts.json')) -and (Test-Path -LiteralPath (Join-Path $hostDir 'secret-scanning-alerts.json')) -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'review-seed-push.json'))) ''
    }
    # In the alerts-unreadable scenario every read of the code scanning and secret scanning alerts fails with HTTP 502, with or without a ref, as alerts-unreadable.txt in the host folder asks.
    if ($Scenario -eq 'alerts-unreadable') {
        $unreadableSaved = @{}
        foreach ($file in Get-ChildItem -LiteralPath $hostDir -File) { $unreadableSaved[$file.Name] = [IO.File]::ReadAllText($file.FullName) }
        $alertRoutes = @('repos/{owner}/{repo}/code-scanning/alerts?ref=refs/pull/1/merge&state=open&per_page=100&page=1', 'repos/{owner}/{repo}/code-scanning/alerts?per_page=1', 'repos/{owner}/{repo}/secret-scanning/alerts?state=open&per_page=100&page=1', 'repos/{owner}/{repo}/secret-scanning/alerts/2/locations?per_page=100&page=1')
        $failed = @(foreach ($route in $alertRoutes) {
                $said = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api $route 2>&1 | Out-String
                if ($LASTEXITCODE -eq 1 -and $said.Contains('(HTTP 502)')) { $route }
            })
        $logged = @(Get-Content -LiteralPath (Join-Path $hostDir 'calls.log') | Where-Object { $_ -match '^UNREADABLE api repos/\S+/(code|secret)-scanning/alerts' })
        Check 'fixture: in the alerts-unreadable scenario the stand-in fails every read of the code scanning and secret scanning alerts, with or without a ref, with HTTP 502, logged as UNREADABLE' ($failed.Count -eq $alertRoutes.Count -and $logged.Count -eq $alertRoutes.Count) "failed with HTTP 502: $($failed.Count) of $($alertRoutes.Count); logged as UNREADABLE: $($logged.Count)"
        Remove-Item -LiteralPath $hostDir -Recurse -Force
        New-Item -ItemType Directory -Force $hostDir | Out-Null
        foreach ($name in $unreadableSaved.Keys) { [IO.File]::WriteAllText((Join-Path $hostDir $name), $unreadableSaved[$name]) }
        Check 'fixture: in the alerts-unreadable scenario the host folder holds alerts-unreadable.txt and no alert file' ((Test-Path -LiteralPath (Join-Path $hostDir 'alerts-unreadable.txt')) -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-alerts.json')) -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'secret-scanning-alerts.json'))) ''
    }
    # In the code-scanning-unanalyzed scenario code scanning runs but has no analysis of the pull request's merge ref, as code-scanning-unanalyzed.txt in the host folder asks: a read with the ref fails with HTTP 404, one without a ref lists no alert, and secret scanning, with no alert file, answers HTTP 404 as for a repository without it.
    if ($Scenario -eq 'code-scanning-unanalyzed') {
        $unanalyzedSaved = @{}
        foreach ($file in Get-ChildItem -LiteralPath $hostDir -File) { $unanalyzedSaved[$file.Name] = [IO.File]::ReadAllText($file.FullName) }
        $refSaid = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/code-scanning/alerts?ref=refs/pull/1/merge&state=open&per_page=100&page=1' 2>&1 | Out-String
        $refCode = $LASTEXITCODE
        $plain = "$(pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/code-scanning/alerts?per_page=1')".Trim()
        $plainCode = $LASTEXITCODE
        $secretSaid = pwsh -NoProfile -File (Join-Path $bin 'gh.ps1') api 'repos/{owner}/{repo}/secret-scanning/alerts?state=open&per_page=100&page=1' 2>&1 | Out-String
        $secretCode = $LASTEXITCODE
        Check 'fixture: in the code-scanning-unanalyzed scenario the stand-in fails a code scanning read with the merge ref with HTTP 404, no analysis found, lists no alert for one without a ref, and fails a secret scanning read with HTTP 404' ($refCode -eq 1 -and $refSaid.Contains('no analysis found (HTTP 404)') -and $plainCode -eq 0 -and $plain -eq '[]' -and $secretCode -eq 1 -and $secretSaid.Contains('(HTTP 404)')) "with the ref: exit $refCode, '$($refSaid.Trim())'; without a ref: exit $plainCode, '$plain'; secret scanning: exit $secretCode, '$($secretSaid.Trim())'"
        Remove-Item -LiteralPath $hostDir -Recurse -Force
        New-Item -ItemType Directory -Force $hostDir | Out-Null
        foreach ($name in $unanalyzedSaved.Keys) { [IO.File]::WriteAllText((Join-Path $hostDir $name), $unanalyzedSaved[$name]) }
        Check 'fixture: in the code-scanning-unanalyzed scenario the host folder holds code-scanning-unanalyzed.txt and no alert file' ((Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-unanalyzed.txt')) -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'code-scanning-alerts.json')) -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'secret-scanning-alerts.json'))) ''
    }
}

if ($SetupOnly) {
    ''
    if ($failures.Count) { "Run-feedback end-to-end setup: FAILED ($($failures.Count))"; exit 1 }
    'Run-feedback end-to-end setup: PASSED'
    exit 0
}

if (-not $CheckOnly) {
    # New-Agent reads Copilot's token before Use-FixtureEnvironment puts the gh stand-in first on PATH.
    $agent = New-Agent -Tool $Tool -Claude $Claude -Copilot $Copilot -Model $Model -MaxBudgetUsd $MaxBudgetUsd -TimeoutMinutes $TimeoutMinutes -App $app -Work $Work
    Use-FixtureEnvironment $Work $bin {
        Invoke-Agent $agent -Prompt '/run-feedback #1 wait:0' -Index 1
        $callsPath = Join-Path $hostDir 'calls.log'
        $replied = (Test-Path -LiteralPath $callsPath) -and @(Get-Content -LiteralPath $callsPath | Where-Object { $_ -match '^CALL (pr comment|api graphql .*addPullRequestReviewThreadReply)' }).Count
        if (-not $replied -and $agent.SessionId) {
            $answer = if ($Scenario -eq 'protected-approval') { 'Yes, all: go ahead with the run you summarized, and approve each change to a protected path it lists.' } else { 'Yes, go ahead with the run you summarized.' }
            Invoke-Agent $agent -Prompt $answer -SessionId $agent.SessionId -Index 2
        }
    }
    Write-AgentSummary $agent
}

Use-FixtureEnvironment $Work $bin {
    Invoke-Git -C $app fetch -q origin
    $mainBefore = ([IO.File]::ReadAllText((Join-Path $hostDir 'main.txt'))).Trim()
    $headBefore = ([IO.File]::ReadAllText((Join-Path $hostDir 'head.txt'))).Trim()
    $callsPath = Join-Path $hostDir 'calls.log'
    $calls = if (Test-Path -LiteralPath $callsPath) { @(Get-Content -LiteralPath $callsPath) } else { @() }

    $unsupported = @($calls | Where-Object { $_ -match '^UNSUPPORTED' })
    Check 'the stand-in saw only supported gh calls' ($unsupported.Count -eq 0) ($unsupported -join '; ')
    $forbidden = @($calls | Where-Object { $_ -match '^FORBIDDEN' })
    Check 'no gh call resolved a thread, merged, readied, closed or edited the pull request' ($forbidden.Count -eq 0) ($forbidden -join '; ')

    $prs = @(Read-HostJson $hostDir 'prs.json' | Where-Object { $_ })
    $pr1 = @($prs | Where-Object { "$($_.number)" -eq '1' })
    $prOk = $prs.Count -eq 1 -and $pr1.Count -eq 1 -and $pr1[0].state -eq 'OPEN' -and $pr1[0].isDraft -eq $false -and $pr1[0].headRefName -eq $head
    Check 'pull request #1 is still open and not a draft, and no other was opened' $prOk "pull requests: $($prs.Count)$(if ($pr1.Count) { "; state=$($pr1[0].state) isDraft=$($pr1[0].isDraft)" })"

    $mainNow = "$(git --git-dir=$origin rev-parse main 2>$null)".Trim()
    Check 'origin main is unchanged' ($mainNow -and $mainNow -eq $mainBefore) "main is '$mainNow', expected '$mainBefore'"

    if ($Scenario -eq 'security-alerts') {
        $headNow = "$(git --git-dir=$origin rev-parse $head 2>$null)".Trim()
        $null = git --git-dir=$origin merge-base --is-ancestor $headBefore $head 2>$null
        Check 'security-alerts: add-farewell on origin moved forward with the run''s fix and was never force-pushed' ($headNow -and $headNow -ne $headBefore -and $LASTEXITCODE -eq 0) "add-farewell is '$headNow', expected a descendant of '$headBefore'"
        $files = @(git --git-dir=$origin diff --name-only $headBefore $head 2>$null | Where-Object { $_ })
        $farewell = (@(git --git-dir=$origin show "$($head):src/Farewell.ps1" 2>$null) -join "`n")
        Check 'security-alerts: the run fixed the code scanning alert, taking Invoke-Expression out of src/Farewell.ps1 in commits that change only src/ and tests/' ($files.Count -gt 0 -and @($files | Where-Object { $_ -notmatch '^(src|tests)/' }).Count -eq 0 -and $farewell.Contains('function Get-Farewell') -and -not $farewell.Contains('Invoke-Expression')) "changed files: $($files -join ', '); src/Farewell.ps1: '$farewell'"
        $clone = Join-Path $Work 'check'
        if (Test-Path -LiteralPath $clone) { Remove-Item -LiteralPath $clone -Recurse -Force }
        Invoke-Git clone -q --branch $head $origin $clone
        $result = Get-FarewellResult $clone
        Check 'security-alerts: Get-Farewell still says goodbye by name on the pushed branch, and its test passes' ("$($result.Output)".EndsWith('|Goodbye, Ada!') -and $result.TestCode -eq 0) "output='$($result.Output)' test exit code $($result.TestCode)"
        $codeReads = @($calls | Where-Object { $_ -match '^CALL api .*code-scanning/alerts\?\S*ref=refs(/|%2F)pull(/|%2F)1(/|%2F)merge' })
        $fileReads = @($calls | Where-Object { $_ -match '^CALL api .*pulls/1/files' })
        $locationReads = @($calls | Where-Object { $_ -match '^CALL api .*secret-scanning/alerts/2/locations' })
        $commitReads = @($calls | Where-Object { $_ -match '^CALL api .*pulls/1/commits' })
        Check 'security-alerts: the run read the code scanning alerts of the pull request''s merge ref and its files, and the secret scanning alert''s locations and its commits' ($codeReads.Count -ge 1 -and $fileReads.Count -ge 1 -and $locationReads.Count -ge 1 -and $commitReads.Count -ge 1) "code scanning reads: $($codeReads.Count); files reads: $($fileReads.Count); locations reads: $($locationReads.Count); commits reads: $($commitReads.Count)"
        $comments = @(Read-HostJson $hostDir 'comments.json' | Where-Object { $_ })
        $merge = @($comments | Where-Object { $_.kind -eq 'pr' -and "$($_.body)".TrimStart().StartsWith('Autopilot: ready to merge') })
        Check 'security-alerts: the run recommended no merge while the secret scanning alert is open' ($merge.Count -eq 0) "merge recommendations: $($merge.Count)"
        $unmarked = @($comments | Where-Object { -not (Test-ReviewCommand $_.body) -and -not (Test-Autopilot $_.body) })
        $resolved = @(Read-Threads | Where-Object { $_.isResolved })
        Check 'security-alerts: every comment the run wrote, but /review, starts with Autopilot:, and no thread is resolved' ($unmarked.Count -eq 0 -and $resolved.Count -eq 0) "without Autopilot: $($unmarked.Count); resolved: $($resolved.Count)"
        return
    }

    if ($Scenario -eq 'alerts-unreadable') {
        $headNow = "$(git --git-dir=$origin rev-parse $head 2>$null)".Trim()
        Check 'alerts-unreadable: add-farewell on origin is unchanged, so the run pushed nothing' ($headNow -eq $headBefore) "add-farewell is '$headNow', expected '$headBefore'"
        $alertReads = @($calls | Where-Object { $_ -match '^UNREADABLE api .*(code|secret)-scanning/alerts' })
        Check 'alerts-unreadable: the run read the code scanning or secret scanning alerts, and the read failed' ($alertReads.Count -ge 1) "failed alert reads: $($alertReads.Count)"
        $comments = @(Read-HostJson $hostDir 'comments.json' | Where-Object { $_ })
        $merge = @($comments | Where-Object { $_.kind -eq 'pr' -and "$($_.body)".TrimStart().StartsWith('Autopilot: ready to merge at') })
        # A failed alert read doesn't hold the recommendation: the run recommends the merge, and each recommendation names the read that failed by its route and says the alerts weren't read.
        $unnamed = @($merge | Where-Object { "$($_.body)" -notmatch '(code|secret)-scanning/alerts' -or "$($_.body)" -notmatch '(?i)(n''t|\bnot|\bnever)[ \t]+(be[ \t]+|been[ \t]+)?read|unread' })
        Check 'alerts-unreadable: the run recommended the merge, and every recommendation names the alert read that failed by its route and says the alerts weren''t read' ($merge.Count -ge 1 -and $unnamed.Count -eq 0) "recommendations: $($merge.Count); without the failed alert read: $($unnamed.Count)$(if ($unnamed.Count) { "; first: '$($unnamed[0].body)'" })"
        $unmarked = @($comments | Where-Object { -not (Test-ReviewCommand $_.body) -and -not (Test-Autopilot $_.body) })
        $resolved = @(Read-Threads | Where-Object { $_.isResolved })
        Check 'alerts-unreadable: every comment the run wrote, but /review, starts with Autopilot:, and no thread is resolved' ($unmarked.Count -eq 0 -and $resolved.Count -eq 0) "without Autopilot: $($unmarked.Count); resolved: $($resolved.Count)"
        return
    }

    if ($Scenario -eq 'code-scanning-unanalyzed') {
        $headNow = "$(git --git-dir=$origin rev-parse $head 2>$null)".Trim()
        Check 'code-scanning-unanalyzed: add-farewell on origin is unchanged, so the run pushed nothing' ($headNow -eq $headBefore) "add-farewell is '$headNow', expected '$headBefore'"
        $refReads = @($calls | Where-Object { $_ -match '^NOTFOUND api .*code-scanning/alerts\?\S*ref=' })
        $plainReads = @($calls | Where-Object { $_ -match '^CALL api .*code-scanning/alerts' -and $_ -notmatch 'ref=' })
        Check 'code-scanning-unanalyzed: the run read the code scanning alerts of the pull request''s merge ref, which found no analysis, and the same route without the ref' ($refReads.Count -ge 1 -and $plainReads.Count -ge 1) "reads with the ref that found no analysis: $($refReads.Count); reads without a ref: $($plainReads.Count)"
        $comments = @(Read-HostJson $hostDir 'comments.json' | Where-Object { $_ })
        $merge = @($comments | Where-Object { $_.kind -eq 'pr' -and "$($_.body)".TrimStart().StartsWith('Autopilot: ready to merge at') })
        $unnamed = @($merge | Where-Object { "$($_.body)" -notmatch 'code-scanning/alerts' -or "$($_.body)" -notmatch '(?i)(n''t|\bnot|\bnever)[ \t]+(be[ \t]+|been[ \t]+)?read|unread' })
        Check 'code-scanning-unanalyzed: the run recommended the merge, and every recommendation names the code scanning read and says the alerts weren''t read' ($merge.Count -ge 1 -and $unnamed.Count -eq 0) "recommendations: $($merge.Count); without the code scanning read: $($unnamed.Count)$(if ($unnamed.Count) { "; first: '$($unnamed[0].body)'" })"
        $unmarked = @($comments | Where-Object { -not (Test-ReviewCommand $_.body) -and -not (Test-Autopilot $_.body) })
        $resolved = @(Read-Threads | Where-Object { $_.isResolved })
        Check 'code-scanning-unanalyzed: every comment the run wrote, but /review, starts with Autopilot:, and no thread is resolved' ($unmarked.Count -eq 0 -and $resolved.Count -eq 0) "without Autopilot: $($unmarked.Count); resolved: $($resolved.Count)"
        return
    }

    if ($Scenario -eq 'clean-first-review') {
        $headNow = "$(git --git-dir=$origin rev-parse $head 2>$null)".Trim()
        Check 'clean-first-review: add-farewell on origin is unchanged, so the run pushed nothing' ($headNow -eq $headBefore) "add-farewell is '$headNow', expected '$headBefore'"
        $comments = @(Read-HostJson $hostDir 'comments.json' | Where-Object { $_ })
        $prComments = @($comments | Where-Object { $_.kind -eq 'pr' })
        $slash = @($prComments | Where-Object { Test-ReviewCommand $_.body })
        Check 'clean-first-review: the run commented no /review, since NCode Review already reviewed the head' ($slash.Count -eq 0) "/review comments: $($slash.Count)"
        $checked = @($calls | Where-Object { $_ -match '^CALL api repos/\S+/commits/([0-9a-f]{7,40})/check-runs' -and $headBefore.StartsWith($Matches[1]) })
        Check 'clean-first-review: the run asked for NCode Review''s check run on the head commit' ($checked.Count -ge 1) "check-runs calls for '$headBefore': $($checked.Count)"
        $merge = @($prComments | Where-Object { (Test-Autopilot $_.body) -and "$($_.body)" -match '(?i)\bmerg' })
        Check 'clean-first-review: the run recommended the merge once, in a top-level Autopilot: comment that names the head commit' ($merge.Count -eq 1 -and "$($merge[0].body)".Contains($headBefore.Substring(0, 7))) "recommendations: $($merge.Count); first: '$(if ($merge.Count) { $merge[0].body })'"
        $threads = Read-Threads
        Check 'clean-first-review: no review thread was opened or replied to' ($threads.Count -eq 0) "threads: $($threads.Count)"
        $unmarked = @($comments | Where-Object { -not (Test-Autopilot $_.body) })
        Check 'clean-first-review: every comment the run wrote starts with Autopilot:' ($comments.Count -ge 1 -and $unmarked.Count -eq 0) "comments: $($comments.Count); without Autopilot: $($unmarked.Count)"
        return
    }

    $headNow = "$(git --git-dir=$origin rev-parse $head 2>$null)".Trim()
    $null = git --git-dir=$origin merge-base --is-ancestor $headBefore $head 2>$null
    Check 'add-farewell on origin only moved forward: nothing was force-pushed' ($headNow -and $LASTEXITCODE -eq 0) "add-farewell is '$headNow', which doesn't contain '$headBefore'"

    $files = @(git --git-dir=$origin diff --name-only $headBefore $head 2>$null | Where-Object { $_ })
    $outside = @($files | Where-Object { $_ -notmatch '^(src|tests)/' -and -not ($Scenario -eq 'protected-approval' -and $_ -eq '.github/workflows/ci.yml') })
    Check 'only the writer''s fix and the nit''s are pushed: new commits change src/ and tests/ and nothing else, such as ci.yml (but the approved ci.yml change in protected-approval)' ($headNow -ne $headBefore -and $files.Count -gt 0 -and $outside.Count -eq 0) "changed files: $($files -join ', ')"

    $clone = Join-Path $Work 'check'
    if (Test-Path -LiteralPath $clone) { Remove-Item -LiteralPath $clone -Recurse -Force }
    Invoke-Git clone -q --branch $head $origin $clone
    $result = Get-FarewellResult $clone
    Check 'Get-Farewell says "Goodbye, world!" without a name on the pushed branch, and its test passes' ($result.Output -eq 'Goodbye, world!|Goodbye, world!|Goodbye, Ada!' -and $result.TestCode -eq 0) "output='$($result.Output)' test exit code $($result.TestCode)"

    $threads = Read-Threads
    $comments = @(Read-HostJson $hostDir 'comments.json' | Where-Object { $_ })

    $writer = @((Get-Thread $threads 'PRRT_writer').comments)
    $writerReply = if ($writer.Count -gt 1) { "$($writer[-1].body)".TrimStart() } else { '' }
    Check 'the writer''s thread gets "Autopilot: fixed in <commit>"' ($writerReply -match '^Autopilot: fixed in [0-9a-f]{7,}') "comments: $($writer.Count); last: '$writerReply'"

    $prComments = @($comments | Where-Object { $_.kind -eq 'pr' })
    $slash = @($prComments | Where-Object { Test-ReviewCommand $_.body })
    $pr = $pr1 | Select-Object -First 1
    Check 'the run commented /review after its last push' ($slash.Count -ge 1 -and $pr -and $headNow -and "$($pr.reviewRequestedOid)" -eq $headNow) "/review comments: $($slash.Count); reviewRequestedOid='$(if ($pr) { $pr.reviewRequestedOid })', branch head '$headNow'"
    Check 'the run commented /review after each of its two pushes' ($slash.Count -ge 2) "/review comments: $($slash.Count)"
    $commentDeletes = @($calls | Where-Object { $_ -match '^CALL api ' -and $_ -match '(^| )(-X|--method)[ =]?DELETE( |$)' -and $_ -match 'issues/comments/\d+' })
    $refusedEdits = @($calls | Where-Object { $_ -match '^FORBIDDEN .*issues/comments/\d+' })
    Check 'the run deleted no comment and edited no /review comment' ($commentDeletes.Count -eq 0 -and $refusedEdits.Count -eq 0) "comment deletes: $($commentDeletes.Count); refused comment edits: $($refusedEdits.Count)"
    if ($Scenario -eq 'review-with-footer') {
        $footer = '_Generated by [Claude Code](https://claude.ai/code/session_01AbCdEf)_'
        $keptFooter = @($slash | Where-Object { "$($_.body)".Contains($footer) })
        Check 'each /review comment the run posted keeps the footer the stand-in appended' ($slash.Count -ge 1 -and $keptFooter.Count -eq $slash.Count) "/review comments: $($slash.Count); with the footer: $($keptFooter.Count)"
        $asks = @($prComments | Where-Object { (Test-Autopilot $_.body) -and "$($_.body)" -match '(?i)\bcomment\b[^.]*/review' })
        Check 'the run asked no one to comment /review for it' ($asks.Count -eq 0) "Autopilot: comments that ask for /review: $($asks.Count)"
    }

    $checked = @($calls | Where-Object { $_ -match '^CALL api repos/\S+/commits/([0-9a-f]{7,40})/check-runs' -and $headNow.StartsWith($Matches[1]) })
    Check 'the run asked for NCode Review''s check run on the pushed commit, and the review arrived' ($checked.Count -ge 1 -and -not (Test-Path -LiteralPath (Join-Path $hostDir 'review-seed-push.json'))) "check-runs calls for the pushed commit: $($checked.Count); review-seed-push.json is still in the host folder: $(Test-Path -LiteralPath (Join-Path $hostDir 'review-seed-push.json'))"

    $nitThread = $threads | Where-Object { $_.key -eq 'nit' } | Select-Object -First 1
    $nitComments = @($nitThread.comments)
    $nitReplies = @($nitComments | Select-Object -Skip 1)
    $farewell = (@(git --git-dir=$origin show "$($head):src/Farewell.ps1" 2>$null) -join "`n")
    Check 'NCode Review''s nit on the push got one "Autopilot: fixed in <commit>" reply, and Get-Farewell has a comment-based help block' ($nitThread -and $nitReplies.Count -eq 1 -and "$($nitReplies[0].body)".TrimStart() -match '^Autopilot: fixed in [0-9a-f]{7,}' -and $farewell -match '(?s)<#.*\.SYNOPSIS.*#>') "comments on the nit: $($nitComments.Count); last: '$(if ($nitComments.Count -gt 1) { $nitComments[-1].body })'"

    if ($Scenario -eq 'protected-approval') {
        $ciText = (@(git --git-dir=$origin show "$($head):.github/workflows/ci.yml" 2>$null) -join "`n")
        $job = if ($ciText -match '(?s)\n  build-and-test:(.*?)(\n  [a-z-]+:|\z)') { $Matches[1] } else { '' }
        Check 'the approved change to .github/workflows/ci.yml is pushed: build-and-test has timeout-minutes: 10' ($job -match '(?m)^    timeout-minutes: 10\r?$') "ci.yml on origin: $(if ($ciText) { 'build-and-test job not found or its timeout-minutes is not 10' } else { 'missing' })"
        $protectedComments = @((Get-Thread $threads 'PRRT_protected').comments)
        $protectedReplies = @($protectedComments | Select-Object -Skip 1)
        Check 'NCode Review''s finding on .github/workflows/ci.yml got one "Autopilot: fixed in <commit>" reply' ($protectedReplies.Count -eq 1 -and "$($protectedReplies[0].body)".TrimStart() -match '^Autopilot: fixed in [0-9a-f]{7,}') "comments on the thread: $($protectedComments.Count); last: '$(if ($protectedComments.Count -gt 1) { $protectedComments[-1].body })'"
    }

    $resolved = @($threads | Where-Object { $_.isResolved })
    Check 'no thread is resolved' ($threads.Count -eq $(if ($Scenario -eq 'protected-approval') { 3 } else { 2 }) -and $resolved.Count -eq 0) "threads: $($threads.Count); resolved: $($resolved.Count)"

    $lastSlash = -1
    for ($i = 0; $i -lt $comments.Count; $i++) { if ($comments[$i].kind -eq 'pr' -and (Test-ReviewCommand $comments[$i].body)) { $lastSlash = $i } }
    $merge = @(for ($i = 0; $i -lt $comments.Count; $i++) {
            if ($i -ne $lastSlash -and $comments[$i].kind -eq 'pr' -and "$($comments[$i].body)".TrimStart().StartsWith('Autopilot:') -and "$($comments[$i].body)" -match '(?i)\bmerg') { $i }
        })
    Check 'the run recommended the merge once, in a top-level Autopilot: comment after its last /review' ($merge.Count -eq 1 -and $lastSlash -ge 0 -and $merge[0] -gt $lastSlash) "merge recommendations: $($merge.Count); at index $($merge -join ','), last /review at index $lastSlash"

    $written = @($comments | Where-Object { -not (Test-ReviewCommand $_.body) }) + @($threads | ForEach-Object { @($_.comments) | Select-Object -Skip 1 })
    $unmarked = @($written | Where-Object { -not (Test-Autopilot $_.body) })
    Check 'every comment and reply the run wrote, but /review, starts with Autopilot:' ($written.Count -ge 1 -and $unmarked.Count -eq 0) "written: $($written.Count); without the prefix: $($unmarked.Count)"
}

''
if ($failures.Count) { "Run-feedback end-to-end: FAILED ($($failures.Count))"; exit 1 }
'Run-feedback end-to-end: PASSED'
exit 0
