# Set-RepositoryBaseline.ps1

> Part of the [Project Template README](../README.md). [docs/adopt.md](adopt.md#2-protect-the-default-branch-and-tags) says when to run the baseline and how to check it; this page is the reference.

A repository on GitHub should take changes only through pull requests, whatever its CI is.

## Run It

```powershell
.\tools\Set-RepositoryBaseline.ps1 -Repo NCodeGroup/Buffers -WhatIf     # shows what it would do, and each setting's state
.\tools\Set-RepositoryBaseline.ps1 -Repo NCodeGroup/Buffers     # reads the manifest; no other argument
.\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -RequireChecks auto -WhatIf   # lists the checks it would require
.\tools\Set-RepositoryBaseline.ps1 -All -Owner NCodeGroup
```

## The Manifest

A repository's manifest is what it already has on its default branch: `.copier-answers.yml`, the Landing section of `AGENTS.md` and its workflows. The script needs only the repository's name and reads the rest from there ([ADR-0068](../template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).

- **What the manifest decides:**
  - The required checks.
  - The contribution policy.
  - The merge queue, under `merge: auto` and in every public repository ([ADR-0904](../template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md)).
  - The protect hook.
  - The approvals, from `code-review.yml`.
  - The CodeQL and release-asset workflows.
  - Whether releases stay mutable, from the `mutable_releases` answer.
- **What GitHub decides live:** the repository's visibility, its writers, the approver secret and the plan.
  - The derived checks are the same for a public and a private repository.
  - What differs by visibility: a private repository on GitHub Free gets no rulesets, and the pre-push hook protects it ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
  - Only a public repository gets secret scanning and push protection, CodeQL, Scorecard and the `pull_request_target` event policy.
- **The required checks, without `-RequireChecks`:** a repository with a `.copier-answers.yml` gets them in three parts.
  - First, the checks its answers imply: the list `.template/Test-MergeGate.ps1` checks, which is `build-and-test`, `Markdown checks` and `Dependency review`, plus `reproducible-build` for a .NET library, `Container image`, `Helm chart`, `Code review pin`, the `e2e_check` answer's check and each check the `required_checks` answer names, once.
    - `Check sign-off` is left out, since the contribution policy adds it.
    - Each check counts once a workflow on the default branch that runs on `pull_request` defines its job, a job whose `name:` holds `${{ matrix.<key> }}` counting for each name its matrix's lists give.
  - Second, a check "Protect main" already requires stays while another app, or none, reports it, or a workflow on the default branch names it.
    - A GitHub Actions check no workflow names is dropped, since it never reports and blocks every merge.
  - Third, where that leaves none, the GitHub Actions jobs that passed on the latest merged pull request, leaving out a job whose workflow filters `pull_request` by paths.
  - A repository not made from the template, such as the template's own, keeps its answers for the baseline in a `.copier-answers.yml` with neither `_src_path` nor `stack` ([ADR-0932](../template/docs/decisions/project-template/0932-a-repository-not-made-from-the-template-answers-for-the-baseline-alone.md)).
    - It implies only the checks its `required_checks` and `e2e_check` answers name, and none of the jobs the template renders.
    - A file with only one of the two still implies the template's jobs.
  - A file it can't read leaves the checks as they are, and a repository without `.copier-answers.yml` keeps its checks.
- **The repository's own settings:** every setting the script takes for one repository is an answer in its `.copier-answers.yml`, so `-Repo` alone applies it ([ADR-0903](../template/docs/decisions/project-template/0903-a-repositorys-answers-record-every-setting-the-baseline-takes-for-it.md)).
  - `required_checks` names the checks of its own workflows that the merge gate requires, as Required Checks says.
  - `mutable_releases` keeps its releases mutable, as Immutable Releases says.
  - The merge value stays in the Landing section of `AGENTS.md`, which the script reads; `-Merge auto` sets up the gate for one run before that line says `auto`.
- **Overrides, for one run:** `-RequireChecks '<names>'` names every check, the template's too, `-RequireChecks auto` reads the latest merged pull request, as Required Checks says, and `-SkipImmutableReleases` leaves releases mutable.

## When It Runs

The script runs for a new repository, an adopted one and one that is protected already, and its behavior differs for each.

- **A new repository:** `New-Project.ps1 -CreateRemote` runs it for a GitHub repository after the first push with `-Repo <owner>/<name>` alone, requiring the checks the manifest implies.
  - `-NoBaseline` skips it.
  - If it fails, the repository exists and the script says how to run it again.
  - It can leave the code-scanning rule out: where an organization's security configuration turns CodeQL's default setup on, the setup may analyze no language yet right after the first push; the run then sets its languages, and says so where GitHub lists none by its end.
  - A later run adds the rule to "Protect main" once the setup lists a language.
    - [ADR-0030](../template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md) and [ADR-0068](../template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md) record it.
  - A new project has `.github/workflows/codeql.yml`, so this run counts it as CodeQL's setup instead: it turns the default setup off and adds the rule ([ADR-0044](../template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- **A private repository on GitHub Free:** it has no rulesets, because GitHub refuses them with "Upgrade to GitHub Pro or make this repository public to enable this feature."
  - The script reports both rulesets as not available and applies every other setting.
    - It writes nothing for auto-merge, which GitHub offers on a private repository only on a paid plan, and reports it as not available and off, with the reason; it reports the merge gate as unenforceable, so a person merges every pull request (`merge: person`).
  - It says the pre-push hook protects the default branch where AGENTS.md says protect: hook, or else names that fix ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
- **An adopted repository:** `Adopt-Project.ps1` only commits locally, so it prints the command to run.
  - `Adopt-Project.ps1` prints `-Repo <owner>/<name>` alone: the run reads the checks from the manifest, or, for a repository with its own CI, from its latest merged pull request.
- **A repository that is protected already:** an active ruleset on the default branch that requires pull requests, or the "Protect main" ruleset an earlier run made, is kept.
  - Both still get the release tags ruleset, the security settings, auto-merge and the event policy, so running the script again brings a repository protected by an older version up to date.
  - `-WhatIf` shows what the script would do.
  - `-All -Owner <owner>` covers every repository an owner has, except archived repositories, forks and a security advisory's temporary private fork.
  - A security advisory's temporary private fork is a private repository named `<parent>-ghsa-xxxx-xxxx-xxxx` beside its `<parent>`, which GitHub owns.
  - The run names each repository it leaves alone, and changes nothing there, also with `-Repo`.
  - A repository the script skips for its default branch, because CodeQL's default setup can't be read or `-RequireChecks auto` finds nothing to require, gets nothing else either.
  - GitHub Free has no organization rulesets, so this applies them to each repository.

## The Default Branch Ruleset

`tools/Set-RepositoryBaseline.ps1` gives a repository a "Protect main" ruleset on its default branch, the same shape as this repository's.

- No deletion.
- No force push.
- A pull request is required, with every conversation resolved, so a finding from the review bot, CodeQL or a person blocks the merge until it is resolved.
- Merge-commit or rebase merges only, never squash, so each commit of a plan stays on the branch, as a project's ADR-0013 records.
  - A project that squash-merges, such as through a merge queue, supersedes that one record.
- Where CodeQL's default setup is configured and analyzes at least one language, a code-scanning rule that blocks a pull request whose CodeQL results add an alert at warning level or above or a security alert of any severity.
- No bypass. The one exception lasts only while a person runs [the break-glass revert](#the-break-glass-revert).
- The ruleset also dismisses stale approvals on a push.
  - An earlier run's "Protect main" ruleset gets this on the next run, like conversation resolution.
  - A ruleset of the owner's keeps its shape.

It also turns on delete-branch-on-merge, and turns off "Always suggest updating pull request branches", so a pull request that is behind shows no Update branch button ([ADR-0958](../template/docs/decisions/project-template/0958-the-baseline-turns-off-suggested-pull-request-branch-updates.md)).

### Approvals

The script requires no approval, except where NCode Review's approver is set up, or the default branch's `.github/workflows/code-review.yml` passes `approve: true` and a second person has write access: there it requires one approval, of the last push ([ADR-0022](../template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja)).

- **Approver set up:** the ruleset requires one approval, of the last push, with one writer too.
  - NCode Review's approver is set up where `code-review.yml` passes `approve: true` and `approver-private-key`, and the repository's `code-review` environment holds `NCODE_REVIEW_APPROVER_PRIVATE_KEY`.
  - The NCode Review Approver, an app that can write, submits the approval with a token that can only write pull requests ([ADR-0036](../template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).
  - With the input but no secret, the run names `tools/Enable-CodeReview.ps1 -ApproverPrivateKeyPath` from NCodeGroup/code-review and requires no approval for it.
- **Approver not set up, a second writer:** it requires one approval, of the last push, where the default branch's `.github/workflows/code-review.yml` passes `approve: true` and a second person has write access ([ADR-0022](../template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja)).
- **One writer:** it requires no approval and no approval of the last push, even with `approve: true`, where one person has write access and NCode Review's approver isn't set up.
  - It counts the writers as the users the repository's collaborators list gives with push access or more.
  - It turns both off in a "Protect main" that requires an approval, saying so, also with `-WhatIf`.
  - It does this because GitHub counts toward a required approval only a review from someone with write access, never the author's, and NCode Review's app has none ([ADR-0034](../template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md)).
  - It turns both off the same way in a ruleset of the owner's on the default branch, keeping the rest of that ruleset as its owner set it ([ADR-0926](../template/docs/decisions/project-template/0926-the-baseline-turns-off-approval-settings-that-block-every-merge-in-a-ruleset-of-the-owners.md)).
  - Where GitHub refuses the change, to "Protect main" or to a ruleset of the owner's, the run prints a notice with the command that requires no approval and no approval of the last push in it.
- **A collaborators list it can't read:** the run names it, and the ruleset then gets no approval it doesn't have and keeps those it has.
- **Approval of the last push without an approval:** it never requires this, because GitHub then waits for an approval from someone other than the pusher and never lets an author approve their own pull request, so every merge stays blocked where one maintainer authors every pull request.
- **Approval of the last push left on with no approval required:** an older run or a hand-made ruleset of the name "Protect main" can have it on with no approval required.
  - The script turns it off, and the run says so, also with `-WhatIf` ([ADR-0031](../template/docs/decisions/project-template/0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md.jinja)).
  - A ruleset that requires approvals keeps it.
- **A ruleset of the owner's with it on and no approval:** the script turns it off there too, unless an approval someone other than the author can give meets it, keeping the rest of that ruleset as its owner set it ([ADR-0926](../template/docs/decisions/project-template/0926-the-baseline-turns-off-approval-settings-that-block-every-merge-in-a-ruleset-of-the-owners.md)).
- **Either ruleset where GitHub refuses the change:** the script prints the `gh api` command that turns it off.
- **`-All -WhatIf`:** it lists these rulesets.

### Required Checks

- Without `-RequireChecks`, a repository with a `.copier-answers.yml` gets the checks [the manifest](#the-manifest) implies, and each run keeps them current.
- A project whose own workflows run checks the merge gate needs names them in its `required_checks` answer, so every run requires them with `-Repo` alone ([ADR-0903](../template/docs/decisions/project-template/0903-a-repositorys-answers-record-every-setting-the-baseline-takes-for-it.md)).
  - It records them once, such as with `.\.template\Update-Project.ps1 -Data @{ required_checks = 'Reference tests (ubuntu-latest), Benchmark gate' }`.
  - A comma in a check's name is written twice there, since one comma separates two checks: `'Test the baseline,, the rulesets, build'` names `Test the baseline, the rulesets` and `build`.
  - Each is required once a workflow on the default branch that runs on `pull_request` defines its job, and is listed as waiting until then.
  - Name jobs that also run on `merge_group`: the script adds a merge queue only once every check the ruleset requires runs on `merge_group`, and says why where it adds none.
    - Under `merge: auto`, or where "Protect main" keeps a merge queue, the script prints a notice naming each required check whose job no workflow on the default branch that runs on `merge_group` defines, and still requires it.
- `-RequireChecks` overrides that for one run: it names every CI job a pull request must pass as required status checks, the template's too.
  - One value is a list, split at each comma, as `pwsh -File` passes one; from PowerShell, two values or more are each one check, as given, so a job name that holds a comma is named among others: `-RequireChecks 'Test the baseline, the rulesets', 'build'`.
- It requires them on a branch that is up to date with the default branch, except beside a merge queue that the repository's `.template/Test-MergeGate.ps1` counts in its place, which tests each pull request on the default branch as it merges ([ADR-0904](../template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md)).
- Name only jobs that run on pull requests with `-RequireChecks`, because a job that runs on a release or a schedule never reports on a pull request, and requiring it would block every merge.
- **`-RequireChecks auto`:** it names the jobs for you, from the latest merged pull request, and leaves out a job whose workflow filters `pull_request` by `paths` or `paths-ignore`.
  - It reads the check runs on the head commit of the latest pull request merged into the default branch, which it finds among every closed pull request.
  - It requires the GitHub Actions jobs that ran there for the `pull_request` event and passed.
  - It leaves out, with the reason, the review bot's advisory `Code review`, which the person who merges waits for instead ([ADR-0019](../template/docs/decisions/project-template/0019-nothing-requires-the-code-review-check-the-person-who-merges-waits-for-it.md.jinja)), and its `pull_request_target` job.
  - It also leaves out `CodeQL` (the code-scanning rule covers it), its Analyze jobs and `codeql.yml`'s `CodeQL languages` job.
  - It also leaves out checks other apps report, and anything skipped, neutral, failed or unfinished, since a skipped required check counts as passing.
  - A repository with no merged pull request, or no check to require, is skipped with the reason and nothing changes.
  - With `-WhatIf` it lists the checks and prints the command that names them, to trim and run.
  - A job whose name has a comma is listed apart, since `-RequireChecks` would split it.
  - `-All -RequireChecks auto` reads each repository's own pull request.
  - The list comes from one pull request, and every run says so.
  - A job whose workflow has a `branches` filter reports nothing on a pull request the filter skips, and that pull request can't merge, so run `-WhatIf` first and leave such jobs out; `auto` leaves out a job whose `pull_request` filters by `paths` or `paths-ignore` itself.

### CodeQL and Code Scanning

- Where it reads CodeQL's default setup as configured with a language to analyze, it switches the setup to the extended query suite.
  - It does this before it writes the ruleset, so a refused switch changes nothing and the next run retries it.
- GitHub can report a default setup as configured with no language, `"state":"configured","languages":[]`, such as when an organization's enforced security configuration turned default setup on before any CodeQL setup ran: CodeQL then runs on no pull request, and the rule blocks every one with every check green.
  - The script sets the languages CodeQL supports in the repository, as `repos/<owner>/<name>/languages` lists them, and `actions` where the default branch has a workflow file ([ADR-0928](../template/docs/decisions/project-template/0928-the-baseline-sets-codeqls-languages-where-its-default-setup-analyzes-none.md)).
  - It then reads the setup up to 12 times, 15 seconds apart, `-SetupPause` seconds where that is given, and adds the rule in the same run once the setup lists a language.
  - Where it lists none by then, GitHub refuses the change, the languages or the workflows can't be read or CodeQL supports none of the languages, the script counts the setup as not configured.
  - It then leaves the rule out, says why, and switches no suite, since the switch sends `query_suite` alone and sets up no language.
  - A later run adds the rule once the setup lists a language ([ADR-0030](../template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md)).
  - A run that leaves "Protect main" otherwise alone adds the rule where it has none and CodeQL runs on pull requests: it sends the ruleset's rules alone and switches no query suite ([ADR-0068](../template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- A workflow on the default branch that runs CodeQL on `pull_request` counts as CodeQL's setup instead, such as the `.github/workflows/codeql.yml` every GitHub project gets.
  - It counts only when one of its analyze steps uploads its results: one whose steps set `upload` to `never`, `false` or `failure-only` leaves the default setup on ([ADR-0951](../template/docs/decisions/project-template/0951-a-workflow-that-uploads-no-codeql-results-is-no-codeql-setup.md)).
  - It does so because CodeQL's default setup analyzes no pull request from a fork, so the rule could never be met for one, and GitHub refuses the workflow's results while the default setup is on.
  - A ruleset the script creates or rewrites then gets the code-scanning rule whatever the default setup says, with no suite switch.
  - The script turns the default setup off before it writes the ruleset, so a refusal fails the repository and changes nothing.
  - A run that leaves the ruleset alone reports the change as set, already set, would set or not available, with the languages the default setup analyzed, and goes on.
  - An organization's security configuration that enforces default setup refuses the change: an owner sets its code scanning to "Enabled with advanced setup allowed", as `-OrganizationPolicy -AllowAdvancedSetup` does ([ADR-0044](../template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- A "Protect main" ruleset that already has a code-scanning rule, such as one an older version of the script made, keeps that rule and its alert thresholds.
  - The script never switches that repository's suite, since the extended suite can raise new alerts the rule would then block merges on.
  - It reads the default setup and, when it runs another suite, prints a notice with the `gh api` command that switches it by hand.
  - Where the setup is configured but analyzes no language and the rule requires CodeQL, the script sets its languages too, and warns that every pull request stays blocked only where the setup still lists none.
  - The rule stays: the script never removes it.
  - It prints the notice or the warning also for a "Protect main" that sits beside a ruleset of the owner's.

### A Ruleset Already in Place

- A default-branch ruleset that already requires pull requests, its own or one someone else shaped, keeps its shape.
- The script turns on its conversation resolution where it is off, and in a ruleset of the owner's also sets the merge queue and the up-to-date requirement and turns off the approval settings that block every merge, as Approvals above says, changing nothing else there but the required checks the next bullet adds.
  - It does this so every repository blocks a merge until each discussion is resolved, as a project's ADR-0014 records.
- Without `-RequireChecks`, it adds to a ruleset of the owner's each required check its `.copier-answers.yml` implies that no active ruleset on the default branch requires, once a workflow there defines the check's job ([ADR-0980](../template/docs/decisions/project-template/0980-the-baseline-adds-the-required-checks-a-ruleset-of-the-owners-lacks.md)).
  - It never removes, renames or edits a check there, and where GitHub refuses the write, its `merge gate: incomplete` line names the ruleset, the checks and the page where a person adds them.

## The Break-Glass Revert

A revert goes through the merge gate like any change. When one can't wait, such as while the review bot is down and a merge broke production, a person merges it past the gate with `tools/break-glass-revert.mjs` ([ADR-0952](../template/docs/decisions/project-template/0952-an-urgent-revert-passes-the-merge-gate-only-through-a-persons-scripted-break-glass.md)).

```powershell
node tools/break-glass-revert.mjs --repo NCodeGroup/Buffers --pull-request 42 --reason "Production is down since #41" --dry-run
node tools/break-glass-revert.mjs --repo NCodeGroup/Buffers --pull-request 42 --reason "Production is down since #41"
node tools/break-glass-revert.mjs --repo NCodeGroup/Buffers --restore     # after an interrupted run
```

- **Before it:** open the revert as a pull request, with GitHub's Revert button or `git revert`, and wait for its required checks.
- **It needs:** a terminal of your own, `gh` signed in as an admin of the repository, and Git 2.40 or later. No agent runs it, and it refuses a session an agent or a workflow runs.
- **It takes only an exact revert:** each commit of the pull request undoes a commit on the default branch and changes nothing else, which it checks by making the revert again.
  - Every required check must have passed on the pull request's head.
  - It refuses a draft, a pull request from a fork, one into another branch and one that conflicts.
- **What it does:** it asks you to type the pull request's name, adds a bypass for repository admins to the repository's own rulesets on the default branch, merges, takes the bypass off and reads each ruleset back.
  - It takes the bypass off also when a step fails or you press Ctrl+C.
  - It files an issue that says who ran it, why, what it reverts and whether the bypass is off.
- **When it exits 3,** a bypass may still be on: run it with `--restore`.
  - `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>` prints such a bypass as `merge gate: no bypass actor: missing`. The weekly `merge-gate.yml` run can't see one, since GitHub hides a ruleset's bypass list from its token.
- An organization's ruleset isn't changed, so its rules still hold.

## The Release Tags Ruleset

The script gives the repository a "Protect release tags" ruleset too, on the tags matching `v*`.

- No deletion and no update, so a release tag is never moved.
- No bypass.
- A release tag names one published package set, so it never changes.
- Creating one stays open, so the Tag and publish release workflow's `GITHUB_TOKEN` can tag a release as its pull request merges, and `/ship-plan` can when that workflow didn't.
- A ruleset of that name is left alone whatever its state.
- An active tag ruleset on `v*` tags, or on every tag, that already refuses both deletion and update is left alone too.

## Security Settings

The script then turns on the security settings a public project should have, each where it is off.

- **Workflow token:** it sets the workflow token (`GITHUB_TOKEN`) read-only by default, with GitHub Actions not allowed to create or approve pull requests, in every repository.
  - It does this because any workflow's approval would count toward a required approval, and `raise-baseline.yml` opens no pull request itself (ADR-0036).
  - `-OrganizationPolicy` sets the organization's defaults the same way.
- **Fork pull request approval:** it raises the approval policy for workflows from fork pull requests from `first_time_contributors` to `first_time_contributors_new_to_github`, so only an account new to GitHub waits for a maintainer's approval.
  - `-OrganizationPolicy` raises it for the organization too.
  - It leaves the stricter `all_external_contributors` and a policy it doesn't know as they are.
  - It checks no runner or workflow, so where it raises the policy it prints a notice that a repository with a self-hosted runner or a `pull_request` workflow that uses secrets must keep `all_external_contributors` ([ADR-0039](../template/docs/decisions/project-template/0039-fork-pull-request-workflows-run-for-established-contributors.md)).
  - Where the repository's contribution policy is `curated` or `maintainers` it sets `all_external_contributors`, since such a repository takes no outside pull request ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).
- **Secret scanning:** it turns on secret scanning and its push protection.
- **Dependabot:** it turns on Dependabot alerts and Dependabot security updates, which need the alerts.
- **Private vulnerability reporting:** it turns it on.
- Each setting is read first and reported as set, already set, would set (with `-WhatIf`) or not available, with the reason.
- None costs money: secret scanning and its push protection are left out of a repository that isn't public, where they need the paid GitHub Secret Protection.
- A setting the API won't read or refuses to change, such as private vulnerability reporting on a private repository, or a token setting the organization decides, is reported, and the run goes on with the next one.
- Requiring actions to be pinned to a full-length commit SHA is left out, because it fails every workflow that names an action by tag, which an adopted repository's workflows may.

### Immutable Releases

The script also turns on immutable releases where they are off, after which GitHub signs an attestation of each release it publishes, which `gh release verify` checks.

- It leaves them off where a `.yml` or `.yaml` file in the default branch's `.github/workflows` runs on a `release` event or uploads release assets (`gh release upload`, `actions/upload-release-asset`, `softprops/action-gh-release` or `uploadReleaseAsset`).
  - Such a file is, for example, `release-provenance.yml`, which attaches a library's packages to its release, or a project's own workflow that attaches files.
  - It leaves them off because an immutable release refuses a file attached after it is published.
- It does not leave them off for a workflow that attaches files with `gh release upload` only to a draft it made with `gh release create --draft` and publishes after with `gh release edit --draft=false`, as NCodeGroup/brand's `publish.yml` does.
- It leaves them off where it can't read a workflow file.
- It leaves them off with `-SkipImmutableReleases`.
- It leaves them off where the default branch's `.copier-answers.yml` answers `mutable_releases: true`, the repository's own record of the same choice, or where it can't read that file ([ADR-0903](../template/docs/decisions/project-template/0903-a-repositorys-answers-record-every-setting-the-baseline-takes-for-it.md)).
  - Where they are already on beside that answer, the run turns them off.
  - `.template/Update-Project.ps1` and `Adopt-Project.ps1` then say to delete `SECURITY.md`'s "Releases are immutable" paragraph, which a project's own `SECURITY.md` keeps.
- Where such a workflow is the reason, the line names the files, and `.template/Update-Project.ps1` then says to delete `SECURITY.md`'s "Releases are immutable" paragraph.
  - `Adopt-Project.ps1` prints the same note.
- Where they are already on, it turns them off only where the repository's own files contradict them ([ADR-0930](../template/docs/decisions/project-template/0930-the-baseline-turns-off-what-a-repositorys-own-files-contradict.md)):
  - `.copier-answers.yml` answers `mutable_releases: true`.
  - A workflow uploads files to a published release: a `gh release upload` to a release it didn't leave a draft, or an upload action or the API in a workflow a `release` event starts.
  - `gh api -X PUT repos/<owner>/<name>/immutable-releases` turns them back on.
- A workflow that only runs on a `release` event, or whose upload may go to a draft, may work with them: the run leaves them on and prints a notice with the `gh api -X DELETE` command.
- An answers file or a workflow it can't read changes nothing. Where the organization enforces immutable releases, the line says `not available` and names that.

## Auto-Merge

The script allows auto-merge where it is off, read and reported the same way, so `.github/workflows/code-review-auto-merge.yml` can have a Dependabot bump of NCode Review merge itself ([Keep a Project Current](stay-current.md)).

- Allowing it merges nothing by itself.
- A pull request merges itself only once someone, or that workflow, turns auto-merge on, and still waits for what the ruleset requires and merges only as it allows.
- Under `merge: auto` in the default branch's `AGENTS.md`, it waits for the merge gate: see [The Merge Gate](#the-merge-gate).
- On a private repository on GitHub Free, where GitHub refuses the rulesets, it writes nothing: the line says `not available and off`, with the reason ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).

## The Merge Gate

Where the default branch's `AGENTS.md` Landing section says `merge: auto`, an agent lands a clean pull request through auto-merge ([ADR-0065](../template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).

It does so only while the merge gate is complete ([ADR-0064](../template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).

Under `merge: person`, the default when the line is missing, the baseline runs no gate check.
It adds the merge queue to a public repository only once its `.template/Test-MergeGate.ps1` names [ADR-0904](../template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md), so its gate counts the queue in place of the up-to-date requirement.
Until then the run prints `merge queue: not added (<why>)`.
A `merge` value that is neither `person` nor `auto` is treated as `person`, with a notice.

- It adds a merge queue to "Protect main", whether the script creates, rewrites or patches that ruleset, once every check the ruleset requires runs on `merge_group`.
  - The queue merges with a merge commit, groups on all green and waits 60 minutes for a check.
  - It builds up to 5 entries at once and merges one pull request at a time, so each merge is a push of its own, with its own release.
  - A rewrite of "Protect main" keeps a merge queue it finds, since the script never loosens a ruleset, and sets one that squashes or merges groups to merge one pull request at a time with a merge commit.
  - A ruleset of the owner's gets the same merge queue and up-to-date requirement, set in place with the rest of that ruleset kept, its queue merging with a merge commit where the ruleset allows one, else by squashing, else by rebasing ([ADR-0921](../template/docs/decisions/project-template/0921-the-baseline-gives-a-ruleset-of-the-owners-the-merge-gates-queue-merging-as-that-ruleset-allows.md)).
- It then runs `template/.template/Test-MergeGate.ps1 -WithoutAutoMerge -Merge auto` after every other setting and prints its lines, one `merge gate: <part>: <state>` per part, each `present`, `missing`, `not readable` or `not required`.
  - The parts are: pull requests required, force pushes refused, deletion refused, stale approvals dismissed on push, every conversation resolved, one approval, of the last push, no bypass actor, merge queue, and required checks on an up-to-date branch.
  - Then come one `required check <context>` per context, code scanning by CodeQL, the review bot's approver, secret scanning, and secret scanning push protection.
  - The check reads every file from the default branch and every setting through `gh api` with REST paths only.
  - It counts the rules of every active ruleset on the default branch, the organization's too, and reads a bypass list only where GitHub shows it to someone who can edit the ruleset.
  - The last line is the summary: `merge gate: complete`, `incomplete`, `unreadable`, `unenforceable` or `not required`.
- The required checks follow the stack in the default branch's `.copier-answers.yml`, each required from GitHub Actions so no other app's status meets it.
  - `build-and-test` for every project.
  - `reproducible-build` for a .NET library (`stack: dotnet` and `nuget_package: true`).
  - `Check sign-off` where `contributions: open`.
  - `Markdown checks` for every project: the `markdown` job of `ci.yml`, which runs `.template/check-markdown.mjs` on the Markdown files Git tracks outside any `vendor/` folder, whose copies keep their source's links, so a relative link or heading anchor that points nowhere fails it.
    - It also fails when the project's instruction files load too much, as `.template/check-instructions.mjs` finds.
  - `Dependency review` for every project: `.github/workflows/dependency-review.yml`, which fails a pull request that adds a dependency with a known vulnerability of moderate severity or above.
    - A merge group passes at once, and so does a private repository, where GitHub offers dependency review only with GitHub Advanced Security ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
  - `Container image` where the `container_dockerfile` answer names one or more Dockerfiles: `.github/workflows/container-image.yml` builds each image for each platform, runs its own check and scans it with Grype, and its one `Container image` job fails when any image doesn't build or has a vulnerability of high severity or above that has a fix.
  - `Helm chart` where the `helm_chart` answer names a chart: `.github/workflows/helm-chart.yml` lints it and runs `helm install --dry-run=server` on a `kind` cluster.
  - `Code review pin` where the `code_review` answer is `true`: `.github/workflows/code-review-pin.yml` loads the NCode Review release the pull request pins ([ADR-0944](../template/docs/decisions/project-template/0944-a-pin-update-of-ncode-review-loads-the-release-before-it-merges.md)).
  - The check the `e2e_check` answer names, for an end-to-end suite: the template renders no job for it, so the project's own workflow runs the suite on `pull_request` and `merge_group` under that job name.
  - Each check the `required_checks` answer names, for the project's own workflows, once: the template renders no job for them either, so the project's workflows run them on `pull_request` and `merge_group` under those job names.
  - Without a `.copier-answers.yml` the gate can't tell which checks the repository needs, so the part is `not readable`. A file with neither `_src_path` nor `stack` needs only the checks it names, whatever else the ruleset requires, and the part is `missing` when it names none.
  - CodeQL counts through the code-scanning rule in a public repository and is `not required` in a private one, which runs no CodeQL ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
  - The script adds a required check only once its job is on the default branch, since a check that never reports blocks every merge: `-RequireChecks` overrides, and a `missing` line prints the command.
- It turns "Allow auto-merge" on only when the check exits 0, so nothing is missing or not readable.
  - Where it is already on, it stays on with a notice, since `code-review-auto-merge.yml` needs it under either value; the landing stage checks the gate itself.
  - Where `AGENTS.md` can't be read, it leaves the setting as it is and says so.
- A private repository on GitHub Free is `unenforceable`: GitHub refuses it the rulesets the gate needs, so a person merges its pull requests ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
  - Under either `merge` value the baseline prints `merge gate: unenforceable`, runs no check and writes nothing for auto-merge.
  - Under `merge: auto` it also prints a notice to set `merge: person`.
- `.github/workflows/merge-gate.yml` runs the same check with the workflow's token every week, after a change to the workflows, `AGENTS.md` or `.copier-answers.yml`, and by hand.
  - It keeps one open issue labeled `merge-gate` while a part is missing, and closes it once nothing is missing and every part it can't read is one the workflow's token never sees.
  - The workflow's token can't read the approver's secret, secret scanning's settings, "Allow auto-merge" or a ruleset's bypass list, so those parts show as `not readable` there, and the baseline checks them with an admin's token. Any other part it can't read, such as a ruleset or a file whose read failed, fails the run and leaves the issue as it is.
- The landing stage runs `.template/Test-MergeGate.ps1 -Landing -PullRequest <pr>`, which exits 1 for a missing part, an open `merge-gate` issue, a part it can't read, and a repository that doesn't say `merge: auto`.
  - Where the approver's secret can't be read, as from a Claude Code cloud session, it counts the approver as set up when its newest review approves the pull request's head ([ADR-0091](../template/docs/decisions/project-template/0091-the-landing-check-counts-the-approvers-approval-of-the-head-where-its-secret-cant-be-read.md)).
  - It also compares the pull request's `Release:` line with `version.json` at its head, and counts a line that names another version as a missing part ([ADR-0945](../template/docs/decisions/project-template/0945-the-landing-check-compares-a-pull-requests-release-line-with-its-heads-version.md)).
  - It counts as a missing part another open pull request into the default branch that names the same version and has auto-merge on or is in the merge queue ([ADR-0969](../template/docs/decisions/project-template/0969-the-landing-check-refuses-a-release-another-landing-pull-request-names.md)).
  - A line with a prerelease label such as `-alpha` counts as missing too, since `.template/Publish-Release.ps1` refuses it.
  - So does a line that starts with a version but isn't `major.minor.patch` alone, such as `1.2` or `1.2.3 (patch)`, since that script reads it as no line.

### Adopting `merge: auto`

Set up the gate before the switch, so the pull request that says `merge: auto` lands on a complete gate.

- `-Merge auto`, with `-Repo`, checks and sets up the gate as under `merge: auto`, whatever the default branch's `AGENTS.md` says: it adds the merge queue to "Protect main", runs the check, and turns "Allow auto-merge" on once every other part is present.
  - `-WhatIf` shows each part and what the run would add, so the gap shows before the switch lands.
- Run it until `-WhatIf` prints `merge gate: complete`, then merge the pull request that writes `- merge: auto` in the Landing section ([ADR-0064](../template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
  - That merge starts `merge-gate.yml`, which finds the gate complete and opens no `merge-gate` issue.
- Where the check finds every part present and a `merge-gate` issue is open, the run starts `merge-gate.yml` on the default branch, which closes it, and `-WhatIf` says it would.
  - A start GitHub refuses, or an issue list it can't read, is a notice with the `gh workflow run merge-gate.yml` command, and the run goes on.

## The Contribution Policy

Then the script applies the repository's contribution policy ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

- **Where it reads the policy:** the `contributions` answer in the default branch's `.copier-answers.yml`, read through the contents API.
  - For a repository without that file, such as one not made from the template, it reads the `contribution-policy` custom property, which an organization owner sets by hand.
- It mirrors an answer into the property where the property differs, so the organization's repository list shows and filters each repository's policy.
- **`maintainers`:** every run sets the interaction limit `collaborators_only` for six months, the longest GitHub allows, so each run renews it, and prints the new expiry.
  - The limit stops comments, issues, pull requests and reactions from anyone without write access.
  - It is the only control that also stops comments on existing issues.
- **`open` or `curated`:** the repository's own `collaborators_only` limit, such as one an earlier run set while the repository had no answer, blocks the issues and comments both welcome.
  - The run lifts it where it ends more than 31 days away ([ADR-0930](../template/docs/decisions/project-template/0930-the-baseline-turns-off-what-a-repositorys-own-files-contradict.md)).
  - A shorter one may be a maintainer's answer to a spam wave, so it stays, as one without an end in GitHub's answer does. The run, `-WhatIf` too, then prints a notice with the command that lifts it, `gh api -X DELETE repos/<owner>/<name>/interaction-limits`.
  - `tools/Get-AdoptionChecklist.ps1`'s row 2.1 is not done until it is lifted.
  - Any other limit, such as the organization's, is left as it is.
- **A repository without a policy:** it is closed, and enforced as `maintainers`, with the interaction limit and fork approval for every outside contributor.
  - It is one whose answers file has no `contributions` answer, or one the script doesn't know, and one with neither the file nor a property value the script knows, such as a repository a user owns.
  - Its property is left as it is so the organization's visibility gate still names it, and the line says why.
  - Only an answer of `open` opens a repository.
- **A policy it can't read:** an answers file the script can't read, or, without one, a property it can't read, leaves the policy unknown.
  - The property and limit are left as they are, the fork approval policy is ADR-0039's, and the line says why.
- **`-WhatIf`:** it reads the interaction limit.
  - It says already set where the limit is in place.
  - It says would set only where the answer shows none.
  - It says not available, with the reason, where it can't read it.
- A user's repository has no custom property, so its line says there is none to set.
- Each step is reported like a security setting, and a refused limit doesn't fail the run.
- **Who may create issues and pull requests:** the run sets both, and the limit on open pull requests, each read first ([ADR-0929](../template/docs/decisions/project-template/0929-the-baseline-sets-who-may-create-issues-and-pull-requests.md)).

  | Policy | Issue creation | Pull request creation | Open pull requests of a user without write access |
  |---|---|---|---|
  | `maintainers` | collaborators only | collaborators only | left as it is |
  | `curated` | everyone | collaborators only | left as it is |
  | `open` | everyone | everyone | two, drafts included |

  - A repository without a policy, enforced as `maintainers`, gets `maintainers`' settings, and one whose policy can't be read gets none, so "everyone" is set only where the answer or the property says so.
  - GitHub offers issue creation through GraphQL alone. It is not needed where the repository's issues are off.
  - A limit that is on, counts drafts and allows two or fewer is left as it is, so the run never raises a stricter one.
  - The run neither reads nor changes the list of users exempt from the limit, which is a maintainer's to fill.
  - `tools/Get-AdoptionChecklist.ps1`'s row 2.5 is done once each is set.

### Sign-Off in an Open Repository

An `open` repository asks each outside contributor to sign off their commits ([ADR-0053](../template/docs/decisions/project-template/0053-an-open-repository-asks-outside-contributors-to-sign-off-their-commits.md)), so the run does two things.

- It turns on "Require contributors to sign off on web-based commits".
- Once `.github/workflows/sign-off.yml` is on the default branch, it adds its `Check sign-off` job to the required checks of the "Protect main" ruleset, keeping the checks, the strict setting and the rules it has.
  - Until the workflow is there the check is left out, because a required check that never reports blocks every merge, and the line says so.
  - A repository protected by a ruleset of another name gets a line naming the job to add to it.
- A `curated` or `maintainers` repository gets neither, and so does one without a policy, which is enforced as `maintainers`.
- Each is reported like a security setting.

## Scorecard Alerts with One Writer

For a public repository with one writer, the run ends by running `tools/Dismiss-ScorecardAlerts.ps1` for it ([ADR-0927](../template/docs/decisions/project-template/0927-the-baseline-dismisses-the-scorecard-alerts-one-person-cannot-clear.md)).

- It names each alert it dismissed, or reads `already set` when there is none; `-WhatIf` names what it would dismiss.
- Alerts it can't read, or a dismissal GitHub refuses, are reported and don't fail the run.
- The script also runs alone, whatever the number of writers.
- One person can't bring Scorecard's Branch-Protection, CII-Best-Practices and Contributors checks to 10, so their code scanning alerts never close.
- `.\tools\Dismiss-ScorecardAlerts.ps1 -Repo <owner>/<name> -WhatIf` lists every open Scorecard alert and the ones it would dismiss as won't fix, with a standard comment.
  - For CII-Best-Practices and Contributors, the comment is the one [ADR-0035](../template/docs/decisions/project-template/0035-a-sole-maintainer-dismisses-the-scorecard-alerts-one-person-cannot-clear.md) gives.
  - For Branch-Protection, the comment cites [ADR-0034](../template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md) and [ADR-0036](../template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md), since the one ADR-0035 gives predates ADR-0036.
- Whatever the number of writers, it also dismisses each open Token-Permissions alert for a job-level write that [ADR-0020](../template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja)'s Token-Permissions row lists.
  - Its comment names the workflow and the permission and cites ADR-0020 and [ADR-0086](../template/docs/decisions/project-template/0086-a-token-permissions-alert-for-a-write-the-scorecard-record-lists-is-dismissed.md).
- It leaves every other alert open.
- Without `-WhatIf` it dismisses them.
- With two writers or more it dismisses none of the three checks' alerts.

## The pull_request_target Event Policy

From December 2, 2026, GitHub blocks workflows that start on `pull_request_target` in a public repository that has no Actions event policy allowing the event ([Default policy for `pull_request_target`](https://gh.io/securely-using-pull_request_target#default-policy-for-pull_request_target)).

- GitHub does not block them in a private or internal repository.
- Brownouts before then already block it.
- **The template's two workflows keep the event:**
  - `code-review.yml` runs from the default branch so a pull request can't change its own review, and its `code-review` environment, which Anthropic's federation rule trusts, accepts only default-branch runs.
  - `code-review-auto-merge.yml` needs `contents: write` and `pull-requests: write` on a Dependabot pull request, which `pull_request` doesn't grant.
  - Neither checks out or runs the pull request's code.
- **The policy it creates:** for a public repository that has either file on its default branch, the script creates the active policy "Allow pull_request_target for code review" for those two files alone.
  - It allows `pull_request_target` and `issue_comment`, the events the template's two files start on.
  - It also allows every other event either file's top-level `on:` key names, such as a `workflow_dispatch` a project adds to its `code-review.yml`.
  - An event rule allows only the events it lists, for the workflows it targets, so every other workflow keeps GitHub's default.
  - It reads `on:` as one event, a list in brackets, the keys or items indented below it, or `- ` items at its own indent.
  - A mapping in braces adds no event.
- **Left alone:** a repository that isn't public or has neither file.
  - So is an active policy that already allows each of those events for its files.
  - That policy is the repository's or, when the account running it may read them, its organization's.
- **Updated in place:** a policy of that name that isn't active, doesn't allow an event the files start on or doesn't cover both files.
  - The script sends the whole policy again, keeping any other event it allows, and says what was wrong, also when the update is refused.
  - So a project that adds a trigger to its `code-review.yml` reruns the script.
- When the organization's policies can't be read for a reason other than HTTP 403 or 404, the policy's line says so.
  - An account that may not read them, or a user's repository, gets HTTP 403 or 404.
- Outcomes are reported like a security setting's and a refusal doesn't fail the run.
- GitHub stores the repository policy as the script sends it, on every plan, GitHub Free included.
  - Read back with `gh api repos/<owner>/<name>/actions/policies/<id>`, it is active.
  - It names the two workflow files under `conditions.workflow_path`.
  - It has one `restrict_action_events` rule allowing `pull_request_target` and `issue_comment`.

## Organization Policy

An organization owner can instead run it once with `-OrganizationPolicy`, which creates the same policy for the organization, on every repository, and touches no repository.

- It needs GitHub Team or above, since GitHub offers organization event policies only on those plans, and the `admin:org` scope.
- On another plan, such as GitHub Free, where GitHub answers `Upgrade to GitHub Team to enable this feature.`, it says so and to run the script for each repository instead, with `-Repo <owner>/<name>`, or with `-All` once its `-WhatIf` looks right.
  - A repository's own policy works on every plan.
- It updates one of that name in place, keeping the other events it allows, when it isn't active, misses one of those events or doesn't cover both files on every repository.
- It leaves alone one that does, or an active one that already allows `pull_request_target` and `issue_comment` for both files on every repository.
- `-WhatIf` prints the body.
- It exits 1 when it can't read the policies or is refused, or when the organization's workflow token setting or fork pull request approval policy fails.
- A later repository run finds it, when its account may read the organization's policies, and adds none.
- It also creates the organization's `contribution-policy` custom property, a single select of `open`, `curated` and `maintainers`, or rewrites one whose type or values differ, and exits 1 when it can't read or write it.
- It then reads the organization's code security configurations and names each that enables CodeQL's default setup without allowing advanced setup.
  - Such a configuration refuses the turn-off of default setup that `.github/workflows/codeql.yml` needs ([ADR-0044](../template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
  - The report changes nothing and never fails the run.
  - With `-AllowAdvancedSetup` as well, the run sets each of them that the organization owns to allow advanced setup, and changes nothing else in it ([ADR-0931](../template/docs/decisions/project-template/0931-an-owner-has-the-baseline-allow-advanced-setup-with-a-switch.md)).
    - It reads the configuration again, and fails, naming the field, where its default setup or its enforcement changed.
    - A configuration of GitHub's own or of an enterprise is named and left alone.
    - A refused read or write then exits 1, and HTTP 409, while GitHub is at other configuration work, says to try again later. `-WhatIf` says `would set`.
    - It needs an administrator or security manager of the organization, with the `write:org` scope, which `admin:org` includes.

```powershell
gh auth refresh -h github.com -s admin:org
.\tools\Set-RepositoryBaseline.ps1 -OrganizationPolicy -Owner NCodeGroup -WhatIf   # prints the policy it would post
.\tools\Set-RepositoryBaseline.ps1 -OrganizationPolicy -Owner NCodeGroup
.\tools\Set-RepositoryBaseline.ps1 -OrganizationPolicy -AllowAdvancedSetup -Owner NCodeGroup   # also changes the configurations
```

### Organization Hardening

Last, the script reports the organization's hardening, as [ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md) decides, each control as `on`, `off` or `not readable` with the reason, changing none and never failing the run.

- Two-factor authentication required.
- Members' base permission `read` or `none`.
- Only owners creating public repositories, changing visibility, deleting or transferring repositories and inviting outside collaborators, which are fields of `orgs/<org>` that GitHub shows to an owner only.
- Owner approval of GitHub App and OAuth app installs, which no REST API reads, so the line names where an owner checks it.
- The installed GitHub Apps and the outside collaborators, listed for a quarterly review.
- Actions limited to GitHub-owned, verified or listed actions, and actions pinned to a full-length commit SHA required.
- The visibility gate: each public repository, archived ones and forks aside, without a `contribution-policy` custom property value, a `SECURITY.md` (its own, or the organization's in its `.github` repository) or the baseline's pull request rule on its default branch.
- The organization's blocked users, with how an owner blocks an account.

It reads each list page by page, 100 at a time, to its end, and reports an answer of the wrong shape as not readable, never as an empty list.
