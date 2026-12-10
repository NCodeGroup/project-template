# `tests/Test-Markdown.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-Markdown.ps1`: `node --test tests/node/markdown.test.mjs` passes
  - Its cases drive `tests/node/markdown.mjs`:
    - `check` fails a table row over 300 characters and a relative link to a missing file or heading, and skips code, a fenced block indented under a list item at any depth included; as a fence opens at any indentation, it also skips the links in a fence pair inside a top-level indented code block, and a lone fence line in one hides every link after it up to the next fence line
    - `list` rewrites a table as a list, keeping every word
    - `compare` fails when a word is dropped, added or moved against a base commit
    - `check --max-line` fails a line outside tables and code over the limit
    - `facts` fails when a code span, fenced code line or link target of the base text is missing from the new files
  - Then `node tests/node/markdown.mjs check --max-line 400` passes on `README.md`, `USAGE.md`, `CONTRIBUTING.md` and every page in `docs/`: every table row is 300 characters or fewer, every other line outside code 400 or fewer, and every relative link resolves.
  - `tests/Test-Template.ps1` runs this suite too, among its repository checks, whatever `-Only` names
  - **For:** Always
