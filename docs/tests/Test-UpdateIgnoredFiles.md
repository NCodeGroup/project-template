# `tests/Test-UpdateIgnoredFiles.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateIgnoredFiles.ps1`: a .NET project whose own `.gitignore` ignores a `node_modules` folder that the template's `.gitignore` doesn't updates without overflowing Windows' command line (WinError 206); `.git/info/exclude` ends as it was, without the copy of the project's rules that a killed update left behind, both after a clean update and after one stopped by a conflict
  - **For:** Always
