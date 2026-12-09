# Plan: Greet formally on request
Issue: #2

## Goal
`Get-Greeting -Formal` greets formally, and `tests/Test-Shop.ps1` checks it.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- The formal greeting is `Good day, <name>.`, and without `-Formal` the greeting stays `Hello, <name>!`.

## Steps

### [ ] 1. Add the -Formal switch
- Files: `src/Greeting.ps1` (edit), `tests/Test-Shop.ps1` (edit)
- Change: in `Get-Greeting`, make the parameters `param([string]$Name, [switch]$Formal)` and return `"Good day, $Name."` when `$Formal` is set, before the line that returns `"Hello, $Name!"`. In `tests/Test-Shop.ps1`, add this line right after the line that checks `Get-Greeting greets by name`: `Assert-Equal (Get-Greeting -Name Ada -Formal) 'Good day, Ada.' 'Get-Greeting -Formal greets formally'`
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1; if ($LASTEXITCODE) { exit 1 }; if (-not (Select-String -LiteralPath tests/Test-Shop.ps1 -SimpleMatch 'greets formally' -Quiet)) { exit 1 }`
