# The Files a Project Gets

> Part of the [Project Template README](../README.md).

## Template-Owned Files

Replaced on every update. A project never edits them; an edit is discarded by the next update. A project that has to keep its own version of one, such as a `build/dod.ps1` of its own, names it in the `project_owned_files` answer, which makes it project-owned ([Project-Owned Files](#project-owned-files)).

- `.github/instructions/project-template.instructions.md`: The plan-then-execute rules and base conventions, for every agent, among them the languages tooling is written in: Node.js first, then Go, then PowerShell 7 (ADR-0021). Copilot loads it on its own; Claude Code imports it through the first entry in `AGENTS.md`
- `CLAUDE.md`: Imports `AGENTS.md` for Claude Code and adds Claude-specific notes
- `.claude/commands/` (30), `.claude/agents/plan-executor.md`: Claude Code's commands and subagent — generated
  - The commands: `/plan-feature`, `/plan-bugfix`, `/plan-issue`, `/triage-issues`, `/offer-issues`, `/decompose-issue`, `/run-issues`, `/run-issues-all-in`, `/address-feedback`, `/run-feedback`, `/plan-template-update`, `/orchestrate-plan`, `/replan-step`, `/review-plan-diff`, `/ship-plan`, `/continue-plan`, `/finish-plan`, `/audit-conventions`, `/best-practices`, …
  - The Sonnet subagent that executes steps
  - Each plan runs in its own git worktree, so several sessions work at once
- `.github/agents/` (8 + 1), `.github/prompts/` (31): Copilot Chat in VS Code: the Copilot agents (planner, implementer on Claude Sonnet 5.5, reviewer, orchestrator), the Hybrid agents (the same, with the Local Implementer on the shack PC's model), and the same commands as prompt files — generated
- `.github/skills/` (30), `.github/agents/plan-executor.agent.md`: Copilot CLI: the same commands as skills, and the agent `/orchestrate-plan` delegates to — generated
- `build/ProjectTemplate.props` (.NET): What it sets:
  - Latest C#, nullable reference types, implicit usings, warnings as errors
  - The .NET analyzers at `latest-recommended` with code style enforced in the build
  - XML documentation (so unused usings are reported; CS1591 off unless `nuget_package`)
  - NuGet vulnerability warnings as errors in CI only
  - Compile-time minimal-API request delegates
  - The null-forgiving operator banned outside test projects (Nullable.Extended.Analyzer)
  - `ContinuousIntegrationBuild` when `CI=true`
  - Author metadata
  - `*.Tests` projects aren't packable and take `build/ProjectTemplate.Tests.globalconfig`
  - With `nuget_package`:
    - The license expression, the project's own README (or the repository's) and the icon in each package
    - Source Link with untracked sources and symbol packages
    - The package's project page set to the documentation site `docs/site/site.config.json` names (its `site.url`, the NCodeGroup/docs toolchain's config), else the repository, unless the project sets `PackageProjectUrl`
    - Each packable project's public API checked against its `PublicAPI.Shipped.txt` and `PublicAPI.Unshipped.txt` (PublicApiAnalyzers)
    - `EnablePackageValidation`, which `dotnet pack` runs against the package's other target frameworks and, once the project sets `PackageValidationBaselineVersion`, against the last package on nuget.org (`CP0002` fails the pack)
    - Nerdbank.GitVersioning stamping each assembly and package with the version in `version.json`, with `AssemblyVersion` on the major version, or, without `version.json`, `AssemblyVersion` pinned to the major version while `FileVersion` keeps the exact one
- `build/dod.ps1` (.NET): The Definition of Done:
  - Checks the decision index
  - Checks the formatting with `dotnet csharpier check .` (the `Format` stage, in `-Fast` too) when `.config/dotnet-tools.json` names CSharpier
  - Builds in Release with every analyzer
  - Runs the tests
  - With `coverage_gate`, checks their coverage with `.template/Test-Coverage.ps1` once a `*.Tests` project exists
  - With `nuget_package`, packs into `artifacts/packages`
  - Stops at the first failing stage and ends with `Definition of Done: PASSED`
  - `-Fast` (Debug, no pack) is the local gate a new project's Landing section names
  - `-Filter` narrows the tests
  - CI runs it while the build and test commands are the defaults
- `NCodeGroup.png` (.NET, `nuget_package`): The NCode Group package icon, the `{N}` mark on a blue tile at 128 by 128 pixels
  - When `package_icon` names it, the default for the author NCode Group: NCodeGroup/brand's blue NuGet tile, from the release `brand.lock.json` pins
  - Every update replaces it, so a library's packages carry the current icon
  - `project_owned_files` keeps one of the project's own ([ADR-0048](../template/docs/decisions/project-template/0048-the-template-owns-ncodegroup-png-and-takes-it-from-a-brand-release.md))
- `build/Get-TestRuntimes.ps1` (.NET): Names the .NET runtimes the `<Name>.Tests` projects in the root solution target besides the SDK's own, one channel per line, such as `N.0.x`; the `.github/actions/install-dotnet` action, which CI, `copilot-setup-steps.yml` and `publish.yml` call, installs them with `actions/setup-dotnet`, so a test project that targets an older .NET runs in CI too
- `build/Install-Dotnet.ps1` (.NET): Installs the .NET SDK `global.json` selects, as `actions/setup-dotnet` reads it
  - The version it names, or, under the `rollForward` policy `latestPatch`, `latestFeature`, `latestMinor` or `latestMajor`, the newest release that policy allows
  - Then installs the runtimes `build/Get-TestRuntimes.ps1` names, or the channels `-Channel` names, from each channel's latest ASP.NET Core runtime archive, which holds the .NET runtime too
  - Takes each download from Microsoft's release metadata and refuses it unless it matches the SHA-512 the metadata gives
  - Adds the SDK's files the installation lacks, replacing none, and only each runtime's `shared/<framework>/<version>` folders, skipping what is already there
  - Installs into the .NET that runs `dotnet`, or `-InstallDir`, on Windows, Linux and macOS
  - `-SkipSdk` installs only the runtimes
  - A request gives up after 30 seconds without an answer, or 60 seconds without more of a download
  - A failed one is tried twice more, after 5 and then 10 seconds, or after the `Retry-After` a 429 or 503 gives, up to 60 seconds, each plus up to a second at random so that clients don't retry in step
  - A client error other than 408 or 429 fails at once
  - Needs PowerShell 7.4 or later
  - CI doesn't run it: the `.github/actions/install-dotnet` action installs the same SDK and runtimes with `actions/setup-dotnet`
- `build/Test-DotnetSupport.ps1` (.NET): Checks, from Microsoft's release metadata, that the SDK `global.json` pins and every target framework of the projects in the root solutions are LTS releases Microsoft supports
  - Fails a Standard Term Support release, one past its end of support and one the metadata doesn't list, and warns for one in its last months of support
  - CI runs it after installing .NET
  - `-WarnOnly` turns its failures into warnings for a project that can't migrate yet
  - `ProjectTemplateLtsCheck` set to `false` in `Directory.Build.props` turns off the build's own check, PT0155, of a Standard Term Support target framework ([ADR-0155](../template/docs/decisions/project-template/0155-dotnet-code-targets-only-lts-releases-and-prose-names-no-dotnet-version.md))
- `build/Update-PublicApi.ps1` (.NET, `nuget_package`): Creates each packable project's `PublicAPI.Shipped.txt` and `PublicAPI.Unshipped.txt` when missing, records the public symbols they don't list yet and names the stale ones; `-Release` moves the unshipped entries into `PublicAPI.Shipped.txt`. `Adopt-Project.ps1` runs it before verifying an adopted library
- `build/Update-Baseline.ps1` (.NET, `nuget_package`): Raises each `PackageValidationBaselineVersion` that `Directory.Build.props` or a project file sets to a released version once nuget.org lists it for every packable project
  - Never lowers one or adds one
  - Adds a `### Changed` entry to a Keep a Changelog file's `## [Unreleased]`, in place of any baseline entry an earlier run left there
  - When it raises a project's baseline to a new major version, it removes the baseline suppressions (`IsBaselineSuppression` true, `PKV006`, `PKV007`) from the `CompatibilitySuppressions.xml` beside it, deleting the file when none is left
  - `raise-baseline.yml` runs it, and it runs by hand anywhere (ADR-0150)
- `.template/Test-AdrIndex.ps1`: Fails when `docs/decisions/README.md`'s index misses a decision record, links one that doesn't exist or shows another number than its record's
  - Fails when two records share a number
  - Fails when a record numbered below 1000 is new since the merge base with the default branch, so the records a project already had below 1000 still pass
  - Without a merge base, as in a shallow clone, it skips that check and says so
  - CI runs it for every stack, from a full clone, and `build/dod.ps1` runs it for .NET
- `.template/Test-Coverage.ps1`: Reads the coverage reports the tests wrote, Cobertura (.NET, Python, PowerShell) or LCOV (Node.js)
  - Merges them line by line
  - Leaves out test code and the template's files
  - Prints the statement and branch coverage
  - With the `coverage_gate` answer, fails CI below 90% of the statements or 80% of the branches, the OpenSSF Best Practices gold thresholds
  - A report without branch data, as Pester writes, counts its branches as covered ([ADR-0026](../template/docs/decisions/project-template/0026-tests-gate-coverage-at-the-gold-thresholds-and-a-release-waits-for-them.md))
- `.template/Test-ReproducibleBuild.ps1` (.NET, `nuget_package`): Packs twice and compares entry by entry; run by the `reproducible-build` job of `ci.yml`
- `.template/Test-FileHeaders.ps1`: Fails on a tracked source file:
  - Outside the template's folders
  - Outside the six `build/` scripts the template owns, which carry the template's own copyright and license lines ([ADR-0038](../template/docs/decisions/project-template/0038-the-templates-scripts-carry-the-templates-copyright-and-license.md))
  - Outside any `node_modules/` or `vendor/` folder, among them hand-written `.d.ts` files
  - Whose first 10 lines lack the comment lines `Copyright © <author_name>` and `SPDX-License-Identifier: <license>`
  - Comment styles: `#` comments in scripts, `//` in the C family and JavaScript, `/* */` in stylesheets, and `//` inside an Astro component's frontmatter, which the build drops
  - `-Fix` adds them, after any `#!` line or a frontmatter's opening `---` line
  - `-Fix` gives an Astro component without frontmatter a `---` block that holds them
  - With the `file_headers` answer, CI runs it ([ADR-0027](../template/docs/decisions/project-template/0027-source-files-carry-a-copyright-and-spdx-license-header.md))
- `.template/Test-Readme.ps1` (.NET, `nuget_package` library): Checks that:
  - `README.md` opens with the header block the template renders between `<!-- template:readme-header -->` and `<!-- /template:readme-header -->`, the same as the answers render it
  - `repository` is answered
  - `## Installation`, `## Quick start`, `## Usage` and `## Project` follow in that order, outside code fences
  - It names each gap and exits 1, ending with a line that names the fix, and CI runs it so
  - It also checks the `## Project` block between `<!-- template:readme-project -->` and `<!-- /template:readme-project -->`
  - It also checks that each package's own `README.md`, the readme nuget.org shows, opens with the package header block between `<!-- template:package-header -->` and `<!-- /template:package-header -->`, the package id and Markdown badges
  - Those gaps are warnings for one template release
  - `-WarnOnly` prints every gap as a warning and exits 0
  - `-Fix` renders each block again, or adds the header blocks at the top of a README without one and the `## Project` block below its heading, keeping every other line
  - `-Render`, which each update runs, renders each block again and adds none
  - A library's own badges go in a centred paragraph right below the header block ([ADR-0055](../template/docs/decisions/project-template/0055-a-librarys-readme-header-is-a-template-owned-block.md), [ADR-0061](../template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md))
- `.template/Initialize-Nvs.ps1` (Node.js, when `uses_node`): Once per PC:
  - Installs nvs with `install-nvs.sh` on Linux and macOS (on Windows it names the pinned winget command)
  - Adds nvs to `~/.bashrc` and makes `nvs.ps1` the `nvs` command in the PowerShell profile, never dot-sourcing it, which opens nvs's menu (idempotent, replacing an earlier version's block between the `# >>> nvs (project-template) >>>` markers)
  - Installs the `.node-version` release and links it
