# Update-Project.ps1

> Part of the [Project Template README](../README.md).

Every project carries its update script as `.template\Update-Project.ps1`. Run it in the project:

```powershell
cd C:\src\qso-viewer
.\.template\Update-Project.ps1                # newest template tag; commits the update
.\.template\Update-Project.ps1 -NoCommit      # stages it for review instead
.\.template\Update-Project.ps1 -Ref v0.3.0    # a specific template version
```

From this repository's clone, `.\Update-Project.ps1 -Path C:\src\qso-viewer` does the same: it's a wrapper that runs `template\.template\Update-Project.ps1`, the script's single source.

## Parameters

- `-Path`
  - **Default:** The project the script sits in
  - **Purpose:** The project; it must have no uncommitted changes
- `-Ref`
  - **Default:** The newest tag
  - **Purpose:** Template version to update to
- `-Data`
  - **Default:** None
  - **Purpose:** Answers to change: `-Data @{ author_name = 'K0MTP' }`. Template-owned and merged files follow the new answer; project-owned files don't. When `.copier-answers.yml` already holds each answer given, nothing is rendered again, and the run says so
- `-NoCommit`
  - **Default:** Off
  - **Purpose:** Stage the update instead of committing it
- `-TemplateClone`
  - **Default:** None: the script clones the template
  - **Purpose:** A clone of the template to read instead of cloning one; when `_src_path` names a folder that isn't on this PC, its `origin` remote becomes the project's template address ([The Template's Address](update-project.md#the-templates-address)). A relative path counts from the folder the update starts in, and one that names no folder stops the update before it changes anything

## How It Runs

The script needs no template clone, and it updates itself.

- It clones the template from the address in `.copier-answers.yml` into a temporary folder, with the Git access Copier needs anyway, and deletes it afterwards.
- It points Copier's cache, `COPIER_CACHE_DIR`, at a folder in that temporary folder for the run and puts the variable back afterwards, so updates running at once on one PC never share Copier's mirror of the template.
- The script is template-owned, so it updates itself: when the target version's copy differs from the running one, it hands the update over to that copy.
- The newest update logic always does the update.
- Every version accepts the same parameters, so any version can hand over to any later one.
- It refuses to run on the default branch (the branch `origin/HEAD` names), because it commits.
  - Run it on a branch of its own, such as `git switch -c build/project-template-v0.2.0`.
  - Or pass `-NoCommit`.

### Older Projects

- A project on v0.8.0 or earlier doesn't hand over, because its script can't read the newer copy from a template cloned over a URL ([CHANGELOG.md](../CHANGELOG.md#090---2026-10-25)).
  - It runs its own, older logic: it prints Copier's raw "Make sure Git >= 2.24 is installed" warning and no "Handing the update over" line.
  - It installs the newer script for the next update.
  - To run the newest logic on that first update, run the wrapper from a clone of this repository: `git clone https://github.com/polewskm/project-template.git`, then `.\Update-Project.ps1 -Path <project>` in that clone.
- On Windows, a project on v0.69.0 to v0.75.0 can't update.
  - The update starts with `copier recopy` at the project's own version, and Git for Windows refuses to check those versions out, because their `uses_node` file names hold a `|`.
  - The script stops before it changes anything when the project's version has a path Git for Windows refuses.
  - It names the path, and says to update once from Linux, macOS or WSL, such as with `pwsh ./.template/Update-Project.ps1` in WSL.
  - Later updates run on Windows again.

## What Happens to Each File

- **Template-owned:** Replaced by the new version; files the template added are created, and files it removed are deleted.
  - A local edit is discarded and a deleted file restored, and the script lists both, so the change can move into a project file.
  - A file the update leaves as the project had it, such as an edit the new version also makes or a deleted file it also deletes, is listed under neither.
  - An edited file is left out of the discarded edits when the update keeps every line the edit changed, such as a pin bump the new version also makes beside changes of its own.
  - An action pin, a `uses: <action>@<sha> # <version>` line, that the project moved past the new version's pin of that action in the same file, such as a Dependabot bump the template hasn't made yet, is kept and listed under Kept, so an update never downgrades it.
  - A pin the new version moves as far or further replaces it.
  - A template-owned file that an earlier template version never updated, such as `docs/decisions/project-template/README.md` before 0.59.1, is first reset to the project's version, discarding a local edit, and listed under Refreshed.
- **Merged:** The template's changes since the project's version merge with the project's edits.
  - Only the same lines changed on both sides conflict.
  - A merged file the project deleted stays deleted.
  - An adopted project's `.gitattributes` loses a catch-all text rule, such as `* text eol=lf`, from the lines it kept at adoption, and the script says so, because those lines come after the template's, and Git uses the last rule that matches, so the rule overrode the template's binary rules.
  - A merged file the project seems to have replaced, sharing less than half its lines with the template's, gets a suggestion to make it project-owned.
- **Project-owned:** Including each file, merged or template-owned, that the `project_owned_files` answer names.
  - Never touched, even if the project deleted it.
  - When the template changed one since the project's version, the script shows the template's change, rendered with the project's answers, leaving out what the project's file already has; copy over what you want.
  - A change whose lines the project's file already holds in another order or place, such as one the project made by hand, stays in the list under a line that says so.
  - A hunk that grants a job a permission that the workflow it calls asks for isn't optional: the update names each such job, as [What It Warns About](#what-it-warns-about) says.
  - The rendering has `pre-release: untracked` only when `AGENTS.md`'s Landing section says so, and has that section's `release` line.
- **`.copier-answers.yml`, `.template-version`:** Record the new version.

## The Result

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

The script runs two Copier commands, and resets the project if anything else fails.

- It runs `copier recopy` at the project's current template version, which resets the template-owned files and so shows any local edits.
- Then it runs `copier update --defaults`, which moves to the new version and merges the merged files.
- If anything else fails, it resets the project to where it was.
- It stages only what the update changed: the tracked files with `git add -u` and each file it added by name, never with `git add -A`.
- From its reset to its end, `.git/info/exclude` holds a copy of the project's whole `.gitignore`, an adopted project's kept lines included.
  - A folder the project ignores, such as `node_modules/` in a checkout with a frontend installed, is never staged, also when the updated `.gitignore` doesn't ignore it.
- `copier check-update`, run in a project, tells whether a newer template version exists.

## What It Warns About

The update warns about these cases. It warns about the license, the Best Practices badge and NCode Review also when the project is already up to date, and asks for the changelog backfill only when it updates the project.

- **License:** When the `license` answer is blank and the repository has no `LICENSE` or `COPYING` file at its root, the update warns and prints the command that adds Apache-2.0, NCode Group's license.
  - It never chooses a license itself: a project from before the `license` question gets a blank answer ([ADR-0024](../template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md)).
  - When the answer names a license and the root has no license file, such as an SPDX expression the template writes no file for or a deleted `LICENSE.txt`, it warns too, starting `No license file:`, and says to add that license's text as `LICENSE.txt`.

```text
No license: the license answer is blank and the repository has no LICENSE or COPYING file, so no one else may use, copy or change its code, and the OpenSSF Best Practices criteria for a license can't be met. To license it under Apache-2.0, NCode Group's license, which adds LICENSE.txt and COPYRIGHT.txt, run the command below in the repository; for another SPDX license expression, such as MIT, put it in place of Apache-2.0:
  .\.template\Update-Project.ps1 -Data @{ license = 'Apache-2.0' }
```

- **Best Practices badge:** When the `best_practices_project` answer is set and `README.md` doesn't show the project's OpenSSF Best Practices badge, the update says so.
  - It prints the line to add near the top of `README.md`, which `documentation_achievements` asks for within 48 hours of earning a level.
  - `README.md` is project-owned, so the template never adds it there ([ADR-0025](../template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md)).
- **NCode Review:** When `.github/workflows/code-review.yml` pins `NCodeGroup/code-review` before v1.5.0, passes no `approve: true` or passes it without `approver-private-key`, or `AGENTS.md`'s Landing section says neither `draft: yes` nor `merge: auto`, the update says what to change, naming only what the project lacks.
  - Without `approver-private-key`, it says to store the approver's key with NCodeGroup/code-review's `tools/Enable-CodeReview.ps1 -ApproverPrivateKeyPath`.
  - After a change to `code-review.yml`, it says to run `tools/Set-RepositoryBaseline.ps1` again.
  - The default branch then requires one approval, of the last push, once NCode Review's approver is set up or a second person has write access ([ADR-0022](../template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja), [ADR-0034](../template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md)).
  - It requires none with one writer otherwise, since GitHub counts no approval from NCode Review's own app ([ADR-0036](../template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).
  - It says nothing where GitHub refuses the repository's rulesets with HTTP 403 and asks for an upgrade, as for a private repository on GitHub Free ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
  - Where it can't read the rulesets, such as without `gh`, a login or a network, it says that a private repository on GitHub Free changes nothing.
  - No ruleset can require the approval there, and a person merges every pull request ([ADR-0064](../template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)). The update reads the rulesets only when the setup lacks something.
  - Both files are the project's, so the update changes neither.
- **Baseline:** Every update of a GitHub project ends with the command that brings its GitHub settings up to this template version: `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>`, run from the template's clone ([ADR-0068](../template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
  - It reads the default branch's `.copier-answers.yml` and workflows, so it needs no other argument.
  - It adds the required checks the update brought and drops one no workflow names.
- **PowerShell 7.6:** When `CONTRIBUTING.md`, `AGENTS.md` or `README.md` still says PowerShell 7 alone, in the template's words or its own, the update names each, with the line the template writes and each line that says it, since the template's scripts need PowerShell 7.6 or later and those files are the project's; a line that names the dev container doesn't count.
- **Package manager:** When `-Data` changes `package_manager` in a Node.js project, the update moves `build_command` and `test_command` that still hold the old manager's defaults ([ADR-0203](../template/docs/decisions/project-template/0203-a-pnpm-project-commits-its-lock-file-and-a-package-manager-change-moves-the-default-commands.md)).
  - It names each of them that still runs the old manager, and, for pnpm, says to commit `pnpm-lock.yaml` when the project has none.
- **Changelog entry files:** When the update adds `changelog.d/README.md`, it prints a note that says what changes ([ADR-0081](../template/docs/decisions/project-template/0081-changelog-entries-are-a-file-per-plan-and-the-merge-settles-the-version.md), [ADR-0087](../template/docs/decisions/project-template/0087-notes-come-from-publish-release-and-release-none-folds-every-entry-file.md)).
  - From then on each plan writes its changelog entries to a file of its own in `changelog.d/`, and a release takes its version and notes from the merge.
  - A plan written before the update still edits the changelog, and `.template/Publish-Release.ps1 -Fold`, run in a pull request of its own, writes the published entries into it.
  - Under `release: none`, the note says instead that no merge makes a release, that `-Fold` writes the entry files no release published into `## [Unreleased]`, and that a release made by hand tags the default branch's commit first, writes its notes with `.template/Publish-Release.ps1 -Notes <version> -OutFile <file>` and publishes them, then runs `-Fold` in a pull request of its own.
  - It names each script or workflow of the project's own, outside `.template/` and the files the template renders, whose text has `[Unreleased]`, and says to read a release's notes with `-Notes` instead. When the project's files can't be listed, it says so and names `-Notes` all the same.
- **Reusable workflow permissions:** When a job of the project's workflows calls a workflow of its own repository, `uses: ./.github/workflows/<file>`, and grants less than a job of that workflow asks for in its `permissions:`, the update names the job, the workflow it calls and each permission to add.
  - GitHub checks every job of a called workflow against its caller as the run starts, whatever the job's `if:` says, and refuses the whole run when one asks for more.
  - So the template's hunk that grants such a permission to a project-owned caller, such as `pull-requests: read` in a .NET library's `publish.yml` for `raise-baseline.yml`, is required, not optional.
  - A job that sets no `permissions:`, in a workflow that sets none either, gets the repository's default, which the update can't read, so it isn't named; `tag-release.yml`'s call of `ci.yml` has a note of its own.
- **Changelog backfill:** When the project has version tags merged into the current branch that its changelog has no section for, such as releases from before it had a changelog, the update ends with a request to backfill them:

```text
Version tags without a section in CHANGELOG.md: v0.1.0..v0.3.0. To give the changelog the project's full release history, in the repository, run:
  /plan-migration Backfill CHANGELOG.md from the releases v0.1.0..v0.3.0
```

### .NET Libraries

- The update renders each block the template owns again from the answers, adding none ([ADR-0055](../template/docs/decisions/project-template/0055-a-librarys-readme-header-is-a-template-owned-block.md), [ADR-0061](../template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
  - The header block of `README.md` is between `<!-- template:readme-header -->` and `<!-- /template:readme-header -->`.
  - Its `## Project` block is between `<!-- template:readme-project -->` and `<!-- /template:readme-project -->`.
  - Each package readme's block is between `<!-- template:package-header -->` and `<!-- /template:package-header -->`.
  - It names each gap `.template/Test-Readme.ps1` still finds, such as a README without a block, which `/plan-template-update` plans the step for.
- For a library whose current major has a release built with a higher assembly version than `build/ProjectTemplate.props` pins, such as `5.3.0` built as `5.3.0.0` by a build that doesn't pin it, the update writes it into the `version.json` it adds, as the template's ADR-0136 and ADR-0138 say.
  - For a library without `version.json`, it names the `AssemblyVersion` to set in `Directory.Build.props` until the next major.
- It leaves `.github/workflows/publish.yml` out of a library whose own workflow already runs `nuget push`, so a published release runs one publisher, and warns when both exist.
  - The `nuget_publisher` answer then names that workflow.
  - The update also leaves out `release-provenance.yml` and `raise-baseline.yml`, deleting them where an earlier update added them.
  - It renders the documents it adds, and the template changes it shows, with that workflow in place of `publish.yml`.
- A `version.json` the update adds starts at the patch after the newest release tag.
- While the library has a `version.json`, the update warns about these:
  - A `publish.yml` that packs without `-p:PublicRelease=true`.
  - The files that reference Nerdbank.GitVersioning themselves, which it names.
  - Each job of the project's own workflows, other than `publish.yml`, that builds, packs, tests or pushes packages with an `actions/checkout` step without `fetch-depth: 0` whose folder holds such a step's working directory (its `working-directory:`, or the job's or workflow's `defaults:`), on which Nerdbank.GitVersioning fails the build.
  - Each such job with a `-p:Version` argument, which Nerdbank.GitVersioning ignores.
- A NuGet package needs a license: when a library's answers and `-Data` give none, the update stops before it changes anything and prints the `-Data @{ license = '<SPDX expression, such as MIT or Apache-2.0>' }` to run it with.
- A library from before template v0.63.0 whose `license` answer is blank and whose answers still hold `package_license` takes that value as `license`, and the update says so.
- With `release: tag+release`, the update also names each workflow the `nuget_publisher` answer names that has no `workflow_dispatch` trigger, through which `tag-release.yml` starts it.
- For a .NET library on GitHub, or a project whose `container_dockerfile` answer names a Dockerfile, with `.github/workflows/tag-release.yml` whose `AGENTS.md` Landing section says `release: none` or `tag`, or has no release line, the update prints the one-line change to `- release: tag+release`.
  - Under it, `tag-release.yml` tags and publishes each release as its pull request merges and starts the publishing workflow: the library's, `publish-image.yml` for the image ([ADR-0071](../template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md)), or both, named in one note.
  - Under `release: none` it prints the note without `publish-image.yml`, says the template renders none until the line says `tag+release`, and that the next update adds it ([ADR-0074](../template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md)).
  - Under `tag` it prints nothing while `publish-image.yml` has no `workflow_dispatch` trigger, through which `tag-release.yml` would start it.
  - For a project whose `helm_chart` answer names charts, the note names the same change to `tag+release`, and under `release: none` says the template renders no `publish-chart.yml` until then and that the next update adds it ([ADR-0076](../template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md)).
  - The update says that the first run publishes nothing while the changelog's newest section is already tagged and released.
  - It names `./.template/Publish-Release.ps1 -Policy` and the `## [Unreleased]` → `### Changed` entry that records the change (ADR-0032 item 2).
  - It prints this also when the project is already up to date.
  - It never changes `AGENTS.md`, which is the project's.

## Plan an Update Instead

To plan an update instead of running it, run `/plan-template-update` in the project, or name a version: `/plan-template-update v0.14.0`.

- It reads `.copier-answers.yml` and the release notes since the project's version.
- It runs `Update-Project.ps1 -NoCommit` on a clone of the project in a temporary folder, whose `origin` and `origin/HEAD` it points where the project's own point, so the trial reads the same GitHub repository and default branch as the update and prints the same notes, and plans from what that trial changed.
- The plan's first step runs the update with `-Ref` pinned to the target and `-NoCommit`, so it is committed as a plan step, and a result that differs from the trial escalates.
- The next steps run the project's checks and fix the project's own files that still describe the old template.
- It records each template version the update takes as a `- Template <tag>:` decision, with the changes that version brings to the project, each template issue written `<owner/repo>#<number>`, and a link to its release notes, and `/ship-plan` lists them in the pull request description, so a review finds each template change the diff holds named there.
- It judges the open follow-up issues against the update and names each one the update completes, or partly completes, under the plan's Decisions.
  - `/ship-plan` looks at every open follow-up for a template update, not only those filed since the plan's branch, and closes each one the update completes with its pull request.
  - A follow-up an earlier update deferred, such as one waiting for a cooldown, asks for a hunk no later trial shows: the plan compares the project-owned file with the target's version of it, and takes the hunk once the reason it waited has passed.
- The last step runs the project's tests.
- Every check is judged by its exit code.
- The planning session files an issue here for each gap in the template that the trial shows.
- In Claude Code the plan gets its own worktree.
  - If the project's `plan-executor` subagent predates v0.11.0 and can't run PowerShell there, it runs on a `build/project-template-<version>` branch in the current checkout.
- A project on v0.13.0 or earlier doesn't have the command yet.
  - Compose it from this repository's clone with `.\workflow\New-PlanPrompt.ps1 plan-template-update`.
  - Or install the commands for your user with `.\workflow\Install-HybridWorkflow.ps1 -User`.

## The Update Notice

A GitHub project gets `.github/workflows/template-update.yml`, which runs `.template/Get-TemplateUpdate.ps1` every Monday at 07:00 UTC, and on demand from the Actions tab or with `gh workflow run template-update.yml`.

- It needs only the workflow's own `GITHUB_TOKEN`, with `contents: read` and `issues: write`.
- The script reads the project's version from `.template-version`.
- It lists the template's tags at `_src_path` in `.copier-answers.yml` with `git ls-remote`, and takes the newest `vX.Y.Z`, as `Update-Project.ps1` does.
- While the project is behind, it keeps one open issue labeled `template-update`; it creates the label the first time.
  - It opens "Update to project-template v0.42.0" with the `CHANGELOG.md` sections after the project's version up to that tag, read at that tag.
  - A later run edits that same issue, retitling it and rewriting its text when a newer version comes out, and leaves it alone when nothing changed.
  - A section that doesn't fit in an issue is left out, with a link to the changelog.
- Once the project is on the newest version, the next run closes the open issue with a comment; with no open issue it does nothing.
- `/plan-issue` on that issue plans the update with `/plan-template-update`'s instructions, so `/triage-issues` and `/run-issues` send it there too.
- The script rewrites the issue's text, so put notes in comments.
- To stop the notices, disable the workflow: `gh workflow disable template-update.yml`.
  - The file is template-owned, so deleting or editing it lasts only until the next update.
- A template that the workflow's token can't read, such as a private one, fails the run.

## The Template's Address

A project records where its template came from in `.copier-answers.yml` (`_src_path`).

- The template moved from `polewskm/project-template` to `NCodeGroup/project-template`.
  - GitHub redirects the old address, but only while nobody creates a repository at it, so the update script moves a project over.
  - When `_src_path` is `https://github.com/polewskm/project-template.git`, it changes that one line to `https://github.com/NCodeGroup/project-template.git`, clones from there, and commits the change with the update, even when the project is already at the newest version.
  - A project on an older script gets this with the update that hands over to the newer one ([How It Runs](#how-it-runs)).
- A project created or adopted from a local clone of the template, with `-Template .` or a clone's folder, records the clone's `origin` remote, such as `https://github.com/NCodeGroup/project-template.git`, rather than the folder, which no other PC has.
  - It leaves out a user name or token.
  - It records an SSH address on github.com as its `https://` address, which CI and every PC can read.
  - A clone without an `origin` address leaves the folder, and `New-Project.ps1` and `Adopt-Project.ps1` warn.
- When `_src_path` names a folder that isn't on the PC the update runs on, the update moves the project to the template's address and commits that line with the update.
  - The address is the `origin` remote of `-TemplateClone`, a clone of the template to read instead of cloning one, when that is an address, or else `https://github.com/NCodeGroup/project-template.git`.
  - The update notice reads such a project's template at `https://github.com/NCodeGroup/project-template.git`.
  - A project whose own `Update-Project.ps1` is older fails to clone that folder: run `.\.template\Update-Project.ps1 -TemplateClone <a clone of the template>`, which hands the update over to the newer script.

## Resolve a Conflict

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

The rest of the update is already in place and staged, deletions included; only the conflicting lines wait for you, so once you resolve them, `git add -u` stages the whole update.

In the file, the top half is the project's version and the bottom half the template's:

```text
<<<<<<< before updating
Thumbs.db # project
=======
Thumbs.db # template
>>>>>>> after updating
```

- VS Code lists the file under Merge Changes in Source Control and calls the halves Current and Incoming, with Accept buttons above each block.
- Git won't commit while a file is still unmerged, but `git add` marks it resolved even with markers left in it, so run `git diff --cached --check` before committing.
- A conflict in a template-owned file comes from a copy of the project's own, such as a `build/dod.ps1` the template now adds.
  - The script then also names the file and prints the `.\.template\Update-Project.ps1 -Data @{ project_owned_files = ... }` that makes it project-owned, so the project keeps its copy.
  - Abandon the update and run that instead ([Project-Owned Files](files.md#project-owned-files)).
