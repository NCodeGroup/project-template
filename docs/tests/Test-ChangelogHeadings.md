# `tests/Test-ChangelogHeadings.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ChangelogHeadings.ps1`: `Get-ChangelogDuplicate` in `workflow/Get-PlanState.ps1`, the check behind its changelog-duplicates line, and this repository's `CHANGELOG.md` and entry files in `changelog.d/`
  - `workflow/Get-PlanState.ps1` defines `Get-ChangelogDuplicate`
  - On changelogs of different shapes, it names each section and Keep a Changelog heading that a section has twice, and nothing for:
    - an empty changelog or one heading of each kind per section
    - the same heading in two sections
    - a heading before the first section, in a fenced block (backtick or tilde, closed as Markdown closes it), at a fourth level or of another word
  - It reads CRLF line endings and matches headings case-sensitively
  - Every section of `CHANGELOG.md` has at most one of each heading, so two pull requests that add the same heading to `## [Unreleased]` fail the check
  - Entry files: `Get-EntryFileProblem` names a `## ` line, a `### ` heading that isn't a Keep a Changelog group, a heading twice, a link definition and a file with no `- ` entry, and nothing for a good file
  - Entry file names: `Get-EntryNameProblem` passes `20261202-issue-42.md` and names `issue-42.md`, which lacks the `<yyyyMMdd>-` date
  - Every entry file in `changelog.d/` except `README.md` passes both, and the check passes with no entry file
  - **For:** Always
