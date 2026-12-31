# Plan: Trim the name Get-Greeting greets
Issue: #1
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces, as a decision record says.

## Context for the executor
- Test: none

## Decisions
- ADR-1001 amends ADR-1000: the greeting trims the name.

## Steps

### [x] 1. Record and make the greeting trim its name
- Files: `docs/decisions/1001-trim-the-name.md` (new), `docs/decisions/1000-greet-by-name.md` (edit), `docs/decisions/README.md` (edit), `src/Greeting.ps1` (edit)
- Change: add record 1001, which amends 1000, and greet `$($Name.Trim())` instead of `$Name`.
- Done: `Get-Greeting -Name ' Ada '` returns `Hello, Ada!`.

## Follow-ups
- Trim the name in the farewell too: greet and take leave by the same rule, as ADR-1001 says. — filed as #2
