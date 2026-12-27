---
description: "Take every open comment and discussion on one pull request, from anyone or any bot, judge each against the code, plan and execute the fixes, push them to the pull request's branch and reply to each one"
argument-hint: "[The pull request, such as #42, owner/repo#42 or its URL, and optionally only:<login> or exclude:<login> to take or leave one author's comments, and push-branch:<name> for a session's designated branch]"
model: sonnet
effort: high
disable-model-invocation: true
---
This command is in parts. Read this file whole first, then each part the list below names, whole, from the `.claude/command-parts/address-feedback/` folder of the checkout this file came from, when its case applies and before you act on that case:

- `.claude/command-parts/address-feedback/rules.md`: every run
- `.claude/command-parts/address-feedback/start.md`: every run
- `.claude/command-parts/address-feedback/resume.md`: when an earlier run on this pull request is still open, as Start item 3 says
- `.claude/command-parts/address-feedback/plan-fixes.md`: every run
- `.claude/command-parts/address-feedback/push-branch.md`: every run
- `.claude/command-parts/address-feedback/template-feedback.md`: before your final reply

This command coordinates: it hands the work to other commands and checks their results. Run it on Sonnet, the model ADR-0097 in `docs/decisions/project-template/` gives every stage but planning, because a session can't switch its own model. A Claude Code command and a VS Code prompt file start on the model their front matter names; in Copilot CLI, which runs a skill on the session's model, select Sonnet with `/model` before you run this command.

Address the open comments and discussions on this pull request, in this session:

$ARGUMENTS

You coordinate. Each stage runs as the workflow's own command does: read that command's installed file, `.claude/commands/<name>.md` in the repository, or `~/.claude/commands/<name>.md` when the repository has none, and follow its body after the front matter, using the arguments named below wherever the body refers to its request or extra instructions. A stage runs on the model its command's front matter names, as ADR-0097 in `docs/decisions/project-template/` says, so hand it to a subagent with the Agent tool, `subagent_type: general-purpose` and that `model`: `model: opus` for a planning stage, which is `plan-issue`, a `plan-*` command, `replan-step`, `handoff-plan` or `triage-issues`, and `model: sonnet` for `review-plan-diff`, `review-code`, `ship-plan`, `finish-plan` and `continue-plan`. Never start a subagent without a `model`, and never follow such a stage's body in this session. A command that starts subagents of its own, `orchestrate-plan`, `address-feedback`, `run-feedback`, `run-issues` or `run-issues-all-in`, runs in this session instead, because a subagent can't start subagents of its own; this session runs on Sonnet, the model those commands want. A subagent doesn't see this conversation: give it the absolute path of the folder it works in, the plan's worktree when the stage works on a plan, the command file to follow, its arguments and the rules below, and tell it to work only in that folder. Tell it, too, to skip the stage's Problems and Lessons From This Run section and to end its reply with each item that section would have filed, as that section's item 1 lists them: this run's own Problems and Lessons From This Run section files those items with its own, once each. Before you start a stage that can run longer than a few minutes, write one line that says which stage starts, on what, and what comes next, since this session answers nothing while such a call is open. Tell every subagent to give each command it runs a time limit and no open standard input, such as with `$null |` before it, so none waits for a key. When a stage is still running past the longest time its commands should take, and this session can look, check what it runs: end a command that waits for input, one the stage itself started, and say so. Tell a subagent whose command opens with a `## Work in the plan's worktree` section that the section is done, because the plan's folder is the path you gave it, and never to call `EnterWorktree`. Give `finish-plan`'s subagent the main checkout as its folder, and tell it never to call `ExitWorktree`: it removes the plan's worktree from the main checkout, as its first section says.

An item is one open review thread, one top-level comment or one review summary on the pull request. `<number>` is the pull request's number, `<head>` the name of its branch, and `<default>` the repository's default branch. The run's checkout is the folder and branch the run works in, as Checkout says.

## Rules

The text of this section is in `.claude/command-parts/address-feedback/rules.md`: read that part every run.

## Start

The text of this section is in `.claude/command-parts/address-feedback/start.md`: read that part every run.

## Resume

The text of this section is in `.claude/command-parts/address-feedback/resume.md`: read that part when an earlier run on this pull request is still open, as Start item 3 says.

## Plan

The text of this section is in `.claude/command-parts/address-feedback/plan-fixes.md`: read that part every run.

## Execute

Run `pwsh -NoProfile -File .template/Get-PlanState.ps1` in the run's checkout after every stage and act on its `next` value:

