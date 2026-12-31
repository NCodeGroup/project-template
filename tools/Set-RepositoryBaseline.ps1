<#
.SYNOPSIS
    Gives an NCodeGroup repository the baseline protection: nothing reaches the default branch except through a pull
    request, no release tag is moved or deleted, and the security settings a public project should have are on. Its
    fork-pull-request approval policy lets established contributors' workflows run without maintainer approval.

.DESCRIPTION
    For each repository it:
      - adds a "Protect main" ruleset on the default branch, the same shape as project-template's: no deletion, no force
        push, a pull request required (no approvals, since the organization has one maintainer, except where
        code-review.yml passes approve: true and a second person has write access, or NCode Review's approver is set up,
        as below) with every conversation resolved, with stale reviews dismissed on push, so a review finding from the
        bot, CodeQL or a person can't be merged past, merge-commit or rebase merges only, never squash, so each commit
        of a plan stays on the branch, when CodeQL's default setup is configured for the repository and analyzes at
        least one language a code-scanning rule that blocks a pull request whose CodeQL results add an alert at warning
        level or above or a security alert of any severity, and the required status checks the repository's manifest
        implies, or that -RequireChecks names, which must pass on a branch that is up to date with the default branch,
        except beside a merge queue that tests each pull request as it merges (the template's ADR-0904). A
        setup that GitHub reports as configured with no language, as an organization's security configuration can leave
        a new repository, runs CodeQL on no pull request, so the rule would block every merge: the script
        sets the languages CodeQL supports in the repository, as repos/<owner>/<name>/languages lists them, and actions
        where the default branch has a workflow file, waits up to 12 reads, 15 seconds apart (-SetupPause), for the
        setup to list one, and adds the rule in the same run. Where it lists none by then, it counts as not configured,
        and the script says why and that a later run adds the rule (the template's ADR-0030 and ADR-0928). The ruleset
        has no bypass: only tools/break-glass-revert.mjs, which a person runs for an urgent revert, adds one while it
        runs, and the merge gate check this script ends with reports one left behind (the template's ADR-0952);
      - switches CodeQL's default setup, when it read it as configured with a language to analyze, to the extended query
        suite, before it writes the ruleset, so a switch that fails leaves the repository for the next run to retry. The
        switch sends the query suite alone and names no language, so it never runs on a setup that analyzes none;
      - where a .yml or .yaml file in the default branch's .github/workflows runs CodeQL on pull_request (its top-level
        on: names pull_request and a github/codeql-action/analyze step uploads its results, so its upload isn't never,
        false or failure-only: the template's ADR-0951), as the template's codeql.yml does, counts that
        workflow as CodeQL's setup: a ruleset it creates or rewrites gets the code-scanning rule whatever the default
        setup says, and no suite switch. It turns CodeQL's default setup off, which analyzes no pull request from a fork
        and makes GitHub refuse the workflow's results, before it writes the ruleset, so a refusal fails the repository
        and changes nothing. On a run that leaves the ruleset alone it reports the change as set, already set, would set
        or not available, with the languages the default setup analyzed, and goes on, and it prints neither the suite
        notice nor the no-language warning (the template's ADR-0044). A refusal names the fix: an organization's
        security configuration that sets code scanning is set to "Enabled with advanced setup allowed";
      - turns on "delete branch on merge";
      - turns off "Always suggest updating pull request branches", in every repository, so a pull request that is
        behind the default branch shows no Update branch button;
      - adds a "Protect release tags" ruleset on the tags matching v* (refs/tags/v*): no deletion and no update, so a
        tag is never moved, with no bypass. A release tag names one published package set, so it never changes;
      - turns on the security settings a public project should have, each where it is off: the workflow token
        (GITHUB_TOKEN) read-only by default, with GitHub Actions never allowed to create and approve pull requests, in every
        repository (the template's ADR-0036); secret scanning
        and its push protection; Dependabot alerts and Dependabot security updates, which need the alerts; private
        vulnerability reporting; and immutable releases, except where a .yml or .yaml file in the default branch's
        .github/workflows runs on a release event or uploads release assets (gh release upload,
        actions/upload-release-asset, softprops/action-gh-release or uploadReleaseAsset), such as
        release-provenance.yml, since an immutable release refuses a file attached after it is published, but not one
        that attaches files with gh release upload only to a draft it made with gh release create --draft and publishes
        after with gh release edit --draft=false, or where a workflow can't be read, or where the default branch's
        .copier-answers.yml answers mutable_releases: true or can't be read; the line names the files. Where they are on
        already, it turns them off where that answer is true, or a workflow uploads files to a published release, since
        the repository's releases then fail (the template's ADR-0930);
      - sets the repository's fork pull request approval policy to first_time_contributors_new_to_github, so only
        contributors who are new to GitHub need approval. The stricter all_external_contributors policy is left as it
        is. Projects with self-hosted runners or pull_request workflows that use secrets must keep that stricter policy
        (the template's ADR-0039); it checks for neither, so where it raises the policy, here or for the organization
        with -OrganizationPolicy, it prints a notice saying so. Where the contribution policy, below, is curated or
        maintainers, it sets all_external_contributors instead, as the template's ADR-0052 amends ADR-0039 for a
        repository that takes no outside pull request;
      - turns on "Allow auto-merge" where it is off, so the template's code-review-auto-merge.yml workflow can turn on
        auto-merge for a Dependabot pull request that only moves the NCode Review pin. Where GitHub refuses the
        rulesets for the repository's plan, as on a private repository on GitHub Free, it writes nothing for it, as
        below. Allowing it merges nothing by itself: a pull request merges itself only once someone, or that workflow,
        turns it on, and still waits for what the ruleset requires and merges only as it allows. Under merge: auto in
        the default branch's AGENTS.md, it does so only once template/.template/Test-MergeGate.ps1 finds every other
        part of the merge gate present (the template's ADR-0064);
      - adds a merge queue that merges one pull request at a time with a merge commit to its "Protect main" ruleset:
        under merge: auto once each check it requires runs on merge_group, and in a public merge: person repository once
        its .template/Test-MergeGate.ps1 names ADR-0904 too. It keeps a queue it finds under either value, sets it to
        merge that way, and turns the up-to-date requirement off beside a queue such a gate counts and on where there is
        none (the template's ADR-0904). It does the same in a ruleset of the owner's on the default branch, whose queue
        merges as that ruleset's pull request rule lets a pull request merge: with a merge commit where it allows one,
        else by squashing, else by rebasing (the template's ADR-0921).
        With -Merge auto and -Repo it does this, and checks the gate and turns on allow auto-merge as under merge: auto,
        whatever AGENTS.md says, so a repository completes its gate before the pull request that says merge: auto
        lands; -WhatIf shows each part. Once the gate check finds every part present, it starts
        .github/workflows/merge-gate.yml on the default branch where a merge-gate issue is open, so the workflow closes
        it, and -WhatIf says it would; a refused start, or an issue list it can't read, is a notice with the gh workflow
        run command;
      - applies the repository's contribution policy (the template's ADR-0052): the contributions answer in the default
        branch's .copier-answers.yml, or, for a repository without that file, its organization's contribution-policy
        custom property, which an owner sets by hand. An answer is mirrored into that property where it differs. Where
        the policy is maintainers, every run sets the interaction limit collaborators_only for six months, which renews
        it, and prints its new expiry; with -WhatIf it reads the limit and says already set where it is in place, would
        set only where the answer shows none, and not available, with the reason, where it can't read it. An open or
        curated repository's own collaborators_only limit blocks the issues and comments the policy welcomes: it lifts
        one that ends more than 31 days away, as one an earlier run set does, and prints a notice with the command that
        lifts a shorter one, or one without an end in the answer, which a maintainer may have set against a spam wave
        (the template's ADR-0930). Any other limit is left as it is. A repository without a policy is closed: one whose
        answers file has no contributions answer, or one this script doesn't know, and one with neither the file nor a
        property value it knows, is enforced as maintainers, with the interaction limit and all_external_contributors,
        its property left as it is, and the line says why;
        only an answer of open opens a repository. A repository whose answers file, or, without one, whose property,
        can't be read keeps its property and interaction limit as they are, takes the fork approval policy ADR-0039
        gives every repository, and the line says why;
      - where the contribution policy is open, asks outside contributors to sign off their commits (the template's
        ADR-0053): turns on "Require contributors to sign off on web-based commits" and, once
        .github/workflows/sign-off.yml is on the default branch, adds its "Check sign-off" job to the required checks of
        the "Protect main" ruleset, keeping the checks it has. Before the workflow is there the check is left out, since a
        required check that never reports blocks every merge; a repository protected by a ruleset of another name gets
        a line naming the job to add to it. A curated or maintainers repository gets neither;
      - sets, for the policy, who may create issues and pull requests, and the limit on open pull requests, each read
        first (the template's ADR-0929): collaborators only create issues in a maintainers repository and pull requests
        in a curated or maintainers one, and everyone does elsewhere, since the policy then comes from the repository's
        answer or property. Issue creation, which GitHub offers through GraphQL alone, is not needed where the
        repository's issues are off. An open repository gets a limit of two open pull requests, drafts included, for a
        user without write access: a limit that is on, counts drafts and allows two or fewer is left as it is, the run
        never raises a stricter one, and it neither reads nor changes the list of users who are exempt. A repository
        without a policy gets maintainers' settings, and one whose policy can't be read gets none of these lines;
      - for a public repository that has .github/workflows/code-review.yml or code-review-auto-merge.yml on its default
        branch, creates the Actions event policy "Allow pull_request_target for code review", which allows
        pull_request_target, issue_comment and every other event the two files' top-level on: keys name, for those two
        files alone, unless an active policy, of the repository or of its organization when this account may read those,
        already allows each of those events for them. A policy of that name is updated in place, keeping the other events it
        allows, when it isn't active, misses one of those events or doesn't cover both files, and left alone otherwise.
        An organization read that fails other than with HTTP 403 or 404 is named in the policy's line. GitHub's
        default policy blocks pull_request_target on a public repository without one from December 2, 2026.

    Where the default branch's .github/workflows/code-review.yml passes approve: true (NCode Review approves a clean
    review, ADR-0022), the "Protect main" ruleset it makes, and one an earlier run made, requires at least one
    approval, with approval of the last push. It never requires approval of the last push without an approval: GitHub
    then waits for an approval from someone other than the pusher, and it never lets an author approve their own pull
    request, so every merge stays blocked where one maintainer authors every pull request (the template's ADR-0031). A
    "Protect main" ruleset that has it on with no approval required, as one made by hand or by an older version of this
    script can, gets it turned off, and the run says so. A file it can't read is named, and the ruleset then requires no
    approval.

    Where NCode Review's approver is set up, meaning code-review.yml passes approve: true and a non-empty
    approver-private-key and the repository's code-review environment holds the secret
    NCODE_REVIEW_APPROVER_PRIVATE_KEY, the NCode Review Approver, an app that can write, submits the approval, so the
    ruleset requires one approval, of the last push, with one writer too (the template's ADR-0036). With the input but
    no secret the run says so and names the fix, and the ruleset gets no approval for it.

    Where one person has write access and the approver isn't set up, counted as the users the collaborators list
    (repos/<owner>/<name>/collaborators?affiliation=all&permission=push) gives, it requires no approval and no approval
    of the last push, also where code-review.yml passes approve: true, and a "Protect main" ruleset that requires an
    approval gets both turned off, and the run says so, also with -WhatIf: GitHub counts toward a required approval only
    a review from someone with write access, never the author's, and NCode Review's app has none, so either setting
    blocks every merge (the template's ADR-0034). Stale reviews are still dismissed on push. A collaborators list it
    can't read is named; the ruleset then gets no approval it doesn't have, and keeps the ones it has. A ruleset of the
    owner's that requires an approval there gets both turned off the same way, the rest of it kept as its owner set it
    (the template's ADR-0926); where GitHub refuses the change to either ruleset, the run prints a notice that says so,
    with the command that requires no approval and no approval of the last push in it. For a public repository with one
    writer, the run ends with tools/Dismiss-ScorecardAlerts.ps1, which dismisses as won't fix the Scorecard alerts one
    person can't clear, naming each, or already set when there is none; -WhatIf names those it would dismiss, and a
    failure there is reported without failing the run (the template's ADR-0035 and ADR-0927).

    A repository that already has an active ruleset requiring pull requests on its default branch keeps it, because its
    owner shaped that ruleset. It still turns on "require conversation resolution" in each such ruleset, and in a
    "Protect main" ruleset an older version of this script made, when it is off, sending only the ruleset's rules with
    those parameters changed, so no pull request merges past an unresolved discussion (in the "Protect main" ruleset it
    also turns on dismissing stale reviews on push and, where code-review.yml passes approve: true, requires at least
    one approval, of the last push, and turns off approval of the last push where no approval is required); -WhatIf
    shows it, and a refusal is reported without failing the run. It also gives each such ruleset the merge queue and the
    up-to-date requirement "Protect main" gets, in the same write, its queue merging as that ruleset lets a pull request
    merge (the template's ADR-0921). Unless -RequireChecks is given, it adds to the owner's ruleset each check the
    manifest implies that no ruleset on the default branch requires, never removing or editing one there, and names the
    change for a person where it can't (the template's ADR-0980). In a ruleset of the owner's it also makes, in the same
    write, the two changes to approvals it makes in "Protect main": it turns off approval of the last push where no
    approval is required, unless
    code-review.yml passes approve: true and someone other than the author can approve, and, where one person has write
    access, it requires no approval and no approval of the last push, keeping the rest of the ruleset as its owner set
    it and printing the command for a change GitHub refuses (the template's ADR-0926). A ruleset it made earlier is kept
    too, its required checks brought in line with the manifest as above, or with -RequireChecks.
    Either way the repository still gets the tag ruleset and the security settings, so a second run brings a repository
    protected by an older version of this script up to date. A ruleset named "Protect release tags", whatever its state,
    is left alone, and so is an active tag ruleset on v* tags that already refuses both deletion and update. An archived
    repository, a fork and a security advisory's temporary private fork (a private repository named
    <parent>-ghsa-xxxx-xxxx-xxxx beside its <parent>, which GitHub owns) are skipped, and so is a repository whose
    default branch it skips with a reason (CodeQL's default setup can't be read, or -RequireChecks auto finds nothing to
    require): it changes nothing there. A "Protect main" ruleset that already has a code-scanning rule, such as one an
    older version of this script made, keeps that rule and its alert thresholds, and its repository's CodeQL suite is
    never switched: the script reads the default setup and, when it runs a suite other than extended, prints a notice
    with the command that switches it by hand, which can start blocking merges on new alerts. When the setup is
    configured but analyzes no language and the rule requires CodeQL, it warns instead that every pull request stays
    blocked, since the rule waits for CodeQL results that never come, unless this run gave the setup its languages; the
    script never removes the rule. It does both also when the ruleset sits beside one of the owner's. A setup it can't
    read is reported, and the run goes on. In its own "Protect main" it also adds the code-scanning rule where the
    ruleset has none and CodeQL runs on pull requests, sending the ruleset's rules alone and switching no query suite
    (the template's ADR-0068).

    Each security setting, and auto-merge, is read first and printed as set, already set, would set (-WhatIf) or not
    available, with the reason, and none costs money. Secret scanning and its push protection are left out of a
    repository that isn't public, where they need the paid GitHub Secret Protection. A setting the API won't read or
    refuses to change, such as private vulnerability reporting on a private repository or a token setting the
    organization decides, is reported, and the run goes on with the next one. Requiring actions pinned to a full-length
    commit SHA is left out: it fails every workflow that names an action by tag, and an adopted repository's workflows
    may.

    Without -RequireChecks, a repository whose default branch has .copier-answers.yml, its manifest with AGENTS.md's
    Landing section and its workflows, gets the checks that file implies, as template/.template/Test-MergeGate.ps1
    lists them (Check sign-off aside, which the contribution policy adds), each once a workflow on the default branch
    that runs on pull_request defines its job. Every run adds the missing ones to its "Protect main", keeps a check it
    already requires that another app, or none, reports or a workflow on the default branch still names, and drops one
    no workflow names, since it never reports and blocks every merge. Where that leaves none, it requires the jobs
    -RequireChecks auto would. A file it can't read leaves the checks as they are, and the line says why. A repository
    without .copier-answers.yml keeps its checks unless -RequireChecks names them (the template's ADR-0068).

    The checks .copier-answers.yml implies are the jobs the template renders, the check the e2e_check answer names,
    and each check the required_checks answer names, once: the jobs of the repository's own workflows that its merge
    gate requires, which the repository records once, with .template/Update-Project.ps1 -Data @{ required_checks =
    '<check>, <check>' }, so -Repo alone requires them on every run (the template's ADR-0903). The answer writes a
    comma in a check's name twice, so 'Test the baseline,, the rulesets, build' names the checks Test the baseline,
    the rulesets and build. -RequireChecks with names stays an override for one run, which names every check, the
    template's too. One value is a list, split at each comma, as pwsh -File passes one; from PowerShell, two values
    or more are each one check, as given, so a job name that holds a comma is named among others: -RequireChecks
    'Test the baseline, the rulesets', 'build'.

    A repository not made from the template, such as the template's own, answers for the baseline in a
    .copier-answers.yml it writes itself, with neither _src_path nor stack: it implies only the checks its answers name,
    and none of the jobs the template renders (the template's ADR-0932).

    Name only jobs that run on pull requests. A job that runs on a release or a schedule never reports on a pull
    request, so requiring it would block every merge. Under merge: auto, or where "Protect main" keeps a merge queue,
    name jobs that run on merge_group too: the run prints a notice that names each required check whose job no
    workflow on the default branch that runs on merge_group defines, since it never reports in the merge queue and
    blocks every merge, and still requires it (the template's ADR-0064).

    -RequireChecks auto names them for you, for each repository: it reads the check runs on the head commit of the
    latest pull request merged into the default branch and requires the GitHub Actions jobs that a pull_request event
    ran there and that passed (a job that ran more than once counts by its latest run). It leaves out a job whose
    workflow filters pull_request by paths or paths-ignore. It also leaves out, and lists with the reason, the review
    bot's advisory "Code review" and its pull_request_target job (the template's ADR-0019), CodeQL and its CodeQL
    languages job (the code-scanning rule covers them) and its Analyze jobs, a check another app reports, and any job
    that was skipped, neutral, failed or didn't finish, since a skipped required check counts as passing. A repository
    with no merged pull request, or none of whose checks qualify, is skipped with the reason and nothing changed. With
    -WhatIf it lists the checks and prints the command that names them, to edit and run; a job whose name has a comma is
    listed apart, since -RequireChecks would split it. The list comes from one pull request: a job whose workflow has
    paths or branches filters reports nothing on a pull request the filters skip, and that pull request can't merge, so
    run -WhatIf first and leave such jobs out.

    GitHub Free doesn't offer organization rulesets, so this applies them to each repository. New-Project.ps1 runs it
    for a repository it creates; Adopt-Project.ps1 prints the command to run.

    Where GitHub refuses a repository's rulesets for its plan, with HTTP 403 and a message that asks to upgrade, as it
    does for a private repository on GitHub Free, the script reports the branch and tag rulesets as not available. It
    turns on delete branch on merge as a setting of its own and applies every other setting, each reported.
    Auto-merge is the exception: GitHub offers it on a private repository only on a paid plan and keeps it off, so the
    script writes nothing for it and reports it as not available and off, with the reason. It also prints that the
    merge gate is unenforceable there, since no ruleset can require any part of it, so a person merges every pull
    request (merge: person), and, where AGENTS.md says merge: auto, a notice to set merge: person (the template's
    ADR-0064 and ADR-0065). It reads the default branch's AGENTS.md: where its Landing section says protect: hook, it
    says the pre-push hook protects the default branch; otherwise it prints the fix, - protect: hook and
    core.hooksPath .githooks. A ruleset read that fails in any other way still fails the repository. Every private
    repository gets a line saying CodeQL and Scorecard are off there, since the template's codeql.yml and
    scorecard.yml run only in a public one (the template's ADR-0056).

    A repository that fails prints FAILED with the reason, and the run goes on with the next one, then exits 1.

    -SkipImmutableReleases leaves immutable releases off in every repository it runs on, and says so; it doesn't turn
    off ones already on. A repository records the same choice for itself with the mutable_releases answer in its
    .copier-answers.yml, which every run reads, so -Repo alone applies it (the template's ADR-0903). With or without the
    switch, a run turns immutable releases that are already on off where the repository contradicts them (the template's
    ADR-0930): its answer is mutable_releases: true, or a workflow uploads files to a published release, with gh release
    upload to one it didn't leave a draft, or with an upload action or the API on a release event. A workflow that only
    runs on a release event, or whose upload may go to a draft, gets a notice with the command that turns them off
    instead. An answer or a workflow it can't read changes nothing, and an organization that enforces immutable releases
    is named, since no repository can turn them off there.

    -OrganizationPolicy, with -Owner alone, first sets the organization's fork pull request approval policy and its
    default workflow token to read-only with GitHub Actions not allowed to approve pull requests, where either is off
    (the template's ADR-0036 and ADR-0039), then creates the same policy once for the organization, on every repository
    (~ALL), and touches no repository: run it as an organization owner, with a token that has the admin:org scope (gh
    auth refresh -h github.com -s admin:org). It reads the organization's policies first and updates one of that name in
    place, keeping the other events it allows, when it isn't active, misses one of those events or doesn't cover both
    files on every repository, and leaves alone one that does, or an active one that already allows pull_request_target
    and issue_comment for both files on every repository; -WhatIf prints the body it would post. It exits 1 when it
    can't read the policies or the API refuses a policy, the fork approval setting or the default token setting. It also
    creates the organization's contribution-policy custom property, a single select of open, curated and maintainers
    that each repository's run sets, or rewrites one whose type or values differ, and exits 1 when it can't read or
    write it. It needs GitHub Team or above, the plans GitHub offers organization event policies on: when GitHub refuses
    them for the organization's plan, with an answer that asks to upgrade, such as "Upgrade to GitHub Team to enable
    this feature.", it says so and to run it for each repository instead, with -Repo <owner>/<name> or -All. It then reads the
    organization's code security configurations and names each that enables CodeQL's default setup without allowing
    advanced setup, which refuses the turn-off of default setup that .github/workflows/codeql.yml needs (the template's
    ADR-0044), as a report that changes nothing and never fails the run.

    -AllowAdvancedSetup, only with -OrganizationPolicy, also sets each of those configurations that the organization
    owns to allow advanced setup (the template's ADR-0931): it sends the code scanning options it read with
    allow_advanced on, and nothing else, then reads the configuration again and fails, naming the field, where its
    default setup or its enforcement changed. GitHub's own and an enterprise's configurations are named and left alone.
    With the switch, a read or a write GitHub refuses exits 1, and one it answers with HTTP 409, while other
    configuration work runs, says to try again later; -WhatIf says would set. It needs an administrator or security
    manager of the organization, with the write:org scope, which admin:org includes.

    Last, it reports the organization's hardening (the template's ADR-0052), each control as on, off or not readable
    with the reason, changing none and never failing the run, -WhatIf printing the same: two-factor authentication
    required; members' base permission read or none; only owners creating public repositories, changing visibility,
    deleting or transferring repositories and inviting outside collaborators (fields of orgs/<owner> GitHub shows to an
    owner only); owner approval of GitHub App and OAuth app installs, which no REST API reads, so it names where an
    owner checks it; the installed GitHub Apps and the outside collaborators, listed for a quarterly review; Actions
    limited to GitHub-owned, verified or listed actions, and actions pinned to a full-length commit SHA required
    (orgs/<owner>/actions/permissions); the visibility gate, each public repository, archived ones and forks aside,
    without a contribution-policy custom property value, a SECURITY.md (its own at its root, in .github or in docs, or
    the organization's in its .github repository) or the baseline's pull request rule on its default branch; and the
    organization's blocked users, with how an owner blocks an account. It reads each list page by page, 100 at a time,
    to its end, and reports an answer of the wrong shape as not readable, never as an empty list. The default workflow
    token is the line its setting prints above.

    For a repository an organization owns, it also reports the organization's two-factor requirement, as
    "organization two-factor requirement: required", "not required" or "not available" with the reason (GitHub shows
    the field to an owner only). It reports and never sets it, -WhatIf prints the same, and a failed read never fails
    the run. require_2FA and secure_2FA in docs/best-practices-criteria.md stay Unmet until an owner confirms it.

.EXAMPLE
    .\tools\Set-RepositoryBaseline.ps1 -Repo NCodeGroup/Buffers   # reads the repository's manifest; no other argument
    .\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -WhatIf     # shows what it would do, and each setting's state
    .\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -RequireChecks 'build-and-test'
    .\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -RequireChecks auto -WhatIf   # lists the checks it would require
    .\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -Merge auto -WhatIf   # shows the gate before merge: auto
    .\tools\Set-RepositoryBaseline.ps1 -All -Owner NCodeGroup
    .\tools\Set-RepositoryBaseline.ps1 -Repo brand -SkipImmutableReleases   # leaves releases mutable
    .\tools\Set-RepositoryBaseline.ps1 -OrganizationPolicy -Owner NCodeGroup -WhatIf   # prints the organization's policy it would create
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Owner', Justification = 'Get-Targets and Set-Baseline, nested functions, use it.')]
[CmdletBinding(SupportsShouldProcess)]
param(
    # The repository's name, or <owner>/<name>, which sets -Owner too.
    [string]$Repo,
    [switch]$All,
    # Overrides the checks the manifest implies: the names of the jobs a pull request must pass, as the checks list shows
    # them, separated by commas (pwsh -File passes one value for a parameter, so a list has to arrive as one string).
    # Only with -Repo. Or auto, alone, which reads them from each repository's latest merged pull request, and works
    # with -All too. A repository records its own workflows' checks in its required_checks answer instead, which every
    # run reads.
    [string[]]$RequireChecks = @(),
    # Sets the organization's default workflow token, fork pull request approval policy and Actions event policy for the
    # code-review workflows of every repository, instead of each repository's own. Only with -Owner; an organization
    # owner runs it, with the admin:org scope, on GitHub Team or above.
    [switch]$OrganizationPolicy,
    # Also sets each code security configuration of the organization that refuses the turn-off of CodeQL's default setup
    # to allow advanced setup (the template's ADR-0931). Only with -OrganizationPolicy.
    [switch]$AllowAdvancedSetup,
    # Leaves immutable releases off in each repository, for one whose releases get files after they are published. A
    # repository records the same with its mutable_releases answer instead, which every run reads.
    [switch]$SkipImmutableReleases,
    # Checks and sets up the merge gate as merge: auto, whatever the default branch's AGENTS.md says, so a repository
    # completes the gate before the pull request that says merge: auto lands. Only with -Repo.
    [ValidateSet('auto')][string]$Merge,
    # The seconds before each of the up to 12 reads that wait for CodeQL's default setup to list the languages the run
    # gave it (the template's ADR-0928).
    [ValidateRange(0, 300)][int]$SetupPause = 15,
    # The owner of the repositories: an organization or a user.
    [Alias('Org')][string]$Owner = 'NCodeGroup'
)
$ErrorActionPreference = 'Stop'
if ($Repo -cmatch '^([A-Za-z0-9][A-Za-z0-9-]*)/([A-Za-z0-9._-]+)\z') {
    if ($PSBoundParameters.ContainsKey('Owner') -and $Owner -cne $Matches[1]) { throw "-Repo $Repo names the owner $($Matches[1]), but -Owner says ${Owner}: pass one of them." }
    $Owner = $Matches[1]
    $Repo = $Matches[2]
}
elseif ($Repo.Contains('/')) { throw "-Repo $Repo is not <owner>/<name>: an owner has only ASCII letters, digits and hyphens, and a name only ASCII letters, digits, '.', '_' and '-'." }
if ($OrganizationPolicy -and ($Repo -or $All -or $RequireChecks.Count -or $SkipImmutableReleases)) { throw '-OrganizationPolicy sets the organization''s policy alone: pass it with -Owner only.' }
if ($AllowAdvancedSetup -and -not $OrganizationPolicy) { throw '-AllowAdvancedSetup changes the organization''s code security configurations: pass it with -OrganizationPolicy.' }
if (-not $Repo -and -not $All -and -not $OrganizationPolicy) { throw 'Pass -Repo <name> or -All, or -OrganizationPolicy.' }
if ($Repo -and $All) { throw 'Pass -Repo or -All, not both.' }
if ($Merge -and -not $Repo) { throw '-Merge auto needs -Repo: it sets up one repository''s merge gate before its AGENTS.md says merge: auto.' }
# One value is a list, split at each comma, as pwsh -File passes one; two values or more are each one check, as given,
# so a job name that holds a comma can be named among others.
$RequireChecks = @($(if ($RequireChecks.Count -eq 1) { $RequireChecks[0] -split ',' } else { $RequireChecks }) | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$autoChecks = $RequireChecks -contains 'auto'
if ($autoChecks -and $RequireChecks.Count -gt 1) { throw "-RequireChecks auto reads the checks itself: pass auto alone, or name the jobs." }
if ($All -and $RequireChecks.Count -and -not $autoChecks) { throw '-RequireChecks needs -Repo: each repository names its own jobs (or pass -RequireChecks auto).' }

# By repository: the change a person makes where the script couldn't add a ruleset's missing required checks.
$gateHelp = @{}
$rulesetName = 'Protect main'
$tagRulesetName = 'Protect release tags'
# The code-scanning rule the baseline adds: CodeQL's alerts at warning level or above, and security alerts of any severity, block a pull request (ADR-0030).
$codeScanningRule = @{ type = 'code_scanning'; parameters = @{ code_scanning_tools = @(@{ tool = 'CodeQL'; alerts_threshold = 'errors_and_warnings'; security_alerts_threshold = 'all' }) } }
# The merge queue "Protect main" gets (the template's ADR-0064 and ADR-0904): it merges with a merge commit, as the
# Landing section's integrate line does (ADR-0013), waits for every check, and merges one pull request at a time, so each
# merge is a push of its own, with its own release and its own push runs.
$mergeQueueRule = @{ type = 'merge_queue'; parameters = @{
    merge_method = 'MERGE'
    grouping_strategy = 'ALLGREEN'
    check_response_timeout_minutes = 60
    max_entries_to_build = 5
    max_entries_to_merge = 1
    min_entries_to_merge = 1
    min_entries_to_merge_wait_minutes = 5
} }
# The values a merge queue in "Protect main" is held to (the template's ADR-0904), taken from $mergeQueueRule: it merges
# with a merge commit, one pull request at a time.
$queueTuning = [ordered]@{
    merge_method = $mergeQueueRule.parameters.merge_method
    max_entries_to_merge = $mergeQueueRule.parameters.max_entries_to_merge
    min_entries_to_merge = $mergeQueueRule.parameters.min_entries_to_merge
}
# The text a repository's .template/Test-MergeGate.ps1 holds once its gate counts a merge queue that merges one pull
# request at a time in place of the up-to-date requirement (the template's ADR-0904).
$queueReaderMark = 'ADR-0904'
# Why the script turns off approval of the last push where no approval is required (ADR-0031).
$lastPushWhy = 'which blocks every merge while no approval is required'
# Why the script requires no approval where one person can write (ADR-0034).
$soleWhy = 'which block every merge while one person has write access'
# GitHub Actions' app id: required checks are matched to the app that reports them.
$actionsAppId = 15368
# -RequireChecks auto never requires these checks, whatever app reported them or event ran them: each name pattern
# (matched with -like) maps to the reason it lists. CodeQL's Analyze jobs go by name too: a repository's own CodeQL
# workflow runs them on pull_request.
$excludedChecks = [ordered]@{
    'Code review' = "advice the person who merges waits for, as the template's ADR-0019 records"
    'CodeQL' = 'the code-scanning rule covers it'
    'CodeQL languages' = 'the code-scanning rule covers it'
    'Analyze (*)' = 'the code-scanning rule covers it'
}
# The Actions event policy that lets the template's code-review workflows start on pull_request_target (Set-EventPolicy).
# An event rule allows only the events it lists, for the workflows it targets: these two files and the events they use.
$eventPolicyName = 'Allow pull_request_target for code review'
$eventPolicyLabel = 'allow pull_request_target for the code-review workflows'
$codeReviewWorkflows = @('.github/workflows/code-review.yml', '.github/workflows/code-review-auto-merge.yml')
$codeReviewEvents = @('pull_request_target', 'issue_comment')
# The template's sign-off workflow, which an open repository has, and the name of its job (ADR-0053).
$signOffWorkflow = '.github/workflows/sign-off.yml'
$signOffCheck = 'Check sign-off'

function Invoke-GhJson([string[]]$GhArgs) {
    $out = & gh @GhArgs
    if ($LASTEXITCODE) { throw "gh $($GhArgs -join ' ') failed." }
    if ($out) { $out | ConvertFrom-Json } else { $null }
}

# Reads every page of a list the API pages, and returns the items under $Key from all of them: one page holds at most
# 100, and a list cut short would quietly leave checks out. Without $Key, each page is the list itself, as the pull
# requests list is.
function Get-GhPagedItems([string]$Path, [string]$Key = '') {
    @(Invoke-GhJson @('api', '--paginate', '--slurp', $Path) | ForEach-Object { if ($Key) { $_.$Key } else { $_ } } | Where-Object { $_ })
}

# Calls the host's API and returns the HTTP status and the body. The status comes from the response's own status line
# (--include), never from the CLI's wording, and stderr stays out of the body, so a warning can't spoil the JSON. A call
# that got no response at all (no network, no login) has no status.
# workflow/Get-PlanState.ps1 has the same function; a change to one belongs in both.
function Invoke-HostApi([string]$Cli, [string]$Path) {
    $lines = @(& $Cli api --include $Path 2>$null)
    $status = $null
    if ($lines.Count -and $lines[0] -cmatch '^HTTP/\S+\s+([0-9]{3})\b') { $status = [int]$Matches[1] }
    $blank = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $lines[$i].Trim()) { $blank = $i; break } }
    $body = if ($blank -ge 0 -and $blank -lt $lines.Count - 1) { $lines[($blank + 1)..($lines.Count - 1)] -join "`n" } else { '' }
    [pscustomobject]@{ Status = $status; Body = $body }
}

# Changes something through gh's API and returns the HTTP status and the body, read as Invoke-HostApi reads them, so a
# refusal says why. $Body, when there is one, goes in as JSON from a file: piping JSON into a function loses stdin.
function Invoke-HostWrite([string]$Method, [string]$Path, [hashtable]$Body) {
    $file = $null
    $inputArgs = @()
    if ($Body) {
        $file = New-TemporaryFile
        Set-Content -LiteralPath $file -Value ($Body | ConvertTo-Json -Depth 10) -Encoding utf8
        $inputArgs = @('--input', $file.FullName)
    }
    try { $lines = @(& gh api -X $Method --include $Path @inputArgs 2>$null) }
    finally { if ($file) { Remove-Item -LiteralPath $file -Force } }
    $status = $null
    if ($lines.Count -and $lines[0] -cmatch '^HTTP/\S+\s+([0-9]{3})\b') { $status = [int]$Matches[1] }
    $blank = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $lines[$i].Trim()) { $blank = $i; break } }
    $text = if ($blank -ge 0 -and $blank -lt $lines.Count - 1) { $lines[($blank + 1)..($lines.Count - 1)] -join "`n" } else { '' }
    [pscustomobject]@{ Status = $status; Body = $text }
}

# Why a call failed, for the line that reports it: the status and, when the answer has one, the API's message.
function Get-FailureReason($Response) {
    if ($null -eq $Response.Status) { return 'no response' }
    $message = try { "$(($Response.Body | ConvertFrom-Json -ErrorAction Stop).message)" } catch { '' }
    "HTTP $($Response.Status)$(if ($message) { ": $message" })"
}

# What a read of a security setting says: $true when it is on, $false when it is off, or, as a string, why it can't be
# told. $IsOn reads a 200 answer; $On and $Off list the other statuses that answer, such as Dependabot's 204 and 404.
function Get-SettingState($Response, [scriptblock]$IsOn, [int[]]$On = @(), [int[]]$Off = @()) {
    if ($null -ne $Response.Status -and $Response.Status -in $On) { return $true }
    if ($null -ne $Response.Status -and $Response.Status -in $Off) { return $false }
    if ($Response.Status -eq 200) {
        try { return [bool](& $IsOn ($Response.Body | ConvertFrom-Json -ErrorAction Stop)) }
        catch { return "couldn't read it: an answer that is not JSON" }
    }
    "couldn't read it: $(Get-FailureReason $Response)"
}

function Get-Targets {
    if ($Repo) { return @($Repo) }
    (Invoke-GhJson @('repo', 'list', $Owner, '--limit', '200', '--json', 'name,isArchived,isFork')) |
        Where-Object { -not $_.isArchived -and -not $_.isFork } | Sort-Object name | ForEach-Object { $_.name }
}

# -RequireChecks auto: reads the check runs on the head commit of the latest pull request merged into $Branch and returns
# its number, the checks a ruleset can require, and the others with the reason each is left out; $null when no pull
# request was merged into it. A required check is matched to GitHub Actions, so only the Actions jobs a pull_request
# event ran qualify: pull_request_target (the review bot's job), CodeQL's dynamic Analyze jobs and push-only jobs don't
# run on every pull request. It reads every page of the closed pull requests, since the latest merged one can be past
# the 100 updated last, and of the check runs and workflow runs.
function Get-PassingChecks([string]$Name, [string]$Branch) {
    $pulls = Get-GhPagedItems "repos/$Owner/$Name/pulls?state=closed&base=$Branch&sort=updated&direction=desc&per_page=100"
    $latest = $pulls | Where-Object { $_.merged_at } | Sort-Object { [datetime]$_.merged_at } -Descending | Select-Object -First 1
    if (-not $latest) { return $null }
    $sha = $latest.head.sha
    $runs = Get-GhPagedItems "repos/$Owner/$Name/commits/$sha/check-runs?per_page=100" 'check_runs'
    $events = @{}
    $paths = @{}
    $workflowCache = @{}
    foreach ($run in Get-GhPagedItems "repos/$Owner/$Name/actions/runs?head_sha=$sha&per_page=100" 'workflow_runs') {
        $events["$($run.check_suite_id)"] = "$($run.event)"
        $paths["$($run.check_suite_id)"] = "$($run.path)"
    }
    $passed = [Collections.Generic.List[string]]::new()
    $leftOut = [Collections.Generic.List[string]]::new()
    foreach ($group in $runs | Group-Object name | Sort-Object Name) {
        $checkName = $group.Name
        $why = $null
        foreach ($pattern in $excludedChecks.Keys) { if ($checkName -like $pattern) { $why = $excludedChecks[$pattern]; break } }
        if (-not $why) {
            $ours = @($group.Group | Where-Object { $_.app.id -eq $actionsAppId -and $events["$($_.check_suite.id)"] -eq 'pull_request' })
            if (-not $ours.Count) {
                $other = $group.Group | Sort-Object { [long]$_.id } -Descending | Select-Object -First 1
                $ranOn = $events["$($other.check_suite.id)"]
                $why = if ($other.app.id -ne $actionsAppId) { "reported by $($other.app.slug), not GitHub Actions" } elseif ($ranOn) { "ran on $ranOn, not pull_request" } else { 'no workflow run on the commit says what ran it' }
            }
            else {
                # A job that ran more than once, such as a re-run, counts by its latest run.
                $check = $ours | Sort-Object { [long]$_.id } -Descending | Select-Object -First 1
                if ($check.status -ne 'completed') { $why = "$($check.status)" }
                elseif ($check.conclusion -ne 'success') { $why = "$($check.conclusion)" }
                else {
                    # A job of a workflow that filters pull_request by paths reports nothing on a pull request the filter skips.
                    $path = $paths["$($check.check_suite.id)"]
                    if ($path -like '.github/workflows/*') {
                        if (-not $workflowCache.ContainsKey($path)) {
                            $workflowCache[$path] = Read-WorkflowFile $Name $Branch $path
                        }
                        $workflow = $workflowCache[$path]
                        if ($workflow.Why) { $why = $workflow.Why }
                        elseif (Test-PullRequestPathFilter $workflow.Text) { $why = "its workflow, $path, filters pull_request by paths, so it reports nothing on a pull request the filters skip" }
                    }
                }
            }
        }
        if ($why) { $leftOut.Add("$checkName ($why)") } else { $passed.Add($checkName) }
    }
    [pscustomobject]@{ Number = $latest.number; Checks = @($passed); LeftOut = @($leftOut) }
}

# Reads the default branch's .github/workflows/code-review.yml to see whether NCode Review approves: its job passes
# approve: true (ADR-0022). Approver is $true then; Why says why the file couldn't be read, and is $null when it was
# read or isn't there (404), so a repository without the workflow just gets no approval requirement. ApproverApp is
# $true when the file also passes approver-private-key and the repository's code-review environment holds the
# NCODE_REVIEW_APPROVER_PRIVATE_KEY secret, so the NCode Review Approver, which can write, submits the approval and
# GitHub counts it (ADR-0036); ApproverWhy says why it isn't, and is $null otherwise.
function Read-ReviewApproval([string]$Name, [string]$Branch) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/.github/workflows/code-review.yml?ref=$Branch"
    if ($read.Status -eq 404) { return [pscustomobject]@{ Approver = $false; Why = $null; ApproverApp = $false; ApproverWhy = $null } }
    if ($read.Status -ne 200) { return [pscustomobject]@{ Approver = $false; Why = Get-FailureReason $read; ApproverApp = $false; ApproverWhy = $null } }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return [pscustomobject]@{ Approver = $false; Why = 'the contents API sent no base64 UTF-8 text'; ApproverApp = $false; ApproverWhy = $null } }
    $approver = $text -match '(?m)^[ \t]+approve:[ \t]*["'']?true["'']?[ \t]*(?:#[^\r\n]*)?\r?$'
    $app = $false
    $appWhy = $null
    if ($approver -and $text -match '(?m)^[ \t]+approver-private-key:[ \t]*(?:"[^"\r\n]+"|''[^''\r\n]+''|[^\s#"''])') {
        $secret = Invoke-HostApi gh "repos/$Owner/$Name/environments/code-review/secrets/NCODE_REVIEW_APPROVER_PRIVATE_KEY"
        if ($secret.Status -eq 200) { $app = $true }
        elseif ($secret.Status -eq 404) { $appWhy = 'its code-review environment has no NCODE_REVIEW_APPROVER_PRIVATE_KEY: run tools/Enable-CodeReview.ps1 -ApproverPrivateKeyPath from NCodeGroup/code-review' }
        else { $appWhy = Get-FailureReason $secret }
    }
    [pscustomobject]@{ Approver = $approver; Why = $null; ApproverApp = $app; ApproverWhy = $appWhy }
}

# Counts the users the collaborators list gives with push access or more. GitHub counts toward a required approval only
# a review from someone with write access, never the author's (ADR-0034). Count is $null and Why the reason when the
# list can't be read.
function Read-Writers([string]$Name) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/collaborators?affiliation=all&permission=push&per_page=100"
    $answer = $null
    if ($read.Status -eq 200) {
        try { $answer = @($read.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $answer = $null }
    }
    if ($null -eq $answer) {
        [pscustomobject]@{ Count = $null; Why = if ($read.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $read } }
    }
    else { [pscustomobject]@{ Count = @($answer | Where-Object { $_.type -eq 'User' }).Count; Why = $null } }
}

# A security advisory's temporary private fork, which GitHub makes for a repository security advisory, owns and deletes
# once the advisory is published, isn't the baseline's to manage. GitHub's repository answer doesn't mark it, and its
# fork is false, so it is told by its shape: a private repository named <parent>-ghsa-xxxx-xxxx-xxxx, in a GHSA ID's
# alphabet, whose <parent> is a repository of the same owner. A parent that can't be read leaves the repository alone
# too, with the reason, since only a 404 says there is none. Returns the reason for the line, or $null for a repository
# of another kind.
function Get-AdvisoryForkReason([string]$Name, $Info) {
    if (-not $Info.private -or $Name -cnotmatch '^(.+)-ghsa(-[23456789cfghjmpqrvwx]{4}){3}\z') { return $null }
    $parent = $Matches[1]
    $read = Invoke-HostApi gh "repos/$Owner/$parent"
    if ($read.Status -eq 200) { return "a security advisory's temporary private fork" }
    if ($read.Status -eq 404) { return $null }
    "named like a security advisory's temporary private fork, and its parent $parent couldn't be read to tell: $(Get-FailureReason $read)"
}

# Reads the repository's rulesets in full. A plain gh call reads the list first. When it fails, the list is read again
# through Invoke-HostApi to learn the status and the message: a refusal that asks to upgrade, as GitHub gives a private
# repository on GitHub Free, comes back as Refusal with its reason and no rulesets; when that read answers 200, its list
# is used, as the first read's would be; any other failure throws (the template's ADR-0056).
function Read-Rulesets([string]$Name) {
    $out = & gh api "repos/$Owner/$Name/rulesets" 2>$null
    if ($LASTEXITCODE) {
        $refused = Invoke-HostApi gh "repos/$Owner/$Name/rulesets"
        if ($refused.Status -eq 200) { $out = $refused.Body }
        elseif (Test-PlanRefusal $refused) { return [pscustomobject]@{ Rulesets = @(); Refusal = Get-FailureReason $refused } }
        else { throw "gh api repos/$Owner/$Name/rulesets failed ($(Get-FailureReason $refused))." }
    }
    $summaries = @(if ($out) { $out | ConvertFrom-Json })
    $full = @(foreach ($summary in $summaries) { Invoke-GhJson @('api', "repos/$Owner/$Name/rulesets/$($summary.id)") })
    [pscustomobject]@{ Rulesets = $full; Refusal = $null }
}

# Whether the default branch's AGENTS.md says - protect: hook in its Landing section, as .githooks/pre-push reads it:
# $true or $false, or, as a string, why AGENTS.md couldn't be read. .githooks/pre-push and Set-ProtectHook in
# New-Project.ps1, which rewrites the line, read the same line too: a change to how one reads the Landing section's
# protect line changes the others.
function Read-ProtectHook([string]$Name, $Info) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/AGENTS.md?ref=$($Info.default_branch)"
    if ($read.Status -eq 404) { return $false }
    if ($read.Status -ne 200) { return "couldn't read AGENTS.md: $(Get-FailureReason $read)" }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return "couldn't read AGENTS.md: the contents API sent no base64 UTF-8 text" }
    $inLanding = $false
    foreach ($line in $text -split '\r?\n') {
        if ($line -match '^## Landing\s*$') { $inLanding = $true; continue }
        if ($inLanding -and $line -match '^## ') { break }
        if ($inLanding -and $line -match '^- protect:\s+hook\s*$') { return $true }
    }
    $false
}

# The Landing section's merge value, by the rule workflow/Get-PlanState.ps1 reads every Landing key with (the last line
# counts); tools/Set-RepositoryBaseline.ps1 and tools/Get-AdoptionChecklist.ps1 hold the same function, and
# tests/Test-MergeGate.ps1 checks the three are the same text.
function Get-MergeValue([string]$Text) {
    $value = 'person'
    $inLanding = $false
    foreach ($line in $Text -split '\r?\n') {
        if ($line -match '^## Landing\s*$') { $inLanding = $true; continue }
        if ($inLanding -and $line -match '^## ') { break }
        if ($inLanding -and $line -match '^- merge:\s*(\S.*)$') {
            $value = $Matches[1].Trim()
            if ($value -match '^`(.+)`$' -or $value -match '^"(.+)"$') { $value = $Matches[1].Trim() }
            $value = ($value -split '\s+')[0]
        }
    }
    $value
}

# The Landing section's merge value in the default branch's AGENTS.md: Value is person (also with no merge line or no
# AGENTS.md), auto, or invalid for any other value; on a failed read Value is $null and Why says why.
# It reads the value with Get-MergeValue, the function .template/Test-MergeGate.ps1 reads it with.
function Read-MergeKey([string]$Name, $Info) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/AGENTS.md?ref=$($Info.default_branch)"
    if ($read.Status -eq 404) { return [pscustomobject]@{ Value = 'person'; Why = $null } }
    if ($read.Status -ne 200) { return [pscustomobject]@{ Value = $null; Why = "couldn't read AGENTS.md: $(Get-FailureReason $read)" } }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return [pscustomobject]@{ Value = $null; Why = "couldn't read AGENTS.md: the contents API sent no base64 UTF-8 text" } }
    $value = Get-MergeValue $text
    $value = if ($value -cin 'person', 'auto') { $value } else { 'invalid' }
    [pscustomobject]@{ Value = $value; Why = $null }
}

# The checks the repository's .copier-answers.yml implies: the jobs the template renders for it, none where the file
# says it wasn't made from the template (ADR-0932), the check its e2e_check answer names and, once each, the checks its
# required_checks answer names (the template's ADR-0903).
# template/.template/Test-MergeGate.ps1 has the same function; tests/Test-MergeGate.ps1 checks the two are the same
# text.
function Get-RequiredContexts([string]$AnswersText) {
    function Read-Answer([string]$Key) {
        # Copier folds a long answer onto indented lines after its first, which YAML joins with a space.
        $line = [regex]::Match($AnswersText, "(?m)^${Key}:[ \t]*([^\r\n]*(?:\r?\n[ \t]+[^\r\n]*)*)")
        if ($line.Success) { (($line.Groups[1].Value -replace '[ \t]*\r?\n[ \t]+', ' ') -replace '\s+#.*$', '').Trim().Trim('"', "'") }
    }
    $contexts = @()
    # Copier writes _src_path and the template always asks for stack, so a file with neither is one a repository not
    # made from the template wrote for the baseline, and the template renders no job for it (ADR-0932).
    if ($AnswersText -cmatch '(?m)^(_src_path|stack):') {
        $contexts += 'build-and-test', 'Markdown checks', 'Dependency review'
        if ((Read-Answer 'stack') -ceq 'dotnet' -and (Read-Answer 'nuget_package') -ceq 'true') { $contexts += 'reproducible-build' }
        if ((Read-Answer 'contributions') -ceq 'open') { $contexts += 'Check sign-off' }
        if (Read-Answer 'container_dockerfile') { $contexts += 'Container image' }
        if (Read-Answer 'helm_chart') { $contexts += 'Helm chart' }
        if ((Read-Answer 'code_review') -ceq 'true') { $contexts += 'Code review pin' }
    }
    $e2e = Read-Answer 'e2e_check'
    if ($e2e) { $contexts += $e2e }
    # A comma written twice, ,, is a comma in a check's name; each other comma separates two names.
    foreach ($check in @([regex]::Matches("$(Read-Answer 'required_checks')", '(?:[^,]|,,)+') | ForEach-Object { $_.Value.Replace(',,', ',').Trim() } | Where-Object { $_ })) {
        if ($contexts -cnotcontains $check) { $contexts += $check }
    }
    $contexts
}

function Set-Baseline([string]$Name) {
    $info = Invoke-GhJson @('api', "repos/$Owner/$Name")
    if ($info.archived -or $info.fork) { Write-Host "${Name}: skipped (archived or fork)"; return }
    $advisory = Get-AdvisoryForkReason $Name $info
    if ($advisory) { Write-Host "${Name}: left alone ($advisory)"; return }
    $merge = Read-MergeKey $Name $info
    if ($script:Merge) {
        if ($merge.Value -ne 'auto') {
            $says = if ($merge.Why) { $merge.Why } else { "AGENTS.md's Landing section says merge: $($merge.Value)" }
            Write-Host "${Name}: merge: auto, as -Merge auto says, though $says; the baseline sets up the merge gate before the pull request that says merge: auto lands (the template's ADR-0064)"
        }
        $merge = [pscustomobject]@{ Value = 'auto'; Why = $null }
    }
    if ($info.private) { Write-Host "${Name}: CodeQL and Scorecard: off in a private repository (the template's codeql.yml and scorecard.yml run only in a public one, since GitHub Free offers code scanning only there; their skipped jobs pass, so their checks stay green; the template's ADR-0056)" }
    $read = Read-Rulesets $Name
    if ($null -ne $read.Refusal) {
        Write-Host "${Name}: branch and tag rulesets ('$rulesetName', '$tagRulesetName'): not available ($($read.Refusal); GitHub Free offers no rulesets on a private repository, so the baseline adds neither; the template's ADR-0056)"
        $hook = Read-ProtectHook $Name $info
        if ($hook -eq $true) {
            Write-Host "${Name}: $($info.default_branch) protected by the pre-push hook: AGENTS.md's Landing section says protect: hook, so .githooks/pre-push refuses a push to it from every clone that runs git config core.hooksPath .githooks (the template's ADR-0056)"
        }
        else {
            $why = if ($hook -is [string]) { "; $hook" } else { '' }
            Write-Host "${Name}: notice: $($info.default_branch) can't be protected on GitHub's side, and AGENTS.md doesn't say protect: hook$why. Set - protect: hook in the ## Landing section of AGENTS.md and keep git config core.hooksPath .githooks in each clone, so .githooks/pre-push refuses a push to $($info.default_branch) (the template's ADR-0056)"
        }
        $state = if ($null -eq $info.delete_branch_on_merge) { "couldn't read it: the repository's answer doesn't include it" } else { [bool]$info.delete_branch_on_merge }
        Set-SecuritySetting $Name 'delete branch on merge' $state PATCH "repos/$Owner/$Name" @{ delete_branch_on_merge = $true }
        Set-RepositorySettings $Name $info $merge -NoRulesets $read.Refusal
        return
    }
    $rulesets = @($read.Rulesets)
    $review = Read-ReviewApproval $Name $info.default_branch
    if ($review.Why) { Write-Host "${Name}: couldn't read .github/workflows/code-review.yml to see whether NCode Review approves ($($review.Why)); the ruleset requires no approval" }
    $writers = Read-Writers $Name
    if ($writers.Why) { Write-Host "${Name}: couldn't read who has write access ($($writers.Why)); the ruleset gets no approval it doesn't have, and keeps the approvals it has" }
    $soleWriter = $null -ne $writers.Count -and $writers.Count -le 1
    $approver = [bool]($review.Approver -and ($review.ApproverApp -or ($null -ne $writers.Count -and $writers.Count -ge 2)))
    if ($review.ApproverWhy) {
        Write-Host "${Name}: code-review.yml passes approver-private-key, but $($review.ApproverWhy); the approver can't approve, so the ruleset gets no approval for it"
    }
    if ($review.ApproverApp) {
        Write-Host "${Name}: NCode Review approves as the NCode Review Approver, which can write, so the ruleset requires one approval, of the last push (the template's ADR-0036)"
    }
    if ($review.Approver -and $soleWriter -and -not $review.ApproverApp) {
        Write-Host "${Name}: code-review.yml passes approve: true, but one person has write access, and GitHub counts toward a required approval neither the author's approval nor NCode Review's, whose app has no write access: the ruleset requires no approval and no approval of the last push (the template's ADR-0034 and ADR-0036)"
    }
    # A repository skipped for its default branch gets nothing else either: the reason printed says what to fix first.
    $codeqlWorkflows = Find-CodeQLWorkflows $Name $info.default_branch
    if ($codeqlWorkflows.Why) { Write-Host "${Name}: couldn't read the workflows to look for one that runs CodeQL on pull requests ($($codeqlWorkflows.Why)); CodeQL's default setup decides the code-scanning rule" }
    if (-not @($codeqlWorkflows.Files).Count) { Enable-SetupLanguages $Name $info.default_branch -WorkflowsWhy $codeqlWorkflows.Why }
    if (-not (Set-BranchRuleset $Name $info.default_branch $rulesets -Approver $approver -SoleWriter ($soleWriter -and -not $review.ApproverApp) -CodeQLWorkflows @($codeqlWorkflows.Files) -MergeQueue ($merge.Value -eq 'auto') -Public (-not $info.private))) { return }
    Set-TagRuleset $Name $rulesets
    Set-RepositorySettings $Name $info $merge
    if ($soleWriter) { Invoke-ScorecardDismissal $Name $info }
}

# "Always suggest updating pull request branches" is off everywhere: it shows Update branch on every pull request that
# is behind, though a merge queue that tests the merged result needs no current branch, and each press costs a CI run
# and, with approval of the last push required, a new approval. A ruleset that requires an up-to-date branch still
# decides whether one is needed.
function Set-UpdateBranchSuggestion([string]$Name, $Info) {
    $state = if ($null -eq $Info.allow_update_branch) { "couldn't read it: the repository's answer doesn't include it" } else { -not [bool]$Info.allow_update_branch }
    Set-SecuritySetting $Name 'no suggested pull request branch updates' $state PATCH "repos/$Owner/$Name" @{ allow_update_branch = $false }
}

# Every setting that comes after the rulesets, for a repository with rulesets or without.
function Set-RepositorySettings([string]$Name, $Info, $Merge, [string]$NoRulesets = '') {
    $contribution = Read-ContributionPolicy $Name $Info
    Set-SecuritySettings $Name $Info $contribution.Policy
    Set-UpdateBranchSuggestion $Name $Info
    Set-AutoMerge $Name $Info $Merge -NoRulesets $NoRulesets
    Set-ContributionPolicy $Name $contribution
    if ($contribution.Policy -eq 'open') { Set-SignOffCheck $Name $Info }
    Set-ContributionSettings $Name $Info $contribution.Policy
    Set-EventPolicy $Name $Info
    Write-OrganizationTwoFactor $Name $Info
}

# Reports whether the organization that owns the repository requires two-factor authentication of its members. It only
# reads: the setting is the organization's, an owner changes it, and -WhatIf prints the same. GitHub shows the field to
# an owner only, so an answer without it, or a refused read, is reported as not available and never fails the run. A
# repository a user owns has no organization, and gets no line.
function Write-OrganizationTwoFactor([string]$Name, $Info) {
    if ("$($Info.owner.type)" -ne 'Organization') { return }
    $read = Invoke-HostApi gh "orgs/$Owner"
    $label = 'organization two-factor requirement'
    if ($read.Status -ne 200) { Write-Host "${Name}: ${label}: not available ($(Get-FailureReason $read))"; return }
    $answer = try { $read.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null }
    if ($null -eq $answer) { Write-Host "${Name}: ${label}: not available (an answer that is not JSON)"; return }
    if ($null -eq $answer.two_factor_requirement_enabled) { Write-Host "${Name}: ${label}: not available (the answer doesn't include it; GitHub shows it to an owner only)"; return }
    Write-Host "${Name}: ${label}: $(if ($answer.two_factor_requirement_enabled) { 'required' } else { 'not required' })"
}

# With one writer, Scorecard's Branch-Protection, CII-Best-Practices and Contributors checks stay below 10, so
# Dismiss-ScorecardAlerts.ps1 dismisses their code scanning alerts, and the Token-Permissions ones it accepts, as won't
# fix (the template's ADR-0035 and ADR-0927). A private repository publishes no Scorecard result, so it gets no run. The
# helper ends with exit, so it runs in a pwsh of its own; a failure is reported and never fails the baseline's run.
function Invoke-ScorecardDismissal([string]$Name, $Info) {
    if ($Info.private) { return }
    $helper = Join-Path $PSScriptRoot 'Dismiss-ScorecardAlerts.ps1'
    $options = @('-Repo', "$Owner/$Name") + @(if ($WhatIfPreference) { '-WhatIf' })
    $lines = @(& pwsh -NoProfile -File $helper @options 2>&1 | ForEach-Object { "$_" } | Where-Object { $_.Trim() -and -not $_.StartsWith('What if:') })
    $code = $LASTEXITCODE
    $global:LASTEXITCODE = 0
    $label = 'Scorecard alerts one person can''t clear'
    $done = @($lines | Where-Object { $_ -cmatch ': alert #[0-9]+ \([^)]+\): (dismissed|would dismiss)$' })
    foreach ($line in $done) { Write-Host "${Name}: ${label}: $($line -replace '^\S+: ', '')" }
    if ($code) {
        $why = @($lines | Where-Object { $done -notcontains $_ -and $_ -match "couldn't read|not dismissed|failed" })
        Write-Host "${Name}: ${label}: not available ($(if ($why.Count) { $why -join '; ' } else { "Dismiss-ScorecardAlerts.ps1 exited $code" }))"
    }
    elseif (-not $done.Count) { Write-Host "${Name}: ${label}: already set" }
}

# Reads CodeQL's default setup. Status is the HTTP status, or $null for no response; Answer the parsed answer, or $null;
# Why the reason it couldn't be read, or $null when it was read or not found (404).
function Read-DefaultSetup([string]$Name) {
    $setup = Invoke-HostApi gh "repos/$Owner/$Name/code-scanning/default-setup"
    $answer = $null
    if ($setup.Status -eq 200) { try { $answer = $setup.Body | ConvertFrom-Json -ErrorAction Stop } catch { $answer = $null } }
    $why = if ($answer -or $setup.Status -eq 404) { $null } elseif ($null -eq $setup.Status) { 'no response' } elseif ($setup.Status -eq 200) { 'an answer that is not JSON' } else { "HTTP $($setup.Status)" }
    [pscustomobject]@{ Status = $setup.Status; Answer = $answer; Why = $why }
}

# Whether CodeQL's default setup is configured with at least one language, so CodeQL runs on pull requests: $true or
# $false. A setup it can't read counts as not configured, and the line says why (ADR-0068).
function Test-DefaultSetupAnalyzes([string]$Name) {
    $setup = Read-DefaultSetup $Name
    if ($setup.Why) {
        Write-Host "${Name}: couldn't read CodeQL's default setup to tell whether CodeQL runs on pull requests ($($setup.Why)); '$rulesetName' gets no code-scanning rule"
        return $false
    }
    if ($setup.Status -ne 404 -and $setup.Answer.state -eq 'configured' -and @(Get-SetupLanguages $setup.Answer).Count) { return $true }
    $false
}

# The query suite a configured default setup runs, worded for the notice and the summary, or $null when it runs the
# extended one or isn't configured.
function Get-SuiteText($Answer) {
    if ($Answer.state -ne 'configured' -or $Answer.query_suite -eq 'extended') { return $null }
    if ("$($Answer.query_suite)") { "the $($Answer.query_suite) query suite" } else { 'a query suite it did not report' }
}

# The languages a default setup analyzes, as its answer's languages lists them: none when that list is empty or missing.
# GitHub can report a setup as configured with none: NCodeGroup/docs and NCodeGroup/brand answered state configured,
# languages [], no schedule and no updated_at on 2026-11-16, their organization's enforced security configuration having
# turned default setup on, and no CodeQL setup having run on either since its creation. CodeQL then runs on no pull
# request, so a code-scanning rule waits for results that never come and blocks every merge (ADR-0030).
function Get-SetupLanguages($Answer) {
    @($Answer.languages | ForEach-Object { "$_" } | Where-Object { $_ })
}

# The languages CodeQL's default setup takes ("Update a code scanning default setup configuration", GitHub's REST API,
# read 2026-12-22), by the names repos/<owner>/<name>/languages gives. actions, for the workflows, isn't on that list.
$codeqlLanguages = @{ 'C' = 'c-cpp'; 'C++' = 'c-cpp'; 'C#' = 'csharp'; 'Go' = 'go'; 'Java' = 'java-kotlin'; 'Kotlin' = 'java-kotlin'; 'JavaScript' = 'javascript-typescript'; 'TypeScript' = 'javascript-typescript'; 'Python' = 'python'; 'Ruby' = 'ruby'; 'Swift' = 'swift' }

# How many times Enable-SetupLanguages reads the setup while it waits for the languages it set. The number is also
# stated in words in this script's help, its -SetupPause comment and that function's comment, and in
# docs/repository-baseline.md, docs/tests/Test-RepositoryBaseline.md and the template's ADR-0928: change them with it.
$setupReads = 12

# Gives a default setup that is configured but analyzes no language those CodeQL supports in the repository, and actions
# where its default branch has a workflow file (the template's ADR-0928). The change can start a setup run, and GitHub
# lists the languages only once it ends, so this reads the setup up to 12 times, $SetupPause seconds before each. Any
# other setup, one it can't read included, is left to the reads that decide the code-scanning rule. It returns nothing:
# those reads see what it set. $WorkflowsWhy says why the search for a workflow that runs CodeQL couldn't read the
# workflows: such a repository's setup is left as it is, since whether one runs CodeQL isn't known.
function Enable-SetupLanguages {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Branch, [string]$WorkflowsWhy = '')
    $setup = Read-DefaultSetup $Name
    if ($setup.Why -or $setup.Status -eq 404 -or $setup.Answer.state -ne 'configured' -or @(Get-SetupLanguages $setup.Answer).Count) { return }
    $label = "CodeQL's default setup languages"
    $byHand = "Set them in the repository's settings (Settings > Advanced Security > CodeQL analysis)"
    if ($WorkflowsWhy) { Write-Host "${Name}: ${label}: not set (couldn't read the workflows to look for one that runs CodeQL on pull requests: $WorkflowsWhy); run this again, or: $byHand"; return }
    $read = Invoke-HostApi gh "repos/$Owner/$Name/languages"
    $listed = $null
    if ($read.Status -eq 200) { try { $listed = $read.Body | ConvertFrom-Json -AsHashtable -ErrorAction Stop } catch { $listed = $null } }
    $workflows = Read-WorkflowTexts $Name $Branch
    $why = if ($listed -isnot [Collections.IDictionary]) { "couldn't read the repository's languages: $(if ($read.Status -eq 200) { 'an answer that is not a JSON object' } else { Get-FailureReason $read })" } else { $workflows.Why }
    if ($why) { Write-Host "${Name}: ${label}: not set ($why); run this again, or: $byHand"; return }
    $languages = @(@(@($listed.Keys | ForEach-Object { $codeqlLanguages["$_"] }) + @(if ($workflows.Texts.Count) { 'actions' })) | Where-Object { $_ } | Sort-Object -Unique)
    if (-not $languages.Count) { Write-Host "${Name}: ${label}: not set (CodeQL supports no language GitHub finds in the repository, and it has no workflow file)"; return }
    $label += " ($($languages -join ', '))"
    if (-not $PSCmdlet.ShouldProcess($Name, "set $label")) { Write-Host "${Name}: ${label}: would set; the run then reads the setup again and adds the code-scanning rule once it lists a language"; return }
    $result = Invoke-HostWrite PATCH "repos/$Owner/$Name/code-scanning/default-setup" @{ state = 'configured'; languages = $languages }
    if ($result.Status -lt 200 -or $result.Status -ge 300) { Write-Host "${Name}: ${label}: not available ($(Get-FailureReason $result)). $byHand. $defaultSetupHint"; return }
    for ($i = 0; $i -lt $setupReads; $i++) {
        Start-Sleep -Seconds $SetupPause
        $now = @(Get-SetupLanguages (Read-DefaultSetup $Name).Answer)
        if ($now.Count) { Write-Host "${Name}: ${label}: set; the setup analyzes $($now -join ', ')"; return }
    }
    Write-Host "${Name}: ${label}: sent, but the setup still lists no language; its setup run may still be going, so run this again once it ends"
}

# A "Protect main" ruleset that already has a code-scanning rule keeps it and its thresholds. Its repository's default
# setup is never switched (the extended suite can raise new alerts the rule would block merges on), so this only reads
# the setup and prints a notice; it changes nothing. A setup that is configured but analyzes no language gets a warning
# instead, where the rule requires CodeQL, since the rule then blocks every merge: an update never removes the rule, so
# the warning names the fixes. A rule that names only other tools waits for none of CodeQL's results, and a suite
# switch would set up no language, so such a setup gets neither. A setup that isn't configured gets neither too: CodeQL
# can run through the repository's own workflow (advanced setup), and default setup then reads as not configured.
function Write-CodeScanningNotice([string]$Name, $Ruleset) {
    $setup = Read-DefaultSetup $Name
    if ($setup.Status -eq 404) { return }
    if ($setup.Why) {
        Write-Host "${Name}: couldn't read CodeQL's default setup to check its languages and query suite ($($setup.Why)); its ruleset's code-scanning rule is kept as it is"
        return
    }
    if ($setup.Answer.state -eq 'configured' -and -not @(Get-SetupLanguages $setup.Answer).Count) {
        $tools = @($Ruleset.rules | Where-Object type -eq 'code_scanning' | ForEach-Object { $_.parameters.code_scanning_tools } | ForEach-Object { "$($_.tool)" })
        if ($tools -contains 'CodeQL') {
            Write-Host "${Name}: warning: CodeQL's default setup is configured but analyzes no language, so CodeQL runs on no pull request and the code-scanning rule in '$rulesetName' waits for its results forever: every pull request stays blocked until the setup lists a language, which the line on its languages above is about, or the code-scanning rule is removed from '$rulesetName', which this script never does."
        }
        return
    }
    $suite = Get-SuiteText $setup.Answer
    if (-not $suite) { return }
    Write-Host "${Name}: notice: CodeQL's default setup runs $suite, not the extended one the baseline uses, and this script doesn't switch a repository whose ruleset already has a code-scanning rule. To switch it by hand: gh api -X PATCH repos/$Owner/$Name/code-scanning/default-setup -f query_suite=extended. The extended suite can raise new alerts, and the ruleset's code-scanning rule may then block merges on them."
}

$defaultSetupHint = "Where the organization's security configuration sets code scanning, an owner sets it to 'Enabled with advanced setup allowed' or leaves code scanning out of it, or runs this with -OrganizationPolicy -AllowAdvancedSetup where the organization owns the configuration; then run this again"

function Set-DefaultSetupOff([string]$Name) { Invoke-HostWrite PATCH "repos/$Owner/$Name/code-scanning/default-setup" @{ state = 'not-configured' } }

# CodeQL's default setup analyzes no pull request from a fork, and GitHub refuses a CodeQL workflow's results while it is
# on, so where the default branch has a workflow that runs CodeQL on pull requests it is turned off (ADR-0044). It is
# reported like a security setting: a run that leaves the ruleset alone never fails on a refusal. Returns $true when the
# default setup is off afterwards (already, would be, or now), and $false when it couldn't be read or turned off.
function Disable-DefaultSetup {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string[]]$Files)
    $label = "CodeQL's default setup off, so $($Files -join ', ') analyzes every pull request, a fork's too"
    $setup = Read-DefaultSetup $Name
    if ($setup.Why) { Write-Host "${Name}: ${label}: not available (couldn't read it: $($setup.Why))"; return $false }
    if ($setup.Status -eq 404 -or $setup.Answer.state -ne 'configured') { Write-Host "${Name}: ${label}: already set"; return $true }
    $analyzed = @(Get-SetupLanguages $setup.Answer)
    $note = if ($analyzed.Count) { " (it analyzes $($analyzed -join ', '); add any of those the workflow doesn't analyze to it)" } else { '' }
    if (-not $PSCmdlet.ShouldProcess($Name, "turn off $label")) { Write-Host "${Name}: ${label}: would set$note"; return $true }
    $result = Set-DefaultSetupOff $Name
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${Name}: ${label}: set$note"; $true }
    else { Write-Host "${Name}: ${label}: not available ($(Get-FailureReason $result)). $defaultSetupHint."; $false }
}

# The script's own "Protect main" on a run that leaves it otherwise alone (ADR-0068): its thread, review and queue
# settings, the code-scanning rule where it has none and CodeQL runs on pull requests, and the default setup switched off
# where a workflow runs CodeQL. Returns nothing.
function Update-OwnRuleset([string]$Name, $Ruleset, [string[]]$CodeQLWorkflows, [bool]$Approver, [bool]$SoleWriter, [bool]$MergeQueue, [string]$Branch = '', [bool]$Public = $false) {
    $hasScan = @($Ruleset.rules.type) -contains 'code_scanning'
    $scan = $false
    if ($CodeQLWorkflows.Count) {
        $off = Disable-DefaultSetup $Name $CodeQLWorkflows
        $scan = -not $hasScan -and $off
    }
    elseif (-not $hasScan) { $scan = Test-DefaultSetupAnalyzes $Name }
    Enable-ThreadResolution $Name $Ruleset -Strict -Approver:$Approver -SoleWriter:$SoleWriter -MergeQueue:$MergeQueue -Public:$Public -Branch $Branch -CodeScanning:$scan
    if (-not $CodeQLWorkflows.Count -and $hasScan) { Write-CodeScanningNotice $Name $Ruleset }
}

# The required checks the repository's manifest implies that no active ruleset on its default branch, $Rulesets,
# requires yet, for a ruleset of the owner's to get (the template's ADR-0980). Only what is missing: a check there that
# no workflow defines stays, since only its owner knows where it comes from.
function Get-OwnerChecks([string]$Name, [string]$Branch, [object[]]$Rulesets, [bool]$MergeQueue) {
    $required = @($Rulesets | ForEach-Object { $_.rules } | Where-Object type -eq 'required_status_checks' | ForEach-Object { $_.parameters.required_status_checks } | Where-Object { $_ })
    $manifest = Get-ManifestChecks $Name $Branch @{ rules = @(@{ type = 'required_status_checks'; parameters = @{ required_status_checks = $required } }) }
    if (-not $manifest) { return }
    if ($manifest.Why) { Write-Host "${Name}: required checks kept as they are ($($manifest.Why))"; return }
    if ($manifest.Waiting.Count) { Write-Host "${Name}: required checks not added yet, since no workflow on $Branch that runs on pull_request defines their job: $($manifest.Waiting -join ', ')" }
    $noGroup = @($manifest.NoMergeGroup | Where-Object { $manifest.Added -ccontains $_ })
    if ($noGroup.Count -and ($MergeQueue -or @($Rulesets | ForEach-Object { $_.rules.type }) -contains 'merge_queue')) {
        Write-Host "${Name}: notice: no workflow on $Branch that defines its job runs on merge_group, so each of these required checks never reports in the merge queue and blocks every merge: $($noGroup -join ', '). Add merge_group to the on: key of its workflow; the baseline still requires it (the template's ADR-0064)"
    }
    $manifest.Added
}

# The default branch's ruleset, the suite switch and delete-branch-on-merge. Returns $false when it skips the
# repository, which then changes nothing, and $true otherwise: done, shown by -WhatIf, or left alone.
function Set-BranchRuleset {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Branch, [object[]]$Rulesets, [bool]$Approver = $false, [bool]$SoleWriter = $false, [string[]]$CodeQLWorkflows = @(), [bool]$MergeQueue = $false, [bool]$Public = $false)
    $own = $null
    $others = @()
    $active = @()
    foreach ($full in $Rulesets) {
        if ($full.target -ne 'branch' -or $full.enforcement -ne 'active') { continue }
        $onDefault = $full.conditions.ref_name.include -contains '~DEFAULT_BRANCH' -or $full.conditions.ref_name.include -contains "refs/heads/$Branch"
        if (-not $onDefault) { continue }
        $active += $full
        if ($full.name -eq $rulesetName) { $own = $full; continue }
        if ($full.rules.type -contains 'pull_request') { $others += $full }
    }
    if ($others.Count) {
        # The checks the merge gate needs that no ruleset requires go into one ruleset of the owner's: the first that
        # has required checks, else the first (the template's ADR-0980).
        $missing = @(if (-not $RequireChecks.Count) { Get-OwnerChecks $Name $Branch $active $MergeQueue })
        $target = @(@($others | Where-Object { $_.rules.type -contains 'required_status_checks' }) + $others)[0]
        foreach ($full in $others) {
            Write-Host "${Name}: left alone ('$($full.name)' already requires pull requests)"
            # Its merge queue and up-to-date requirement take the gate's shape too, merging as the ruleset already lets a
            # pull request merge (the template's ADR-0921), and its approvals lose the two settings that block every
            # merge, as in "Protect main" (the template's ADR-0926).
            Enable-ThreadResolution $Name $full -Queue -Approver:$Approver -SoleWriter:$SoleWriter -MergeQueue:$MergeQueue -Public:$Public -Branch $Branch -AddChecks $(if ($full.id -eq $target.id) { $missing } else { @() })
        }
        if ($own) { Update-OwnRuleset $Name $own $CodeQLWorkflows $Approver $SoleWriter $MergeQueue $Branch $Public }
        elseif ($CodeQLWorkflows.Count) { $null = Disable-DefaultSetup $Name $CodeQLWorkflows }
        return $true
    }

    # The checks the repository's manifest implies, unless -RequireChecks names them. A ruleset of this name that exists
    # already is changed only when -RequireChecks asks for new checks or the manifest adds some.
    $manifest = if (-not $RequireChecks.Count) { Get-ManifestChecks $Name $Branch $own } else { $null }
    if ($manifest) {
        if ($manifest.Why) { Write-Host "${Name}: required checks kept as they are ($($manifest.Why))" }
        else {
            $line = "${Name}: required checks from its .copier-answers.yml: $(if ($manifest.Required.Count) { ($manifest.Required | ForEach-Object { $_.context }) -join ', ' } else { 'none' })"
            if ($manifest.Added.Count) { $line += "; added: $($manifest.Added -join ', ')" }
            if ($manifest.Removed.Count) { $line += "; removed, since no workflow on $Branch names it: $($manifest.Removed -join ', ')" }
            if ($manifest.Waiting.Count) { $line += "; not yet, since no workflow on $Branch that runs on pull_request defines its job: $($manifest.Waiting -join ', ')" }
            Write-Host $line
            # A check that waits beside a required job of another name may be that job renamed, which no wait ends.
            if ($manifest.Waiting.Count -and $manifest.Others.Count) {
                Write-Host "${Name}: notice: the merge gate requires $($manifest.Waiting -join ', '), which no workflow on $Branch defines, while CI defines the required check $($manifest.Others -join ', '): if that is the same job under another name, rename it to the name the merge gate requires, and require that name before merging the rename, since its pull request can't report the old name; this script then drops the old name once no workflow names it"
            }
            # Under merge: auto, or beside a merge queue "Protect main" keeps, the run names each required check that
            # never reports in the merge queue, since it blocks every merge through it; it stays required (ADR-0064).
            $queued = $MergeQueue -or ($own -and @($own.rules.type) -contains 'merge_queue')
            if ($queued -and $manifest.NoMergeGroup.Count) {
                Write-Host "${Name}: notice: no workflow on $Branch that defines its job runs on merge_group, so each of these required checks never reports in the merge queue and blocks every merge: $($manifest.NoMergeGroup -join ', '). Add merge_group to the on: key of its workflow; the baseline still requires it (the template's ADR-0064)"
            }
        }
    }
    # With no check from the manifest, the jobs that passed on the latest merged pull request stand in, minus the sign-off
    # check, which Set-SignOffCheck owns; a repository with no such pull request yet is not skipped, and a later run adds them.
    if ($manifest -and -not $manifest.Why -and -not $manifest.Required.Count) {
        $found = Get-PassingChecks $Name $Branch
        $fallback = if ($found) { @($found.Checks | Where-Object { $_ -cne $signOffCheck }) } else { @() }
        if ($fallback.Count) {
            $manifest.Required = @($fallback | ForEach-Object { @{ context = $_; integration_id = $actionsAppId } })
            $manifest.Changed = $true
            Write-Host "${Name}: required checks: no job its .copier-answers.yml implies is on $Branch, so they come from pull request #$($found.Number): $($fallback -join ', '); left out: $(if ($found.LeftOut.Count) { $found.LeftOut -join ', ' } else { 'nothing' })"
        }
        else {
            $none = if ($found) { "no check that passed on pull request #$($found.Number) can be required" } else { "no pull request merged into $Branch to read checks from" }
            Write-Host "${Name}: required checks: none yet ($none); a later run adds them"
        }
    }
    if ($own -and -not $RequireChecks.Count -and -not ($manifest -and $manifest.Changed)) {
        Write-Host "${Name}: left alone (already has '$rulesetName')"
        Update-OwnRuleset $Name $own $CodeQLWorkflows $Approver $SoleWriter $MergeQueue $Branch $Public
        return $true
    }
    $checks = @($RequireChecks)
    if ($manifest) { $checks = @($manifest.Required | ForEach-Object { $_.context }) }
    if ($autoChecks) {
        $found = Get-PassingChecks $Name $Branch
        if (-not $found) { Write-Host "${Name}: skipped (-RequireChecks auto found no pull request merged into $Branch to read checks from; name the jobs with -RequireChecks)"; return $false }
        Write-Host "${Name}: pull request #$($found.Number) passed: $(if ($found.Checks.Count) { $found.Checks -join ', ' } else { 'nothing a ruleset can require' }); left out: $(if ($found.LeftOut.Count) { $found.LeftOut -join ', ' } else { 'nothing' })"
        if (-not $found.Checks.Count) { Write-Host "${Name}: skipped (no check that passed on pull request #$($found.Number) can be required; name the jobs with -RequireChecks)"; return $false }
        Write-Host "${Name}: these checks come from one pull request. A job whose workflow has paths or branches filters reports nothing on a pull request the filters skip, which then can't merge; leave such a job out by naming the rest with -RequireChecks"
        $checks = @($found.Checks)
    }

    # The code-scanning rule. A ruleset that has one keeps it as it is, whatever runs CodeQL (default setup or a
    # repository's own workflow): an update never removes it, and Write-CodeScanningNotice warns when the rule requires
    # CodeQL and the default setup is configured but analyzes no language. Otherwise CodeQL's default setup decides:
    # configured with a language to analyze adds the rule; an answer that says it isn't configured, one configured with
    # no language, or "not found" (HTTP 404), leaves it out, since every pull request would wait for CodeQL results that
    # never come. A lookup that fails for any other reason, such as a missing token scope or a 5xx, or an answer that
    # can't be read, says nothing, so the repository is skipped with the reason.
    $kept = if ($own) { @($own.rules | Where-Object type -eq 'code_scanning') } else { @() }
    $codeql = [bool]$kept.Count
    # The query suite a configured default setup is switched from, when it isn't the extended one already. An answer
    # that names no suite is switched too, and the summary says the suite wasn't reported. A setup with no language to
    # analyze is never switched: the switch names no language, so it would set none up.
    $suite = $null
    $languages = @()
    $languageless = $false
    $setupOff = $false
    $setupLanguages = @()
    if ($CodeQLWorkflows.Count) {
        # A workflow that runs CodeQL on pull requests meets the rule on every pull request, a fork's too, once CodeQL's
        # default setup is off (ADR-0044).
        $setup = Read-DefaultSetup $Name
        if ($setup.Why) { Write-Host "${Name}: skipped (couldn't read CodeQL's default setup: $($setup.Why))"; return $false }
        $setupOff = $setup.Status -ne 404 -and $setup.Answer.state -eq 'configured'
        $setupLanguages = @(Get-SetupLanguages $setup.Answer)
        $codeql = $true
    }
    elseif (-not $kept.Count) {
        $setup = Read-DefaultSetup $Name
        if ($setup.Why) { Write-Host "${Name}: skipped (couldn't read CodeQL's default setup: $($setup.Why))"; return $false }
        $configured = $setup.Status -ne 404 -and $setup.Answer.state -eq 'configured'
        $languages = @(Get-SetupLanguages $setup.Answer)
        $languageless = $configured -and -not $languages.Count
        $codeql = $configured -and [bool]$languages.Count
        if ($codeql) { $suite = Get-SuiteText $setup.Answer }
        if ($languageless) {
            Write-Host "${Name}: notice: CodeQL's default setup is configured but analyzes no language, so CodeQL would run on no pull request and a code-scanning rule would block every merge: the ruleset gets none, and the setup's query suite is left as it is, since switching it would set up no language. The line on its languages above says what this run did about them; a later run adds the rule once the setup lists one."
        }
    }
    else { Write-CodeScanningNotice $Name $own }

    # Approval of the last push is off while no approval is required, also in a ruleset an update finds with it on: GitHub
    # then wants an approval from someone other than the pusher, and never lets an author approve their own pull request,
    # so every merge is blocked where one maintainer authors every pull request (#385; ADR-0031, which amends ADR-0022).
    # An update keeps the approval count and code-owner review of the ruleset it made, and the last-push approval of one
    # that requires approvals. Where code-review.yml passes approve: true, one approval is required, and then approval of
    # the last push too (ADR-0022). With one writer no approval is required (ADR-0034).
    $ownPull = if ($own) { @($own.rules | Where-Object type -eq 'pull_request')[0].parameters } else { $null }
    $approvals = if ($ownPull) { [int]$ownPull.required_approving_review_count } else { 0 }
    $approvals = [Math]::Max($approvals, [int]$Approver)
    $lowered = $SoleWriter -and $null -ne $ownPull -and [int]$ownPull.required_approving_review_count -ge 1
    if ($SoleWriter) { $approvals = 0 }
    $lastPush = $approvals -ge 1 -and ($ownPull.require_last_push_approval -eq $true -or $Approver)
    $lastPushOff = $ownPull.require_last_push_approval -eq $true -and -not $lastPush
    $rules = @(
        @{ type = 'deletion' },
        @{ type = 'non_fast_forward' },
        @{ type = 'pull_request'; parameters = @{
            allowed_merge_methods = @('merge', 'rebase')
            dismiss_stale_reviews_on_push = $true
            require_code_owner_review = $ownPull.require_code_owner_review -eq $true
            require_last_push_approval = $lastPush
            required_approving_review_count = $approvals
            required_review_thread_resolution = $true
        } }
    )
    if ($kept.Count) { $rules += $kept[0] }
    elseif ($codeql) {
        $rules += $codeScanningRule
    }
    # A rewrite never loosens: a merge queue the ruleset has stays, under either merge value (the template's ADR-0064). The
    # queue and the up-to-date requirement follow Get-QueueDecision (the template's ADR-0904).
    $keptQueue = if ($own) { @($own.rules | Where-Object type -eq 'merge_queue') } else { @() }
    $required = if ($manifest) { @($manifest.Required) } else { @($checks | ForEach-Object { @{ context = $_; integration_id = $actionsAppId } }) }
    $ready = if ($MergeQueue -or $Public -or $keptQueue.Count) { Get-QueueReadiness $Name $Branch $required }
    $decision = Get-QueueDecision @($keptQueue)[0] $ready $MergeQueue $Public
    $addQueue = $decision.Add
    $queued = $decision.Queued
    if (($MergeQueue -or $Public) -and -not $queued) { Write-Host "${Name}: merge queue: not added ($($ready.Why))" }
    if ($checks.Count) {
        # Strict: the checks must have run on the branch as it would merge, so two pull requests that each pass can't
        # break the default branch together, unless a merge queue the gate counts tests each as it merges.
        $rules += @{ type = 'required_status_checks'; parameters = @{
            strict_required_status_checks_policy = $decision.Strict
            do_not_enforce_on_create = $false
            required_status_checks = $required
        } }
    }
    if ($keptQueue.Count) {
        if ($keptQueue[0].parameters) { Set-QueueTuning $keptQueue[0] }
        $rules += $keptQueue[0]
    }
    elseif ($addQueue) { $rules += $mergeQueueRule }
    $body = @{
        name = $rulesetName
        target = 'branch'
        enforcement = 'active'
        conditions = @{ ref_name = @{ include = @('~DEFAULT_BRANCH'); exclude = @() } }
        bypass_actors = @()
        rules = $rules
    } | ConvertTo-Json -Depth 10

    $verb = if ($own) { 'update' } else { 'create' }
    $scanning = if ($kept.Count) { ', and keeps its code-scanning rule' }
    elseif ($CodeQLWorkflows.Count) { ", and a code-scanning rule (CodeQL runs in $($CodeQLWorkflows -join ', '))" }
    elseif ($codeql) { ", and a code-scanning rule (CodeQL's default setup analyzes $($languages -join ', '))" }
    elseif ($languageless) { ", and no code-scanning rule (CodeQL's default setup analyzes no language)" }
    else { ", and no code-scanning rule (CodeQL's default setup is not configured)" }
    $queue = if ($addQueue -and $MergeQueue) { ', and a merge queue that merges with a merge commit (merge: auto)' } elseif ($addQueue) { ', and a merge queue that merges with a merge commit, one pull request at a time (a public repository)' }
    if ($checks.Count -and -not $decision.Strict) { $queue += ', and no up-to-date requirement beside its merge queue' }
    $summary = "$Name ($Branch): $verb '$rulesetName' with $($checks.Count) required check(s)$(if ($checks.Count) { ': ' + ($checks -join ', ') })$scanning$queue$(if ($Approver) { ', at least one required approval, as NCode Review approves' })$(if ($lowered) { ", and requires no approval and no approval of the last push, $soleWhy" } elseif ($lastPushOff) { ", and turns off approval of the last push, $lastPushWhy" })$(if ($setupOff) { "; turn off CodeQL's default setup$(if ($setupLanguages.Count) { ", which analyzes $($setupLanguages -join ', '),"}) so $($CodeQLWorkflows -join ', ') can upload CodeQL's results" })$(if ($suite) { "; switch CodeQL from $suite to extended" })"
    if (-not $PSCmdlet.ShouldProcess($Name, "$verb ruleset and delete-branch-on-merge")) {
        Write-Host "would: $summary"
        if ($autoChecks) {
            # Quoted for PowerShell: inside a single-quoted string every single-quote character, the curly ones too, is
            # doubled. The command passes the names as one value, which -RequireChecks splits at each comma, so a name
            # with a comma is left out of it; only from PowerShell, as two values or more, is such a name taken whole.
            $quote = { param($text) "'$([Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($text))'" }
            $named = @($checks | Where-Object { $_ -notlike '*,*' })
            if ($named.Count) { Write-Host "  to require them by name: & $(& $quote $PSCommandPath) -Repo $(& $quote "$Owner/$Name") -RequireChecks $(& $quote ($named -join ','))" }
            $unnamed = @($checks | Where-Object { $_ -like '*,*' })
            if ($unnamed.Count) { Write-Host "  left out of that command, since -RequireChecks splits a name at its comma: $($unnamed -join '; ')" }
        }
        return $true
    }

    # CodeQL's default setup is turned off before the ruleset is written, as the suite switch is, so a refusal changes
    # nothing and a later run finds the setup still on and tries again.
    if ($setupOff) {
        $result = Set-DefaultSetupOff $Name
        if ($result.Status -lt 200 -or $result.Status -ge 300) { throw "Couldn't turn off CodeQL's default setup for $Name ($(Get-FailureReason $result)), which keeps $($CodeQLWorkflows -join ', ') from uploading CodeQL's results; its ruleset and delete-branch-on-merge were left as they were. $defaultSetupHint." }
    }

    # The suite switch comes before the ruleset write too: once the ruleset has its code-scanning rule, a later run
    # reads the default setup only for its notice and never switches it, so a switch that failed after it could never be
    # retried. It sends query_suite alone. GitHub's REST reference, "Update a code scanning default setup configuration"
    # (read 2026-11-16), makes every field optional and describes languages only as "CodeQL languages to be analyzed",
    # without saying what an update does to the languages it leaves out; the switch names none, so it sets none up.
    # NCodeGroup/docs and NCodeGroup/brand were configured with no language on the extended suite on 2026-11-16, which
    # most likely came from this switch, since their organization's security configuration sets no query suite. So it
    # runs only where the setup already analyzes a language ($suite is set only with $codeql).
    if ($suite) {
        & gh api -X PATCH "repos/$Owner/$Name/code-scanning/default-setup" -f query_suite=extended | Out-Null
        if ($LASTEXITCODE) { throw "Couldn't switch CodeQL's default setup to the extended query suite for $Name; its ruleset and delete-branch-on-merge were left as they were, so run it again." }
    }

    # gh reads the body from a file: piping JSON into a function loses stdin.
    $file = New-TemporaryFile
    try {
        Set-Content -LiteralPath $file -Value $body -Encoding utf8
        if ($own) { & gh api -X PUT "repos/$Owner/$Name/rulesets/$($own.id)" --input $file | Out-Null }
        else { & gh api -X POST "repos/$Owner/$Name/rulesets" --input $file | Out-Null }
        if ($LASTEXITCODE) { throw "Couldn't $verb the ruleset on $Name." }
    } finally { Remove-Item -LiteralPath $file -Force }
    & gh api -X PATCH "repos/$Owner/$Name" -F delete_branch_on_merge=true | Out-Null
    if ($LASTEXITCODE) { throw "Couldn't turn on delete-branch-on-merge for $Name." }
    Write-Host "done: $summary"
    $true
}

# Prints the command that turns off approval of the last push in a ruleset that has it on with no approving review
# required, once GitHub refused the write that turns it off: GitHub then wants someone other than the pusher to approve
# the newest push, which blocks every merge where only the author can approve (#385, ADR-0031, and the template's
# ADR-0926 for a ruleset of the owner's). The setting is still on, so the notice says so and prints the command.
function Write-LastPushNotice([string]$Name, $Ruleset) {
    $path = "repos/$Owner/$Name/rulesets/$($Ruleset.id)"
    $command = "`$rs = gh api $path | ConvertFrom-Json; (`$rs.rules | Where-Object type -eq 'pull_request').parameters.require_last_push_approval = `$false; @{ rules = `$rs.rules } | ConvertTo-Json -Depth 20 | gh api -X PUT $path --input -"
    Write-Host "${Name}: notice: '$($Ruleset.name)' requires approval of the last push but no approving review, which blocks every merge where nobody but the author can approve. GitHub refused the change, so it is still on; untick it in the ruleset's settings, or run: $command"
}

# Prints the command that sets no approval and no approval of the last push in a ruleset that requires an approval where
# one person has write access, once GitHub refused the write that sets both: GitHub counts no approval from the author
# or from NCode Review, so it blocks every merge (ADR-0034, and the template's ADR-0926 for a ruleset of the owner's).
# It still requires an approval, so the notice says so and prints the command.
function Write-SoleWriterNotice([string]$Name, $Ruleset) {
    $path = "repos/$Owner/$Name/rulesets/$($Ruleset.id)"
    $command = "`$rs = gh api $path | ConvertFrom-Json; `$p = (`$rs.rules | Where-Object type -eq 'pull_request').parameters; `$p.required_approving_review_count = 0; `$p.require_last_push_approval = `$false; @{ rules = `$rs.rules } | ConvertTo-Json -Depth 20 | gh api -X PUT $path --input -"
    Write-Host "${Name}: notice: '$($Ruleset.name)' requires an approval while one person has write access, and GitHub counts no approval from the author or from NCode Review, so it blocks every merge (the template's ADR-0034). GitHub refused the change, so it still requires one; set both in the ruleset's settings, or run: $command"
}

# Turns on "require conversations resolved" in a ruleset that already requires pull requests, and changes nothing else in
# it: its other rules and their parameters are sent back as they were read. A ruleset without a pull request rule, or
# with the setting on already, is left as it is. A refusal is reported, not thrown, like a security setting's. A pull
# request rule that came without parameters is reported and left as it is: writing it would mean inventing its other
# parameters. For the script's own ruleset (-Strict) it also turns on dismissing stale reviews on push, and with
# -Approver too (the project's review passes approve: true) it requires at least one approval, of the last push, as a
# new ruleset does, keeping a larger count; it never turns on approval of the last push without an approval. With
# -Strict, and with -Queue for a ruleset of the owner's (the template's ADR-0926), it turns off approval of the last
# push where no approval is required and -Approver isn't given, which blocks every merge (#385, ADR-0031), and with
# -SoleWriter (one person can write) it requires no approval and no approval of the last push, which block every merge
# (ADR-0034); where GitHub refuses that write, it prints a notice with the command for each setting it didn't change.
# With -CodeScanning too, it adds the code-scanning rule where the ruleset has none (ADR-0068). With -Strict or -Queue, as
# for a ruleset of the owner's (ADR-0921), it gives the ruleset the merge queue and the up-to-date requirement
# Get-QueueDecision decides, the queue merging as Get-QueueMethod says.
function Enable-ThreadResolution {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Ruleset, [switch]$Strict, [switch]$Approver, [switch]$SoleWriter, [switch]$MergeQueue, [switch]$Public, [string]$Branch = '', [switch]$CodeScanning, [switch]$Queue, [string[]]$AddChecks = @())
    $rule = @($Ruleset.rules | Where-Object type -eq 'pull_request')[0]
    if (-not $rule) { return }
    $raise = $Strict -and $Approver
    $needThreads = $rule.parameters.required_review_thread_resolution -ne $true
    $needStale = $Strict -and $rule.parameters.dismiss_stale_reviews_on_push -ne $true
    $needApproval = $raise -and ([int]$rule.parameters.required_approving_review_count -lt 1 -or $rule.parameters.require_last_push_approval -ne $true)
    # A ruleset of the owner's loses the two approval settings that block every merge too (the template's ADR-0926).
    $needLastPushOff = ($Strict -or $Queue) -and -not $Approver -and $rule.parameters.require_last_push_approval -eq $true -and [int]$rule.parameters.required_approving_review_count -lt 1
    $needLower = ($Strict -or $Queue) -and $SoleWriter -and [int]$rule.parameters.required_approving_review_count -ge 1
    # The merge queue and the up-to-date requirement, as Get-QueueDecision decides them (the template's ADR-0904).
    $queueOn = $Strict -or $Queue
    $method = Get-QueueMethod $Ruleset
    $how = @{ MERGE = 'with a merge commit'; SQUASH = 'by squashing'; REBASE = 'by rebasing' }[$method]
    $queueRule = @($Ruleset.rules | Where-Object type -eq 'merge_queue')[0]
    $statusRule = @($Ruleset.rules | Where-Object type -eq 'required_status_checks')[0]
    # The required checks a ruleset of the owner's lacks (the template's ADR-0980), and what a person does where the
    # script can't add them, which the merge gate's last line repeats.
    $needChecks = [bool]$AddChecks.Count
    $byHand = if ($needChecks) { "to complete the merge gate, add $($AddChecks -join ', ') to the required checks of the ruleset '$($Ruleset.name)', each from GitHub Actions, at https://github.com/$Owner/$Name/settings/rules/$($Ruleset.id)" }
    if ($needChecks -and $statusRule -and -not $statusRule.parameters) {
        Write-Host "${Name}: '$($Ruleset.name)': require $($AddChecks -join ', '): not set (its required checks rule came without parameters; $byHand)"
        $script:gateHelp[$Name] = $byHand
        $needChecks = $false
    }
    $newChecks = @(if ($needChecks) { $AddChecks | ForEach-Object { @{ context = $_; integration_id = $actionsAppId } } })
    $ready = if ($queueOn -and ($MergeQueue -or $Public -or $queueRule)) { Get-QueueReadiness $Name $Branch (@(if ($statusRule) { $statusRule.parameters.required_status_checks }) + $newChecks) }
    $decision = Get-QueueDecision $queueRule $ready $MergeQueue $Public
    $needQueue = $queueOn -and $decision.Add
    if ($queueOn -and ($MergeQueue -or $Public) -and -not $decision.Queued) { Write-Host "${Name}: merge queue: not added ($($ready.Why))" }
    $needTune = $queueOn -and (Test-QueueNeedsTuning $queueRule $method)
    $needLoose = $queueOn -and -not $decision.Strict -and $statusRule.parameters.strict_required_status_checks_policy -eq $true
    $needTight = $queueOn -and $decision.Strict -and $statusRule.parameters -and $statusRule.parameters.strict_required_status_checks_policy -ne $true
    $queueLabel = if ($MergeQueue) { "add a merge queue that merges $how (merge: auto)" } else { "add a merge queue that merges $how, one pull request at a time (a public repository)" }
    $needScan = $Strict -and $CodeScanning -and -not (@($Ruleset.rules.type) -contains 'code_scanning')
    if (-not $needThreads -and -not $needStale -and -not $needApproval -and -not $needLastPushOff -and -not $needLower -and -not $needQueue -and -not $needTune -and -not $needLoose -and -not $needTight -and -not $needScan -and -not $needChecks) { return }
    $label = "'$($Ruleset.name)': " + (@(if ($needThreads) { 'require every conversation resolved' }; if ($needStale) { 'dismiss stale reviews on push' }; if ($needApproval) { 'require at least one approval, of the last push' }; if ($needLastPushOff) { "turn off approval of the last push, $lastPushWhy" }; if ($needLower) { "require no approval and no approval of the last push, $soleWhy" }; if ($needQueue) { $queueLabel }; if ($needTune) { "have its merge queue merge one pull request at a time, $how" }; if ($needLoose) { 'stop requiring an up-to-date branch, which its merge queue tests in its place' }; if ($needTight -and $decision.Queued) { "require an up-to-date branch, since its .template/Test-MergeGate.ps1 doesn't count its merge queue" } elseif ($needTight) { 'require an up-to-date branch, since it has no merge queue' }; if ($needScan) { 'add the code-scanning rule, since CodeQL runs on pull requests' }; if ($needChecks) { "require $($AddChecks -join ', ')" }) -join ', and ')
    if ($null -eq $rule.parameters) {
        Write-Host "${Name}: ${label}: not set (its pull request rule came without parameters; turn it on in the ruleset's settings on GitHub)"
        if ($needChecks) { $script:gateHelp[$Name] = $byHand }
        return
    }
    if ($needThreads) { $rule.parameters | Add-Member -NotePropertyName required_review_thread_resolution -NotePropertyValue $true -Force }
    if ($Strict) { $rule.parameters | Add-Member -NotePropertyName dismiss_stale_reviews_on_push -NotePropertyValue $true -Force }
    if ($needLastPushOff) { $rule.parameters | Add-Member -NotePropertyName require_last_push_approval -NotePropertyValue $false -Force }
    if ($needLower) {
        $rule.parameters | Add-Member -NotePropertyName required_approving_review_count -NotePropertyValue 0 -Force
        $rule.parameters | Add-Member -NotePropertyName require_last_push_approval -NotePropertyValue $false -Force
    }
    if ($raise) {
        $rule.parameters | Add-Member -NotePropertyName required_approving_review_count -NotePropertyValue ([Math]::Max([int]$rule.parameters.required_approving_review_count, 1)) -Force
        $rule.parameters | Add-Member -NotePropertyName require_last_push_approval -NotePropertyValue $true -Force
    }
    if ($needQueue) { $Ruleset.rules = @($Ruleset.rules) + (New-MergeQueueRule $method) }
    if ($needTune) { Set-QueueTuning $queueRule $method }
    if ($needLoose -or $needTight) { $statusRule.parameters | Add-Member -NotePropertyName strict_required_status_checks_policy -NotePropertyValue ([bool]$needTight) -Force }
    if ($needScan) { $Ruleset.rules = @($Ruleset.rules) + $codeScanningRule }
    if ($needChecks -and $statusRule) {
        $statusRule.parameters | Add-Member -NotePropertyName required_status_checks -NotePropertyValue (@($statusRule.parameters.required_status_checks | Where-Object { $_ }) + $newChecks) -Force
    }
    elseif ($needChecks) {
        $Ruleset.rules = @($Ruleset.rules) + @{ type = 'required_status_checks'; parameters = @{ strict_required_status_checks_policy = $decision.Strict; do_not_enforce_on_create = $false; required_status_checks = $newChecks } }
    }
    if (-not $PSCmdlet.ShouldProcess($Name, "update $label")) { Write-Host "${Name}: ${label}: would set"; return }
    $result = Invoke-HostWrite PUT "repos/$Owner/$Name/rulesets/$($Ruleset.id)" @{ rules = @($Ruleset.rules) }
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${Name}: ${label}: set" }
    else {
        Write-Host "${Name}: ${label}: not available ($(Get-FailureReason $result))"
        if ($needLastPushOff) { Write-LastPushNotice $Name $Ruleset }
        if ($needLower) { Write-SoleWriterNotice $Name $Ruleset }
        if ($needChecks) {
            Write-Host "${Name}: notice: $byHand"
            $script:gateHelp[$Name] = $byHand
        }
    }
}

# The release tags' ruleset: no v* tag is deleted or updated (moved), by anyone, since a release tag names one published
# package set. Creating a tag stays open, so a release can still be tagged. A ruleset of this name is left alone whatever
# its state, since its owner may have shaped or turned it off, and so is an active tag ruleset on v* tags (or on every
# tag) that refuses both already.
function Set-TagRuleset {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [object[]]$Rulesets)
    foreach ($full in $Rulesets) {
        if ($full.name -eq $tagRulesetName) { Write-Host "${Name}: left alone (already has '$tagRulesetName')"; return }
    }
    foreach ($full in $Rulesets) {
        if ($full.target -ne 'tag' -or $full.enforcement -ne 'active') { continue }
        $include = @($full.conditions.ref_name.include)
        if ($include -notcontains 'refs/tags/v*' -and $include -notcontains '~ALL') { continue }
        $types = @($full.rules.type)
        if ($types -contains 'deletion' -and $types -contains 'update') { Write-Host "${Name}: left alone ('$($full.name)' already refuses deleting and moving v* tags)"; return }
    }

    $body = @{
        name = $tagRulesetName
        target = 'tag'
        enforcement = 'active'
        conditions = @{ ref_name = @{ include = @('refs/tags/v*'); exclude = @() } }
        bypass_actors = @()
        rules = @(@{ type = 'deletion' }, @{ type = 'update' })
    }
    $summary = "${Name}: create '$tagRulesetName' on v* tags: no deletion, no update (a tag is never moved), no bypass"
    if (-not $PSCmdlet.ShouldProcess($Name, "create ruleset '$tagRulesetName'")) { Write-Host "would: $summary"; return }
    $result = Invoke-HostWrite POST "repos/$Owner/$Name/rulesets" $body
    if ($result.Status -lt 200 -or $result.Status -ge 300) { throw "Couldn't create the '$tagRulesetName' ruleset on ${Name}: $(Get-FailureReason $result)." }
    Write-Host "done: $summary"
}

# The text of a file as the contents API answers it: base64, with line breaks. $null when the answer isn't JSON, holds no
# base64 content, such as for a file over 1 MB, or isn't UTF-8 text.
function Get-ContentText([string]$Body) {
    try {
        $answer = $Body | ConvertFrom-Json -ErrorAction Stop
        if ($answer.encoding -ne 'base64' -or $null -eq $answer.content) { return $null }
        [Text.UTF8Encoding]::new($false, $true).GetString([Convert]::FromBase64String(($answer.content -replace '\s', '')))
    }
    catch { $null }
}

# The events a workflow's top-level on: key names, in order: one event (on: push), a list in brackets, the keys or items
# indented below it, or - items at its own indent, with quotes, comments and blank lines allowed. A mapping in braces, or
# no on: key, gives none.
function Get-WorkflowEvents([string]$Text) {
    $lines = @($Text -split '\r?\n')
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^(on|"on"|''on''):(.*)$') { continue }
        $rest = ($Matches[2] -replace '(^|\s)#.*$', '').Trim()
        $names = if ($rest.StartsWith('[')) { $rest.Trim('[', ']') -split ',' }
        elseif ($rest.StartsWith('{')) { @() }
        elseif ($rest) { @($rest) }
        else {
            $indent = -1
            @(for ($j = $i + 1; $j -lt $lines.Count; $j++) {
                $line = $lines[$j]
                if ($line -match '^\s*(#.*)?$') { continue }
                $null = $line -match '^(\s*)(.*)$'
                $lead = $Matches[1].Length
                $item = $Matches[2]
                # A line at column 0 ends the block, unless it is a - item of a sequence at the key's own indent.
                if (-not $lead -and -not ($indent -le 0 -and $item -match '^-(\s|$)')) { break }
                if ($indent -lt 0) { $indent = $lead }
                if ($lead -ne $indent) { continue }
                if ($item -match '^-\s*([^\s#]+)') { $Matches[1] }
                elseif ($item -match '^([^\s:#]+)\s*:') { $Matches[1] }
            })
        }
        return @($names | ForEach-Object { $_.Trim().Trim('"', "'") } | Where-Object { $_ -match '^[A-Za-z_]+$' })
    }
    @()
}

# Whether a workflow's text runs on a release event, or uploads release assets with gh, an upload action or the API
# on a line that isn't a comment. A gh release upload doesn't count when it attaches files to a draft the workflow
# made and publishes after: the last gh release create or publishing gh release edit command before it is a
# gh release create with --draft, and a later gh release edit command passes --draft=false. An immutable release is
# locked only once it is published.
function Test-ReleaseAssetWorkflow([string]$Text) {
    $code = $Text -replace '(?m)^\s*#.*$', ''
    if ((Get-WorkflowEvents $Text) -contains 'release' -or $code -match 'upload-release-asset|uploadReleaseAsset|action-gh-release') { return $true }
    $command = '^[ \t]*(-[ \t]+)?(run:[ \t]*)?gh[ \t]+release[ \t]+'
    $publish = $command + 'edit\b.*[ \t]--draft=false([ \t]|$)'
    $state = 'none'
    $lines = @($code -split '\r?\n')
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match ($command + 'create\b')) { $state = if ($lines[$i] -match '[ \t]--draft(=true)?([ \t]|$)') { 'draft' } else { 'published' } }
        elseif ($lines[$i] -match $publish) { $state = 'published' }
        elseif ($lines[$i] -match 'gh\s+release\s+upload') {
            if ($state -ne 'draft') { return $true }
            $published = $false
            for ($j = $i + 1; $j -lt $lines.Count; $j++) { if ($lines[$j] -match $publish) { $published = $true; break } }
            if (-not $published) { return $true }
        }
    }
    $false
}

# Whether a workflow's text uploads files to a published release, which an immutable one refuses for certain: a
# gh release upload that follows no gh release create --draft, or one the workflow has published since, or an upload
# action or the API in a workflow a release event starts. What Test-ReleaseAssetWorkflow counts beyond that, such as an
# action whose release may still be a draft, may work with immutable releases.
function Test-PublishedReleaseUpload([string]$Text) {
    # A command may go on over several lines, with a backslash in a shell or a backtick in PowerShell.
    $code = $Text -replace '(?m)^[ \t]*#.*$', '' -replace '[\\`][ \t]*\r?\n[ \t]*', ' '
    if ((Get-WorkflowEvents $Text) -contains 'release' -and $code -match 'upload-release-asset|uploadReleaseAsset|action-gh-release') { return $true }
    # An upload or a publish counts only where a command starts, not as text in a step's name or a message.
    $command = '(^[ \t]*(-[ \t]+)?(run:[ \t]*)?|(&&|\|\||;|\bthen\b|\bdo\b|\belse\b|\{)[ \t]*)((el)?if[ \t]+|while[ \t]+|until[ \t]+)?(![ \t]+)?([A-Za-z_]\w*=\S*[ \t]+)*gh[ \t]+release[ \t]+'
    # A create whose flags come from a variable may make a draft: --draft=$name, "${flags[@]}", @flags or a bare $flags
    # that is neither the tag nor the value of an option.
    $draftFlag = '[ \t](--draft(=true)?|-d)([ \t);"'']|$)|[ \t]--draft=["'']?\$|\$\{\w+\[[@*]\]\}|[ \t]@\w+([ \t]|$)' +
        '|(?<!\bcreate|[ \t](--title|-t|--notes|-n|--notes-file|-F|--notes-start-tag|--target|--repo|-R))[ \t]\$\{?\w+\}?([ \t]|$)'
    $draft = $false
    foreach ($line in $code -split '\r?\n') {
        # A draft counts wherever the line creates one; only a create that starts a command ends an earlier draft.
        if ($line -match 'gh[ \t]+release[ \t]+create\b' -and $line -match $draftFlag) { $draft = $true }
        elseif ($line -match ($command + 'create\b')) { $draft = $false }
        elseif ($line -match ($command + 'edit\b.*[ \t]--draft=false([ \t]|$)')) { $draft = $false }
        elseif ($line -match ($command + 'upload\b') -and -not $draft) { return $true }
    }
    $false
}

# Whether a step of a workflow's text uses github/codeql-action/analyze@ and uploads its results: its with: sets no
# upload, or something other than never, false and failure-only, which upload no result (the template's ADR-0951). A
# comment line counts for nothing.
# tools/Get-AdoptionChecklist.ps1, tools/adopt/Adoption.psm1 and template/.template/Update-Project.ps1 have deliberate
# copies of this function, since each runs on its own. Change the four together, or tests/Test-UpdateNotes.ps1 fails.
function Test-CodeQLUpload([string]$Text) {
    $lines = @($Text -split '\r?\n' | Where-Object { $_.Trim() -and $_ -notmatch '^[ \t]*#' })
    $indent = { param($line) $line.Length - $line.TrimStart(' ', "`t").Length }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^([ \t]*(?:-[ \t]+)?)uses:[ \t]*[''"]?github/codeql-action/analyze@') { continue }
        # The step runs from its dash to the next line that starts left of its keys.
        $keys = $Matches[1].Length
        $first = $i
        while ($first -gt 0 -and (& $indent $lines[$first]) -ge $keys) { $first-- }
        $last = $i
        while ($last + 1 -lt $lines.Count -and (& $indent $lines[$last + 1]) -ge $keys) { $last++ }
        $upload = ''
        $inputs = -1
        for ($j = $first; $j -le $last; $j++) {
            $line = if ($j -eq $first) { $lines[$j] -replace '^([ \t]*)-', '$1 ' } else { $lines[$j] }
            $at = & $indent $line
            if ($at -eq $keys) {
                # with: { upload: never } holds its inputs on its own line; a block with: holds them on deeper ones.
                $inputs = if ($line -match '^[ \t]*with:[ \t]*(#.*)?$') { 0 } else { -1 }
                if ($line -match '^[ \t]*with:[ \t]*\{(?:.*,)?[ \t]*upload:[ \t]*[''"]?([\w-]+)') { $upload = $Matches[1] }
                continue
            }
            if ($inputs -eq 0) { $inputs = $at }
            if ($at -eq $inputs -and $line -match '^[ \t]*upload:[ \t]*[''"]?([\w-]+)') { $upload = $Matches[1] }
        }
        if ($upload -notin 'never', 'false', 'failure-only') { return $true }
    }
    $false
}

# A workflow runs CodeQL on pull requests when its top-level on: names pull_request and an analyze step uploads its
# results, as the template's codeql.yml does: they then meet the code-scanning rule on every pull request, a fork's too
# (ADR-0044, ADR-0951). tools/Get-AdoptionChecklist.ps1's row 2.3 applies the same rules; a change to one belongs in
# both.
function Test-CodeQLWorkflow([string]$Text) {
    [bool](((Get-WorkflowEvents $Text) -contains 'pull_request') -and (Test-CodeQLUpload $Text))
}

# The text of a file on a repository's default branch: Text, or $null with Why, the reason it couldn't be read.
function Read-WorkflowFile([string]$Name, [string]$Branch, [string]$Path) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/${Path}?ref=$Branch"
    if ($read.Status -ne 200) { return [pscustomobject]@{ Text = $null; Why = "couldn't read ${Path}: $(Get-FailureReason $read)" } }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return [pscustomobject]@{ Text = $null; Why = "couldn't read ${Path}: the contents API sent no base64 UTF-8 text, such as for a file over 1 MB" } }
    [pscustomobject]@{ Text = $text; Why = $null }
}

# The text of each workflow file on a repository's default branch, as an ordered map of path to text. Why is the reason
# a folder or file couldn't be read, or $null; Texts is then empty.
function Read-WorkflowTexts([string]$Name, [string]$Branch) {
    $list = Invoke-HostApi gh "repos/$Owner/$Name/contents/.github/workflows?ref=$Branch"
    if ($list.Status -eq 404) { return [pscustomobject]@{ Texts = [ordered]@{}; Why = $null } }
    $items = $null
    if ($list.Status -eq 200) { try { $items = @($list.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $items = $null } }
    if ($list.Status -ne 200 -or $null -eq $items) {
        $reason = if ($list.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $list }
        return [pscustomobject]@{ Texts = [ordered]@{}; Why = "couldn't read .github/workflows: $reason" }
    }
    $texts = [ordered]@{}
    foreach ($item in $items) {
        if ($item.type -ne 'file' -or $item.name -notmatch '\.ya?ml$') { continue }
        $file = Read-WorkflowFile $Name $Branch $item.path
        if ($file.Why) { return [pscustomobject]@{ Texts = [ordered]@{}; Why = $file.Why } }
        $texts[$item.path] = $file.Text
    }
    [pscustomobject]@{ Texts = $texts; Why = $null }
}

# The workflow files of a repository's default branch whose text $Match accepts. Why is the reason a folder or file
# couldn't be read, or $null.
function Find-MatchingWorkflows([string]$Name, [string]$Branch, [scriptblock]$Match) {
    $read = Read-WorkflowTexts $Name $Branch
    if ($read.Why) { return [pscustomobject]@{ Files = @(); Why = $read.Why } }
    [pscustomobject]@{ Files = @($read.Texts.Keys | Where-Object { & $Match $read.Texts[$_] }); Why = $null }
}

# The anchored pattern a job name: built with ${{ }} expressions gives: each expression matches any text, the rest of
# the name matches as written. Test-JobDefined and Test-CheckMentioned both read a name through it, so they never read
# the same name differently.
function ConvertTo-NamePattern([string]$Name) {
    '^' + ((@($Name -split '\$\{\{.*?\}\}') | ForEach-Object { [regex]::Escape($_) }) -join '.+') + '\z'
}

# The check names a job reports when its name: holds ${{ matrix.<key> }} expressions, from the lines of its block: one
# name for each combination of the plain lists its matrix: gives those keys, such as "Oracle (ubuntu-latest)" and
# "Oracle (windows-latest)" for "Oracle (${{ matrix.os }})". $null when it can't tell exactly, as when the name holds
# another expression, a key's value isn't a plain list, or the matrix has include: or exclude:, so the caller matches
# the name as a pattern instead.
function Expand-JobName([string]$JobName, [string[]]$Lines) {
    $keys = [ordered]@{}
    $inMatrix = $false
    $current = $null
    foreach ($line in $Lines) {
        if ($line -match '^\s*(#.*)?$') { continue }
        if ($line -match '^      matrix:[ \t]*(#.*)?$') { $inMatrix = $true; $current = $null; continue }
        if ($line -match '^ {0,6}\S') { $inMatrix = $false; $current = $null; continue }
        if (-not $inMatrix) { continue }
        if ($line -match '^ {8}([A-Za-z_][A-Za-z0-9_-]*):[ \t]*\[(.*)\][ \t]*(#.*)?$') {
            $keys[$Matches[1]] = @($Matches[2] -split ',' | ForEach-Object { ($_.Trim() -replace '^([''"])(.*)\1$', '$2') } | Where-Object { $_ -ne '' })
            $current = $null
        }
        elseif ($line -match '^ {8}([A-Za-z_][A-Za-z0-9_-]*):[ \t]*(#.*)?$') { $current = $Matches[1]; $keys[$current] = @() }
        elseif ($line -match '^ {8}([A-Za-z_][A-Za-z0-9_-]*):') { $keys[$Matches[1]] = $null; $current = $null }
        elseif ($current -and $line -match '^ {8,}-[ \t]+(.+?)[ \t]*(#.*)?$') { $keys[$current] += ($Matches[1] -replace '^([''"])(.*)\1$', '$2') }
    }
    if ($keys.Contains('include') -or $keys.Contains('exclude')) { return $null }
    $used = @([regex]::Matches($JobName, '\$\{\{\s*matrix\.([A-Za-z_][A-Za-z0-9_-]*)\s*\}\}') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    $rest = [regex]::Replace($JobName, '\$\{\{\s*matrix\.[A-Za-z_][A-Za-z0-9_-]*\s*\}\}', '')
    if (-not $used.Count -or $rest.Contains('${{')) { return $null }
    $names = @($JobName)
    foreach ($key in $used) {
        if ($null -eq $keys[$key] -or -not @($keys[$key]).Count -or @($keys[$key] | Where-Object { $_.Contains('${{') -or $_ -match '^[\[{]' }).Count) { return $null }
        $pattern = '\$\{\{\s*matrix\.' + [regex]::Escape($key) + '\s*\}\}'
        $names = @($names | ForEach-Object { $name = $_; @($keys[$key] | ForEach-Object { [regex]::Replace($name, $pattern, $_.Replace('$', '$$')) }) })
    }
    , @($names | Select-Object -Unique)
}

# Whether a job of this workflow reports the check $Context on pull requests (ADR-0068): the workflow runs on
# pull_request and a job's name: is $Context, or a job with no name: and no strategy: has $Context as its id. A name:
# built with ${{ matrix.<key> }} expressions is each name Expand-JobName gives, and when it can't tell, any text for
# each expression, as Test-CheckMentioned reads it.
function Test-JobDefined([string]$Text, [string]$Context) {
    if ((Get-WorkflowEvents $Text) -notcontains 'pull_request') { return $false }
    $lines = @($Text -split '\r?\n')
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^jobs:[ \t]*(#.*)?$') { $start = $i; break } }
    if ($start -lt 0) { return $false }
    $id = $null
    $block = [Collections.Generic.List[string]]::new()
    $jobs = [Collections.Generic.List[object]]::new()
    for ($i = $start + 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -match '^  ([A-Za-z_][A-Za-z0-9_-]*):[ \t]*(#.*)?$') {
            if ($null -ne $id) { $jobs.Add([pscustomobject]@{ Id = $id; Lines = @($block) }) }
            $id = $Matches[1]
            $block = [Collections.Generic.List[string]]::new()
            continue
        }
        if ($line -match '^\S' -and $line -notmatch '^#') { break }
        if ($null -ne $id) { $block.Add($line) }
    }
    if ($null -ne $id) { $jobs.Add([pscustomobject]@{ Id = $id; Lines = @($block) }) }
    foreach ($job in $jobs) {
        $jobName = $null
        $matrix = $false
        foreach ($line in $job.Lines) {
            if ($null -eq $jobName -and $line -match '^    name:[ \t]*(.+?)[ \t]*(#.*)?$') { $jobName = $Matches[1] -replace '^([''"])(.*)\1$', '$2' }
            if ($line -match '^    strategy:') { $matrix = $true }
        }
        if ($jobName -ceq $Context) { return $true }
        if ($jobName -and $jobName.Contains('${{')) {
            $names = Expand-JobName $jobName $job.Lines
            if ($null -ne $names) { if ($names -ccontains $Context) { return $true } }
            else {
                if ($Context -cmatch (ConvertTo-NamePattern $jobName)) { return $true }
            }
        }
        if (-not $jobName -and -not $matrix -and $job.Id -ceq $Context) { return $true }
    }
    $false
}

# Whether the workflow's pull_request trigger filters by paths, so a job of it reports nothing on a pull request the filter
# skips; an unrecognized form counts as filtered (ADR-0068).
function Test-PullRequestPathFilter([string]$Text) {
    $lines = @($Text -split '\r?\n')
    $start = -1
    $rest = ''
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^(["'']?)on\1:(.*)$') { $start = $i; $rest = ($Matches[2] -replace '(^|\s)#.*$', '').Trim(); break }
    }
    if ($start -lt 0) { return $false }
    if ($rest.StartsWith('{')) {
        # A flow mapping that goes on past the on: line is a form this doesn't read, so it counts as filtered.
        if (-not $rest.EndsWith('}')) { return $true }
        return [bool]($rest -match 'pull_request' -and $rest -match 'paths')
    }
    for ($i = $start + 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -match '^\s*(#.*)?$') { continue }
        if ($line -match '^\S') { break }
        if ($line -notmatch '^(\s+)(["'']?)pull_request\2[ \t]*:(.*)$') { continue }
        $indent = $Matches[1].Length
        $after = ($Matches[3] -replace '(^|\s)#.*$', '').Trim()
        if ($after -match 'paths') { return $true }
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
            $inner = $lines[$j]
            if ($inner -match '^\s*(#.*)?$') { continue }
            $null = $inner -match '^(\s*)'
            if ($Matches[1].Length -le $indent) { break }
            if ($inner -match '^\s+(["'']?)paths(-ignore)?\1[ \t]*:') { return $true }
        }
        return $false
    }
    $false
}

# Whether any of $Texts names the check $Context: its text, less a matrix suffix such as " (ubuntu-latest)", or each
# part of a reusable workflow's "caller / callee" name, appears in the text (ordinal), or a name: built with ${{ }}
# expressions frames it, such as "Build ${{ matrix.os }}" for "Build ubuntu-latest". A check no workflow names never
# reports (ADR-0068). With -Whole, a part counts only as the whole of a YAML key, value or list item on a line of its
# own, so build matches neither build-and-test nor "run: dotnet build".
function Test-CheckMentioned([string[]]$Texts, [string]$Context, [switch]$Whole) {
    $base = $Context -replace '\s+\([^()]*\)$', ''
    $parts = @($base -split ' / ' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    foreach ($text in $Texts) {
        foreach ($part in $parts) {
            $alone = '(?m)^[ \t]*(?:-[ \t]+)?(?:[\w-]+:[ \t]+)?([''"]?)' + [regex]::Escape($part) + '\1:?[ \t]*(?:#.*)?\r?$'
            if ($(if ($Whole) { $text -cmatch $alone } else { $text.Contains($part, [StringComparison]::Ordinal) })) { return $true }
        }
        foreach ($nameLine in [regex]::Matches($text, '(?m)^[ \t]+name:[ \t]*(.*\$\{\{.*?)[ \t]*\r?$')) {
            $value = ($nameLine.Groups[1].Value -replace '[ \t]+#.*$', '') -replace '^([''"])(.*)\1$', '$2'
            $pattern = ConvertTo-NamePattern $value
            foreach ($part in $parts) { if ($part -cmatch $pattern) { return $true } }
        }
    }
    $false
}

# Whether "Protect main" can take a merge queue and drop the up-to-date requirement (the template's ADR-0904). Checks
# is $true when $Required holds a check and each is a GitHub Actions check that reports in a merge queue: one of the
# workflows on $Branch that define its job runs on merge_group, or, where none defines it, one that names it whole does.
# Reader is $true when the repository's .template/Test-MergeGate.ps1, or the template repository's
# template/.template/Test-MergeGate.ps1, holds $queueReaderMark. Why says what keeps either $false.
function Get-QueueReadiness([string]$Name, [string]$Branch, [object[]]$Required) {
    $why = @()
    $checks = $false
    if (-not $Required.Count) { $why += 'it requires no check for the queue to run' }
    else {
        $read = Read-WorkflowTexts $Name $Branch
        if ($read.Why) { $why += $read.Why }
        else {
            $texts = @($read.Texts.Values)
            $blocked = @($Required | Where-Object {
                    $context = $_.context
                    if ($_.integration_id -ne $actionsAppId) { return $true }
                    $defining = @($texts | Where-Object { Test-JobDefined $_ $context })
                    if (-not $defining.Count) { $defining = @($texts | Where-Object { Test-CheckMentioned @($_) $context -Whole }) }
                    -not @($defining | Where-Object { (Get-WorkflowEvents $_) -contains 'merge_group' }).Count
                } | ForEach-Object { $_.context })
            if ($blocked.Count) { $why += "these required checks report in no merge queue, since no GitHub Actions workflow on $Branch that defines or names them has merge_group in its on: key: $($blocked -join ', ')" }
            else { $checks = $true }
        }
    }
    $reader = Test-QueueReader $Name $Branch
    if (-not $reader) { $why += "its .template/Test-MergeGate.ps1 doesn't count a merge queue in place of the up-to-date requirement yet, which a template update brings" }
    [pscustomobject]@{ Checks = $checks; Reader = $reader; Why = $why -join '; ' }
}

# Whether the repository's .template/Test-MergeGate.ps1, or the template repository's
# template/.template/Test-MergeGate.ps1, holds $queueReaderMark, so its gate counts a merge queue that merges one pull
# request at a time in place of the up-to-date requirement (the template's ADR-0904).
function Test-QueueReader([string]$Name, [string]$Branch) {
    foreach ($path in '.template/Test-MergeGate.ps1', 'template/.template/Test-MergeGate.ps1') {
        $file = Read-WorkflowFile $Name $Branch $path
        if ($file.Text -and $file.Text.Contains($queueReaderMark)) { return $true }
    }
    $false
}

# What "Protect main" does about its merge queue and its up-to-date requirement (the template's ADR-0904), from the
# merge_queue rule it has ($null for none) and Get-QueueReadiness's answer ($null when it wasn't read): a merge: auto or
# public repository gets a queue once its checks run on merge_group, a merge: person one only once its gate counts the
# queue, and the requirement is off only beside a queue such a gate counts. Add is $true when it gets $mergeQueueRule,
# Queued when it has or gets a queue, and Strict whether its required checks must pass on an up-to-date branch.
function Get-QueueDecision($Queue, $Ready, [bool]$MergeQueue, [bool]$Public) {
    $add = -not $Queue -and ($MergeQueue -or $Public) -and [bool]$Ready.Checks -and ($MergeQueue -or [bool]$Ready.Reader)
    $queued = [bool]$Queue -or $add
    [pscustomobject]@{ Add = $add; Queued = $queued; Strict = -not ($queued -and [bool]$Ready.Reader) }
}

# Whether a merge_queue rule merges another way than $Method, or more pull requests at a time, than $queueTuning says
# (the template's ADR-0904). No rule, or a rule without parameters, needs no tuning.
function Test-QueueNeedsTuning($Queue, [string]$Method = $queueTuning.merge_method) {
    [bool]($Queue -and $Queue.parameters -and ($Queue.parameters.merge_method -ne $Method -or [int]$Queue.parameters.max_entries_to_merge -ne $queueTuning.max_entries_to_merge))
}

# Sets a merge_queue rule's parameters to $queueTuning's values, merging by $Method (the template's ADR-0904). Returns
# nothing.
function Set-QueueTuning($Queue, [string]$Method = $queueTuning.merge_method) {
    foreach ($key in $queueTuning.Keys) { $Queue.parameters | Add-Member -NotePropertyName $key -NotePropertyValue $queueTuning[$key] -Force }
    $Queue.parameters | Add-Member -NotePropertyName merge_method -NotePropertyValue $Method -Force
}

# The way a ruleset's merge queue merges (the template's ADR-0921): with a merge commit where its pull request rule
# allows one or names no merge method, as "Protect main" does, else by squashing, else by rebasing, so a queue merges as
# the ruleset already lets a pull request merge.
function Get-QueueMethod($Ruleset) {
    $pull = @($Ruleset.rules | Where-Object type -eq 'pull_request')[0]
    $allowed = @(if ($pull -and $pull.parameters) { @($pull.parameters.allowed_merge_methods) | Where-Object { $_ } })
    if (-not $allowed.Count -or $allowed -contains 'merge') { return 'MERGE' }
    if ($allowed -contains 'squash') { return 'SQUASH' }
    'REBASE'
}

# A copy of $mergeQueueRule that merges by $Method.
function New-MergeQueueRule([string]$Method) {
    $parameters = @{}
    foreach ($key in $mergeQueueRule.parameters.Keys) { $parameters[$key] = $mergeQueueRule.parameters[$key] }
    $parameters.merge_method = $Method
    @{ type = 'merge_queue'; parameters = $parameters }
}

# The required checks the repository's manifest gives "Protect main" (ADR-0068), or $null for a repository with no
# .copier-answers.yml, which keeps today's behavior. Required is every check $Own already requires, in order, plus the checks
# the answers imply (Get-RequiredContexts, minus the sign-off check) that a workflow on $Branch defines; Added is the
# checks it adds, Removed those it drops, Waiting those whose job no workflow defines yet, Others the required GitHub
# Actions checks the answers don't imply whose job a workflow defines, and Changed whether Required differs from what
# $Own requires. Why, when it isn't $null, says why Required is what $Own requires and nothing changes.
# NoMergeGroup lists the checks of Required whose job only workflows that don't run on merge_group define.
function Get-ManifestChecks([string]$Name, [string]$Branch, $Own) {
    $answers = Invoke-HostApi gh "repos/$Owner/$Name/contents/.copier-answers.yml?ref=$Branch"
    if ($answers.Status -eq 404) { return $null }
    $rule = if ($Own) { @($Own.rules | Where-Object type -eq 'required_status_checks')[0] } else { $null }
    $existing = @(if ($rule) { $rule.parameters.required_status_checks })
    $kept = @($existing | ForEach-Object {
        $entry = @{ context = $_.context }
        if ($null -ne $_.integration_id) { $entry.integration_id = $_.integration_id }
        $entry
    })
    $keep = { param($why) [pscustomobject]@{ Required = $kept; Changed = $false; Added = @(); Removed = @(); Waiting = @(); Others = @(); NoMergeGroup = @(); Why = $why } }
    if ($answers.Status -ne 200) { return & $keep "couldn't read .copier-answers.yml: $(Get-FailureReason $answers)" }
    $text = Get-ContentText $answers.Body
    if ($null -eq $text) { return & $keep "couldn't read .copier-answers.yml: the contents API sent no base64 UTF-8 text" }
    if ($rule -and -not $rule.parameters) { return & $keep 'its required checks rule came without parameters' }
    $workflows = Read-WorkflowTexts $Name $Branch
    if ($workflows.Why) { return & $keep $workflows.Why }
    $wanted = @(Get-RequiredContexts $text | Where-Object { $_ -cne $signOffCheck })
    $present = @($wanted | Where-Object { $context = $_; @($workflows.Texts.Values | Where-Object { Test-JobDefined $_ $context }).Count })
    $waiting = @($wanted | Where-Object { $present -cnotcontains $_ })
    # A check no workflow names never reports, so it blocks every merge; the change that removed its job was reviewed as
    # a change to the gate (ADR-0064, ADR-0068). Only a GitHub Actions check is judged this way: one with no app may come
    # from an outside CI app, so it stays.
    $texts = @($workflows.Texts.Values)
    $required = @()
    $removed = @()
    foreach ($entry in $kept) {
        if ($entry.integration_id -ne $actionsAppId) { $required += $entry }
        elseif (Test-CheckMentioned $texts $entry.context) { $required += $entry }
        else { $removed += $entry.context }
    }
    $added = @()
    foreach ($context in $present) {
        if (@($existing | Where-Object { $_.context -ceq $context -and ($null -eq $_.integration_id -or $_.integration_id -eq $actionsAppId) }).Count) { continue }
        $required += @{ context = $context; integration_id = $actionsAppId }
        $added += $context
    }
    # A required check whose job only workflows without merge_group in their on: key define never reports in a merge
    # queue, so it blocks every merge through one (ADR-0064); a check no workflow defines isn't judged.
    $noGroup = @($required | ForEach-Object { $_.context } | Where-Object {
            $context = $_
            $defining = @($texts | Where-Object { Test-JobDefined $_ $context })
            $defining.Count -and -not @($defining | Where-Object { (Get-WorkflowEvents $_) -contains 'merge_group' }).Count
        })
    # A required GitHub Actions check the answers don't imply whose job a workflow defines, beside a check that waits,
    # may be the same job under another name, as in a repository that adopted the template with a CI job of its own.
    $others = @(@($required | Where-Object { $_.integration_id -eq $actionsAppId -and $wanted -cnotcontains $_.context }) | ForEach-Object { $_.context } | Where-Object {
            $context = $_
            @($texts | Where-Object { Test-JobDefined $_ $context }).Count
        })
    [pscustomobject]@{ Required = $required; Changed = [bool]($added.Count -or $removed.Count); Added = $added; Removed = $removed; Waiting = $waiting; Others = $others; NoMergeGroup = $noGroup; Why = $null }
}

# The workflow files of a repository's default branch that run on a release event or upload release assets, which an
# immutable release refuses once it is published. Why is the reason a folder or file couldn't be read, or $null.
function Find-ReleaseAssetWorkflows([string]$Name, [string]$Branch) { Find-MatchingWorkflows $Name $Branch { param($text) Test-ReleaseAssetWorkflow $text } }

# The workflow files of the default branch that run CodeQL on pull requests (Test-CodeQLWorkflow).
function Find-CodeQLWorkflows([string]$Name, [string]$Branch) { Find-MatchingWorkflows $Name $Branch { param($text) Test-CodeQLWorkflow $text } }

# Immutable releases already on refuse the files a workflow attaches after a release is published. Turns them off where
# the repository contradicts them (the template's ADR-0930): $Mutable is its mutable_releases answer, as
# Read-MutableReleases read it, or a workflow uploads files to a published release. A workflow that only runs on a
# release event, or whose upload may go to a draft, may work with them, so it gets a notice with the command instead.
# $Enforced says the organization enforces them, so GitHub lets no repository turn them off.
function Set-MutableReleases([string]$Name, [string]$Branch, $Mutable, [bool]$Enforced) {
    $read = Read-WorkflowTexts $Name $Branch
    $uploads = @($read.Texts.Keys | Where-Object { Test-PublishedReleaseUpload $read.Texts[$_] })
    $why = if ($Mutable.Mutable) { 'its .copier-answers.yml answers mutable_releases: true' }
    elseif ($uploads.Count) { "these workflows upload files to a published release, which an immutable release refuses: $($uploads -join ', ')" }
    if ($why) {
        $state = if ($Enforced) { 'the organization enforces immutable releases (enforced_by_owner), so an owner changes that in its settings' } else { $false }
        Set-SecuritySetting $Name "immutable releases turned off, since $why" $state DELETE "repos/$Owner/$Name/immutable-releases"
        return
    }
    Write-Host "${Name}: immutable releases: already set"
    if ($read.Why) { Write-Host "${Name}: couldn't read the workflows to check them against its immutable releases ($($read.Why))" }
    if ($Mutable.Why) { Write-Host "${Name}: couldn't read .copier-answers.yml to check its mutable_releases answer against its immutable releases ($($Mutable.Why))" }
    $files = @($read.Texts.Keys | Where-Object { Test-ReleaseAssetWorkflow $read.Texts[$_] })
    if ($files.Count) {
        Write-Host "${Name}: notice: immutable releases are on, and these workflows run on a release event or upload release assets, which an immutable release refuses once it is published: $($files -join ', '). They may work with immutable releases, so this run leaves them on; to turn them off, run: gh api -X DELETE repos/$Owner/$Name/immutable-releases"
    }
}

# Reads the Actions policies at $Path (a repository's or an organization's). A repository's list is an object,
# { total_count, policies }, whose items leave out their conditions and rules, which a read by its id gives; a bare array
# is read too. Why is the reason a policy couldn't be read, or $null. Status is the HTTP status of the read that failed, or of the list when none did, and $null when a call got no response.
function Read-EventPolicies([string]$Path) {
    $list = Invoke-HostApi gh "${Path}?per_page=100"
    $answer = $null
    if ($list.Status -eq 200) { try { $answer = $list.Body | ConvertFrom-Json -NoEnumerate -ErrorAction Stop } catch { $answer = $null } }
    if ($list.Status -ne 200 -or $null -eq $answer) {
        $reason = if ($list.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $list }
        return [pscustomobject]@{ Policies = @(); Why = "couldn't read its Actions policies: $reason"; Status = $list.Status }
    }
    $policies = [Collections.Generic.List[object]]::new()
    foreach ($item in @(if ($answer -is [array]) { $answer } else { $answer.policies })) {
        if ($null -eq $item) { continue }
        if ($null -eq $item.rules) {
            $one = Invoke-HostApi gh "$Path/$($item.id)"
            $full = $null
            if ($one.Status -eq 200) { try { $full = $one.Body | ConvertFrom-Json -ErrorAction Stop } catch { $full = $null } }
            if ($null -eq $full) {
                $reason = if ($one.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $one }
                return [pscustomobject]@{ Policies = @(); Why = "couldn't read Actions policy $($item.id): $reason"; Status = $one.Status }
            }
            $item = $full
        }
        $policies.Add($item)
    }
    [pscustomobject]@{ Policies = @($policies); Why = $null; Status = $list.Status }
}

# Whether a policy's condition (repository_name or workflow_path) covers $Value: a missing condition covers everything,
# and ~ALL every repository.
function Test-ConditionCovers($Condition, [string]$Value) {
    if ($null -eq $Condition) { return $true }
    $include = @($Condition.include | Where-Object { $_ })
    $exclude = @($Condition.exclude | Where-Object { $_ })
    if ($Value -eq '~ALL') { return ($include -contains '~ALL' -and -not $exclude.Count) }
    [bool](@($include | Where-Object { $_ -eq '~ALL' -or $Value -like $_ }).Count -and -not @($exclude | Where-Object { $Value -like $_ }).Count)
}

# Whether an Actions policy is active and allows every event of $Events for each workflow file in $Paths and, when $Repo
# is set, for that repository. See Test-ConditionCovers for the conditions.
function Test-AllowsEvents($Policy, [string[]]$Paths, [string[]]$Events, [string]$Repo = '') {
    if ($Policy.enforcement -ne 'active') { return $false }
    $allowed = @($Policy.rules | Where-Object { $_.type -eq 'restrict_action_events' } | ForEach-Object { @($_.parameters.allowed_events) })
    if (-not $Events.Count -or @($Events | Where-Object { $allowed -notcontains $_ }).Count) { return $false }
    if ($Repo -and -not (Test-ConditionCovers $Policy.conditions.repository_name $Repo)) { return $false }
    foreach ($path in $Paths) {
        if (-not (Test-ConditionCovers $Policy.conditions.workflow_path $path)) { return $false }
    }
    $true
}

# The body of the event policy to create or update: the two code-review workflows, $Events, and with -Organization every
# repository.
function New-EventPolicyBody([string[]]$Events = $codeReviewEvents, [switch]$Organization) {
    $conditions = [ordered]@{ workflow_path = @{ include = $codeReviewWorkflows; exclude = @() } }
    if ($Organization) { $conditions.repository_name = @{ include = @('~ALL'); exclude = @() } }
    @{ name = $eventPolicyName; enforcement = 'active'; conditions = $conditions; rules = @(@{ type = 'restrict_action_events'; parameters = @{ allowed_events = $Events } }) }
}

# What keeps the baseline's own event policy from doing its job, one phrase per gap: not active, an event of $Events
# it doesn't allow, or a code-review workflow it doesn't cover. None when it does its job.
function Get-EventPolicyGaps($Policy, [string[]]$Events) {
    if ($Policy.enforcement -ne 'active') { "its enforcement is $($Policy.enforcement)" }
    $allowed = @($Policy.rules | Where-Object { $_.type -eq 'restrict_action_events' } | ForEach-Object { @($_.parameters.allowed_events) })
    $missing = @($Events | Where-Object { $allowed -notcontains $_ })
    if ($missing.Count) { "it doesn't allow $($missing -join ', ')" }
    $uncovered = @($codeReviewWorkflows | Where-Object { -not (Test-ConditionCovers $Policy.conditions.workflow_path $_) })
    if ($uncovered.Count) { "it doesn't cover $($uncovered -join ', ')" }
}

# GitHub's approval policy for workflows from fork pull requests: first_time_contributors_new_to_github asks approval
# only of a contributor new to GitHub, so an established contributor's workflows run without a maintainer's approval.
# all_external_contributors is stricter and is never replaced, as projects with self-hosted runners or pull_request
# workflows that use secrets keep it. Only first_time_contributors is raised; a value this script doesn't know, or one
# it can't read, is reported and left as it is.
$forkApprovalLabel = 'fork pull request workflows approved only for first-time contributors new to GitHub'
$forkApprovalPolicy = 'first_time_contributors_new_to_github'
$forkApprovalNotice = "notice: a repository with a self-hosted runner or a pull_request workflow that uses secrets must keep all_external_contributors, and this script checks for neither (the template's ADR-0039)"
# With -Strict, where the contribution policy isn't open, all_external_contributors is the only policy that counts as
# set, and the two looser ones GitHub offers are raised to it.
function Get-ForkApprovalState($Response, [switch]$Strict) {
    if ($Response.Status -ne 200) { return Get-SettingState $Response { $true } }
    try { $policy = "$(($Response.Body | ConvertFrom-Json -ErrorAction Stop).approval_policy)" }
    catch { return "couldn't read it: an answer that is not JSON" }
    $set = if ($Strict) { @('all_external_contributors') } else { @($forkApprovalPolicy, 'all_external_contributors') }
    $raised = if ($Strict) { @($forkApprovalPolicy, 'first_time_contributors') } else { @('first_time_contributors') }
    if ($policy -in $set) { return $true }
    if ($policy -in $raised) { return $false }
    if ($policy) { return "couldn't read it: an approval policy this script doesn't know ('$policy'), left as it is" }
    "couldn't read it: the answer has no approval_policy"
}

# The mutable_releases answer in the default branch's .copier-answers.yml, which keeps the repository's releases mutable
# as -SkipImmutableReleases does for one run (the template's ADR-0903). Mutable is $true only for the answer true, as
# Copier writes it, and $false without the file or the answer; Why is why the file couldn't be read, and $null when it
# was read or isn't there.
function Read-MutableReleases([string]$Name, $Info) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/.copier-answers.yml?ref=$($Info.default_branch)"
    if ($read.Status -eq 404) { return [pscustomobject]@{ Mutable = $false; Why = $null } }
    if ($read.Status -ne 200) { return [pscustomobject]@{ Mutable = $false; Why = Get-FailureReason $read } }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return [pscustomobject]@{ Mutable = $false; Why = 'the contents API sent no base64 UTF-8 text' } }
    $line = [regex]::Match($text, '(?m)^mutable_releases:[ \t]*([^\r\n]*?)[ \t]*\r?$')
    $value = if ($line.Success) { ($line.Groups[1].Value -replace '\s+#.*$', '').Trim().Trim('"', "'") } else { '' }
    [pscustomobject]@{ Mutable = $value -ceq 'true'; Why = $null }
}

# Sets one security setting where Get-SettingState read it as off, and prints the outcome on one line. A refusal is
# reported, not thrown: each setting stands on its own, so the next one is still tried.
function Set-SecuritySetting {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Label, $State, [string]$Method, [string]$Path, [hashtable]$Body)
    if ($State -is [string]) { Write-Host "${Name}: ${Label}: not available ($State)"; return }
    if ($State) { Write-Host "${Name}: ${Label}: already set"; return }
    if (-not $PSCmdlet.ShouldProcess($Name, "set $Label")) { Write-Host "${Name}: ${Label}: would set"; return }
    $result = Invoke-HostWrite $Method $Path $Body
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${Name}: ${Label}: set" }
    else { Write-Host "${Name}: ${Label}: not available ($(Get-FailureReason $result))" }
}

