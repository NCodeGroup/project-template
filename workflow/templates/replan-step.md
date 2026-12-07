---
description: Re-plan a PLAN.md step the executor escalated ([?]) or failed ([!]), then hand it back
argument-hint: Step number, plus the error or escalation note if you have it
role: planner
append-format: false
worktree: join
---
A step of `PLAN.md` came back from the executor: it escalated the step (marked `[?]` with an `- Escalation:` note) or failed it (marked `[!]`).

Step and details (may be empty): {{INPUT}}
If that is empty, take the first step marked `[?]` or `[!]`.

You are the planner. Do the deep reasoning the executor must not do, then hand the step back for execution.

1. Read `PLAN.md`, the step and its Escalation note, and the current state of the files it touches — `git status` and `git diff` show any partial work.
2. If the step failed, run its Done-when command and read the failure. When the Context for the executor has a `- Prelude:` line, run its command first in the same PowerShell, dot-sourced, as the executor does: `$global:LASTEXITCODE = 0; try { . <prelude> } catch { $_; "prelude failed"; exit 2 }; if (-not $? -or $LASTEXITCODE) { "prelude failed"; exit 2 }; <the Done-when command>`, where `<prelude>` is that line's command. When it exits 2 and the output's last line, apart from any exit code your shell adds, is `prelude failed`, the check never ran, and the step isn't what failed: stop, show me the prelude's error, and say to fix the `- prelude:` line in the `## Landing` section of `AGENTS.md`, or the script it names, and the plan's `- Prelude:` line. Leave the step as it is.
3. Decide why it came back, with evidence: the step was ambiguous, too big, wrong about the code, missing context, needs a redesign, has only a wrong Done-when, or is beyond the executor model.
4. Fix the plan rather than the code:
   - Ambiguous or wrong about the code: rewrite the step with exact files, symbols and behavior.
   - Too big: split it into smaller steps and renumber the steps after it.
   - Missing context: add it to Context for the executor or to the step.
   - Needs a redesign: make the design decision, record it under Decisions, and update every later step it affects.
   - Only the Done-when is wrong: the step's Change is right, and its check fails on something the step doesn't change, such as a syntax fault in the command or lines of a file the step never touched: correct the Done-when alone, so it checks only what the step changes, and record why under Decisions. When the step's work is in place and matches its Change, run the corrected Done-when as item 2 runs a check, and mark the step `[x]` when it passes, as for a step you completed.
   - Beyond the executor model: implement only this step yourself, run its Done-when command, and mark it `[x]`.
5. Keep or revert the partial work deliberately — say which, and run `git checkout -- <files>` when reverting.
6. Remove the step's `- Escalation:` line (its outcome now lives in the step or under Decisions) and change the heading marker back from `[?]` or `[!]` to `[ ]`, unless you completed the step.
7. When `PLAN.md` has an `Issue:` line under its title and this re-plan changed the Decisions or added or removed steps, post a short comment yourself, one comment per issue, on each issue that the `- Issue:` line of each step it changed, added or removed names, or on each issue on the plan's `Issue:` line when such a step has no `- Issue:` line or the re-plan changed the Goal or Out of scope: `Re-plan of step N` and two to five lines on what changed and why, without the full plan. Run `gh issue comment <number> --body-file <file>`, with the text in a temporary file outside the repository. When posting fails, say so in your report. A re-plan that only rewords or clarifies a step posts nothing. {{PROMPT:_github-rest}}
8. Report what changed and why, then hand the step back for execution. If `git log --oneline` already shows two "Re-plan step N" commits for this step, stop and ask me instead of re-planning a third time.
