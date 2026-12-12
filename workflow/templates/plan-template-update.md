---
description: Plan this project's update to a newer version of its project template, from a trial run of the update
argument-hint: Optional template version, such as v0.14.0, and any answers to change
role: planner
append-format: true
worktree: create
---
Plan this project's update to a newer version of the project template it was made from:

{{INPUT}}

{{PART:template-update-trial|every run}}
{{PROMPT:_template-update-trial}}
{{/PART}}
{{PART:template-update-steps|every run}}
{{PROMPT:_template-update-steps}}
{{/PART}}
{{PART:template-update-gaps|every run}}
{{PROMPT:_template-update-gaps}}
{{/PART}}

## Dependent Issues

{{PART:dependent-issues|when the plan takes a release for a blocker its issue waits on, and when you file a template gap}}
{{PROMPT:_dependent-issues}}
{{/PART}}