# The security settings a public project should have, in an order where each one's prerequisite comes first: Dependabot
# security updates need Dependabot alerts. None costs money. Secret scanning and its push protection are free on a
# public repository only, so one that isn't public is left out with the reason, rather than spending a GitHub Secret
# Protection seat. The rest the API decides: a setting it won't read, or refuses to change, is reported as not
# available with its answer, such as private vulnerability reporting on a private repository, or a token setting its
# organization fixes (HTTP 409).
function Set-SecuritySettings([string]$Name, $Info, [string]$Policy = '') {
    $base = "repos/$Owner/$Name"
    # GitHub's "Allow GitHub Actions to create and approve pull requests" is off everywhere: a workflow that can approve
    # lets any writer's workflow approve its own pull request, which a required approval would then count (the
    # template's ADR-0036).
    $label = 'read-only workflow token, and Actions not approving pull requests'
    $state = Get-SettingState (Invoke-HostApi gh "$base/actions/permissions/workflow") { param($answer) $answer.default_workflow_permissions -eq 'read' -and -not [bool]$answer.can_approve_pull_request_reviews }
    Set-SecuritySetting $Name $label $state PUT "$base/actions/permissions/workflow" @{ default_workflow_permissions = 'read'; can_approve_pull_request_reviews = $false }
    # A repository whose contribution policy isn't open takes no outside pull request, so every outside contributor's
    # workflows wait for a maintainer (the template's ADR-0052, which amends ADR-0039 for it).
    if ($Policy -in $closedContributionPolicies) {
        $label = "fork pull request workflows approved for every outside contributor (the contribution policy is $Policy)"
        $state = Get-ForkApprovalState (Invoke-HostApi gh "$base/actions/permissions/fork-pr-contributor-approval") -Strict
        Set-SecuritySetting $Name $label $state PUT "$base/actions/permissions/fork-pr-contributor-approval" @{ approval_policy = 'all_external_contributors' }
    }
    else {
        $state = Get-ForkApprovalState (Invoke-HostApi gh "$base/actions/permissions/fork-pr-contributor-approval")
        if ($state -is [bool] -and -not $state) { Write-Host "${Name}: $forkApprovalNotice" }
        Set-SecuritySetting $Name $forkApprovalLabel $state PUT "$base/actions/permissions/fork-pr-contributor-approval" @{ approval_policy = $forkApprovalPolicy }
    }

    $features = [ordered]@{ secret_scanning = 'secret scanning'; secret_scanning_push_protection = 'secret scanning push protection' }
    foreach ($feature in $features.Keys) {
        $state = if ($Info.private) { "the repository isn't public, and one that isn't needs the paid GitHub Secret Protection for it" }
        else { "$($Info.security_and_analysis.$feature.status)" -eq 'enabled' }
        Set-SecuritySetting $Name $features[$feature] $state PATCH $base @{ security_and_analysis = @{ $feature = @{ status = 'enabled' } } }
    }

    $state = Get-SettingState (Invoke-HostApi gh "$base/vulnerability-alerts") { $true } -On 204 -Off 404
    Set-SecuritySetting $Name 'Dependabot alerts' $state PUT "$base/vulnerability-alerts"
    $state = Get-SettingState (Invoke-HostApi gh "$base/automated-security-fixes") { param($answer) $answer.enabled } -Off 404
    Set-SecuritySetting $Name 'Dependabot security updates' $state PUT "$base/automated-security-fixes"
    $state = Get-SettingState (Invoke-HostApi gh "$base/private-vulnerability-reporting") { param($answer) $answer.enabled }
    Set-SecuritySetting $Name 'private vulnerability reporting' $state PUT "$base/private-vulnerability-reporting"
    # Immutable releases: GitHub then signs an attestation of each release it publishes, which gh release verify checks
    # (the template's ADR-0028). release-provenance.yml attaches a library's packages to its release after it is
    # published, which an immutable release refuses, so such a repository is left as it is. So is one with a workflow
    # that runs on a release event or uploads release assets, or one the script can't read.
    $read = Invoke-HostApi gh "$base/immutable-releases"
    $state = Get-SettingState $read { param($answer) $answer.enabled }
    if ($SkipImmutableReleases -and $state -is [bool] -and -not $state) { $state = '-SkipImmutableReleases leaves them off' }
    if ($state -is [bool] -and -not $state) {
        # Only a 404 says the file is absent: any other answer leaves the setting as it is, and says why.
        $provenance = (Invoke-HostApi gh "$base/contents/.github/workflows/release-provenance.yml?ref=$($Info.default_branch)").Status
        if ($provenance -eq 200) { $state = 'release-provenance.yml attaches packages to a release after it is published, which an immutable release refuses' }
        elseif ($provenance -ne 404) { $state = "couldn't read .github/workflows/release-provenance.yml: $(if ($provenance) { "HTTP $provenance" } else { 'no response' })" }
    }
    if ($state -is [bool] -and -not $state) {
        $found = Find-ReleaseAssetWorkflows $Name $Info.default_branch
        if ($found.Why) { $state = $found.Why }
        elseif ($found.Files.Count) { $state = "these workflows run on a release event or upload release assets, which an immutable release refuses once it is published: $($found.Files -join ', ')" }
    }
    # The repository's own mutable_releases answer leaves them off, as -SkipImmutableReleases does for one run (the
    # template's ADR-0903).
    $mutable = if ($state -is [bool]) { Read-MutableReleases $Name $Info } else { $null }
    if ($state -is [bool] -and -not $state) {
        if ($mutable.Why) { $state = "couldn't read .copier-answers.yml: $($mutable.Why)" }
        elseif ($mutable.Mutable) { $state = 'its .copier-answers.yml answers mutable_releases: true, which leaves them off' }
    }
    if ($state -is [bool] -and $state) { Set-MutableReleases $Name $Info.default_branch $mutable ([bool]($read.Body | ConvertFrom-Json).enforced_by_owner) }
    else { Set-SecuritySetting $Name 'immutable releases' $state PUT "$base/immutable-releases" }
}

