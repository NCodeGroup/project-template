# `tests/Test-UpdateRewrittenFiles.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateRewrittenFiles.ps1`: an update of a project that replaced its `ci.yml` prints the `-Data @{ project_owned_files = '.github/workflows/ci.yml' }` to run, one with a lightly edited `ci.yml` doesn't, and one whose version refuses its `-Data` value renders that version with the answers recorded before the update, warns that it did and skips no suggestion
  - **For:** Always
