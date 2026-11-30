#!/usr/bin/env node
/**
 * Report how outside contributions fare in each repository whose contribution policy is open (ADR-0052), so a
 * maintainer can tell whether open is working and go back to curated or maintainers when it isn't.
 *
 *     node tools/outside-contributions.mjs (--owner <organization> | --repo <owner/name> ...) [--days <n>]
 *
 * It reads the organization's public repositories, archived ones and forks aside, or the repositories --repo names,
 * and each one's policy: the contributions answer in its default branch's .copier-answers.yml, or, when it has no
 * answers file, its contribution-policy custom property. For each open repository it reports the pull requests opened
 * in the last --days days (90 by default) by outside contributors, authors whose association is not OWNER, MEMBER or
 * COLLABORATOR and who aren't bots (ADR-0053): how many were opened, merged, closed without merging and are still
 * open; the time to a maintainer's first comment or review; the authors with two or more of them merged; and the open
 * good first issues with their age. Any other repository gets one line naming its policy, or why it has none.
 *
 * It only reads, through gh api with the documented REST endpoints, every page of each list but the pull requests, which
 * it reads newest first and stops reading at the first page that reaches back before the period. What it can't read it
 * reports as not readable with the reason. It needs gh signed in to github.com and Node.js alone, the release .node-version names: no
 * packages. It changes no policy: that stays the maintainer's decision.
 */
import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const USAGE = 'Usage: node tools/outside-contributions.mjs (--owner <organization> | --repo <owner/name> ...) [--days <n>]';

// The policies ADR-0052 names, as Copier writes them, and the custom property an answers-file-less repository uses.
export const POLICIES = ['open', 'curated', 'maintainers'];
const PROPERTY = 'contribution-policy';
// The associations that make an author a maintainer rather than an outside contributor (ADR-0053).
const MAINTAINERS = ['OWNER', 'MEMBER', 'COLLABORATOR'];
const GOOD_FIRST_ISSUE = 'good first issue';
// The items read per page of a list, the default period and the bounds of --days.
const PAGE_SIZE = 100;
const DEFAULT_DAYS = 90;
const MAX_DAYS = 365;
const HOUR_MS = 3600000;
const DAY_MS = 24 * HOUR_MS;

/**
 * The contributions answer in an answers file's text: { policy } for a value POLICIES names exactly, or { why } when
 * the file has no answer or one this tool doesn't know. A comment after the value and quotes around it are dropped.
 */
