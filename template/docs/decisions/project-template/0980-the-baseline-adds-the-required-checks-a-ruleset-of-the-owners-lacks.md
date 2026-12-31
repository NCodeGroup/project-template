# 0980. The baseline adds the required checks a ruleset of the owner's lacks

- **Status:** Accepted
- **Date:** 2026-12-31
- **Amends:** 0031, 0921

## Context

[ADR-0921](0921-the-baseline-gives-a-ruleset-of-the-owners-the-merge-gates-queue-merging-as-that-ruleset-allows.md)
decision 3 keeps the required checks of a ruleset of the owner's as its owner set them. When a template update brings a
new required check, the merge gate reports it missing there, `tools/Set-RepositoryBaseline.ps1` changes nothing, and no
run lands a pull request until a person edits the ruleset by hand. "Protect main" gets the same check from the next run
([ADR-0068](0068-a-repositorys-answers-are-its-manifest-and-the-baseline-needs-only-its-name.md)).

[ADR-0031](0031-the-baseline-turns-off-approval-of-the-last-push-where-no-approval-is-required.md) rejected writing one
more setting in every ruleset, since the owner shaped it and the baseline touched it only for conversation resolution.
ADR-0921 and [ADR-0926](0926-the-baseline-turns-off-approval-settings-that-block-every-merge-in-a-ruleset-of-the-owners.md)
have the baseline write what the merge gate needs there since. Required checks are the part of the gate that a template
update moves, and adding one takes nothing the owner chose away.

## Decision

1. **The baseline adds each missing required check to a ruleset of the owner's.** The checks are those the repository's
   `.copier-answers.yml` implies whose job a workflow on the default branch defines, as for "Protect main". One that any
   active ruleset on the default branch requires already isn't missing. The rest go into the first ruleset of the
   owner's that has required checks, or the first one where none has, each from the GitHub Actions app, in the same
   write as the merge queue and the up-to-date requirement.
2. **It only adds.** It never removes, renames or edits a check there, also one no workflow defines, and it keeps each
   check's app. This amends ADR-0921 decision 3 and ADR-0031 decision 4 in this one part.
3. **Where it can't, it names the change.** When GitHub refuses the write, or the ruleset's rules can't be read, the
   run's line, and its `merge gate: incomplete` line, name the ruleset, the checks and the page where a person adds
   them.

## Options considered

- Print the change and write nothing. Rejected: every update with a new check stops at each such repository until a
  person edits a setting the rulesets API writes.
- Bring the owner's checks in line with the manifest, removals included, as for "Protect main". Rejected: a check no
  workflow names may come from a tool of the owner's, and only its owner knows.
- A second ruleset of the baseline's own that holds only the checks. Rejected: two places would state one gate, and the
  owner's ruleset would still show a gate that lacks them.
- Add what is missing, and nothing else (chosen).

## Consequences

- A run of the baseline completes the gate of a repository with a ruleset of the owner's after an update that brings a
  required check, once the workflow that defines the check is on the default branch.
- An owner who takes such a check out gets it back on the next run: the project's answers decide which checks the gate
  requires.

## References

- [NCodeGroup/project-template#1968](https://github.com/NCodeGroup/project-template/issues/1968)
