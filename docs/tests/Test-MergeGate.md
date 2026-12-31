# `tests/Test-MergeGate.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-MergeGate.ps1`: `.template/Test-MergeGate.ps1`, on a stand-in for `gh` that serves one repository's settings, files, rulesets and issues
  - It names each part of the gate that is missing, not readable or not required, and prints the summary and exits with the code for it
  - It handles `merge: person`, an invalid value and an unenforceable gate
  - It counts a merge queue that merges one pull request at a time as the up-to-date requirement, and not one that merges groups (ADR-0904)
  - In a repository not made from the template, whose `.copier-answers.yml` has neither `_src_path` nor `stack`, it needs only the checks that file names, LF or CRLF, whatever else the ruleset requires, and a file that names none makes the `required checks` part missing (ADR-0932)
  - A check that file names is missing where the ruleset requires it from another app or from any app
  - A file with only one of the two keeps the jobs the template renders
  - It reports the `required checks` part not readable, with the line that says why, for a repository without `.copier-answers.yml`
  - It requires `Markdown checks` and `Dependency review` everywhere, and `Container image`, `Helm chart`, `Code review pin`, the `e2e_check` check and each check the `required_checks` answer names, once, where the answers name them, and the same checks from a CRLF answers file as from an LF one
  - A missing required check's detail names the baseline script that requires it, and says to rename a job CI runs under another name and to require the new name before merging the rename
  - It reads a comma written twice in the `required_checks` answer as a comma in a check's name and requires that check whole, and reads an answer Copier folds onto an indented second line whole
  - `Get-RequiredContexts` is the same text in `Test-MergeGate.ps1` and `Set-RepositoryBaseline.ps1`
  - The patterns that read a `Release:` line, with a prerelease label and without, are the same in `Test-MergeGate.ps1` and `Publish-Release.ps1`
  - Under `release: none`, answers that name a Dockerfile make it warn that no release publishes the images and name `- release: tag+release`, with the exit code unchanged; answers that name a Helm chart make it warn the same for the charts and name `publish-chart.yml`; answers it can't read make it warn that it can't say; under `release: tag+release` it warns nothing
  - `-Landing` refuses every missing part, an open `merge-gate` issue and anything it can't read
  - `-Landing -PullRequest` refuses a pull request whose description's `Release:` line names another version than `version.json` holds at its head or carries a prerelease label, or whose description or `version.json` it can't read, and needs no such line under `release: none`, in a description without one or at a head without `version.json` (ADR-0945)
  - It also refuses a `Release:` line that starts with a version but isn't `major.minor.patch` alone, such as `1.2`, `v2` or `1.2.3 (patch)`, and takes a line of prose as no line; such a line, and one with a prerelease label, is refused at a head without `version.json` too
  - It refuses the version another landing pull request names, one into the default branch with auto-merge on or in the merge queue, whether or not the head has a `version.json`, and is not readable when the list can't be read, is no list or isn't JSON, or when that pull request's events can't be read (ADR-0969)
  - It reads a list whose end is missing, of the rulesets, the open merge-gate issues, the open pull requests or a pull request's reviews, as no JSON, never as a whole list
  - A pull request whose answer names no 40-digit head commit, or a `version.json` read answered 404 for another reason than `Not Found`, is not readable
  - `-KeepIssue` opens, updates and closes the issue, and leaves it as it is, exiting 1, when a part its token should read can't be read
  - `-Merge auto` checks the gate as `merge: auto` without reading `AGENTS.md`, and is refused with `-Landing` or `-KeepIssue` or any other value
  - **For:** Always
