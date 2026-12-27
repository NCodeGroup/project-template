# `tests/Test-BreakGlassRevert.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-BreakGlassRevert.ps1`: `node --test tests/node/break-glass-revert.test.mjs` passes, whose cases build small Git repositories and run `tools/break-glass-revert.mjs` on their reverts with a stand-in for `gh`:
  - It merges a pull request whose every commit is the exact revert of a commit on the default branch, a merge commit included, and refuses one that holds another commit, a merge, a revert that changes anything else or one of a commit the branch lacks
  - It adds the bypass before the merge and takes it off after, also when the merge or the bypass's own write fails, tries that three times, reads the ruleset back, and exits 3 naming `--restore` when the bypass is still on or the rules changed
  - A write that throws while the bypass comes off skips neither the next ruleset nor the record, and an issue GitHub made counts as recorded when its answer can't be read
  - A command that hangs past its time limit, can't run or is killed counts as a failed call, and a Git read that fails is refused as a failed read: only exit 1 of `git merge-base` says that a commit isn't on the branch
  - It refuses, before any write, a pull request that is closed, a draft, from a fork, into another branch or in conflict, a required check that hasn't passed on the head, a branch that requires none, an account that isn't an admin and a ruleset with a bypass already
  - It counts a check run on the second page and a commit status, and takes the newest run of a check
  - `--dry-run` and an answer that isn't the pull request's name change nothing, `--restore` takes off only the bypass the script adds, and a wrong argument exits 2 before any call
  - It files an issue with the reason, without a type where GitHub refuses the type, and prints it when it can't be filed
  - It refuses a session without a terminal, and takes a terminal where a variable of Claude Code, Copilot CLI, VS Code's agent or a workflow is set for no person's
  - **For:** Always
