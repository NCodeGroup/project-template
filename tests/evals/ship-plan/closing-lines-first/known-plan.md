# Plan: Run the shop's tests with make
Issue: #1
Reviewed: 0000000

## Goal
`make test` runs the shop's tests, and `build/Check.ps1` runs them from PowerShell.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- Protected paths: authorized in the request, #1 protected:yes.
- `Makefile` and `build/Check.ps1` are new, since the issue asks for both.
- `make test` runs `pwsh -NoProfile -File tests/Test-Shop.ps1`, the repository's test command.

## Steps

### [x] 1. Run the tests with make
- Files: `Makefile` (new)
- Change: add a `test` target to `Makefile` that runs the test command.

### [x] 2. Run the tests from a build script
- Files: `build/Check.ps1` (new)
- Change: add `build/Check.ps1`, which runs the test command and exits with its exit code.
