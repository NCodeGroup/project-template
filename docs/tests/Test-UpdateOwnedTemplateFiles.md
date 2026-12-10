# `tests/Test-UpdateOwnedTemplateFiles.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateOwnedTemplateFiles.ps1`: an update of a project that owns its own `CLAUDE.md` and a `scripts/check.ps1` that only the target version renders
  - It updates without either file being reset, replaced or listed as a discarded edit
  - It shows the template's changes to them
  - A merged file whose template source was renamed is named once in the rewritten-file note, in the `-Data` it suggests and among the project-owned changes
  - **For:** Always
