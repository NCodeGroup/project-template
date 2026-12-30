# `tests/Test-CommitMessage.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-CommitMessage.ps1`: `node --test tests/node/check-commit-message.test.mjs` passes, whose cases check `template/.template/check-commit-message.mjs`:
  - It accepts each Conventional Commits type with and without a scope and an `!`, and refuses a first line without a type, with an unknown or uppercase type, without the space after the colon, with an empty description or scope, or with an uppercase scope
  - It allows a first line of exactly 100 characters and refuses one of 101
  - It passes the subjects Git writes, `Merge`, `Revert "`, `fixup!`, `squash!` and `amend!`, and the subjects the template's workflow and scripts write and read, and refuses their near misses
  - It reads the first line Git keeps, skipping comment lines and blank lines, with CRLF endings, and ignores the body and the footers
  - The script exits 0 for a conventional message, 1 with the reason and the format for another, and 2 for a wrong call or a file it can't read
  - **For:** Always
