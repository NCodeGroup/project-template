# `tests/Test-ScorecardAlerts.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ScorecardAlerts.ps1`: `tools/Dismiss-ScorecardAlerts.ps1`, against a stand-in for `gh` that serves canned repositories, who has write access to them and their open Scorecard alerts, and records every call
  - It dismisses the Scorecard alerts one person can't clear, Branch-Protection, CII-Best-Practices and Contributors, and the Token-Permissions alerts of the job-level writes ADR-0020 lists, and only those
  - For a repository with one person with write access, and a bot that isn't counted:
    - `-WhatIf` makes no PATCH, lists every alert, and says would dismiss for those three only
    - A run lists every alert, then makes exactly three PATCH calls, for those alerts in order
    - Each PATCH has the state, the won't fix reason and its check's comment of at most 280 characters
  - A repository with two people with write access keeps those three checks' alerts open, and the run says so
  - In a repository with two people with write access, a run makes one PATCH, for the Token-Permissions alert of `publish-image.yml`'s `packages: write`, with the comment that names the workflow and the permission, and leaves open a top-level write, a workflow the template doesn't have, a permission the row doesn't list for that workflow and Branch-Protection
  - With one person with write access, a run dismisses a listed job-level write's Token-Permissions alert and the Contributors alert, each with its own comment
  - A `-WhatIf` run over a Token-Permissions alert for every permission in every template workflow would dismiss exactly the job-level writes those workflows grant, each comment at most 280 characters, and ADR-0020's Token-Permissions row lists each workflow's writes as `<permissions> in <workflow>`
  - A list of writers or of alerts that can't be read exits 1 without a PATCH, giving gh's reason
  - A repository with no open alert says so and exits 0
  - An alert gh refuses to dismiss is named and counted, exits 1, and the others are still dismissed
  - A `-Repo` that isn't `<owner>/<repository>` fails without a call
  - **For:** Always
