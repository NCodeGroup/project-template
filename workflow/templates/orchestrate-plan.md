---
description: Run PLAN.md in one session — you verify, an Opus subagent re-plans and a cheaper subagent executes each step
argument-hint: Optional extra instructions, such as a step to start from
role: orchestrator
append-format: false
worktree: join
---
Execute `PLAN.md` as its coordinator. You verify every result; a subagent on the planning model re-plans each step that comes back, and a cheaper, faster subagent makes every edit.

Extra instructions (may be empty): {{INPUT}}

Delegate execution to:

- Claude Code: the `plan-executor` subagent.
- Copilot CLI: the `plan-executor` custom agent (or the general-purpose subagent, with its model set through `/subagents`).
- VS Code: the Implementer agent for your setup.

Hand each re-plan to a subagent on the planning model, Opus, as ADR-0097 in `docs/decisions/project-template/` says:

- Claude Code: the Agent tool, `subagent_type: general-purpose` and `model: opus`, told to follow the body of the installed `replan-step` command after its front matter, and that its worktree section is done, because the plan's folder is the absolute path you give it, so it works only there.
- Copilot CLI: the `planning-stage` custom agent, told to follow the installed `replan-step` command.
- VS Code: the Planner agent for your setup, the Copilot Planner or the Hybrid Planner, through the `runSubagent` tool.

When this session can't start that subagent, stop before the re-plan, say that it wants Opus, and ask me to select Opus and run `/replan-step <step number>` myself.

{{PROMPT:_git-hooks}}

For each step whose heading starts with `### [ ]`, in order:

1. Delegate the step with a self-contained task. The subagent does not see this conversation, but it reads the step and the Context for the executor section from `PLAN.md` itself, as `execute-step` says, so include the plan's folder, the step number and the instruction to escalate with `[?]` instead of improvising, and copy neither the step's text nor the Context for the executor section into the task: copied into every task, a long plan's texts fill this session's context. Add only what the plan doesn't hold, such as your diagnosis when you delegate a step again.
2. When it returns, run the step's Done-when command yourself from the repository root, also when the subagent reports that it could not run it: a check the subagent made instead does not count. Run it in a child PowerShell that prints its exit code, as `execute-step` item 5 does, so an environment variable or a location it sets reaches none of your later commands: with PowerShell, `pwsh -NoProfile -NonInteractive -Command '<command>'; "exit=$LASTEXITCODE"`, and with Bash, `pwsh -NoProfile -NonInteractive -Command '<command>'; echo "exit=$?"`, where `<command>` is the Done-when command exactly as the step writes it, with each `'` written `''` for PowerShell or `'\''` for Bash, and judge the result by that `exit=` line alone. When the Context for the executor has a `- Prelude:` line, `<command>` starts with its command, `<prelude>`, dot-sourced in that child PowerShell: `$global:LASTEXITCODE = 0; try { . <prelude> } catch { $_; "prelude failed"; exit 2 }; if (-not $? -or $LASTEXITCODE) { "prelude failed"; exit 2 }; <the Done-when command>`. When it exits 2 and the output's last line, apart from any exit code your shell adds, is `prelude failed`, the check never ran: stop, show me the prelude's error, and say to fix the `- prelude:` line in the `## Landing` section of `AGENTS.md`, or the script it names, and the plan's `- Prelude:` line.
3. Passed: mark the step `[x]` if the subagent did not. Run `git status`: a changed file the step does not list is a deviation to resolve before you commit. Then read the step's diff against its Change, `git diff` for each file the step lists and the whole of each file it creates, setting aside the copies a generator the step runs writes, which the checks compare with their sources: an edit the Change doesn't ask for is a deviation too, in a file the step lists as well, even when the Done-when passed. Hand a step with such an edit to the re-plan subagent as item 4 says, naming the edit, so the re-plan keeps it in the step or reverts it. When it returns, treat the step as item 4 treats one the re-plan completed: run its Done-when again and, when it passes, go on below before you commit, without delegating the step again. Then stage only the files the step lists, with `git add <those files>` — never `git add -A` or `git add .`, and never `PLAN.md`, which stays untracked and is never committed or pushed — run `git commit -m "Plan step N: <title>"`, and continue with the next step. When the step changed no file and no merge is in progress, as for a check step that only runs the build or the tests, `git status --porcelain` and `git rev-parse -q --verify MERGE_HEAD` both print nothing: make no commit, and say `no commit: the step changed no file` in its row of the summary table. Never make it an empty commit: `ship-plan` drops empty commits with `git rebase -f --no-keep-empty` before a plan's first push, so such a commit would stay on some branches and not on others.
4. Escalated (`[?]`) or failed: hand the re-plan to the re-plan subagent above, with the plan's folder, the step number, the step's `- Escalation:` note or the failing Done-when output, and your diagnosis, and tell it to follow `replan-step` for that step. It rewrites or splits the step, or, when the work matches the step's Change and only its Done-when is wrong, such as a command with a syntax fault or one that fails on lines the step doesn't touch, corrects the Done-when alone and completes the step itself; it records any decision under Decisions, removes the Escalation line and resets the step to `[ ]` unless it completed it, and, when `PLAN.md` has an `Issue:` line and the re-plan changed the Decisions or added or removed steps, posts the comment `replan-step` item 7 gives on each issue that item names, with `gh issue comment <number> --body-file <file>`: post none yourself. When it returns with the step still marked `[?]`, because the step needs a decision beyond its authority, as `replan-step` item 4 says, make no commit and delegate nothing: stop, and show me its Escalation line and the route it names, as the decision left for me. Otherwise, when it returns, run `git commit --allow-empty -m "Re-plan step N: <title>"` (the plan is untracked, so this commit only records the re-plan), and delegate the step again. When it completed the step itself and marked it `[x]`, run its Done-when command and commit it as items 2 and 3 say instead. When it stops to ask, stop and show me its question. {{PROMPT:_github-rest}}
5. Stop and ask me when a step has been re-planned twice and still does not pass, or when re-planning would change the Goal or Out of scope.

Make code changes yourself only as a last resort, after a step has been re-planned twice, and say so in the summary. Finish with a table of step, result, delegations, re-plans and notes, then give the next command: `/review-plan-diff`, or `/review-plan-diff <worktree name>` from another session.
