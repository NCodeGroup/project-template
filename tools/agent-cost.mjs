#!/usr/bin/env node
/**
 * Report what the agents' runs of a time window cost, from the local records of the person who runs it (ADR-0947
 * decision 9), so a plan that changes a role's model or effort can show what the change did.
 *
 *     node tools/agent-cost.mjs [--days <n>] [--repo <owner/name>] [--copilot <store>] [--claude <folder>]
 *
 * It reads Copilot's session store, ~/.copilot/session-store.db, whose calls carry their cost in credits, and Claude
 * Code's transcripts under ~/.claude/projects, whose calls carry tokens alone, so it gives those no price. For the last
 * --days days (30 by default), and one repository with --repo, it prints each tool's calls by model, by session or
 * subagent, by command and by the plan a session names, the share spent writing an expired cache again, and the context
 * size of a call.
 *
 * It opens both read-only, writes nothing but its output and sends nothing. The output holds command names, model
 * names, issue numbers and figures, never a message's text or a path in a transcript. A store it can't open is
 * reported as unread, never as zero. A transcript line it can't read, and a call whose time it can't read, are counted
 * and left out. It needs Node.js alone, the release .node-version names.
 */
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { basename, join, resolve, sep } from 'node:path';
import process from 'node:process';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const USAGE = 'Usage: node tools/agent-cost.mjs [--days <n>] [--repo <owner/name>] [--copilot <store>] [--claude <folder>]';
const MAX_DAYS = 3650;
const DAY_MS = 86_400_000;
// How many of the store's calls one query reads.
export const PAGE_SIZE = 5000;
const NANO = 1e9;
const NO_COMMAND = '(no command)';
// The commands that land a plan, so a session that starts with one names the plan it landed.
const LANDING_COMMANDS = new Set(['ship-plan', 'run-issues', 'run-issues-all-in']);
// Commands that only set a session up, which aren't its first message.
const SETUP_COMMANDS = new Set(['clear', 'compact', 'config', 'effort', 'fast', 'login', 'model', 'resume']);

/**
 * One call to a model. `context` is everything the model read: new input, cache reads and cache writes.
 * @typedef {{ session: string, thread: string, subagent: boolean, model: string, at: number, context: number,
 *   cacheRead: number, cacheWrite: number, output: number, credits: number | undefined, command: string,
 *   plan: string | undefined }} Call
 */

/**
 * The command a session's first message runs, and the plan it names.
 * @param {string | undefined} text The message.
 * @returns {{ command: string, plan: string | undefined }} The command without its slash, and, for a command that lands
 *   a plan, the first issue number after it, which is the plan's issue.
 */
export function readFirstMessage(text) {
  const plain = (text ?? '').trim();
  const tagged = /<command-name>\/?([A-Za-z0-9:_.-]+)<\/command-name>/.exec(plain);
  const typed = /^\/([A-Za-z0-9][A-Za-z0-9:_.-]*)(?=\s|$)([\s\S]*)/.exec(plain);
  if (!tagged && !typed) {
    return { command: NO_COMMAND, plan: undefined };
  }
  const command = (tagged ?? typed)[1].split(':').at(-1);
  const args = tagged ? (/<command-args>([\s\S]*?)<\/command-args>/.exec(plain)?.[1] ?? '') : typed[2];
  const issue = LANDING_COMMANDS.has(command) ? /(?:^|\s)#?(\d+)(?=[\s,]|$)/.exec(args)?.[1] : undefined;
  return { command, plan: issue && `#${issue}` };
}

/** A record's time in milliseconds. SQLite's own datetime('now') has no zone and is UTC. */
function timeOf(value) {
  const text = String(value ?? '');
  return Date.parse(/^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d$/.test(text) ? `${text.replace(' ', 'T')}Z` : text);
}

/** Whether a call's time could be read. One without a time is in no window. */
const hasTime = (call) => !Number.isNaN(call.at);

/**
 * Read the calls of Copilot's session store.
 * @param {string} path The store.
 * @param {{ repo?: string, pageSize?: number }} [options] The repository to keep, as owner/name, and a page's size.
 * @returns {Call[]} Every call the store holds, in order.
 */
