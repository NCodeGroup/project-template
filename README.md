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
- [Report Outside Contributions](#report-outside-contributions)
- [Update a Project](#update-a-project)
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

A project, or the organization, can show its stories on a GitHub Project whose Status field has the Kanban columns of [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md): Backlog, Ready, In progress, In review and Done. `tools/kanban-board.mjs` sets one up, on Node.js with no packages: run `gh auth refresh -h github.com -s project` once, then `node tools/kanban-board.mjs --owner NCodeGroup --repo NCodeGroup/<name>`. It adopts the project titled `Kanban`, the one `--project <number>` names or the one `--title <title>` names, or creates it; links it to the `--repo` repository; sets the Status options in that order, keeping each item's status and any other option; and sets the board's description to the work-in-progress limit, two stories in progress and in review together, or `--wip-limit <n>`. GitHub's API sets no built-in workflow, so it lists each one the board needs and whether it is on: "Item closed" and "Pull request merged", which GitHub turns on for a new project and which move an item to Done, and "Item added to project", set to Backlog, and "Auto-add to project", which you turn on in the project's workflow settings. Nor does GitHub's API create or change a view, so it gives the steps that group the board by Parent issue: each epic becomes a swimlane of its stories, and the issues without a parent collect in the No Parent issue group at the bottom, which shows at a glance the work that stands alone. The steps also add the Type and Sub-issues progress fields, so each card shows its type and each epic how far along it is, and sort by Type, to keep each lane's types together. Without the `project` scope it says so and changes nothing. It ends with the line for the project's `AGENTS.md` Landing section, such as `- board: NCodeGroup/7`; then `/triage-issues` moves each ready story to Ready, a plan snapshot moves its issues to In progress, and `/ship-plan` moves them to In review when it opens the pull request. A move that fails, as in a Claude Code cloud session whose network allows only repository paths, is reported and stops nothing. The board has no iteration field: a team that wants sprints adds one in the project's settings. For the organization's private Project over every repository, with its Iteration, Release, Priority and Target date fields and its table and roadmap views, see [Set Up Private Planning](docs/planning.md).

## Report Outside Contributions

A repository whose `contributions` answer is `open` ([ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)) takes pull requests from outside contributors, authors whose association is not owner, member or collaborator and who aren't bots ([ADR-0053](template/docs/decisions/project-template/0053-an-open-repository-asks-outside-contributors-to-sign-off-their-commits.md)). `tools/outside-contributions.mjs` shows whether that is working, so a maintainer can go back to `curated` or `maintainers` when it isn't: run `node tools/outside-contributions.mjs --owner NCodeGroup`, or `--repo NCodeGroup/<name>` once for each repository, on Node.js with no packages and `gh` signed in. It reads the organization's public repositories, archived ones and forks aside, and each one's policy: the `contributions` answer in its `.copier-answers.yml`, or, without one, its `contribution-policy` custom property. For each `open` repository it reports, over the last 90 days or `--days <n>`: the pull requests outside contributors opened, and how many were merged, closed without merging or are still open; the median time to a maintainer's first comment or review, and how many have none yet; the authors with two or more of them merged; and the open `good first issue`s with the oldest one's age. Any other repository gets one line naming its policy, or why it has none. It reads every page of each list but the pull requests, which it reads newest first and stops reading at the first page that reaches back before the period; it reports what it can't read as not readable with the reason, and changes nothing: moving a repository to another policy stays the maintainer's decision.

## Update a Project

Every project carries its update script as `.template\Update-Project.ps1`. Run it in the project:

```powershell
cd C:\src\qso-viewer
.\.template\Update-Project.ps1                # newest template tag; commits the update
.\.template\Update-Project.ps1 -NoCommit      # stages it for review instead
.\.template\Update-Project.ps1 -Ref v0.3.0    # a specific template version
```

From this repository's clone, `.\Update-Project.ps1 -Path C:\src\qso-viewer` does the same: it's a wrapper that runs `template\.template\Update-Project.ps1`, the script's single source.

In a .NET library, the update renders each block the template owns again from the answers, the header block of `README.md` between `<!-- template:readme-header -->` and `<!-- /template:readme-header -->`, its `## Project` block between `<!-- template:readme-project -->` and `<!-- /template:readme-project -->`, and each package readme's block between `<!-- template:package-header -->` and `<!-- /template:package-header -->`, adding none, and names each gap `.template/Test-Readme.ps1` still finds, such as a README without a block, which `/plan-template-update` plans the step for ([ADR-0055](template/docs/decisions/project-template/0055-a-librarys-readme-header-is-a-template-owned-block.md), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).

- `-Path`
  - **Default:** The project the script sits in
  - **Purpose:** The project; it must have no uncommitted changes
- `-Ref`
  - **Default:** The newest tag
  - **Purpose:** Template version to update to
- `-Data`
  - **Default:** None
  - **Purpose:** Answers to change: `-Data @{ author_name = 'K0MTP' }`. Template-owned and merged files follow the new answer; project-owned files don't
- `-NoCommit`
  - **Default:** Off
  - **Purpose:** Stage the update instead of committing it
- `-TemplateClone`
  - **Default:** None: the script clones the template
  - **Purpose:** A clone of the template to read instead of cloning one; when `_src_path` names a folder that isn't on this PC, its `origin` remote becomes the project's template address ([The Template's Address](#the-templates-address))

The script needs no template clone: it clones the template from the address in `.copier-answers.yml` into a temporary folder, with the Git access Copier needs anyway, and deletes it afterwards. The script is template-owned, so it updates itself: when the target version's copy differs from the running one, it hands the update over to that copy, and the newest update logic always does the update. Every version accepts the same parameters, so any version can hand over to any later one. It refuses to run on the default branch (the branch `origin/HEAD` names), because it commits: run it on a branch of its own, such as `git switch -c build/project-template-v0.2.0`, or pass `-NoCommit`.

A project on v0.8.0 or earlier doesn't hand over: its script can't read the newer copy from a template cloned over a URL, so it runs its own, older logic — it prints Copier's raw "Make sure Git >= 2.24 is installed" warning and no "Handing the update over" line — and installs the newer script for the next update ([CHANGELOG.md](CHANGELOG.md#090---2026-10-25)). To run the newest logic on that first update, run the wrapper from a clone of this repository: `git clone https://github.com/polewskm/project-template.git`, then `.\Update-Project.ps1 -Path <project>` in that clone.

On Windows, a project on v0.69.0 to v0.75.0 can't update: the update starts with `copier recopy` at the project's own version, and Git for Windows refuses to check those versions out, because their `uses_node` file names hold a `|`. The script stops before it changes anything when the project's version has a path Git for Windows refuses, names the path, and says to update once from Linux, macOS or WSL, such as with `pwsh ./.template/Update-Project.ps1` in WSL; later updates run on Windows again.

- Template-owned: Replaced by the new version; files the template added are created, and files it removed are deleted. A local edit is discarded and a deleted file restored, and the script lists both, so the change can move into a project file; a file the update leaves as the project had it, such as an edit the new version also makes or a deleted file it also deletes, is listed under neither, and an edited file is left out of the discarded edits when the update keeps every line the edit changed, such as a pin bump the new version also makes beside changes of its own. An action pin, a `uses: <action>@<sha> # <version>` line, that the project moved past the new version's pin of that action in the same file, such as a Dependabot bump the template hasn't made yet, is kept and listed under Kept, so an update never downgrades it; a pin the new version moves as far or further replaces it. A template-owned file that an earlier template version never updated, such as `docs/decisions/project-template/README.md` before 0.59.1, is first reset to the project's version, discarding a local edit, and listed under Refreshed
- Merged: The template's changes since the project's version merge with the project's edits. Only the same lines changed on both sides conflict. A merged file the project deleted stays deleted. An adopted project's `.gitattributes` loses a catch-all text rule, such as `* text eol=lf`, from the lines it kept at adoption, and the script says so: those lines come after the template's, and Git uses the last rule that matches, so the rule overrode the template's binary rules. A merged file the project seems to have replaced, sharing less than half its lines with the template's, gets a suggestion to make it project-owned.
- Project-owned: Including each file, merged or template-owned, that the `project_owned_files` answer names. Never touched, even if the project deleted it. When the template changed one since the project's version, the script shows the template's change, rendered with the project's answers, with `pre-release: untracked` only when `AGENTS.md`'s Landing section says so and with that section's `release` line, leaving out what the project's file already has; copy over what you want
- `.copier-answers.yml`, `.template-version`: Record the new version

Without a conflict the result is one commit, `Update from project-template v0.2.0`:

```text
Handing the update over to the v0.2.0 version of Update-Project.ps1.
Template v0.1.0 -> v0.2.0:
  added     .claude/commands/plan-release.md
  modified  .github/instructions/project-template.instructions.md
  modified  .gitignore
  modified  .template-version
  modified  .template/Update-Project.ps1
  modified  CLAUDE.md

Local edits discarded — these files are the template's; make the change in a project file instead:
  CLAUDE.md

The template changed these project-owned files since v0.1.0. They weren't touched; copy over what you want:

  AGENTS.md:
    @@ -23,3 +23,3 @@ Run from the repository root in PowerShell 7.

    -## Conventions
    +## Conventions and Overrides


Committed "Update from project-template v0.2.0". Review it with: git show --stat
```

The script runs `copier recopy` at the project's current template version, which resets the template-owned files and so shows any local edits, then `copier update --defaults`, which moves to the new version and merges the merged files. If anything else fails, it resets the project to where it was. It stages only what the update changed, the tracked files with `git add -u` and each file it added by name, never with `git add -A`, and from its reset to its end `.git/info/exclude` holds a copy of the project's whole `.gitignore`, an adopted project's kept lines included, so a folder the project ignores, such as `node_modules/` in a checkout with a frontend installed, is never staged, also when the updated `.gitignore` doesn't ignore it. `copier check-update`, run in a project, tells whether a newer template version exists.

When the `license` answer is blank and the repository has no `LICENSE` or `COPYING` file at its root, the update warns, also when the project is already up to date, and prints the command that adds Apache-2.0, NCode Group's license. It never chooses a license itself: a project from before the `license` question gets a blank answer ([ADR-0024](template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md)). When the answer names a license and the root has no license file, such as an SPDX expression the template writes no file for or a deleted `LICENSE.txt`, it warns too, starting `No license file:`, and says to add that license's text as `LICENSE.txt`.

```text
No license: the license answer is blank and the repository has no LICENSE or COPYING file, so no one else may use, copy or change its code, and the OpenSSF Best Practices criteria for a license can't be met. To license it under Apache-2.0, NCode Group's license, which adds LICENSE.txt and COPYRIGHT.txt, run the command below in the repository; for another SPDX license expression, such as MIT, put it in place of Apache-2.0:
  .\.template\Update-Project.ps1 -Data @{ license = 'Apache-2.0' }
```

When the `best_practices_project` answer is set and `README.md` doesn't show the project's OpenSSF Best Practices badge, the update says so, also when the project is already up to date, and prints the line to add near the top of `README.md`, which `documentation_achievements` asks for within 48 hours of earning a level: `README.md` is project-owned, so the template never adds it there ([ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md)).

With NCode Review, when `.github/workflows/code-review.yml` pins `NCodeGroup/code-review` before v1.5.0, passes no `approve: true` or passes it without `approver-private-key`, or `AGENTS.md`'s Landing section doesn't say `draft: yes`, the update says what to change, also when the project is already up to date, to store the approver's key with NCodeGroup/code-review's `tools/Enable-CodeReview.ps1 -ApproverPrivateKeyPath`, and to run `tools/Set-RepositoryBaseline.ps1` again, so the default branch requires one approval, of the last push, once NCode Review's approver is set up or a second person has write access, and none with one writer otherwise, since GitHub counts no approval from NCode Review's own app ([ADR-0022](template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja), [ADR-0034](template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md), [ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)). Both files are the project's, so the update changes neither.

When the project has version tags merged into the current branch that its changelog has no section for, such as releases from before it had a changelog, the update ends with a request to backfill them:

```text
Version tags without a section in CHANGELOG.md: v0.1.0..v0.3.0. To give the changelog the project's full release history, in the repository, run:
  /plan-migration Backfill CHANGELOG.md from the releases v0.1.0..v0.3.0
```

For a .NET library whose current major has a release built with a higher assembly version than `build/ProjectTemplate.props` pins, such as `5.3.0` built as `5.3.0.0` by a build that doesn't pin it, the update writes it into the `version.json` it adds, as the template's ADR-0136 and ADR-0138 say, or, for a library without `version.json`, names the `AssemblyVersion` to set in `Directory.Build.props` until the next major. It leaves `.github/workflows/publish.yml` out of a library whose own workflow already runs `nuget push`, so a published release runs one publisher, and warns when both exist; the `nuget_publisher` answer then names that workflow, so the update also leaves out `release-provenance.yml` and `raise-baseline.yml`, deleting them where an earlier update added them, and renders the documents it adds, and the template changes it shows, with that workflow in place of `publish.yml`. A `version.json` the update adds starts at the patch after the newest release tag, and while the library has one, the update warns about a `publish.yml` that packs without `-p:PublicRelease=true` and names the files that reference Nerdbank.GitVersioning themselves, and each job of the project's own workflows, other than `publish.yml`, that builds, packs, tests or pushes packages with an `actions/checkout` step without `fetch-depth: 0` whose folder holds such a step's working directory (its `working-directory:`, or the job's or workflow's `defaults:`), on which Nerdbank.GitVersioning fails the build, or with a `-p:Version` argument, which it ignores. A NuGet package needs a license: when a library's answers and `-Data` give none, the update stops before it changes anything and prints the `-Data @{ license = '<SPDX expression, such as MIT or Apache-2.0>' }` to run it with. A library from before template v0.63.0 whose `license` answer is blank and whose answers still hold `package_license` takes that value as `license`, and the update says so. With `release: tag+release`, the update also names each workflow the `nuget_publisher` answer names that has no `workflow_dispatch` trigger, through which `tag-release.yml` starts it. For a .NET library on GitHub with `.github/workflows/tag-release.yml` whose `AGENTS.md` Landing section says `release: none` or `tag`, or has no release line, the update prints the one-line change to `- release: tag+release`, under which `tag-release.yml` tags and publishes each release as its pull request merges and starts the publishing workflow, says that the first run publishes nothing while the changelog's newest section is already tagged and released, names `./.template/Publish-Release.ps1 -Policy` and the `## [Unreleased]` → `### Changed` entry that records the change (ADR-0032 item 2), and prints it also when the project is already up to date; it never changes `AGENTS.md`, which is the project's.

To plan an update instead of running it, run `/plan-template-update` in the project, or name a version: `/plan-template-update v0.14.0`. It reads `.copier-answers.yml` and the release notes since the project's version, runs `Update-Project.ps1 -NoCommit` on a clone of the project in a temporary folder, and plans from what that trial changed. The plan's first step runs the update with `-Ref` pinned to the target and `-NoCommit`, so it is committed as a plan step, and a result that differs from the trial escalates. The next steps run the project's checks and fix the project's own files that still describe the old template, and the last runs the project's tests. Every check is judged by its exit code. The planning session files an issue here for each gap in the template that the trial shows. In Claude Code the plan gets its own worktree, unless the project's `plan-executor` subagent predates v0.11.0 and can't run PowerShell there; then it runs on a `build/project-template-<version>` branch in the current checkout. A project on v0.13.0 or earlier doesn't have the command yet: compose it from this repository's clone with `.\workflow\New-PlanPrompt.ps1 plan-template-update`, or install the commands for your user with `.\workflow\Install-HybridWorkflow.ps1 -User`.

### The Update Notice

A GitHub project gets `.github/workflows/template-update.yml`, which runs `.template/Get-TemplateUpdate.ps1` every Monday at 07:00 UTC, and on demand from the Actions tab or with `gh workflow run template-update.yml`. It needs only the workflow's own `GITHUB_TOKEN`, with `contents: read` and `issues: write`. The script reads the project's version from `.template-version`, lists the template's tags at `_src_path` in `.copier-answers.yml` with `git ls-remote`, and takes the newest `vX.Y.Z`, as `Update-Project.ps1` does. While the project is behind, it keeps one open issue labeled `template-update` (it creates the label the first time): it opens "Update to project-template v0.42.0" with the `CHANGELOG.md` sections after the project's version up to that tag, read at that tag; a later run edits that same issue, retitling it and rewriting its text when a newer version comes out, and leaves it alone when nothing changed. A section that doesn't fit in an issue is left out, with a link to the changelog. Once the project is on the newest version, the next run closes the open issue with a comment; with no open issue it does nothing. `/plan-issue` on that issue plans the update with `/plan-template-update`'s instructions, so `/triage-issues` and `/run-issues` send it there too. The script rewrites the issue's text, so put notes in comments. To stop the notices, disable the workflow: `gh workflow disable template-update.yml`. The file is template-owned, so deleting or editing it lasts only until the next update. A template that the workflow's token can't read, such as a private one, fails the run.

### The Template's Address

A project records where its template came from in `.copier-answers.yml` (`_src_path`). The template moved from `polewskm/project-template` to `NCodeGroup/project-template`. GitHub redirects the old address, but only while nobody creates a repository at it, so the update script moves a project over: when `_src_path` is `https://github.com/polewskm/project-template.git`, it changes that one line to `https://github.com/NCodeGroup/project-template.git`, clones from there, and commits the change with the update, even when the project is already at the newest version. A project on an older script gets this with the update that hands over to the newer one ([Update a Project](#update-a-project)).

A project created or adopted from a local clone of the template, with `-Template .` or a clone's folder, records the clone's `origin` remote, such as `https://github.com/NCodeGroup/project-template.git`, rather than the folder, which no other PC has, leaving out a user name or token and recording an SSH address on github.com as its `https://` address, which CI and every PC can read; a clone without an `origin` address leaves the folder, and `New-Project.ps1` and `Adopt-Project.ps1` warn. When `_src_path` names a folder that isn't on the PC the update runs on, the update moves the project to the template's address: the `origin` remote of `-TemplateClone`, a clone of the template to read instead of cloning one, when that is an address, or else `https://github.com/NCodeGroup/project-template.git`, and commits that line with the update. The update notice reads such a project's template at `https://github.com/NCodeGroup/project-template.git`. A project whose own `Update-Project.ps1` is older fails to clone that folder: run `.\.template\Update-Project.ps1 -TemplateClone <a clone of the template>`, which hands the update over to the newer script.

### Resolve a Conflict

When the template and the project changed the same lines of a merged file, the script commits nothing, exits 1, and says how to finish:

```text
Template v0.2.0 -> v0.3.0:
  conflict  .gitignore
  modified  .template-version
  modified  CLAUDE.md

1 file(s) conflict: the template and this project changed the same lines. In each, keep the right lines and delete the <<<<<<<, ======= and >>>>>>> marker lines. Then:
  git add -u
  git diff --cached --check     # prints any marker you missed
  git commit -m "Update from project-template v0.3.0"
To abandon the update instead: git reset --hard; git clean -fd
```

The rest of the update is already in place and staged, deletions included; only the conflicting lines wait for you, so once you resolve them, `git add -u` stages the whole update. In the file, the top half is the project's version and the bottom half the template's:

```text
<<<<<<< before updating
Thumbs.db # project
=======
Thumbs.db # template
>>>>>>> after updating
```

VS Code lists the file under Merge Changes in Source Control and calls the halves Current and Incoming, with Accept buttons above each block. Git won't commit while a file is still unmerged, but `git add` marks it resolved even with markers left in it, so run `git diff --cached --check` before committing.

A conflict in a template-owned file comes from a copy of the project's own, such as a `build/dod.ps1` the template now adds. The script then also names the file and prints the `.\.template\Update-Project.ps1 -Data @{ project_owned_files = ... }` that makes it project-owned, so the project keeps its copy: abandon the update and run that instead ([Project-Owned Files](docs/files.md#project-owned-files)).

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
