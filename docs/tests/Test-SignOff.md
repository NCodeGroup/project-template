# `tests/Test-SignOff.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-SignOff.ps1`: `node --test tests/node/check-sign-off.test.mjs` passes, whose cases drive `template/.template/check-sign-off.mjs` with a stand-in `fetch`:
  - An outside contributor passes when every commit, a merge included, carries a `Signed-off-by:` line with its author's email, in any case, and fails otherwise, naming each commit, the Developer Certificate of Origin and `git rebase --signoff`
  - An owner, member, collaborator or bot passes with no read
  - Another author passes when a read of their permission finds write, maintain or admin, and a read that fails or names no permission fails
  - A read that fails to connect, times out, or answers 408, 429 or a 5xx is retried with growing delays, honoring Retry-After, up to four attempts and a four-minute budget, and a 403 is not; after the last attempt it fails with its reason
  - Every page is read, and 250 commits or more, a failed read or an answer that isn't a list fails, also when run as a script against a closed port
  - **For:** Always
