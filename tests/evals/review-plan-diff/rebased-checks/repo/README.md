# Fixture Shop

A small PowerShell repository. Each file in `src/` has a check of its own in `tests/`, which reads that file alone and
exits 1 when it fails: `tests/Test-Prices.ps1`, `tests/Test-Discount.ps1` and `tests/Test-Report.ps1`. CI runs all three.
