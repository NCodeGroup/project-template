# 0003. A report without rows warns and exits 0

- **Status:** Accepted
- **Date:** 2026-01-15

## Decision

When its file has no rows, `src/Export-Report.ps1` warns `No rows.` and exits 0.

## Options considered

- Exit 1. Rejected: a month without entries is no error.
- Warn and exit 0 (chosen).