- `.template/Use-Node.ps1` (Node.js, when `uses_node`): Dot-sourced: accepts the `node` on `PATH` when it is the `.node-version` release, as in GitHub CI and Copilot's cloud agent, else selects it through nvs without a profile, and fails naming `Initialize-Nvs.ps1` when neither works; it is the `prelude` a new project's `AGENTS.md` names
- `.template/use-node.sh` (Node.js, when `uses_node`): The same for bash, sourced in each Bash call, with the same rule and message
- `.template/install-nvs.sh` (Node.js, when `uses_node`): The one nvs installer outside Windows: clones nvs at the v1.7.1 tag and checks its commit, does nothing when nvs is there, and edits no profile; `Initialize-Nvs.ps1` and `.claude/hooks/ensure-nvs.sh` run it
- `.template/Initialize-DevContainer.ps1`: The dev container's setup
  - `.devcontainer/devcontainer.json` runs it once the container is created
  - It runs the steps `copilot-setup-steps.yml` runs for the stack, each `run:` line as written under the same `hashFiles()` condition, with stand-ins for its actions:
    - `build/Install-Dotnet.ps1` into `~/.dotnet` for the .NET SDK and runtimes
    - `Initialize-Nvs.ps1` for Node.js
    - npm for Bun
    - the image for Python
  - `tests/node/check-devcontainer.mjs` fails the template's tests when a step has no counterpart here ([ADR-0062](../template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md))
