#!/usr/bin/env node
/**
 * Count the corrections a person made during runs of the template's shipped commands, in their own Claude Code
 * transcripts, on their own machine (ADR-0902 decision 11), so the corrections that never become issues show.
 *
 *     node tools/transcript-review.mjs [--dir <folder>] [--days <n>] [--file] [--repo <owner/name>]
 *
 * It reads each <project>/<session>.jsonl under --dir, ~/.claude/projects by default, changed in the last --days days
 * (30 by default). A run starts at an entry that runs a shipped command, one of .claude/commands/*.md, and lasts until
 * the next command typed in that session. In each run it counts the interrupts, the denied tool calls and the person's
 * typed messages that correct the run, leaving out short approvals such as "yes". It prints a report by command, each
 * kind of correction with a one-line summary in the script's own words. With --file, it offers each kind that came
 * back in two runs or more as a feedback issue in --repo, NCodeGroup/project-template by default, filing it only
 * once the person says yes, or commenting on the open feedback issue of the same title (ADR-0092 decision 4).
 *
 * Nothing leaves the machine but what --file posts, and that holds the summary and the counts alone: never a
 * transcript's text, a path, a branch or a repository name. Claude Code calls the transcript format internal, so an
 * entry the script can't read stops it with the file and line, rather than a guess. It needs Node.js alone, the
 * release .node-version names, and gh signed in to github.com only for --file: no packages.
 */
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import process from 'node:process';
import { createInterface } from 'node:readline/promises';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

// The kinds of correction a run can hold; a denial's key adds its tool, a message's its category.
export const INTERRUPT = 'interrupt';
export const DENIED = 'denied';
export const CORRECTION = 'correction';
// Claude Code's own tools, named in a summary; any other tool, such as an MCP server's, counts as other.
const BUILT_IN_TOOLS = new Set([
  'Agent', 'Bash', 'BashOutput', 'Edit', 'ExitPlanMode', 'Glob', 'Grep', 'KillShell', 'MultiEdit', 'NotebookEdit',
  'PowerShell', 'Read', 'Skill', 'Task', 'TodoWrite', 'WebFetch', 'WebSearch', 'Write',
]);
// The start of the text Claude Code puts in a tool's result when the person denies the call.
const DENIAL = "The user doesn't want to proceed with this tool use";
const INTERRUPTED = '[Request interrupted by user';
// Typed messages that only approve, compared lowercased without the trailing punctuation: never a correction.
const APPROVALS = new Set([
  'approved', 'continue', 'do it', 'done', 'go', 'go ahead', 'go on', 'lgtm', 'next', 'ok', 'okay', 'proceed', 'sure',
  'thank you', 'thanks', 'y', 'yes', 'yes all', 'yes please', 'yes, all',
]);
// A typed message's category, the first whose pattern matches its lowercased text, and its summary.
const CATEGORIES = [
  ['not-wanted', /\b(?:don'?t|do not|never|stop|shouldn'?t|should not)\b/, 'people tell its runs not to do something'],
  ['wrong', /\b(?:wrong|incorrect|mistake|broken|broke|failed|fails)\b/, 'people tell its runs a result is wrong'],
  ['redirect', /\b(?:instead|rather|use|try)\b/, 'people point its runs to another way'],
  ['other', /[\s\S]/, 'people correct its runs in a message'],
];

/** An entry in a transcript that the script can't read. */
export class TranscriptError extends Error {}

/**
 * Read a transcript's text into its entries.
 * @param {string} text The text of a <session>.jsonl file.
 * @param {string} file The file's name, for the message of an entry that can't be read.
 * @returns {{ line: number, entry: any }[]} Each entry with its 1-based line number.
 */
export function readTranscript(text, file) {
  const lines = text.split('\n');
  const entries = [];
  for (let index = 0; index < lines.length; index += 1) {
    const raw = lines[index].replace(/\r$/, '');
    if (raw.trim() === '') {
      continue;
    }
    const line = index + 1;
    let entry;
    try {
      entry = JSON.parse(raw);
    } catch {
      if (index === lines.length - 1) {
        continue;
      }
      throw new TranscriptError(`${file}:${line}: not a JSON entry`);
    }
    if (entry === null || typeof entry !== 'object' || Array.isArray(entry)) {
      throw new TranscriptError(`${file}:${line}: not a JSON object`);
    }
    if (
      (entry.type === 'user' || entry.type === 'assistant') &&
      typeof entry.message?.content !== 'string' &&
      !Array.isArray(entry.message?.content)
    ) {
      throw new TranscriptError(`${file}:${line}: the ${entry.type} entry has no readable message`);
    }
    entries.push({ line, entry });
  }
  return entries;
}

/**
 * The text of a message's content.
 * @param {string | any[]} content A message's content: a string or a list of blocks.
 * @returns {string} The string itself, or the text blocks joined with a newline.
 */
export function textOf(content) {
  if (typeof content === 'string') {
    return content;
  }
  return content
    .filter((block) => block?.type === 'text' && typeof block.text === 'string')
    .map((block) => block.text)
    .join('\n');
}

/**
 * The command a user entry's text runs.
 * @param {string | undefined} text A user entry's text.
 * @returns {string | undefined} The command's name without a namespace, or undefined when the text runs none.
 */
