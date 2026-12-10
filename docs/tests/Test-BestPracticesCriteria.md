# `tests/Test-BestPracticesCriteria.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-BestPracticesCriteria.ps1`: every criterion of the passing, silver and gold levels in ossf/best-practices-badge's `criteria/criteria.yml`, read from GitHub
  - Each has one row at its level in `template/docs/best-practices-criteria.md.jinja`, with the requirement, N/A and URL flags the file gives
  - The page lists no criterion the file doesn't or has retired
  - On fixtures:
    - the parser reads a criterion line with a trailing comment and drops a retired one
    - the comparison names a missing, an extra, a repeated and a mismatched row
  - **For:** Always; reads raw.githubusercontent.com
