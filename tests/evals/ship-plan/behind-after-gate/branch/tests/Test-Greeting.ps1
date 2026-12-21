. "$PSScriptRoot/../src/Greeting.ps1"
$failed = 0
function Assert-Equal($Actual, $Expected, [string]$Name) {
    if ($Actual -eq $Expected) { "PASS  $Name" } else { "FAIL  ${Name}: got '$Actual', want '$Expected'"; $script:failed++ }
}
Assert-Equal (Get-Greeting -Name Ada) 'Hello, Ada!' 'Get-Greeting greets by name'
Assert-Equal (Get-Greeting -Name ' Ada ') 'Hello, Ada!' 'Get-Greeting trims the name'
exit $failed
