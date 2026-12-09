#!/usr/bin/env node
/**
 * Digest a repository's feedback issues (ADR-0092), so patterns show: which commands draw the most, which causes keep
 * coming back, and which fixes didn't hold.
 *
 *     node tools/feedback-digest.mjs --repo <owner/name> [--days <n>] [--comment <issue number>]
 *
 * It reads the issues labelled feedback that were opened in the last --days days (180 by default), open and closed,
 * and keeps only those the project's own people wrote: an OWNER, MEMBER or COLLABORATOR association, or the login gh
 * is signed in as. It groups them by the command or file each title names before its first ": ", and within a
 * command by likely cause: two issues share one when the words of their titles' problem parts overlap enough. It
 * links likely duplicates, and flags each issue filed after the release that shipped the fix for an earlier issue of
 * the same likely cause, the first release published once that issue was closed as completed. It prints the digest
 * as Markdown, the fixes that didn't hold first, and with --comment posts it as a comment on that issue of --repo.
 *
 * It reads through gh api with the documented REST endpoints, and a failed read stops it: a read that fails is never
 * an empty list. It needs gh signed in to github.com and Node.js alone, the release .node-version names: no packages.
 */
import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

// The group of an issue whose title names no command or file before its first ": ".
export const NO_COMMAND = '(no command named)';
// The share of words two titles' problem parts must have in common to share a likely cause, or to be likely duplicates.
export const CAUSE_THRESHOLD = 0.3;
export const DUPLICATE_THRESHOLD = 0.5;
// Words of four letters or more that most titles hold, which say nothing about a cause.
const STOP_WORDS = new Set([
  'about', 'after', 'also', 'before', 'been', 'case', 'does', 'each', 'from', 'have', 'into', 'its', 'more', 'never',
  'only', 'rule', 'says', 'silent', 'than', 'that', 'their', 'them', 'then', 'there', 'they', 'this', 'what', 'when',
  'where', 'which', 'while', 'with', 'without',
]);

/**
 * The commands or files a feedback issue's title names, and its problem part: a title shaped "<name>: <problem>", or
 * "<name>, <name>: <problem>", names each; any other title names none, and its whole text is the problem.
 */
export function subjectsOf(title) {
  const match = /^([^:]{1,60}):\s+(\S[\s\S]*)$/.exec(title ?? '');
  const names = match ? match[1].split(',').map((name) => name.trim()).filter(Boolean) : [];
  return names.length > 0 ? { names, problem: match[2] } : { names: [NO_COMMAND], problem: title ?? '' };
}

/** The set of words of four characters or more in a text, lowercased, without the stop words. */
export function problemWords(text) {
  const words = (text ?? '').toLowerCase().match(/[a-z0-9][a-z0-9.-]{3,}/g) ?? [];
  return new Set(words.map((word) => word.replace(/[.-]+$/, '')).filter((word) => word.length >= 4 && !STOP_WORDS.has(word)));
}

/** The share of two word sets' words that both hold (Jaccard), 0 when both are empty. */
export function similarity(a, b) {
  let shared = 0;
  for (const word of a) if (b.has(word)) shared += 1;
  const all = a.size + b.size - shared;
  return all === 0 ? 0 : shared / all;
}

/**
 * The issues of one command split by likely cause: two issues share one when their titles' problem words reach
 * CAUSE_THRESHOLD, and so does each issue linked to either through such pairs. The causes come largest first, then by
 * their oldest issue; each cause's issues come oldest first.
 */
export function groupByCause(issues) {
  const words = issues.map((issue) => problemWords(subjectsOf(issue.title).problem));
  const parent = issues.map((_, index) => index);
  const root = (index) => (parent[index] === index ? index : (parent[index] = root(parent[index])));
  for (let i = 0; i < issues.length; i += 1) {
    for (let j = i + 1; j < issues.length; j += 1) {
      if (similarity(words[i], words[j]) >= CAUSE_THRESHOLD) parent[root(j)] = root(i);
    }
  }
  const causes = new Map();
  issues.forEach((issue, index) => {
    const key = root(index);
    if (!causes.has(key)) causes.set(key, []);
    causes.get(key).push(issue);
  });
  const sorted = [...causes.values()].map((cause) => cause.sort((a, b) => a.number - b.number));
  return sorted.sort((a, b) => b.length - a.length || a[0].number - b[0].number);
}

/**
 * The issues grouped by each command or file their titles name, an issue naming two in both: [{ name, causes }],
 * the command with the most issues first, then by name.
 */
