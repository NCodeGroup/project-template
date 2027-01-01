# 0981. A public issue names a private blocker only through its link

- **Status:** Accepted
- **Date:** 2026-12-31
- **Amends:** 0049, 0050

## Context

[ADR-0049](0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md) has an issue that waits on
other work open with a callout that names each blocker, `Blocked by <owner/repo>#<number>: don't start this yet`, end its
title with the same reference and list it under `## Depends on`, whichever repository holds the blocker.
[ADR-0050](0050-an-issue-names-the-repositories-its-work-needs.md) adds the blocker's repository to the issue's
Repositories callout, since the issue waits on work there.

When the dependent issue is public and the blocker is in a private repository, both put the private repository's name
and an issue number of its into a text anyone can read. ADR-0057 keeps what a private repository holds out of public
issues: its sixth decision has a public story name a private epic only through its sub-issue link. Nothing said the same
of a blocker.

## Decision

1. **The link alone names it.** An issue in a public repository names a blocker in a private one only through its
   `dependencies/blocked_by` link. Its callout says that the issues its "blocked by" links name block it, its title ends
   with `(blocked)`, its `## Depends on` section says the same as the callout, and its Repositories callout leaves the
   private repository out.
2. **The one who files it still hears.** The command's reply names the blocker and its repository to the person it
   answers, who can attach the repository before the work starts.
3. **A read that fails counts as private.** Whether each of the two repositories is private is read before the body is
   written. A failed read never shows that a name may be published.
4. **The callout comes off by the links.** A command that takes such a callout off once its blockers have closed reads
   the blockers from the links, and leaves the callout when they list none: a link that was never made, or that a login
   can't see, isn't a closed blocker.
5. The rest of ADR-0049's third decision and of ADR-0050's first holds: a blocker in a public repository is named, and
   so is any blocker when the dependent issue is private.

## Options considered

- Keep the callout as it is, and let the person who files the issue judge. Rejected: a command files most such issues,
  and a name that reached a public issue stays in its edit history.
- File the dependent issue in the private repository. Rejected: ADR-0057 has each issue filed in the repository whose
  files it changes.
- Leave the callout out. Rejected: ADR-0049 has it because a link alone is easy to miss, and an issue read by a person
  or an older command then looks ready.
- Say in the callout that the issue is blocked, and by what only in the link (chosen). The wait is as visible as any
  other, and only someone who can open the blocker learns what it is.

## Consequences

- A reader without access to the private repository sees that the issue waits, not on what.
- A blocker whose link fails leaves no trace of what it is in the issue, so the reply that names it, with the command
  that adds the link, is the only record until the link is made.
- An issue filed before this record keeps its text until someone edits it.

## References

- [ADR-0049](0049-an-issue-that-waits-on-other-work-is-filed-blocked-by-that-works-issue.md): An issue that waits on
  other work is filed blocked by that work's issue
- [ADR-0050](0050-an-issue-names-the-repositories-its-work-needs.md): An issue names the repositories its work needs
- ADR-0057, whose sixth decision says what crosses from a private epic to a public story
- The template's `workflow/templates/_dependent-issues.md` and `_follow-up-update.md`
- [NCodeGroup/project-template#2076](https://github.com/NCodeGroup/project-template/issues/2076)
