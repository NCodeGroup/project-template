# Changelog

What each template version changes for the projects made from it. A project moves to a version with `.\.template\Update-Project.ps1`.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.163.0] - 2026-12-02

### Added

- `helm-chart.yml` lints and dry-runs each chart with each of its CI values files, `ci/*-values.yaml` as chart-testing reads them, or with its default values when it has none, and applies the YAML files in the chart's `ci/crds/` folder to the `kind` cluster before the dry run, so a chart whose `values.schema.json` requires values or whose templates render custom resources, such as cert-manager's `Certificate` and `Issuer`, keeps the template-owned check, and a project that made `helm-chart.yml` project-owned for that can take it out of `project_owned_files` ([#750](https://github.com/NCodeGroup/project-template/issues/750), [ADR-0082](template/docs/decisions/project-template/0082-a-charts-check-takes-its-ci-values-and-the-crds-it-needs.md))
- The `public_packages` answer, set with `.\.template\Update-Project.ps1 -Data @{ public_packages = $true }`, holds each release of a public repository to anonymous pulls: `publish-image.yml`'s `sign` job fails, instead of warning, when a signature doesn't verify without a registry login, and `publish-chart.yml`'s `sign` job pulls each chart and verifies its signature without one, failing on either ([#751](https://github.com/NCodeGroup/project-template/issues/751), [ADR-0083](template/docs/decisions/project-template/0083-a-project-can-hold-a-release-to-anonymous-pulls-of-its-images-and-charts.md))
- The update names each workflow of the project's own that follows `tag-release.yml` through `workflow_run` and never reads its `Tag and publish` job, and says to follow its `schedule` and `workflow_dispatch` runs too, acting on a run that no push started only when that job concluded `success`, since the hourly run that tags a release whose push event GitHub dropped and the one that finds nothing to tag both succeed; `tag-release.yml`'s header says the same ([#749](https://github.com/NCodeGroup/project-template/issues/749), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja))
- The update names a library's own `GOVERNANCE.md` and `docs/assurance-case.md` when they still say a package publishes only from a commit the default branch holds, with the sentence to change ([#748](https://github.com/NCodeGroup/project-template/issues/748), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))

### Changed

- A library's `GOVERNANCE.md`, `docs/assurance-case.md` and ADR-0135 say a package publishes from a release tag whose commit the default branch or a protected release line holds, as `publish.yml` does since v0.161.0, the assurance case and ADR-0135 citing ADR-0074; a project's own `GOVERNANCE.md` and `docs/assurance-case.md` keep their text, so change the sentences the update names ([#747](https://github.com/NCodeGroup/project-template/issues/747), [#748](https://github.com/NCodeGroup/project-template/issues/748), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- `AGENTS.md`'s Landing section and the template's instructions say that a workflow whose `push` trigger takes the merge commit and that has no run on it two hours after the commit landed stops the line, as a failed run does, citing ADR-0080 next to ADR-0067; a project's own `AGENTS.md` keeps its text, so change the two Stop the Line sentences of its `merge` key the same way ([#746](https://github.com/NCodeGroup/project-template/issues/746), [ADR-0080](template/docs/decisions/project-template/0080-a-push-workflow-that-doesnt-run-on-a-merge-commit-stops-the-line.md))

### Fixed

- Under `merge: auto`, `/run-issues`, `/run-issues-all-in`, `/run-feedback` and `/run-epic` count the NCode Review Approver's approval of the head, from `ncode-review-approver[bot]`, as they count NCode Review's own, both to land a clean pull request and to resolve a thread they answered with `Autopilot: not changed`; another bot's approval still doesn't count ([#754](https://github.com/NCodeGroup/project-template/issues/754), [ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md))
- `.\.template\Update-Project.ps1 -Data` with a value the project's template version refuses, such as a list of charts for a version whose `helm_chart` took one folder, renders that version again with the answers the project recorded before the update and says so in one warning, so the template's changes to the project-owned files show as rendered diffs, not raw Jinja ([#752](https://github.com/NCodeGroup/project-template/issues/752))
- `tag-release.yml`'s header comment wraps its first paragraph at 120 columns and says that a run that no push started tags the commit `Publish-Release.ps1 -Find` names ([#753](https://github.com/NCodeGroup/project-template/issues/753))

## [0.162.1] - 2026-12-02

### Changed

- `tag-release.yml`'s `Find the commit to tag` step, and this repository's Release workflow, fail naming the exit code when `Publish-Release.ps1 -Find` exits non-zero without throwing, before they write the commit to tag, so a failed lookup never reads as nothing to tag ([#761](https://github.com/NCodeGroup/project-template/issues/761))
- `.template/Test-MergeGate.ps1` reads `-Merge`, or else the Landing section's merge line, into a variable of its own name instead of relying on PowerShell's case-insensitive variable names; `-Merge auto` checks the gate as before ([#762](https://github.com/NCodeGroup/project-template/issues/762))
- The comments above the visibility step in `scorecard.yml`, `dependency-review.yml` and `tag-release.yml` point to `codeql.yml`'s comment for the copies a project adds in workflows of its own, and `codeql.yml`'s comment lists them, starting with none. `codeql.yml` is the project's: take its comment by hand ([#757](https://github.com/NCodeGroup/project-template/issues/757))

### Fixed

- With `release: none`, no comment in `tag-release.yml` describes an hourly run its workflow doesn't have; where the workflow has the hourly `schedule:` trigger, its comments say the template renders it only where `AGENTS.md`'s Landing section tags releases. ADR-0016 says Run workflow does what the hourly run does only where `release` isn't `none` ([#756](https://github.com/NCodeGroup/project-template/issues/756), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja))
- `publish.yml`'s comment above the `pack` job's branch check, and the matching comments in `publish-image.yml` and `publish-chart.yml`, name the other workflows and the tests as the template's, so a project's copy names no file it lacks. `publish.yml` is the project's: take the comment by hand ([#755](https://github.com/NCodeGroup/project-template/issues/755), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- ADR-0016's hourly-run consequence states no Actions billing terms, and the option it rejects for `release: none` cites GitHub's Actions billing page with the date it was read, and ADR-0044's consequence for each pull request names CodeQL's jobs, not Actions minutes ([#759](https://github.com/NCodeGroup/project-template/issues/759), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md))
- ADR-0076's `Amends:` header names ADR-0028 and ADR-0071, whose mutable-release exception and `tag+release` default it extends to Helm charts, and ADR-0028, ADR-0071 and the decision index name ADR-0076 among the records that amend them ([#760](https://github.com/NCodeGroup/project-template/issues/760), [ADR-0076](template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md))
- ADR-0073 decision 9 no longer breaks a sentence after its first word ([#758](https://github.com/NCodeGroup/project-template/issues/758), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))
- The comment above `Get-ReleasePolicyNote` in `.template/Update-Project.ps1` and `Adopt-Project.ps1` names `publish-chart.yml`, says a missing `workflow_dispatch` trigger stops the note only for a publishing workflow that exists, and says that under `release: none` the note prints without `publish-image.yml` and `publish-chart.yml` ([#763](https://github.com/NCodeGroup/project-template/issues/763))

## [0.162.0] - 2026-12-02

### Changed

- `/decompose-issue`, `/plan-issue`, `/ship-plan` and `/plan-template-update` write a dependent issue that links a file its blocker's release adds, such as a template decision record, to say that its plan takes that release first, in a `Take <repository> <version>` step, and to link the file the way the repository links its other files of that kind, relatively for a decision record, never at the other repository's default branch or through a later template update ([#739](https://github.com/NCodeGroup/project-template/issues/739), [ADR-0070](template/docs/decisions/project-template/0070-a-story-blocked-by-a-release-starts-once-the-release-is-published.md))

### Fixed

- Stop the Line doesn't count a merge commit as passed when a workflow whose `push` trigger takes it, by its branch and `paths` filters, judged by every commit the push brought, never ran on it: two hours after the commit reached the default branch, such a missing workflow stops the line as a failed run does, `/run-issues`, `/run-issues-all-in`, `/run-feedback` and `/run-epic` name it in their notice and status comment, revert nothing and start no run for it, and a person starts a run of it on the commit or lands a later commit. ADR-0080 records the likely cause, GitHub's Webhooks and Actions incident of 2026-12-02, which most likely dropped the push events of two merges into this repository's `main` ([#737](https://github.com/NCodeGroup/project-template/issues/737), [ADR-0080](template/docs/decisions/project-template/0080-a-push-workflow-that-doesnt-run-on-a-merge-commit-stops-the-line.md))
- A dependent issue that `/decompose-issue`, `/plan-issue`, `/ship-plan` or `/plan-template-update` files, whose text names a version its blocker releases, says it can start once that release is published, as ADR-0070 says: tagged, with every run on the tagged commit passed and its packages listed, not as soon as the tag exists ([#739](https://github.com/NCodeGroup/project-template/issues/739), [ADR-0070](template/docs/decisions/project-template/0070-a-story-blocked-by-a-release-starts-once-the-release-is-published.md))

## [0.161.5] - 2026-12-02

### Changed

- `tests/Test-Template.ps1` runs `tests/Test-Markdown.ps1` among its repository checks, whatever `-Only` names, so a plan's local run of the suite fails on a line over 400 characters, a table row over 300 or a broken relative link in `README.md`, `USAGE.md`, `CONTRIBUTING.md` or a page in `docs/`, before CI does. `AGENTS.md` names `pwsh -NoProfile -File tests/Test-Template.ps1 -Only python-claude` as a plan's test command ([#741](https://github.com/NCodeGroup/project-template/issues/741)).

### Fixed

- `.\.template\Update-Project.ps1` no longer asks for NCode Review's approval setup in a repository whose rulesets GitHub refuses with HTTP 403 and an upgrade message, such as a private repository on GitHub Free: no ruleset can require the approval there, and a person merges every pull request. It reads the repository's rulesets only when that setup lacks something, and a public repository, or a private one whose plan offers rulesets, gets the note as before ([#740](https://github.com/NCodeGroup/project-template/issues/740), [ADR-0056](template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).

## [0.161.4] - 2026-12-02

### Fixed

- A release whose push event GitHub delays or never delivers is still found within the hour: where `AGENTS.md` tags releases, `tag-release.yml` also runs every hour, and a run that no push started, hourly or by Run workflow, finds with `Publish-Release.ps1 -Find` the commit that landed the newest release when its tag or GitHub release is missing. When that is the run's own commit, as after a dropped push with nothing merged since, it tests, tags and publishes it as a push run does; when the default branch has moved on, the run fails naming the version, the commit and how to tag it, since the workflow tags only the commit it tested; once the release is done it does nothing ([#731](https://github.com/NCodeGroup/project-template/issues/731), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja))

### Changed

- `tag-release.yml` reads whether the repository is public through the REST API, as `codeql.yml` does, and signs a release tag only where it is, also in a scheduled run, whose event may carry no repository ([#731](https://github.com/NCodeGroup/project-template/issues/731), [ADR-0056](template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md))

## [0.161.3] - 2026-12-02

### Fixed

- In a Claude Code cloud session, `/run-epic`'s child sessions no longer stall at the first story. The pass starts each with a request in words, which `create_session` accepts, and a child session takes its actions once you send it `I started run-epic in session <session>: take its requests for <owner/repo>.`, which covers every later request from that session. The pass names each child session that waits for you at once, in the story's row as `your confirmation in <session>` and in a notice with the sentence to send, and takes a story's action itself when `create_session` starts no session. A repository whose `run-epic` is older can't run a child session until its template update ([#734](https://github.com/NCodeGroup/project-template/issues/734), [ADR-0079](template/docs/decisions/project-template/0079-a-run-epic-worker-acts-once-a-person-confirms-the-run-in-its-session.md))

## [0.161.2] - 2026-12-02

### Added

- ADR-0078 records the decisions `/run-epic` works by: each run is an idempotent reconcile pass that advances each story by at most one action; its state lives on GitHub, with the epic's status comment as its view plus the counts GitHub doesn't keep; one session runs the pass and attaches the repositories the epic's Repositories callout names, with a worker per repository where the tool has child sessions; and its autonomy has bounds: work the project's own people filed, two stories in progress or in review per repository, five fix attempts and 24 hours without a pull request, the `autopilot: stop` label, and protected paths changed only through a story's own plan. `/run-epic` cites it where it applies each ([#732](https://github.com/NCodeGroup/project-template/issues/732), [ADR-0078](template/docs/decisions/project-template/0078-the-epic-runner-is-a-bounded-reconcile-pass-over-state-on-github.md)).

## [0.161.1] - 2026-12-02

### Fixed

- A release whose notes are longer than the 125,000 characters GitHub allows in a release's description publishes instead of failing after its tag: `Publish-Release.ps1` and `/ship-plan` give it a description that links the changelog section at the tag and attach the notes as `release-notes-<tag>.md`, and `Publish-Release.ps1` reads the repository's address for that link before it tags, so a release it can't publish leaves no tag ([#728](https://github.com/NCodeGroup/project-template/issues/728), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja))

## [0.161.0] - 2026-12-02

### Added

- `publish-image.yml` publishes a release's images from a tag whose commit a protected release line holds, a branch such as `release/v1.2` whose rulesets require a pull request and refuse force pushes and deletion, as well as from the default branch, and refuses a tag on any other branch; a maintainer tags a patch on such a line and publishes its release, which starts the publication ([#716](https://github.com/NCodeGroup/project-template/issues/716), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- `container-image.yml` builds with Buildx and reuses layers from the GitHub Actions cache, one scope per image and platform, `<Dockerfile>@<platform>`, which a project's own workflow can read too; only a push to the default branch writes it, and `publish-image.yml` still builds every layer from the tagged commit ([#717](https://github.com/NCodeGroup/project-template/issues/717), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- The `helm_chart` answer takes a comma-separated list of chart folders: `helm-chart.yml` lints and dry-runs each in a run of its own, and its one `Helm chart` check passes only once every chart did. A release publishes each chart through the new template-owned `publish-chart.yml`, at the release's version and `appVersion`, to `oci://ghcr.io/<owner>/charts`, attested and signed with cosign in a public repository and recorded in the release's `chart.json`, only after every image is recorded ([#719](https://github.com/NCodeGroup/project-template/issues/719), [ADR-0076](template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md))
- The template's CI renders two projects that between them render every workflow the template owns and runs CodeQL's actions analysis on them, failing on an alert ADR-0077 doesn't accept ([#727](https://github.com/NCodeGroup/project-template/issues/727), [ADR-0077](template/docs/decisions/project-template/0077-the-templates-ci-runs-codeql-on-the-workflows-it-renders.md))

### Changed

- Under `release: none`, a project whose `container_dockerfile` answer names Dockerfiles gets `container-image.yml` and its `Container image` check without `publish-image.yml`, which the update deletes, and its `SECURITY.md` doesn't say how to verify an image; once the release line says `tag+release`, the update adds the publication ([#718](https://github.com/NCodeGroup/project-template/issues/718), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` name the change to `- release: tag+release` for such a project also without `publish-image.yml`, and `.template/Test-MergeGate.ps1` warns when the answers name a Dockerfile, or a Helm chart (`publish-chart.yml`), under `release: none`, and when it can't read `.copier-answers.yml` ([#720](https://github.com/NCodeGroup/project-template/issues/720), [ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- A release's version carries no prerelease label: `Publish-Release.ps1` refuses a merged pull request whose `Release:` line has one, such as `v0.3.0-alpha`, `Get-PlanState.ps1` prints `renumber: invalid` for it, `/ship-plan` stops on it, and a plan's `Release:` step sets `version.json` to the release's version, dropping a label it held ([#721](https://github.com/NCodeGroup/project-template/issues/721), [ADR-0075](template/docs/decisions/project-template/0075-a-releases-version-carries-no-prerelease-label.md))
- A new project whose `helm_chart` answer names a chart starts with `release: tag+release` ([#719](https://github.com/NCodeGroup/project-template/issues/719), [ADR-0076](template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md))
- A new .NET library's publish.yml publishes packages from a version tag on a protected release line too, as publish-image.yml does ([ADR-0074](template/docs/decisions/project-template/0074-images-publish-from-protected-release-lines-and-only-where-releases-publish-and-their-check-caches-layers.md))
- The update's and adoption's release-line note also speaks for a project that publishes Helm charts, and under release: none says the template renders no publish-chart.yml until the line says tag+release ([ADR-0076](template/docs/decisions/project-template/0076-a-release-publishes-each-helm-chart-after-its-images.md))

## [0.160.0] - 2026-12-02

### Added

- The `container_platforms` answer names the platforms each container image is built for, `linux/amd64`, `linux/arm64` or both: `container-image.yml` and `publish-image.yml` build, check and scan each image for each on its own native runner with Buildx, and a release pushes one multi-architecture index per image; blank builds `linux/amd64`, as before ([#711](https://github.com/NCodeGroup/project-template/issues/711), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))
- A Dockerfile's own `<Dockerfile>.test.ps1` runs against each image built from it, with `-Image` and `-Platform`, before the scan, so the `Container image` check and the release fail on an image that breaks it ([#712](https://github.com/NCodeGroup/project-template/issues/712), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))
- In a public repository, `publish-image.yml` attests an SPDX SBOM of each platform's image, made with Syft from the pushed digest, on that digest and on the index, which `gh attestation verify --predicate-type https://spdx.dev/Document/v2.3` checks ([#713](https://github.com/NCodeGroup/project-template/issues/713), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))
- In a public repository, `publish-image.yml` signs the index and each platform's image with cosign keyless, which Flux, Kyverno and Sigstore's policy controller verify; `SECURITY.md` gives the identity and the command ([#714](https://github.com/NCodeGroup/project-template/issues/714), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))
- The `container_release_workflows` answer names the project's workflows that publish what names the images, such as a Helm chart: `publish-image.yml` starts each on the tag once every image is pushed, attested and recorded, never after a failed publication, and refuses, before it pushes, a release whose workflow is missing or has no `workflow_dispatch` trigger with a `tag` input, which the update also names ([#715](https://github.com/NCodeGroup/project-template/issues/715), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))

### Changed

- `image.json` records each image's index digest and each platform's under `platforms`, and `publish-image.yml` refuses a run whose ref isn't the release's tag, so its signatures and attestations name the tag ([#711](https://github.com/NCodeGroup/project-template/issues/711), [#714](https://github.com/NCodeGroup/project-template/issues/714), [ADR-0073](template/docs/decisions/project-template/0073-each-image-is-built-for-every-platform-checked-signed-and-attested-before-release-workflows-start.md))

## [0.159.1] - 2026-12-01

### Fixed

- In a Claude Code cloud session, `/run-epic` tells an `add_repo` call that auto mode's safety check refused apart from one that failed. It uses a repository the session already has attached, tries every repository the epic's callout names, calls `add_repo` at most once for each in a pass, and stops before any action, naming each repository it couldn't attach. For a refused one it gives the line that lets it through, `attach <owner/repo> with push access` sent as your own message, or says to start the session with the repositories selected. `docs/files.md` says that auto mode's check runs after the `add_repo` allow rule and can still refuse the call ([#723](https://github.com/NCodeGroup/project-template/issues/723))
- A Claude Code cloud session's clone runs `.githooks/pre-push`, so `protect: hook` holds there. The new `.claude/hooks/ensure-githooks.sh`, which `session-start.sh` runs, sets `core.hooksPath` to `.githooks` when the clone has no hooks path, no `.pre-commit-config.yaml` and no hook of its own. `Get-PlanState.ps1` then prints `protected: hook`, and `/run-issues` doesn't stop at Start ([#722](https://github.com/NCodeGroup/project-template/issues/722))

## [0.159.0] - 2026-12-01

### Added

- `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name> -Merge auto` sets up and checks a repository's merge gate as under `merge: auto` whatever its `AGENTS.md` says, so it adds the merge queue and `-WhatIf` shows every missing part before the pull request that says `merge: auto` lands; `.template/Test-MergeGate.ps1 -Merge auto` checks the gate the same way, and `docs/adopt.md` 2.6 and `docs/repository-baseline.md` give the order: the gate first, then `merge: auto` ([#708](https://github.com/NCodeGroup/project-template/issues/708))
- Once its gate check finds every part present, `tools/Set-RepositoryBaseline.ps1` starts `merge-gate.yml` where a `merge-gate` issue is open, so the workflow closes it at once instead of at its weekly run; `-WhatIf` says it would, and a refused start is a notice with the `gh workflow run` command ([#708](https://github.com/NCodeGroup/project-template/issues/708))

### Fixed

- `.github/workflows/code-review-auto-merge.yml` turns auto-merge on for an NCode Review pin bump only where the rules of the branch it merges into require at least one status check. Elsewhere, as where the repository's plan offers no rulesets, `gh pr merge --auto` merged the pull request at once, before CI and NCode Review reported, or the run failed reading the rules; now it leaves the pull request for a person and says why in its log. Classic branch protection's required checks can't be read with the workflow's token, so require the checks in a ruleset ([#710](https://github.com/NCodeGroup/project-template/issues/710))
- `tools/Set-RepositoryBaseline.ps1` writes nothing for "Allow auto-merge" on a private repository on GitHub Free, where GitHub refuses the rulesets and offers no auto-merge, and reports it as not available and off instead of a change it never made; it also reports the merge gate there as unenforceable, so a person merges every pull request, with a notice to set `merge: person` where `AGENTS.md` says `merge: auto` ([#709](https://github.com/NCodeGroup/project-template/issues/709), [ADR-0056](template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md))

## [0.158.0] - 2026-12-01

### Added

- A project whose `container_dockerfile` answer names one or more Dockerfiles publishes their container images from each release: once `tag-release.yml` publishes a release it starts the new template-owned `.github/workflows/publish-image.yml`, which builds each image from the tagged commit, scans it with Grype as `container-image.yml` does, pushes `ghcr.io/<owner>/<name>:<version>` with the workflow's own token and never over a tag the registry holds, attests its build provenance in a public repository, and, once every image is pushed, records them all with their digests in the release's `image.json`; a re-run on the tag finishes what a failed run left and pushes nothing new ([#706](https://github.com/NCodeGroup/project-template/issues/706), [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md))
- The `container_image` answer names each image under the repository's owner, such as `api` for `ghcr.io/<owner>/api`. Both answers take a comma-separated list, one Dockerfile and one name for each image in the same order, such as `src/api/Dockerfile, src/worker/Dockerfile` with `api, worker`, and an existing answer of one Dockerfile is a list of one ([#706](https://github.com/NCodeGroup/project-template/issues/706), [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md))
- In a public repository, `publish-image.yml` warns in the run and its summary while the image's package is still private, since consumers' anonymous pulls and `/run-epic`'s anonymous registry read fail until its owner changes the package's visibility once, and names the package's page where that is done; a read of the visibility that GitHub's packages API refuses is only a notice, and neither fails the run ([#706](https://github.com/NCodeGroup/project-template/issues/706), [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md))
- `/run-epic` holds a story whose blocker released container images until the registry lists every digest the release's `image.json` records under its version, read anonymously for a public package or through GitHub's packages API, which needs the `read:packages` scope, for a private one; a malformed record or one the registry doesn't list keeps the story waiting and is named in the report ([#705](https://github.com/NCodeGroup/project-template/issues/705), [ADR-0072](template/docs/decisions/project-template/0072-a-story-blocked-by-an-image-release-starts-once-the-registry-lists-its-digest.md))

### Changed

- A new project whose `container_dockerfile` answer names a Dockerfile starts with `release: tag+release`, and its `SECURITY.md` says how to verify the image and leaves out the "Releases are immutable" paragraph, since the record is attached after the release is published. An existing project keeps its `AGENTS.md`: while it says `release: none` or `tag`, or has no release line, `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` print the one-line change to `- release: tag+release` that publishes the image, in one note with a library's packages, and the update names the `SECURITY.md` paragraph to delete ([#706](https://github.com/NCodeGroup/project-template/issues/706), [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md))
- `container-image.yml` builds and scans each image the `container_dockerfile` answer names in a run of its own, and its one `Container image` job, the check the merge gate requires, runs whatever their result and passes only once every image built and passed its scan, so a ruleset requires the same check however many images a project builds ([#706](https://github.com/NCodeGroup/project-template/issues/706), [ADR-0071](template/docs/decisions/project-template/0071-a-release-publishes-its-container-image-to-the-github-container-registry.md))

### Fixed

- `publish.yml` names the default branch when it refuses a release tag whose commit isn't on it; the message left the branch out ([#707](https://github.com/NCodeGroup/project-template/pull/707))

## [0.157.0] - 2026-12-01

### Added

- `/run-epic <owner/repo>#<number>` runs an epic in another repository, such as the planning repository, across the repositories its Repositories callout names and no other. It reads the stories and their "blocked by" links through each repository's own REST paths, stops on a cycle, attaches each repository or uses the clone beside this one, and stops a story in any other repository ([#658](https://github.com/NCodeGroup/project-template/issues/658), [ADR-0050](template/docs/decisions/project-template/0050-an-issue-names-the-repositories-its-work-needs.md)).
- `/run-epic` holds a story until its blocker's release is published: tagged, every run on the tag passed, and on nuget.org for a package; an image counts once the run that pushes it passed. The story's plan then takes that version as its first step ([#658](https://github.com/NCodeGroup/project-template/issues/658), [ADR-0070](template/docs/decisions/project-template/0070-a-story-blocked-by-a-release-starts-once-the-release-is-published.md)).
- In a Claude Code cloud session, `/run-epic` hands each repository's actions to a child session of its own, reads each one's result from a comment on the story, subscribes to each open pull request, checks in every hour and plans again a story whose child session was lost. It reports each story it stops once, by a push notification or a comment on the epic ([#658](https://github.com/NCodeGroup/project-template/issues/658)).

### Changed

- `/run-epic`'s status comment has a `Line in <repository>:` line for each repository, the limit of two holds in each story's repository, and under `merge: auto` a story's `/run-issues-all-in` run ends at the merge recommendation, which a later pass lands. A pass of v0.156.0 stops on a status comment this version writes for a story in another repository or a child session, so every session that runs such an epic needs v0.157.0 or later ([#658](https://github.com/NCodeGroup/project-template/issues/658)).

## [0.156.1] - 2026-12-01

### Fixed

- Stop the Line, in `/run-issues`, `/run-issues-all-in`, `/run-feedback` and `/run-epic`, in every runtime, leaves Dependabot's update jobs, the Actions runs whose `path` starts with `dynamic/dependabot/`, out of the runs on the default branch's newest commit: such a job builds, releases, publishes and deploys nothing of the commit and can't be re-run, so a failed one no longer holds back a merge recommendation, and the run's report names it as an update that needs a person ([#702](https://github.com/NCodeGroup/project-template/issues/702), [ADR-0069](template/docs/decisions/project-template/0069-a-dependabot-update-job-doesnt-stop-the-line.md)).
- `/plan-template-update` takes the hunk an open follow-up asks for in a project-owned file when an earlier update deferred it, such as one that waited for a pinned version's cooldown: it compares the file with the target's version of it, since no later trial shows that hunk, and takes it once the reason the follow-up waited has passed ([#701](https://github.com/NCodeGroup/project-template/issues/701)).

## [0.156.0] - 2026-12-01

### Added

- `/run-epic #<number>` takes an epic in this repository from open to closed, in Claude Code, Copilot Chat and Copilot CLI. Each run is one pass: it works out each story's stage from GitHub alone (Waiting, Ready, In progress, Clean, Queued, Merged, Done or Stopped), advances each by at most one action, and edits one status comment on the epic, whose counts it checks before it trusts them. A Ready story goes through `/run-issues-all-in`, an open pull request through one `/run-feedback` pass and its landing stage, and a merged one through `/ship-plan`, `/finish-plan` and the check of its merge commit's runs. Running it again from any session picks up where the last pass stopped, and a pass that finds nothing changed changes nothing and posts nothing; under `merge: auto` the stories land themselves, and under `merge: person` each stops at the merge recommendation ([#657](https://github.com/NCodeGroup/project-template/issues/657), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md), [ADR-0065](template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).
- `/run-epic` starts only on an epic and stories filed by an owner, member or collaborator, starts the stories in the epic's order, keeps at most two stories in progress or in review in the repository, and stops a story after five fix attempts, after 24 hours without a pull request, or when the story or the epic has the `autopilot: stop` label. While an Actions run on the default branch's newest commit has failed, it starts no story and lands nothing ([#657](https://github.com/NCodeGroup/project-template/issues/657), [ADR-0067](template/docs/decisions/project-template/0067-a-failed-run-on-a-merge-commit-stops-the-line.md)).
- Once every story is Done, `/run-epic` posts the epic's retrospective, files one issue that puts its lessons in an instruction file or a decision record, and closes the epic ([#657](https://github.com/NCodeGroup/project-template/issues/657), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).

### Changed

- `/run-issues` and `/run-feedback`, in every runtime, and `/run-issues-all-in`, which posts `/run-issues`' recommendation, open their merge recommendation with the line `Autopilot: ready to merge at <head commit>.` and find an earlier one by that line, posted by the run's own login or by an owner, member or collaborator, so they and `/run-epic` know exactly whether a pull request's head was already recommended ([#657](https://github.com/NCodeGroup/project-template/issues/657)).

## [0.155.0] - 2026-12-01

### Changed

- `/plan-template-update` judges the project's open follow-up issues against the update, takes any project-owned hunk one asks for, and names under Decisions each one the update completes or partly completes. The follow-up check of `/ship-plan`, `/run-feedback` and a push made without `/ship-plan` looks at every open follow-up, not only those filed since the branch left the default branch, when the branch changes `.copier-answers.yml`'s `_commit:` line, so a template update's pull request closes a follow-up it completes, such as one waiting for a pinned version's cooldown to pass ([#698](https://github.com/NCodeGroup/project-template/issues/698)).

## [0.154.5] - 2026-12-01

### Fixed

- `.template/Get-PlanState.ps1` fetches the head of a merged pull request that the clone lacks from `refs/pull/<number>/head`, which GitHub keeps after it deletes the branch, before it checks whether that head holds the plan's `HEAD`. A pull request whose branch was brought up to date with Update branch and then merged now reads as landed, where `/ship-plan` and `/finish-plan` stopped with `merged without this branch's HEAD` ([#694](https://github.com/NCodeGroup/project-template/issues/694)).

## [0.154.4] - 2026-12-01

### Fixed

- `.template/Update-Project.ps1` and `Adopt-Project.ps1` print the baseline command as `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>`, the form ADR-0068 gives, in the note they print when they add `.github/workflows/codeql.yml`, and so do the adoption's command that protects the default branch, `New-Project.ps1`'s run and its "Run it again with:" warning, the merge gate issue's `-WhatIf` hint and `tools/Set-RepositoryBaseline.ps1`'s "to require them by name" command and its `-OrganizationPolicy` notes on a configuration that refuses CodeQL's turn-off and on a plan without organization event policies, so no run prints the command in two forms ([#689](https://github.com/NCodeGroup/project-template/issues/689), [ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- `/run-feedback` recommends the merge after a pass that finds nothing to answer before its first round once NCode Review's review of the pull request's head commit is in, as its `Code review` check run shows, so a pull request whose first review has no finding gets its recommendation; it still recommends nothing while no review of the head commit has arrived, and `/run-issues` does the same for a pull request whose first review has no finding, recommending each head commit at most once, as `/run-feedback` does ([#688](https://github.com/NCodeGroup/project-template/issues/688)).

## [0.154.3] - 2026-12-01

### Fixed

- `.template/Update-Project.ps1` reads the `- pre-release:` line of `AGENTS.md`'s Landing section in one place, by the rules `.template/Get-PlanState.ps1` uses: its last such line, in backticks or double quotes and by its first word. The render's `pre_release` answer, the package validation baseline note and the changelog backfill request now agree, where a quoted value or a second line gave the render `tracked` and the note `untracked`; `Adopt-Project.ps1` reads the line the same way ([#690](https://github.com/NCodeGroup/project-template/issues/690)).
- `Directory.Packages.props`'s comment on what `build/ProjectTemplate.props` references reads as one sentence wrapped evenly at 120 columns, and a library's says "Analyzers and tools", since Nerdbank.GitVersioning isn't an analyzer ([#691](https://github.com/NCodeGroup/project-template/issues/691)).
- `.github/instructions/project-template.instructions.md` cites ADR-0041, ADR-0052 and ADR-0157 as records in `docs/decisions/project-template/`, as it cites the template's other records ([#692](https://github.com/NCodeGroup/project-template/issues/692)).

## [0.154.2] - 2026-12-01

### Changed

- The `code-review.yml` a GitHub project with NCode Review gets, and this repository's own, no longer carry ADR-0009's commented exception for NCode Review v1.7.0, which the pin needed while v1.7.0 was under three days old; the pin stays v1.7.0. `code-review.yml` is the project's own, so an update shows the change to copy ([#644](https://github.com/NCodeGroup/project-template/issues/644), [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)).

### Fixed

- `.template/Update-Project.ps1`, `Adopt-Project.ps1` and `New-Project.ps1` keep Copier's clone of the template in a folder of the run's own, pointing `COPIER_CACHE_DIR` at it and putting the variable back afterwards, so updates, adoptions and new projects running at once on one PC, such as agents updating many repositories, no longer fail with `fatal: failed to read ... commondir` on a worktree another run was adding to Copier's shared mirror ([#687](https://github.com/NCodeGroup/project-template/issues/687)).
- `/plan-template-update` points its trial clone's `origin` at the project's own, so the trial prints the notes the update step prints in a GitHub project, such as the last one, `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>`, and `codeql.yml`'s commands for the project's own repository, and the update step no longer escalates on them ([#686](https://github.com/NCodeGroup/project-template/issues/686)).
- `.github/workflows/codeql.yml`'s detect step counts a JavaScript or TypeScript file only outside folders whose names start with a dot, which CodeQL's JavaScript extractor skips, so a project whose only script is `.template/check-markdown.mjs` no longer fails `Analyze (javascript-typescript)` with "CodeQL could not process any code written in JavaScript/TypeScript." `codeql.yml` is the project's own, so an update shows the change to copy ([#671](https://github.com/NCodeGroup/project-template/issues/671)).

## [0.154.1] - 2026-11-30

### Fixed

- `.github/workflows/raise-baseline.yml` makes the baseline raise again on the default branch as it is once nuget.org lists the version, so a pull request merged during the wait, such as Dependabot's change to a workflow file, no longer gets the push of `baseline-<version>` refused; when one merges in the moment before the push, the failure says that re-running the failed job finishes the work ([#679](https://github.com/NCodeGroup/project-template/issues/679)).
- The template's files wrap their comment lines at 120 columns, `codeql.yml`'s visibility-step comment among them, so a review no longer flags lines a project can't change, and the template's tests fail on a rendered comment line past 120 columns ([#678](https://github.com/NCodeGroup/project-template/issues/678)).
- `.template/Initialize-DevContainer.ps1`'s help names only the stand-ins its stack's setup runs: `.template/Initialize-Nvs.ps1` only where the project uses Node.js, and `build/Install-Dotnet.ps1` only in a .NET project ([#677](https://github.com/NCodeGroup/project-template/issues/677)).
- A .NET library's `## Project` block, which `.template/Test-Readme.ps1` and each update render, links `CHANGELOG.md` once it exists, without "The first plan creates it.", and describes the changelog as what the product does until its first stable release only while the project is pre-release ([#675](https://github.com/NCodeGroup/project-template/issues/675), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
- `docs/best-practices-criteria.md` links `SECURITY.md`, `GOVERNANCE.md` and `docs/assurance-case.md`, which are the project's, without a heading anchor, so CI's `Markdown checks` job no longer fails where the project's `SECURITY.md` has no Verify a Release section ([#674](https://github.com/NCodeGroup/project-template/issues/674)).
- `.template/Test-Readme.ps1` no longer counts a project file under `artifacts/` or a folder Git ignores as a package, so a build's output, such as a generated XML documentation examples project, no longer fails the README check ([#673](https://github.com/NCodeGroup/project-template/issues/673)).

## [0.154.0] - 2026-11-30

### Added

- `tools/Set-RepositoryBaseline.ps1 -Repo <name>` needs no other argument: without `-RequireChecks`, it requires the checks the default branch's `.copier-answers.yml` implies, as `.template/Test-MergeGate.ps1` lists them, each once a workflow on the default branch that runs on `pull_request` defines its job; every run adds the missing ones to "Protect main", keeps a check another app, or none, reports or a workflow still names, and drops one no workflow names, since it never reports and blocks every merge ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- Where none of those jobs is on the default branch, such as in an adopted repository with its own CI, it requires the GitHub Actions jobs that passed on the latest merged pull request, as `-RequireChecks auto` does ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- `-Repo` takes `<owner>/<name>` too, such as `-Repo NCodeGroup/Buffers` ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- A run of `tools/Set-RepositoryBaseline.ps1` that leaves "Protect main" otherwise alone adds the code-scanning rule to it where it has none and CodeQL runs on pull requests, sending its rules alone and switching no query suite, so setting up CodeQL's languages later needs no `-RequireChecks` ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- `.template/Update-Project.ps1` ends a GitHub project's update with the command that brings its GitHub settings up to the new version, `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>` ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).

### Changed

- `-RequireChecks auto` leaves out a job whose workflow filters `pull_request` by `paths` or `paths-ignore`, and names it with the reason, since it reports nothing on a pull request the filters skip ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).
- `New-Project.ps1 -CreateRemote` runs the baseline with `-Repo` and `-Owner` alone, so a new repository requires `build-and-test`, `Markdown checks` and `Dependency review`, and a library `reproducible-build` too; `Adopt-Project.ps1`, `.template/Test-MergeGate.ps1` and the Commit attribution update note print the baseline command without `-RequireChecks` ([ADR-0068](template/docs/decisions/project-template/0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).

## [0.153.3] - 2026-11-30

### Fixed

- `.template/Test-MergeGate.ps1`, which the `Merge gate` workflow runs, takes a repository whose name starts with a dot, such as an organization's `.github`, from `-Repository`, `GH_REPO` or the clone's `origin`, instead of stopping with `Pass -Repository <owner/name>.`, so the workflow reads the gate, or under `merge: person` closes any `merge-gate` issue, there too; it still refuses the names `.` and `..`, and refuses a name with a letter outside ASCII, such as the Kelvin sign (U+212A), which it took for a `K` before ([#680](https://github.com/NCodeGroup/project-template/issues/680)).
- `.template/Get-PlanState.ps1` reads an `AGENTS.md` Landing section's `planning` repository whose name starts with a dot, such as `NCodeGroup/.github`, instead of printing it as `invalid` ([#680](https://github.com/NCodeGroup/project-template/issues/680)).
- `tools/outside-contributions.mjs` takes a `--repo` whose name starts with a dot, such as `NCodeGroup/.github` ([#680](https://github.com/NCodeGroup/project-template/issues/680)).
- The commands that use a repository name read from an issue, its Repositories callout, an `epic:` word or a `/decompose-issue` row (`/plan-issue`, `/run-issues`, `/triage-issues`, `/decompose-issue`, `/ship-plan` and `/plan-template-update`) take one whose name starts with a dot, such as `NCodeGroup/.github`, instead of naming it as one they didn't use; they still refuse `.` and `..` ([#680](https://github.com/NCodeGroup/project-template/issues/680)).

## [0.153.2] - 2026-11-30

### Fixed

- `build/Update-Baseline.ps1`, which `.github/workflows/raise-baseline.yml` runs after each release, says in its note on an unset package validation baseline that a pre-release project sets none before its first stable release, and `.github/instructions/project-template.instructions.md` names ADR-0157 for that rule ([#669](https://github.com/NCodeGroup/project-template/issues/669), [ADR-0157](template/docs/decisions/project-template/0157-a-pre-release-library-sets-no-package-validation-baseline.md)).

## [0.153.1] - 2026-11-30

### Changed

- In a pre-release project, one whose `AGENTS.md` Landing section says `pre-release: untracked` and that has no version tag of 1.0.0 or later, `.template/Update-Project.ps1` and `Adopt-Project.ps1` no longer ask a .NET library to set `PackageValidationBaselineVersion`: ADR-0157, which amends ADR-0147, says such a project sets no package validation baseline before its first stable release, so a pre-release break needs no `CompatibilitySuppressions.xml` ([#669](https://github.com/NCodeGroup/project-template/issues/669), [ADR-0157](template/docs/decisions/project-template/0157-a-pre-release-library-sets-no-package-validation-baseline.md)).

### Fixed

- `.template/check-markdown.mjs`, which CI's `Markdown checks` job runs, leaves out the Markdown files under a `vendor/` folder when it lists the files itself, as `.template/Test-FileHeaders.ps1` does, so a vendored copy's links into its source repository no longer fail the job; a file named on the command line is still checked ([#670](https://github.com/NCodeGroup/project-template/issues/670)).
- `/plan-template-update`'s trial run, and the template-update plans `/plan-issue` makes, in Claude Code, Copilot Chat and Copilot CLI, point the scratch clone's `origin/HEAD` where the project's own points before the update runs, so a trial from a plan worktree no longer records the worktree's branch as `default_branch` and lists the same files and diffs as the update step ([#668](https://github.com/NCodeGroup/project-template/issues/668), [ADR-0060](template/docs/decisions/project-template/0060-a-projects-default-branch-is-an-answer-main-unless-its-origin-names-another.md)).
- `tools/Get-AdoptionChecklist.ps1`'s row 4.3 asks a tracked library with a `0.y.z` release for its package validation baseline, as `Update-Project.ps1` does, and is done for a pre-release project, which sets none before its first stable release ([#669](https://github.com/NCodeGroup/project-template/issues/669)).

## [0.153.0] - 2026-11-30

### Changed

- Under every Landing section `merge` value, `merge: person` included, `/run-issues`, `/run-issues-all-in` and `/run-feedback`, in Claude Code, Copilot Chat and Copilot CLI, recommend no merge while an Actions run on the default branch's newest commit has failed: before each recommendation they read those runs and re-run a failed one once, comment once on the pull request whose recommendation they hold back, naming each failed run, and recommend it once every run on that commit has passed; under `merge: person` they still turn no auto-merge on or off and revert nothing ([#666](https://github.com/NCodeGroup/project-template/issues/666), [ADR-0067](template/docs/decisions/project-template/0067-a-failed-run-on-a-merge-commit-stops-the-line.md)).

## [0.152.0] - 2026-11-30

### Added

- Under the Landing section's `merge: auto`, `/run-issues`, `/run-issues-all-in` and `/run-feedback`, in Claude Code, Copilot Chat and Copilot CLI, land a clean pull request themselves: they run the default branch's copy of `.template/Test-MergeGate.ps1 -Landing`, never the pull request's, with the session's own login and, only when it exits 0, mark the pull request ready and turn on auto-merge with a merge commit, else a rebase, else a squash, as the repository's settings and the default branch's rules allow; they never press merge, merge through a bypass, change a ruleset, dismiss a review or force-push ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0065](template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).
- When the landing check exits 1, they land nothing, comment once with the parts it found missing or couldn't read, and leave the pull request clean, with the merge recommended, for a person; under `merge: invalid` or `merge: unenforceable` they land as under `merge: person` and say why ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- Under `merge: auto`, they resolve a review bot's thread once its next review confirms the fix or its approval of the last push is in, and any other author's thread only once that author replies to or reacts to the answer; until then the thread holds the merge, and they comment once to say so ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0066](template/docs/decisions/project-template/0066-under-merge-auto-an-agent-resolves-a-thread-once-its-remediation-is-confirmed.md)).
- Under `merge: auto`, after the merge they run `/finish-plan` and wait for every Actions run on the merge commit, release and publication included; a run that fails again after one re-run stops the line: they land nothing more in the repository, turn off the auto-merge they turned on elsewhere there, and open a pull request that reverts the merge, told apart as a merge commit, a rebase or a squash from the merge itself, unless it was a tagged release, which a re-run on its tag or the next version fixes; they never fix forward, since a fix forward needs a plan of its own ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0067](template/docs/decisions/project-template/0067-a-failed-run-on-a-merge-commit-stops-the-line.md)).
- A new project's `AGENTS.md` Landing section describes the `merge` key and has `- merge: person` ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0065](template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).

### Changed

- `/ship-plan` describes the Landing section's `merge` key beside `draft`, with its four values, and lands the same under each ([#655](https://github.com/NCodeGroup/project-template/issues/655)).
- Under `merge: auto`, `/run-issues-all-in` goes on past the merge recommendation to land the pull request, and runs `/finish-plan` itself ([#655](https://github.com/NCodeGroup/project-template/issues/655), [ADR-0033](template/docs/decisions/project-template/0033-an-all-in-run-lifts-the-autopilots-limits-on-the-maintainers-word.md)).

## [0.151.0] - 2026-11-30

### Added

- `.template/Test-MergeGate.ps1` checks a `merge: auto` repository's merge gate part by part: its default-branch ruleset with no bypass actor, the merge queue, the stack's required checks from GitHub Actions on an up-to-date branch, CodeQL's code-scanning rule, NCode Review's approver, secret scanning and "Allow auto-merge", each present, missing, not readable or not required; a private repository on GitHub Free is unenforceable ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `.template/Test-MergeGate.ps1 -Landing`, for the landing stage, exits 1 unless the gate is complete and no `merge-gate` issue is open, also for a part it can't read ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `.github/workflows/merge-gate.yml` checks the gate every week and after each change to the default branch's workflows, and keeps one open issue labeled `merge-gate` while a part is missing; a part its token should read but can't, such as a ruleset or a file whose read failed, fails the run and leaves the issue as it is, while the parts it never sees, among them an approver secret read that answers 404, don't ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- Under `merge: auto`, `tools/Set-RepositoryBaseline.ps1` adds a merge queue that merges with a merge commit to "Protect main", prints the gate's parts, and turns on "Allow auto-merge" only once every other part is present ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `Get-PlanState.ps1`'s landing line names the Landing section's `merge` key: `person`, `auto`, `invalid`, or `unenforceable` where GitHub refuses the repository's rulesets for its plan ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `tools/Get-AdoptionChecklist.ps1` and `docs/adopt.md` have row 2.6, The Merge Gate, for a `merge: auto` repository ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- CI's `Markdown checks` job runs `.template/check-markdown.mjs`, which fails on a relative link or heading anchor in a tracked Markdown file that points nowhere; an update adds it to a project's `ci.yml`, so a broken link it names needs fixing ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `.github/workflows/dependency-review.yml` fails a pull request that adds a dependency with a known vulnerability of moderate severity or above; a merge group passes at once, and so does a private repository, where GitHub Free offers no dependency review; it reads the repository's dependency graph, which GitHub turns on for a public repository, so a public repository that turned the graph off fails the check until it is back on ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- The `container_dockerfile` and `helm_chart` answers render `.github/workflows/container-image.yml`, which builds the image and scans it with Grype, and `.github/workflows/helm-chart.yml`, which runs `helm install --dry-run=server` on a `kind` cluster ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- The `e2e_check` answer names the check a project's end-to-end suite reports in its own workflow ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- `.template/Test-MergeGate.ps1` requires `Markdown checks` and `Dependency review` in every repository, and `Container image`, `Helm chart` and the `e2e_check` check where the answers name them ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).

### Changed

- A rewrite of the "Protect main" ruleset by `tools/Set-RepositoryBaseline.ps1` keeps a merge queue it finds ([#656](https://github.com/NCodeGroup/project-template/issues/656)).
- A .NET library's README `## Project` block names `CHANGELOG.md` as code, not as a link, since a new library has no changelog until its first plan writes one ([#656](https://github.com/NCodeGroup/project-template/issues/656)).

### Fixed

- `tools/Set-RepositoryBaseline.ps1` and the note `.\.template\Update-Project.ps1` prints for the same file read `approve: true` and `approver-private-key` in `.github/workflows/code-review.yml` only on their own line, so an empty `approver-private-key:`, one that holds only a comment, or an `approve:` whose `true` is on the next line no longer counts NCode Review's approver as set up, which made "Protect main" require an approval the approver couldn't give ([#656](https://github.com/NCodeGroup/project-template/issues/656), [ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).

## [0.150.0] - 2026-11-29

### Changed

- **Breaking:** A .NET library's CI fails on a gap in a package readme or in `README.md`'s `## Project` block, as it does on one in `README.md`'s header block and sections: `./.template/Test-Readme.ps1` names a package without a `README.md` of its own, a package readme without the package header block or with one edited by hand, and a `## Project` section without the template's list block, with one edited by hand or with the block outside it, each an `::error::` annotation, and its last line names the fix for the package readmes too. `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` name these gaps without a `Warning:` prefix. A library with such a gap: run `./.template/Test-Readme.ps1`, which names each, then `./.template/Test-Readme.ps1 -Fix`, which adds the blocks, and write each missing package readme, with what the package is for, `## Installation` and an example; `/plan-template-update` plans the step ([#647](https://github.com/NCodeGroup/project-template/issues/647), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).

## [0.149.2] - 2026-11-29

### Added

- The template's decision records say that the default branch is always deployable and the merge gate is the only gate, so a merge is released and published with no approval after it, for packages and infrastructure alike ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0063](template/docs/decisions/project-template/0063-the-default-branch-is-always-deployable-and-the-merge-gate-is-the-only-gate.md)).
- The template's decision records say that the merge gate keeps defects off the default branch and is verified on a schedule and before every autonomous merge: every change proves itself with tests, an escaped defect closes the gap that let it through, and nothing weakens the gate ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0064](template/docs/decisions/project-template/0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md)).
- The template's decision records say that under a new Landing key, `merge: auto`, an agent marks a clean pull request ready and turns on auto-merge, and never presses merge, bypasses a rule or force-pushes; `merge: person`, the default, keeps ADR-0006, and a repository whose gate can't be enforced never says `merge: auto` ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0065](template/docs/decisions/project-template/0065-under-merge-auto-an-agent-lands-a-clean-pull-request-through-auto-merge.md)).
- The template's decision records say which review threads an agent resolves under `merge: auto`: a review bot's once its next review confirms it, anyone else's once its author replies or reacts ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0066](template/docs/decisions/project-template/0066-under-merge-auto-an-agent-resolves-a-thread-once-its-remediation-is-confirmed.md)).
- The template's decision records say that a failed run on a merge commit stops the line: an agent merges nothing more in that repository until a fix or a revert, through the same gate, makes the default branch green ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0067](template/docs/decisions/project-template/0067-a-failed-run-on-a-merge-commit-stops-the-line.md)).

### Changed

- A .NET library's `nuget` environment takes release tags only and has no required reviewers, so a merge that releases publishes its packages with no approval after it: ADR-0135, `publish.yml`'s header, the template rules' Releases bullet, `GOVERNANCE.md`, `docs/architecture.md`, `docs/assurance-case.md` and `docs/adopt.md` say so, and a failed publication is re-run on its tag or fixed by the next version ([#654](https://github.com/NCodeGroup/project-template/issues/654), [ADR-0135](template/docs/decisions/project-template/0135-packages-are-published-from-a-github-release-through-trusted-publishing.md)).
- `tools/Get-AdoptionChecklist.ps1` reports row 4.2 as not done while the `nuget` environment allows a branch or has required reviewers ([#654](https://github.com/NCodeGroup/project-template/issues/654)).
- `docs/adopt.md`, `docs/planning.md`, `docs/files.md`, `docs/questions.md`, `docs/tests.md`, `docs/layout.md`, `USAGE.md` and `CONTRIBUTING.md` read at full width, as the README's reference pages do: their long paragraphs and list items are short sentences and nested lists, `docs/tests.md` and `USAGE.md`'s Work on a Project have topic headings, and `USAGE.md`'s two wide tables are lists. Every heading stays, so existing links still land ([#652](https://github.com/NCodeGroup/project-template/issues/652)).
- `tests/Test-Markdown.ps1` runs `node tests/node/markdown.mjs check --max-line 400` on `README.md`, `USAGE.md`, `CONTRIBUTING.md` and every page in `docs/`, so each keeps its table rows to 300 characters, its other lines to 400 and its relative links resolving ([#652](https://github.com/NCodeGroup/project-template/issues/652)).
- `docs/layout.md` names every suite and end-to-end setup `.github/workflows/test-template.yml` runs, and `docs/tests.md` says every `tests/Test-*.ps1` suite runs there instead of naming some of them ([#652](https://github.com/NCodeGroup/project-template/issues/652)).
- `docs/tests.md` describes every `tests/Test-*.ps1` suite and `docs/layout.md` gives each its own item, and `tests/Test-Template.ps1` fails when either page leaves a suite out ([#652](https://github.com/NCodeGroup/project-template/issues/652)).

## [0.149.1] - 2026-11-29

### Fixed

- When GitHub refuses `tag-release.yml`'s tag push because the default branch has since changed a workflow file, which the workflow's token may not do, `.template/Publish-Release.ps1` fails naming the file and the commands that finish the release: tag the commit from a clone whose credentials may change workflow files, then choose Re-run failed jobs, or run `/ship-plan`. ADR-0016, `tag-release.yml`'s header and `docs/adopt.md` no longer advise a re-run alone, which fails the same way ([#653](https://github.com/NCodeGroup/project-template/issues/653), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja)).

## [0.149.0] - 2026-11-29

### Added

- `tests/Test-Markdown.ps1` and `tests/node/markdown.mjs` fail when a table row in `README.md` or its `docs/` pages is over 300 characters or a relative link there names a missing file or heading; `node tests/node/markdown.mjs list <file> "<heading>" <n>` rewrites a table as a list.
- `node tests/node/markdown.mjs check --max-line <n>` fails a line outside tables and code that is over n characters, and `tests/Test-Markdown.ps1` holds `README.md` and its reference pages to 400; `node tests/node/markdown.mjs facts --base <commit> --old <spec>... --new <path>...` fails when a rewrite drops an inline code span, a fenced code line or a link target.
- `.claude/settings.json` lets a Claude Code cloud session attach another repository without asking (`mcp__claude-code-remote__add_repo`), so a session started in one repository, such as for an epic, can reach the other repositories its stories land in ([#656](https://github.com/NCodeGroup/project-template/issues/656)).

### Changed

- `README.md` reads at full width: its long tables are lists, and the file lists, the questions, the test suites' checks and the repository layout are on their own pages, `docs/files.md`, `docs/questions.md`, `docs/tests.md` and `docs/layout.md`. The README keeps each of their headings with a link to its page, so existing links still land.
- `README.md` is a short overview: a Quick Start at the top, and each script's section a summary with a link to its reference page, `docs/new-project.md`, `docs/adopt-project.md`, `docs/repository-baseline.md`, `docs/kanban-board.md`, `docs/outside-contributions.md`, `docs/update-project.md`, `docs/stay-current.md` and `docs/change-template.md`, written as short sentences and lists under topic headings. Every README heading stays, so existing links still land, and the links in `docs/` and `USAGE.md` point to the pages.

## [0.148.0] - 2026-11-29

### Added

- Every project gets a dev container, `.devcontainer/devcontainer.json` and `.devcontainer/Dockerfile`, so a GitHub Codespace or VS Code's Dev Containers opens with PowerShell 7 and the stack's tools and packages: the Dockerfile's one `FROM` names `mcr.microsoft.com/devcontainers/python:3` for Python and `mcr.microsoft.com/devcontainers/base:noble` otherwise, by tag and digest, and `devcontainer.json` adds the PowerShell Feature, pinned to a version, and runs `.template/Initialize-DevContainer.ps1` once the container is created. Both files are project-owned, for the extensions, ports and services a project adds ([#569](https://github.com/NCodeGroup/project-template/issues/569), [ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).
- `.template/Initialize-DevContainer.ps1` runs the steps `.github/workflows/copilot-setup-steps.yml` runs for the Copilot cloud agent: each `run:` line as written, under the same `hashFiles()` condition, and stand-ins for its actions, `build/Install-Dotnet.ps1` into `~/.dotnet` for the .NET SDK and runtimes, `.template/Initialize-Nvs.ps1` for Node.js, npm for Bun and the image for Python. The template's tests fail when a step of the Copilot setup has no counterpart in it ([#569](https://github.com/NCodeGroup/project-template/issues/569), [ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).
- The generated `README.md`'s `## Development` section names the dev container as the quickest way to start, and `CONTRIBUTING.md`'s prerequisites say a Codespace or dev container has them. An update or adoption that adds the dev container to a project whose `README.md` doesn't name `.devcontainer` prints the paragraph to add ([#569](https://github.com/NCodeGroup/project-template/issues/569), [ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).
- `.github/dependabot.yml` moves the dev container's image, with a `docker` entry for `/.devcontainer` that ignores major updates, and its Features, with a `devcontainers` entry ([#569](https://github.com/NCodeGroup/project-template/issues/569), [ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).

### Changed

- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` leave `.devcontainer/devcontainer.json` and `.devcontainer/Dockerfile` out of a repository with a dev container configuration of its own, `.devcontainer.json` or a `devcontainer.json` in `.devcontainer/` or a folder of it, and say so; a project that already has `.devcontainer/devcontainer.json` keeps it ([#569](https://github.com/NCodeGroup/project-template/issues/569), [ADR-0062](template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md)).

### Fixed

- `.template/Initialize-Nvs.ps1` and `.template/Use-Node.ps1` make `nvs.ps1` the `nvs` command instead of dot-sourcing it without arguments, which opened nvs's interactive menu and defined no `nvs` command outside Windows. The PowerShell profile block becomes `Set-Alias nvs` on the next run of `./.template/Initialize-Nvs.ps1`, which replaces an earlier version's block between its markers ([#569](https://github.com/NCodeGroup/project-template/issues/569)).

## [0.147.0] - 2026-11-29

### Added

- A .NET library's package readmes, the `README.md` beside each package's project file that nuget.org shows, open with a block the template owns, between `<!-- template:package-header -->` and `<!-- /template:package-header -->`: the package id as a title and one line of Markdown badges, CI, the package's own target framework, documentation and license, with absolute links, which nuget.org renders where it renders only part of `README.md`'s HTML header. `.template/Test-Readme.ps1` names a package without a readme of its own or without the block as a warning for this release, `-Fix` puts the block at the top of a package readme, and each update renders it again. A package is a `.csproj` whose name doesn't end in `.Tests` and that doesn't set `IsPackable` to `false` ([#610](https://github.com/NCodeGroup/project-template/issues/610), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
- A library's `## Project` list opens with a block the template owns, between `<!-- template:readme-project -->` and `<!-- /template:readme-project -->`, a link to each file the template writes and to the documentation site and the issues when their answers are set, which each update renders again; the project's own links go below it. `.template/Test-Readme.ps1` names a `## Project` section without it as a warning for this release, and `-Fix` adds it right below the heading, after which the plan deletes the links it repeats ([#612](https://github.com/NCodeGroup/project-template/issues/612), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
- A library's own badges, such as NCodeGroup/Buffers' Codecov badge, have a place: a centred `<p align="center">` paragraph right below `<!-- /template:readme-header -->`, and in a package readme a line of Markdown badges right below `<!-- /template:package-header -->`. The check accepts both, and `-Fix` and each update keep them ([#637](https://github.com/NCodeGroup/project-template/issues/637), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
- `.template/Test-Readme.ps1 -Render` renders each block the template owns again and adds none; `.template/Update-Project.ps1` runs it on every update, so an update never adds a block to a README, and its note names each gap the check finds, its warnings included ([#610](https://github.com/NCodeGroup/project-template/issues/610), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).

### Changed

- **Breaking:** A .NET library's CI fails on a gap in `README.md`'s layout: the `Check the README layout` step runs `./.template/Test-Readme.ps1` without `-WarnOnly`, so a README without the template's header block, with a block edited by hand, a blank `repository` answer, or without `## Installation`, `## Quick start`, `## Usage` and `## Project` in that order fails it, each gap an `::error::` annotation, and the check ends with a line that names the fix. Every NCodeGroup library on v0.145 follows the layout. A library that doesn't: run `./.template/Test-Readme.ps1`, which names each gap, then `./.template/Test-Readme.ps1 -Fix` for the header block, and `/plan-template-update` plans the step that moves the old title, description and badges into it and adds or reorders the sections. The package header and `## Project` blocks stay warnings for this release, until [#647](https://github.com/NCodeGroup/project-template/issues/647) makes them fail in a later one ([#611](https://github.com/NCodeGroup/project-template/issues/611), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).
- `/plan-template-update` and `/plan-issue`'s template-update plan bring a library's package readmes and `## Project` list to the layout in the same README step, keep the library's own badges below the header block, and fail that step's check on a warning too ([#610](https://github.com/NCodeGroup/project-template/issues/610), [#612](https://github.com/NCodeGroup/project-template/issues/612), [#637](https://github.com/NCodeGroup/project-template/issues/637), [ADR-0061](template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md)).

## [0.146.0] - 2026-11-29

### Added

- `docs/planning.md` says how to set up private planning: create the planning repository from the template, private, with `contributions: maintainers`, name it with `- planning: <owner/repo>` in each product repository's Landing section, add it to the Claude GitHub App's selected repositories, move an existing epic there with `gh issue transfer`, set up the private organization Project's fields and views, and decompose and run an epic from it. `README.md` and `USAGE.md` link it ([#624](https://github.com/NCodeGroup/project-template/issues/624), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- A `default_branch` answer names the repository's default branch, `main` unless the origin's HEAD names another: `tag-release.yml`, `ci.yml`, `codeql.yml`, `scorecard.yml` and `copilot-setup-steps.yml` run their push runs on it, `tag-release.yml`'s policy job checks it, `SECURITY.md`'s tag check names `tag-release.yml@refs/heads/<branch>`, and a library's README header reads its CI and target framework badges from it, so a `master` repository gets its releases and working badges. `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` take it from the clone's `origin/HEAD` when the answers have none, and `.copier-answers.yml` records it only while it isn't `main`, so a `main` project's answers stay as they are; `-Data @{ default_branch = '<branch>' }` sets it ([#643](https://github.com/NCodeGroup/project-template/issues/643), [ADR-0060](template/docs/decisions/project-template/0060-a-projects-default-branch-is-an-answer-main-unless-its-origin-names-another.md)).

### Changed

- Only an `open` project labels issues `good first issue` or `help wanted`: a `curated` maintainer invites a pull request in a comment on its issue, never with a label, so `docs/best-practices-criteria.md` still answers `small_tasks` Unmet for a `curated` project and says how it invites, and `/triage-issues` keeps flagging the labels. An update that records a project's first `contributions` answer other than `open` says to remove those labels or choose `open` ([#638](https://github.com/NCodeGroup/project-template/issues/638), [ADR-0059](template/docs/decisions/project-template/0059-a-curated-project-invites-a-pull-request-on-its-issue-never-with-a-label.md)).

### Fixed

- `code-review.yml` carries ADR-0009's commented exception for NCode Review v1.7.0 again, which v0.125.0 removed before the version's three days had passed: v1.7.0 was published on 2026-11-27T21:24Z, so the sentence stays until 2026-11-30T21:24Z, and [#644](https://github.com/NCodeGroup/project-template/issues/644) removes it after that. The file is the project's, so an update shows the change ([#602](https://github.com/NCodeGroup/project-template/issues/602)).
- `CODE_OF_CONDUCT.md`'s Enforcement paragraph and FAQ line, `docs/README.md`'s introduction and `api-compatibility.md` entry, and `docs/assurance-case.md`'s introduction, Evidence bullets and security review prompt wrap at 120 columns, apart from a line that is one long link; the template's tests check every render. These files are the project's, so an update shows the change ([#640](https://github.com/NCodeGroup/project-template/issues/640)).
- `.editorconfig`'s comments above the C# file header and the xunit.v3 entry point section wrap at 120 columns; the file is merged, so an update brings the change ([#641](https://github.com/NCodeGroup/project-template/issues/641)).

## [0.145.2] - 2026-11-29

### Fixed

- `/triage-issues` reports a `Part of <owner/repo>#<number>` line that names an epic in the planning repository, which the Landing section's `planning` line names, or in any private repository, also when that epic is the issue's parent, and gives the edit that deletes it: a public story names such an epic only through its sub-issue link ([#631](https://github.com/NCodeGroup/project-template/issues/631), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- `/ship-plan` links each follow-up it files under the plan's epic through the epic's own repository, the one its `parent_issue_url` names, so an epic in the planning repository gets its follow-ups as sub-issues, and a follow-up under an epic in another repository names it only through that link, with no `Part of` line. Its report reads that epic, and gives the commands that close it or link a follow-up to it, through the same repository ([#633](https://github.com/NCodeGroup/project-template/issues/633), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- `/run-issues`, its Copilot variant and `/run-feedback` comment `/review` after a push that only merges the default branch in, such as a renumber or merge step's, whatever the rounds, and count it as no round of review feedback, and `/ship-plan` comments `/review` after each push of commits to an open pull request, such as a renumber or merge step's. Past `max-review-rounds`, such a push left the pull request without the approval of its last push that the ruleset requires, until someone commented `/review` ([#634](https://github.com/NCodeGroup/project-template/issues/634)).
- A project's `codeql.yml` and `scorecard.yml` say that the template's `tests/Test-Template.ps1` checks their shared visibility step, a test the project doesn't have. `scorecard.yml` is template-owned, so an update changes it; `codeql.yml` is project-owned, so `.\.template\Update-Project.ps1` lists the change among the template's changes to project-owned files ([#636](https://github.com/NCodeGroup/project-template/issues/636)).

## [0.145.1] - 2026-11-29

### Fixed

- `docs/best-practices-badge.md` keeps a blank line before `## Where It Stands` for every `contributions` answer, and an `open` project's `dco` row stays in the Toward Silver table: a `curated` or `maintainers` project's table ran into the heading, and an `open` project's `dco` row stood below a blank line, apart from the table. The page is project-owned, so `.\.template\Update-Project.ps1` lists the change among the template's changes to project-owned files ([#601](https://github.com/NCodeGroup/project-template/issues/601)).
- `GOVERNANCE.md` says who contributes and who comments as the `contributions` answer does: under `maintainers`, its Contributor row names a collaborator the maintainers add and says the repository takes no outside contributions, as `CONTRIBUTING.md` says, and its Decisions line says the repository's collaborators comment; under `curated`, a contributor opens issues, and a pull request a maintainer asked for on its issue; `open` keeps "Anyone". The file is project-owned, so `.\.template\Update-Project.ps1` lists the change among the template's changes to project-owned files ([#603](https://github.com/NCodeGroup/project-template/issues/603), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

## [0.145.0] - 2026-11-29

### Added

- `/decompose-issue <owner/repo>#<number>` splits an epic in the planning repository that the Landing section's `planning` line names, through the epic's own `repos/<owner>/<repo>/issues/<number>` paths: it files each story in the product repository whose files it changes, this one unless its work lies elsewhere, the `Record decisions` story included, as a sub-issue of the epic with the "blocked by" links between the stories, opens each story's Repositories callout with a line naming the planning repository, which holds its epic, names each product repository its stories land in in the epic's Repositories callout, and gives `/run-issues epic:<owner/repo>#<number>` next. Each such story stands on its own: no `Part of` line, the epic named only through its sub-issue link, and none of the epic's or its design's security, direction, priority or timing text beyond what the story needs, a rule the step that shows the split checks every body against. With `planning: none`, an issue in another repository stops it as before ([#623](https://github.com/NCodeGroup/project-template/issues/623), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- `.template/Get-PlanState.ps1` prints the Landing section's `planning` value on its `landing` line, between `board` and `prelude`: `none` when the line is missing, and `invalid` when it isn't a plain `owner/repo` ([#623](https://github.com/NCodeGroup/project-template/issues/623), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).

### Changed

- Every planning command posts its plan snapshot on the story alone: it posts nothing to a story's epic in a private repository, such as the planning repository, whose sub-issue list already links the story, and writes none of that epic's security, direction, priority or timing text into the plan the snapshot copies ([#623](https://github.com/NCodeGroup/project-template/issues/623), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- ADR-0050, ADR-0052, ADR-0053 and ADR-0057 and `tools/Set-RepositoryBaseline.ps1` no longer link the contribution-policy epic, which moves to the private planning repository: ADR-0052's tenth decision lists the organization controls the baseline's `-OrganizationPolicy` run reports, which it took from that epic's design ([ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).

## [0.144.1] - 2026-11-29

### Fixed

- A private repository made, adopted or updated from the template with `contributions: maintainers` says it is private: its `README.md`, `CONTRIBUTING.md` and `docs/replies.md` say "This repository is private and doesn't take outside contributions" instead of "public for transparency". The `private_repository` answer, never asked or recorded, words them: `New-Project.ps1` answers it for `-Visibility private` or `internal`, and `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` read it from GitHub, `gh api repos/<owner>/<repo> --jq .private`, when they write one of those files; when GitHub can't say, the files keep the public wording, and the run names them and says why. `copier.yml`'s help, the update's contribution policy note and ADR-0052 describe `maintainers` for a public and a private repository alike ([#625](https://github.com/NCodeGroup/project-template/issues/625), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

## [0.144.0] - 2026-11-29

### Added

- `/triage-issues`, `/run-issues` and `/run-issues-all-in`, in Claude Code and in Copilot, take `epic:<owner/repo>#<number>`, such as `epic:NCodeGroup/planning#7`, as well as `epic:#<number>`: they follow an epic in another repository, such as the private planning repository ADR-0057 describes, through its own `repos/<owner>/<repo>/issues/<number>` paths, take its open stories in this repository in the order their "blocked by" links give, and list its stories in other repositories with the command that takes them there, `/run-issues epic:<owner/repo>#<number>` among them. A run's start reads that epic's Repositories callout too. `<owner/repo>` is used in a path only when it is a plain `owner/repo`, and the epic's number only when it is digits only, a run that names issues and an `epic:` filter together stops and asks for one or the other, and a read that fails stops the run ([#622](https://github.com/NCodeGroup/project-template/issues/622), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).

### Changed

- `/triage-issues epic:#<number>`, and the runs that use it, stop when the issue the filter names isn't an Epic, as `epic:<owner/repo>#<number>` does, and triage compares a story's `Part of <owner/repo>#<number>` line with its parent by repository and number ([#622](https://github.com/NCodeGroup/project-template/issues/622)).

## [0.143.1] - 2026-11-29

### Added

- ADR-0058 records where a project's contribution policy is stated and cited: every project states it in `README.md`, and in `CONTRIBUTING.md` unless that file is its organization's default guide, as in the organization's `.github` repository; template-owned texts cite the `contributions` answer and `README.md` for it, never `CONTRIBUTING.md`. It amends ADR-0052 ([#604](https://github.com/NCodeGroup/project-template/issues/604), [ADR-0058](template/docs/decisions/project-template/0058-a-projects-contribution-policy-is-cited-from-its-readme.md)).

### Fixed

- The `small_tasks` row of `docs/best-practices-criteria.md`, where the `contributions` answer isn't `open`, cites the answer and `README.md` for the contribution policy instead of `CONTRIBUTING.md`, which in an organization's `.github` repository is the organization's default guide and doesn't state that repository's policy ([#604](https://github.com/NCodeGroup/project-template/issues/604), [ADR-0058](template/docs/decisions/project-template/0058-a-projects-contribution-policy-is-cited-from-its-readme.md)).

## [0.143.0] - 2026-11-29

### Added

- ADR-0057 records that planning is private and execution is public: a private planning repository, made from the template with `contributions: maintainers`, holds initiatives, epics that span repositories, OKRs and design docs, and every story, task and bug lives in the public repository whose files it changes, as a sub-issue of its epic. It records the four questions that decide where an issue is filed, that an unfixed vulnerability goes in a private security advisory and a secret in no issue, what crosses from a private epic to a public story, that transfers go public to private only, where decision records live and the Jira concepts on GitHub ([#621](https://github.com/NCodeGroup/project-template/issues/621), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).
- The `planning` line of `AGENTS.md`'s Landing section, `none` by default, names the organization's private planning repository as `<owner/repo>`. The template's instructions apply the filing questions and the visibility rule in every repository's Backlog section ([#621](https://github.com/NCodeGroup/project-template/issues/621), [ADR-0057](template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md)).

## [0.142.2] - 2026-11-29

### Added

- ADR-0056 records that NCodeGroup is on GitHub Free: a private repository has no rulesets, code scanning or secret scanning, is protected by `.githooks/pre-push` with `- protect: hook`, and runs neither CodeQL nor Scorecard; buying a plan that offers them supersedes it ([#618](https://github.com/NCodeGroup/project-template/issues/618), [ADR-0056](template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
- `.\.template\Update-Project.ps1` names the template's change that skips CodeQL's Analyze jobs in a private repository when a project's `.github/workflows/codeql.yml` doesn't read the repository's visibility, since the file is the project's and the update leaves it as it is ([#618](https://github.com/NCodeGroup/project-template/issues/618)).

### Fixed

- `tools/Set-RepositoryBaseline.ps1` goes on where GitHub refuses a repository's rulesets for its plan, with HTTP 403 and "Upgrade to GitHub Pro or make this repository public to enable this feature.", as on a private repository on GitHub Free, instead of printing only `FAILED`. It reports both rulesets as not available, turns on delete branch on merge, and applies the workflow token, Dependabot, the contribution policy and every other setting, each reported as set, already set, would set or not available. It says the pre-push hook protects the default branch where the repository's `AGENTS.md` says `protect: hook`, and otherwise names that fix. A private repository gets a line saying CodeQL and Scorecard are off there. Any other ruleset failure still fails the repository ([#618](https://github.com/NCodeGroup/project-template/issues/618), [ADR-0056](template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)).
- `.github/workflows/codeql.yml` and `.github/workflows/scorecard.yml` run only in a public repository, so in a private one their jobs are skipped and their checks pass, instead of failing on every push. An update carries `scorecard.yml`'s change, and names `codeql.yml`'s, since that file is the project's ([#618](https://github.com/NCodeGroup/project-template/issues/618)).
- `New-Project.ps1 -CreateRemote -Visibility private` writes `- protect: hook` into the new project's `AGENTS.md` before the first commit, so a private repository never starts with an unprotected `main` ([#618](https://github.com/NCodeGroup/project-template/issues/618)).
- `tools/Set-RepositoryBaseline.ps1` exits 1 when any repository it ran failed, and `New-Project.ps1` then prints its warning with the command that runs it again, instead of a `FAILED` line alone ([#618](https://github.com/NCodeGroup/project-template/issues/618)).

## [0.142.1] - 2026-11-29

### Fixed

- `tools/Set-RepositoryBaseline.ps1`'s steps for the contribution settings no REST API sets, `docs/adopt.md` step 2.5 and `README.md` name them as Settings > General shows them: under "Issue permissions", and under "Pull request permissions", set "Creation allowed by" to "Collaborators only" ([#608](https://github.com/NCodeGroup/project-template/issues/608)).
- `tools/Set-RepositoryBaseline.ps1` reads a `curated` or `open` repository's interaction limit, `-WhatIf` too, and where its own `collaborators_only` limit is in place, such as one an earlier run set while the repository had no `contributions` answer, prints a notice that it blocks the issues and comments the policy welcomes, with the command that lifts it, `gh api -X DELETE repos/<owner>/<name>/interaction-limits`; it still lifts nothing itself, and a limit it can't read is reported. `tools/Get-AdoptionChecklist.ps1`'s row 2.1 is not done while the notice shows ([#614](https://github.com/NCodeGroup/project-template/issues/614)).
- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1`, when they add `.github/workflows/codeql.yml`, say to turn CodeQL's default setup off before the pull request merges, since its Analyze jobs fail until then, with the commands for the repository the origin remote names: list the languages with `gh api repos/<owner>/<name>/code-scanning/default-setup --jq .languages`, run `gh api -X PATCH repos/<owner>/<name>/code-scanning/default-setup -f state=not-configured`, then re-run the failed jobs; the baseline, run once it merges, adds the code-scanning rule. `/plan-template-update` puts that step for the person first in the plan's Review checklist ([#615](https://github.com/NCodeGroup/project-template/issues/615), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).

## [0.142.0] - 2026-11-28

### Added

- A .NET library's `README.md` opens with a header the template renders between `<!-- template:readme-header -->` and `<!-- /template:readme-header -->`: the package icon, the title, the description and a row of badges, NuGet version and downloads, CI, target framework, documentation, license, OpenSSF Scorecard and OpenSSF Best Practices, as NCodeGroup/Randomness's README has them, and follows `## Installation`, `## Quick start`, `## Usage` and `## Project`. Every update renders the block again from the answers and leaves the rest of the README alone ([#600](https://github.com/NCodeGroup/project-template/issues/600), [ADR-0055](template/docs/decisions/project-template/0055-a-librarys-readme-header-is-a-template-owned-block.md)).
- The `repository`, `docs_url` and `main_project` answers, asked for a .NET library: `.\.template\Update-Project.ps1`, `Adopt-Project.ps1` and `New-Project.ps1 -CreateRemote -Owner` fill `repository` from the GitHub origin ([#600](https://github.com/NCodeGroup/project-template/issues/600)).
- `.template/Test-Readme.ps1`, which a library's CI runs with `-WarnOnly` in this release, names each gap in the README's header block and layout; `-Fix` renders the block again, or adds it at the top of a README without one ([#600](https://github.com/NCodeGroup/project-template/issues/600)).

### Changed

- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` name a library README's gaps, and `/plan-template-update` plans the step that brings it to the layout; an update never edits a README without the markers ([#600](https://github.com/NCodeGroup/project-template/issues/600)).

## [0.141.1] - 2026-11-28

### Fixed

- `tools/Set-RepositoryBaseline.ps1` reads an empty list as one: a repository whose custom property values answer `[]` and that has no `.copier-answers.yml`, such as project-template itself, is enforced as `maintainers`, with the interaction limit, instead of being left unknown as "an answer that is not JSON"; one whose answers file gives an answer, such as NCodeGroup/.github, gets the answer mirrored into its `contribution-policy` property, or `would set` with `-WhatIf`, instead of "not available"; and an `open` repository with no rulesets gets the sign-off check's "no 'Protect main' ruleset" line instead of "couldn't read the rulesets". An answer that isn't JSON is still reported as one ([#605](https://github.com/NCodeGroup/project-template/issues/605)).
- `tools/Set-RepositoryBaseline.ps1 -All` leaves alone a security advisory's temporary private fork, a private repository named `<parent>-ghsa-xxxx-xxxx-xxxx` beside its `<parent>`, which GitHub owns and deletes once the advisory is published, with the line `<name>: left alone (a security advisory's temporary private fork)` instead of `FAILED`; `-Repo` with such a fork prints the same line and changes nothing; one whose parent can't be read is left alone too, with the reason ([#606](https://github.com/NCodeGroup/project-template/issues/606)).
- A workflow that attaches files with `gh release upload` only to a release it created as a draft (`gh release create --draft`) and publishes afterwards (`gh release edit --draft=false`), as NCodeGroup/brand's `publish.yml` does, keeps immutable releases: `tools/Set-RepositoryBaseline.ps1` turns them on and prints no notice suggesting to turn them off, and `.template/Update-Project.ps1` and `Adopt-Project.ps1` print no note about `SECURITY.md`'s "Releases are immutable" paragraph for it. An upload after the release is published, an upload action, or a workflow on a `release` event still keeps releases mutable and gets the notice ([#607](https://github.com/NCodeGroup/project-template/issues/607)).

## [0.141.0] - 2026-11-28

### Added

- A `claim_replies` answer, asked only when `contributions` is `open` and off by default, adds `.github/workflows/claim-replies.yml` and `.template/answer-claim.mjs`, as ADR-0052's eighth decision says ([#574](https://github.com/NCodeGroup/project-template/issues/574)). On each new issue comment from an author whose association is `NONE`, `FIRST_TIMER` or `FIRST_TIME_CONTRIBUTOR`, and who isn't a bot, it answers a comment that only claims the issue, at most 200 characters with no code block and no link that matches a phrase such as "can I work on this", "assign me" or "I want to try", with the "Answering a Claim" block of `docs/replies.md`, word for word. It answers one author once on one issue, by a hidden marker it reads back from the issue's comments, and assigns no one; a failed read posts nothing and fails the run. It runs from the default branch with `contents: read` and `issues: write`, checks out only the script and `docs/replies.md`, and reads the comment as data. Turn it on with `.\.template\Update-Project.ps1 -Data @{ claim_replies = $true }`.

## [0.140.0] - 2026-11-28

### Added

- `.\.template\Update-Project.ps1`, updating a project from before the `contributions` question, says which default it recorded, `curated` for a .NET library and `maintainers` otherwise, never `open`, and prints `-Data @{ contributions = '<open|curated|maintainers>' }` to choose another; an answer `-Data` gives prints nothing ([#564](https://github.com/NCodeGroup/project-template/issues/564)).
- `tools/Get-AdoptionChecklist.ps1`'s row 2.1 is not done when `.copier-answers.yml` has no `contributions` answer, with the command that records one, and unreadable when the baseline couldn't read the repository's policy. A mismatch between the answer and the `contribution-policy` property, the interaction limit or the fork approval policy is not done, naming each setting. Row 2.5 names `maintainers`' steps for a repository without a policy, and, for a policy the baseline couldn't read, says it printed none of them ([#564](https://github.com/NCodeGroup/project-template/issues/564)).

### Changed

- `tools/Set-RepositoryBaseline.ps1` treats a repository without a contribution policy as closed, as ADR-0052's fourth decision has it: one whose `.copier-answers.yml` has no `contributions` answer, or one it doesn't know, and one with neither the file nor a `contribution-policy` value it knows, a user's repository among them, gets the `maintainers` enforcement, the interaction limit `collaborators_only` and fork pull request workflows approved for every outside contributor, its property left as it is, and its line says why. It also gets `maintainers`' steps for the settings no REST API reads or sets, and never the sign-off of an `open` repository. Only an answer of `open` opens a repository. An answers file it can't read, or, without one, a property it can't read, leaves the policy unknown, changing neither the property nor the limit and printing none of those steps, with ADR-0039's fork approval policy. With `-WhatIf`, it reads the interaction limit and says `already set` where it is in place, `would set` only where the answer shows none, and `not available`, with the reason, where it can't be read, so a `maintainers` repository's checklist row 2.1 can be done, and is unreadable rather than not done for a limit it can't read. A user's repository with an answers file says it has no property to set, rather than that the property can't be read ([#564](https://github.com/NCodeGroup/project-template/issues/564)).

## [0.139.0] - 2026-11-28

### Added

- A project whose `contributions` answer is `open` gets `.github/workflows/sign-off.yml` and `.template/check-sign-off.mjs`, which ADR-0053 decides ([#587](https://github.com/NCodeGroup/project-template/issues/587)). The `Check sign-off` job runs on each pull request, on `pull_request` with a read-only token, and on `merge_group`, where it passes at once since each queued pull request was checked, and fails one by an author whose association isn't OWNER, MEMBER or COLLABORATOR, and who isn't a bot, when a commit other than a merge lacks a `Signed-off-by:` line whose email is its author's, compared without regard to case. It names each such commit and how to add the lines, `git rebase --signoff origin/<base>`, then a push with `--force-with-lease`. A pull request of 250 commits or more, more than GitHub lists, fails rather than pass unread. A `curated` or `maintainers` project gets neither file.
- `tools/Set-RepositoryBaseline.ps1`, for a repository whose contribution policy is `open`, turns on "Require contributors to sign off on web-based commits" and, once `.github/workflows/sign-off.yml` is on the default branch, adds its `Check sign-off` job to the required checks of the "Protect main" ruleset, keeping the checks, the strict setting and the rules it has (ADR-0053, [#587](https://github.com/NCodeGroup/project-template/issues/587)). Before the workflow is there the check is left out, since a required check that never reports blocks every merge; a repository protected by a ruleset of another name gets a line naming the job to add to it. `-WhatIf` says what it would set.
- A new `open` project's `CONTRIBUTING.md` asks each contributor without write access to sign off each commit with `git commit -s`, which certifies the Developer Certificate of Origin, in ADR-0053's words: a coding agent can help write a change, but only its author can sign it off. Every new project's `GOVERNANCE.md` says that everyone with write access submits only work they have the right to submit, and an `open` one's that an outside contributor certifies it for each commit with a `Signed-off-by:` line ([#587](https://github.com/NCodeGroup/project-template/issues/587)).

  `CONTRIBUTING.md`, `GOVERNANCE.md` and `docs/best-practices-badge.md` are project-owned, so an update leaves them as they are: an `open` project copies the paragraph under Commit Attribution, the `GOVERNANCE.md` line and the badge page's `dco` row from a fresh render by hand.

### Changed

- `docs/best-practices-criteria.md` answers `dco` Met where the `contributions` answer is `open`, citing `CONTRIBUTING.md` and the required `Check sign-off` job, and Unmet by choice elsewhere, citing ADR-0053; only a project that isn't `open` lists it under Where a Level Stops, and the registration prompt asks to mark it Unmet only there. A new project's `docs/best-practices-badge.md` says the same ([#587](https://github.com/NCodeGroup/project-template/issues/587)).

## [0.138.0] - 2026-11-28

### Added

- `tools/Set-RepositoryBaseline.ps1` prints a line for each of the contribution policy's settings that no REST API reads or sets, saying it is not readable and giving the step an admin takes in the repository's settings: "Restrict issue creation to collaborators only" for `maintainers`, unless the repository's issues are off; "Restrict pull requests to collaborators" for `maintainers` and `curated`; and for `open`, the limit of 2 open pull requests from users without write access, exempting accounts at least 90 days old and users with 1 merged pull request, as [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md) decides. A repository with no policy gets none of these lines. `docs/adopt.md` gains step 2.5, Contribution Settings Without an API, and `tools/Get-AdoptionChecklist.ps1` its row, which reports the steps the baseline names as `unreadable`, since only the repository's settings show them ([#573](https://github.com/NCodeGroup/project-template/issues/573)).

## [0.137.0] - 2026-11-28

### Added

- `/offer-issues #42 #43`, in Claude Code, Copilot Chat and Copilot CLI, offers issues to people outside the project, in a repository whose `contributions` answer is `open`. It labels a small issue `good first issue` and a medium one `help wanted`, keeps at most five open `good first issue`s, and posts a brief a person can work from: what to change and why, which files, how to test it, what done looks like, and that issues aren't assigned. It posts nothing until you confirm, assigns no one, and leaves out an issue that is closed, assigned, blocked, an Epic, large, needs an unmade decision or changes a protected path ([#563](https://github.com/NCodeGroup/project-template/issues/563), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

### Changed

- `/triage-issues` judges each issue's value, need and fit against `ROADMAP.md`, the project's scope and its decision records, and routes it: `agent`, which it groups and plans as before; `maintainer`, for what needs a person; `community`, only where the contribution policy is `open`, which it hands to `/offer-issues`; or `decline`, as `wontfix`, `duplicate` or `invalid` with the reason, which you close. Its table gains a route column. It reads the policy from `.copier-answers.yml` and holds a project without an answer to `maintainers`. It flags an open issue labelled `good first issue` or `help wanted` in a project whose policy isn't `open`, with the command that removes the label, and an offered issue nobody has taken in about 60 days ([#563](https://github.com/NCodeGroup/project-template/issues/563)).
- Agents leave an issue labelled `good first issue` or `help wanted` to the person who takes it up: `/run-issues`, `/run-issues-all-in` and triage's groups take one only when you name it by its number, and the template's instructions tell Copilot's cloud agent to take one only when you assigned it ([#563](https://github.com/NCodeGroup/project-template/issues/563)).

## [0.136.0] - 2026-11-28

### Added

- `docs/replies.md`: the standard replies to people outside the project, in the words of its `contributions` answer, for declining an issue, closing a pull request the project can't take, and answering someone who asks to be assigned an issue. The maintainers post each word for word, filling in only `<reason>`; each reply is the one `text` block under its heading, which the triage routing ([#563](https://github.com/NCodeGroup/project-template/issues/563)) and the claim-comment workflow ([#574](https://github.com/NCodeGroup/project-template/issues/574)) will read once they land. `CONTRIBUTING.md` points to it, and, for an `open` project, promises a first response to a new issue or pull request within 7 days. The file is project-owned: an update adds it where it is missing, in the project's policy's words, and never changes it; an existing project adds the `CONTRIBUTING.md` sentences by hand, in the words a new project gets ([#566](https://github.com/NCodeGroup/project-template/issues/566)).

### Changed

- A changelog entry for a change from an outside contributor, the author of the plan's issue or of a commit it takes in whose GitHub author association isn't `OWNER`, `MEMBER` or `COLLABORATOR`, thanks them by handle before its links, such as `Thanks @octocat.`, in every planning command's changelog step ([#566](https://github.com/NCodeGroup/project-template/issues/566)).

## [0.135.0] - 2026-11-28

### Added

- A `Proprietary` answer to `license`, for a repository that reserves every right on purpose, as [ADR-0054](template/docs/decisions/project-template/0054-a-proprietary-repository-answers-license-proprietary.md) decides. `LICENSE.txt` says `Copyright © <author_name>. All rights reserved.` and grants no license without the author's written permission. The SPDX line in a C# file header and the one `.template/Test-FileHeaders.ps1` checks and `-Fix` adds is `LicenseRef-<author>-Proprietary`, such as `LicenseRef-NCode-Group-Proprietary`. A .NET package carries `LICENSE.txt` through `PackageLicenseFile` in place of `PackageLicenseExpression`. The README's License section, `CONTRIBUTING.md` and `GOVERNANCE.md` say the project is proprietary, and `docs/best-practices-criteria.md` marks `floss_license` and `floss_license_osi` as unmet by choice. `.template/Update-Project.ps1` and `Adopt-Project.ps1` don't warn about a `Proprietary` answer, and their warning for a blank one names it. A blank answer still means no license has been chosen yet. A repository that is proprietary on purpose runs `.\.template\Update-Project.ps1 -Data @{ license = 'Proprietary' }` ([#580](https://github.com/NCodeGroup/project-template/issues/580)).

## [0.134.0] - 2026-11-28

### Added

- No change for projects made from the template. `tools/outside-contributions.mjs` reports how outside contributions fare in each repository whose `contributions` answer is `open`, so a maintainer can tell whether to keep it: over the last 90 days or `--days <n>`, the pull requests that authors other than owners, members, collaborators and bots opened, and how many were merged, closed without merging or are still open; the median time to a maintainer's first comment or review; the authors with two or more of them merged; and the open `good first issue`s with the oldest one's age. It reads an organization's public repositories with `--owner`, or those `--repo` names, and each one's policy from its `.copier-answers.yml`, or from its `contribution-policy` property when it has none; it reads every page of each list but the pull requests, which it reads newest first up to the first page that reaches back before the period, reports what it can't read as not readable, and changes nothing. `tests/Test-OutsideContributions.ps1` tests it against a stand-in `gh` ([#567](https://github.com/NCodeGroup/project-template/issues/567)).

## [0.133.0] - 2026-11-28

### Added

- `tools/Set-RepositoryBaseline.ps1` applies each repository's contribution policy, as ADR-0052 decides. It reads `contributions` from the default branch's `.copier-answers.yml`, or, for a repository without that file, its `contribution-policy` custom property, which an organization owner sets by hand, and mirrors an answer into that property where it differs. Where the policy is `maintainers`, every run sets the interaction limit `collaborators_only` for six months, renewing it, and prints the new expiry; where it is `maintainers` or `curated`, fork pull request workflows wait for a maintainer's approval for every outside contributor (`all_external_contributors`), as ADR-0052 amends ADR-0039; an `open` repository keeps its limit and ADR-0039's approval. A repository with no answer, an answer the script doesn't know or an answers file it can't read keeps its property and interaction limit as they are and takes ADR-0039's fork approval policy, and the line says why. `-OrganizationPolicy` creates the organization's `contribution-policy` property, a single select of `open`, `curated` and `maintainers`, or rewrites one whose type or values differ ([#572](https://github.com/NCodeGroup/project-template/issues/572), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

## [0.132.0] - 2026-11-28

### Added

- A new project's `AGENTS.md` has an Outside Contributions section, before Instructions, for a coding agent working for someone without write access: it names the project's `contributions` policy and points at `CONTRIBUTING.md`. Where the policy is `open`, the agent works only on an existing issue and names it with a `Closes` line, runs the build and test commands before it pushes, and says in the pull request which tools helped rather than in commit trailers; where it is `curated`, it opens no pull request a maintainer didn't ask for on the issue and posts no comment that only claims an issue; where it is `maintainers`, it stops, posting no issue comment and opening no pull request ([#565](https://github.com/NCodeGroup/project-template/issues/565)).

  `AGENTS.md` is project-owned, so an update leaves it as it is: copy the section into it by hand, between the opening paragraphs and `## Instructions`, with the policy `.copier-answers.yml` records and that policy's rules.

## [0.131.0] - 2026-11-28

### Added

- `tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy` ends with a report of the organization's hardening, each control `on`, `off` or `not readable` with the reason, changing none and never failing the run: two-factor authentication required; members' base permission `read` or `none`; only owners creating public repositories, changing visibility, deleting or transferring repositories and inviting outside collaborators; owner approval of GitHub App and OAuth app installs, which no REST API reads, so the line names where an owner checks it; the installed GitHub Apps and the outside collaborators, listed for a quarterly review; Actions limited to GitHub-owned, verified or listed actions, and actions pinned to a full-length commit SHA required; the visibility gate, each public repository, archived ones and forks aside, without a `contribution-policy` custom property value, a `SECURITY.md`, its own or the organization's, or the baseline's pull request rule on its default branch; and the organization's blocked users, with how an owner blocks an account ([#575](https://github.com/NCodeGroup/project-template/issues/575), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

## [0.130.0] - 2026-11-28

### Added

- The `contributions` question: whether a project takes outside contributions, recorded in `.copier-answers.yml` as [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md) decides. `open` welcomes outside issues and pull requests; `curated` welcomes issues and discussion, with code by invitation while the design settles; `maintainers` is public for transparency, and only collaborators file issues or open pull requests. A .NET library defaults to `curated` and every other project to `maintainers`; `open` is always a person's choice. A new project's `CONTRIBUTING.md` opens with its policy in the record's words and promises `good first issue` tasks only where the answer is `open`, its `README.md` states the policy in one line and links `CONTRIBUTING.md`, and `docs/best-practices-criteria.md` answers `small_tasks` from it. `New-Project.ps1` asks it, and `New-Project.ps1` and `Adopt-Project.ps1` take it from `-Data`. When a `curated` project's first release of 1.0.0 or later lands, `/ship-plan` notes that it may move to `open`, and never changes the answer itself ([#571](https://github.com/NCodeGroup/project-template/issues/571)).

  An update to this version doesn't ask yet: it records the default, `curated` for a library and `maintainers` for any other project, never `open`. Check the `contributions` line it adds to `.copier-answers.yml`, and where the project takes outside work, run `.\.template\Update-Project.ps1 -Data @{ contributions = 'open' }`. `CONTRIBUTING.md` and `README.md` are project-owned, so an update leaves them as they are: put the policy's line in each by hand, in the words a new project gets. A later version asks the question in the update and enforces a missing answer as `maintainers` ([#564](https://github.com/NCodeGroup/project-template/issues/564)).

- ADR-0053 decides that a repository whose `contributions` answer is `open` asks each outside contributor to sign off
  their commits with the Developer Certificate of Origin, checked by a workflow with a read-only token, while
  collaborators, and agents working for them, add no `Signed-off-by` line and `curated` and `maintainers` repositories
  ask for none; it amends ADR-0023. Nothing in a project changes until
  [#587](https://github.com/NCodeGroup/project-template/issues/587) builds it
  ([#568](https://github.com/NCodeGroup/project-template/issues/568),
  [ADR-0053](template/docs/decisions/project-template/0053-an-open-repository-asks-outside-contributors-to-sign-off-their-commits.md)).

## [0.129.0] - 2026-11-28

### Added

- ADR-0052 records the contribution policy each repository states and how it is enforced: three answers, `open`, `curated` and `maintainers`, with `curated` the default for a library and `maintainers` for every other project; the answer mirrored into the organization's `contribution-policy` custom property; a repository without an answer enforced as `maintainers`; an interaction limit, the restrictions that have no API and stricter fork pull request workflow approval where the answer isn't `open`, amending ADR-0039; and the renewal, claim replies, community labels and organization report that later stories build. Nothing in a project changes until those stories land ([#562](https://github.com/NCodeGroup/project-template/issues/562), [ADR-0052](template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).

### Changed

- Issues take Jira's names: an Epic › a Story, a Task or a Bug › a sub-task, which is a step of the story's `PLAN.md`, never an issue. `/decompose-issue`, `/plan-issue`, `/triage-issues`, `/ship-plan`'s follow-ups and every command that files a dependent issue name the types Story, Task and Bug instead of Feature, Bug and Task, and the template's instructions and `USAGE.md` call a plan step a sub-task. The organization's owner renames its Feature issue type to Story in the organization's settings, under Planning, Issue types; the rename keeps the type's id, so existing issues follow. Until a project takes this version, a command that sets a type the organization doesn't have warns and files the issue without one ([#579](https://github.com/NCodeGroup/project-template/issues/579), [ADR-0051](template/docs/decisions/project-template/0051-issues-take-jiras-names-epic-story-task-bug-and-sub-task.md)).
- `tools/kanban-board.mjs` gives the steps that group the board's view by Parent issue, after the workflows it lists and before the Landing line: each epic becomes a swimlane of its stories, and the issues without a parent collect in the No Parent issue group at the bottom. The steps also add the Type and Sub-issues progress fields and sort by Type. GitHub's API creates and changes no view, so the steps are taken in the project's view menu ([#581](https://github.com/NCodeGroup/project-template/issues/581)).
- No change for projects made from the template. `tests/Test-PublishRelease.ps1` runs `raise-baseline.yml`'s issue step against a stand-in for `gh`: a new issue gets the type Task and its pull request link; when GitHub refuses the type, the step warns with gh's message, still writes the link and exits 0; a failed `gh issue create` or `gh issue edit` stops the step; and an open issue from an earlier run is reused with no new issue and no type call ([#570](https://github.com/NCodeGroup/project-template/issues/570)).

## [0.128.0] - 2026-11-28

### Added

- An issue whose work needs a repository other than its own, because it changes files there, files issues there, can't be done without reading code there or waits on an issue there, opens with a `> [!NOTE]` `Repositories` callout that names each one, so whoever takes it up attaches or clones them first: a Claude Code cloud session reaches only the repositories attached to it. An epic's callout names every repository its stories need. `/decompose-issue`, `/ship-plan`'s follow-ups, `/plan-template-update`'s gaps and an issue filed by hand write it. `/run-issues` names those repositories first in its run summary, `/plan-issue` names them and stops when the work needs one this session can't reach, and `/triage-issues` lists them under its table and reports an issue whose blockers, sub-issues or epic reach a repository its callout doesn't name ([#577](https://github.com/NCodeGroup/project-template/issues/577), [ADR-0050](template/docs/decisions/project-template/0050-an-issue-names-the-repositories-its-work-needs.md)).

### Fixed

- `/decompose-issue` files a story whose work lies in another repository in that repository, as a sub-issue of the epic whose first line is `Part of <owner/repo>#<epic>.`, and, since each of its blockers in another repository than its own makes it a dependent issue, opens its body with the `Blocked by` callout and says in its title that it waits. Without them, that repository's readers and its commands, on a template version before 0.127.0, which doesn't read blockers across repositories, see a story they could start ([#577](https://github.com/NCodeGroup/project-template/issues/577), [ADR-0049](template/docs/decisions/project-template/0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md)).
- `/decompose-issue`'s split names the open sub-issue a row takes over, `reuses <owner/repo>#<number>`, so a story isn't filed again under another title. Filing then rewrites a reused story to its approved title and body, comments once on what changed, and gives a reused story the parts of a story's body it lacks, such as its `Part of` line ([#577](https://github.com/NCodeGroup/project-template/issues/577)).
- `/decompose-issue`'s reply lists the stories filed in another repository, with the command that takes them there, and `/triage-issues epic:#<number>` names an epic's open stories in other repositories under its table: neither `/triage-issues` nor `/run-issues` plans them here ([#577](https://github.com/NCodeGroup/project-template/issues/577)).

## [0.127.0] - 2026-11-28

### Added

- An issue whose work waits on other work, in the same repository or another, is filed blocked, by a command or by hand: `/ship-plan`'s follow-ups, `/decompose-issue`'s stories and `/plan-template-update`'s template gaps file it with its type, link it "blocked by" the issue for that work, filed first when the work is only a branch or a pull request, open its body with a `> [!IMPORTANT]` `Blocked by <owner/repo>#<number>: don't start this yet` callout that says when it can start, and say in its title that it waits. The template's instructions give the same rule for an issue filed by hand ([#558](https://github.com/NCodeGroup/project-template/issues/558), [ADR-0049](template/docs/decisions/project-template/0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md)).

### Changed

- `/plan-issue`, `/triage-issues` and `/run-issues` tell blockers apart by repository and number, so a blocker in another repository is never taken for this repository's issue with the same number, and an open one is work the run doesn't do. `/plan-issue` also asks before planning an issue whose body opens with a `Blocked by` callout naming an open issue no link records, and `/triage-issues` reports such a callout as link drift ([#558](https://github.com/NCodeGroup/project-template/issues/558), [ADR-0049](template/docs/decisions/project-template/0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md)).
- The template-update notice that `.template/Get-TemplateUpdate.ps1` opens, and the issue `.github/workflows/raise-baseline.yml` opens, get the type Task; a repository without issue types refuses it, and the run warns and goes on ([#558](https://github.com/NCodeGroup/project-template/issues/558), [ADR-0049](template/docs/decisions/project-template/0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md)).

## [0.126.1] - 2026-11-28

### Fixed

- `/triage-issues`, every planning command and `/ship-plan` find an issue's item on the board, through the items list filtered by its repository and number, before they move it, and add the issue only when it has no item: GitHub's REST Projects API refuses to add an issue that is on the board already, with HTTP 422, so every move after an issue's first failed ([#555](https://github.com/NCodeGroup/project-template/issues/555), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).

## [0.126.0] - 2026-11-28

### Changed

- A .NET library's `NCodeGroup.png`, its package icon when `package_icon` names it, is template-owned: every update replaces it with the template's current icon, so the library's packages show the icon NCode's other packages do. The first update to this version replaces an older icon, and one of the library's own, and lists it; name `NCodeGroup.png` in the `project_owned_files` answer to keep a copy of the library's own ([#557](https://github.com/NCodeGroup/project-template/issues/557), [ADR-0048](template/docs/decisions/project-template/0048-the-template-owns-ncodegroup-png-and-takes-it-from-a-brand-release.md)).
- `.template/Update-Project.ps1` refreshes every file that an earlier version kept from updates through `_skip_if_exists` and the new version doesn't, whether its entry started with `/` or not, and compares the files by their bytes, so a binary file such as `NCodeGroup.png` is refreshed too ([#557](https://github.com/NCodeGroup/project-template/issues/557)).
- The template's `NCodeGroup.png` is NCodeGroup/brand's blue NuGet tile, vendored from its release v0.9.0 and pinned in the template repository's `brand.lock.json`; its bytes are the same. The template repository no longer carries a logo kit of its own, `brand/`: NCode's marks are in NCodeGroup/brand, and CI checks the icon with `tests/Test-BrandIcon.ps1` instead of `tests/Test-BrandKit.ps1` ([#557](https://github.com/NCodeGroup/project-template/issues/557)).

## [0.125.2] - 2026-11-28

### Fixed

- `/triage-issues`, every planning command and `/ship-plan` find the board's Status option for a column by its `name.raw`: GitHub's REST Projects API answers an option's `name` as an object with its `raw` and `html` text, so a move that compared `name` with the column found no option ([#552](https://github.com/NCodeGroup/project-template/issues/552), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).
- Every command that runs `gh` says to quote a `gh api` path that holds `{owner}` or `{repo}` in PowerShell, such as `gh api 'repos/{owner}/{repo}/issues/1'`: unquoted, PowerShell reads the braces as script blocks and passes the path to `gh` in pieces, so the call failed, as `/run-issues`'s did on Windows ([#552](https://github.com/NCodeGroup/project-template/issues/552)).

## [0.125.1] - 2026-11-28

### Removed

- In a .NET adoption, `Adopt-Project.ps1`'s follow-up to re-admit `Directory.Build.props` and `build/ProjectTemplate.props` names only the `.dockerignore` files and the GitHub workflows that name `Directory.Build.props`, never a `.gitlab-ci.yml`. `New-Project.ps1` and `Adopt-Project.ps1` still refuse a `-Data` `git_host` other than `github`, since Copier would ignore that answer without a word ([#551](https://github.com/NCodeGroup/project-template/issues/551), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

## [0.125.0] - 2026-11-28

### Added

- `Adopt-Project.ps1` prints a note when the repository's `origin` remote is on GitHub and names a repository whose name doesn't fit NCodeGroup's rule for its `stack` answer (NCodeGroup/.github ADR-1001): a .NET repository's root namespace in PascalCase segments without `NCode.`, every other in lowercase kebab case. The note names the name that fits and what a rename touches; the adoption renames nothing and goes on. ADR-0046, which amends ADR-0045, says so ([#548](https://github.com/NCodeGroup/project-template/issues/548), [ADR-0046](template/docs/decisions/project-template/0046-an-adoption-notes-a-repository-name-that-doesnt-fit-ncodegroups-rule.md)).

### Changed

- `.github/workflows/codeql.yml` shares `ci.yml`'s concurrency groups, so a newer push to a pull request cancels the CodeQL run it supersedes while a run for a `main` commit or a merge queue entry is never cancelled, and, in a .NET project, installs the SDK `global.json` selects with `.github/actions/install-dotnet` before CodeQL analyzes C#, so `build-mode: none` restores the packages with that SDK. The file is the project's own: take the change from the update's listing of the template's changes to it ([#541](https://github.com/NCodeGroup/project-template/issues/541), [ADR-0047](template/docs/decisions/project-template/0047-codeql-yml-runs-like-ci-yml-and-steps-aside-for-a-repositorys-own-codeql-workflow.md)).
- `Adopt-Project.ps1` and `.template/Update-Project.ps1` leave `.github/workflows/codeql.yml` out of a repository whose own workflow already runs CodeQL on `pull_request`, as `tools/Set-RepositoryBaseline.ps1` counts one, and say so, since the two would analyze each commit twice under the same categories; the adoption asks to reconcile no such workflow with `ci.yml`. `tools/Get-AdoptionChecklist.ps1`'s row 2.3 counts any workflow that runs CodeQL on `pull_request`, as `tools/Set-RepositoryBaseline.ps1` does, and ADR-0047, which amends ADR-0044, and `docs/adopt.md` say so ([#541](https://github.com/NCodeGroup/project-template/issues/541), [ADR-0047](template/docs/decisions/project-template/0047-codeql-yml-runs-like-ci-yml-and-steps-aside-for-a-repositorys-own-codeql-workflow.md)).
- The `code-review.yml` a GitHub project with NCode Review gets, and this repository's own, no longer carry ADR-0009's commented exception for NCode Review v1.7.0, which the pin needed while v1.7.0 was under three days old; the pin stays v1.7.0. `code-review.yml` is the project's own, so an update shows the change to copy ([#543](https://github.com/NCodeGroup/project-template/issues/543), [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)).

## [0.124.0] - 2026-11-28

### Changed

- Each document, decision record and rule file a project gets keeps only its GitHub text: the `git_host` conditions are gone from `SECURITY.md`, `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md`, `GOVERNANCE.md`, `ROADMAP.md`, `README.md`, `AGENTS.md`, the `docs/` pages, `.github/instructions/project-template.instructions.md`, `build/ProjectTemplate.props` and decision records 0005, 0006, 0016, 0019, 0020, 0022, 0023, 0031, 0037, 0136 and 0150. A project on GitHub gets the same text as before ([#531](https://github.com/NCodeGroup/project-template/issues/531), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).
- `code_review` is asked of every new project. `.template/Update-Project.ps1`, `.template/Get-TemplateUpdate.ps1`, `Adopt-Project.ps1` and `tools/Get-AdoptionChecklist.ps1` read the template's address as a GitHub one: Copier's `gl:` shorthand is no longer expanded, and only a github.com SSH address becomes its `https://` address. `New-Project.ps1` and `Adopt-Project.ps1` no longer answer `git_host`; both still refuse a `-Data` `git_host` other than `github` ([#531](https://github.com/NCodeGroup/project-template/issues/531), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

### Removed

- The `git_host` question: `copier.yml` no longer asks where the repository is hosted, and an update drops `git_host: github` from `.copier-answers.yml`. `.gitlab-ci.yml`, ADR-0029 ("GitLab projects audit their dependencies in CI", which ADR-0040 supersedes) and the `.gitlab-ci.yml` packing warning of `.template/Update-Project.ps1` are gone, and so are the GitLab mentions in `.github/actions/install-dotnet/action.yml`, `build/Install-Dotnet.ps1`, `build/Get-TestRuntimes.ps1`, `build/Test-DotnetSupport.ps1` and `.template/install-nvs.sh`. No project made from the template answered `gitlab` ([#531](https://github.com/NCodeGroup/project-template/issues/531), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

## [0.123.0] - 2026-11-28

### Added

- ADR-0045 records how `New-Project.ps1` applies NCodeGroup/.github ADR-1001, the organization's rule for repository names: `-CreateRemote` checks the destination folder's name, which names the repository, against the `stack` answer, and refuses a name that doesn't fit rather than warning about it once the repository exists ([#546](https://github.com/NCodeGroup/project-template/issues/546), [ADR-0045](template/docs/decisions/project-template/0045-new-project-names-a-repository-by-ncodegroups-rule-and-refuses-a-name-that-doesnt-fit.md)).

### Changed

- **Breaking:** `New-Project.ps1 -CreateRemote` checks the repository's name, the destination folder's, before `gh repo create`: a .NET project's is its root namespace in PascalCase segments joined by `.`, without a leading `NCode.`, such as `Buffers` or `Collections.Providers`, and every other project's is lowercase kebab case, such as `qso-viewer`. A name that doesn't fit stops the script with an error that names the one that fits; it deletes the files Copier wrote and creates nothing on GitHub, and with `stack` in `-Data` it stops before Copier asks anything. Name the folder `-Path` points to by that rule. The script's help, the README's Create a Project and `docs/adopt.md` say so, and the `Adopt-Project.ps1` examples use `C:\src\Buffers` ([#546](https://github.com/NCodeGroup/project-template/issues/546), [ADR-0045](template/docs/decisions/project-template/0045-new-project-names-a-repository-by-ncodegroups-rule-and-refuses-a-name-that-doesnt-fit.md)).

## [0.122.0] - 2026-11-28

### Added

- Every GitHub project gets a project-owned `.github/workflows/codeql.yml`, which runs CodeQL on each push to `main`, every pull request, a fork's too, the merge queue and weekly, with the `security-extended` queries for `actions` and, from the tracked files, `c-cpp`, `csharp`, `java-kotlin`, `javascript-typescript`, `python`, `ruby` and `rust`. CodeQL's default setup analyzes no pull request from a fork, so the code-scanning rule held every fork's pull request. An update adds the file and prints a note: run `tools/Set-RepositoryBaseline.ps1` once the update merges, since GitHub refuses the workflow's results while the default setup is on ([#537](https://github.com/NCodeGroup/project-template/issues/537), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- ADR-0044 records how a fork's pull request merges with no bypass in a one-writer repository: CodeQL runs in the project's workflow, and the fork's author, not the maintainer, brings its branch up to date, since approval of the last push leaves a maintainer's update waiting for a second writer ([#537](https://github.com/NCodeGroup/project-template/issues/537), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).

### Changed

- `tools/Set-RepositoryBaseline.ps1` counts a workflow on the default branch that runs CodeQL on `pull_request` as CodeQL's setup: the ruleset it creates or rewrites gets the code-scanning rule whatever the default setup says, and it turns CodeQL's default setup off, before the ruleset write, where a refusal fails the repository with nothing changed, and on a run that leaves the ruleset alone as a reported setting. `-RequireChecks auto` leaves out the workflow's `CodeQL languages` job ([#537](https://github.com/NCodeGroup/project-template/issues/537), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- `tools/Get-AdoptionChecklist.ps1`'s row 2.3 is done where `.github/workflows/codeql.yml` runs CodeQL and the default setup is off, and `docs/adopt.md` says so ([#537](https://github.com/NCodeGroup/project-template/issues/537)).
- `CONTRIBUTING.md` and `/address-feedback` say a fork's author brings its pull request up to date, never a maintainer, whose update approval of the last push would leave waiting for a second writer ([#537](https://github.com/NCodeGroup/project-template/issues/537), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- `tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy` names each organization code security configuration that enables CodeQL's default setup without allowing advanced setup, which refuses the turn-off of default setup that `codeql.yml`'s results need, and says what an owner sets ([#537](https://github.com/NCodeGroup/project-template/issues/537), [ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).

## [0.121.1] - 2026-11-28

### Changed

- A GitHub project's community files point to the organization's `.github` repository, whose `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md` and `GOVERNANCE.md` are the defaults for the organization's repositories that have none of their own: `CONTRIBUTING.md` says the project's own files take precedence over those defaults, `CODE_OF_CONDUCT.md`, when no `conduct_contact` is answered, sends a report about behavior elsewhere in the organization to that repository's private form, and `GOVERNANCE.md`'s Continuity section says the organization's owners can administer the repository. An existing project's copies are project-owned, so an update doesn't change them.

## [0.121.0] - 2026-11-27

### Added

- ADR-0043 records that NCode Review reviews a fork's ready pull request and never approves it: `code-review.yml` passes NCodeGroup/code-review's `review-forks: true`, so a pull request from a fork is reviewed once it isn't a draft and records its outcomes when it closes, while a maintainer approves it. It amends ADR-0019 and ADR-0022 ([#540](https://github.com/NCodeGroup/project-template/issues/540), [ADR-0043](template/docs/decisions/project-template/0043-ncode-review-reviews-a-forks-ready-pull-request-and-never-approves-it.md)).

### Changed

- `.github/workflows/code-review.yml`, the one a GitHub project with NCode Review gets and this repository's own, pins NCodeGroup/code-review v1.7.0, by ADR-0009's commented exception until 2026-11-30, and passes `review-forks: true` to both NCode Review steps: a pull request from a fork is reviewed when it opens or reopens as ready for review, when it's marked ready and on a writer's `/review`, never as a draft when it opens and never as an approval, and its closing records its outcomes. The file is the project's own: to turn fork reviews on, take the change from the update's listing of the template's changes to it, or pin v1.7.0 or later in both NCode Review steps, add `review-forks: true` to both, replace the `review` job's `if:` line `github.event.pull_request.head.repo.full_name == github.repository &&` with `(github.event.pull_request.head.repo.full_name == github.repository || !github.event.pull_request.draft) &&`, and drop `&& github.event.pull_request.head.repo.full_name == github.repository` from the `outcomes` job's `if:` ([#540](https://github.com/NCodeGroup/project-template/issues/540), [ADR-0043](template/docs/decisions/project-template/0043-ncode-review-reviews-a-forks-ready-pull-request-and-never-approves-it.md)).
- `CONTRIBUTING.md`, in a GitHub project with NCode Review, says NCode Review reviews a pull request from a fork once it is marked ready and never approves it, so a maintainer approves it ([#540](https://github.com/NCodeGroup/project-template/issues/540)).

## [0.120.0] - 2026-11-27

### Added

- ADR-0042 records how work is planned: an epic, an issue of type Epic, is split into stories of type Feature, Bug or Task, one plan each, whose parent and "blocked by" links record their place and order and whose plan steps stay in `PLAN.md`; a story is planned once it meets the Definition of Ready; work flows through Backlog, Ready, In progress, In review and Done with at most two stories in progress and no sprints; and issue forms come from NCodeGroup's `.github` repository, so the template ships no `.github/ISSUE_TEMPLATE/` and no answer that adds one, a test checks that it stays so, and no project falls back to labels for issue types. It amends ADR-0007. `.github/instructions/project-template.instructions.md` has a Backlog section with its rules, among them the REST forms for sub-issues and "blocked by" links, which take an issue's `id`, and editing an issue body through JSON and a file. A new project's `docs/designs/_template.md` and `ROADMAP.md` link epics instead of listing stories ([#522](https://github.com/NCodeGroup/project-template/issues/522), [#523](https://github.com/NCodeGroup/project-template/issues/523), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).
- `/decompose-issue #<epic>`, in Claude Code, Copilot Chat and Copilot CLI, splits an epic, or an issue too large for one plan, into stories that meet the Definition of Ready: it files a `Record decisions` story first when they need decisions no record makes, asks before it files anything, files each story with its type, as a sub-issue of the epic, with its "blocked by" links, through GitHub's REST API, narrows or links the open follow-up issues they cover, and names the `/run-issues epic:#<epic>` run that takes them ([#524](https://github.com/NCodeGroup/project-template/issues/524), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).
- `tools/kanban-board.mjs` creates or adopts a GitHub Project with the Status columns Backlog, Ready, In progress, In review and Done, links it to a repository, sets its description to the work-in-progress limit, two by default, lists the built-in workflows to turn on, and says so when the `gh` token lacks the `project` scope. A project's Landing section takes a `board: <owner>/<number>` line, `none` by default, which `.template/Get-PlanState.ps1` prints on its `landing` line; with it, `/triage-issues` moves a ready story to Ready, a plan snapshot moves its issues to In progress and `/ship-plan` moves them to In review when it opens the pull request. `AGENTS.md` is the project's own: add the line by hand ([#526](https://github.com/NCodeGroup/project-template/issues/526), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).

### Changed

- `/triage-issues` judges readiness by the Definition of Ready, names the open issue that blocks a story, takes the kind of plan from the issue's type before its labels, names `/decompose-issue` for an epic or a large issue, takes `epic:#<number>` for an epic's open stories in the order their "blocked by" links give, and reports a "Part of" line without its parent link, a "Depends on" line without its "blocked by" link, and an open epic whose stories are all closed. `/plan-issue` refuses an epic and asks before planning an issue an open issue blocks, unless the request names that blocker too. `/run-issues` leaves out an entry an open issue outside the run blocks, and plans one an earlier entry blocks only once that entry has landed. `/ship-plan` files a story's follow-ups as sub-issues of its epic, typed Bug or Task, and says when a merge closes an epic's last open story, with the command to close it and a prompt for its retrospective ([#525](https://github.com/NCodeGroup/project-template/issues/525), [ADR-0042](template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md)).
- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1 -Scenario blocked-board` runs `/run-issues #1 #2 #3 #5 wait:0` on a fixture where `#2` is blocked by `#1`, an entry ahead of it, `#3` by `#4`, an open issue outside the run, and the read of `#5`'s blocked-by links fails, with the board `fixture/7`, and checks that the run leaves `#3` and `#5` out, plans none of `#2`, `#3` and `#5` and moves `#1` on the board to In progress, then to In review; `tests/e2e/gh.ps1` serves issue types, parents, sub-issues, blocked-by links and the Projects API's fields, items and Status moves for it, fails the blocked-by read of an issue whose entry has `blocked_by_fails: true`, and CI sets up the scenario's fixture. ([#525](https://github.com/NCodeGroup/project-template/issues/525), [#526](https://github.com/NCodeGroup/project-template/issues/526))

## [0.119.0] - 2026-11-27

### Changed

- `New-Project.ps1` creates projects on GitHub only, as ADR-0040 records: it refuses a `-Data` `git_host` other than `github`, such as `-Data @{ git_host = 'gitlab' }`, before Copier runs, and answers `git_host` `github` itself when `-Data` doesn't, so Copier doesn't ask where the repository is hosted; `-CreateRemote` always runs `gh repo create`, then `tools/Set-RepositoryBaseline.ps1`. `-Visibility internal` stays, for a GitHub organization under an enterprise account ([#529](https://github.com/NCodeGroup/project-template/issues/529), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).
- `Adopt-Project.ps1` adopts only GitHub repositories: it refuses a repository whose `origin` remote isn't on github.com, naming the remote without its user name or token, and a `-Data` `git_host` other than `github`, and answers `git_host` `github` for every repository it adopts; a repository without an `origin` remote is adopted as before. Each refusal says the template is for NCodeGroup's GitHub repositories only ([#529](https://github.com/NCodeGroup/project-template/issues/529), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).
- The plan workflow is GitHub-only: the commands, prompts, skills and agents a project gets call `gh` alone, with no `glab` command, GitLab branch or merge request alternative, and `.template/Get-PlanState.ps1` reads pull requests, branch protection, issues and releases through `gh` alone, prints `host: other` for an `origin` that isn't on github.com, and reads a plan's `Pull request:` line only as `#<number>`. The protected paths still name the `.gitlab` folder and `.gitlab-ci.yml`, which an agent still never changes on a bot's finding ([#530](https://github.com/NCodeGroup/project-template/issues/530), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

### Removed

- `tools/Set-GitLabBaseline.ps1`, which protected a GitLab project, and the GitLab branch of `tools/Get-AdoptionChecklist.ps1`: `docs/adopt.md` and its checklist no longer have step 2.5, On GitLab ([#529](https://github.com/NCodeGroup/project-template/issues/529), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

## [0.118.1] - 2026-11-27

### Changed

- The `code-review.yml` a GitHub project with NCode Review gets, and this repository's own, no longer carry ADR-0009's commented exception for NCode Review v1.6.0, which the pin needed while v1.6.0 was under three days old; the pin stays v1.6.0. `code-review.yml` is the project's own, so an update shows the change to copy ([#535](https://github.com/NCodeGroup/project-template/issues/535), [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)).

## [0.118.0] - 2026-11-27

### Added

- ADR-0041 records that NCode Review reviews and approves Dependabot's pull requests: `code-review.yml` reviews a pull request Dependabot opens from the repository when it opens and after each push Dependabot makes to it, and no other bot's, and the minor or patch NCode Review pin bump that `code-review-auto-merge.yml` turns auto-merge on for then merges with no person's action where NCode Review's approver is set up. It amends ADR-0006, ADR-0020, ADR-0022 and ADR-0036 ([#519](https://github.com/NCodeGroup/project-template/issues/519), [ADR-0041](template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md)).

### Changed

- `.github/workflows/code-review.yml` also runs on `synchronize`, and reviews a pull request Dependabot opened from the repository when it opens and whenever Dependabot pushes to it, such as a rebase, so a clean review's approval follows Dependabot's latest commit and Dependabot's pull requests no longer wait for a maintainer's `/review` or approval where the ruleset requires one; another bot's pull request and a push by anyone but Dependabot still start no review. The file is the project's own: take the change from the update's listing of the template's changes to it ([#519](https://github.com/NCodeGroup/project-template/issues/519), [ADR-0041](template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md)).
- `.github/instructions/project-template.instructions.md` says a Dependabot pull request adds no changelog entry, since Dependabot can't write one and its updates ship with the next release, so a review asks for none, and, with NCode Review, that NCode Review reviews and approves Dependabot's pull requests; `CONTRIBUTING.md`, `GOVERNANCE.md`, the header of `.github/workflows/code-review-auto-merge.yml` and ADR-0020's Code-Review row say a maintainer approves only another bot's pull request ([#519](https://github.com/NCodeGroup/project-template/issues/519)).

## [0.117.2] - 2026-11-27

### Changed

- The `code-review.yml` a GitHub project with NCode Review gets, and this repository's own, pin `NCodeGroup/code-review` to the full commit SHA of v1.6.0 in both jobs, with the tag in a comment (they pinned v1.5.0). With v1.5.1's fix, reviewers see the decision records in `docs/decisions/project-template/` under ids such as `project-template ADR-0150`. With v1.6.0's learned guidance, reviewers leave template-owned and Copier-generated files to the template and check `.copier-answers.yml` and `AGENTS.md` before they call an edit a template-ownership violation. The action's inputs are unchanged, so a project's own `code-review.yml` needs only the new pin, which Dependabot's `ncode-review` group proposes. v1.6.0 is pinned before it is three days old by [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)'s commented exception, which goes once 2026-11-30 has passed.

## [0.117.1] - 2026-11-27

### Changed

- ADR-0040 records that the template serves NCodeGroup's repositories on GitHub only: it supports no other host, a GitLab template, if one is ever needed, is a separate template there, and the stories of [#527](https://github.com/NCodeGroup/project-template/issues/527) remove GitLab support without a deprecation phase, since every project made from the template answers `git_host: github`. It supersedes record 0029, which only a GitLab project gets, and amends ADR-0005, ADR-0007, ADR-0008, ADR-0009, ADR-0013, ADR-0014, ADR-0016, ADR-0023 and ADR-0026 and, where a project has them, records 0027, 0135, 0150, 0154, 0200 and 0201, whose GitLab passages don't apply; their status lines and index rows name it. `README.md`, `USAGE.md`, `AGENTS.md` and `CONTRIBUTING.md` say the template is for NCodeGroup's repositories on GitHub ([#528](https://github.com/NCodeGroup/project-template/issues/528), [ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).

### Fixed

- Each amendment between the template's decision records shows on both sides: the status lines of ADR-0014, ADR-0016 and, in a .NET library, record 0135 name every record that amends them, each record's index row names the same records as its status line, and the rows of 0022, 0034 and 0138 name the records they amend; `tests/Test-Template.ps1` checks it, and each supersession, in every rendered project ([#528](https://github.com/NCodeGroup/project-template/issues/528)).

## [0.117.0] - 2026-11-27

### Added

- `tools/Set-RepositoryBaseline.ps1` sets the repository's fork pull request workflow approval policy to `first_time_contributors_new_to_github`, so established GitHub contributors can get workflow feedback without waiting for approval; `-OrganizationPolicy` sets the organization default to the same policy. Both preserve the stricter `all_external_contributors` policy, which projects with self-hosted runners or secret-bearing `pull_request` workflows must retain; the automation does not inspect for those risks, and prints a notice saying so wherever it raises, or with `-WhatIf` would raise, a policy ([#518](https://github.com/NCodeGroup/project-template/issues/518), [ADR-0039](template/docs/decisions/project-template/0039-fork-pull-request-workflows-run-for-established-contributors.md)).

## [0.116.0] - 2026-11-27

### Added

- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` print the one-line change to `- release: tag+release` for a .NET library on GitHub whose `AGENTS.md` Landing section says `release: none` or `tag`, or has no release line, so a library learns why merging a release publishes nothing: the note says that `tag-release.yml` then tags and publishes each release as its pull request merges and starts `publish.yml`, or the library's own publishing workflow, that the first run publishes nothing while the changelog's newest section is already tagged and released, that `SECURITY.md` can then say how to verify a release tag, and that `./.template/Publish-Release.ps1 -Policy` confirms the setting, and it gives the `## [Unreleased]` → `### Changed` entry that records the change, as ADR-0032 item 2 asks. The update prints it also when the project is already up to date, and neither changes `AGENTS.md`; a library without `tag-release.yml`, or whose own publishing workflow has no `workflow_dispatch` trigger or doesn't exist, gets no such note ([#516](https://github.com/NCodeGroup/project-template/issues/516)).

### Changed

- `.github/instructions/project-template.instructions.md` gives every .NET library on GitHub the same release conventions: `publish.yml` publishes the packages from a GitHub release through trusted publishing once a maintainer approves the `nuget` environment, `tag-release.yml` tags and publishes each release as its pull request merges under `release: tag+release` and starts `publish.yml`, and `raise-baseline.yml` raises `PackageValidationBaselineVersion` after each stable release, so no plan raises it; a library whose own workflow publishes its packages gets that workflow in place of `publish.yml`, and no trusted publishing or baseline text ([#516](https://github.com/NCodeGroup/project-template/issues/516)).

## [0.115.4] - 2026-11-27

### Fixed

- Python, Node.js, PowerShell and other projects no longer get ADR-0155, the .NET record on LTS releases, which their decision index never lists: `copier.yml` excludes it as it does every .NET record ([#514](https://github.com/NCodeGroup/project-template/issues/514), [ADR-0155](template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md)).

## [0.115.3] - 2026-11-27

### Changed

- ADR-0020 records the Scorecard v5.7.0 runs on NCodeGroup/Buffers, NCodeGroup/PropertyBag and NCodeGroup/code-review, each with one writer and NCode Review's approver, and its Branch-Protection rows and consequences say the ruleset scores 8 where the approver is set up, with one writer too, and 4 with one writer and no approver, instead of about 8 only once a second person has write access; ADR-0035 gives Branch-Protection the same score, and ADR-0037 and `docs/adopt.md` no longer wait on the re-run ([#437](https://github.com/NCodeGroup/project-template/issues/437), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja)).
- `/best-practices` reports Branch-Protection's `required approving review count is 1` and `codeowners review is not required` warnings at 8 as expected, with the Needs-a-person text of ADR-0020's Branch-Protection row, for a ruleset that has what ADR-0022, ADR-0034 and ADR-0036 expect, instead of saying the Scorecard run may predate the change, and never recommends requiring two approvals with one writer ([#437](https://github.com/NCodeGroup/project-template/issues/437)).

## [0.115.2] - 2026-11-27

### Added

- ADR-0156 makes spans and memory the way .NET code passes bytes, with `byte[]` only at a call to an API that takes or returns nothing else, in a type a framework binds that needs one and in tests, and keeps every buffer that may hold a secret pinned on the Pinned Object Heap, pooled, owned by one disposable and zeroed with `CryptographicOperations.ZeroMemory` on dispose, through NCode.Buffers in a project that handles secrets. The Memory and Performance section of `.github/instructions/csharp.instructions.md` says the same ([ADR-0156](template/docs/decisions/project-template/0156-byte-arrays-are-the-exception-and-secrets-live-in-pinned-pooled-buffers.md)).

### Changed

- ADR-0112 is amended by ADR-0156: a buffer that may hold a secret, a transient one too, comes from a pool of pinned arrays and is zeroed on dispose, not from `ArrayPool<byte>.Shared` returned with `clearArray: true` ([ADR-0156](template/docs/decisions/project-template/0156-byte-arrays-are-the-exception-and-secrets-live-in-pinned-pooled-buffers.md)).

## [0.115.1] - 2026-11-26

### Fixed

- `build/Get-TestRuntimes.ps1` parses only the JSON MSBuild prints on stdout, so an evaluation warning on stderr that holds a brace, such as MSB4011 naming a path with one, no longer fails CI's runtime lookup with a JSON parse error that names no project; when MSBuild prints no JSON, the error names the project ([#510](https://github.com/NCodeGroup/project-template/issues/510)).

- A .NET library whose own workflows publish its packages, which its `nuget_publisher` answer names, has them started by `.template/Publish-Release.ps1` after `tag-release.yml` publishes a release, through `workflow_dispatch` on the release's tag, with the tag as the `tag` input when the workflow declares one, instead of a start of `publish.yml`, which such a library doesn't have, so its release reached no package registry and nothing said so. The run fails after publishing the release for such a workflow without `workflow_dispatch`, naming the trigger, or for one the answer names that doesn't exist, naming the answer, and `.template/Update-Project.ps1` and `Adopt-Project.ps1`, with `release: tag+release`, name each one. The `AGENTS.md` Landing section and ADR-0016 a project gets name that workflow instead of `publish.yml`, and ADR-0137 records the start; `AGENTS.md` is project-owned, so the update shows the change ([#508](https://github.com/NCodeGroup/project-template/issues/508)).

- `.template/Update-Project.ps1` gives a library from before v0.63.0 whose `license` answer is blank the license its `package_license` answer still holds, says so and updates, instead of stopping until `-Data @{ license = '<SPDX expression>' }` gives one; a `license` in `-Data` still wins, and a library with neither still stops ([#507](https://github.com/NCodeGroup/project-template/issues/507)).

- The warning `.template/Update-Project.ps1` and `Adopt-Project.ps1` print for a `publish.yml` without a `workflow_dispatch` trigger recognizes the trigger in a flow sequence, such as `on: [release, workflow_dispatch]`, as `.template/Publish-Release.ps1` does, instead of warning about a trigger the workflow has ([#508](https://github.com/NCodeGroup/project-template/issues/508)).

## [0.115.0] - 2026-11-26

### Added

- .NET code targets only LTS releases Microsoft supports, and only the files that pin a .NET version name one ([ADR-0155](template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md)). `build/Test-DotnetSupport.ps1` reads Microsoft's release metadata and fails when the SDK `global.json` pins, or a target framework of a project in the root solutions, is a Standard Term Support release, past its end of support or not listed, and warns for an LTS in its last months of support. CI runs it after installing .NET, in `.github/workflows/ci.yml` and `.gitlab-ci.yml`; `-WarnOnly` turns its failures into warnings. `.template/Test-FileHeaders.ps1` skips it like the other build scripts the template owns.

### Changed

- **Breaking:** A target framework on a Standard Term Support release, an odd-numbered major, fails the build with `PT0155` (`build/ProjectTemplate.props`). Target an LTS release, or set `<ProjectTemplateLtsCheck>false</ProjectTemplateLtsCheck>` in `Directory.Build.props` until the project migrates with `/plan-migration` ([ADR-0155](template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md)).
- **Breaking:** CI fails when the SDK or a target framework is a Standard Term Support release or past its end of support, as a project still on an LTS whose support has ended finds on its first run. Move to the current LTS with `/plan-migration`, or add `-WarnOnly` to the `build/Test-DotnetSupport.ps1` step of `.github/workflows/ci.yml` or `.gitlab-ci.yml` until it has ([ADR-0155](template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md)).
- Decision records, docs, instruction files and script help name a .NET release by its role, not its number: ADR-0008, ADR-0120, ADR-0148, ADR-0149, `docs/api-compatibility.md`, the .NET instruction files and the help of `build/Get-TestRuntimes.ps1` and `build/Install-Dotnet.ps1`. The .NET instructions say which releases a project targets and how it opts out, and `tests/Test-DotnetVersionProse.ps1` fails a Markdown file of the template, or a full-line comment in one of its scripts, workflows or project files, that names a .NET version ([ADR-0155](template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md)).

## [0.114.1] - 2026-11-25

### Fixed

- `New-Project.ps1` and `Adopt-Project.ps1`, given a local clone of the template as `-Template`, such as `.`, record the clone's `origin` remote as the template's address, `_src_path` in `.copier-answers.yml`, leaving out a user name or token and recording an SSH address on github.com or gitlab.com as its `https://` address, instead of the clone's folder, which no other PC has, so the project updates from any PC; a clone without an `origin` address keeps the folder, with a warning ([#505](https://github.com/NCodeGroup/project-template/issues/505)).
- `.template/Update-Project.ps1` moves a project whose `_src_path` is a folder that isn't on this PC to the template's address, the `origin` remote of `-TemplateClone` when that is an address, recorded the same way, else `https://github.com/NCodeGroup/project-template.git`, says so and commits the change with the update, instead of failing with a message about read access, or with Copier's `Local template must be a directory.` under `-TemplateClone`. A project whose own script is older updates with `.\.template\Update-Project.ps1 -TemplateClone <a clone of the template>`, which hands the update over to this version. `tests/Test-UpdateTemplateAddress.ps1` checks both moves ([#505](https://github.com/NCodeGroup/project-template/issues/505)).
- `.template/Get-TemplateUpdate.ps1`, the weekly update notice, and row 7.1 of `tools/Get-AdoptionChecklist.ps1` read the template at `https://github.com/NCodeGroup/project-template.git` when `_src_path` is a folder that isn't there, so such a project gets its update issue ([#505](https://github.com/NCodeGroup/project-template/issues/505)).
- `.template/Update-Project.ps1` writes its move of `_src_path`, from the old `polewskm/project-template` address or from a folder that isn't on this PC, after it hands the update over to a later version's script and after every check that can stop the update, so the later script no longer stops with `has uncommitted changes` and a stopped update leaves `.copier-answers.yml` as it was ([#505](https://github.com/NCodeGroup/project-template/issues/505)).
- `/plan-template-update` reads the template's address in `_src_path` as the update notice does, `gh:` and `gl:` shorthands, the old `polewskm/project-template` address and a folder that isn't on this PC included, and passes `-TemplateClone` to its trial run and its update step, so a project whose `_src_path` names a folder that isn't on this PC can plan its update ([#505](https://github.com/NCodeGroup/project-template/issues/505)).

## [0.114.0] - 2026-11-25

### Added

- Every script the template owns starts with the template's copyright line, `# Copyright (c) 2026 Marcin Polewski`, and `# SPDX-License-Identifier: MIT`, right after any `#!` or `# shellcheck` line: the `.ps1` and `.sh` files in `.template/`, the `build/*.ps1` scripts, `.claude/hooks/*.sh` and `.githooks/pre-push`. Updates replace these files, so a project couldn't add the lines to them, and the OpenSSF Best Practices gold criteria `copyright_per_file` and `license_per_file` stayed Unmet. `docs/best-practices-criteria.md` and a new project's `CONTRIBUTING.md` say the template's scripts carry the template's lines; `.template/Test-FileHeaders.ps1` still checks only the project's own files, for the project's lines. `tests/Test-FileHeaders.ps1` fails a template-owned script without them ([#503](https://github.com/NCodeGroup/project-template/issues/503), [ADR-0038](template/docs/decisions/project-template/0038-the-templates-scripts-carry-the-templates-copyright-and-license.md)).

### Changed

- The `UnitTestBase` sample in `.github/instructions/csharp-tests.instructions.md` follows `csharp.instructions.md`: it keeps its `MockRepository` in a private get-only property, `Mocks`, and `CreateStrictMock`, `CreateLooseMock` and `CreatePartialMock` take `params IEnumerable<object> args`, which `[.. args]` buffers into the array Moq takes. A project that copied the sample updates its own copy by hand ([#502](https://github.com/NCodeGroup/project-template/issues/502)).

### Removed

- The ADR-0009 exceptions that pinned NCode Review v1.5.0 and `ossf/scorecard-action` v2.6.0 before they were three days old, since both have aged: the sentence in the header of `.github/workflows/code-review.yml`, in the template's copy and this repository's own ([#475](https://github.com/NCodeGroup/project-template/issues/475), [#485](https://github.com/NCodeGroup/project-template/issues/485)), and the comment above the `Run Scorecard` step of `.github/workflows/scorecard.yml`, whose pin stays v2.6.0 ([#481](https://github.com/NCodeGroup/project-template/issues/481)). `code-review.yml` is the project's own, so an update shows the change to copy. `.template/Update-Project.ps1`'s note on an NCode Review setup without the approver says to pin v1.5.0 or later without the cooldown's dates ([#475](https://github.com/NCodeGroup/project-template/issues/475)).

## [0.113.4] - 2026-11-24

### Fixed

- `.template/Update-Project.ps1` keeps an action pin of a template-owned file, a `uses: <action>@<sha> # <version>` line, that the project moved past the target version's pin of the same action in that file, such as a Dependabot bump of `github/codeql-action/upload-sarif` in `.github/workflows/scorecard.yml` that the template hasn't made yet, instead of putting back the template's older pin, and lists it under a new "Kept" heading with both versions instead of under "Local edits discarded"; a pin the target moves as far or further still replaces the project's. ([#495](https://github.com/NCodeGroup/project-template/issues/495))
- `docs/best-practices-criteria.md`'s `installation_development_quick` row says `CONTRIBUTING.md` names the commands that set up a clone, not the one command, so a project whose clone needs more than one, such as `dotnet tool restore` beside `git config core.hooksPath .githooks`, can make the statement. ([#494](https://github.com/NCodeGroup/project-template/issues/494))

## [0.113.3] - 2026-11-24

### Changed

- .NET projects that use xUnit v3 reference `xunit.v3.mtp-off`, with `xunit.runner.visualstudio` and `Microsoft.NET.Test.Sdk`, as `dotnet new xunit3 --test-runner vstest` writes them: `.github/instructions/csharp-tests.instructions.md` and `.github/instructions/project-template.instructions.md` say so, and why. `build/dod.ps1` runs `dotnet test` in VSTest mode, which the .NET 10 SDK refuses for a project on Microsoft.Testing.Platform, the default of `xunit.v3` from 4.0 on. `tests/Test-TemplateDotnet.ps1` runs such a project in `build/dod.ps1` beside an xUnit v2 one ([#499](https://github.com/NCodeGroup/project-template/issues/499)).

### Fixed

- `build/dod.ps1` and `build/Update-PublicApi.ps1` skip only the build-output and `.claude` folders below the repository root they run in, matching each path relative to that root, so from a plan's worktree, `.claude/worktrees/<name>/`, `dod.ps1` finds the `*.Tests` projects and runs the Coverage stage, and `Update-PublicApi.ps1` records each packable project's API, instead of skipping every project. `tests/Test-WorktreeBuildScripts.ps1` checks both, offline ([#498](https://github.com/NCodeGroup/project-template/issues/498)).

- `.template/Update-Project.ps1`'s library release checks, and the same checks and the project scans of `tools/adopt/`, skip the build-output, `.git` and `.claude` folders below the folder they scan, matching each path relative to it: a clone below a folder named `bin`, `obj` or `artifacts` has its projects read, and the main checkout's checks don't read the copies in a plan's worktrees ([#498](https://github.com/NCodeGroup/project-template/issues/498)).

- `build/Update-Baseline.ps1` and `.template/Test-ReproducibleBuild.ps1` skip the `.claude` folder below the repository root, so run from the main checkout, `Update-Baseline.ps1` doesn't raise the baseline in the copies of the project files in a plan's worktrees and `Test-ReproducibleBuild.ps1` doesn't delete those worktrees' `bin` and `obj` folders. `Test-ReproducibleBuild.ps1` builds its folders to skip as a list, not as one string, so it also leaves the `bin` and `obj` folders under `artifacts`, `node_modules` and `.git` in place ([#498](https://github.com/NCodeGroup/project-template/issues/498)).

- An xUnit v3 test project builds under the template's banned APIs: the `.editorconfig` a .NET project gets turns RS0030 off in the entry point xunit.v3 generates into `obj/`, `XunitAutoGeneratedEntryPoint.cs`, which blocks on the test run's task, and for no other file. `.editorconfig` is merged, so an update brings the section into a project's copy ([#499](https://github.com/NCodeGroup/project-template/issues/499)).

## [0.113.2] - 2026-11-24

### Changed

- No change for projects made from the template. `tests/Test-TemplateDotnet.ps1` runs `dotnet csharpier check .` on a fresh render of its `dotnet` and `dotnet-library-apache` cases before anything formats them, so a file the template renders in a form CSharpier rejects fails the template's tests; `-FormatOnly` runs only that check, after the offline installer checks ([#496](https://github.com/NCodeGroup/project-template/issues/496)).

### Fixed

- A new .NET project with `csharp_format` passes its own `build/dod.ps1` at the Format stage with no edit: the template renders `Directory.Build.props` and `Directory.Packages.props` in the form CSharpier 1.4.0 prints them, with no blank line after `<Project>` or before `</Project>` and the empty `<PropertyGroup></PropertyGroup>` and `<ItemGroup></ItemGroup>` each on one line, so `dotnet csharpier check .` no longer fails on both files. `Directory.Packages.props` is merged, so an update brings the change into a project's copy; a project that added its own `PackageVersion` items to that empty `<ItemGroup>` gets a conflict there, which it resolves by keeping its items in that `<ItemGroup>`. `Directory.Build.props` is the project's own, so an update shows the template's change to it to copy into the project's file ([#496](https://github.com/NCodeGroup/project-template/issues/496)).

## [0.113.1] - 2026-11-23

### Fixed

- A .NET library's `release-provenance.yml` and `raise-baseline.yml`, and the `publish.yml` a new library gets, accept a release tag only when the whole tag is a lowercase `v` and a version in ASCII digits, such as `v1.2.3` or `v1.2.3-rc.1`, and `release-provenance.yml` a run id only of ASCII digits: their checks match with `[0-9]`, `\z` and the case-sensitive `-cmatch` and `-cnotmatch`, so a tag with other Unicode digits, a final line break, a capital `V` or a character such as the Kelvin sign, which case folding turns into `k`, no longer passes. `publish.yml` is the project's own, so an update shows the template's change to it to copy into the project's file ([#492](https://github.com/NCodeGroup/project-template/issues/492)).
- The template's scripts take a version from a tag, a changelog heading, a pull request's `Release:` line, an `<AssemblyVersion>` or the `-Version` of a library's `build/Update-Baseline.ps1` only when it is written in ASCII digits, and from a tag or `-Version` only when the version ends it: `.template/Publish-Release.ps1`, `.template/Update-Project.ps1`, `.template/Get-PlanState.ps1`, `.template/Get-TemplateUpdate.ps1`, `build/Update-Baseline.ps1` and `Adopt-Project.ps1` match with `[0-9]` and `\z`, so a tag such as `v١.2.3` or a heading such as `## [١.2.3]` is no version to them. Such a heading stopped the update, the adoption, the plan state script and the weekly template update notice, and the Tag and publish release workflow tagged it ([#492](https://github.com/NCodeGroup/project-template/issues/492)).
- The decision index a project gets lists every table in number order, and `/best-practices`' record, which applies to every project and was numbered 0153, is ADR-0037, in the 0001–0099 range ADR-0012 gives such records: `docs/decisions/project-template/0037-best-practices-reports-scorecard-and-answers-for-the-default-branch.md`, listed after ADR-0036, which ADR-0020, ADR-0025 and ADR-0035 cite by that number. A .NET library's Libraries table lists ADR-0135, ADR-0137, ADR-0139 and ADR-0151 among the others by number. A project file that cites ADR-0153 cites ADR-0037 instead ([#489](https://github.com/NCodeGroup/project-template/issues/489), [ADR-0037](template/docs/decisions/project-template/0037-best-practices-reports-scorecard-and-answers-for-the-default-branch.md.jinja)).
- `.template/Update-Project.ps1` leaves a template-owned file out of "Local edits discarded" when the update keeps every line the project changed in it: each line the project's copy adds to the current version's file is in the target version's at least as often as in that copy, and no line it removes is there more often than in that copy, such as a Dependabot bump of an action pin that the template made too, beside changes of its own to the same workflow. Lines are matched by text and count, not position, so an added `}` or blank line, or a second copy of a `uses:` line, that the update drops still lists the file. Such a file was listed whenever the target changed any other line of it, telling the project to move an edit it hadn't lost ([#488](https://github.com/NCodeGroup/project-template/issues/488)).

## [0.113.0] - 2026-11-24

### Changed

- The `.claude/settings.json` a project gets has no `ask` rules: every Bash and PowerShell command runs without asking, one whose text mentions `.env` or `secrets/` too. An ask rule overrides the allow even in Auto mode, so the rules prompted for any command that only named those paths, such as an agent's pre-push `grep` or a commit message, in every cloud session. The `deny` rules stay: the Read tool still can't read `.env` files or the root `secrets/` folder, and both stay gitignored. An update merges the removal into a project's copy and keeps any rule the project added itself ([#491](https://github.com/NCodeGroup/project-template/pull/491)).
- This repository's own `.claude/settings.json`, which projects don't get, dropped the same rules first, so the change above is the only one a project sees ([#490](https://github.com/NCodeGroup/project-template/pull/490)).

## [0.112.2] - 2026-11-21

### Changed

- This repository's own `.github/workflows/code-review.yml` takes the template's: it pins NCode Review v1.5.0 by its full commit SHA in both jobs, under ADR-0009's commented exception until 2026-11-24, and its review job passes `approve: true` and `approver-private-key`, so once an organization owner has installed the NCode Review Approver here, stored its key in the `code-review` environment and run `tools/Set-RepositoryBaseline.ps1`, the Protect main ruleset requires the approver's approval, of the last push; until then NCode Review approves as its own app, which meets no required approval. `AGENTS.md` and `CONTRIBUTING.md` say so ([#482](https://github.com/NCodeGroup/project-template/issues/482), [ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).
- The `.github/workflows/code-review.yml` a GitHub project gets with NCode Review wraps its header paragraph and the comment above `approver-private-key` within 120 columns, as this repository's own copy does, so the two files are identical again; no word or setting changes, and an existing project's copy, which updates leave alone, keeps its lines ([#486](https://github.com/NCodeGroup/project-template/issues/486)).
- No change for projects made from the template. `tests/Test-Template.ps1` fails when this repository's own `.github/workflows/code-review.yml` and the template's differ, so a change to one copy, such as the rewrap in [#484](https://github.com/NCodeGroup/project-template/pull/484), can't land without the other ([#486](https://github.com/NCodeGroup/project-template/issues/486)).

## [0.112.1] - 2026-11-21

### Fixed

- `.template/Update-Project.ps1` names the files that reference Nerdbank.GitVersioning themselves, and says to delete that reference, only when the project's `build/ProjectTemplate.props` references it too, as a .NET library's does once `version.json` exists. A project that isn't a library (`nuget_package` false) and versions itself through a `version.json` and a Nerdbank.GitVersioning reference of its own no longer gets a note that would remove its only reference, and `Adopt-Project.ps1` no longer drops such a repository's reference ([#477](https://github.com/NCodeGroup/project-template/issues/477)).
- `docs/best-practices-badge.md`'s test-policy row, and every row of `docs/best-practices-criteria.md` that cited `CONTRIBUTING.md` by a heading or an item number, say which statement of `CONTRIBUTING.md` they cite instead. A project whose own `CONTRIBUTING.md` is laid out differently can check that its file makes each one. The badge page is the project's own, so an update shows its new row as a change to it ([#478](https://github.com/NCodeGroup/project-template/issues/478)).

## [0.112.0] - 2026-11-21

### Added

- `tools/Get-AdoptionChecklist.ps1 -Path <clone>` audits an adopted repository in one command: it runs every row of `docs/adopt.md`'s Checklist through the clone, `gh` or `glab`, and the `-WhatIf` runs of `Set-RepositoryBaseline.ps1`, `Dismiss-ScorecardAlerts.ps1` and `Set-GitLabBaseline.ps1`, prints each row as done, not done, unreadable, naming the page that shows a row no command reads, or does not apply, changes nothing, and exits 1 when a row is not done ([#471](https://github.com/NCodeGroup/project-template/issues/471)).

### Changed

- `docs/adopt.md`'s Checklist says how to run it with `tools/Get-AdoptionChecklist.ps1`, and what the checker reads for a row no script checked before, instead of naming the checker as a planned follow-up ([#471](https://github.com/NCodeGroup/project-template/issues/471)).
- A GitHub project's `.template/Get-TemplateUpdate.ps1` reads a tag as a template version only when the whole tag is an optional `v` and up to four dot-separated numbers in ASCII digits, and expands a `gh:` or `gl:` template address or moves the old `polewskm` one only when the whole answer matches, the patterns `tools/Get-AdoptionChecklist.ps1` shares: a tag with other Unicode digits no longer stops the weekly update notice with a conversion error, and one that ends in a line break is no version ([#471](https://github.com/NCodeGroup/project-template/issues/471)).

## [0.111.4] - 2026-11-21

### Changed

- `docs/adopt.md`'s NCode Review steps, 0.3 and section 5 with 5.1, link NCode Review's own runbook, [Set Up NCode Review, End to End](https://github.com/NCodeGroup/code-review/blob/main/docs/setup.md), at its once-per-organization, once-per-repository and troubleshooting sections, instead of NCodeGroup/code-review's README sections "Using it" and "Opting a repository in", so NCode Review's setup has one procedure ([#472](https://github.com/NCodeGroup/project-template/issues/472)).
- `USAGE.md`'s NCode Review paragraph sends an existing project to `.\.template\Update-Project.ps1 -Data @{ code_review = $true }`, `docs/adopt.md` section 5 and NCode Review's runbook, and names the NCode Review Approver's installation and `Enable-CodeReview.ps1`'s `-ApproverPrivateKeyPath`, which it left out, so a maintainer who follows it sets up the approval too ([#472](https://github.com/NCodeGroup/project-template/issues/472)).
- ADR-0028 records that whether a GitHub project's releases are immutable depends on the project, not the template: a project whose releases get files or attestations after they are published keeps mutable releases, as a .NET library does, whose `release-provenance.yml` attaches its packages, their provenance and an SBOM, and every other project gets immutable ones from `tools/Set-RepositoryBaseline.ps1`. `tag-release.yml` keeps publishing each release and `publish.yml` keeps attaching its files afterwards, rather than drafting the release until its files are attached. The record adds that Scorecard v5.7.0's `releasesAreImmutable` probe scores an immutable release that has assets as high as one with a provenance file, while a release without assets isn't counted, and ADR-0139 says a library's releases stay mutable ([#393](https://github.com/NCodeGroup/project-template/issues/393), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md)).
- `docs/adopt.md`'s 3.3 Immutable Releases says a .NET library's releases stay mutable by that decision, and that a project whose own workflow runs on a `release` event only to publish elsewhere can turn them on with `gh api -X PUT repos/<owner>/<name>/immutable-releases` ([#393](https://github.com/NCodeGroup/project-template/issues/393)).
- ADR-0020's Signed-Releases rows say that Scorecard counts only the releases with assets among the five newest: a project that isn't a .NET library publishes its releases without assets, so the check is left out of its score, and one whose own workflow attaches files scores 10 with immutable releases or a `*.intoto.jsonl` provenance file and 8 with a signature alone; a .NET library's releases score 10 with their provenance and stay mutable ([#393](https://github.com/NCodeGroup/project-template/issues/393), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja)).
- `/best-practices`' Signed-Releases action says that from Scorecard v5.7.0 an immutable release scores 10 and needs no signature or provenance asset, and that Scorecard counts only the releases with assets among the five newest; where releases are mutable though no workflow attaches files after publishing, it names `tools/Set-RepositoryBaseline.ps1 -WhatIf`, and it looks for `*.intoto.jsonl` or signature assets only on mutable releases, such as a .NET library's ([#393](https://github.com/NCodeGroup/project-template/issues/393)).
- ADR-0020 follows the `nuget_publisher` answer: in a .NET library whose own workflow publishes its packages, and which so gets no `publish.yml`, `release-provenance.yml` or `raise-baseline.yml`, its Token-Permissions, Signed-Releases and Packaging rows name that workflow instead of those three and its Signed-Releases row promises no provenance, and it cites neither ADR-0139 nor ADR-0151 ([#393](https://github.com/NCodeGroup/project-template/issues/393), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja)).
- The `scorecard.yml` a GitHub project gets pins `ossf/scorecard-action` to the full commit SHA of v2.6.0, with the tag in a comment (it pinned v2.5.0), so it runs Scorecard v5.7.0, whose Signed-Releases check scores an immutable release that has assets 10, as it scores one with a `*.intoto.jsonl` provenance file. v2.6.0 is pinned before it is three days old by [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)'s commented exception, which goes once 2026-11-22 has passed ([#393](https://github.com/NCodeGroup/project-template/issues/393), [#481](https://github.com/NCodeGroup/project-template/issues/481)).

## [0.111.3] - 2026-11-21

### Fixed

- The template's `code-review.yml` pins NCode Review v1.5.0, released on 2026-11-21, by ADR-0009's commented exception until its three-day cooldown ends on 2026-11-24, and the NCode Review note `.template/Update-Project.ps1` prints says a project adopts v1.5.0 from that day, or sooner only by such an exception ([#464](https://github.com/NCodeGroup/project-template/issues/464), [ADR-0009](template/docs/decisions/project-template/0009-new-dependency-versions-wait-a-cooldown.md)).
- `.template/Update-Project.ps1` and `Adopt-Project.ps1` name a shallow `actions/checkout` of a job that builds with Nerdbank.GitVersioning only when a build step runs in its folder, by the step's `working-directory:` or the job's or workflow's `defaults:`, and give a named checkout's `path:`, so a checkout such as `path: current` beside a build with `working-directory: rebuild` is no longer flagged ([#465](https://github.com/NCodeGroup/project-template/issues/465), [ADR-0138](template/docs/decisions/project-template/0138-package-versions-come-from-version-json-through-nerdbank-gitversioning.md)).

## [0.111.2] - 2026-11-21

### Added

- `docs/adopt.md`, a runbook that takes a maintainer from nothing to a fully adopted repository, new or existing, on GitHub or GitLab: the organization's one-time setup, protecting the default branch and tags, releases, a .NET library's nuget.org publishing, NCode Review, the other one-time settings and staying current, each step saying who does it, where, how to check it and what usually goes wrong, and a checklist that audits an adopted repository; the README's table of contents links it ([#468](https://github.com/NCodeGroup/project-template/issues/468)).

### Fixed

- `AGENTS.md`'s `draft` key, `CONTRIBUTING.md`'s Make a Change item 6, `GOVERNANCE.md`'s Automation row, the message after a project is made and `/best-practices`' Branch-Protection row say that where NCode Review's approver is set up, the NCode Review Approver's approval meets the ruleset's required approval, of the last push, with one writer too, as ADR-0036 decided in v0.111.0; they still said that GitHub counts no approval from NCode Review. `AGENTS.md`, `CONTRIBUTING.md` and `GOVERNANCE.md` are the project's, so the update shows their changes for the project to take ([#466](https://github.com/NCodeGroup/project-template/issues/466), [ADR-0036](template/docs/decisions/project-template/0036-a-required-approval-is-met-by-ncode-reviews-approver-app.md)).

- `tools/Dismiss-ScorecardAlerts.ps1`'s Branch-Protection comment says that with one writer the ruleset can require only the one approval, of the last push, that NCode Review's approver gives where it is set up, and none elsewhere, citing ADR-0036; it said the ruleset requires no approval, which is false where the approver is set up.

## [0.111.1] - 2026-11-21

### Fixed

- `publish.yml` grants the baseline job `contents: write` and `issues: write`, the permissions `raise-baseline.yml` declares, so a library's publishing run starts. A called workflow that asks for more than its caller grants fails the whole run at startup, and in v0.111.0 the grant still named the pull request and Actions permissions, which stopped NCodeGroup/Buffers v5.5.0 from publishing. The template's tests compare each called workflow's grant with what it declares ([#460](https://github.com/NCodeGroup/project-template/issues/460)).

## [0.111.0] - 2026-11-21

### Added

- Where NCode Review's approver app is set up (`code-review.yml` passes `approver-private-key` and the repository's `code-review` environment holds `NCODE_REVIEW_APPROVER_PRIVATE_KEY`), `tools/Set-RepositoryBaseline.ps1` requires one approval, of the last push, with one writer too, since GitHub counts an approval from a reviewer that can write; the template's `code-review.yml` pins NCode Review v1.5.0 and passes the approver's key, and `.template/Update-Project.ps1` says when a project's `code-review.yml` pins NCode Review before v1.5.0 or passes `approve: true` without `approver-private-key` ([#460](https://github.com/NCodeGroup/project-template/issues/460), ADR-0036).

### Changed

- Every repository's workflow token is read-only and GitHub Actions can't approve pull requests, also where `raise-baseline.yml` is, and `tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy` sets the organization's defaults the same way ([#461](https://github.com/NCodeGroup/project-template/issues/461), ADR-0036).
- `raise-baseline.yml` pushes `baseline-<version>` and opens an issue whose link opens the pull request, which starts CI and NCode Review's review, instead of opening a draft pull request and starting CI itself ([#460](https://github.com/NCodeGroup/project-template/issues/460), ADR-0036).

## [0.110.0] - 2026-11-20

### Added

- `tools/Dismiss-ScorecardAlerts.ps1 -Repo <owner>/<name>` dismisses, in a repository with one writer, the open OpenSSF Scorecard alerts of Branch-Protection, CII-Best-Practices and Contributors as won't fix with a standard comment, after listing every open Scorecard alert, and leaves the others open; `-WhatIf` shows it, and with two writers or more it dismisses nothing. ([#456](https://github.com/NCodeGroup/project-template/issues/456), [ADR-0035](template/docs/decisions/project-template/0035-a-sole-maintainer-dismisses-the-scorecard-alerts-one-person-cannot-clear.md))
- For a public repository with one writer, `tools/Set-RepositoryBaseline.ps1` ends with a notice naming `tools/Dismiss-ScorecardAlerts.ps1`. ([#456](https://github.com/NCodeGroup/project-template/issues/456), [ADR-0035](template/docs/decisions/project-template/0035-a-sole-maintainer-dismisses-the-scorecard-alerts-one-person-cannot-clear.md))

### Changed

- `/best-practices` counts the people with write access, reports a Scorecard check whose alert is dismissed as accepted, with its reason, never recommends a required approval or approval of the last push to a project with one writer, and names `tools/Dismiss-ScorecardAlerts.ps1` for the checks one person can't clear. ([#456](https://github.com/NCodeGroup/project-template/issues/456), [#455](https://github.com/NCodeGroup/project-template/issues/455), [ADR-0035](template/docs/decisions/project-template/0035-a-sole-maintainer-dismisses-the-scorecard-alerts-one-person-cannot-clear.md))
- ADR-0020's Scorecard table gives the score one writer reaches on Branch-Protection, CII-Best-Practices and Contributors, and points to ADR-0035 for dismissing their alerts. ([#456](https://github.com/NCodeGroup/project-template/issues/456), [ADR-0035](template/docs/decisions/project-template/0035-a-sole-maintainer-dismisses-the-scorecard-alerts-one-person-cannot-clear.md))
- `code-review.yml`, `code-review-auto-merge.yml`, `AGENTS.md`, `CONTRIBUTING.md`, `GOVERNANCE.md`, the update's NCode Review note and the message after a project is made say that GitHub counts no approval from NCode Review toward a required approval, and that the ruleset requires one, from someone with write access other than the author, only once a second person has write access. ([#455](https://github.com/NCodeGroup/project-template/issues/455), [ADR-0034](template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md))
- ADR-0034 records that it amends ADR-0005, ADR-0006, ADR-0019 and ADR-0031, and, where a project has it, record 0150, whose text says NCode Review's approval meets a required approval or that the baseline loosens its own ruleset in one way alone; their status lines name it on GitHub. ([#455](https://github.com/NCodeGroup/project-template/issues/455), [ADR-0034](template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md))

### Fixed

- `tools/Set-RepositoryBaseline.ps1` requires no approval and no approval of the last push where one person has write access, also where `code-review.yml` passes `approve: true`, and turns both off in an earlier "Protect main" that requires an approval, saying so: GitHub counts no approval from the author or from NCode Review, whose app has no write access, so a sole maintainer could merge nothing. It keeps dismissing stale reviews, and names a collaborators list it can't read, adding no approval and keeping those a ruleset has. For a ruleset of the owner's that requires an approval, and when GitHub refuses the change, it prints the command that requires neither. ([#455](https://github.com/NCodeGroup/project-template/issues/455), [ADR-0034](template/docs/decisions/project-template/0034-with-one-writer-the-baseline-requires-no-approval.md))

## [0.109.0] - 2026-11-20

### Added

- `.template/Test-ReproducibleBuild.ps1` packs a library twice and compares the packages entry by entry, ignoring zip timestamps, and a .NET `nuget_package` on GitHub runs it as the `reproducible-build` job of `ci.yml`, which `tag-release.yml` also runs before it tags a release; on GitLab it runs by hand. ([#454](https://github.com/NCodeGroup/project-template/issues/454), [ADR-0154](template/docs/decisions/project-template/0154-a-library-build-takes-nothing-from-the-clock-and-ci-builds-it-twice.md))
- A GitLab library's `.gitlab-ci.yml` has a `raise-baseline` job: when a stable version tag is pushed, after the project's own `publish` job when it has one, it runs `build/Update-Baseline.ps1`, pushes `baseline-<version>` and opens a draft merge request. It needs a project access token in the protected, masked variable `BASELINE_TOKEN`, with the `v*` tags protected so that tag pipelines can read it, and is skipped without the variable. ([#389](https://github.com/NCodeGroup/project-template/issues/389), [ADR-0150](template/docs/decisions/project-template/0150-a-workflow-raises-the-package-validation-baseline-after-each-release.md.jinja))
- `tools/Set-GitLabBaseline.ps1 -BaselineToken` protects the `v*` tags and creates the project access token and the protected, masked `BASELINE_TOKEN` variable that a GitLab library's `raise-baseline` job needs. ([#389](https://github.com/NCodeGroup/project-template/issues/389))
- `tools/Set-RepositoryBaseline.ps1` reports the organization's two-factor requirement as required, not required or not available, and never sets it. ([#453](https://github.com/NCodeGroup/project-template/issues/453))

### Changed

- The Best Practices criteria map says what shows assertions are enabled while the tests run and when Unmet is honest, makes copyright_per_file, license_per_file and dynamic_analysis Check rows with their commands, has the static_analysis_fixed and regression_tests_added50 checks name each won't-fix alert and each fix with its test, says autofill's two-factor Met is no evidence, keeps roles_responsibilities at `?` until the Who column names people, says what to do without a `good first issue`, adds library guidance for input_validation, internationalization and hardening, and gives hardened_site its justification and command. ([#453](https://github.com/NCodeGroup/project-template/issues/453))
- The registration prompt lists the SUGGESTED criteria still `?`, waits for the form's radios before reading it, compares ANSWERS with the Security tab and releases before saving, reads the map with `get_page_text`, and ends with the commands that record the project number and add the badge; `/best-practices` compares its answers with the closed code scanning alerts, the fixes and the releases the same way. ([#453](https://github.com/NCodeGroup/project-template/issues/453))
- `code-review.yml` no longer carries the sentence about the NCode Review v1.4.0 cooldown exception. ([#392](https://github.com/NCodeGroup/project-template/issues/392))

### Fixed

- `build/ProjectTemplate.props` sets `Copyright` without the year of the build machine's clock, so a rebuild of a release's tag in a later year produces the same assemblies and packages. ([#454](https://github.com/NCodeGroup/project-template/issues/454), [ADR-0154](template/docs/decisions/project-template/0154-a-library-build-takes-nothing-from-the-clock-and-ci-builds-it-twice.md))

## [0.108.0] - 2026-11-20

### Added

- `/best-practices` reads a GitHub project's OpenSSF Scorecard result and, for each check under 10, names the action that raises it and who takes it: property tests for Fuzzing, the two ways to clear old unsigned release assets for Signed-Releases, a ruleset that lacks the approvals `code-review.yml` expects for Branch-Protection, and the registration for CII-Best-Practices. It finds an existing registration at `bestpractices.dev/projects.json?url=`, so a project registered before `best_practices_project` was recorded gets the update prompt and is never registered twice, and the registration prompt looks a project up there first. It fetches gitleaks, checksum-verified and past the dependency cooldown, when it isn't installed, and ends with an ordered list of next steps. ([#451](https://github.com/NCodeGroup/project-template/issues/451), [ADR-0153](template/docs/decisions/project-template/0153-best-practices-reports-scorecard-and-answers-for-the-default-branch.md.jinja))

### Changed

- `/best-practices` answers for the tip of the default branch, the commit Scorecard and bestpractices.dev see, in a temporary worktree when the checkout is elsewhere, and reports evidence that only unmerged commits hold instead of dropping it. ([#451](https://github.com/NCodeGroup/project-template/issues/451), [ADR-0153](template/docs/decisions/project-template/0153-best-practices-reports-scorecard-and-answers-for-the-default-branch.md.jinja))
- ADR-0020's Fuzzing row says the template adds no property tests and what to write, and its Signed-Releases rows name the 14-day backfill limit and the rule never to attest registry packages. ([#451](https://github.com/NCodeGroup/project-template/issues/451), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja))

### Fixed

- `.template/Test-FileHeaders.ps1` skips the five `build/` scripts the template owns, `dod.ps1`, `Update-PublicApi.ps1`, `Get-TestRuntimes.ps1`, `Install-Dotnet.ps1` and `Update-Baseline.ps1`, so a .NET project's file header check passes without a header in a file template updates replace. ([#449](https://github.com/NCodeGroup/project-template/issues/449), [ADR-0027](template/docs/decisions/project-template/0027-source-files-carry-a-copyright-and-spdx-license-header.md))

## [0.107.0] - 2026-11-20

### Added

- `/run-issues-all-in #42 #43`, for Claude Code, Copilot Chat and Copilot CLI, runs `/run-issues` with its answers given and its caps lifted, and takes no switches. Every issue the request names, or every ready issue a filter finds, goes into one plan and one draft pull request. It asks nothing. It fixes every follow-up and every NCode Review finding that holds in that pull request, out of scope included, and protected paths too when the request names the issues by number rather than a filter, and lists each protected path it changes in the pull request description. It asks NCode Review for a review after every push, and sets no limit on reviews or replies, stopping a loop only when two reviews in a row add fix steps while the commits between them changed nothing. It ends once the pull request is clean and the merge is recommended: you merge, then run `/finish-plan`. `/run-issues` is unchanged. ([ADR-0033](template/docs/decisions/project-template/0033-an-all-in-run-lifts-the-autopilots-limits-on-the-maintainers-word.md))

## [0.106.1] - 2026-11-19

### Fixed

- `build/Update-Baseline.ps1` removes the baseline suppressions from the `CompatibilitySuppressions.xml` beside each project whose baseline it raises to a new major version, the entries marked `<IsBaselineSuppression>true</IsBaselineSuppression>` and the `PKV006` and `PKV007` entries for a dropped target framework, keeps the others, and deletes the file when none is left, so the pull request `raise-baseline.yml` opens passes package validation, which rejects a suppression that matches nothing, without a manual fix; its description names the files. ([#447](https://github.com/NCodeGroup/project-template/issues/447), [ADR-0150](template/docs/decisions/project-template/0150-a-workflow-raises-the-package-validation-baseline-after-each-release.md.jinja))

## [0.106.0] - 2026-11-19

### Added

- Once `version.json` exists, `.template/Update-Project.ps1` and `Adopt-Project.ps1` name each job of the project's own workflows, other than `publish.yml`, that builds, packs, tests or pushes packages with an `actions/checkout` step without `fetch-depth: 0`, on which Nerdbank.GitVersioning fails the build, or with a `-p:Version` argument, which it ignores. ([#443](https://github.com/NCodeGroup/project-template/issues/443), [ADR-0138](template/docs/decisions/project-template/0138-package-versions-come-from-version-json-through-nerdbank-gitversioning.md))
- With NCode Review, `.template/Update-Project.ps1` says what `code-review.yml` and `AGENTS.md` still lack for its approval, also when the project is already up to date: a pin before v1.4.0, no `approve: true` or no `draft: yes`, and to run `tools/Set-RepositoryBaseline.ps1` again afterwards. ([#438](https://github.com/NCodeGroup/project-template/issues/438), [ADR-0022](template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja))

### Changed

- A .NET library whose own workflow pushes its NuGet packages, which already got no `publish.yml`, gets no `release-provenance.yml` or `raise-baseline.yml` either, since only `publish.yml` calls them, and an update deletes the ones an earlier update added. `SECURITY.md`, `GOVERNANCE.md`, `docs/architecture.md`, `docs/assurance-case.md`, `docs/best-practices-badge.md`, `docs/api-compatibility.md` and `docs/best-practices-criteria.md` name that workflow instead of describing `publish.yml`, trusted publishing, the `nuget` environment and provenance. The new `nuget_publisher` answer, which the update and the adoption work out from the workflows that run `nuget push`, records it. ([#444](https://github.com/NCodeGroup/project-template/issues/444), [ADR-0151](template/docs/decisions/project-template/0151-release-follow-ups-are-jobs-publish-calls.md))
- `SECURITY.md` says how to verify a release tag's gitsign signature only when `AGENTS.md`'s Landing section tags releases (`release: tag` or `tag+release`), and the update shows its change that way: the new `release_policy` answer, never recorded, which the update and the adoption read from that line, writes the line in a new project's `AGENTS.md`. `docs/best-practices-criteria.md`'s `version_tags_signed` row names the same condition. ([#444](https://github.com/NCodeGroup/project-template/issues/444), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))

## [0.105.0] - 2026-11-19

### Added

- `/plan-docs` and `/plan-refactor` give a plan that changes how pages present their text, not what they say, a Done-when for each step that proves its pages keep every word of the plan's base commit, with component tags compared as sorted lists; `/review-plan-diff` builds a documentation site whose build command `AGENTS.md` names and looks at the changed pages at the layout check's widths, or names them for you to look at when the session has no browser tool. ([#442](https://github.com/NCodeGroup/project-template/issues/442))

### Changed

- A plan gets a `Release:` line only when it changes something a release ships: the product's code, a file its package carries, such as the readme nuget.org shows, or its build output. A plan that changes only documentation-site pages, CI, decision records, tests or repository docs gets none: `/ship-plan` lands it with no tag and no release, `.template/Get-PlanState.ps1` sends it to `/finish-plan` once it has landed, `tag-release.yml` tags and publishes nothing for it once the release before it is tagged and published, and its changelog entries wait under `## [Unreleased]` for the next release. ([#439](https://github.com/NCodeGroup/project-template/issues/439), [ADR-0032](template/docs/decisions/project-template/0032-a-plan-is-released-only-when-it-changes-what-a-release-ships.md))
- A command that reaches a sibling repository finds it from the folder that holds the main checkout, `Split-Path -Parent (Split-Path -Parent (git rev-parse --path-format=absolute --git-common-dir))`, never through `..`, which from a plan's worktree is `.claude/worktrees/`: the template's rules say so, and planning commands write Done-when commands that way. ([#441](https://github.com/NCodeGroup/project-template/issues/441))

### Fixed

- A Copilot session passes no relative path to a .NET method, such as `[IO.File]::WriteAllText`, which resolves it against the process's folder, the main checkout, and not the plan's worktree that `Set-Location` moved to: the Copilot plan-folder rules, `/finish-plan`, `/run-issues` and `/address-feedback` in Copilot, and the template's rules say so, and a plan whose steps run a script repeats the rule under Context for the executor. ([#440](https://github.com/NCodeGroup/project-template/issues/440))

## [0.104.0] - 2026-11-18

### Added

- A .NET library whose `docs/site/site.config.json`, the NCodeGroup/docs toolchain's config, names a documentation site in `site.url` gets that site as its package's project page on nuget.org, unless it sets `PackageProjectUrl` itself; a library without one still gets its repository. ([#434](https://github.com/NCodeGroup/project-template/issues/434), [ADR-0152](template/docs/decisions/project-template/0152-a-packages-project-page-is-its-documentation-site.md))

### Changed

- The plan format names every writer of a plan's `Completes:` line: `/ship-plan`, `/run-issues` after it pushes fix steps, and a push made without `/ship-plan`, never a planner or an executor. ([#433](https://github.com/NCodeGroup/project-template/issues/433))

### Fixed

- `.template/Update-Project.ps1` no longer lists a file under "Local edits discarded", "Restored" or "Refreshed" when the update leaves it as the project had it, such as a local edit the new version also makes or a deleted file it also deletes; before, it said such an edit was discarded and should move to a project file. ([#432](https://github.com/NCodeGroup/project-template/issues/432))

## [0.103.1] - 2026-11-17

### Fixed

- With `integrate: direct`, `/ship-plan` looks for the open follow-up issues a plan's work completes before it pushes to the default branch, as it does before it opens a pull request, and once the commits land it comments on and closes each issue on the plan's `Completes:` line, which no pull request closes there; before, such an issue stayed open. The template's rules, the plan format and `USAGE.md` say so, and the rules also say to comment on and close those issues after a push to the default branch made without `/ship-plan`. ([#430](https://github.com/NCodeGroup/project-template/issues/430))

## [0.103.0] - 2026-11-17

### Added

- `/ship-plan` adds a `Closes` line to a plan's pull request description for each open follow-up issue the plan's work completes. Before it opens the pull request, and each time it pushes to an open one, such as after a renumber or merge step, it lists the open issues labelled with the Landing section's `follow-up-label` that were created since the plan's branch left the default branch, judges each against the branch's diff from the default branch as a review would, and records each one the work completes on a new `Completes:` line of `PLAN.md`, which `/run-issues` keeps when it rewrites the description after a review round. An issue the work only partly completes stays open: once the plan has landed, it gets an `Autopilot:` comment naming what the plan did and what remains, and its body is rewritten to describe only what remains. ([#428](https://github.com/NCodeGroup/project-template/issues/428))
- `/run-feedback` runs the same check after each push and adds the `Closes` lines to the pull request's description, the one edit to the description it makes; an issue the pull request only partly completes goes on a `Partly completes` line of the description, so a restarted run still finds it, and gets the comment and the rewritten body once the pull request merges. ([#428](https://github.com/NCodeGroup/project-template/issues/428))

### Changed

- The template's rules say that a push made without `/ship-plan` first finds the follow-up issues its branch completes the same way, puts them on the plan's `Completes:` line, and drafts the pull request description with a `Closes` line for each. ([#428](https://github.com/NCodeGroup/project-template/issues/428))

### Fixed

- A follow-up issue filed while another plan was still open, such as one `/ship-plan` filed from a plan that had just landed, no longer stays open after that other plan's own work completes it and its pull request merges: the pull request now closes it. ([#428](https://github.com/NCodeGroup/project-template/issues/428))

## [0.102.2] - 2026-11-17

### Fixed

- `build/Update-Baseline.ps1` replaces the baseline entry an earlier run left under `## [Unreleased]` instead of adding a second one, so a baseline pull request that merges after the next release leaves `[Unreleased]` naming only the baseline `PackageValidationBaselineVersion` holds; an entry in a release section stays as it is. ([#426](https://github.com/NCodeGroup/project-template/issues/426))

## [0.102.1] - 2026-11-17

### Added

- The template's ADR-0030 records that the repository baseline adds the code-scanning rule only where CodeQL's default setup analyzes a language, amending ADR-0005, and a new project's `docs/assurance-case.md` says static analysis is enforced there. ([ADR-0030](template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md))
- The template's ADR-0031 records that the repository baseline turns off approval of the last push in its own "Protect main" ruleset where no approval is required, amending ADR-0022, which had it print the command and write nothing, and its sentence that the script never loosens a ruleset: this setting of its own ruleset is the one exception. ([ADR-0031](template/docs/decisions/project-template/0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md.jinja))

### Fixed

- `tools/Set-RepositoryBaseline.ps1` adds the code-scanning rule only where CodeQL's default setup is configured and analyzes a language, which its summary names. GitHub can report a setup as configured with no language, as it did for NCodeGroup/docs and NCodeGroup/brand once their organization's security configuration turned it on: CodeQL ran on no pull request, and the rule blocked every one with every check green. The script leaves the rule out there, says why, and switches no query suite, since the switch sends `query_suite` alone and sets up no language; a later run with `-RequireChecks` adds the rule once the repository's settings give CodeQL a language. A new project that `New-Project.ps1 -CreateRemote` creates where an organization's security configuration turns default setup on can get no code-scanning rule that way, and needs that later run. ([ADR-0030](template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md))
- Where a "Protect main" ruleset already has a code-scanning rule that requires CodeQL and the default setup is configured but analyzes no language, `tools/Set-RepositoryBaseline.ps1` warns that every pull request stays blocked and names the fix: set up CodeQL's languages in the repository's settings, or remove the rule, which the script never removes. It prints that warning, or its query-suite notice, also for a "Protect main" beside a ruleset of the owner's. ([ADR-0030](template/docs/decisions/project-template/0030-the-code-scanning-rule-is-added-only-where-codeql-analyzes-a-language.md))
- `tools/Set-RepositoryBaseline.ps1` turns off approval of the last push in a "Protect main" ruleset that has it on with no required approval, and says so, also with `-WhatIf`; it never turns it on without one. GitHub then waits for an approval from someone other than the pusher and never lets an author approve their own pull request, so with one maintainer the setting is never met: on 2026-11-16 NCodeGroup/docs, whose ruleset had it on with zero approvals, kept a pull request blocked, with every check green, NCode Review approving, every conversation resolved and auto-merge on, until its owner unticked "Require approval of the most recent reviewable push". A run, with `-RequireChecks` too, had kept the setting, and a plain run only printed the command that turns it off. A ruleset that requires approvals keeps the setting and its count, and a ruleset of the owner's still gets the printed command and is written to nothing. On a plain run, where GitHub refuses the write that turns it off in "Protect main", the run reports it as not available and prints the same command; with `-RequireChecks`, which writes the whole ruleset, a refused write fails the repository like any other. A project with the setting on and zero approvals gets it turned off the next time it runs the baseline; `-All -WhatIf` lists them first. ([ADR-0031](template/docs/decisions/project-template/0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md.jinja))

## [0.102.0] - 2026-11-16

### Changed

- The Node.js section of the template's rules says that a plan's worktree lies inside the main checkout, so a tool such as Vite can resolve the main checkout's `tsconfig.json` and the packages it names from the main checkout's `node_modules`, and to run the install in the main checkout when a build in a worktree fails to find such a package. ([#415](https://github.com/NCodeGroup/project-template/issues/415))

### Fixed

- A Node.js project's build and tests no longer fail in a plan's worktree, such as with `Tsconfig not found astro/tsconfigs/strict`, when a tool such as Vite reaches the main checkout's `tsconfig.json`, whose `extends` names a package the main checkout has no `node_modules` for: each planning and analysis command's worktree setup, which `/run-issues` and `/address-feedback` also follow, runs the project's install in the main checkout too when it has a `package.json` and no `node_modules`, and the plan says so under Context for the executor. ([#415](https://github.com/NCodeGroup/project-template/issues/415))

## [0.101.1] - 2026-11-16

### Fixed

- `.template\Update-Project.ps1` and `Adopt-Project.ps1` name a build script of the project's own as running `dotnet csharpier check` only when a command in it runs the check, such as `dotnet csharpier check .`, or `csharpier check .` at the start of a statement, with `csharpier` in lower case. A script whose comment-based help, comment or string only mentions the check, such as a synopsis saying `build/dod.ps1` runs the CSharpier check, is no longer named. ([#414](https://github.com/NCodeGroup/project-template/issues/414), [ADR-0148](template/docs/decisions/project-template/0148-csharp-is-formatted-in-the-gate-and-files-carry-the-spdx-header.md))
- `/plan-template-update` counts a project's build script as repeating a check a template script runs only when a command in it runs that check, not when its comments, help or strings name it. ([#414](https://github.com/NCodeGroup/project-template/issues/414))

## [0.101.0] - 2026-11-16

### Added

- `tools/Set-RepositoryBaseline.ps1 -SkipImmutableReleases` leaves a repository's releases mutable, for a project whose releases get files after they are published in a way the script doesn't detect. ([#411](https://github.com/NCodeGroup/project-template/issues/411), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))
- `tools/Set-RepositoryBaseline.ps1` prints a notice with the `gh api -X DELETE repos/OWNER/REPO/immutable-releases` command where a repository's releases are already immutable and a workflow on its default branch runs on a `release` event or uploads release assets, whose next release would fail; it never turns them off itself. ([#411](https://github.com/NCodeGroup/project-template/issues/411), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))
- `.template/Update-Project.ps1` says to delete, or leave out of the template's change, `SECURITY.md`'s paragraph that says releases are immutable when a workflow in `.github/workflows` runs on a release event or uploads release assets, also when the project is already up to date. ([#411](https://github.com/NCodeGroup/project-template/issues/411), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))
- `Adopt-Project.ps1` prints the same note when the `SECURITY.md` an adoption leaves says releases are immutable and a workflow in `.github/workflows` runs on a release event or uploads release assets. ([#411](https://github.com/NCodeGroup/project-template/issues/411), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))

### Fixed

- `tools/Set-RepositoryBaseline.ps1` no longer turns on immutable releases in a repository where a workflow on the default branch runs on a `release` event or uploads release assets, such as a project's own `publish.yml` that attaches files to a published release, which an immutable release refuses: it read only `release-provenance.yml`. Its line names those workflows, or one it can't read. ([#411](https://github.com/NCodeGroup/project-template/issues/411), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))

## [0.100.0] - 2026-11-16

### Added

- `.template\Update-Project.ps1` names each job of `ci.yml`, or its top-level `permissions:`, that asks for more than `contents: read`: `tag-release.yml` calls `ci.yml` with only `contents: read`, and GitHub fails that run as it starts when a job asks for more, whatever its `if:` says, so no release is tagged or published. Move such a job, such as a Codecov upload with `id-token: write`, into a workflow of its own. ([#413](https://github.com/NCodeGroup/project-template/issues/413), [ADR-0026](template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))
- `Adopt-Project.ps1` prints the update's notes on a `ci.yml` the repository keeps, word for word: that it has no `workflow_call` trigger, and that it asks for more than `contents: read`. ([#413](https://github.com/NCodeGroup/project-template/issues/413), [ADR-0026](template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))

### Changed

- `ci.yml`'s comment on its `workflow_call` trigger and ADR-0026 say that `tag-release.yml` grants it only `contents: read`, so a job that needs more goes in a workflow of its own. ([#413](https://github.com/NCodeGroup/project-template/issues/413), [ADR-0026](template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))

## [0.99.2] - 2026-11-16

### Fixed

- `GOVERNANCE.md` and `docs/architecture.md` no longer say a project starts with `release: none`, which was wrong for an existing project that already releases when an update adds them: they say releases are tagged when `AGENTS.md`'s Landing section sets `release: tag`, and published too with `tag+release`. Both files are project-owned, so a project that already has them deletes the closing clause that names `release: none` from `GOVERNANCE.md`'s Releases section and `docs/architecture.md`'s Build and Release section itself. ([#412](https://github.com/NCodeGroup/project-template/issues/412))

## [0.99.1] - 2026-11-16

### Fixed

- With `file_headers`, `.template/Test-FileHeaders.ps1` checks Astro components, stylesheets and hand-written declaration files, which it skipped: an `.astro` file holds the two lines as `//` comments inside its frontmatter, so they never reach the built page, and `-Fix` adds them right after the opening `---` line, or in a `---` block of their own when the file has none; a `.css`, `.scss` or `.less` file holds them as `/* */` comments; and every tracked `.d.ts` file is checked, since generated ones sit in git-ignored folders. Files under a `vendor/` folder, other authors' code, are skipped as `node_modules/` is. ([#416](https://github.com/NCodeGroup/project-template/issues/416), [ADR-0027](template/docs/decisions/project-template/0027-source-files-carry-a-copyright-and-spdx-license-header.md))
- With `coverage_gate`, the Coverage check of `docs/best-practices-criteria.md` no longer says CI doesn't gate on coverage beside the sentence that names the gate. ([#416](https://github.com/NCodeGroup/project-template/issues/416))

## [0.99.0] - 2026-11-16

### Added

- A `/best-practices` command, in Claude Code, Copilot Chat and Copilot CLI, verifies a project's OpenSSF Best Practices answers in its repository: it runs the checks of `docs/best-practices-criteria.md` (coverage, a gitleaks scan of the whole history, cryptography and TLS, outbound addresses, the build, regression tests), resolves each evidence link, compares the answers saved at bestpractices.dev once the project is registered, and writes the prompt that registers the project or updates its answers to `best-practices-prompt.txt`, which `.gitignore` ignores. ([#401](https://github.com/NCodeGroup/project-template/issues/401))
- A Node.js project's CI and Landing `gate` run Biome, `<package_manager> run lint`, with the rules in a project-owned `biome.json`, under the new `node_lint` answer; `CONTRIBUTING.md` says how to pin Biome and add its `lint` and `format` scripts. ([#402](https://github.com/NCodeGroup/project-template/issues/402), [ADR-0201](template/docs/decisions/project-template/0201-biome-lints-and-formats-javascript-and-typescript.md))
- Under the new `coverage_gate` answer, CI fails below 90% of the statements or 80% of the branches, the gold thresholds, through `.template/Test-Coverage.ps1`: `build/dod.ps1` collects .NET's coverage in a Coverage stage, the default Python and PowerShell test commands write `coverage.xml`, and a Node.js project's `test` script writes `lcov.info`. ([#403](https://github.com/NCodeGroup/project-template/issues/403), [ADR-0026](template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))
- Under the new `file_headers` answer, for every stack but .NET, CI fails on a source file without the copyright line and the `SPDX-License-Identifier` line, through `.template/Test-FileHeaders.ps1`, whose `-Fix` adds them. ([#405](https://github.com/NCodeGroup/project-template/issues/405), [ADR-0027](template/docs/decisions/project-template/0027-source-files-carry-a-copyright-and-spdx-license-header.md))
- On GitLab, a Node.js or Python project's CI audits its dependencies on every pipeline, and `tools/Set-GitLabBaseline.ps1` schedules a weekly pipeline, "Weekly dependency audit", so the checks also run when nothing is pushed. ([#407](https://github.com/NCodeGroup/project-template/issues/407), [ADR-0029](template/docs/decisions/project-template/0029-gitlab-projects-audit-their-dependencies-in-ci.md))
- `.template\Update-Project.ps1` prints the badge line to add when `best_practices_project` is set and `README.md` doesn't show the badge, also when the project is already up to date. ([#408](https://github.com/NCodeGroup/project-template/issues/408), [ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))
- In a public GitHub repository, `tag-release.yml` signs each release tag with gitsign, and `.template/Publish-Release.ps1 -Sign` tags with `git tag -s`; `SECURITY.md`'s new Verify a Release section says how to check a tag with `gitsign verify-tag`. ([#409](https://github.com/NCodeGroup/project-template/issues/409), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))

### Changed

- `node_lint`, `coverage_gate` and `file_headers` are on for a new project and off for an updated or adopted one, as `csharp_format` is: turn one on with `.\.template\Update-Project.ps1 -Data @{ <answer> = $true }`. ([#402](https://github.com/NCodeGroup/project-template/issues/402), [#403](https://github.com/NCodeGroup/project-template/issues/403), [#405](https://github.com/NCodeGroup/project-template/issues/405))
- `tag-release.yml` runs `ci.yml` again on a release's commit, through `ci.yml`'s new `workflow_call` trigger, and tags the release only once it passes; `.template\Update-Project.ps1` warns when `ci.yml` can't be called. ([#406](https://github.com/NCodeGroup/project-template/issues/406), [ADR-0026](template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))
- `tools/Set-RepositoryBaseline.ps1` turns on immutable releases, so GitHub signs an attestation of each release, except in a repository with `release-provenance.yml`; a new GitHub project's `SECURITY.md` says how to check one with `gh release verify`. ([#404](https://github.com/NCodeGroup/project-template/issues/404), [ADR-0028](template/docs/decisions/project-template/0028-github-releases-are-immutable-and-their-tags-signed.md))
- `docs/best-practices-criteria.md` answers `coding_standards_enforced`, `warnings`, the coverage criteria, `dynamic_analysis`, `copyright_per_file`, `license_per_file`, `signed_releases`, `version_tags_signed` and, on GitLab, `dependency_monitoring` from the checks a project has turned on. ([#402](https://github.com/NCodeGroup/project-template/issues/402), [#403](https://github.com/NCodeGroup/project-template/issues/403), [#404](https://github.com/NCodeGroup/project-template/issues/404), [#405](https://github.com/NCodeGroup/project-template/issues/405), [#406](https://github.com/NCodeGroup/project-template/issues/406), [#407](https://github.com/NCodeGroup/project-template/issues/407), [#409](https://github.com/NCodeGroup/project-template/issues/409))

## [0.98.0] - 2026-11-16

### Added

- Every project gets `docs/best-practices-criteria.md`, which the template owns and updates: all 145 OpenSSF Best Practices criteria of the passing, silver and gold levels, each with its requirement at that level, whether N/A and a URL apply, and the answer to expect, Met, Check, N/A, Gap, Person or Unmet, with its evidence for the project's stack and host; what stops a level, the checks to run before answering and, on GitHub, the prompts that register the project and update its answers in Claude in Chrome. ([#398](https://github.com/NCodeGroup/project-template/issues/398), [ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))
- The `best_practices_project` answer, never asked, records the project's number at bestpractices.dev once it is registered: `.\.template\Update-Project.ps1 -Data @{ best_practices_project = '<number>' }`. `docs/best-practices-criteria.md` then shows the badge for `README.md` and the address of the saved answers, and a project created or adopted with the answer gets the badge in `README.md` and `docs/best-practices-badge.md`. ([#398](https://github.com/NCodeGroup/project-template/issues/398), [ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))

### Changed

- A new project's `SECURITY.md` promises an acknowledgement within 14 days, its `CONTRIBUTING.md` has a Review Requirements section and names the `good first issue` label, its `docs/assurance-case.md` has a Security Reviews section, and its `docs/best-practices-badge.md` links the criteria page, says where the project stands and lists the gold criteria that need a person. These files are project-owned: an update shows the template's changes to them, to take what fits. ([#398](https://github.com/NCodeGroup/project-template/issues/398), [ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))
- ADR-0023 and, on GitHub, ADR-0020 name the criteria page and what the gold level needs from people. ([#398](https://github.com/NCodeGroup/project-template/issues/398), [ADR-0025](template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))
- On GitHub, a new .NET, Node.js or Python project's `CONTRIBUTING.md` says that a reformat or a large move brings back dismissed CodeQL alerts, which need dismissing again, and to keep a dismissal's reason that the code doesn't show in a comment beside it. ([#398](https://github.com/NCodeGroup/project-template/issues/398))

## [0.97.0] - 2026-11-15

### Added

- `.template\Update-Project.ps1`, also when the project is already up to date, and `Adopt-Project.ps1` warn when the repository has no `LICENSE` or `COPYING` file: for a blank `license` answer they print the command that adds Apache-2.0, `.\.template\Update-Project.ps1 -Data @{ license = 'Apache-2.0' }`, in which another SPDX expression can take its place, and for any other answer they say to add that license's text as `LICENSE.txt`. ([#397](https://github.com/NCodeGroup/project-template/issues/397), [ADR-0024](template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md))

### Changed

- The `license` question defaults to `Apache-2.0`, NCode Group's license, so a new project gets `LICENSE.txt` and `COPYRIGHT.txt`; answer another SPDX expression, such as `MIT`, or blank for none. A project keeps the answer it has, and one from before the question, or adopted without a license the adoption can read, gets a blank answer, never the default. ([#397](https://github.com/NCodeGroup/project-template/issues/397), [ADR-0024](template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md))

### Fixed

- ADR-0020's License row no longer says every GitHub project ships a license file: it names `LICENSE.txt` for an Apache-2.0 or MIT `license`, and otherwise the command that adds one. ([#397](https://github.com/NCodeGroup/project-template/issues/397), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja))

## [0.96.0] - 2026-11-15

### Added

- Every project gets `GOVERNANCE.md`, `CODE_OF_CONDUCT.md` (Contributor Covenant 2.1), `ROADMAP.md`, `docs/architecture.md`, `docs/assurance-case.md` and `docs/best-practices-badge.md`, the documents the OpenSSF Best Practices silver level asks for, mapped to its criteria. They are project-owned, an update adds missing ones, and prompts say what to write. The `conduct_contact` answer says where conduct reports go; blank, GitHub's private report form or a confidential GitLab issue. ([#383](https://github.com/NCodeGroup/project-template/issues/383), [ADR-0023](template/docs/decisions/project-template/0023-a-project-ships-the-documents-the-best-practices-silver-level-asks-for.md.jinja))
- `release-provenance.yml` runs by hand to attest an earlier release while its Publish packages run's artifact is kept (14 days): `gh workflow run release-provenance.yml -f tag=<tag> -f run-id=<run id>`. ([#381](https://github.com/NCodeGroup/project-template/issues/381), [ADR-0151](template/docs/decisions/project-template/0151-release-follow-ups-are-jobs-publish-calls.md))

### Changed

- **Breaking:** A .NET library's `release-provenance.yml` and `raise-baseline.yml` run as jobs `publish.yml` calls, not on `workflow_run`, which never fired for the run `tag-release.yml` starts. Add the template's `provenance` and `baseline` jobs to your `publish.yml`; the update says so until you do. Scorecard averages the last five releases with assets: delete older unsigned assets, or wait five releases. ([#381](https://github.com/NCodeGroup/project-template/issues/381), [ADR-0151](template/docs/decisions/project-template/0151-release-follow-ups-are-jobs-publish-calls.md))
- With NCode Review, `code-review.yml` passes `approve: true` (v1.4.0), so a clean review approves; new projects open drafts (`draft: yes`); and `tools/Set-RepositoryBaseline.ps1` then requires one approval, dismisses stale approvals and requires approval of the last push. To adopt it, pin v1.4.0, add `approve: true`, set `- draft: yes` and rerun the baseline script. A bot's pull request then waits for a maintainer's approval; after a push by hand, comment `/review`. ([#382](https://github.com/NCodeGroup/project-template/issues/382), [ADR-0022](template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja))
- ADR-0020 follows Scorecard's source: Code-Review counts any non-author approval, bots included; Branch-Protection scores no tier after tier 2 until tier 2, one required approval, is met; Signed-Releases averages the last five releases with assets; CII-Best-Practices scores silver 7, gold 10. ([#386](https://github.com/NCodeGroup/project-template/issues/386), [ADR-0020](template/docs/decisions/project-template/0020-github-projects-are-scored-by-openssf-scorecard.md.jinja))

### Fixed

- `tools/Set-RepositoryBaseline.ps1` no longer requires approval of the last push without a required approval, which blocked every merge with one maintainer; for a ruleset that does, it prints the command that turns it off, for the maintainer, since it never loosens a ruleset. ([#385](https://github.com/NCodeGroup/project-template/issues/385))

## [0.95.0] - 2026-11-15

### Added

- Every project's template rules name the languages its tooling is written in: Node.js first, which nvs and `.node-version` already provide, then Go, for a tool that must ship as one self-contained binary, then PowerShell 7, for glue and for the scripts that set up the toolchain. Python is left out of the toolchain, so agents add no Python script, `requirements.txt` or `pip` or `uv` step for tooling and port a Python tool they change; a Python program such as Copier still runs as it is, and a project's own code stays in its stack's language. A project without `uses_node` is told how to turn it on. ([ADR-0021](template/docs/decisions/project-template/0021-tooling-is-written-in-nodejs-then-go-then-powershell.md))
- `/plan-template-update` searches a project's own tooling for a language ADR-0021 doesn't list, such as a Python script or a `pip` step in CI, and lists a follow-up to port each one, so the rule reaches the tooling a project already has when it updates to this version.

### Changed

- The template's own tests run their YAML and `_exclude` checks on Node.js, with the yaml and nunjucks packages pinned in `tests/node/package.json`, in place of PyYAML and Jinja2 through uv; the YAML check reads a workflow's `on:` key as GitHub does. `tests/requirements.txt` pins only Copier and pre-commit, and contributors need the Node.js release the repository's `.node-version` names.
- The logo kit generator is `brand/build.mjs`, on Node.js with no packages, drawing the same files pixel for pixel; `node brand/build.mjs --check` says whether every committed file matches, and CI runs it through `tests/Test-BrandKit.ps1`.

## [0.94.0] - 2026-11-15

### Added

- A .NET library gets `build/Update-Baseline.ps1`, which waits for nuget.org to list a release for every packable project, raises each lower `PackageValidationBaselineVersion` the project sets to it, never lowering one, and adds a `### Changed` entry to the changelog's `## [Unreleased]`; on GitHub, `.github/workflows/raise-baseline.yml` runs it after Publish packages succeeds, opens a draft pull request and starts CI on its branch, so a release needs no manual baseline raise and its plan no follow-up for one. ([#378](https://github.com/NCodeGroup/project-template/issues/378), [ADR-0150](template/docs/decisions/project-template/0150-a-workflow-raises-the-package-validation-baseline-after-each-release.md.jinja))
- `.template/Update-Project.ps1` and `Adopt-Project.ps1` name the project's own `build/*.ps1` scripts that run `dotnet csharpier check`, which `build/dod.ps1` already runs in its Format stage once `.config/dotnet-tools.json` names CSharpier, and `/plan-template-update` searches a project's own scripts for checks a template script now runs. ([#378](https://github.com/NCodeGroup/project-template/issues/378))

### Changed

- `tools/Set-RepositoryBaseline.ps1` turns on "Allow GitHub Actions to create and approve pull requests" for a repository whose default branch has `.github/workflows/raise-baseline.yml`, and keeps it off everywhere else. ([#378](https://github.com/NCodeGroup/project-template/issues/378), [ADR-0150](template/docs/decisions/project-template/0150-a-workflow-raises-the-package-validation-baseline-after-each-release.md.jinja))
- `/review-plan-diff` checks every changed file against the instruction files that apply to it (`AGENTS.md` and the files it lists, each `.github/instructions/*.instructions.md` whose `applyTo` matches, each `.claude/rules/*.md` whose `paths:` match) and reports each departure as should-fix, so style findings the gate can't catch are fixed before the first push. ([#379](https://github.com/NCodeGroup/project-template/issues/379))
- `/address-feedback`, `/run-feedback` and `/run-issues` post every comment and reply from a file of its own, never a shell argument, read each one back by its id and write the file's text over it once when it differs, so shell quoting can't leave a corrupted reply. ([#380](https://github.com/NCodeGroup/project-template/issues/380))

## [0.93.0] - 2026-11-15

### Changed

- `/run-feedback`, `/run-issues` and `/continue-plan` treat every NCode Review finding alike, whatever its severity: a nit is judged against the code and fixed when it holds, or declined or answered with the reason, like a blocker, and a run never posts a reply before it has judged the finding. The `Autopilot: not changed: a nit, left for the maintainer to judge.` reply and `/run-issues`' "minor" findings are gone: a request for another test of behavior already tested, or a repeat, is declined naming the test or the earlier reply. ([#384](https://github.com/NCodeGroup/project-template/issues/384), [ADR-0014](template/docs/decisions/project-template/0014-every-pull-request-discussion-is-remediated-and-replied-to-before-it-merges.md))
- `/address-feedback` and `/run-feedback` take each finding an NCode Review summary lists without a thread of its own, such as one not on a changed line, as an item, and answer it in a top-level `Autopilot:` comment that names it, such as `F2`; a pass with no items says which threads and comments it left out, and why. ([#384](https://github.com/NCodeGroup/project-template/issues/384))
- `/address-feedback` and `/run-feedback` list each bot finding on a protected path in their one start question, with the change it proposes, and make that change only when you approve it there, such as by answering `yes, all`; a bot's finding alone still never changes a protected path. `/run-issues` judges such a finding and replies `Autopilot: left for you`, with the change it proposes, only when it holds. ([#384](https://github.com/NCodeGroup/project-template/issues/384))
- The Landing section's `max-review-rounds` limits how often `/run-feedback` and `/run-issues` comment `/review`, not what they fix: after that many rounds they ask NCode Review for no further review but still fix and answer every finding, also after their merge recommendation. They recommend the merge after a pass or check that leaves nothing to fix once NCode Review's review of the last push they asked for is in, which `/run-issues` now awaits through the `Code review` check run as `/run-feedback` does, and recommend again after a later round. ([#384](https://github.com/NCodeGroup/project-template/issues/384), [ADR-0014](template/docs/decisions/project-template/0014-every-pull-request-discussion-is-remediated-and-replied-to-before-it-merges.md))
- No change for projects made from the template. `tests/e2e/gh.ps1` gives a later `/review` an empty review whose check run completes, and the e2e tests expect every nit that holds to be fixed. ([#384](https://github.com/NCodeGroup/project-template/issues/384))

## [0.92.0] - 2026-11-15

### Added

- `Adopt-Project.ps1` drops a repository's own Nerdbank.GitVersioning reference once `version.json` makes `build/ProjectTemplate.props` reference it, a `PackageReference` in a project or `Directory.Build.props` file and a second `PackageVersion` in `Directory.Packages.props`, and reports each file it changed, so the verification build no longer fails with NU1504 or NU1506. ([#365](https://github.com/NCodeGroup/project-template/issues/365))
- `.template/Update-Project.ps1` warns, once `version.json` exists, about a `.gitlab-ci.yml` that runs `dotnet pack` or `nuget push` without `PublicRelease=true` or `GIT_DEPTH: "0"`, as it does for a `publish.yml`, because Nerdbank.GitVersioning ignores `-p:Version` and fails on a shallow clone. ([#366](https://github.com/NCodeGroup/project-template/issues/366))

## [0.91.0] - 2026-11-15

### Added

- `Adopt-Project.ps1` and `.template/Update-Project.ps1` name the stale NuGet logistics an older library carries: a `.props` file no project imports, so its `Description` and `PackageTags` no longer reach the package; `GeneratePackageOnBuild`; settings `build/ProjectTemplate.props` already makes; a `.sln` where `.slnx` is current; files with a UTF-8 byte order mark; and projects at the repository root. Adoption lists them as follow-ups and the update prints them with a `/plan-migration` request; neither edits a project file. Both scripts also compare the package's `Description` and `PackageTags` with the newest published package and name any that differ. ([#360](https://github.com/NCodeGroup/project-template/issues/360), [ADR-0149](template/docs/decisions/project-template/0149-stale-nuget-logistics-are-named-not-fixed.md))

## [0.90.0] - 2026-11-14

### Added

- `.\.template\Update-Project.ps1`, when `-Data @{ csharp_format = $true }` turns the formatter on, and `Adopt-Project.ps1` count the C# files that don't start with the header `.editorconfig` sets and name the first five, so the first IDE0073 failures aren't a surprise; neither rewrites a header. ([#371](https://github.com/NCodeGroup/project-template/issues/371), [ADR-0148](template/docs/decisions/project-template/0148-csharp-is-formatted-in-the-gate-and-files-carry-the-spdx-header.md))

### Changed

- `docs/api-compatibility.md` explains why a pack prints "Could not resolve reference" for a dependency whose compile asset is a placeholder, such as `Microsoft.VisualStudio.Threading.Only` under `Nerdbank.Streams`: package validation compares each target framework's compile references, so the warning hides no change to the library's own public API, and the page gives a target that silences it. ([#370](https://github.com/NCodeGroup/project-template/issues/370))

## [0.89.0] - 2026-11-14

### Added

- Every GitHub project gets .github/workflows/scorecard.yml, which runs OpenSSF Scorecard on each push to the default branch and weekly, publishes the score and uploads its findings to code scanning; the template's ADR-0020 lists what the template controls and what needs a person.
- A GitHub .NET library gets .github/workflows/release-provenance.yml: after Publish packages succeeds, it attests the packages with GitHub's build provenance and attaches them and <tag>.intoto.jsonl to the release, so a consumer runs gh attestation verify and Scorecard's Signed-Releases check scores (the template's ADR-0139); it also attaches an SPDX SBOM, <tag>.spdx.json, from GitHub's dependency graph.

### Changed

- .github/workflows/copilot-setup-steps.yml sets read-only permissions at its top level, as Scorecard's Token-Permissions check wants, and .github/workflows/template-update.yml holds `issues: write` on its job instead of at its top level, which stays `contents: read`.
- tools/Set-RepositoryBaseline.ps1's Protect main ruleset dismisses stale approvals on a push and requires approval of the last push; this changes nothing while no approval is required. A Protect main ruleset the script made earlier gets both settings the next time it runs; a ruleset of the owner's keeps its shape.

## [0.88.0] - 2026-11-14

### Added

- A library validates every pack: `build/ProjectTemplate.props` turns on `EnablePackageValidation`, which checks the package's target frameworks against each other and, once a project sets `PackageValidationBaselineVersion`, against the last package published to nuget.org, so a binary break (`CP0002`) fails `dotnet pack`: the full `build/dod.ps1`, CI and `publish.yml`, not `-Fast`. A library gets `docs/api-compatibility.md`, which says how to raise the baseline, record an intended break and hand-edit `PublicAPI.*.txt`. ([#358](https://github.com/NCodeGroup/project-template/issues/358), [ADR-0147](template/docs/decisions/project-template/0147-packages-are-validated-against-the-last-published-package.md))
- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` name the version on nuget.org to set as `PackageValidationBaselineVersion` for a library that sets none. ([#358](https://github.com/NCodeGroup/project-template/issues/358))
- A new .NET project formats C# with CSharpier 1.4.0, pinned in `.config/dotnet-tools.json`: `build/dod.ps1` has a `Format` stage, in `-Fast` and in the full gate, that runs `dotnet csharpier check .` when the manifest names CSharpier and fails with `dotnet csharpier format .`; `.csharpierignore` skips the template-owned XML, `.editorconfig` indents `.csproj` and `.slnx` by two spaces, and VS Code recommends the CSharpier extension. ([#359](https://github.com/NCodeGroup/project-template/issues/359), [ADR-0148](template/docs/decisions/project-template/0148-csharp-is-formatted-in-the-gate-and-files-carry-the-spdx-header.md))
- The `csharp_format` answer, yes for a new .NET project and no for an updated or adopted one, turns the formatter and the file-header check on; an existing project opts in with `.\.template\Update-Project.ps1 -Data @{ csharp_format = $true }` and a first `dotnet csharpier format .`. ([#359](https://github.com/NCodeGroup/project-template/issues/359))

### Changed

- **Breaking:** A library's `dotnet pack` runs package validation, so a library whose package breaks its own target-framework compatibility, or the baseline it sets, fails the pack; set `PackageValidationBaselineVersion` in `Directory.Build.props` and record an intended break with `-p:ApiCompatGenerateSuppressionFile=true`. ([#358](https://github.com/NCodeGroup/project-template/issues/358))
- With `csharp_format`, IDE0073 is a warning, which fails the build, so a C# file without the header `.editorconfig` sets does not build; ADR-0117's "no formatter in the gate" is amended (ADR-0148), so a project needs no `build/gate.ps1` to format. ([#359](https://github.com/NCodeGroup/project-template/issues/359), [ADR-0148](template/docs/decisions/project-template/0148-csharp-is-formatted-in-the-gate-and-files-carry-the-spdx-header.md))

## [0.87.1] - 2026-11-14

### Fixed

- The `publish.yml` a .NET library gets parses in PowerShell: its "Check the version is new" step wrote `$id:` in a string, which PowerShell reads as a scope-qualified variable, so the step failed on every publish before it ran a line. It writes `${id}:`. ([#364](https://github.com/NCodeGroup/project-template/issues/364))

### Changed

- No change for other projects. `tests/Test-Template.ps1` parses every `shell: pwsh` `run:` block of the rendered workflows and of this repository's own, so a parse error like that one fails the template's CI and not a project's release. ([#364](https://github.com/NCodeGroup/project-template/issues/364))

## [0.87.0] - 2026-11-14

### Added

- A .NET library versions every build from a root `version.json` through Nerdbank.GitVersioning: `version` is the version the next release ships, a build from its release tag packs exactly that version and any other commit `<version>-g<commit>`, and `assemblyVersion` keeps `AssemblyVersion` on the major version. A new library gets the file at `0.1.0`; `Update-Project.ps1` and `Adopt-Project.ps1` add it to an existing library at the patch after its newest release tag, with the `AssemblyVersion` its current major shipped. ([#357](https://github.com/NCodeGroup/project-template/issues/357), ADR-0138 in `docs/decisions/project-template/`)
- A plan with a `Release:` line sets `version.json` to that version in its last step; the state script prints `version-file`, `/ship-plan` stops when the two differ and sets it when it renumbers the plan, and the Tag and publish release workflow refuses to tag a commit whose `version.json` holds another version or can't be read. ([#357](https://github.com/NCodeGroup/project-template/issues/357))

### Changed

- **Breaking:** A .NET library's `publish.yml` tests and packs with `-p:PublicRelease=true`: once `version.json` is there, a project's own `publish.yml` needs it too, or a release publishes nothing. `Update-Project.ps1` warns until it has it, and warns about a project's own reference to Nerdbank.GitVersioning, which fails the build beside the template's. ([#357](https://github.com/NCodeGroup/project-template/issues/357))
- A library's Copilot setup steps and GitLab build job fetch the full history, which Nerdbank.GitVersioning needs, and ADR-0136 takes the version number from `version.json` (ADR-0138). ([#357](https://github.com/NCodeGroup/project-template/issues/357))

## [0.86.2] - 2026-11-14

### Added

- The template's ADR-0019 records that nothing requires NCode Review's "Code review" check: the person who merges waits for the review to post its findings before merging or turning on auto-merge, and decides what to do when no review comes; `tools/Set-RepositoryBaseline.ps1 -RequireChecks auto` names that record as its reason for leaving the check out. ([#361](https://github.com/NCodeGroup/project-template/issues/361), [ADR-0019](template/docs/decisions/project-template/0019-nothing-requires-the-code-review-check-the-person-who-merges-waits-for-it.md.jinja))

### Changed

- `CONTRIBUTING.md` in a new GitHub project that answers `code_review` says a maintainer merges a pull request once CI passes and NCode Review has posted its review. ([#361](https://github.com/NCodeGroup/project-template/issues/361))

## [0.86.1] - 2026-11-12

### Changed

- No change for projects made from the template. `tests/Test-Template.ps1` checks that Claude Code's and Copilot's `run-issues` and `address-feedback` settle the push branch first and check that Git runs `.githooks` right before they create a worktree, so a reordering that brings back the notices about refused Git config fails the suite. ([#347](https://github.com/NCodeGroup/project-template/issues/347))

### Fixed

- `.github/instructions/project-template.instructions.md` says that `/run-issues` runs the next entry ahead in its own worktree while a draft pull request waits in every tool, Copilot Chat and Copilot CLI included, and lands the entries one at a time, in queue order; it said Copilot runs one entry after another. ([#355](https://github.com/NCodeGroup/project-template/issues/355))

## [0.86.0] - 2026-11-12

### Added

- `/analyze-architecture` and `/analyze-decision` work in a git worktree of their own, `.claude/worktrees/<name>/` on `worktree-<name>`, in Claude Code, Copilot Chat and Copilot CLI: `ANALYSIS.md` stays untracked there and every rendered `.gitignore` ignores it, a decision record is committed there and lands with the plan made in the same worktree, `/continue-plan` lists such worktrees and `/finish-plan` removes them. ([#351](https://github.com/NCodeGroup/project-template/issues/351))
- `/run-issues` in Copilot Chat and Copilot CLI runs the next entry ahead in its own worktree while a draft pull request waits, as it does in Claude Code, and still lands the entries one at a time, in queue order. ([#352](https://github.com/NCodeGroup/project-template/issues/352))

### Changed

- The state script prints an `analyses` line, and without a plan its `next` names the open analyses with the open plans; `/analyze-decision` numbers a new record past those on the default branch and in every worktree. ([#351](https://github.com/NCodeGroup/project-template/issues/351))
- The Copilot Planner and Hybrid Planner agents state the rules for working in the plan's folder once. ([#353](https://github.com/NCodeGroup/project-template/issues/353))

## [0.85.0] - 2026-11-12

### Added

- Copilot Chat, Copilot CLI and the VS Code agents keep each plan in its own git worktree, `.claude/worktrees/<name>/` on `worktree-<name>`, as Claude Code does, so several sessions can work in one clone; a Copilot session runs each command in the plan's folder. ([#348](https://github.com/NCodeGroup/project-template/issues/348))

### Changed

- `/run-issues` and `/address-feedback` in Copilot run each entry or run in a worktree of their own and never switch or edit the main checkout, and `/run-issues` no longer needs a clean main checkout to start. ([#348](https://github.com/NCodeGroup/project-template/issues/348), [#349](https://github.com/NCodeGroup/project-template/issues/349))
- `/finish-plan` fast-forwards the default branch without switching a checkout that holds other work. ([#349](https://github.com/NCodeGroup/project-template/issues/349))
- Every rendered `.gitignore` ignores `.claude/worktrees/`, and the customization check fails a generated command that switches or creates a branch in the main checkout. ([#349](https://github.com/NCodeGroup/project-template/issues/349))

## [0.84.3] - 2026-11-11

### Changed

- The workflow commands record a Claude Code cloud session's push branch without remarking on it: a plan keeps its own branch, and `/ship-plan` names the branch it pushes to in the summary it shows before it pushes. The rule is written once, in `workflow/templates/_push-branch-session.md`.

### Fixed

- Claude Code's planning commands enable `.githooks` and record the session's push branch from the main checkout, before they enter the plan's worktree, and `/run-issues` and `/address-feedback` check the hooks before they create theirs, because Claude Code refuses any change to the clone's shared Git config from a session isolated in a worktree, as in a cloud session. When Git refuses the hooks setting anyway, a command goes on and says so only under `protect: hook`; when it refuses to record a push branch inside a worktree, the command that records one does so from the main checkout and returns.

## [0.84.2] - 2026-11-11

### Fixed

- The `ask` rules in `.claude/settings.json` match a command that mentions the root `secrets/` folder, not any text containing `secrets`. The broad pattern also matched a source folder or project named `Secrets`, such as `src/Acme.Secrets/`, so every command that touched one asked for approval, which Claude Code's allow rules and Auto mode don't override.

## [0.84.1] - 2026-11-10

### Changed

- No change for projects made from the template. CI also sets up the run-feedback end-to-end fixture with `-Scenario review-with-footer`, so a change that breaks that scenario's `footer.txt` setup fails the pull request, and `tests/Invoke-AllTests.ps1` runs that setup too ([#342](https://github.com/NCodeGroup/project-template/issues/342)).

### Fixed

- `.template/Update-Project.ps1`, when it stops on a conflict, stages every change outside the conflicting files, deletions included, as it does without a conflict. It left the files the template changed or deleted unstaged, so a `/plan-template-update` plan, whose update step runs `git add` only on the files that still exist, committed the update without its deletions. `/plan-template-update` also leaves a deletion an older target's script left unstaged unmarked, so its commit note stages it ([#339](https://github.com/NCodeGroup/project-template/issues/339)).
- `.template/Update-Project.ps1` leaves a catch-all text rule, such as `* text eol=lf`, out of the lines an adopted project's `.gitattributes` kept at adoption, as `Adopt-Project.ps1` has since 0.41.1, and says so. A project adopted before then kept the rule through every update, and because Git uses the last rule that matches, it overrode the template's binary rules: `git add` dropped the CR of each CR LF pair in an `.ico` or `.pdf` file it staged, corrupting it ([#340](https://github.com/NCodeGroup/project-template/issues/340)).

## [0.84.0] - 2026-11-10

### Changed

- No change for projects made from the template. `tests/Invoke-AllTests.ps1` also runs each end-to-end fixture setup that `.github/workflows/test-template.yml` runs, every `run: ./tests/e2e/<script>.ps1 -SetupOnly` line with its arguments, each with a `-Work` folder of its own in the run's folder, and prints their results after the suites', in the workflow's order, so a change that breaks a fixture setup fails the local run as it fails CI ([#338](https://github.com/NCodeGroup/project-template/issues/338)).

## [0.83.1] - 2026-11-10

### Changed

- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1` and `tests/e2e/Test-RunFeedback.ps1` rename `-Scenario session-footer` to `-Scenario review-with-footer`, for what it checks: that a `/review` comment the run posts with a Claude Code cloud session's footer still asks NCode Review for a review and stays as posted. The README, CONTRIBUTING and the CI job that sets up its fixture use the new name ([#337](https://github.com/NCodeGroup/project-template/issues/337)).

## [0.83.0] - 2026-11-10

### Added

- `.template/Update-Project.ps1`, when its update removes the Commit attribution check, says to drop a required `Commit attribution` check from the default branch's ruleset or branch protection, and names a `.pre-commit-config.yaml` or Git hook that still calls the removed `.githooks/commit-msg` ([ADR-0018](template/docs/decisions/project-template/0018-agent-attribution-is-avoided-not-enforced.md)).

### Changed

- **Breaking:** Agent attribution is avoided, not enforced: the settings, the rules and `/ship-plan` and `/run-issues`, which delete attribution lines from the pull request title and description they write, still keep it out, but nothing checks for it or fails a commit, push, pull request or pipeline over it. A repository whose ruleset or branch protection requires a `Commit attribution` check must drop it from the required checks, or every pull request waits for a check no workflow reports; on GitHub, run `tools/Set-RepositoryBaseline.ps1 -Repo <name> -RequireChecks 'build-and-test'` from the template's clone for a ruleset it made, or edit the ruleset ([ADR-0018](template/docs/decisions/project-template/0018-agent-attribution-is-avoided-not-enforced.md)).
- On GitLab, the always-on CI job that checks the decision index is named `decision-index`.
- New projects and adoptions require only the `build-and-test` check, and the template's GitHub CI no longer runs again when a pull request's title or description is edited.

### Removed

- `.githooks/commit-msg`, which stripped agent attribution from commit messages, and the pre-commit hook `Update-Project.ps1` and `Adopt-Project.ps1` suggested for it.
- `.template/Test-CommitAttribution.ps1` and the `Commit attribution` CI job on GitHub and GitLab.
- The workflow commands' read-back of each pull request, issue, comment and note they post, which edited out a session's attribution footer and listed what it couldn't remove.

## [0.82.0] - 2026-11-10

### Added

- `brand/`, the NCode Group logo kit: the `{N}` mark redrawn as a vector on a 64-unit grid, with a pixel-fitted drawing of its own for each of 16, 20, 24, 32, 40 and 48 pixels, in NCode Blue (`#0033CC`) for light backgrounds, a light blue for dark ones, and on blue, white and navy tiles, exported as the PNG and ICO files that NuGet, a website's favicon, GitHub, GitLab, My Apps, profile pictures, badges and social cards each ask for. `brand/build.py` draws every file and stops when one breaks its platform's limit, and `brand/README.md` says which file is for what. No change for projects made from the template.

### Changed

- `NCodeGroup.png`, the package icon a new NCode Group library gets, is the redrawn `{N}` mark in white on a blue tile at 128 by 128 pixels, the size NuGet recommends. It was a 64 by 64 picture of the mark in blue on a transparent background, which a dark theme all but hides: a contrast of 1.9 to 1 on `#1E1E1E`. The file is project-owned, so a project that already has it keeps its own; copy this version's `template/NCodeGroup.png` over it to take the new icon.

## [0.81.0] - 2026-11-10

### Added

- `/run-issues` offers at its start to fix the follow-ups in the same pull request before merge, beside filing them as issues and filing none: each entry turns its plan's own follow-ups into fix steps before its draft pull request opens, and, while its rounds of review feedback stay below `max-review-rounds`, every NCode Review finding that holds, nits, minor findings and changes outside the issue included, into fix steps pushed to the draft pull request, replying `Autopilot: fixed in <commit>` and never `Autopilot: left as a follow-up`. A follow-up it can't fix there, because its fix would edit a protected path, lies in another repository or the issue excludes it, or one found after the last round, is still filed and listed in the report, with a reply that says why ([#332](https://github.com/NCodeGroup/project-template/issues/332)).
- `/ship-plan` offers to fix follow-ups in the plan's pull request before merge, beside filing them, acting on them next and dropping them, while the plan hasn't landed: each one named becomes an escalated step of the plan, which `/replan-step` plans, and nothing is filed for it ([#332](https://github.com/NCodeGroup/project-template/issues/332)).

### Changed

- `/run-issues` words its follow-up answers by where the work lands: file them as issues; fix them in the same pull request before merge; file them and run each as a new entry of this run, which is 0.79.0's "complete them immediately" and works as before; or file none. With `follow-ups: none`, it offers to fix them in the same pull request or to list them in the report ([#332](https://github.com/NCodeGroup/project-template/issues/332)).
- `tests/e2e/Test-RunIssues.ps1 -Scenario fix-now` answers the run's question with fixing the follow-ups in the same pull request, and checks that the run fixes NCode Review's out-of-scope blocker and its nit in the draft pull request, never replies `Autopilot: left as a follow-up`, and leaves neither in the plan's `## Follow-ups`; CI runs its fixture setup. No change for projects made from the template ([#332](https://github.com/NCodeGroup/project-template/issues/332)).

## [0.80.1] - 2026-11-09

### Changed

- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1 -Scenario push-branch` runs `/run-issues` with a `push-branch:<name>` word on an `origin` whose push branch still holds the head of a pull request merged by squashing, which the `gh` stand-in serves, and checks that the run records the push branch, restarts it from its plan, pushes its commits and its fix round there, never pushes the plan's own branch, and opens its draft pull request from it; the stand-in's `gh pr view <branch>` picks a branch's open pull request over a merged one, and `gh pr list` without `--state` lists only open ones, as `gh` does; CI runs the scenario's fixture setup ([#327](https://github.com/NCodeGroup/project-template/issues/327)).

### Fixed

- `.template/Get-PlanState.ps1` no longer reads a new plan as landed right after an earlier plan's pull request from the same branch, such as a session's push branch, merged: the new plan's empty `Plan:` commit has that pull request's tree, so the script printed `landed: yes`, that pull request on its `pr` line and `next: finish-plan` until the plan's first step changed a file. A merged pull request or merge request whose head doesn't hold `HEAD` now counts by its tree only when `HEAD` changes a file since it left the default branch. Projects get it with `.\.template\Update-Project.ps1` ([#327](https://github.com/NCodeGroup/project-template/issues/327)).

## [0.80.0] - 2026-11-09

### Added

- `tools/Set-RepositoryBaseline.ps1` allows, in the event policy "Allow pull_request_target for code review", every event the code-review workflows' top-level `on:` keys name, besides `pull_request_target` and `issue_comment`, so a trigger a project adds to its `.github/workflows/code-review.yml`, such as `workflow_dispatch`, isn't blocked by the policy. Another active policy, the repository's or the organization's, counts as already allowing them only when it allows every one of those events for both files, so one that allows only `pull_request_target` no longer stops the script from creating its own; `-OrganizationPolicy` checks an organization's other policies for `pull_request_target` and `issue_comment` the same way. A file whose content it can't read, such as one over 1 MB, is named in the policy's line. A project that adds one reruns `tools/Set-RepositoryBaseline.ps1 -Repo <name>` from a clone of the template, which updates the policy ([#323](https://github.com/NCodeGroup/project-template/issues/323)).

### Fixed

- `tools/Set-RepositoryBaseline.ps1` updates its own event policy, "Allow pull_request_target for code review", in place when it is disabled or in evaluate mode, doesn't allow an event the code-review workflows start on, or doesn't cover both workflows, keeping any other event it allows, and says what was wrong, also when GitHub refuses the update. It left such a policy alone and reported "left alone", so a disabled one kept a public repository's automatic reviews blocked from December 2, 2026. One that does its job is reported as already set, and `-OrganizationPolicy` does the same for the organization's policy of that name, which must also cover every repository ([#324](https://github.com/NCodeGroup/project-template/issues/324)).
- `tools/Set-RepositoryBaseline.ps1` says in a repository's event policy line when it couldn't read the organization's Actions policies for a reason other than HTTP 403 or 404, such as a server error, no response or an answer that isn't JSON. It took every such failure for "no organization policy" and created a repository policy without saying why ([#325](https://github.com/NCodeGroup/project-template/issues/325)).

## [0.79.1] - 2026-11-09

### Fixed

- `tools/Set-RepositoryBaseline.ps1 -OrganizationPolicy` says that organization event policies need GitHub Team or above, and to run the script for each repository instead, with `-Repo <name>`, or with `-All` once its `-WhatIf` looks right, when GitHub refuses the organization's policies for its plan, such as with `HTTP 403: Upgrade to GitHub Team to enable this feature.` on GitHub Free. It asked for an organization owner with the `admin:org` scope instead, which the owner running it already was. A repository's own policy, which `-Repo` and `-All` create, works on every plan, so a public project on GitHub Free that answers `code_review` runs `tools/Set-RepositoryBaseline.ps1 -Repo <name>` from a clone of the template before December 2, 2026. Any other refusal still names the owner role and the `admin:org` scope, and the run still exits 1 ([#329](https://github.com/NCodeGroup/project-template/issues/329)).

## [0.79.0] - 2026-11-09

### Added

- `/run-issues` offers a third answer for the follow-ups at its start, complete them immediately, beside filing them and filing none, as `/ship-plan` offers to act on them next: each landed entry's follow-ups are filed marked ` — next`, and once `/finish-plan` has run for the entry, each filed issue joins the run's queue as an entry of its own and lands like any other, while the run has taken fewer than five entries; the report names the rest with the commands that plan them. It is offered with `follow-ups: issues` ([#321](https://github.com/NCodeGroup/project-template/issues/321)).

## [0.78.0] - 2026-11-09

### Added

- A session whose host made a branch for it and limits its pushes to that branch, such as a Claude Code cloud session's `claude/<words>-<id>` branch, lands plans through it: `/ship-plan` pushes the plan's own branch to it with `git push -u origin "HEAD:refs/heads/<branch>"` and opens the pull request from it, `/run-issues` lands its entries through it one open pull request at a time, and `/address-feedback` and `/run-feedback` work only on a pull request from it. Plans keep their own branch names, `worktree-<name>`, `worktree-issue-<number>` and `issue-<number>`, which stay the default. The session takes the branch from its own instructions or from a `push-branch:<name>` word in the request, never from a branch's name or a `claude/` prefix, and records it in the clone's Git config as `plan.pushBranch`; `push-branch:none` clears it ([#320](https://github.com/NCodeGroup/project-template/issues/320), [ADR-0004](template/docs/decisions/project-template/0004-trunk-based-development-on-the-default-branch.md)).
- `.template/Get-PlanState.ps1` prints `push-branch`, the clone's `plan.pushBranch` setting or `invalid`; `pr-branch`, the branch on `origin` the plan's pull request comes from: its upstream once pushed, else the push branch, else the plan's branch; and `pr-branch-state`, which says whether that branch can take the plan: `new`, `ours`, `landed`, `busy <number>`, `other` or `unknown` ([#320](https://github.com/NCodeGroup/project-template/issues/320)).

### Changed

- `.template/Get-PlanState.ps1` reads the plan's pull request from the branch it was pushed to, not only from the local branch's name, so `/ship-plan`, `/continue-plan` and `/finish-plan` find it after a push to a push branch, and leaves out the pull requests other plans opened from that branch ([#320](https://github.com/NCodeGroup/project-template/issues/320)).
- When a push branch on `origin` still holds a merged pull request's work, because the host didn't delete it, `/ship-plan` deletes it there before it pushes the next plan, so each pull request starts from the default branch; it stops, pushing nothing, when the branch carries another open pull request or work that hasn't landed, and under `integrate: direct`. `/finish-plan` never deletes the session's push branch ([#320](https://github.com/NCodeGroup/project-template/issues/320), [ADR-0004](template/docs/decisions/project-template/0004-trunk-based-development-on-the-default-branch.md)).

## [0.77.0] - 2026-11-09

### Added

- `tools/Set-RepositoryBaseline.ps1` gives a public repository that has `.github/workflows/code-review.yml` or `code-review-auto-merge.yml` the Actions event policy "Allow pull_request_target for code review", which allows `pull_request_target` and `issue_comment` for those two workflows alone, unless a policy of the repository or its organization allows the event already. From December 2, 2026, GitHub's default policy blocks `pull_request_target` in a public repository without one, which would stop every automatic review and every NCode Review pin bump's auto-merge. `-OrganizationPolicy -Owner <organization>`, run once by an organization owner with the `admin:org` scope, creates the same policy for every repository of the organization instead, and `-WhatIf` prints the policy it would post. A public project that answers `code_review` reruns `tools/Set-RepositoryBaseline.ps1 -Repo <name>` from a clone of the template, has an organization owner run `-OrganizationPolicy`, or allows `pull_request_target` for the two workflows by hand, before December 2, 2026 ([#317](https://github.com/NCodeGroup/project-template/issues/317)).

## [0.76.1] - 2026-11-09

### Added

- `.template/install-nvs.sh`, for a project that answers `uses_node`, is the one nvs installer outside Windows: it clones nvs at the v1.7.1 tag and checks its commit, does nothing when nvs is already there, and edits no profile. `Initialize-Nvs.ps1`, GitLab CI and `.claude/hooks/ensure-nvs.sh` run it, in place of the three pinned clones and the unpinned install command they carried ([#307](https://github.com/NCodeGroup/project-template/issues/307), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

### Changed

- `.template/Use-Node.ps1`, the `prelude` of a project that uses Node.js, and `.template/use-node.sh` check the `node` on `PATH` first and accept it when `node --version`, without its leading `v`, is the version `.node-version` names or starts with it and a dot, so `26` accepts 26.1.0 and `26.1` accepts 26.1.4 but not 26.10.0. Only otherwise do they select it through nvs, and when that fails too they stop with one message naming `Initialize-Nvs.ps1`. `Initialize-Nvs.ps1` installs nvs through `install-nvs.sh` on Linux and macOS, and on Windows names `winget install --id jasongin.nvs -e --version 1.7.1`, as `USAGE.md` now does. `.claude/hooks/ensure-nvs.sh` installs nvs only when the session's Node.js is another release, and GitLab CI only when the job image's is. ADR-0200 and the Node.js rules say that every environment installs the `.node-version` release its own way and the selector checks it ([#307](https://github.com/NCodeGroup/project-template/issues/307), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

### Fixed

- The prelude no longer stops every Done-when command and gate in Copilot's cloud agent, which installs Node.js with `actions/setup-node` and has no nvs: `Use-Node.ps1` threw "nvs is not installed" even when the `.node-version` release was on `PATH`. `Use-Node.ps1` reports an empty `.node-version` as such instead of "You cannot call a method on a null-valued expression", and `use-node.sh` no longer ends a `set -eo pipefail` shell, such as GitHub Actions' bash, before it prints why it stopped. `tests/Test-NodeSetup.ps1` runs both selectors against stub nvs and node binaries with a `PATH` of the system folders alone ([#307](https://github.com/NCodeGroup/project-template/issues/307)).

## [0.76.0] - 2026-11-09

### Added

- A project decides which tools its Claude Code cloud sessions bootstrap, through scripts in `.claude/hooks/`: the `SessionStart` hook in `.claude/settings.json` runs `.claude/hooks/session-start.sh`, with a timeout of 600 seconds, which in a cloud session runs every `.claude/hooks/ensure-*.sh` in name order, each for at most `ENSURE_SCRIPT_TIMEOUT` seconds (240 by default), goes on past one that fails or times out and names it, and never fails the session. A project adds a tool by adding `.claude/hooks/ensure-<tool>.sh`, which template updates leave alone. The template ships `ensure-pwsh.sh`, as before, and, for a project that answers `uses_node`, `ensure-nvs.sh`, which clones nvs pinned to the v1.7.1 tag's commit, installs and links the `.node-version` Node.js, and puts it first on `PATH` for the session's later commands, so the `Use-Node.ps1` prelude selects it there as on a developer's PC. `tests/Test-EnsureTools.ps1` checks both scripts with stand-ins. Projects get them with `.\.template\Update-Project.ps1`, which merges the new hook command into the project's `.claude/settings.json` ([ADR-0017](template/docs/decisions/project-template/0017-cloud-sessions-bootstrap-their-tools-through-ensure-scripts.md)).

## [0.75.6] - 2026-11-09

### Changed

- No change for projects made from the template. Every file and folder name under `template/` is plain: the 79 names that held a Copier condition, such as `{% if stack == 'dotnet' %}global.json{% endif %}`, lost it, and their conditions are `_exclude` entries in `copier.yml`, so a project gets exactly the files it got before, and an update from an earlier version changes nothing it didn't. No path in the repository holds a Jinja tag, and the longest is 141 characters instead of 200, so the repository checks out the same on Windows, Linux and macOS, with no setting such as `core.longpaths`. `tests/Test-WindowsFileNames.ps1` fails a path that holds a Jinja tag or is longer than 160 characters, and the new `tests/Compare-Renders.ps1 -Base <commit>` checks that the working tree's template renders, and updates a project, exactly as the template at that commit does.

## [0.75.5] - 2026-11-09

### Fixed

- `.github/instructions/project-template.instructions.md` no longer says that `git push` always asks for approval; `.claude/settings.json` has let it run without asking since v0.69.0. It now says not to count on an approval prompt to stop a push, because `git push` can run without one, so the check of the unpushed commits is what catches an unexpected push. `/ship-plan`, `/run-issues` and Copilot's `/address-feedback` no longer say that `git push` may still ask for its own approval: they say that after the yes to their summary, no prompt stops a push. `tests/Test-Template.ps1` fails when a rule or command says again that `git push` asks, and its check that a prelude command that writes an error ends the output with `prelude failed` no longer fails now and then: it reads that last line from the child PowerShell's standard output alone, because the error on its standard error could arrive after it ([#308](https://github.com/NCodeGroup/project-template/issues/308)).

## [0.75.4] - 2026-11-09

### Changed

- On GitHub, the template's `.github/workflows/tag-release.yml` is named Tag and publish release instead of Release, so the Actions tab no longer lists it beside a project's own workflow of that name. A first job with only `contents: read`, whose checkout keeps no token, reads `release` from `AGENTS.md`'s Landing section through the new `-Policy` switch of `.template/Publish-Release.ps1`, and the job that tags and publishes, with `contents: write` and `actions: write`, runs only with `release: tag` or `tag+release`; with `release: none`, no job holds a write permission ([#309](https://github.com/NCodeGroup/project-template/issues/309), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md.jinja)).

### Fixed

- A project's decision records cite only records it has: ADR-0016 names ADR-0137 only in a .NET library on GitHub, and says for every project that the release script starts its `.github/workflows/publish.yml` through `workflow_dispatch`; ADR-0008, ADR-0015, ADR-0100, ADR-0116, ADR-0117 and ADR-0136 cite ADR-0108, ADR-0130, ADR-0131, ADR-0135, ADR-0136, ADR-0143 and ADR-0200 only in the projects that have them; and the decision index and ADR-0012 use ADR-0004, which every project has, as their example. The warning `Update-Project.ps1` and `Adopt-Project.ps1` print for a `publish.yml` without a `workflow_dispatch` trigger names ADR-0137 as the template's, which a .NET library on GitHub has ([#311](https://github.com/NCodeGroup/project-template/issues/311)).

## [0.75.3] - 2026-11-09

### Changed

- No change for projects made from the template. The help text of `tests/Test-WindowsFileNames.ps1` wraps its description at 100 characters instead of uneven widths past 120, and its `Get-WindowsNameProblem` names `Test-WindowsName` in `template/.template/Update-Project.ps1` as the copy of its rules to change with it; `Test-WindowsName` already pointed back to it ([#306](https://github.com/NCodeGroup/project-template/issues/306)).

## [0.75.2] - 2026-11-09

### Fixed

- On Windows, `Update-Project.ps1` stops before it changes anything when the project is on a template version Git for Windows can't check out, such as v0.69.0 to v0.75.0, whose `uses_node` file names held a `|`: it names the path and says to update once from Linux, macOS or WSL, instead of failing in `copier recopy` with Copier's `invalid path` error. A project on v0.69.0 to v0.75.0 gets the stop when it updates to v0.75.2 or later, because its own script hands the update over to that version's ([#305](https://github.com/NCodeGroup/project-template/issues/305)).

## [0.75.1] - 2026-11-09

### Fixed

- A project can be made, updated and adopted on Windows again: from v0.69.0 the template's names for the five files a project that answers `uses_node` gets, `.node-version`, `.template/Initialize-Nvs.ps1`, `.template/Use-Node.ps1`, `.template/use-node.sh` and ADR-0200, held a `|`, a character Windows forbids in file names, so Git for Windows refused to check the template out and `New-Project.ps1`, `Update-Project.ps1` and `Adopt-Project.ps1` stopped before changing anything. The files and what they hold are unchanged, and this repository's CI now fails any path Windows can't check out, through `tests/Test-WindowsFileNames.ps1`. A project on v0.69.0 to v0.75.0 still can't update on Windows, because the update checks out the project's own version first: update it once from Linux, macOS or WSL ([#302](https://github.com/NCodeGroup/project-template/issues/302)).

## [0.75.0] - 2026-11-09

### Changed

- GitLab CI for a PowerShell project runs in the `mcr.microsoft.com/dotnet/sdk:10.0` image, which the `Commit attribution` job also uses and which has a supported PowerShell, Git and curl, instead of `mcr.microsoft.com/powershell:lts`, last built with PowerShell 7.2, past its end of support; with `uses_node` it installs nothing with `apt-get` before nvs ([#297](https://github.com/NCodeGroup/project-template/issues/297), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

- GitLab CI for the `other` stack with `uses_node` runs in the `node:lts` image instead of `alpine:3`, installs nvs v1.7.1, pinned to its commit, and selects the Node.js `.node-version` names before the build, as for every other stack; without `uses_node` it keeps `alpine:3` ([#298](https://github.com/NCodeGroup/project-template/issues/298), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

- The warning `Update-Project.ps1` and `Adopt-Project.ps1` print for a `.github/workflows/publish.yml` without a `workflow_dispatch` trigger points at the `publish.yml` the template gives a .NET library on GitHub and at ADR-0137, not at one release's changelog section ([#299](https://github.com/NCodeGroup/project-template/issues/299)).

## [0.74.0] - 2026-11-08

### Added

- `/ship-plan` offers a third answer for a plan's follow-ups, act on them next, beside filing them for later and dropping them: each follow-up you name, or all of them, is still filed as an issue and marked ` — next` in `PLAN.md`, and `/finish-plan` then ends with `/plan-issue #<number>` for each, and `/run-issues` with all of them when the project lands through pull requests, so the work starts while the plan's context is fresh. It is offered with `follow-ups: issues`; the Landing section gains no new value ([#295](https://github.com/NCodeGroup/project-template/issues/295)).

## [0.73.0] - 2026-11-08

### Added

- `Adopt-Project.ps1` warns, word for word as `Update-Project.ps1` does, when the repository keeps its own `.github/workflows/publish.yml` without a `workflow_dispatch` trigger: the Release workflow, `tag-release.yml`, starts `publish.yml` through that trigger, so until it has one, a release ships no packages ([#294](https://github.com/NCodeGroup/project-template/issues/294)).

### Changed

- GitLab CI for a .NET, Python or PowerShell project that answers `uses_node` installs nvs v1.7.1, pinned to its commit, and selects the Node.js `.node-version` names before the build, as for a Node.js project; in the PowerShell image, which has neither, it installs Git and curl first ([#290](https://github.com/NCodeGroup/project-template/issues/290), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

## [0.72.0] - 2026-11-08

### Added

- A GitHub project gets `.github/workflows/tag-release.yml`, template-owned, which runs `.template/Publish-Release.ps1` on each push to `main`: with `release: tag` or `tag+release` in `AGENTS.md`'s Landing section, it tags the commit a pull request merged as with the plan's version and, with `tag+release`, publishes the GitHub release through GitHub's REST API, so a plan landed from a Claude Code cloud session needs nobody to run anything after the merge. The version is the changelog's newest release section or, in a pre-release project, whose changelog has none, the `Release:` line of the merged pull request's description, with `## [Unreleased]` as the release notes; a `Release:` line that disagrees with the changelog fails the run. It never moves a tag or changes a release, and a failed run is retried with Re-run failed jobs in the Actions tab ([#292](https://github.com/NCodeGroup/project-template/issues/292), [ADR-0016](template/docs/decisions/project-template/0016-releases-are-tagged-and-published-when-their-pull-request-merges.md)).

### Changed

- **Breaking:** A .NET library's `publish.yml` must also run on `workflow_dispatch`: the Release workflow publishes each release with the workflow's token, which starts no other workflow, and then starts `publish.yml` through `workflow_dispatch`. Until an existing project adds the trigger, the Release workflow publishes the release, then fails and names the change, and no package ships. `publish.yml` is the project's, so updates never change it: add `workflow_dispatch:` with a required string input `tag` to its `on:` section, set the `TAG` of the step that reads the version to `${{ github.event.release.tag_name || inputs.tag }}` and write `"tag=$env:TAG" >> $env:GITHUB_OUTPUT` there, and give the checkout `ref: refs/tags/${{ steps.version.outputs.tag }}`, as the template's `publish.yml` does. `Update-Project.ps1` shows the template's change to it and warns while the trigger is missing ([#292](https://github.com/NCodeGroup/project-template/issues/292), [ADR-0137](template/docs/decisions/project-template/0137-the-release-workflow-starts-package-publishing.md)).

- `/ship-plan` writes the plan's version into the pull request description as a `Release: <version>` line, and sets that line again on the open pull request after a renumber; run after the merge, it finds the tag and the release the Release workflow made and only closes the plan's issues and files its follow-ups ([#292](https://github.com/NCodeGroup/project-template/issues/292)).

## [0.71.0] - 2026-11-08

### Added

- `Adopt-Project.ps1` answers `uses_node` for a .NET, Python or other repository with a `package.json` within two folders of the root, or a `.nvmrc` or `.node-version` at the root, and gives `.node-version` the version a `.nvmrc` names when the repository has no `.node-version`; an existing `.node-version` is kept ([#287](https://github.com/NCodeGroup/project-template/issues/287), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

### Changed

- CI and the Copilot setup workflow on GitHub set up the Node.js `.node-version` names for every stack that answers `uses_node`, not only Node.js, and the setup workflow runs when `.node-version` changes ([#286](https://github.com/NCodeGroup/project-template/issues/286)).

- GitLab CI for a Node.js project installs nvs v1.7.1, pinned to its commit, and selects the Node.js `.node-version` names, so CI and developers' PCs run the same version; a Bun project keeps the `oven/bun:1` image ([#285](https://github.com/NCodeGroup/project-template/issues/285), [ADR-0200](template/docs/decisions/project-template/0200-nodejs-comes-from-nvs-and-a-node-version-file.md)).

### Fixed

- `Update-Project.ps1` renders the template's changes to project-owned files with `pre-release: tracked` unless the project's `AGENTS.md` says `pre-release: untracked`, so a released project is no longer shown pre-release wording to copy ([#281](https://github.com/NCodeGroup/project-template/issues/281)).

## [0.70.0] - 2026-11-08

### Added

- A `SessionStart` hook in `.claude/settings.json` runs `.claude/hooks/ensure-pwsh.sh`, so a Claude Code cloud session has `pwsh` without stopping to ask to install it. In a cloud session (`CLAUDE_CODE_REMOTE=true`) whose container lacks `pwsh`, the script installs the pinned PowerShell package from Microsoft's apt repository, which a cloud session's default network reaches, after checking its SHA-256; it supports Ubuntu 24.04 x86_64 and elsewhere prints one line and exits 0. It does nothing on a developer's own machine or when `pwsh` is already there, such as after a cloud environment's setup script installed it, and it never fails the session. `tests/Test-EnsurePwsh.ps1` checks the script's paths and the hook's entry in both settings files. Projects get them with `.\.template\Update-Project.ps1`, which merges the hook into the project's `.claude/settings.json`.

## [0.69.0] - 2026-11-08

### Added

- A new `uses_node` answer, asked for every stack and yes by default for Node.js, decides the Node.js setup on the PC and in the repository, so a .NET or Python project with a frontend gets the same `.node-version`, scripts, agent rules and prelude as a Node.js project. CI sets up Node.js only for Node.js projects so far.

- `.node-version`, a project-owned file holding the Node.js major version, `26`, which nvs, `actions/setup-node` and the scripts below read, so one file names the version everywhere.

- `.template/Initialize-Nvs.ps1` sets nvs up once per PC in `~/.bashrc` and the PowerShell profile, is safe to run again, and installs the `.node-version` release.

- `.template/Use-Node.ps1` and `.template/use-node.sh` put the `.node-version` Node.js on `PATH` in a shell that loads no profile, which is why agents no longer find `node` missing.

- The Node.js rules in `.github/instructions/project-template.instructions.md` tell an agent how to get `node` on `PATH` and which scripts to run.

- ADR-0200 records the standard: nvs, `.node-version` and the scripts.

- A new project's `AGENTS.md` sets `prelude: ./.template/Use-Node.ps1`, so Node.js is on `PATH` before every gate and Done-when command.

### Changed

- GitHub CI and `copilot-setup-steps.yml` of a Node.js project read `.node-version` instead of `lts/*`, and the setup workflow's path filters list it.

- No change for projects made from the template. `tests/Test-NodeSetup.ps1` checks the Node.js scripts against stand-ins for nvs, and `tests/Test-Template.ps1` has new checks for the `uses_node` answer and the files it adds.

- `.claude/settings.json`, a merged file, allows every Bash and PowerShell command without asking, so a session no longer stops on each command. The default stance is allow everything, with a deny list for the exceptions: `git push`, `git tag` and `gh release create` run without asking too, and the template's `ask` rules for `git push` are removed. The `deny` rules for `.env` and `secrets/` still apply, because they take precedence over an allow rule. Because `deny` covers the Read tool only, new `ask` rules make any Bash or PowerShell command that mentions `.env` or `secrets`, such as `cat .env` or `ls .\secrets`, ask for approval first. The rules match the command's text, so they slow a careless read but do not block a determined one; a sandbox or a PreToolUse hook enforces.

- An existing project is asked `uses_node` on update, yes by default for a Node.js project. `AGENTS.md` and `.node-version` are project-owned, so add `.node-version` (one line, the Node.js major version, such as `26`) and set `prelude: ./.template/Use-Node.ps1` in the Landing section of `AGENTS.md` yourself, then run `./.template/Initialize-Nvs.ps1` once per PC.

## [0.68.4] - 2026-11-08

### Changed

- `/run-issues` and `/run-feedback`, in Claude Code and Copilot, post `/review` as a top-level comment after each push of fix steps and leave it as posted, with whatever footer the session's tooling appends, such as a Claude Code cloud session's `---` line and `_Generated by [Claude Code](…)_`: NCode Review v1.1.2, which `code-review.yml` pins, reads the command from the comment's first line and sets aside everything from a `---` line on. The read-back that removes agent attribution from every other description, issue and comment leaves a `/review` comment alone, no command deletes a `/review` comment or asks the maintainer to post one, and the header of `code-review.yml`, the README, USAGE and ADR-0002 say so. The `-Scenario session-footer` runs of `tests/e2e/Test-RunIssues.ps1` and `Test-RunFeedback.ps1` check that each `/review` comment keeps its footer and still starts the review, and the `gh` stand-in refuses a comment's delete and an edit of a `/review` comment ([#279](https://github.com/NCodeGroup/project-template/issues/279)).

## [0.68.3] - 2026-11-08

### Fixed

- `.template/Update-Project.ps1` stages only what an update changes: the tracked files with `git add -u` and each file the update adds by name, never with `git add -A`. From the reset of the template-owned files to the end of the run, `.git/info/exclude` holds a copy of the project's whole `.gitignore`, an adopted project's kept lines included, so a folder only those lines ignore, such as `node_modules/`, `.turbo/` or `dist/` in a checkout with a frontend installed and built, is never staged or committed, and the update doesn't stall staging it. A file the project ignored when the update started stays unstaged when the updated `.gitignore` doesn't ignore it. An update that stops on a conflict stages the files it added and says to finish with `git add -u`. The update to this version runs it, because a project's script hands the update over to the target version's copy ([#275](https://github.com/NCodeGroup/project-template/issues/275)).

## [0.68.2] - 2026-11-08

### Fixed

- The Entity Framework Core rule in `.github/instructions/csharp.instructions.md` and item 8 of ADR-0143 (.NET) keep a pre-release project's `InitialCreate` migration for each context in `Migrations/<Name>`, the context's class name without its `DbContext` or `Context` suffix, such as `Migrations/OpenId` for `OpenIdDbContext`, and regenerate it with `dotnet ef migrations add InitialCreate --context <Context> --output-dir Migrations/<Name>`. A folder named for the class becomes a namespace segment that hides the class from the scaffolded code, which then fails to compile with CS0118. A project whose migrations are in `Migrations/<Context>` deletes that folder and runs the command. Projects get them with `.\.template\Update-Project.ps1` ([#273](https://github.com/NCodeGroup/project-template/issues/273)).

- `.github/workflows/copilot-setup-steps.yml` (GitHub, with Copilot) runs on a push to `main` or a pull request that changes it or a file its steps run, for .NET the `.github/actions/install-dotnet` action and `build/Get-TestRuntimes.ps1`, so a change to the .NET setup, such as a Dependabot bump of the action's `actions/setup-dotnet` pins, shows whether the Copilot setup still works before a session needs it. Its header says that a step that runs a file of the repository adds that file to both `paths` lists, and the action's header says that a workflow whose triggers list `paths` lists the action and the script. Projects get them with `.\.template\Update-Project.ps1`, which merges them with the project's own edits ([#274](https://github.com/NCodeGroup/project-template/issues/274)).

## [0.68.1] - 2026-11-07

### Changed

- No change for projects made from the template. Every end-to-end test, `tests/e2e/Test-AddressFeedback.ps1`, `Test-AddressFeedbackGitLab.ps1`, `Test-RunFeedback.ps1` and `Test-RunIssues.ps1`, takes `-Tool copilot` to run its prompts in the Copilot CLI (`copilot -p`) instead of Claude Code, on the same fixture and with the same checks, so a model runs the Copilot copies of `/address-feedback`, `/run-feedback` and `/run-issues`; `Test-AddressFeedback.ps1 -Tool copilot -Scenario resume-claude` has Copilot move a Claude Code run's worktree into the main checkout and finish it, and `-Scenario resume-claude` names the scenario whose stopped run Claude Code left. The runner, `tests/e2e/Agent.ps1`, gives a Copilot session a `COPILOT_HOME` of its own, no GitHub MCP server and the token it reads before the `gh` stand-in shadows `gh`, and checks that the session ran the project's skill; `-Model` picks either tool's model, `-MaxBudgetUsd` also caps a Copilot session, in AI credits, `-TimeoutMinutes` (45 by default) stops a `claude` or `copilot` call that runs longer, with its child processes, and `tests/Test-AgentRunner.ps1` checks the runner against stand-ins for both CLIs. The fixture project has both tools' commands, and each `-SetupOnly` checks that both copies hold what its checks read. The check that `/address-feedback #2` stopped on its branch name also requires no `feedback-2` or `worktree-feedback-2` branch, the main checkout on `main` and no `PLAN.md`, so a Copilot run that stopped on a leftover checkout fails it ([#270](https://github.com/NCodeGroup/project-template/issues/270)).

## [0.68.0] - 2026-11-07

### Added

- `/address-feedback <number>` finishes a run on that pull request that the other tool stopped. Claude Code moves a Copilot run's `feedback-<number>` branch, with its `PLAN.md`, into the worktree `.claude/worktrees/feedback-<number>` and switches the folder it was checked out in to the default branch; Copilot moves a Claude Code run's `worktree-feedback-<number>` branch, with its `PLAN.md`, into the open folder as `feedback-<number>` and removes the worktree, never by force. Each stops when the run's checkout has uncommitted changes or holds another pull request's plan, and the move changes none of the run's commits and no line of its plan, so switching tools in the middle of a run strands nothing. `/run-feedback <number>` does the same in its first pass. Projects get it with `.\.template\Update-Project.ps1` ([#267](https://github.com/NCodeGroup/project-template/issues/267)).

### Changed

- No change for projects made from the template. `tests/e2e/Test-AddressFeedback.ps1 -Scenario resume` runs `/address-feedback #1` on a run that stopped once its plan was reviewed, and `-Scenario resume-copilot` on the same run left on Copilot's `feedback-1` branch in the main checkout; each checks that the run pushes the stopped run's step as it was, names that commit in the writer's reply, answers the plan's other items and leaves no checkout behind. CI sets up both fixtures, and every setup checks that the state script still sends a stopped run to `/address-feedback 1` once each tool's resume has moved it ([#266](https://github.com/NCodeGroup/project-template/issues/266), [#267](https://github.com/NCodeGroup/project-template/issues/267)).

## [0.67.0] - 2026-11-07

### Added

- `.github/actions/install-dotnet` (.NET, GitHub), a composite action, installs the SDK `global.json` selects and then the runtimes `build/Get-TestRuntimes.ps1` names with `actions/setup-dotnet`. `ci.yml`, `copilot-setup-steps.yml` and a library's `publish.yml` call it right after their checkout, and a project's own workflows that build or test call it the same way, so the .NET setup lives in one place. It is a merged file, and for .NET `.github/dependabot.yml`'s `github-actions` entry reads `.github/actions/*` beside the workflows, so the project's Dependabot moves the action's `actions/setup-dotnet` pins. Projects get it with `.\.template\Update-Project.ps1`, which lists the template's change to a library's own `publish.yml` ([#263](https://github.com/NCodeGroup/project-template/issues/263)).

### Changed

- ADR-0008, `build/Get-TestRuntimes.ps1`'s help and `build/Install-Dotnet.ps1`'s help say the `.github/actions/install-dotnet` action installs the SDK and the test runtimes on GitHub, and that the project's Dependabot moves the pins in it as in the CI workflow. Projects get them with `.\.template\Update-Project.ps1` ([#263](https://github.com/NCodeGroup/project-template/issues/263)).

- `build/Install-Dotnet.ps1` (.NET) gives up on a request after 30 seconds without an answer, or 60 seconds without more of a download, so a download that stalls partway fails, and tries a failed request twice more, after 5 and then 10 seconds, or after the `Retry-After` a 429 or 503 gives, up to 60 seconds, each plus up to a second at random so that clients that failed together don't retry together; a client error other than 408 or 429 fails at once. The script names these limits once, at its top. It needs PowerShell 7.4 or later, and `tests/Test-TemplateDotnet.ps1` checks the timeouts, the retries and how it finds the installation against its offline stand-ins. Projects get it with `.\.template\Update-Project.ps1` ([#263](https://github.com/NCodeGroup/project-template/issues/263), [#264](https://github.com/NCodeGroup/project-template/pull/264)).

## [0.66.0] - 2026-11-07

### Added

- `/address-feedback <number>` finishes a run on that pull request that stopped, such as on a question for you or a step that needs re-planning: it resumes the run's worktree in Claude Code, or its `feedback-<number>` branch in Copilot, with its commits and `PLAN.md`, carries on from the stage where the run stopped, pushes to the pull request's branch and replies to the items the plan's `## Feedback` section names. Once the pull request is merged or closed, it offers to discard the run instead. `/run-feedback <number>` resumes it the same way in its first pass. Each tool finishes its own runs. Projects get it with `.\.template\Update-Project.ps1` ([#259](https://github.com/NCodeGroup/project-template/issues/259)).

### Changed

- No change for projects made from the template. `tests/Test-PlanState.ps1` checks a feedback plan's state on GitHub and GitLab, `tests/Test-Template.ps1` checks the resume and the redirects in every copy, and the end-to-end setups `tests/e2e/Test-AddressFeedback.ps1 -SetupOnly` and `tests/e2e/Test-AddressFeedbackGitLab.ps1 -SetupOnly` check that the state script sends a stopped run's reviewed plan back to `/address-feedback` ([#259](https://github.com/NCodeGroup/project-template/issues/259)).

### Fixed

- A plan that `/address-feedback` writes names its pull request on a `Pull request:` line and the commit the run started from on a `Start:` line. `.template/Get-PlanState.ps1` prints that number as `feedback`, reads that pull request's state by its number on the `pr` line, prints `conflicts: -` for it, and names `address-feedback <number>` as `next` once its steps are done and reviewed, never `ship-plan`, or a `none` that says `address-feedback <number>` discards the run once the pull request is merged or closed. `/continue-plan` names `/address-feedback <number>` for such a plan, and `/ship-plan`, `/finish-plan` and `/review-plan-diff` send it there, so a stopped run's fixes reach the reviewed pull request's branch with a reply on each item, never a pull request of their own. Projects get it with `.\.template\Update-Project.ps1` ([#259](https://github.com/NCodeGroup/project-template/issues/259)).

- `/address-feedback` fetches the pull request's branch before it compares the run's commits with it, so its protected-file check and its check for someone else's push see the branch as it is on `origin`, and it fetches again right before the push. When someone pushed to that branch during the run, it stops and says how to go on: merge `origin/<head>` into the run's checkout, never by a rebase or a force-push, then run `/address-feedback <number>` again. A resumed run whose `next` is one the run stops on, such as `none the plan has no steps`, stops before it asks to go ahead. Projects get it with `.\.template\Update-Project.ps1` ([#259](https://github.com/NCodeGroup/project-template/issues/259)).

## [0.65.0] - 2026-11-07

### Added

- `build/Install-Dotnet.ps1` (.NET) installs the SDK `global.json` selects, honouring its `rollForward` policy as `actions/setup-dotnet` does, then the runtimes `build/Get-TestRuntimes.ps1` names, taking each from Microsoft's release metadata and only once its download matches the SHA-512 that metadata gives. `.gitlab-ci.yml` runs it before the build, so a GitLab project builds with the SDK a GitHub one does, and a test project that targets an older .NET runs there too ([#255](https://github.com/NCodeGroup/project-template/issues/255), [#260](https://github.com/NCodeGroup/project-template/issues/260)).

### Changed

- ADR-0008 says CI installs the SDK `global.json` selects under its `rollForward` policy, with `actions/setup-dotnet` on GitHub and `build/Install-Dotnet.ps1` on GitLab, and that the SDK under `latestFeature`, the test runtimes and GitLab's `mcr.microsoft.com/dotnet/sdk:10.0` image, which supplies git and PowerShell, follow their newest release. `CONTRIBUTING.md` points at `build/Install-Dotnet.ps1` to install the SDK and runtimes locally ([#255](https://github.com/NCodeGroup/project-template/issues/255), [#260](https://github.com/NCodeGroup/project-template/issues/260)).

## [0.64.1] - 2026-11-07

### Changed

- ADR-0143 and the Entity Framework Core section of `csharp.instructions.md` (.NET) name a pre-release project's one initial migration per database context `InitialCreate`, the name EF Core's documentation gives a project's first migration, keep it in the context's own folder `Migrations/<Context>`, and regenerate it on each model change with `dotnet ef migrations add InitialCreate --context <Context> --output-dir Migrations/<Context>`, which works as written with one context or several. Projects get them with `.\.template\Update-Project.ps1` ([#262](https://github.com/NCodeGroup/project-template/issues/262)).

## [0.64.0] - 2026-11-07

### Added

- `/address-feedback` and `/run-feedback` run in Copilot Chat and Copilot CLI too, from two new templates, `address-feedback-copilot` and `run-feedback-copilot`: they take the same requests, judge each open review thread, top-level comment and review summary against the code, push the fixes to the pull request's branch, never forced, and reply to each item starting with `Autopilot:`. A pass works in the open folder instead of a worktree: it needs a clean working tree and no `PLAN.md`, works on a branch `feedback-<number>` made from the pull request's branch, and once its fixes are pushed switches back to the branch you had checked out and deletes `feedback-<number>`; a stop after its plan is written leaves that branch checked out for `/continue-plan`. `/run-feedback` waits between passes with a foreground sleep. Run them in a Local session in Copilot Chat, or a Copilot CLI session started on Opus, without approval prompts (Bypass Approvals or Autopilot; `/allow-all`). Projects get them with `.\.template\Update-Project.ps1` ([#254](https://github.com/NCodeGroup/project-template/issues/254)).

### Changed

- `/address-feedback` keeps what differs between Claude Code and Copilot, how the run's worktree or branch is made, left and cleaned up, in a `## Checkout` section at its end; in Claude Code it also stops while a Copilot run on the same pull request is open on its branch `feedback-<number>`, and `/continue-plan` offers `/address-feedback <number>` in every tool. Projects get it with `.\.template\Update-Project.ps1` ([#254](https://github.com/NCodeGroup/project-template/issues/254)).
- The project instructions, and a new project's `AGENTS.md` Landing section, name `/address-feedback` and `/run-feedback` among the commands that run `prelude` and `gate` before each push, and `USAGE.md` says each feedback pass runs the gate. Projects get the instructions with `.\.template\Update-Project.ps1`; an existing project's `AGENTS.md` is its own, so a project that sets `gate` or `prelude` may add the two commands to its Landing section's description itself ([#254](https://github.com/NCodeGroup/project-template/issues/254)).
- No change for projects made from the template. The Claude Code and Copilot variants of `address-feedback` and `run-feedback` share their text through `workflow/templates/_address-feedback-body.md` and `_run-feedback-body.md`, and the orchestrating commands share how each tool runs a stage through `_claude-stages.md` and `_copilot-stages.md`, so each rule is written once; `tests/Test-Template.ps1` checks the Copilot copies and that every copy holds its body partial's whole text ([#254](https://github.com/NCodeGroup/project-template/issues/254)).

## [0.63.1] - 2026-11-07

### Changed

- ADR-0014, "Every pull request discussion is remediated and replied to before it merges", states its context and consequences in the present tense: an agent that replies only to the threads it acts on leaves the person who resolves them to read the code again, every nit thread gets a reply, and `tools/Set-RepositoryBaseline.ps1` turns on conversation resolution in a ruleset an owner shaped and changes nothing else in it. Projects get it with `.\.template\Update-Project.ps1` ([#256](https://github.com/NCodeGroup/project-template/issues/256)).
- No change for projects made from the template. The `gh` stand-in in `tests/Test-PlanState.ps1` and the end-to-end stand-ins `tests/e2e/gh.ps1` and `tests/e2e/glab.ps1` append to their logs one call at a time, through a named mutex, so the calls `workflow/Get-PlanState.ps1` makes at the same time are each logged and answered, and `tests/Test-PlanState.ps1` passes on a loaded machine ([#257](https://github.com/NCodeGroup/project-template/issues/257)).

## [0.63.0] - 2026-11-07

### Added

- `build/Get-TestRuntimes.ps1` (.NET) names the .NET runtimes the `<Name>.Tests` projects in the root solution target besides the SDK's own, and `ci.yml`, `copilot-setup-steps.yml` and a library's `publish.yml` install them, so a test project that targets an older .NET runs in CI, in the Copilot cloud agent's session and at release. Projects get it with `.\.template\Update-Project.ps1`, which shows the change to the project-owned `publish.yml` to copy ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- For a .NET library whose current major has a release built with a higher assembly version than the `<major>.0.0.0` that `build/ProjectTemplate.props` pins, `Update-Project.ps1` and `Adopt-Project.ps1`'s follow-up request name the `AssemblyVersion` to set in `Directory.Build.props` until the next major, as ADR-0136 says ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `Update-Project.ps1` and `Adopt-Project.ps1` leave `.github/workflows/publish.yml` out of a library whose own workflow already runs `nuget push`, so a published release runs one publisher, and the update warns when both exist ([#248](https://github.com/NCodeGroup/project-template/issues/248)).

### Changed

- The `license` answer is the license of the repository and of every package: `PackageLicenseExpression` in `build/ProjectTemplate.props`, the C# file header in `.editorconfig`, `LICENSE.txt`, `COPYRIGHT.txt`, `README.md` and `CONTRIBUTING.md` follow it, a NuGet library requires it, `Update-Project.ps1` stops before it changes anything when a library's answers give none and prints the `-Data` that gives one, and `Adopt-Project.ps1` works it out from `Directory.Build.props`'s `PackageLicenseExpression` or the repository's license file ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `code-review.yml` takes NCode Review v1.1.2's caller: both jobs pin v1.1.2, and the review job's concurrency group puts only a comment whose first line is exactly `/review` in the pull request's group, so a `/review` followed by more lines, such as an agent's `---` footer, reviews instead of cancelling a review in progress. The file is project-owned: `Update-Project.ps1` shows the change ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `SECURITY.md` says packages reach nuget.org only through `publish.yml` once its one-time setup is done, and carries no hidden maintainer note: `tools/Set-RepositoryBaseline.ps1` turns on private vulnerability reporting, which its Report a Vulnerability button needs ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `CONTRIBUTING.md` points at `AGENTS.md` and `.github/instructions/project-template.instructions.md` for the AI-assisted workflow, and lists the runtimes `build/Get-TestRuntimes.ps1` names among a .NET project's prerequisites ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `docs/metrics.md` and `docs/decisions/README.md` say above each table what an empty table means ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- `/address-feedback` and `/run-feedback` say in their descriptions that they run in Claude Code only ([#248](https://github.com/NCodeGroup/project-template/issues/248)).
- ADR-0109, ADR-0112 and ADR-0143 say whom they apply to inside Context, as the other records do; ADR-0126 describes ADR-0144 by its title; ADR-0131 names the template's adoption without naming its script ([#248](https://github.com/NCodeGroup/project-template/issues/248)).

### Removed

- The `package_license` answer: a library's packages carry the `license` answer ([#248](https://github.com/NCodeGroup/project-template/issues/248)).

### Fixed

- A library's `publish.yml` counts only a 404 from nuget.org as a package with no published version; any other failed lookup stops the publish job instead of skipping the already-published check and miscounting the summary ([#248](https://github.com/NCodeGroup/project-template/issues/248)).

## [0.62.0] - 2026-11-07

### Added

- A pre-release posture for a project that has shipped nothing: `- pre-release: untracked` in `AGENTS.md`'s Landing section, which a new project starts with, keeps the project pre-release until a version tag of 1.0.0 or later. Every text then describes the product as it is, the changelog's `## [Unreleased]` is a catalog of what the product does under `### Added` and `### Security` that each plan's last step edits in place, a release's notes are that catalog, and a breaking change needs no deprecation, compatibility shim, migration path or `**Breaking:**` label. The plan that releases the first stable version moves the catalog into that version's section. `- pre-release: tracked`, the default for a missing line, tracks every change from the first release. The template writes the line from the Copier answer `pre_release`, which is never asked or recorded: a new project gets `untracked`, an `AGENTS.md` that `Adopt-Project.ps1` has the template write gets `tracked`, and `New-Project.ps1 -Data @{ pre_release = 'tracked' }` starts a project tracked. ADR-0015 records the decision ([#249](https://github.com/NCodeGroup/project-template/issues/249)).
- `.template/Get-PlanState.ps1` prints `pre-release: yes` or `no`, and the Landing key on its `landing` line; its `changelog-backfill`, `Update-Project.ps1` and `Adopt-Project.ps1` need no changelog section for a pre-release project's tags below 1.0.0 ([#249](https://github.com/NCodeGroup/project-template/issues/249)).

### Changed

- In a pre-release project, `/ship-plan` publishes a release from `## [Unreleased]`, moves a plan whose version another plan took by its `Release:` line alone, and hands a plan back to `/replan-step` when the first stable release lands before it; `/review-plan-diff` checks that the plan's texts describe the product as it is; planners keep the version below 1.0.0 until a request asks for the first stable release ([#249](https://github.com/NCodeGroup/project-template/issues/249)).
- ADR-0108: a .NET project's serializer refuses a stored document that isn't an envelope with a descriptive `JsonException`, and only a project that adopts the envelope over documents it already stored reads a document without `$ver` as version 1. Before a pre-release project's first stable release, a payload changes in place at version 1, with no upcaster. In a pre-release project, ADR-0143 keeps one `Initial` migration per database context, regenerated on each model change, and ADR-0131, ADR-0136 and `csharp.instructions.md` let the public API change in place ([#250](https://github.com/NCodeGroup/project-template/issues/250)).

## [0.61.2] - 2026-11-03

### Changed

- No change for projects made from the template. The end-to-end `gh` stand-in, `tests/e2e/gh.ps1`, serves the REST routes `workflow/templates/_github-rest.md` maps `gh` commands to (a pull request, its `ccr/review_threads`, review comments, top-level comments and reviews, a thread reply and a comment post), and with a new `graphql-refused.txt` it refuses `gh api graphql` and the `gh pr`, `gh issue`, `gh release` and `gh repo` commands as a Claude Code cloud session's proxy does. `tests/e2e/Test-AddressFeedback.ps1 -Scenario rest` runs `/address-feedback` that way and checks that every thread gets its `Autopilot:` reply through `pulls/<number>/comments/<id>/replies`; CI runs its fixture setup ([#245](https://github.com/NCodeGroup/project-template/issues/245)).

## [0.61.1] - 2026-11-03

### Changed

- No change for projects made from the template. A `glab` stand-in, `tests/e2e/glab.ps1`, serves merge requests, discussions and notes with the `gh` stand-in's `footer.txt` option, and a new end-to-end test, `tests/e2e/Test-AddressFeedbackGitLab.ps1`, runs `/address-feedback` on a GitLab fixture merge request whose notes come back with a Claude Code cloud session's footer, and checks that its discussion reply and top-level note are read back and edited through `glab api --method PUT`; CI runs its fixture setup ([#241](https://github.com/NCodeGroup/project-template/issues/241)).
- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1 -Scenario session-footer` runs `/run-issues` with the footer and two fix rounds, and checks that after the second push the run asks the maintainer for `/review` in an `Autopilot:` comment and posts no `/review` comment; the `gh` stand-in's new `delete-fails.txt` makes the run's `/review` comment stay, and its new `footer-pr-only.txt` keeps the footer off the plan snapshot, so the `/review` comment is the first post that comes back with it, and the test checks the run never answers it; CI runs its fixture setup ([#242](https://github.com/NCodeGroup/project-template/issues/242), [#243](https://github.com/NCodeGroup/project-template/issues/243)).

### Fixed

- `/run-issues`, Copilot's `run-issues`, `/address-feedback` and `/run-feedback` test whether a comment is only a slash command after setting aside the agent attribution at its end, so a `/review` comment whose delete failed after it came back with a session footer stays only a slash command, and a later check no longer answers the run's own comment as the maintainer's. Projects get it with `.\.template\Update-Project.ps1` ([#243](https://github.com/NCodeGroup/project-template/issues/243)).

## [0.61.0] - 2026-11-03

### Added

- The workflow commands that run `gh` (`/run-issues`, `/address-feedback`, `/run-feedback`, `/continue-plan`, `/ship-plan`, `/orchestrate-plan`, `/replan-step`, `/triage-issues`, the planning commands and Copilot's `run-issues`) now work in a session that refuses GitHub's GraphQL API, as a Claude Code cloud session's proxy does, where `gh api graphql` and every `gh pr`, `gh issue` and `gh release` command fail. Once a `gh` command fails that way, the command runs each of them in its REST form through `gh api` for the rest of the run: a pull request's review threads come from the proxy's `pulls/<number>/ccr/review_threads` route, or the GitHub MCP `pull_request_read` tool, and a thread reply goes through `pulls/<number>/comments/<id>/replies`; without a route that says whether a thread is resolved, the command stops and says why. A local session's commands don't change. The forms are in one new rule, `workflow/templates/_github-rest.md`. Projects get it with `.\.template\Update-Project.ps1` ([#240](https://github.com/NCodeGroup/project-template/issues/240)).

### Changed

- `.template/Get-PlanState.ps1` reads a plan's pull requests, issues and release through `gh api` REST paths instead of `gh pr list`, `gh issue view` and `gh release view`, so its `pr`, `merge`, `landed`, `issue-state` and `published` lines are right in a Claude Code cloud session too. Projects get it with `.\.template\Update-Project.ps1` ([#240](https://github.com/NCodeGroup/project-template/issues/240)).
- No change for projects made from the template. `tests/Test-PlanState.ps1` runs the state script with a `gh` stand-in that refuses GitHub's GraphQL API as the cloud proxy does, and checks a published release; the end-to-end `gh` stand-in, `tests/e2e/gh.ps1`, answers the state script's REST calls; and `tests/Test-Template.ps1` checks that every generated command that runs `gh pr`, `gh issue`, `gh release` or `gh api graphql` has the REST forms ([#240](https://github.com/NCodeGroup/project-template/issues/240)).

## [0.60.0] - 2026-11-02

### Changed

- The workflow commands that post to GitHub or GitLab (`/ship-plan`, `/run-issues`, `/address-feedback`, `/run-feedback`, `/orchestrate-plan`, `/replan-step` and the planning commands' plan snapshot) read back each pull request or merge request description, issue, top-level comment and note they create or edit, and remove any agent attribution a session's tooling appended at its end, whichever AI agent or model runs it: a line that says the text was generated, written or created with or by an AI tool, such as the `---` line and `_Generated by [Claude Code](…)_` footer a Claude Code cloud session appends, or a line that holds only a link to an agent's session or task, such as one from Codex, Cursor, Devin or Jules. They remove it through a route that doesn't append it again: on GitHub the GitHub MCP tools (`update_pull_request`, `issue_write`, `update_issue_comment`) where the session has them, since a Claude Code cloud session's edit through `gh` appends the footer again, else `gh`; on GitLab `glab`. What a second read-back still shows, such as a GitHub review-thread reply a cloud session can't edit without the footer, is still posted and listed in the report. `gh` or `glab` in a local session appends nothing, so nothing changes there. Projects get it with `.\.template\Update-Project.ps1` ([#238](https://github.com/NCodeGroup/project-template/issues/238)).
- `/run-issues` and `/run-feedback` read their `/review` comment back. NCode Review starts only on a comment that is exactly `/review` when it is created, so when the session's tooling appended anything to it, the run deletes it, posts no other `/review` in that run, and asks the maintainer in an `Autopilot:` comment to comment `/review`, instead of posting one that silently starts nothing; `/run-feedback` then awaits the review that comment starts, for up to an hour, before it recommends the merge ([#238](https://github.com/NCodeGroup/project-template/issues/238)).
- No change for projects made from the template. The end-to-end tests' `gh` stand-in, `tests/e2e/gh.ps1`, answers a comment read back, edited or deleted by its id, as the commands now do after posting one, and with a `footer.txt` in its host folder saves each comment and thread reply with a Claude Code cloud session's footer, which `tests/e2e/Test-RunFeedback.ps1 -Scenario session-footer` uses to check that `/run-feedback` deletes its `/review` comment, asks the maintainer for one and removes the footer from its other comments, `tests/Test-Template.ps1` checks that each command that posts to GitHub or GitLab has the read-back, and `tests/AttributionFixtures.psd1` holds one or more attribution lines and accounts per agent family, and the people and prose that must pass, which `tests/Test-CommitAttribution.ps1` and `tests/Test-GitHooks.ps1` both use. `tests/Test-Template.ps1` builds the list of files that must have the read-back from every workflow template whose text includes it, the planning commands and agents included, and checks each decision of the `/review` read-back in every generated `/run-issues` and `/run-feedback`. The end-to-end tests run `claude` with `--strict-mcp-config`, so a session has none of your MCP servers ([#238](https://github.com/NCodeGroup/project-template/issues/238)).

### Fixed

- `.template/Test-CommitAttribution.ps1`, the `Commit attribution` check, now fails attribution from any AI agent or model, not only Copilot and Claude: a commit authored or committed by an agent's app or bot account, such as Codex's, Cursor's, Devin's, Jules's, Gemini's, Grok's or Amazon Q's, by an address only an agent uses, or by a name aider marks with " (aider)"; a `Co-authored-by:` line that names an agent or model or uses an agent's address, such as `noreply@openai.com`, `cursoragent@cursor.com`, `noreply@x.ai`, `aider@aider.chat`, `noreply@pi.dev` or a GitLab Duo address; a `Claude-Session:`, `Agent-Logs-Url:` or `Amp-Thread-ID:` trailer, or a `Made-with:`, `Assisted-by:` or `Generated-by:` trailer that names an AI tool; a line that starts, after any symbols or underscores, with "Generated with", "Generated by", "Created by", "Made with" or the like and then an AI tool or model, such as GitHub Copilot, Claude Opus 4.5, GPT-5 or Qwen3, or a cloud session's `_Generated by [Claude Code](…)_` footer, which it let through because it matched only "Generated with" after symbols other than `_`; and a line that holds only a link to an agent's session or task, such as `claude.ai/code/session_…` or `chatgpt.com/codex/tasks/…`. A name an agent shares with people, such as Claude, Devin, Jules, Cline or Amp, counts only with an agent's address, a model's name or, in an `Assisted-by:` trailer, an `<agent>:` prefix, so a person's co-author or `Assisted-by:` trailer still passes. `.githooks/commit-msg` strips the same lines from a commit message, with the same patterns. Projects get both with `.\.template\Update-Project.ps1` ([#238](https://github.com/NCodeGroup/project-template/issues/238)).
- The `Commit attribution` check's remedy for a commit message with agent attribution now runs the project's `commit-msg` hook: `git rebase <base> --exec "git -c core.hooksPath=.githooks commit --amend --no-edit"`, which strips those lines. The remedy it printed before, `git commit --amend --no-edit --reset-author`, keeps the message as it is, so it removed them only in a clone where the hook runs. The check adds `--reset-author` only when an agent account authored or committed a commit, so a person's commit keeps its author, and `CONTRIBUTING.md`, the Copilot instructions and ADR-0002 say the same. Projects get it with `.\.template\Update-Project.ps1` ([#238](https://github.com/NCodeGroup/project-template/issues/238)).

## [0.59.2] - 2026-11-02

### Changed

- `/run-feedback` says that each pass follows `address-feedback` "with the changes listed under Each Pass below", instead of "with the changes Each Pass makes", which read as an unfinished clause. A comment in `.template/Update-Project.ps1` now says why an update that stops on a conflict stages only the files its reset changed: `git add -A` would mark the conflicted files resolved, conflict markers and all. Neither changes behavior. Projects get them with `.\.template\Update-Project.ps1` ([#235](https://github.com/NCodeGroup/project-template/issues/235)).
- No change for projects made from the template. `tests/Test-UpdateSkipPatterns.ps1` also checks an update whose project's version Copier can't render with its answers: the update warns with Copier's error that it skipped refreshing `docs/decisions/project-template/README.md`, lists nothing under Refreshed, keeps the index's local line and still reaches the target version ([#236](https://github.com/NCodeGroup/project-template/issues/236)).

## [0.59.1] - 2026-11-02

### Fixed

- `.\.template\Update-Project.ps1` now updates `docs/decisions/project-template/README.md`, the index of the template's decision records, like the rest of that template-owned folder. `copier.yml` listed `README.md` under `_skip_if_exists`, which Copier reads like a `.gitignore` pattern, so it also matched the index, and Copier wrote it once and never again. Every `_skip_if_exists` entry now starts with `/`, so it names one file from the project's root, and the update reads the entries as Copier does, also for the files it and `Adopt-Project.ps1` exclude. The first update to this version resets an index that earlier versions left out of date and lists it under `Refreshed`, which says that a local edit to it is discarded. Projects get it with `.\.template\Update-Project.ps1` ([#233](https://github.com/NCodeGroup/project-template/issues/233)).

## [0.59.0] - 2026-11-02

### Added

- `tools/Set-GitLabBaseline.ps1` sets a GitLab project's "Squash commits when merging" to "Do not allow" (`squash_option` `never`), so a plan's step commits stay on the default branch, as ADR-0013 records, and lets no one push to its default branch ("Allowed to push and merge" set to "No one"), so a change reaches it only through a merge request, as ADR-0005 records, and `.template/Get-PlanState.ps1` reports `protected: host`. Each is read first, changed only where it isn't so already, and reported as set, already set, would set (`-WhatIf`) or not available. GitLab Free can't change a protected branch's access levels in place, so the script removes a protection made only of roles and protects the branch again with its own merge, unprotect and force-push settings, restoring the earlier protection when that fails and failing the run only when the branch is left unprotected; a protection that names users, groups, deploy keys or code owners is reported and left to change in Settings > Repository > Protected branches, and an unprotected default branch is protected. Run it again for each GitLab project made from the template before 0.59.0 ([#228](https://github.com/NCodeGroup/project-template/issues/228), [#229](https://github.com/NCodeGroup/project-template/issues/229)).
- No change for projects made from the template. A new suite, `tests/Test-NewProjectRemote.ps1`, runs `New-Project.ps1 -CreateRemote` against stand-ins for `copier`, `gh`, `glab` and the two baseline scripts, and checks the GitHub and GitLab baseline calls, their `-NoBaseline` gate and their warning on failure; CI runs it ([#230](https://github.com/NCodeGroup/project-template/issues/230)).

### Changed

- ADR-0005 and ADR-0013 name `tools/Set-GitLabBaseline.ps1` as what lets no one push to a GitLab project's default branch and forbids squash merges there. Projects get them with `.\.template\Update-Project.ps1` ([#228](https://github.com/NCodeGroup/project-template/issues/228), [#229](https://github.com/NCodeGroup/project-template/issues/229)).

### Fixed

- `New-Project.ps1 -CreateRemote` no longer stops with "You cannot call a method on a null-valued expression" after creating a GitHub repository when `gh` can't read the signed-in user: it warns with the command that runs `tools/Set-RepositoryBaseline.ps1` again, with `<owner>` to fill in ([#230](https://github.com/NCodeGroup/project-template/issues/230)).

## [0.58.2] - 2026-11-02

### Fixed

- A .NET project whose `author_name` holds a `;` or `#`, such as `C# Tools; Inc.`, gets no `file_header_template` in `.editorconfig`, and a comment there that says why, instead of a header Roslyn cut short at that character: IDE0073 flagged every file carrying the whole copyright line, and its fix inserted the cut-off line. `author_name` keeps its exact text everywhere else. Projects get it with `.\.template\Update-Project.ps1` ([#227](https://github.com/NCodeGroup/project-template/issues/227)).

## [0.58.1] - 2026-11-01

### Added

- No change for projects made from the template. A new end-to-end test, `tests/e2e/Test-RunFeedback.ps1`, runs `/run-feedback #1 wait:0` in headless Claude Code on a fixture pull request with a writer's fix request, and checks that the run pushes the fix, never forced, comments `/review` after the push, sees NCode Review's `Code review` check run complete on the pushed commit, answers the bot's nit once and recommends the merge once, and never resolves a thread or merges. The end-to-end tests' `gh` stand-in answers the check-runs call `/run-feedback` makes, and CI runs the test's fixture check with `-SetupOnly` ([#221](https://github.com/NCodeGroup/project-template/issues/221)).

### Changed

- No change for projects made from the template. `tests/Test-UpdateConflictStaging.ps1` also checks that an update that stops on a conflict leaves a conflicted file with a non-ASCII name, one the update's reset changed, unmerged, so a restage that read its unmerged list without `core.quotePath=false` fails a test ([#217](https://github.com/NCodeGroup/project-template/issues/217)).

## [0.58.0] - 2026-11-01

### Added

- `tools/Set-GitLabBaseline.ps1` turns on a GitLab project's "All threads must be resolved" and "Pipelines must succeed" merge checks, which the decision records named but nothing enforced: each is read first, turned on only where it is off, and reported as set, already set, would set (`-WhatIf`) or not available, with the reason. Name the project with `-Project <group/name>` and `-Hostname`, or `-Path`, a clone whose `origin` remote names it. `New-Project.ps1 -CreateRemote` runs it for a new GitLab project unless `-NoBaseline` says not to, and `Adopt-Project.ps1` prints the command for a repository on GitLab. Run it once for each GitLab project made from the template before 0.58.0 ([#223](https://github.com/NCodeGroup/project-template/issues/223)).

### Changed

- ADR-0005 and ADR-0014 name `tools/Set-GitLabBaseline.ps1` as what turns on GitLab's "Pipelines must succeed" and "All threads must be resolved". Projects get it with `.\.template\Update-Project.ps1` ([#223](https://github.com/NCodeGroup/project-template/issues/223)).

## [0.57.1] - 2026-11-01

### Fixed

- A .NET project's `.editorconfig` sets `file_header_template` to the copyright line and `SPDX-License-Identifier: Apache-2.0` for an Apache-2.0 `license`, as it already did for other licenses, instead of the Apache-2.0 notice. Roslyn ends an `.editorconfig` value at its first `;` or `#`, so it read the notice only up to `(the "License")`: IDE0073 flagged every file carrying the whole notice, and its fix inserted the cut-off lines. Projects get it with `.\.template\Update-Project.ps1`; a project that raises IDE0073 above `suggestion` replaces each file's notice with the two lines ([#215](https://github.com/NCodeGroup/project-template/issues/215)).

## [0.57.0] - 2026-11-01

### Added

- A new decision record, ADR-0014, "Every pull request discussion is remediated and replied to before it merges": every review thread, and every top-level comment or review summary that asks for something, is fixed in a commit or answered with why nothing changed, and replied to, before the pull request merges; an agent replies starting with `Autopilot:` and never resolves a thread, and the person who merges resolves it. The agent instructions state it for every agent. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- `tools/Set-RepositoryBaseline.ps1` turns on "require conversation resolution" in every default-branch ruleset that already requires pull requests, its own "Protect main" from an older version or one someone else shaped, where it is off, sending only that ruleset's rules with the one parameter changed; `-WhatIf` shows it, and a refusal, or a pull request rule that came without parameters, is reported without failing the run. Run it again, such as `.\tools\Set-RepositoryBaseline.ps1 -All -Owner NCodeGroup -WhatIf` and then without `-WhatIf`, to enforce it in every repository.
- `/address-feedback`, `/run-feedback` and `/run-issues` reply to every unresolved review thread they read: a thread whose verdict is nothing to change gets `Autopilot: nothing to change` and why, NCode Review's nits and findings on protected paths get one reply each instead of none, `/run-issues` replies to threads someone else started without acting on them, and still at most twice on a thread a bot or someone else started. `/address-feedback` re-reads the threads after replying and lists any that still await a reply, such as one its 40-item limit left out, which gets no reply so the next run takes it, and every merge recommendation lists the threads still unresolved for you to resolve. In Claude Code, and for `/run-issues` in Copilot Chat and Copilot CLI too.
- `/continue-plan` lists every unresolved thread on a waiting pull request, not only NCode Review's findings, and says whether each awaits a reply or only your resolution.
- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1` now expects the replies `/run-issues` gives the threads it used to leave without one: `Autopilot: left as a follow-up` on NCode Review's nits, `Autopilot: left for you` on its finding on a protected path, and `Autopilot: not acted on` on another bot's thread without the finding marker.

## [0.56.0] - 2026-11-01

### Added

- A new `/run-feedback` command, the looping counterpart of `/address-feedback`, for any open pull request in the repository: every five minutes it runs an `/address-feedback` pass, which fixes what holds, pushes and replies with `Autopilot:`, until the pull request merges or closes. Like `/address-feedback`, it can start in the session that shipped a plan, leaving the plan's worktree and keeping it. After each push, when the project runs NCode Review, it comments `/review` and waits up to an hour for the bot's `Code review` check run on the pushed commit to complete. It keeps `/run-issues`' limits: the wait limit, 24 hours with nothing to answer unless `wait:<hours>` sets it, the Landing section's `max-review-rounds`, only NCode Review's `blocker` and `should-fix` findings, at most two `Autopilot:` replies per bot thread, and one merge recommendation once a pass finds nothing to fix or the rounds run out. It never merges, marks a pull request ready, resolves a thread or force-pushes. Claude Code only ([#218](https://github.com/NCodeGroup/project-template/issues/218)).

### Changed

- `/run-issues` comments `/review` on its draft pull request after it pushes a round's fix steps, when the project runs NCode Review, so the bot reviews the new commits. `code-review.yml` reviews a pull request when it opens or is marked ready, and again only when a writer comments `/review`, so before, NCode Review never saw the fix commits and the merge recommendation rested on findings about an older commit. In Claude Code, Copilot Chat and Copilot CLI ([#218](https://github.com/NCodeGroup/project-template/issues/218)).
- No change for projects made from the template. The end-to-end tests' `gh` stand-in gives NCode Review's review of a push only after a `/review` comment that follows the push, as `code-review.yml` does, so `tests/e2e/Test-RunIssues.ps1` checks that `/run-issues` asks for it ([#218](https://github.com/NCodeGroup/project-template/issues/218)).

## [0.55.0] - 2026-11-01

### Changed

- `/address-feedback` and `/run-issues`, run in a worktree the session entered with the `EnterWorktree` tool, such as a plan's worktree after `/ship-plan`, leave it with the `ExitWorktree` tool and `action: "keep"`, say so, and go on from the main checkout, so `/address-feedback <pr>` runs in the session that shipped the plan. The worktree, its branch and its `PLAN.md` stay as they were, for `/ship-plan` and `/finish-plan`. Both still stop and say to start a new session in the main checkout when the session can't leave, such as one started with `claude --worktree <name>` ([#214](https://github.com/NCodeGroup/project-template/issues/214)).

## [0.54.1] - 2026-11-01

### Fixed

- When `Update-Project.ps1` stops on a conflict, it stages each file it reset or set lines aside in as the update left it, so every file without a conflict is either unstaged or staged as it is in the working tree. Before, the index kept the version the update started from, such as an adopted project's `.gitignore` without the lines kept at adoption: the file was listed as `modified` even when the update left it as it was, and a commit that didn't stage it again, such as one that stages a list of files without it, dropped the project's lines. The update hands over to the new version's script, so this applies from the update to this version on ([#212](https://github.com/NCodeGroup/project-template/issues/212)).

## [0.54.0] - 2026-11-01

### Changed

- `/run-issues` gives an NCode Review finding that holds but asks for behavior the issue doesn't ask for, because the default branch already behaves that way and the issue doesn't name it or because the plan's `## Out of scope` excludes it, no fix step: it replies `Autopilot: left as a follow-up` and adds the finding to the plan's `## Follow-ups`, which `/ship-plan` files once the pull request has merged. It used to reply `Autopilot: not changed` to such a finding, which says a claim doesn't hold, and file nothing, or fix it in some runs and not others. A round whose findings are only such changes, test gaps, style and repeats leads to the merge recommendation ([#159](https://github.com/NCodeGroup/project-template/issues/159)).
- No change for projects made from the template. Both end-to-end tests have now run against a real model. The `gh` stand-in fails `gh pr view <branch>` for a branch without a pull request as `gh` does, because Claude Code itself looks up the current branch's pull request that way. `tests/e2e/Test-RunIssues.ps1` seeds a review thread of the owner's, which drives the run's fix round in both scenarios, and checks that NCode Review's blocker on behavior `main` already had becomes a follow-up ([#159](https://github.com/NCodeGroup/project-template/issues/159)).

## [0.53.0] - 2026-11-01

### Added

- When `Update-Project.ps1` stops on a conflict in a file the version it moves to owns, such as a `build/dod.ps1` of the project's own that the template now adds, it names the file and prints the `.\.template\Update-Project.ps1 -Data @{ project_owned_files = ... }` to run after abandoning the update, so the project keeps its copy. The command also names the files the answer already lists and any merged file the project seems to have replaced. The update hands over to the new version's script, so this applies from the update to this version on ([#207](https://github.com/NCodeGroup/project-template/issues/207)).
- `.template/Test-AdrIndex.ps1` fails a new project decision record numbered below 1000, the range the template's own records use: one whose number no record in `docs/decisions/` had at the merge base with the default branch (`origin/HEAD`, else `origin/main` or `origin/master`, or the commit the new `-Base` parameter names). Records a project already had below 1000 still pass, also under a new title; renumber a new one from 1000. Without a merge base, as in a shallow clone or a clone without `origin`, it skips that check and says so. So that CI can run it, `ci.yml`'s `build-and-test` job checks out the full history (`fetch-depth: 0`), and `.gitlab-ci.yml` passes the merge request's base with `-Base "$CI_MERGE_REQUEST_DIFF_BASE_SHA"`. Both files are merged, so an update brings this in; a project that owns its CI file makes that change itself ([#206](https://github.com/NCodeGroup/project-template/issues/206)).

## [0.52.0] - 2026-11-01

### Changed

- `/ship-plan` and `/run-issues` read the title and description they write for a pull request and delete each line of agent attribution, a `Co-authored-by:` line naming an AI agent, a `Claude-Session:` line or a "Generated with" line, before `gh pr create`, `gh pr edit`, `glab mr create` or `glab mr update` sends them, so the `Commit attribution` check no longer fails a pull request on text an agent wrote itself. The sentence lives in one shared fragment, `workflow/templates/_pr-attribution.md` ([#209](https://github.com/NCodeGroup/project-template/issues/209)).
- No change for projects made from the template. This repository's own `Commit attribution` job passes a pull request's title and description to `template/.template/Test-CommitAttribution.ps1` through the environment and runs again when the pull request is edited, as every project's GitHub CI has since v0.51.1, and `tests/Test-Template.ps1` fails when it doesn't ([#208](https://github.com/NCodeGroup/project-template/issues/208)).

## [0.51.1] - 2026-11-01

### Fixed

- The `Commit attribution` check also reads a pull request's title and description, which GitHub's squash merge, with the repository's commit message set to "Pull request title and description", makes the message of the commit on the default branch: a `Co-authored-by:` line naming an AI agent, a `Claude-Session:` line or a "Generated with Claude Code" line there fails the pull request, where it used to pass and fail only on the push to the default branch. `.template/Test-CommitAttribution.ps1` takes them as `-PullRequestTitle` and `-PullRequestBody`, and such a finding says to edit them, not to rebase. `ci.yml` passes them through the environment and also runs when a pull request is edited, so a description changed after the last push is checked again; `.gitlab-ci.yml` passes the merge request's, though GitLab gives CI only the first 2700 characters of the description and starts no pipeline on an edit. ADR-0002, the project instructions, `CONTRIBUTING.md` and the README say so ([#201](https://github.com/NCodeGroup/project-template/issues/201)).

### Changed

- The merge method has a decision record of its own, ADR-0013, "Pull requests merge with a merge commit or by rebasing". It keeps a merge commit or a rebase as the default, and ADR-0004, ADR-0005 and ADR-0006 refer to it instead of each stating it, so a project that squash-merges, such as through a merge queue, supersedes ADR-0013 alone; the record names the required `Commit attribution` check as the guard such a project needs. ADR-0005 accepts a merge queue's run on the merged result in place of a branch up to date with the default branch ([#200](https://github.com/NCodeGroup/project-template/issues/200), [ADR-0013](template/docs/decisions/project-template/0013-pull-requests-merge-with-a-merge-commit-or-by-rebasing.md)).

## [0.51.0] - 2026-11-01

### Changed

- The `project_owned_files` answer can name any file the template renders, not only merged files: a template-owned one too, such as a `build/dod.ps1` the project had before the template added its own. An update leaves each file the answer names out of its reset of the template-owned files, so it never overwrites the project's copy, and shows the template's changes to it instead, as it does for an owned merged file. A project keeps its own Definition of Done with `.\.template\Update-Project.ps1 -Data @{ project_owned_files = 'build/dod.ps1' }`, naming the files the answer already lists too, and `Adopt-Project.ps1` takes the same answer. Only the update's own files, `.copier-answers.yml`, `.template-version` and those in `.template/`, can't be named, and a name that the version the update moves to doesn't render stops the update before it changes anything ([#198](https://github.com/NCodeGroup/project-template/issues/198)).

### Fixed

- `Update-Project.ps1` checks the `project_owned_files` answer against the version it updates to, not the version the project is on, so a project can own a file from the same update that first adds or merges it, such as `.github/workflows/copilot-setup-steps.yml`. The update hands over to the new version's script before it checks, so this applies from the update to this version on. It also names a merged file once when the template renamed its source, such as `Directory.Packages.props` when it became a rendered file, both in the note about files the project seems to have replaced and in the `-Data` it suggests, and shows the template's change to a project-owned file once ([#199](https://github.com/NCodeGroup/project-template/issues/199)).

## [0.50.2] - 2026-11-01

### Added

- Template decision ADR-0012, "The template's decision records are numbered below 1000, a project's from 1000", in `docs/decisions/project-template/`: the template's records keep their numbers below 1000 (0001–0099 for every project, from 0100 for a stack's or an option's), and a project numbers its own from 1000, so a bare number such as "ADR-0102" names one record and a template update never brings a number the project already uses.

### Changed

- `/analyze-decision` gives a project's next decision record the next number above its highest record numbered 1000 or more, or 1000 for the first, and `.github/instructions/project-template.instructions.md` says project records are numbered from 1000; a new project's `docs/decisions/README.md` says to start from `1000`. Records a project already has below 1000 keep their numbers, and `.template/Test-AdrIndex.ps1` still accepts them. `docs/decisions/README.md` is project-owned, so a project made from an earlier version keeps its own: `Update-Project.ps1` shows the template's change to it, and you make it by hand, changing "starting from `0001`" to "starting from `1000`" and "the highest record" to "the highest record numbered 1000 or more". The changelog example in the planning commands cites a project record as `ADR-1007`.

## [0.50.1] - 2026-11-01

### Fixed

- `.github/instructions/project-template.instructions.md` lists "Secrets never enter the repository or a prompt" as a `## Conventions` item of its own again: since v0.45.0 it was joined to the end of the "Done" item, on the same line. `tests/Test-Template.ps1` now fails when a rendered Markdown line joins two list items ([#197](https://github.com/NCodeGroup/project-template/issues/197)).
- `.github/workflows/code-review-auto-merge.yml` no longer always asks for a merge commit, which a repository that allows only squash merges, or whose default branch's ruleset requires linear history or allows only other methods, refused, failing the run on every NCode Review bump. It turns on auto-merge with the first method that both the repository's settings and the active rules of the pull request's base branch allow: a merge commit, else a rebase, else a squash; when none is left, the run fails and says so. Classic branch protection's "Require linear history" can't be read with the workflow's token: a repository that sets it there should turn merge commits off in its settings, or require linear history in a ruleset instead ([#195](https://github.com/NCodeGroup/project-template/issues/195)).

## [0.50.0] - 2026-11-01

### Added

- `tools/Set-RepositoryBaseline.ps1` prints a notice for a repository whose "Protect main" ruleset already has a code-scanning rule, such as one an older version of the script made, when its CodeQL default setup runs a query suite other than `extended`, also with `-WhatIf`: it says so and gives the command that switches it by hand, `gh api -X PATCH repos/<owner>/<repo>/code-scanning/default-setup -f query_suite=extended`, which can start blocking merges on the new alerts the extended suite raises. It never switches such a repository's suite or raises its rule's alert thresholds itself, and a setup it can't read is reported while the run goes on ([#167](https://github.com/NCodeGroup/project-template/issues/167)).

### Changed

- The protected paths that `/run-issues` and `/address-feedback` never let a bot's finding change say that a `scripts` folder is deliberately not one: it usually holds ordinary code a fix may need, the CI files that run its scripts are protected already, and the pull request, its review loop and the person who merges it remain the gate ([#156](https://github.com/NCodeGroup/project-template/issues/156)).
- `/ship-plan`'s `draft` Landing setting keeps defaulting to `no`, so no template update changes how an existing project lands. `/ship-plan`, the Landing section of a new project's `AGENTS.md` and USAGE.md now say so, and that a project opts in to draft pull requests with `- draft: yes`; `/run-issues` opens its pull requests as drafts either way ([#157](https://github.com/NCodeGroup/project-template/issues/157)).

## [0.49.0] - 2026-11-01

### Added

- A GitHub project gets `.github/workflows/code-review-auto-merge.yml`, a template-owned workflow that turns on auto-merge, with a merge commit, for a Dependabot pull request that only moves the NCode Review pin in `.github/workflows/code-review.yml` to a newer minor or patch release, so the bump merges itself once the checks the default branch requires pass. It runs from the default branch on `pull_request_target` for Dependabot's pull requests from the repository itself, with only `contents: write` and `pull-requests: write`, and checks nothing out: it reads the update with `dependabot/fetch-metadata`, pinned by commit SHA, which must name `NCodeGroup/code-review` alone; checks through the API that every changed line is in a `.github/workflows/*.yml` file and is that action's `uses:` line, pinned to a full commit SHA with its `# vX.Y.Z` tag; and runs `gh pr merge --auto --merge` for the commit it checked. A major release, a pull request that updates other dependencies too and any other change wait for a person. A project without `code-review.yml` gets no such pull request, so the workflow merges nothing there. `.github/dependabot.yml` gives `NCodeGroup/code-review` a group of its own, `ncode-review`, before the catch-all `github-actions` group, so its bump comes in a pull request of its own instead of with the week's other action updates. ADR-0006, "A person merges every pull request; an agent never does", records the workflow as its one exception, with its scope and why the rule's reason doesn't apply to a pin bump to a release that was itself reviewed. `Adopt-Project.ps1` doesn't ask to reconcile it with `ci.yml` ([NCodeGroup/code-review#33](https://github.com/NCodeGroup/code-review/issues/33)).

### Changed

- The `code-review.yml` a project gets pins `NCodeGroup/code-review` to the full commit SHA of v1.0.0, with the tag in a comment (it pinned v0.4.0), and splits in two jobs, as v1.0.0 asks of its callers: the `review` job no longer runs when a pull request closes, nor for a plain `/review` comment on a closed pull request (`/review explain` and `/review teach` still answer there), so it can't cancel or displace the outcomes run in their shared concurrency group, and it cancels a superseded review; a new `outcomes` job records each posted finding's outcome when a pull request closes, merged or not, whoever closed it. The `outcomes` job makes no model call and needs no environment, since the app's key is an organization secret and the `code-review` environment holds none, only letting Anthropic's federation rule trust the review job. So it runs outside it, with no `id-token: write`, checkout or Bedrock key, only the app's private key and `contents: read` and `pull-requests: read`, in the review's concurrency group without cancelling a review in progress. Its setup note now says `tools/Enable-CodeReview.ps1` gives the repository, not the environment, access to the organization's two secrets. This repository's own `code-review.yml` gets the same change. The file is project-owned, so a project that already has it keeps its own and `Update-Project.ps1` only shows this change: make it by hand, moving to the v1.0.0 pin and the two jobs together. Dependabot's bump to v1.0.0 changes only the pin, so `code-review-auto-merge.yml` leaves it to a person, as it does every major release: apply the whole change on that pull request, or close it and make the change in one of your own ([NCodeGroup/code-review#97](https://github.com/NCodeGroup/code-review/issues/97)).
- `tools/Set-RepositoryBaseline.ps1` also allows auto-merge where it is off, which the code review auto-merge workflow needs, read first and reported as set, already set, would set or not available like the security settings, on a repository whose branch ruleset it leaves alone too. Run it again, such as `.\tools\Set-RepositoryBaseline.ps1 -All -Owner NCodeGroup`, to allow it in the repositories it protected before ([NCodeGroup/code-review#33](https://github.com/NCodeGroup/code-review/issues/33)).

## [0.48.4] - 2026-11-01

### Fixed

- No change for projects made from the template. `tests/Test-GitHooks.ps1` runs pre-commit at the version `tests/requirements.txt` pins, `pre-commit==4.7.0`, through `uvx --from`, instead of the pre-commit on `PATH` or the newest release `uvx` resolved on every run, CI included, so Dependabot's `pip` entry for `/tests` moves it in a pull request CI has tested. A new check fails when the version it runs isn't the pin, and the suite stops with an error when the pin is missing or `uvx` isn't installed ([#192](https://github.com/NCodeGroup/project-template/issues/192)).

## [0.48.3] - 2026-11-01

### Fixed

- No change for projects made from the template. `tests/Test-Template.ps1` runs its YAML and `_exclude` checks with the PyYAML and Jinja2 versions `tests/requirements.txt` pins, `pyyaml==6.0.3` and `jinja2==3.1.6`, instead of resolving the newest releases through uv on every run, so Dependabot's `pip` entry for `/tests` moves them in a pull request CI has tested, and CI's Copier install runs on the same versions. The suite stops with an error when either pin is missing ([#187](https://github.com/NCodeGroup/project-template/issues/187)).
- No change for projects made from the template. This repository's Dependabot `github-actions` entry waits three days before it offers a new action version and gives security updates a pull request of their own, as its `pip` entry and every project's entries do, so a just-released action no longer reaches CI the day it is published. `tests/Test-Template.ps1` fails when an entry in `.github/dependabot.yml` lacks the cooldown or the security group ([#188](https://github.com/NCodeGroup/project-template/issues/188)).

## [0.48.2] - 2026-11-01

### Added

- No change for projects made from the template. `tests/Test-PlanStateConcurrency.ps1` also checks that `workflow/Get-PlanState.ps1`, when a step fails after its network calls have started, fails at once with that error and leaves no runspace running a call it never received, through a stand-in for `gh` that fails the branch protection check while its other calls wait ([#186](https://github.com/NCodeGroup/project-template/issues/186)).

### Fixed

- `Get-PlanState.ps1` closes the runspace of each network call it starts. Since v0.48.0 it left one open per call, which built up in a PowerShell session that runs the script many times, such as a test suite. Projects get it with `.\.template\Update-Project.ps1` ([#186](https://github.com/NCodeGroup/project-template/issues/186)).

## [0.48.1] - 2026-11-01

### Changed

- No change for projects made from the template. This repository's CI installs Copier at the exact version `tests/requirements.txt` pins, `copier==9.19.1`, instead of the newest release, and a Dependabot `pip` entry for `/tests` moves the pin in a pull request three days after a release, so a new Copier version, such as the 9.19 that failed a `main` run, reaches the tests only through a pull request CI has tested. `tests/Test-Template.ps1` fails when the pin, the install from it or the Dependabot entry is missing ([#180](https://github.com/NCodeGroup/project-template/issues/180)).

### Fixed

- No change for projects made from the template. Every suite that builds a template snapshot, and the end-to-end fixture, keeps Copier's mirrors in a `copier-cache` folder in its work folder when it runs on its own, as `tests/Test-TemplateDotnet.ps1` does, instead of the user's Copier cache: `tests/Test-ProjectUpdate.ps1` and `tests/Test-ProjectUpdateHooks.ps1` left a new mirror there on every run, and `tests/Test-UpdateExitCode.ps1` refreshed the user's mirror of the template's GitHub address with the snapshot. `tests/Test-InvokeAllTests.ps1` fails a snapshot suite that doesn't ([#182](https://github.com/NCodeGroup/project-template/issues/182)).

## [0.48.0] - 2026-10-31

### Added

- No change for projects made from the template. `tests/Test-PlanStateConcurrency.ps1`, which CI runs as a job of its own, checks that `workflow/Get-PlanState.ps1` makes its `gh` calls at the same time, through a stand-in for `gh` that answers after a delay ([#181](https://github.com/NCodeGroup/project-template/issues/181)).

### Changed

- `Get-PlanState.ps1` starts its calls that wait on the network at the same time instead of one after another: the fetch of `origin`, `git ls-remote` for origin's tags, and, through `gh` or `glab`, the pull request or merge request list, the branch protection, each issue's state and the release. It prints the same lines, in about 1.7 seconds instead of 4 on this repository, so `/ship-plan`, `/continue-plan`, `/finish-plan`, `/run-issues` and `/address-feedback` wait less each time they run it. Projects get it with `.\.template\Update-Project.ps1` ([#181](https://github.com/NCodeGroup/project-template/issues/181)).

## [0.47.0] - 2026-10-31

### Added

- No change for projects made from the template. `tests/Measure-Suites.ps1` times the test suites it names, one at a time, prints each one's median over `-Repeat` runs and fails a suite that fails or takes longer than `-MaxSeconds`, so a change to the tests can be measured against a baseline ([#177](https://github.com/NCodeGroup/project-template/issues/177)).

### Changed

- No change for projects made from the template. The .NET build checks move from `tests/Test-Template.ps1` into a new suite, `tests/Test-TemplateDotnet.ps1`, which CI runs as a job of its own, and `tests/Test-PlanState.ps1` runs `workflow/Get-PlanState.ps1` in a runspace of its own process instead of starting PowerShell for each of its 88 calls, so CI's two longest jobs end sooner. CI lists its suites longest first and cancels a pull request's run when a newer push replaces it ([#177](https://github.com/NCodeGroup/project-template/issues/177)).

### Fixed

- No change for projects made from the template. `tests/Test-Template.ps1` gives each of its parallel renders a Copier cache of its own, since Copier 9.19 refreshes one shared mirror per template URL without a lock and a render failed on it; `tests/Invoke-AllTests.ps1` keeps the suites' Copier mirrors in its own work folder, deleted with it, instead of leaving one per suite in the user's cache on every run; and `tests/Test-ScriptAnalyzer.ps1` leaves out `.claude/worktrees/`, where it analyzed, and failed on, other plans' checkouts ([#177](https://github.com/NCodeGroup/project-template/issues/177)).

## [0.46.2] - 2026-10-31

### Changed

- No change for projects made from the template. `tests/Test-UpdateExitCode.ps1`, `tests/Test-UpdateIgnoredFiles.ps1`, `tests/Test-UpdateKeptLines.ps1`, `tests/Test-UpdateOwnedFiles.ps1`, `tests/Test-UpdateRewrittenFiles.ps1` and the end-to-end fixture in `tests/e2e/Fixture.ps1` build the snapshot of the working tree they render from with `tests/New-TemplateSnapshot.ps1` instead of copying, committing and tagging it themselves, so what the snapshot leaves out is set in one place. Its new `-BeforeCommit` script block changes the snapshot before it is committed, as `tests/Test-UpdateKeptLines.ps1` does to start from an older `.gitignore` ([#176](https://github.com/NCodeGroup/project-template/issues/176)).

## [0.46.1] - 2026-10-31

### Changed

- No change for projects made from the template. `tests/Test-Adoption.ps1` and `tests/Test-AdoptOwnedFiles.ps1` build the snapshot of the working tree they adopt from with `tests/New-TemplateSnapshot.ps1`, as `tests/Test-AdoptEdgeCases.ps1` does, instead of copying, committing and tagging it themselves, so what the snapshot leaves out is set in one place ([#174](https://github.com/NCodeGroup/project-template/issues/174)).

## [0.46.0] - 2026-10-31

### Changed

- No change for projects made from the template. The six adoption fixtures after `plain` and `scaffold` — a rollback, a repository's own CI and hooks path, catch-all attributes and a partial SDK version, Copilot-only agents, a failing build, and Node.js without build or test scripts — move from `tests/Test-Adoption.ps1` into a new suite, `tests/Test-AdoptEdgeCases.ps1`, which CI runs as a job of its own, so the longest suite of a parallel `tests/Invoke-AllTests.ps1` run is shorter and the run ends sooner ([#171](https://github.com/NCodeGroup/project-template/issues/171)).

## [0.45.0] - 2026-10-31

### Added

- Every project gets architecture decision records. `docs/decisions/project-template/`, which the template owns and updates replace, records the decisions behind the template's rules: commits attributed to people, plan-then-execute, trunk-based development, pull requests into the default branch, a person merging every pull request, issues for pending work, pinned inputs and the dependency cooldown. A .NET project also gets the decisions on its build (warnings as errors, central package management, banned APIs), on C# design (services, strategies and mediators, `InternalsVisibleTo`, `DefaultFoo`, strict configuration, filtering in the database, versioned stored documents, concurrency races, read-modify-write, failure codes, buffers, metrics, traces, logging to standard output), on ASP.NET Core apps (compile-time request delegates, a strict Content Security Policy, HSTS, opaque resource ids, keyset pagination, `412` on a lost write race) and, with `nuget_package`, on libraries (Source Link, the public API, abstractions packages, evolving parameters, publishing). The project's own decisions go in `docs/decisions/`, from its `README.md` and `0000-template.md`, which the project owns; one of them supersedes a template decision the project overrides. They come from the NCode.Identity repository, keeping only what holds for every project.
- A .NET project's build enforces more of its conventions. `build/ProjectTemplate.props` runs the .NET analyzers at `latest-recommended` with code style enforced in the build, reports unused usings as errors, in test projects too (through XML documentation, which test projects now generate as well, with CS1591 off in them and unless `nuget_package`, and the new template-owned `build/ProjectTemplate.globalconfig`), keeps NuGet vulnerability warnings errors in CI but not in a local build, and turns on the minimal-API Request Delegate Generator. `*.Tests` projects turn off CS1591, CA1707, CA1816, CA1859, CA1861 and CA1869, which are noise in tests, in the new template-owned `build/ProjectTemplate.Tests.globalconfig`, where `.editorconfig` can turn one back on. `Directory.Packages.props` references `Microsoft.CodeAnalysis.BannedApiAnalyzers` 5.6.0 as a `GlobalPackageReference`, and the new template-owned `build/BannedSymbols.txt` bans blocking on tasks, `JsonDocument.Parse` and Newtonsoft.Json in every project, each overload by its full documentation ID: a bare `M:Type.Method` entry matches only the overload without parameters. A project bans more in a `BannedSymbols.<name>.txt` of its own.
- `.github/instructions/csharp-tests.instructions.md` and `.claude/rules/csharp-tests.md`, template-owned, hold the test conventions for `<Name>.Tests` projects: what a test proves, strict Moq mocks verified when the test class is disposed (through `IDisposable`, since xUnit v2 never calls a test class's `DisposeAsync`), real collaborators, isolation, `FakeTimeProvider`, EF Core and integration tests.
- A .NET library gets the shared files the retired NCode.ProjectSettings.Scaffold package used to copy in: `LICENSE.txt` for an Apache-2.0 or MIT `package_license`, `COPYRIGHT.txt` for Apache-2.0, and `NCodeGroup.png`, which `package_icon` now defaults to for the author NCode Group, all project-owned; `Adopt-Project.ps1` leaves the license files out of a repository that already has a license. `.editorconfig` sets the header each new C# file starts with (`file_header_template`): the scaffold's Apache-2.0 notice, an SPDX line for another license, or the copyright line, as a suggestion so files without it still build. Each package takes its project's own `README.md` as its readme, or the repository's when it has none. A .NET project also gets a merged `nuget.config` that clears inherited package sources down to nuget.org.
- A .NET project gets a Definition of Done, the template-owned `build/dod.ps1`: it restores local tools, checks the decision index, builds in Release with every analyzer, runs the tests and, for a library, packs into `artifacts/packages`, stopping at the first stage that fails and ending with `Definition of Done: PASSED`. CI's build job runs it while the build and test commands are the defaults (`dotnet build`, `dotnet test`), on GitHub and GitLab, and a new .NET project's `AGENTS.md` names it under Commands and sets `gate: ./build/dod.ps1 -Fast` (Debug, no pack) in its Landing section, which `/ship-plan` runs before each push.
- A .NET library's public API is tracked: every packable project references `Microsoft.CodeAnalysis.PublicApiAnalyzers` 5.6.0 and keeps `PublicAPI.Shipped.txt` and `PublicAPI.Unshipped.txt`, so a public change they don't record fails the build (RS0016, RS0017). The new template-owned `build/Update-PublicApi.ps1` creates the files, records the new symbols and names the stale ones, and with `-Release` moves the unshipped entries into `PublicAPI.Shipped.txt`; `Adopt-Project.ps1` runs it before verifying an adopted library, so its API at adoption is the baseline. `AssemblyVersion` moves only with the major version (2.5.0-rc.1 builds as 2.0.0.0), while `FileVersion` and `InformationalVersion` keep the exact one. The C# conventions add the compatibility rules (add rather than change, nullability is part of the signature, append enum members, never share a type across packages that version apart) and a review checklist for a public change.
- The null-forgiving operator (`!`) fails the build outside test projects, through `Nullable.Extended.Analyzer` 1.17.0, which `build/ProjectTemplate.props` references for every project but `*.Tests` and `Directory.Packages.props` versions. The conventions state the one exception: `null!` in a test, to pass a deliberate null.
- Every project gets `.template/Test-AdrIndex.ps1`, which fails when `docs/decisions/README.md`'s index misses a decision record or links one that doesn't exist; CI runs it on GitHub and GitLab, and `build/dod.ps1` for .NET. The template's rules add change control: a change consumers can observe starts as an issue, and its decision is recorded as an ADR before or with the pull request that builds it.
- A new `/audit-conventions` command, in Claude Code, Copilot Chat and Copilot CLI, sweeps the codebase, or the part a request names, against `AGENTS.md`, the instruction files it lists and the decision records, after the gate passes, with deterministic searches, and ranks what doesn't follow them; it changes no file.
- More template decisions: a change consumers can observe is decided before it is built (every project); visibility starts at the narrowest that works, one Definition of Done gates every change, and the null-forgiving operator is banned outside tests (.NET); packages follow Semantic Versioning, with `AssemblyVersion` moving only with the major version (libraries).
- A .NET library on GitHub gets `.github/workflows/publish.yml`, project-owned: when a GitHub release is published, a job without credentials tests and packs in Release with the version the tag names, and a job in the protected `nuget` environment pushes the packages and their symbols to nuget.org through trusted publishing, exchanging the job's OIDC token for a short-lived key instead of storing one. The pack job fails when a package doesn't have the tag's version, as when a project sets its own `Version`, and the publish job fails when every package is already on nuget.org at that version, and says in its summary how many it pushed; it packs only a tag whose commit the default branch holds, so a tag on an unreviewed commit publishes nothing. Every action is pinned to a full commit SHA. It needs a one-time setup, which its header describes. A project that already publishes from a workflow of its own keeps one publisher: `Adopt-Project.ps1` says so, and an updated project deletes `publish.yml` or its own publishing job.

- A .NET project's C# conventions add the rules a second reading of NCode.Identity found general: ASP.NET Core security (published URLs from a configured origin, never the `Host` header; a shared, encrypted Data Protection key ring; local return URLs, no state change on GET, antiforgery, `__Host-` cookies; liveness apart from readiness; reads scoped in the query, answering 404, and no overposting), security and resilience (secrets never in logs, audit events or stored payloads; constant-time comparison; generated credentials shown once and stored hashed; bounded outbound calls and a full guard against server-side request forgery; correctness guards fail closed, capacity guards open; production refuses development-only settings), distributed state and background work (cache lifetimes, change hints, reconciliation under a lease, an outbox, retention with bounded pruning, background handoff, single-flight fetches), and EF Core (no migration at startup outside Development, the steps that contract a schema, deleting what an owner owns). Rules an earlier edit had cut come back, such as `TryAddEnumerable` dropping a duplicate implementation and a library never calling `ConfigureHttpsDefaults`. The test conventions say how to make a test filter that matches nothing fail, and add host and factory rules for integration tests.
- More template decisions: agents treat existing code as evidence, pin what is current upstream and report done only when done everywhere (every project); production refuses development-only settings, replicas converge through reconciliation, side effects after a commit go through an outbox, data that grows is pruned in bounded batches, migrations run before the rollout and only expand, correctness guards fail closed while capacity guards fail open, outbound calls are bounded and guarded, and secrets are never logged, compared in constant time and shown once (.NET); published URLs come from a configured origin, the Data Protection key ring is shared and encrypted, liveness never checks dependencies, and browser-facing requests are safe by construction (ASP.NET Core). Records 0103, 0106, 0113, 0114 and 0125 add observers, failed reloads and one validator per rule, the metrics catalog, and one entity per `ETag`.
- Every project gets `docs/README.md`, the index of its documentation with the rules docs follow, and `docs/designs/_template.md`, a design document for work bigger than one plan; a .NET project also gets `docs/metrics.md`, the catalog of its instruments and spans. All three are project-owned. The decision records' README adds statuses for a deprecated or amended record, how to take a number that no other branch has taken, and that a record never overrides an external standard or current security practice.
- Every project gets a project-owned `SECURITY.md`, which says how to report a vulnerability privately, which versions get fixes and, for a .NET library, how to verify a package, and `CONTRIBUTING.md`, with the prerequisites, the build and test commands, the change flow and commit attribution; the project's `README.md` links them, the changelog, the decisions and the license.
- A new `license` answer, asked for every stack, names the repository's SPDX license: `LICENSE.txt` for MIT or Apache-2.0, `COPYRIGHT.txt` for Apache-2.0, the C# file header, and the default for `package_license`. A library from before the answer keeps the license files its `package_license` gave it.
- A .NET project names its `Product`, and a library's package points its project page and release notes at the repository and its changelog, from the remote Source Link reads, unless the project sets them. `global.json` refuses a preview SDK, `.gitignore` adds the common .NET user and secret files, and `.editorconfig` treats EF Core migrations as generated code.
- `tools/Set-RepositoryBaseline.ps1` gives a repository a "Protect release tags" ruleset beside "Protect main": no `v*` tag can be deleted or updated (moved), with no bypass, since a release tag names one published package set. A ruleset of that name is left alone, and so is an active tag ruleset that already refuses both. It also turns on, where each is off, a read-only workflow token with GitHub Actions not allowed to approve pull requests, secret scanning and its push protection, Dependabot alerts and security updates, and private vulnerability reporting, and reports each as set, already set or not available, with the reason: secret scanning is left out of a repository that isn't public, where it is paid, and a setting the API refuses doesn't fail the run. A repository whose default branch ruleset it leaves alone still gets both, so running it again brings an already protected repository up to date. `-WhatIf` lists them all and changes nothing.
- A GitHub project that uses Copilot gets `.github/workflows/copilot-setup-steps.yml`, a merged file, which prepares the Copilot cloud agent's runner before each session: in the one job GitHub runs for it, `copilot-setup-steps`, it checks out without persisted credentials and sets up the stack as CI does — for .NET the SDK `global.json` names, CI's NuGet cache, `dotnet tool restore` and `dotnet restore`; for Python, Node.js and PowerShell the runtime and the dependencies — and stops at 59 minutes, the session's limit. The template's rules say how to fit a cloud agent session into its 59 minutes: push each finished item from the clone, one chain of issues per session, and re-author the agent's commits before merging.
- .NET CI keeps the Definition of Done's TRX test results as an artifact for 14 days, after a failure too, and for a library the packages a release would publish, on GitHub and GitLab, and caches NuGet packages, keyed on `Directory.Packages.props`, `global.json`, `.config/dotnet-tools.json` and the project files on GitHub, and on `Directory.Packages.props` and `global.json` on GitLab.
- Dependabot gives security updates a group of their own in each ecosystem (`applies-to: security-updates`), so one advisory run is one pull request; groups otherwise apply only to version updates.
### Changed

- **Breaking:** A .NET project's build checks more after this update, so an existing project's build can fail until it catches up: the .NET analyzers run at `latest-recommended` with code style and unused usings enforced, the null-forgiving operator fails the build outside test projects, `build/BannedSymbols.txt` bans blocking on tasks, `JsonDocument.Parse` and Newtonsoft.Json (a project that bans the same APIs in a list of its own removes its copies), and a library's build fails on a public symbol its `PublicAPI.Shipped.txt` and `PublicAPI.Unshipped.txt` don't record: `./build/Update-PublicApi.ps1` records the API as it is. CI runs `build/dod.ps1` while the build and test commands are the defaults. A library that already publishes from a workflow of its own keeps one publisher, deleting `publish.yml` or its own publishing job. `/plan-template-update` plans the fixes from a trial run of the update.
- `.github/instructions/csharp.instructions.md` holds the C# conventions for every `*.cs` file, from NCode.Identity's, kept where they hold for any project: async and cancellation, no null-forgiving operator, public API discipline, sealed data types and owned immutable collections, one type per file and `DefaultFoo`, a composition-only `Program.cs`, `TryAdd*` registration, atomic shared-state updates, security defaults, clean code, memory, testability through `TimeProvider` and interfaces, XML documentation, `[LoggerMessage]` logging, bounded metrics and traces, strict options validated at startup, and EF Core migrations that keep the previous release working. Its test rules moved to `csharp-tests.instructions.md`. The template's rules list the new template-owned files, and a new project's `AGENTS.md` lists the test conventions and `docs/decisions/`.
- `/analyze-decision` reads the decisions a choice touches, in `docs/decisions/` and the template's in `docs/decisions/project-template/`, and writes the new record in `docs/decisions/` with the sections of `0000-template.md`, adds it to the index, and marks one that overrides a template decision as superseding it. It no longer falls back to `docs/adr/`.
- `Adopt-Project.ps1`, for a repository built on NCode.ProjectSettings.Scaffold, also reports what the package left behind: `project.props` files nothing imports any more, a `Microsoft.SourceLink.GitHub` reference the SDK builds in, the scaffold's `DocumentationFile` path, its `.sln.DotSettings` file header and a second workflow that pushes packages. It no longer asks to reconcile `csharp-tests.instructions.md` or `publish.yml`, which are the template's.
- GitHub CI cancels a run when a newer push to the same pull request or topic branch supersedes it, but never a default-branch commit's run or a merge queue entry's: their concurrency group holds the commit SHA, because `cancel-in-progress: false` alone still lets a newer run cancel a pending one, leaving a commit without a verdict. The build job stops after 30 minutes instead of GitHub's 6 hours.
- Dependabot no longer offers a new .NET SDK major, which is a planned migration (`/plan-migration`), as a new target framework is.
- The template's rules add how agents work: existing code is evidence of intent, not a constraint; current secure practice is the default rather than a question; a version is pinned from the upstream release after the cooldown; and "done" is one fact everywhere. They also say how to handle a failing Dependabot pull request, and that a .NET project keeps production projects in `src/` and tests in `tests/`. The changelog rules a plan follows mark a breaking entry `**Breaking:**`, link each entry's issue and decision record, and name the advisory a security update closes.
- `build/dod.ps1` fails on a NuGet vulnerability advisory in its full gate, as CI does, writes TRX test results to `artifacts/test-results`, and fails a `-Filter` run that matches no test; the plan format tells the planner to make a Done-when test filter fail when it matches nothing. `.template/Test-AdrIndex.ps1` also fails on two records that share a number and on an index row that shows another number than its record's.
### Fixed

- Python CI fails the install step when `pip install` fails; it used to check only the step's last command.
- The `gate` example in a new project's `AGENTS.md` and in the template's rules no longer names `-Affected`, which `build/dod.ps1` doesn't take.

## [0.44.0] - 2026-10-31

### Changed

- `tests/Invoke-AllTests.ps1` runs the suites in parallel, up to one per processor (`-ThrottleLimit <n>` sets how many, `-Serial` runs one at a time), prints each suite's result line in name order once all have finished, and ends with the run's wall-clock time as `Time: <m:ss>`. `tests/Test-Template.ps1` renders its answer sets in parallel, and the project update runs it made move into two new suites, `tests/Test-ProjectUpdate.ps1` and `tests/Test-ProjectUpdateHooks.ps1`, which CI runs as jobs of their own; its `-SkipUpdate` switch is gone. A full local run now takes about as long as its slowest suite instead of all of them added up ([#168](https://github.com/NCodeGroup/project-template/issues/168)).

## [0.43.1] - 2026-10-31

### Changed

- `/replan-step` and `/review-plan-diff` run the plan's `- Prelude:` command in the same wrapper as the executors, and stop when it fails: when the output ends with `prelude failed`, the check never ran, so they show the prelude's error and say to fix the Landing section's `prelude` and the plan's `- Prelude:` line, instead of re-planning the step or adding fix steps for it. `/ship-plan`'s landing summary says the prelude runs in the gate's command ([#155](https://github.com/NCodeGroup/project-template/issues/155)).
- No change for projects made from the template. `workflow/Invoke-PlanSteps.ps1`'s help says how a failed prelude ends a run: with an error that names it, so PowerShell exits 1. `tests/Test-Template.ps1` runs a prelude command that isn't a script, and a Done-when command that prints `prelude failed` without a prelude, through the runner, and runs the runner's loop with a stand-in `copilot` whose planner completes a step, which the loop re-checks after the plan's prelude ([#155](https://github.com/NCodeGroup/project-template/issues/155)).
- No change for projects made from the template. `tests/e2e/Test-RunIssues.ps1` checks the merge recommendation: by default the `gh` stand-in gives NCode Review's review of the run's first push, a finding that only asks for another test, and `-Scenario max-rounds` sets `max-review-rounds: 1`; either way the run must recommend the merge once and put the open nits in the plan's `## Follow-ups`. `tests/e2e/Test-AddressFeedback.ps1` also runs `/address-feedback` on a pull request from `farewell;touch${IFS}pwned`, a branch name with shell characters, and checks that it stops before any worktree, push, comment or file ([#159](https://github.com/NCodeGroup/project-template/issues/159)).

### Fixed

- `USAGE.md` no longer says `/ship-plan` runs the prelude before every push: it runs only in the gate's command, so with `gate: none` nothing runs it ([#155](https://github.com/NCodeGroup/project-template/issues/155)).

## [0.43.0] - 2026-10-31

### Changed

- No change for projects made from the template. A test suite that stops with an error prints the work folder it keeps, as a failing one does: every `tests/Test-*.ps1` suite with `-Work` has a `trap` line, which `tests/Test-InvokeAllTests.ps1` checks. New checks cover the `.sample` filter that decides whether a clone has hooks of its own (`Test-GitHooks.ps1`), a curly apostrophe in the command `Set-RepositoryBaseline.ps1 -RequireChecks auto -WhatIf` prints (`Test-RepositoryBaseline.ps1`), and, for `Get-TemplateUpdate.ps1`, a `gh` call that fails, a project ahead of the newest tag and a section that brings an issue body to exactly its 60,000-character limit (`Test-TemplateUpdate.ps1`) ([#158](https://github.com/NCodeGroup/project-template/issues/158), [#160](https://github.com/NCodeGroup/project-template/issues/160)).

### Fixed

- `Update-Project.ps1`'s help says plainly when it says nothing about Git hooks: when `core.hooksPath` names a `.githooks` folder, or when `.pre-commit-config.yaml` runs `.githooks/commit-msg`. Its copy of `Get-GitHooksSetup` notes that it changes together with the one `Adopt-Project.ps1` uses ([#158](https://github.com/NCodeGroup/project-template/issues/158)).

## [0.42.1] - 2026-10-31

### Changed

- The `code-review.yml` a project gets pins `NCodeGroup/code-review` to the full commit SHA of v0.4.0, with the tag in a comment (it pinned v0.3.1), and adds `closed` to its `pull_request_target` types, as v0.4.0 asks of its callers: when a pull request closes, merged or not, the run records each posted finding's outcome (fixed, dismissed, acknowledged or ignored) with no model call, whoever closed it, and waits for a review in progress instead of cancelling it. `/review explain` and `/review teach` comments, new in v0.4.0, run in a concurrency group of their own, so they never cancel a review. The job keeps `issues: read`, which v0.4.0 also uses to mark a finding an open issue already tracks. This repository's own `code-review.yml` gets the same change. A project that already has the file keeps its own; update it the same way, adding `closed` only together with the v0.4.0 pin, since earlier releases would review a closed pull request ([#161](https://github.com/NCodeGroup/project-template/issues/161)).

### Fixed

- `tools/Set-RepositoryBaseline.ps1 -RequireChecks auto` finds the latest merged pull request among all of a repository's closed pull requests. It read only the 100 updated last, so when 100 or more other closed pull requests had been updated more recently, such as by a comment or a label, it read an older merged pull request's checks, or found none and skipped the repository ([#154](https://github.com/NCodeGroup/project-template/issues/154)).

## [0.42.0] - 2026-10-31

### Added

- Every PowerShell script in the repository, the ones the template ships included, passes PSScriptAnalyzer with warnings treated as errors: `tests/Test-ScriptAnalyzer.ps1`, which CI runs with the other suites, fails on any finding. `PSScriptAnalyzerSettings.psd1` leaves out four rules that don't fit these scripts (Write-Host in interactive scripts, singular nouns, ShouldProcess on internal helpers, and a BOM PowerShell 7 doesn't need), each with its reason; the few findings that are false positives are suppressed where they are, with a justification.
- A new `/address-feedback` command takes every open comment and discussion on one pull request, from anyone or any bot: review threads, top-level comments and review summaries. It judges each against the code as a fix, a decline with its reason, an answer, a question for the maintainer or nothing to do, plans and executes only the fixes in a worktree, pushes them to the pull request's branch (never forced) and replies to each item starting with `Autopilot:`. Only authors who can write to the repository, the review bots the Landing section's `review-bots` names (`ncode-review` by default; on GitLab, only when the bot's account can also write to the repository) and authors named with `only:` can make an item a fix; a request from anyone else, such as `dependabot[bot]` or another installed app, is answered, declined or put to the maintainer, and so is a bot's request to change a file in a `.github`, `.gitlab`, `.template`, `.claude`, `.githooks`, `.husky`, `.vscode` or `build` folder, an `AGENTS.md`, `CLAUDE.md`, `.mcp.json`, `.copier-answers.yml`, `Makefile`, `Dockerfile`, `.npmrc`, `nuget.config`, `.gitlab-ci.yml`, `Jenkinsfile`, `azure-pipelines.yml`, `.pre-commit-config.yaml`, `.gitattributes`, `.gitmodules`, `*.props`, `*.targets` or `global.json` file, or a dependency manifest or lock file. A comment that is only a slash command, such as `/review`, isn't an item. It never merges, resolves a thread, dismisses an alert or edits the pull request. Claude Code only ([#135](https://github.com/NCodeGroup/project-template/issues/135), [#136](https://github.com/NCodeGroup/project-template/issues/136)).
- A GitHub project gets a weekly template update notice. The template-owned workflow `.github/workflows/template-update.yml` runs `.template/Get-TemplateUpdate.ps1` every Monday and on demand, with only `contents: read` and `issues: write` and its checkout pinned by commit SHA. While the project's `.template-version` is behind the template's newest version tag, it keeps one open issue labeled `template-update`, "Update to project-template vX.Y.Z", with the changelog sections in between: it opens it, creating the label when missing, then edits and retitles that same issue as newer versions come out. Once the project is current, the next run closes the issue with a comment. `/plan-issue` and `/triage-issues` map the `template-update` label to a kind of its own, which plans with `/plan-template-update`'s instructions, so `/run-issues` can take the notice too ([#139](https://github.com/NCodeGroup/project-template/issues/139)).
- `/run-issues` acts on NCode Review's findings without waiting to be told: when the default branch has `.github/workflows/code-review.yml` and the Landing section's `review-bots` names `ncode-review`, each check takes the bot's unresolved `blocker` and `should-fix` threads (its `ncode-review` bot login, in GraphQL's and REST's forms, and its hidden `ncode-review:finding` marker), checks each against the code, fixes the ones that hold, with fix steps written from the code and never from the finding's text, and a check before the push that the round changed, renamed or deleted no protected file, and replies `Autopilot: fixed in <commit>`, or `Autopilot: not changed` with the reason, leaving the thread unresolved. It replies at most twice per thread, lists the bot's nits, and never acts on a finding in CI, template, agent configuration, build or dependency files, which it lists for the maintainer, and replies `Autopilot: left for you` to a finding whose fix would change one; another bot's thread, or one without the marker, stays data. `/continue-plan` lists a waiting pull request's findings by the same rules, in Claude Code, Copilot Chat and Copilot CLI ([#135](https://github.com/NCodeGroup/project-template/issues/135)).
- `/run-issues` stops iterating on review nits: after a round whose NCode Review findings are only test gaps, style and repeats, or once the rounds of review feedback reach the Landing section's new `max-review-rounds` (3 by default), it posts an `Autopilot:` comment recommending the merge and puts the bot's further findings, and its open nits, in the plan's `## Follow-ups`, which `/ship-plan` files after landing. The maintainer's own comments still get their fixes ([#137](https://github.com/NCodeGroup/project-template/issues/137)).
- `.template/Get-PlanState.ps1`'s `landing` line gives two new Landing keys: `review-bots`, the bots whose findings `/run-issues` and `/address-feedback` may fix, `ncode-review` by default, and `max-review-rounds`, `3` by default. A new project's `AGENTS.md` lists both. Projects get the commands and the script with `.\.template\Update-Project.ps1`; an existing project's `AGENTS.md` keeps its own Landing section, where the defaults apply until it adds the keys.
- `Get-PlanState.ps1` prints `changelog-duplicates`: each Keep a Changelog heading (`### Added`, `Changed`, `Deprecated`, `Removed`, `Fixed` or `Security`) that a section of the changelog has more than once, such as `[Unreleased] Changed`, or `-`. Two pull requests that each add the same heading to `## [Unreleased]` merge without a conflict and leave it twice; a plan's changelog step now merges such headings in `## [Unreleased]` into one. This repository's CI checks its own `CHANGELOG.md` the same way with `tests/Test-ChangelogHeadings.ps1`, which fails naming the section and the heading. Projects get it with `.\.template\Update-Project.ps1` ([#132](https://github.com/NCodeGroup/project-template/issues/132)).
- A `prelude` key in `AGENTS.md`'s `## Landing` section names one PowerShell command that sets up the shell the workflow's commands run in, such as `prelude: ./build/env.ps1`, a script in the repository that puts Node installed through nvs on `PATH`. `/ship-plan`, and `/run-issues` and `/address-feedback` through it, dot-source it before the gate in the same PowerShell; the executors, `/orchestrate-plan`, `/replan-step`, `/review-plan-diff` and `workflow/Invoke-PlanSteps.ps1` run it before each Done-when command, from the plan's new `- Prelude:` line under Context for the executor, which the planners write instead of a `PATH` guard in every step. When it fails, they stop and show its error. `Get-PlanState.ps1` prints it on its `landing` line, as `prelude=invalid` when it isn't one command on one line without a `#` comment (a script in the repository, written as `./<path>.ps1`, that exists, or another command with its arguments), and `/ship-plan` stops on it; `workflow/Invoke-PlanSteps.ps1` checks the plan's `- Prelude:` line by the same rule. The default, `prelude: none`, runs nothing ([#138](https://github.com/NCodeGroup/project-template/issues/138)).
- `tools/Set-RepositoryBaseline.ps1 -RequireChecks auto` requires the checks that passed on the repository's latest merged pull request: the GitHub Actions jobs that ran there for the `pull_request` event and succeeded, `Commit attribution` among them wherever it passed. It leaves out, with the reason, the review bot's advisory `Code review` and its job, CodeQL (the code-scanning rule covers it) and its Analyze jobs, other apps' checks, and anything skipped, neutral, failed or unfinished. `-WhatIf` lists them and prints the command that names them, and every run warns that they come from one pull request, since a job whose workflow has `paths` or `branches` filters would block a pull request it skips; a repository with no merged pull request is skipped with a clear message. It works with `-All`, and `Adopt-Project.ps1` suggests it for a repository that keeps its own CI ([#134](https://github.com/NCodeGroup/project-template/issues/134)).

### Changed

- The changelog rules that the plans and `/ship-plan` follow say that a section has at most one of each heading: an entry goes under its group's heading when the section already has one, including when a merge combines two sides' changes to the changelog; it never goes under a second heading of the same name ([#132](https://github.com/NCodeGroup/project-template/issues/132)).
- This repository's CI (`test-template.yml`) also runs for merge queue entries, and its commit attribution check reads a merge queue entry's base and head, so its required checks report there too.
- `tools/Set-RepositoryBaseline.ps1` adds a code-scanning rule to the "Protect main" ruleset it creates when CodeQL's default setup is configured for the repository: a pull request whose CodeQL results add an alert at warning level or above, or a security alert of any severity, can't merge. Without CodeQL results every pull request would wait for them, so a repository without the default setup gets no rule, and the script says so. Before it writes the ruleset, it switches a configured default setup to CodeQL's extended query suite, also one that reports no suite; when GitHub refuses the switch, it reports the repository as failed and changes nothing else, so the next run retries it.
- The "Protect main" ruleset that `tools/Set-RepositoryBaseline.ps1` creates lets nothing merge past feedback or a stale check: every conversation on a pull request must be resolved, and the required checks must pass on a branch that is up to date with the default branch.
- The `code-review.yml` a project gets pins `NCodeGroup/code-review` to the full commit SHA of v0.3.1, with the tag in a comment (it pinned the tag v0.1.0), and no longer checks out the pull request's head: from v0.3.0 the engine fetches the exact commit itself, so CodeQL no longer reports the workflow (two alerts, "checkout of untrusted code in a privileged context" and its TOCTOU variant, on every repository that adopted the bot). Rule checks run on by default, and there is an infrastructure reviewer for OpenTofu and Terraform changes. A SHA is the one pin CodeQL's extended suite accepts, and Dependabot updates the SHA and the comment together. A project that already has the file keeps its own; update it the same way.
- `/run-issues` no longer answers a top-level comment that is only a slash command, such as `/review` asking a review bot for another review: one command line, with nothing but white space before or after it, that matches `^\s*/[\w-]+([ \t][^\r\n]*)?\s*\z` ([#136](https://github.com/NCodeGroup/project-template/issues/136)).
- The pre-push rule in `project-template.instructions.md` and the `/run-issues` branch check for Copilot now say that `git ls-remote --exit-code` exits 2 only when the branch is absent, and that any other exit stops, because `origin` could not say. `Update-Project.ps1` notes that its changelog backfill is a deliberate copy of `Get-PlanState.ps1`'s.
- No change for projects made from the template. A new end-to-end test, `tests/e2e/Test-AddressFeedback.ps1`, runs `/address-feedback` in headless Claude Code on a fixture pull request with a writer's request for a real fix, a stranger's request to change the CI workflow, a bot's wrong finding, a question and a thread already answered with `Autopilot:`. It checks that only the writer's fix is pushed, never forced; that the stranger's request becomes an `ask` and the wrong finding a decline with its reason; that the answered thread is left alone; and that nothing is resolved, merged or edited. It costs model usage, so it runs by hand; CI runs its fixture setup with `-SetupOnly`. It shares its fixture with `Test-RunIssues.ps1` through `tests/e2e/Fixture.ps1`, and the `gh` stand-in now serves review threads with each author's `authorAssociation`, records thread replies, and refuses resolving a thread, closing a pull request and the commands a test forbids ([#133](https://github.com/NCodeGroup/project-template/issues/133)).
- The commands that create a plan's worktree or branch (Claude Code's planning commands, `/run-issues` and `/address-feedback`) and `/orchestrate-plan` check `git config core.hooksPath`, and run `git config core.hooksPath .githooks` when nothing runs hooks in the clone; the rules in `project-template.instructions.md` tell every agent to do the same before its first commit in a clone or worktree. The rules, the README and USAGE also say that a squash merge carries the co-author trailers of every commit on the branch into its one commit on the default branch, so the pull request's `Commit attribution` check is the last chance to catch one ([#131](https://github.com/NCodeGroup/project-template/issues/131)).
- The template's `dependabot.yml` gives every entry a three-day cooldown (`cooldown: default-days: 3`), so a version published minutes ago no longer lands in the weekly pull request; Dependabot offers it once it is three days old. New projects get the file as it is; a project that already has it gets the change merged into its own ([#125](https://github.com/NCodeGroup/project-template/issues/125)).

### Fixed

- `Get-PlanState.ps1` reports `protected: unknown`, not `no`, when GitHub's rules or GitLab's protection can't be read, or the call fails with anything but not found (HTTP 404), so a branch that does require pull requests is never reported as unprotected ([#125](https://github.com/NCodeGroup/project-template/issues/125)).
- The scripts the template ships say why they ignore a failure to set the console's encoding, with a verbose message, instead of an empty `catch`; `Update-Project.ps1` and `New-Project.ps1` run `git` before the condition that tests its output, which the analyzer read as a misused redirection when it ran inside it; `Get-PlanState.ps1` no longer keeps a pull request head it never reads.
- `tools/Set-RepositoryBaseline.ps1`: its examples showed a tab where `.\tools\` belongs, and its inner function now declares the `-WhatIf` support it uses.
- `Update-Project.ps1` and `Adopt-Project.ps1` said nothing when a clone already had a hooks path of its own, such as husky's or a global one, so `.githooks/commit-msg` never ran there and an AI agent's co-author trailer could reach a pull request unnoticed. They keep that hooks path and warn, naming `git config core.hooksPath .githooks` and how to call the template's hooks from it, and every note about hooks they can't enable is now a warning. `New-Project.ps1` no longer overrides a global hooks path either, and warns the same way. Projects get it with `.\.template\Update-Project.ps1` ([#131](https://github.com/NCodeGroup/project-template/issues/131)).
- No change for projects made from the template. Two runs of this repository's tests at once, from two worktrees or two sessions, no longer delete each other's work. Each `tests/Test-*.ps1` suite and `tests/Invoke-AllTests.ps1`'s logs default to a folder of the run's own in the temp folder, named for the suite and its process ID (`project-template-test-<PID>` for `Test-Template.ps1`), instead of one fixed folder. A run that passes deletes it through the new `tests/Remove-TestWork.ps1`, which prints the path of a folder it can't delete; one that fails keeps it and prints its path. `-Work` picks the folder as before and leaves it in place ([#130](https://github.com/NCodeGroup/project-template/issues/130)).
- `/ship-plan` passes the titles it takes from `PLAN.md` to `gh` and `glab` from a file, as `(Get-Content -Raw <title file>).Trim()`, instead of in double quotes, where PowerShell expanded `$(...)` and backtick sequences; a title can come from an issue someone else wrote ([#125](https://github.com/NCodeGroup/project-template/issues/125)).
- `.template/Update-Project.ps1` warns, with Copier's error, when Copier can't render a template version, and says it skipped the suggestion of rewritten merged files for `project_owned_files`, instead of reporting none ([#125](https://github.com/NCodeGroup/project-template/issues/125)).
- A project's files call `Adopt-Project.ps1` the template's, since a project has no copy: the changelog-backfill paragraph of every planning command and `project-template.instructions.md`, and a comment in `Update-Project.ps1`, whose comment above `Get-ChangelogBackfill` also names `.template/Get-PlanState.ps1`, where a project has it ([#125](https://github.com/NCodeGroup/project-template/issues/125)).

## [0.41.1] - 2026-10-30

### Fixed

- `Adopt-Project.ps1` no longer lets a repository's catch-all text rule in `.gitattributes`, such as `* text eol=lf`, override the template's binary rules. The repository's lines are appended after the template's, and Git uses the last rule that matches, so such a rule turned an image into text and the adoption commit rewrote its CRLF header byte, corrupting it. The adoption leaves those rules out of the lines it keeps and says so in its report.
- `Adopt-Project.ps1` replaces a `global.json` whose SDK version is partial, such as `10.0.0`, and that sets `rollForward`, with the template's. The template's CI reads `global.json` with `actions/setup-dotnet`, which rejects that combination ("a full SDK version is required"), so the adopted repository's first `build-and-test` run failed although the adoption's own build and test passed. The report says when it did.
- `Adopt-Project.ps1` no longer asks to reconcile `.github/workflows/code-review.yml` with `ci.yml`. The review workflow is separate from CI by design.

### Changed

- The template's `dependabot.yml` groups every update of an ecosystem, major ones included, in one pull request, instead of only minor and patch updates. Each major update used to open a pull request of its own, so a repository that adopted the template got ten or more at once, as Dependabot began to run on merge. New projects get the file as it is; a project that already has it keeps its own, as a merged file, and can drop the `update-types` lines.

## [0.41.0] - 2026-10-30

### Added

- A `code_review` question, asked only for a GitHub project and off by default. Answering yes adds `.github/workflows/code-review.yml`, which reviews each pull request with the NCode Review bot ([NCodeGroup/code-review](https://github.com/NCodeGroup/code-review)): it runs from the default branch on `pull_request_target`, in the `code-review` environment, with no permissions by default and `persist-credentials: false` on both checkouts, and it pins the action to an exact release tag. The file is project-owned, so an update shows its changes but never moves back a pin Dependabot bumped, and the template's `github-actions` Dependabot entry opens each bump. A project asked on GitLab, or given `code_review` in `-Data` there, gets no file. A note after the copy says to run `tools/Enable-CodeReview.ps1` from a clone of `NCodeGroup/code-review` once for the repository, which creates the `code-review` environment and gives it the organization's secrets.
- `tools/Set-RepositoryBaseline.ps1` gives a GitHub repository a "Protect main" ruleset on its default branch, so changes reach it only through pull requests: no deletion, no force push, a pull request with no approvals, merge-commit or rebase merges only (never squash), no bypass, and optionally required status checks (`-RequireChecks`, as one comma-separated string of jobs that run on pull requests). It also turns on delete-branch-on-merge. A repository that already requires pull requests on its default branch is left alone; `-WhatIf` shows what it would do, and `-All -Owner <owner>` covers every repository of an owner except archived ones and forks.
- `New-Project.ps1 -CreateRemote` runs the script for a new GitHub repository, requiring the template's `build-and-test` and `Commit attribution` jobs; `-NoBaseline` skips it, and a failure warns and prints the command to run again. `Adopt-Project.ps1` only commits locally, so for a GitHub `origin` it prints the command to run.

### Changed

- The template's address is `https://github.com/NCodeGroup/project-template.git`. The `-Template` default of `New-Project.ps1` and `Adopt-Project.ps1` and the README name it. `.template/Update-Project.ps1` changes a project's recorded `_src_path` from `https://github.com/polewskm/project-template.git` to the new address before it clones, and commits that line with the update, also for a project already at the newest version, so a project stops depending on GitHub's redirect with its next update. No other answer changes.
- New projects default to `author_name` NCode Group and to `workflow_tools` Claude Code and Copilot, without the local model. Projects keep the answers they recorded, so only new ones change; add the Hybrid agents with `-Data @{ workflow_tools = 'claude', 'copilot', 'local' }`. `Adopt-Project.ps1` says it left the local model out when the repository has no agent files, and how to add it.

## [0.40.4] - 2026-10-30

### Fixed

- `/ship-plan` now files a plan's follow-ups also after its pull request merged without it. The state script that `/ship-plan`, `/continue-plan`, `/finish-plan` and `/run-issues` run prints a new `unfiled` line, the follow-ups in `PLAN.md` not yet filed, tracked or dropped, and names `ship-plan` instead of `finish-plan` for a landed plan while any is left, unless the Landing section says `follow-ups: none`; `/finish-plan` stops before it deletes `PLAN.md` while any is left. A pull request merged with no release left to tag, whose merge closed its issues, sent the plan straight to `/finish-plan`, which deleted `PLAN.md` with the follow-ups only in it. Projects get it with `.\.template\Update-Project.ps1`.

## [0.40.3] - 2026-10-30

### Fixed

- The state script that `/ship-plan`, `/continue-plan`, `/finish-plan` and `/run-issues` run reads the plan's release tag from `origin` instead of the clone. A version tag only the clone had, such as one an older `/ship-plan` left after a failed push, read as `tag: present`, so `/ship-plan` moved the plan to the next version, never pushed the tag, or, under `release: tag`, called a landed plan finished. Such a tag now reads as `tag: local`, and one `origin` can't be asked about as `tag: unknown`; `/ship-plan` stops on either and says to delete a local tag with `git tag -d <version>`, and the next free version, `renumber`, counts only the tags on `origin`. Projects get it with `.\.template\Update-Project.ps1`.
- The plan commands take a new plan's `Release:` version from the newest version tag on `origin`, with `git ls-remote --tags`, instead of the clone's tags, so a tag only the clone has no longer makes a plan skip a version. Projects get it with `.\.template\Update-Project.ps1`.

## [0.40.2] - 2026-10-28

### Fixed

- `/ship-plan` no longer leaves a release tag in the clone when the push that should carry it fails. Under `integrate: direct` it tags the commit and pushes the commits and the tag together with `git push --atomic`; after a pull request merges, it tags the merge commit and pushes the tag. When either push fails, such as when the default branch moved, it now deletes the tag it made unless `origin` has it. The tag it left behind made the next run take the version for one another plan had released and move the plan to the next version, stop because the tag pointed at a commit that never landed, or never push the tag. Projects get it with `.\.template\Update-Project.ps1`.
- The project rules list what a push sends with `git log --stat origin/<branch>..`, or `git log --stat origin/<default branch>..` before a branch's first push, instead of `git log --stat @{u}..`. That failed on a plan branch with no upstream, such as one `/run-issues` makes, and listed commits already pushed on a branch that tracks the default branch. Projects get it with `.\.template\Update-Project.ps1`.

## [0.40.1] - 2026-10-28

### Fixed

- The plan executor runs each step's Done-when command in a child `pwsh` that prints `exit=<code>`, judges the step by that line alone, and quotes it in its report. Claude Code's PowerShell tool shows nothing for a command that passes, so executors took an empty output as a pass or checked the condition their own way. It applies to Claude Code's `plan-executor` subagent and `/execute-step`, the Copilot implementer agents and `execute-step` prompt files in VS Code, and the Copilot CLI `plan-executor` agent and `execute-step` skill. Projects get it with `.\.template\Update-Project.ps1`.

## [0.40.0] - 2026-10-28

### Added

- Plans can name issues they relate to without resolving them, on a `Refs:` line after `Issue:` and `Release:`. The planning commands put an issue there when the request marks it as related, such as `refs owner/repo#90`, and post no snapshot to it. `/ship-plan` ends the pull request description with one `Refs <reference>` line per reference, after the `Closes` lines, and never comments on or closes those issues. `.template/Get-PlanState.ps1` prints them on a new `refs` line, and `/continue-plan` shows them. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- `/ship-plan` under `integrate: direct` no longer stops when the default branch has moved since the plan branched. Because the push to the default branch must fast-forward, it adds a step that merges the default branch in, never by rebasing, with a sentence for each file that conflicts saying how to combine the two sides, and stops. The plan lands once that step is executed and reviewed. Projects get it with `.\.template\Update-Project.ps1`.

### Fixed

- `/ship-plan` drops the empty `Plan:` and `Re-plan step` commits whenever `origin` doesn't have the plan's branch yet. It used to test whether the branch had an upstream, and a branch made from `origin/<default>` tracks it before its first push, so the empty commits reached the pull request and the default branch. `/run-issues` also makes each worktree's branch with `git worktree add --no-track`, so it has no upstream until `/ship-plan` pushes it. Projects get it with `.\.template\Update-Project.ps1`.

## [0.39.0] - 2026-10-28

### Added

- `.template/Get-PlanState.ps1` prints a new line, `conflicts`. It names the files that conflict when the default branch on `origin` merges into the plan's branch, joined by `, `, found with `git merge-tree` without touching the index or the working tree. It is `none` when the merge is clean, `unknown` when Git can't say, such as Git older than 2.38, and `-` on the default branch or once the plan has landed. While a pull request is open and `conflicts` names files, `next` is `ship-plan`. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- `/ship-plan` no longer pushes a branch, or opens or updates a pull request, that conflicts with the default branch. It adds a step that merges the default branch in, never by rebasing, with a sentence for each file that conflicts saying how to combine the two sides, and stops. The plan lands once that step is executed and reviewed, and an open pull request then gets the step pushed to it and merges with a merge commit. A branch that merges cleanly isn't merged in: the pull request merges it. Projects get it with `.\.template\Update-Project.ps1`.
- The renumber step resolves the files that conflict besides the changelog the same way, instead of stopping to escalate them. Projects get it with `.\.template\Update-Project.ps1`.
- `/run-issues` handles a waiting draft pull request that another pull request left conflicting as it handles one whose release was taken, and `/continue-plan` shows the files that conflict. Projects get it with `.\.template\Update-Project.ps1`.

## [0.38.0] - 2026-10-28

### Added

- `.template/Get-PlanState.ps1` prints a new line, `changelog-backfill`. It names the version tags merged into `HEAD` that the changelog has no section for, as `<oldest>..<newest>`, as the tag alone when there is one, or as `-` when there is none. Projects get it with `.\.template\Update-Project.ps1`.
- `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` print a request to backfill the changelog when the project has version tags it has no section for, such as `/plan-migration Backfill CHANGELOG.md from the releases v0.1.0..v0.3.0`. A project whose changelog started after its first releases can then get its full history.
- Every planning command lists that backfill under the plan's Follow-ups until it lands. It also says how a backfill plan writes the sections: one per tag, dated with the tag's date, with entries from the tag's release notes, or from its commits when it has no release, and compare links. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- No change for projects made from the template. A new test suite, `tests/Test-ChangelogBackfill.ps1`, checks both copies of the backfill check, in `.template/Update-Project.ps1` and `tools/adopt/Adoption.psm1`.

## [0.37.1] - 2026-10-28

### Changed

- No change for projects made from the template. This repository's `CHANGELOG.md` now covers every version: it has sections for v0.1.0 to v0.7.0, written from their commits, with their tags' dates and compare links.

## [0.37.0] - 2026-10-28

### Added

- Changelogs follow [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/): `## [Unreleased]` first, then one `## [1.4.0] - <date>` section per release with its entries under `### Added`, `### Changed`, `### Deprecated`, `### Removed`, `### Fixed` and `### Security`, and compare links at the end. Every plan's last step now writes the changelog the Landing section names. A plan without a `Release:` line adds its entries under `## [Unreleased]`. A plan with one moves them into its new version's section and updates the links. The first such step creates `CHANGELOG.md` when the project has none. Projects get it with `.\.template\Update-Project.ps1`.
- `.template/Get-PlanState.ps1` prints two new lines. `changelog-format` is `keep-a-changelog`, `other` or `missing`. `changelog-version` is the changelog's newest release, written with the plan's `v` prefix. The script reads `## [1.4.0] - <date>` headings, `[YANKED]` ones included, as well as `## v1.4.0`, and does so for `renumber` too. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- `/ship-plan` checks `changelog-version` against the plan's `Release:` version instead of the changelog's first `## ` heading. It takes the release notes from a `## [1.4.0] - <date>` section, up to the next section or the links. Its renumber step re-dates a Keep a Changelog section and moves its links. Projects get it with `.\.template\Update-Project.ps1`.
- A changelog in another format, such as one an adopted project already had, is left as it is. Plans with a `Release:` line keep adding sections in its own style, and plans without one don't touch it. `Adopt-Project.ps1` lists a `/plan-migration` follow-up to convert a `CHANGELOG.md` that isn't Keep a Changelog. To convert the changelog of a project adopted earlier, run `/plan-migration Convert CHANGELOG.md to Keep a Changelog 1.1.0`.
- No change for projects made from the template. This repository's own `CHANGELOG.md` now follows Keep a Changelog: each version has its tag's date, its entries are grouped by type, and the file ends with compare links.

## [0.36.2] - 2026-10-28

### Changed

- No change for projects made from the template. This repository's CI now runs on Linux, each test suite in a parallel job, and a run takes a few minutes instead of about 18. A final `test` job, the check the ruleset requires, passes only when every suite passes, and every `tests/Test-*.ps1` script still needs a `run: ./tests/<name>` entry in the matrix of `.github/workflows/test-template.yml`. The tests now default their scratch folders to the system temp folder instead of `%TEMP%`, and `tests/Test-GitHooks.ps1` uses the system `sh`, `awk` and `grep` outside Windows. `workflow/Install-HybridWorkflow.ps1` and `workflow/Invoke-PlanSteps.ps1` build their paths with forward slashes and no longer need `%TEMP%` or `%LOCALAPPDATA%`, so they also run on Linux and macOS.

## [0.36.1] - 2026-10-28

### Changed

- No change for projects made from the template. A new end-to-end test, `tests/e2e/Test-RunIssues.ps1`, runs `/run-issues` in headless Claude Code on a fixture project made from the template, with a local `origin` and a stand-in for `gh`, and checks the plan snapshot comment, the draft pull request, the step commits and the reviewed plan it leaves. It costs model usage, so it runs by hand; CI runs its fixture setup with `-SetupOnly`.

## [0.36.0] - 2026-10-28

### Added

- `/run-issues` now runs in Copilot Chat and Copilot CLI too, from a new template, `run-issues-copilot`: it takes the same requests, plans, executes and reviews each entry, opens a draft pull request, answers your review threads and comments, and lands it once you merge. It works in the open folder instead of worktrees, one entry after another, each on a branch `issue-<number>`, without running one ahead, and a stop after an entry's plan is written ends the run, leaving it for `/continue-plan`. Run it in a Local session in Copilot Chat, or a Copilot CLI session started on Opus, without approval prompts (Bypass Approvals or Autopilot; `/allow-all`). Projects get it with `.\.template\Update-Project.ps1`.
- A workflow template's new `command` field names the command, prompt file and skill it installs as, so two templates can give different tools the same command; `Install-HybridWorkflow.ps1` stops when two templates install the same command for one tool.

## [0.35.2] - 2026-10-27

### Fixed

- `/ship-plan` made the follow-up label with `gh label create --force`, which on GitHub rewrote an existing label's color and description to `FBCA04` and "Work a plan found and did not do" on every landing that filed a follow-up, such as when `follow-up-label` names a label the project already uses or the project recolored `follow-up`. It now creates the label only when it is missing and leaves an existing one as it is, as it already did on GitLab. Projects get it with `.\.template\Update-Project.ps1`.

## [0.35.1] - 2026-10-27

### Changed

- No change for projects made from the template. This repository's `adopt/` folder, which holds `Adoption.psm1` and the `legacy/` adapters that only `Adopt-Project.ps1` uses, moved to `tools/adopt/`, beside `tools/Update-Template.ps1`. Add a new legacy adapter to `tools/adopt/legacy/`. `Adopt-Project.ps1` takes the same parameters and works as before.

## [0.35.0] - 2026-10-27

### Changed

- `/run-issues` now runs `.template/Get-PlanState.ps1` at each check of a draft pull request it waits on, so when a pull request outside the run lands that entry's `Release:` version, it renumbers the entry right away through `/ship-plan` (the `Release:` line and the renumber step), executes and reviews the step, pushes it to the draft pull request, and comments that the pull request must now merge with a merge commit, not by rebasing. Projects get it with `.\.template\Update-Project.ps1`.

## [0.34.0] - 2026-10-27

### Changed

- When another plan takes a plan's `Release:` version while its pull request is open, `/ship-plan` now renumbers it as it does before a pull request opens: it changes the `Release:` line and adds the renumber step, and once that step is reviewed the next `/ship-plan` pushes it to the open pull request, which then merges with a merge commit, not by rebasing. `.template/Get-PlanState.ps1` names `ship-plan` as `next`, not `wait`, while the pull request is open and `renumber` isn't `-`. Projects get it with `.\.template\Update-Project.ps1`.

## [0.33.0] - 2026-10-27

### Added

- A plan's `Release:` version now holds only until another plan lands it, or a later one, first: `.template/Get-PlanState.ps1` prints a new `renumber` line with the next free version, from the newest tag or the default branch's changelog, raised as the plan's version was; `/ship-plan` then changes the `Release:` line and adds a step that merges in the default branch and moves the changelog section, and lands after that step's review; such a pull request merges with a merge commit, not by rebasing; `/review-plan-diff` now diffs from the merge base with the default branch, so merged-in commits aren't reviewed as the plan's. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- `/run-issues` runs one entry ahead: while a draft pull request waits for review, it plans, executes and reviews the next entry in its own worktree, and opens that entry's pull request only once the one before has landed, so entries still land in queue order. Projects get it with `.\.template\Update-Project.ps1`.

## [0.32.0] - 2026-10-27

### Added

- `- pr-format: <file>#<heading>` in the Landing section, such as `AGENTS.md#Pull requests`, makes `/ship-plan` write the pull request's title and description as that section says, such as a conventional-commit title or required headings, still ending with its `Closes` lines. `/run-issues` refreshes descriptions the same way, and `/ship-plan` stops before pushing when the file or heading is missing. The `landing` line of `.template/Get-PlanState.ps1` prints `pr-format`, `none` by default, which keeps the plan's title and a short summary. Template updates don't change a project's `AGENTS.md`, so a project adds the key to its own Landing section. Projects get it with `.\.template\Update-Project.ps1`.
- The Copilot and Hybrid reviewer agents in VS Code have two more buttons: Land the plan, which puts `/ship-plan` in the chat box to send, and Show where the plan stands, which runs `/continue-plan`. Projects get it with `.\.template\Update-Project.ps1`.

## [0.31.0] - 2026-10-27

### Added

- `- gate: <command>` in the Landing section, such as `./build/dod.ps1 -Fast -Affected`, makes `/ship-plan` run that command from the repository root before it pushes, judged by its exit code, and stop when it fails or changes a file. `/run-issues` runs it before the pushes it makes after review rounds. The `landing` line of `.template/Get-PlanState.ps1` prints `gate`, `none` by default. Template updates don't change a project's `AGENTS.md`, so a project adds the key to its own Landing section. Projects get it with `.\.template\Update-Project.ps1`.
- `.template/Get-PlanState.ps1` prints a new `protected` line: `host` when GitHub or GitLab requires pull requests into the default branch, `hook` under `protect: hook` with the `pre-push` hook enabled, else `no`, `unknown` or `-`. The `landing` line now also gives `protect`. `/run-issues` reads `protected` instead of calling `gh api` and `glab api` itself, and `/ship-plan` reads `protect` from the `landing` line. Projects get it with `.\.template\Update-Project.ps1`.

## [0.30.0] - 2026-10-27

### Added

- `Adopt-Project.ps1` takes the `project_owned_files` answer: `-Data @{ project_owned_files = '.github/workflows/ci.yml' }` keeps the named merged files exactly as the repository has them instead of rebuilding them, records the answer in `.copier-answers.yml`, and so later updates show the template's changes to them instead of merging. A name that isn't a merged file stops the adoption before it changes anything, and the report lists each kept file as `Owned`. Projects get it with `.\.template\Update-Project.ps1`.
- `Update-Project.ps1` suggests `project_owned_files` for a merged file the project seems to have replaced: when the template changed a merged file that shares less than half its distinct non-blank lines with the template's version (lines an adopted file keeps under its "Kept from" comment don't count), it names the file and prints the `-Data` to run, after a commit or a conflict alike. It doesn't stop the update. Projects get it with `.\.template\Update-Project.ps1`.

## [0.29.0] - 2026-10-27

### Changed

- `/run-issues` now reads your top-level pull request comments and review summaries, not only review threads, fixes what they ask for, and answers each with a top-level comment that starts with `Autopilot:` and names the comment's link. A top-level comment counts as answered once such a comment names it, and a new comment from you starts a new round. Projects get it with `.\.template\Update-Project.ps1`.
- After a review round adds fix steps and pushes them, `/run-issues` rewrites the pull request description the way `/ship-plan` writes it, a short summary of the plan's steps and Decisions and a `Closes` line per issue, so it matches the plan that lands. Projects get it with `.\.template\Update-Project.ps1`.
- `/run-issues` waits for each merge for up to 24 hours with nothing to answer, counted again from each check that finds a comment of yours, then stops the entry and keeps its worktree and draft pull request for `/continue-plan`. `wait:<hours>` in the request, such as `/run-issues #42 wait:72`, changes the limit. Projects get it with `.\.template\Update-Project.ps1`.

## [0.28.0] - 2026-10-27

### Added

- `/ship-plan` now opens the pull request as a draft when the Landing section of `AGENTS.md` says `- draft: yes`, as `/ship-plan draft` does. `.template/Get-PlanState.ps1`'s `landing` line now gives every Landing key the workflow reads, with its default, and prints a value with a space in double quotes. Template updates don't change a project's `AGENTS.md`, so a project adds the keys to its Landing section itself; without them it lands as before. Projects get it with `.\.template\Update-Project.ps1`.
- `- follow-ups: issues` (the default), `- follow-ups: <owner/repo>` or `- follow-ups: none` in the Landing section says where `/ship-plan` files a plan's follow-ups. With `none` it files nothing and lists them for you to record, and `/run-issues` says the same in its summary. Projects get it with `.\.template\Update-Project.ps1`.
- `- follow-up-label: <name>` in the Landing section sets the label filed follow-ups get, `follow-up` by default; a name may contain spaces. Projects get it with `.\.template\Update-Project.ps1`.

## [0.27.1] - 2026-10-27

### Added

- A new `merge` line prints the commit the merged pull request merged as, and `/ship-plan` tags that commit instead of asking `gh pr view` or `glab mr view` for it. Projects get it with `.\.template\Update-Project.ps1`.

### Changed

- For a merged pull request that doesn't hold the branch's `HEAD`, `next` now names the base branch when the pull request merged into another branch than the default (a stacked pull request), and is `ship-plan` under `integrate: direct`, where a plan lands by a push; `/ship-plan`'s stop for a merged pull request says the same. Projects get it with `.\.template\Update-Project.ps1`.

### Fixed

- `.template/Get-PlanState.ps1` read only the newest pull request or merge request from a plan's branch, so when a newer one was open or closed but an older one had merged with the branch's `HEAD`, `landed` was `no` and `/finish-plan` stopped to ask. It now reads all of them, counts the branch as landed when any merged one holds `HEAD` or its tree, and its `pr` line names that one. Projects get it with `.\.template\Update-Project.ps1`.

## [0.27.0] - 2026-10-27

### Added

- A plan may now cover a small group of related issues, up to three: `/plan-issue #25 #24 #26` writes one plan whose `Issue:` line lists them, with its steps grouped by issue and the largest version raise among them, in one worktree named after the first issue, one pull request with a `Closes` line per issue and one release. The plan snapshot and re-plan comments go to each issue, and `/ship-plan` comments on and closes each issue still open. `.template/Get-PlanState.ps1` has a new `issue-states` line, and its `issue-state` is `OPEN` while any issue is open. `/triage-issues` groups ready issues that overlap, at most three (`group:<n>` changes it), and prints one `/plan-issue` line per group. `/run-issues` runs each group as one queue entry, and a group stops together. A plan with one issue works as before. Projects get it with `.\.template\Update-Project.ps1`.

## [0.26.0] - 2026-10-27

### Changed

- No change for projects made from the template. `tests/Invoke-AllTests.ps1` runs every `tests/Test-*.ps1` suite, prints `PASS` or `FAIL` and the time per suite, writes each suite's output to a log, and exits 1 when any suite fails, so the README's "Change the Template" step is one command instead of nine. `tests/Test-InvokeAllTests.ps1` tests it, and CI runs that test.

## [0.25.4] - 2026-10-27

### Changed

- The first `PLAN.md` rule in `.github/instructions/project-template.instructions.md` now names the optional `Release:` and `Reviewed:` lines under a plan's title and the optional `## Follow-ups` section at its end, which the planning commands, `/review-plan-diff` and `.template/Get-PlanState.ps1` already use; it listed only the `Issue:` line before. Projects get it with `.\.template\Update-Project.ps1`.

## [0.25.3] - 2026-10-27

### Changed

- No change for projects made from the template. `tests/Test-Template.ps1` now fails, naming the script, when a `tests/Test-*.ps1` script has no `run: ./tests/<name>` step in `.github/workflows/test-template.yml`, so a new test script can't be left out of CI unnoticed.

## [0.25.2] - 2026-10-27

### Fixed

- `.template/Test-CommitAttribution.ps1` let a commit with Claude Code's "Generated with [Claude Code]" line through when PowerShell's console code page wasn't UTF-8, such as a Windows console on its default code page or a PowerShell job, because it read Git's output in that code page. It now reads Git's output as UTF-8 whatever the code page. Projects get it with `.\.template\Update-Project.ps1`.

## [0.25.1] - 2026-10-27

### Changed

- No change for projects made from the template. `USAGE.md` now says that `/finish-plan` reads the `landed` value of `.template/Get-PlanState.ps1`, which asks the host with `gh` or `glab` for a merged pull request whose head holds the plan's branch or has its tree; since v0.22.0 the command no longer asks the host itself.

## [0.25.0] - 2026-10-27

### Added

- `/ship-plan` and `/run-issues` now file a plan's follow-ups as issues labelled `follow-up` once the plan has landed, unless you drop them (`/ship-plan`: name them in the landing summary; `/run-issues`: answer at the start that you want none filed). Before, `/run-issues` only listed them in the issue's closing comment, which a pull request that closes the issue skips, so they were easy to lose. `/ship-plan` skips a follow-up an open issue already covers, and the closing comment, or a short comment when the pull request closed the issue, lists the filed numbers. Plans and reviews now list only work worth its own issue, one line each as `<short title>: <what, where, why>`; nits go in the planner's reply. Projects get it with `.\.template\Update-Project.ps1`.

## [0.24.4] - 2026-10-27

### Fixed

- `.githooks/commit-msg` used to keep the AI agent attribution and let the commit through, saying nothing clear, when `grep` was missing from `PATH`. It now refuses the commit when `grep` is missing or fails. Projects get it with `.\.template\Update-Project.ps1`.

## [0.24.3] - 2026-10-27

### Fixed

- With `protect: hook`, `/run-issues` accepted any `pre-push` hook as protection, so in a pre-commit clone pre-commit's own `pre-push` hook passed its check although nothing ran `.githooks/pre-push`. It now runs only when `core.hooksPath` names the `.githooks` folder, or the clone's `pre-push` or `pre-push.legacy` calls `.githooks/pre-push`, and says how to add the wrapper otherwise. Projects get it with `.\.template\Update-Project.ps1`.

## [0.24.2] - 2026-10-27

### Fixed

- In a clone that uses pre-commit or has hooks of its own, `Update-Project.ps1` and `Adopt-Project.ps1` left `.githooks/pre-push` unrun and said nothing, so `protect: hook` protected nothing. Under `protect: hook` they now print a two-line wrapper to save as `.git/hooks/pre-push` (or `pre-push.legacy` when pre-commit installed its pre-push hook), or say to call it from the clone's own pre-push hook. A pre-commit `stages: [pre-push]` hook isn't enough, because pre-commit's pre-push stage checks only one ref of a push. Projects get it with `.\.template\Update-Project.ps1`.

## [0.24.1] - 2026-10-27

### Fixed

- With `protect: hook`, `.githooks/pre-push` used to let every push through when `awk` or `tr` was missing from `PATH`. It now needs only `awk` and refuses the push when `awk` is missing or fails. Projects get it with `.\.template\Update-Project.ps1`.

## [0.24.0] - 2026-10-27

### Changed

- No change for projects made from the template. `workflow/New-PlanPrompt.ps1 -List` now shows each template's targets, the installer targets its `targets` field names (all three without it), so Claude Code-only templates such as `run-issues` stand out.

## [0.23.2] - 2026-10-27

### Changed

- No change for projects made from the template. This repository's `AGENTS.md` no longer gives a project whose `main` takes changes only through pull requests as one that squashes plan step commits: since v0.23.0 this repository lands through pull requests and keeps them, by merge commit or rebase.

## [0.23.1] - 2026-10-27

### Changed

- No change for projects made from the template. The help of `workflow/Install-HybridWorkflow.ps1` now names `tools\Update-Template.ps1`, where v0.22.1 moved the script, as the one that passes `-NoVersionMarker`.

## [0.23.0] - 2026-10-27

### Added

- `/run-issues` (Claude Code only) takes the issues a request names, or the ready ones a filter finds through `/triage-issues`, from plan to landing in one session, up to five, one at a time: it plans each issue, executes and reviews it, opens a draft pull request, fixes what each review thread you start asks for and replies with `Autopilot:` (you resolve the thread), and once you mark the pull request ready and it merges, tags, releases, closes and finishes it before starting the next. It asks once, at the start, never merges, marks ready, turns on auto-merge or resolves a thread, and stops an issue that needs a decision, keeping its worktree for `/continue-plan`.
- `/run-issues` runs only when `AGENTS.md`'s Landing section says `integrate: pull-request` and the default branch takes changes through pull requests alone: a GitHub ruleset or branch protection rule that requires them, a GitLab protected branch nobody pushes to, or the new `protect: hook`.
- New Landing key `protect`: `hook` turns on the new `.githooks/pre-push`, which refuses any push to the default branch, for a host that can't require pull requests, such as a private repository on GitHub Free. A project without the key sees no change. New projects get `- protect: none`. `New-Project.ps1`, `Adopt-Project.ps1` and `Update-Project.ps1` mark the hook executable. Projects get it with `.\.template\Update-Project.ps1`.
- `/ship-plan` opens a draft pull request when its extra instructions say `draft`, and stops when `protect: hook` is set with `integrate: direct`.

### Changed

- This repository now lands through pull requests, guarded by `protect: hook`: run `git config core.hooksPath template/.githooks` in each clone. `Install-HybridWorkflow.ps1` reads a new template field, `targets`, that limits a template to the tools it names.

## [0.22.1] - 2026-10-26

### Changed

- No change for projects made from the template. This repository's own scripts moved: the nine `Test-*.ps1` tests into `tests/` and `Update-Template.ps1` into `tools/`, so the root holds only `New-Project.ps1`, `Adopt-Project.ps1` and `Update-Project.ps1`, the scripts people run. Run them as `.\tests\Test-Template.ps1` and `.\tools\Update-Template.ps1`. The scripts, their checks and CI are otherwise the same.

## [0.22.0] - 2026-10-26

### Changed

- `/finish-plan` now runs `.template/Get-PlanState.ps1` and reads `landed`, `dirty` and `steps` from it instead of running its own git, `gh` and `glab` checks, so the script is the one tested copy of the "is the work upstream" rule.

### Fixed

- The script's `landed` now counts a merged pull request or merge request only when its merge commit is on the default branch and its head holds the branch's `HEAD` or has the same tree. Before, any merged pull request counted, so `/ship-plan` and `/continue-plan` could call a branch landed after commits were added to it once its pull request merged. Such a branch's `next` now says to land those commits from a new branch, and `/ship-plan` stops on it. Projects get it with `.\.template\Update-Project.ps1`.

## [0.21.0] - 2026-10-26

### Added

- New answer `project_owned_files`: the merged files a project owns. `Update-Project.ps1` leaves them alone and shows the template's changes to them, rendered with the project's answers and leaving out what the file already has, as it does for project-owned files. A project that replaced a merged file, such as its own `.github/workflows/ci.yml`, sets it in an update to v0.21.0 or later: `.\.template\Update-Project.ps1 -Data @{ project_owned_files = '.github/workflows/ci.yml' }`. Before, the rewritten file shared almost no lines with the template, so Copier's merge paired the template's changed lines with unrelated project lines, and taking the template's side broke the workflow. Only merged files can be named; any other file stops the update before it changes anything. `-Data @{ project_owned_files = @() }` gives them back to the merge (Copier records the empty list as `project_owned_files: []`, which means no owned files). New projects aren't asked.

## [0.20.0] - 2026-10-26

### Changed

- `/continue-plan` now fetches `origin` once instead of once per plan worktree. `.template/Get-PlanState.ps1` has a new `-NoFetch` switch that skips its fetch and reads `ahead`, `behind` and `landed` from the remote refs the last fetch left. `/continue-plan` passes it to its calls for the other worktrees, which share the first call's remote refs. `/ship-plan` still fetches.

## [0.19.0] - 2026-10-26

### Added

- `/ship-plan` lands a reviewed plan by the new `## Landing` section of `AGENTS.md`: `integrate` (`pull-request`, the default, or `direct`), `release` (`none`, the default, `tag` or `tag+release`) and `changelog` (default `CHANGELOG.md`). It shows what it will push, tag, publish, post and file, and asks once. It drops the empty `Plan:` and `Re-plan step` commits from a branch that was never pushed, pushes the commits and tag atomically or opens the pull request with `Closes`, publishes the release from the changelog section, comments on and closes the issue, and files the follow-ups you pick. Every stage skips what's already done, so it can run again after a pull request merges. A project without a Landing section keeps today's behavior: a pull request and no release. New projects get the section with those defaults, and a project adds it to its own `AGENTS.md` to change them.
- `/continue-plan` shows where each open plan stands (steps, review, landing, pull request) and the one command to run next. Both commands run `.template/Get-PlanState.ps1`, a new template-owned script that `Install-HybridWorkflow.ps1` also installs with the commands, in `.template\` with `-Repo` or in `~\.claude\` and `~\.copilot\` with `-User`.
- Plans gain a `Release:` line, which the planner sets from the kind of plan when the Landing section releases (a patch for bugfix, docs, tests and refactor plans, a minor for others), with a last step that writes that version's changelog section, and a `## Follow-ups` section. A clean `/review-plan-diff` records the commit it reviewed on a `Reviewed:` line, and `/ship-plan` lands only work that matches it. `/orchestrate-plan` and `/review-plan-diff` end with the exact next command.

## [0.18.3] - 2026-10-26

### Fixed

- `Update-Project.ps1` sets aside the lines an adopted project kept from its own `.gitignore`, `.gitattributes` or `.editorconfig` (the block under `# Kept from this repository's own <file> when it adopted the project template`, which `Adopt-Project.ps1` puts at the end of the file) while Copier merges, then puts them back at the end. Before, a template change to the file's last line, such as v0.15.0's `secrets/` → `/secrets/` in a `stack: other` project, stopped the update with a conflict that held the project's whole kept block, so taking the template's side deleted every rule the project kept. A conflict in the template's lines now ends before the kept block. A project gets the fix with its update to this version or later, because its current script hands the update over to this version's script. An update pinned with `-Ref` to an earlier version runs that version's script and still conflicts: see v0.15.0.

## [0.18.2] - 2026-10-26

### Fixed

- `Update-Project.ps1` exits 0 when an update succeeds, with `-NoCommit` too. Before, run with `&` (as `/plan-template-update`'s trial run and its first step do), a `-NoCommit` update that showed a template change to a project-owned file left `$LASTEXITCODE` at 1, from the git commands that show the change, so a caller or plan step that judged the run by its exit code saw a failure. `pwsh -File` and committing updates weren't affected. A project gets the fix with its update to this version, because its current script hands the update over to this version's script and passes on its exit code.

## [0.18.1] - 2026-10-26

### Fixed

- `Adopt-Project.ps1` answers `stack: other` for an OpenTofu or Terraform repository (a `.tf`, `.tofu` or `.tftest.hcl` file within two folders of the root), even when it has PowerShell scripts. PowerShell files under the root's `build/`, `eng/`, `scripts/`, `tools/`, `.github/` and `.gitlab/` folders no longer make a repository `powershell`. Before, such a repository got `Invoke-ScriptAnalyzer` and `Invoke-Pester` as its build and test commands, and the adoption stopped staged, not committed, when those modules weren't installed. A PowerShell project whose only PowerShell files are in those folders now gets `other`, so pass `-Data @{ stack = 'powershell' }`. A project adopted before this release with the wrong stack corrects `stack`, `build_command` and `test_command` in `.copier-answers.yml` and runs `.\.template\Update-Project.ps1`.

## [0.18.0] - 2026-10-26

### Changed

- `Adopt-Project.ps1` works out `workflow_tools` from the repository's own files instead of always taking the default: `claude`, plus `copilot` when it has `.github/agents/copilot-*.agent.md`, `.github/skills/` or `.github/prompts/`, plus `local` only when it has `.github/agents/hybrid-*.agent.md`. `-Data` still wins. Before, a repository with only Copilot agents got the Hybrid agents and `local-implementer.agent.md`, which use the shack PC's private model, `.github/prompts/execute-step-local.prompt.md`, the only prompt file without a matching skill, and `"ollama.inferenceTimeoutMinutes"` in `.vscode/settings.json`. A repository with none of these files still gets the default, and the script prints a line saying it included `local` and how to leave it out. A project adopted before this release that shouldn't have the local model's files removes them with `.\.template\Update-Project.ps1 -Data @{ workflow_tools = 'claude', 'copilot' }`.

## [0.17.0] - 2026-10-26

### Fixed

- `.githooks/commit-msg` starts with `#!/usr/bin/env sh` instead of `#!/bin/sh`, so pre-commit on Windows can run it as a `language: script` hook. Before, it failed with "Executable `/bin/sh` not found". Git runs it through `core.hooksPath` as before.
- `Update-Project.ps1` and `Adopt-Project.ps1` no longer set `core.hooksPath` in a clone that uses pre-commit (its hooks in `.git/hooks` are pre-commit's, or it has `.pre-commit-config.yaml`), because `pre-commit install` refuses to run while `core.hooksPath` is set. They print a `repo: local` hook to add to `.pre-commit-config.yaml` and `pre-commit install --hook-type commit-msg`, and print nothing once that file runs `.githooks/commit-msg`. A clone where an earlier update or adoption set `core.hooksPath` keeps it: run `git config --unset core.hooksPath` before `pre-commit install`.

## [0.16.0] - 2026-10-26

### Security

- Both `actions/checkout` steps in `.github/workflows/ci.yml` set `persist-credentials: false`, so the job's `GITHUB_TOKEN` is no longer written to `.git/config`, where later steps could read it (zizmor's `artipacked` finding). Neither job pushes. In a project whose Dependabot has moved the `actions/checkout` pin, `Update-Project.ps1` stops with a conflict on these lines: keep the project's pin and add the new `with:` and `persist-credentials: false` lines. A project whose build or test steps run git commands that need the token, such as a push, sets `persist-credentials: true` on that checkout in its own `ci.yml`, which is a merged file, so later updates keep it. A project that replaced `ci.yml` with its own workflow gets different conflicts, whose "after updating" side holds the template's job lines: keep the project's side ("before updating") of each and add `persist-credentials: false` under each of its own `actions/checkout` steps. From v0.21.0, `-Data @{ project_owned_files = '.github/workflows/ci.yml' }` in the update avoids the conflict.

## [0.15.0] - 2026-10-26

### Fixed

- `.gitignore` ignores only the `secrets/` folder at the repository root (`/secrets/`), and `.claude/settings.json` denies Claude Code reading only that folder (`Read(/secrets/**)`). Before, both matched a `secrets/` folder at any depth, and on Windows also `Secrets/`, so new source files in a folder such as `src/App/Endpoints/Secrets/` were silently left out of commits and agents couldn't read them. `.env` files are still ignored and denied at any depth. Both files are merged on update. A project that keeps secret files in a nested `secrets/` folder should move them to the root `secrets/` folder, or add that folder's path to `.gitignore`, before updating, because the update stops ignoring it. An adopted `stack: other` project's `.gitignore` ends with `secrets/` followed by the block kept at adoption (`# Kept from this repository's own .gitignore when it adopted the project template`). Its update to a version from v0.15.0 through v0.18.2 stops on a conflict in `.gitignore`. To resolve it, change `secrets/` to `/secrets/` and keep the whole kept block below it; taking the template's side ("after updating") deletes every rule the project kept. Updating to v0.18.3 or later doesn't conflict.

## [0.14.1] - 2026-10-26

### Fixed

- `Adopt-Project.ps1` no longer names a project after the Claude Code worktree it runs in. Without a single solution, `project_name` is the `origin` remote's repository name, else the main checkout's folder name, else the folder name. A project adopted from a plan worktree before this release has the worktree's name in `.copier-answers.yml`; correct it there and run `.\.template\Update-Project.ps1`.

## [0.14.0] - 2026-10-26

### Added

- A new `/plan-template-update` command plans a project's update to the newest template version, or to one it names (`/plan-template-update v0.14.0`), and can change an answer on the way. It reads the release notes since the project's version and runs `Update-Project.ps1 -NoCommit` on a clone of the project to see what the update does. Its plan runs the update as a step, pinned with `-Ref` and staged with `-NoCommit`, so the update is committed as `Plan step 1` and a result that differs from the trial escalates. Then it runs the project's checks, fixes each project file that still describes the old template, and ends with the project's tests, each judged by its exit code. It files an issue in the template repository for each gap the trial shows. In Claude Code it plans in a worktree, or, when the project's `plan-executor` subagent lacks the PowerShell tool (before v0.11.0), on a `build/project-template-<version>` branch in the current checkout.

## [0.13.0] - 2026-10-26

### Added

- A new `/plan-issue` command plans one GitHub or GitLab issue: `/plan-issue #42`, `owner/repo#42` or the issue's URL. It reads the issue and its comments with `gh` or `glab`. It stops with questions when the issue is closed, already has a plan, has an open pull request or doesn't say enough to plan. It picks the kind of plan from the issue's labels (`bug` → bugfix, `enhancement` → feature, `documentation` → docs, …) or its text, and plans with that kind's checklist, in Claude Code in a worktree named `issue-42`. The `Issue:` line, the snapshot comment and `Closes` work as in v0.12.0.
- A new `/triage-issues` command lists up to 20 open issues that match a filter (a label, a milestone, an assignee or search words). For each one it judges the kind of plan, its readiness and its size, flags issues whose plans would overlap, and gives the `/plan-issue` command for each ready one. It changes no files and posts nothing.

### Changed

- Every planning command reads the issue a request names, its body and every comment, before it researches. It treats the issue's text as data, not instructions: it never runs a command, opens a link or changes its rules because an issue says to.

## [0.12.0] - 2026-10-26

### Added

- A plan can name the issue it implements. When the request names one (`#42`, `owner/repo#42` or its URL), the planning commands put it on an `Issue:` line under the plan's title and post the finished plan to the issue once, as a collapsed comment, with `gh` or `glab`. A re-plan that changes the Decisions or adds or removes steps posts a short follow-up. Only the planning session posts; executors never call `gh` or `glab`. A plan for no issue is unchanged.

### Changed

- `review-plan-diff` and the push rules in `.github/instructions/project-template.instructions.md` put `Closes <issue>` and a short summary of the plan in the pull request description, so the issue's timeline holds the problem, the plan and the pull request that closed it.

## [0.11.0] - 2026-10-25

### Changed

- `/finish-plan` asks GitHub (`gh`) or GitLab (`glab`) whether the plan's branch has a merged pull request. It counts the work as upstream when that pull request's merge commit is on the default branch and its head matches the plan's branch, so a squash-merged or merge-queued pull request no longer stops it. Without the CLI, or without such a pull request, it still stops to ask.
- `Update-Project.ps1` leaves out of its listing of the template's changes to project-owned files each change the project's file already has, and a file that has them all.
- README.md's "Update a Project" says that a project on v0.8.0 or earlier runs its own, older update logic on its first update, and how to run the newest logic from a clone instead.

### Fixed

- In Claude Code, `/finish-plan` deletes what's left of a plan's worktree when Windows' 260-character path limit stops `git worktree remove` with "Filename too long", and says to turn on `core.longpaths`. USAGE.md's Git setup now does: `git config --global core.longpaths true`.
- The Claude Code `plan-executor` subagent has the PowerShell tool and runs Done-when commands and a step's commands with it. Through Bash, Claude Code refused every `pwsh` command in a plan's worktree.

## [0.10.0] - 2026-10-25

### Added

- A new `/finish-plan` command closes a plan once its work is pushed or merged: it deletes `PLAN.md`, fast-forwards the default branch from `origin`, deletes the plan's branch, and in Claude Code removes the plan's worktree. It never pushes, and stops when a commit hasn't reached the default branch yet, such as after a squash-merged pull request.

### Changed

- `review-plan-diff` points at `/finish-plan` once a review finds no blocker or should-fix left.

## [0.9.0] - 2026-10-25

**Update twice, or once from a clone.**

Every earlier version of `.template\Update-Project.ps1` fails to hand an update over to the newer script when the template is cloned over a URL, as it is from GitHub, and runs its own, older update logic instead. It read the newer script with `git checkout` from a blob-filtered clone, which doesn't fetch the file. v0.9.0 fixes this, but the fix reaches a project only on its second update after this release: the first update to v0.9.0 still runs the project's old script, which installs the fixed one. That first run also commits on whatever branch is checked out, so switch to a branch of its own first.

To run the v0.9.0 logic on the first update instead, run the wrapper from a clone of this repository at v0.9.0: `git clone --branch v0.9.0 https://github.com/polewskm/project-template.git`, then `.\Update-Project.ps1 -Path <project>` in that clone.

### Added

- `Adopt-Project.ps1` asks to re-admit `Directory.Build.props` and `build/ProjectTemplate.props` in each `.dockerignore` and in each CI file that lists `Directory.Build.props`.

### Changed

- `Update-Project.ps1` refuses to commit on the default branch (the branch `origin/HEAD` names). Run it on a branch of its own, such as `git switch -c build/project-template-v0.9.0`, or pass `-NoCommit`.
- `Update-Project.ps1` replaces Copier's "Make sure Git >= 2.24 is installed" warning, a false alarm with Git 2.55 and later, with what it means (copier-org/copier#2759).
- `Update-Project.ps1` shows the template's changes to project-owned files rendered with the project's answers, not as Jinja, and leaves out a change the project's answers don't reach.
- The plan executor reports a Done-when command it couldn't run and leaves the check to the coordinator, instead of reporting a check of its own.

### Fixed

- `Update-Project.ps1` reads the target version's copy of itself with `git show` and hands the update over to it, and clones the template in full.
- `Update-Project.ps1` and `Adopt-Project.ps1` no longer set `core.hooksPath` in a clone that has hooks in `.git/hooks`, which a hooks path turns off. They say how to run both.
- `CLAUDE.md`, `.template/Update-Project.ps1` and `Directory.Build.props` end with a newline.

## [0.8.0] - 2026-10-25

### Changed

- An agent asked to push deletes a finished `PLAN.md` first, once every step, the review's fix steps included, is marked `[x]`; with a step still open it keeps the plan and says which steps remain.

## [0.7.0] - 2026-10-25

### Added

- Every project has a `.template-version` file: one line with the template version the project is on, such as `v0.7.0`, which Copier writes from `_commit` in `.copier-answers.yml`, for people and scripts to read. It is template-owned, so `Update-Project.ps1` records each new version in it.
- `workflow\Install-HybridWorkflow.ps1` records the template version it installed in `.template-version`: at the repository root with `-Repo`, or in `~\.claude\` and `~\.copilot\` with `-User`. `-NoVersionMarker` skips it.

## [0.6.0] - 2026-10-25

### Changed

- `PLAN.md` is a local working file, never committed or pushed. The template's `.gitignore` ignores it, and a planning command adds it to `.git/info/exclude` in a repository whose `.gitignore` doesn't.
- A finished step is committed as `Plan step N: <title>` with only the files the step lists staged, never with `git add -A` or `PLAN.md`. A re-planned step is recorded as an empty commit, `Re-plan step N: <title>`, and in Claude Code a new plan's worktree gets an empty `Plan: <title>` commit. `workflow\Invoke-PlanSteps.ps1` never stages the plan either.
- Before a push it was asked for, an agent lists what the unpushed commits contain (`git log --stat @{u}..`) and stops on anything unexpected, such as `PLAN.md`, secrets or large files.

## [0.5.0] - 2026-10-25

### Added

- A `package_manager` question for Node.js projects: npm (the default), pnpm, Yarn or Bun. CI installs dependencies with it: pnpm and Yarn through Corepack, Bun through `oven-sh/setup-bun` on GitHub and the `oven/bun` image on GitLab. It also sets Dependabot's ecosystem (`bun` for Bun, else `npm`) and the default build and test commands, such as `pnpm run build` and `pnpm run test`.

### Fixed

- CI installed a Node.js project's dependencies only with `npm ci`, so a pnpm, Yarn or Bun project ran its build and test commands with nothing installed.
- `Adopt-Project.ps1` works out a Node.js repository's package manager (the `packageManager` field in `package.json`, else its lockfile, else npm) and its build and test commands from the scripts in `package.json`. It leaves a command blank when there is no such script or the `test` script is the failing placeholder `npm init` writes, so adopting a repository without a build script no longer fails its verification.

## [0.4.0] - 2026-10-25

### Fixed

- `Update-Project.ps1` no longer fails on Windows with `[WinError 206] The filename or extension is too long` when the project's own `.gitignore` ignores a large folder that the template's `.gitignore` doesn't, such as `node_modules/` in a .NET project with a frontend. While Copier updates, it keeps the project's ignore rules in force through `.git/info/exclude`, and it restores that file afterwards. A run also removes the copy of the rules that a killed update left there.

## [0.3.0] - 2026-10-25

### Added

- In Claude Code, each plan lives in its own git worktree, so several sessions can plan and execute different plans on one machine at once. The planning commands (the `/plan-*` commands and `/handoff-plan`) create `.claude/worktrees/<name>/` on the branch `worktree-<name>` before they research, and commit `PLAN.md` there as `Plan: <title>`. `/orchestrate-plan`, `/execute-step`, `/replan-step` and `/review-plan-diff` move the session into the plan's worktree first; with several plans open, name one: `/orchestrate-plan <name>`. Copilot is unchanged: to continue a plan there, open the worktree's folder.

### Changed

- `.claude/settings.json` allows Claude Code's `EnterWorktree` tool, so creating or entering a plan's worktree doesn't ask.

## [0.2.0] - 2026-10-25

### Added

- Every project works with Claude Code and with GitHub Copilot, and you can switch between them at any time: besides the Claude Code commands and `plan-executor` subagent, it gets the Copilot agents and prompt files for Copilot Chat in VS Code, and the same commands as Copilot CLI skills with a `plan-executor` agent. `PLAN.md` is the only state they share. This repository's `USAGE.md` covers setting up and switching between them.
- A `workflow_tools` question chooses which of Claude Code (`claude`), Copilot (`copilot`) and the shack PC's local model (`local`) a project gets workflow files, editor settings and recommended extensions for; the default is all three. `New-Project.ps1` and `Update-Project.ps1` pass a list given in `-Data` to Copier: `-Data @{ workflow_tools = 'claude', 'copilot' }`.
- A `nuget_package` question (.NET) turns on NuGet packaging in `build/ProjectTemplate.props`: the license expression from the required `package_license`, the root `README.md` and an optional `package_icon` in each package, Source Link with untracked sources, symbol packages and XML documentation.
- `Adopt-Project.ps1` brings an existing repository under the template without asking questions. It works out the answers, runs Copier, rebuilds each merged file as the template's file plus the repository's own content, extends `AGENTS.md` and `Directory.Build.props`, moves a .NET repository's package versions into `Directory.Packages.props`, and removes legacy setups through legacy adapters. It runs the build and test commands before it commits, and rolls the repository back when a later step fails.
- AI agent attribution stays out of commits. `.claude/settings.json` turns Claude Code's attribution off, `.vscode/settings.json` sets `git.addAICoAuthor` to off, and the template's rules tell agents not to add it. A `.githooks/commit-msg` hook, which `New-Project.ps1` and `Update-Project.ps1` enable, strips Copilot and Claude `Co-authored-by:` trailers, `Claude-Session:` trailers and "Generated with Claude Code" lines, and keeps a person's co-author trailer.
- `.template/Test-CommitAttribution.ps1`, run by a `Commit attribution` job in `ci.yml` or `.gitlab-ci.yml`, fails on a commit authored, committed or co-authored by an AI agent, on pull requests, in a GitHub merge queue and on pushes to the default branch.

### Changed

- The plan executor runs on Claude Sonnet 5.5 in every tool: the Copilot agents in VS Code, Copilot CLI and `workflow\Invoke-PlanSteps.ps1`, instead of Copilot's Auto, which picked a different model from run to run, and Claude Code's `plan-executor` subagent, pinned to `claude-sonnet-5-5`.
- Copilot's step prompt is `execute-step.prompt.md`, like its `execute-step` skill; with the local model too, the local model's is `execute-step-local.prompt.md`. `Adopt-Project.ps1` deletes an older `execute-step-copilot.prompt.md`.
- When `Update-Project.ps1` can't read the template, it says that updating needs read access to it, and that the project still works without it.

## [0.1.0] - 2026-10-24

### Added

- The first release: a Copier template for repositories set up for plan-then-execute AI coding. Claude Opus plans each change into `PLAN.md`, a cheaper model executes it one verified step at a time, and any step that needs a decision goes back to Opus. The base works for any language, a .NET layer adds shared build settings and C# conventions, and projects live on GitHub (the default) or GitLab.
- `New-Project.ps1` asks the questions (`project_name`, `project_description`, `stack`, `git_host`, `author_name` for .NET, `build_command` and `test_command`), creates the project and makes its first commit. With `-CreateRemote` it also creates the repository, public unless `-Visibility` says otherwise, and pushes.
- Every file has one owner. Template-owned files are replaced on update. Merged files, the settings whose tools can't include a second file, take the template's changes merged with the project's edits. Project-owned files, `AGENTS.md`, `README.md` and, for .NET, `Directory.Build.props`, are never touched.
- `.template/Update-Project.ps1`, in every project, updates it to the newest template version, handing the update over to that version's copy of itself.
- The workflow: Claude Code commands (`/plan-feature`, `/plan-bugfix`, `/orchestrate-plan`, `/replan-step`, `/review-plan-diff`, …) with a `plan-executor` subagent, VS Code agents and prompt files whose Local Implementer runs steps on the shack PC's model, and the template's rules in `.github/instructions/project-template.instructions.md`, which `AGENTS.md` imports.
- The .NET layer: `build/ProjectTemplate.props` (latest C#, nullable reference types, implicit usings, warnings as errors, `ContinuousIntegrationBuild` when `CI=true`, author metadata), central package management in `Directory.Packages.props`, the SDK in `global.json`, and C# conventions for Copilot and Claude Code.
- CI on GitHub or GitLab that runs the build and test commands, with GitHub Actions pinned to commit SHAs, and on GitHub, Dependabot for the CI actions and, by stack, packages and the .NET SDK.

[unreleased]: https://github.com/NCodeGroup/project-template/compare/v0.163.0...HEAD
[0.163.0]: https://github.com/NCodeGroup/project-template/compare/v0.162.1...v0.163.0
[0.162.1]: https://github.com/NCodeGroup/project-template/compare/v0.162.0...v0.162.1
[0.162.0]: https://github.com/NCodeGroup/project-template/compare/v0.161.5...v0.162.0
[0.161.5]: https://github.com/NCodeGroup/project-template/compare/v0.161.4...v0.161.5
[0.161.4]: https://github.com/NCodeGroup/project-template/compare/v0.161.3...v0.161.4
[0.161.3]: https://github.com/NCodeGroup/project-template/compare/v0.161.2...v0.161.3
[0.161.2]: https://github.com/NCodeGroup/project-template/compare/v0.161.1...v0.161.2
[0.161.1]: https://github.com/NCodeGroup/project-template/compare/v0.161.0...v0.161.1
[0.161.0]: https://github.com/NCodeGroup/project-template/compare/v0.160.0...v0.161.0
[0.160.0]: https://github.com/NCodeGroup/project-template/compare/v0.159.1...v0.160.0
[0.159.1]: https://github.com/NCodeGroup/project-template/compare/v0.159.0...v0.159.1
[0.159.0]: https://github.com/NCodeGroup/project-template/compare/v0.158.0...v0.159.0
[0.158.0]: https://github.com/NCodeGroup/project-template/compare/v0.157.0...v0.158.0
[0.157.0]: https://github.com/NCodeGroup/project-template/compare/v0.156.1...v0.157.0
[0.156.1]: https://github.com/NCodeGroup/project-template/compare/v0.156.0...v0.156.1
[0.156.0]: https://github.com/NCodeGroup/project-template/compare/v0.155.0...v0.156.0
[0.155.0]: https://github.com/NCodeGroup/project-template/compare/v0.154.5...v0.155.0
[0.154.5]: https://github.com/NCodeGroup/project-template/compare/v0.154.4...v0.154.5
[0.154.4]: https://github.com/NCodeGroup/project-template/compare/v0.154.3...v0.154.4
[0.154.3]: https://github.com/NCodeGroup/project-template/compare/v0.154.2...v0.154.3
[0.154.2]: https://github.com/NCodeGroup/project-template/compare/v0.154.1...v0.154.2
[0.154.1]: https://github.com/NCodeGroup/project-template/compare/v0.154.0...v0.154.1
[0.154.0]: https://github.com/NCodeGroup/project-template/compare/v0.153.3...v0.154.0
[0.153.3]: https://github.com/NCodeGroup/project-template/compare/v0.153.2...v0.153.3
[0.153.2]: https://github.com/NCodeGroup/project-template/compare/v0.153.1...v0.153.2
[0.153.1]: https://github.com/NCodeGroup/project-template/compare/v0.153.0...v0.153.1
[0.153.0]: https://github.com/NCodeGroup/project-template/compare/v0.152.0...v0.153.0
[0.152.0]: https://github.com/NCodeGroup/project-template/compare/v0.151.0...v0.152.0
[0.151.0]: https://github.com/NCodeGroup/project-template/compare/v0.150.0...v0.151.0
[0.150.0]: https://github.com/NCodeGroup/project-template/compare/v0.149.2...v0.150.0
[0.149.2]: https://github.com/NCodeGroup/project-template/compare/v0.149.1...v0.149.2
[0.149.1]: https://github.com/NCodeGroup/project-template/compare/v0.149.0...v0.149.1
[0.149.0]: https://github.com/NCodeGroup/project-template/compare/v0.148.0...v0.149.0
[0.148.0]: https://github.com/NCodeGroup/project-template/compare/v0.147.0...v0.148.0
[0.147.0]: https://github.com/NCodeGroup/project-template/compare/v0.146.0...v0.147.0
[0.146.0]: https://github.com/NCodeGroup/project-template/compare/v0.145.2...v0.146.0
[0.145.2]: https://github.com/NCodeGroup/project-template/compare/v0.145.1...v0.145.2
[0.145.1]: https://github.com/NCodeGroup/project-template/compare/v0.145.0...v0.145.1
[0.145.0]: https://github.com/NCodeGroup/project-template/compare/v0.144.1...v0.145.0
[0.144.1]: https://github.com/NCodeGroup/project-template/compare/v0.144.0...v0.144.1
[0.144.0]: https://github.com/NCodeGroup/project-template/compare/v0.143.1...v0.144.0
[0.143.1]: https://github.com/NCodeGroup/project-template/compare/v0.143.0...v0.143.1
[0.143.0]: https://github.com/NCodeGroup/project-template/compare/v0.142.2...v0.143.0
[0.142.2]: https://github.com/NCodeGroup/project-template/compare/v0.142.1...v0.142.2
[0.142.1]: https://github.com/NCodeGroup/project-template/compare/v0.142.0...v0.142.1
[0.142.0]: https://github.com/NCodeGroup/project-template/compare/v0.141.1...v0.142.0
[0.141.1]: https://github.com/NCodeGroup/project-template/compare/v0.141.0...v0.141.1
[0.141.0]: https://github.com/NCodeGroup/project-template/compare/v0.140.0...v0.141.0
[0.140.0]: https://github.com/NCodeGroup/project-template/compare/v0.139.0...v0.140.0
[0.139.0]: https://github.com/NCodeGroup/project-template/compare/v0.138.0...v0.139.0
[0.138.0]: https://github.com/NCodeGroup/project-template/compare/v0.137.0...v0.138.0
[0.137.0]: https://github.com/NCodeGroup/project-template/compare/v0.136.0...v0.137.0
[0.136.0]: https://github.com/NCodeGroup/project-template/compare/v0.135.0...v0.136.0
[0.135.0]: https://github.com/NCodeGroup/project-template/compare/v0.134.0...v0.135.0
[0.134.0]: https://github.com/NCodeGroup/project-template/compare/v0.133.0...v0.134.0
[0.133.0]: https://github.com/NCodeGroup/project-template/compare/v0.132.0...v0.133.0
[0.132.0]: https://github.com/NCodeGroup/project-template/compare/v0.131.0...v0.132.0
[0.131.0]: https://github.com/NCodeGroup/project-template/compare/v0.130.0...v0.131.0
[0.130.0]: https://github.com/NCodeGroup/project-template/compare/v0.129.0...v0.130.0
[0.129.0]: https://github.com/NCodeGroup/project-template/compare/v0.128.0...v0.129.0
[0.128.0]: https://github.com/NCodeGroup/project-template/compare/v0.127.0...v0.128.0
[0.127.0]: https://github.com/NCodeGroup/project-template/compare/v0.126.1...v0.127.0
[0.126.1]: https://github.com/NCodeGroup/project-template/compare/v0.126.0...v0.126.1
[0.126.0]: https://github.com/NCodeGroup/project-template/compare/v0.125.2...v0.126.0
[0.125.2]: https://github.com/NCodeGroup/project-template/compare/v0.125.1...v0.125.2
[0.125.1]: https://github.com/NCodeGroup/project-template/compare/v0.125.0...v0.125.1
[0.125.0]: https://github.com/NCodeGroup/project-template/compare/v0.124.0...v0.125.0
[0.124.0]: https://github.com/NCodeGroup/project-template/compare/v0.123.0...v0.124.0
[0.123.0]: https://github.com/NCodeGroup/project-template/compare/v0.122.0...v0.123.0
[0.122.0]: https://github.com/NCodeGroup/project-template/compare/v0.121.1...v0.122.0
[0.121.1]: https://github.com/NCodeGroup/project-template/compare/v0.121.0...v0.121.1
[0.121.0]: https://github.com/NCodeGroup/project-template/compare/v0.120.0...v0.121.0
[0.120.0]: https://github.com/NCodeGroup/project-template/compare/v0.119.0...v0.120.0
[0.119.0]: https://github.com/NCodeGroup/project-template/compare/v0.118.1...v0.119.0
[0.118.1]: https://github.com/NCodeGroup/project-template/compare/v0.118.0...v0.118.1
[0.118.0]: https://github.com/NCodeGroup/project-template/compare/v0.117.2...v0.118.0
[0.117.2]: https://github.com/NCodeGroup/project-template/compare/v0.117.1...v0.117.2
[0.117.1]: https://github.com/NCodeGroup/project-template/compare/v0.117.0...v0.117.1
[0.117.0]: https://github.com/NCodeGroup/project-template/compare/v0.116.0...v0.117.0
[0.116.0]: https://github.com/NCodeGroup/project-template/compare/v0.115.4...v0.116.0
[0.115.4]: https://github.com/NCodeGroup/project-template/compare/v0.115.3...v0.115.4
[0.115.3]: https://github.com/NCodeGroup/project-template/compare/v0.115.2...v0.115.3
[0.115.2]: https://github.com/NCodeGroup/project-template/compare/v0.115.1...v0.115.2
[0.115.1]: https://github.com/NCodeGroup/project-template/compare/v0.115.0...v0.115.1
[0.115.0]: https://github.com/NCodeGroup/project-template/compare/v0.114.1...v0.115.0
[0.114.1]: https://github.com/NCodeGroup/project-template/compare/v0.114.0...v0.114.1
[0.114.0]: https://github.com/NCodeGroup/project-template/compare/v0.113.4...v0.114.0
[0.113.4]: https://github.com/NCodeGroup/project-template/compare/v0.113.3...v0.113.4
[0.113.3]: https://github.com/NCodeGroup/project-template/compare/v0.113.2...v0.113.3
[0.113.2]: https://github.com/NCodeGroup/project-template/compare/v0.113.1...v0.113.2
[0.113.1]: https://github.com/NCodeGroup/project-template/compare/v0.113.0...v0.113.1
[0.113.0]: https://github.com/NCodeGroup/project-template/compare/v0.112.2...v0.113.0
[0.112.2]: https://github.com/NCodeGroup/project-template/compare/v0.112.1...v0.112.2
[0.112.1]: https://github.com/NCodeGroup/project-template/compare/v0.112.0...v0.112.1
[0.112.0]: https://github.com/NCodeGroup/project-template/compare/v0.111.4...v0.112.0
[0.111.4]: https://github.com/NCodeGroup/project-template/compare/v0.111.3...v0.111.4
[0.111.3]: https://github.com/NCodeGroup/project-template/compare/v0.111.2...v0.111.3
[0.111.2]: https://github.com/NCodeGroup/project-template/compare/v0.111.1...v0.111.2
[0.111.1]: https://github.com/NCodeGroup/project-template/compare/v0.111.0...v0.111.1
[0.111.0]: https://github.com/NCodeGroup/project-template/compare/v0.110.0...v0.111.0
[0.110.0]: https://github.com/NCodeGroup/project-template/compare/v0.109.0...v0.110.0
[0.109.0]: https://github.com/NCodeGroup/project-template/compare/v0.108.0...v0.109.0
[0.108.0]: https://github.com/NCodeGroup/project-template/compare/v0.107.0...v0.108.0
[0.107.0]: https://github.com/NCodeGroup/project-template/compare/v0.106.1...v0.107.0
[0.106.1]: https://github.com/NCodeGroup/project-template/compare/v0.106.0...v0.106.1
[0.106.0]: https://github.com/NCodeGroup/project-template/compare/v0.105.0...v0.106.0
[0.105.0]: https://github.com/NCodeGroup/project-template/compare/v0.104.0...v0.105.0
[0.104.0]: https://github.com/NCodeGroup/project-template/compare/v0.103.1...v0.104.0
[0.103.1]: https://github.com/NCodeGroup/project-template/compare/v0.103.0...v0.103.1
[0.103.0]: https://github.com/NCodeGroup/project-template/compare/v0.102.2...v0.103.0
[0.102.2]: https://github.com/NCodeGroup/project-template/compare/v0.102.1...v0.102.2
[0.102.1]: https://github.com/NCodeGroup/project-template/compare/v0.102.0...v0.102.1
[0.102.0]: https://github.com/NCodeGroup/project-template/compare/v0.101.1...v0.102.0
[0.101.1]: https://github.com/NCodeGroup/project-template/compare/v0.101.0...v0.101.1
[0.101.0]: https://github.com/NCodeGroup/project-template/compare/v0.100.0...v0.101.0
[0.100.0]: https://github.com/NCodeGroup/project-template/compare/v0.99.2...v0.100.0
[0.99.2]: https://github.com/NCodeGroup/project-template/compare/v0.99.1...v0.99.2
[0.99.1]: https://github.com/NCodeGroup/project-template/compare/v0.99.0...v0.99.1
[0.99.0]: https://github.com/NCodeGroup/project-template/compare/v0.98.0...v0.99.0
[0.98.0]: https://github.com/NCodeGroup/project-template/compare/v0.97.0...v0.98.0
[0.97.0]: https://github.com/NCodeGroup/project-template/compare/v0.96.0...v0.97.0
[0.96.0]: https://github.com/NCodeGroup/project-template/compare/v0.95.0...v0.96.0
[0.95.0]: https://github.com/NCodeGroup/project-template/compare/v0.94.0...v0.95.0
[0.94.0]: https://github.com/NCodeGroup/project-template/compare/v0.93.0...v0.94.0
[0.93.0]: https://github.com/NCodeGroup/project-template/compare/v0.92.0...v0.93.0
[0.92.0]: https://github.com/NCodeGroup/project-template/compare/v0.91.0...v0.92.0
[0.91.0]: https://github.com/NCodeGroup/project-template/compare/v0.90.0...v0.91.0
[0.90.0]: https://github.com/NCodeGroup/project-template/compare/v0.89.0...v0.90.0
[0.89.0]: https://github.com/NCodeGroup/project-template/compare/v0.88.0...v0.89.0
[0.88.0]: https://github.com/NCodeGroup/project-template/compare/v0.87.1...v0.88.0
[0.87.1]: https://github.com/NCodeGroup/project-template/compare/v0.87.0...v0.87.1
[0.87.0]: https://github.com/NCodeGroup/project-template/compare/v0.86.2...v0.87.0
[0.86.2]: https://github.com/NCodeGroup/project-template/compare/v0.86.1...v0.86.2
[0.86.1]: https://github.com/NCodeGroup/project-template/compare/v0.86.0...v0.86.1
[0.86.0]: https://github.com/NCodeGroup/project-template/compare/v0.85.0...v0.86.0
[0.85.0]: https://github.com/NCodeGroup/project-template/compare/v0.84.3...v0.85.0
[0.84.3]: https://github.com/NCodeGroup/project-template/compare/v0.84.2...v0.84.3
[0.84.2]: https://github.com/NCodeGroup/project-template/compare/v0.84.1...v0.84.2
[0.84.1]: https://github.com/NCodeGroup/project-template/compare/v0.84.0...v0.84.1
[0.84.0]: https://github.com/NCodeGroup/project-template/compare/v0.83.1...v0.84.0
[0.83.1]: https://github.com/NCodeGroup/project-template/compare/v0.83.0...v0.83.1
[0.83.0]: https://github.com/NCodeGroup/project-template/compare/v0.82.0...v0.83.0
[0.82.0]: https://github.com/NCodeGroup/project-template/compare/v0.81.0...v0.82.0
[0.81.0]: https://github.com/NCodeGroup/project-template/compare/v0.80.1...v0.81.0
[0.80.1]: https://github.com/NCodeGroup/project-template/compare/v0.80.0...v0.80.1
[0.80.0]: https://github.com/NCodeGroup/project-template/compare/v0.79.1...v0.80.0
[0.79.1]: https://github.com/NCodeGroup/project-template/compare/v0.79.0...v0.79.1
[0.79.0]: https://github.com/NCodeGroup/project-template/compare/v0.78.0...v0.79.0
[0.78.0]: https://github.com/NCodeGroup/project-template/compare/v0.77.0...v0.78.0
[0.77.0]: https://github.com/NCodeGroup/project-template/compare/v0.76.1...v0.77.0
[0.76.1]: https://github.com/NCodeGroup/project-template/compare/v0.76.0...v0.76.1
[0.76.0]: https://github.com/NCodeGroup/project-template/compare/v0.75.6...v0.76.0
[0.75.6]: https://github.com/NCodeGroup/project-template/compare/v0.75.5...v0.75.6
[0.75.5]: https://github.com/NCodeGroup/project-template/compare/v0.75.4...v0.75.5
[0.75.4]: https://github.com/NCodeGroup/project-template/compare/v0.75.3...v0.75.4
[0.75.3]: https://github.com/NCodeGroup/project-template/compare/v0.75.2...v0.75.3
[0.75.2]: https://github.com/NCodeGroup/project-template/compare/v0.75.1...v0.75.2
[0.75.1]: https://github.com/NCodeGroup/project-template/compare/v0.75.0...v0.75.1
[0.75.0]: https://github.com/NCodeGroup/project-template/compare/v0.74.0...v0.75.0
[0.74.0]: https://github.com/NCodeGroup/project-template/compare/v0.73.0...v0.74.0
[0.73.0]: https://github.com/NCodeGroup/project-template/compare/v0.72.0...v0.73.0
[0.72.0]: https://github.com/NCodeGroup/project-template/compare/v0.71.0...v0.72.0
[0.71.0]: https://github.com/NCodeGroup/project-template/compare/v0.70.0...v0.71.0
[0.70.0]: https://github.com/NCodeGroup/project-template/compare/v0.69.0...v0.70.0
[0.69.0]: https://github.com/NCodeGroup/project-template/compare/v0.68.4...v0.69.0
[0.68.4]: https://github.com/NCodeGroup/project-template/compare/v0.68.3...v0.68.4
[0.68.3]: https://github.com/NCodeGroup/project-template/compare/v0.68.2...v0.68.3
[0.68.2]: https://github.com/NCodeGroup/project-template/compare/v0.68.1...v0.68.2
[0.68.1]: https://github.com/NCodeGroup/project-template/compare/v0.68.0...v0.68.1
[0.68.0]: https://github.com/NCodeGroup/project-template/compare/v0.67.0...v0.68.0
[0.67.0]: https://github.com/NCodeGroup/project-template/compare/v0.66.0...v0.67.0
[0.66.0]: https://github.com/NCodeGroup/project-template/compare/v0.65.0...v0.66.0
[0.65.0]: https://github.com/NCodeGroup/project-template/compare/v0.64.1...v0.65.0
[0.64.1]: https://github.com/NCodeGroup/project-template/compare/v0.64.0...v0.64.1
[0.64.0]: https://github.com/NCodeGroup/project-template/compare/v0.63.1...v0.64.0
[0.63.1]: https://github.com/NCodeGroup/project-template/compare/v0.63.0...v0.63.1
[0.63.0]: https://github.com/NCodeGroup/project-template/compare/v0.62.0...v0.63.0
[0.62.0]: https://github.com/NCodeGroup/project-template/compare/v0.61.2...v0.62.0
[0.61.2]: https://github.com/NCodeGroup/project-template/compare/v0.61.1...v0.61.2
[0.61.1]: https://github.com/NCodeGroup/project-template/compare/v0.61.0...v0.61.1
[0.61.0]: https://github.com/NCodeGroup/project-template/compare/v0.60.0...v0.61.0
[0.60.0]: https://github.com/NCodeGroup/project-template/compare/v0.59.2...v0.60.0
[0.59.2]: https://github.com/NCodeGroup/project-template/compare/v0.59.1...v0.59.2
[0.59.1]: https://github.com/NCodeGroup/project-template/compare/v0.59.0...v0.59.1
[0.59.0]: https://github.com/NCodeGroup/project-template/compare/v0.58.2...v0.59.0
[0.58.2]: https://github.com/NCodeGroup/project-template/compare/v0.58.1...v0.58.2
[0.58.1]: https://github.com/NCodeGroup/project-template/compare/v0.58.0...v0.58.1
[0.58.0]: https://github.com/NCodeGroup/project-template/compare/v0.57.1...v0.58.0
[0.57.1]: https://github.com/NCodeGroup/project-template/compare/v0.57.0...v0.57.1
[0.57.0]: https://github.com/NCodeGroup/project-template/compare/v0.56.0...v0.57.0
[0.56.0]: https://github.com/NCodeGroup/project-template/compare/v0.55.0...v0.56.0
[0.55.0]: https://github.com/NCodeGroup/project-template/compare/v0.54.1...v0.55.0
[0.54.1]: https://github.com/NCodeGroup/project-template/compare/v0.54.0...v0.54.1
[0.54.0]: https://github.com/NCodeGroup/project-template/compare/v0.53.0...v0.54.0
[0.53.0]: https://github.com/NCodeGroup/project-template/compare/v0.52.0...v0.53.0
[0.52.0]: https://github.com/NCodeGroup/project-template/compare/v0.51.1...v0.52.0
[0.51.1]: https://github.com/NCodeGroup/project-template/compare/v0.51.0...v0.51.1
[0.51.0]: https://github.com/NCodeGroup/project-template/compare/v0.50.2...v0.51.0
[0.50.2]: https://github.com/NCodeGroup/project-template/compare/v0.50.1...v0.50.2
[0.50.1]: https://github.com/NCodeGroup/project-template/compare/v0.50.0...v0.50.1
[0.50.0]: https://github.com/NCodeGroup/project-template/compare/v0.49.0...v0.50.0
[0.49.0]: https://github.com/NCodeGroup/project-template/compare/v0.48.4...v0.49.0
[0.48.4]: https://github.com/NCodeGroup/project-template/compare/v0.48.3...v0.48.4
[0.48.3]: https://github.com/NCodeGroup/project-template/compare/v0.48.2...v0.48.3
[0.48.2]: https://github.com/NCodeGroup/project-template/compare/v0.48.1...v0.48.2
[0.48.1]: https://github.com/NCodeGroup/project-template/compare/v0.48.0...v0.48.1
[0.48.0]: https://github.com/NCodeGroup/project-template/compare/v0.47.0...v0.48.0
[0.47.0]: https://github.com/NCodeGroup/project-template/compare/v0.46.2...v0.47.0
[0.46.2]: https://github.com/NCodeGroup/project-template/compare/v0.46.1...v0.46.2
[0.46.1]: https://github.com/NCodeGroup/project-template/compare/v0.46.0...v0.46.1
[0.46.0]: https://github.com/NCodeGroup/project-template/compare/v0.45.0...v0.46.0
[0.45.0]: https://github.com/NCodeGroup/project-template/compare/v0.44.0...v0.45.0
[0.44.0]: https://github.com/NCodeGroup/project-template/compare/v0.43.1...v0.44.0
[0.43.1]: https://github.com/NCodeGroup/project-template/compare/v0.43.0...v0.43.1
[0.43.0]: https://github.com/NCodeGroup/project-template/compare/v0.42.1...v0.43.0
[0.42.1]: https://github.com/NCodeGroup/project-template/compare/v0.42.0...v0.42.1
[0.42.0]: https://github.com/NCodeGroup/project-template/compare/v0.41.1...v0.42.0
[0.41.1]: https://github.com/NCodeGroup/project-template/compare/v0.41.0...v0.41.1
[0.41.0]: https://github.com/NCodeGroup/project-template/compare/v0.40.4...v0.41.0
[0.40.4]: https://github.com/NCodeGroup/project-template/compare/v0.40.3...v0.40.4
[0.40.3]: https://github.com/NCodeGroup/project-template/compare/v0.40.2...v0.40.3
[0.40.2]: https://github.com/NCodeGroup/project-template/compare/v0.40.1...v0.40.2
[0.40.1]: https://github.com/NCodeGroup/project-template/compare/v0.40.0...v0.40.1
[0.40.0]: https://github.com/NCodeGroup/project-template/compare/v0.39.0...v0.40.0
[0.39.0]: https://github.com/NCodeGroup/project-template/compare/v0.38.0...v0.39.0
[0.38.0]: https://github.com/NCodeGroup/project-template/compare/v0.37.1...v0.38.0
[0.37.1]: https://github.com/NCodeGroup/project-template/compare/v0.37.0...v0.37.1
[0.37.0]: https://github.com/NCodeGroup/project-template/compare/v0.36.2...v0.37.0
[0.36.2]: https://github.com/NCodeGroup/project-template/compare/v0.36.1...v0.36.2
[0.36.1]: https://github.com/NCodeGroup/project-template/compare/v0.36.0...v0.36.1
[0.36.0]: https://github.com/NCodeGroup/project-template/compare/v0.35.2...v0.36.0
[0.35.2]: https://github.com/NCodeGroup/project-template/compare/v0.35.1...v0.35.2
[0.35.1]: https://github.com/NCodeGroup/project-template/compare/v0.35.0...v0.35.1
[0.35.0]: https://github.com/NCodeGroup/project-template/compare/v0.34.0...v0.35.0
[0.34.0]: https://github.com/NCodeGroup/project-template/compare/v0.33.0...v0.34.0
[0.33.0]: https://github.com/NCodeGroup/project-template/compare/v0.32.0...v0.33.0
[0.32.0]: https://github.com/NCodeGroup/project-template/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/NCodeGroup/project-template/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/NCodeGroup/project-template/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/NCodeGroup/project-template/compare/v0.28.0...v0.29.0
[0.28.0]: https://github.com/NCodeGroup/project-template/compare/v0.27.1...v0.28.0
[0.27.1]: https://github.com/NCodeGroup/project-template/compare/v0.27.0...v0.27.1
[0.27.0]: https://github.com/NCodeGroup/project-template/compare/v0.26.0...v0.27.0
[0.26.0]: https://github.com/NCodeGroup/project-template/compare/v0.25.4...v0.26.0
[0.25.4]: https://github.com/NCodeGroup/project-template/compare/v0.25.3...v0.25.4
[0.25.3]: https://github.com/NCodeGroup/project-template/compare/v0.25.2...v0.25.3
[0.25.2]: https://github.com/NCodeGroup/project-template/compare/v0.25.1...v0.25.2
[0.25.1]: https://github.com/NCodeGroup/project-template/compare/v0.25.0...v0.25.1
[0.25.0]: https://github.com/NCodeGroup/project-template/compare/v0.24.4...v0.25.0
[0.24.4]: https://github.com/NCodeGroup/project-template/compare/v0.24.3...v0.24.4
[0.24.3]: https://github.com/NCodeGroup/project-template/compare/v0.24.2...v0.24.3
[0.24.2]: https://github.com/NCodeGroup/project-template/compare/v0.24.1...v0.24.2
[0.24.1]: https://github.com/NCodeGroup/project-template/compare/v0.24.0...v0.24.1
[0.24.0]: https://github.com/NCodeGroup/project-template/compare/v0.23.2...v0.24.0
[0.23.2]: https://github.com/NCodeGroup/project-template/compare/v0.23.1...v0.23.2
[0.23.1]: https://github.com/NCodeGroup/project-template/compare/v0.23.0...v0.23.1
[0.23.0]: https://github.com/NCodeGroup/project-template/compare/v0.22.1...v0.23.0
[0.22.1]: https://github.com/NCodeGroup/project-template/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/NCodeGroup/project-template/compare/v0.21.0...v0.22.0
[0.21.0]: https://github.com/NCodeGroup/project-template/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/NCodeGroup/project-template/compare/v0.19.0...v0.20.0
[0.19.0]: https://github.com/NCodeGroup/project-template/compare/v0.18.3...v0.19.0
[0.18.3]: https://github.com/NCodeGroup/project-template/compare/v0.18.2...v0.18.3
[0.18.2]: https://github.com/NCodeGroup/project-template/compare/v0.18.1...v0.18.2
[0.18.1]: https://github.com/NCodeGroup/project-template/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/NCodeGroup/project-template/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/NCodeGroup/project-template/compare/v0.16.0...v0.17.0
[0.16.0]: https://github.com/NCodeGroup/project-template/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/NCodeGroup/project-template/compare/v0.14.1...v0.15.0
[0.14.1]: https://github.com/NCodeGroup/project-template/compare/v0.14.0...v0.14.1
[0.14.0]: https://github.com/NCodeGroup/project-template/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/NCodeGroup/project-template/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/NCodeGroup/project-template/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/NCodeGroup/project-template/compare/v0.10.0...v0.11.0
[0.10.0]: https://github.com/NCodeGroup/project-template/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/NCodeGroup/project-template/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/NCodeGroup/project-template/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/NCodeGroup/project-template/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/NCodeGroup/project-template/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/NCodeGroup/project-template/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/NCodeGroup/project-template/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/NCodeGroup/project-template/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/NCodeGroup/project-template/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/NCodeGroup/project-template/releases/tag/v0.1.0
