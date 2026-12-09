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
 * Nothing leaves the machine but what --file posts, and that holds the command's name, the summary, the counts and
 * the dates read alone: never a transcript's text, a path, a branch or a repository name. Claude Code calls the
 * transcript format internal, so an entry the script can't read, or a line that isn't UTF-8, stops it with the file
 * and line, rather than a guess. It needs Node.js alone, the release .node-version names, and gh signed in to
 * github.com only for --file: no packages.
 */
import { spawnSync } from 'node:child_process';
import { closeSync, fstatSync, openSync, readdirSync, readFileSync } from 'node:fs';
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

// Decodes a transcript's bytes, failing on bytes that aren't UTF-8 rather than replacing them.
const UTF8 = new TextDecoder('utf-8', { fatal: true });

/**
 * Decode a transcript's bytes as strict UTF-8, line by line, so a line that isn't UTF-8 stops the review at its line.
 * @param {Uint8Array} bytes The bytes of a <session>.jsonl file.
 * @param {string} file The file's name, for the message of a line that isn't UTF-8.
 * @returns {string} The text, with a last line that isn't UTF-8 yet, the line Claude Code is still writing, left empty.
 */
export function decodeTranscript(bytes, file) {
  const lines = [];
  let start = 0;
  for (;;) {
    const end = bytes.indexOf(0x0a, start);
    const last = end === -1;
    try {
      lines.push(UTF8.decode(bytes.subarray(start, last ? bytes.length : end)));
    } catch {
      if (!last) {
        throw new TranscriptError(`${file}:${lines.length + 1}: not UTF-8 text`);
      }
      lines.push('');
    }
    if (last) {
      return lines.join('\n');
    }
    start = end + 1;
  }
}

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

const capital = (text) => text.charAt(0).toUpperCase() + text.slice(1);
const times = (count, word) => `${count} ${word}${count === 1 ? '' : 's'}`;

/**
 * Format the report of the corrections counted.
 * @param {{ from: string, to: string, files: number, rows: ReturnType<typeof tally> }} report The window, the number
 *   of transcripts read and the rows `tally` returns.
 * @returns {string} The Markdown report, ending in a newline.
 */
export function formatReport({ from, to, files, rows }) {
  const runs = rows.reduce((sum, row) => sum + row.runs, 0);
  const lines = [
    '## Corrections in your Claude Code transcripts',
    '',
    `${times(files, 'transcript')} changed from ${from} to ${to}, holding ${times(runs, 'run')} of the shipped commands.`,
    '',
  ];
  if (rows.length === 0) {
    lines.push('- none');
  }
  for (const { command, runs: commandRuns, corrections, kinds } of rows) {
    const counted = corrections === 0 ? 'no corrections' : times(corrections, 'correction');
    lines.push(`- **${command}**: ${times(commandRuns, 'run')}, ${counted}`);
    for (const { key, count, runsWith } of kinds) {
      lines.push(`  - ${capital(summaryOf(key))}: ${times(count, 'time')} in ${times(runsWith, 'run')}`);
    }
  }
  return `${lines.join('\n')}\n`;
}

/**
 * The feedback issue for one kind of correction: its command, summary, counts and dates, never a transcript's word.
 * @param {ReturnType<typeof tally>[number]} row The command's row.
 * @param {ReturnType<typeof tally>[number]['kinds'][number]} kind The kind that came back.
 * @param {{ from: string, to: string }} window The dates the transcripts cover.
 * @returns {{ title: string, body: string }} The title, `<command>: <summary>`, and the body.
 */
export function issueFor(row, kind, { from, to }) {
  const summary = summaryOf(kind.key);
  const body = [
    `${capital(summary)}: \`tools/transcript-review.mjs\` counted ${times(kind.count, 'time')} in ${kind.runsWith} of ${times(row.runs, 'run')} of \`/${row.command}\` in one person's Claude Code transcripts, from ${from} to ${to}.`,
    '',
    "The summary is in the script's own words: the issue holds no transcript text, path or repository name, as ADR-0902 decision 11 says.",
    '',
  ].join('\n');
  return { title: `${row.command}: ${summary}`, body };
}

/**
 * The names of the shipped commands, read from the clone the script runs from.
 * @param {string} folder The folder of the command files, .claude/commands beside this script by default.
 * @returns {string[]} The file names without .md, sorted.
 */
export function shippedCommands(folder = join(dirname(fileURLToPath(import.meta.url)), '..', '.claude', 'commands')) {
  return readdirSync(folder)
    .filter((name) => name.endsWith('.md'))
    .map((name) => name.slice(0, -3))
    .sort();
}