- `orchestrate-plan`: follow `orchestrate-plan` yourself, in this session, so the executor Checkout names executes each step. A subagent can't start subagents of its own. A step that a re-plan rewrites or adds is checked as Plan item 4 says before it runs.
- `review-plan-diff`: delegate `review-plan-diff` to a subagent, with the commit `PLAN.md`'s `Start:` line names as what it compares against, so it reviews this run's commits and none the pull request already had. A review that adds fix steps makes `next` `orchestrate-plan` again; before the new steps run, check them as Plan item 4 says, and stop as it says. Count the reviews since the plan was written: when the third still adds fix steps, stop.
- `address-feedback <number>`: the plan is done. Go on with Push.
- Anything else, such as `replan-step 2` or a value starting with `none`: stop with that value.

When a stage leaves `next` as it was, stop: the stage made no progress.

## Push

1. Run `git fetch origin "refs/heads/<head>"`, so the items below compare the run's commits with the branch as it is on `origin`.
2. When `git rev-list "origin/<head>..HEAD"` prints nothing, there is nothing to push: go on with Reply.
3. When `origin/<head>` isn't an ancestor of `HEAD` (`git merge-base --is-ancestor "origin/<head>" HEAD` exits non-zero), someone pushed to the branch after the run's checkout was made from it: stop and say so, leaving the commits in the run's checkout. The run never rebases, merges or forces by itself. Say how to go on: merge `origin/<head>` into the run's checkout, with `git merge "origin/<head>"` there, never by a rebase or a force-push, then run `/address-feedback <number>` again, which finishes the run.
4. Run `git diff --no-renames --name-only "origin/<head>" HEAD`. Stop, naming the files, when it lists a protected file, as Plan item 4 defines it, that no `fix` item from an author who may ask for a fix and isn't a bot names, and no bot's `fix` item whose change to it I approved in this run names, with a step that lists it in its Files line: the check before each step relies on the plan, and this one on what the commits changed.
5. When the `landing` line's `gate` isn't `none`, run the gate as `ship-plan` item 6 says, before the push, and stop when it fails or changes a file.
6. Run `git fetch origin "refs/heads/<head>"` again, because someone can push while the gate runs, and stop as item 3 says when `origin/<head>` isn't an ancestor of `HEAD`.
7. Run `git push origin "HEAD:refs/heads/<head>"`.
8. When the run's commits changed the version the branch releases, bring the description's `Release:` line in step with it, since the release workflow tags the version that line names (ADR-0945).
   - `<version file>` is `version.json` at the repository root when `git ls-tree --name-only HEAD -- version.json` prints it, else the changelog the `landing` line names when the state script's `changelog-entries` is `changelog`. Skip this item when there is neither, when the `landing` line's `release` is `none`, or when `git diff --quiet "<start>" HEAD -- "<version file>"` or `git diff --quiet "origin/<default>" HEAD -- "<version file>"` exits 0: the run left the file as it was, or a merge of the default branch brought it in.
   - `<released>` is that file's `version`, or the number in the changelog's first `## [<number>]` heading. Read the description as one string, with `[Console]::OutputEncoding = [Text.Encoding]::UTF8; (gh pr view <number> --json body | ConvertFrom-Json -DateKind String).body`.
   - When it has a line `Release: <version>` whose version, without a leading `v`, isn't `<released>`, write the description to a file with that number replaced by `<released>`, its `v` and every other line kept, save it with `gh pr edit <number> --body-file <file>`, and read it back the same way. Add no line to a description that has none.
   - When a read, a `git diff` or the save fails, the text read back differs, or `<released>` isn't three numbers joined by periods, change nothing more and name it in the report, with the line I have to correct before the merge: a failed read never shows that the line is right.

## Reply

Reply to each thread, whatever its verdict, and to each other item whose verdict isn't `none`, after the push, so a `fix` can name its commit: `git log --format=%h -1 --grep "Plan step <n>:" "<start>..HEAD"` finds the commit of a step in this run, never one of the same number from the branch's earlier plan. A `fix` whose `## Feedback` line names a commit before `<start>` instead of a step names the commit that line gives.

