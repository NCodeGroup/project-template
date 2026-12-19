# `tests/Test-LibraryRelease.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-LibraryRelease.ps1`: both copies of `Get-AssemblyVersionFloor`, `Get-NuGetPublisher`, `Update-VersionFile`, `Test-PackageValidationBaseline`, `Test-PreReleaseProject` and `Get-CSharpFileWithoutHeader`, in `.template/Update-Project.ps1` and `tools/adopt/Adoption.psm1`
  - They name the assembly version a release of the current major shipped above the pin, and nothing for a project that sets its own, a new major or no tag
  - They list the workflows besides `publish.yml` that run `nuget push`
  - They set a `version.json` to the patch after the newest tag, with that assembly version and its precision
  - They name the baseline setting in Directory.Build.props or a project file
  - They find a pre-release project, `pre-release: untracked` in the Landing section, by its last such line, in backticks or double quotes or followed by more words, with CRLF line endings, with no 1.0.0 tag merged, also with one on another branch
  - They find nothing for a tracked one, one with a 1.0.0 tag, one whose line is outside the Landing section, one without `AGENTS.md` or one whose tags Git can't list
  - The baseline warning's gate in `.template/Update-Project.ps1` and `Adopt-Project.ps1`, run with stand-ins for nuget.org, names the published version for a tracked project and nothing for a pre-release one
  - They name the C# files without the .editorconfig header, skipping generated code
  - Both copies of `Get-PublishedPackageVersion` read `IsPackable` through MSBuild, so a project an imported `Directory.Build.props` turns off isn't looked up on nuget.org
  - In both copies of `Get-PackageMetadataDrift`, they:
    - name a package `Description` or `PackageTags` that the newest published package has and the build leaves empty, or a `Description` that is the SDK's default
    - name nothing for equal metadata, metadata changed on purpose, a package never published or a project that can't be evaluated
    - name no lost `Description` when the published one is the SDK's default, `Package Description`
    - name apart a package that publishes the SDK's default `Description` while its project still sets none, and nothing once the project sets one
  - `Get-PackageMetadataNote` in the update prints the metadata lost and the packages that publish the SDK's default under headings of their own
  - **For:** Always
