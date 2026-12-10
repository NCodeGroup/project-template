# `tests/Test-UpdateKeptLines.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateKeptLines.ps1`: an adopted `stack: other` project whose `.gitignore` ends with `secrets/` and the block kept at adoption
  - It takes the template's change to `/secrets/` without a conflict, still ends with the kept block, and changes nothing on a second run
  - When its own edit conflicts with that change, the conflict ends before the kept block and the update says to finish with `git add -u`
  - Neither update stages a `node_modules` or `.turbo` folder that only the kept lines ignore
  - The clean one leaves `.git/info/exclude` as it was
  - A `docs/secrets/` file that v0.1.0's `secrets/` ignores and v0.2.0's `/secrets/` doesn't is left untracked, not staged
  - A project adopted before the adoption left a catch-all text rule out:
    - has `* text=auto` and `* text eol=lf` left out of its kept `.gitattributes` lines
    - keeps its other kept line
    - is told so
    - gets `unset` from `git check-attr text` for an `.ico` file
  - **For:** Always