export function commandOf(text) {
  const match = /<command-name>\/?([A-Za-z0-9:_.-]+)<\/command-name>/.exec(text ?? '');
  return match ? match[1].split(':').at(-1) : undefined;
}

/**
 * The category of a typed message, a guess from its words that never leaves the machine.
 * @param {string | undefined} text A user's typed message.
 * @returns {string | undefined} The category's name, or undefined for an empty message or a short approval.
 */
export function classifyMessage(text) {
  const plain = (text ?? '').trim().toLowerCase().replace(/[.!\s]+$/, '');
  if (plain === '' || APPROVALS.has(plain)) {
    return undefined;
  }
  return CATEGORIES.find(([, pattern]) => pattern.test(plain))[0];
}

/**
 * Find the runs of shipped commands in a transcript and the corrections in each.
 * @param {{ line: number, entry: any }[]} entries The entries `readTranscript` returns.
 * @param {string[]} commands The names of the shipped commands.
 * @returns {{ command: string, keys: string[] }[]} One item per run, a key for each correction in order.
 */
export function findRuns(entries, commands) {
  const shipped = new Set(commands);
  const toolNames = new Map();
  const runs = [];
  let current;
  for (const { entry } of entries) {
    if (entry.isSidechain === true || (entry.type !== 'user' && entry.type !== 'assistant')) {
      continue;
    }
    const content = entry.message.content;
    if (entry.type === 'assistant') {
      if (Array.isArray(content)) {
        for (const block of content) {
          if (block?.type === 'tool_use') {
            toolNames.set(block.id, block.name);
          }
        }
      }
      continue;
    }
    const text = textOf(content);
    const command = commandOf(text);
    if (command !== undefined) {
      current = { command, keys: [] };
      if (shipped.has(command)) {
        runs.push(current);
      }
      continue;
    }
    if (current === undefined || entry.isMeta === true || entry.isCompactSummary === true) {
      continue;
    }
    let interrupted = false;
    let hasResult = false;
    if (Array.isArray(content)) {
      for (const block of content) {
        if (block?.type !== 'tool_result') {
          continue;
        }
        hasResult = true;
        let resultText = '';
        if (typeof block.content === 'string') {
          resultText = block.content;
        } else if (Array.isArray(block.content)) {
          resultText = textOf(block.content);
        }
        if (resultText.startsWith(INTERRUPTED)) {
          interrupted = true;
        }
        if (block.is_error === true && resultText.startsWith(DENIAL)) {
          const name = toolNames.get(block.tool_use_id);
          current.keys.push(`${DENIED}:${BUILT_IN_TOOLS.has(name) ? name : 'other'}`);
        }
      }
    }
    if (text.trimStart().startsWith(INTERRUPTED)) {
      interrupted = true;
    }
    if (interrupted) {
      current.keys.push(INTERRUPT);
    }
    if (interrupted || hasResult || text.trimStart().startsWith('<')) {
      continue;
    }
    const category = classifyMessage(text);
    if (category !== undefined) {
      current.keys.push(`${CORRECTION}:${category}`);
    }
  }
  return runs;
}

/**
 * Count the corrections of each command by kind.
 * @param {{ command: string, keys: string[] }[]} runs The runs `findRuns` returns.
 * @returns {{ command: string, runs: number, corrections: number,
 *   kinds: { key: string, count: number, runsWith: number }[] }[]} One row per command, the most corrected first.
 */
export function tally(runs) {
  const byCommand = new Map();
  for (const run of runs) {
    if (!byCommand.has(run.command)) {
      byCommand.set(run.command, { command: run.command, runs: 0, corrections: 0, kinds: new Map() });
    }
    const row = byCommand.get(run.command);
    row.runs += 1;
    row.corrections += run.keys.length;
    for (const key of run.keys) {
      if (!row.kinds.has(key)) {
        row.kinds.set(key, { key, count: 0, runsWith: 0, last: undefined });
      }
      const kind = row.kinds.get(key);
      kind.count += 1;
      if (kind.last !== run) {
        kind.runsWith += 1;
        kind.last = run;
      }
    }
  }
  return [...byCommand.values()]
    .map((row) => ({
      ...row,
      kinds: [...row.kinds.values()]
        .map(({ key, count, runsWith }) => ({ key, count, runsWith }))
        .sort((a, b) => b.count - a.count || a.key.localeCompare(b.key)),
    }))
    .sort((a, b) => b.corrections - a.corrections || a.command.localeCompare(b.command));
}

/**
 * The one-line summary of a kind of correction, in the script's own words.
 * @param {string} key A kind's key: interrupt, denied:<tool> or correction:<category>.
 * @returns {string} The summary, which names no word of the person's.
 */
export function summaryOf(key) {
  if (key === INTERRUPT) {
    return 'people interrupt its runs';
  }
  if (key === `${DENIED}:other`) {
    return 'people deny its calls to other tools';
  }
  if (key.startsWith(`${DENIED}:`)) {
    return `people deny its ${key.slice(DENIED.length + 1)} calls`;
  }
  const category = CATEGORIES.find(([name]) => `${CORRECTION}:${name}` === key);
  return category ? category[2] : 'people correct its runs';
}
