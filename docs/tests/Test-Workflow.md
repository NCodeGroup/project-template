# `tests/Test-Workflow.ps1`

> Part of [The Template's Tests](../tests.md).

`tests/Test-Workflow.ps1` makes these checks, on the workflow's text and its scripts, with no render.
Each check is under the first command it names, or under Every Command when it names none, and each section's checks are in name order: add a check at its place in that order, never at the end of the page ([ADR-0904](../../template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md)).

## Every Command

- a plan names a person's check before the merge on a `- Hold:` line, `ship-plan` writes it into the pull request's description and opens that one as a draft, no run lands such a pull request, and `run-epic` shows it as waiting on that check
  - **For:** Always
- A command reads an issue's body as UTF-8 on Windows before it saves it again
  - **For:** Always
- A command that reads a posted text back, or a description it saves again, reads it as UTF-8 on Windows
  - **For:** Always
- A plan snapshot's summary says `step` for a plan of one step and `steps` for any other
  - **For:** Always
- A planning command makes no `Plan:` commit when its task says so, as `address-feedback` asks of `plan-bugfix`, whose plan lands on a pull request's branch
  - **For:** Always
- A step gives its edits before the command it runs, in the plan format, `replan-step` and every executor
  - **For:** Always
- A step whose Done-when runs the project's own build, test or gate command may take as long as that command does, and one whose Done-when starts a browser or an emulator as long as its Change says; the plan names each under Gotchas
  - **For:** Always
- A template update's plan writes its changelog entries right before its gate, which stays last, and a plan with no entry to write has no changelog step
  - **For:** Always
- An issue that changes a template answer takes the template-update kind, a planner brings its branch up to date once more before its commit, and the bugfix, refactor and performance kinds cover a VSTest check, a defect in document text, a visible change and a cost only CI measures
  - **For:** Always
- Each command that defines a protected path counts a template's source, whose name ends in `.jinja`, as the file it renders (ADR-0933)
  - **For:** Always
- Each tool's planning commands create the plan's worktree, and the commands that execute, re-plan, review or finish a plan join it; no Copilot file uses Claude Code's worktree tools
  - **For:** Always
- Each table of a split Copilot skill's part cases in `tests/Test-Workflow.ps1` has a key for every part the skill's list names, and each table's check names a listed part the table lacks
  - **For:** Always
- Every command that files an issue passes its title from a file, never on the command line
  - **For:** Always
- Every `gh api` path that holds `{owner}` and `{repo}`, in the command sources, their copies in `template/`, the state script and the template rules, is quoted, so PowerShell passes it to `gh` whole
  - **For:** Always
- Every command attaches no repository to file a problem or lesson, lists an item whose repository the session can't reach without asking, and a `run-epic` worker lists it below its result's lines, a project's lesson only in that project's own repository (ADR-0941)
  - **For:** Always
- Every command that posts comments and replies from files includes `workflow/templates/_reply-check.md`, which reads each post back by its id and writes the file's text over it once when it differs
  - **For:** Always
- Every generated copy of each planning command and planner agent that holds the plan format holds `_epic-run-check.md` once, and `plan-issue.md` keeps no copy of its own: it reads the epic's `Autopilot: epic status` comment before it plans a sub-issue or sets up a worktree, and stops on an issue whose entry has a `started` that isn't `null`, unless its request or task says `/run-epic` started it
  - A failed read of the issue's parent or of the epic's comments, or a status comment whose block doesn't parse, stops it too
  - Each copy names that check before the item that creates its worktree, so a story a run holds gets no worktree
  - **For:** Always
- Every generated copy of each workflow command or agent whose text runs `gh pr`, `gh issue`, `gh release` or `gh api graphql` includes `workflow/templates/_github-rest.md`, the REST forms of those commands for a session that refuses GitHub's GraphQL API, with the review-thread route and the reply route
  - **For:** Always
- Every generated copy that passes a title to `gh api` takes it from a file, never on the command line, and the command it gives before the call leaves no line break after the title
  - **For:** Always
- Every helper function of `tests/Test-Workflow.ps1` is defined above its first check, so a check can call it wherever the check stands
  - **For:** Always
- Every planning command brings a plan branch that holds no commit of its own up to the default branch before it reads code, and again right before it writes `PLAN.md`
  - **For:** Always
- NCode Review Findings sorts a finding as protected by the files its fix would edit, not the path it names
  - **For:** Always
- No generated command, prompt, skill or agent switches or creates a branch in the main checkout
  - A part in a skill's `references/` folder, or in a Claude Code command's in `.claude/command-parts/`, counts as its skill's or command's text, so a switch its command may hold may stand in a part
  - **For:** Always
- No split skill or Claude Code command leaves the later items of a numbered list behind its part's pointer line
  - **For:** Always
- Stop the Line checks a merge commit's runs on that wait
  - It waits between those checks on `.template/watch-pull-requests.mjs --commit`, with no model turns, and in model turns only where the watcher can't run
  - **For:** Always
- The command scorecard, `tools/command-scorecard.mjs`, passes every case of `node --test tests/node/command-scorecard.test.mjs`, which drives it with a stand-in `gh`: it counts each plan pull request's signals by command and template version, keeps only what the project's own people wrote, and stops on a failed read, printing and writing no figure
  - **For:** Always
- The installer writes both variants for every tool; `New-PlanPrompt.ps1` composes a prompt; `Invoke-PlanSteps.ps1 -DryRun` parses the example plan
  - **For:** Always
- The installer stops on a skill part whose file the target repository's ignore rules match, naming it
  - **For:** Always
- The installer stops, naming `git check-ignore` and its exit code, when that command fails in a Git working tree, such as on an index Git can't read
  - **For:** Always
- The installer writes `.github/copilot/settings.json` in a repository, in LF line endings, with `-CliStageModel` as its `model` and `includeCoAuthoredBy` set to `false`, keeps every other setting an existing file holds, and stops, naming the file, on one that isn't valid JSON
  - **For:** Always
- The installer writes `check-default-branch.mjs` beside each `Get-PlanState.ps1` it writes, from `workflow/check-default-branch.mjs`, and fills `{{CHECK_SCRIPT}}` with that copy's path in each tool's copy; `Get-HybridPromptText` takes another path through `-CheckScript`, and the copies in `template/.template/` and `.template/` match the source
  - Its `-User` run, in a child `pwsh` whose `HOME` and `USERPROFILE` name a temporary home, writes every file in that home, the check beside `Get-PlanState.ps1` in `.claude/` and `.copilot/`, and commands that run `node "$HOME/.claude/check-default-branch.mjs"` or the `.copilot` one
  - It writes `watch-pull-requests.mjs` beside each `check-default-branch.mjs`, from its source, fills `{{WATCH_SCRIPT}}` with that copy's path, and the copies in `template/.template/` and `.template/` match the source
  - **For:** Always
- The installer writes the template version to `.template-version` at the repository root; `template/` and this repository's root have no installer-written copy
  - **For:** Always
- The part parser in `workflow/HybridWorkflow.psm1` stops on each malformed part token with its own message, passes a valid part, and lists two parts in the order they stand (ADR-0906)
  - It stops on a token not alone on its line, a part inside a part, a `{{/PART}}` that closes none, a part never closed, a name used twice, a name of the wrong shape, an empty case, and a part that is empty or starts or ends with a blank line
  - It reads a token line in a fenced code block as a token
  - **For:** Always
- The part token makes a part of the Copilot skill in a prompt that a `{{BODY:name|input}}` include brings and in a fragment, and a `{{PROMPT:name|input}}` include of a prompt keeps the part's text in place, as an agent does (ADR-0906)
  - **For:** Always
- `Get-MissingText`, which most checks here use, fails a check whose list of files is empty or unset, which would otherwise check nothing and pass
  - **For:** Always
- Every copy of `run-epic`, `run-issues`, `run-issues-all-in`, `replan-step`, `plan-issue`, `ship-plan` and `triage-issues` holds its rules on an outside plan's target, a prefixed snapshot, the issues a plan leaves out, the merge step's own edits, the re-plan's cut and an open pull request an issue waits for
  - **For:** Always
- `Join-HybridPart` in `workflow/HybridWorkflow.psm1` gives the text a split skill held before its split, each part back in place of the line in its entry that names it and the entry's note and list dropped (ADR-0907)
  - It gives a skill with no `references/` folder as it is, and stops, each with its own message, on an entry without the note on its parts, an empty list or one with no blank line after it, a part its entry names twice or nowhere, a file the list doesn't name and a listed part with no file
  - It does the same for a Claude Code command's file, whose parts are in `.claude/command-parts/<command>/`, at repository and at user scope, and stops on a list that names another folder (ADR-0953)
  - Each check that reads a Copilot skill's `SKILL.md` or a Claude Code command by its path, for a rule's text or for a text it must no longer hold, reads it through `Join-HybridPart`, so a text that stands in a part counts; a check that walks a folder reads each part as a file of its own
  - **For:** Always
- `plan-issue`'s Copilot skill keeps each kind's instructions in parts of their own, which its entry's list names with the case `when the kind of plan is <kind>`, widened only by `, or` and another case, so a run reads them for every plan of that kind (ADR-0906)
  - For each kind the issue-kinds table maps, `references/kind-<kind>.md`, or `kind-<kind>-1.md`, `kind-<kind>-2.md` and on for a kind too long for one part, joined in that order, open with the kind's heading and end with the kind's body as `plan-issue` includes it
  - Each kind the table names is a name of lowercase letters, digits and hyphens, so the check reads every kind there
  - In a copy of the skill, or of the table, with one fault each, it names a changed part, a dropped list line, a missing part file, a narrowed case, a table kind with a digit and one of another shape
  - It leaves the rest to other checks: a part file the entry's list doesn't name, or a listed part without a file, stops `Join-HybridPart`, and `tests/Test-Template.ps1`'s check that each split skill's parts, joined, are byte for byte the unsplit text catches a changed word or a dropped part
  - **For:** Always
- Each Copilot skill that holds the create or analyze worktree section reads the items that make a new worktree from its `references/new-worktree.md`, which its entry's list names with the case `when you set up the worktree` (ADR-0906)
  - Its items send a run to the paragraph **Set up the checkout** in `SKILL.md`, where the paragraph is
  - In a copy of a skill, it finds no fault in the copy as it is, and names a missing `new-worktree.md` and a list that doesn't name it, one fault to a copy
  - **For:** Always
- The plan format anchors a heading check, keeps a Files line whole, lets one mechanical edit name ten files, sends a request too big for a plan to an epic, says which build setting ships and where the gate runs last, shapes a step that changes a template answer, checks for another snapshot before posting, attaches a private epic's repository and starts its dry run from the plan's commit
  - **For:** Always
- The plan format and the changelog rules give a breaking change the project holds for a later bundled major no `Release:` line unless it releases that major, and still set `version.json` to that major
  - **For:** Always
- The plan format dry-runs a plan in a clone beside the main checkout, where a sibling repository resolves as a step finds it and a build that refuses the temp folder, such as MSBuild's, works as in the worktree
  - **For:** Always
- The plan format gives an outside plan no `Release:` line and no changelog step, posts its snapshot only on an issue in a repository of the plan's repository's owner, and has its pull request close only the target's issues
  - **For:** Always
- The plan format gives an outside plan's landing a `## Pull request to the target` section of its own, never a line of its Review checklist
  - **For:** Always
- The plan format has a Done-when for .NET tests that can skip read each result's outcome from a TRX file and require each one the step selects to have passed
  - **For:** Always
- The plan format has a Done-when match text with its case and bound an identifier on both sides, stops a planner on a build tool the machine lacks and never installs one unasked, takes a minor raise for a breaking change while the major version is 0, raises a new plan's version from the state script's `releasing` line, and names a changelog entry file with the day the plan is written
  - **For:** Always
- The plan format has a Done-when negate a match on a command's output with `-not`, never with `-notmatch`
  - **For:** Always
- The plan format has a step that changes part of a wrapped paragraph give the whole paragraph as its text to find and its replacement, rewrapped to the file's width
  - **For:** Always
- The plan format has a step that makes a file larger give the room left under the size limit the project's tests set, where they set one, and check that size in its Done-when
  - **For:** Always
- The plan format has an outside plan name its target on a `Target:` line, only once it is a plain `owner/repo`, commit its steps in the target's clone once every read shows it holds no other plan, on a branch of the plan's name, and name each step's files there
  - **For:** Always
- The plan format has each Done-when pass on its step's uncommitted work, keeps from a step any other line the step runner reads as a heading or a Done-when, and gives a text a step copies whole, or finds and replaces, in fenced blocks
  - **For:** Always
- The plan format has the last step pack where the gate doesn't, plan a secret scan's exception with the value that needs it, and run a command-only step by hand
  - **For:** Always
- The plan format keeps a Done-when from reading `PLAN.md`, whose step boxes the executor marks, and its dry run's copy has no `PLAN.md`
  - **For:** Always
- The plan format leaves a single quote in a Done-when to the executor, which runs the command unchanged from a `.ps1` file, and its dry run does the same
  - **For:** Always
- The plan format marks only a check that needs the physical device as a person's, never one an emulator can answer
  - **For:** Always
- The plan format names no issue of the `Issue:` line under `## Out of scope`, which would leave it open
  - **For:** Always
- The plan format searches the tests a second time for an old text with each apostrophe written twice, cites the comment limit GitHub's REST API enforces, and records an issue the plan completes that isn't a follow-up in a `Completes` decision, which the follow-up check judges
  - **For:** Always
- The plan format settles a Done-when's reads and time, a tool the project sets up, whole texts and their layout, a person's step, the dry run's set-up, which plans release, where the gate runs, follow-ups, shared steps, a long plan's snapshot and entry files
  - **For:** Always
- The plan format's backtick example for a Done-when, run as an executor runs it, exits 1 while the text is missing and 0 once it is there, and a Done-when that ends in a test that gives `True` or `False` ends with an exit
  - **For:** Always
- The plan format's dry run runs a Done-when from a new file in the temporary folder, under a name that doesn't exist there yet, such as `done-when-<a new GUID>.ps1`
  - **For:** Always
- The planning commands and `/run-issues` settle the hooks and the push branch in the main checkout before they create a worktree
  - **For:** Always
- The planning commands' worktree setup, in each tool, runs a Node.js project's install in the main checkout too when it has none, through `workflow/templates/_main-checkout-install.md`; Copilot's `/run-issues` allows that install there, the Node.js rules say why, and USAGE.md's troubleshooting names the fix
  - **For:** Always
- Under `merge: auto`, Land the Pull Request lands nothing while a secret scanning alert on the pull request's commits is open or a read of the security alerts failed
  - **For:** Always
- Watch the Pull Request reads a code scanning read's HTTP 404 as no alerts only when the same read without the pull request's merge ref fails with HTTP 404 too
  - **For:** Always
- `Invoke-PlanSteps.ps1` commits an outside plan's step in the target's clone beside the main checkout, staging only the files its Files line lists, with no commit in the plan's worktree, and stops on a changed file the step doesn't list, a clone on another branch or a `Target:` line that isn't a plain `owner/repo`
  - **For:** Always
- `Invoke-PlanSteps.ps1` keeps an outside plan's clone to the plan's work: it stops on a dirty clone even with `-AllowDirty`, on `-NoCommit` and on a missing clone, stages a listed file only when it changed and makes no commit for a step that lists no file
  - **For:** Always
- `Invoke-PlanSteps.ps1` commits an outside plan's step when its executor stages the work with `git rm` or `git mv`, stops on a rename whose old path the step doesn't list, and reads a Files path written with a backslash or a leading `./` as git lists it
  - **For:** Always
- `Invoke-PlanSteps.ps1` commits a step the planner completed in the outside plan's clone, saying in its summary row whether it did, and stops on a file the planner changed there that the step doesn't list
  - **For:** Always
- `Invoke-PlanSteps.ps1` stops an outside plan on a target folder that isn't a clone's root and on a clone with no `user.email`, and gives the `claude` re-planner `--add-dir <clone>`
  - **For:** Always
- `Invoke-PlanSteps.ps1` reads a non-ASCII file name in an outside plan's clone as UTF-8, whatever the console's encoding, and commits a step that lists it
  - **For:** Always
- `Invoke-PlanSteps.ps1` reads an outside plan with CRLF line endings, as `core.autocrlf` checks it out, as one with LF and commits its step the same way in the clone
  - **For:** Always
- `Invoke-PlanSteps.ps1` records a re-plan as an empty commit only when the state script exits 0 and reads no pull request, and otherwise as a line under the plan's Decisions, in a plan with LF or CRLF line endings, and then commits only a file the planner changed
  - **For:** Always
- `run-epic.md` and `run-epic-copilot.md` reach Claude Code and Copilot through `_run-epic-body.md`, whose text each generated copy holds
  - Each copy runs one pass over an epic, in this repository or another, from GitHub alone, with its bounds (the project's own authors, two stories in progress unless `parallel:<n>` raises it, five fix attempts, 24 hours without a pull request, the `autopilot: stop` label) and one status comment whose counts it checks before it trusts them
  - Every section of `run-issues`, `run-feedback` and `address-feedback` it follows by name is still there, and no Copilot copy names a Claude Code tool or a background sleep
  - Each copy works only in the repositories the epic's Repositories callout names and holds a story until its blocker's release is published, reading an image release's `image.json` and the registry listing of every image it records; only the Claude Code copies have the Cloud Sessions section, which hands each story's actions to a child session of its own
  - The Claude Code copies' Cloud Sessions section uses a repository the session already has attached, calls `add_repo` at most once for each in a pass, and tells a call that auto mode's safety check refused, giving the line that attaches its repository, apart from one that failed
  - The Claude Code copies start each worker with a request in words, which `create_session` accepts, and a worker acts once a message of its user's own in its session confirms the run
  - A blocked worker waits on that confirmation, which the pass asks for at once with the worker's session and the sentence to send; a `create_session` that starts no worker leaves the action to the pass; and ADR-0079 is in the decision index
  - Each copy asks once, before its first action, whether to run one pass or run on autopilot, unless `mode:pass` or `mode:autopilot` answers it; autopilot repeats the pass until the epic closes or every story left waits on a person; the Claude Code copies' check-in runs with `mode:pass`; and ADR-0088 is in the decision index
  - Each copy's status comment says `Line in <repository>: waits for runs.`, naming each run on the newest commit that hasn't completed, apart from a stopped line
  - Each copy runs its own clone's check, by its absolute path and after its own prelude, in each story repository's clone, never that repository's copy, so a repository on an older template version is still checked, and counts a clone it can't enter as a check that can't run (ADR-0919)
  - Each copy files no lesson issue in a repository whose Landing section says `follow-ups: none`, names that lesson in the retrospective, and files each issue with its own repository's `follow-ups` and `follow-up-label`
  - Each copy names a story's pull request on the epic as `<pr ref>`, which is `<story repo>#<pr>` for a story outside the epic's repository
  - Each copy gives a pull request in the merge queue the stage Queued and takes no Clean action on it, and takes it out of the queue when the line or the `autopilot: stop` label stops it
  - Each copy has `run-issues-all-in` tell `plan-issue` that `/run-epic` started the story, so `plan-issue` skips its check of the epic's status comment
  - Each copy reads the comments of a Ready story again right before it sets its `started`, and takes no action on a story whose `Plan snapshot.` comment shows another session planned it since the pass read it
  - **For:** Always
- `workflow/templates/_template-feedback.md` has a `Bug` it files say whether a fixture could reproduce it (ADR-0902)
  - **For:** Always
- `workflow/templates/_template-feedback.md` sends a lesson about a file the template owns where `template-feedback` sends a problem (ADR-0946)
  - **For:** Always

## `address-feedback`

- `address-feedback`'s Copilot skill reads Rules, Start, Plan, The Push Branch and Checkout from parts every run reads, and Resume from a part read when an earlier run on the pull request is still open, which its entry's list names with that case (ADR-0906)
  - **For:** Always
- `address-feedback` answers a review bot's finding that only asks a question, or asks for no change, `Autopilot: not changed` and then the answer, and Land the Pull Request resolves such a thread once the bot approves the head
  - **For:** Always
- `address-feedback` gives an item an earlier commit on the branch already fixed the verdict `fix` with no step, names that commit in its reply, and stops on a `fix` with no `PLAN.md` only when it needs a step
  - **For:** Always
- `address-feedback` reads every page of a pull request's comments, review summaries and review threads, instead of stopping past the first 100
  - **For:** Always
- `address-feedback` says that a pass never lands a pull request under `merge: auto`, and that `run-feedback` lands it between passes
  - **For:** Always
- `address-feedback` tells `plan-bugfix` to make no `Plan:` commit, and `plan-bugfix` plans a list of review items one step per fix, with a regression test first only for a change of behavior
  - **For:** Always
- `address-feedback`, and so each pass of `run-feedback`, brings a pull request's `Release:` line in step with the version its fixes gave the branch (ADR-0945)
  - **For:** Always
- address-feedback lifts its plan's length limit and its fetches, files the follow-ups a review names, and an `ask` that is a thread's last reply says how to get an option done
  - **For:** Always
- `review-plan-diff` compares an `address-feedback` run's plan with its `Start:` commit, which `address-feedback` hands it
  - **For:** Always

## `analyze-decision`

- Every executor keeps each prose line it adds or edits within the wrap width of the lines around it and rewraps a paragraph it edits; `analyze-decision` writes a record's Context as the forces that hold today; `decompose-issue` has a story's acceptance search for something it removes exclude each use the story keeps
  - **For:** Always

- `analyze-decision` changes the status line and index row of each of the repository's own records the new one supersedes or amends, and commits them with it
  - **For:** Always

- `analyze-decision` says, for a recommendation that needs more than one plan, that its record lands with the first plan, a design document holds the later decisions and an epic the later plans, as `docs/decisions/README.md` does
  - **For:** Always

## `best-practices`

- `best-practices` deletes the earlier reports, collects a .NET project's coverage with the command `build/dod.ps1` runs, then reads it with `.template/Test-Coverage.ps1 -Report artifacts/test-results`
  - **For:** Always

- `best-practices` counts only CodeQL's dismissed alerts for `static_analysis_fixed`, never a Scorecard alert, which is a posture check
  - **For:** Always

## `continue-plan`

- `continue-plan`'s Copilot skill reads its numbered steps from the part `steps`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always

## `decompose-issue`

- `decompose-issue` keeps the type of an issue that has a parent epic, makes it the split's first story and files the others under that parent
  - **For:** Always
- `decompose-issue`'s Copilot skill reads its steps from the parts `steps-1` and `steps-2`, which every run reads, and each section after them, from The Definition of Ready to Issue Links, and the REST forms each from a part of its own, which its entry's list names with the case a run reads it in (ADR-0906)
  - **For:** Always
- `_dependent-issues.md` has each generated copy of `decompose-issue`, `plan-issue`, `ship-plan` and `plan-template-update` say that a dependent issue which links a file its blocker's release adds takes that release first, in a `Take <repository> <version>` step, and links the file relatively, never at the other repository's default branch (ADR-0070)
  - **For:** Always
- `decompose-issue` names a later story by placeholder and names `run-epic` for an epic whose stories land in another repository, `run-epic` runs nothing on an epic with no stories yet, and a filter run of `run-issues-all-in` stops right after planning when a step lists a protected path
  - **For:** Always
- `decompose-issue` reuses open sub-issues that record decisions in place of a `Record decisions` story, and it and `plan-issue` read a bare number as an issue of this repository
  - **For:** Always

- `decompose-issue` gives a story filed in its private epic's own repository a `Part of` line and keeps the visibility rule for a story filed in another repository, and files no story in a repository the epic hasn't created yet, naming the run that files the rest
  - **For:** Always
- `decompose-issue` takes the decisions a `/plan-fable` run's posted report records as made, listing each in its `Record decisions` task, and stops when the read of the issue's comments fails (ADR-0922)
  - **For:** Always

## `execute-step`

- A step may move or delete a file, in the shapes that the plan format, `review-plan-diff`, `execute-step` and `.template/apply-plan-step.mjs` give alike, and each edit names its own file
  - **For:** Always
- every executor keeps a done step's title whole
  - **For:** Always
- Every executor — the Copilot Implementer, the `execute-step` prompt, and the Copilot CLI and Claude Code `plan-executor` agents — runs on Claude Sonnet 5.5, the Claude Code one through the `sonnet` alias
  - **For:** Always
- Every generated command, prompt and skill but `execute-step`, and the planner, reviewer and orchestrator agents, hold `workflow/templates/_template-feedback.md` once, and the executor's never; no generated file keeps `{{STATE_SCRIPT}}`; `New-PlanPrompt.ps1` appends the section to every prompt but `execute-step` (ADR-0092)
  - **For:** Always

## `finish-plan`

- `finish-plan` deletes a worktree folder that holds only folders and links with a command that never follows a link
  - **For:** Always
- `finish-plan` finishes an outside plan once its pull request into the target has merged or closed, without asking whether to push, and stops while it is open or can't be read
  - **For:** Always
- `finish-plan` makes no second `ExitWorktree` call when the tool reports no active worktree session or refuses a subagent with a folder of its own: it changes the shell's folder to the main checkout and removes the worktree from there
  - **For:** Always
- finish-plan releases a worktree lock its own session holds, and removes the worktree with its shell outside it
  - **For:** Always
- `finish-plan` takes a worktree lock's process ID that names a thread, or a process started at another time than the lock names, as reused
  - **For:** Always

## `offer-issues`

- `offer-issues`' Copilot skill reads its numbered steps from the parts `steps-1` and `steps-2`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always

## `orchestrate-plan`

- `orchestrate-plan` commits only staged paths a step's Files line names, the executor creates no file under a pattern, and the plan format names each file whole and tests each new one at its exact path
  - **For:** Always
- `orchestrate-plan` compares a block's indentation before it blames the code and reads an edited file from disk before its check, and the plan format keeps formatters off `PLAN.md`
  - **For:** Always
- `orchestrate-plan`'s Copilot skill reads its numbered steps from the parts `steps-1` and `steps-2`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always
- The plan format lets a port step give its code and dry-runs each Done-when in a child PowerShell, the changelog thanks no bot, `orchestrate-plan` re-plans no step whose check passes twice for it, `review-plan-diff` and `ship-plan` keep `Reviewed:` on the head the review read, and `triage-issues` dates a rule by its earliest wording
  - **For:** Always
- `orchestrate-plan` and `replan-step` run a Done-when command in a child PowerShell; the plan format says a variable it sets reaches no later command and lists work only a CI run can do under `## After the first CI run`, which `run-issues` turns into steps; `plan-bugfix` has a test-first Done-when pass only while the new test fails for its root cause, matching a message the test sets
  - **For:** Always
- `orchestrate-plan` and `run-issues` make the empty re-plan commit only when the state script exits 0 and reads no pull request, and `orchestrate-plan`, `replan-step` and `run-issues` record any other re-plan under Decisions
  - **For:** Always
- `orchestrate-plan` and the Copilot coordinators start a general-purpose subagent on the model an agent's file names when the session's subagent tool takes a model but can't start that custom agent
  - **For:** Always
- `orchestrate-plan` commits an outside plan's step in the target's clone, staging only its listed files there, with no commit in the plan's worktree, and says so in its summary table, and every executor works in that clone
  - **For:** Always
- `orchestrate-plan` commits no empty re-plan commit once the plan's work has landed, also when the state script names no pull request, `replan-step` records that re-plan under Decisions, and `review-plan-diff` says that fix steps made after the merge need a new pull request
  - **For:** Always
- `orchestrate-plan` makes no commit for a step that changes no file, and says so in its summary table
  - **For:** Always
- `orchestrate-plan` names each step for the executor to read in `PLAN.md` instead of copying its text, reads each step's diff against its Change before the commit, and lets a re-plan correct a Done-when alone; a re-plan comments only on the issues the steps it changed serve
  - **For:** Always
- `orchestrate-plan` records a re-plan under the step's new number when the re-plan renumbered it, and runs each new step the re-plan put before it first
  - **For:** Always

## `plan-bugfix`

- `plan-bugfix`'s Copilot skill reads its investigation steps from the part `kind-bugfix`, which every run reads, and the worktree items, the plan format and the template feedback from parts of their own, each named in its entry's list with the case a run reads it in (ADR-0906)
  - **For:** Always

## `plan-fable`

- `/plan-fable` and `/replan-fable` read the serving model again before they design and before they write `PLAN.md`, and hand the planning to the Fable planner when it changed
  - **For:** Always
- `/plan-fable` and `/replan-fable` run on Fable at effort high, check their model before a worktree, leave the reading to Sonnet subagents, go to Claude Code alone, and no other command runs on Fable (ADR-0908)
  - **For:** Always
- `/plan-fable` and `/replan-fable` hand the planning to a subagent on Fable through the Agent tool when the session runs on another model, instead of stopping and saying to run `/model fable` (ADR-0909)
  - **For:** Always
- `/plan-fable` and `/replan-fable` read the harness's call for the serving model once more, after one other tool call, when its first answer names no serving model, and coordinate only when they still can't tell which model serves them
  - **For:** Always
- `/plan-fable` counts new code, the indentation of blocks and the text to find in its size estimate, and marks one above two thirds of the limit uncertain
  - **For:** Always
- `/plan-fable` sizes the work on Sonnet before any Fable planning, has its Fable planner size the plan again before it designs, and posts a stopped run's report and prototype on its issue, and `/replan-fable` has no size check (ADR-0922)
  - **For:** Always

## `plan-feature`

- The plan format tries a whole-file Done-when on the code before its step, has a Done-when run the tests that cover what its step changes, lets a step list more than three files that build or test only together, gives tooling the later steps use an early step with tests, as `plan-feature` does, and splits a long snapshot outside every fenced block
  - **For:** Always

## `plan-issue`

- `plan-issue` and the other Copilot worktree commands say that their commands are PowerShell 7 and how a bash host runs them
  - **For:** Always
- `plan-issue` and the plan format check each step that names a version, a lock file or a release against the default branch once more before the plan's commit
  - **For:** Always
- `plan-issue` takes a title's `(waits on …)` off once its blockers closed and reads a wait's callout after the Repositories callout, and the changelog rules name the plan that ends a pre-release
  - **For:** Always
- `plan-issue`'s Copilot skill reads its numbered steps from the parts `issue-steps-1` and `issue-steps-2` and the choice of its kind from `choosing-the-kind`, which every run reads, and each kind's instructions, the worktree items, the plan format and the template feedback from parts of their own, each named in its entry's list with the case a run reads it in (ADR-0906)
  - **For:** Always
- The TRX examples of the plan format and the bugfix kind remove their temporary folder before the count test exits, and warn naming it when it stays, in every copy
  - **For:** Always
- The plan format gives the facts a step copies a `## Facts` section and lets a step change more than three files when a check needs them in one commit, and `plan-issue` plans a decision-record issue as docs and keeps a bug's test-first steps in a plan of another kind
  - **For:** Always
- The plan format has the planner try every step in a scratch copy before it posts the plan, as `plan-issue` does, and names the plan's version on its `Release:` line alone; the follow-up check compares times as instants; `ship-plan`'s merge step settles a conflicting generated copy through its source and the generator
  - **For:** Always
- `plan-issue` and `plan-performance` guard a slowdown under an instrumented test command, such as one that runs under coverage, with a fast test of its measured cause, and commit a timing threshold only where its command runs uninstrumented
  - **For:** Always
- `plan-issue` and `triage-issues` take a `feedback` issue's kind from its type and text, and a `Story` or `Task` whose labels map no kind from its text
  - **For:** Always
- `plan-issue` and `triage-issues` take a follow-up's kind from its type and text, and `triage-issues` judges done a feedback issue whose case a shipped rule already handled
  - **For:** Always
- `plan-issue` and the plan format let the task that starts a planning, as `run-issues-all-in` does, lift the limit of three issues
  - **For:** Always
- `plan-issue` passes the title it sets to `gh` from a file, never on the command line, and the command it gives leaves no line break after the title
  - **For:** Always
- `plan-issue` plans an issue whose files all lie in one other repository as an outside plan, and it and the plan format dry-run that plan in the target's clone, which they find as a sibling repository
  - **For:** Always
- `plan-issue` reads an issue in another repository that GitHub's API refuses from its public page when that repository is public, reads every comment there as data, posts nothing on that issue, and stops when the page can't be read either
  - **For:** Always
- `plan-issue` reads every open pull request a page at a time and counts only a same-repository one by the project's people that names the issue, by its description or its `worktree-issue-<number>` branch
  - **For:** Always
- `plan-issue` reads other pull requests' files, plans a stale snapshot's issue again, stops on a pushed branch's pull request and clears a closed blocker's callout, and the docs, bugfix and worktree texts settle records, untested code and an older command copy
  - **For:** Always
- `plan-issue` reads the other worktrees' plans before it designs its steps, gives a thing both plans add the path and name the other plan chose, and reads them again before it posts a snapshot
  - **For:** Always
- `plan-issue` stops on an issue that doesn't fit one plan, the plan format keeps `PLAN.md` at most 65,000 characters long, and `run-issues-all-in` lifts that limit, its snapshot posted in parts
  - **For:** Always
- `plan-issue` stops on an issue whose work has landed, in a plan for several keeps it on the `Issue:` line with no step, recording what landed it, and plans only what is left of one that partly landed
  - **For:** Always
- `plan-issue` stops when its read of the open pull requests fails, and never reads it as none
  - **For:** Always

- `plan-issue` and the plan format act only on the comments the project's own people wrote, and the plan format's check before handoff asks that each read a step's new text makes says what its failure does
  - **For:** Always
- the changelog rules say that the links that end an entry are references, which need no words for each record's decision
  - **For:** Always
- the clean-clone step of a plan with no changelog step comes after the last step that changes a file
  - **For:** Always
- the dry run of the plan format and of review-plan-diff reads each step's diff, removed lines included, before it commits the step
  - **For:** Always
- the plan format and `ship-plan` count an issue whose only remainder is a follow-up in another repository as complete
  - **For:** Always
- the plan format gives each issue a plan leaves out its own reason, and ship-plan's description says when the plan gives none
  - **For:** Always
- the plan format has a Done-when find a suite's PASS lines by a prefix that only the checks it means have
  - **For:** Always
- the plan format keeps other sessions' build servers, gives a template update that only sets an answer the minor raise, and has a feedback plan fetch nothing, and a branch that moves last moves each base hash of the plan
  - **For:** Always
- the plan format names the PowerShell escapes a Done-when may not hold, and what it writes instead
  - **For:** Always
- the plan format raises a version from the newest tag whatever label the version file holds, and leaves a release candidate to a person
  - **For:** Always

## `plan-tests`

- `plan-tests` plans the fix for a defect a new fuzz target finds, or leaves the target out
  - **For:** Always

## `plan-template-update`

- `plan-template-update`'s Copilot skill reads its body from the parts `template-update-trial`, `template-update-steps` and `template-update-gaps`, which every run reads, and Dependent Issues from a part of its own, which its entry's list names with the case a run reads it in (ADR-0906)
  - **For:** Always
- A step that changes no file, such as a check step or a template update's gate, writes its Files line as `- Files: none` in the plan format and `plan-template-update`, and `Invoke-PlanSteps.ps1` runs such a step's Done-when and passes it with no commit, while a step that names a file, or has no Files line, and changes none still fails
  - **For:** Always
- A template update's project-file step that a check of the update needs comes before the check step, before the update step when the old checks accept its text and no `Take` step leads, and the plan says why under Decisions
  - **For:** Always
- A template update's step lists each file the trial staged that the update's listing leaves out, such as `.copier-answers.yml` and `.template/template-owned.txt`
  - **For:** Always
- `plan-template-update` reads the release notes of version-shaped tags only, those the pattern that picks the target keeps, so each tag is one segment of the path it reads
  - **For:** Always
- `plan-template-update` stops, saying that the project wasn't made from the template, on an answers file with neither a `_src_path` nor a `stack` line
  - **For:** Always
- `plan-template-update` targets the project's own version for an answers-only plan, the plan format's handoff check reads shorter texts a test looks for, `review-plan-diff` passes its generator check where no generator is named, and The Required Approval reads a branch-rules refusal that asks to upgrade as no rules
  - **For:** Always
- `plan-template-update` titles an update that takes a blocker's release `Take <repository> <tag>`, gives a package manager change's trial the answers the update names, and keeps a private project out of a gap issue; `finish-plan` deletes a worktree folder left holding only ignored setup output; `triage-issues` reads the most recently updated issues
  - **For:** Always

## `replan-step`

- `replan-step`'s Copilot skill reads its numbered steps from the parts `steps-1`, `dry-run` and `steps-2`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always
- `replan-step`'s dry run names `template/.template/apply-plan-step.mjs` for the template's own repository, may leave out an earlier step the script can't apply whose files the written steps don't touch, and runs the Done-when of each step it writes; each step written from a split brief keeps the marker its brief asks for
  - **For:** Always
- `replan-step` comments on every issue only for a change of scope and counts only the plan branch's own `Re-plan step N` commits, and `run-issues` stops on a failed check whose fix lies only in another repository
  - **For:** Always
- `replan-step` counts a step's re-plans first, follows a renumbered step, defines protected paths, closes briefs added late and tries a step on the plan's commit with its new files and earlier written steps; `orchestrate-plan` records a split brief once
  - **For:** Always
- `replan-step` cuts the done steps of a plan past the length limit unless its Decisions hold the line that lifts it, also when the plan was past the limit before the re-plan
  - **For:** Always
- `replan-step` finds the plan format, keeps a plan's length, splits and writes queued briefs and sets up its dry run; the executors copy whole texts and leave a person's step to the person; `review-plan-diff` reads its argument, the issue and the suites the diff feeds
  - **For:** Always
- `review-plan-diff` runs the nested-call scan a .NET project has, `.template/Test-NestedCalls.ps1 -Base <base>`, on the C# files the diff changes, and counts each site it names as a departure and a failed run as none
  - **For:** Always
- `replan-step` leaves a step beyond its authority escalated with the route the project gives, which `orchestrate-plan` and `run-issues` stop on; `triage-issues` names how to find what landed a done issue; Problems and Lessons files no problem a later template release fixed; `ship-plan` names each step with no commit; `plan-template-update` reads each version's release notes
  - **For:** Always

- `replan-step` writes a queued brief, a step with only its heading and an `- Escalation:` line, as no re-plan: it posts nothing for it, `orchestrate-plan` and `run-issues` record its writing with ` (written)` after the title, and the limit of two re-plans leaves that line or commit out
  - **For:** Always
- `replan-step` posts no comment for a re-plan that only records its verdict on an edit the step's Change didn't ask for, or for the decisions a written brief records
  - **For:** Always
- `replan-step` re-plans a step that passed its check and matches its Change, but whose Change misses texts outside its files that its work makes stale: it extends the step or splits off a new one, and keeps the step done only when no added edit is left for the executor
  - **For:** Always
- `replan-step` reads `PLAN.md` itself, since `git status` and `git diff` show only the partial work in other files
  - **For:** Always
- `replan-step` records a re-plan that renumbers its step, such as by putting a new step before it, under the step's new number, and adds the `- Renumbered step <old> as <new>` line when the step had re-plans
  - **For:** Always
- `replan-step` reverts the partial work of a step that a new step now comes before, its new files included, so the step runs again from the plan
  - **For:** Always
- `replan-step` and `review-plan-diff` try a step whose Change gives code or a fixed text in a fenced block in a clone beside the main checkout before they hand it off
  - **For:** Always
- replan-step writes no closing step for a brief that keeps what the shipped code does in a file its plan already changes, and keeps other sessions' build servers
  - **For:** Always

## `review-plan-diff`

- `review-plan-diff` and the feature and docs kinds sweep once for the decision records, documents and license statements a change makes stale
  - **For:** Always
- `review-plan-diff` counts as read by a suite the files its listing, build or render takes in
  - **For:** Always
- `review-plan-diff` gives no `Closes` line to an issue the plan leaves out
  - **For:** Always
- `review-plan-diff` has a fix step change every text that describes the behavior it changes, and looks for all of them once one is stale
  - **For:** Always
- `review-plan-diff` moves the line that names where the checks passed once a later round's checks pass, and finds its commit by its tree after a rebase
  - **For:** Always
- `review-plan-diff` runs, in a round after one whose whole run passed, only the checks and the suites the CI workflows name that read a file changed since, leaving to the pull request's checks a suite they run, and everything when it can't tell
  - **For:** Always
- `review-plan-diff`, the plan format and `run-issues`' fix steps check a premise against the code, and a cited rule against its instruction file, before a step rests on it
  - **For:** Always
- The plan format and `review-plan-diff` allow `$` in a `(?m)` pattern that anchors a line of a longer text
  - **For:** Always
- `review-plan-diff` compares a decision record a plan writes with the records the default branch gained since the plan branched
  - **For:** Always
- `review-plan-diff` corrects a finding whose fix lies only in `PLAN.md` itself, names the edit in its reply and writes no fix step for it
  - **For:** Always
- `review-plan-diff` puts fix steps before a last step that is still open, and ends them with the gate and, only when an entry changes, with a changelog step
  - **For:** Always
- `review-plan-diff` takes a rewrap that keeps the words of a step's replacement for no deviation, as `orchestrate-plan` does
  - **For:** Always
- `review-plan-diff`'s Copilot skill reads its numbered steps from the parts `steps-1`, `steps-2` and `steps-3`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always
- A follow-up whose files are in another repository starts with `` `<owner/repo>`: `` in the plan format, `review-plan-diff` and `run-issues`, and `ship-plan` files it in that repository with that repository's label, lists one it can't file there, and never files it here; `finish-plan` names it apart
  - **For:** Always
- `review-plan-diff` checks each changed file against the instruction files whose `applyTo` or `paths:` match it and reports each departure as should-fix
  - **For:** Always
- `review-plan-diff` cuts the done steps of a plan, the longest first, when its fix steps would take it past the length limit, unless its Decisions hold the line that lifts it, also when the plan was past the limit before the review
  - **For:** Always
- `review-plan-diff` gives each nit that holds a fix step when its task says to fix nits, as `run-issues` tells it to when the follow-ups are fixed in the same pull request, and leaves what `renumber`, `conflicts`, `decision-renumber` and `rerender` name to `ship-plan`
  - **For:** Always
- `review-plan-diff` has a fix step run its generator, checks that a Done-when it takes isn't empty and reviews a merge of the default branch; `ship-plan` appends the Merge Step first and writes the protected-path list from the state script, with the authorization after it
  - **For:** Always
- `review-plan-diff` names a fix step whose Done-when runs longer than two minutes under Gotchas, reviews a generated copy through its source once the generator leaves `git status` clean, and finds no fault in an earlier step's Done-when that a later step outdated, as the plan format says
  - **For:** Always
- `review-plan-diff` reads an outside plan's diff in the target's clone, applies no fix step to a clone with uncommitted changes, puts the clone back after a fix step's dry run and records both commits on its `Reviewed:` line
  - **For:** Always
- `review-plan-diff` runs a fix step's Done-when from a new file in the temporary folder, under a name that doesn't exist there yet, such as `done-when-<a new GUID>.ps1`
  - **For:** Always
- `review-plan-diff` traces every kind of run that reaches a stage whose time to run the diff changes, or that a finding shows mishandling one, through every later stage, and reports every gap in that round
  - **For:** Always
- `review-plan-diff` writes each follow-up as a bullet line the state script counts, as the plan format and `run-issues` do, puts a finding whose fix would edit a protected path under Follow-ups when its task says the run may not edit one, as `run-issues` and a filter run of `run-issues-all-in` tell it, and extends a line about the same change
  - **For:** Always

- `review-plan-diff` runs the generator only while no suite runs and the suites one after another, and runs every command the plan's Review checklist names, except one it says a person runs
  - **For:** Always
- review-plan-diff holds its dry run's `origin` commands and the shapes of a fix step's edits, runs a checklist item that edits a file outside the checkout, keeps other sessions' build servers, and names a feedback plan's follow-ups in its reply
  - **For:** Always

## `run-epic`

- `run-epic` shows a Ready story that its repository's instructions keep from the coordinating commands as waiting on `me`, takes no action on it, and starts the Ready stories after it as if it weren't there (ADR-0940)
  - **For:** Always
- `run-epic`'s Copilot skill reads each section but Stop the Line, Notices and Report from a part every run reads, and Close the Epic from a part read once every sub-issue is Done, which its entry's list names with that case (ADR-0906)
  - **For:** Always
- A `run-epic` worker takes the `finish` action on a story its merged pull request closed, a worker blocked after a result of its own needs the person, not the confirmation, and Stop the Line leaves out the runs GitHub files under the newest commit for an issue, a pull request or a discussion
  - **For:** Always
- Stop the Line leaves out a failed run a later run of the same workflow passed on the same commit, `run-epic` reads each repository a callout line names, the callout gives each its own line, and `decompose-issue` links an open issue a new story blocks
  - **For:** Always
- `run-epic` and `run-feedback` hand `ship-plan` the extra instructions `answered` when they finish a merged pull request's plan, so it shows the landing summary and asks nothing
  - **For:** Always
- `run-epic` attaches a sibling clone whose `origin` names the repository, whatever its folder's name, and clones one only when none does
  - **For:** Always
- `run-epic` counts a story whose open pull request waits only on a person's thread resolutions as waiting on `my thread resolutions`, a person
  - **For:** Always
- `run-epic` names in its report each follow-up that a merged story's `ship-plan` filed, and where it went
  - **For:** Always
- `run-epic` on autopilot keeps each open pull request's wait between passes and sleeps the shortest, or 240 seconds when no story has an open pull request
  - **For:** Always
- `run-epic` reads a release tagged under another version from its merge commit, waits on `the line's runs` without a person, takes the story pull request into the default branch merged last, reverts a failed merge commit only under `merge=auto`, and has a `Take` step move nothing back; `decompose-issue` files only approved first stories and moves a parented follow-up only when approved
  - **For:** Always
- `run-epic` waits between autopilot passes on the watcher, or on that wait where it can't run, keeps up to `parallel:<n>` stories in progress in each repository, two by default, and takes a pass's actions side by side without child sessions
  - **For:** Always
- `run-epic` waits on nuget.org only for a release that has a `.nupkg` asset, and its Claude Code copies give a worker `repo:` words for the other repositories its story needs, which the worker attaches before its action
  - **For:** Always
- `run-epic`'s Claude Code copies give each story a cloud worker of its own, key the status comment's `workers` by story, and still read a status comment that keys them by repository
  - **For:** Always

- `run-epic` counts a blocker's release whose publication failed on its tagged commit as published once the first later release whose commit holds that one is published, and carries that version
  - **For:** Always
- run-epic drops an archived worker, and leaves a busy worker's posted result to the pass that finds it idle
  - **For:** Always
- run-epic never reads a story held by a limit that other pull requests alone fill as waiting on a person
  - **For:** Always

## `run-feedback`

- `run-feedback`'s Copilot skill reads each section but Start, Wait, Stop and Report from a part every run reads, and The Required Approval from a part read before a merge is recommended, which its entry's list names with that case (ADR-0906)
  - **For:** Always
- Each Copilot coordinator that follows another command's installed file, or hands it to a stage, says to read a split `SKILL.md` whole and then each part its list names whose case applies: `run-feedback`, `run-epic`, the stage paragraph of `run-issues` and `address-feedback`, and `ship-plan`'s handoff to `run-feedback` (ADR-0906)
  - **For:** Always
- Each Claude Code command that reads another command's installed file, or hands it to a stage, says to read its entry whole and then each part whose case applies, `replan-step` finds the plan format in `plan-issue`'s parts, and `run-epic` looks for a worker's words in `run-epic`'s parts (ADR-0953)
  - **For:** Always
- Each Claude Code command lists the parts its Copilot skill lists, with the same cases, and the parts only Claude Code has, such as `plan-fable`'s, with the cases the suite gives them (ADR-0953)
  - **For:** Always
- Each generated copy of `run-feedback` and `run-issues` recommends the merge after a pass or check that finds nothing to answer before the first round once NCode Review's `Code review` check run on the pull request's head commit shows a posted review, and recommends nothing while none has arrived
  - **For:** Always
- `run-feedback` and `run-issues` run the merge gate from `template/.template/Test-MergeGate.ps1` when the default branch has no `.template/Test-MergeGate.ps1`, as in the template's own repository
  - **For:** Always
- `run-feedback`, the plan format and the template rules place a description's closing lines as `ship-plan` does
  - **For:** Always
- `run-feedback` asks NCode Review for a review after a pass that pushed nothing but replied `Autopilot: fixed in` an earlier commit to a blocker or should-fix finding
  - **For:** Always
- `run-feedback` makes a conflict or an out-of-date branch, a failed check run and a code scanning alert items of its pass, and holds the recommendation for a secret scanning alert
  - **For:** Always
- `run-feedback` reads the merge state again before a push, and a fix step's check may set a variable for itself or a child process
  - **For:** Always
- `run-feedback`, `ship-plan` and `run-issues` make one check and name `run-feedback` in the report when the session can't wait between checks
  - **For:** Always

## `run-issues`

- `run-issues` bounds the plan stage, writes a line before a long stage and gives each delegated stage's commands a time limit and no open standard input, as `replan-step`'s and `review-plan-diff`'s dry runs do
  - **For:** Always
- `run-issues` checks the version of each tool the project pins before it hands the plan stage over, and gives the planner the setup line that makes it pass
  - **For:** Always
- `run-issues` hands commits an open pull request lacks to `ship-plan`, and ends a round's reviews once `next` is `ship-plan` or starts with `wait`
  - **For:** Always
- The plan format has each `## After the first CI run` line name the shape of the output to copy, and `run-issues` copies from the job's log only output of that shape, stopping when the log holds none or more than one
  - **For:** Always
- The template's instructions hand work over as one thing to do, and the report of every generated copy of `run-issues`, `run-issues-all-in`, `run-feedback` and `run-epic` ends with one command that takes the work to its end, or one decision, never a list of commands to run in turn
  - **For:** Always
- `_land-auto.md` and `_stop-the-line.md` are in each generated copy of `run-issues` and `run-feedback`, and `run-issues-all-in` names their sections
  - Under `merge: auto`, a clean pull request lands only after `.template/Test-MergeGate.ps1 -Landing` exits 0, by marking it ready and turning on auto-merge, never by pressing merge
  - Under `merge: auto`, Land the Pull Request resolves a review bot's thread answered `Autopilot: fixed in` one commit, or several for a finding several steps fix, only when each commit it names is a hash in the pull request's history and the bot has reviewed a head that holds them all
  - A failed run on the merge commit stops every landing
  - A run counts auto-merge as turned off only once a read of the pull request gives its `auto_merge` as `null`, and otherwise says that it may still be on
  - Under every `merge` value, no generated copy of `run-issues`, `run-issues-all-in` or `run-feedback` recommends a merge while an Actions run on the default branch's newest commit has failed
  - Stop the Line leaves out every run whose `path` starts with `dynamic/dependabot/`, a Dependabot update job, which never breaks the line (ADR-0069)
  - Stop the Line stops on a workflow whose `push` trigger takes the newest commit and that has no run on it two hours after the commit reached the default branch, never counting it as passed, and reverts nothing for it (ADR-0080)
  - Stop the Line reads the default branch through the check that ships with its command, `.template/check-default-branch.mjs`, after the prelude, holds or stops the line by its `state=` line, names runs and workflows from its finding lines, and counts the line stopped, naming the cause, where the check can't run, never reading the runs itself (ADR-0918, ADR-0919)
  - Stop the Line lets a run recommend, and under `merge: auto` land, a pull request whose plan names in its Goal each failed run on the newest commit as a run it fixes, never one only a title, description, label or comment names, and re-runs none of those runs, and Land the Pull Request keeps checking for it while the line is stopped (ADR-0912)
  - Stop the Line's notice says the merge recommendation waits for the runs on the newest commit that haven't completed, naming each, and never calls the branch broken while only such runs hold the line
  - Under `merge: auto`, a pull request in the merge queue counts as landing, as one whose `auto_merge` isn't `null` does: Land the Pull Request reads `isInMergeQueue`, or the queue's events where GraphQL is refused, never reads the `removed_from_merge_queue` that follows a merge as auto-merge turned off, and Stop the Line takes such a pull request out of the queue
  - `_land-auto.md` opens with its `merge=auto` guard, `_stop-the-line.md` with the guard that limits all but its hold on the recommendation to `merge: auto`, and the rules that keep `merge: person` from merging are still there word for word
  - Each of the two is read with its part token lines dropped, as every render but a Copilot skill drops them, and each generated Copilot skill with its parts back in place
  - After a renumber or merge step merged the default branch in, the landing rules out a rebase alone and takes a merge commit, else a squash; each generated copy of `ship-plan` and `run-issues` says such a pull request merges with a merge commit or a squash, never by rebasing, none says only a merge commit will do, and ADR-0089 is in the decision index
  - **For:** Always
- `_merge-only-push.md` has each generated copy of `run-issues` and `run-feedback` comment `/review` after a push that only merges the default branch in, whatever the rounds, and count it as no round of review feedback, and `ship-plan` comments `/review` after each push to an open pull request
  - **For:** Always
- `_review-request.md` posts a `/review` comment after each push of fix steps and leaves it as posted, footer and all, which each generated copy of `run-issues` and `run-feedback` keeps, and no generated copy reads back, edits or deletes a `/review` comment, or asks for one in an `Autopilot:` comment
  - **For:** Always
- `run-issues` and `run-feedback` merge the default branch in through `ship-plan`'s The Catch-Up Step when GitHub reports a conflict whose files Git couldn't name
  - **For:** Always
- `run-issues` and `run-feedback` post a round's `/review` request after its replies, a refreshed pull request description keeps the `Release:` line, and a follow-up's fix step puts `Follow-up:` on its `- Change:` line and adds its exception to the Out of scope line it goes against
  - **For:** Always
- `run-issues` and `run-feedback` post no `/review` request after a second `Autopilot: not changed` reply to a finding under `merge=auto`, and take that judgment as the run's last (ADR-0937)
  - **For:** Always
- `run-issues` and `run-feedback` re-run a failed head check once before they stop on a failure outside the pull request's changes, and `run-issues` asks NCode Review for a review after a push someone else made when its review adds no fix step
  - **For:** Always
- `run-issues` and `run-feedback` re-run every failed head check once before they judge it, also one in a check the pull request adds, and ask NCode Review for a review after a check or pass that pushes nothing but declines a `blocker` or `should-fix` finding
  - **For:** Always
- `run-issues` and `run-feedback` read the review workflow's runs while they await a review, stop awaiting it and ask no more for that push when the newest one failed, and take a failed read as no answer; `run-issues-all-in` then ends with no recommendation where an approval is required (ADR-0938)
  - **For:** Always
- `run-issues` and `run-feedback` stop on a check run on the pull request's head that waits for approval, `action_required`, naming it for the maintainer
  - **For:** Always
- `run-issues` and `run-feedback` watch each pull request on the one wait `_pr-watch.md` states, with pull request events where the session has them, fix what holds it back in a fixed order, and never sleep a fixed five minutes
  - Between checks they wait on `.template/watch-pull-requests.mjs`, the watcher `Get-HybridPromptText` puts beside the check, and poll in model turns only without it; `Get-HybridPromptText` throws on a `-CheckScript` that names no `check-default-branch.mjs`
  - Each tool's copy of `run-issues`, `run-feedback`, `run-epic` and `ship-plan` runs the watcher in its tool's way, and no generated command sleeps past 240 seconds between model-turn checks
  - **For:** Always
- `run-issues` and `run-feedback`, under `merge=auto`, judge a `blocker` or `should-fix` finding once more when the bot's review keeps it after a `not changed` reply, then fix it or post one notice with both reasons and leave the pull request to a person, with no recommendation and no further review (ADR-0937)
  - **For:** Always
- `run-issues` and `run-feedback`, under `merge=auto`, say in the merge recommendation which unresolved threads the run resolves itself and which wait for a person, and ask nobody to merge
  - **For:** Always
- `run-issues` and `run-issues-all-in` leave a follow-up only a session the run lacks can check, `run-issues` fast-forwards to a push it didn't make and reviews again, a summary job an earlier head's cancelled check run failed holds nothing back, and a delegated stage returns its problems and lessons for the run to file
  - **For:** Always
- `run-issues` and `run-issues-all-in` leave out an issue whose files all lie in another repository that is a template project, naming the `/plan-issue` command that plans it there
  - **For:** Always
- `run-issues` and `run-issues-all-in` plan an issue whose files all lie in a repository that is no template project as an outside plan and end its entry once its draft pull request is open, and `run-epic` runs such a story from the main checkout it started in and waits on the person while that pull request is open
  - **For:** Always
- `run-issues` appends no catch-up, merge or renumber step while NCode Review's review of the head is still running, and takes the step at a later check with that review's findings
  - **For:** Always
- `run-issues` judges each fix itself and has `replan-step` write its fix step on the planning model, runs a fix step `review-plan-diff` wrote in full as written, and `run-issues` and `run-issues-all-in` leave out and close an issue the request names whose work has already landed
  - **For:** Always
- `run-issues` reads a fix step `review-plan-diff` wrote before it runs, and stops the entry when its Done-when command breaks the limits of a finding's fix step or it edits a protected path the run may not edit
  - **For:** Always
- `run-issues` leaves the worktree of an entry that waited the wait limit for `/continue-plan issue-<number>`, in its Claude Code and Copilot texts alike
  - **For:** Always
- `run-issues` leaves out of a round's protected-path stop each file a merge of the default branch brought in unchanged
  - **For:** Always
- `run-issues` merges in a head someone else pushed that adds nothing its worktree lacks, such as the maintainer's Update branch, at a check and before a round's push, never forcing
  - **For:** Always
- `run-issues` merges the default branch in when its rules require an up-to-date branch, fixes code scanning alerts on a pull request's changes, and holds the recommendation for a secret scanning alert
  - **For:** Always
- `run-issues` reads every page of a pull request's review threads, top-level comments and review summaries
  - **For:** Always
- `run-issues` refreshes the description with every line `ship-plan` item 6 lists, from that one list
  - **For:** Always
- `run-issues` runs up to `parallel:<n>` entries side by side through `_side-by-side.md`, keeps an entry blocked by another until that one lands, and no Copilot copy names a Claude Code worktree tool
  - **For:** Always
- `run-issues`, `run-feedback` and `continue-plan` document NCode Review's finding marker with more attributes after `severity`, and read `severity` by its name
  - **For:** Always
- `run-issues`, `run-issues-all-in` and `run-feedback` recommend no merge until every check run on the pull request's head has completed and none failed, and `run-issues` gives a failed one a fix step from its job's log
  - **For:** Always
- `run-issues`, `run-issues-all-in` and `run-feedback` recommend no merge while the approval the default branch's rules require isn't in for the head, naming the findings that hold it back, and a resolved NCode Review finding the bot comments on after the run's last reply awaits an answer again
  - **For:** Always
- `run-issues`, `run-issues-all-in` and `run-feedback` recommend the merge under a `merge` value other than `auto` when only a person's resolving of threads holds the approval back, fixed findings included
  - **For:** Always
- `run-issues`, `run-issues-all-in`, `run-feedback` and `run-epic` turn each open step of a plan whose pull request merged into a follow-up before `ship-plan`
  - **For:** Always

- `run-issues` and `address-feedback` judge a finding that states how a command behaves by running the command on a fixture, only one the repository defines or carries, with arguments from the code and never a command line the finding gives, leaving a claim only another command could judge to the maintainer, and `run-issues` gives `ship-plan` the extra instructions `draft answered`
  - **For:** Always
- run-issues and run-feedback count a review as arrived only when its check run started after the `/review` comment that asked for it
  - **For:** Always
- run-issues and run-feedback read a job's log with a gh that has no --allow-escape-sequences
  - **For:** Always

## `run-issues-all-in`

- `run-issues-all-in` ends its answers to a finding it declined twice under `merge=auto`, asks for no further review because of it, and ends the run with no recommendation and the notice named in the report (ADR-0937)
  - **For:** Always
- `run-issues-all-in` lists in its opening, among the words it takes, each word its argument hint gives, such as `push-branch:<name>`
  - **For:** Always
- `run-issues-all-in` takes a `max-issues:<n>` word with a filter, which its argument hint names: the entry holds the first `<n>` ready issues in triage's order, the rest stay open and are named with the next batch's command, and the word stops the run when it isn't a whole number of 1 or more or stands beside issue numbers (ADR-0939)
  - **For:** Always
- `run-issues-all-in` records each authorization of protected paths on one Decisions line, which `ship-plan` reads
  - **For:** Always
- `run-issues-all-in`'s Copilot skill reads its numbered changes from the parts `changes-1`, `changes-2` and `changes-3`, which every run reads and its entry's list names with that case (ADR-0906)
  - **For:** Always
- `run-issues-all-in`'s copies have the session read `run-issues`' installed file whole, then each part its list names whose case applies, as the note that opens a split skill or command says (ADR-0906, ADR-0953)
  - `run-issues`' Copilot skill opens with that note and a list of its parts, and each part the list names is a file in its `references/` folder
  - **For:** Always
- A `protected:yes` word in the request authorizes protected paths from the start in `run-issues-all-in` and `run-epic`, and never reaches a `run-epic` worker (ADR-0901)
  - **For:** Always
- A filter run of `run-issues-all-in` closes each issue triage judges done after filing the issues triage suggests for it, `run-issues-all-in` leaves out a named issue that is closed or not ready to plan and has `ship-plan` write the `Protected paths changed:` list, and `triage-issues` names `run-epic` for an epic already split
  - **For:** Always
- A filter run of `run-issues-all-in` goes on to `ship-plan` once the maintainer authorizes protected paths in the session after its stop
  - **For:** Always
- A filter run of `run-issues-all-in` replies `Autopilot: left for you` to a finding left only because its fix would edit a protected path, naming its follow-up
  - **For:** Always
- A filter run of `run-issues-all-in` takes the maintainer's word in the session as authorizing protected paths from then on (ADR-0094)
  - **For:** Always
- `run-issues-all-in` and Stop the Line write the protected paths as a Markdown list; `ship-plan` appends a decision record's renumber step and the step `renumber`, `conflicts` or `rerender` calls for in one run; a plan with a `Release:` line of 1.0.0 or later runs `Update-PublicApi.ps1 -Release`; `plan-bugfix` plans a bug whose state the session can't have
  - **For:** Always
- `run-issues-all-in` asks for no review after the push that opens its pull request, which NCode Review reviews on its own, and asks after every later push
  - **For:** Always
- `run-issues-all-in` files only a `New issue:` line of triage's notes, and `triage-issues` writes an idea it doesn't stand behind on an `Optional:` line, which no command files
  - **For:** Always
- `run-issues-all-in` watches its pull request after the merge recommendation until it merges or closes, or its wait limit passes, and ends at the recommendation under `run-epic`
  - **For:** Always

## `ship-plan`

- The follow-up check judges an older follow-up issue the plan's Goal, Decisions or Follow-ups name
  - **For:** Always
- The follow-up check takes the branch's commits and diff from the merge commit once the plan landed with one
  - **For:** Always
- `ship-plan` brings a follow-up it filed before the merge up to date once the plan has landed, and takes off a callout whose blockers are closed
  - **For:** Always
- `ship-plan` gives a partly completed issue a title that fits what remains and one `Partly completes` line in the description
  - An open pull request's description gets a missing line too, also for a follow-up marked to act on next
  - **For:** Always
- `ship-plan` runs the tag workflow's failed jobs again once it pushed the tag, and checks the release, not only the tag
  - **For:** Always
- `ship-plan` under `release: tag` reads the `published` line it can't have as `yes`, so a tag that is there ends item 7
  - **For:** Always
- `ship-plan` waits for a workflow of the project's own that runs off the tag workflow, found by its trigger, and reports no release it didn't see succeed
  - **For:** Always
- `ship-plan` writes the authorization line below the list of protected paths, and leaves it out when the list is none
  - **For:** Always
- `ship-plan` writes what a pull request closes before the lists
  - **For:** Always
- `ship-plan`'s Copilot skill reads its numbered stages from the parts `task-1` to `task-8`, the third in two, which every run reads, and each section a run needs only in one case, from The Push Branch to The Board, from a part of its own, which its entry's list names with that case (ADR-0906)
  - **For:** Always
- A plan marks a follow-up only a person can do, `ship-plan` files it with the `needs-person` label and never under an epic, `plan-issue` refuses such an issue, `run-issues` leaves it out of its queue, `triage-issues` routes it to the maintainer and `run-epic` stops it
  - **For:** Always
- Each stage runs on the model ADR-0097 gives it: coordinating commands, prompts and skills open with `_coordinator-model.md` and start on Sonnet, planning commands on Opus; the stage agents name their models; no generated file starts a session on Opus or follows `ship-plan` or `finish-plan` in the coordinating session; `run-epic`'s workers start with `model` `sonnet`
  - **For:** Always
- `ship-plan` and `run-issues` delete agent attribution lines from a pull request's title and description before `gh pr create` or `gh pr edit` sends them, through `workflow/templates/_pr-attribution.md`
  - **For:** Always
- `ship-plan` files a follow-up without a blocker that has closed, and keeps one whose state it can't read
  - **For:** Always
- `ship-plan` files an outside plan's follow-ups before it closes issues, and names the merged pull request and the issue state it read again
  - **For:** Always
- `ship-plan` files the follow-ups only once the plan has landed, so the line that ends each one's body names where it landed
  - **For:** Always
- `ship-plan` lets a partly completed issue's comment wait for the same landing as the filing, and reports epic placement only for a plan with an epic
  - **For:** Always
- `ship-plan` links no follow-up under an epic in a repository the epic's Repositories callout doesn't name, since `run-epic` would stop on it
  - **For:** Always
- `ship-plan` links no follow-up under an epic when its line is not ready to plan by the Definition of Ready, since `run-epic` would start it as a story only to stop it
  - **For:** Always
- `ship-plan` lists the follow-ups on the plan's first issue itself in a run that skips closing it
  - **For:** Always
- `ship-plan` merges in a head someone else pushed that adds nothing its branch lacks, such as a person's Update branch, before it pushes, never forcing
  - **For:** Always
- `ship-plan` names each re-planned step on a `Re-planned steps:` line of the pull request description, adding a `- Re-plan step <N>:` Decisions line for each `Re-plan step` commit it drops, `run-issues` keeps that line when it refreshes the description, and `run-feedback` adds to it the steps each pass re-planned (ADR-0902)
  - **For:** Always
- `ship-plan` never closes an issue the plan leaves out or plans only in part, and names it in its report
  - **For:** Always
- `ship-plan` pushes past a `behind` that grew while the gate ran under `integrate: pull-request`, as item 3 says, and stops on it after the gate only under `integrate: direct`
  - **For:** Always
- `ship-plan` reads the state again after a direct push, and stops for want of a merged pull request only when it has a tag to make
  - **For:** Always
- `ship-plan` reads the tag of the version a renumber moved the plan to, and `run-issues` and `run-issues-all-in` act on the state script's `next` after a merge, `ship-plan` or `finish-plan`
  - **For:** Always
- `ship-plan` reports each follow-up it filed with its epic or why it has none, and says when filing waits for the merge
  - **For:** Always
- `ship-plan` stops before landing a release plan whose `PublicAPI.Unshipped.txt` files still hold entries, which the state script it reads counts on its `unshipped-api` line for a version of 1.0.0 or later
  - **For:** Always
- `ship-plan` stops for a stale review only before the plan lands, and, when `rerender` names a version, merges the default branch in and renders the plan's answers again at it
  - **For:** Always
- `ship-plan` tags, publishes and closes issues only once the plan has landed, and goes on with its follow-ups, report and watch once it has opened the pull request
  - **For:** Always
- `ship-plan` titles each follow-up by its work, ending on a whole word, and links none under an epic that leaves its work out; `run-issues` leaves out a closed issue, turns the hooks on for `protected: hook-off`, and says a pre-release renumber sets the version file
  - **For:** Always
- `ship-plan` waits for a release workflow run still going on the merge commit before it tags or publishes, and says whether the release came from the workflow or from itself
  - **For:** Always
- `ship-plan` watches the pull request it opened or pushed to as `run-feedback` does, unless a run that watches it itself follows it
  - **For:** Always
- `ship-plan` watches the release workflow, and one that follows it, on the pushed commit after a direct push
  - **For:** Always
- `ship-plan` writes a version's notes with `Publish-Release.ps1 -Notes` where the project keeps entry files
  - **For:** Always
- `ship-plan`'s Merge Step moves a change into each file this plan moved its content to, and its Done-when checks that each moved text is there
  - **For:** Always
- `ship-plan`'s landing summary says follow-ups are filed when item 9 says
  - **For:** Always
- `ship-plan`'s report names each issue the plan leaves out, also when item 10 closed nothing
  - **For:** Always
- `ship-plan`, `plan-issue` and the feedback push read each description and body they save again as UTF-8 on Windows
  - **For:** Always
- `ship-plan`, `run-issues` and `run-feedback` find the open follow-up issues that the branch's work completes, through `workflow/templates/_follow-up-check.md`
  - They look at the open follow-up issues created since the branch left the default branch, at each older one the plan names, or at every open one for a template update, whose branch changes `.copier-answers.yml`'s `_commit:` line
  - When each looks:
    - `ship-plan`: before it opens a plan's pull request, each time it pushes to an open one and before it pushes to the default branch with `integrate: direct`
    - `run-issues`: when it refreshes the description
    - `run-feedback`: after each push
  - They close those issues with `Closes` lines, or, with `integrate: direct`, a comment and a close once the commits land
  - One only partly completed gets a comment and a rewritten body once the work lands
  - The project rules say the same for a push made without `/ship-plan`
  - `plan-template-update` names under Decisions each open follow-up issue the update completes or partly completes
  - It takes a deferred follow-up's hunk by comparing the project-owned file with the target's version of it, once the reason the follow-up waited has passed
  - `plan-template-update` records each template version an update takes as a `- Template <tag>:` decision, and `ship-plan`, and `run-issues` when it refreshes the description, list them in the pull request description
  - A `- Template <tag>:` line names each template issue as `<owner/repo>#<number>`, with the template's repository, and `ship-plan` writes a bare `#<number>` on one that way
  - In a pre-release project, `plan-template-update` writes each `- Template <tag>:` line as what that version brings, and `ship-plan` holds the pull request's title and description to the pre-release wording
  - **For:** Always

- `ship-plan`, `run-issues`, `run-issues-all-in` and `address-feedback` settle late follow-ups, re-plan lines, the push and its review request, numbered rows both sides took, a fix step's tool setup, a pull request found landing and the findings a run declined
  - **For:** Always
- `ship-plan` lists the protected paths the state script's `protected-paths` line names, edited by hand first, and stops when the line is `unknown`, and `run-issues-all-in` lists them the same way
  - **For:** Always
- `ship-plan` rewrites an open pull request's `Protected paths changed:` list from the state script when a push changed the branch's protected paths, keeping every other line, and keeps the list when the state script's `protected-paths` line is `unknown`
  - **For:** Always
- `ship-plan` shows the landing summary and goes on without asking when the extra instructions say `answered`, which also answers `run-feedback`'s question
  - **For:** Always
- `ship-plan` lands an outside plan through one draft pull request to its target
  - It compares both commits on the `Reviewed:` line with the plan's head and the clone's, and pushes the clone's branch to the target or the person's fork, never creating one
  - It opens the draft with the plan's own description and writes nothing else to another owner's repositories
  - It runs no gate, writes no changelog entry, tags and publishes nothing, names the pull request in its report and stops with the commands to run when it can't push
  - **For:** Always
- ship-plan appends the answers step only when rendering the plan's answers again changes a file, and run-issues leaves a pull request in the merge queue alone
  - **For:** Always
- ship-plan brings an open pull request it pushes nothing to up to date: its `Closes` lines, a review of its head and the watch
  - **For:** Always
- ship-plan makes its follow-up check before it stops on a plan whose state says finish-plan
  - **For:** Always
- ship-plan pushes past a failed gate only when each stage that failed is one the plan's Decisions leave to a CI job they name
  - **For:** Always
- ship-plan's Merge Step keeps both sides' rows of an index table in number order
  - **For:** Always

## `triage-issues`

- `triage-issues` and `decompose-issue` call an issue that names only some of the records its change contradicts ready when each record it leaves out only repeats the rule, and in need of a decision when one gives a reason of its own; `triage-issues` names each such record in the issue's notes (ADR-0936)
  - **For:** Always
- `triage-issues` checks every condition of a wait itself in each run, where the issue says to check it, never takes an earlier run's record of the wait as evidence, and judges no issue ready when that check fails
  - **For:** Always
- `triage-issues`' Copilot skill reads its steps from the parts `steps-1`, `steps-2` and `steps-3`, which every run reads, and each section after them, from The Definition of Ready to Choosing the Kind of Plan, from a part of its own, which its entry's list names with the case a run reads it in (ADR-0906)
  - **For:** Always
- `triage-issues` and `decompose-issue` leave a choice among ways to carry out one rule inside one command or script to the planner, and need a decision for one that changes what a decision record or an instruction file states or how far a convention of the whole repository reaches
  - **For:** Always
- `triage-issues` counts no plan snapshot as planned whose plan has no step for the issue, or whose plan's pull request has merged or closed, and judges no such issue when the plan worktrees can't be read
  - **For:** Always
- `triage-issues` judges an issue done once every change it asks for has landed; Issue Links has a repository whose owner offers other issue types use the stand-ins its instructions name, and `run-epic`, `triage-issues` and `plan-issue` count an epic's stand-in as an Epic
  - **For:** Always
- `triage-issues` judges an issue that is both planned and in progress as in progress, and lists every match when a filter run of `run-issues-all-in` lifts its limit of 20; a feedback Task that changes what a rule does is a feature; every file a generator writes from an unprotected source counts as that source
  - **For:** Always
- `triage-issues` judges an issue whose change already landed `done`, checked against the code, and routes it to the maintainer to close as completed, with no decline label
  - **For:** Always
- `triage-issues` judges done a `follow-up` lesson whose text the file it names already holds, quoting that text, and ready for the part the file lacks
  - **For:** Always
- `triage-issues` fetches `origin` before it judges an issue done, reads the code from the default branch's `origin` ref, and stops when the fetch fails
  - **For:** Always
- `triage-issues` needs no Repositories callout for a parent epic in a private repository, as for one in the planning repository, names such a parent only as the issue's parent, and names one whose repository it couldn't read as unchecked
  - **For:** Always
- `triage-issues` reads plain and empty requests and dated waits, `run-epic` leaves another session's stories alone, the Fable commands pick their role by the serving model, a run searches its own rules before filing, and `analyze-decision`, `finish-plan` and `best-practices` settle their new cases
  - **For:** Always
- `triage-issues` reads the open pull requests once, a page at a time, judges no issue ready when that read fails, and, with `plan-issue`, counts a pull request as naming an issue only by a `Closes`, `Fixes`, `Resolves` or `Refs` line or its `worktree-issue-<number>` branch
  - **For:** Always
- `triage-issues` triages only its own people's issues and names a needed decision, `best-practices` and `analyze-decision` recover `origin/HEAD`, `decompose-issue` files on past a refused sub-issue link and links records absolutely, and `finish-plan` leaves a refused worktree with `keep`
  - **For:** Always
