# `tests/Test-UpdateBaseline.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateBaseline.ps1`: `build/Update-Baseline.ps1`, offline
  - It raises a lower baseline in a project file or `Directory.Build.props` and leaves an equal or higher one, a value that isn't a version, or no baseline, alone
  - It skips the project files under the repository's own `.claude` folder and, run from a plan's worktree in a clone below a folder named `bin`, raises the worktree's own
  - It adds its `### Changed` entry to an empty `[Unreleased]`, an existing `### Changed`, after `### Added` and before `### Fixed`, in the changelog the Landing section names, keeping CRLF and a byte order mark
  - It leaves a changelog without a release section alone
  - In a project with `changelog.d/README.md`, it writes its entry to `changelog.d/<date>-baseline-<version>.md` and leaves the changelog alone
  - It replaces each earlier baseline entry file the newest version tag's tree lacks, since no release published it, and keeps one that tree holds
  - It replaces each earlier baseline entry file, with no warning, in a repository with no version tag and in one whose newest version tag's tree has no `changelog.d` folder
  - It warns that an empty `PackageValidationBaselineVersion` keeps a package from the solution-wide baseline, and says to remove that empty element once nuget.org lists the package
  - It keeps each earlier baseline entry file, with a warning that names the failed Git command and what Git printed, when Git can't list the tags
  - It keeps each earlier baseline entry file, with a warning that names the failed Git command, when Git can't read the newest version tag's tree
  - It replaces the baseline entries an earlier run left in `[Unreleased]` with one, and leaves one in a release section
  - It changes nothing on a second run
  - It removes the baseline suppressions from the `CompatibilitySuppressions.xml` beside a project whose baseline reaches a new major version:
    - deleting a file left with none
    - keeping a target-framework suppression with CRLF and a byte order mark
  - It leaves the suppressions for a raise within one major version, a project whose own baseline isn't raised, or a timeout
  - With `-RegenerateSuppressions` and a stand-in for `dotnet`, it:
    - packs each project a raise takes to a new major version whose `IsPackable` MSBuild doesn't read as false, skipping a test project
    - removes the byte order mark the stand-in writes as the SDK does from a file that had none, and keeps it in one that had one
    - stops on a failed pack, naming the project, with its pack folder removed
    - packs nothing for a raise within one major version
  - It runs the lines of `raise-baseline.yml` that list the suppression files in a Git fixture and checks that the pull request description names the deleted, the edited and the added file
  - It checks that the description says, in a project with `changelog.d/`, that an earlier raise's entry file the newest version tag's tree holds stays
  - It checks that the checkout and the fetch of the default branch in `raise-baseline.yml` keep the whole history
  - It runs the lines of `raise-baseline.yml` that make the raise again on the default branch in a clone whose origin took a workflow change during the wait, checked out with LF line endings as the workflow's Linux runner does: the branch starts from the newest commit, with the raise, and a default branch that already has the version leaves nothing to push
  - It drops the entry file the first raise left in `changelog.d/`, so a raise that crosses midnight UTC commits one entry
  - It refuses a prerelease
  - Against stand-ins for nuget.org and `Start-Sleep`, it:
    - waits through a failed and an unlisted answer with a 30-second request timeout and back-off with jitter
    - gives up after the timeout without changing a file
    - waits only for the projects whose `IsPackable` a stand-in for `dotnet` reads as true, not one a `Directory.Build.props` turns off
    - stops before it asks nuget.org anything or changes a file when the stand-in for `dotnet` can't read a project's `IsPackable`, naming the project and the error the stand-in wrote to standard error
    - names that error the same way when the stand-in writes it to standard output, as the .NET 11 SDK's MSBuild does
  - **For:** Always
