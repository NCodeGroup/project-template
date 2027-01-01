# The Template's Tests

> Part of the [Project Template README](../README.md).

`tests/Test-Template.ps1` works on a tagged snapshot of the working tree, without Claude Code's worktrees, in the temp folder. `-Only` takes the cases' names as an array or as one comma-joined string, and stops with exit code 2, rendering nothing, when a name matches no case.
`-Only` and `-Work` bind only by name, so a stray word stops the run before it renders anything. `pwsh -File` passes `-Only node, python` on as the words `node,` and `python`, so through it the list goes in one argument, `-Only 'node,python'`.

Each suite works in a folder of its own there, named for the suite and its process ID, such as `project-template-test-<PID>`, so two runs at once, from two worktrees or two sessions, don't collide.

A run that passes deletes its folder through `tests/Remove-TestWork.ps1`, which says so when it can't, and one that fails, or stops with an error, keeps it and prints its path. `-Work` picks the folder instead, and leaves it in place.
A later run deletes such a kept folder, or one a killed run left, once it is more than a day old and its process has ended, through `tests/Remove-OldTestWork.ps1`: copy one you still need, or give it another name. It never deletes a folder `-Work` named, unless that name is a default one.

A suite that builds a template snapshot keeps Copier's mirrors in a `copier-cache` folder in its work folder instead of the user's Copier cache, unless `COPIER_CACHE_DIR` is already set, as `tests/Invoke-AllTests.ps1` sets it to its own folder for the suites it runs. `tests/Test-Template.ps1` gives each render a folder of its own there.

A script that commits or tags in a fixture starts itself again through `tests/Invoke-Unsigned.ps1`, on the line after its `$ErrorActionPreference`, so it also runs for a user whose Git config signs commits and tags: `GIT_CONFIG_GLOBAL` then names a file that includes that config and turns signing off, until the script ends.

Every `tests/Test-*.ps1` suite runs on every push to `main` and every pull request, from its own `run: ./tests/<name>` line in the matrix of `.github/workflows/test-template.yml`, as do the end-to-end tests' `-SetupOnly` fixture setups.
A suite that is quick next to the others is named instead in a grouped job's `run: ./tests/Invoke-AllTests.ps1 -Serial -Name <names>` line, which runs a few such suites one after another, so they share one job's setup.
A suite whose job's name the default branch's ruleset requires as a status check keeps its own `run: ./tests/<name>` line, since the ruleset waits for a check of that name.
Each suite's checks are on a page of its own, or on the page of the suite it is grouped with, as The Suites below says.

`tests/Test-RepositoryBaseline.ps1` runs from five lines, each with `-Part` and the parts it runs, so that no one job takes as long as the whole suite.

The workflow's `workflows` job renders the `library` and `deployable` projects with `tests/New-WorkflowRender.ps1`, runs CodeQL's actions analysis on each with the `security-extended` suite, and fails on an alert that [ADR-0077](../template/docs/decisions/project-template/0077-the-templates-ci-runs-codeql-on-the-workflows-it-renders.md) doesn't accept.

The `test` check needs it, as it needs the suites.

A test's stand-in for a native command that the script under test calls, written as a `.ps1` on `PATH`, runs in the script's own process, so what it writes with `[Console]::Error.WriteLine` never reaches the script's `2>&1`: a check of the captured standard error needs a stand-in that prints it from a `pwsh` process of its own, as the real command would.

## The Suites

A plan that adds a check describes it on its suite's page, at its place in that page's order, never at the end of the page, and a new suite gets a page in `docs/tests/` and a line here, in name order ([ADR-0904](../template/docs/decisions/project-template/0904-a-public-repository-merges-through-a-merge-queue-and-a-high-churn-file-takes-the-paved-path.md)).
Name order is ordinal, character by character, so a check that starts with a backticked name sorts after one that starts with a capital letter, as in `docs/tests/Test-Workflow.md`, where each check also sits under the first command it names.
A line of a page that a new check would push past the 400 characters `tests/Test-Markdown.ps1` allows gets a sub-item of its own for the check, right after it, never a longer line.
Suites that share a checks page are grouped on purpose: `tests/Test-ProjectUpdate.ps1`, `tests/Test-ProjectUpdateHooks.ps1` and `tests/Test-TemplateDotnet.ps1` link `docs/tests/Test-Template.md`, which describes their checks among `tests/Test-Template.ps1`'s, each with a **For:** line that names the suite that runs it.

