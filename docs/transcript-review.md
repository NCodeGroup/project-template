# transcript-review.mjs

> Part of the [Project Template README](../README.md).

A person corrects a command's run as it goes: they interrupt it, deny a tool call or type a message that sets it right. Those corrections never become `feedback` issues on their own ([ADR-0092](../template/docs/decisions/project-template/0092-every-command-files-the-problems-and-lessons-of-its-run-as-issues.md)).

`tools/transcript-review.mjs` counts them in your own Claude Code transcripts, on your own machine, by command, and can file the kinds that come back as `feedback` issues ([ADR-0902](../template/docs/decisions/project-template/0902-the-shipped-commands-improve-through-measured-changes-to-their-text.md) decision 11).

## Run It

The script runs on Node.js with no packages, from a clone of the template, and only when you run it.

- Run `node tools/transcript-review.mjs` to print the report of the last 30 days.
- Add `--days <n>` for another window, up to 3650 days. Claude Code deletes old transcripts as its `cleanupPeriodDays` setting says, so a longer window finds only the transcripts it kept.
- Add `--dir <folder>` to read the transcripts in another folder than `~/.claude/projects`.
- Add `--file` to offer each kind of correction that came back as a `feedback` issue in `NCodeGroup/project-template`, or in the repository `--repo <owner/name>` names. It needs `gh` signed in and a terminal: it shows each issue's title and text, and files it only when you answer `y`.

## What It Reads

- **Transcripts:** each `<project>/<session>.jsonl` in the folder that changed in the window. A subagent's entries are left out.
- **Runs:** a run starts where you run a shipped command, one of `.claude/commands/` in this clone, and lasts until the next command you type in that session.
- **Corrections:** in each run, each interrupt, each tool call you denied, and each message you typed that isn't a short approval such as `yes` or `go ahead`.

## What It Reports

The report is Markdown, printed on your machine alone.

- **By command:** each shipped command you ran, the one with the most corrections first, with its runs and its corrections.
- **By kind:** under each command, each kind of correction with a one-line summary in the script's own words, how many times it came and in how many runs.

A message's kind is a guess from its words: one that says not to do something, one that says a result is wrong, one that points to another way, or another correction.

## What It Never Sends

- Nothing leaves your machine unless you run it with `--file` and answer `y`.
- An issue `--file` files holds the command's name, the kind's summary, its counts and the dates of the window it read, in a fixed sentence: never a transcript's text, a path, a branch or a repository name.
- A kind comes back when it shows in two runs of its command or more; `--file` offers no other.
- When an open `feedback` issue that the project's own people filed has the same title, `--file` offers a comment on it instead, as ADR-0092 decision 4 says.

## Limits

- Claude Code calls its transcript format internal. An entry the script can't read, or a line that isn't UTF-8, stops it with the file and line, rather than a guess, and it prints no report. A last line Claude Code is still writing is skipped.
- A denied tool call is one whose result starts with the text Claude Code writes when you deny it. A tool other than Claude Code's own, such as an MCP server's, counts as another tool, so its name never reaches an issue.
- A failed read of the open `feedback` issues stops `--file` before it files anything.
- It reads Claude Code's transcripts alone, never Copilot's, and isn't meant for a cloud session.
