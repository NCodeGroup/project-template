# `tests/Test-CodeQLAlerts.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-CodeQLAlerts.ps1`: `node --test tests/node/codeql-alerts.test.mjs` passes, whose cases drive `tests/node/codeql-alerts.mjs` with SARIF fixtures:
  - A SARIF with no results has nothing unaccepted
  - A result no row accepts is listed with its rule, file, line and message
  - A row of ADR-0077 for the result's rule and file accepts it, while a row for the same rule on another file doesn't, and neither does a row without a reason
  - `main` returns 0 for accepted results and 1 for an unaccepted one, and exits 2 for a SARIF without `runs` and for one whose `runs` is empty, since nothing was analyzed
  - **For:** Always
