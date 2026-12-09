# `tests/Test-OutsideContributions.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-OutsideContributions.ps1`: `node --test tests/node/outside-contributions.test.mjs` passes, whose cases drive `tools/outside-contributions.mjs` with a stand-in `gh`:
  - It takes each repository's policy from the `contributions` answer in its `.copier-answers.yml`, LF or CRLF, quoted or with a comment and in Copier's exact case only, or from its `contribution-policy` property when it has no answers file
  - It reports only `open` repositories, with one line for every other giving its policy or why it has none
  - It leaves out archived repositories and forks, the pull requests of owners, members, collaborators and bots and those opened before the period
  - It counts the outside pull requests opened, merged, closed without merging and open
  - It takes the median time to a maintainer's first comment or review, not the author's or a bot's
  - It counts those with none
  - It names the authors with two or more merged
  - It gives the open good first issues, pull requests aside, with the oldest one's age
  - It reads every page of a list and stops reading pull requests at the first page that ends before the period
  - It reports a failed read, an answer that is not JSON or not a list and an answers file without base64 text as not readable with the reason
  - It returns 1 for bad arguments, when `gh` isn't signed in or when the organization's repositories can't be listed
  - **For:** Always