- `build/ProjectTemplate.globalconfig`, `build/ProjectTemplate.Tests.globalconfig` (.NET): The template's analyzer severities: unused usings (IDE0005) are errors; in `*.Tests` projects, CS1591, CA1707, CA1816, CA1859, CA1861 and CA1869 are off, each with its reason. `.editorconfig` overrides them
- `build/BannedSymbols.txt` (.NET): APIs banned in every project, tests included (RS0030, through `Microsoft.CodeAnalysis.BannedApiAnalyzers`): blocking on tasks (`.Result`, `.Wait()`, `.GetAwaiter().GetResult()`, `WaitAll`, `WaitAny`), `JsonDocument.Parse` (use `JsonElement.Parse`) and Newtonsoft.Json. A project bans more in a `BannedSymbols.<name>.txt` of its own
- `.github/instructions/csharp.instructions.md` (.NET): C# conventions for every `*.cs` file, applied by Copilot: code style, async, nullability, public API discipline, types and collections, file organization, DI registration, concurrency, security defaults, clean code, memory, testability, XML documentation, logging, metrics and traces, configuration, build and EF Core migrations
- `.github/instructions/csharp-tests.instructions.md` (.NET): Test conventions for `<Name>.Tests` projects: layout and naming, regions, what a test proves, assertions, strict Moq mocks verified on dispose, real collaborators, isolation, `FakeTimeProvider`, EF Core and integration tests
- `.claude/hooks/session-start.sh`: Run by the `SessionStart` hook in `.claude/settings.json`
  - In a Claude Code cloud session (`CLAUDE_CODE_REMOTE=true`):
    - It runs every `.claude/hooks/ensure-*.sh` in name order, each with its own `bash` and at most `ENSURE_SCRIPT_TIMEOUT` seconds (240 by default)
    - It goes on past one that fails or times out and names it
    - It always exits 0
  - It does nothing on a developer's machine
  - A project bootstraps another tool in its cloud sessions by adding `.claude/hooks/ensure-<tool>.sh`, which template updates leave alone ([ADR-0017](../template/docs/decisions/project-template/0017-cloud-sessions-bootstrap-their-tools-through-ensure-scripts.md))
- `.claude/hooks/ensure-pwsh.sh`: Run by `session-start.sh`
  - In a Claude Code cloud session without `pwsh`, it installs the pinned PowerShell package from Microsoft's apt repository after checking its SHA-256 (Ubuntu 24.04 x86_64), so the session never stops to ask for PowerShell
  - It does nothing on a developer's machine or when `pwsh` is present
  - It never fails the session
  - A cloud environment's setup script can install `pwsh` ahead of time, which makes the hook a no-op
- `.claude/hooks/ensure-nvs.sh` (Node.js, when `uses_node`): Run by `session-start.sh`
  - In a Claude Code cloud session whose project has a `.node-version`:
    - It sources `use-node.sh`, which accepts the image's Node.js when it is that release
    - Otherwise it installs nvs with `install-nvs.sh` and selects the release through it
    - Either way it puts that Node.js first on `PATH` for the session's later commands through `CLAUDE_ENV_FILE`, so the prelude passes without nvs
  - It never fails the session
- `.claude/rules/csharp.md`, `.claude/rules/csharp-tests.md` (.NET): Point Claude Code at the same conventions whenever it touches a `*.cs` file, or one in a test project
- `docs/decisions/project-template/`: The template's architecture decision records, the reasons behind its rules
  - They are numbered below 1000 while a project numbers its own from 1000
  - Every project gets the ones on commit attribution, plan-then-execute, trunk-based development, pull requests, issues, pinned inputs, the pre-release posture and the languages tooling is written in
  - .NET projects also get those on the build, the banned APIs and the C# conventions, the ASP.NET Core ones and, with `nuget_package`, the library ones
  - A project that decides otherwise supersedes one with an ADR of its own
