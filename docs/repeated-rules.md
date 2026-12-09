# repeated-rules.mjs

> Part of the [Project Template README](../README.md).

A project adds a rule of its own to its `AGENTS.md`, `.claude/rules/` or `.github/instructions/` when the template's rules leave its case open.

When two or more projects add the same rule, it belongs in the template, where every project gets it.

`tools/repeated-rules.mjs` finds those rules and proposes each one as a `feedback` issue here ([ADR-0902](../template/docs/decisions/project-template/0902-the-shipped-commands-improve-through-measured-changes-to-their-text.md)).

## Run It

The script runs on Node.js with no packages and `gh` signed in as you, so it reads only what you can read.

- Run `node tools/repeated-rules.mjs --repo NCodeGroup/<name> --repo NCodeGroup/<other>`, one `--repo` for each repository and at least two, to print the issues it would file.
- Add `--file` to file each one as a `feedback` issue of `NCodeGroup/project-template`.
- Add `--feedback-repo <owner/name>` to file them in another repository.

Its output names each repository it read, private ones too, so keep it on your machine: only the issues leave it.

## What It Reads

- **Since the last template update:** the newest commit on the default branch that changed `.copier-answers.yml`. Each file below is read at that commit and at the default branch's head.
- **Files:** `AGENTS.md`, and each `.md` file directly in `.claude/rules/` and `.github/instructions/` that the template doesn't render. A rule file the template renders is replaced at each update, so its lines are the template's.
- **Lines:** each line of the head's file that the update's file didn't hold and that states a rule. Front matter, fenced code, headings, HTML comments, table rows and lines of fewer than five words are left out.
- **Proposed already:** the `feedback` issues of the repository it files in, open and closed, that an owner, member or collaborator wrote, or the login `gh` is signed in as.

## What It Proposes

- **One rule:** lines that share at least 40% of their words, of three letters or more, stemmed and without the commonest words, and the lines linked to them through such pairs.
- **Two or more repositories:** a rule found in one repository proposes nothing.
- **Already in the template:** a line that shares 40% of its words with a line of the template's own `AGENTS.md`, `.claude/rules/` or `.github/instructions/` files is left out.
- **The template file:** `template/.github/instructions/<name>.instructions.md` for a rule from a rule file named `<name>`, which can be a new file.
- **A rule from `AGENTS.md`:** `template/.github/instructions/project-template.instructions.md.jinja`, since the template never updates a project's `AGENTS.md`.
- **Mixed files:** where the public repositories' lines point to different template files, the one most of them point to wins, and the general rules on a tie or when every repository is private. A private repository's files never pick the template file, so no issue holds their names.
- **The issue:** titled `<template file's name>: propose a rule <n> repositories added locally (<word>, <word>, ...)`, it names the template file and the public repositories, and quotes their lines. The words in brackets are up to six of four letters or more, without the commonest words, from the first public repository's line; a rule only private repositories added has none.
- **Private repositories:** a private repository is counted, never named or quoted, as [ADR-0057](../template/docs/decisions/project-template/0057-planning-is-private-and-execution-is-public.md) says.
- **No second issue:** a hidden marker holds a hash of each line, so a later run files no second issue for a line one already proposes.

## Limits

- A rule is a guess from the lines' words. Two lines that state one rule in very different words go unmatched, and two that share words can state different rules, so a person judges each issue.
- A line edited since the update counts as added, and so does a line moved from one file to another.
- A file in a subfolder of `.claude/rules/` or `.github/instructions/` isn't read. A rendered rule file that a project made its own with `project_owned_files` is still left out.
- A failed read stops the script with the reason: it never prints or files a partial result. A file that isn't UTF-8 text, and an answer with no login when it reads who `gh` is signed in as, are failed reads too.
- It changes nothing but the issues `--file` files. Writing a rule into the template is a plan's work.
