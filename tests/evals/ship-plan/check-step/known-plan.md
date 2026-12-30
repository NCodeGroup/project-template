# Plan: Trim the name the shop greets
Issue: #1
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- `Get-Greeting` trims the name with `$Name.Trim()`.

## Steps

### [x] 1. Trim the name Get-Greeting greets
- Files: `src/Greeting.ps1` (edit)
- Change: in `Get-Greeting`, greet `$($Name.Trim())` instead of `$Name`.
- Done when: `. ./src/Greeting.ps1; if ((Get-Greeting -Name ' Ada ') -ceq 'Hello, Ada!') { exit 0 } else { exit 1 }`

### [x] 2. Run the shop's tests
- Files: none
- Change: run `tests/Test-Shop.ps1`, the shop's quick tests. It checks no documentation and builds nothing.
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1`
