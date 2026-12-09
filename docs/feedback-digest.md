# feedback-digest.mjs

> Part of the [Project Template README](../README.md).

Each run of a workflow command files the problems it met with the template as `feedback` issues ([ADR-0092](../template/docs/decisions/project-template/0092-every-command-files-the-problems-and-lessons-of-its-run-as-issues.md)).

Read one by one, a cause that keeps coming back, or a fix that didn't hold, is easy to miss.

`tools/feedback-digest.mjs` groups them, so those patterns show ([ADR-0902](../template/docs/decisions/project-template/0902-the-shipped-commands-improve-through-measured-changes-to-their-text.md)).

## Run It

The script runs on Node.js with no packages and `gh` signed in.

- Run `node tools/feedback-digest.mjs --repo NCodeGroup/project-template` to print the digest of the last 180 days.
- Add `--days <n>` for another window, up to 3650 days.
- Add `--comment <issue number>` to post the digest as a comment on that issue of the same repository, such as the epic it serves.

## What It Reads

- **Issues:** the issues labelled `feedback` that were opened in the window, open and closed, pull requests aside.
- **Authors:** only the issues an owner, member or collaborator wrote, or the login `gh` is signed in as; when that login can't be read, only the first.
- **Releases:** every release, drafts aside, to find the one that shipped each fix.

## What It Reports

The digest is Markdown, in this order.

- **Fixes that didn't hold:** each issue opened after the release that shipped the fix for an earlier issue of the same likely cause. That release is the first one published once the earlier issue was closed as completed.
- **Likely duplicates:** each pair of issues of one cause whose titles' problem words mostly match.
- **By command:** each command or file the titles name before their first `: `, the one with the most issues first, with its issues by likely cause and a link to each. An issue that names two commands is listed under both.

## Limits

- A likely cause is a guess from the titles' words. Two issues share one when at least 30% of the words of four letters or more in their problem parts match, and so do issues linked through such pairs. Likely duplicates match at least 50%.
- An issue closed as done once its fix had already shipped dates that fix to a later release, so a recurrence between the two can go unflagged.
- A failed read of the issues or the releases stops the script with the reason: it never prints a partial digest.
- It changes nothing but the comment `--comment` posts. Fixing the issues it groups is a plan's work.
