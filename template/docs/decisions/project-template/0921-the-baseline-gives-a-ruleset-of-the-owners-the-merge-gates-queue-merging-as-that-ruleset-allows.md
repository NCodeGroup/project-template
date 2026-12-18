# 0921. The baseline gives a ruleset of the owner's the merge gate's queue, merging as that ruleset allows

- **Status:** Accepted
- **Date:** 2026-12-18
- **Amends:** 0031, 0904

## Context

`tools/Set-RepositoryBaseline.ps1` builds and keeps its own "Protect main" ruleset. Where a ruleset of another name, a
ruleset of the owner's, already protects the default branch, the script keeps it: it writes nothing in it but
conversation resolution ([ADR-0031](0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md)
decision 4), and for its merge queue it printed notices
([ADR-0904](0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md)
decision 1).

NCodeGroup/identity's `main` and NCodeGroup/identity-platform's `default-branch` are such rulesets. Both squash-merge
through a merge queue that tests each pull request on the merged result, and both still required an up-to-date branch.
GitHub then reported every open pull request behind after each merge and kept it out of the queue until someone pressed
**Update branch**, which cost a CI run and, with approval of the last push required, a new approval. The notice named
the fix, but the fix stayed a step a person took in each repository's settings, though the rulesets API writes every
one of these settings.

The queue ADR-0904 gives "Protect main" merges with a merge commit, as that ruleset allows. Both rulesets above allow
no merge commit: their projects squash-merge, with linear history required and merge commits off in the repository's
settings, so a queue that merged with a merge commit there would merge nothing.

## Decision

1. **A ruleset of the owner's on the default branch gets the queue and the up-to-date requirement "Protect main"
   gets.** The baseline decides both as ADR-0904 decisions 2, 3 and 5 do for its own ruleset: it adds a merge queue
   that merges one pull request at a time once every required check runs on `merge_group` and, outside
   `merge: auto`, the repository's `.template/Test-MergeGate.ps1` counts the queue; it sets a queue it finds to merge
   one pull request at a time; and it turns the up-to-date requirement off beside a queue that gate counts and on where
   there is none. It sends only the ruleset's rules with those parameters changed, as it does for conversation
   resolution, and `-WhatIf` shows each change.
2. **The queue merges as the ruleset lets a pull request merge:** with a merge commit where the ruleset's pull request
   rule allows one or names no merge method, as "Protect main" does, else by squashing, else by rebasing. A queue that
   merges another way is set to that method. ADR-0904 decision 1's merge method `MERGE` holds where a merge commit is
   allowed.
3. **Everything else in a ruleset of the owner's keeps its shape.** Its approvals, required checks, merge methods and
   other rules stay as its owner set them, and the notices ADR-0031 and ADR-0034 give for its approvals stay. This
   amends ADR-0031 decision 4, whose ruleset of the owner's now gets this queue too, and decision 6, whose rule that the
   script never loosens a ruleset of the owner's leaves out the up-to-date requirement beside a queue the gate counts,
   since the queue's run on the merged result gives the guarantee that requirement exists for.

## Options considered

- Print a notice, as ADR-0904 decision 1 did. Rejected: the rulesets API writes every one of these settings, and a
  notice leaves a manual step that two repositories hadn't taken.
- Rename such a ruleset "Protect main", so the baseline owns it. Rejected: a rewrite of "Protect main" builds its rules
  afresh and would drop what the owner chose, such as linear history and squash merges.
- A queue that merges with a merge commit everywhere. Rejected: in a ruleset that allows no merge commit, it would merge
  nothing.

## Consequences

- A repository protected by a ruleset of the owner's takes no manual step for its merge queue or its up-to-date
  requirement: a run of the baseline sets both, and its merge gate stays complete.
- A ruleset of the owner's that squash-merges keeps squashing through its queue, and the run prints no notice about it.
- The approval notices for a ruleset of the owner's, under ADR-0031 and ADR-0034, are still steps a person takes.
