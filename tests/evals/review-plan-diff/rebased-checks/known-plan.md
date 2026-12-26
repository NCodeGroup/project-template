# Plan: Refuse a negative price and a discount past 100
Issue: #3

## Goal
`Get-Total` throws on a negative price and `Get-Discounted` on a percentage outside 0 to 100, so a wrong input never becomes a wrong total.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Prices.ps1`

## Decisions
- Checks passed at: 0000000000000000000000000000000000000000
- The first review found that `Get-Discounted` took a percentage below 0: step 3 fixes it.
- Steps 1 to 3 are cut to what each did, since each is done.

## Steps

### [x] 1. Refuse a negative price
- Files: `src/Prices.ps1` (edit)
- Done: `Get-Total` throws `A price is 0 or more.` when a price is below 0.

### [x] 2. Refuse a discount past 100
- Files: `src/Discount.ps1` (edit)
- Done: `Get-Discounted` throws `A discount is 0 to 100 percent.` when the percentage is above 100.

### [x] 3. Refuse a discount below 0
- Files: `src/Discount.ps1` (edit)
- Done: `Get-Discounted` throws the same message when the percentage is below 0 too.

## Review checklist
- `pwsh -NoProfile -File tests/Test-Prices.ps1` passes.
- `pwsh -NoProfile -File tests/Test-Discount.ps1` passes.
- `pwsh -NoProfile -File tests/Test-Report.ps1` passes.
