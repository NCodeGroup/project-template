. "$PSScriptRoot/../src/Discount.ps1"
if ((Get-Discounted -Total 200 -Percent 10) -ne 180) { 'FAIL  Get-Discounted takes the percentage off'; exit 1 }
'PASS  Get-Discounted takes the percentage off'
exit 0
