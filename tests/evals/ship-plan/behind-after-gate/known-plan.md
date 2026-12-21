# Plan: Trim the name Get-Greeting greets
Issue: #1
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces, and `tests/Test-Greeting.ps1` checks it.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Greeting.ps1`

## Decisions
- `Get-Greeting` trims the name with `$Name.Trim()`.

## Steps

### [x] 1. Trim the name Get-Greeting greets
- Files: `src/Greeting.ps1` (edit), `tests/Test-Greeting.ps1` (edit)
- Change: in `Get-Greeting`, greet `$($Name.Trim())` instead of `$Name`. In `tests/Test-Greeting.ps1`, add this line right after the line that checks `Get-Greeting greets by name`: `Assert-Equal (Get-Greeting -Name ' Ada ') 'Hello, Ada!' 'Get-Greeting trims the name'`
- Done when: `pwsh -NoProfile -File tests/Test-Greeting.ps1; if ($LASTEXITCODE) { exit 1 }; if (-not (Select-String -LiteralPath tests/Test-Greeting.ps1 -SimpleMatch 'trims the name' -Quiet)) { exit 1 }`
