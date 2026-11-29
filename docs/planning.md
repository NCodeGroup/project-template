# Set Up Private Planning

Planning is private and execution is public, as [ADR-0057](../template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md) decides. A private planning repository holds the epics that span repositories, the OKRs, the priorities and the design docs. A private organization Project is the one board over every repository. The stories, tasks and bugs live in the public product repository whose files they change, each as a sub-issue of its epic. NCodeGroup's planning repository is NCodeGroup/planning.

[docs/adopt.md](adopt.md) is the runbook that sets up one repository. This page is the runbook for the planning setup, which every product repository then shares.

## How to Read It

Each step lists Who, Where, Do, Check and Goes wrong.

Commands run in PowerShell 7 from the folder the step's Where names.

## Contents

- [How to Read It](#how-to-read-it)
- [1. Create the Planning Repository](#1-create-the-planning-repository)
- [2. Name It in Each Product Repository](#2-name-it-in-each-product-repository)
- [3. Attach It to Cloud Sessions](#3-attach-it-to-cloud-sessions)
- [4. Move an Existing Epic There](#4-move-an-existing-epic-there)

## 1. Create the Planning Repository

Do this once per organization.

### 1.1 Create It From the Template

- **Who:** an organization owner.
- **Where:** a clone of NCodeGroup/project-template.
- **Do:** Run `.\New-Project.ps1 -Path C:\src\planning -CreateRemote -Owner NCodeGroup -Visibility private -Data @{ project_name = 'NCode Planning'; stack = 'other'; license = 'Proprietary'; contributions = 'maintainers' }`. The repository is made from the template, so the planning commands work there, and `contributions: maintainers` means it takes no outside contributions, which the baseline enforces ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)). `-Visibility private` does three more things. It writes `- protect: hook` into the Landing section of the new `AGENTS.md` before the first commit, because a private repository on GitHub Free has no rulesets and the `pre-push` hook is its only protection ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)); the script's `git config core.hooksPath .githooks` makes the hook run in that clone. It has `README.md`, `CONTRIBUTING.md` and `docs/replies.md` say the repository is private. And the baseline it runs, `tools/Set-RepositoryBaseline.ps1`, reports the rulesets as not available, says the hook provides the protection, and applies every other setting. `codeql.yml` and `scorecard.yml` skip their analysis in a private repository, so their checks pass without running. NCodeGroup/planning was made with these answers, from template v0.142.0, before `New-Project.ps1` wrote the hook line, so its first pull request added it.
- **Check:** `Select-String -Path AGENTS.md -Pattern '^- protect: hook$'` in the new repository finds the line; `gh repo view NCodeGroup/planning --json visibility` prints `PRIVATE`.
- **Goes wrong:** a clone that never ran `git config core.hooksPath .githooks` pushes to `main` unchecked, and so does GitHub's web editor: the hook protects only the clones that run it (ADR-0056).

## 2. Name It in Each Product Repository

Do this once in each product repository whose epics live in the planning repository.

### 2.1 The planning Line

- **Who:** a maintainer of the product repository.
- **Where:** the product repository's clone, on a branch of its own, landed through a pull request.
- **Do:** Set `- planning: NCodeGroup/planning` in the `## Landing` section of `AGENTS.md`. `none`, the default, keeps the project's epics in its own repository. `AGENTS.md` belongs to the project, so a template update never adds the line: a project made before template v0.145.0 has none, which reads as `none`, so add it after the `- board:` line. The planning repository names itself the same way, so `/decompose-issue` runs there too.
- **Check:** `pwsh -NoProfile -File .template/Get-PlanState.ps1` prints `planning=NCodeGroup/planning` on its `landing` line.
- **Goes wrong:** it prints `planning=invalid` for a value that isn't a plain `owner/repo`; with `none`, `/decompose-issue` refuses an epic in another repository.

## 3. Attach It to Cloud Sessions

Do this once per organization.

### 3.1 The Claude GitHub App

- **Who:** an organization owner.
- **Where:** `https://github.com/organizations/NCodeGroup/settings/installations`.
- **Do:** Configure the Claude app. Under Repository access, with Only select repositories, add NCodeGroup/planning, so a Claude Code cloud session can attach it beside the product repository it works in, as ADR-0057's Consequences say.
- **Check:** a new Claude Code cloud session lists NCodeGroup/planning among the repositories it can attach.
- **Goes wrong:** a session without it can't read the epic, so `/triage-issues epic:NCodeGroup/planning#<number>` stops on the read that failed.

## 4. Move an Existing Epic There

Do this for each epic filed in a public repository that belongs in the planning repository.

### 4.1 Transfer the Epic

- **Who:** a maintainer with write access to both repositories.
- **Where:** any folder, with `gh` signed in.
- **Do:** Run `gh issue transfer <number> NCodeGroup/planning --repo NCodeGroup/<repo>`. GitHub moves an issue from a public repository to a private one, never back, so a story whose place is unclear starts in the planning repository, as ADR-0057's decision 7 says. The epic's old URL redirects to its new one, and anyone who can't read the planning repository sees only that it moved. Then delete each story's `Part of` line that names the epic, which `/triage-issues epic:NCodeGroup/planning#<number>` reports with the edit: a public story names its epic only through its sub-issue link.
- **Check:** `gh issue view <new number> --repo NCodeGroup/planning` shows the epic, and `/triage-issues epic:NCodeGroup/planning#<new number>`, run in a product repository, lists its open stories there.
- **Goes wrong:** GitHub transfers an issue only between repositories of the same owner, and refuses a transfer from a private repository to a public one, so an epic moved there by mistake stays private: file it again in the public repository instead.
