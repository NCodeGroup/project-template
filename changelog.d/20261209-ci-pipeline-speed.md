### Changed

- This repository's CI runs the repository baseline suite in five jobs instead of one, so a pull request's checks no longer wait for the 11 minutes it took alone: `tests/Test-RepositoryBaseline.ps1 -Part <names>` runs the parts it names, and a check in the suite fails when the workflow names none of one part.
- `tests/node/ci-timing.mjs` times a CI run's jobs, from the answer of GitHub's jobs route, and fails a run over `--max-wall` or `--max-job`; `tests/Measure-SuiteParts.ps1` runs a suite's parts at once and counts their checks.