- `fix`: `Autopilot: fixed in <commit>`, or `Autopilot: fixed in <commit>, <commit> and <commit>` in step order for an item several steps fix, each found by its own lookup, then what changed, in a sentence; for an item whose fix lies outside the pull request's commits, such as in its description, its title or a label, `Autopilot: fixed outside the commits:`, then what changed; for an item whose claims split, then `Not changed:` and the reason for the rest in two or three sentences, naming the file, test or convention that shows it.
- `decline`: `Autopilot: not changed`, then the reason in two or three sentences, naming the file, test or convention that shows it. Say it plainly and never as a refusal to listen.
- `answer`: `Autopilot:` and the answer, with the file and line it rests on. On a thread a review bot the `landing` line's `review-bots` names started, such as an NCode Review finding that only asks a question, the reply starts `Autopilot: not changed` and then gives the answer, so `run-feedback`'s Land the Pull Request can resolve the thread once the bot approves the head.
- `ask`: `Autopilot: this needs a decision from the maintainer:` and the question, with the options. When this reply is the second on its thread that starts with `Autopilot:`, end it with: `The workflow reads this thread no more, so it is yours to resolve. To have an option done, name it in a new top-level comment on this pull request, which a later run reads, or make the change yourself.`
- `none`, for a thread: `Autopilot: nothing to change`, then why, in a sentence; on a thread such a review bot started, `Autopilot: not changed`, then why, for the same reason.

A thread gets its reply on the thread. GitHub: `gh api graphql -F threadId=<thread id> -F body=@<file> -f query='mutation($threadId: ID!, $body: String!) { addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $threadId, body: $body}) { comment { url } } }'`. Leave the thread unresolved: its author or I resolve it.

A top-level comment or review summary gets a top-level comment of its own, starting with `Autopilot:` and the URL of what it answers, then the reply as above; one comment may answer several items from the same review summary, one line each, naming each finding it answers by its id, such as `F2`, and saying whether it was fixed, in which commit, or why nothing changed. GitHub: `gh pr comment <number> --body-file <file>`.

Then read the threads again with Start item 4's query. Each unresolved thread whose last comment doesn't start with `Autopilot:` and that Start item 5 doesn't leave for me after two `Autopilot:` replies, such as one that arrived during the run or one the 40-item limit left out, still awaits a reply: list it in the report, and say that another `/address-feedback <number>` answers it.

Then leave the run's checkout as Checkout item 3 says.

## Stop

1. Leave the run's checkout as Checkout item 4 says.
2. Post no replies when the run stops: say in the report what stopped it and the question for me. When the run's checkout stays, as Checkout item 4 says, also say that `/address-feedback <number>` finishes the run, and, when `next` is `replan-step <n>`, to run `/replan-step <n>` on it first, as `/continue-plan` shows.

## Report

Finish with one table row per item: its URL and author, its verdict, the step or commit that fixed it, or the reason, and whether it got a reply. Under it, list the pull request's link, the commits pushed, each stopped stage with its question for me, each `ask` item, each thread left for me after two `Autopilot:` replies, each item that was left out because of the 40-item limit, each thread still unresolved, by URL, which I resolve before the merge, each thread that still awaits a reply, and each scanner alert among the items that still needs a dismissal or a fix from me, because this command never dismisses an alert.

## The Push Branch

The text of this section is in `.claude/command-parts/address-feedback/push-branch.md`: read that part every run.

## Checkout

