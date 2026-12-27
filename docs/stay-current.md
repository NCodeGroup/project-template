# Keep a Project Current

> Part of the [Project Template README](../README.md).

A project pins exact versions so that a build today matches a build next month: each package, each CI action (by commit SHA), the .NET SDK in `global.json`, and the template version in `.template-version` (from `_commit` in `.copier-answers.yml`). Pinned versions never update themselves; something has to notice each new upstream release and change the pin.

## What Keeps Each Pin Current

Each kind of pin has one thing that keeps it current:

- **What:** A GitHub project's CI actions, packages and .NET SDK
  - **Kept current by:** Dependabot, built into GitHub
    - `.github/dependabot.yml` turns it on, with nothing to install or sign up for.
    - Each week it opens a pull request for newer versions that are at least three days old (its cooldown), which CI tests and you merge.
      - It groups every update of one kind together, except a new release of the NCode Review action, which comes alone.
      - Security updates come in a pull request of their own per ecosystem.
    - Dependabot doesn't offer a new .NET SDK major: moving the target frameworks to a new .NET major version is a planned migration, `/plan-migration`.
- **What:** A project's template-owned files
  - **Kept current by:** [`.template\Update-Project.ps1`](update-project.md), run in the project
    - `copier check-update`, run there too, tells whether a newer tag exists.
    - On GitHub, the weekly `template-update` workflow opens an issue when one does ([The Update Notice](update-project.md#the-update-notice)).
    - Under `merge: auto`, an update that brings a new required check, such as `Code review pin`, can land by itself.
      - The landing stage runs the default branch's `.template/Test-MergeGate.ps1`, so the update's own pull request is judged by the gate as it was before the update.
      - Once it merges, that script reports the check as missing, and no run lands another pull request, until `tools/Set-RepositoryBaseline.ps1 -Repo <owner>/<name>` requires it: run it right after the update merges.
- **What:** A repository or user profile with only the workflow installed (`workflow\Install-HybridWorkflow.ps1 -Repo` or `-User`)
  - **Kept current by:** By hand: re-run the installer from a clone at the newest tag
    - The version it has is in `.template-version`, at the repository root, or in `~\.claude\` and `~\.copilot\` for the profile.
- **What:** This template's generated workflow files
  - **Kept current by:** `tools/Update-Template.ps1` regenerates them from `workflow/templates`
    - `tests/Test-Template.ps1` fails when they're behind.
- **What:** This template's own CI actions, in the workflows under `.github/workflows` and the plain workflows under `template/.github/workflows`
  - **Kept current by:** Dependabot in this repository
- **What:** The Node.js packages this template's tests use, the yaml and nunjucks packages `tests/Test-Template.ps1` runs for its YAML and `_exclude` checks, pinned in `tests/node/package.json` and its lock file
  - **Kept current by:** Dependabot in this repository
- **What:** The Python programs this template's tests run, the Copier CI installs and the pre-commit `tests/Test-GitHooks.ps1` runs through uvx, pinned in `tests/requirements.txt`
  - **Kept current by:** Dependabot in this repository

## Pins Inside the Template

The pins inside `template/` — the actions in `ci.yml.jinja` and in the `.github/actions/install-dotnet` action, and the SDK in `global.json` — are in merged files, which each project's Dependabot keeps current on its own; this repository's Dependabot doesn't move them.

- A template release that moves the same pin to a different version conflicts on that line (keep the newer version), so change a pin in the template only when you change that step anyway, or to keep new projects from starting far behind.
- The pins in the template-owned workflows, such as `scorecard.yml`, `tag-release.yml`, `template-update.yml`, `code-review-pin.yml` and `code-review-auto-merge.yml`, are replaced by each update instead.
  - When a project's Dependabot moved one past the template's, the update keeps the project's newer pin and lists it under Kept.
  - This repository's Dependabot moves those pins too, so a new project doesn't start behind.

## The NCode Review Bump That Merges Itself

A Dependabot pull request that only moves the NCode Review pin, in `.github/workflows/code-review.yml` and `.github/workflows/code-review-pin.yml`, to a newer minor or patch release merges itself.

- `.github/workflows/code-review-auto-merge.yml` runs from the default branch on `pull_request_target` for Dependabot's pull requests from the repository itself, with only `contents: write` and `pull-requests: write`, and checks nothing out.
- It reads the update with `dependabot/fetch-metadata`, which must name `NCodeGroup/code-review` alone.
- It checks through the API that every changed line is in a `.github/workflows/*.yml` file and is that action's `uses:` line, pinned to a full commit SHA with its `# vX.Y.Z` tag.
- It runs `gh pr merge --auto` for the commit it checked, with the first merge method that both the repository's settings and the active rules of the branch it merges into allow: a merge commit, else a rebase, else a squash.
  - A ruleset's allowed merge methods and its "Require linear history" rule count; when no method is left, the run fails and says so.
  - Classic branch protection's "Require linear history" can't be read with the workflow's token: a repository that sets it there should turn merge commits off in its settings, or require linear history in a ruleset instead.
  - It turns nothing on where the rules of that branch require no status check, as where the repository's plan offers no rulesets, such as a private repository on GitHub Free: `gh pr merge --auto` would merge the pull request at once, before CI and NCode Review report, so it waits for you and the run's log says why.
  - Classic branch protection's required checks can't be read with the workflow's token either, so a repository that requires its checks only there gets the same: require them in a ruleset instead.
- The bump then merges once the checks the default branch requires pass, and, where the ruleset requires an approval, once it is approved.
  - Where NCode Review's approver is set up, `code-review.yml` reviews Dependabot's pull requests by itself and the NCode Review Approver approves a clean review, so the bump merges with no person's action ([ADR-0041](../template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md)).
  - The workflow approves nothing.
  - One of those checks, `Code review pin`, loads the release the pull request pins, so one whose action file doesn't load doesn't merge ([ADR-0944](../template/docs/decisions/project-template/0944-a-pin-update-of-ncode-review-loads-the-release-before-it-merges.md)).
- A major release, which can change the inputs the caller passes, a pull request that updates other dependencies too, and any other change wait for you.
- The bump comes in a pull request of its own whatever else moved.
  - Dependabot puts every other action update of a week in one pull request, but `.github/dependabot.yml` gives `NCodeGroup/code-review` a group of its own, `ncode-review`.
  - The group is listed before the catch-all group, because Dependabot puts an update in the first group that matches it.
- Auto-merge has to be allowed in the repository's settings, which `tools/Set-RepositoryBaseline.ps1` does ([Set-RepositoryBaseline.ps1](repository-baseline.md)).
- A project without `code-review.yml` gets no such pull request, so the workflow never merges anything there.
  - To stop it, run `gh workflow disable code-review-auto-merge.yml`.
- It is the one exception to ADR-0006, "a person merges every pull request; an agent never does".
  - `docs/decisions/project-template/0006-a-person-merges-every-pull-request.md` records its scope and why the rule's reason, nothing merging over a review no person read, doesn't apply to a pin bump to a release that was itself reviewed and merged in NCodeGroup/code-review.
