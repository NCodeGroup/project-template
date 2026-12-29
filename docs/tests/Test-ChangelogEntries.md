# `tests/Test-ChangelogEntries.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ChangelogEntries.ps1`: `template/.template/Publish-Release.ps1`, which releases and folds the changelog entry files of ADR-0081, in a clone of a temporary bare repository with a stand-in for `gh` that keeps each release it publishes as a file
  - Harness: a clone with `changelog.d/README.md` and a `v0.2.0` tag on origin
  - Push: a push that adds entry files
  - Later release: a merge that a later release's commit contains gets no tag, in a full clone and a shallow one, with and without `-WhatIf`; that release's missing GitHub release is published with its own notes, its entry files or its changelog section, one GitHub has already isn't published again, and under `release: tag` none is
  - Later release, failures: a later release whose changelog names another version as newest, and a failed read of the remote's tags, its newest commit, its history or a tag's commit, each stop the script with a message of its own and tag nothing
  - Two plans: two plans that merge one after the other
  - Order: a release, also from a shallow clone, lists the entry files of several merges in the order they reached the branch, not by name
  - Section: a release's section
  - Pre-release: a pre-release project
  - Find: `-Find`, and a release that a later commit reverted before it was tagged, which it skips, also with `-RequireCommit`, saying so
  - Fold: `-Fold`
  - Fold of an edited entry file: an entry file edited after its release is folded with its edited text, one already deleted with its text at the tag, and `-Notes` still writes the text at the tag
  - Fold without a changelog: `-Fold` creates the changelog, with its preamble and `## [Unreleased]`, in a project that keeps entry files
  - Notes: `-Notes` writes a version's notes at its tag, or at `-Commit` for a version with no tag, from its section, its entry files or a pre-release catalog, and tags and publishes nothing, writing the file with LF line endings alone and one line feed at its end; a version that isn't major.minor.patch, one with a capital V, a missing `-OutFile`, and a version with no notes or blank notes fail
  - Fold under `release: none`: `-Fold` also writes the entry files no release published into `## [Unreleased]`, in the order they reached the branch, beside a hand release's section
  - Fold of a changelog whose oldest release section is a stable version: a tag below 1.0.0 gets no section, also under `pre-release: tracked`
  - Without `AGENTS.md`: `-Notes` and `-Fold` run as under `release: none`, and a plain run still publishes nothing
  - No changelog: a project with entry files and no changelog still tags and publishes its entry release, and `-Find` names it; without entry files it publishes nothing
  - **For:** Always