# "Allow auto-merge", which the template's code-review-auto-merge.yml needs to have a Dependabot bump of NCode Review
# merge itself once the required checks pass. GitHub reports it with the repository only to someone who may change it,
# so an answer without it is reported, not written. Under merge: auto in AGENTS.md's Landing section it is turned on only
# once the merge gate is complete (template/.template/Test-MergeGate.ps1 -WithoutAutoMerge, which checks every part of
# the gate but this setting); until then it is left off, and one already on is left on with a notice, since
# code-review-auto-merge.yml needs it and the landing stage checks the gate itself (the template's ADR-0064). Under
# merge: person it is turned on as before. A merge value the script couldn't read leaves it as it is. Where the plan
# refuses the rulesets (NoRulesets holds its reason), GitHub offers no auto-merge either, so it writes nothing, reports
# it as not available and the merge gate as unenforceable, and under merge: auto notices that merge: person fits.
function Set-AutoMerge([string]$Name, $Info, $Merge, [string]$NoRulesets = '') {
    $state = if ($null -eq $Info.allow_auto_merge) { "couldn't read it: the repository's answer doesn't include it" } else { [bool]$Info.allow_auto_merge }
    if ($NoRulesets) {
        $onOff = if ($Info.allow_auto_merge -eq $true) { 'on' } else { 'off' }
        Write-Host "${Name}: allow auto-merge: not available and $onOff ($NoRulesets; GitHub offers auto-merge on a private repository only on a paid plan, so the baseline writes nothing; the template's ADR-0056)"
        Write-Host "${Name}: merge gate: unenforceable (no ruleset can require any part of it here, so a person merges every pull request, as merge: person says; the template's ADR-0064 and ADR-0065)"
        if ($script:Merge) {
            Write-Host "${Name}: notice: -Merge auto asks for merge: auto, which this repository can't hold: write - merge: person in the Landing section of AGENTS.md, since nothing here can enforce the merge gate (the template's ADR-0065)"
        }
        elseif ($Merge.Value -eq 'auto') {
            Write-Host "${Name}: notice: AGENTS.md's Landing section says merge: auto, which this repository can't hold: set - merge: person, since nothing here can enforce the merge gate (the template's ADR-0065)"
        }
        return
    }
    if ($Merge.Why) {
        Write-Host "${Name}: allow auto-merge: left as it is ($($Merge.Why), so the baseline can't tell merge: person from merge: auto)"
        return
    }
    if ($Merge.Value -eq 'invalid') {
        Write-Host "${Name}: notice: AGENTS.md's Landing section gives merge a value that is neither person nor auto, so the baseline treats the repository as merge: person"
    }
    if ($Merge.Value -ne 'auto') {
        Set-SecuritySetting $Name 'allow auto-merge' $state PATCH "repos/$Owner/$Name" @{ allow_auto_merge = $true }
        return
    }
    $gate = Join-Path (Split-Path -Parent $PSScriptRoot) 'template/.template/Test-MergeGate.ps1'
    $lines = @(& pwsh -NoProfile -File $gate -Repository "$Owner/$Name" -WithoutAutoMerge -Merge auto 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    # The required checks a ruleset of the owner's lacks and the script couldn't add (the template's ADR-0980).
    if ($lines.Count -and $script:gateHelp[$Name] -and $lines[-1].StartsWith('merge gate: incomplete')) { $lines[-1] += "; $($script:gateHelp[$Name])" }
    foreach ($line in $lines) { Write-Host "${Name}: $line" }
    $global:LASTEXITCODE = 0
    if ($code -eq 0) {
        Set-SecuritySetting $Name 'allow auto-merge' $state PATCH "repos/$Owner/$Name" @{ allow_auto_merge = $true }
        Start-MergeGateWorkflow $Name $Info
        return
    }
    $why = if ($lines.Count) { $lines[-1] -replace '^merge gate: ', '' } else { "the gate's check printed nothing" }
    if ($state -eq $true) {
        Write-Host "${Name}: notice: allow auto-merge is on, though the merge gate is not complete ($why); the baseline never turns it off, since code-review-auto-merge.yml needs it, and the landing stage checks the gate itself and lands nothing through auto-merge until it is complete (the template's ADR-0064)"
    }
    else {
        Write-Host "${Name}: allow auto-merge: left off (the merge gate is not complete: $why; the baseline turns it on once every other part is present, the template's ADR-0064)"
    }
}

# Once the merge gate is complete, starts the project's merge-gate.yml where a merge-gate issue is open, so the workflow
# closes the issue now rather than at its weekly run. The workflow closes it itself, so the baseline never does. A
# refused start, or an issue list it can't read, is a notice with the command to run, never a failure.
function Start-MergeGateWorkflow {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Info)
    $read = Invoke-HostApi gh "repos/$Owner/$Name/issues?labels=merge-gate&state=open&per_page=100"
    $run = "gh workflow run merge-gate.yml --repo $Owner/$Name"
    if ($read.Status -ne 200) {
        Write-Host "${Name}: notice: couldn't read the open merge-gate issues ($(Get-FailureReason $read)); where one is open, run $run to close it"
        return
    }
    try { $answer = $read.Body | ConvertFrom-Json -ErrorAction Stop }
    catch {
        Write-Host "${Name}: notice: couldn't read the open merge-gate issues (an answer that is not JSON); where one is open, run $run to close it"
        return
    }
    $open = @(@($answer) | Where-Object { $_ -and -not $_.PSObject.Properties['pull_request'] } | Sort-Object { [int]$_.number })
    if (-not $open.Count) { return }
    $numbers = ($open | ForEach-Object { "#$($_.number)" }) -join ', '
    if (-not $PSCmdlet.ShouldProcess($Name, 'start merge-gate.yml')) {
        Write-Host "${Name}: merge-gate.yml: would start, to close $numbers now that the merge gate is complete (the template's ADR-0064)"
        return
    }
    $result = Invoke-HostWrite POST "repos/$Owner/$Name/actions/workflows/merge-gate.yml/dispatches" @{ ref = "$($Info.default_branch)" }
    if ($result.Status -ge 200 -and $result.Status -lt 300) {
        Write-Host "${Name}: merge-gate.yml: started, to close $numbers now that the merge gate is complete (the template's ADR-0064)"
    }
    else {
        Write-Host "${Name}: notice: merge-gate.yml: couldn't start it to close $numbers ($(Get-FailureReason $result)); run $run"
    }
}

