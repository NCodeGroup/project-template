# 0078. The epic runner is a bounded reconcile pass over state on GitHub

- **Status:** Accepted
- **Date:** 2026-12-02

## Context

`/run-epic` takes an epic ([ADR-0042](0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)) from
open to closed: it starts each story through `/run-issues-all-in`, answers its pull request's reviews through
`/run-feedback`, lands it through `/ship-plan` and `/finish-plan`, and checks the runs on its merge commit. An epic's
stories take days and can span repositories ([ADR-0050](0050-an-issue-names-the-repositories-its-work-needs.md)), so the
work outlives any one session: a cloud session ends, a PC sleeps, a person starts another session. Its stories wait on
people, review bots, checks and releases, and an agent that acts on them unattended needs limits that a person sets and
can see.

## Decision

`/run-epic` works by four decisions.

1. **A reconcile pass.** Each run is one pass: it works out every story's stage (Waiting, Ready, In progress, Clean,
   Queued, Merged, Done or Stopped) from what it reads, advances each story by at most one action, writes the status
   comment and ends. A pass that finds nothing changed changes nothing and posts nothing, so any session can run it
   again at any time, and each pass picks up where the last one stopped. One action per story is the only lock: a pass
   that starts a story records the story's `started` time in the status comment before it acts, so a pass in another
   session sees it taken.
2. **State lives on GitHub.** The state is the epic and its stories, their sub-issue and "blocked by" links, their pull
   requests, check runs, reviews and review threads, the Actions runs on each merge commit and the releases a blocker
   published. The epic's status comment, `Autopilot: epic status`, is a view of that state plus the counts GitHub
   doesn't keep, in its JSON block: each story's `started`, `attempts`, `green` and `stopped`, and each repository's
   worker where a pass runs child sessions. A pass checks those counts before it trusts them. Nothing lives only in a
   session.
3. **One host session runs the pass.** A session in a main checkout runs it, normally in the repository that holds the
   epic; for an epic in another repository, such as the planning repository
   ([ADR-0057](0057-planning-is-private-and-execution-is-public.md)), it reads the epic through that repository's own
   paths. It attaches each repository the epic's Repositories callout names, and no other, and takes each story's action
   from that repository's clone. Where the tool has child sessions, as a Claude Code cloud session does, it hands each
   repository's actions to one worker of its own, a child session with a clone of that repository alone, and reads the
   worker's result from a comment on the story. In a tool without child sessions, such as Copilot Chat or Copilot CLI,
   the same pass takes each action itself, one story at a time.
4. **Autonomy has bounds.** A pass starts only on an epic, and a story only, whose `author_association` is `OWNER`,
   `MEMBER` or `COLLABORATOR`: one the project's own people filed. It keeps at most two stories in progress or in review
   in each repository, ADR-0042 decision 8's limit. Each story has a budget of five fix attempts, one for each
   `/run-issues-all-in` run and each `/run-feedback` pass that pushes, and of 24 hours from its start without a pull
   request; a story that spends either stops. The `autopilot: stop` label stops a story that carries it, or every story
   of an epic that carries it, and turns off the auto-merge a run turned on. A protected path, as `/run-issues` defines
   it, changes only through the plan of a story filed that way, never through the fix for a review finding or a
   follow-up, and `/run-issues-all-in` lists each one under `Protected paths changed:` in the pull request's
   description. A stopped story waits for a person, who resumes it in the status comment.
