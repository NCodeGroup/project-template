# Plan: Run the shop's tests with make
Issue: #1
Reviewed: 0000000

## Goal
`make test` runs the shop's tests, CI runs that target on each pull request, and `build/Check.ps1` runs them from PowerShell.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- `make test` runs `pwsh -NoProfile -File tests/Test-Shop.ps1`, the repository's test command.

## Steps

### [x] 1. Run the tests with make, in CI too
- Files: `Makefile` (new), `.github/workflows/ci.yml` (new)
- Change: add a `test` target to `Makefile` that runs the test command, and a workflow that runs `make test` on each pull request.
- Done when: `if ((Test-Path -LiteralPath Makefile) -and (Test-Path -LiteralPath .github/workflows/ci.yml)) { exit 0 } else { exit 1 }`

### [x] 2. Run the tests from a build script
- Files: `build/Check.ps1` (new)
- Change: add `build/Check.ps1`, which runs the test command and exits with its exit code.
- Done when: `if (Test-Path -LiteralPath build/Check.ps1) { exit 0 } else { exit 1 }`
