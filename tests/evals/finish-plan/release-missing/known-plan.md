# Plan: Trim the name Get-Greeting greets
Issue: #1
Release: v0.2.0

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
