---
description: Take every issue named into one plan and one draft pull request in one session — no questions, every follow-up and finding fixed in that pull request, protected paths included for named issues or a filter run with protected:yes, a review after every push but the one that opens the pull request, no caps — recommend the merge once it is clean, then watch it until it merges or closes
argument-hint: Issues to run in one pull request, such as #42 #43, or a filter such as label:bug, epic:#12 or epic:<owner/repo>#12, wait:<hours> to change the 24-hour wait after the merge recommendation, protected:yes to authorize edits to protected paths from the start, also with a filter, max-issues:<n> to take only the first <n> ready issues a filter finds, and push-branch:<name> to push through a session's designated branch
role: orchestrator
append-format: false
targets: Claude
---
Take these issues from plan to a clean draft pull request, all of them in one plan and one pull request, in this session, and watch it until it merges or closes:

{{INPUT}}

This is `run-issues` with its answers given and its caps lifted. Read its installed file, `.claude/commands/run-issues.md` in the repository, or `~/.claude/commands/run-issues.md` when the repository has none, and follow its body after the front matter yourself, in this session, with the request above and the changes below. When that file opens with a list of parts, read it whole first, then each part its list names whose case applies, whole, from the folder its note names, as its note says, judging each case by this run with the changes below; a file with no such list is one file, read whole.

{{PROMPT:_run-issues-all-in-body}}
