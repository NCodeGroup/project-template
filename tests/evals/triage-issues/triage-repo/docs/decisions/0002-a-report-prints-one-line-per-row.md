# 0002. A report prints one line per row

- **Status:** Accepted
- **Date:** 2026-01-12

## Decision

`src/Export-Report.ps1` prints one line for each row of its file, in the file's order. The fields of a line are
separated with a colon and a space ([ADR-0001](0001-a-report-line-separates-its-fields-with-a-colon.md)).

## Options considered

- One line per name, its rows added up. Rejected: a reader can't match a line to its row.
- One line per row (chosen).
