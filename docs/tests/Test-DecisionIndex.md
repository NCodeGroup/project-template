# `tests/Test-DecisionIndex.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-DecisionIndex.ps1`: the decision index check every project gets, `.template/Test-AdrIndex.ps1`
  - It passes:
    - a project with no `docs/decisions/`
    - an index that links every record, numbered from 0001, from 1000 or both, without counting the template's records in `project-template/`
    - a row written with or without the `ADR-` prefix
  - It fails:
    - a record the index leaves out
    - a link to a missing record
    - two records with one number
    - a row showing another number
  - In fixture Git repositories, it:
    - fails a record numbered below 1000 that is new since the merge base with `origin/main` or with `-Base`
    - passes an older one under a new title
    - skips that check, saying so, without a merge base or in a folder that isn't a repository's root
  - Every template decision record, Jinja-named or not:
    - is numbered 0001–0999
    - has a number no other template record has
    - is linked from a row file of its own, `decision-index/<table>/<number>.md`, which holds its row alone, under `every-project` only when numbered 0001–0099 or 0900–0999
  - The template's index includes each table's row files, and lists no row of its own out of number order
  - Two plans that each add a record and its row file, one of them noting an amendment in a third record's row file, merge one after the other with no conflict, and neither changes the index
  - A fixture shows each of those checks failing
  - **For:** Always
