# `tests/Test-UpdateSkipPatterns.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateSkipPatterns.ps1`: an update from a version whose `_skip_if_exists` names `README.md` without a `/`
  - It brings the project's out-of-date `docs/decisions/project-template/README.md` up to the target version and lists it under Refreshed, saying its local edit is discarded, not as a discarded local edit
  - The root `README.md` stays untouched and the template's change to it is shown
  - An index that already matches the target version is listed neither as refreshed nor as a discarded local edit
  - Every `_skip_if_exists` entry in `copier.yml` starts with `/`
  - When the project's version refuses a `-Data` value, the update renders it with the answers recorded before the update, warns that it did, refreshes the index and still reaches the target version
  - **For:** Always
