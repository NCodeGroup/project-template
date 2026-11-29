A story's body has these parts, in this order, the sections the organization's issue forms ask for (ADR-0042 in `docs/decisions/project-template/`):

- The Repositories callout, when its work needs another repository, as Repositories Needed says, then any `Blocked by` callout.
- `Part of #<epic>.` as its first line after the callouts, when it belongs to an epic; `Part of <owner/repo>#<epic>.` when the epic is in another repository, unless that repository is private, such as the planning repository: then it has no `Part of` line, as the visibility rule below says.
- `## What`: the outcome, the rules and decision records it builds on, and how its acceptance is checked. A bug's What says what happens, what should happen instead and how to reproduce it.
- `## Not in this issue`: what it leaves out, naming the story that takes each part, when one does.
- `## Depends on`: the issues it is blocked by, such as `#41, #42.`, or `Nothing.`

The visibility rule: a story under an epic in a private repository, such as the planning repository that the Landing section's `planning` line names, stands on its own, as ADR-0057 in `docs/decisions/project-template/` says. Its outcome, scope and acceptance are written as if the epic weren't there; it names the epic only through its sub-issue link, never by a `Part of` line, its number, its title or its text; and it never quotes or summarizes the epic's, or its design's, security, direction, priority or timing text beyond what the story needs to stand on its own. Its Repositories callout names the planning repository, which holds its epic.

An epic's body opens with the Repositories callout when its stories need a repository other than its own, listing every one they need with the stories that need it. Then it has `## Goal`, then `## Design`, a link to its design in `docs/designs/` or `None.`, then `## Stories`. Once its stories are filed, Stories says that they are the epic's sub-issues, in the order their "blocked by" links give, and lists none of them. An epic in the planning repository names, in that callout, each product repository its stories land in.
