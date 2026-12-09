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

/** The issue numbers of this repository that the description's Closes, Fixes or Resolves lines name, each once. */
export function closingIssues(body, repo) {
  const numbers = [];
  for (const line of String(body ?? '').split(/\r?\n/)) {
    const match = /^(?:closes|fixes|resolves) ([A-Za-z0-9._/-]*)#(\d+)\b/i.exec(line.trim());
    if (!match) continue;
    if (match[1] !== '' && match[1].toLowerCase() !== String(repo).toLowerCase()) continue;
    const number = Number(match[2]);
    if (!numbers.includes(number)) numbers.push(number);
  }
  return numbers;
}

/** The re-planned steps are the union of the description's `Re-planned steps:` line and the `Re-plan step <N>` commits. */
export function replannedSteps(body, subjects) {
  const steps = new Set();
  const line = /^Re-planned steps: (\d+(?:, \d+)*)\.?[ \t]*\r?$/m.exec(String(body ?? ''));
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
  if (reason.length > 120) reason = `${reason.slice(0, 117)}...`;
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
