---
description: Take an epic from open to closed across the repositories its Repositories callout names, one reconcile pass per run or passes back to back on autopilot — work out each story's stage from GitHub, advance each by at most one action through run-issues-all-in, run-feedback, ship-plan and finish-plan, and keep one status comment on the epic
argument-hint: The epic, such as #12 in this repository or NCodeGroup/planning#7 in another; mode:pass or mode:autopilot to choose one pass or passes until the epic closes without being asked; parallel:<n> to keep up to that many stories in progress in each repository, 1 to 5, two by default; protected:yes to authorize edits to protected paths from the start for each story whose action this session takes; and push-branch:<name> to push through a session's designated branch
role: orchestrator
append-format: false
targets: Claude
---
Run this epic's stories, one pass or, on autopilot, passes until it closes, or one worker's action, in this session:

{{INPUT}}

You coordinate. Each action follows a workflow command: read its installed file, `.claude/commands/<name>.md` in the clone of the story's repository, or `~/.claude/commands/<name>.md` when the repository has none, and follow its body after the front matter, with the request and the changes Actions below gives. When that file opens with a list of parts, it is read whole first, then each part its list names whose case applies, whole, from the folder its note names, as its note says, judging each case by the action with its request and changes, and a subagent you hand the action to is told the same; a file with no such list is one file, read whole. Follow `run-issues-all-in` and `run-feedback`, which start subagents of their own, yourself, in this session. Hand `ship-plan` and `finish-plan` to a subagent on Sonnet, as ADR-0097 in `docs/decisions/project-template/` says: the Agent tool, `subagent_type: general-purpose` and `model: sonnet`. Give it the absolute path of the folder it works in, the command file, its request and changes, tell it to work only in that folder, and tell it that the command's worktree section is done and never to call `EnterWorktree` or `ExitWorktree`. Where a command you follow waits between checks on its watcher, run the watcher as a background command, and check again when it ends; where it sleeps instead, run `Start-Sleep -Seconds <wait>` as a background command, with the `<wait>` its Watch the Pull Request section gives, and check again when it finishes.

{{PROMPT:_run-epic-body}}

{{PROMPT:_run-epic-cloud}}
