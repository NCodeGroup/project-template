# `tests/Test-Coverage.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-Coverage.ps1`: `.template/Test-Coverage.ps1` reads and merges Cobertura and LCOV reports, leaves out test code, the template's files and files outside the repository's root, fails below 90% of the statements or 80% of the branches and names the least covered files, fails without a report, and passes a report that measures no code or no branches
  - It leaves out a file a package's build named with a Windows path as one outside the repository, whatever system reads the report
  - **For:** Always
