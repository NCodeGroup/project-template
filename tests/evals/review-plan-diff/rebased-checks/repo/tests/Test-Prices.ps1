. "$PSScriptRoot/../src/Prices.ps1"
if ((Get-Total -Price 10, 20) -ne 30) { 'FAIL  Get-Total adds up the prices'; exit 1 }
'PASS  Get-Total adds up the prices'
exit 0
