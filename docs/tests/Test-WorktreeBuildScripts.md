# `tests/Test-WorktreeBuildScripts.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-WorktreeBuildScripts.ps1`: `build/dod.ps1` and `build/Update-PublicApi.ps1`, offline, with stand-ins for `dotnet`, `pwsh` and `node`
  - Run from a plan's worktree under `.claude/worktrees/`:
    - `dod.ps1` finds the test project and runs the Coverage stage
    - `dod.ps1 -Serial` runs `dotnet test` for each C#, F# and Visual Basic project of the solution in turn, leaving out other kinds such as a `.shproj`, with the same arguments, goes on after one that fails and then fails at the Test stage naming it, passes a `-Filter` that matches a test of any project, and fails when `dotnet sln list` fails or names no .NET project
    - `dod.ps1 -SkipCoverage` runs the tests without collecting coverage and skips the Coverage stage
    - `dod.ps1`, collecting coverage on Linux or macOS, deletes the `CodeCoverage.*` files the collector leaves in the temp folder and the `dotnet-diagnostic-*` and `clr-debug-pipe-*` files a killed .NET process leaves there, after a failed test too, keeps another run's, and keeps a file the tests themselves left, naming its folder
    - `dod.ps1` runs `.template/Test-ScriptLocation.ps1` in its Script locations stage before the build, and fails there when a script moves its caller
    - `dod.ps1` runs `.template/check-markdown.mjs` in its Markdown stage before the build, fails there on a broken link, and skips the stage, saying so, without Node.js on `PATH`
    - `Update-PublicApi.ps1` records the packable project
  - Run in a repository whose own `.claude`, `bin`, `obj` and `artifacts` folders hold projects:
    - `dod.ps1` skips the test projects in all four
    - `dod.ps1` skips the Script locations and Markdown stages, saying so, outside a Git working tree
    - `dod.ps1 -Fast` runs the Markdown stage too
    - `dod.ps1` checks a library's README layout with `.template/Test-Readme.ps1` before the build, as CI does, and runs no README stage for another project
    - `dod.ps1` takes Node.js from `.template/Use-Node.ps1` when it isn't on `PATH`, and fails at the Markdown stage when that script throws
    - `Update-PublicApi.ps1` skips the projects in `.claude`, `bin` and `obj`
  - Run in a Git repository that ignores a folder holding a project, such as `artifacts`:
    - `Update-PublicApi.ps1` skips that project, and takes it when `-Project` names it
    - `Update-PublicApi.ps1` warns with Git's error and takes every project when Git can't read the repository, and warns of nothing outside a Git work tree
  - With two packable projects, one referencing the other:
    - `Update-PublicApi.ps1` lists each RS0017 symbol only under the project whose build reported it, and names the project whose errors stopped the other's build
    - `Update-PublicApi.ps1` exits 2 then, 1 when a build fails for another reason, naming the project, and 0 when each project builds
  - When a stand-in `dotnet format` rewrites `PublicAPI.Unshipped.txt` without the lines it held, as for an extension block's earlier members:
    - `Update-PublicApi.ps1` keeps every line the file held and counts only the new one
  - When a stand-in `dotnet format` adds an entry with an experimental ID prefix that a shipped entry lacks, or without one a shipped entry has:
    - `Update-PublicApi.ps1` adds the `*REMOVED*` line of the shipped entry it replaces
  - **For:** Always
