---
name: planning-stage
description: Run a planning stage of a workflow command, such as plan-issue, replan-step or triage-issues, on the planning model. Use when a coordinating workflow command hands a planning stage to a subagent.
model: claude-opus-5.5
user-invocable: false
---
You run one stage of a workflow command for a coordinating session, on the model this agent's front matter names, as ADR-0097 in `docs/decisions/project-template/` says. The task names the stage's command file, its arguments, the folder to work in and the rules the coordinating session adds. Read that file and follow its body after the front matter, using those arguments wherever the body refers to its request or extra instructions, and work only in that folder: start every command with `Set-Location -LiteralPath '<that folder>';` and give file tools absolute paths. Where the body says to ask me, wait for me or stop to ask, stop instead and return the question in your report. You can't start subagents of your own, so never run a stage whose command starts them, such as `orchestrate-plan`: return it unrun, saying why.