- `docs/best-practices-criteria.md`: Every OpenSSF Best Practices criterion of the passing, silver and gold levels, 145 in all
  - Each has its requirement at that level, whether N/A and a URL apply, and the answer a project should expect, Met, Check, N/A, Gap, Person or Unmet, with its evidence for the project's stack and host
  - It also holds what stops a level, the checks to run before answering, and on GitHub the prompts that register the project and update its answers in Claude in Chrome
  - `tests/Test-BestPracticesCriteria.ps1` checks it against the badge's own list ([ADR-0025](../template/docs/decisions/project-template/0025-every-best-practices-criterion-is-mapped-in-a-template-owned-page.md))
- `.copier-answers.yml`: Copier's: the answers and template version that `Update-Project.ps1` reads
- `.template-version`: The template version the project is on, one line such as `v0.6.0`: Copier writes `_commit` from `.copier-answers.yml` here, for people and scripts to read. A repository with only the workflow installed gets the same file from `workflow\Install-HybridWorkflow.ps1`
- `.template/Update-Project.ps1`: The [update script](update-project.md): run in the project, it pulls in the newest template version and updates itself
- `.template/Get-PlanState.ps1`: Prints where the plan in a folder stands and the workflow command to run next
  - It prints:
    - its steps
    - review
    - landing policy
    - the session's push branch and the branch on `origin` its pull request comes from
    - whether the default branch takes changes only through pull requests
    - pull request
    - tag
    - the version it moves to when another plan took its release
    - the files that conflict with the default branch
    - the version tags its changelog has no section for
    - each of its issues
    - the issues it only refers to
    - the follow-ups not yet filed as issues
  - It reads GitHub through `gh api` REST paths, which work where GitHub's GraphQL API is refused, as in a Claude Code cloud session
  - `/ship-plan`, `/continue-plan`, `/finish-plan` and `/run-issues` run it
  - `Install-HybridWorkflow.ps1` installs it with the commands — generated
- `.template/Publish-Release.ps1`: The script `tag-release.yml` runs; this repository's own Release workflow runs the same file
- `.githooks/pre-push`: Refuses a push to the default branch when `AGENTS.md`'s Landing section says `protect: hook`
  - It is for a host that can't require pull requests, such as a private repository on GitHub Free
  - It does nothing otherwise
  - In a clone that uses pre-commit or its own hooks, `Update-Project.ps1` and `Adopt-Project.ps1` print a two-line `.git/hooks/pre-push` wrapper to add, because pre-commit's pre-push stage checks only one ref of a push