# The contribution policies ADR-0052 names, the two that take no outside pull request, and the custom property's name.
$contributionPolicies = @('open', 'curated', 'maintainers')
$closedContributionPolicies = @('curated', 'maintainers')
$contributionProperty = 'contribution-policy'

# The contribution policy (the template's ADR-0052): the contributions answer in the default branch's
# .copier-answers.yml decides, and a repository with no answers file takes it from the organization's
# contribution-policy custom property, which an owner sets by hand. Returns Policy, Source (answer, property, or
# default for a repository without a policy), Why, the reason it has none or why it couldn't be read, and Property,
# what Read-ContributionProperty read. A repository without a policy is closed, its policy maintainers (the template's
# ADR-0052, fourth decision): one whose answers file has no contributions answer, or an answer this script doesn't
# know, and one with no answers file and no property value this script knows. Nothing opens a repository that hasn't
# answered open. Only a read that fails leaves the policy unknown, as $null, since a guess either way could change a
# repository whose policy was set: an answers file that can't be read, or, without one, a property that can't be. Only
# the exact values count, as Copier writes them.
function Read-ContributionPolicy([string]$Name, $Info) {
    $property = Read-ContributionProperty $Name $Info
    $unknown = { param($why) [pscustomobject]@{ Policy = $null; Source = $null; Why = $why; Property = $property } }
    $closed = { param($why) [pscustomobject]@{ Policy = 'maintainers'; Source = 'default'; Why = $why; Property = $property } }
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/.copier-answers.yml?ref=$($Info.default_branch)"
    if ($read.Status -eq 404) {
        if ($property.Value -cin $contributionPolicies) { return [pscustomobject]@{ Policy = $property.Value; Source = 'property'; Why = $null; Property = $property } }
        if ($property.Absent) { return & $closed "it has no .copier-answers.yml, and $($property.Absent)" }
        if ($property.Why) { return & $unknown "it has no .copier-answers.yml, and its $contributionProperty property couldn't be read: $($property.Why)" }
        if ($property.Value) { return & $closed "it has no .copier-answers.yml, and its $contributionProperty property is '$($property.Value)', which this script doesn't know" }
        return & $closed "it has no .copier-answers.yml and no $contributionProperty property"
    }
    if ($read.Status -ne 200) { return & $unknown "couldn't read .copier-answers.yml: $(Get-FailureReason $read)" }
    $text = Get-ContentText $read.Body
    if ($null -eq $text) { return & $unknown "couldn't read .copier-answers.yml: the contents API sent no base64 UTF-8 text" }
    $line = [regex]::Match($text, '(?m)^contributions:[ \t]*([^\r\n]*?)[ \t]*\r?$')
    if (-not $line.Success) { return & $closed 'its .copier-answers.yml has no contributions answer' }
    $value = ($line.Groups[1].Value -replace '\s+#.*$', '').Trim().Trim('"', "'")
    if ($value -cnotin $contributionPolicies) { return & $closed "its .copier-answers.yml answers contributions with '$value', which this script doesn't know" }
    [pscustomobject]@{ Policy = $value; Source = 'answer'; Why = $null; Property = $property }
}

