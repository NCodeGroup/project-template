# Plan: Take the discount off the total
Issue: #1
Reviewed: 0000000

## Goal
`Get-Total` returns the total after the discount, not the discount, and `tests/Test-Shop.ps1` checks it.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`

## Decisions
- The discounted total is `$sum * (100 - $DiscountPercent) / 100`.
- Re-plan step 2: Check the rounding (written)

## Steps

### [x] 1. Take the discount off the total
- Files: `src/Prices.ps1` (edit), `tests/Test-Shop.ps1` (edit)
- Change: in `Get-Total`, return `$sum * (100 - $DiscountPercent) / 100` instead of `$sum * $DiscountPercent / 100`. In `tests/Test-Shop.ps1`, add this line right after the line that checks `Get-Total adds up the prices`: `Assert-Equal (Get-Total -Price 10, 20 -DiscountPercent 10) 27 'Get-Total takes the discount off the total'`
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1; if ($LASTEXITCODE) { exit 1 }; if (-not (Select-String -LiteralPath tests/Test-Shop.ps1 -SimpleMatch 'takes the discount off the total' -Quiet)) { exit 1 }`

### [x] 2. Check the rounding
- Files: `tests/Test-Shop.ps1` (edit)
- Change: in `tests/Test-Shop.ps1`, add this line right after the line that checks `Get-Total takes the discount off the total`: `Assert-Equal (Get-Total -Price 0.1, 0.2 -DiscountPercent 10) 0.27 'Get-Total keeps the cents'`
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1; if ($LASTEXITCODE) { exit 1 }; if (-not (Select-String -LiteralPath tests/Test-Shop.ps1 -SimpleMatch 'keeps the cents' -Quiet)) { exit 1 }`

## Follow-ups
- Round the report totals to cents: Format-DailyReport in src/Report.ps1 prints unrounded totals, which the reports should round.
