# `tests/Test-FileHeaders.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-FileHeaders.ps1`: `.template/Test-FileHeaders.ps1` and the scripts the template owns:
  - `.template/Test-FileHeaders.ps1`:
    - fails and names the source files without the copyright or the SPDX line
    - skips `.template/`, the six template-owned `build/` scripts, `vendor/`, git-ignored files and other kinds of files
    - checks a tracked `.d.ts` file
    - checks Astro components inside their frontmatter and stylesheets with `/* */` comments
    - `-Fix` adds the header at the top, after a `#!` line or inside an Astro frontmatter, a block of its own when there is none
    - `-Fix` keeps CRLF and a byte order mark
    - A blank license or no author narrows or skips the check
  - Every script the template owns, in `template/.template/`, `template/build/`, `template/.claude/hooks/` and `template/.githooks/`, starts with this repository's `LICENSE` copyright line and `SPDX-License-Identifier: MIT`, after any `#!` or `# shellcheck` line, as `//` comments in a `.mjs` module
  - **For:** Always
