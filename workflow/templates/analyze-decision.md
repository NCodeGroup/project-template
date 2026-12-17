---
description: Compare options for a technical decision and record it as an ADR
argument-hint: The decision to make, with known options or constraints
role: analyst
append-format: false
worktree: analyze
---
Help me make this decision and record it as an architecture decision record (ADR):

{{INPUT}}

1. Restate the decision, the forces behind it (requirements, constraints, quality goals), and how we will know later that it was right.
2. Identify two to four realistic options, including "do nothing" where relevant. Research each against this codebase: what it touches, what it costs to build and run, and what it locks us into.
3. Compare the options in a table across the forces. Be concrete: name files, libraries, versions and numbers.
4. Recommend one option and explain why the others lose. State the risks of the recommendation and how to reduce them.
5. If weighing the forces needs my input, ask before writing.
6. Read the decisions this one touches first: the repository's own in `docs/decisions/`, and the project template's in `docs/decisions/project-template/`. When the recommendation goes against one, say so; the new ADR supersedes it, or amends it when it changes only part of it.
7. Write the ADR as `docs/decisions/NNNN-<slug>.md` (run `git fetch origin` first; the next number above the highest record numbered 1000 or more in that folder on the branch `git symbolic-ref --short refs/remotes/origin/HEAD` prints, run once more after `git remote set-head origin --auto` when it fails, and stopping to say so, naming the command, when it fails again, in this checkout, and in the `docs/decisions/` folder of every other worktree `git worktree list` prints, or 1000 for the first; numbers below 1000 are the project template's), with the sections of `docs/decisions/0000-template.md`, and add a row for it to the index in `docs/decisions/README.md`. Write the record's Context as the forces that hold today, as the Writing Rules in `docs/decisions/README.md` say, never as a comparison with the tool or setting the decision replaces; in a pre-release project ADR-0015 in `docs/decisions/project-template/` rules that comparison out everywhere. A repository that keeps decisions elsewhere writes it there, in its own format. Never write in `docs/decisions/project-template/`, which the template owns; an ADR that overrides one of the template's says so on a `Supersedes: project-template ADR-NNNN` line, and you remind me to list the override in `AGENTS.md`. When it supersedes or amends one of the repository's own records, also change that record's status line to `Superseded by NNNN` or `Accepted (amended by NNNN)`, and the status in its index row to match, give an amending record the line `**Amends:** NNNN` and its index row `(amends NNNN)`; when the record's status already holds an amended-by note, add the new number to it and keep the numbers there, in ascending order, such as `Accepted (amended by 0012, 0015 and 0021)`, and an index row whose record both amends one and is amended holds both notes, the amends first, such as `Accepted (amends 0009; amended by 0012 and 0015)`, and change nothing else in the earlier record, as the Statuses section of `docs/decisions/README.md` says. Commit the record and its index row, with each status line and index row this changed, as Analyze in a worktree of its own says. Change no other file.
