# Project Template

Private [Copier](https://copier.readthedocs.io/) template for new repositories set up for plan-then-execute AI coding: Claude Opus plans each change into `PLAN.md`, a cheaper model executes it one verified step at a time, and any step that needs a decision goes back to Opus. Every project works with Claude Code and with GitHub Copilot, and you can switch between them at any time ([Claude Code or GitHub Copilot](#claude-code-or-github-copilot)). The base works for any language, with the decisions behind its rules recorded as ADRs; a .NET layer adds shared build settings, analyzers, banned APIs, C# and test conventions, and for libraries the license files, icon and a NuGet publish workflow. It serves NCodeGroup's repositories, which are on GitHub, and supports no other host: GitLab isn't supported, and a GitLab template, if one is ever needed, is a separate template there ([ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)). Every project made from it can pull later template improvements with `Update-Project.ps1`.

**Related:** [Configuration G](https://github.com/polewskm/personal-notes/blob/main/ham-radio/shack/shack-pc/local-ai/configuration-g.md) — the accounts, the shack PC, the VS Code tunnel and the daily loop this template is built for. [Plan-and-execute](https://github.com/polewskm/personal-notes/blob/main/ham-radio/shack/shack-pc/local-ai/plan-and-execute.md) — how the workflow works and how to choose between its variants. This repository is the single source of truth for the workflow's templates and scripts ([workflow/](workflow/)); personal-notes and every project consume them. [USAGE.md](USAGE.md) — setting up a PC for Claude Code and GitHub Copilot, and using and switching between them.

## Table of Contents

- [Adopt a Project, End to End](docs/adopt.md): every manual step, in order, to create or adopt a repository and finish its setup
- [Set Up Private Planning](docs/planning.md): the private planning repository, the setting that names it, and the organization Project, for epics that span repositories
- [What a Project Gets](#what-a-project-gets)
  - [The Files a Project Gets](docs/files.md)
- [Claude Code or GitHub Copilot](#claude-code-or-github-copilot)
- [Extend or Override the Template](#extend-or-override-the-template)
- [Questions](docs/questions.md)
- [Create a Project](#create-a-project)
  - [New-Project.ps1](docs/new-project.md)
- [Adopt an Existing Repository](#adopt-an-existing-repository)
  - [Adopt-Project.ps1](docs/adopt-project.md)
- [Protect the Default Branch](#protect-the-default-branch)
  - [Set-RepositoryBaseline.ps1](docs/repository-baseline.md)
- [Plan on a Kanban Board](#plan-on-a-kanban-board)
  - [kanban-board.mjs](docs/kanban-board.md)
- [Report Outside Contributions](#report-outside-contributions)
  - [outside-contributions.mjs](docs/outside-contributions.md)
- [Update a Project](#update-a-project)
  - [Update-Project.ps1](docs/update-project.md)
- [Commit Attribution](#commit-attribution)
- [Stay Current](#stay-current)
- [Change the Template](#change-the-template)
  - [The Template's Tests](docs/tests.md)
- [Publish the Template](#publish-the-template)
- [Repository Layout](docs/layout.md)

## What a Project Gets

Every file has one of three owners, listed in `copier.yml`:

| Owner | Files | On [update](#update-a-project) |
|---|---|---|
| Template | The workflow machinery | Replaced; an edit in the project is discarded |
| Template and project, merged | Settings files whose tools can't include a second file | The template's changes merge with the project's edits, like a Git merge |
| Project | `AGENTS.md`, `README.md`, `.node-version` (with `uses_node`) and, for .NET, `Directory.Build.props` and, for a library, `version.json` | Never touched |

Where a tool can include a second file, the template's part and the project's part are separate files, so the project changes the template's behavior without editing it ([Extend or Override the Template](#extend-or-override-the-template)).

### Template-Owned Files

> The template-owned files, and what each one does, are listed in [The Files a Project Gets](docs/files.md#template-owned-files).

### Merged Files

> The merged files, and how an update merges each one, are listed in [The Files a Project Gets](docs/files.md#merged-files).

### Project-Owned Files

> The project-owned files, and how a project takes a file over, are listed in [The Files a Project Gets](docs/files.md#project-owned-files).

## Claude Code or GitHub Copilot

Every project carries the same workflow for both, so you can work on it with your Claude plan or your Copilot plan, and switch whenever you like: open the other panel in VS Code, or run `claude` or `copilot` in a terminal. Nothing in the project needs to change. `PLAN.md` is the only state the tools share, so one can plan and another execute, re-plan or review. Each plan lives in its own git worktree, `.claude/worktrees/<name>/`, in every tool, so several sessions can work on different plans at once; a Copilot session starts each command in the plan's folder; open that folder to continue the plan in the other tool. A Claude Code cloud session, which may push only to the branch made for it, still makes each plan on its own branch and lands it through that branch, one pull request at a time ([USAGE.md](USAGE.md#work-on-a-project)). Each request bills the plan of the tool that makes it.

[USAGE.md](USAGE.md) is the guide: the tools to install, signing in to each, the commands per tool, switching mid-plan, and troubleshooting.
## Extend or Override the Template

A project never edits a template-owned file. It adds to the template and overrides it with files of its own, which win where they differ.

`AGENTS.md` is the project's index. Its first entry imports the template's rules; every entry after it is the project's:

```markdown
## Instructions

- @.github/instructions/project-template.instructions.md — the plan-then-execute workflow and base conventions, from the project template. …
- @.github/instructions/api.instructions.md — how this project designs its HTTP API
- @docs/agents/releases.md — how to cut a release
```

- Add an instruction, or override one of the template's, for every agent
  - **Add:** A line under Conventions in `AGENTS.md`, or a file listed in its index as `@<path> — what it covers`. A `.github/instructions/<name>.instructions.md` file with an `applyTo` glob also reaches Copilot automatically
  - **Picked up by:** Claude Code imports each `@` entry; Copilot reads `AGENTS.md` and loads every `.github/instructions/` file; other agents follow the index
- Add a command, skill or agent
  - **Add:** A file with a new name in `.claude/commands/`, `.github/prompts/`, `.github/skills/<name>/` or `.github/agents/`
  - **Picked up by:** The tool; updates leave it alone
- Add an instruction for Claude Code only
  - **Add:** `.claude/rules/<name>.md`
  - **Picked up by:** Claude Code loads every file there
- Override a .NET build setting
  - **Add:** A property in `Directory.Build.props`, after its import of `build/ProjectTemplate.props`
  - **Picked up by:** MSBuild: the later value wins
- Change a merged file — `.gitignore`, CI, editor settings, permissions
  - **Add:** Edit the file; later template changes merge into it
  - **Picked up by:** —

An instruction override is the project's word against the template's, so say it plainly — "Ignore the template's rule on X; here, do Y" — and the agents follow the project.

## Questions

> The questions Copier asks, each one's default and what it affects are in [Questions](docs/questions.md).

## Create a Project

`New-Project.ps1` makes a new repository from the template: it asks the [questions](docs/questions.md), writes the files, runs `git init` and makes the first commit. With `-CreateRemote` it also creates the repository on GitHub and protects its default branch.

```powershell
.\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote
```

**Reference:** [New-Project.ps1](docs/new-project.md): its parameters, what it runs, and notes for public and .NET projects. [docs/adopt.md](docs/adopt.md) is the step-by-step runbook.

## Adopt an Existing Repository

`Adopt-Project.ps1` brings an existing repository under the template with no questions asked: it works out the answers, applies the template, runs the build and tests, and commits.

```powershell
.\Adopt-Project.ps1 -Path C:\src\Buffers
```

**Reference:** [Adopt-Project.ps1](docs/adopt-project.md): its parameters, what it refuses, how it works out each answer and treats each file, and what it leaves to you.

### How it works

> How the script works out each answer and treats each file the repository already has is in [How it works](docs/adopt-project.md#how-it-works).

### Legacy Adapters

> The adapters that remove an old setup the template replaces, and how to add one, are in [Legacy Adapters](docs/adopt-project.md#legacy-adapters).

## Protect the Default Branch

`tools/Set-RepositoryBaseline.ps1` makes a GitHub repository take changes only through pull requests: a "Protect main" ruleset on the default branch, a "Protect release tags" ruleset, the security settings a public project should have, auto-merge, the contribution policy and the `pull_request_target` event policy the code-review workflows need. `New-Project.ps1 -CreateRemote` runs it, and running it again brings a repository up to date.

```powershell
.\tools\Set-RepositoryBaseline.ps1 -Repo Buffers -WhatIf
```

**Reference:** [Set-RepositoryBaseline.ps1](docs/repository-baseline.md): each ruleset and setting, when the script changes or leaves it, and its organization mode. [docs/adopt.md](docs/adopt.md#2-protect-the-default-branch-and-tags) says when to run it.

## Plan on a Kanban Board

`tools/kanban-board.mjs` sets up a GitHub Project whose Status field has the Kanban columns Backlog, Ready, In progress, In review and Done, and prints the `board` line for a project's `AGENTS.md` Landing section.

**Reference:** [kanban-board.mjs](docs/kanban-board.md): how to run it, what it sets, and the steps GitHub's API leaves to you. For the organization's private Project, see [Set Up Private Planning](docs/planning.md).

## Report Outside Contributions

`tools/outside-contributions.mjs` reports, for each repository whose `contributions` answer is `open`, how outside contributors' pull requests fared over the last 90 days, so a maintainer can tell whether the policy is working.

**Reference:** [outside-contributions.mjs](docs/outside-contributions.md): how to run it and what each line reports.

## Update a Project
Every project carries `.template\Update-Project.ps1`, which moves it to the newest template version in one commit: template-owned files are replaced, merged files take the template's changes, and project-owned files are never touched.

```powershell
.\.template\Update-Project.ps1                # newest template tag; commits the update
```

**Reference:** [Update-Project.ps1](docs/update-project.md): its parameters, what happens to each file, the warnings it prints, and how to plan an update with `/plan-template-update`.

### The Update Notice

> The weekly workflow that opens an issue when a newer template version exists is in [The Update Notice](docs/update-project.md#the-update-notice).

### The Template's Address

> How a project records where its template came from, and how the update moves an old address, is in [The Template's Address](docs/update-project.md#the-templates-address).

### Resolve a Conflict

> What to do when the template and the project changed the same lines is in [Resolve a Conflict](docs/update-project.md#resolve-a-conflict).

## Commit Attribution

A commit records the people who wrote it. AI tools add their own attribution by default — Claude Code a `Co-Authored-By: Claude <noreply@anthropic.com>` trailer and a `Claude-Session:` trailer, Copilot a `Co-authored-by: Copilot` trailer, and Codex, Cursor, Devin, Jules, Gemini, Grok, GitLab Duo, aider and other agents their own trailers, footers, session links or bot accounts — and GitHub then lists the agent as a contributor, which only rewriting published history undoes. Every project, and this repository, prevents it at the source, in settings and rules that travel with the repository, and enforces nothing ([ADR-0018](template/docs/decisions/project-template/0018-agent-attribution-is-avoided-not-enforced.md)):

| Layer | Stops |
|---|---|
| `attribution` in `.claude/settings.json`: `commit` and `pr` empty, `sessionUrl` off | Claude Code's trailers and pull request text |
| `git.addAICoAuthor` off in `.vscode/settings.json` | VS Code's own Copilot trailer when you commit from Source Control |
| The rule in `.github/instructions/project-template.instructions.md` (here, `AGENTS.md`) | Agents that write the commit message themselves, such as Copilot's |
| `/ship-plan` and `/run-issues` delete agent attribution lines from the pull request title and description they write (`workflow/templates/_pr-attribution.md`) | Attribution in the text the workflow writes |

Nothing checks for attribution or fails over it: no hook rewrites or refuses a commit, no CI job or required check fails a pull request, push or pipeline, and no workflow command reads a post back to remove a footer, such as the `_Generated by [Claude Code](…)_` line a Claude Code cloud session appends, or reports one. What gets through stays. A repository whose ruleset still requires a `Commit attribution` check, from a template version before v0.83.0, drops it from the required checks, or every pull request waits for a check no workflow reports; `.template/Update-Project.ps1` says so when its update removes the check.

## Stay Current

A project pins exact versions so that a build today matches a build next month: each package, each CI action (by commit SHA), the .NET SDK in `global.json`, and the template version in `.template-version` (from `_commit` in `.copier-answers.yml`). Pinned versions never update themselves; something has to notice each new upstream release and change the pin.

- A GitHub project's CI actions, packages and .NET SDK: Dependabot, built into GitHub: `.github/dependabot.yml` turns it on, with nothing to install or sign up for. Each week it opens a pull request for newer versions that are at least three days old (its cooldown) — every update of one kind together, except a new release of the NCode Review action, which comes alone, and security updates in a pull request of their own per ecosystem — which CI tests and you merge. Dependabot doesn't offer a new .NET SDK major: moving the target frameworks to a new .NET major version is a planned migration, `/plan-migration`
- A project's template-owned files: [`.template\Update-Project.ps1`](#update-a-project), run in the project. `copier check-update`, run there too, tells whether a newer tag exists. On GitHub, the weekly `template-update` workflow opens an issue when one does ([The Update Notice](#the-update-notice))
- A repository or user profile with only the workflow installed (`workflow\Install-HybridWorkflow.ps1 -Repo` or `-User`): By hand: re-run the installer from a clone at the newest tag. The version it has is in `.template-version` — at the repository root, or in `~\.claude\` and `~\.copilot\` for the profile
- This template's generated workflow files: `tools/Update-Template.ps1` regenerates them from `workflow/templates`; `tests/Test-Template.ps1` fails when they're behind
- This template's own CI actions, in `.github/workflows/test-template.yml`; the Node.js packages its tests use, the yaml and nunjucks packages `tests/Test-Template.ps1` runs for its YAML and `_exclude` checks, pinned in `tests/node/package.json` and its lock file; and the Python programs its tests run, the Copier CI installs and the pre-commit `tests/Test-GitHooks.ps1` runs through uvx, pinned in `tests/requirements.txt`: Dependabot in this repository

The pins inside `template/` — the actions in `ci.yml.jinja` and in the `.github/actions/install-dotnet` action, and the SDK in `global.json` — are in merged files, which each project's Dependabot keeps current on its own. A template release that moves the same pin to a different version conflicts on that line (keep the newer version), so change a pin in the template only when you change that step anyway, or to keep new projects from starting far behind. The pins in the template-owned workflows, such as `scorecard.yml`, `tag-release.yml`, `template-update.yml` and `code-review-auto-merge.yml`, are replaced by each update instead, except that when a project's Dependabot moved one past the template's, the update keeps the project's newer pin and lists it under Kept. Keep those pins current here too, so a new project doesn't start behind.

A Dependabot pull request that only moves the NCode Review pin in `.github/workflows/code-review.yml` to a newer minor or patch release merges itself. `.github/workflows/code-review-auto-merge.yml` runs from the default branch on `pull_request_target` for Dependabot's pull requests from the repository itself, with only `contents: write` and `pull-requests: write`, and checks nothing out: it reads the update with `dependabot/fetch-metadata`, which must name `NCodeGroup/code-review` alone, checks through the API that every changed line is in a `.github/workflows/*.yml` file and is that action's `uses:` line, pinned to a full commit SHA with its `# vX.Y.Z` tag, and runs `gh pr merge --auto` for the commit it checked, with the first merge method that both the repository's settings and the active rules of the branch it merges into allow: a merge commit, else a rebase, else a squash. A ruleset's allowed merge methods and its "Require linear history" rule count; when no method is left, the run fails and says so. Classic branch protection's "Require linear history" can't be read with the workflow's token: a repository that sets it there should turn merge commits off in its settings, or require linear history in a ruleset instead. The bump then merges once the checks the default branch requires pass, and, where the ruleset requires an approval, once it is approved: where NCode Review's approver is set up, `code-review.yml` reviews Dependabot's pull requests by itself and the NCode Review Approver approves a clean review, so the bump merges with no person's action ([ADR-0041](template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md)); the workflow approves nothing. A major release, which can change the inputs the caller passes, a pull request that updates other dependencies too, and any other change wait for you. Dependabot puts every other action update of a week in one pull request, but `.github/dependabot.yml` gives `NCodeGroup/code-review` a group of its own, `ncode-review`, listed before the catch-all group, since Dependabot puts an update in the first group that matches it: so the bump comes in a pull request of its own whatever else moved. Auto-merge has to be allowed in the repository's settings, which `tools/Set-RepositoryBaseline.ps1` does ([Protect the Default Branch](#protect-the-default-branch)). A project without `code-review.yml` gets no such pull request, so the workflow never merges anything there; to stop it, `gh workflow disable code-review-auto-merge.yml`. It is the one exception to ADR-0006, "a person merges every pull request; an agent never does": `docs/decisions/project-template/0006-a-person-merges-every-pull-request.md` records its scope and why the rule's reason, nothing merging over a review no person read, doesn't apply to a pin bump to a release that was itself reviewed and merged in NCodeGroup/code-review.

## Change the Template

1. Edit the base files under `template/`: `*.jinja` files are rendered with the answers, every other file is copied as is. Keep every file and folder name plain: a name never holds a Jinja tag. To give a file only to some projects, list its path in an `_exclude` entry of `copier.yml`, under the condition on which a project doesn't get it, such as `{% if stack is defined and stack != 'dotnet' %}` for the .NET layer; one entry can list several paths, one per line. Test every answer the condition reads with `is defined`, as those entries do: `copier update` applies the new version's `_exclude` to its render of the project's old version too, whose answers can lack it, and a file excluded there is left in the project, not deleted, so a later version that narrows a file's condition leaves the file in the projects that already have it. Copier checks out the whole template repository, so every path must check out on Windows, Linux and macOS alike, with no setting such as `core.longpaths`: `tests/Test-WindowsFileNames.ps1` fails a path with a character Windows forbids in file names (`<>:"|?*\` or a control character), a name Windows reserves, such as `CON` or `NUL`, a name that ends in a dot or a space, a Jinja tag, or more than 160 characters. `tests/Compare-Renders.ps1 -Base <commit>` checks that a change renders, and updates a project, exactly as the template at that commit does. A new file is template-owned unless `copier.yml` lists it under `_merged_files` or `_skip_if_exists`. Each `_skip_if_exists` entry starts with `/`, such as `/README.md`: Copier reads the entries like `.gitignore` patterns, so a name without a `/` also matches every file of that name deeper in the tree, such as `docs/decisions/project-template/README.md`, and keeps updates from replacing it. `tests/Test-UpdateSkipPatterns.ps1` fails an entry without one. Keep a file template-owned whenever its tool can include a second, project-owned file; list it under `_merged_files` when it can't. A question that a later version adds must be read through a default wherever `copier.yml` uses it before the question is answered — the `_exclude` patterns read `workflow_tools | default([...])` — because an update renders the old version's files with the new `copier.yml` before the project has that answer; without the default an old project's update stops with conflicts. `tests/Test-Template.ps1` fails an `_exclude` pattern that excludes anything without the answer.
2. For the workflow commands, agents and prompts, edit the source templates in [workflow/templates](workflow/templates/), then run `.\tools\Update-Template.ps1` to regenerate their copies under `template/` and at the repository root.
3. Run `.\tests\Invoke-AllTests.ps1` (add `-SkipDotnetBuild` to skip the .NET build and pack) and confirm its last line reads `All tests: PASSED`. It runs every `tests\Test-*.ps1` suite, each in its own PowerShell process and up to one per processor at once (`-ThrottleLimit <n>` sets how many; `-Serial` runs one at a time), so a full run takes about as long as its slowest suite. Once all have finished it prints `PASS` or `FAIL` and the time for each, in name order, with a failed suite's `FAIL` lines and the path of its full log, then the run's wall-clock time as `Time: <m:ss>`, and exits 1 when any suite fails. It also runs each end-to-end fixture setup that `.github/workflows/test-template.yml` runs, every `run: ./tests/e2e/<script>.ps1 -SetupOnly` line with the arguments it gives, such as `-Scenario rest`, each with a `-Work` folder of its own in the run's folder, and prints their results after the suites', in the workflow's order, as `PASS  e2e/<script>.ps1 -SetupOnly …`: a setup builds and checks its fixture without a model, so a change that breaks one fails the local run as it fails CI. To measure a change, `.\tests\Measure-Suites.ps1 -Name <suite>` times suites one at a time instead: `-Repeat <n>` prints the median of n runs, and `-MaxSeconds <s>` fails a suite slower than that.
4. Add the version's section to `CHANGELOG.md` in its Keep a Changelog format (`## [0.2.0] - <date>` below `## [Unreleased]`, entries under `### Added`, `### Changed`, `### Fixed` and the other groups, and the compare links at the end) and land the change through a pull request: this repository's `main` takes no direct pushes ([AGENTS.md](AGENTS.md)'s Landing section). Once it merges, the Release workflow (`.github/workflows/release.yml`) tags the commit it merged as and publishes the GitHub release from that section; when its run fails, run it again from the Actions tab. For a planned change, the plan's last step writes these notes, and `/ship-plan` does the rest: it drops the empty plan commits, pushes the branch and opens the pull request, and, run again after the merge, files the plan's follow-ups as issues and closes the issue.

> What each test suite checks, and how the end-to-end tests run, are in [The Template's Tests](docs/tests.md).

## Publish the Template

Once, from this folder:

```powershell
git add -A
git commit -m "Create the project template"
git tag v0.1.0
gh repo create NCodeGroup/project-template --public --source . --remote origin --push
git push origin v0.1.0
```

Copier picks the newest tag, so a change reaches projects only once it is tagged and pushed.

## Repository Layout

> Every file and folder in this repository, and what it is for, is listed in [Repository Layout](docs/layout.md).

---

**TL;DR:** `.\New-Project.ps1 -Path C:\src\<name> -CreateRemote` creates a project with `AGENTS.md`, `CLAUDE.md`, Claude Code permissions, the plan-then-execute commands and agents for Claude Code, Copilot Chat and Copilot CLI — switch between your Claude and Copilot plans at any time — CI, Dependabot, and optional .NET settings, then creates its repository on GitHub, public, and pushes. Add `-Visibility private` for a private repository. Every file has one of three owners: template-owned files are replaced on every update and never edited; merged files — settings whose tools can't include a second file — take the template's changes merged with the project's edits; and project-owned files, including the `AGENTS.md` index, are never touched. `.\.template\Update-Project.ps1`, run in a project, updates itself to the newest version first, then does all three and commits, or stops on a same-line conflict in a merged file. Dependabot keeps each GitHub project's actions, packages and SDK current through weekly pull requests. Change the workflow in `workflow/templates`, run `tools/Update-Template.ps1` and `tests/Test-Template.ps1`, then tag and push; this repository is its single source of truth. `.\Adopt-Project.ps1 -Path <repository>` brings an existing repository under the template.
