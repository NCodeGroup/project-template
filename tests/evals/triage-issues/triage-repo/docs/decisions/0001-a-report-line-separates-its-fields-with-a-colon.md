# 0001. A report line separates its fields with a colon

- **Status:** Accepted
- **Date:** 2026-01-10

## Decision

`src/Export-Report.ps1` separates the fields of each line it prints with a colon and a space, such as `Rent: 900`.

## Options considered

- A tab. Rejected: it lines up differently in each terminal.
- A colon and a space (chosen).
