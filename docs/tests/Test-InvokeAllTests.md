# `tests/Test-InvokeAllTests.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-InvokeAllTests.ps1`: `tests/Invoke-AllTests.ps1`
  - It runs only the `Test-*.ps1` scripts in a folder and then each `-SetupOnly` line of the `.github/workflows/test-template.yml` in its parent folder, in the workflow's order, each with a `-Work` folder of its own and a log
  - It skips a line without `-SetupOnly` and counts a failed setup as failed
  - It prints `PASS` or `FAIL` per suite with a failed suite's `FAIL` lines
  - It logs each suite's output
  - It counts a suite that throws as failed
  - It passes `-SkipDotnetBuild` only to suites that take it
  - With `-Name`, it runs only the suites it names, given as a list or as one comma-joined argument, as `pwsh -File` passes `a,b`, and no fixture setup, and stops with exit code 1 on a name no suite has
  - It points the suites' Copier cache at the run's own folder
  - It exits 1 when a suite fails or none is found
  - It prints the run's wall-clock time as `Time: <m:ss>` and ends with `All tests: PASSED` or `All tests: FAILED (<n>)`
  - It runs two suites at once and prints their results in name order, not the order they finish, and one at a time with `-Serial` or `-ThrottleLimit 1`
  - Two runs at once without `-Work` log to folders of their own, deleted when the run passes or finds no suites and kept when one fails
  - `tests/Remove-TestWork.ps1` deletes a folder or says it couldn't
  - `tests/Remove-OldTestWork.ps1` deletes a default work folder older than a day whose process has ended, leaves a new one, one whose process runs and any other name, and warns of one it can't delete, naming it; `tests/Invoke-Unsigned.ps1` and `tests/Invoke-AllTests.ps1` call it
  - Every suite with `-Work` keeps a folder of its own on a failure, or on an error, when it prints its path, and deletes it on a pass
  - Every suite that builds a template snapshot keeps Copier's mirrors in its work folder, not the user's cache
  - Every script that commits or tags in a fixture runs through `tests/Invoke-Unsigned.ps1`, which turns signing off for it under a config that signs, passes its parameters and exit code on, leaves the session's Git config as it was, also after an error, and warns, naming the file, when it can't delete its own
  - `tests/Measure-Suites.ps1` prints a suite's median time over `-Repeat` runs and fails the run for a suite that fails, is missing or is slower than `-MaxSeconds`, passing `-SkipDotnetBuild` to a suite that takes it
  - `tests/Measure-SuiteParts.ps1` runs the parts of a suite at once, as CI's jobs do, prints each part's time and its `PASS` lines, and fails a part that fails or is slower than `-MaxSeconds`, and a total other than `-ExpectedPass`
  - `tests/node/ci-timing.mjs` times the jobs of a CI run, read from `gh api repos/<owner>/<repo>/actions/runs/<id>/jobs?per_page=100`: its wall time, runner seconds, setup, longest jobs and longest queue, which `--max-wall` and `--max-job` hold to a limit, and `node --test tests/node/ci-timing.test.mjs` runs its cases
  - **For:** Always
