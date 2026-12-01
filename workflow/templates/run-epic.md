---
description: Take an epic in this repository from open to closed, one reconcile pass per run — work out each story's stage from GitHub, advance each by at most one action through run-issues-all-in, run-feedback, ship-plan and finish-plan, and keep one status comment on the epic
argument-hint: The epic in this repository, such as #12, and push-branch:<name> to push through a session's designated branch
role: orchestrator
append-format: false
targets: Claude
---
Run one pass over this epic's stories, in this session:

{{INPUT}}

You coordinate. Each action follows a workflow command: read its installed file, `.claude/commands/<name>.md` in the repository, or `~/.claude/commands/<name>.md` when the repository has none, and follow its body after the front matter yourself, in this session, with the request and the changes Actions below gives. Where a command you follow sleeps between checks, run `Start-Sleep -Seconds 300` as a background command, and check again when it finishes.

{{PROMPT:_run-epic-body}}