# The repository's contribution-policy value: Value is the value or $null, and Why says why it couldn't be read. A
# custom property belongs to an organization, so a repository a user owns has none, which Absent says: that is no
# failure to read, so its Why is $null.
function Read-ContributionProperty([string]$Name, $Info) {
    if ("$($Info.owner.type)" -eq 'User') { return [pscustomobject]@{ Value = $null; Why = $null; Absent = 'a user owns it, so it has no custom property' } }
    $read = Invoke-HostApi gh "repos/$Owner/$Name/properties/values"
    if ($read.Status -ne 200) { return [pscustomobject]@{ Value = $null; Why = Get-FailureReason $read; Absent = $null } }
    # Assigned inside the try: a try statement's output is enumerated, so @() from an empty list would come back as $null.
    try { $answer = @($read.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $answer = $null }
    if ($null -eq $answer) { return [pscustomobject]@{ Value = $null; Why = 'an answer that is not JSON'; Absent = $null } }
    $value = @($answer | Where-Object { $_.property_name -eq $contributionProperty } | ForEach-Object { $_.value }) | Select-Object -First 1
    [pscustomobject]@{ Value = if ($value) { "$value" } else { $null }; Why = $null; Absent = $null }
}

# The repository's interaction limit, read once: State is 'unreadable', with Why the reason, 'own' where the
# repository's own collaborators_only limit is in place, or 'none' for no limit, another limit or the organization's;
# Body is the answer's text, which Get-LimitExpiry reads. A body that isn't JSON is unreadable, not thrown, so the run
# goes on to the repository's other settings.
function Read-InteractionLimit([string]$Name) {
    $read = Invoke-HostApi gh "repos/$Owner/$Name/interaction-limits"
    if ($read.Status -ne 200) { return [pscustomobject]@{ State = 'unreadable'; Why = Get-FailureReason $read; Body = $null } }
    $answer = try { $read.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null }
    if ($null -eq $answer) { return [pscustomobject]@{ State = 'unreadable'; Why = 'an answer that is not JSON'; Body = $read.Body } }
    $own = "$($answer.limit)" -eq 'collaborators_only' -and "$($answer.origin)" -eq 'repository'
    [pscustomobject]@{ State = if ($own) { 'own' } else { 'none' }; Why = $null; Body = $read.Body }
}

# Applies the policy Read-ContributionPolicy read: mirrors an answer into the contribution-policy property and, where
# the policy is maintainers, sets the interaction limit collaborators_only for six months on every run, so each run
# renews it, and prints its new expiry; -WhatIf reads the limit first and says already set, would set or not
# available. An open or curated repository's limit is read, -WhatIf too, and its own collaborators_only limit, such as
# one an earlier run set while the repository had no answer, is lifted where it ends more than 31 days away, and gets a
# notice with the command that lifts it otherwise (the template's ADR-0930); any other limit is left as it is. The fork
# approval policy follows the policy in Set-SecuritySettings. A repository without a policy is enforced as maintainers,
# and its property is left as it is, so the organization's visibility gate still names it. One whose policy couldn't be
# read keeps its property and limit, takes ADR-0039's fork approval policy there, and the line says why.
function Set-ContributionPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Contribution)
    $policy = $Contribution.Policy
    if (-not $policy) {
        Write-Host "${Name}: contribution policy: unknown ($($Contribution.Why)); its $contributionProperty property and interaction limit are left as they are, and its fork approval policy is ADR-0039's"
        return
    }
    if ($Contribution.Source -eq 'default') {
        Write-Host "${Name}: contribution policy: maintainers, as for every repository without one ($($Contribution.Why)); its $contributionProperty property is left as it is, and only an answer of open opens it (the template's ADR-0052)"
    }
    else {
        $from = if ($Contribution.Source -eq 'answer') { 'its .copier-answers.yml' } else { "its $contributionProperty property" }
        Write-Host "${Name}: contribution policy: $policy (from $from)"
    }
    if ($Contribution.Source -eq 'answer' -and $Contribution.Property.Absent) {
        # Nothing to mirror the answer into, which is no failure to read: the line says so, and no would set or not
        # available counts it as a change to make.
        Write-Host "${Name}: $contributionProperty property: none to set ($($Contribution.Property.Absent))"
    }
    elseif ($Contribution.Source -eq 'answer') {
        $state = if ($Contribution.Property.Why) { "couldn't read it: $($Contribution.Property.Why)" } else { $Contribution.Property.Value -eq $policy }
        Set-SecuritySetting $Name "$contributionProperty property $policy" $state PATCH "repos/$Owner/$Name/properties/values" @{ properties = @(@{ property_name = $contributionProperty; value = $policy }) }
    }
    $label = 'interaction limit collaborators_only for six months'
    if ($policy -ne 'maintainers') {
        $why = if ($policy -eq 'open') { 'which takes outside contributions' } else { 'which welcomes issues and comments' }
        # The repository's own collaborators_only limit blocks the issues and comments the policy welcomes. The baseline
        # sets six months and GitHub's other choices end within a month, so one that ends more than 31 days away is one
        # an earlier run set, or one that contradicts the policy as long, and is lifted. A shorter one may be a
        # maintainer's answer to a spam wave, so it gets a notice (the template's ADR-0930).
        $limit = Read-InteractionLimit $Name
        $until = if ($limit.State -eq 'own') { Get-LimitExpiry $limit.Body -Date }
        if ($limit.State -eq 'own' -and (Test-LongLimit $limit.Body)) {
            Set-SecuritySetting $Name "interaction limit collaborators_only (until $until) lifted, since the contribution policy is $policy, $why" $false DELETE "repos/$Owner/$Name/interaction-limits"
            return
        }
        Write-Host "${Name}: interaction limit: left as it is (the contribution policy is $policy, $why)"
        if ($limit.State -eq 'unreadable') { Write-Host "${Name}: interaction limit: not available (couldn't read it: $($limit.Why))" }
        if ($limit.State -eq 'own') {
            Write-Host "${Name}: notice: the interaction limit collaborators_only ($(if ($until) { "until $until" } else { 'with no expiry in the answer' })) blocks the issues and comments its $policy policy welcomes; to lift it, run: gh api -X DELETE repos/$Owner/$Name/interaction-limits"
        }
        return
    }
    if (-not $PSCmdlet.ShouldProcess($Name, "set $label")) {
        # A real run renews the limit every time. -WhatIf reads it first: already set where the repository's own
        # collaborators_only limit is in place, would set only where a 200 answer shows none, and not available, with
        # the reason, where the limit can't be read, so the adoption checklist counts neither as a change to make.
        $limit = Read-InteractionLimit $Name
        if ($limit.State -eq 'unreadable') { Write-Host "${Name}: ${label}: not available (couldn't read it: $($limit.Why))"; return }
        if ($limit.State -eq 'own') {
            Write-Host "${Name}: ${label}: already set (expires $(Get-LimitExpiry $limit.Body); every run renews it)"
        }
        else { Write-Host "${Name}: ${label}: would set (every run renews it)" }
        return
    }
    $result = Invoke-HostWrite PUT "repos/$Owner/$Name/interaction-limits" @{ limit = 'collaborators_only'; expiry = 'six_months' }
    if ($result.Status -lt 200 -or $result.Status -ge 300) { Write-Host "${Name}: ${label}: not available ($(Get-FailureReason $result))"; return }
    Write-Host "${Name}: ${label}: set (expires $(Get-LimitExpiry $result.Body))"
}