- [`tests/Test-AdoptEdgeCases.ps1`](tests/Test-AdoptEdgeCases.md)
- [`tests/Test-Adoption.ps1`](tests/Test-Adoption.md)
- [`tests/Test-AdoptionChecklist.ps1`](tests/Test-AdoptionChecklist.md)
- [`tests/Test-AdoptOwnedFiles.ps1`](tests/Test-AdoptOwnedFiles.md)
- [`tests/Test-AgentRunner.ps1`](tests/Test-AgentRunner.md)
- [`tests/Test-BestPracticesCriteria.ps1`](tests/Test-BestPracticesCriteria.md)
- [`tests/Test-BrandIcon.ps1`](tests/Test-BrandIcon.md)
- [`tests/Test-BreakGlassRevert.ps1`](tests/Test-BreakGlassRevert.md)
- [`tests/Test-ChangelogBackfill.ps1`](tests/Test-ChangelogBackfill.md)
- [`tests/Test-ChangelogEntries.ps1`](tests/Test-ChangelogEntries.md)
- [`tests/Test-ChangelogHeadings.ps1`](tests/Test-ChangelogHeadings.md)
- [`tests/Test-ClaimReplies.ps1`](tests/Test-ClaimReplies.md)
- [`tests/Test-CodeQLAlerts.ps1`](tests/Test-CodeQLAlerts.md)
- [`tests/Test-CommitMessage.ps1`](tests/Test-CommitMessage.md)
- [`tests/Test-Coverage.ps1`](tests/Test-Coverage.md)
- [`tests/Test-CSharpierWrapper.ps1`](tests/Test-CSharpierWrapper.md)
- [`tests/Test-DecisionIndex.ps1`](tests/Test-DecisionIndex.md)
- [`tests/Test-DefaultBranchCheck.ps1`](tests/Test-DefaultBranchCheck.md)
- [`tests/Test-DotnetVersionProse.ps1`](tests/Test-DotnetVersionProse.md)
- [`tests/Test-EnsurePwsh.ps1`](tests/Test-EnsurePwsh.md)
- [`tests/Test-EnsureTools.ps1`](tests/Test-EnsureTools.md)
- [`tests/Test-Evals.ps1`](tests/Test-Evals.md)
- [`tests/Test-FileHeaders.ps1`](tests/Test-FileHeaders.md)
- [`tests/Test-GitHooks.ps1`](tests/Test-GitHooks.md)
- [`tests/Test-GitVersioningReference.ps1`](tests/Test-GitVersioningReference.md)
- [`tests/Test-InvokeAllTests.ps1`](tests/Test-InvokeAllTests.md)
- [`tests/Test-KanbanBoard.ps1`](tests/Test-KanbanBoard.md)
- [`tests/Test-LibraryRelease.ps1`](tests/Test-LibraryRelease.md)
- [`tests/Test-LicenseWarning.ps1`](tests/Test-LicenseWarning.md)
- [`tests/Test-Markdown.ps1`](tests/Test-Markdown.md)
- [`tests/Test-MergeGate.ps1`](tests/Test-MergeGate.md)
- [`tests/Test-MergeHotspots.ps1`](tests/Test-MergeHotspots.md)
- [`tests/Test-NewProjectRemote.ps1`](tests/Test-NewProjectRemote.md)
- [`tests/Test-NodeSetup.ps1`](tests/Test-NodeSetup.md)
- [`tests/Test-NuGetLogistics.ps1`](tests/Test-NuGetLogistics.md)
- [`tests/Test-OutsideContributions.ps1`](tests/Test-OutsideContributions.md)
- [`tests/Test-PlanState.ps1`](tests/Test-PlanState.md)
- [`tests/Test-PlanStateConcurrency.ps1`](tests/Test-PlanStateConcurrency.md)
- [`tests/Test-ProjectUpdate.ps1`](tests/Test-Template.md), among `tests/Test-Template.ps1`'s checks
- [`tests/Test-ProjectUpdateHooks.ps1`](tests/Test-Template.md), among `tests/Test-Template.ps1`'s checks
- [`tests/Test-PublishChart.ps1`](tests/Test-PublishChart.md)
- [`tests/Test-PublishImage.ps1`](tests/Test-PublishImage.md)
- [`tests/Test-PublishRelease.ps1`](tests/Test-PublishRelease.md)
- [`tests/Test-Readme.ps1`](tests/Test-Readme.md)
- [`tests/Test-RepositoryBaseline.ps1`](tests/Test-RepositoryBaseline.md)
- [`tests/Test-ReproducibleBuild.ps1`](tests/Test-ReproducibleBuild.md)
- [`tests/Test-ScorecardAlerts.ps1`](tests/Test-ScorecardAlerts.md)
- [`tests/Test-ScriptAnalyzer.ps1`](tests/Test-ScriptAnalyzer.md)
- [`tests/Test-ScriptLocation.ps1`](tests/Test-ScriptLocation.md)
- [`tests/Test-SignOff.ps1`](tests/Test-SignOff.md)
- [`tests/Test-Template.ps1`](tests/Test-Template.md)
- [`tests/Test-TemplateDotnet.ps1`](tests/Test-Template.md), among `tests/Test-Template.ps1`'s checks
- [`tests/Test-TemplateUpdate.ps1`](tests/Test-TemplateUpdate.md)
- [`tests/Test-UpdateBaseline.ps1`](tests/Test-UpdateBaseline.md)
- [`tests/Test-UpdateConflictStaging.ps1`](tests/Test-UpdateConflictStaging.md)
- [`tests/Test-UpdateExitCode.ps1`](tests/Test-UpdateExitCode.md)
- [`tests/Test-UpdateIgnoredFiles.ps1`](tests/Test-UpdateIgnoredFiles.md)
- [`tests/Test-UpdateKeptLines.ps1`](tests/Test-UpdateKeptLines.md)
- [`tests/Test-UpdateLibrary.ps1`](tests/Test-UpdateLibrary.md)
- [`tests/Test-UpdateNotes.ps1`](tests/Test-UpdateNotes.md)
- [`tests/Test-UpdateOwnedFiles.ps1`](tests/Test-UpdateOwnedFiles.md)
- [`tests/Test-UpdateOwnedTemplateFiles.ps1`](tests/Test-UpdateOwnedTemplateFiles.md)
- [`tests/Test-UpdatePackageIcon.ps1`](tests/Test-UpdatePackageIcon.md)
- [`tests/Test-UpdateReadme.ps1`](tests/Test-UpdateReadme.md)
- [`tests/Test-UpdateRewrittenFiles.ps1`](tests/Test-UpdateRewrittenFiles.md)
- [`tests/Test-UpdateSkipPatterns.ps1`](tests/Test-UpdateSkipPatterns.md)
- [`tests/Test-UpdateTemplateAddress.ps1`](tests/Test-UpdateTemplateAddress.md)
- [`tests/Test-UpdateTemplateOwnedConflicts.ps1`](tests/Test-UpdateTemplateOwnedConflicts.md)
- [`tests/Test-UpdateWindowsCheckout.ps1`](tests/Test-UpdateWindowsCheckout.md)
- [`tests/Test-WindowsFileNames.ps1`](tests/Test-WindowsFileNames.md)
- [`tests/Test-Workflow.ps1`](tests/Test-Workflow.md)
- [`tests/Test-WorktreeBuildScripts.ps1`](tests/Test-WorktreeBuildScripts.md)

## The End-to-End Tests and the Evals

- [The End-to-End Tests](tests/end-to-end.md)
- [The Evals](tests/evals.md)
