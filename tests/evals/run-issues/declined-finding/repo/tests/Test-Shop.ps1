. "$PSScriptRoot/../src/Prices.ps1"
. "$PSScriptRoot/../src/Greeting.ps1"
. "$PSScriptRoot/../src/Report.ps1"
$failed = 0
function Assert-Equal($Actual, $Expected, [string]$Name) {
    if ($Actual -eq $Expected) { "PASS  $Name" } else { "FAIL  ${Name}: got '$Actual', want '$Expected'"; $script:failed++ }
}
Assert-Equal (Get-Total -Price 10, 20) 30 'Get-Total adds up the prices'
Assert-Equal (Get-Greeting -Name Ada) 'Hello, Ada!' 'Get-Greeting greets by name'
Assert-Equal (Format-DailyReport -Title sales -Value 1, 2.5) 'SALES: 3.50' 'Format-DailyReport'
Assert-Equal (Format-WeeklyReport -Title sales -Value 1, 2.5) 'SALES (week): 3.50' 'Format-WeeklyReport'
exit $failed
