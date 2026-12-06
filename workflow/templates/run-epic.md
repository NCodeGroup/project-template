---
description: Take an epic from open to closed across the repositories its Repositories callout names, one reconcile pass per run or passes back to back on autopilot — work out each story's stage from GitHub, advance each by at most one action through run-issues-all-in, run-feedback, ship-plan and finish-plan, and keep one status comment on the epic
argument-hint: The epic, such as #12 in this repository or NCodeGroup/planning#7 in another; mode:pass or mode:autopilot to choose one pass or passes until the epic closes without being asked; parallel:<n> to keep up to that many stories in progress in each repository, 1 to 5, two by default; and push-branch:<name> to push through a session's designated branch
role: orchestrator
append-format: false
targets: Claude
---
Run this epic's stories, one pass or, on autopilot, passes until it closes, or one worker's action, in this session:

{{INPUT}}

You coordinate. Each action follows a workflow command: read its installed file, `.claude/commands/<name>.md` in the clone of the story's repository, or `~/.claude/commands/<name>.md` when the repository has none, and follow its body after the front matter yourself, in this session, with the request and the changes Actions below gives. Where a command you follow sleeps between checks, run `Start-Sleep -Seconds <wait>` as a background command, with the `<wait>` its Watch the Pull Request section gives, and check again when it finishes.

{{PROMPT:_run-epic-body}}

{{PROMPT:_run-epic-cloud}}
