### Added

- Every public repository merges through a merge queue: `tools/Set-RepositoryBaseline.ps1` adds one to "Protect main" whatever the `merge` value, once each required check runs on `merge_group`, and in a `merge: person` repository once its `.template/Test-MergeGate.ps1` counts the queue; beside such a queue it drops the up-to-date requirement, so no branch takes the default branch in only to be up to date ([ADR-0904](template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md))
- `.template/find-merge-hotspots.mjs` lists the files the merges into the default branch change most and the files that merges of the default branch into a branch conflicted in, and `/audit-conventions` reports each one that conflicted twice or more with the rung of the paved path for high-churn files that fits it ([ADR-0904](template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md))

### Changed

- `.template/Test-MergeGate.ps1` counts a merge queue that merges one pull request at a time in place of the up-to-date requirement ([ADR-0904](template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md))
- A merge queue the baseline adds or finds in "Protect main" merges one pull request at a time with a merge commit, so each merge gets its own release ([ADR-0904](template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md))
- `docs/tests.md` is the index of a page per test suite in `docs/tests/`, and the page of `tests/Test-Workflow.ps1` groups its checks by command, in name order ([ADR-0904](template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md))
