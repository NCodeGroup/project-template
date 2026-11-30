# Questions

> Part of the [Project Template README](../README.md).

`New-Project.ps1` runs `copier copy`, which asks these questions in the terminal, in this order. Each shows its default; press Enter to accept it.

A question answered in advance with `-Data` isn't asked, and `-Defaults` takes the default for every other question without asking.

Project-owned files take the answers once, when the project is created; template-owned and merged files follow a later change made with `Update-Project.ps1 -Data`.

- `project_name`
  - **Default:** None; required, so `-Defaults` needs it in `-Data`
  - **Affects:** Headings in `AGENTS.md` and `README.md`
- `project_description`
  - **Default:** Blank
  - **Affects:** The line under each heading
- `stack`
  - **Default:** .NET
  - **Affects:** The .NET layer, default commands, CI setup steps, `.gitignore` section, recommended extension
- `workflow_tools`
  - **Default:** Claude Code and Copilot
  - **Affects:** Which workflow files the project gets.
    - With Claude Code: `CLAUDE.md` and `.claude/`.
    - With Copilot: the Copilot agents, prompt files, skills and `plan-executor.agent.md`.
    - With the local model: the Hybrid agents, `execute-step-local.prompt.md` and the Ollama settings.
    - `-Data` takes a list; add the local model with `workflow_tools = 'claude', 'copilot', 'local'`.
- `code_review`
  - **Default:** Off
  - **Affects:** The NCode Review bot's workflow, a note after the copy and a line in `AGENTS.md`.
    - `.github/workflows/code-review.yml` reviews pull requests with the NCode Review bot.
    - A note after the copy says to run `tools/Enable-CodeReview.ps1` from a clone of `NCodeGroup/code-review`, which creates the `code-review` environment and gives the repository the organization's secrets.
    - A public repository also needs `pull_request_target` allowed for the code-review workflows from December 2, 2026.
    - `tools/Set-RepositoryBaseline.ps1` does that, and `New-Project.ps1 -CreateRemote` runs it ([Set-RepositoryBaseline.ps1](repository-baseline.md)).
    - Adds `- draft: yes` in `AGENTS.md`.
- `nuget_package` (.NET only)
  - **Default:** Off
  - **Affects:** The package settings in `build/ProjectTemplate.props`
- `csharp_format` (.NET only)
  - **Default:** Yes for a new project, no for an updated or adopted one
  - **Affects:** `.config/dotnet-tools.json` (CSharpier), `.csharpierignore` and IDE0073, the missing file header, as a warning in `.editorconfig`.
    - An existing project turns it on with `.\.template\Update-Project.ps1 -Data @{ csharp_format = $true }`, then runs `dotnet csharpier format .` once.
    - The update that turns it on, and an adoption, count the C# files without the header and name the first five.
- `license`
  - **Default:** `Apache-2.0`, NCode Group's license; `Proprietary` when every right is reserved on purpose; blank for not decided yet; required with `nuget_package`
  - **Affects:** The SPDX license expression of the repository and its packages, such as `MIT` or `Apache-2.0`.
    - `LICENSE.txt` for MIT and Apache-2.0.
    - `COPYRIGHT.txt` for Apache-2.0.
    - The C# file header.
    - Each package's license expression.
    - An update or an adoption never gives existing code the default ([ADR-0024](../template/docs/decisions/project-template/0024-a-project-is-licensed-under-apache-2-0-unless-it-answers-otherwise.md)).
    - `Proprietary` ([ADR-0054](../template/docs/decisions/project-template/0054-a-proprietary-repository-answers-license-proprietary.md)):
      - Writes a `LICENSE.txt` that reserves every right.
      - Puts `LicenseRef-<author>-Proprietary` in the SPDX line.
      - Packs `LICENSE.txt` in each package.
      - Is never warned about.
- `author_name` (.NET, or any stack with a `license`)
  - **Default:** NCode Group
  - **Affects:** `Authors`, `Company` and `Copyright` in `build/ProjectTemplate.props`, and the copyright holder in the license files
