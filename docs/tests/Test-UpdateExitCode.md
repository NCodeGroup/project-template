# `tests/Test-UpdateExitCode.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateExitCode.ps1`: a project's own `.template\Update-Project.ps1`, run with `&`
  - It exits 0 after staging an update with `-NoCommit` that shows a template change to a project-owned file, and after a run with nothing to update
  - It asks to backfill the changelog from a tag it has no section for
  - Both runs say what a `code-review.yml` that pins NCodeGroup/code-review by tag before v1.4.0 lacks
  - A run whose `-Data` changes no answer says that it rendered nothing again
  - **For:** Always
