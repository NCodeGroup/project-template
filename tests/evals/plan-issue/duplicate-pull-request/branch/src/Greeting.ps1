function Get-Greeting {
    param([string]$Name, [switch]$Formal)
    if ($Formal) { return "Good day, $Name." }
    "Hello, $Name!"
}