# The expires_at of an interaction limit answer, read as GitHub wrote it, since ConvertFrom-Json would turn it into a
# local date; a phrase saying so when the answer gives none. With -Date, only its date, yyyy-mm-dd, or '' when the
# answer gives none.
function Get-LimitExpiry([string]$Body, [switch]$Date) {
    if ($Date) { return [regex]::Match("$Body", '"expires_at"\s*:\s*"([0-9]{4}-[0-9]{2}-[0-9]{2})').Groups[1].Value }
    $expires = [regex]::Match("$Body", '"expires_at"\s*:\s*"([^"]+)"').Groups[1].Value
    if ($expires) { $expires } else { 'on a date the answer didn''t give' }
}

# Whether an interaction limit answer ends more than 31 days from now, which only a six-month limit does; $false for an
# answer without a date this can read.
function Test-LongLimit([string]$Body) {
    $ends = [DateTimeOffset]::MinValue
    $text = [regex]::Match("$Body", '"expires_at"\s*:\s*"([^"]+)"').Groups[1].Value
    if (-not [DateTimeOffset]::TryParse($text, [cultureinfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$ends)) { return $false }
    $ends -gt [DateTimeOffset]::UtcNow.AddDays($shortLimitDays)
}

# An open repository asks each outside contributor to sign off their commits (the template's ADR-0053): it turns on
# "Require contributors to sign off on web-based commits", so a commit made in GitHub's editor carries the line too, and
# makes the sign-off workflow's job a required check in this script's own ruleset. The check is added only once
# .github/workflows/sign-off.yml is on the default branch: a required check that never reports blocks every merge. A
# ruleset of another name is left alone, and the line says which job to add to it.
function Set-SignOffCheck {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Info)
    $webState = if ($null -eq $Info.web_commit_signoff_required) { "the repository's answer doesn't say" } else { $Info.web_commit_signoff_required -eq $true }
    Set-SecuritySetting $Name 'sign-off of web-based commits' $webState PATCH "repos/$Owner/$Name" @{ web_commit_signoff_required = $true }
    $label = "required check '$signOffCheck'"
    $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/${signOffWorkflow}?ref=$($Info.default_branch)"
    if ($read.Status -eq 404) { Write-Host "${Name}: ${label}: not yet ($signOffWorkflow isn't on $($Info.default_branch); a run once it is makes it required)"; return }
    if ($read.Status -ne 200) { Write-Host "${Name}: ${label}: not available (couldn't read ${signOffWorkflow}: $(Get-FailureReason $read))"; return }
    # Read again, since this run may have just made the ruleset; a read that fails is reported, and the run goes on.
    $own = $null
    $list = Invoke-HostApi gh "repos/$Owner/$Name/rulesets"
    $summaries = $null
    if ($list.Status -eq 200) { try { $summaries = @($list.Body | ConvertFrom-Json -ErrorAction Stop) } catch { $summaries = $null } }
    if ($null -eq $summaries) { Write-Host "${Name}: ${label}: not available (couldn't read the rulesets: $(if ($list.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $list }))"; return }
    foreach ($summary in $summaries) {
        if ($summary.name -ne $rulesetName) { continue }
        $one = Invoke-HostApi gh "repos/$Owner/$Name/rulesets/$($summary.id)"
        $full = if ($one.Status -eq 200) { try { $one.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null } }
        if ($null -eq $full) { Write-Host "${Name}: ${label}: not available (couldn't read '$rulesetName': $(if ($one.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $one }))"; return }
        if ($full.target -eq 'branch') { $own = $full }
    }
    if (-not $own) { Write-Host "${Name}: ${label}: not set (no '$rulesetName' ruleset; add the '$signOffCheck' job of $signOffWorkflow to the ruleset that protects $($Info.default_branch))"; return }
    $rule = @($own.rules | Where-Object type -eq 'required_status_checks')[0]
    if ($rule -and $null -eq $rule.parameters) { Write-Host "${Name}: ${label}: not set (its required checks rule came without parameters; add the job in the ruleset's settings on GitHub)"; return }
    $contexts = @(if ($rule) { $rule.parameters.required_status_checks | ForEach-Object { $_.context } })
    $rules = @($own.rules | Where-Object type -ne 'required_status_checks')
    $required = @(if ($rule) { $rule.parameters.required_status_checks }) + @(@{ context = $signOffCheck; integration_id = $actionsAppId })
    $rules += @{ type = 'required_status_checks'; parameters = @{
        strict_required_status_checks_policy = if ($rule) { $rule.parameters.strict_required_status_checks_policy -eq $true } else { $true }
        do_not_enforce_on_create = if ($rule) { $rule.parameters.do_not_enforce_on_create -eq $true } else { $false }
        required_status_checks = $required
    } }
    Set-SecuritySetting $Name "$label in '$rulesetName'" ($contexts -contains $signOffCheck) PUT "repos/$Owner/$Name/rulesets/$($own.id)" @{ rules = $rules }
}

