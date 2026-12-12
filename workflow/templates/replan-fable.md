---
description: Re-plan a failed or escalated PLAN.md step on Fable (Claude Code only)
argument-hint: Step number, plus the error or escalation note if you have it
role: fable-planner
append-format: false
worktree: join
targets: Claude
---
Use this when `/orchestrate-plan` re-planned a step on Opus twice and it still comes back marked `[?]` or `[!]`, or when the step needs a design Opus can't settle. It re-plans that one step on Fable, as `/replan-step` does.

{{PROMPT:_fable-legwork}}

For a step, the legwork is its evidence: the failing output of its Done-when command, the escalation note, and what each earlier `Re-plan step <N>` commit changed, from `git log --grep "Re-plan step <N>"`.

{{BODY:replan-step|{{INPUT}}}}
