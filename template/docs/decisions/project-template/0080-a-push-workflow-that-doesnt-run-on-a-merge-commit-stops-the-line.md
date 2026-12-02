# 0080. A push workflow that doesn't run on a merge commit stops the line

- **Status:** Accepted
- **Date:** 2026-12-02
- **Amends:** 0067

## Context

[ADR-0067](0067-a-failed-run-on-a-merge-commit-stops-the-line.md) stops the line while an Actions run on the default
branch's newest commit has failed. A run that never starts can't fail. On 2026-12-02, the merges of
[#730](https://github.com/NCodeGroup/project-template/pull/730) and
[#735](https://github.com/NCodeGroup/project-template/pull/735) into this repository's `main` started neither
`test-template.yml`, which runs on every push to `main`, nor `release.yml`, which runs on a push that changes
`CHANGELOG.md`, so nothing tested those merge commits, and nothing tagged or published v0.161.1 and v0.161.2 until a
person did ([#737](https://github.com/NCodeGroup/project-template/issues/737)). Their run lists weren't empty: CodeQL's
default setup analyzed each commit, and GitHub lists each `issue_comment` run of `code-review.yml` on the default
branch's head, so both commits read as green. The cause was GitHub's [incident with Webhooks and
Actions](https://www.githubstatus.com/incidents/121bhnw0ptrb) that day: from 16:26 UTC, workflow runs were delayed or
failed to start, and GitHub reported that push events it didn't process during the incident can't be replayed. #730
merged at 16:06 UTC, at the incident's start, and #735 at 18:35 UTC, inside it. Both merged through auto-merge
([ADR-0065](0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)), but auto-merge isn't the
cause: [#736](https://github.com/NCodeGroup/project-template/pull/736), merged through auto-merge at 19:33 UTC, after
GitHub reported that Actions had recovered, started `release.yml`, and
[#729](https://github.com/NCodeGroup/project-template/pull/729), merged by hand at 14:35 UTC, before the incident,
started every push workflow. GitHub can drop or delay those events again.

## Decision

1. A workflow watches a commit on the default branch when its file is in `.github/workflows/` at that commit, GitHub
   lists the workflow as active, and its `push` trigger takes the commit: a push to the default branch passes its branch
   filters, and a file the commit changes against its first parent passes its path filters. A workflow without a `paths`
   or `paths-ignore` filter watches every commit pushed to the default branch.
2. Each workflow that watches a commit has a run on it, whatever the run's event, such as a `workflow_dispatch` run a
   person started on the commit. Until it has one, the commit's runs haven't completed. Two hours after the commit
   reached the default branch, a watching workflow without a run is missing, and the branch is broken, as ADR-0067
   decision 1 says of a failed run, so an agent lands nothing more there and recommends no merge, as its decision 2
   says. A missing run never counts as passed.
3. A missing run is no fault of the merge, so no agent reverts the merge for it, and no agent starts the missing
   workflow itself: a `workflow_dispatch` run starts on the branch's newest commit, which can be a later one, and a
   release workflow started there tags that commit. The notice ADR-0067 decision 5 gives names each missing workflow,
   and a person starts a run of it on the commit or lands a later commit, either of which lets the line run again.
4. A commit no workflow watches, such as one whose changes every path filter skips, and on which no run has started two
   hours after it reached the default branch, counts as passed: it can't fail a run.
