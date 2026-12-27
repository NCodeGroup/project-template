---
description: Run address-feedback on one pull request round after round until it merges or closes — fix, push, comment /review so NCode Review reviews the new commits, wait for its review and new comments, and recommend the merge
argument-hint: The pull request, such as #42, owner/repo#42 or its URL, optionally only:<login> or exclude:<login>, wait:<hours> to change the 24-hour wait with nothing to answer, and push-branch:<name> for a session's designated branch
role: orchestrator
append-format: false
targets: Claude
---
Handle every open comment and discussion on this pull request, round after round, in this session, until it merges or closes:

{{INPUT}}

You coordinate. Each round is one pass of `address-feedback`: read its installed file, `.claude/commands/address-feedback.md` in the repository, or `~/.claude/commands/address-feedback.md` when the repository has none, and follow its body after the front matter yourself, in this session, with the request above less its `wait:<hours>` word, and with the changes listed under Each Pass below. When that file opens with a list of parts, read it whole first, then each part its list names whose case applies, whole, from the folder its note names, as its note says, judging each case by this pass with the changes under Each Pass; a file with no such list is one file, read whole. Between passes, run the watcher that Watch the Pull Request below gives as a background command, and run the next pass when it ends; where that section says to sleep instead, run `Start-Sleep -Seconds <wait>` as a background command, with the `<wait>` that Watch the Pull Request below gives, and run the next pass when it finishes.

{{PROMPT:_run-feedback-body}}
