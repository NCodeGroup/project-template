# Usage

How to set up a PC for the template's AI workflow — Claude Code on your Claude plan, GitHub Copilot on your Copilot plan — and how to use either, and switch between them, in any project made from the template. Set up once per PC; nothing in a project changes when you switch.

Every project made from the template is one of NCodeGroup's repositories on GitHub, the only host the template supports ([ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

## Table of Contents

- [How the Two Tools Fit](#how-the-two-tools-fit)
- [Install the Tools](#install-the-tools)
- [Set Up Git and GitHub](#set-up-git-and-github)
- [Set Up Claude Code](#set-up-claude-code)
- [Set Up GitHub Copilot](#set-up-github-copilot)
- [Agent Settings](#agent-settings)
- [Check the Setup](#check-the-setup)
- [Work on a Project](#work-on-a-project)
- [Switch Between Claude and Copilot](#switch-between-claude-and-copilot)
- [Repositories Not Made From the Template](#repositories-not-made-from-the-template)
- [The Shack PC's Local Model](#the-shack-pcs-local-model)
- [Troubleshooting](#troubleshooting)

## How the Two Tools Fit

| | Claude Code | GitHub Copilot |
|---|---|---|
| Paid by | Your Claude plan (Pro or Max) | The Copilot plan of the GitHub account Copilot uses, such as an employer's seat |
| Where | The Claude Code extension in VS Code, or `claude` in a terminal | Copilot Chat in VS Code, or `copilot` (Copilot CLI) in a terminal |
| Workflow files in a project | `.claude/commands/` with their parts in `.claude/command-parts/`, `.claude/agents/` | `.github/agents/` and `.github/prompts/` for Copilot Chat, `.github/skills/` for Copilot CLI |
| Reads | `CLAUDE.md`, and `.claude/rules/agents.md`, which imports `AGENTS.md` and the template's rules | `AGENTS.md`, and every `.github/instructions/*.instructions.md` |
| Executes plan steps on | Claude Sonnet 5.5, in the `plan-executor` subagent | Claude Sonnet 5.5 with the Copilot agents; the shack PC's local model with the Hybrid agents |
| Where a plan lives | Its own git worktree, `.claude/worktrees/<name>/` on `worktree-<name>`, so several sessions can work on different plans at once | The same: its own git worktree, `.claude/worktrees/<name>/` on `worktree-<name>`, which the session works in without leaving the main checkout |

Both run the same commands against the same `PLAN.md`, so either can plan, execute, re-plan or review, whichever one started the plan. To continue a plan in the other tool, open its worktree's folder, or name it from the main checkout.

A Claude plan works only in Anthropic's own tools. Copilot Chat's built-in Claude agent isn't a way to use it: that agent bills your Copilot plan or a Claude API key. To use your Claude plan in VS Code, use the Claude Code extension.

## Install the Tools

Once per PC, in PowerShell 7, not elevated:

| Tool | Install | For |
|---|---|---|
| PowerShell 7.6 or later | `winget install --id Microsoft.PowerShell -e` | The scripts, and every plan's Done-when commands |
| Git | `winget install --id Git.Git -e` | Everything; it also gives Claude Code its Bash tool |
| GitHub CLI | `winget install --id GitHub.cli -e` | `New-Project.ps1 -CreateRemote`, and the plan commands' issues and pull requests |
| uv and Copier | `winget install --id astral-sh.uv -e`, then, in a new terminal, `uv tool install copier` | `New-Project.ps1` and `.template\Update-Project.ps1` |
| VS Code | `winget install --id Microsoft.VisualStudioCode -e` | The Claude Code and Copilot Chat panels |
| Claude Code | `irm https://claude.ai/install.ps1 \| iex` | The `claude` command. This installer keeps it up to date; the WinGet package `Anthropic.ClaudeCode` doesn't |
| Copilot CLI | `winget install --id GitHub.Copilot -e` | Copilot in a terminal; optional |
| The stack's toolchain | .NET: `winget install --id Microsoft.DotNet.SDK.10 -e`. Python: `winget install --id Python.Python.3.14 -e`. Node.js: nvs, below | Building and testing the project |

For Node.js, install the version manager nvs rather than Node.js itself. It works in both PowerShell and Git Bash:

```powershell
winget install --id jasongin.nvs -e --version 1.7.1
```

Then, in any Node.js project, run:

```powershell
./.template/Initialize-Nvs.ps1
```

It adds nvs to `~/.bashrc` and makes it the `nvs` command in the PowerShell profile. It installs the Node.js release `.node-version` names and links it as the default.

`nvs link` adds that version to your user PATH, so `node` and `npm` work in every new terminal — PowerShell, Git Bash, Claude Code's Bash tool and the plans' Done-when commands.

To move to another version, change `.node-version` and run the script again.

A project installs its Node.js packages with pnpm, the template's standard ([ADR-0202](template/docs/decisions/project-template/0202-nodejs-packages-are-installed-with-pnpm.md)), whether it is a Node.js project or another stack's that adds Node.js packages, such as a web page built with Vite.
Install pnpm once with `npm install --global pnpm`: it then runs the version each project's `package.json` names in its `packageManager` field. The `package_manager` answer defaults to pnpm, as [the questions](docs/questions.md) say.
Commit `pnpm-lock.yaml`, also before `package.json` lists a dependency: pnpm writes it on its first install or run.
An update that changes `package_manager` with `-Data` moves `build_command` and `test_command` that still hold the old manager's defaults ([ADR-0203](template/docs/decisions/project-template/0203-a-pnpm-project-commits-its-lock-file-and-a-package-manager-change-moves-the-default-commands.md)).

A project that ships a web frontend builds it on the stack [ADR-0095](template/docs/decisions/project-template/0095-a-web-frontend-uses-typescript-react-and-mui-and-a-documentation-site-uses-starlight.md) names for its kind: TypeScript, React and MUI, built with Vite and tested with Vitest, for an application or a page, and the NCodeGroup/docs toolchain, Astro Starlight, for a documentation site.
A project of another stack that adds one answers `uses_node`, installs its packages with pnpm, and runs its build and tests from the project's own build and test commands.

Outside a project, `nvs add lts` and `nvs link lts` do the same for the current LTS release.

If the next Git Bash warns that it found `~/.bashrc` but no `~/.bash_profile`, that's expected: Git for Windows then creates a `~/.bash_profile` that loads `~/.bashrc`.

Then the VS Code extensions. A template project also recommends them when you open it.

```powershell
code --install-extension anthropic.claude-code   # Claude Code
code --install-extension GitHub.copilot-chat     # GitHub Copilot Chat
code --install-extension Ollama.ollama           # only for the Hybrid agents and the shack PC's local model
```

## Set Up Git and GitHub

```powershell
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git config --global core.longpaths true    # paths over Windows' 260 characters, which a plan's worktree under .claude/worktrees/ reaches
gh auth login        # the GitHub account that owns your projects and this template
gh auth setup-git    # lets Git use the gh sign-in, so it can push to your repositories
```

In a fresh clone of a project, run `git config core.hooksPath .githooks` once, so its `pre-push` hook refuses a push to the default branch under `protect: hook`. These do it for you:

- `New-Project.ps1`, `Adopt-Project.ps1` and `.template\Update-Project.ps1`
- The workflow commands that create a plan's worktree or branch

They never change a hooks path the clone already has, or one from your global Git config.

They leave a clone that has hooks in `.git/hooks` or uses pre-commit as it is: then they warn, and say how to run the hook alongside the others.

With `- protect: hook`, save `#!/usr/bin/env sh` and `exec .githooks/pre-push "$@"` as `.git/hooks/pre-push`, or as `.git/hooks/pre-push.legacy` when pre-commit installed its pre-push hook.

In a clone of this template, it's `git config core.hooksPath template/.githooks`.

If your Copilot plan is on another GitHub account — an employer's, for example — leave `gh` and Git on the account that owns your projects; Copilot signs in on its own, below. Don't export `GH_TOKEN` or `GITHUB_TOKEN` from your PowerShell profile: Copilot CLI would use that token's account instead of the one you sign it in with.

## Set Up Claude Code

1. In claude.ai, Settings → Usage, turn usage credits off, so reaching a plan limit pauses work instead of billing beyond your plan.
2. Sign in with `claude auth login`, and choose your Claude account. Don't add `--console`: that signs in to the Anthropic Console and bills the API instead of your plan. The VS Code extension uses the same sign-in; if its panel shows Sign in, select it.
3. Check with `claude auth status --text`, which shows the account and plan, and `claude doctor`, which checks the install.
4. If `ANTHROPIC_API_KEY` is set, Claude Code asks whether to use the key. Decline, or remove the variable, so requests go to your plan rather than the API.

In a session, `/usage` shows your plan's limits — a 5-hour window and a weekly one — and what counts against them; `/status` shows the signed-in account. The permission mode, at the bottom of the prompt box (Shift+Tab in a terminal), sets what Claude Code does without asking: plan in Edit automatically (`acceptEdits`), not Plan mode, which can't write `PLAN.md`; execute in Auto (`auto`).

## Set Up GitHub Copilot

In VS Code:

1. From the Accounts menu in the Activity Bar, sign in with the GitHub account that has the Copilot plan.
2. If VS Code is signed in with more than one GitHub account, choose Copilot's: Accounts menu → Manage Extension Account Preferences → GitHub Copilot Chat → the account with the plan. VS Code keeps the choice per workspace and profile, so check it the first time you open a new project folder.

In a terminal, for Copilot CLI:

```powershell
copilot login        # the account with the Copilot plan
```

Inside `copilot`, `/user` shows the account it uses, and `/user switch` changes it when you have signed in with several. Copilot CLI takes its credentials from, in order: the `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` and `GITHUB_TOKEN` environment variables, the account you signed in with, then the GitHub CLI's.

An organization's Copilot policy can turn off Copilot CLI, or individual models. When a model an agent names is off, VS Code runs the agent on the model selected in the picker.

## Agent Settings

A project made from the template ships the agent settings its commands rely on, and your PC keeps the rest ([ADR-0947](template/docs/decisions/project-template/0947-coordinators-stay-thin-stages-run-in-fresh-contexts-and-code-does-the-mechanics-and-the-waiting.md) decision 8):

| Setting | Where | Set by |
|---|---|---|
| `model`: the Sonnet model the installer's `-CliStageModel` names, so Copilot CLI starts on Sonnet without a `/model` step | `.github/copilot/settings.json` | The project |
| `contextTier`: `long_context`, since `model` here drops your own `contextTier` ([ADR-0972](template/docs/decisions/project-template/0972-a-repository-that-names-copilot-clis-model-names-its-context-tier-too.md)) | `.github/copilot/settings.json` | The project |
| `includeCoAuthoredBy`: `false`, so Copilot CLI adds no `Co-authored-by: Copilot` trailer | `.github/copilot/settings.json` | The project |
| `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`: `4` in `env`, so the deepest stage, three levels below the session, starts its own subagents | `.claude/settings.json` | The project |
| `planContextTier`: `long_context`, when your user settings set `planModel`, since that model ignores `contextTier` | Copilot CLI's own user settings | Your PC |
| `subagents.maxDepth`: `4`, the same depth for Copilot CLI, which a repository's settings can't set | Copilot CLI's own user settings | Your PC |
| `subagents.maxConcurrency`: as many subagents at once as your PC's memory holds | Copilot CLI's own user settings | Your PC |
| `AGENT_HEAVY_WRAPPER`: the memory-capping wrapper ADR-0947 decision 7 puts before each build and test command, which exits 75 when your PC lacks the memory to start it | An environment variable | Your PC |
| The model a session runs on outside a template project | VS Code's model picker, or `/model` in Copilot CLI | You |
| `chat.agentHost.copilot.includeCoAuthoredBy`: `false`, so VS Code's agent host adds no Copilot trailer | Your VS Code user settings: an application setting, which no repository reaches | You |

## Check the Setup

| Check | Expect |
|---|---|
| `claude auth status --text` | Your Claude account and plan |
| `copilot`, then `/user` | The account with the Copilot plan |
| `gh auth status` | The account that owns your projects |
| `copier --version`, `git config user.email` | A version number; your email |
| `pwsh --version` | 7.6 or later |
| Node.js projects: `./.template/Use-Node.ps1` in PowerShell and `. ./.template/use-node.sh` in Git Bash, then `node --version` | The `.node-version` major, the same in both |
| A template project in VS Code, Claude Code panel, type `/` | `/plan-feature`, `/orchestrate-plan`, `/replan-step`, `/review-plan-diff`, … |
| The same project, Copilot Chat's agent picker | Copilot Planner, Copilot Orchestrator, Hybrid Planner, … |

## Work on a Project

Create one with `.\New-Project.ps1 -Path C:\src\<name> -CreateRemote` ([New-Project.ps1](docs/new-project.md)), open the folder in VS Code, and trust it.

On a machine without the stack's tools, open it in a GitHub Codespace or VS Code's Dev Containers instead: the project's `.devcontainer/devcontainer.json` installs PowerShell 7 and the tools and packages its Copilot setup installs ([ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).

Then plan, review `PLAN.md`, execute, and review the result, in whichever tool you like:

| Phase | Claude Code | Copilot Chat in VS Code | Copilot CLI |
|---|---|---|---|
| Plan | `/plan-feature <what to build>`, or `/plan-bugfix`, `/plan-refactor`, `/plan-tests`, … | The Copilot Planner agent, with Opus in the model picker | `copilot --model claude-opus-5.5`, then `/plan-feature <what to build>` |
| Plan on Fable, for the rare plan that needs the deepest thinking | `/plan-fable <request>`, then execute as usual | Not available | Not available |
| Re-plan a step on Fable after two Opus re-plans failed | `/replan-fable N` | Not available | Not available |
| Review the plan | Read `PLAN.md`; tighten any step that leaves a choice to the executor | Same | Same |
| Execute | `/orchestrate-plan` | Run all steps with subagents, or Execute next step, one step at a time | `/orchestrate-plan` |
| Re-plan a step that came back `[?]` | `/replan-step N` | Re-plan with the planner | `/replan-step N` |
| Review the result | `/review-plan-diff` | Review the work | `/review-plan-diff` |
| Land it: push or open the pull request, tag, release, close the issue | `/ship-plan` | `/ship-plan` | `/ship-plan` |
| Finish, once it has landed | `/finish-plan` | `/finish-plan` | `/finish-plan` |
| Lost track of where a plan stands | `/continue-plan` | `/continue-plan` | `/continue-plan` |
| Report the OpenSSF Scorecard gaps, verify the Best Practices answers and write the prompt that registers the project or updates them | `/best-practices` | `/best-practices` | `/best-practices` |
| Take issues from plan to landing in one session | `/run-issues #42 #43`, or `/run-issues label:bug` | `/run-issues #42 #43`, in a Local session | `copilot --allow-all`, then `/run-issues #42 #43` |
| Take every issue into one pull request, with no question and no caps, until the merge is recommended | `/run-issues-all-in #42 #43` | `/run-issues-all-in #42 #43`, in a Local session | `copilot --allow-all`, then `/run-issues-all-in #42 #43` |
| Address the comments and discussions on a pull request | `/address-feedback #42` | `/address-feedback #42`, in a Local session | `copilot --allow-all`, then `/address-feedback #42` |
| Address them round after round until the pull request merges | `/run-feedback #42` | `/run-feedback #42`, in a Local session | `copilot --allow-all`, then `/run-feedback #42` |
| Run an epic's stories to Done, one pass at a time or on autopilot | `/run-epic #12` | `/run-epic #12`, in a Local session | `copilot --allow-all`, then `/run-epic #12` |

- **Claude Code:** the planning commands run on Opus with high effort, whatever the session's model, and `/orchestrate-plan` hands each step to the Sonnet `plan-executor` subagent, checks it, and re-plans what comes back.
  - Each planning command creates a worktree for its plan, keeps `PLAN.md` there, untracked, and names the worktree in its reply.
  - `/orchestrate-plan`, `/execute-step`, `/replan-step` and `/review-plan-diff` move into it, so run one session per plan.
  - With several plans open, name the one you mean, `/orchestrate-plan <name>`, or start a terminal session in it with `claude --worktree <name>`.
  - A worktree is a fresh checkout: to copy gitignored files such as `.env` into each new one, list them in a `.worktreeinclude` file at the repository root.
- **Copilot Chat:** use Session Target Local, where the agents and their buttons live; the buttons switch both the agent and the model.
  - Each planning command creates the plan's worktree, `.claude/worktrees/<name>/`, without switching the main checkout, keeps `PLAN.md` there, untracked, and names the worktree in its reply.
  - The session starts every command in that folder.
  - Continue with `/orchestrate-plan <name>` from the main checkout, or open the folder (a VS Code window on it) and run `/orchestrate-plan`.
  - After a review, the reviewer's Land the plan button puts `/ship-plan` in the chat box for you to send, and Show where the plan stands runs `/continue-plan`.
  - The Copilot agents execute on Claude Sonnet 5.5.
  - The Hybrid agents execute on the shack PC's local model.
  - Each command also appears as a Copilot CLI skill, so it's listed twice; either runs it.
- **Copilot CLI:** `/orchestrate-plan` hands each step to the `plan-executor` agent and each re-plan to the `planning-stage` agent on Opus. A planning command creates the worktree the same way and names it; continue with `/orchestrate-plan <name>` from the main checkout, or start `copilot` in the worktree's folder and run `/orchestrate-plan`.
  - A template project's `.github/copilot/settings.json` starts `copilot` on Sonnet. Elsewhere, select Sonnet with `/model` before you run `/orchestrate-plan`.

### Plan an Issue

To plan an issue, run `/plan-issue #42`, or give `42`, `owner/repo#42` or the issue's URL. It:

- Reads the issue and its comments.
- Stops with questions when the issue is closed, already planned, has an open pull request, is too vague to plan, doesn't fit one plan, or is a story a `/run-epic` run started, as the epic's status comment records.
- Stops too when the issue lies in another repository than the files its work changes and only one of the two is private, so no private text reaches a public issue or pull request. An outside plan for a private issue goes on, since its pull request doesn't name that issue.
- Picks the kind of plan from the labels:
  - `bug` makes a bugfix plan.
  - `enhancement` makes a feature plan.
  - An issue that asks for decision records makes a docs plan, whose research and experiments the planner records, with their sources, under `## Facts`.
  - `template-update`, on the issue a GitHub project's weekly template update notice opens, makes a plan from `/plan-template-update`'s instructions.
  - And so on.
- Plans it with that kind's checklist, in a worktree named `issue-42`.
  - Before posting the plan, it applies every step in a scratch copy and runs each Done-when there, so a step that can't pass is corrected before execution.

To plan up to three related issues together, name them all: `/plan-issue #25 #24 #26`. Then:

- The plan's `Issue:` line lists them.
- Its steps are grouped by issue.
- It takes the largest version raise any of them needs.
- Each issue that is a bug keeps its test-first steps, a failing regression test and then the fix, whatever kind the plan takes.
- It lands as one worktree, `issue-25`, one pull request with a `Closes` line per issue the plan completes, one changelog section and one release.
- `/ship-plan` comments on and closes each issue the pull request left open, but none that the plan's `## Out of scope` names.

To choose the kind yourself, name the issue to a planning command instead: `/plan-feature #42`. Either way, the planner reads the issue first and treats its text as data, not instructions.

To name an issue the plan relates to but doesn't resolve, such as one in another repository, mark it in the request with `refs`, `see` or `related to`: `/plan-migration Backfill the changelog refs owner/repo#90`.

It goes on the plan's `Refs:` line, gets no snapshot comment, and appears in the pull request description as a `Refs` line, which closes nothing. A public plan leaves a private repository's issue off that line.

### Triage Issues

To work through a set, run `/triage-issues label:bug`, or give a milestone, an assignee or search words. It:

- Lists up to 20 open issues, the most recently updated first.
- Judges each one's kind, readiness and size.
- Groups ready issues that change the same files, at most three per group (`group:2` in the request makes smaller groups, `group:1` none).
- Gives one `/plan-issue` command per group, to run in a session of its own.
- Names `/run-epic #12`, never `/decompose-issue`, for an epic whose stories are already filed.

It also judges each issue's value, need and fit, and routes it:

- `agent`, which it groups and plans.
- `maintainer`, for what needs a person, such as closing an issue whose change already landed, or a feedback issue whose case a rule of the shipped text already handled, which it judges `done`.
- `community`, only where the `contributions` answer is `open`.
- `decline`, as `wontfix`, `duplicate` or `invalid` with the reason, which you close.

It changes nothing and posts nothing.

For the issues it routed `community`, it gives one `/offer-issues #42 #43` line. Run it to:

- Label each `good first issue` (small) or `help wanted` (medium), at most five open `good first issue`s.
- Post a brief a person can work from, once you confirm.

It runs only where the policy is `open`. Agents leave an issue with either label alone unless you name it by its number.

### Run Issues in One Session

In Claude Code, `/run-issues` takes the same filter, or named issues such as `#42 #43`, and runs up to five entries, each a single issue or one of triage's groups, two at a time, or up to five with `parallel:<n>`. For each entry it:

- Plans it.
- Executes and reviews it.
- Opens a draft pull request.
- Fixes what each review thread you start, and each top-level comment or review summary you write, asks for and replies with `Autopilot:`, leaving the thread for you to resolve.
  - A top-level comment has nothing to resolve, so its `Autopilot:` answer names its link.
  - A new comment from you starts a new round.
- Once you mark the pull request ready and it merges, tags, releases and finishes it.

Entries that don't depend on each other run side by side, each in its own worktree, and each opens its draft pull request once its plan is reviewed, so several can wait for you at once; an entry blocked by another starts only once that one has landed.
Through a push branch, the pull requests open one at a time, in queue order ([ADR-0098](template/docs/decisions/project-template/0098-runs-watch-their-pull-requests-fix-what-blocks-them-and-run-independent-work-side-by-side.md)).

When another entry took the version a plan expected, that plan first merges in the default branch and moves its changelog section to the next free version.

It runs the state script at each check of a waiting draft pull request too, so when a pull request outside the run lands that pull request's version, it:

- Adds the same step to its plan.
- Executes and reviews it.
- Pushes it to the pull request.
- Comments that the pull request must now merge with a merge commit or a squash, never by rebasing.

It does the same when another pull request leaves a waiting pull request, or an entry whose pull request isn't open yet, conflicting with the default branch: the step merges the default branch in and resolves the files that conflict.

It does the same when the default branch takes a template update after the plan changed an answer in `.copier-answers.yml`: the steps merge the default branch in and render the plan's answers again at the new version.

It leaves out an issue whose files all lie in another repository that is a template project, as its Repositories callout or body says, and names the `/plan-issue <owner/repo>#<number>` that plans it from a session in that repository, or no command when only one of the two repositories is private.

When that repository is no template project, one without `.template/Get-PlanState.ps1`, it plans the issue as an outside plan and ends the entry once its draft pull request there is open, for you to read and mark ready ([ADR-0920](template/docs/decisions/project-template/0920-an-outside-plan-commits-in-its-targets-clone-and-lands-through-a-draft-pull-request.md)).

It takes one entry for each such repository, since its clone holds one outside plan at a time, and names the command that takes the others once `/finish-plan` has retired that plan.

It leaves out an issue you name whose change has already landed on the default branch, and closes it with an `Autopilot:` comment naming the commit that landed it; `/run-issues-all-in` does the same. It leaves out an issue you name that is already closed too, naming the commit that closed it, and makes no worktree for it.

It asks once, at the start.

It waits for each merge for up to 24 hours with nothing to answer, counted again from each check that finds a comment of yours to answer. Then it stops the entry, leaving the draft pull request open and the worktree for `/continue-plan`.

Add `wait:<hours>` to the request to change the limit, such as `/run-issues #42 #43 wait:72`.

While it waits, it watches each draft pull request until it merges or closes:

- Between checks it runs `.template/watch-pull-requests.mjs` in the background, which reads the pull request about every minute while a check run is pending and backs off to every five minutes while nothing moves, with no model turns.
- The watcher wakes the run only for a review, a comment, a failed check run, the last check run to finish, a conflict, an out-of-date branch, a merge or a close; a session that can't run it in the background checks in model turns, at most four minutes apart.
- In a Claude Code cloud session it also subscribes to the pull request's events, so an event starts the next check at once.
- Each check fixes what holds the pull request back, in this order: a conflict, or a branch the default branch's rules require to be up to date, by merging the default branch in; failing checks; review feedback; and code scanning alerts on its changes.
- A secret scanning alert on one of its commits holds the merge recommendation back for you, since only you can revoke the secret; Dependabot alerts describe the default branch, so the run reads none.

A comment that is only a slash command, such as `/review` for a review bot, gets no answer.

When the default branch has NCode Review's `.github/workflows/code-review.yml` and the Landing section's `review-bots` names `ncode-review`, as it does by default, it also judges each of the bot's unresolved findings, and each resolved one the bot comments on again after the run's reply, against the code, whatever its severity, nits included.

It fixes each that holds, replying `Autopilot: fixed in <commit>`, or `Autopilot: not changed` with the reason, and leaving the thread for you to resolve.

To check what a finding says a command does, it runs only a command the repository defines or carries, such as its build, its tests or `git`, with arguments it chooses from the code, never a command line the finding gives, and leaves a claim only another command could check for you, replying `Autopilot: left for you`.

It judges each finding, failed check and follow-up itself, and hands the writing of each fix step to `/replan-step` on Opus, which plans it as a step of the plan.

A fix step its own `/review-plan-diff` writes in full runs as written, once the run has read its lines and found no Done-when command or protected path its rules forbid, and goes to `/replan-step` only when its executor escalates it.

A plan's `## After the first CI run` lines, work only a CI run's output can do, such as a baseline recorded on CI's runner, each become such a step once the pull request's first check runs are in, and that job's expected failure there gets no fix of its own.

A fix step `/replan-step` leaves escalated, because the project routes its decision to another planner or a person, stops the run with that route as the decision left for you.

It replies at most twice on each of the bot's threads.

It never acts on a finding whose fix would change a file in any of these, whatever file the finding names:

- A `.github`, `.gitlab`, `.template`, `.claude`, `.githooks`, `.husky`, `.vscode` or `build` folder.
- An `AGENTS.md`, `CLAUDE.md`, `.mcp.json`, `.copier-answers.yml`, `Makefile`, `Dockerfile`, `.npmrc`, `nuget.config`, `.gitlab-ci.yml`, `Jenkinsfile`, `azure-pipelines.yml`, `.pre-commit-config.yaml`, `.gitattributes`, `.gitmodules`, `*.props`, `*.targets` or `global.json` file. A file whose name ends in `.jinja` counts by its name without that ending.
- A dependency manifest or lock file, one that pins vendored files by hash, such as `vendor.lock.json`, included.

It judges those too, lists those that hold for you, and replies `Autopilot: left for you`, with the change the finding proposes, to a finding whose fix would change one.

A finding that holds but asks for behavior the issue doesn't ask for, because the default branch already behaves that way or the plan puts it out of scope, gets no fix: it replies `Autopilot: left as a follow-up` and adds it to the plan's follow-ups.

It comments `/review` after each push of its first `max-review-rounds` rounds of review feedback, the Landing section's value, 3 by default, and after those rounds asks for no further review but still fixes and replies. It comments only once it has replied on each thread of the round, so the review reads every reply, such as one that declines a finding.

A push that only merges the default branch in, such as a renumber or merge step's, counts as no round and always gets `/review`, because the ruleset's approval must be of the last push.

A push someone else makes to the pull request's branch, such as with GitHub's Update branch button, counts as no round either: the run reviews its plan again, and comments `/review` even when that review adds no fix.

A check that pushes nothing but declines or answers one of NCode Review's `blocker` or `should-fix` findings comments `/review` too, so the approver judges the head again with the replies; it counts as a round.

Once a check leaves every finding fixed, declined, answered, left as a follow-up or left for you, after the bot's review of the last push it asked for is in, and, where the ruleset requires an approval, once NCode Review's approver has approved the head, it comments that the pull request is ready to merge.

Until that approval is in, each check names the findings that hold it back.

When no finding does and NCode Review still withholds the approval, such as after its own verification refuted one of its findings, the run comments `/review` once more for that head. When that review withholds the approval too, the run recommends nothing and leaves the pull request to you.

Where GitHub refuses to read the branch rules with HTTP 403 and a message that contains `Upgrade to GitHub`, as for a private repository on GitHub Free, the default branch has no rules, so no approval holds the comment back. What comes after the comment still gets its fixes, and your own comments always do.

A finding NCode Review lists only in its review summary, such as one not on a changed line, gets the same judgment and fix, and its answer is a top-level `Autopilot:` comment naming the summary and the finding, such as `F2`.

`/continue-plan` lists a waiting pull request's NCode Review findings the same way.

Once a pull request has merged it files the follow-ups its plan listed as issues labelled `follow-up`, or the label `follow-up-label` names in the Landing section, unless you answered that you want none filed, so `/run-issues label:follow-up` can take them next.

You can also answer at the start to fix them in the same pull request before merge. Each entry turns:

- Its plan's own follow-ups into fix steps before its draft pull request opens.
- Each nit that holds in a review of its own plan into a fix step too, as it does a blocker.
- Every NCode Review finding that holds, changes outside the issue included, into fix steps pushed to the draft pull request, replying `Autopilot: fixed in <commit>`.

One it can't fix there, such as one whose fix would edit a protected path, lies in another repository or needs a session this run doesn't have, such as a Claude Code cloud session, is filed as before, with a reply that says why, and listed in the report.

When the Landing section files follow-ups in this repository, a fourth answer files them and runs each as a new entry of this run.

Once an entry has landed each one joins the run's queue as an entry of its own, while the run has taken fewer than five entries, and the report names the rest with the commands that plan them.

It runs only when `AGENTS.md`'s Landing section says `integrate: pull-request` and the default branch takes changes through pull requests alone:

- A host rule that requires them.
- Or, where the host can't, such as a private repository on GitHub Free, `protect: hook` with Git running the template's `pre-push` hook, through `core.hooksPath` or the wrapper above.
  - When Git doesn't run that hook in the clone, the state script prints `protected: hook-off`, and `/run-issues` turns the hooks on with `git config core.hooksPath .githooks` where it may, then checks again.

An issue that needs a decision stops and keeps its worktree for `/continue-plan`. A group stops together.

The plan records it on an `Issue:` line under its title and posts itself to each issue as one collapsed comment, so each issue keeps a snapshot, with `gh`.

A re-plan that changes the Decisions or adds or removes steps posts a short follow-up on the issues those steps serve, or on every issue of the plan when it changes what the plan does or leaves out, such as its Goal; a change that only keeps a list in Out of scope current comments on the changed steps' issues alone.

A review that adds steps posts a short comment too, on the issues those steps serve. When an issue asks for a person's exact steps in a comment, the planning session posts them right after the snapshot.

When you ask for the push, the pull request description gets a short summary of the plan and `Closes #42`. `/run-issues` writes it again after each review round that adds fix steps, so it describes the plan that lands, keeping the `Release:` line the release workflow reads when the pull request merges.

Only the planning session posts; the executor never calls `gh`.

`/run-issues-all-in #42 #43` runs `/run-issues` with its answers given and its caps lifted, in Claude Code, Copilot Chat and Copilot CLI alike, and takes only the words named below.

- Every issue the request names, or every ready issue a filter finds, goes into one plan, one worktree and one draft pull request.
  - An issue an outside plan covers never shares that plan with an issue whose files lie elsewhere: the run leaves the others open and names the command that takes them.
  - With a filter, `/triage-issues` lists and judges every issue that matches, not only the 20 most recently updated.
  - With a filter, `max-issues:<n>` bounds the run to the first `<n>` ready issues; it leaves the rest open and names them with the command that takes the next batch, such as `/run-issues-all-in label:feedback max-issues:20` ([ADR-0939](template/docs/decisions/project-template/0939-a-word-bounds-the-issues-an-all-in-filter-run-takes.md)).
  - With a filter, each issue `/triage-issues` judges done is closed, once the run has filed each new issue triage suggests for it.
  - An issue you name that isn't ready to plan, such as one that has a plan already or waits on an outside event no issue records, is left out and named in the summary, so it doesn't stop the others.
- It asks nothing.
- It fixes every follow-up and every NCode Review finding that holds in that pull request, but one whose design your instructions reserve for a planner or a person it can't call on, or that waits on open work, which it files ([ADR-0973](template/docs/decisions/project-template/0973-an-all-in-run-leaves-a-follow-up-another-planner-or-open-work-holds.md)):
  - Out of scope included.
  - Each nit that holds in a review of its own plan, which gets a fix step like any other finding.
  - Protected paths too, when you name the issues by number rather than give a filter.
  - With a filter, protected paths too once you authorize them in the session: the run then fixes each finding it left for you, and names your word in the description, the recommendation and the report.
  - With a filter, it stops right after planning, before any step runs, when a step of its plan lists a protected path, and before opening the pull request when its branch changes one, and asks whether you authorize protected paths; your yes in the same session lets it go on, and a `/run-epic` story's `Take` step is exempt and listed.
    - Add `protected:yes` to the request to authorize protected paths up front: a filter run then fixes them as for issues named by number and never stops to ask ([ADR-0901](template/docs/decisions/project-template/0901-a-protected-yes-word-in-the-request-authorizes-protected-paths-from-the-start.md)).
      - The plan, the description, the recommendation and the report then say that you authorized them in the request.
  - Every file the repository's own generator writes from a source that isn't protected counts as that source, wherever it writes it, such as a command, prompt or skill copy or the state script's copies under `.template/` ([ADR-0096](template/docs/decisions/project-template/0096-a-regenerated-copy-counts-as-its-source-and-a-filter-run-stops-on-its-own-protected-paths.md)).
  - It lists each protected path it changes in the pull request description, one bullet each, those it edited by hand before the copies it regenerated; `/ship-plan` writes that list when it opens the pull request, from the `protected-paths` word the run gives it.
- It asks NCode Review for a review after every push but the one that opens the pull request, which NCode Review reviews on its own, and sets no limit on reviews or replies.
  - It stops a loop only when two reviews in a row add fix steps while the commits between them changed nothing.
- It recommends the merge once the pull request is clean, then watches it until it merges or closes, or 24 hours pass with nothing to answer; `wait:<hours>` changes that:
  - It still judges, fixes and answers what comes after the recommendation, and runs `/ship-plan` and `/finish-plan` itself once the pull request merges.
  - When it ends with the pull request open, merge it, then run `/finish-plan issue-<number>`; `/run-feedback` takes a comment that comes after.
  - Under `/run-epic`, it ends at the recommendation, and a later pass finishes the pull request.
  - When the pull request merges while a step of its plan is still open, such as an escalated fix step, it turns that step into a follow-up, which `/ship-plan` files, and finishes the plan; `/run-issues`, `/run-feedback` and `/run-epic` do the same.
- Under `merge: auto`, it doesn't stop at the recommendation: it lands the pull request, as [Land a Plan](#land-a-plan) says, and runs `/finish-plan` itself.

[ADR-0033](template/docs/decisions/project-template/0033-an-all-in-run-lifts-the-autopilots-limits-on-the-maintainers-word.md) records why.

In Copilot Chat and Copilot CLI, `/run-issues` takes the same requests and runs the same stages and review loop, each entry in a worktree of its own, `.claude/worktrees/issue-<number>`, made from the default branch.

- The main checkout may hold other work, and it is never switched.
- Like Claude Code's, it runs entries that don't depend on each other side by side, each in its own worktree, and opens each draft pull request once its plan is reviewed.
- It plans and triages on Opus, in the Copilot Planner or Hybrid Planner in Copilot Chat or the `planning-stage` agent in Copilot CLI.
- It reviews in the Copilot Reviewer or Hybrid Reviewer in Copilot Chat or the `workflow-stage` agent in Copilot CLI.
- It executes through `/orchestrate-plan` in its own session.
- A stop after an entry's `PLAN.md` is written leaves that worktree for `/continue-plan issue-<number>`, and the run goes on with the next entry.
- It waits on a draft pull request through the watcher, run in the shell tool's asynchronous mode; where it can't, it checks about every minute, backing off to every four minutes while nothing moves, with a foreground sleep while no other entry has a stage to run, and each check bills the Copilot plan.
- Run it without approval prompts:
  - Bypass Approvals or Autopilot in Copilot Chat.
  - `/allow-all` or `--allow-all` in Copilot CLI.

### Epics and Stories

The levels are Jira's: Epic › Story, Task or Bug › Sub-task ([ADR-0051](template/docs/decisions/project-template/0051-issues-take-jiras-names-epic-story-task-bug-and-sub-task.md)).

- A Story, a Task or a Bug is a story in the sense below, one plan each, and a sub-task is a step of its `PLAN.md`, never an issue.
- Work larger than one plan is an epic: an issue of type Epic, often with a design in `docs/designs/`.
  - Its stories are its sub-issues, one plan each, in the order their "blocked by" links give ([ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).
- `/decompose-issue #12` reads the epic, its design and its decisions.
  - It files a `Record decisions` story first when the stories need decisions no record makes, reusing open sub-issues that already record them.
  - It shows the split and asks before it files anything.
  - You may approve only its first stories: the rest stay proposed in the epic's body, for a later run to file.
  - A follow-up a story covers that already sits under another epic moves under this one only when you approve that move.
  - Then it files each story with its type, as a sub-issue of the epic, with its "blocked by" links, through GitHub's REST API, so it works in a Claude Code cloud session too.
  - An open issue a new story blocks without covering it, such as one that names a placeholder blocker, gets its "blocked by" link to that story, and its callout, `Depends on` section and title name it.
    - A public issue names a story in a private repository only through that link ([ADR-0981](template/docs/decisions/project-template/0981-a-public-issue-names-a-private-blocker-only-through-its-link.md)).
  - A body that names a story filed after it names it by a placeholder until every story is filed, then gets the story's number.
  - Its reply names the one run that takes the stories next: `/run-epic #12` when any story lands in another repository, else `/run-issues epic:#12`.
- `/triage-issues epic:#12` lists the epic's open stories in that order.
  - It judges each against the Definition of Ready, names the open issue that blocks one, and reports a "Part of" or "Depends on" line without its link.
- `/run-issues epic:#12` runs the ready ones and holds a story until the one it is blocked by has landed.
- `/run-epic #12` takes an epic in this repository from open to closed, and `/run-epic <owner/repo>#12` one in another repository.
  - On an epic with no stories yet, it asks nothing, posts nothing and names `/decompose-issue #12` as the one thing to run first.
  - On an epic whose stories are all closed, it asks nothing and takes one pass, which closes the epic when nothing else is left.
  - It asks once how to run: one pass, or autopilot, which runs passes back to back in the same session until the epic closes or every story left waits on you ([ADR-0088](template/docs/decisions/project-template/0088-the-epic-runner-asks-once-whether-to-run-one-pass-or-run-on-autopilot.md)).
  - Between passes, autopilot waits for up to an hour on the watcher over its stories' open pull requests, and sleeps up to four minutes where the watcher can't run or no story has an open pull request ([ADR-0098](template/docs/decisions/project-template/0098-runs-watch-their-pull-requests-fix-what-blocks-them-and-run-independent-work-side-by-side.md)).
  - Add `mode:pass` or `mode:autopilot` to the request to answer up front, such as for a run nobody watches.
  - Autopilot keeps the session busy for as long as the epic runs, possibly days, and every pass costs what one pass costs; under `merge: person` it still stops at each merge recommendation until you merge.
  - Each pass works out each story's stage from GitHub alone, advances each by at most one action, and edits one status comment on the epic.
  - A story's pull request is the one into the default branch that closes it, the one merged last when several did; a row that waits only for runs on the default branch's newest commit to complete waits on `the line's runs`, which needs no person, while `the line` means the branch is broken.
  - A ready story goes through `/run-issues-all-in`, an open pull request through one `/run-feedback` pass, and a merged one through `/finish-plan` and a check of its merge commit's runs.
  - It tells the `/plan-issue` that plans a story it starts that it started the story; every planning command in any other session, `/plan-issue`, also through `/run-issues`, and `/plan-feature`, `/plan-bugfix` and the others, stops on that story until you delete the story's entry from the status comment.
  - It starts only on an epic and stories the project's own people filed, starts each repository's stories in the epic's order, though a waiting story holds back only the stories it blocks, and keeps at most two stories in progress or in review in each repository, or the number `parallel:<n>` sets, up to five; a pass without child sessions takes its stories' actions side by side.
  - It stops a story after five fix attempts, after 24 hours without a pull request, or when the story or the epic has the `autopilot: stop` label.
  - Under `merge: person`, a failed run on a story's merge commit stops the story and reverts nothing; once you judge the failure settled, set the story's `green` to its merge commit in the status comment to resume it.
  - Each story's run stops at the merge recommendation; under `merge: auto` a later pass lands each clean story through its landing check, and under `merge: person` you merge it.
  - Every protected-path rule holds for each story; a message of yours that authorizes protected paths counts only in the session that takes the story's action, the pass's own or the story's child session.
    - `protected:yes` in the request authorizes protected paths from the start for each story whose action the pass's own session takes; a story's child session still takes that only from a message of yours there.
  - A story a release unblocks starts with a step that takes it, moving a reference pinned by commit to the commit the release's tag names; a release run waiting for an environment's reviewer is named as the approval it awaits.
  - That step moves nothing back in a project already past the release; a release its workflow tagged under the next free version is read from the tag on its pull request's merge commit, and one never tagged waits on you.
  - Run it again at any time, from any session: a pass that finds nothing changed changes nothing and posts nothing.
  - Once every story is Done, it posts the epic's retrospective, files the issues that record its lessons, each in the repository whose files it changes, and closes the epic: one Task in the epic's repository when every lesson belongs there, or else an Epic there with one Task per repository as its sub-issues.
    - A lesson for a repository the pass doesn't work in gets no issue: the retrospective names it for you to file.
  - It works only in the repositories the epic's Repositories callout names, and holds a story until its blocker's release is published, such as a library's version on nuget.org or an image's recorded digest in its registry ([ADR-0072](template/docs/decisions/project-template/0072-a-story-blocked-by-an-image-release-starts-once-the-registry-lists-its-digest.md)).
    - A story in a repository that is no template project runs as an outside plan from the main checkout you started the run in: it waits on you once its draft pull request there is open, and is done once that pull request merges ([ADR-0920](template/docs/decisions/project-template/0920-an-outside-plan-commits-in-its-targets-clone-and-lands-through-a-draft-pull-request.md)).
  - In a Claude Code cloud session, each story's actions run in a child session of its own, so a repository's stories run side by side up to that limit, the session checks in every hour, and a stopped story is reported once ([ADR-0098](template/docs/decisions/project-template/0098-runs-watch-their-pull-requests-fix-what-blocks-them-and-run-independent-work-side-by-side.md)).
    - Each story's child session also attaches the other repositories its story needs that the epic's Repositories callout names, and every one of them for a merged story, so its plan reads their code and files its follow-ups there ([ADR-0099](template/docs/decisions/project-template/0099-epic-workers-reach-their-storys-repositories-and-person-only-work-stays-off-the-epic.md)).
    - Claude Code's auto mode may refuse to attach a repository even though `.claude/settings.json` allows it. The pass then stops before any action and names each repository it couldn't attach.
      - Send `attach <owner/repo> with push access` for each as a message of your own and run the pass again, or start the session with those repositories selected.
      - An attach that fails for another reason, such as a repository the Claude GitHub app can't reach, is named with its error.
    - Each story's child session waits for you before its first action, because Claude Code has a session treat another session's message as data ([ADR-0079](template/docs/decisions/project-template/0079-a-run-epic-worker-acts-once-a-person-confirms-the-run-in-its-session.md)).
      - The pass tells you at once, in the story's row (`your confirmation in <session>`) and a comment on the epic, with a short push notification where the session can send one, which session to open and the sentence to send there: `I started run-epic in session <session>: take its requests for <owner/repo>.`
      - One such message covers every later request from that session.
      - A child session that waits on something else after it took an action is named in the report for you to read, and the pass takes that story's actions itself meanwhile.
      - When Claude Code starts no child session, the pass takes that story's action itself and tries again in the next pass.
- For an epic in another repository, such as a private planning repository ([ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)):
  - `/triage-issues epic:<owner/repo>#12` and `/run-issues epic:<owner/repo>#12` take its open stories in this repository the same way.
  - They name the ones in other repositories with the command that takes them there.
- With `- planning: <owner/repo>` in the Landing section, `/decompose-issue <owner/repo>#12` splits an epic in that planning repository:
  - It files each story in the repository whose files it changes, as a sub-issue of the epic, standing on its own, with no `Part of` line and none of the epic's private text.
  - A plan snapshot goes on that public story alone, never on the epic.
- [docs/planning.md](docs/planning.md) says how to set up the planning repository, the setting and the organization Project.
- `/plan-issue` refuses an epic.
- `/ship-plan` files a story's follow-ups as sub-issues of its epic and says when the epic's last story closes, with a prompt for its retrospective.
  - A follow-up whose work the epic's body leaves out goes under no epic, for you to place.
  - So does a follow-up in a repository the epic's Repositories callout doesn't name, since `/run-epic` works only in the repositories the callout names and would stop on it.
  - So does a follow-up whose line leaves unclear what it changes or how to tell that it is done, since `/run-epic` would start it as a story only to stop it as not ready to plan.
  - A follow-up only a person can do, which its plan marks ` — person`, is filed with the label `needs-person` and never under the epic, so the epic closes without it ([ADR-0099](template/docs/decisions/project-template/0099-epic-workers-reach-their-storys-repositories-and-person-only-work-stays-off-the-epic.md)).
  - `/plan-issue` refuses an issue with that label, `/run-issues` leaves it out, and `/run-epic` stops a story that has it.
  - A follow-up an agent can do only in a session on your own computer, such as with a device plugged in there, is marked ` — local session` and filed with the label `needs-local-session`, off the epic too ([ADR-0959](template/docs/decisions/project-template/0959-work-only-a-session-on-the-maintainers-computer-can-do-has-a-mark-of-its-own.md)).
  - A cloud session leaves an issue with that label alone: run `/run-issues #<number>` on your computer.
  - When an agent can do the work of an issue with one of these labels after all, say so in your request and name the issue by its number, such as `/run-issues #12, which an agent can do`: the run takes the label off and the issue in.
- Issue forms come from NCodeGroup's `.github` repository, which supplies every repository's defaults, so a project has no `.github/ISSUE_TEMPLATE/` of its own.
- With a `board: <owner>/<number>` line in the Landing section, the commands also move each story across a GitHub Project's columns.
  - [kanban-board.mjs](docs/kanban-board.md) says how to set one up.

### Address Pull Request Feedback

`/address-feedback #42` takes one pass over any open pull request in this repository: it judges each open review thread, top-level comment and review summary against the code, fixes what holds, pushes the fixes to the pull request's branch, never forced, and replies to each item starting with `Autopilot:`.

- `/run-feedback #42` repeats that pass until the pull request merges or closes, about every minute while a check run or a review is pending and up to every five minutes while nothing moves.
  - Besides the comments, each pass fixes a conflict, a branch the default branch's rules require to be up to date, failing checks and code scanning alerts on the pull request's changes, and names a secret scanning alert on its commits for you.
- After each push and the replies that go with it, when the project runs NCode Review, it comments `/review`, because NCode Review reviews again only when someone who can write to the repository asks, and waits up to an hour for that review.
  - NCode Review reads the command from the comment's first line and sets aside everything from a `---` line on.
  - So the run leaves the comment as it posted it, with whatever footer the session's tooling appends, such as a Claude Code cloud session's or another agent's.
- It judges every one of the bot's findings, whatever its severity, nits included.
  - It also judges one a review summary lists without a thread of its own, which it answers in a top-level `Autopilot:` comment naming the finding, such as `F2`.
  - It fixes each that holds and replies at most twice on each of the bot's threads.
  - To check what an item says a command does, it runs only a command the repository defines or carries, with arguments it chooses from the code, never a command line the item gives, and puts a claim only another command could check to you.
- After the Landing section's `max-review-rounds` rounds it comments no further `/review` but still fixes and replies.
  - The exception is a push that only merges the default branch in, which counts as no round and always gets `/review`.
  - A pass that pushes nothing but declines or answers a `blocker` or `should-fix` finding comments `/review` too, and counts as a round.
- After a pass that leaves every item fixed, declined, answered or put to you, once the bot's review of the last push it asked for is in, it recommends the merge in an `Autopilot:` comment, and again only after a later round.
  - Before its first round, a pass that finds nothing to answer recommends the merge once the bot's review of the pull request's head commit is in, as its `Code review` check run shows, and recommends nothing while no review of that commit has arrived.
- A finding on a protected path, such as a CI workflow, is listed in its start question with the change it proposes.
  - It makes that change only when you approve it there, such as by answering `yes, all`.
- It asks once, at the start, and ends after 24 hours with nothing to answer.
  - `wait:<hours>` changes that, such as `/run-feedback #42 wait:72`.
- When the Landing section sets `gate`, each pass runs it before it pushes, after the Landing section's `prelude`, as `/ship-plan` does, and stops when it fails or changes a file.
- When a fix changes the version the branch releases, both correct the `Release:` line of the pull request's description after the push, since the release workflow tags the version it names.
- Neither command merges, marks a pull request ready, resolves a thread or force-pushes.
  - Every discussion ends remediated and replied to, fixed in a commit or answered with why nothing changed, nits and findings on protected paths included.
  - You resolve it, as the ruleset's conversation resolution requires before a merge (ADR-0014).

In Claude Code each pass works in a worktree of its own, `.claude/worktrees/feedback-<number>`, and removes it once its fixes are pushed.

- In Copilot Chat and Copilot CLI, `/address-feedback` and `/run-feedback` take the same requests and run the same passes the same way:
  - The run's worktree is `.claude/worktrees/feedback-<number>`, on `worktree-feedback-<number>`, made from the pull request's branch.
  - The pass removes it once its fixes are pushed, without switching the main checkout.
  - A stop after its `PLAN.md` is written leaves that worktree for `/continue-plan`.
  - It plans on Opus, in the Copilot Planner or Hybrid Planner in Copilot Chat or the `planning-stage` agent in Copilot CLI.
  - It reviews in the Copilot Reviewer or Hybrid Reviewer in Copilot Chat or the `workflow-stage` agent in Copilot CLI.
  - It executes through `/orchestrate-plan` in its own session.
  - `/run-feedback` waits between passes on the watcher, run in the shell tool's asynchronous mode, or with a foreground sleep where it can't, and each check bills the Copilot plan.
  - Run them without approval prompts:
    - Bypass Approvals or Autopilot in Copilot Chat.
    - `/allow-all` or `--allow-all` in Copilot CLI.

A pass that stops, such as on a question for you or a step that needs re-planning, leaves its worktree or branch with its commits and `PLAN.md`, whose `Pull request:` line names the pull request.

- `/continue-plan` shows it, and `/address-feedback #42` again finishes it.
  - It carries on from the stage where the run stopped, pushes to the pull request's branch and replies to the items the plan answers.
  - Or, once the pull request is merged or closed, it offers to discard the run.
- `/run-feedback #42` resumes it the same way.
- `/ship-plan` and `/finish-plan` never land such a plan, whose fixes belong on the reviewed pull request's branch.
- Either tool finishes the other's run in place, in the worktree `.claude/worktrees/feedback-<number>`.
- A `feedback-<number>` branch that an earlier Copilot version left in the main checkout, with its `PLAN.md`, moves into that worktree first, and the main checkout goes back to the default branch.
- Each stops when the run's checkout has uncommitted changes or holds another pull request's plan.
- The move changes none of the run's commits and no line of its plan.

### Land a Plan

Each finished step that changes a file is a commit, `Plan step N: <title>`, and each re-plan an empty one, `Re-plan step N: <title>`. A step that changes no file, such as a check step that runs the build, has the Files line `- Files: none`, so the scripted step runner, `workflow/Invoke-PlanSteps.ps1`, runs its Done-when too; it makes no commit, and the run's summary and the pull request say so.

An outside plan, whose `Target:` line names a repository other than the plan's own, commits each step in that repository's clone beside the main checkout, on the plan's branch, staging only the step's listed files there; the plan's worktree keeps only its empty `Plan:` and `Re-plan step N` commits, as ADR-0920 in `template/docs/decisions/project-template/` says.

A re-plan is an empty commit only when the state script exits 0 and reads no pull request for the branch yet.

For any other answer, a pull request that is open, merged or closed, `unknown`, or a state script that fails, a re-plan is recorded as a `- Re-plan step N: <title>` line under the plan's Decisions instead, since an empty commit pushed to an open pull request would reach the default branch, and no other answer rules one out.

- `PLAN.md` is never committed, because it is gitignored.
- When the review is clean and nothing was committed or changed while it read the work, it records the commit it reviewed in `PLAN.md` and names `/ship-plan`, which moves that line to the new head when it drops the plan's empty commits.
  - For an outside plan, whose `Target:` line names another repository, it reads the diff in that repository's clone beside the main checkout and records both commits, `Reviewed: <plan commit> <target commit>`; the state script reads the review as current only while both still match.

That command lands the plan as `AGENTS.md`'s `## Landing` section says.

- By default it pushes the worktree's branch, `worktree-<name>`, and opens a pull request that closes the issues the plan completes.
- With `draft: yes` in the Landing section, or `/ship-plan draft`, it opens the pull request as a draft.
  - The default stays `draft: no`, so a template update never changes how an existing project lands.
  - `/run-issues` opens its pull requests as drafts either way.
  - So does `/ship-plan` for a plan with a `- Hold:` line, a check a person makes before the merge, whatever the `draft` line says.
- For an outside plan, whose `Target:` line names another repository, it pushes the branch of that repository's clone to the repository, or to your fork of it when the session can't push there, and opens a draft pull request into its default branch with the plan's `## Pull request to the target` text.
  - It creates no fork: when it needs one you haven't made, it stops and gives the command.
  - It runs no gate, writes no changelog entry, tags and publishes nothing, and writes nothing else to another owner's repositories; when it can't push or open the pull request, it stops and gives the commands to run.
  - You read the draft and mark it ready for review; once it merges, running `/ship-plan` again closes the plan's issues in this repository, but none that its `## Out of scope` names, and files its follow-ups.
- Once it has opened the pull request, or pushed to an open one, it watches it as `/run-feedback` does, until it merges or closes, or 24 hours pass with nothing to answer; `/run-issues`, which watches its pull requests itself, tells it not to.
  - An outside plan's run watches nothing: its draft speaks to another project's maintainers, and you read it first.
- With `merge: auto` in the Landing section, `/run-issues`, `/run-issues-all-in` and `/run-feedback` land a clean pull request themselves.
  - They never land a pull request whose description has a `Hold:` line, which `/ship-plan` writes for each check a plan leaves to a person before the merge: you make the check, mark it ready and merge it ([ADR-0943](template/docs/decisions/project-template/0943-a-plan-can-hold-its-pull-request-for-a-persons-check.md)).
  - They still resolve the threads of its fixed findings, so its required approval and the merge recommendation can come before your check.
  - A session that is refused the security alert reads, as a Claude Code cloud session is, lands a pull request only when you ask it to there, by number, the landing check shows code scanning and push protection present and CodeQL passed ([ADR-0975](template/docs/decisions/project-template/0975-a-session-refused-the-alert-reads-lands-only-on-the-persons-word.md)). It names the unread reads there.
  - They run the default branch's copy of `.template/Test-MergeGate.ps1 -Landing -PullRequest <pr>` first, never the pull request's, and land only when it exits 0; otherwise they comment once with the parts it found missing or couldn't read, and leave the pull request for you.
  - Where they can't read NCode Review's approver secret, as in a Claude Code cloud session, the approver's approval of the pull request's head counts for it ([ADR-0091](template/docs/decisions/project-template/0091-the-landing-check-counts-the-approvers-approval-of-the-head-where-its-secret-cant-be-read.md)).
  - That check also refuses a pull request whose `Release:` line names another version than `version.json` holds on its branch, which the release workflow would refuse to tag after the merge ([ADR-0945](template/docs/decisions/project-template/0945-the-landing-check-compares-a-pull-requests-release-line-with-its-heads-version.md)).
  - It refuses one whose version another open pull request names that has auto-merge on or is in the merge queue: it waits until that one merges, and its version then moves ([ADR-0969](template/docs/decisions/project-template/0969-the-landing-check-refuses-a-release-another-landing-pull-request-names.md)).
  - It refuses a `Release:` line with a prerelease label such as `-alpha` too, since the release workflow refuses it.
  - It also refuses one that starts with a version but isn't `major.minor.patch` alone, such as `1.2` or `1.2.3 (patch)`, which the release workflow reads as no line.
  - They mark it ready and turn on auto-merge with a merge commit, else a rebase, else a squash, as the repository and its rules allow, and never press merge.
  - When a renumber or merge step has merged the default branch into the pull request, they take a merge commit, else a squash, never a rebase, which would drop that merge ([ADR-0089](template/docs/decisions/project-template/0089-a-pull-request-holding-a-merge-of-the-default-branch-never-lands-by-rebasing.md)).
  - They count the review bot's approval of the head, or its approver app's, such as the NCode Review Approver's ([ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).
  - They resolve a review bot's thread once its next review confirms the fix, or, when they answered that nothing changed, once that approval of the last push is in, and anyone else's thread only once its author replies or reacts.
  - After the merge they run `/finish-plan` and wait for every Actions run on the merge commit; a run that fails again after one re-run stops every agent's landing in the repository, and they open a pull request that reverts the merge.
  - `merge: person`, the default when the line is missing, keeps the merge yours, a new project's `AGENTS.md` starts with `merge: auto`, and a template update never changes the line ([ADR-0065](template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).
- Under either `merge` value, `/run-issues`, `/run-issues-all-in` and `/run-feedback` recommend no merge while an Actions run on the default branch's newest commit has failed ([ADR-0067](template/docs/decisions/project-template/0067-a-failed-run-on-a-merge-commit-stops-the-line.md)).
  They re-run it once, comment once on the pull request whose recommendation they hold back, and recommend it once every run on that commit has passed.
  A pull request whose plan names in its Goal, by its URL, each of those failed runs as a run it fixes is the exception: they recommend it, and land it under `merge: auto`, without re-running those runs ([ADR-0912](template/docs/decisions/project-template/0912-a-pull-request-whose-plan-fixes-the-failed-runs-lands-while-the-line-is-stopped.md)).
  A Dependabot update job, a run whose `path` starts with `dynamic/dependabot/`, doesn't count: they name a failed one in their report instead ([ADR-0069](template/docs/decisions/project-template/0069-a-dependabot-update-job-doesnt-stop-the-line.md)).
  A run GitHub files under that commit for an issue, a pull request or a discussion, such as the review workflow's run for a comment, doesn't count either: it builds, tests and releases nothing of the commit.
  A failed run counts no more once a later run of the same workflow on the same commit has passed, such as one a person started there.
  A workflow whose `push` trigger takes that commit, by its branch and `paths` filters, and that has no run on it two hours after the commit reached the default branch stops the line too, never counting as passed: GitHub dropped the push event that starts it.
  They revert nothing and start no run for it; a person starts a run of it on the commit or lands a later one ([ADR-0080](template/docs/decisions/project-template/0080-a-push-workflow-that-doesnt-run-on-a-merge-commit-stops-the-line.md)).
  They read that commit through `.template/check-default-branch.mjs`, after the Landing section's prelude, so they need Node.js on `PATH`; where the check can't run, they count the line as stopped and say why ([ADR-0919](template/docs/decisions/project-template/0919-a-default-branch-check-that-cant-run-stops-the-line.md)).
- Under either `merge` value, they also recommend no merge until every check run on the pull request's head has completed and none has failed; `/run-issues` and `/run-issues-all-in` give a failed one a fix step built from its job's log, and a check run on an older head needs nothing.
  - Every failed check run first gets one re-run of its failed jobs, also one in a check the pull request adds, which can fail on a runner unlike the one it was written on; only a failure that comes back is judged, and one outside the pull request's changes, such as a timeout in a test it doesn't touch, is left for you. `/run-feedback` does the same.
  - A failure the pull request causes that only a change in another repository can fix, such as names it removes that another repository's code still reads, gets no fix step: the run stops the issue, naming that repository and the issues the fix needs there, to link as its blockers, and its draft pull request stays open until they land.
- With `gate: <command>` it runs that command before it pushes and stops when it fails.
- With `prelude: <command>`, such as `prelude: ./build/env.ps1`, it runs that command first in the gate's PowerShell, dot-sourced.
  - It puts tools such as Node installed through nvs on `PATH`, as the executors do before each Done-when command.
  - The prelude runs only with the gate, so with `gate: none` nothing runs it before the push.
- With `pr-format: <file>#<heading>` it writes the pull request's title and description as that section says.
- With `integrate: direct` it pushes to the default branch, which must fast-forward.
  - When the default branch has moved since the plan branched, it first adds a step that merges it in.
  - It lands once that step is executed and reviewed.
- With `release: tag+release` it also tags the plan's `Release:` version and publishes the release from the changelog.
  - Where the `container_dockerfile` answer names Dockerfiles, the release's merge also publishes each image to the GitHub container registry as `ghcr.io/<owner>/<name>:<version>`, one index of every platform the `container_platforms` answer names, attested and signed in a public repository, and records every image in the release's `image.json`.
    - Then it starts the workflows the `container_release_workflows` answer names.
    - A patch on a protected release line publishes its images once a maintainer tags it and publishes its release; under `release: none` the template renders no `publish-image.yml`, and the `Container image` check runs alone.
    - [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md): A release publishes its container image to the GitHub container registry
    - [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md): Each image is built for every platform, checked, signed and attested before release workflows start
    - [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md): Images publish from protected release lines and only where releases publish, and their check caches layers
  - Where the `helm_chart` answer names charts, the release publishes each to `oci://ghcr.io/<owner>/charts` once every image is recorded, attested and signed in a public repository, and records them in `chart.json` ([ADR-0076](template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md)).

A plan has a `Release:` line only when it changes something a release ships, such as the product's code, its package's readme or its build.

- Its version is major.minor.patch, with no prerelease label, also before 1.0.0: `version.json` takes it exactly, dropping a label it held between releases ([ADR-0075](template/docs/decisions/project-template/0075-a-releases-version-carries-no-prerelease-label.md)).
- One that changes only site pages, CI, decision records, tests or repository docs has none.
  - It lands with no tag and no release, its changelog entries waiting for the next release, under `## [Unreleased]` or, where the project keeps them in files, in its entry file in `changelog.d/`.
- When another plan landed that version first, it moves the plan to the next free version.
  - The plan names its version on the `Release:` line alone, never in its Decisions, so the move leaves no line naming the old version.
  - It adds a step that merges in the default branch and retitles the changelog section.
  - It lands once that step is executed and reviewed.
  - Where the project keeps its entries in files, `/ship-plan` moves the plan's `Release:` line, adding a step that sets `version.json` where the project has one, and the merge's release takes the next free version itself ([ADR-0081](template/docs/decisions/project-template/0081-changelog-entries-are-a-file-per-plan-and-the-merge-settles-the-version.md)).
- In a pre-release project, whose `AGENTS.md` Landing section says `pre-release: untracked` and which has no version tag of 1.0.0 or later, the changelog's `## [Unreleased]` describes the product as it is and has no release section.
  - `/ship-plan` moves the plan's `Release:` line, adding a step that sets `version.json` where the project has one, and publishes the release from `## [Unreleased]`.
  - That works while the plan's pull request is open too: the next `/ship-plan` after the review pushes the step to the pull request, which then merges with a merge commit or a squash, never by rebasing.

When the default branch has changed files the plan also changed, so the pull request couldn't merge, it doesn't push.

- The state script's `conflicts` line names those files, found with `git merge-tree` without touching the working tree.
- `/ship-plan` adds a step that merges the default branch in and says how to resolve each file, and lands once that step is executed and reviewed.
  - A conflicting file the repository's own generator writes is settled by resolving its source and running the generator, and the step's check runs the generator again, so a copy left stale fails it.
- An open pull request gets the same step.
- When another plan also took the number of a decision record this plan adds, `/ship-plan` first adds the step that renumbers this plan's record, then, in the same run, the renumber or merge step the state calls for, so one execution and one review cover them all.
- A branch that merges cleanly isn't merged in: the pull request merges it.

Once the plan has landed it files each of the plan's follow-ups as an issue labelled `follow-up`, or the label `follow-up-label` names, skipping any you named to drop and any an open issue already covers. Each title names the work in at most 70 characters, ending on a whole word; a `(blocked on …)` or `(waits on …)` suffix comes on top.

Before it opens the pull request, and each time it pushes to an open one, it also looks at every open issue with that label, whenever it was filed, since a plan can complete a follow-up filed long before it and name it nowhere, such as one waiting for a cooldown that a template update ends.

- It judges each against the branch's diff, as a review would.
  - It records each one the plan's work completes on a `Completes:` line of `PLAN.md` and adds a `Closes` line for it to the pull request description.
  - It judges the same way each open issue with another label that the plan names in a `Completes #<number>` decision, such as one a scheduled workflow keeps open until a dependency is taken.
  - `/run-issues` keeps that line when it rewrites the description, and `/run-feedback` adds those lines after each push too.
  - An issue the work only partly completes stays open and, once the plan has landed, gets an `Autopilot:` comment naming what the plan did and what remains, and its body is rewritten to describe only what remains.
- With `integrate: direct`, which opens no pull request, it looks for them the same way before it pushes to the default branch, and once the commits land it comments on and closes each issue on the `Completes:` line.

When it asks, you can also name follow-ups to act on next, or all of them.

- They are filed too.
- `/finish-plan` then ends with one command that takes them all to their end: `/run-issues` with every one of them when the project lands through pull requests, or else `/plan-issue` with the first, so the next plan starts while this one's context is fresh.

Before the plan lands, you can instead name follow-ups to fix in its pull request.

- Each becomes an escalated step of the plan, which `/replan-step` plans, then `/orchestrate-plan` and `/review-plan-diff` run it before the next `/ship-plan`.
- Nothing is filed for it.

Where the follow-ups go, and how the command runs:

- `follow-ups: <owner/repo>` in the Landing section files them in another repository instead.
- A follow-up whose line starts with `` `<owner/repo>`: `` is filed in that repository, the one whose files it changes, with that repository's own label; one it can't file there is listed for you, never filed in this repository.
- `follow-ups: none` files none and lists them for you to record.
- It shows what it will do and asks once, and it is safe to run again after a pull request merges.
- Asking the agent to push by hand still works: once every step is `[x]` and the `Reviewed:` line names the commit it pushes, it deletes `PLAN.md` first.

Once the work is upstream, run `/finish-plan` — in the plan's session, or `/finish-plan <name>` from a session in the main checkout.

- It checks every step is done, every commit reached the default branch upstream and, unless the Landing section says `follow-ups: none`, every follow-up was filed.
- It deletes `PLAN.md`, removes the worktree, fast-forwards the default branch and deletes `worktree-<name>`.
- It never pushes.
- It reads that from the `landed` value of the state script, `.template/Get-PlanState.ps1`.
  - When a commit isn't on the default branch upstream, the script asks GitHub, with `gh`, for a merged pull request from the plan's branch.
  - The pull request's merge commit must be on the default branch, and its head must hold the branch's `HEAD` or have its tree, so a squash-merged or merge-queued pull request needs no answer.
- When `landed` isn't `yes`, `/finish-plan` stops to ask.
- For an outside plan, whose `Target:` line names another repository, `landed` is `yes` once its steps are done and reviewed and its branch holds only its empty `Plan:` and `Re-plan step` commits, which are never pushed.
  - `/finish-plan` finishes it without asking once its pull request into that repository has merged or closed.
  - It stops, without asking, while there is no such pull request or it is open, when its read fails, or when the branch holds another commit.
- It also stops when Windows can't delete the folder because a terminal or VS Code window still has it open.

To pull in template improvements, run `.\.template\Update-Project.ps1` ([Update-Project.ps1](docs/update-project.md)), or plan the update with `/plan-template-update`.

- It tries the update on a clone of the project first.
- It then plans the pinned update, the project's checks, fixes to the project files that still describe the old template, and the tests.

### Problems and Lessons Each Run Files

Every command and prompt the template ships, except `execute-step`, ends by looking back over its run, so the template's commands improve from every run ([ADR-0092](template/docs/decisions/project-template/0092-every-command-files-the-problems-and-lessons-of-its-run-as-issues.md)):

- A problem with a shipped command, script or file, such as an instruction that couldn't be followed or a state value that misled, becomes an issue labelled `feedback` in the repository the Landing section's `template-feedback` line names, `NCodeGroup/project-template` by default.
- That repository is public, so the issue describes the shipped text alone and names nothing of your project.
- A lesson about your project that no change in the run held becomes a follow-up, where the `follow-ups` line sends them.
- A lesson about a file the template owns, one `.template/template-owned.txt` lists, goes where a problem goes, since an update replaces that file ([ADR-0946](template/docs/decisions/project-template/0946-a-lesson-about-a-file-the-template-owns-goes-to-the-templates-repository.md)).
- An open issue that already covers one gets a comment instead of a new issue.
- A problem whose text the template's newest release already changed, while your project runs an older template, is filed nowhere: the report says that a template update handles it.
- A subagent a run hands a stage to files nothing itself: it returns its items, and the run files them with its own.
- The run files without asking and lists what it filed near the end of its reply; a run that went as its instructions say files nothing.
- `template-feedback: none` in the Landing section turns the upstream issues off.

### Claude Code Cloud Sessions

A Claude Code cloud session starts on a branch made for it, such as `claude/dreamy-cray-hq5694`, and its instructions say to push only there. The workflow keeps its own branch names, so a plan is still made on `worktree-<name>`, and pushes through that branch instead:

- `/ship-plan` runs `git push -u origin "HEAD:refs/heads/<branch>"` and opens the pull request from it.
- `/run-issues` lands its entries through it one pull request at a time.
- `/address-feedback` and `/run-feedback` work only on a pull request from it.
- The state script and `/finish-plan` find the pull request through the branch it was pushed to.

The session takes the branch from its own instructions, or from a `push-branch:<name>` word in the request, such as `/run-issues #42 #43 push-branch:claude/dreamy-cray-hq5694`, never from a branch's name or a `claude/` prefix.

- It records the branch in the clone's Git config as `plan.pushBranch`.
- `push-branch:none` clears it.

A branch carries one open pull request at a time.

- The next plan pushes once the one before has merged.
- When the host kept the merged branch, `/ship-plan` deletes it on `origin` first, so each pull request starts from the default branch, never from merged history.

## Switch Between Claude and Copilot

There is nothing to switch in the project or in your accounts: both tools stay signed in, and you use the other panel or command. `PLAN.md` and the commits carry the work across; chat history doesn't.

A plan is in its worktree, whichever tool wrote it: to continue it in the other tool, name it from the main checkout, or open `.claude/worktrees/<name>` in VS Code, or `cd` there for Copilot CLI or Claude Code.

- A plan written in Claude Code:
  - From the main checkout, name its worktree: `/orchestrate-plan <name>`, or open its folder, `.claude/worktrees/<name>`.
  - Copilot Chat: the Copilot Orchestrator agent, which runs on Sonnet, and "Execute PLAN.md" — or the Copilot Implementer for one step.
  - Copilot CLI: `/orchestrate-plan`
- A plan written in Copilot:
  - Claude Code: `/orchestrate-plan <name>` from the main checkout, or `/orchestrate-plan` from a session in the worktree; `/execute-step` for one step.
  - With no plan worktree open, they work on a `PLAN.md` left at a checkout's root
- A step that came back `[?]`: `/replan-step N` in either; then execute again in either
  - A step escalated only because its check failed once, whose check then passes twice when `/orchestrate-plan` runs it, is marked done with no re-plan, and the failure becomes a follow-up.
  - A step whose decision the project routes to another planner or a person, such as a change to a decision record, stays `[?]`: `/replan-step` adds its analysis and that route to the step's Escalation line, and `/orchestrate-plan` stops for you.
- A stopped `/address-feedback #42` run:
  - `/address-feedback #42` in the other, from the main checkout.
  - It finishes the run in its worktree, and moves a `feedback-<number>` branch an earlier Copilot version left into it first
- Finished work: `/review-plan-diff`, or Review the work, in either

A typical reason to switch is a limit: when `/usage` shows Claude's 5-hour or weekly limit reached, carry on in Copilot, and come back when it resets. Each request bills the plan of the tool that makes it, so everything run in Copilot is paid by the Copilot plan's owner.

## Repositories Not Made From the Template

Adopt one from this repository's clone. See [Adopt-Project.ps1](docs/adopt-project.md).

```powershell
.\Adopt-Project.ps1 -Path C:\src\other
```

`Adopt-Project.ps1` works out `workflow_tools` from the repository's Copilot and Hybrid agent files.

- A repository that has neither gets Claude Code and Copilot.
- To add the Hybrid agents, which use the shack PC's private model, pass `-Data @{ workflow_tools = 'claude', 'copilot', 'local' }`.

It answers `contributions` with `curated` for a .NET library and `maintainers` for anything else.

- For a repository that takes outside issues and pull requests, pass `-Data @{ contributions = 'open' }` ([ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).
- `New-Project.ps1` asks it, and takes it from `-Data` too.

`Adopt-Project.ps1` ends by printing the command that protects the repository's default branch so changes reach it only through pull requests (`tools\Set-RepositoryBaseline.ps1`, [Set-RepositoryBaseline.ps1](docs/repository-baseline.md)).

`New-Project.ps1 -CreateRemote` runs it for you. Run the printed command once, from this clone, signed in to `gh` as an administrator of the repository on GitHub.

To have the NCode Review bot review a GitHub project's pull requests, and its NCode Review Approver approve them, answer yes to the `code_review` question when you create it. A project that already exists gets `.github/workflows/code-review.yml` from `.\.template\Update-Project.ps1 -Data @{ code_review = $true }`, run in the project.

That update also adds `.github/workflows/code-review-pin.yml`, whose `Code review pin` check loads the release a pull request pins: once the update has merged, run `tools\Set-RepositoryBaseline.ps1 -Repo <owner>/<name>` again from this clone, so the ruleset requires it.

Then set the repository up once, as [docs/adopt.md](docs/adopt.md#5-ncode-review) section 5 says, after NCode Review's runbook, [Set Up NCode Review, End to End](https://github.com/NCodeGroup/code-review/blob/main/docs/setup.md):

- Add the repository to both apps' installations, NCode Review and NCode Review Approver.
- Run `tools\Enable-CodeReview.ps1 -Repo <the repository's name> -ApproverPrivateKeyPath <path to the approver's .pem>` from a clone of `NCodeGroup/code-review`. It creates the `code-review` environment, gives the repository the organization's secrets and stores the approver's key there.

Without that step, the review job fails.

To get the commands and skills in every repository, run:

```powershell
.\workflow\Install-HybridWorkflow.ps1 -User     # Claude Code commands and Copilot CLI skills for every repository, in your user profile
```

`-Repo` installs only the workflow files into one repository, without template updates. Re-run the installer after the template's workflow changes; it overwrites what it wrote.

Each run records the template version it installed in `.template-version` — at the repository root, or in `~\.claude\` and `~\.copilot\` — so you can tell which version a repository or your profile has. [workflow/README.md](workflow/README.md) lists its options.

## The Shack PC's Local Model

The Hybrid agents, and the `execute-step-local` prompt file, execute on `qwen3.6:35b-a3b-coding` on the shack PC's Ollama server through the Ollama extension. Claude Code and the Copilot agents don't need it. Setting it up is in personal-notes: [client-setup.md](https://github.com/polewskm/personal-notes/blob/main/ham-radio/shack/shack-pc/local-ai/client-setup.md).

## Troubleshooting

- Claude Code asks whether to use an API key
  - **Cause:** `ANTHROPIC_API_KEY` is set
  - **Fix:** Decline, and remove the variable
- `claude` isn't recognized after installing
  - **Cause:** The terminal was open before the install
  - **Fix:** Open a new terminal
- Copilot CLI uses the wrong account
  - **Cause:** A `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` or `GITHUB_TOKEN` variable, or the GitHub CLI's login
  - **Fix:** `/user` to see it; remove the variable, or `copilot login` and `/user switch`
- Copilot Chat uses the wrong account
  - **Cause:** VS Code is signed in with several GitHub accounts
  - **Fix:** Accounts menu → Manage Extension Account Preferences → GitHub Copilot Chat
- An agent answers on another model
  - **Cause:** The organization turned that model off, or the model isn't available
  - **Fix:** Select a model in the picker; it's used instead
- Copilot CLI isn't available
  - **Cause:** The organization turned it off
  - **Fix:** Use Copilot Chat or Claude Code
- `New-Project.ps1` or `Update-Project.ps1` can't read the template
  - **Cause:** Git can't reach github.com, or the template is a private copy that Git has no credentials for
  - **Fix:** Check the network; for a private copy, `gh auth setup-git`
- Claude Code stops with a limit message
  - **Cause:** The 5-hour or weekly limit is reached
  - **Fix:** Continue in Copilot, or wait for the reset `/usage` shows
- `/orchestrate-plan` lists plans and asks which one
  - **Cause:** Several plan worktrees are open
  - **Fix:** Name the plan's worktree: `/orchestrate-plan <name>`; `git worktree list` shows them
- `git worktree remove`, `/finish-plan` or a clone reports "Filename too long"
  - **Cause:** A path passes Windows' 260-character limit; a plan's worktree under `.claude/worktrees/` lengthens every path
  - **Fix:** `git config --global core.longpaths true`, then run the command again
- A Node.js build or test fails in a plan's worktree, such as with `Tsconfig not found astro/tsconfigs/strict`, but passes in a clone of its own
  - **Cause:** The worktree is inside the main checkout, and a tool such as Vite found the main checkout's `tsconfig.json`, whose `extends` names a package the main checkout has no `node_modules` for
  - **Fix:** Install the packages in the main checkout too, such as with `npm ci`; the planning commands do this when the main checkout has no `node_modules`
- A Node.js build or test passes in a plan's worktree but fails in CI, such as with `Cannot find module`
  - **Cause:** Node.js found a package the worktree's install lacks in the main checkout's `node_modules`, installed another way, such as with npm before a move to pnpm
  - **Fix:** Run the install, build and tests in a clone outside the main checkout; a plan that changes the package manager, a lock file or the dependencies ends with a step that does

---

**TL;DR:** Install Git, the GitHub CLI, uv and Copier, VS Code, Claude Code (`irm https://claude.ai/install.ps1 | iex`) and optionally Copilot CLI (`winget install --id GitHub.Copilot -e`), plus the Claude Code and Copilot Chat extensions.

Sign Claude Code in with your Claude plan (`claude auth login`, usage credits off, no `ANTHROPIC_API_KEY`) and Copilot with the GitHub account that has your Copilot plan (VS Code's Accounts menu, `copilot login`, no `GH_TOKEN`).

Every template project has the same commands for both — `/plan-feature`, `/orchestrate-plan`, `/replan-step`, `/review-plan-diff` — and `PLAN.md` is the only state they share, so switch whenever you like by using the other panel or command. In Claude Code each plan has its own git worktree, so several sessions work on different plans at once.
