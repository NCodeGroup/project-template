# `tests/Test-Adoption.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-Adoption.ps1`: the adoption functions and legacy adapters, on small inputs and on fixture repositories
  - It refuses a repository whose `origin` isn't on GitHub, or a `-Data` `git_host` other than `github`
  - `Get-BuildFileList` lists each `.dockerignore` and each GitHub workflow that names `Directory.Build.props`, and no other file
  - `Get-OwnInstruction` names a repository's own instruction files and none the template has, whichever topic files its folder holds
  - It adopts a Python repository on GitHub and a .NET repository built on the NCodeGroup scaffold:
    - answers worked out, merged files rebuilt, `AGENTS.md` and `Directory.Build.props` extended, versions moved into `Directory.Packages.props`
    - follow-ups reported, the one that reconciles the C# instructions naming the repository's own file and none of the topic files the template adds
    - a repository's own changelog left as it is, with a follow-up to convert one that isn't Keep a Changelog, and none to backfill a tag below 1.0.0 once its oldest section is a stable version
    - the report naming only the follow-ups the repository really has and a publishing workflow's shallow checkout once `version.json` exists
    - the package packed with README, icon and license
    - a later template update merging cleanly
  - With a stand-in `gh`:
    - adopting a repository GitHub calls private writes `CONTRIBUTING.md` and `docs/replies.md` that say it is private
    - a public one's say public for transparency
    - a failed read keeps the public wording with a `Visibility:` note
  - **For:** Always (`-SkipDotnetBuild` skips the .NET build and pack)