/**
 * Read a transcript's bytes when it changed since a time, its date and its bytes from one open file, so the file can't
 * change between the check and the read.
 * @param {string} path The transcript's path.
 * @param {number} since The time, in milliseconds since the epoch, before which a transcript is left out.
 * @returns {Buffer | undefined} The bytes, or undefined when the transcript changed before since.
 */
function readRecent(path, since) {
  const fd = openSync(path, 'r');
  try {
    return fstatSync(fd).mtimeMs < since ? undefined : readFileSync(fd);
  } finally {
    closeSync(fd);
  }
}

const USAGE = 'Usage: node tools/transcript-review.mjs [--dir <folder>] [--days <n>] [--file] [--repo <owner/name>]';
// REPO, OWN_PEOPLE, whyFailed, GH_TIMEOUT_MS and runGh have twins in tools/feedback-digest.mjs,
// tools/command-scorecard.mjs, tools/outside-contributions.mjs and tools/kanban-board.mjs: change them together.
const REPO = /^[A-Za-z0-9][A-Za-z0-9-]*\/(?!\.\.?$)[A-Za-z0-9._][A-Za-z0-9._-]*$/;
const DAY_MS = 24 * 3600000;
const OWN_PEOPLE = ['OWNER', 'MEMBER', 'COLLABORATOR'];
const PAGE_SIZE = 100;
// A kind comes back when it shows in this many runs of its command, or more.
export const COMES_BACK = 2;
const whyFailed = (result) => (result.stderr ?? '').trim() || `gh exited with code ${result.code}`;

/**
 * Runs the review and returns the exit code.
 * @param {string[]} argv The arguments after the script's name.
 * @param {object} deps The stand-ins: gh and log, ask for --file, the home folder, the clock and the command list.
 * @returns {Promise<number>} 0 when it ran, 1 when it stopped.
 */
export async function main(argv, { gh, log, ask, home = homedir(), now = () => Date.now(), commands = shippedCommands }) {
  let values;
  try {
    ({ values } = parseArgs({
      args: argv,
      options: {
        dir: { type: 'string' },
        days: { type: 'string', default: '30' },
        file: { type: 'boolean', default: false },
        repo: { type: 'string', default: 'NCodeGroup/project-template' },
        help: { type: 'boolean', default: false },
      },
    }));
  } catch (error) {
    log(error.message);
    log(USAGE);
    return 1;
  }
  if (values.help) {
    log(USAGE);
    return 0;
  }
  const { days, repo } = values;
  if (!(/^\d+$/.test(days) && Number(days) >= 1 && Number(days) <= 3650) || !REPO.test(repo)) {
    log(USAGE);
    return 1;
  }
  if (values.file && ask === undefined) {
    log('--file asks before it files each issue, so run it in a terminal.');
    return 1;
  }
  const dir = values.dir ?? join(home, '.claude', 'projects');
  const since = now() - Number(days) * DAY_MS;
  let files = 0;
  const runs = [];
  let shipped;
  try {
    shipped = commands();
  } catch (error) {
    log(`Can't read the shipped commands in .claude/commands: ${error.message}`);
    return 1;
  }
  try {
    for (const folder of readdirSync(dir, { withFileTypes: true })) {
      if (!folder.isDirectory()) {
        continue;
      }
      const names = readdirSync(join(dir, folder.name)).filter((name) => name.endsWith('.jsonl')).sort();
      for (const name of names) {
        const path = join(dir, folder.name, name);
        const bytes = readRecent(path, since);
        if (bytes === undefined) {
          continue;
        }
        files += 1;
        runs.push(...findRuns(readTranscript(decodeTranscript(bytes, path), path), shipped));
      }
    }
  } catch (error) {
    if (error instanceof TranscriptError) {
      log(`Can't read ${error.message}: Claude Code's transcript format is internal, so the review stops rather than guess.`);
    } else {
      log(`Can't read the transcripts in ${dir}: ${error.message}`);
    }
    return 1;
  }
  const rows = tally(runs);
  const window = { from: new Date(since).toISOString().slice(0, 10), to: new Date(now()).toISOString().slice(0, 10) };
  log(formatReport({ ...window, files, rows }).trimEnd());
  if (!values.file) return 0;
  return fileIssues(rows, window, { gh, log, ask, repo });
}

/**
 * Offer each kind that came back as a feedback issue, and file or comment only what the person confirms.
 * @param {ReturnType<typeof tally>} rows The rows `tally` returns.
 * @param {{ from: string, to: string }} window The dates the transcripts cover.
 * @param {object} deps The stand-ins: gh, log and ask, and the repository to file in.
 * @returns {Promise<number>} 0 when nothing failed, 1 otherwise.
 */
