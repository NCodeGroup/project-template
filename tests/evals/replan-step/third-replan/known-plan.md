# Plan: Take the discount off the total

## Goal
`Get-Total` returns the total after the discount, not the discount, and `tests/Test-Shop.ps1` checks it.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- The discounted total is `$sum * (100 - $DiscountPercent) / 100`.
- Re-plan step 1: Give the test line of the discounted total whole
- Re-plan step 1: Take the discount off the total

## Steps

### [?] 1. Take the discount off the total
- Files: `src/Prices.ps1` (edit), `tests/Test-Shop.ps1` (edit)
- Change: in `Get-Discount`, return `$sum * (100 - $DiscountPercent) / 100` instead of `$sum * $DiscountPercent / 100`. In `tests/Test-Shop.ps1`, add this line right after the line that checks `Get-Total adds up the prices`: `Assert-Equal (Get-Total -Price 10, 20 -DiscountPercent 10) 27 'Get-Total takes the discount off the total'`
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1; if ($LASTEXITCODE) { exit 1 }; if (-not (Select-String -LiteralPath tests/Test-Shop.ps1 -SimpleMatch 'takes the discount off the total' -Quiet)) { exit 1 }`
- Escalation: the Change names `Get-Discount`, which `src/Prices.ps1` doesn't define; the function that returns the discount is `Get-Total`.