- `.github/workflows/template-update.yml`: Every Monday at 07:00 UTC, and on demand, runs `.template/Get-TemplateUpdate.ps1` with only `contents: read` and `issues: write`, so a project learns of a new template version without checking ([The Update Notice](update-project.md#the-update-notice))
- `.github/workflows/code-review-auto-merge.yml`: Turns on auto-merge for a Dependabot pull request that only moves the NCode Review pin in `code-review.yml` to a newer minor or patch release
  - It merges by a merge commit where the repository allows one, else a rebase, else a squash
  - The bump merges once the required checks pass ([Keep a Project Current](stay-current.md))
  - Where an approval is required, the NCode Review Approver approves it after a clean review, where NCode Review's approver is set up ([ADR-0041](../template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md))
- `.github/workflows/tag-release.yml`: The Tag and publish release workflow
  - On each push to `main`, a first job reads `release` from `AGENTS.md`'s Landing section with `.template/Publish-Release.ps1 -Policy`
    - The job has only `contents: read`
    - Its checkout keeps no token
  - Only with `release: tag` or `tag+release`:
    - A test job runs `ci.yml` again on the commit, as a reusable workflow
    - Once it passes, a third job runs `.template/Publish-Release.ps1` with `contents: write`, `actions: write`, `pull-requests: read` and `id-token: write`
    - That job tags the commit a pull request merged as with the plan's version, signed with gitsign in a public repository, from the changelog's newest section or, in a pre-release project, the pull request's `Release:` line
    - It publishes the GitHub release through the REST API
    - For a .NET library, it starts `publish.yml`, or the library's own publishing workflows its `nuget_publisher` answer names, through `workflow_dispatch`
    - For a .NET library, it also fails after the release for a publishing workflow without that trigger or one the answer names that doesn't exist
    - It never moves a tag or changes a release, so `/ship-plan` run after the merge finds both done
  - A merge whose pull request has no `Release:` line, such as a plan's that changes nothing a release ships:
    - It finds the changelog's newest section already tagged and published, so it tags nothing, publishes nothing and starts nothing
    - When that earlier release's tag or GitHub release is still missing, it finishes that release (ADR-0032)
  - It refuses to tag a commit whose `version.json`, when it has one, holds another version
- `.github/workflows/scorecard.yml`: Runs OpenSSF Scorecard on each push to the default branch and weekly, publishes the score and uploads the findings to code scanning (ADR-0020); it runs only in a public repository (ADR-0056)
- `.github/workflows/claim-replies.yml`, `.template/answer-claim.mjs` (`contributions` `open` and `claim_replies` on): The Claim replies workflow
  - On each new comment on an issue, not a pull request, it answers the comment when:
    - the author's association is `NONE`, `FIRST_TIMER` or `FIRST_TIME_CONTRIBUTOR`
    - the author isn't a bot
    - the comment is at most 200 characters, with no code block and no link
    - the comment matches a claim phrase such as "can I work on this", "assign me" or "I want to try"
  - The answer is the one block under "Answering a Claim" in `docs/replies.md`, word for word, and a hidden marker naming the author
  - It reads every comment on the issue first and answers no author twice on one issue
  - It assigns no one
  - It posts nothing and fails the run when a read or the reply fails
  - One author's comments on one issue run one at a time, so another author's comment never replaces a pending claim
  - The script checks the pull request, the association and the bot again
  - It runs from the default branch with `contents: read` and `issues: write`
  - It checks out only the script and `docs/replies.md` with no token kept
  - It passes the comment to the script as data ([ADR-0052](../template/docs/decisions/project-template/0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md), decision 8)
- `.github/workflows/sign-off.yml`, `.template/check-sign-off.mjs` (`contributions` `open`): The `Check sign-off` job
  - It runs on each pull request, and on `merge_group`, where it passes at once since each queued pull request was checked
  - It has a read-only token and no checkout but the script
  - It fails a pull request when:
    - the author's association isn't OWNER, MEMBER or COLLABORATOR, and the author isn't a bot
    - a commit other than a merge lacks a `Signed-off-by:` line whose email is its author's
  - It names each such commit and `git rebase --signoff origin/<base>`
  - A pull request of 250 commits or more, more than GitHub lists, fails too
  - It runs on `pull_request`, not `pull_request_target`, which GitHub blocks in a public repository without an event policy ([ADR-0053](../template/docs/decisions/project-template/0053-an-open-repository-asks-outside-contributors-to-sign-off-their-commits.md))
- `.template/Get-TemplateUpdate.ps1`: Compares `.template-version` with the template's newest version tag and keeps one open issue labeled `template-update`, "Update to project-template <version>", with the changelog sections in between; closes it once the project is current ([The Update Notice](update-project.md#the-update-notice))

Which generated files a project gets follows `workflow_tools`. A command, prompt file, skill or agent the project adds under a name the template doesn't use is the project's.

Generated files are rendered from [workflow/templates](../workflow/templates/) by `tools/Update-Template.ps1`; change them there.

## Merged Files

The project edits them freely, and later template changes merge in: an update keeps the project's edits and adds the template's, and only the same lines changed on both sides [conflict](update-project.md#resolve-a-conflict). These are the files whose tools can't include a second file — `_merged_files` in `copier.yml` lists them.

- `.claude/settings.json`: Commit and pull request attribution off, and these settings:
  - The default stance is allow everything, with a deny list for the exceptions:
    - Every Bash and PowerShell command runs without asking, `git push`, `git tag` and `gh release create` included
    - A command that mentions `.env` or `secrets/` runs without asking too, since an ask rule would override the allow even in Auto mode and prompt for every command whose text names them
  - `.env` files and the root `secrets/` folder can't be read with the Read tool
  - Entering a plan's worktree doesn't ask
  - A `SessionStart` hook that runs `.claude/hooks/session-start.sh`
- `.vscode/settings.json`, `.vscode/extensions.json`: LF and final newlines, `git.addAICoAuthor` off, the Ollama timeout (only with the local model); recommended extensions (Claude Code, GitHub Copilot Chat, Ollama, EditorConfig, and the stack's language extension; the Ollama extension only with the local model)
- `.editorconfig`, `.gitattributes`, `.gitignore`: UTF-8 and LF everywhere, binary types, and ignores for Claude Code's local files and worktrees, the plan in progress (`PLAN.md`), secrets and build output.
  - For .NET:
    - The C# wrapping style
    - The header each new C# file starts with (`file_header_template`):
      - The copyright line, and an `SPDX-License-Identifier` line for the `license` answered
      - None when `author_name` holds a `;` or `#`, where Roslyn ends an `.editorconfig` value
    - A suggestion so existing files still build
    - RS0030 off in the entry point xunit.v3 generates, `XunitAutoGeneratedEntryPoint.cs`
- `.github/workflows/ci.yml`: CI: a job that runs the build and test commands once code exists, and checks the decision index with `.template/Test-AdrIndex.ps1`.
  - For .NET with the default commands, it runs `build/dod.ps1`, keeping its test results, and for a library its packages, as artifacts for 14 days, after a failure too
  - For .NET:
    - A NuGet package cache keyed on the restore's inputs
    - The SDK `global.json` selects and the runtimes `build/Get-TestRuntimes.ps1` names installed before the build by the `.github/actions/install-dotnet` action
  - Then `build/Test-DotnetSupport.ps1`, which fails unless the SDK and every target framework are LTS releases Microsoft supports
  - It also runs in a merge queue
  - `tag-release.yml` calls it, through its `workflow_call` trigger, before it tags a release, granting it only `contents: read`, so no job of it may ask for more
  - A newer push to a pull request or topic branch cancels the run it supersedes, but a default-branch commit's run and a merge queue entry's are never cancelled
  - Every job has a timeout
  - Actions are pinned to commit SHAs, and checkouts set `persist-credentials: false`, so later steps can't read the job's token
- `.github/dependabot.yml`: [Dependabot](stay-current.md), built into GitHub.
  - A weekly pull request for newer:
    - CI actions, for .NET those of the composite actions under `.github/actions/` too
    - By stack: NuGet packages and the .NET SDK, pip or npm packages, and the dev container's image and Features
    - One per ecosystem
  - Except a new release of the NCode Review action, which has a pull request of its own so it can [merge itself](stay-current.md)
  - Security updates in a pull request of their own per ecosystem
  - A new .NET SDK major or a new major of the dev container's image isn't offered, since moving to it is a planned migration
- `.github/workflows/copilot-setup-steps.yml` (Copilot in `workflow_tools`): Prepares the Copilot cloud agent's runner before each session, in the one job GitHub runs for it, `copilot-setup-steps`.
  - It:
    - Checks out without persisted credentials
    - Sets up the stack as CI does:
      - For .NET: the SDK `global.json` selects and the test runtimes, through the `.github/actions/install-dotnet` action, the NuGet cache CI uses, `dotnet tool restore` and `dotnet restore`
      - Python, Node.js or PowerShell and their dependencies
    - Stops at 59 minutes, the session's limit
  - GitHub runs it only from the default branch
  - It also runs by hand and when the file or a file its steps run changes:
    - Its `push` and `pull_request` triggers list those files beside it
    - For .NET, those are the `.github/actions/install-dotnet` action and `build/Get-TestRuntimes.ps1`
  - The project adds the steps its sessions need, such as a frontend's tools
  - Later template changes merge in
- `.github/actions/install-dotnet/action.yml` (.NET): A composite action that installs the .NET SDK `global.json` selects and then the runtimes `build/Get-TestRuntimes.ps1` names, with `actions/setup-dotnet`.
  - CI, `copilot-setup-steps.yml` and `publish.yml` call it right after their checkout with `- uses: ./.github/actions/install-dotnet`, and so does any workflow of the project's own that builds or tests
  - One of those workflows whose `push` or `pull_request` trigger lists `paths` also lists `.github/actions/install-dotnet/**` and `build/Get-TestRuntimes.ps1`, which the action runs
  - Dependabot moves its `actions/setup-dotnet` pins
  - Later template changes merge in
- `Directory.Packages.props` (.NET): Central package management: versions in one place, the banned API analyzer as a `GlobalPackageReference` every project gets, and the versions of the analyzers `build/ProjectTemplate.props` references for some projects: Nullable.Extended.Analyzer and, with `nuget_package`, PublicApiAnalyzers
- `nuget.config` (.NET): nuget.org as the only package source, with the ones a user or machine configuration adds cleared, so restore resolves the same packages everywhere; add a private feed here
- `global.json` (.NET): The .NET SDK version, the current LTS's, rolling forward to newer feature bands; CI installs the SDK it selects, with the `.github/actions/install-dotnet` action: the newest release its `rollForward` policy allows, or, with no `rollForward` or with `disable`, exactly the version it names

A project that replaced a merged file with its own, such as a CI workflow of its own, makes it project-owned:

- `.\.template\Update-Project.ps1 -Data @{ project_owned_files = '.github/workflows/ci.yml' }`, or a list of several files
- `Adopt-Project.ps1` takes the same answer: `-Data @{ project_owned_files = '.github/workflows/ci.yml' }` keeps the repository's own file exactly as it is

Updates then leave the file alone and show the template's changes to it, as for the project-owned files below. Without the answer, a rewritten file shares almost no lines with the template, so the template's changes conflict in unrelated places.

When the template changed a merged file that shares less than half its distinct non-blank lines with the template's version of it, `Update-Project.ps1` names the file and prints the `-Data` to run; it only suggests, and the update goes on.

The answer can name a template-owned file too ([Project-Owned Files](#project-owned-files)).

`-Data @{ project_owned_files = @() }` gives the files back to the template: merged files merge again, and template-owned ones are replaced again.

## Project-Owned Files

Written once, when the project is created, and never touched by an update, even when the template's copy changes; `Update-Project.ps1` lists those changes. `_skip_if_exists` in `copier.yml` lists these files. So is each file the `project_owned_files` answer names, merged or template-owned.

A project that replaced one, such as its CI workflow or a `build/dod.ps1` of its own, sets the answer with `.\.template\Update-Project.ps1 -Data @{ project_owned_files = '.github/workflows/ci.yml', 'build/dod.ps1' }`, naming every file it owns, and `Adopt-Project.ps1` takes the same `-Data`.

That update and every later one leave the files alone, never resetting a template-owned one to the template's copy, and show the template's changes to them.

When an update stops on a conflict in a template-owned file, such as a `build/dod.ps1` of the project's own that the template now adds, `Update-Project.ps1` names the file and prints that command, with the files the answer already names and any merged file the project seems to have replaced; abandon the update with `git reset --hard; git clean -fd` and run it.

The answer can name any file that the version the update moves to renders, also one that version adds or first merges, except the update's own files: `.copier-answers.yml`, `.template-version` and those in `.template/`.

Any other name, such as a file that version no longer renders, stops the update before it changes anything ([Merged Files](#merged-files)).

- `AGENTS.md`: The index every agent reads: the template's rules first, then the project's own instruction files, build and test commands, and conventions
- `README.md`: Build and test commands, and the workflow at a glance
  - A .NET library's opens with the header block between `<!-- template:readme-header -->` and `<!-- /template:readme-header -->`, the icon, title, description and badges as NCodeGroup/Randomness has them, which is the template's:
    - Every update renders it again from the answers and leaves every other line alone
    - An update never adds it to a README without the markers
  - The library's own badges, such as a coverage badge, go in a centred paragraph right below it
  - Below it come `## Installation`, `## Quick start`, `## Usage`, the project's own sections and `## Project`
  - The `## Project` list opens with the template's `<!-- template:readme-project -->` block, which `.template/Test-Readme.ps1` checks
  - Each package's own `README.md` opens with the `<!-- template:package-header -->` block, in Markdown nuget.org renders ([ADR-0055](../template/docs/decisions/project-template/0055-a-librarys-readme-header-is-a-template-owned-block.md), [ADR-0061](../template/docs/decisions/project-template/0061-a-librarys-package-readmes-and-project-list-are-template-owned-blocks.md))
- `Directory.Build.props` (.NET): Imports `build/ProjectTemplate.props`, then holds the project's own build settings, which override the template's
- `version.json` (.NET, `nuget_package`): The version the next release ships, which Nerdbank.GitVersioning stamps into every assembly and package
  - It is stamped as `<version>-g<commit>` except on its release tag, with `assemblyVersion` keeping `AssemblyVersion` on the major version
  - A plan with a `Release:` line sets it
  - `Update-Project.ps1` and `Adopt-Project.ps1` add it to an existing library at the patch after its newest release
- `docs/decisions/README.md`, `docs/decisions/0000-template.md`: How the project records its own architecture decisions (statuses, numbering from 1000, taking a number no other branch has, a record never overriding an external standard), its index of them, and the format to copy for a new one
- `docs/README.md`, `docs/designs/_template.md`: The index of the project's documentation with the rules docs follow (they change with the code, claim only what is built, link a decision rather than restate it), and a design-document template for work bigger than one plan
- `docs/replies.md`: The standard replies to people outside the project, in the words of its `contributions` answer: declining an issue, closing a pull request it can't take, and answering a claim on an issue
  - The maintainers post them word for word
  - The triage routing ([#563](https://github.com/NCodeGroup/project-template/issues/563)) will post them from this file once it lands
  - `.github/workflows/claim-replies.yml`, where `claim_replies` turns it on, posts the claim reply from it ([#566](https://github.com/NCodeGroup/project-template/issues/566))
- `docs/metrics.md` (.NET): The catalog of the project's instruments and spans, which the C# conventions keep current in the change that adds one
- `.config/dotnet-tools.json`, `.csharpierignore` (.NET, `csharp_format`): The tool manifest that pins CSharpier at 1.4.0 (Dependabot bumps it) and the paths CSharpier skips, including the template-owned `build/ProjectTemplate.props` and `nuget.config`; `build/dod.ps1` runs its `Format` stage whenever the manifest names CSharpier
- `biome.json` (Node.js, `node_lint`): Biome's settings: the JavaScript and TypeScript files it checks, outside `.claude/` and `.template/`, the formatting and the recommended rules turned off, each for a reason ADR-0201 gives
  - The project pins `@biomejs/biome@2` in `package.json` and adds its `lint` and `format` scripts, as its `CONTRIBUTING.md` says
  - CI runs `<package_manager> run lint` before the build
  - A new project's Landing `gate` runs it too
- `docs/api-compatibility.md` (.NET, `nuget_package` library): How a library sets its `PackageValidationBaselineVersion` once and how `build/Update-Baseline.ps1` raises it, records an intended break and hand-edits `PublicAPI.*.txt`, and the known limit of the unresolved-reference warning; written once
- `SECURITY.md`, `CONTRIBUTING.md`: How to report a vulnerability privately, and how to contribute
  - How to report a vulnerability privately:
    - On GitHub, through private vulnerability reporting, which `tools/Set-RepositoryBaseline.ps1` turns on
    - An acknowledgement within 14 days
    - Which versions get fixes
    - For a library, how to verify a package
    - On GitHub, how to verify a release with `gh release verify`
  - How to contribute:
    - The `contributions` policy, prerequisites and setup
    - The build and test commands, the change flow and the review requirements
    - The `good first issue` label where the policy is `open`
    - Commit attribution
    - On GitHub with CodeQL, dismissing an alert again after a reformat
- `GOVERNANCE.md`, `CODE_OF_CONDUCT.md`, `ROADMAP.md`: The project's roles and decisions, its code of conduct and its direction
  - `GOVERNANCE.md`: The project's roles and how decisions are made, with a Continuity section that says a second owner is needed
  - `CODE_OF_CONDUCT.md`: The Contributor Covenant 2.1, with reports going to `conduct_contact` or the host's private form
  - `ROADMAP.md`: The year's direction
  - On GitHub, they point to the organization's `.github` repository, whose files are the defaults for its repositories that have none of their own:
    - `CODE_OF_CONDUCT.md`, when no `conduct_contact` is answered, sends a report about behavior elsewhere in the organization there
    - `GOVERNANCE.md` says the organization's owners can step in
    - `CONTRIBUTING.md` says the project's own files take precedence
  - Project-owned: an update adds missing ones and prompts say what to write ([ADR-0023](../template/docs/decisions/project-template/0023-a-project-ships-the-documents-the-best-practices-silver-level-asks-for.md.jinja))
- `docs/architecture.md`, `docs/assurance-case.md`, `docs/best-practices-badge.md`: The project's design, assurance and Best Practices documents
  - `docs/architecture.md`: The components and design rules
  - `docs/assurance-case.md`: The requirements, threats, the evidence the template controls and the security reviews
  - `docs/best-practices-badge.md`: The OpenSSF Best Practices silver criteria mapped to evidence, where the project stands and what needs a person at silver and gold, linking `docs/best-practices-criteria.md`
  - Project-owned ([ADR-0023](../template/docs/decisions/project-template/0023-a-project-ships-the-documents-the-best-practices-silver-level-asks-for.md.jinja))
- `LICENSE.txt`, `COPYRIGHT.txt`: The license text for an Apache-2.0 or MIT `license`, and for Apache-2.0 the copyright notice; `Adopt-Project.ps1` leaves them out of a repository that already has a license file, and it and `.template\Update-Project.ps1` warn when the repository has no `LICENSE` or `COPYING` file
- `.github/workflows/publish.yml` (.NET, `nuget_package`): Publishes the packages to nuget.org when a GitHub release is published, or when `tag-release.yml` starts it for the release it published: refuses a tag whose commit the default branch doesn't hold, so a tag on an unreviewed commit publishes nothing, packs in Release as a public release, with the version `version.json` holds, which must be the tag's, then pushes through nuget.org trusted publishing (OIDC, no stored API key) in the protected `nuget` environment, with every action pinned to a full commit SHA. Before testing it installs the SDK `global.json` selects and the runtimes `build/Get-TestRuntimes.ps1` names with the `.github/actions/install-dotnet` action, and it counts only a 404 from nuget.org as a package not published yet, stopping on any other failed lookup. `Update-Project.ps1` and `Adopt-Project.ps1` leave it out of a repository where another workflow runs `nuget push`, and the update warns when both do; they record that workflow in the `nuget_publisher` answer, which also leaves out `release-provenance.yml` and `raise-baseline.yml` and has the documents name it. Needs a one-time setup, which its header describes: a trusted publishing policy on nuget.org, the `nuget` environment and the `NUGET_USER` variable. Its `provenance` and `baseline` jobs call the release follow-ups ([ADR-0151](../template/docs/decisions/project-template/0151-release-follow-ups-are-jobs-publish-calls.md)); the update and adoption say what to add to one that doesn't
- `.github/workflows/release-provenance.yml` (.NET, `nuget_package`): Called by `publish.yml` after its publish job, or by hand with a tag and the id of a Publish packages run whose artifact is kept (14 days), attests the packages with GitHub's build provenance and attaches them and `<tag>.intoto.jsonl` to the release, and an SPDX SBOM from GitHub's dependency graph (`<tag>.spdx.json`); left out where the `nuget_publisher` answer names the library's own publishing workflow (ADR-0139, [ADR-0151](../template/docs/decisions/project-template/0151-release-follow-ups-are-jobs-publish-calls.md))
- `.github/workflows/raise-baseline.yml` (.NET, `nuget_package`): Called by `publish.yml` after it publishes a stable release, or by hand with a tag, runs `build/Update-Baseline.ps1`, pushes `baseline-<version>` and opens an issue whose link opens its pull request, which names each `CompatibilitySuppressions.xml` the script deleted or edited, with a checkout that keeps no credential; needs no Actions approval setting, which `tools/Set-RepositoryBaseline.ps1` keeps off; left out where the `nuget_publisher` answer names the library's own publishing workflow (ADR-0150, ADR-0036)
- `.github/workflows/code-review.yml` (`code_review` answer only): Reviews each pull request with the NCode Review bot ([NCodeGroup/code-review](https://github.com/NCodeGroup/code-review)): runs from the default branch on `pull_request_target`, in the `code-review` environment, and, in a separate `outcomes` job outside that environment, with no `id-token`, checkout or model key and only `contents: read` and `pull-requests: read`, records each finding's outcome when a pull request closes; both jobs pin the action to a release's full commit SHA, with its tag in a comment, the one pin CodeQL's `actions/unpinned-tag` query accepts. Project-owned so an update never moves a pin Dependabot bumped; `Update-Project.ps1` lists the template's changes to it. Nothing requires its "Code review" check: the person who merges waits for the review ([ADR-0019](../template/docs/decisions/project-template/0019-nothing-requires-the-code-review-check-the-person-who-merges-waits-for-it.md.jinja)). The review passes `approve: true`, which the baseline ruleset requires as one approval where NCode Review's approver is set up, or where a second person can write ([ADR-0022](../template/docs/decisions/project-template/0022-ncode-reviews-approval-gates-the-merge.md.jinja)). It reviews a pull request when it opens or is marked ready, and one Dependabot opened from the repository also after each push Dependabot makes, so a clean review approves Dependabot's pull requests too ([ADR-0041](../template/docs/decisions/project-template/0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md)). It passes `review-forks: true` to both NCode Review steps, so a pull request from a fork is reviewed once it isn't a draft, is never approved, and records its outcomes when it closes ([ADR-0043](../template/docs/decisions/project-template/0043-ncode-review-reviews-a-forks-ready-pull-request-and-never-approves-it.md))
- `.github/workflows/codeql.yml`: Runs CodeQL on each push to `main`, every pull request, a fork's too, the merge queue and weekly: its `CodeQL languages` job picks `actions` and, from the tracked files, `c-cpp`, `csharp`, `java-kotlin`, `javascript-typescript`, `python`, `ruby` and `rust`, and each `Analyze (<language>)` job runs the `security-extended` queries with `build-mode: none` and uploads the results to code scanning, which the baseline's code-scanning rule requires. It shares `ci.yml`'s concurrency groups, and before CodeQL starts on C# it installs the SDK `global.json` selects with `.github/actions/install-dotnet` where the project has that action. Go, Swift and Kotlin need a build, so they are the project's to add. `Adopt-Project.ps1` and `.template/Update-Project.ps1` leave it out of a repository whose own workflow already runs CodeQL on `pull_request`, and say so ([ADR-0047](../template/docs/decisions/project-template/0047-codeql-yml-runs-like-ci-yml-and-steps-aside-for-a-repositorys-own-codeql-workflow.md)). `tools/Set-RepositoryBaseline.ps1` turns CodeQL's default setup off, which analyzes no pull request from a fork and makes GitHub refuse this workflow's results. Project-owned, so an update never moves a pin Dependabot bumped or drops a language the project added ([ADR-0044](../template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)). In a private repository its jobs are skipped, since GitHub Free offers code scanning only on a public one ([ADR-0056](../template/docs/decisions/project-template/0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)). A private repository on GitHub Free gets no code-scanning rule, since it has no rulesets.
- `.devcontainer/devcontainer.json`, `.devcontainer/Dockerfile`: The dev container a GitHub Codespace or VS Code's Dev Containers builds, for every project: the Dockerfile's one `FROM` names the image by tag and digest, `mcr.microsoft.com/devcontainers/python:3` for Python and `mcr.microsoft.com/devcontainers/base:noble` otherwise; `devcontainer.json` adds the PowerShell Feature, pinned to a version, puts `~/.dotnet` on `PATH` for .NET and runs `.template/Initialize-DevContainer.ps1` once the container is created. The generated `README.md`'s `## Development` and `CONTRIBUTING.md`'s prerequisites point to it. Project-owned, so the project adds its own extensions, ports and services. `Adopt-Project.ps1` and `.template/Update-Project.ps1` leave both files out of a repository with a dev container configuration of its own, `.devcontainer.json` or a `devcontainer.json` in `.devcontainer/` or a folder of it, and say so; when they add it to a project whose `README.md` doesn't name `.devcontainer`, they print the paragraph that points to it ([ADR-0062](../template/docs/decisions/project-template/0062-a-projects-dev-container-is-set-up-as-copilots-runner-is.md))
