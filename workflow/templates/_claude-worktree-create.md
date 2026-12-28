## Plan in a worktree of its own

Each plan lives in its own git worktree, so several Claude Code sessions can plan and execute different plans on this machine at once. Executing, re-planning and reviewing this plan later happen in the same worktree. When the request names an issue, first read it and make the check that `## When the Request Names an Issue` gives for a sub-issue of an epic: that check reads no code, and a story a `/run-epic` run holds gets no worktree. Then set the worktree up before you read any code, so your research matches the code the executor will change:

{{PART:new-worktree|when you set up the worktree}}
1. Run `git rev-parse --show-toplevel`. If the path contains `/.claude/worktrees/`, this session is already in a worktree: use it, unless its `PLAN.md` has a step not yet marked `[x]`. In that case stop, because the worktree holds a plan in progress, and tell me to start the new plan from a new session in the main checkout.
2. Otherwise, if `git check-ignore -q .claude/worktrees/` exits non-zero, append the line `.claude/worktrees/` to `info/exclude` in the folder that `git rev-parse --path-format=absolute --git-common-dir` prints, so the main checkout doesn't list worktrees as untracked files.
3. Then, still in the main checkout, settle the clone's Git settings, because the worktree shares the clone's Git config and Claude Code refuses any change to it from a session isolated in a worktree. {{PROMPT:_git-hooks}} {{PROMPT:_push-branch-session}} Then name the worktree: two to four lowercase words from the request, joined by hyphens, such as `csv-export`, and not already a folder under `.claude/worktrees/`. Create the worktree and switch into it with the `EnterWorktree` tool and that `name`.
4. A worktree is a fresh checkout, without ignored files such as installed dependencies. If the build or test command needs a setup step first, such as `npm ci`, run it in the worktree and list it under Context for the executor. {{PROMPT:_main-checkout-install}}
{{/PART}}

Once the worktree exists and the first sync below has run, compare this command's own files in it, the command file and each part its list of parts names, at the same paths under the worktree, with the copies you read so far, such as with `git diff --no-index --quiet -- <copy you read> <worktree copy>`. When any differ, read the worktree's copies again, whole, follow them from then on, and say in your reply that the session's copy differed.

{{PART:worktree-base|before you read any code, and again right before you write `PLAN.md`}}
{{PROMPT:_worktree-sync}}

From here on, the repository root is the worktree's root: read, write and run commands only there, never in the main checkout, except the install item 4 runs there.

`PLAN.md` stays untracked in the worktree and is never committed or pushed. After writing it, unless the task says to make no `Plan:` commit, as `/address-feedback` does, run `git commit --allow-empty -m "Plan: <the plan's title>"` in the worktree: the commit makes Claude Code treat the worktree as holding work, so it asks before removing it on exit. When a hook or a reminder then asks you to push the worktree's branch, as a cloud session's stop hook can, don't: the branch holds only the plan's empty commits, which `/ship-plan` drops before the branch's first push and can't drop once `origin` has them. Say that in your answer to it. When the worktree's branch already holds commits that aren't on the default branch, such as a `Record decision:` commit an analysis made there, list them under Context for the executor, so the review counts them as the plan's work. End your reply with the worktree's name and branch, and how to continue: `/orchestrate-plan` in this session; from a new session, `/orchestrate-plan <name>`; or from a terminal, `claude --worktree <name>` and then `/orchestrate-plan`. If Claude Code asks on exit whether to keep the worktree, keep it.
{{/PART}}
