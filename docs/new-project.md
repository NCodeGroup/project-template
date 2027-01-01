# New-Project.ps1

> Part of the [Project Template README](../README.md). [docs/adopt.md](adopt.md) is the runbook; this page is the reference for the script.

## Requirements

The script needs these tools, and [USAGE.md](../USAGE.md#install-the-tools) sets all of them up, along with Claude Code and GitHub Copilot.

- Git with `user.name` and `user.email` set.
- Copier (`uv tool install copier`); the scripts fall back to `uvx`.
- Network access to this repository, which is public.
- For `-CreateRemote`, the signed-in `gh` CLI.

## Examples

```powershell
.\New-Project.ps1 -Path C:\src\qso-viewer                                # asks the questions, then git init and the first commit
.\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote                  # also creates the repository on GitHub, public, and pushes
.\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote -Visibility private                # the same, but private
.\New-Project.ps1 -Path C:\src\Buffers -CreateRemote -Owner NCodeGroup -Data @{ stack = 'dotnet' }   # a .NET project, NCode.Buffers: named for its root namespace, checked before any question
.\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote -Owner bixbots   # under a GitHub organization
.\New-Project.ps1 -Path C:\src\qso-viewer -CreateRemote -Defaults -Data @{ project_name = 'QSO Viewer'; stack = 'python' }   # asks nothing: GitHub, public
```

## Parameters

- `-Path`
  - **Default:** —
  - **Purpose:** New, empty project folder.
    - Its name becomes the repository name.
    - With `-CreateRemote`, the name follows NCodeGroup's rule ([ADR-0045](../template/docs/decisions/project-template/0045-new-project-names-a-repository-by-ncodegroups-rule-and-refuses-a-name-that-doesnt-fit.md)).
    - For `stack` `dotnet`, the name is the root namespace without `NCode.`, such as `Buffers` for `NCode.Buffers`, or `Collections.Providers`.
    - For every other stack, the name is lowercase kebab case, such as `qso-viewer`.
- `-Template`
  - **Default:** `https://github.com/NCodeGroup/project-template.git`
  - **Purpose:** Template source.
    - `.` uses this clone.
    - A clone's `origin` remote becomes the address the project records ([The Template's Address](update-project.md#the-templates-address)).
- `-Ref`
  - **Default:** The newest tag
  - **Purpose:** Template version to use
- `-CreateRemote`, `-Owner`
  - **Default:** Off, your account
  - **Purpose:** Create the repository on GitHub with `gh repo create`, and push `main`
- `-NoBaseline`
  - **Default:** Off
  - **Purpose:** Skip protecting the new repository with `tools/Set-RepositoryBaseline.ps1` after `-CreateRemote` creates it
- `-Visibility`
  - **Default:** `public`
  - **Purpose:** The new repository's visibility: `public`, `private`, or `internal` (organizations under an enterprise account only).
    - With private, the script writes `- protect: hook` into the new project's `AGENTS.md` before the first commit (ADR-0056).
    - With private or internal, it answers `private_repository`, so the new project's files say it is private (ADR-0052).
- `-Data`
  - **Default:** None
  - **Purpose:** Answers given in advance, so those questions aren't asked: `-Data @{ project_name = 'Demo'; stack = 'python' }`.
    - In bash or zsh, an apostrophe inside `pwsh -Command '...'` ends the quoted text, so the shell takes it out before PowerShell runs, and `The Group's client` reaches the script as `The Groups client`.
      - Write the command to a `.ps1` file and run `pwsh -File` on it, or start `pwsh` and type the command there, with such a value in double quotes.
    - A `git_host` other than `github` stops the script, because the template is for NCodeGroup's GitHub repositories only ([ADR-0040](../template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)).
- `-Defaults`
  - **Default:** Off
  - **Purpose:** Ask nothing: every question not in `-Data` takes its default

## What It Does

The script runs these steps, in order.

1. It runs `copier copy`, which asks the [questions](questions.md) and writes the files and the answers (`.copier-answers.yml`).
   - It points Copier's cache, `COPIER_CACHE_DIR`, at a folder of the run's own, deletes it afterwards and puts the variable back, so projects created, adopted or updated at once on one PC never share Copier's mirror of the template.
2. It runs `git init -b main`.
3. It enables the template's Git hooks (`git config core.hooksPath .githooks`) unless Git already has a hooks path for the new repository, such as a global one, which it keeps and warns about.
4. It makes the first commit, `Create project from project-template v0.1.0`.
5. With `-CreateRemote`, it first checks `<name>`, the folder's name, against the `stack` answer by NCodeGroup's naming rule, which `-Path` describes.
   - A name that doesn't fit stops the script with an error that names the one that fits, deletes the files Copier wrote and creates nothing on GitHub.
   - With `stack` in `-Data`, it stops before Copier asks anything.
6. For a name that fits, it runs `gh repo create <name> --public --source . --push`; `-Visibility` replaces `--public` with `--private` or `--internal`.
   - A public project with `.github/workflows/codeql.yml` is created without `--push` instead. It turns CodeQL's default setup off first, with `gh api -X PATCH repos/{owner}/{repo}/code-scanning/default-setup -f state=not-configured`, then pushes `main`.
   - That way the default setup an organization's security configuration turns on never runs on the first commit, where its failed run would stop `/run-issues`' and `/run-epic`'s line. When GitHub refuses the turn-off, it warns and still pushes.
      - The warning gives `gh`'s error, and says that `tools/Set-RepositoryBaseline.ps1` turns the setting off in item 7, or, with `-NoBaseline`, gives the `gh api` call to turn it off by hand.
7. It then runs `tools/Set-RepositoryBaseline.ps1` ([Set-RepositoryBaseline.ps1](repository-baseline.md)), unless `-NoBaseline` says not to.

## Public Projects

A public project is readable by anyone, including its `.copier-answers.yml`, which names this template.

- The template is public too, so anyone can run `copier update` against it.
- Secrets stay out of it as in any project (`AGENTS.md`, `.gitignore`).
- Its CI is safe for pull requests from forks: `pull_request` with a read-only token and no secrets.
- Its `license` answer, Apache-2.0 unless you answer otherwise, gives it `LICENSE.txt`.
  - Without a license file the code is all rights reserved, and `.template\Update-Project.ps1` warns until it has one.
- To change the visibility later: `gh repo edit --visibility private --accept-visibility-change-consequences`.

## .NET Projects

A .NET project needs two things done after `dotnet new`.

- `dotnet new` templates put a `Version` on each `<PackageReference>`, which central package management rejects (NU1008); move each version into `Directory.Packages.props`.
  - The template's rules tell the agents the same, and `dotnet add package` already does it.
- Add each project to one solution at the repository root (`dotnet new sln` once, then `dotnet sln add <project folder>`), so the default `dotnet build` and `dotnet test` — and CI — cover it.

## Existing Repositories

To bring an existing repository under the template, use [Adopt-Project.ps1](adopt-project.md).
