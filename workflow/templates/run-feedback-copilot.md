---
description: Run address-feedback on one pull request round after round until it merges or closes — fix, push, comment /review so NCode Review reviews the new commits, wait for its review and new comments, and recommend the merge
argument-hint: The pull request, such as #42, owner/repo#42 or its URL, optionally only:<login> or exclude:<login>, wait:<hours> to change the 24-hour wait with nothing to answer, and push-branch:<name> for a session's designated branch
role: orchestrator
append-format: false
targets: VSCode, CopilotCli
command: run-feedback
---
Handle every open comment and discussion on this pull request, round after round, in this session, until it merges or closes:

{{INPUT}}

You coordinate. Each round is one pass of `address-feedback`: read its installed file, `.github/skills/address-feedback/SKILL.md` in the repository; else `.github/prompts/address-feedback.prompt.md`; else `~/.copilot/skills/address-feedback/SKILL.md`, and follow its body after the front matter yourself, in this session, with the request above less its `wait:<hours>` word, and with the changes listed under Each Pass below. When that file is a `SKILL.md`, it is in parts: read it whole first, then each part its list names whose case applies, whole, from the `references/` folder beside it, as its note says, judging each case by this pass with the changes under Each Pass; the prompt file is one file, read whole. Between passes, run the watcher that Watch the Pull Request below gives in the background, in the shell tool's asynchronous mode, and run the next pass once it ends, reading its output then; where that section says to sleep instead, run `Start-Sleep -Seconds <wait>` in the foreground, with the `<wait>` that Watch the Pull Request below gives and a timeout of at least `<wait>` + 30 seconds where the shell tool takes one, and run the next pass once it returns.

{{PROMPT:_run-feedback-body}}
