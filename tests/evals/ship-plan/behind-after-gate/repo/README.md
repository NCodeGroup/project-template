# Fixture Greeting

A small PowerShell script that the template's evals change. `tests/Test-Greeting.ps1` tests it: run
`pwsh -NoProfile -File tests/Test-Greeting.ps1`, which exits 1 when a check fails. `tools/Gate.ps1` is the gate a
plan passes before it lands.
