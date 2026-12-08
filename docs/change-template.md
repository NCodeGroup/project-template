# How to Change the Template

> Part of the [Project Template README](../README.md).

Changing the template takes four steps: edit the files, regenerate the workflow files, run the tests, and record and land the change.

## 1. Edit the Template

Edit the base files under `template/`.

- `*.jinja` files are rendered with the answers; every other file is copied as is.
- Keep every file and folder name plain: a name never holds a Jinja tag.
- To give a file only to some projects, list its path in an `_exclude` entry of `copier.yml`, under the condition on which a project doesn't get it.
  - Use a condition such as `{% if stack is defined and stack != 'dotnet' %}` for the .NET layer.
  - One entry can list several paths, one per line.
  - Test every answer the condition reads with `is defined`, as those entries do.
    - `copier update` applies the new version's `_exclude` to its render of the project's old version too, whose answers can lack it.
    - A file excluded there is left in the project, not deleted, so a later version that narrows a file's condition leaves the file in the projects that already have it.
- Every path must check out on Windows, Linux and macOS alike, with no setting such as `core.longpaths`, because Copier checks out the whole template repository.
  - `tests/Test-WindowsFileNames.ps1` fails a path with a character Windows forbids in file names (`<>:"|?*\` or a control character).
  - It also fails a name Windows reserves, such as `CON` or `NUL`, a name that ends in a dot or a space, a Jinja tag, or more than 160 characters.
- `tests/Compare-Renders.ps1 -Base <commit>` checks that a change renders, and updates a project, exactly as the template at that commit does.
- A new file is template-owned unless `copier.yml` lists it under `_merged_files` or `_skip_if_exists`.
  - Keep a file template-owned whenever its tool can include a second, project-owned file; list it under `_merged_files` when it can't.
  - Each `_skip_if_exists` entry starts with `/`, such as `/README.md`.
    - Copier reads the entries like `.gitignore` patterns, so a name without a `/` also matches every file of that name deeper in the tree, such as `docs/decisions/project-template/README.md`, and keeps updates from replacing it.
    - `tests/Test-UpdateSkipPatterns.ps1` fails an entry without one.
- Read a question that a later version adds through a default wherever `copier.yml` uses it before the question is answered; the `_exclude` patterns read `workflow_tools | default([...])`.
  - An update renders the old version's files with the new `copier.yml` before the project has that answer.
  - Without the default, an old project's update stops with conflicts.
  - `tests/Test-Template.ps1` fails an `_exclude` pattern that excludes anything without the answer.
- A decision record of the template's goes in `template/docs/decisions/project-template/`, numbered as [ADR-0012](../template/docs/decisions/project-template/0012-the-templates-records-are-numbered-below-1000-a-projects-from-1000.md) says.
  - Its index row goes in a file of its own, `decision-index/<table>/<number>.md` ([ADR-0081](../template/docs/decisions/project-template/0081-changelog-entries-are-a-file-per-plan-and-the-merge-settles-the-version.md)).
  - `<table>` is `every-project` for 0001–0099 and 0900–0999, and `dotnet`, `aspnet-core`, `libraries` or `nodejs` for a stack's or an option's record, numbered 0100–0899.
  - The index's tables include those files in number order when Copier renders it, so never add a row to `README.md.jinja` itself.
  - A row that only some projects get holds its Jinja condition, as `decision-index/every-project/0027.md` does.
  - `tests/Test-DecisionIndex.ps1` fails a record without a row file, a row file without a record, and a row in another number's file or table.

## 2. Regenerate the Workflow Files

For the workflow commands, agents and prompts, edit the source templates in [workflow/templates](../workflow/templates/), then run `.\tools\Update-Template.ps1` to regenerate their copies under `template/` and at the repository root.

## 3. Run the Tests

Run `.\tests\Invoke-AllTests.ps1` and confirm its last line reads `All tests: PASSED`.

- Add `-SkipDotnetBuild` to skip the .NET build and pack.
- It runs every `tests\Test-*.ps1` suite, each in its own PowerShell process and up to one per processor at once, so a full run takes about as long as its slowest suite.
  - `-ThrottleLimit <n>` sets how many run at once.
  - `-Serial` runs one at a time.
- Once all have finished it prints `PASS` or `FAIL` and the time for each, in name order, with a failed suite's `FAIL` lines and the path of its full log.
- It then prints the run's wall-clock time as `Time: <m:ss>`, and exits 1 when any suite fails.
- It also runs each end-to-end fixture setup that `.github/workflows/test-template.yml` runs, every `run: ./tests/e2e/<script>.ps1 -SetupOnly` line with the arguments it gives, such as `-Scenario rest`.
  - Each setup gets a `-Work` folder of its own in the run's folder.
  - It prints their results after the suites', in the workflow's order, as `PASS  e2e/<script>.ps1 -SetupOnly …`.
  - A setup builds and checks its fixture without a model, so a change that breaks one fails the local run as it fails CI.
- To measure a change, `.\tests\Measure-Suites.ps1 -Name <suite>` times suites one at a time instead.
  - `-Repeat <n>` prints the median of n runs.
  - `-MaxSeconds <s>` fails a suite slower than that.

## 4. Record and Land the Change

Add the version's section to `CHANGELOG.md` in its Keep a Changelog format, and land the change through a pull request.

- The section is `## [0.2.0] - <date>` below `## [Unreleased]`, with entries under `### Added`, `### Changed`, `### Fixed` and the other groups, and the compare links at the end.
- This repository's `main` takes no direct pushes ([AGENTS.md](../AGENTS.md)'s Landing section).
- Once the pull request merges, the Release workflow (`.github/workflows/release.yml`) tags the commit it merged as and publishes the GitHub release from that section.
  - When GitHub never delivers the merge's push event, its hourly run does both within the hour, at the commit the pull request merged as.
  - When its run fails, run it again from the Actions tab.
- For a planned change, the plan's last step writes these notes, and `/ship-plan` does the rest.
  - It drops the empty plan commits, pushes the branch and opens the pull request.
  - Run again after the merge, it files the plan's follow-ups as issues and closes the issue.
