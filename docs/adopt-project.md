# Adopt-Project.ps1

> Part of the [Project Template README](../README.md). [docs/adopt.md](adopt.md) is the runbook; this page is the reference for the script.

`Adopt-Project.ps1` brings a repository that already exists under the template, so it gets the workflow and later updates. Run it from this clone, on a repository with a clean working tree. It needs the same tools as [New-Project.ps1](new-project.md).

## Examples

```powershell
.\Adopt-Project.ps1 -Path C:\src\Buffers                                                    # works out the answers, adopts, verifies, commits
.\Adopt-Project.ps1 -Path C:\src\Buffers -Data @{ workflow_tools = 'claude', 'copilot', 'local' }    # adds the Hybrid agents, which use the shack PC's private model; without it a repository with no Copilot or Hybrid agent files gets Claude Code and Copilot only
.\Adopt-Project.ps1 -Path C:\src\Buffers -Data @{ project_owned_files = '.github/workflows/ci.yml' }  # keeps the repository's own CI workflow as it is, and later updates show the template's changes to it
.\Adopt-Project.ps1 -Path C:\src\Buffers -NoCommit                                          # stages the result for review instead
```

## Parameters

- `-Path`
  - **Default:** —
  - **Purpose:** The repository's root folder
- `-Template`
  - **Default:** `https://github.com/NCodeGroup/project-template.git`
  - **Purpose:** Template source.
    - `.` uses this clone.
    - A clone's `origin` remote becomes the address the project records ([The Template's Address](update-project.md#the-templates-address)).
- `-Ref`
  - **Default:** The newest tag
  - **Purpose:** Template version to use
- `-Data`
  - **Default:** None
  - **Purpose:** Answers that win over everything the script works out: `-Data @{ stack = 'node' }`
- `-NoVerify`
  - **Default:** Off
  - **Purpose:** Skip the build and test commands before the commit
- `-NoCommit`
  - **Default:** Off
  - **Purpose:** Stage the result instead of committing it.
    - It still verifies unless `-NoVerify` is also given.

## What It Refuses

The script refuses a repository in these cases.

- The folder isn't the root of a Git repository.
- The folder has uncommitted changes.
- The folder has no commits yet.
- The folder already has `.copier-answers.yml`; use `Update-Project.ps1` instead.
- Git has no `user.name` or no `user.email`.
- The `origin` remote isn't on GitHub.
- A `-Data` `git_host` is other than `github`, saying the template is for NCodeGroup's GitHub repositories only ([ADR-0040](../template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

## How it works

Copier keeps its clone of the template in a folder of the run's own: the script points `COPIER_CACHE_DIR` at it, deletes it afterwards and puts the variable back, so adoptions and updates running at once on one PC never share Copier's mirror of the template.

### The Answers

The script never asks a question. Each answer comes from the first of these that has it:

1. `-Data`.
2. A [legacy adapter](adopt-project.md#legacy-adapters).
3. What the script works out from the repository.
4. The template's default.

The script works out these answers:

- `stack`: the first of these that matches.
  - `dotnet` if there is a solution or a C#, F# or VB project within two folders of the root.
  - `node` if `package.json` is at the root.
  - `python` if `pyproject.toml`, `requirements.txt` or `setup.py` is.
  - `other` if there is an OpenTofu or Terraform file (`.tf`, `.tofu` or `.tftest.hcl`) within two folders of the root.
  - `powershell` if there is a `.ps1`, `.psm1` or `.psd1` file outside the `build`, `eng`, `scripts`, `tools` and `.github` folders at the root.
  - Otherwise `other`.
- `project_name`: the first of these that has it.
  - The only solution's name.
  - The `origin` remote's repository name.
  - The main checkout's folder name, so a Claude Code worktree doesn't name the project after itself.
- `author_name` (.NET): `Authors`, else `Company`, in the root `Directory.Build.props`.
- `license`: the first of these that has it.
  - `PackageLicenseExpression` in the root `Directory.Build.props` (.NET).
  - `Apache-2.0` or `MIT` when the root `LICENSE`, `LICENSE.txt`, `LICENSE.md` or `COPYING` holds that license's text.
  - Blank, never the template's `Apache-2.0` default, and the adoption warns when the repository has no license file ([ADR-0024](../template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md)).
- `build_command`, `test_command` (.NET): `dotnet build <solution>` and `dotnet test <solution>`, when the only solution isn't at the root.
- `package_manager` (Node.js): the first of these that has it.
  - The one the `packageManager` field in `package.json` names.
  - The one whose lockfile is at the root (`pnpm-lock.yaml`, `yarn.lock`, `bun.lock` or `bun.lockb`).
  - npm.
- `uses_node` (not Node.js): yes when either of these holds; a Node.js repository takes the default, yes.
  - A `package.json` is within two folders of the root, outside `bin`, `obj`, `node_modules`, `.git` and `.claude`.
  - A `.nvmrc` or `.node-version` is at the root.
- `build_command`, `test_command` (Node.js): `<package_manager> run build` and `<package_manager> run test`.
  - Each is set only when `package.json` has that script and the `test` script isn't the failing placeholder `npm init` writes.
  - Otherwise it is blank.
- `workflow_tools`: `claude`, plus these.
  - `copilot` if `.github/agents/copilot-*.agent.md`, `.github/skills/` or `.github/prompts/` exists.
  - `local` if `.github/agents/hybrid-*.agent.md` exists.
  - With none of these, the template's default (`claude` and `copilot`), and the script prints a line saying so and how to add `local`.

Everything else takes the template's default. The script then does the following.

- It prints the answers.
- It runs `copier copy --overwrite`.
- It enables the template's Git hooks (`git config core.hooksPath .githooks`) unless one of these holds; then it warns, naming the command that runs them.
  - The repository already sets its own hooks path.
  - The repository has hooks in `.git/hooks`, which a hooks path would turn off.
  - The repository uses pre-commit, which won't install while a hooks path is set.

### Files the Repository Already Has

What the script does with a file the repository already has depends on the file's owner ([What a Project Gets](../README.md#what-a-project-gets)).

- **Template:** Replaced by the template's file; the repository's copy is discarded.
  - The exception is a file the `project_owned_files` answer names: then the repository's copy is kept exactly as it is, and later updates show the template's changes to it.
- **Merged:** Rebuilt as the template's file plus the repository's own content, so a later update merges the repository's content like any project's edits (below).
- **Project:** Kept.
  - `AGENTS.md` gains the template's rules as an index entry: first under its `## Instructions` heading, else in a new `## Project Template` section before its first section, else at the end.
  - `Directory.Build.props` gains the import of `build/ProjectTemplate.props` as its first element, so its own settings override the template's.
  - An `AGENTS.md` the template writes, for a repository that had none, says `pre-release: tracked` in its Landing section, since the repository has a history (ADR-0015).
  - A `.node-version` the repository has is kept.
  - With only a `.nvmrc` that names a version number, such as `v22`, `.node-version` gets that version, and any other `.nvmrc` value is a follow-up.

A merged file is rebuilt by type.

- **A file the `project_owned_files` answer names**, such as `-Data @{ project_owned_files = '.github/workflows/ci.yml' }`: The repository's file, exactly as it is.
  - Copier doesn't touch it, and a file the repository lacks isn't created.
  - Later updates leave it alone and show the template's changes to it ([Merged Files](files.md#merged-files)).
  - A template-owned file can be named too.
  - A file the template doesn't render, or one of the update's own files (`.copier-answers.yml`, `.template-version`, `.template/`), stops the adoption before it changes anything.
- **`.gitignore`, `.gitattributes`, `.editorconfig`:** The template's file, then the repository's lines under a comment.
  - `.editorconfig` drops its `root =` lines.
  - `.gitattributes` drops a catch-all text rule such as `* text eol=lf`, because Git uses the last rule that matches and the repository's lines come after the template's, so it would override the template's binary rules and corrupt an image.
  - An update sets those lines aside while Copier merges and puts them back at the end, so a template change never conflicts with them.
- **`*.json`:** The two merged key by key in the template's order.
  - The repository's values win and lists are combined.
  - Comments are dropped, and the report says so.
  - The exception is `global.json` with a partial SDK version, such as `10.0.0`, and a `rollForward` policy: the template's CI reads it with `actions/setup-dotnet`, which rejects that, so the template's file is used and the report says so.
- **`*.props`:** The template's file with the repository's elements added before `</Project>`.
- **Anything else, such as YAML CI and Dependabot files:** The repository's file, kept.
  - A template change to it conflicts on update: keep your side; or name it in `project_owned_files` when adopting.

### Central Package Management

A .NET repository without `Directory.Packages.props` moves to central package management.

- Each `Version` goes from the project files into `Directory.Packages.props`.
- When projects disagree on a version, the highest wins and the report says so.

### Verify and Commit

Before committing, the script runs the build and test commands from the answers.

- It then commits on the current branch as `Adopt project-template v0.1.0`, with the report of what it merged, removed and moved as the message body.
- If a command fails, it stages everything, commits nothing, and exits 1.
  - Fix the problem and commit, or abandon the adoption with `git reset --hard; git clean -fd`.
- If anything else fails after the template is applied, the script resets the repository to where it was and says so, so there is nothing to clean up.

### What It Leaves to You

Some judgment is left to you. The script prints it as a ready request.

- Folding `.github/copilot-instructions.md` into `AGENTS.md`.
- For a .NET repository, reconciling the template's `csharp.instructions.md` with the repository's own instruction files.
- When the template added `ci.yml` because the repository had none, reconciling its other workflows in `.github/workflows` with it.
  - A `ci.yml` the repository already had is kept, and so is every workflow beside it.
  - A workflow of the repository's own that runs CodeQL on `pull_request` and uploads its results is kept too.
    - The template's `codeql.yml` is left out beside it and isn't reconciled with `ci.yml`, and the report says so ([ADR-0047](../template/docs/decisions/project-template/0047-codeql-yml-runs-like-ci-yml-and-steps-aside-for-a-repositorys-own-codeql-workflow.md)).
  - On GitHub, the adoption then prints, word for word, the notes `Update-Project.ps1` prints when that `ci.yml` has no `workflow_call` trigger, or asks for more than `contents: read` in its top-level `permissions:` or a job's.
    - `tag-release.yml` calls it with only `contents: read` before it tags a release, so until it is fixed, no release is tagged.

On GitHub, the adoption also notes a repository name that doesn't fit NCodeGroup's rule for the `stack` answer ([ADR-0046](../template/docs/decisions/project-template/0046-an-adoption-notes-a-repository-name-that-doesnt-fit-ncodegroups-rule.md)).

- This happens when the `origin` remote names such a repository, such as `buffers` for a .NET repository.
- The adoption prints a note with the name that fits, `Buffers`, and what a rename touches, as NCodeGroup/.github ADR-1001 lists it.
- It renames nothing and goes on.

When the repository has version tags merged into the current branch that its changelog has no section for, the request also says to backfill them, such as `backfill CHANGELOG.md from the releases v0.1.0..v0.3.0`.

- The changelog is the file the `changelog` key of `AGENTS.md`'s Landing section names, `CHANGELOG.md` by default.
- Only tags shaped like `v1.2.3` or `1.2.3` count.
- With `pre-release: untracked` in that Landing section, the tags below 1.0.0 don't count.

The request looks like this:

```text
Still to do — in the repository, run:
  /plan-migration Finish adopting the project template: fold .github/copilot-instructions.md into AGENTS.md or a file it lists; reconcile .github/workflows/main.yml with ci.yml
```

### .NET Libraries

For a .NET library, adoption does the following.

- It sets the `version.json` it adds to the patch after the newest release tag.
  - It sets the `assemblyVersion` a release of its current major shipped when it was built with a higher one than the template pins, such as `{ "version": "5.3", "precision": "minor" }`.
- The request asks to add `-p:PublicRelease=true` to a `publish.yml` the repository keeps without it.
- A library whose own workflow already runs `nuget push` keeps it alone.
  - It is kept without the template's `publish.yml`, `release-provenance.yml` or `raise-baseline.yml`.
  - The adoption records it in the `nuget_publisher` answer, and the report says so.
- It drops the repository's own Nerdbank.GitVersioning reference, which `build/ProjectTemplate.props` makes a second one once `version.json` exists, and reports it.
- The update warns about a `publish.yml` that packs without `PublicRelease=true`.
- Adoption and the update both name each job of the repository's own workflows that builds in a checkout without `fetch-depth: 0` or passes `-p:Version`, leaving out a checkout no build step's working directory lies in.
- Adoption and the update both name the stale NuGet logistics of an older library and fix none (ADR-0149).
  - The logistics are an unimported `.props` file, `GeneratePackageOnBuild`, settings the template already makes, a `.sln`, a UTF-8 BOM, and projects at the root.
- They also compare each packable project's Description and PackageTags with the newest published package and name any the build has lost: empty, or the SDK's default Description, never a deliberate change, and name a package that publishes the SDK's default Description while its project still sets none (ADR-0204).
- A repository that keeps its own `.github/workflows/publish.yml` without a `workflow_dispatch` trigger gets the warning `Update-Project.ps1` prints for it.
  - The Release workflow, `tag-release.yml`, starts `publish.yml` through that trigger, so until it has one, a release ships no packages.
- With `release: tag+release` in the `AGENTS.md` adoption leaves, a library whose `nuget_publisher` workflows have no `workflow_dispatch` trigger gets the note the update prints for each.
  - Both recognize the trigger in a block or a flow sequence, such as `on: [release, workflow_dispatch]`.
- A .NET library on GitHub, or a project whose `container_dockerfile` answer gives it `.github/workflows/publish-image.yml`, whose kept `AGENTS.md` says `release: none` or `tag`, or has no release line, gets the note the update prints with the one-line change to `- release: tag+release`.
  - A library that also builds an image gets one note, naming both publishing workflows.
  - It gets none when the repository has no `.github/workflows/tag-release.yml`, or when a `nuget_publisher` workflow or `publish-image.yml` has no `workflow_dispatch` trigger or doesn't exist.

### Afterwards

Afterwards the repository updates like any project: `.\.template\Update-Project.ps1` ([Update-Project.ps1](update-project.md)).

## Legacy Adapters

A legacy adapter removes one old setup that the template replaces. Each is a script in [tools/adopt/legacy/](../tools/adopt/legacy/) that takes `-Path` and `-Phase`. `Adopt-Project.ps1` runs every script there with `-Phase Detect`; for each that returns `$true` it:

| Phase | When | Returns |
|---|---|---|
| `Detect` | First | `$true` if the repository has the setup |
| `Answers` | Before Copier runs | A hashtable of answers, which beat what the script works out but not `-Data` |
| `Apply` | After Copier runs | Lines for the report; the script prints them and puts them in the commit message |

To handle another setup, add a script to `tools/adopt/legacy/`; nothing else changes.

- `NCode.ProjectSettings.Scaffold.ps1`
  - **Detects:** A project file referencing the `NCode.ProjectSettings.Scaffold` NuGet package
  - **Does:** Answers `nuget_package`, `license` (`Apache-2.0`), `author_name` (`NCode Group`) and, when `NCodeGroup.png` is at the root, `package_icon`.
    - Removes the package reference, whose settings `build/ProjectTemplate.props` now provides, and reports that its `GlobalAssemblyInfo.cs`, its license and copyright copies and its build-time release notes are gone.
    - Lists any file still using a property the package defined.
- `HybridWorkflowInstall.ps1`
  - **Detects:** `.github/prompts/execute-step-copilot.prompt.md`, the name an older `Install-HybridWorkflow.ps1` used
  - **Does:** Deletes it; the template's Copilot prompt is `execute-step.prompt.md`
