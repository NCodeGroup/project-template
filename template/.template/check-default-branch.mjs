// Copyright (c) 2026 Marcin Polewski
// SPDX-License-Identifier: MIT

// Checks a commit on the default branch for Stop the Line, as the template's ADR-0918 says: it reads the Actions runs
// on the commit and classifies them as ADR-0067 and ADR-0069 say.
// Usage: node .template/check-default-branch.mjs [<commit>]
// Run in a clone, it runs git fetch origin and checks the newest commit of the default branch on origin, or the commit
// of 40 hexadecimal digits it is given. It prints state=runs, state=waits or state=stopped, then commit=<id>, then one
// <key>=<value> line per finding, and exits 0, 20 or 21 for the state. A call that fails answers nothing: the state is
// stopped, with an error=<call><TAB><message> line and none of the lines that call would have given. Any other argument
// exits 2, with the usage on standard error and no state= line.
import { spawnSync } from 'node:child_process';
import { pathToFileURL } from 'node:url';

export const USAGE = 'Usage: node .template/check-default-branch.mjs [<commit>]';
export const EXIT_CODES = Object.freeze({ runs: 0, waits: 20, stopped: 21 });
// How long after its committer date a commit with no run that counts waits for one, as ADR-0918 decision 3 says.
export const WAIT_MS = 2 * 60 * 60 * 1000;
export const PAGE_SIZE = 100;
// How long one git or gh call may run before it is stopped and fails, since a call stuck on a prompt or a stalled
// connection would never return.
export const CALL_TIMEOUT_MS = 2 * 60 * 1000;
// The keys of the finding lines, in the order ADR-0918 prints them; a key with no finding prints no line.
export const KEYS = ['failed', 'running', 'waiting', 'missing', 'unreadable', 'dependabot', 'error'];
const PASSED = new Set(['success', 'skipped', 'neutral']);
// GitHub files a run of these events under the default branch's newest commit, whatever started it, so it tests
// nothing of the commit and Stop the Line leaves it out.
const LEFT_OUT_EVENTS = new Set([
  'issue_comment', 'issues', 'pull_request_target', 'pull_request_review', 'pull_request_review_comment', 'discussion',
  'discussion_comment',
]);
const COMMIT = /^[0-9a-f]{40}$/;
const DATE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:Z|[+-]\d{2}:\d{2})$/;

// A call that failed: the command line its error= line names, and the first line of its error.
export class CallError extends Error {
  constructor(call, message) {
    super(message);
    this.call = call;
  }
}

// Runs git or gh with no shell and returns what it prints. It throws a CallError when the command can't start, runs
// past timeoutMs or exits with a code other than 0. Past the timeout, Node stops it with SIGTERM, which lets git
// remove its lock files, and closes its pipes, so a process it started that holds them can't keep the call waiting.
export function call(tool, args, cwd, timeoutMs = CALL_TIMEOUT_MS) {
  const text = [tool, ...args].join(' ');
  const result = spawnSync(tool, args, { cwd, encoding: 'utf8', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'pipe'], timeout: timeoutMs });
  if (result.error?.code === 'ETIMEDOUT') throw new CallError(text, `timed out after ${timeoutMs / 1000} s`);
  if (result.error) throw new CallError(text, result.error.message);
  if (result.status !== 0) {
    const first = String(result.stderr ?? '').split('\n').map((line) => line.trim()).find(Boolean);
    throw new CallError(text, first ?? `exited ${result.status ?? result.signal}`);
  }
  return result.stdout;
}

// The one line a git command prints, without its LF or CRLF; a line the pattern doesn't match is a failed call.
function readLine(tool, args, cwd, pattern) {
  const text = call(tool, args, cwd).trim();
  if (!pattern.test(text)) throw new CallError([tool, ...args].join(' '), `unexpected output: ${JSON.stringify(text.slice(0, 200))}`);
  return text;
}

const isRun = (run) => run !== null && typeof run === 'object' && typeof run.html_url === 'string'
  && typeof run.path === 'string' && typeof run.event === 'string' && typeof run.status === 'string'
  && (run.conclusion === null || typeof run.conclusion === 'string')
  && Number.isInteger(run.run_number) && Number.isInteger(run.run_attempt);

