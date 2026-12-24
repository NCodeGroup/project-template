# 0004. The nightly job stops on the first failed report

- **Status:** Accepted
- **Date:** 2026-02-02

## Decision

The nightly job runs `src/Export-Report.ps1` once for each account and stops at the first run that exits with another
code than 0. A report without rows exits 0, because most accounts have no entries on most days, and one such account
would keep every account after it without its report.

## Options considered

- Exit 1 on a report without rows, and have the job skip it. Rejected: the job can't tell it from a file it couldn't
  read.
- Exit 0 on a report without rows (chosen).
