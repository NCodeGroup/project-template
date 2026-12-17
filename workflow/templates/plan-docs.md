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
3. List each document or section to write or update, and give the facts it must contain under `## Facts`, in a block of its own, as the plan format says. The executor writes the prose; you supply the facts. For a decision record, and for a text whose wording carries a decision or whose every statement the request asks to be checked, give the text whole in its step instead, as the plan format says of a text the plan fixes, and keep under `## Facts` each fact it rests on, with its source and the date you read it, so the review checks the text against them; each step's check then looks for every fact's names and numbers.
4. Point at an existing document whose structure and tone to follow.
5. Make each Done-when objective: the file exists, it contains the required headings (`Select-String`), links resolve, or the docs build passes.
6. {{PROMPT:_words-unchanged}}
7. When the documents are decision records whose options need research, do that research while you plan, and any experiment the choice needs, such as running the programs under each candidate: write each fact under `## Facts`, with its source and the date you read it, and each experiment's method, setup and result there too, so each record, which you give whole, rests on those facts and adds no claim of its own.
8. When the plan's records link each other forward, such as a record that cites one a later step writes, each step's check leaves out the links to records the plan writes later, and a last check-only step, `- Files: none`, follows every link once all the records exist.
