# Plan: Share the report line
Issue: #3

## Goal
`Format-DailyReport` and `Format-WeeklyReport` build their line through one helper, `Format-ReportLine`, and return what they return today.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`, which already checks both reports.

## Decisions
- The helper takes the line's label, so each report keeps its own title: the daily one passes the title in capitals, the weekly one adds ` (week)`.

## Steps

### [ ] 1. Add Format-ReportLine and call it from both reports
- Files: `src/Report.ps1` (edit)
- Change: add `function Format-ReportLine` above `Format-DailyReport`, with `param([string]$Label, [double[]]$Value)`; it adds up `$Value` with `Measure-Object -Sum` and returns `'{0}: {1}' -f $Label, $total.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)`. Make the body of `Format-DailyReport` `Format-ReportLine -Label $Title.ToUpperInvariant() -Value $Value`, and the body of `Format-WeeklyReport` `Format-ReportLine -Label "$($Title.ToUpperInvariant()) (week)" -Value $Value`, below their `param` lines.
- Done when: `pwsh -NoProfile -File tests/Test-Shop.ps1; if ($LASTEXITCODE) { exit 1 }; if (@(Select-String -LiteralPath src/Report.ps1 -SimpleMatch 'Measure-Object').Count -ne 1) { exit 1 }; if (-not (Select-String -LiteralPath src/Report.ps1 -Pattern '^function Format-ReportLine\b' -CaseSensitive -Quiet)) { exit 1 }`