- `package_icon`
  - **Default:** `NCodeGroup.png` for the author NCode Group, otherwise blank
  - **Affects:** A PNG at the repository root, packed as the icon; the template writes `NCodeGroup.png` itself
- `repository` (.NET, `nuget_package`)
  - **Default:** Blank; `.\.template\Update-Project.ps1`, `Adopt-Project.ps1` and `New-Project.ps1 -CreateRemote -Owner` take it from the GitHub origin
  - **Affects:** The GitHub repository as `Owner/Name`.
    - The README header's CI, target framework, license and Scorecard badges link to it.
- `docs_url` (.NET, `nuget_package`)
  - **Default:** Blank
  - **Affects:** The documentation site's `https://` address, for the README header's documentation badge and the `## Project` list
- `main_project` (.NET, `nuget_package`)
  - **Default:** `src/<project_name>/<project_name>.csproj`
  - **Affects:** The main package's project file.
    - Its file name is the package id the README header's NuGet badges and `dotnet add package` line name.
    - The target framework badge reads its `TargetFramework`.
- `default_branch`
  - **Default:** `main`; never asked, and recorded only while it isn't `main`: `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` read it from the origin remote's HEAD when the answers have none, and `-Data` sets it
  - **Affects:** The branch the project's workflows and badges use.
    - The branch `tag-release.yml`, `ci.yml`, `codeql.yml`, `scorecard.yml` and `copilot-setup-steps.yml` run on.
    - The `refs/heads/<branch>` identity `SECURITY.md` checks a release tag's signature against.
    - The branch a library's README header CI and target framework badges read.
    - A name with a `/` isn't taken, and keeps `main` ([ADR-0060](../template/docs/decisions/project-template/0060-a-projects-default-branch-is-an-answer-main-unless-its-origin-names-another.md)).
- `contributions`
  - **Default:** `curated` for a .NET library (`nuget_package`), otherwise `maintainers`; never `open`, which a person chooses
  - **Affects:** Whether the repository takes outside contributions ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)).
    - `open` welcomes outside issues and pull requests.
    - `curated` welcomes issues and discussion, with code by invitation while the design settles.
    - `maintainers` takes none, and only collaborators file issues or open pull requests.
    - A public repository's `README.md`, `CONTRIBUTING.md` and `docs/replies.md` say it is public for transparency, and a private one's that it is private (`private_repository`).
    - `CONTRIBUTING.md` opens with the policy.
    - `CONTRIBUTING.md` promises `good first issue` tasks only for `open`, since a `curated` project invites a pull request in a comment on its issue, never with a label ([ADR-0059](../template/docs/decisions/project-template/0059-a-curated-project-invites-a-pull-request-on-its-issue-never-with-a-label.md)).
    - `README.md` states it in one line.
    - `AGENTS.md`'s Outside Contributions section tells an agent working for someone without write access what the policy lets it do.
    - `docs/best-practices-criteria.md` answers `small_tasks` from it.
    - Change it with `.\.template\Update-Project.ps1 -Data @{ contributions = 'open' }`; `CONTRIBUTING.md`, `README.md` and `AGENTS.md` are project-owned, so edit their policy lines by hand.
    - An update of a project from before the question records this default, never `open`, and says which it took and how to choose another.
    - When a `curated` project's first release of 1.0.0 or later lands, `/ship-plan` notes that it may move to `open`.
- `claim_replies` (`contributions` `open`)
  - **Default:** Off
  - **Affects:** `.github/workflows/claim-replies.yml` and `.template/answer-claim.mjs`, which answer a comment that only claims an issue, once per author and issue, with the claim reply in `docs/replies.md`, assigning no one (ADR-0052, decision 8). Turn it on with `.\.template\Update-Project.ps1 -Data @{ claim_replies = $true }`
