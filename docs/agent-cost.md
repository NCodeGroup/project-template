# agent-cost.mjs

> Part of the [Project Template README](../README.md).

`tools/agent-cost.mjs` reports what your agents' runs cost, from the records Copilot and Claude Code keep on your own machine.

Run it before and after a change to a role's model or effort, or to which stages run in subagents, to see what the change did ([ADR-0947](../template/docs/decisions/project-template/0947-coordinators-stay-thin-stages-run-in-fresh-contexts-and-code-does-the-mechanics-and-the-waiting.md) decision 9).

## Run It

The script runs on Node.js with no packages, from a clone of the template, and only when you run it.

- Run `node tools/agent-cost.mjs` to print the report of the last 30 days.
- Add `--days <n>` for another window, up to 3650 days. Claude Code deletes old transcripts as its `cleanupPeriodDays` setting says.
- Add `--repo <owner>/<name>` to count one repository's sessions.
- Add `--copilot <store>` or `--claude <folder>` to read another session store than `~/.copilot/session-store.db`, or another folder than `~/.claude/projects`.

It exits 0 when it read a store, 1 when it could read neither and 2 for an argument it doesn't take.

## What It Reports

The report is Markdown, printed on your machine alone, with a section for each tool.

- **Credits:** Copilot's records carry each call's cost, so its figures are in credits. Claude Code's transcripts carry tokens alone, so its figures are tokens, with no price.
- **Context of a call:** the tokens a call read, new and cached, on average and at most.
- **Expired cache written again:** the calls whose cache writes pass half of what they read, though an earlier call of the same session or subagent came before, with the idle gap before them. A long gap means the run waited until its cache expired.
- **By model, by session or subagent, by command:** the sessions, the calls, the cost and the tokens of each. A session's command is the one its first message runs, and its subagents count under it.
- **By landed plan:** the sessions that started with `/ship-plan`, `/run-issues` or `/run-issues-all-in` and an issue number, under the first number each names. The records don't say whether the pull request merged, so check it before you count a plan as landed.

## Cite It in a Plan

A plan that changes cost gives the figures as evidence under its Decisions: the command with its `--days` and `--repo`, the date you ran it, and the lines that show the change, such as the credits of a command before it. Compare windows of the same length, and compare Copilot with Copilot: credits and tokens don't add up.

## What It Never Does

- It opens the records read-only, writes no file and sends nothing.
- It prints command names, model names, issue numbers and figures, never a message's text.

## Limits

- Both tools call their records internal. A store the script can't open or read is reported as `Unread, so not zero`, and the other tool's section still prints.
- A transcript line that is no JSON entry is left out of the figures and counted. A last line Claude Code is still writing is skipped.
- A call of either tool whose time can't be read may lie in the window or outside it, so it is left out of the figures and counted.
- `--repo` keeps a Claude Code call when a folder of the path it ran in has the repository's name, since a transcript names no repository. A Copilot session that names no repository is left out.
- It reads the machine's own records: a cloud session's aren't there.
