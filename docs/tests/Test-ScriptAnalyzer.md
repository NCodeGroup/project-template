# `tests/Test-ScriptAnalyzer.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ScriptAnalyzer.ps1`: every `.ps1`, `.psm1` and `.psd1` file in the repository outside `.claude/worktrees/`, the scripts the template ships included
  - Each has no PSScriptAnalyzer warning or error under `PSScriptAnalyzerSettings.psd1`
  - A finding that can't be fixed is suppressed where it is, with a justification
  - Get-Help gives every script outside `tests/`, and each suite `tests/Test-*.ps1`, a description, which a help line that starts with a dot and a word, such as `.gitignore`, takes away
  - A control file with a known warning must be reported, and the same file under `.claude/worktrees/` must not, so a pass proves something
  - **For:** Always