# Runs a GraphQL query or mutation: Data is its answer's data, or $null with Why, the reason there is none. GraphQL
# answers a refusal with HTTP 200 and an errors list, so the status alone says nothing. A query is a POST that changes
# nothing, so it runs under -WhatIf too, whose preference would keep the body's file from being written: a caller asks
# ShouldProcess before a mutation.
function Invoke-HostGraphql([string]$Query, [hashtable]$Variables) {
    $WhatIfPreference = $false
    $result = Invoke-HostWrite POST graphql @{ query = $Query; variables = $Variables }
    $answer = try { $result.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null }
    $refusal = @($answer.errors | Where-Object { $_ } | ForEach-Object { "$($_.message)" }) -join '; '
    $why = if ($refusal) { "GraphQL: $refusal" }
    elseif ($result.Status -ne 200) { Get-FailureReason $result }
    elseif ($null -eq $answer.data) { 'an answer without data' }
    [pscustomobject]@{ Data = if ($why) { $null } else { $answer.data }; Why = $why }
}

# The labels of the contribution policy's settings below; Get-AdoptionChecklist.ps1's row 2.5 matches the lines by them.
$issueCreationSetting = 'issue creation'
$pullCreationSetting = 'pull request creation'
$pullCapSetting = 'open pull request limit'
# The most open pull requests the baseline allows a user without write access, and the most days until the end of an
# interaction limit it takes for a short one.
$pullCapMost = 2
$shortLimitDays = 31
$creationText = @{ $true = 'for collaborators only'; $false = 'for everyone' }

# Sets who may create issues and pull requests, and, for open, the limit on open pull requests (the template's ADR-0052
# as ADR-0929 amends it). A repository without a policy is enforced as maintainers; one whose policy couldn't be read is
# left as it is, with no line. "Everyone" needs a policy of open or curated, which only an answer or a property gives.
function Set-ContributionSettings([string]$Name, $Info, [string]$Policy) {
    if (-not $Policy) { return }
    Set-IssueCreation $Name $Info ($Policy -eq 'maintainers')
    $closed = $Policy -in $closedContributionPolicies
    $wanted = if ($closed) { 'collaborators_only' } else { 'all' }
    $state = if (-not $Info.pull_request_creation_policy) { "the repository's answer doesn't include it" } else { "$($Info.pull_request_creation_policy)" -eq $wanted }
    Set-SecuritySetting $Name "$pullCreationSetting $($creationText[$closed])" $state PATCH "repos/$Owner/$Name" @{ pull_request_creation_policy = $wanted }
    if ($Policy -eq 'open') { Set-PullRequestCap $Name }
}

# Who may create issues, which only GraphQL reads and sets. A repository whose issues are off needs no setting.
function Set-IssueCreation {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Info, [bool]$Closed)
    $label = "${Name}: $issueCreationSetting $($creationText[$Closed])"
    if ($Info.has_issues -eq $false) { Write-Host "${label}: not needed (the repository's issues are off)"; return }
    $wanted = if ($Closed) { 'COLLABORATORS_ONLY' } else { 'ALL' }
    $read = Invoke-HostGraphql 'query($owner: String!, $name: String!) { repository(owner: $owner, name: $name) { id issueCreationPolicy } }' @{ owner = $Owner; name = $Name }
    $found = $read.Data.repository
    $why = if ($read.Why) { $read.Why } elseif (-not $found.id -or -not $found.issueCreationPolicy) { "the answer doesn't include it" }
    if ($why) { Write-Host "${label}: not available (couldn't read it: $why)"; return }
    if ($found.issueCreationPolicy -eq $wanted) { Write-Host "${label}: already set"; return }
    if (-not $PSCmdlet.ShouldProcess($Name, "set $issueCreationSetting $($creationText[$Closed])")) { Write-Host "${label}: would set"; return }
    $write = Invoke-HostGraphql 'mutation($id: ID!, $policy: IssueCreationPolicy!) { updateRepository(input: { repositoryId: $id, issueCreationPolicy: $policy }) { repository { issueCreationPolicy } } }' @{ id = $found.id; policy = $wanted }
    $now = $write.Data.updateRepository.repository.issueCreationPolicy
    if ($write.Why) { Write-Host "${label}: not available ($($write.Why))" }
    elseif ($now -ne $wanted) { Write-Host "${label}: not available (GitHub took the change and still answers '$now')" }
    else { Write-Host "${label}: set" }
}

# The limit on the open pull requests of a user without write access: two, drafts included. A limit that is on, counts
# drafts and allows two or fewer stays, and a stricter one that leaves drafts out keeps its number. GitHub's API has no
# rule that exempts an account by its age or its merged pull requests, and the list of exempt users is a maintainer's,
# so this neither reads nor changes it.
function Set-PullRequestCap([string]$Name) {
    $path = "repos/$Owner/$Name/interaction-limits/pulls/creation-cap"
    $read = Invoke-HostApi gh $path
    $cap = if ($read.Status -eq 200) { try { $read.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null } }
    $most = $pullCapMost
    if ($cap.enabled -eq $true -and $cap.max_open_pull_requests -ge 1 -and $cap.max_open_pull_requests -lt $most) { $most = [int]$cap.max_open_pull_requests }
    $state = if ($null -ne $cap -and $null -eq $cap.enabled) { "couldn't read it: the answer doesn't include it" }
    else { Get-SettingState $read { param($answer) $answer.enabled -and $answer.include_drafts -and $answer.max_open_pull_requests -le $pullCapMost } }
    Set-SecuritySetting $Name "$pullCapSetting of $most, drafts included, for users without write access" $state PATCH $path @{ enabled = $true; max_open_pull_requests = $most; include_drafts = $true }
}

# GitHub's default Actions policy blocks pull_request_target from December 2, 2026 on a public repository without an event
# policy allowing it. The two code-review workflows run from the default branch and check out nothing, so they keep the
# event; every other workflow keeps the default. Its own policy, by name, is updated in place when it isn't active, misses
# an event or doesn't cover both files. It allows pull_request_target, issue_comment and every other event the two files'
# top-level on: keys name.
function Set-EventPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, $Info)
    $prefix = "${Name}: ${eventPolicyLabel}: "
    if ($Info.private) {
        Write-Host "${prefix}not needed (the repository isn't public, and GitHub's default policy blocks the event only on a public one)"
        return
    }
    $present = [Collections.Generic.List[string]]::new()
    $started = [Collections.Generic.List[string]]::new()
    $unread = [Collections.Generic.List[string]]::new()
    foreach ($file in $codeReviewWorkflows) {
        $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/${file}?ref=$($Info.default_branch)"
        if ($read.Status -eq 404) { continue }
        if ($read.Status -ne 200) {
            Write-Host "${prefix}not available (couldn't read ${file}: $(Get-FailureReason $read))"
            return
        }
        $present.Add($file)
        $text = Get-ContentText $read.Body
        if ($null -eq $text) { $unread.Add($file) } else { foreach ($trigger in Get-WorkflowEvents $text) { $started.Add($trigger) } }
    }
    if (-not $present.Count) { Write-Host "${prefix}not needed (it has no code-review workflow)"; return }
    $events = @(@($codeReviewEvents) + @($started) | Select-Object -Unique)
    $triggerNote = if ($unread.Count) { " (the on: key of $($unread -join ' and ') wasn't read: the contents API sent no base64 UTF-8 text, such as for a file over 1 MB)" } else { '' }

    $own = Read-EventPolicies "repos/$Owner/$Name/actions/policies"
    if ($own.Why) { Write-Host "${prefix}not available ($($own.Why))$triggerNote"; return }
    $ours = @($own.Policies | Where-Object { $_.name -eq $eventPolicyName }) | Select-Object -First 1
    if ($ours) {
        $gaps = @(Get-EventPolicyGaps $ours $events)
        if (-not $gaps.Count) { Write-Host "${prefix}already set ('$eventPolicyName' allows it)$triggerNote"; return }
        $why = $gaps -join '; '
        $kept = @($ours.rules | Where-Object { $_.type -eq 'restrict_action_events' } | ForEach-Object { @($_.parameters.allowed_events) })
        $allowed = @(@($events) + $kept | Where-Object { $_ } | Select-Object -Unique)
        if (-not $PSCmdlet.ShouldProcess($Name, "update Actions policy '$eventPolicyName'")) {
            Write-Host "${prefix}would set (update '$eventPolicyName', as $why, for $($codeReviewWorkflows -join ' and '), allowing $($allowed -join ', '))$triggerNote"
            return
        }
        $result = Invoke-HostWrite PUT "repos/$Owner/$Name/actions/policies/$($ours.id)" (New-EventPolicyBody $allowed)
        if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${prefix}set (updated '$eventPolicyName', as $why)$triggerNote" }
        else { Write-Host "${prefix}not available (couldn't update '$eventPolicyName', as ${why}: $(Get-FailureReason $result))$triggerNote" }
        return
    }
    $allowing = @($own.Policies | Where-Object { Test-AllowsEvents $_ $present $events })
    if ($allowing.Count) { Write-Host "${prefix}already set ('$($allowing[0].name)' allows it)$triggerNote"; return }

    $org = Read-EventPolicies "orgs/$Owner/actions/policies"
    # HTTP 403 or 404 is what an account that may not read them, or an owner that is a user, gets: nothing to report.
    $orgNote = if ($org.Why -and $org.Status -notin @(403, 404)) { " (the organization's policies weren't checked: $($org.Why))" } else { '' }
    $allowing = @($org.Policies | Where-Object { Test-AllowsEvents $_ $present $events $Name })
    if ($allowing.Count) { Write-Host "${prefix}already set (the organization's '$($allowing[0].name)' allows it)$triggerNote"; return }

    if (-not $PSCmdlet.ShouldProcess($Name, "create Actions policy '$eventPolicyName'")) {
        Write-Host "${prefix}would set (create '$eventPolicyName' for $($codeReviewWorkflows -join ' and '), allowing $($events -join ', '))$orgNote$triggerNote"
        return
    }
    $result = Invoke-HostWrite POST "repos/$Owner/$Name/actions/policies" (New-EventPolicyBody $events)
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${prefix}set ('$eventPolicyName')$orgNote$triggerNote" }
    else { Write-Host "${prefix}not available ($(Get-FailureReason $result))$orgNote$triggerNote" }
}

# GitHub offers organization event policies only on GitHub Team and above, and refuses them on another plan with a
# message that asks to upgrade, such as "Upgrade to GitHub Team to enable this feature.". Returns what to do instead
# when $Reason holds such a message, or '' for any other refusal.
function Get-PlanRefusalHint([string]$Reason) {
    if ($Reason -notlike '*Upgrade to GitHub*') { return '' }
    "organization event policies need GitHub Team or above: run it for each repository instead, with -Repo $Owner/<name>, or with -All once its -WhatIf looks right"
}

# GitHub refuses a feature the plan doesn't offer with HTTP 403 and a message that asks to upgrade, such as "Upgrade to
# GitHub Pro or make this repository public to enable this feature." for a private repository's rulesets on GitHub Free.
function Test-PlanRefusal($Response) { $Response.Status -eq 403 -and (Get-FailureReason $Response) -like '*Upgrade to GitHub*' }

