# 0060. A project's default branch is an answer, main unless its origin names another

- **Status:** Accepted
- **Date:** 2026-11-29

## Context

GitHub names a new repository's default branch `main`, and every project the template creates has it. A repository
adopted from before then can still have `master`, such as NCodeGroup/NCode.ReparsePoints, which kept it at its
adoption. The template named `main` in the files where the branch decides what runs or what a link reads:
`tag-release.yml` ran only on a push to `main`, so a `master` repository never tagged or published a release;
`ci.yml`, `codeql.yml`, `scorecard.yml` and `copilot-setup-steps.yml` ran their push runs on `main` only;
`SECURITY.md` checked a release tag's signature against `tag-release.yml@refs/heads/main`; and a library's README
header read its CI badge and its target framework from `main`, so both badges were broken
([NCodeGroup/project-template#643](https://github.com/NCodeGroup/project-template/issues/643)). A workflow's `on:`
filter can't read the branch from an expression, and a library's header block is template-owned, so a project could
fix neither without taking the files over.

## Decision

1. **An answer.** The Copier answer `default_branch` names the branch. Its default is `main`; it is never asked when a
   project is created, since GitHub creates `main`, and `.copier-answers.yml` records it only while it isn't `main`,
   so a `main` project's answers stay as they were and its workflows and badges work as before.
2. **Where it comes from.** `.template/Update-Project.ps1` and the template's `Adopt-Project.ps1`, when the answers
   and `-Data` have none, take it from the clone's `origin/HEAD`, which `git clone` sets, and
   `git remote set-head origin --auto` sets in a clone that lacks it. A name with anything but letters, digits, `.`,
   `_` and `-` isn't taken, so a branch name with a `/` keeps `main`; Copier's validator refuses it too.
   `-Data @{ default_branch = '<branch>' }` sets it.
3. **What it renders.** The push trigger of `tag-release.yml`, `ci.yml`, `codeql.yml`, `scorecard.yml` and
   `copilot-setup-steps.yml`, `tag-release.yml`'s policy job condition, the `refs/heads/<branch>` identity in
   `SECURITY.md`'s tag check, and a library's README header CI badge and target framework badge.
   `.template/Test-Readme.ps1` renders the header from it the same way.

## Options considered

- Require `main`: state in ADR-0004 that a project's default branch is `main`, and have an update or an adoption name
  a `master` repository and the rename (rejected): a rename breaks clones, open pull requests' bases, bookmarks and
  links outside GitHub's redirects, and the template can follow any name at the cost of one answer.
- Run the workflows on `[main, master]` and read the branch from `github.event.repository.default_branch` in each job
  (rejected): a `main` project would run push workflows on a stray `master` branch, and the README badges have no
  expression to read.
- An answer, recorded only when it isn't `main` (chosen).

## Consequences

- A `master` repository's update records `default_branch: master`: its template-owned `tag-release.yml` and
  `scorecard.yml` and merged `ci.yml` and `copilot-setup-steps.yml` run on `master`, and a library's header badges read
  it. `codeql.yml` and `SECURITY.md` are project-owned, so the update shows the template's change to them, and a
  project that took them over, such as with `project_owned_files`, keeps its own.
- A project that renames its default branch records the new name with
  `.\.template\Update-Project.ps1 -Data @{ default_branch = '<branch>' }`.

## References

- [ADR-0004](0004-trunk-based-development-on-the-default-branch.md)
- [ADR-0055](0055-a-librarys-readme-header-is-a-template-owned-block.md)
- [NCodeGroup/project-template#643](https://github.com/NCodeGroup/project-template/issues/643)
