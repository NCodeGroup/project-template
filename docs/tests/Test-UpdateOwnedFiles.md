# `tests/Test-UpdateOwnedFiles.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateOwnedFiles.ps1`: updates of projects with a `project_owned_files` answer
  - A project whose answer names its own `ci.yml` updates without touching it and is shown the template's change to it, while `.gitignore` still merges
  - The answer lasts across the update
  - Naming a file the template doesn't render, or one of the update's own files, stops the update before it changes anything
  - An empty list gives the file back to the merge
  - A template change to `SECURITY.md`'s "Releases are immutable" paragraph, in a project whose own `SECURITY.md` lacks it and whose own workflow runs on `release`, gets the note to leave the paragraph out
  - **For:** Always
