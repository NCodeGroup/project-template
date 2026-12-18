# `tests/Test-ChangelogBackfill.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ChangelogBackfill.ps1`: both copies of `Get-ChangelogBackfill`, in `.template/Update-Project.ps1` and `tools/adopt/Adoption.psm1`
  - They name the version tags merged into `HEAD` that the changelog has no section for
  - They read every release heading form
  - They ignore a prerelease tag and a tag on another branch
  - They skip the tags below 1.0.0 when the Landing section's last `pre-release` line says `untracked`, as `Get-PreReleaseAnswer` reads it, in backticks or double quotes or followed by more words
  - They skip the tags below 1.0.0 when the changelog's oldest release section is a stable version, also when the project is tracked
  - They still name the tags below 1.0.0 that have no section when the changelog has a section below 1.0.0 beside a stable one
  - They read the changelog the Landing section names
  - **For:** Always