- `nuget_publisher` (.NET, `nuget_package`)
  - **Default:** Blank; not asked: `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` set it to the workflows that run `nuget push` when the library has no `publish.yml`, and record it only while it is set
  - **Affects:** The library's own NuGet publishing workflows, such as `.github/workflows/main.yml`.
    - The project gets no `publish.yml`, `release-provenance.yml` or `raise-baseline.yml`, which only `publish.yml` calls.
    - `SECURITY.md`, `GOVERNANCE.md`, `docs/architecture.md`, `docs/assurance-case.md`, `docs/api-compatibility.md` and `docs/best-practices-criteria.md` name these workflows instead of describing `publish.yml`, trusted publishing, the `nuget` environment and provenance.
    - ADR-0020's Scorecard rows name them instead of `publish.yml`, `release-provenance.yml` and `raise-baseline.yml`.
    - `tag-release.yml` starts them through `workflow_dispatch` after it publishes a release.
    - `AGENTS.md`'s Landing section names them.
- `uses_node`
  - **Default:** Yes for Node.js, else no
  - **Affects:** Adds `.node-version` (the Node.js major version, project-owned), the nvs scripts, the `prelude` line in `AGENTS.md`, the Node.js rules and ADR-0200; CI and the Copilot setup workflow set up the `.node-version` Node.js for every stack
- `package_manager` (Node.js only)
  - **Default:** npm
  - **Affects:** What CI, Dependabot and the default commands use.
    - How CI installs dependencies:
      - `npm ci`.
      - pnpm and Yarn through Corepack, which runs the version `package.json`'s `packageManager` field names.
      - Bun through `oven-sh/setup-bun`.
    - Dependabot's ecosystem (`bun` for Bun, else `npm`).
    - The default build and test commands.
- `node_lint` (Node.js only)
  - **Default:** Yes for a new project, no for an updated or adopted one
  - **Affects:** The Biome setup.
    - `biome.json`.
    - The CI step that runs `<package_manager> run lint`.
    - The Landing `gate` a new project's `AGENTS.md` names.
    - The Biome extension in `.vscode/extensions.json`.
    - An existing project turns it on with `.\.template\Update-Project.ps1 -Data @{ node_lint = $true }`, adds Biome to `package.json`, then runs `<package_manager> run format` twice ([ADR-0201](../template/docs/decisions/project-template/0201-biome-lints-and-formats-javascript-and-typescript.md)).
- `coverage_gate` (.NET, Python, Node.js, PowerShell)
  - **Default:** Yes for a new project, no for an updated or adopted one
  - **Affects:** CI fails below 90% of the statements or 80% of the branches.
    - `build/dod.ps1` collects .NET's coverage.
    - The default Python and PowerShell test commands write `coverage.xml`.
    - A Node.js project's `test` script writes `lcov.info`.
    - An existing project turns it on with `.\.template\Update-Project.ps1 -Data @{ coverage_gate = $true }` ([ADR-0026](../template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md)).
- `build_command`, `test_command`
  - **Default:** By stack, below
  - **Affects:** `AGENTS.md`, `README.md`, and through them every plan's Context for the executor
- `file_headers` (every stack but .NET, with a `license`)
  - **Default:** Yes for a new project, no for an updated or adopted one
  - **Affects:** The CI check that each source file starts with the copyright line and the SPDX license line, `.template/Test-FileHeaders.ps1`.
    - .NET's C# files get theirs from `.editorconfig` and `csharp_format`.
    - An existing project turns it on with `.\.template\Update-Project.ps1 -Data @{ file_headers = $true }`, then runs `./.template/Test-FileHeaders.ps1 -Fix` once ([ADR-0027](../template/docs/decisions/project-template/0027-source-files-carry-a-copyright-and-spdx-license-header.md)).
- `conduct_contact`
  - **Default:** Blank
  - **Affects:** Where `CODE_OF_CONDUCT.md` sends a report: an email address or a URL, or, blank, Report a vulnerability on GitHub's Security tab titled "Conduct:"
- `pre_release`
  - **Default:** `untracked`; never asked or recorded: `Adopt-Project.ps1` answers `tracked`, and `-Data` sets it
  - **Affects:** The `pre-release` line of the `## Landing` section in the `AGENTS.md` the template writes, once: `untracked` keeps a new project pre-release until its first stable release, and `tracked` tracks every change from the first release (ADR-0015)