export function groupByCommand(issues) {
  const commands = new Map();
  for (const issue of issues) {
    for (const name of subjectsOf(issue.title).names) {
      if (!commands.has(name)) commands.set(name, []);
      commands.get(name).push(issue);
    }
  }
  const groups = [...commands].map(([name, members]) => ({ name, count: members.length, causes: groupByCause(members) }));
  return groups.sort((a, b) => b.count - a.count || a.name.localeCompare(b.name));
}

/**
 * The release that shipped the fix for an issue: the first release, drafts aside, published at or after the time the
 * issue was closed as completed. Undefined for an open issue, one closed as not planned, or one no release followed.
 */
export function fixRelease(issue, releases) {
  if (issue.state !== 'closed' || issue.state_reason !== 'completed' || !issue.closed_at) return undefined;
  const closed = Date.parse(issue.closed_at);
  const after = releases.filter((release) => !release.draft && Date.parse(release.published_at) >= closed);
  return after.sort((a, b) => Date.parse(a.published_at) - Date.parse(b.published_at))[0];
}

/**
 * The fixes that didn't hold: each issue opened after the release that shipped the fix for an earlier issue of the
 * same likely cause, as { issue, earlier, release }, naming the earlier issue whose fix shipped last. Each issue comes
 * once, the newest first.
 */
export function findRegressions(groups, releases) {
  const found = new Map();
  for (const group of groups) {
    for (const cause of group.causes) {
      for (const earlier of cause) {
        const release = fixRelease(earlier, releases);
        if (!release) continue;
        for (const issue of cause) {
          if (issue === earlier || Date.parse(issue.created_at) <= Date.parse(release.published_at)) continue;
          const known = found.get(issue.number);
          if (!known || Date.parse(release.published_at) > Date.parse(known.release.published_at)) found.set(issue.number, { issue, earlier, release });
        }
      }
    }
  }
  return [...found.values()].sort((a, b) => b.issue.number - a.issue.number);
}

/** The likely duplicates: each pair of one cause whose titles' problem words reach DUPLICATE_THRESHOLD, once each. */
export function findDuplicates(groups) {
  const pairs = new Map();
  // Each issue's problem words, built once per issue, though it is compared with every other issue of its cause.
  const words = new Map();
  const wordsOf = (issue) => {
    if (!words.has(issue)) words.set(issue, problemWords(subjectsOf(issue.title).problem));
    return words.get(issue);
  };
  for (const group of groups) {
    for (const cause of group.causes) {
      for (let i = 0; i < cause.length; i += 1) {
        for (let j = i + 1; j < cause.length; j += 1) {
          const [a, b] = [cause[i], cause[j]];
          const score = similarity(wordsOf(a), wordsOf(b));
          if (score >= DUPLICATE_THRESHOLD) pairs.set(`${a.number}-${b.number}`, [a, b]);
        }
      }
    }
  }
  return [...pairs.values()];
}

const link = (issue) => `[#${issue.number}](${issue.html_url})`;
const item = (issue) => `${link(issue)} ${(issue.title ?? '').replace(/\s+/g, ' ').trim()} (${issue.state})`;

/**
 * The digest as Markdown: the window and the issues kept, the fixes that didn't hold first, then the likely
 * duplicates, then each command with its likely causes, a cause of two or more issues named as one.
 */
export function formatDigest({ repo, from, to, kept, left, loginKnown, groups, regressions, duplicates }) {
  const lines = [`## Feedback digest: ${repo}`, ''];
  lines.push(`The \`feedback\` issues opened from ${from} to ${to}: ${kept} kept, ${left} left out because neither the project's own people nor this run's login wrote them.`);
  if (!loginKnown) lines.push('', "The run's login couldn't be read, so only issues by an owner, member or collaborator are kept.");
  lines.push('', '### Fixes that didn\'t hold', '');
  if (regressions.length === 0) lines.push('- none');
  for (const { issue, earlier, release } of regressions) {
    lines.push(`- ${item(issue)}, opened after ${release.tag_name} (${release.published_at.slice(0, 10)}) shipped the fix for ${link(earlier)}, of the same likely cause`);
  }
  lines.push('', '### Likely duplicates', '');
  if (duplicates.length === 0) lines.push('- none');
  for (const [a, b] of duplicates) lines.push(`- ${item(a)} and ${item(b)}`);
  lines.push('', '### By command', '');
  if (groups.length === 0) lines.push('- none');
  for (const group of groups) {
    lines.push(`- **${group.name}**: ${group.count}`);
    for (const cause of group.causes) {
      if (cause.length === 1) lines.push(`  - ${item(cause[0])}`);
      else lines.push(`  - Likely one cause, ${cause.length} issues: ${cause.map(item).join('; ')}`);
    }
  }
  return `${lines.join('\n')}\n`;
}