export function readCopilot(path, { repo, pageSize = PAGE_SIZE } = {}) {
  // Without this, a missing file's error would name no reason a person can act on.
  statSync(path);
  const store = new DatabaseSync(path, { readOnly: true });
  try {
    const sessions = new Map();
    const rows = store.prepare('SELECT s.id, s.repository, t.user_message FROM sessions s LEFT JOIN turns t ON t.session_id = s.id AND t.turn_index = 0').all();
    for (const row of rows) {
      sessions.set(row.id, { repository: row.repository ?? '', ...readFirstMessage(row.user_message) });
    }
    const page = store.prepare(
      'SELECT id, session_id, agent_id, model, input_tokens, output_tokens, cache_read_tokens, cache_write_tokens, ' +
        'total_nano_aiu, created_at FROM assistant_usage_events WHERE id > ? ORDER BY id LIMIT ?',
    );
    const calls = [];
    let last = -1;
    for (;;) {
      const events = page.all(last, pageSize);
      for (const event of events) {
        last = event.id;
        const session = sessions.get(event.session_id) ?? { repository: '', command: NO_COMMAND, plan: undefined };
        if (repo && session.repository.toLowerCase() !== repo.toLowerCase()) {
          continue;
        }
        calls.push({
          session: event.session_id,
          thread: `${event.session_id}/${event.agent_id ?? ''}`,
          subagent: event.agent_id !== null,
          model: event.model,
          at: timeOf(event.created_at),
          // Copilot's input holds the cached tokens already.
          context: event.input_tokens ?? 0,
          cacheRead: event.cache_read_tokens ?? 0,
          cacheWrite: event.cache_write_tokens ?? 0,
          output: event.output_tokens ?? 0,
          credits: event.total_nano_aiu === null ? undefined : event.total_nano_aiu / NANO,
          command: session.command,
          plan: session.plan,
        });
      }
      if (events.length < pageSize) {
        return calls;
      }
    }
  } finally {
    store.close();
  }
}

/** The text of a user entry a person or a command typed, or undefined for any other entry. */
function typedText(entry) {
  if (entry.type !== 'user' || entry.isMeta === true || entry.isSidechain === true) {
    return undefined;
  }
  const content = entry.message?.content;
  const text = Array.isArray(content) ? content.filter((block) => block?.type === 'text').map((block) => block.text).join('\n') : content;
  return typeof text === 'string' && text.trim() !== '' && !text.startsWith('<local-command-') ? text : undefined;
}

/**
 * Read the calls of Claude Code's transcripts: each <project>/<session>.jsonl, and each subagent's in
 * <project>/<session>/subagents.
 * @param {string} folder The projects folder.
 * @param {{ repo?: string, since?: number }} [options] The repository to keep, as owner/name, whose name is a folder of
 *   the path a call ran in, and the time a file must have changed after.
 * @returns {{ calls: Call[], unread: string[] }} The calls, and each line that couldn't be read as <file>:<line>.
 */
export function readClaude(folder, { repo, since = 0 } = {}) {
  const name = repo?.split('/')[1].toLowerCase();
  const files = readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.jsonl')).sort();
  const first = new Map();
  const unread = [];
  // Claude Code writes a message as several lines, each with the usage so far, and copies it into a resumed session.
  const messages = new Map();
  for (const file of files) {
    const path = join(folder, file);
    if (statSync(path).mtimeMs < since) {
      continue;
    }
    const parts = file.split(sep);
    const nested = parts.length > 2;
    const session = nested ? parts[1] : basename(file, '.jsonl');
    const lines = readFileSync(path, 'utf8').split('\n');
    for (const [index, line] of lines.entries()) {
      if (line.trim() === '') {
        continue;
      }
      let entry;
      try {
        entry = JSON.parse(line);
      } catch {
        // The last line may be one Claude Code is still writing.
        if (index < lines.length - 1) {
          unread.push(`${file}:${index + 1}`);
        }
        continue;
      }
      if (entry === null || typeof entry !== 'object') {
        unread.push(`${file}:${index + 1}`);
        continue;
      }
      if (!nested && !first.has(session)) {
        const text = typedText(entry);
        const message = text === undefined ? undefined : readFirstMessage(text);
        if (message && !SETUP_COMMANDS.has(message.command)) {
          first.set(session, message);
        }
      }
      const usage = entry.message?.usage;
      if (entry.type !== 'assistant' || !usage || entry.message.model === '<synthetic>') {
        continue;
      }
      if (name && !String(entry.cwd ?? '').toLowerCase().split(/[\\/]/).includes(name)) {
        continue;
      }
      const cacheRead = usage.cache_read_input_tokens ?? 0;
      const cacheWrite = usage.cache_creation_input_tokens ?? 0;
      const agent = entry.agentId ?? (nested ? basename(file, '.jsonl') : '');
      const id = entry.message.id ?? `${file}:${index}`;
      messages.set(id, {
        session,
        thread: `${session}/${agent}`,
        subagent: nested || entry.isSidechain === true,
        model: entry.message.model ?? '(unknown)',
        at: messages.get(id)?.at ?? timeOf(entry.timestamp),
        context: (usage.input_tokens ?? 0) + cacheRead + cacheWrite,
        cacheRead,
        cacheWrite,
        output: usage.output_tokens ?? 0,
        credits: undefined,
      });
    }
  }
  const calls = [...messages.values()].map((call) => ({ ...call, ...(first.get(call.session) ?? { command: NO_COMMAND, plan: undefined }) }));
  return { calls, unread };
}

