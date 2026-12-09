# `tests/Test-UpdateConflictStaging.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateConflictStaging.ps1`: an update of an adopted `stack: other` project that stops on a conflict in `.editorconfig`
  - It leaves the conflict unmerged, also in `café.txt`
    - `café.txt` is a template file with a non-ASCII name that the update's reset changed and whose first line renders Copier's `_folder_name`, so the restage's `core.quotePath=false` is tested
  - It leaves its `.gitignore`, which the template didn't change, unlisted, unstaged and still ending with the block kept at adoption
  - It stages the template's deletion of `removed-later.txt` and its change to `changed-later.txt`
  - It leaves no change outside the conflicting files unstaged
  - **For:** Always
