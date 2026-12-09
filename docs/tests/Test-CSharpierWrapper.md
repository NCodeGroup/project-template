# `tests/Test-CSharpierWrapper.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-CSharpierWrapper.ps1`: both copies of `Get-CSharpierWrapper`, in `.template/Update-Project.ps1` and `tools/adopt/Adoption.psm1`
  - They name the project's own `build/*.ps1` scripts in which a command runs `csharpier check`, in name order
  - They do so only when `.config/dotnet-tools.json` names CSharpier
  - They never name a template script or one that only names the check in a comment, comment-based help or a string
  - **For:** Always