// Every run on the commit, a page of 100 at a time until a page holds fewer. A page that fails, or that isn't a list
// of runs with the fields the check reads, is a failed call, and the pages before it are dropped with it.
export function readRuns(commit, cwd) {
  const runs = [];
  for (let page = 1; ; page += 1) {
    const args = ['api', `repos/{owner}/{repo}/actions/runs?head_sha=${commit}&per_page=${PAGE_SIZE}&page=${page}`];
    const text = call('gh', args, cwd);
    let list;
    try { list = JSON.parse(text).workflow_runs; } catch { list = undefined; }
    if (!Array.isArray(list) || !list.every(isRun)) throw new CallError(['gh', ...args].join(' '), 'unexpected answer: no workflow_runs list of runs');
    runs.push(...list);
    if (list.length < PAGE_SIZE) return runs;
  }
}

const hasFailed = (run) => run.status === 'completed' && !PASSED.has(run.conclusion);

// Classifies the runs as Stop the Line item 1 does. A Dependabot update job is left out of every list, and each failed
// one is named once on its own. A run of a left-out event is dropped. A failed run is superseded when a run of the same
// path with a higher run_number completed with success. Each finding is a list of its line's fields.
export function classifyRuns(runs) {
  const dependabot = new Set();
  const counted = [];
  for (const run of runs) {
    if (run.path.startsWith('dynamic/dependabot/')) {
      if (hasFailed(run)) dependabot.add(run.html_url);
    } else if (!LEFT_OUT_EVENTS.has(run.event)) {
      counted.push(run);
    }
  }
  const superseded = (run) => counted.some((later) => later.path === run.path && later.run_number > run.run_number
    && later.status === 'completed' && later.conclusion === 'success');
  return {
    counted: counted.length,
    failed: counted.filter((run) => hasFailed(run) && !superseded(run)).map((run) => [run.html_url, run.path, String(run.run_attempt)]),
    running: counted.filter((run) => run.status !== 'completed').map((run) => [run.html_url, run.path, run.status]),
    dependabot: [...dependabot].map((url) => [url]),
  };
}

// The state ADR-0918 decision 3 gives: stopped on a failed call or run, else waits while a run hasn't completed or,
// with no run that counts, until two hours after the commit's committer date, else runs.
export function decideState({ error = [], failed = [], running = [], counted = 0, committed = 0, now = Date.now() }) {
  if (error.length || failed.length) return 'stopped';
  if (running.length || (counted === 0 && now < committed + WAIT_MS)) return 'waits';
  return 'runs';
}

// A field as a line prints it: a JSON string when it holds a tab, a carriage return or a line feed, or starts with ".
export function field(value) {
  return /[\t\r\n]/.test(value) || value.startsWith('"') ? JSON.stringify(value) : value;
}

// The state line, the commit line, then each key's lines, sorted by their first field, each ending in a line feed.
export function formatReport(result) {
  const byFirst = (a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0);
  const lines = [`state=${result.state}`, `commit=${result.commit ?? '-'}`];
  for (const key of KEYS) {
    for (const fields of [...(result[key] ?? [])].sort(byFirst)) lines.push(`${key}=${fields.map(field).join('\t')}`);
  }
  return lines.map((line) => `${line}\n`).join('');
}

// A workflow trigger the reader can't judge, as ADR-0917 decision 3 says: its message is the reason an unreadable=
// line gives.
export class UnreadableError extends Error {}

