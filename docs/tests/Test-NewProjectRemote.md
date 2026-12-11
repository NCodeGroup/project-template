# `tests/Test-NewProjectRemote.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-NewProjectRemote.ps1`: `New-Project.ps1 -CreateRemote`, run from a copy beside a stand-in for `tools/Set-RepositoryBaseline.ps1` that records its arguments, with stand-ins for `copier` and `gh` on `PATH`
  - It passes `copier` no `git_host` answer and refuses `-Data @{ git_host = 'gitlab' }` before `copier` runs
  - It runs `copier` with a `COPIER_CACHE_DIR` of the run's own, not the one it was given, deletes it afterwards and puts the variable back
  - It checks the repository's name against the `stack` answer ([ADR-0045](../../template/docs/decisions/project-template/0045-new-project-names-a-repository-by-ncodegroups-rule-and-refuses-a-name-that-doesnt-fit.md)):
    - `Get-RepositoryNameRefusal` accepts `Buffers`, `Collections.Providers`, `qso-viewer` and `.github` and names the name that fits for others, such as `PasswordGenerator` for `password-generator` and `qso-viewer` for `QsoViewer`
    - a .NET `Buffers` and `Collections.Providers` and a Python `qso-viewer` reach `gh repo create`
    - a .NET `password-generator` and a Python `QsoViewer` stop after `copier` naming the name that fits, with no `gh` call and no folder left
    - `-Data @{ stack = 'dotnet' }` with `NCode.Disposables` stops before `copier` runs
    - a refusal in an existing empty folder leaves it empty
    - a `-Path` that ends in a separator names the repository without it
    - `-Data @{ stack = 'dotnet' }` with `Disposables` reaches `gh repo create`
  - It runs `Set-RepositoryBaseline.ps1 -Repo <owner>/<name>` after `gh repo create`, with the signed-in user or `-Owner`, and the push, and no `-RequireChecks`, since the baseline reads the checks from the repository's manifest
  - It skips it with `-NoBaseline`
  - For a public project with `.github/workflows/codeql.yml`, it creates the repository without `--push`, turns CodeQL's default setup off, then pushes `main`, and when GitHub refuses the turn-off it warns and still pushes
    - The warning gives the call and `gh`'s error, not its answer, and says that `tools/Set-RepositoryBaseline.ps1` turns the setting off when it runs or, with `-NoBaseline`, gives the call to turn it off by hand
  - For a private project with that file, it keeps `gh repo create --push` and makes no default-setup call
  - It succeeds when the baseline fails, or `gh` can't read the signed-in user, naming `<owner>` to fill in, with a warning that gives the command to run it again
  - The real baseline script takes the parameters it passes
  - `Get-RepositoryNameWarning`, which `Adopt-Project.ps1` prints, gives no note for a name that fits and, for one that doesn't, a note that names the name that fits, ADR-1001 and what a rename touches
  - `-Visibility private` and `internal` pass Copier `private_repository=true`, and a public repository passes nothing
  - **For:** Always
