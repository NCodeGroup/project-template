#!/usr/bin/env node
/**
 * Score the shipped commands' runs by command and by template version, from what the runs leave on GitHub (ADR-0902
 * decision 8), so a person can see whether a template release made a command's runs better or worse.
 *
 *     node tools/command-scorecard.mjs --repo <owner/name> ... [--days <n>] [--feedback-repo <owner/name>] [--out <file>]
 *
 * It reads each repository --repo names, over the last --days days (90 by default), through gh api with the person's
 * own sign-in (ADR-0902 decision 9). A plan pull request is a merged pull request from the repository's own branch, by
 * its own people, whose description closes an issue that holds a plan snapshot. For each one it reads the template
 * version, the steps re-planned, NCode Review's findings, the /review requests that end each round of
 * /address-feedback, and the Autopilot: comments where a run stopped. It reads the feedback issues filed in
 * --feedback-repo, NCodeGroup/project-template by default, by the command their title names. It prints a Markdown
 * table by command and template version, with the change from the previous version, the pull requests it counted and
 * each stop with its reason, and writes the same text to --out when given, such as a file in the private planning
 * repository where the figures go (ADR-0902 decision 10).
 *
 * It keeps only what the project's own people wrote: the person's own login, or an OWNER, MEMBER or COLLABORATOR
 * association; NCode Review's findings are the one bot text it counts. It only reads, and a read that fails stops it
 * with exit code 1, naming the read, before it prints a table: a failed read is never counted as zero. It needs gh
 * signed in to github.com and Node.js alone, the release .node-version names: no packages.
 */

import { spawnSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const USAGE = 'Usage: node tools/command-scorecard.mjs --repo <owner/name> ... [--days <n>] [--feedback-repo <owner/name>] [--out <file>]';
const REPO = /^[A-Za-z0-9][A-Za-z0-9-]*\/(?!\.\.?$)[A-Za-z0-9._][A-Za-z0-9._-]*$/;
const PAGE_SIZE = 100;
const DEFAULT_DAYS = 90;
const MAX_DAYS = 365;
const DAY_MS = 24 * 3600000;
const MAX_REASON = 120;

/** The author associations that mark the project's own people. */
export const MAINTAINERS = ['OWNER', 'MEMBER', 'COLLABORATOR'];

/** An item is the project's own when its author is an owner, member or collaborator, or the run's own login. */
export function isOwn(item, login) {
  return MAINTAINERS.includes(item?.author_association) || (login !== undefined && item?.user?.login === login);
}

/** NCode Review is the bot whose type is Bot and whose login is `ncode-review[bot]` or `ncode-review`. */
export function isReviewBot(user) {
  return user?.type === 'Bot' && (user?.login === 'ncode-review[bot]' || user?.login === 'ncode-review');
}

/** The template version is `_commit` in `.copier-answers.yml`, cut at its first dash; none gives undefined. */
export function answersVersion(text) {
  const match = /^_commit:[ \t]*([^\r\n]*?)[ \t]*\r?$/m.exec(String(text ?? ''));
  if (!match) return undefined;
  const value = match[1].replace(/\s+#.*$/, '').trim().replace(/^["']|["']$/g, '');
  return value === '' ? undefined : value.split('-')[0];
}

/**
 * A text's lines outside its fenced code blocks. A fence opens on a line that starts, after up to three spaces, with a
 * run of three or more backticks or tildes, and closes on a line that holds only a run of the same character at least
 * as long; a fence left open runs to the text's end.
 */
function unfencedLines(text) {
  const lines = [];
  let fence;
  for (const line of String(text ?? '').split(/\r?\n/)) {
    const run = /^ {0,3}(`{3,}|~{3,})/.exec(line)?.[1];
    if (fence === undefined) {
      if (run === undefined) lines.push(line);
      else fence = run;
    } else if (run !== undefined && run[0] === fence[0] && run.length >= fence.length && line.trim() === run) {
      fence = undefined;
    }
  }
  return lines;
}

/**
 * The issue numbers of this repository that the description's Closes, Fixes or Resolves lines name, each once; a line
 * inside a fenced code block names none.
 */
export function closingIssues(body, repo) {
  const numbers = [];
  for (const line of unfencedLines(body)) {
    const match = /^(?:closes|fixes|resolves) ([A-Za-z0-9._/-]*)#(\d+)\b/i.exec(line.trim());
    if (!match) continue;
    if (match[1] !== '' && match[1].toLowerCase() !== String(repo).toLowerCase()) continue;
    const number = Number(match[2]);
    if (!numbers.includes(number)) numbers.push(number);
  }
  return numbers;
}

/**
 * The re-planned steps are the union of the description's `Re-planned steps:` line and the `Re-plan step <N>` commits;
 * a line inside a fenced code block is no such line.
 */
export function replannedSteps(body, subjects) {
  const steps = new Set();
  const line = unfencedLines(body).map((text) => /^Re-planned steps: (\d+(?:, \d+)*)\.?[ \t]*$/.exec(text)).find(Boolean);
  if (line) for (const number of line[1].split(', ')) steps.add(Number(number));
  for (const subject of subjects ?? []) {
    const match = /^Re-plan step (\d+)\b/.exec(String(subject));
    if (match) steps.add(Number(match[1]));
  }
  return [...steps].sort((a, b) => a - b);
}

/** NCode Review's findings: its marked review comments once per id, its summary findings once per review and number. */
export function countFindings(comments, reviews) {
  const keys = new Set();
  for (const comment of comments ?? []) {
    if (!isReviewBot(comment?.user)) continue;
    const match = /<!-- ncode-review:finding id=(\S+)/.exec(String(comment.body ?? ''));
    if (match) keys.add(`id:${match[1]}`);
  }
  for (const review of reviews ?? []) {
    if (!isReviewBot(review?.user)) continue;
    for (const match of String(review.body ?? '').matchAll(/^[ \t]*[-*] \*\*F(\d+) (?:Blocker|Should fix|Nit):/gm)) {
      keys.add(`review:${review.id}:F${match[1]}`);
    }
  }
  return keys.size;
}

/** A round of /address-feedback ends with a comment whose first line is `/review` alone. */
export function isReviewRequest(body) {
  return /^[ \t]*\/review[ \t]*$/.test(String(body ?? '').split(/\r?\n/)[0]);
}

/** The command a stop counts against and its reason, from a comment's first line; undefined for any other comment. */
export function stopOf(body) {
  const first = String(body ?? '').split(/\r?\n/)[0].trim();
  let command;
  if (first.startsWith('Autopilot: this needs a decision from the maintainer:') || first.startsWith('Autopilot: left for you')) {
    command = 'address-feedback';
  } else if (first.startsWith('Autopilot: notice:')) {
    command = 'run-feedback';
  } else {
    const match = /^Autopilot: run-epic result for \S+ at \S+: ([a-z0-9 ,]+)\.$/.exec(first);
    if (match && match[1].split(', ').includes('stopped')) command = 'run-epic';
  }
  if (command === undefined) return undefined;
  let reason = first.replace(/^Autopilot: /, '');
  if (reason.length > MAX_REASON) reason = `${reason.slice(0, MAX_REASON - 3)}...`;
  return { command, reason };
}

/** A feedback issue counts against the command its title names before its first `: `, else `unknown`. */
export function feedbackCommand(title) {
  const match = /^([A-Za-z0-9][\w.-]*): /.exec(String(title ?? ''));
  return match ? match[1] : 'unknown';
}

/** A feedback issue's version is the first `v<major>.<minor>.<patch>` in its body, else `unknown`. */
export function bodyVersion(body) {
  const match = /\bv\d+\.\d+\.\d+\b/.exec(String(body ?? ''));
  return match ? match[0] : 'unknown';
}

/** Version tags sort before other values and by their numbers; other values sort by name. */
export function compareVersions(a, b) {
  const isTag = (value) => /^v?\d+(\.\d+)*$/.test(value);
  const aTag = isTag(a);
  const bTag = isTag(b);
  if (aTag !== bTag) return aTag ? -1 : 1;
  if (!aTag) return a < b ? -1 : a > b ? 1 : 0;
  const aParts = a.replace(/^v/, '').split('.').map(Number);
  const bParts = b.replace(/^v/, '').split('.').map(Number);
  for (let i = 0; i < Math.max(aParts.length, bParts.length); i++) {
    const difference = (aParts[i] ?? 0) - (bParts[i] ?? 0);
    if (difference !== 0) return difference;
  }
  return 0;
}

const stopsOf = (command) => (pull) => pull.stops.filter((stop) => stop.command === command).length;

/** Each signal, the command it counts against, and how it counts one plan pull request. */
const SIGNALS = [
  ['plan-issue', 're-planned steps', (pull) => pull.replanned],
  ['review-plan-diff', 'review findings', (pull) => pull.findings],
  ['address-feedback', 'rounds', (pull) => pull.rounds],
  ['address-feedback', 'stops', stopsOf('address-feedback')],
  ['run-feedback', 'stops', stopsOf('run-feedback')],
  ['run-epic', 'stops', stopsOf('run-epic')],
];

const day = (ms) => new Date(ms).toISOString().slice(0, 10);

/** The scorecard as Markdown lines: each signal by template version, then the pull requests and the stops. */
export function renderScorecard({ repos, days, since, until, feedbackRepo, pulls, feedback }) {
  const lines = [
    '# Command scorecard',
    '',
    `Plan pull requests merged from ${day(since)} to ${day(until)}, ${days} days, in ${repos.join(', ')}; `
      + `feedback issues filed in ${feedbackRepo} in the same days.`,
    '',
    '## By command and template version',
    '',
  ];
  const versions = [...new Set([...pulls, ...feedback].map((item) => item.version))].sort(compareVersions);
  const feedbackCommands = [...new Set(feedback.map((item) => item.command))];
  const signals = [...SIGNALS, ...feedbackCommands.map((command) => [command, 'feedback issues'])]
    .sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0));
  if (versions.length === 0) {
    lines.push('None.');
  } else {
    lines.push(
      '| Command | Signal | Template version | Plan pull requests | Count | Per plan pull request | Change |',
      '| --- | --- | --- | --- | --- | --- | --- |',
    );
    for (const [command, signal, count] of signals) {
      let before;
      for (const version of versions) {
        const atVersion = pulls.filter((pull) => pull.version === version);
        const prs = atVersion.length;
        const total = signal === 'feedback issues'
          ? feedback.filter((item) => item.command === command && item.version === version).length
          : atVersion.reduce((sum, pull) => sum + count(pull), 0);
        if (prs === 0 && total === 0) continue;
        const rate = prs > 0 ? total / prs : undefined;
        const per = rate === undefined ? '-' : rate.toFixed(2);
        let change = '-';
        if (rate !== undefined && before !== undefined) {
          change = `${rate - before < 0 ? '-' : '+'}${Math.abs(rate - before).toFixed(2)}`;
        }
        lines.push(`| ${command} | ${signal} | ${version} | ${prs} | ${total} | ${per} | ${change} |`);
        if (rate !== undefined) before = rate;
      }
    }
  }
  lines.push('', '## Plan pull requests', '');
  if (pulls.length === 0) {
    lines.push('None.');
  } else {
    lines.push(
      '| Pull request | Template version | Re-planned steps | Review findings | Rounds | Stops |',
      '| --- | --- | --- | --- | --- | --- |',
    );
    for (const pull of pulls) {
      lines.push(`| ${pull.repo}#${pull.number} | ${pull.version} | ${pull.replanned} | ${pull.findings} `
        + `| ${pull.rounds} | ${pull.stops.length} |`);
    }
  }
  lines.push('', '## Stops', '');
  const stops = pulls.flatMap((pull) => pull.stops.map(
    (stop) => `- ${pull.repo}#${pull.number}, ${pull.version}, ${stop.command}: ${stop.reason}`));
  lines.push(...(stops.length > 0 ? stops : ['None.']));
  return lines;
}

class ReadError extends Error {}

export async function main(argv, { gh, log, now = () => Date.now(), write = (path, text) => writeFileSync(resolve(path), text) }) {
  let values;
  try {
    ({ values } = parseArgs({
      args: argv,
      options: {
        repo: { type: 'string', multiple: true, default: [] },
        days: { type: 'string', default: String(DEFAULT_DAYS) },
        'feedback-repo': { type: 'string', default: 'NCodeGroup/project-template' },
        out: { type: 'string' },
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
  const days = values.days;
  const repos = values.repo;
  const feedbackRepo = values['feedback-repo'];
  const out = values.out;
  const invalid =
    repos.length === 0 ||
    repos.some((name) => !REPO.test(name)) ||
    !REPO.test(feedbackRepo) ||
    out === '' ||
    !(/^\d+$/.test(days) && Number(days) >= 1 && Number(days) <= MAX_DAYS);
  if (invalid) {
    log(USAGE);
    return 1;
  }

  if (gh(['auth', 'status', '--hostname', 'github.com']).code !== 0) {
    log("gh isn't signed in to github.com: run gh auth login.");
    return 1;
  }

  // One GET through gh api --include, which prints the response's status line and headers before its body, a failed
  // response's too: { status: 200, body } with the parsed JSON, or { status, why } when the request failed, with the
  // status from that line (0 when gh sent no request), or when the answer isn't JSON.
  const get = (path) => {
    const result = gh(['api', '--include', path]);
    const stdout = result.stdout ?? '';
    const status = Number(/^HTTP\/[\d.]+ (\d{3})/.exec(stdout)?.[1] ?? 0);
    const end = /\r?\n\r?\n/.exec(stdout);
    const body = end ? stdout.slice(end.index + end[0].length) : '';
    if (result.code !== 0 || status !== 200) {
      const detail = (result.stderr ?? '').trim() || (status ? `HTTP ${status}` : `gh exited with code ${result.code}`);
      return { status, why: detail };
    }
    try {
      return { status, body: JSON.parse(body) };
    } catch {
      return { status, why: 'an answer that is not JSON' };
    }
  };

  // The answer's body, or a ReadError that names the read.
  const must = (path) => {
    const read = get(path);
    if (read.why) throw new ReadError(`Couldn't read ${path}: ${read.why}`);
    return read.body;
  };

  // Every item of a list, read PAGE_SIZE at a time until a short page. Reading stops early once stop is true of a
  // page's last item, for a list sorted so that the rest are out of range.
  const readAll = (path, stop = () => false) => {
    const items = [];
    for (let page = 1; ; page += 1) {
      const pagePath = `${path}${path.includes('?') ? '&' : '?'}per_page=${PAGE_SIZE}&page=${page}`;
      const body = must(pagePath);
      if (!Array.isArray(body)) throw new ReadError(`Couldn't read ${pagePath}: the answer is not a list`);
      items.push(...body);
      if (body.length < PAGE_SIZE || (body.length > 0 && stop(body.at(-1)))) return items;
    }
  };

  const until = now();
  const since = until - Number(days) * DAY_MS;
  const releases = new Map();

  const readPlanPulls = (repo, login) => {
    const records = [];
    const listed = readAll(`repos/${repo}/pulls?state=closed&sort=updated&direction=desc`, (pull) => Date.parse(pull.updated_at) < since);
    const kept = listed
      .filter((pull) => pull.merged_at && Date.parse(pull.merged_at) >= since && isOwn(pull, login) &&
        String(pull.head?.repo?.full_name ?? '').toLowerCase() === repo.toLowerCase())
      .sort((a, b) => a.number - b.number);
    for (const pull of kept) {
      const closed = closingIssues(pull.body, repo).map((number) => ({ number, comments: readAll(`repos/${repo}/issues/${number}/comments`) }));
      if (!closed.some(({ comments }) => comments.some((comment) => isOwn(comment, login) && /^(?:Autopilot: )?Plan snapshot\./.test(String(comment.body ?? ''))))) continue;
      const subjects = readAll(`repos/${repo}/pulls/${pull.number}/commits`).map((commit) => String(commit.commit?.message ?? '').split(/\r?\n/)[0]);
      const issueComments = readAll(`repos/${repo}/issues/${pull.number}/comments`);
      const reviewComments = readAll(`repos/${repo}/pulls/${pull.number}/comments`);
      const reviews = readAll(`repos/${repo}/pulls/${pull.number}/reviews`);
      const stops = [
        ...issueComments.filter((comment) => isOwn(comment, login)).map((comment) => stopOf(comment.body)),
        ...reviewComments.filter((comment) => isOwn(comment, login)).map((comment) => stopOf(comment.body)),
        ...closed.flatMap(({ comments }) => comments.filter((comment) => isOwn(comment, login))
          .map((comment) => stopOf(comment.body)).filter((stop) => stop?.command === 'run-epic')),
      ].filter((stop) => stop !== undefined);
      records.push({
        repo,
        number: pull.number,
        version: versionAt(repo, pull),
        replanned: replannedSteps(pull.body, subjects).length,
        findings: countFindings(reviewComments, reviews),
        rounds: issueComments.filter((comment) => isOwn(comment, login) && isReviewRequest(comment.body)).length,
        stops,
      });
    }
    return records;
  };

  // The newest release a repository published before a pull request of it merged, or 'unknown' without one.
  const releaseAt = (repo, pull) => {
    if (!releases.has(repo)) releases.set(repo, readAll(`repos/${repo}/releases`));
    const merged = Date.parse(pull.merged_at);
    const newest = releases.get(repo)
      .filter((release) => !release.draft && !release.prerelease && release.published_at && Date.parse(release.published_at) < merged)
      .sort((a, b) => Date.parse(b.published_at) - Date.parse(a.published_at))[0];
    return newest?.tag_name ?? 'unknown';
  };

  // The template version at the merge: _commit in .copier-answers.yml, else the newest release before the merge, as in
  // the template's own repository, whose answers file no Copier run wrote.
  const versionAt = (repo, pull) => {
    const path = `repos/${repo}/contents/.copier-answers.yml?ref=${pull.merge_commit_sha}`;
    const read = get(path);
    if (read.status === 404) return releaseAt(repo, pull);
    if (read.why) throw new ReadError(`Couldn't read ${path}: ${read.why}`);
    if (read.body?.encoding !== 'base64' || typeof read.body.content !== 'string') {
      throw new ReadError(`Couldn't read ${path}: the contents API sent no base64 text`);
    }
    return answersVersion(Buffer.from(read.body.content, 'base64').toString('utf8')) ?? releaseAt(repo, pull);
  };

  let pulls;
  let feedback;
  try {
    const login = must('user')?.login;
    if (typeof login !== 'string' || login === '') throw new ReadError("Couldn't read user: the answer has no login");
    pulls = repos.flatMap((repo) => readPlanPulls(repo, login));
    feedback = readAll(`repos/${feedbackRepo}/issues?state=all&labels=feedback&sort=created&direction=desc`, (item) => Date.parse(item.created_at) < since)
      .filter((item) => !item.pull_request && Date.parse(item.created_at) >= since && isOwn(item, login))
      .map((item) => ({ command: feedbackCommand(item.title), version: bodyVersion(item.body) }));
  } catch (error) {
    if (!(error instanceof ReadError)) throw error;
    log(error.message);
    log('Stopped: a read failed, so no figure is printed or written.');
    return 1;
  }

  const lines = renderScorecard({ repos, days, since, until, feedbackRepo, pulls, feedback });
  for (const line of lines) log(line);
  if (out !== undefined) write(out, `${lines.join('\n')}\n`);
  return 0;
}

const GH_TIMEOUT_MS = 120000;
const GH_MAX_BUFFER = 64 * 1024 * 1024;

/**
 * Runs gh with the argument array through spawn (spawnSync, or a stand-in in the tests), and returns { code, stdout,
 * stderr }. A call that can't start, times out or is stopped by a signal fails with code 1.
 */
export function runGh(args, spawn = spawnSync) {
  const result = spawn('gh', args, { encoding: 'utf8', timeout: GH_TIMEOUT_MS, maxBuffer: GH_MAX_BUFFER });
  const stdout = result.stdout ?? '';
  if (result.error?.code === 'ETIMEDOUT') return { code: 1, stdout, stderr: `gh timed out after ${GH_TIMEOUT_MS / 1000} s` };
  if (result.error) return { code: 1, stdout, stderr: result.error.message };
  if (result.signal) return { code: 1, stdout, stderr: `gh was stopped by ${result.signal}` };
  return { code: result.status ?? 1, stdout, stderr: result.stderr ?? '' };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2), { gh: (args) => runGh(args), log: (line) => console.log(line) });
}
