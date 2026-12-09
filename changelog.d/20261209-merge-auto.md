### Changed

- This repository lands its own pull requests with `merge: auto` (ADR-0065): a run that finds a pull request clean marks it ready and turns on auto-merge, and the ruleset decides the merge, so an unattended `/run-issues-all-in` run no longer ends at the merge recommendation