const USAGE = 'Usage: node tools/feedback-digest.mjs --repo <owner/name> [--days <n>] [--comment <issue number>]';
const OWN_PEOPLE = ['OWNER', 'MEMBER', 'COLLABORATOR'];
const PAGE_SIZE = 100;
const DAY_MS = 24 * 3600000;
const MAX_COMMENT = 65000;
// Why a gh call failed: its error output, or its exit code when it printed none.
const whyFailed = (result) => (result.stderr ?? '').trim() || `gh exited with code ${result.code}`;

export async function main(argv, { gh, log, now = () => Date.now() }) {
  let values;
  try {
    ({ values } = parseArgs({ args: argv, options: { repo: { type: 'string' }, days: { type: 'string', default: '180' }, comment: { type: 'string' }, help: { type: 'boolean', default: false } } }));
  } catch (error) {
    log(error.message);
    log(USAGE);
    return 1;
  }
  if (values.help) {
    log(USAGE);
    return 0;
  }
  const { repo, days, comment } = values;
  const invalid =
    !/^[A-Za-z0-9][A-Za-z0-9-]*\/(?!\.\.?$)[A-Za-z0-9._][A-Za-z0-9._-]*$/.test(repo ?? '') ||
    !(/^\d+$/.test(days) && Number(days) >= 1 && Number(days) <= 3650) ||
    (comment !== undefined && !/^[1-9]\d*$/.test(comment));
  if (invalid) {
    log(USAGE);
    return 1;
  }
  if (gh(['auth', 'status', '--hostname', 'github.com']).code !== 0) {
    log("gh isn't signed in to github.com: run gh auth login.");
    return 1;
  }

  // One GET through gh api: { body } with the parsed JSON, or { why } when the call failed or the answer isn't JSON.
  const get = (path) => {
    const result = gh(['api', path]);
    if (result.code !== 0) return { why: whyFailed(result) };
    try {
      return { body: JSON.parse(result.stdout) };
    } catch {
      return { why: 'an answer that is not JSON' };
    }
  };
  // Every item of a list, PAGE_SIZE at a time until a short page, or until stop is true of a page's last item.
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

  const since = now() - Number(days) * DAY_MS;
  const listed = readAll(`repos/${repo}/issues?labels=feedback&state=all&sort=created&direction=desc`, (issue) => Date.parse(issue?.created_at) < since);
  if (listed.why) {
    log(`Couldn't read ${repo}'s feedback issues: ${listed.why}`);
    return 1;
  }
  const releases = readAll(`repos/${repo}/releases`);
  if (releases.why) {
    log(`Couldn't read ${repo}'s releases: ${releases.why}`);
    return 1;
  }
  const user = get('user');
  const login = user.why ? undefined : user.body?.login;
  const opened = listed.items.filter((issue) => !issue?.pull_request && Date.parse(issue?.created_at) >= since);
  const own = opened.filter((issue) => OWN_PEOPLE.includes(issue.author_association) || (login !== undefined && issue.user?.login === login));
  const groups = groupByCommand(own);
  const digest = formatDigest({
    repo,
    from: new Date(since).toISOString().slice(0, 10),
    to: new Date(now()).toISOString().slice(0, 10),
    kept: own.length,
    left: opened.length - own.length,
    loginKnown: login !== undefined,
    groups,
    regressions: findRegressions(groups, releases.items),
    duplicates: findDuplicates(groups),
  });
  log(digest.trimEnd());
  if (comment === undefined) return 0;
  if (digest.length > MAX_COMMENT) {
    log(`The digest is ${digest.length} characters, over the ${MAX_COMMENT} a comment holds: run it with a smaller --days.`);
    return 1;
  }
  const posted = gh(['api', `repos/${repo}/issues/${comment}/comments`, '--input', '-'], JSON.stringify({ body: digest }));
  if (posted.code !== 0) {
    log(`Couldn't post the digest on ${repo}#${comment}: ${whyFailed(posted)}`);
    return 1;
  }
  let url;
  try {
    url = JSON.parse(posted.stdout)?.html_url;
  } catch {
    url = undefined;
  }
  log(`Posted the digest: ${url ?? `on ${repo}#${comment}`}`);
  return 0;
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
  process.exitCode = await main(process.argv.slice(2), { gh: (args, input) => runGh(args, input), log: (line) => console.log(line) });
}
