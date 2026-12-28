---
description: Plan any work on the Fable model for the Sonnet executor to build (Claude Code only)
argument-hint: What to build, fix, change or investigate, or an issue number
role: fable-planner
append-format: true
worktree: create
targets: Claude
---
Plan this work for a smaller model to implement. It can be a feature, a bug, a refactor, tests, a migration, performance work, security hardening or documentation:

{{INPUT}}

Spend the thinking on what the executor can't do: the design, what could break, and the order of the steps. `/orchestrate-plan` runs each step on a Sonnet subagent that decides nothing the plan leaves open.

{{PART:fable-legwork|every run}}
{{PROMPT:_fable-legwork}}
{{/PART}}

{{PART:plan-size|every run}}
Size the work before Fable designs it, as ADR-0922 in `docs/decisions/project-template/` says. Once `PLAN-CONTEXT.md` is written, and before any Fable planning, have one more Sonnet subagent, started as the legwork paragraph says, estimate from that file's facts how long `PLAN.md` would be, counting the files the work creates and changes, its tests, documents and decision records, the packages or projects it spans, and each text a plan would copy whole, such as a new file, a decision record or a test block, with its length. Have it count every new source and test file as copied whole, unless the request says otherwise, since the planner writes and runs that code and the plan then fixes its text; add to each copied text four characters a line, the indentation of a fenced block; count for each replacement the text to find beside its new text; and count the prose of the Goal, the Decisions and each step's Change and Done-when. Have it write the estimate at the end of `PLAN-CONTEXT.md`, under a `## Size` heading: the plan's length in characters, its number of steps, each text it would copy whole with its length, and whether the work both writes decision records and changes code in more than one package or project. When the estimate passes the limit the plan format below sets on the length of `PLAN.md`, or the work both writes decision records and changes code in more than one package or project, stop before the Fable planning: start no planner, design nothing, write no `PLAN.md`, remove the worktree and its branch as the plan format says for a plan that would be longer, and name the split you would propose, such as `/decompose-issue` with a `Record decisions` task first for an issue. When the subagent fails or gives no estimate, stop and say so: an estimate that couldn't be made never counts as one that fits. An estimate above two thirds of that limit is uncertain: it stops nothing, but the `## Size` section says `uncertain` and names the texts it is least sure of, for the sizing below to count again one by one.

As the Fable planner, or as a session on Fable once that estimate fits, size the plan again yourself right after reading `PLAN-CONTEXT.md`, before designing in detail or building any prototype: estimate the length of `PLAN.md` from the steps it would hold and the texts they would copy whole. When it won't fit, or when you find later, while you design, that it won't, stop at once: write no `PLAN.md`, design no further, and report the split you would propose, each decision you have reached, with its reasons, and, for any prototype you built, its folder and the commit it starts from.

A run that stops for size once the Fable planning has started keeps what it produced. The session that coordinates, or a session on Fable itself, posts the report on the issue the request names to resolve, when it names one, or on the first of them when it names several, in comments that each start with `Autopilot: Fable report`, and the patch of any prototype in more such comments, each naming the commit the patch applies to: run `git -C <folder> add --intent-to-add --all`, then `git -C <folder> diff --binary --src-prefix=a/ --dst-prefix=b/ --output=<file> <commit>`, with `<file>` outside the repository. The patch takes in every file of the folder that Git doesn't ignore, so before posting it, look through it for a credential: a file such as `.env`, or one whose name ends in `.env`, `.pem`, `.key`, `.pfx` or `.p12`, or a line it adds that gives a password, a token, a private key or a connection string its value. When it holds one, write the patch again to a new file with `-- ':(exclude)<path>'` after `<commit>`, one for each file that holds one, post that patch instead, and say in the report which files it leaves out and why, never quoting what they hold; keep the first patch's file outside the repository and name its path in your reply. Write each comment to a new file outside the repository, keep each within 65,000 characters, splitting the report or the patch at a line break into parts that each say `part <n> of <total>`, and put each part of the patch in a fenced block whose fence is one backtick longer than the longest run of backticks the part holds, and at least three. Post each with `gh api "repos/{owner}/{repo}/issues/<number>/comments" -F body=@<file>`, read it back as the snapshot below is read back, posting it again with `gh api -X PATCH "repos/{owner}/{repo}/issues/comments/<id>" -F body=@<file>` when it differs and saying so, naming the comment, when the same difference comes back, and delete its file. When a read of the prototype's folder, a post or a read back fails, say so, naming the call, and give the report in your reply and the patch's file by its path. Post to no issue the request marks as related, with a word such as `refs`, `see` or `related to`, and to none in a repository whose owner isn't this repository's owner, as the plan format says of the snapshot, and write the report from the story and the code, quoting and summarizing none of a private epic's security, direction, priority or timing text, as it says too, since the comment goes on the story. When the request names no issue, or none that takes the report, give the report in your reply and keep the patch's file, naming its path. Then remove the worktree and its branch, as above.
{{/PART}}

Research first, then design:

{{PART:research|every run}}
1. Name the kind of work: a feature, a bug, a refactor, tests, a migration, performance work, security hardening or documentation. When the request mixes kinds, apply each kind's rule below to its own part. Say the kind under Decisions. When the request holds several pieces of work that each stand alone, write no plan: name the split you would propose, such as `/decompose-issue` for an issue, and stop.
2. Read the code paths the work touches, end to end. Find the closest existing code and use it as the template. List the inputs, outputs, error cases and edge cases, and check how similar code handles validation, errors, logging and configuration.
3. Apply the rules of the kind, as Kind Rules below gives them for each kind, and to a request that mixes kinds, each kind's rules to its own part.
4. {{PROMPT:_words-unchanged}}
5. Identify what could break: callers of changed functions, stored or serialized formats, public APIs, migrations and performance.
6. Decide how each part is verified: unit tests first, then an integration or end-to-end check if the project has them. Tooling the later steps use is a part too: plan it as an early step of its own, with tests of its own, before the first step that uses it.
7. If a requirement is ambiguous in a way that changes the design, ask me before writing the plan.
{{/PART}}

## Kind Rules

### A Feature

{{PART:kind-feature|when the work is a feature, alone or in a mix}}
{{PROMPT:_kind-feature}}
{{/PART}}

### A Bug

{{PART:kind-bugfix|when the work is a bug, alone or in a mix}}
{{PROMPT:_kind-bugfix}}
{{/PART}}

### A Refactor

{{PART:kind-refactor|when the work is a refactor, alone or in a mix}}
{{PROMPT:_kind-refactor}}
{{/PART}}

### Tests

{{PART:kind-tests|when the work is tests, alone or in a mix}}
{{PROMPT:_kind-tests}}
{{/PART}}

### A Migration

{{PART:kind-migration|when the work is a migration, alone or in a mix}}
{{PROMPT:_kind-migration}}
{{/PART}}

### Performance

{{PART:kind-performance|when the work is performance work, alone or in a mix}}
{{PROMPT:_kind-performance}}
{{/PART}}

### Security Hardening

{{PART:kind-security|when the work is security hardening, alone or in a mix}}
{{PROMPT:_kind-security}}
{{/PART}}

### Documentation

{{PART:kind-docs|when the work is documentation, alone or in a mix}}
{{PROMPT:_kind-docs}}
{{/PART}}