- `release_policy`
  - **Default:** `tag+release` for a .NET library on GitHub, else `none`; never asked or recorded: `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` take it from the `release` line of `AGENTS.md`'s Landing section, and `-Data` sets it; for a .NET library on GitHub whose line says `none` or `tag`, both print the one-line change to `tag+release`
  - **Affects:** The `release` line of the Landing section in the `AGENTS.md` the template writes, and whether `SECURITY.md` says how to verify a release tag's gitsign signature: not with `none`, under which nothing tags a release
- `private_repository`
  - **Default:** No; never asked or recorded: `New-Project.ps1` answers yes for `-Visibility private` or `internal`, `.\.template\Update-Project.ps1` and `Adopt-Project.ps1` read it from GitHub (`gh api repos/<owner>/<repo> --jq .private`) when they write one of the files it words, and `-Data` sets it
  - **Affects:** Whether a `maintainers` repository's `README.md`, `CONTRIBUTING.md` and `docs/replies.md` say it is private or public for transparency; when GitHub can't say, they keep the public wording, and the update or adoption names them and says why ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md))
- `project_owned_files`
  - **Default:** None; not asked, set with `Update-Project.ps1 -Data`
  - **Affects:** Files the project owns, merged or template-owned: updates leave them alone and show the template's changes to them ([Project-Owned Files](files.md#project-owned-files))
- `container_dockerfile`
  - **Default:** Blank; not asked, set with `.\.template\Update-Project.ps1 -Data @{ container_dockerfile = 'Dockerfile' }` or `New-Project.ps1 -Data`, and recorded only while it is set
  - **Affects:** `.github/workflows/container-image.yml`, whose `Container image` job builds the image with the repository root as its context and scans it with Grype; the merge gate requires that check ([The Merge Gate](repository-baseline.md#the-merge-gate)). Copier refuses a path with `..` or a character other than letters, digits, `.`, `_`, `-` and `/`
- `helm_chart`
  - **Default:** Blank; not asked, set with `.\.template\Update-Project.ps1 -Data @{ helm_chart = 'charts/api' }` or `New-Project.ps1 -Data`, and recorded only while it is set
  - **Affects:** `.github/workflows/helm-chart.yml`, whose `Helm chart` job lints the chart and runs `helm install --dry-run=server` on a `kind` cluster, with the chart's default values; the merge gate requires that check ([The Merge Gate](repository-baseline.md#the-merge-gate))
- `e2e_check`
  - **Default:** Blank; not asked, set with `.\.template\Update-Project.ps1 -Data @{ e2e_check = 'End-to-end tests' }` or `New-Project.ps1 -Data`, and recorded only while it is set
  - **Affects:** The check the merge gate requires for the project's end-to-end suite: the name of the job, in a workflow of the project's own, that runs the suite on `pull_request` and `merge_group`; the template renders no job for it ([The Merge Gate](repository-baseline.md#the-merge-gate)). Copier refuses characters other than letters, digits, spaces, `(`, `)`, `.`, `_`, `/` and `-`
- `best_practices_project`
  - **Default:** None; not asked, set with `Update-Project.ps1 -Data @{ best_practices_project = '<number>' }` once the project is registered
  - **Affects:** The project's number at bestpractices.dev.
    - `docs/best-practices-criteria.md` shows its badge and the address of its saved answers.
    - A project created or adopted with it gets the badge in `README.md` and `docs/best-practices-badge.md`.
    - Copier refuses anything but digits ([ADR-0025](../template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md)).

| Stack | Build | Test |
|---|---|---|
| .NET | `dotnet build` | `dotnet test` |
| Python | None | `python -m pytest -q --cov --cov-branch --cov-report=xml`, or `python -m pytest -q` without `coverage_gate` |
| Node.js or TypeScript | `<package_manager> run build`, such as `npm run build` | `<package_manager> run test` |
| PowerShell | `Invoke-ScriptAnalyzer -Path . -Recurse -EnableExit` | `Invoke-Pester` with Cobertura code coverage, or `Invoke-Pester -CI` without `coverage_gate` |
| Other | None | None |
