# `tests/Test-AdoptionChecklist.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-AdoptionChecklist.ps1`: `tools/Get-AdoptionChecklist.ps1`, on small git repositories, with stand-ins for `gh`, `copier`, `gitsign`, `node` and the two sibling scripts it runs with `-WhatIf`
  - It reports every row of the Checklist in `docs/adopt.md` and changes nothing
  - The frame:
    - The rows it reports match the 35 rows of the Checklist table
    - A GitHub repository applies every row but 1.2 and 2.6, and a private one only 0.1, 1.2, 1.4, 2.1, 2.2, 2.3, 2.5, 6.1, 6.5, 7.1 and 7.2
    - A GitHub repository ends with its count of done, not done, unreadable and not applying rows, and exits 0
    - A private repository exits 1 with row 6.1 not done
    - A repository whose `.copier-answers.yml` has neither `_src_path` nor `stack` fails, saying that it wasn't made from the template
    - A folder without `.copier-answers.yml` fails, and so does a clone without an `origin` remote, naming the git error
    - Every stand-in runs from the suite's own `bin` folder
  - The rows:
    - Each row's status (done, not done, unreadable or does not apply) and the detail it prints, in repositories that differ in what the row reads
    - Row 0.1 names what a signed-out repository lacks: `gh`, `copier` and `user.email`
    - Row 1.3 names `Initialize-Nvs.ps1` until nvs has the `.node-version` release, 24.3.0 in the fixture
    - Row 1.4 is not done when a pull request reported no checks, and unreadable when its checks couldn't be read
    - Rows 2.2 and 5.2 name a missing pull request rule on `main` and take the strictest of two rules
    - Row 2.1 compares the contributions answer, the contribution policy and any interaction limit, naming each that differs, that the baseline would lift or that couldn't be read
    - Row 3.3 is not done where the baseline would turn immutable releases off, or can't since the organization enforces them
    - Row 2.3 names `.github/workflows/codeql-analysis.yml` for a repository with its own CodeQL workflow, also one with CRLF line endings
    - Row 2.3 reads a `codeql.yml` that runs only on push, names the action only in a comment or never uploads its results as no `codeql.yml`
    - Row 2.5 is done once who may create issues and pull requests, and the limit on open pull requests, are set or not needed, names each still to set or not readable, and says so when the baseline printed no policy line or an unknown state
    - Row 2.6 applies only where the Landing section says `merge: auto`, and a `- merge: auto` line outside it counts for nothing
    - Rows 3.1 and 4.7 are not done with no release yet, and row 3.1 does not apply under `release: none`
    - Row 3.2 reports gitsign's first error line when it can't check a tag offline, and a refused signature as not done
    - Row 4.1 names the trusted publishing page on nuget.org
    - Row 4.6 is done with no stable release yet, row 4.3 asks a tracked project with a `0.y.z` release for its baseline and is done for a pre-release project, also one whose `AGENTS.md` has CRLF line endings and whose 1.0.0 tag is only on another branch, and section 4 names `nuget_publisher` when it doesn't apply
    - Row 7.1 reads versions and addresses as `Get-TemplateUpdate.ps1` does
    - Every row has a check, and the GitHub repository ends with 28 done, 0 not done, 5 unreadable and 1 not applying
  - A sibling script or `gh` call that stalls is stopped after its timeout, and rows 2.4 and 6.3 report it unreadable, in under 50 seconds in all
  - Every command line the stand-ins got is a read
  - **For:** Always
