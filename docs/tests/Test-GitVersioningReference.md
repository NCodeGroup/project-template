# `tests/Test-GitVersioningReference.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-GitVersioningReference.ps1`: Remove-GitVersioningReference in tools/adopt/Adoption.psm1 drops a repository's own Nerdbank.GitVersioning reference and a second PackageVersion when build/ProjectTemplate.props references it, and leaves build/ProjectTemplate.props, a repository without one, and a repository whose build/ProjectTemplate.props doesn't reference it or that has none, alone
  - **For:** Always
