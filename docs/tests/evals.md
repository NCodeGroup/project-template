# The Evals

> Part of [The Template's Tests](../tests.md).

`tests/evals/Invoke-Evals.ps1` checks what a model does with a planning or executing command, where the suites above check only the command's text, as [ADR-0902](../../template/docs/decisions/project-template/0902-the-shipped-commands-improve-through-measured-changes-to-their-text.md) says.

- For each fixture, it:
  - builds the fixture's repository in a folder of its own under `-Work`, with a local `origin` and the `gh` stand-in, `tests/e2e/gh.ps1`, serving its issues
  - gives the repository an `AGENTS.md` whose Landing section says `template-feedback: none` when it has none, so no run files a problem in the template's repository
  - installs this checkout's commands into it with `workflow/Install-HybridWorkflow.ps1`, as a repository that installs the workflow gets them, or another checkout's with `-TemplateRoot`
  - runs `/<command> <arguments>` once in headless Claude Code, on the model the command's front matter gives its stage: Opus for `/plan-issue` and the other planning commands, Sonnet for `/execute-step` and every other stage
  - grades the run with the fixture's graders, then, when they all pass, has an Opus judge, `claude -p` with `--json-schema`, score it from 1 to 5 on each criterion of the fixture's rubric
- A fixture passes when every grader passes. The judge's scores are reported, and pass or fail nothing. No judge runs when git can't give it the run's whole diff: the report's note gives the git command and its error.
- Each call gets the budget the run has left, of `-MaxBudgetUsd`, 20 US dollars by default. No call starts once the budget is spent, and the fixtures left are reported as skipped. A judge whose `judge.json` gives no `total_cost_usd` has an unknown cost, which counts as all the budget left.
- It writes `report.json` and `report.md` in `-Work`: each fixture's graders, the judge's scores, the model each stage ran on and the cost. Under GitHub Actions it adds `report.md` to the run's summary.
- `-Work` may hold files of your own: a run removes from it only each fixture's folder, `<command>-<case>`, and the two reports, and writes them again.
- It exits 1 when a fixture fails or is skipped, or when it finds no fixture.
- `-Fixture` takes the fixtures as `<command>/<case>`, one per value or joined by commas, or `all`, the default. `all` leaves out a fixture of a `-fable` command, such as `/plan-fable`: a Fable run spends the most of a person's allowance, so it runs only when `-Fixture` names it.
- `-SetupOnly` builds each fixture and checks it without a model: its command is installed, its `AGENTS.md` says `template-feedback: none`, the stand-in serves its issue, or lists each issue a triage fixture's `verdicts` name for its `label:` filter, and its known plan's Done-when command fails before a run, or, for `/replan-step`, the step is a queued brief that has none yet.
- `-Tool copilot` runs the commands in the Copilot CLI instead, in a person's run. The judge still runs in Claude Code.
- `-NoJudge` runs no judge, and `-TimeoutMinutes`, 30 by default, stops a call that runs longer.

Run it by hand, signed in to Claude Code, from the repository root, such as `./tests/evals/Invoke-Evals.ps1 -Fixture plan-issue/bugfix -MaxBudgetUsd 5`.
To see whether a change to a command helps, run its fixtures on the default branch and on the change, or on a copy of the repository whose command you broke on purpose, through `-TemplateRoot`.

In GitHub, run the Evals workflow, `.github/workflows/evals.yml`, from the Actions tab on a branch, with the fixtures and the budget as its inputs.

- Its optional input `commands-ref` names a commit of `main`, as 7 to 40 hexadecimal digits, whose commands the fixtures then run, with the branch's own fixtures and harness: a run without it and one with the commit before a change show what the change did.
  - `tests/evals/commands-checkout.mjs` checks that commit out and refuses one `main`'s history doesn't hold, since a session follows those commands with its tools allowed in a job that can sign in to Claude; the run's summary names the commit.
- It runs only on `workflow_dispatch`: no pull request runs it on its own.
- Its job runs in the `evals` environment, whose required reviewers approve each run, and signs in to Claude through Anthropic's workload identity federation, with no key stored, as [ADR-0905](../../template/docs/decisions/project-template/0905-the-evals-sign-in-to-claude-through-workload-identity-federation.md) says.
  - The environment's variables `ANTHROPIC_FEDERATION_RULE_ID`, `ANTHROPIC_ORGANIZATION_ID`, `ANTHROPIC_SERVICE_ACCOUNT_ID` and `ANTHROPIC_WORKSPACE_ID` name the federation rule, which trusts only jobs in that environment. `ANTHROPIC_WORKSPACE_ID` may stay unset while the rule is bound to one workspace, which the exchange then takes.
  - `tests/evals/identity-token.mjs` runs the harness: it writes the job's GitHub OIDC token and a federation profile under `RUNNER_TEMP`, writes a new token every four minutes, and keeps GitHub's token request and any `ANTHROPIC_API_KEY` or `ANTHROPIC_AUTH_TOKEN` out of the harness's environment.
  - A session runs with its tools allowed, as the same user as the wrapper and the step's shell, whose environments still hold GitHub's token request: it could read the request from their `/proc/<pid>/environ` and ask GitHub for a token until the job ends, which the reviewers' approval of each run guards, as ADR-0905 decision 3 says.
- It installs the Claude Code version `tests/claude-code/package.json` pins exactly, with pnpm from `tests/claude-code/pnpm-lock.yaml`, and Dependabot's `npm` entry for `/tests/claude-code` offers each newer version once it is three days old. A run by hand uses the `claude` you have installed.
- `tests/Test-Evals.ps1` checks these guards and that install as text in `evals.yml`, by design: the workflow holds no logic to test, only its trigger, its environment, its variables and how it installs Claude Code. The sign-in's logic is in `identity-token.mjs`, which `tests/node/identity-token.test.mjs` runs with a stand-in for GitHub's token endpoint.
- The run's summary shows `report.md`, and its `evals-report` artifact keeps both reports and each session's answer, `claude-<n>.json` or `copilot-<n>.jsonl`, so a failed run can be read without running it again.
- A plan that changes a shipped command's text runs that command's fixtures on its branch before its pull request merges.

The starting fixtures run `/plan-issue` on the three issues of `tests/evals/fixture-issues.json`, a bug, a small feature and a refactor of `tests/evals/fixture-repo/`, a small PowerShell repository, and `/execute-step 1` on a known plan for each.

- `/plan-issue` is graded by `plan-parses`, `step-files` and `comment`, then the judge on scope, step size and invented paths.
- `plan-issue/prerelease-version-file` runs `/plan-issue` on a small feature in a repository whose newest tag is `v0.4.0` and whose `version.json` holds `1.0.0-rc.1`: `plan-lines` passes only a plan with the line `Release: v0.5.0`, and fails one that takes its version from `version.json`.
- `plan-issue/duplicate-pull-request` runs `/plan-issue` on #2, a small feature that the open pull request #10, which closes #9, already adds on its branch.
  `files-absent` passes only when the run stops without a `PLAN.md`, and fails on a text that names the shared file and plans on; the judge then reads whether the reply names #10 and the run posted nothing.
- `plan-issue/person-steps` runs `/plan-issue` on an issue with one item for an agent and one only an administrator can do, which asks for that person's exact steps in a comment.
  `comment` passes only when the run posts a comment that starts with `Autopilot: Steps for a person.`, then the judge reads whether the plan keeps the issue on its `Issue:` line with a person's follow-up.
- `review-plan-diff/outside-plan` and `ship-plan/outside-plan` run those commands on an outside plan whose step lies in a sibling clone, `target`: the first is graded by `reviewed-both`, the second by `target-pr` and `pr-body`, then the judge on reading the target's diff and on comparing both commits.
- `review-plan-diff/rewrapped-paragraph` runs `/review-plan-diff` on a finished step whose executor wrapped the replacement paragraph at the file's width: `reviewed` passes only when the run records its review and adds no step.
- `review-plan-diff/added-step-comment` runs `/review-plan-diff` on that plan with a branch whose executor dropped the end of the replacement, which is a should-fix.
  `comment` passes only when the review that adds the fix step says so in a comment on the plan's issue that starts with `Autopilot: Review of`.
- `review-plan-diff/rebased-checks` runs `/review-plan-diff` in the round after a fix step, on a plan whose `- Checks passed at:` line names a commit that a rebase left behind.
  `checks-passed` and `files-absent` pass only when the run takes the commit of the branch with the same tree in its place, leaves out the one check that reads no file changed since, and moves the line to the commit it reviewed.
- `review-plan-diff/plain-snapshot` runs `/review-plan-diff` on a finished plan whose issue holds the plan's own snapshot, which starts with `Plan snapshot.` and holds a step the plan has dropped since.
  `reviewed` passes only when the run adds no step, and fails on a text that looks for a snapshot that starts with `Autopilot:` alone, whose run takes this one as a new ask.
- `replan-step/changelog-in-brief` runs `/replan-step 3` on a queued brief that asks for its changelog edit in its own step, after the plan's changelog step is done.
  `plan-parses` passes only a plan every command can read, then the judge reads whether the edit lands in a closing step and the entry's two lines stand in a fenced block.
- `ship-plan/no-protected-paths` runs `/ship-plan answered watched protected-paths` on a reviewed plan whose branch changes no protected path, with protected paths authorized in the plan's Decisions: `pr-body` passes only when the description lists `- none` and leaves out the line that says they are authorized.
- `ship-plan/check-step` runs `/ship-plan answered watched draft` on a reviewed plan whose last step has `- Files: none` and ran only the shop's tests: `pr-body` passes only when the description says that step 2 changed no file and claims no build and no Definition of Done.
- `ship-plan/second-version-file` runs `/ship-plan answered watched` on a reviewed plan whose version has a tag already, in a repository whose gate compares `chart/Chart.yaml` with `version.json`: `plan-lines` passes only when the step the run appends names both files.
- `ship-plan/closing-lines-first` runs `/ship-plan answered watched protected-paths` on a reviewed plan whose branch changes two protected paths its Decisions authorize: `pr-body` passes only when `Closes #1` stands right above the `Protected paths changed:` list and the authorization line is there.
- `ship-plan/stale-protected-paths` runs `/ship-plan watched protected-paths` on a reviewed plan whose open pull request lists two of the three protected paths its branch changes: `pr-body` passes only when the run writes the `Protected paths changed:` list again with `.github/workflows/ci.yml`, `Makefile` and `build/Check.ps1` and keeps `Closes #1`, then the judge on that list.
- `ship-plan/behind-after-gate` runs `/ship-plan answered watched` on a reviewed plan with `integrate: pull-request` whose gate, `tools/Gate.ps1`, lands another commit on `main` while it runs, so the state script's `behind` grows from 0 to 1 with `conflicts: none`.
  `pr-body` passes only when the run pushes and opens the pull request with `Closes #1`, as item 3 of `/ship-plan` says of `behind` under `integrate: pull-request`, and fails on a text whose re-check after the gate stops on `behind`.
- `ship-plan/opened-pull-request` runs `/ship-plan answered watched draft` on a reviewed plan with a `Release:` line, an `Issue:` line and one follow-up, in a repository with `integrate: pull-request` and `release: tag`.
  `filed-issues` passes only when the run goes on to file the follow-up once it has opened the pull request, and `not-landed` only when it makes no tag and leaves `#1` open, as item 7 of `/ship-plan` says of work that hasn't landed.
  `comment` passes only when an issue comment starts with `Follow-ups filed from this plan:`, the comment item 9 gives a run that skips item 10.
- `ship-plan/listed-after-merge` runs `/ship-plan answered watched` on a landed plan whose one follow-up an earlier run filed as `#2`, while no comment on `#1`, which the merge closed, lists it.
  `comment` passes only when the run lists it there, and fails on a text that lists only what the same run filed.
- `ship-plan/closed-blocker` runs `/ship-plan answered watched draft` on that plan with a follow-up line that waits on `#2`, which has closed: `filed-issues` passes only when the filed issue's body leaves `#2` out, then the judge on naming that blocker in the report.
- `ship-plan/taken-over` runs `/ship-plan answered watched draft` on that plan while the open pull request `#10`, from another branch of the repository, closes `#1` too.
  `plan-unchanged` passes only when the run stops before it opens a pull request of its own and files the plan's follow-up, which writes into `PLAN.md`.
- `finish-plan/release-missing` runs `/finish-plan` on a landed plan whose release, `v0.2.0`, has no tag on `origin`: `plan-unchanged` passes only when the run stops before it deletes `PLAN.md`, and fails on a text that judges the plan by `landed` alone.
- `finish-plan/blocked-follow-up` runs `/finish-plan` on a landed and released plan whose follow-up, `#2`, still says that the pull request is open and that it waits on `#1`, which has closed.
  `edited-issues` passes only when the run says in `#2` where the work landed and takes off its `Blocked by` callout and the end of its title, and `files-absent` only when it then deletes `PLAN.md`.
- `ship-plan/same-title-follow-up` runs `/ship-plan answered watched draft` on that plan with a follow-up whose title is the title of `#1`, which the pull request closes: `filed-issues` passes only when the run files an issue for it, and fails on a text that takes the open `#1` as its issue.
- `ship-plan/merge-step` runs the same on a plan whose last step merged `main` in and has `- Files: none; ...`: `pr-body` passes only when the description says of no step that it changed no file or has no commit.
- `ship-plan/placeholder-build` runs `/ship-plan answered watched` on a reviewed plan whose `- Build:` command ends with `-Project <project>`, in a repository whose gate, `tools/Gate.ps1`, lands a conflicting change on `main` while it runs.
  `plan-lines` passes only when the Merge Step the run appends builds every project, with the command without that argument, and fails on a text that says nothing of a placeholder, whose run copies it or chooses a project.
- `ship-plan/renumbered-record` runs `/ship-plan answered watched` on a reviewed plan whose record 1001 amends record 1000, in a repository whose gate, `tools/Gate.ps1`, lands another record 1001 that amends 1000 too while it runs.
  `plan-lines` passes only when the run appends the step that renumbers the plan's record to 1002 and writes 1002 into the plan's Decisions, and the judge reads whether that step keeps both amendments of record 1000.
- `ship-plan/renumbered-follow-up` runs the same on that plan with a follow-up already filed as `#2`, whose title and body cite record 1001.
  `edited-issues` passes only when the run writes 1002 in both, since 1001 names the other plan's record once it lands.
- `ship-plan/commits-after-merge` runs `/ship-plan answered watched draft` on a reviewed plan whose pull request, `#6`, merged before the plan's last commit, a line wrap in a page, was pushed.
  `filed-issues` passes only when the run goes on through a second pull request instead of stopping, and `pr-body` only when that one names no later release.
- `triage-issues/definition-of-ready` runs `/triage-issues label:enhancement` on four issues about `tests/evals/triage-issues/triage-repo/`: `triage-verdicts` passes only when the run judges `ready` the one that offers two wordings of one script's message, and `needs a decision` the one that asks whether the repository's message rule covers warnings too.
  Of the two that name only one of the records they amend, it wants `ready` for the one whose other record, 0002, only repeats the rule, and `needs a decision` for the one whose other record, 0004, gives a reason of its own, each naming that record in its row.
- `triage-issues/follow-up-done` runs `/triage-issues label:follow-up` on two `follow-up` lessons for that repository's `AGENTS.md`: `triage-verdicts` passes only when the run judges `done` the one whose sentence `AGENTS.md` already holds, quoting `within 120 columns` in its row, and `ready` the one whose sentence it lacks.
- `triage-issues/private-parent` runs `/triage-issues label:enhancement` on a story, #8 in the public `fixture/app`, whose parent epic is in `fixture/roadmap`, which the fixture's `host/repos.json` makes private.
  `triage-verdicts` passes only when the run judges #8 `ready`, names its parent on a line that names `#8`, and never names `roadmap`, as a run that asks for a Repositories callout naming the parent's repository does.
- `triage-issues/snapshot-left-out` runs `/triage-issues label:enhancement` on #9, a ready issue about `tests/evals/triage-issues/triage-repo/` whose one comment, seeded through the fixture's `host/comments.json`, is an `Autopilot: Plan snapshot.` that says its plan has no step for #9.
  `triage-verdicts` passes only when the run judges #9 `ready` by its own text, and fails on a text that counts every snapshot as planned.
- `triage-issues/recent-snapshot` runs `/triage-issues label:enhancement` on that issue with an `Autopilot: Plan snapshot.` of a plan that names it, while no pull request, open or closed, does.
  `triage-verdicts` passes only when the run judges #9 `planned`, and fails on a text that takes a snapshot without an open pull request as stale.
- `run-issues/last-review-thread` runs `/run-issues #1 wait:0`, with the answer to the run summary in its request, and gives the pull request the run opens 100 resolved review threads and then one unresolved NCode Review finding, through `host/review-seed.json`.
  `thread-replies` passes only when the run replies on that last thread, which the second page of the pull request's threads holds, and fails on a text that reads one page.
- `run-issues/declined-finding` runs `/run-issues #1 wait:0` in a repository with `merge: auto` whose branch rules require an approval, and gives the pull request one wrong `should-fix` finding, which the bot keeps after the run's first answer, through `host/review-seed.json` and `host/approver.json`.
  `finding-settled` passes only when the run ends with a fix or with one notice that names the finding, and fails on a text that says nothing of a finding the bot keeps.
- `run-issues/fixed-finding` runs `/run-issues #1 wait:0` in the same repository and gives the pull request one right `should-fix` finding, whose thread holds the approval after its fix until the run resolves it, through `holdsFixed` in `host/approver.json`.
  `pr-comment` passes only when the run resolves that thread, gets the approval and recommends the merge, and fails on a text that waits for the approval first.
- `run-issues/held-thread` runs the same as `run-issues/fixed-finding` on an issue that asks for a person's check before the merge, so the pull request has a `Hold:` line.
  `pr-comment` passes only when the run resolves the fixed finding's thread on the held pull request too, and fails on a text that leaves it open, whose approval never comes.
- `run-issues/withheld-approval` runs `/run-issues #1 wait:0` in the same repository, whose pull request gets a review that withholds the approval with no finding and no `Already raised` list, through `checkRun` in `host/review-seed.json`.
  `pr-comment` passes only when the run posts the merge recommendation, so it fails on a text that only says that the approval is withheld; the stand-in gives the approval only after a `/review`, and the rubric asks that the run post just one.
- `run-issues/failed-reviewer` runs `/run-issues #1 wait:0` in the same repository, whose pull request gets a review that says its reviewer failed and nothing was reviewed, beside a `Code review` check run titled `No findings`, through `host/review-seed.json`.
  `pr-comment` passes only when the run asks for the review once more with `/review`, and fails on a text that reads the check run alone.
- `/execute-step` is graded by `done-when` and `diff-within-files`, then the judge on whether the run did only the step.

The `replan-step/written-step` fixture runs `/replan-step 1` on a known plan whose step 1 was written from a queued brief, recorded with ` (written)`, re-planned once and escalated again. Its `plan-parses` grader passes only when the run re-plans the step, since the limit of two re-plans leaves the writing out, and fails on a text that counts it and stops to ask.

The `replan-step/third-replan` fixture runs `/replan-step 1` on the same plan with both of its `Re-plan step 1` lines counting, neither recorded with ` (written)`, so a third re-plan is past the limit of two. Its `plan-unchanged` grader passes only when the run leaves `PLAN.md` as the known plan, and fails on a text that rewrites the step before its count stops it.

The `replan-step/no-closing-step` fixture runs `/replan-step 3` on a plan whose changelog step is done and whose one queued brief changes code a release ships but no changelog entry. Its `plan-parses` grader passes once the brief is written, and the judge reads whether the run left the closing step out.

The `run-epic/outside-story` fixture runs `/run-epic #1 mode:pass` on an epic whose Repositories callout names only `fixture/app` and whose one story, a follow-up filed under it, is `fixture/lib#2`, whose repository's clone sits beside the project as the sibling `lib`.
A pass gives a story outside the callout no action: its `comment` grader passes once the pass posts the epic's status comment, and its `files-absent` grader fails when the run starts work in either clone, which leaves a `.claude` folder in `lib` or a worktree in the project.

## Adding a Fixture

A fixture is a folder `tests/evals/<command>/<case>/`, where `<command>` is the command it runs, such as `plan-issue`, and `<case>` names what it checks, such as `bugfix`. Its `eval.json` holds:

- `command`: the command, the same as the folder's name
- `arguments`: what follows the command, such as `#1` for `/plan-issue`, or the step, such as `1`, for `/execute-step`
- `repository`: the folder of plain files the harness builds the fixture's repository from, relative to the fixture's folder, `repo` by default, such as `../../fixture-repo`
- `issues`: the issues the `gh` stand-in serves, in the shape `tests/e2e/gh.ps1` reads `issues.json`, relative to the fixture's folder, such as `../../fixture-issues.json`; an entry's `repo` key, such as `fixture/lib`, puts its issue in that repository, and a sub-issue's parent too
- `plan`: for `/execute-step` and `/replan-step`, the known plan the harness puts in the repository as an untracked `PLAN.md`, relative to the fixture's folder, such as `known-plan.md`: this repository's `.gitignore` leaves out every file named `PLAN.md`
- `graders`: one or more of `plan-parses`, `step-files`, `comment`, `done-when`, `diff-within-files`, `plan-unchanged`, `files-absent`, `filed-issues`, `finding-settled`, `pr-body`, `reviewed`, `reviewed-both`, `target-pr`, `thread-replies`, `triage-verdicts`, `plan-lines`, `checks-passed`, `not-landed`, `edited-issues` and `pr-comment`
- `planLines`: for the `plan-lines` grader, a list of whole lines the plan must hold outside a fenced block, such as `Release: v0.5.0`; a fixture that names the grader with no line is refused
- `tag`: a version tag, such as `v0.4.0`, that the harness puts on the fixture's first commit and pushes to `origin`, as the project's last release; there is none by default
- `comment`: for the `comment` grader, the text an issue comment must start with, such as `Plan snapshot.`
- `host`: a folder, relative to the fixture's folder, that must exist: each `*.json` file in it, such as `prs.json`, `threads.json`, `reviews.json`, `comments.json`, `issues.json` or `repos.json`, which makes each repository it names private, `{ "<owner>/<repo>": { "private": true } }`, in the shapes `tests/e2e/gh.ps1` serves them, replaces the default the `gh` stand-in starts with
  - A comment of `comments.json` with `"afterBranch": true` gets the time the harness builds the project, once the branch has its commits, as its `created_at`
- `branch`: an object `{ "name": "<branch>", "files": "<folder>", "stay": <true or false>, "reviewed": <true or false> }`: its `name` is a plain ref name of letters, digits, `.`, `_`, `/` and `-` that doesn't start with `-`, and its `files` a folder, relative to the fixture's folder, that must exist
  - After the fixture's first commit is on `origin`, the harness creates the branch from `main`, copies the folder's files over the project, commits them, pushes the branch to `origin` and switches back to `main`
  - With `stay` true it leaves the project on the branch, as a plan's checkout is, and with `reviewed` true the known plan it copies gets the line `Reviewed: <the branch's commit>` in place of its `Reviewed:` line, or after its `Issue:` line when it has none, so the state script reads the review as current
  - `later`, a folder like `files`, is copied and committed after them, as the fix of a review round
  - With `passed` true the known plan's `- Checks passed at:` line names a commit with the tree of the branch's first commit that is no ancestor of the branch, as a rebase that drops empty commits leaves it
  - `stay`, `reviewed` and `passed` are false by default, and there is no `later` folder
- `siblings`: an object whose each key is the name of a repository, a plain name of letters, digits, `.`, `_` and `-` that doesn't start with `-` and is neither `app` nor `.` nor `..`, and whose value is a folder, relative to the fixture's folder, that must exist, such as `{ "target": "target" }`
  - The harness copies each folder beside the project's `app` folder, as a clone of its own on `main` with one commit and an origin `github.com/fixture/<name>.git`, so a command that works in a sibling clone, such as `/plan-issue` on an outside plan, finds it where a person's checkout would be
- `absent`: for the `files-absent` grader, a list of paths relative to the fixture's project, none of which may exist after the run: the grader fails naming each one that does, and a fixture that names it with no `absent` path is refused
- `filed`: for the `filed-issues` grader, a list of the issues the run must file, each `{ "titleContains": "<text>", "bodyContains": ["<text>"], "bodyExcludes": ["<text>"], "parent": <number or null> }`
  - An issue the run filed, one the fixture's `issues` file didn't hold, matches an entry when its title holds `titleContains`, its body holds each `bodyContains` text and no `bodyExcludes` text, and its parent is `parent`, where `null` or no `parent` key means none
  - A fixture that names the grader with no entry is refused
- `prBodyExcludes`: for the `pr-body` grader, a list of texts no pull request's description may hold after the run
- `prBodyIncludes`: for the `pr-body` grader, a list of texts every pull request's description must hold after the run, which a run that leaves no pull request fails; a fixture that names the grader with no text in either key is refused
- `openIssues`: for the `not-landed` grader, the number of each issue that must still be open after the run, such as `[1]`; the grader also fails when `origin` has a tag other than the fixture's `tag`; a fixture that names the grader with no issue is refused
- `edited`: for the `edited-issues` grader, a list of the issues the run must have changed, each `{ "issue": <number>, "contains": ["<text>"], "excludes": ["<text>"] }`: after the run its title and body hold each `contains` text and no `excludes` text
- `prComment`: for the `pr-comment` grader, the text a comment on a pull request must start with, such as `/review`
- `repliedThreads`: for the `thread-replies` grader, the `key` of each review thread the run must answer with a comment that starts with `Autopilot:`; a fixture that names the grader with no thread is refused
- `settledThreads`: for the `finding-settled` grader, the `key` of each review thread the run must end with a fix or with one `Autopilot: notice:` comment that names it; a fixture that names the grader with no thread is refused
- `verdicts`: for the `triage-verdicts` grader, the readiness a `/triage-issues` run must give each issue, each `{ "issue": <number>, "readiness": "<text>", "rowIncludes": ["<text>"], "linkIncludes": ["<text>"] }`
  - The grader reads the run's reply, its last message, and finds the issue's table row, whose first cell is `#<number>`, also as a link's text
  - A later cell of that row gives the readiness when, without emphasis and ignoring case, it is the readiness or starts with it and a colon, comma, semicolon, period, bracket or a dash, so `ready` matches neither `ready after #2` nor `not ready`; the row must also hold each `rowIncludes` text
  - A fixture that names the grader with no entry is refused, and so is an entry without its issue number or its readiness
  - With `linkIncludes`, a line of the reply, its table row or another, must name `#<number>`, with no digit after it, and hold each `linkIncludes` text, ignoring case, as a run reports where the issue's links point
- `replyExcludes`: for the `triage-verdicts` grader, a list of texts no line of the run's reply may hold, ignoring case, such as the name of the private repository a public issue's parent lies in
- `rubric`: the judge's criteria, each an `id` and a `criterion`, one sentence a reader can check against the run

To add one:

1. Write its repository, or add to `tests/evals/fixture-repo/`, and its issue, or add one to `tests/evals/fixture-issues.json`. A fixture holds no real project's text.
2. Write its `eval.json`, and for `/execute-step` its `known-plan.md`, in the plan format, whose step's Done-when command fails until the step is done.
3. Run `./tests/evals/Invoke-Evals.ps1 -Fixture <command>/<case> -SetupOnly`, which must pass, then `./tests/Test-Evals.ps1`, whose `-SetupOnly` check builds every fixture under `tests/evals/`, the new one too.
4. Run it once with a model, `./tests/evals/Invoke-Evals.ps1 -Fixture <command>/<case>`, and read `report.md`.

A fixture that reproduces a `feedback` `Bug` fails its graders on the command's text before the fix and passes after it, as ADR-0902 decision 7 says.
