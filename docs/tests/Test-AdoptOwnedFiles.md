# `tests/Test-AdoptOwnedFiles.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-AdoptOwnedFiles.ps1`: adopting a repository with `-Data @{ project_owned_files = '.github/workflows/ci.yml', 'CLAUDE.md' }` keeps its own `ci.yml` and `CLAUDE.md` unchanged and records the answer, a later update shows the template's changes to them instead of merging or replacing them, and naming one of the update's own files stops the adoption before it changes anything
  - **For:** Always
