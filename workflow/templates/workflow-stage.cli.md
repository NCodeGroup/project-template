---
name: workflow-stage
description: Run a stage of a workflow command other than planning, such as review-plan-diff, ship-plan or finish-plan, on Sonnet. Use when a coordinating workflow command hands such a stage to a subagent.
model: {{CLI_STAGE_MODEL}}
user-invocable: false
---
{{PROMPT:_stage-agent}}
