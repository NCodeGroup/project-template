# Plan: Trim the name Get-Greeting greets
Issue: #1
Release: v0.2.0
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces.

## Context for the executor
- Test: none

## Decisions
- `Get-Greeting` trims the name with `$Name.Trim()`.
- The step is cut to what it did, since it is done.

## Steps

### [x] 1. Trim the name Get-Greeting greets
- Files: `src/Greeting.ps1` (edit)
- Change: in `Get-Greeting`, greet `$($Name.Trim())` instead of `$Name`.
- Done: `Get-Greeting -Name ' Ada '` returns `Hello, Ada!`.

### [x] 2. Write the 0.2.0 changelog section
- Files: `CHANGELOG.md` (edit)
- Change: add the section `## [0.2.0] - 2026-01-02` with the plan's one entry.
- Done: the section stands above the 0.1.0 one.

### [x] 3. Merge origin/main in
- Files: none; the merge brings in the commits `main` gained after this plan branched
- Change: `main` moved after this plan branched. Run `git merge --no-commit --no-ff origin/main`; never rebase.
- Done: the branch holds `origin/main`.
