# 0979. Dependabot's titles take a chore prefix, since nothing matches them

- **Status:** Accepted
- **Date:** 2026-12-31
- **Amends:** 0978

## Context

[ADR-0978](0978-commit-subjects-and-pull-request-titles-follow-conventional-commits.md) leaves Dependabot's
`commit-message.prefix` to a plan of its own, and gives as its reason that `code-review-auto-merge.yml` and ADR-0041
match Dependabot's pull request titles.

Neither does. `.github/workflows/code-review-auto-merge.yml` selects a pull request by its author, `dependabot[bot]`,
and by its head repository, and reads what the bump changes from the commit's own metadata and from the diff.
[ADR-0041](0041-ncode-review-reviews-and-approves-dependabots-pull-requests.md) names no title. A reader
of ADR-0978 looks for a match that isn't there.

## Decision

1. Dependabot's entries in `.github/dependabot.yml` set `commit-message` with the prefix `chore` and its scope
   included, so a title and its commit subject start with `chore(deps)`, or `chore(deps-dev)` for a development
   dependency, and follow ADR-0978 like any other.
2. The author, the head repository and the commit's metadata select a Dependabot pull request, as they do now, so its
   title is free to follow the format.
3. This amends ADR-0978's last option, whose reason doesn't hold. The rest of that record stays as it is.

## Options considered

- Edit ADR-0978's text. Rejected: an accepted record keeps its text, and a later record amends it.
- Leave the reason as it is, now that the prefixes have landed. Rejected: the reason still sends a reader to a title
  match, and would keep someone from changing a title that nothing reads.

## Consequences

- A change to Dependabot's titles breaks no workflow of the template.

## References

- [NCodeGroup/project-template#2075](https://github.com/NCodeGroup/project-template/issues/2075)