export function answerPolicy(text) {
  const line = /^contributions:[ \t]*([^\r\n]*?)[ \t]*\r?$/m.exec(text);
  if (!line) return { why: 'its .copier-answers.yml has no contributions answer' };
  const value = line[1].replace(/\s+#.*$/, '').trim().replace(/^["']|["']$/g, '');
  if (!POLICIES.includes(value)) return { why: `its .copier-answers.yml answers contributions with '${value}', which this tool doesn't know` };
  return { policy: value };
}

/** A duration in milliseconds as hours below two days, and else as days, rounded to one decimal. */
export function formatDuration(ms) {
  const round = (value) => Math.round(value * 10) / 10;
  return ms < 2 * DAY_MS ? `${round(ms / HOUR_MS)} h` : `${round(ms / DAY_MS)} d`;
}

/** The median of a list of numbers; the mean of the two middle ones for an even count. */
export function median(values) {
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
}

const isBot = (user) => user?.type === 'Bot' || /\[bot\]$/.test(user?.login ?? '');

export async function main(argv, { gh, log, now = () => Date.now() }) {
  let values;
  try {
    ({ values } = parseArgs({
      args: argv,
      options: {
        owner: { type: 'string' },
        repo: { type: 'string', multiple: true, default: [] },
        days: { type: 'string', default: String(DEFAULT_DAYS) },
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
  const invalid =
    (values.owner === undefined) === (values.repo.length === 0) ||
    (values.owner !== undefined && !/^[A-Za-z0-9][A-Za-z0-9-]*$/.test(values.owner)) ||
    values.repo.some((name) => !/^[A-Za-z0-9][A-Za-z0-9-]*\/(?!\.\.?$)[A-Za-z0-9._][A-Za-z0-9._-]*$/.test(name)) ||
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

  // Every item of a list, read PAGE_SIZE at a time until a short page: { items } or { why }. Reading stops early once
  // stop is true of a page's last item, for a list sorted so that the rest are out of range.
  const readAll = (path, stop = () => false) => {
    const items = [];
    for (let page = 1; ; page += 1) {
      const read = get(`${path}${path.includes('?') ? '&' : '?'}per_page=${PAGE_SIZE}&page=${page}`);
      if (read.why) return { why: read.why };
      if (!Array.isArray(read.body)) return { why: 'the answer is not a list' };
      items.push(...read.body);
      if (read.body.length < PAGE_SIZE || (read.body.length > 0 && stop(read.body.at(-1)))) return { items };
    }
  };

  // The repository's policy: { policy, source } or { why } when it has none or it can't be read.
  const readPolicy = (name) => {
    const answers = get(`repos/${name}/contents/.copier-answers.yml`);
    if (answers.status === 404) {
      const property = get(`repos/${name}/properties/values`);
      const unreadable = (reason) => ({ why: `it has no .copier-answers.yml, and its ${PROPERTY} property couldn't be read: ${reason}` });
      if (property.why) return unreadable(property.why);
      if (!Array.isArray(property.body)) return unreadable('the answer is not a list');
      const value = property.body.find((entry) => entry?.property_name === PROPERTY)?.value;
      if (POLICIES.includes(value)) return { policy: value, source: `its ${PROPERTY} property` };
      if (value) return { why: `it has no .copier-answers.yml, and its ${PROPERTY} property is '${value}', which this tool doesn't know` };
      return { why: `it has no .copier-answers.yml and no ${PROPERTY} property` };
    }
    if (answers.why) return { why: `couldn't read .copier-answers.yml: ${answers.why}` };
    if (answers.body?.encoding !== 'base64' || typeof answers.body?.content !== 'string') {
      return { why: "couldn't read .copier-answers.yml: the contents API sent no base64 text" };
    }
    let text;
    try {
      text = new TextDecoder('utf-8', { fatal: true }).decode(Buffer.from(answers.body.content, 'base64'));
    } catch {
      return { why: "couldn't read .copier-answers.yml: its text isn't valid UTF-8" };
    }
    const answer = answerPolicy(text);
    return answer.policy ? { policy: answer.policy, source: 'its .copier-answers.yml' } : answer;
  };

  // The repositories to report: those --repo names, or the organization's public ones, archived ones and forks aside.
  let names = values.repo;
  if (values.owner !== undefined) {
    const repos = readAll(`orgs/${values.owner}/repos?type=public`);
    if (repos.why) {
      log(`Couldn't list ${values.owner}'s repositories: ${repos.why}`);
      return 1;
    }
    names = repos.items.filter((repo) => !repo?.archived && !repo?.fork).map((repo) => repo.full_name);
  }

  const since = now() - Number(days) * DAY_MS;
  log(`Outside contributions in the last ${days} days, since ${new Date(since).toISOString().slice(0, 10)}, for each repository whose policy is open:`);
  if (names.length === 0) log('- no repository to read');

  for (const name of names) {
    const policy = readPolicy(name);
    if (!policy.policy) {
      log(`${name}: no policy (${policy.why}), not reported`);
      continue;
    }
    if (policy.policy !== 'open') {
      log(`${name}: ${policy.policy}, from ${policy.source}, not reported`);
      continue;
    }
    log(`${name}: open, from ${policy.source}`);
    reportPullRequests(name);
    reportGoodFirstIssues(name);
  }
  return 0;

  // The outside contributors' pull requests opened since the period began, newest first, and what became of them.
  function reportPullRequests(name) {
    const pulls = readAll(`repos/${name}/pulls?state=all&sort=created&direction=desc`, (pull) => Date.parse(pull?.created_at) < since);
    if (pulls.why) {
      log(`- Pull requests: not readable (${pulls.why})`);
      return;
    }
    const outside = pulls.items.filter(
      (pull) => Date.parse(pull?.created_at) >= since && !MAINTAINERS.includes(pull?.author_association) && !isBot(pull?.user),
    );
    const merged = outside.filter((pull) => pull.merged_at);
    const closed = outside.filter((pull) => pull.state === 'closed' && !pull.merged_at);
    const open = outside.filter((pull) => pull.state === 'open');
    log(`- Pull requests from outside contributors: ${outside.length} opened; ${merged.length} merged, ${closed.length} closed without merging, ${open.length} open`);
    if (outside.length === 0) return;

    const waits = [];
    let unanswered = 0;
    const unreadable = [];
    for (const pull of outside) {
      const first = firstResponse(name, pull);
      if (first.why) unreadable.push(`#${pull.number}: ${first.why}`);
      else if (first.at === undefined) unanswered += 1;
      else waits.push(first.at - Date.parse(pull.created_at));
    }
    const parts = [];
    if (waits.length > 0) parts.push(`median ${formatDuration(median(waits))} over ${waits.length} answered`);
    if (unanswered > 0) parts.push(`${unanswered} with none yet`);
    if (unreadable.length > 0) parts.push(`not readable for ${unreadable.join('; ')}`);
    log(`- Time to a maintainer's first comment or review: ${parts.join('; ')}`);

    const mergedBy = new Map();
    for (const pull of merged) mergedBy.set(pull.user.login, (mergedBy.get(pull.user.login) ?? 0) + 1);
    const returning = [...mergedBy].filter(([, count]) => count >= 2).map(([login]) => login).sort();
    log(`- Authors with two or more merged: ${returning.length === 0 ? 'none' : `${returning.length}, ${returning.join(', ')}`}`);
  }

  // The time of a maintainer's first comment, review or review comment on the pull request, not by its author or a
  // bot: { at }, { at: undefined } when there is none, or { why } when a list can't be read.
  function firstResponse(name, pull) {
    let at;
    const lists = [
      [`repos/${name}/issues/${pull.number}/comments`, 'created_at'],
      [`repos/${name}/pulls/${pull.number}/reviews`, 'submitted_at'],
      [`repos/${name}/pulls/${pull.number}/comments`, 'created_at'],
    ];
    for (const [path, field] of lists) {
      const read = readAll(path);
      if (read.why) return { why: read.why };
      for (const item of read.items) {
        const time = Date.parse(item?.[field]);
        if (Number.isNaN(time) || !MAINTAINERS.includes(item?.author_association) || isBot(item?.user)) continue;
        if (item?.user?.login === pull.user?.login) continue;
        if (at === undefined || time < at) at = time;
      }
    }
    return { at };
  }

  // The open good first issues, pull requests aside, and how old the oldest is.
  function reportGoodFirstIssues(name) {
    const issues = readAll(`repos/${name}/issues?state=open&labels=${encodeURIComponent(GOOD_FIRST_ISSUE)}`);
    if (issues.why) {
      log(`- Open good first issues: not readable (${issues.why})`);
      return;
    }
    const ages = issues.items.filter((issue) => !issue?.pull_request).map((issue) => now() - Date.parse(issue?.created_at));
    if (ages.length === 0) {
      log('- Open good first issues: none');
      return;
    }
    log(`- Open good first issues: ${ages.length}, the oldest ${Math.floor(Math.max(...ages) / DAY_MS)} days old, the median ${Math.floor(median(ages) / DAY_MS)} days`);
  }
}

// How long one gh call may take before it is stopped and fails.
const GH_TIMEOUT_MS = 120000;

/**
 * Runs gh with the argument array through spawn (spawnSync, or a stand-in in the tests), and returns { code, stdout,
 * stderr }. A call that can't start, times out or is stopped by a signal fails with code 1.
 */
export function runGh(args, spawn = spawnSync) {
  const result = spawn('gh', args, { encoding: 'utf8', timeout: GH_TIMEOUT_MS, maxBuffer: 64 * 1024 * 1024 });
  const stdout = result.stdout ?? '';
  if (result.error?.code === 'ETIMEDOUT') return { code: 1, stdout, stderr: `gh timed out after ${GH_TIMEOUT_MS / 1000} s` };
  if (result.error) return { code: 1, stdout, stderr: result.error.message };
  if (result.signal) return { code: 1, stdout, stderr: `gh was stopped by ${result.signal}` };
  return { code: result.status ?? 1, stdout, stderr: result.stderr ?? '' };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2), { gh: (args) => runGh(args), log: (line) => console.log(line) });
}
