# `tests/Test-GitHooks.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-GitHooks.ps1`: the `.githooks/pre-push` hook and the scripts that set it up and report on it
  - `.githooks/pre-push` refuses a push to `main` only while the Landing section says `protect: hook`, and lets a branch and a tag through
  - `Update-Project.ps1` and `Adopt-Project.ps1`:
    - enable `.githooks` only in a clone without hooks of its own, where a `.sample` hook doesn't count
    - print nothing when `core.hooksPath` already names a `.githooks` folder that holds `pre-push`, and, when it names one that doesn't exist, relative or absolute, or holds no `pre-push`, print that Git runs no `pre-push` hook from it, with the command that fixes it
    - print the command to run for another hooks path
    - print how to run both for other hooks in `.git/hooks` and nothing for pre-commit's hooks
    - under `protect: hook`, print the pre-push wrapper to add (or the call to add to a clone's own pre-push hook) until something runs it
  - Under `protect: hook`, the wrapper as `pre-push.legacy` refuses a push to `main` under pre-commit
  - `Get-PlanState.ps1`'s `protected` line is:
    - `hook` under `protect: hook` with `core.hooksPath` on `.githooks` or the wrapper in `pre-push` or `pre-push.legacy`
    - not `hook` with only pre-commit's pre-push hook, with `core.hooksPath` on a `.githooks` folder that doesn't exist or holds no `pre-push`, or under `protect: none`
  - `Update-Project.ps1`'s note on the removed Commit attribution check names the required check and any file that still calls `.githooks/commit-msg`
  - **For:** Always