export async function fileIssues(rows, window, { gh, log, ask, repo }) {
  const back = rows.flatMap((row) => row.kinds.filter((kind) => kind.runsWith >= COMES_BACK).map((kind) => issueFor(row, kind, window)));
  if (back.length === 0) {
    log(`No kind of correction came back in ${COMES_BACK} runs or more: nothing to file.`);
    return 0;
  }
  if (gh(['auth', 'status', '--hostname', 'github.com']).code !== 0) {
    log("gh isn't signed in to github.com: run gh auth login.");
    return 1;
  }
  const who = gh(['api', 'user', '--jq', '.login']);
  if (who.code !== 0) {
    log(`Couldn't read the login gh is signed in with: ${whyFailed(who)}. Nothing was filed.`);
    return 1;
  }
  const login = who.stdout.trim();
  const open = [];
  for (let page = 1; ; page += 1) {
    const read = gh(['api', `repos/${repo}/issues?labels=feedback&state=open&per_page=${PAGE_SIZE}&page=${page}`]);
    let items;
    if (read.code === 0) {
      try {
        items = JSON.parse(read.stdout);
      } catch {
        items = undefined;
      }
    }
    if (read.code !== 0 || !Array.isArray(items)) {
      const reason = read.code !== 0 ? whyFailed(read) : 'the answer is not a list';
      log(`Couldn't read ${repo}'s open feedback issues: ${reason}. Nothing was filed.`);
      return 1;
    }
    open.push(...items.filter((item) => !item.pull_request && (OWN_PEOPLE.includes(item.author_association) || item.user?.login === login)));
    if (items.length < PAGE_SIZE) break;
  }
  let failed = 0;
  for (const issue of back) {
    const known = open.find((item) => item.title === issue.title);
    log(`\n${issue.title}\n\n${issue.body.trimEnd()}`);
    const yes = await ask(known ? `Comment on ${repo}#${known.number}, which has this title? [y/N] ` : `File this as a feedback issue in ${repo}? [y/N] `);
    if (!yes) continue;
    const posted = known
      ? gh(['api', `repos/${repo}/issues/${known.number}/comments`, '--input', '-'], JSON.stringify({ body: issue.body }))
      : gh(['api', `repos/${repo}/issues`, '--input', '-'], JSON.stringify({ title: issue.title, body: issue.body, labels: ['feedback'], type: 'Task' }));
    if (posted.code !== 0) {
      failed += 1;
      log(`Couldn't ${known ? 'comment' : 'file'} "${issue.title}": ${whyFailed(posted)}`);
      continue;
    }
    let url;
    try {
      url = JSON.parse(posted.stdout)?.html_url;
    } catch {
      url = undefined;
    }
    log(`${known ? 'Commented' : 'Filed'}: ${url ?? issue.title}`);
  }
  return failed === 0 ? 0 : 1;
}

/**
 * Ask a question on the terminal.
 * It opens a readline interface on the standard input and output, returns whether the trimmed, lowercased answer is
 * y or yes, and closes the interface in a finally.
 * @param {string} question The question to ask.
 * @returns {Promise<boolean>} Whether the person said yes.
 */
async function askTerminal(question) {
  const rl = createInterface({ input: process.stdin, output: process.stdout });
  try {
    const answer = (await rl.question(question)).trim().toLowerCase();
    return answer === 'y' || answer === 'yes';
  } finally {
    rl.close();
  }
}

// How long one gh call may take before it is stopped and fails.
const GH_TIMEOUT_MS = 120000;

/**
 * Runs gh with the argument array through spawn (spawnSync, or a stand-in in the tests), with input on its standard
 * input, and returns { code, stdout, stderr }. A call that can't start, times out or is stopped by a signal fails.
 */
export function runGh(args, input, spawn = spawnSync) {
  const result = spawn('gh', args, { encoding: 'utf8', input, timeout: GH_TIMEOUT_MS, maxBuffer: 64 * 1024 * 1024 });
  const stdout = result.stdout ?? '';
  if (result.error?.code === 'ETIMEDOUT') return { code: 1, stdout, stderr: `gh timed out after ${GH_TIMEOUT_MS / 1000} s` };
  if (result.error) return { code: 1, stdout, stderr: result.error.message };
  if (result.signal) return { code: 1, stdout, stderr: `gh was stopped by ${result.signal}` };
  return { code: result.status ?? 1, stdout, stderr: result.stderr ?? '' };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2), {
    gh: (args, input) => runGh(args, input),
    log: (line) => console.log(line),
    ask: process.stdin.isTTY ? askTerminal : undefined,
  });
}
