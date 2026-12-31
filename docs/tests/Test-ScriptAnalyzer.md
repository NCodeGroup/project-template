# `tests/Test-ScriptAnalyzer.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ScriptAnalyzer.ps1`: every `.ps1`, `.psm1` and `.psd1` file in the repository outside `.git/` and `.claude/worktrees/`, the scripts the template ships and those in a folder whose name starts with a dot, such as `.template/`, included
  - Each has no PSScriptAnalyzer warning or error under `PSScriptAnalyzerSettings.psd1`
  - A finding that can't be fixed is suppressed where it is, with a justification
  - Get-Help gives every script a description, but the eval fixtures' scripts, in a folder under `tests/evals/`, and those under `node_modules/`: a help line that starts with a dot and a word, such as `.gitignore`, takes it away, and so does a help block that a function follows with no `param()` between them, which PowerShell gives to the function
  - A control file with a known warning must be reported, in a folder whose name starts with a dot too, and the same file under `.claude/worktrees/` must not, so a pass proves something; so must a helper in `tests/` whose help is its function's, one directly in `tests/evals/` included, and a script with no help under `tests/evals/<folder>/` or `node_modules/` must not
  - **For:** Always