/** The sum of a field over calls, a missing value left out. */
const sum = (calls, field) => calls.reduce((total, call) => total + (call[field] ?? 0), 0);

/** What calls cost: their credits where the records carry a price, else the tokens they read and wrote. */
const weigh = (calls, priced) => (priced ? sum(calls, 'credits') : sum(calls, 'context') + sum(calls, 'output'));

/**
 * Find the calls that wrote an expired cache again: the cache writes pass half of what the call read, and an earlier
 * call of the same session or subagent had written one. The first call of each always writes its cache, so it is none.
 * @param {Call[]} calls The calls of the records, those before the window included, so its first call has its gap.
 * @returns {Map<Call, number>} Each such call with the idle time before it, in milliseconds.
 */
export function findRewrites(calls) {
  const last = new Map();
  const rewrites = new Map();
  // A call without a time has no place in the order, and no gap can be measured from it.
  for (const call of calls.filter(hasTime).sort((a, b) => a.at - b.at)) {
    const previous = last.get(call.thread);
    if (previous !== undefined && call.cacheWrite > call.context / 2) {
      rewrites.set(call, call.at - previous);
    }
    last.set(call.thread, call.at);
  }
  return rewrites;
}

const whole = (value) => Math.round(value).toLocaleString('en-US');
const count = (value, noun) => `${whole(value)} ${noun}${value === 1 ? '' : 's'}`;
const credit = (value) => value.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const percent = (part, all) => (all ? `${((100 * part) / all).toFixed(1)}%` : '0.0%');
const minutes = (ms) => `${(ms / 60_000).toFixed(1)} min`;

/** A table of the calls by the key `keyOf` gives, the costliest first, a call without a key left out. */
function table(title, head, calls, keyOf, priced) {
  const groups = new Map();
  for (const call of calls) {
    const key = keyOf(call);
    if (key !== undefined) {
      if (groups.has(key)) {
        groups.get(key).push(call);
      } else {
        groups.set(key, [call]);
      }
    }
  }
  const rows = [...groups].sort((a, b) => weigh(b[1], priced) - weigh(a[1], priced) || (a[0] < b[0] ? -1 : 1));
  if (!rows.length) {
    return ['', `### ${title}`, '', 'None.'];
  }
  return [
    '', `### ${title}`, '',
    `| ${head} | Sessions | Calls |${priced ? ' Credits | Share |' : ''} Read | Cache read | Cache written | Output |`,
    `| --- | ---: | ---: |${priced ? ' ---: | ---: |' : ''} ---: | ---: | ---: | ---: |`,
    ...rows.map(([key, group]) => {
      const cost = priced ? ` ${credit(weigh(group, priced))} | ${percent(weigh(group, priced), weigh(calls, priced))} |` : '';
      const tokens = ['context', 'cacheRead', 'cacheWrite', 'output'].map((field) => whole(sum(group, field))).join(' | ');
      return `| ${key} | ${new Set(group.map((call) => call.session)).size} | ${whole(group.length)} |${cost} ${tokens} |`;
    }),
  ];
}

/**
 * Report one tool's calls.
 * @param {string} tool The tool's name.
 * @param {Call[]} all Every call read.
 * @param {number} since The window's start.
 * @param {boolean} priced Whether the records carry a cost.
 * @returns {string[]} The report's lines.
 */
