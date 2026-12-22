# Changelog Entries

Each plan writes its changelog entries to a file of its own in this folder instead of editing the changelog, so plans that run at the same time don't conflict on it (the template's ADR-0081, in `docs/decisions/project-template/`).

- A plan's file is `changelog.d/<date>-<name>.md`: `<date>` is the day the plan writes it, in UTC, as `yyyyMMdd`, and `<name>` is its branch's name without a leading `worktree-`, with each `/` written as `-`, such as `20261202-issue-42.md`. The date sorts this folder; the branch name keeps the file apart from another plan's.
- It holds the plan's entries under the Keep a Changelog headings `### Added`, `### Changed`, `### Deprecated`, `### Removed`, `### Fixed` and `### Security`, in that order and each once, each entry a `- ` line written as it would be in the changelog, its links relative to the repository's root.
- It has no `##` heading, no version and no link reference definitions.
- An entry for a change that a project's own file has to follow says what each project changes, such as a permission a template-owned workflow starts asking for, which a project-owned caller, such as a .NET library's `publish.yml`, must grant: the entry becomes the release's notes.
- When the plan's pull request merges, `template/.template/Publish-Release.ps1` publishes the release with the entries the merge added as its notes, under the version the pull request's `Release:` line names, or the next free one.
- A release lists its entries in the order their files reached the default branch, whatever the files' names.
- `template/.template/Publish-Release.ps1 -Fold`, run in a pull request of its own, writes the entries of each published release into the changelog as that release's section and deletes their files. An entry file edited after its release is folded with the text it has then; the published notes stay as they are. Run it in a plan of its own from time to time.

This repository's own entries; the template ships `template/changelog.d/README.md`.
