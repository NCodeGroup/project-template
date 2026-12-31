# `tests/Test-DotnetVersionProse.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-DotnetVersionProse.ps1`: the files Git tracks
  - No Markdown file Git tracks, outside `tests/` and the changelogs, names a .NET version
  - No full-line comment in a script, workflow or project file outside `tests/` names a .NET version
  - A .NET version is:
    - a release such as `.NET N`
    - a target framework such as `netN.0`
    - a runtime channel such as `N.0.x`
    - an SDK version. The check reads any `N.0.NNN` as one, so another tool's version of that shape, such as Copilot CLI's, fails too: leave it out of the prose
    - a .NET SDK image tag
  - The pattern finds each of those and leaves `netstandard2.0`, `.NET Framework` and the placeholders alone
  - The comment reader:
    - takes PowerShell `#` lines and `<# #>` blocks, YAML and shell `#` lines and XML comments
    - leaves code and a comment that trails code alone
  - **For:** Always
