# `tests/Test-AdoptEdgeCases.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-AdoptEdgeCases.ps1`: adopting the fixture repositories that `tests/Test-Adoption.ps1` leaves out, in a suite of its own so a parallel run ends sooner
  - A failure after Copier rolls the repository back
  - A hooks path and a `ci.yml` of the repository's own are kept:
    - a warning names the command to run
    - there is no follow-up to reconcile `ci.yml`
    - the update's notes say that the kept `ci.yml` has no `workflow_call` trigger and that a job of it asks for more than `contents: read`
  - A catch-all `.gitattributes` text rule is left out and a partial SDK version in `global.json` is replaced
  - Copilot agents without Hybrid ones leave out the local model's files
  - The `AGENTS.md` the template writes says `pre-release: tracked`
  - A failing build commits nothing
  - A Node.js repository without build or test scripts commits without running a command, with CI installing through the package manager `package.json` names
  - A kept `publish.yml` without a `workflow_dispatch` trigger gets `Update-Project.ps1`'s warning word for word, which one with the trigger doesn't get
  - A kept `publish.yml` that runs on `release` gets the note on `SECURITY.md`'s immutable-releases paragraph
  - A library whose kept `AGENTS.md` has no release line gets the update's note with the one-line change to `- release: tag+release`, which a library whose `AGENTS.md` the template writes doesn't get
  - A .NET repository named `gaps` gets a note that names `Gaps` and what a rename touches, and the Node.js `notes` gets none
  - `notes`, whose own workflow runs CodeQL, gets no `codeql.yml` and no follow-up to reconcile that workflow, and `ci-existing` gets `codeql.yml`
  - An adoption from the snapshot's URL keeps Copier's mirror out of the `COPIER_CACHE_DIR` it was given, in a folder of its own, and puts the variable back
  - **For:** Always
