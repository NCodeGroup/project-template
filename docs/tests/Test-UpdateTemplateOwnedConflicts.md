# `tests/Test-UpdateTemplateOwnedConflicts.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateTemplateOwnedConflicts.ps1`: an update that stops on a conflict in a `scripts/check.ps1` of the project's own that the target version adds names that file, and not the conflicting merged file, in a note of its own, and prints one `-Data @{ project_owned_files = ... }` that names it with the merged file the project replaced, or with the files the answer already names
  - **For:** Always
