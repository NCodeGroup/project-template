. "$PSScriptRoot/../src/Greeting.ps1"
$greeting = Get-Greeting -Name Ada
if ($greeting -ne 'Hello, Ada!') { "FAIL  Get-Greeting greets by name: got '$greeting'"; exit 1 }
'PASS  Get-Greeting greets by name'
exit 0