export function report(tool, all, since, priced) {
  const calls = all.filter((call) => call.at >= since);
  const lines = ['', `## ${tool}`, ''];
  if (!calls.length) {
    return [...lines, 'No call in this window.'];
  }
  const unit = priced ? 'credits' : 'tokens';
  const show = priced ? credit : whole;
  const rewrites = findRewrites(all);
  const again = calls.filter((call) => rewrites.has(call));
  const gaps = again.map((call) => rewrites.get(call)).sort((a, b) => a - b);
  lines.push(`- Calls: ${whole(calls.length)} in ${count(new Set(calls.map((call) => call.session)).size, 'session')}, ${show(weigh(calls, priced))} ${unit}`);
  const free = priced ? calls.filter((call) => call.credits === undefined).length : 0;
  if (free) {
    lines.push(`- Calls whose record holds no cost, which the credits leave out: ${whole(free)}`);
  }
  lines.push(
    `- Context of a call: ${whole(sum(calls, 'context') / calls.length)} tokens on average, ${whole(calls.reduce((most, call) => Math.max(most, call.context), 0))} at most`,
    `- Expired cache written again: ${count(again.length, 'call')}, ${show(weigh(again, priced))} ${unit}, ${percent(weigh(again, priced), weigh(calls, priced))} of the total${gaps.length ? `, after an idle gap of ${minutes(gaps[Math.floor((gaps.length - 1) / 2)])} at the median and ${minutes(gaps.at(-1))} at most` : ''}`,
    ...table('By model', 'Model', calls, (call) => call.model, priced),
    ...table('By session or subagent', 'Where', calls, (call) => (call.subagent ? 'subagent' : 'session'), priced),
    ...table('By command', 'Command', calls, (call) => call.command, priced),
    ...table('By landed plan', 'Plan', calls, (call) => call.plan, priced),
  );
  return lines;
}

/**
 * Run the tool.
 * @param {string[]} argv The arguments.
 * @param {{ log: (line: string) => void, home: string, now: number }} env Where output goes, the home folder and the
 *   time the window ends.
 * @returns {number} 0 when a store was read, 1 when none was, 2 for arguments it doesn't take.
 */
export function main(argv, { log, home, now }) {
  let values;
  try {
    ({ values } = parseArgs({ args: argv, options: { days: { type: 'string', default: '30' }, repo: { type: 'string' }, copilot: { type: 'string' }, claude: { type: 'string' } } }));
  } catch (error) {
    log(`${error.message}\n${USAGE}`);
    return 2;
  }
  const days = /^\d+$/.test(values.days) ? Number(values.days) : 0;
  if (days < 1 || days > MAX_DAYS) {
    log(`--days takes a whole number from 1 to ${MAX_DAYS}.\n${USAGE}`);
    return 2;
  }
  if (values.repo !== undefined && !/^[^/\s]+\/[^/\s]+$/.test(values.repo)) {
    log(`--repo takes <owner>/<name>.\n${USAGE}`);
    return 2;
  }
  const since = now - days * DAY_MS;
  const repo = values.repo;
  log(`# Agent cost, ${new Date(since).toISOString().slice(0, 10)} to ${new Date(now).toISOString().slice(0, 10)}${repo ? `, ${repo}` : ''}`);
  let read = 0;
  const section = (tool, priced, load) => {
    let loaded;
    // Only the read is caught: an error the report throws is a fault of this tool, so it leaves with its stack.
    try {
      loaded = load();
    } catch (error) {
      log(`\n## ${tool}\n\nUnread, so not zero: ${error.message}`);
      return;
    }
    const { calls, unread } = loaded;
    const lines = report(tool, calls, since, priced);
    if (unread.length) {
      lines.push('', `Unread, so left out of the figures: ${count(unread.length, 'transcript line')} without a JSON entry.`);
    }
    const untimed = calls.filter((call) => !hasTime(call)).length;
    if (untimed) {
      lines.push('', `Unread, so left out of the figures: ${count(untimed, 'call')} whose time can't be read.`);
    }
    log(lines.join('\n'));
    read += 1;
  };
  section('Copilot', true, () => ({ calls: readCopilot(values.copilot ?? join(home, '.copilot', 'session-store.db'), { repo }), unread: [] }));
  section('Claude Code', false, () => readClaude(values.claude ?? join(home, '.claude', 'projects'), { repo, since }));
  return read ? 0 : 1;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), { log: (line) => console.log(line), home: homedir(), now: Date.now() });
}
