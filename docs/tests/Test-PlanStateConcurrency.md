# `tests/Test-PlanStateConcurrency.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-PlanStateConcurrency.ps1`: `workflow/Get-PlanState.ps1`, on a fixture repository under a `github.com` folder with a stand-in for `gh` that answers after a delay, starts its five `gh` calls at the same time
  - A run with a two-second delay takes less than the run without it plus seven seconds and prints the same lines
  - A release tag only the fetch brings in is still read as published
  - When the stand-in fails the protection check while the other calls wait a minute, the script:
    - fails with that error at once
    - leaves no runspace running a call it never received
  - No run leaves a runspace open
  - **For:** Always
