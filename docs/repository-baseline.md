# Set-RepositoryBaseline.ps1

> Part of the [Project Template README](../README.md). [docs/adopt.md](adopt.md#2-protect-the-default-branch-and-tags) says when to run the baseline and how to check it; this page is the reference.

A repository on GitHub should take changes only through pull requests, whatever its CI is.

## Run It

```powershell
.\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -WhatIf     # shows what it would do, and each setting's state
.\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -RequireChecks 'build-and-test'
.\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -RequireChecks auto -WhatIf   # lists the checks it would require
.\tools\Set-RepositoryBaseline.ps1 -All -Owner NCodeGroup
```

## The Default Branch Ruleset

`tools/Set-RepositoryBaseline.ps1` gives a repository a "Protect main" ruleset on its default branch, the same shape as this repository's.

- No deletion.
- No force push.
- A pull request is required, with every conversation resolved, so a finding from the review bot, CodeQL or a person blocks the merge until it is resolved.
- Merge-commit or rebase merges only, never squash, so each commit of a plan stays on the branch, as a project's ADR-0013 records.
  - A project that squash-merges, such as through a merge queue, supersedes that one record.
- Where CodeQL's default setup is configured and analyzes at least one language, a code-scanning rule that blocks a pull request whose CodeQL results add an alert at warning level or above or a security alert of any severity.
- No bypass.
- The ruleset also dismisses stale approvals on a push.
  - An earlier run's "Protect main" ruleset gets this on the next run, like conversation resolution.
  - A ruleset of the owner's keeps its shape.

It also turns on delete-branch-on-merge.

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
  - A ruleset of the owner's that requires an approval keeps its shape.
  - With one writer, the run prints a notice with the command that requires no approval and no approval of the last push in it.
  - It prints the same notice when GitHub refuses the change to "Protect main".
- **A collaborators list it can't read:** the run names it, and the ruleset then gets no approval it doesn't have and keeps those it has.
- **Approval of the last push without an approval:** it never requires this, because GitHub then waits for an approval from someone other than the pusher and never lets an author approve their own pull request, so every merge stays blocked where one maintainer authors every pull request.
- **Approval of the last push left on with no approval required:** an older run or a hand-made ruleset of the name "Protect main" can have it on with no approval required.
  - The script turns it off, and the run says so, also with `-WhatIf` ([ADR-0031](../template/docs/decisions/project-template/0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md.jinja)).
  - A ruleset that requires approvals keeps it.
- **A ruleset of the owner's with it on and no approval:** the script prints the `gh api` command that turns it off.
- **"Protect main" where GitHub refuses the change:** the script prints the `gh api` command that turns it off.
- **`-All -WhatIf`:** it lists these rulesets.

### Required Checks

- `-RequireChecks` adds the CI jobs a pull request must pass as required status checks.
- It requires them on a branch that is up to date with the default branch.

### CodeQL and Code Scanning

- Where it reads CodeQL's default setup as configured with a language to analyze, it switches the setup to the extended query suite.
  - It does this before it writes the ruleset, so a refused switch changes nothing and the next run retries it.
- GitHub can report a default setup as configured with no language, `"state":"configured","languages":[]`, such as when an organization's enforced security configuration turned default setup on before any CodeQL setup ran: CodeQL then runs on no pull request, and the rule blocks every one with every check green.
  - The script counts such a setup as not configured.
  - It leaves the rule out, says why, and switches no suite, since the switch sends `query_suite` alone and sets up no language.
  - A later run with `-RequireChecks` adds the rule once the repository's settings give CodeQL a language ([ADR-0030](../template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md)).
- A workflow on the default branch that runs CodeQL on `pull_request` counts as CodeQL's setup instead, such as the `.github/workflows/codeql.yml` every GitHub project gets.
  - It does so because CodeQL's default setup analyzes no pull request from a fork, so the rule could never be met for one, and GitHub refuses the workflow's results while the default setup is on.
  - A ruleset the script creates or rewrites then gets the code-scanning rule whatever the default setup says, with no suite switch.
  - The script turns the default setup off before it writes the ruleset, so a refusal fails the repository and changes nothing.
  - A run that leaves the ruleset alone reports the change as set, already set, would set or not available, with the languages the default setup analyzed, and goes on.
  - An organization's security configuration that enforces default setup refuses the change: an owner sets its code scanning to "Enabled with advanced setup allowed" ([ADR-0044](../template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- A "Protect main" ruleset that already has a code-scanning rule, such as one an older version of the script made, keeps that rule and its alert thresholds.
  - The script never switches that repository's suite, since the extended suite can raise new alerts the rule would then block merges on.
  - It reads the default setup and, when it runs another suite, prints a notice with the `gh api` command that switches it by hand.
  - Where the setup is configured but analyzes no language and the rule requires CodeQL, it warns instead that every pull request stays blocked.
  - The warning names the fix: set up CodeQL's languages in the repository's settings (Settings > Advanced Security > CodeQL analysis), or remove the rule, which the script never does.
  - It prints the notice or the warning also for a "Protect main" that sits beside a ruleset of the owner's.

### A Ruleset Already in Place

- A default-branch ruleset that already requires pull requests, its own or one someone else shaped, keeps its shape.
- The script turns on its conversation resolution where it is off, changing nothing else in it.
  - It does this so every repository blocks a merge until each discussion is resolved, as a project's ADR-0014 records.
