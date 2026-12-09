# `tests/Test-MergeHotspots.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-MergeHotspots.ps1`: `node --test tests/node/find-merge-hotspots.test.mjs` passes, whose cases build small Git repositories with merges and run `template/.template/find-merge-hotspots.mjs` on them:
  - It counts the merges into the default branch that changed each file, and the merges of the default branch into a branch that conflicted in it, the files with conflicts first
  - It names a file once for each merge, however many conflict markers it holds
  - It prints its table for the last `--merges` merges and exits 0, exits 2 for an argument it doesn't take, and exits 1 with `git`'s error and no table where `git` fails
  - **For:** Always
