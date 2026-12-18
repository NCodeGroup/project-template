# `tests/Test-DefaultBranchCheck.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-DefaultBranchCheck.ps1`: `node --test tests/node/check-default-branch.test.mjs` passes, whose cases run `template/.template/check-default-branch.mjs` with stand-ins for `git` and `gh`:
  - A commit whose runs all passed, with `success`, `skipped` or `neutral`, prints `state=runs` and `commit=<id>` and exits 0
  - Each failed conclusion, `failure`, `timed_out`, `startup_failure`, `cancelled` and `action_required`, prints a `failed=` line with the run's URL, path and attempt and `state=stopped`, and exits 21
  - A Dependabot update job is left out of every list, and a failed one is named once on a `dependabot=` line, also when two pages list it
  - A run of each event Stop the Line leaves out gets no line and is no run that counts
  - A failed run is superseded only by a run of the same path with a higher `run_number` that completed with `success`
  - A run that hasn't completed prints a `running=` line with its status and `state=waits`, and exits 20
  - With no run that counts, the commit waits until two hours after its committer date, checked a minute either side
  - It reads a second page when the first holds 100 runs, and no page after one that holds fewer
  - It reads the lines `git` prints with CRLF line endings
  - A failed `git fetch`, a failed or unexpected read of the default branch, its newest commit, its committer date or a page of runs, and a `gh` that can't start each answer nothing: `state=stopped`, an `error=` line that names the call, and none of that call's lines
  - A failed call that prints nothing on standard error, or only blank lines, names its exit code on its `error=` line, `exited <code>`
  - A call to `git` or `gh` that runs past its timeout, two minutes unless the caller gives a shorter one, is stopped and fails with an error that names the call and says it timed out
  - Given a commit of 40 hexadecimal digits, in either case, it checks that commit; any other argument exits 2 with the usage and no `state=` line
  - A field that holds a tab, a carriage return or a line feed, or starts with `"`, is written as a JSON string, and each key's lines are sorted by their first field
  - **For:** Always
