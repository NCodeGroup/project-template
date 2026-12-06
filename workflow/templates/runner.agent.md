---
name: {{RUNNER_AGENT}}
description: Run one stage of a workflow command, such as ship-plan or finish-plan, on the reviewer model, for a coordinating session
argument-hint: The stage's command file, its arguments and the folder to work in
model: '{{REVIEWER_MODEL}}'
tools: ['read', 'search', 'edit', 'execute', 'todo']
---
{{PROMPT:_copilot-worktree-join}}

{{PROMPT:_stage-agent}}
