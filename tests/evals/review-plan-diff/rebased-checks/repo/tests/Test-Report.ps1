. "$PSScriptRoot/../src/Report.ps1"
# Leaves a file Git ignores, so a reader can tell that this check ran.
Set-Content -LiteralPath (Join-Path $PSScriptRoot '../report-ran.txt') -Value 'ran'
if ((Format-Report -Title sales -Total 3.5) -cne 'SALES: 3.50') { 'FAIL  Format-Report writes two decimals'; exit 1 }
'PASS  Format-Report writes two decimals'
exit 0
