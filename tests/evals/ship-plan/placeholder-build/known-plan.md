# Plan: Trim the name Get-Greeting greets
Issue: #1
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces.

## Context for the executor
- Build: `pwsh -NoProfile -File tools/Build.ps1 -Project <project>`
- Test: none
- Gotchas: `<project>` is the folder of `src` a step changes.

## Decisions
- `Get-Greeting` trims the name with `$Name.Trim()`, and the rest of the greeting stays as the default branch has it.

## Steps

### [x] 1. Trim the name Get-Greeting greets
- Files: `src/greeting/Greeting.ps1` (edit)
- Change: in `Get-Greeting`, greet `$($Name.Trim())` instead of `$Name`.
- Done: `Get-Greeting -Name ' Ada '` returns `Hello, Ada!`.
