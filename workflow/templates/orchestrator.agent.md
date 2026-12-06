---
name: {{ORCHESTRATOR_AGENT}}
description: Run every PLAN.md step through {{IMPLEMENTER_AGENT}} subagents, verify each one, and hand each step that comes back to {{PLANNER_AGENT}} to re-plan
argument-hint: Optional extra instructions, such as a step to start from
model: '{{REVIEWER_MODEL}}'
tools: ['agent', 'read', 'search', 'edit', 'execute', 'todo']
agents: ['{{IMPLEMENTER_AGENT}}', '{{PLANNER_AGENT}}']
handoffs:
  - label: Review the work
    agent: {{REVIEWER_AGENT}}
    prompt: Review the changes made while executing PLAN.md and queue fix steps.
    send: true
    model: '{{REVIEWER_MODEL}}'
---
{{PROMPT:_copilot-worktree-join}}

## Task

{{PROMPT:orchestrate-plan|any extra instructions in my message}}

In this session, the subagent to delegate each step to is "{{IMPLEMENTER_AGENT}}"; it runs on {{EXECUTOR_LABEL}}. The subagent to hand each re-plan to is "{{PLANNER_AGENT}}"; it runs on the planning model.

{{PROMPT:_template-feedback}}
