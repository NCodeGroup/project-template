---
description: Take an epic from open to closed across the repositories its Repositories callout names, one reconcile pass per run or passes back to back on autopilot — work out each story's stage from GitHub, advance each by at most one action through run-issues-all-in, run-feedback, ship-plan and finish-plan, and keep one status comment on the epic
argument-hint: The epic, such as #12 in this repository or NCodeGroup/planning#7 in another; mode:pass or mode:autopilot to choose one pass or passes until the epic closes without being asked; parallel:<n> to keep up to that many stories in progress in each repository, 1 to 5, two by default; protected:yes to authorize edits to protected paths from the start for each story whose action this session takes; and push-branch:<name> to push through a session's designated branch
role: orchestrator
append-format: false
targets: VSCode, CopilotCli
command: run-epic
---
Run this epic's stories, one pass or, on autopilot, passes until it closes, in this session:

{{INPUT}}

You coordinate. Each action follows a workflow command: read its installed file, `.github/skills/<name>/SKILL.md` in the clone of the story's repository; else `.github/prompts/<name>.prompt.md`; else `~/.copilot/skills/<name>/SKILL.md`, and follow its body after the front matter, with the request and the changes Actions below gives. When that file is a `SKILL.md` with a `references/` folder beside it, it is in parts: it is read whole first, then each part its list names whose case applies, whole, from that folder, as its note says, judging each case by the action with its request and changes, and a subagent you hand the action to is told the same; the prompt file is one file, read whole. Follow `run-issues-all-in` and `run-feedback`, which start subagents of their own, yourself, in this session. Hand `ship-plan` and `finish-plan` to a subagent on Sonnet, as ADR-0097 in `docs/decisions/project-template/` says: in Copilot Chat's Local session, the `runSubagent` tool with the Copilot Runner agent, or the Hybrid Runner when the repository has only the Hybrid agents; in Copilot CLI and Copilot Chat's Copilot session target, the `workflow-stage` custom agent. Give it the absolute path of the folder it works in, the command file, its request and changes, and tell it to start every command with `Set-Location -LiteralPath '<that folder>';`. When this session can't start that agent, stop before the action, say that it wants Sonnet, and ask me to select Sonnet and run the command myself. Where a command you follow waits between checks on its watcher, run the watcher in the background, in the shell tool's asynchronous mode, and check again once it ends, reading its output then; where it sleeps instead, run `Start-Sleep -Seconds <wait>` in the foreground, with the `<wait>` its Watch the Pull Request section gives and a timeout of at least `<wait>` + 30 seconds where the shell tool takes one, and check again once it returns.

{{PROMPT:_run-epic-body}}
