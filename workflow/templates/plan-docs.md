---
description: Plan documentation that the executor model can write
argument-hint: What to document and for whom
role: planner
append-format: true
worktree: create
---
Plan documentation for:

{{INPUT}}

1. Identify the audience and what they need to accomplish with the documentation.
2. Read the code being documented, so every fact in the plan is accurate: names, defaults, options, error behavior, examples that run.
3. List each document or section to write or update, and give the facts it must contain under `## Facts`, in a block of its own, as the plan format says. The executor writes the prose; you supply the facts.
4. Point at an existing document whose structure and tone to follow.
5. Make each Done-when objective: the file exists, it contains the required headings (`Select-String`), links resolve, or the docs build passes.
6. {{PROMPT:_words-unchanged}}
