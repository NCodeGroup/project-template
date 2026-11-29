# 0057. Planning is private and execution is public

- **Status:** Accepted
- **Date:** 2026-11-29
- **Amends:** 0042

## Context

Epics that span repositories need a home.
[ADR-0042](0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md) files an epic in the project's own
repository, which holds only an epic that stays within it. The organization's `.github` repository is the wrong home for
the rest. Its name starts with a dot, so it can't be attached to a Claude Code cloud session, and it is GitHub's special
repository for the organization's defaults:
[NCodeGroup/.github#4](https://github.com/NCodeGroup/.github/issues/4) is an epic filed there that no cloud session can
plan.

Epics also hold what shouldn't be public before it is announced: security posture and the order gaps get closed in, as
in [#560](https://github.com/NCodeGroup/project-template/issues/560), product direction and timing, OKRs and priorities,
and work that stalled or was dropped. The common shape on GitHub alone keeps execution public and planning private: a
private planning repository for initiatives, epics, OKRs and design docs, a private organization Project as the one
board over every repository, and public product repositories for the stories, tasks and bugs. Each product repository's
`ROADMAP.md` stays the public statement of direction
([#617](https://github.com/NCodeGroup/project-template/issues/617)).

## Decision

1. Planning is private and execution is public. A private planning repository holds initiatives, epics that span
   repositories, OKRs and priorities, and design docs in `docs/designs/`. Every story, task and bug lives in the product
   repository whose files it changes, as a sub-issue of its epic. A story is filed in the planning repository only for a
   change to that repository's own files. A private organization Project is the one board over every repository. This
   amends [ADR-0042](0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md), whose epics live in the
   project's own repository.
2. A project names its planning repository with `- planning: <owner/repo>` in the `## Landing` section of `AGENTS.md`.
   `none`, the default, names none: the project's epics stay in its own repository, as ADR-0042 has them, and text that
   decision 4's second question keeps private goes in no public repository's issue.
3. The planning repository is made from the template, private, with `contributions: maintainers`
   ([ADR-0052](0052-each-repository-states-its-contribution-policy-and-the-baseline-enforces-it.md)), so the planning
   commands work there and the baseline enforces the policy. It is a private repository on GitHub Free, as
   [ADR-0056](0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md) records: its
   `AGENTS.md` says `- protect: hook`, and it has no rulesets, CodeQL or Scorecard.
4. Where an issue is filed is decided when it is filed, by these questions in order:
   1. Does it change files? Then the story goes in the repository that holds them, written to stand on its own.
   2. Would its text reveal something before it is announced? Then it goes in the planning repository. That covers a
      security gap or the order gaps get closed in, product direction or timing, OKRs or the priority between
      products, customers, partners, pricing or money, organization operations such as plans, billing and accounts,
      and work that stalled or was dropped.
   3. Does it span repositories? Then the epic goes in the planning repository.
   4. Otherwise it goes in the public repository it concerns, including an epic that stays within that repository.
5. An unfixed vulnerability is reported in the affected repository's private security advisory, as that repository's
   `SECURITY.md` says, never as an issue in the planning repository. An issue there may link the advisory, without its
   details. A secret goes in no issue anywhere: only the schedule that rotates it may.
