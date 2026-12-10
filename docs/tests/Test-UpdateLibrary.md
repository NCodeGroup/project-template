# `tests/Test-UpdateLibrary.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateLibrary.ps1`: a NuGet library's own `.template\Update-Project.ps1`
  - When its answers give no `license`, it stops before it changes anything, exits 1 and prints the `-Data` that gives one
  - With `-Data @{ license = 'MIT' }` it updates and warns that its `publish.yml` and its own `release.yml` both push NuGet packages
  - A library whose own `release.yml` runs `dotnet nuget push`:
    - updates without `publish.yml` and is told so
    - gets a `version.json` at `2.3.1` with the `AssemblyVersion` its `v2.3.0` release shipped
  - A `publish.yml` without `-p:PublicRelease=true` and a project's own Nerdbank.GitVersioning reference are warned about
  - The library whose own `release.yml` publishes:
    - loses `release-provenance.yml` and `raise-baseline.yml`
    - records `nuget_publisher`
    - is told about its shallow checkout, its `/p:Version` and its `release.yml`'s missing `workflow_dispatch` trigger
  - A library whose `AGENTS.md` says `release: none` is told the one-line change to `tag+release`, also by a second update that is already up to date, and one that says `tag+release` isn't
  - The library whose own `codeql-analysis.yml` runs CodeQL on pull requests gets no `codeql.yml` and is told so, and one without such a workflow keeps it
  - Projects that aren't libraries, with a stand-in `gh`, write `docs/replies.md`:
    - public for transparency when GitHub answers false
    - private when it answers true
    - public with a `Visibility:` note naming the file and gh's failure when it fails
  - **For:** Always
