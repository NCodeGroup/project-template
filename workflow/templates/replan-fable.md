---
description: Re-plan a failed or escalated PLAN.md step on Fable (Claude Code only)
argument-hint: Step number, plus the error or escalation note if you have it
role: fable-planner
append-format: false
worktree: join
targets: Claude
---
Use this when `/orchestrate-plan` re-planned a step on Opus twice and it still comes back marked `[?]` or `[!]`, or when the step needs a design Opus can't settle. It re-plans that one step on Fable, as `/replan-step` does.

This is the re-plan a step goes to after two on Opus, so the limit in the last item below, the one that stops and asks instead of re-planning a third time, reads four, not two: stop and ask me when the plan's branch holds four `Re-plan step N` commits or Decisions lines for this step, counted as that item counts them, the two on Opus and two on Fable.

{{PART:fable-legwork|every run}}
{{PROMPT:_fable-legwork}}
{{/PART}}

For a step, the legwork is its evidence: the failing output of its Done-when command, the escalation note, and what each earlier `Re-plan step <N>` commit changed, from `git log --grep "Re-plan step <N>" "origin/<default>..HEAD"`, where `<default>` is the `default` value `{{STATE_SCRIPT}}` prints.

{{BODY:replan-step|{{INPUT}}}}