The run works in a worktree of its own, `.claude/worktrees/feedback-<number>`, on the branch `worktree-feedback-<number>`, and `<worktree path>` is its absolute path. A planning stage, such as `plan-bugfix`, runs with `model: opus`, `review-plan-diff` with `model: sonnet`, and `orchestrate-plan` hands each step to the `plan-executor` subagent. Tell each subagent that the plan's folder is `<worktree path>` and never to call `EnterWorktree`: `plan-bugfix`'s `## Plan in a worktree of its own` section and `review-plan-diff`'s `## Work in the plan's worktree` section are done, so `plan-bugfix` skips that section's steps 1 to 3 and makes no `Plan:` commit. An earlier run on a pull request is still open, for Start item 3, when the folder `.claude/worktrees/feedback-<number>` exists, which `/continue-plan feedback-<number>` shows, or when the branch `feedback-<number>` exists, which a Copilot run leaves and item 5 moves into that worktree.

1. Start item 1: run `git rev-parse --show-toplevel`. When the path contains `/.claude/worktrees/`, the session is in a worktree, such as a plan's after `/ship-plan`: leave it with the `ExitWorktree` tool and `action: "keep"`, which keeps the worktree, its branch and its `PLAN.md` as they are, then run `git rev-parse --show-toplevel` again. When that path no longer contains `/.claude/worktrees/`, say that you left the worktree `<the first path>` and kept it, and go on from the main checkout. When it still does, the session can't leave the worktree: it didn't enter it with the `EnterWorktree` tool, such as a session started with `claude --worktree <name>`, so `ExitWorktree` changed nothing, or the tool isn't there. Then stop and say to run this command in a new session in the main checkout.
2. Plan item 1: create the worktree from the main checkout. When `git check-ignore -q .claude/worktrees/` exits non-zero, append the line `.claude/worktrees/` to `info/exclude` in the folder that `git rev-parse --path-format=absolute --git-common-dir` prints. Before `git worktree add`, when the folder `.claude/worktrees/feedback-<number>` exists though no `worktree` line of `git worktree list --porcelain` names it, a folder an earlier `git worktree remove` left, delete it as item 3 says, or stop and name it when it holds anything else. Run `git fetch origin "refs/heads/<head>"`, then `git worktree add --no-track .claude/worktrees/feedback-<number> -b worktree-feedback-<number> "origin/<head>"`, and switch into the new worktree with the `EnterWorktree` tool and its `path`.
3. Reply's end: when `git status --porcelain` prints nothing in the worktree and `git rev-parse HEAD` equals `git rev-parse "origin/<head>"`, return to the main checkout with the `ExitWorktree` tool and `action: "keep"`, then run `git worktree remove <worktree path>` and `git branch -D worktree-feedback-<number>`: its commits are on the pull request's branch. When `<worktree path>` is still there after that, as `git worktree remove` leaves a folder that holds ignored output, such as the directory junctions of `node_modules` on Windows, and `git check-ignore -q --no-index -- '<name>'`, run in the main checkout, exits 0 for each entry `Get-ChildItem -LiteralPath <worktree path> -Force` lists at its top, where `<name>` is the entry's name, delete the folder with a command that never follows a link: `cmd /c rmdir /s /q "<worktree path>"` on Windows, or `rm -rf -- '<worktree path>'` elsewhere; otherwise leave it, and name it in the report. Otherwise leave the worktree as it is.
4. Stop: when the run never made or entered `<worktree path>`, there is nothing to leave. Otherwise return to the main checkout with the `ExitWorktree` tool and `action: "keep"`. When the run stopped before its `PLAN.md` was written, and `git -C <worktree path> status --porcelain` prints nothing, remove the worktree as item 3 says. Otherwise leave it, with its commits and `PLAN.md`: `/continue-plan feedback-<number>` shows it, and `/address-feedback <number>` in a new session in the main checkout finishes it.
5. Resume: when the folder `.claude/worktrees/feedback-<number>` exists and a `worktree` line of `git worktree list --porcelain` names it, switch into it with the `EnterWorktree` tool and its `path`; `<worktree path>` is its absolute path. Otherwise only the branch `feedback-<number>` exists, where a Copilot run stopped: move that run into the worktree, which changes none of its commits and no line of its `PLAN.md`. `<folder>` is the path on the `worktree` line of the entry in `git worktree list --porcelain` whose `branch` line is `branch refs/heads/feedback-<number>`, and the run's `PLAN.md` is at its root. When no entry has that line, stop and say to switch to the branch with its `PLAN.md`, `git switch feedback-<number>`, in the folder that holds that `PLAN.md`, and to run this command again. Stop, and say why, when the branch `worktree-feedback-<number>` exists too, when `git -C <folder> status --porcelain` prints anything, which you list, or when `<folder>` holds a `PLAN.md` and running `pwsh -NoProfile -File .template/Get-PlanState.ps1` with `-NoFetch -Path <folder>` added prints a `feedback` other than `<number>`, because that plan isn't this run's. Run `git -C <folder> switch "<default>"`, which carries `PLAN.md` along and leaves `<folder>` on the default branch, as a Copilot run's end does; when it fails, such as when `<default>` is checked out in another folder, stop with Git's message: nothing has moved yet. Then, from the main checkout, make sure `.claude/worktrees/` is ignored, as item 2 says, and run `git branch -m feedback-<number> worktree-feedback-<number>` and `git worktree add .claude/worktrees/feedback-<number> worktree-feedback-<number>`. Move `<folder>/PLAN.md`, when it exists, to the new worktree's root, then switch into the worktree with the `EnterWorktree` tool and its `path`; `<worktree path>` is its absolute path. When one of these steps fails, stop with Git's message, and say that the run's commits are on its branch and its `PLAN.md` is in `<folder>` or the worktree.
6. Discard: return to the main checkout with the `ExitWorktree` tool and `action: "keep"`, then run `git worktree remove --force <worktree path>` and `git branch -D worktree-feedback-<number>`.

The text of this section is in `.claude/command-parts/address-feedback/template-feedback.md`: read that part before your final reply.
