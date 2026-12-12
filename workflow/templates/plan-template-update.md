---
description: Plan this project's update to a newer version of its project template, from a trial run of the update
argument-hint: Optional template version, such as v0.14.0, and any answers to change
role: planner
append-format: true
worktree: create
---
Plan this project's update to a newer version of the project template it was made from:

{{INPUT}}

{{PROMPT:_template-update-trial}}
{{PROMPT:_template-update-steps}}
{{PROMPT:_template-update-gaps}}

## Dependent Issues

{{PROMPT:_dependent-issues}}
