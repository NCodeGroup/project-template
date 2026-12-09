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
