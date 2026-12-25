# command-scorecard.mjs

> Part of the [Project Template README](../README.md).

[ADR-0902](../template/docs/decisions/project-template/0902-the-shipped-commands-improve-through-measured-changes-to-their-text.md) has a change to a shipped command name its evidence: an eval, or a scorecard signal that moves in the template versions that ship it.

`tools/command-scorecard.mjs` is that scorecard: it counts what the commands' runs leave on GitHub, by command and by template version, across the repositories you name.

## Run It

The script runs on Node.js with no packages and `gh` signed in as you, so it reads only what you can read and stores no credential.

- Run `node tools/command-scorecard.mjs --repo NCodeGroup/project-template --repo NCodeGroup/<name>`, one `--repo` per repository to read.
- `--days <n>` sets the period, 90 days by default and at most 365.
- `--feedback-repo <owner/name>` names where `feedback` issues are filed, `NCodeGroup/project-template` by default.
- `--out <file>` also writes the Markdown it prints to that file.
- Nothing runs it on a schedule; run it by hand whenever you want fresh figures.

## Where the Figures Go

Every repository's figures go to the private planning repository.

- Run it with `--out` pointing into your clone of the planning repository, then commit and push the file there.
- Commit its output to a public repository only when every `--repo` is public, as [ADR-0057](../template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)'s filing rules say.
- A figure a plan names as evidence in a public pull request comes from public repositories alone.

## What It Counts

A plan pull request is a merged pull request from the repository's own branch, by one of its own people, whose description closes an issue that holds a `Plan snapshot.` comment, or an `Autopilot: Plan snapshot.` comment, which a run whose every comment starts with `Autopilot:` posts.

- **Template version:** `_commit` in `.copier-answers.yml` at the merge commit, up to its first dash; in a repository without that file, or whose file has no `_commit`, such as the template's own, the newest release published before the merge.
- **`plan-issue`, re-planned steps:** the steps on the description's `Re-planned steps:` line, which `/ship-plan` writes, and each `Re-plan step <N>` commit in the pull request, each step once.
- **`review-plan-diff`, review findings:** NCode Review's findings on the pull request, its marked review comments and its summary findings, which the review before it didn't catch.
- **`address-feedback`, rounds:** the `/review` requests that end each round of `/address-feedback`.
- **Stops:** `Autopilot: this needs a decision from the maintainer:` and `Autopilot: left for you` count for `address-feedback`, `Autopilot: notice:` for `run-feedback`, and a `run-epic` result that says `stopped`, on the closed issue, for `run-epic`.
- **Feedback issues:** each `feedback` issue filed in the period, for the command its title names and the first version its body gives.
- **Escalations:** a step's `[?]` escalation is no signal of its own. It is a mark in the plan's local `PLAN.md` and leaves nothing on GitHub, so it counts only through the re-plan that answers it, as one of `plan-issue`'s re-planned steps; an escalation no re-plan answers is not counted.
- **Commands that ran:** the script reads no count of each command's runs. It infers which commands ran from the signals: the `Plan snapshot.` or `Autopilot: Plan snapshot.` comment marks the planning run behind each plan pull request, each signal counts against the command it names, and each figure is divided by the plan pull requests merged at its version, not by the runs of its command.

## What It Prints

The script prints Markdown in three parts.

- **By command and template version:** each command's signal at each version, with the plan pull requests merged there, the count, the count per plan pull request and its change from the nearest lower version that has one.
- **Plan pull requests:** each one with its version and counts, to check against a hand count.
- **Stops:** each stop with its pull request, version, command and reason.

## Limits

The script is read-only and stops when a read fails.

- It keeps only what the project's own people wrote: your login, or an owner, member or collaborator; NCode Review's findings are the one bot text it counts.
- It only reads, through `gh api`.
- A read that fails stops it with exit code 1, naming the read, before it prints or writes any figure: a failed read is never counted as zero.
- It reads every page of each list but the pull requests, which it reads by last update, newest first, and stops at the first page that reaches back before the period.
