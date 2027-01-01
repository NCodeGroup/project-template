# `tests/Test-ScriptLocation.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ScriptLocation.ps1`: the check every project gets that a PowerShell script gives its caller's location back, `.template/Test-ScriptLocation.ps1`, run on fixture Git repositories:
  - It names, by file and line, each of these, also under an alias such as `cd`, a name such as `cd..` or a module-qualified name:
    - a `Set-Location` or `Push-Location` with no `finally` block, or with another statement between it and the `try`
    - a `Set-Location` whose `finally` block holds only a `Pop-Location` for which nothing was pushed
    - a second push for one pop, also one that runs only on a condition, and a push in a `finally` block
    - a push in a loop, `ForEach-Object` or the `.ForEach()` method with one pop after it
    - a command under a `# Moves the caller:` comment without a reason, parted from it by a blank line, or at the end of a line of code
    - a command in a script that doesn't parse
  - It passes:
    - a push directly before its `try`, inside it, in each branch of an `if`, or in a loop with a `try` of its own
    - a push directly before its `try` where the push's output or the `try` statement's is assigned
    - a `Set-Location` whose `finally` block sets the location again, or follows a push that is undone
    - a command directly below `# Moves the caller: <why>`, and a name in a string or a comment
  - It reads the `.ps1` and `.psm1` files Git tracks or would add, and leaves out an ignored, deleted or vendored one and those `.template/template-owned.txt` lists
  - It exits 0 when it finds nothing, and 2 for a folder that doesn't exist or is no Git repository
  - Every script of this repository passes it, those the template ships and its tests included; `tests/Test-Template.ps1` runs it on each render
  - **For:** Always
