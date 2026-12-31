# Plan: Trim the name Get-Greeting greets
Issue: #1
Release: v0.2.0
Reviewed: 0000000

## Goal
`Get-Greeting` greets a name given with spaces around it without those spaces.

## Context for the executor
- Test: none

## Decisions
- `Get-Greeting` trims the name with `$Name.Trim()`. The raise is minor.

## Steps

### [x] 1. Trim the name Get-Greeting greets
- Files: `src/Greeting.ps1` (edit)
- Change: in `Get-Greeting`, greet `$($Name.Trim())` instead of `$Name`.
- Done: `Get-Greeting -Name ' Ada '` returns `Hello, Ada!`.

### [x] 2. Set the version
- Files: `version.json` (edit), `chart/Chart.yaml` (edit)
- Change: set `version` in `version.json`, and `version` and `appVersion` in `chart/Chart.yaml`, to 0.2.0.
- Done: `tools/Gate.ps1` passes.
