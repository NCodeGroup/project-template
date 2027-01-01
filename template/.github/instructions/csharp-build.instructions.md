---
description: Build, version and package conventions for .NET projects, from the project template
applyTo: "**/*.csproj,**/*.props,**/*.targets,**/*.sln,**/*.slnx,**/BannedSymbols*.txt,**/global.json,**/version.json"
---

# C# Build Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Build

- `./build/dod.ps1` is the Definition of Done: it checks the decision index, checks that each PowerShell script gives its caller's location back, checks a library's README layout, which CI checks only through this gate, checks the Markdown links as CI's Markdown checks job does when Node.js is on `PATH`, checks the formatting when `.config/dotnet-tools.json` names CSharpier (fix with `dotnet csharpier format .`; a CSharpier update from Dependabot that fails this stage is fixed by formatting and pushing to the same pull request), builds in Release with every analyzer, runs the tests and, for a library, packs. CI runs it, and `./build/dod.ps1 -Fast` (Debug, no pack) is the local gate before a push; `-Filter` narrows the tests in the inner loop, and `-SkipCoverage` leaves out the Coverage stage on a machine where it can't pass, such as one whose platform lacks what some tests need. `-Serial` tests the solution's projects one after another, for test projects that can't share the machine, such as ones whose fixtures each create Docker networks. While it collects coverage on Linux or macOS, the tests get a temp folder of the run's own, in `TMPDIR`, where it deletes the files the coverage collector leaves; it keeps a file the tests leave there, and names the folder. Its last line is `Definition of Done: PASSED`; a script tests its exit code instead.
- A library's versions follow Semantic Versioning, taken from `version` in the root `version.json`, which its release tag (`v1.2.3`) names too; `AssemblyVersion` moves only with the major version, so, from the first stable release, a minor or patch upgrade is a drop-in replacement, while `FileVersion` and `InformationalVersion` keep the exact version. Set it only in `version.json`'s `assemblyVersion`, never in a project file. In a pre-release project (`pre-release: untracked` in `AGENTS.md`'s Landing section, before its first stable release; ADR-0015), any version, a patch included, may change or remove public API, and its changelog names no removal, so a version's raise says nothing there about whether it breaks a caller.
- A library's package names its project page in `PackageProjectUrl`: the documentation site's `site.url` in `docs/site/site.config.json` when the repository has one, else the repository. Set a site that lives elsewhere as `PackageProjectUrl` in the packed project, or in `Directory.Build.props` after the import of the template's settings.
- The null-forgiving operator fails the build outside test projects (Nullable.Extended.Analyzer, NX0001-NX0004).
- Warnings are errors in every project, tests included. Relax a single rule with a justified `.editorconfig` entry or a tight `#pragma warning disable/restore` with a reason, never with `TreatWarningsAsErrors=false`.
- Package versions live in `Directory.Packages.props`; a `PackageReference` never carries a `Version`.
- Ban an API the project rules out in a `BannedSymbols.<name>.txt` of its own, added in `Directory.Build.props`. List each overload's full documentation ID: a bare `M:Type.Method` matches only the overload without parameters.
- Before calling a structural change (moved, renamed or deleted files) done, run a clean Release build of the whole solution.
