# `tests/Test-ClaimReplies.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ClaimReplies.ps1`: `node --test tests/node/answer-claim.test.mjs` passes, whose cases drive `template/.template/answer-claim.mjs` with a stand-in `fetch`:
  - An outsider's first claim gets one answer, the reply word for word with the author's marker and no assignment
  - A second claim by the same author on the same issue, in any case of the login, gets none, while another author's answer or a marker a person posted doesn't stop one
  - Each claim phrase takes a claim of its own and a near miss takes none
  - A comment over 200 characters, with a code block or a link, or that claims nothing, a claim on a pull request, and a member's, owner's, collaborator's, contributor's or bot's claim get none, with no read
  - Every page of comments is read, an issue with more than 3000 comments is left unanswered, and a failed read, an answer that is not JSON or not a list and a refused post throw
  - The reply is the one text block under "Answering a Claim", with fences tracked so a heading inside a fenced sample neither starts nor ends a section, and a missing heading, two blocks, an open or empty block are refused
  - Run as the workflow runs it against a local stand-in:
    - the script posts and exits 0
    - it answers nothing on a pull request or when `IS_PULL_REQUEST` is missing or garbled
    - it exits 1 posting nothing when the read fails or `docs/replies.md` is missing or has no claim reply
  - **For:** Always
