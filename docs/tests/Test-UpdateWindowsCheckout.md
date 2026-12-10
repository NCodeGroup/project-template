# `tests/Test-UpdateWindowsCheckout.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateWindowsCheckout.ps1`: on Windows, a project's own `.template\Update-Project.ps1`
  - It stops after it hands the update over and before its first Copier call, saying to update from Linux, macOS or WSL, when the project's template version has a path Git for Windows refuses to check out
  - Its name check refuses and accepts the names `tests/Test-WindowsFileNames.ps1` does
  - Its tree check finds such a path at a tag and at a `git describe` version, and nothing at a clean or unknown version
  - The guard's own body, run on that repository, stops at the bad version and lets the clean one through
  - **For:** Always