# The organization's default workflow token, read-only and not allowed to approve pull requests, which every repository
# without a setting of its own takes (the template's ADR-0036). Returns $true unless the read or the write failed.
function Set-OrganizationWorkflowPermissions {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $path = "orgs/$Owner/actions/permissions/workflow"
    $label = 'default workflow token read-only, and Actions not approving pull requests'
    $state = Get-SettingState (Invoke-HostApi gh $path) { param($answer) $answer.default_workflow_permissions -eq 'read' -and -not [bool]$answer.can_approve_pull_request_reviews }
    $name = "organization ${Owner}"
    if ($state -is [string]) { Write-Host "${name}: ${label}: not available ($state)"; return $false }
    if ($state) { Write-Host "${name}: ${label}: already set"; return $true }
    if (-not $PSCmdlet.ShouldProcess($Owner, "turn on $label")) { Write-Host "${name}: ${label}: would set"; return $true }
    $result = Invoke-HostWrite PUT $path @{ default_workflow_permissions = 'read'; can_approve_pull_request_reviews = $false }
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${name}: ${label}: set"; return $true }
    Write-Host "${name}: ${label}: not available ($(Get-FailureReason $result))"
    return $false
}

# The organization's default approval policy for workflows from fork pull requests, which repositories without a setting
# of their own take. Returns $true unless the read or the write failed.
function Set-OrganizationForkApproval {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $path = "orgs/$Owner/actions/permissions/fork-pr-contributor-approval"
    $state = Get-ForkApprovalState (Invoke-HostApi gh $path)
    $name = "organization ${Owner}"
    if ($state -is [string]) { Write-Host "${name}: ${forkApprovalLabel}: not available ($state)"; return $false }
    if ($state) { Write-Host "${name}: ${forkApprovalLabel}: already set"; return $true }
    Write-Host "${name}: $forkApprovalNotice"
    if (-not $PSCmdlet.ShouldProcess($Owner, "turn on $forkApprovalLabel")) { Write-Host "${name}: ${forkApprovalLabel}: would set"; return $true }
    $result = Invoke-HostWrite PUT $path @{ approval_policy = $forkApprovalPolicy }
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${name}: ${forkApprovalLabel}: set"; return $true }
    Write-Host "${name}: ${forkApprovalLabel}: not available ($(Get-FailureReason $result))"
    return $false
}

# The organization's contribution-policy custom property, a single select of the contribution policies, which each
# repository's run sets from its answer (the template's ADR-0052). Created where it is missing and rewritten where its
# type or values differ. Returns $true unless the read or the write failed.
function Set-OrganizationContributionProperty {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $path = "orgs/$Owner/properties/schema/$contributionProperty"
    $label = "custom property $contributionProperty (single select: $($contributionPolicies -join ', '))"
    $name = "organization ${Owner}"
    $read = Invoke-HostApi gh $path
    $why = $null
    if ($read.Status -eq 404) { $why = 'create it' }
    elseif ($read.Status -eq 200) {
        $answer = try { $read.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null }
        if ($null -eq $answer) { Write-Host "${name}: ${label}: not available (couldn't read it: an answer that is not JSON)"; return $false }
        $values = @($answer.allowed_values | ForEach-Object { "$_" })
        if ("$($answer.value_type)" -ne 'single_select') { $why = "update it: its type is $($answer.value_type)" }
        elseif (($values -join ',') -ne ($contributionPolicies -join ',')) { $why = "update it: its values are $(if ($values.Count) { $values -join ', ' } else { 'none' })" }
    }
    else { Write-Host "${name}: ${label}: not available (couldn't read it: $(Get-FailureReason $read))"; return $false }
    if (-not $why) { Write-Host "${name}: ${label}: already set"; return $true }
    if (-not $PSCmdlet.ShouldProcess($Owner, "$why ($label)")) { Write-Host "${name}: ${label}: would set ($why)"; return $true }
    $body = @{
        value_type = 'single_select'; required = $false; allowed_values = @($contributionPolicies); values_editable_by = 'org_actors'
        description = "Whether the repository takes outside contributions; the baseline sets it from the repository's contributions answer (project-template ADR-0052)"
    }
    $result = Invoke-HostWrite PUT $path $body
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${name}: ${label}: set ($why)"; return $true }
    Write-Host "${name}: ${label}: not available ($(Get-FailureReason $result))"
    return $false
}

# The same policy once for the organization, on every repository (~ALL). Its own policy, by name, is updated in place
# when it isn't active, misses an event or doesn't cover both files on every repository. Returns $true unless it can't
# read the policies or the API refuses the policy. It writes only its report lines (and, with -WhatIf, the body) to the host.
function Set-OrganizationEventPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $prefix = "$Owner (organization): ${eventPolicyLabel}: "
    $read = Read-EventPolicies "orgs/$Owner/actions/policies"
    if ($read.Why) {
        $hint = Get-PlanRefusalHint $read.Why
        if (-not $hint) { $hint = 'run it as an owner of the organization, with a token that has the admin:org scope' }
        Write-Host "${prefix}not available ($($read.Why)); $hint"
        return $false
    }
    $ours = @($read.Policies | Where-Object { $_.name -eq $eventPolicyName }) | Select-Object -First 1
    if ($ours) {
        $gaps = @(Get-EventPolicyGaps $ours $codeReviewEvents)
        if (-not (Test-ConditionCovers $ours.conditions.repository_name '~ALL')) { $gaps += "it doesn't cover every repository" }
        if (-not $gaps.Count) { Write-Host "${prefix}already set ('$eventPolicyName' allows it)"; return $true }
        $why = $gaps -join '; '
        $kept = @($ours.rules | Where-Object { $_.type -eq 'restrict_action_events' } | ForEach-Object { @($_.parameters.allowed_events) })
        $allowed = @(@($codeReviewEvents) + $kept | Where-Object { $_ } | Select-Object -Unique)
        $body = New-EventPolicyBody $allowed -Organization
        if (-not $PSCmdlet.ShouldProcess($Owner, "update Actions policy '$eventPolicyName'")) {
            Write-Host "${prefix}would set (update '$eventPolicyName', as ${why}: PUT orgs/$Owner/actions/policies/$($ours.id) with this body)"
            Write-Host ($body | ConvertTo-Json -Depth 10)
            return $true
        }
        $result = Invoke-HostWrite PUT "orgs/$Owner/actions/policies/$($ours.id)" $body
        if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${prefix}set (updated '$eventPolicyName', as $why)"; return $true }
        $reason = Get-FailureReason $result
        $hint = Get-PlanRefusalHint $reason
        Write-Host "${prefix}not available (couldn't update '$eventPolicyName', as ${why}: $reason)$(if ($hint) { "; $hint" })"
        return $false
    }
    $allowing = @($read.Policies | Where-Object { Test-AllowsEvents $_ $codeReviewWorkflows $codeReviewEvents '~ALL' })
    if ($allowing.Count) { Write-Host "${prefix}already set ('$($allowing[0].name)' allows it)"; return $true }

    $body = New-EventPolicyBody -Organization
    if (-not $PSCmdlet.ShouldProcess($Owner, "create Actions policy '$eventPolicyName'")) {
        Write-Host "${prefix}would set (POST orgs/$Owner/actions/policies with this body)"
        Write-Host ($body | ConvertTo-Json -Depth 10)
        return $true
    }
    $result = Invoke-HostWrite POST "orgs/$Owner/actions/policies" $body
    if ($result.Status -ge 200 -and $result.Status -lt 300) { Write-Host "${prefix}set ('$eventPolicyName')"; return $true }
    $reason = Get-FailureReason $result
    $hint = Get-PlanRefusalHint $reason
    Write-Host "${prefix}not available ($reason)$(if ($hint) { "; $hint" })"
    return $false
}

# Reads every page of the organization's code security configurations. GitHub pages this list by cursor alone: an
# answer's Link header gives the next page's, which is passed back as it came, and the last page has none. Returns the
# configurations, or why they couldn't be read: a page refused, not JSON or not a list, a next page without a cursor, or
# one an earlier answer gave already, counts as unreadable, never as the end of the list. It calls gh itself, since
# Invoke-HostApi returns no headers.
function Read-CodeSecurityConfigurations {
    $items = [Collections.Generic.List[object]]::new()
    $followed = [Collections.Generic.HashSet[string]]::new()
    $cursor = ''
    do {
        $lines = @(& gh api --include "orgs/$Owner/code-security/configurations?per_page=${hardeningPageSize}$cursor" 2>$null)
        $blank = 0
        while ($blank -lt $lines.Count -and $lines[$blank].Trim()) { $blank++ }
        $status = if ($lines.Count -and $lines[0] -cmatch '^HTTP/\S+\s+([0-9]{3})\b') { [int]$Matches[1] }
        $body = @($lines | Select-Object -Skip ($blank + 1)) -join "`n"
        if ($status -ne 200) { return [pscustomobject]@{ Items = $null; Why = (Get-FailureReason ([pscustomobject]@{ Status = $status; Body = $body })) } }
        $list = try { $body | ConvertFrom-Json -NoEnumerate -ErrorAction Stop } catch { $null }
        if ($null -eq $list) { return [pscustomobject]@{ Items = $null; Why = 'an answer that is not JSON' } }
        if ($list -isnot [array]) { return [pscustomobject]@{ Items = $null; Why = 'the answer is not a list' } }
        foreach ($item in $list) { $items.Add($item) }
        $link = @($lines | Select-Object -First $blank | Where-Object { $_ -match '^link:' }) -join ','
        $next = if ($link -match '<([^>]*)>;\s*rel="next"') { $Matches[1] }
        $cursor = if ($next -match '[?&](after=[^&]+)') { "&$($Matches[1])" } else { '' }
        if ($next -and -not $cursor) { return [pscustomobject]@{ Items = $null; Why = 'the answer names a next page without its cursor' } }
        if ($cursor -and -not $followed.Add($cursor)) { return [pscustomobject]@{ Items = $null; Why = 'the answer names a next page it already gave' } }
    } while ($cursor)
    [pscustomobject]@{ Items = $items.ToArray(); Why = $null }
}

# Reports the organization's code security configurations that enable CodeQL's default setup without allowing advanced
# setup, because GitHub refuses a CodeQL workflow's results in a repository such a configuration applies to, the
# template's ADR-0044. It writes nothing, and with -AllowAdvancedSetup hands each of them the organization owns to
# Set-AdvancedSetup. Returns $false only with that switch, where the read or a write failed; without it, a refused read
# or a configuration it names never fails the run.
function Write-OrganizationCodeScanningReport {
    $prefix = "organization ${Owner}: code security configurations: "
    $read = Read-CodeSecurityConfigurations
    if ($read.Why) {
        Write-Host "${prefix}not available ($($read.Why)); run it as an administrator or security manager of the organization, with a token that has the read:org scope"
        return -not $AllowAdvancedSetup
    }
    $done = $true
    $refusing = @($read.Items | Where-Object { $_ -and $_.code_scanning_default_setup -eq 'enabled' -and $_.code_scanning_options.allow_advanced -ne $true })
    if (-not $refusing.Count) { Write-Host "${prefix}none enables CodeQL's default setup without allowing advanced setup" }
    foreach ($config in $refusing) {
        $enforcement = if ($config.enforcement) { "$($config.enforcement)" } else { 'not reported' }
        Write-Host "${prefix}'$($config.name)' enables CodeQL's default setup and doesn't allow advanced setup (enforcement: $enforcement), so it refuses the turn-off that .github/workflows/codeql.yml's results need; an owner sets its code scanning to 'Enabled with advanced setup allowed' or leaves code scanning out of it, or, where the organization owns it, runs tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy -AllowAdvancedSetup -Owner $Owner, then runs tools/Set-RepositoryBaseline.ps1 -Repo $Owner/<name> again"
        if ($AllowAdvancedSetup -and $config.target_type -eq 'organization' -and -not (Set-AdvancedSetup $config)) { $done = $false }
    }
    $done
}

# Allows advanced setup in one of the organization's code security configurations and changes nothing else in it (the
# template's ADR-0931). GitHub's documentation doesn't say that a field left out of the update keeps its value, so this
# sends the code scanning options as it read them, with allow_advanced on, and reads the configuration again: a default
# setup or an enforcement that changed fails the run, named. Returns whether it is set, or would be.
function Set-AdvancedSetup {
    [CmdletBinding(SupportsShouldProcess)]
    param($Config)
    $label = "organization ${Owner}: advanced setup allowed in the code security configuration '$($Config.name)'"
    $path = "orgs/$Owner/code-security/configurations/$($Config.id)"
    if (-not $PSCmdlet.ShouldProcess("orgs/$Owner", "allow advanced setup in '$($Config.name)'")) { Write-Host "${label}: would set"; return $true }
    $options = @{ allow_advanced = $true }
    foreach ($option in @(if ($Config.code_scanning_options) { $Config.code_scanning_options.PSObject.Properties })) { if ($option.Name -ne 'allow_advanced') { $options[$option.Name] = $option.Value } }
    $result = Invoke-HostWrite PATCH $path @{ code_scanning_options = $options }
    if ($result.Status -eq 409) { Write-Host "${label}: not available ($(Get-FailureReason $result)); GitHub is still at other configuration work: try again later"; return $false }
    if ($result.Status -lt 200 -or $result.Status -ge 300) { Write-Host "${label}: not available ($(Get-FailureReason $result)); run it as an administrator or security manager of the organization, with a token that has the write:org scope"; return $false }
    $read = Invoke-HostApi gh $path
    $now = if ($read.Status -eq 200) { try { $read.Body | ConvertFrom-Json -ErrorAction Stop } catch { $null } }
    if ($null -eq $now) {
        $reason = if ($read.Status -eq 200) { 'an answer that is not JSON' } else { Get-FailureReason $read }
        Write-Host "${label}: sent, but couldn't read the configuration again to check it ($reason)"
        return $false
    }
    $changed = @('code_scanning_default_setup', 'enforcement' | Where-Object { "$($now.$_)" -cne "$($Config.$_)" } | ForEach-Object { "$_ from '$($Config.$_)' to '$($now.$_)'" })
    if ($changed.Count) { Write-Host "${label}: FAILED: the update also changed $($changed -join ' and '); set it back in the organization's settings" -ForegroundColor Red; return $false }
    if ($now.code_scanning_options.allow_advanced -ne $true) { Write-Host "${label}: not available (GitHub took the change and the configuration still doesn't allow it)"; return $false }
    Write-Host "${label}: set"
    $true
}

# The organization's code security configurations and the hardening report's lists are read in pages of this many. The
# report reads each list until a page comes back short.
$hardeningPageSize = 100

# Reads an organization path and returns its parsed answer, or why it couldn't be read. -NoEnumerate keeps an empty
# list a list.
function Read-HardeningAnswer([string]$Path) {
    $read = Invoke-HostApi gh $Path
    if ($read.Status -ne 200) { return [pscustomobject]@{ Answer = $null; Why = (Get-FailureReason $read) } }
    $answer = try { $read.Body | ConvertFrom-Json -NoEnumerate -ErrorAction Stop } catch { $null }
    if ($null -eq $answer) { return [pscustomobject]@{ Answer = $null; Why = 'an answer that is not JSON' } }
    [pscustomobject]@{ Answer = $answer; Why = $null }
}

# Reads every page of a list: the answer itself, or its $Key property, as the installations list nests it. Returns the
# items, or why they couldn't be read: a page refused, not JSON, without $Key, or not a list counts as unreadable, never
# as an empty list.
function Read-HardeningList([string]$Path, [string]$Key = '') {
    $items = [Collections.Generic.List[object]]::new()
    $joiner = if ($Path.Contains('?')) { '&' } else { '?' }
    for ($page = 1; ; $page++) {
        $read = Read-HardeningAnswer "$Path${joiner}per_page=$hardeningPageSize&page=$page"
        if ($read.Why) { return [pscustomobject]@{ Items = $null; Why = $read.Why } }
        $list = $read.Answer
        if ($Key) {
            if ($list -isnot [Management.Automation.PSCustomObject] -or $list.PSObject.Properties.Name -notcontains $Key) { return [pscustomobject]@{ Items = $null; Why = "the answer has no $Key" } }
            $list = $list.$Key
        }
        if ($list -isnot [array]) { return [pscustomobject]@{ Items = $null; Why = "the answer is not a list$(if ($Key) { " under $Key" })" } }
        foreach ($item in $list) { $items.Add($item) }
        if ($list.Count -lt $hardeningPageSize) { break }
    }
    [pscustomobject]@{ Items = $items.ToArray(); Why = $null }
}

# Reads a list of names for a line of the report: each item's $Field, none, or not readable with the reason.
function Format-HardeningNames([string]$Path, [string]$Field, [string]$Key = '') {
    $read = Read-HardeningList $Path $Key
    if ($read.Why) { return "not readable ($($read.Why))" }
    $names = @($read.Items | ForEach-Object { "$($_.$Field)" } | Where-Object { $_ })
    if ($names.Count) { $names -join ', ' } else { 'none' }
}

# A control's state as the hardening report prints it: on, off, or not readable with the reason, which a string holds.
function Format-HardeningState($State) {
    if ($State -is [string]) { "not readable ($State)" } elseif ($State) { 'on' } else { 'off' }
}

# Whether a repository has the file at its root, in .github or in docs, where GitHub looks for a community file: $true,
# $false, or, as a string, why it can't be told.
function Test-CommunityFile([string]$Name, [string]$File) {
    foreach ($folder in '', '.github/', 'docs/') {
        $read = Invoke-HostApi gh "repos/$Owner/$Name/contents/$folder$File"
        if ($read.Status -eq 200) { return $true }
        if ($read.Status -ne 404) { return "couldn't read $folder${File}: $(Get-FailureReason $read)" }
    }
    $false
}

# The visibility gate: each public repository, archived ones and forks aside, without a contribution-policy value, a
# SECURITY.md or the baseline's pull request rule on its default branch. The organization's .github repository gives
# its SECURITY.md to every repository without one of its own, so a repository is named for it only when neither has one.
function Write-VisibilityGate([string]$Prefix) {
    $gate = "${Prefix}visibility gate: "
    $repos = Read-HardeningList "orgs/$Owner/repos?type=public"
    if ($repos.Why) { Write-Host "${gate}not readable ($($repos.Why))"; return }
    $public = @($repos.Items | Where-Object { $_ -and -not $_.archived -and -not $_.fork } | Sort-Object name)
    $values = Read-HardeningList "orgs/$Owner/properties/values"
    $policies = @{}
    if (-not $values.Why) {
        foreach ($entry in @($values.Items | Where-Object { $_ })) {
            $value = @($entry.properties | Where-Object { $_.property_name -eq 'contribution-policy' } | ForEach-Object { $_.value }) | Select-Object -First 1
            if ($value) { $policies["$($entry.repository_name)"] = "$value" }
        }
    }
    $default = Test-CommunityFile '.github' 'SECURITY.md'
    $gaps = 0
    foreach ($repository in $public) {
        $lacks = @(); $unread = @()
        if ($values.Why) { $unread += "contribution policy ($($values.Why))" } elseif (-not $policies.ContainsKey("$($repository.name)")) { $lacks += 'a contribution policy' }
        $security = Test-CommunityFile "$($repository.name)" 'SECURITY.md'
        if ($security -is [string]) { $unread += "SECURITY.md ($security)" }
        elseif (-not $security -and $default -isnot [string] -and -not $default) { $lacks += 'a SECURITY.md' }
        $rules = Read-HardeningAnswer "repos/$Owner/$($repository.name)/rules/branches/$($repository.default_branch)"
        if ($rules.Why) { $unread += "the baseline ($($rules.Why))" }
        elseif (-not @($rules.Answer | Where-Object { $_.type -eq 'pull_request' }).Count) { $lacks += 'the baseline''s pull request rule' }
        if ($lacks.Count -or $unread.Count) {
            $gaps++
            $parts = @()
            if ($lacks.Count) { $parts += "lacks $($lacks -join ', ')" }
            if ($unread.Count) { $parts += "not readable: $($unread -join '; ')" }
            Write-Host "${gate}$($repository.name) $($parts -join '; ')"
        }
    }
    if (-not $public.Count) { Write-Host "${gate}no public repository, archived ones and forks aside" }
    elseif (-not $gaps) { Write-Host "${gate}each of the $($public.Count) public repositories has a contribution policy, a SECURITY.md and the baseline" }
    if ($default -is [string]) { Write-Host "${gate}the organization's default SECURITY.md is not readable ($default), so a repository without its own isn't named for it" }
}

# The organization's hardening, as ADR-0052's tenth decision has it: each organization control it lists, reported
# as on, off or not readable, for an owner to change in the organization's settings. It changes nothing, so -WhatIf
# prints the same, and nothing it reads fails the run. A control GitHub has no REST API for is reported as not readable,
# with where an owner checks it. The settings, Actions and list parts stay in this one function: each is a few lines,
# and only the visibility gate, which loops over repositories, has a function of its own.
function Write-OrganizationHardeningReport {
    $prefix = "organization ${Owner}: hardening: "
    $org = Read-HardeningAnswer "orgs/$Owner"
    # Each setting of the organization's own answer: the field, and whether a value means the control is on. GitHub shows
    # these fields to an owner only.
    $settings = @(
        @{ Label = 'two-factor authentication required'; Field = 'two_factor_requirement_enabled'; IsOn = { param($v) [bool]$v } }
        @{ Label = 'members'' base permission read or none'; Field = 'default_repository_permission'; IsOn = { param($v) "$v" -in 'read', 'none' }; Show = $true }
        @{ Label = 'only owners create public repositories'; Field = 'members_can_create_public_repositories'; IsOn = { param($v) -not [bool]$v } }
        @{ Label = 'only owners change repository visibility'; Field = 'members_can_change_repo_visibility'; IsOn = { param($v) -not [bool]$v } }
        @{ Label = 'only owners delete or transfer repositories'; Field = 'members_can_delete_repositories'; IsOn = { param($v) -not [bool]$v } }
        @{ Label = 'only owners invite outside collaborators'; Field = 'members_can_invite_outside_collaborators'; IsOn = { param($v) -not [bool]$v } }
    )
    foreach ($setting in $settings) {
        $value = if (-not $org.Why) { $org.Answer.($setting.Field) }
        $state = if ($org.Why) { "couldn't read orgs/${Owner}: $($org.Why)" }
        elseif ($null -eq $value) { "the answer has no $($setting.Field); GitHub shows it to an owner only" }
        else { & $setting.IsOn $value }
        $shown = if ($setting.Show -and $state -isnot [string]) { " ($value)" } else { '' }
        Write-Host "${prefix}$($setting.Label): $(Format-HardeningState $state)$shown"
    }

    Write-Host "${prefix}owner approval of GitHub App and OAuth app installs: not readable (no REST API reads it; an owner checks Settings > Third-party Access)"
    Write-Host "${prefix}installed GitHub Apps, for the quarterly review: $(Format-HardeningNames "orgs/$Owner/installations" 'app_slug' 'installations')"
    Write-Host "${prefix}outside collaborators, for the quarterly review: $(Format-HardeningNames "orgs/$Owner/outside_collaborators" 'login')"

    $actions = Read-HardeningAnswer "orgs/$Owner/actions/permissions"
    $allowed = $actions.Answer.allowed_actions
    $detail = ''
    $state = if ($actions.Why) { "couldn't read orgs/$Owner/actions/permissions: $($actions.Why)" }
    elseif ("$($actions.Answer.enabled_repositories)" -eq 'none') { $detail = ' (Actions are off on every repository)'; $true }
    elseif ($allowed -eq 'all') { $detail = ' (all actions)'; $false }
    elseif ($allowed -eq 'local_only') { $detail = ' (local_only)'; $true }
    elseif ($allowed -eq 'selected') {
        $selected = Read-HardeningAnswer "orgs/$Owner/actions/permissions/selected-actions"
        $detail = if ($selected.Why) { " (selected; the list isn't readable: $($selected.Why))" }
        else {
            $patterns = @($selected.Answer.patterns_allowed | Where-Object { $_ }).Count
            $owned = if ($selected.Answer.github_owned_allowed) { 'allowed' } else { 'not allowed' }
            $verified = if ($selected.Answer.verified_allowed) { 'allowed' } else { 'not allowed' }
            " (selected: GitHub-owned $owned, verified $verified, $patterns listed pattern$(if ($patterns -ne 1) { 's' }))"
        }
        $true
    }
    elseif ($null -eq $allowed) { 'the answer has no allowed_actions' }
    else { "an allowed_actions it doesn't know: $allowed" }
    Write-Host "${prefix}Actions limited to GitHub-owned, verified or listed actions: $(Format-HardeningState $state)$detail"
    $pinned = $actions.Answer.sha_pinning_required
    $state = if ($actions.Why) { "couldn't read orgs/$Owner/actions/permissions: $($actions.Why)" } elseif ($null -eq $pinned) { 'the answer has no sha_pinning_required' } else { [bool]$pinned }
    Write-Host "${prefix}actions pinned to a full-length commit SHA required: $(Format-HardeningState $state)"

    Write-VisibilityGate $prefix

    Write-Host "${prefix}blocked users: $(Format-HardeningNames "orgs/$Owner/blocks" 'login'); an owner blocks an account in Settings > Moderation > Blocked users, or with gh api -X PUT orgs/$Owner/blocks/<login>"
}

if ($OrganizationPolicy) { $workflow = Set-OrganizationWorkflowPermissions; $forkApproval = Set-OrganizationForkApproval; $policy = Set-OrganizationEventPolicy; $property = Set-OrganizationContributionProperty; $scanning = Write-OrganizationCodeScanningReport; Write-OrganizationHardeningReport; if ($workflow -and $forkApproval -and $policy -and $property -and $scanning) { exit 0 } else { exit 1 } }
$failed = $false
foreach ($name in Get-Targets) {
    try { Set-Baseline $name } catch { Write-Host "${name}: FAILED: $($_.Exception.Message)" -ForegroundColor Red; $failed = $true }
}
# A repository that failed fails the run, so a caller such as New-Project.ps1, or a person reading the exit code, sees it.
# An explicit exit 0 keeps a gh call that failed inside the run, such as Read-Rulesets' first read on GitHub Free, from
# leaking its code into $LASTEXITCODE for a caller that runs the script with &, as New-Project.ps1 does.
if ($failed) { exit 1 }
exit 0
