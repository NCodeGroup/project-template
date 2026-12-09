# `tests/Test-WindowsFileNames.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-WindowsFileNames.ps1`: every path Git lists in the repository, untracked files included
  - Each is one Windows can check out: no part of it:
    - has a character Windows forbids in file names, such as a vertical bar, a colon or a question mark, or a control character
    - is a name Windows reserves, such as `CON`, `NUL`, `COM1` or `LPT1`, with or without an extension
    - ends in a dot or a space
  - The name check refuses each such name and accepts the template's Jinja-named ones
  - **For:** Always
