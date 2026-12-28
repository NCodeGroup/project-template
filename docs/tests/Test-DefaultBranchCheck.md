# `tests/Test-DefaultBranchCheck.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-DefaultBranchCheck.ps1`: `node --test tests/node/check-default-branch.test.mjs` passes, whose cases run `template/.template/check-default-branch.mjs` with stand-ins for `git` and `gh`, and call its reader of workflow triggers, `judgePush`, with workflow texts, branches and paths:
  - A commit whose runs all passed, with `success`, `skipped` or `neutral`, prints `state=runs` and `commit=<id>` and exits 0
  - Each failed conclusion, `failure`, `timed_out`, `startup_failure`, `cancelled` and `action_required`, prints a `failed=` line with the run's URL, path and attempt and `state=stopped`, and exits 21
  - A Dependabot update job is left out of every list, and a failed one is named once on a `dependabot=` line, also when two pages list it
  - A run of each event Stop the Line leaves out gets no line and is no run that counts
  - A failed run is superseded only by a run of the same path with a higher `run_number` that completed with `success`
  - A push run cancelled before any of its jobs started prints a `superseded=` line, and stops nothing, once a run of its workflow with a higher `run_number`, itself not cancelled, is on a later commit of the default branch, on whichever later commit that is; every other cancelled run keeps its `failed=` line, also when the only later run is of an event Stop the Line leaves out
  - A failed or unexpected read of a cancelled run's jobs, of the later commits or of their runs leaves the run failed and names the call on an `error=` line
  - A run that hasn't completed prints a `running=` line with its status and `state=waits`, and exits 20
  - With no run that counts, the commit waits until two hours after its committer date, checked a minute either side
  - A workflow that watches the commit, a `.yml` or `.yaml` file in `.github/workflows/` that GitHub lists as active and whose `push` trigger takes the commit, and has no run on it prints a `waiting=` line and `state=waits` until two hours after the commit's committer date, and a `missing=` line and `state=stopped` from then on, checked a minute either side
  - A workflow with a run on the commit, whatever its event, isn't read, and one whose only run is of an event Stop the Line leaves out is; an inactive workflow, one GitHub doesn't list, one with only a `tags` filter, one with no `push` event and one whose path filter skips the push don't watch the commit
  - A workflow with no run on the commit whose trigger the reader can't read prints an `unreadable=` line with the reason, and holds the line with `state=waits` until two hours after the committer date, then stops it
  - The changed paths and the count of commits run from `<commit>~<k>` after a rebase merge of a pull request of `<k>` commits, 2 or more, and from `<commit>^1` after a merge commit, a squash merge, a pull request of one commit, or when the history is too short to hold its first commit; a root commit is judged over every file in it, as one commit
  - It reads a second page of runs, of workflows and of a commit's pull requests when the first holds 100, and no page after one that holds fewer
  - In a clone without `refs/remotes/origin/HEAD`, with or without a commit given, it takes the default branch from what `git ls-remote --symref origin HEAD` names, and a remote that names none, or can't be read, answers nothing
  - It reads the lines `git` prints, and a workflow file, with CRLF line endings
  - A failed `git fetch`, a failed or unexpected read of the default branch, its newest commit, its committer date or a page of runs, and a `gh` that can't start each answer nothing: `state=stopped`, an `error=` line that names the call, and none of that call's lines
  - A failed or unexpected read of the workflow files, a page of workflows, the commit's parents, a page of a commit's pull requests, a pull request's count of commits, its first commit, the diff, the count of commits or a workflow file answers nothing too, and keeps the lines of the reads before it
  - A failed call that prints nothing on standard error, or only blank lines, names its exit code on its `error=` line, `exited <code>`
  - A call to `git` or `gh` that runs past its timeout, two minutes unless the caller gives a shorter one, is stopped and fails with an error that names the call and says it timed out
  - Given a commit of 40 hexadecimal digits, in either case, it checks that commit; any other argument exits 2 with the usage and no `state=` line
  - A field that holds a tab, a carriage return or a line feed, or starts with `"`, is written as a JSON string, and each key's lines are sorted by their first field
  - `compilePattern` reads a filter pattern as GitHub's filter pattern cheat sheet does, `*`, `**`, `**/`, `?`, `+`, `[...]`, `\` and a leading `!`, each checked with a name just inside and just outside it, and calls a pattern it can't read unreadable, with the reason
  - In a filter, the last pattern that matches decides; a `!` pattern in a `-ignore` filter, only `!` patterns in another, and a pattern the matcher can't read are unreadable
  - `readPushTrigger` reads `push` as a word, a flow list item, a block list item or a key, plain or quoted, and each filter as a flow list on its line or a block list at its indentation or deeper, ignoring comments, blank lines and a byte order mark, in LF or CRLF lines; a workflow with no `push` event gives `null`, whatever another event's value holds
  - Each form outside ADR-0917's subset of YAML is unreadable, naming its line and the reason: a missing or second `on` key, a second `push`, another key under `push`, a filter beside its `-ignore` form, a filter that isn't a list or is empty, an anchor, an alias, a tag, a merge key, a block scalar, a flow map, a flow list that spans lines, a backslash in a double-quoted scalar and a tab
  - `judgePush` judges each branch and path filter with a branch or path just inside and just outside it, skips a branch push for a trigger with only `tags` or `tags-ignore`, skips a push that changed no file for a path filter, takes a push only when its branch and path filters both pass it, and reads CRLF text as LF text
  - `judgePush` judges a push of 1,000 commits by its path filters and passes one of 1,001, judges 3,000 changed files and answers `unreadable` for 3,001, answers `unreadable` with the reader's reason for a trigger it can't read, and throws a `TypeError` for an argument of the wrong shape
  - Every workflow the template ships, read with its Jinja tag lines removed and its default branch as `main`, and every workflow this repository runs read as `takes` or `skips` for a push to `main`, never `unreadable`, and the ones that take a push of `README.md` are named
  - **For:** Always
