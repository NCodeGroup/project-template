# `tests/Test-MergeHotspots.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-MergeHotspots.ps1`: `node --test tests/node/find-merge-hotspots.test.mjs` passes, whose cases build small Git repositories with merges and run `template/.template/find-merge-hotspots.mjs` on them:
  - It counts the merges into the default branch that changed each file, and the merges of the default branch into a branch that conflicted in it, the files with conflicts first
  - It names a file once for each merge, however many conflict markers it holds
  - It prints its table for the last `--merges` merges and exits 0, reading the branch checked out where the clone has no `origin/HEAD`, and exits 2 for an argument it doesn't take
  - It exits 1 with `git`'s error and no table where `git` fails to read `origin/HEAD` for another reason than its absence, such as outside a repository
  - It reads the branch `--branch` names rather than the one checked out, and exits 2 for `--branch` without a value
  - It exits 1 with the message that it needs Git 2.36 or later, and no table, where a stand-in `git` answers as Git 2.35
  - **For:** Always