const CLASS = /^(?:[a-z](?:-[a-z])?|[A-Z](?:-[A-Z])?|[0-9](?:-[0-9])?)+$/;
const literal = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// Compiles one filter pattern as GitHub's filter pattern cheat sheet reads it (ADR-0917 decision 4): * is any
// characters but /, ** any characters, and **/ also no folder at all, ? zero or one and + one or more of the character
// or class right before it, [...] one character of the a-z, A-Z and 0-9 it lists, \ makes the next character literal,
// and a leading ! negates the pattern. Returns { negated, regex }; throws an UnreadableError for a pattern it can't
// read.
export function compilePattern(pattern) {
  const negated = pattern.startsWith('!');
  const body = negated ? pattern.slice(1) : pattern;
  const fail = (why) => { throw new UnreadableError(`${why}: ${JSON.stringify(pattern)}`); };
  if (body === '') fail('an empty pattern');
  let source = '';
  let repeatable = false;
  for (let i = 0; i < body.length; i += 1) {
    const c = body[i];
    if (c === '*') {
      let end = i;
      while (body[end + 1] === '*') end += 1;
      if (end === i) source += '[^/]*';
      else if (body[end + 1] === '/') { source += '(?:.*/)?'; end += 1; }
      else source += '.*';
      i = end;
      repeatable = false;
    } else if (c === '?' || c === '+') {
      if (!repeatable) fail(`a ${c} with no character or class right before it`);
      source += c;
      repeatable = false;
    } else if (c === '[') {
      const close = body.indexOf(']', i + 1);
      const inside = close < 0 ? '' : body.slice(i + 1, close);
      if (!CLASS.test(inside) || [...inside.matchAll(/(.)-(.)/g)].some(([, from, to]) => from > to)) {
        fail('a bracket that is not closed or lists a character other than a-z, A-Z and 0-9');
      }
      source += `[${inside}]`;
      i = close;
      repeatable = true;
    } else if (c === '\\') {
      if (i + 1 === body.length) fail('a \\ at the end');
      i += 1;
      source += literal(body[i]);
      repeatable = true;
    } else {
      source += literal(c);
      repeatable = true;
    }
  }
  return { negated, regex: new RegExp(`^(?:${source})$`, 's') };
}

// Whether a filter's patterns take a name: the last pattern that matches decides, so a ! pattern after a match leaves
// the name out and a pattern after that takes it again, and a name no pattern matches is left out.
export function filterIncludes(patterns, name) {
  let included = false;
  for (const pattern of patterns) {
    const { negated, regex } = compilePattern(pattern);
    if (regex.test(name)) included = !negated;
  }
  return included;
}

// Checks a filter's list of patterns: each one the matcher reads, no ! pattern in a -ignore filter, and not only !
// patterns in another. Throws an UnreadableError for a list it can't judge.
export function checkFilter(key, patterns) {
  const compiled = patterns.map(compilePattern);
  if (key.endsWith('-ignore') && compiled.some((pattern) => pattern.negated)) {
    throw new UnreadableError(`a ! pattern in ${key}`);
  }
  if (!key.endsWith('-ignore') && compiled.every((pattern) => pattern.negated)) {
    throw new UnreadableError(`only ! patterns in ${key}`);
  }
}

// Fetches origin, reads the default branch's name and its newest commit, unless a commit is given, the commit's
// committer date and its runs, in that order. The first call that fails ends the check: it answers nothing.
export function checkDefaultBranch({ commit, cwd = process.cwd(), now = Date.now() } = {}) {
  const result = { state: 'stopped', commit: commit ?? null };
  try {
    call('git', ['fetch', 'origin'], cwd);
    const head = readLine('git', ['symbolic-ref', '--short', 'refs/remotes/origin/HEAD'], cwd, /^origin\/\S+$/);
    result.branch = head.slice('origin/'.length);
    result.commit ??= readLine('git', ['rev-parse', `origin/${result.branch}`], cwd, COMMIT);
    const date = readLine('git', ['log', '-1', '--format=%cI', result.commit], cwd, DATE);
    const committed = Date.parse(date);
    if (Number.isNaN(committed)) throw new CallError(`git log -1 --format=%cI ${result.commit}`, `unexpected output: ${JSON.stringify(date)}`);
    const runs = classifyRuns(readRuns(result.commit, cwd));
    Object.assign(result, runs);
    result.state = decideState({ ...runs, committed, now });
  } catch (error) {
    if (!(error instanceof CallError)) throw error;
    result.error = [[error.call, error.message]];
  }
  return result;
}

export function main(argv, cwd = process.cwd()) {
  if (argv.length > 1 || (argv.length === 1 && !COMMIT.test(argv[0].toLowerCase()))) {
    process.stderr.write(`${USAGE}\n`);
    return 2;
  }
  const result = checkDefaultBranch({ commit: argv[0]?.toLowerCase(), cwd });
  process.stdout.write(formatReport(result));
  return EXIT_CODES[result.state];
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) process.exitCode = main(process.argv.slice(2));
