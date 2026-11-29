# outside-contributions.mjs

> Part of the [Project Template README](../README.md).

A repository whose `contributions` answer is `open` ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)) takes pull requests from outside contributors.

Outside contributors are authors whose association is not owner, member or collaborator and who aren't bots ([ADR-0053](../template/docs/decisions/project-template/0053-an-open-repository-asks-outside-contributors-to-sign-off-their-commits.md)).

`tools/outside-contributions.mjs` shows whether that is working, so a maintainer can go back to `curated` or `maintainers` when it isn't.

## Run It

The script runs on Node.js with no packages and `gh` signed in.

- Run `node tools/outside-contributions.mjs --owner NCodeGroup` for the organization.
- Or run `--repo NCodeGroup/<name>` once for each repository.

## What It Reads

The script reads the organization's public repositories, archived ones and forks aside, and each one's policy.

- **Policy:** the `contributions` answer in its `.copier-answers.yml`, or, without one, its `contribution-policy` custom property.
- **Other repositories:** any repository that is not `open` gets one line naming its policy, or why it has none.

## What It Reports

For each `open` repository it reports these figures, over the last 90 days or `--days <n>`.

- **Pull requests:** the pull requests outside contributors opened, and how many were merged, closed without merging or are still open.
- **First response:** the median time to a maintainer's first comment or review, and how many have none yet.
- **Repeat authors:** the authors with two or more of them merged.
- **Good first issues:** the open `good first issue`s with the oldest one's age.

## Limits

The script is read-only and reports what it can't read.

- It reads every page of each list but the pull requests.
- It reads the pull requests newest first, and stops reading at the first page that reaches back before the period.
- It reports what it can't read as not readable with the reason.
- It changes nothing, because moving a repository to another policy stays the maintainer's decision.
