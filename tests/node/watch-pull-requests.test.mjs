// Tests workflow/watch-pull-requests.mjs with stand-ins for gh, the clock and the sleep, and runs the script itself.
// tests/Test-Template.ps1 runs it: node --test tests/node/watch-pull-requests.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, linkSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { call, CALL_TIMEOUT_MS, CallError, EXIT_CODES, formatCommitReport, formatReport, parseArgs, readPull, USAGE, watch, watchCommit } from '../../workflow/watch-pull-requests.mjs';

const script = fileURLToPath(new URL('../../workflow/watch-pull-requests.mjs', import.meta.url));
const SHA = '0123456789abcdef0123456789abcdef01234567';
const SINCE = '2026-12-26T12:00:00Z';
const BEFORE = '2026-12-26T11:59:59Z';
const AFTER = '2026-12-26T12:00:01Z';
const base = 'repos/{owner}/{repo}';
const paged = (path) => (page) => `api ${path}${path.includes('?') ? '&' : '?'}per_page=100&page=${page}`;
const calls = {
  pull: `api ${base}/pulls/7`, reviews: paged(`${base}/pulls/7/reviews`), issueComments: paged(`${base}/issues/7/comments?since=${SINCE}`),
  reviewComments: paged(`${base}/pulls/7/comments?since=${SINCE}`), runs: paged(`${base}/commits/${SHA}/check-runs`),
};

// A stand-in for gh: the arguments, joined by spaces, name the answer; an Error or a missing answer fails the call.
function standIn(answers) {
  const gh = (args) => {
    const key = args.join(' ');
    gh.log.push(key);
    const answer = answers[key];
    if (answer === undefined || answer instanceof Error) throw new CallError(`gh ${key}`, answer?.message ?? 'no answer');
    return answer;
  };
  gh.log = [];
  return gh;
}

// The answers for a read of pull request 7 with nothing new; over replaces any.
function answers({ pull = {}, reviews = [], issueComments = [], reviewComments = [], runs = [], eol = '\n', over = {} } = {}) {
  const json = (value) => JSON.stringify(value, null, 1).replaceAll('\n', eol);
  return {
    [calls.pull]: json({ state: 'open', merged: false, mergeable_state: 'clean', updated_at: AFTER, head: { sha: SHA }, ...pull }),
    [calls.reviews(1)]: json(reviews), [calls.issueComments(1)]: json(issueComments), [calls.reviewComments(1)]: json(reviewComments),
    [calls.runs(1)]: json({ total_count: runs.length, check_runs: runs }), ...over,
  };
}
const pull7 = { name: '7', repo: '{owner}/{repo}', number: 7, since: Date.parse(SINCE) };
const read = (given) => readPull(pull7, standIn(answers(given)));
const comment = (updated, body = 'Please rename it.') => ({ updated_at: updated, body });
const done = (completed, conclusion = 'success') => ({ status: 'completed', completed_at: completed, conclusion });
const queued = { status: 'queued', completed_at: null, conclusion: null };

test('parseArgs takes --until and each pull request, by number or as owner/repo#number, and refuses anything else', () => {
  assert.deepEqual(parseArgs(['--until', AFTER, `7@${SINCE}`, `o-1/r.x_y#12@${BEFORE}`]), {
    until: Date.parse(AFTER), pulls: [pull7, { name: 'o-1/r.x_y#12', repo: 'o-1/r.x_y', number: 12, since: Date.parse(BEFORE) }],
  });
  for (const bad of ['7', `0@${SINCE}`, '7@2026-12-26T12:00:00.123Z', `-o/r#7@${SINCE}`, `o/-r#7@${SINCE}`, `o/..#7@${SINCE}`,
    `o/.#7@${SINCE}`, `o/r/x#7@${SINCE}`, `o#7@${SINCE}`]) {
    assert.equal(parseArgs(['--until', AFTER, bad]), null, bad);
  }
  for (const argv of [[], ['--until', AFTER], ['--until', '2026-12-26 12:00:00', `7@${SINCE}`], ['--since', AFTER, `7@${SINCE}`]]) {
    assert.equal(parseArgs(argv), null, argv.join(' '));
  }
});

test('parseArgs refuses a time of the right shape that names no date, which would never let the limit pass', () => {
  for (const time of ['2026-13-45T99:99:99Z', '2026-12-26T25:00:00Z']) {
    assert.equal(parseArgs(['--until', time, `7@${SINCE}`]), null, `--until ${time}`);
    assert.equal(parseArgs(['--until', AFTER, `7@${time}`]), null, `7@${time}`);
  }
});

test('parseArgs takes --until and one --commit of 40 hexadecimal digits, in either case, and refuses anything else', () => {
  assert.deepEqual(parseArgs(['--until', AFTER, '--commit', SHA.toUpperCase()]), { until: Date.parse(AFTER), commit: SHA });
  for (const rest of [['--commit'], ['--commit', SHA.slice(1)], ['--commit', `${SHA}0`], ['--commit', 'main'], ['--commit', SHA, SHA],
    ['--commit', SHA, `7@${SINCE}`], [`7@${SINCE}`, '--commit', SHA]]) {
    assert.equal(parseArgs(['--until', AFTER, ...rest]), null, rest.join(' '));
  }
  assert.equal(parseArgs(['--until', '2026-13-45T99:99:99Z', '--commit', SHA]), null);
});

test('a read with nothing at or after the time it was checked has no event, and reads every list once', () => {
  const gh = standIn(answers({ reviews: [{ submitted_at: BEFORE, body: 'Fine.' }, { submitted_at: null, body: '' }],
    issueComments: [comment(BEFORE)], runs: [done(BEFORE)] }));
  assert.deepEqual(readPull(pull7, gh), { events: [], pending: false, key: `${SHA} ${AFTER} clean` });
  assert.deepEqual(gh.log, [calls.pull, calls.reviews(1), calls.issueComments(1), calls.reviewComments(1), calls.runs(1)]);
});

test('each kind of event is found, in the order the events list gives them', () => {
  assert.deepEqual(read({ reviews: [{ submitted_at: SINCE, body: '' }] }).events, ['review']);
  assert.deepEqual(read({ issueComments: [comment(AFTER)] }).events, ['comment']);
  assert.deepEqual(read({ reviewComments: [comment(AFTER)] }).events, ['comment']);
  assert.deepEqual(read({ runs: [done(AFTER)] }).events, ['check']);
  assert.deepEqual(read({ pull: { mergeable_state: 'dirty' } }).events, ['conflict']);
  assert.deepEqual(read({ pull: { mergeable_state: 'behind' }, issueComments: [comment(AFTER)] }).events, ['comment', 'behind']);
  assert.deepEqual(read({ pull: { state: 'closed', merged: true } }).events, ['merged']);
  assert.deepEqual(read({ pull: { state: 'closed' } }).events, ['closed']);
});

test('a review or comment whose body starts with Autopilot: or / is no event, and a queued check run is pending', () => {
  const result = read({ reviews: [{ submitted_at: AFTER, body: 'Autopilot: fixed in abc.' }], issueComments: [comment(AFTER, '/review')],
    reviewComments: [comment(AFTER, '  Autopilot: not changed')], runs: [queued] });
  assert.deepEqual(result, { events: [], pending: true, key: `${SHA} ${AFTER} clean` });
});

test('a check run that completes while another is pending is an event only when it failed', () => {
  for (const conclusion of ['success', 'neutral', 'skipped', 'cancelled', 'stale', null]) {
    const result = read({ runs: [done(AFTER, conclusion), queued] });
    assert.deepEqual([result.events, result.pending], [[], true], `${conclusion}`);
  }
  for (const conclusion of ['failure', 'timed_out', 'startup_failure', 'action_required']) {
    assert.deepEqual(read({ runs: [queued, done(AFTER, conclusion)] }).events, ['check'], conclusion);
  }
});

test('the last check run to complete is an event whatever it concluded, and one without a conclusion key fails the read', () => {
  assert.deepEqual(read({ runs: [done(BEFORE), done(SINCE)] }).events, ['check']);
  assert.deepEqual(read({ runs: [done(BEFORE, 'failure'), done(BEFORE)] }).events, []);
  assert.throws(() => read({ runs: [{ status: 'completed', completed_at: AFTER }] }), CallError);
});

test('each paged read takes a second page when the first holds 100, and finds an event there', () => {
  const full = (item) => Array.from({ length: 100 }, () => item);
  for (const [event, at, old, last] of [['review', calls.reviews, { submitted_at: BEFORE, body: '' }, { submitted_at: AFTER, body: '' }],
    ['comment', calls.issueComments, comment(BEFORE), comment(AFTER)], ['comment', calls.reviewComments, comment(BEFORE), comment(AFTER)]]) {
    const over = { [at(1)]: JSON.stringify(full(old)), [at(2)]: JSON.stringify([last]) };
    assert.deepEqual(readPull(pull7, standIn(answers({ over }))).events, [event]);
  }
  const runs = (list) => JSON.stringify({ total_count: 101, check_runs: list });
  const over = { [calls.runs(1)]: runs(full(done(BEFORE))), [calls.runs(2)]: runs([done(AFTER)]) };
  assert.deepEqual(readPull(pull7, standIn(answers({ over }))).events, ['check']);
});

test('answers with CRLF line endings read as answers with LF', () => {
  assert.deepEqual(read({ eol: '\r\n', issueComments: [comment(AFTER)] }).events, ['comment']);
});

test('a page of 99 is the last page of each paged read', () => {
  const full = (item) => Array.from({ length: 99 }, () => item);
  const gh = standIn(answers({ over: {
    [calls.reviews(1)]: JSON.stringify(full({ submitted_at: BEFORE, body: '' })),
    [calls.issueComments(1)]: JSON.stringify(full(comment(BEFORE))),
    [calls.reviewComments(1)]: JSON.stringify(full(comment(BEFORE))),
    [calls.runs(1)]: JSON.stringify({ total_count: 99, check_runs: full(done(BEFORE)) }),
  } }));
  assert.deepEqual(readPull(pull7, gh).events, []);
  assert.deepEqual(gh.log, [calls.pull, calls.reviews(1), calls.issueComments(1), calls.reviewComments(1), calls.runs(1)]);
});

// call() runs the gh first on PATH: this test puts a link to, or a copy of, this node under that name first there,
// so node's own options as arguments make it print, fail or hang as each case needs.
test('call returns what gh prints and fails, naming the command, when gh cannot start, exits or runs past its timeout', () => {
  assert.equal(CALL_TIMEOUT_MS, 120_000);
  const bin = mkdtempSync(join(tmpdir(), 'watch-gh-'));
  const empty = mkdtempSync(join(tmpdir(), 'watch-no-gh-'));
  const standIn = join(bin, process.platform === 'win32' ? 'gh.exe' : 'gh');
  try { linkSync(process.execPath, standIn); } catch { copyFileSync(process.execPath, standIn); }
  const pathKey = Object.keys(process.env).find((key) => key.toUpperCase() === 'PATH') ?? 'PATH';
  const saved = process.env[pathKey];
  const fails = (args, message, timeout) => assert.throws(() => call(args, timeout),
    (error) => error instanceof CallError && error.call === `gh ${args.join(' ')}` && message.test(error.message), args.join(' '));
  try {
    process.env[pathKey] = `${bin}${delimiter}${saved ?? ''}`;
    assert.equal(call(['-e', 'process.stdout.write("ok")']), 'ok');
    fails(['-e', 'console.error("\\n  boom  \\nsecond"); process.exit(3)'], /^boom$/);
    fails(['-e', 'process.exit(3)'], /^exited 3$/);
    fails(['-e', 'setTimeout(() => {}, 30000)'], /^timed out after 1\.5 s$/, 1500);
    process.env[pathKey] = empty;
    fails(['api', 'repos/{owner}/{repo}/pulls/7'], /ENOENT/);
  } finally {
    if (saved === undefined) delete process.env[pathKey]; else process.env[pathKey] = saved;
    rmSync(bin, { recursive: true, force: true, maxRetries: 5 });
    rmSync(empty, { recursive: true, force: true, maxRetries: 5 });
  }
});

test('a read that fails, or answers something that is not the list or pull request it reads, is a failed call', () => {
  for (const over of [{ [calls.pull]: new Error('HTTP 502') }, { [calls.pull]: 'not json' }, { [calls.runs(1)]: '[]' },
    { [calls.reviews(1)]: JSON.stringify([{ body: 1 }]) }, { [calls.pull]: JSON.stringify({ state: 'open' }) }]) {
    assert.throws(() => readPull(pull7, standIn(answers({ over }))), CallError);
  }
});

test('an answer that is not JSON fails with the parse error, never as a missing pull request', () => {
  const gh = standIn(answers({ over: { [calls.pull]: 'not json' } }));
  assert.throws(() => readPull(pull7, gh), (error) => error instanceof CallError && error.call === `gh ${calls.pull}`
    && /^unexpected answer: not JSON \(.+\)$/.test(error.message), 'the parse error is named');
});

// Watches pull request 7 with a clock the sleep moves on; each read takes the next of reads, and returns the result
// and each sleep in seconds.
async function watchWith(reads, until = 3600) {
  let clock = 0;
  const sleeps = [];
  const read = () => {
    const next = reads.shift() ?? { events: [], pending: false, key: 'k' };
    if (next instanceof Error) throw next;
    return next;
  };
  const sleep = async (seconds) => { sleeps.push(seconds); clock += seconds * 1000; };
  return { result: await watch({ until: until * 1000, pulls: [pull7] }, { read, sleep, now: () => clock }), sleeps };
}
const quiet = (key, pending = false) => ({ events: [], pending, key });

test('the watch waits 60 seconds, doubles up to 300 while nothing moves, and ends at the limit with every pull request none', async () => {
  const { result, sleeps } = await watchWith([], 1500);
  assert.deepEqual(sleeps, [60, 120, 240, 300, 300, 300, 180]);
  assert.equal(formatReport(result), 'state=limit\npull=7\tnone\n');
});

test('the watch drops back to 60 when the key changes or a check run is pending', async () => {
  const { sleeps } = await watchWith([quiet('a'), quiet('a'), quiet('b'), quiet('b', true), quiet('b')], 600);
  assert.deepEqual(sleeps, [60, 120, 240, 60, 60, 60]);
});

test('the watch ends at the first read with an event and prints each pull request\'s events', async () => {
  const { result, sleeps } = await watchWith([quiet('k'), { events: ['comment', 'check'], pending: false, key: 'k' }]);
  assert.deepEqual(sleeps, [60, 120]);
  assert.equal(formatReport(result), 'state=events\npull=7\tcomment,check\n');
});

test('a failed read ends the watch as failed, never as nothing new, and names the call', async () => {
  const { result } = await watchWith([new CallError('gh api repos/{owner}/{repo}/pulls/7', 'HTTP 502\tBad gateway')]);
  assert.equal(formatReport(result), 'state=failed\npull=7\tfailed\nerror=gh api repos/{owner}/{repo}/pulls/7\t"HTTP 502\\tBad gateway"\n');
  assert.equal(EXIT_CODES[result.state], 21);
});

// Watches pull requests 7 and 8 as watchWith does; each read of a pull request takes the next of its own reads.
async function watchBoth(reads7, reads8, until = 3600) {
  let clock = 0;
  const sleeps = [];
  const reads = { 7: reads7, 8: reads8 };
  const read = (pull) => {
    const next = reads[pull.name].shift() ?? quiet(`k${pull.name}`);
    if (next instanceof Error) throw next;
    return next;
  };
  const sleep = async (seconds) => { sleeps.push(seconds); clock += seconds * 1000; };
  const pull8 = { ...pull7, name: '8', number: 8 };
  return { result: await watch({ until: until * 1000, pulls: [pull7, pull8] }, { read, sleep, now: () => clock }), sleeps };
}

test('the watch of two pull requests keeps a key for each, drops back to 60 when one moves, and prints a line for each', async () => {
  const { result, sleeps } = await watchBoth([quiet('a'), quiet('a'), quiet('a'), quiet('b')],
    [quiet('x'), quiet('x'), quiet('x'), quiet('x'), { events: ['comment'], pending: false, key: 'x' }]);
  assert.deepEqual(sleeps, [60, 120, 240, 300, 60]);
  assert.equal(formatReport(result), 'state=events\npull=7\tnone\npull=8\tcomment\n');
});

test('the watch of two pull requests ends as failed when either read fails, and still reads and prints the other', async () => {
  const failed = (number) => new CallError(`gh api repos/{owner}/{repo}/pulls/${number}`, 'HTTP 502');
  const first = await watchBoth([failed(7)], [{ events: ['comment'], pending: false, key: 'x' }]);
  assert.equal(formatReport(first.result), 'state=failed\npull=7\tfailed\npull=8\tcomment\nerror=gh api repos/{owner}/{repo}/pulls/7\tHTTP 502\n');
  const second = await watchBoth([quiet('a')], [failed(8)]);
  assert.equal(formatReport(second.result), 'state=failed\npull=7\tnone\npull=8\tfailed\nerror=gh api repos/{owner}/{repo}/pulls/8\tHTTP 502\n');
});

// Watches a commit with a clock the sleep moves on; each check takes the next of checks, the last one again after them,
// and returns the result, each sleep in seconds and how many checks ran.
async function watchCommitWith(checks, until = 7200) {
  let clock = 0;
  let count = 0;
  const sleeps = [];
  const check = ({ commit }) => {
    assert.equal(commit, SHA);
    count += 1;
    return { commit, ...checks[Math.min(count, checks.length) - 1] };
  };
  const sleep = async (seconds) => { sleeps.push(seconds); clock += seconds * 1000; };
  return { result: await watchCommit({ until: until * 1000, commit: SHA }, { check, sleep, now: () => clock }), sleeps, count };
}
const running = { state: 'waits', running: [['https://github.com/o/r/actions/runs/1', 'in_progress']] };
const waiting = { state: 'waits', waiting: [['.github/workflows/ci.yml']] };
const passed = { state: 'runs' };

test('the watch of a commit ends once two checks in a row give runs, and a check between them starts the count again', async () => {
  const two = await watchCommitWith([running, passed, passed]);
  assert.deepEqual(two.sleeps, [60, 60, 60]);
  assert.equal(formatCommitReport(two.result), `state=runs\ncommit=${SHA}\n`);
  const broken = await watchCommitWith([passed, running, passed, passed]);
  assert.deepEqual([broken.result.state, broken.count], ['runs', 4]);
});

test('the watch of a commit checks every 60 seconds while a run is running or a line changes, and else doubles its wait up to 300', async () => {
  assert.deepEqual((await watchCommitWith([running, running, running], 200)).sleeps, [60, 60, 60, 20]);
  assert.deepEqual((await watchCommitWith([waiting], 1500)).sleeps, [60, 120, 240, 300, 300, 300, 180]);
  assert.deepEqual((await watchCommitWith([waiting, waiting, { state: 'waits' }, { state: 'waits' }], 600)).sleeps, [60, 120, 240, 60, 120]);
});

test('the watch of a commit ends at the first check that gives stopped, with its lines, a failed call\'s included', async () => {
  const failed = await watchCommitWith([running, { state: 'stopped', failed: [['https://github.com/o/r/actions/runs/1', 'ci.yml', '1']], running: [['u', 'queued']] }]);
  assert.equal(formatCommitReport(failed.result), `state=stopped\ncommit=${SHA}\nfailed=https://github.com/o/r/actions/runs/1\tci.yml\t1\nrunning=u\tqueued\n`);
  const error = await watchCommitWith([passed, { state: 'stopped', error: [['git fetch origin', 'no route']] }]);
  assert.equal(formatCommitReport(error.result), `state=stopped\ncommit=${SHA}\nerror=git fetch origin\tno route\n`);
  assert.equal(EXIT_CODES[error.result.state], 21);
});

test('the watch of a commit makes its last check at the limit, prints what still holds it, and ends as limit', async () => {
  const { result, sleeps, count } = await watchCommitWith([waiting, waiting, running], 200);
  assert.deepEqual([sleeps, count], [[60, 120, 20], 3]);
  assert.equal(formatCommitReport(result), `state=limit\ncommit=${SHA}\nrunning=https://github.com/o/r/actions/runs/1\tin_progress\n`);
  assert.equal(EXIT_CODES[result.state], 20);
});

test('the watch of a commit whose limit has passed checks once, and confirms a check that gives runs with a second', async () => {
  const held = await watchCommitWith([running], 0);
  assert.deepEqual([held.result.state, held.sleeps, held.count], ['limit', [], 1]);
  const green = await watchCommitWith([passed], 0);
  assert.deepEqual([green.result.state, green.sleeps, green.count], ['runs', [60], 2]);
  const late = await watchCommitWith([passed, running], 0);
  assert.deepEqual([late.result.state, late.count], ['limit', 2]);
});

test('the script checks a commit through the check beside it, and exits 21 with state=stopped when a call fails', () => {
  const folder = mkdtempSync(join(tmpdir(), 'watch-commit-'));
  try {
    const result = spawnSync(process.execPath, [script, '--until', BEFORE, '--commit', SHA], { cwd: folder, encoding: 'utf8', timeout: 30_000 });
    assert.equal(result.status, 21, result.stderr);
    assert.match(result.stdout, new RegExp(`^state=stopped\\ncommit=${SHA}\\nerror=git fetch origin\\t.+\\n$`));
  } finally {
    rmSync(folder, { recursive: true, force: true, maxRetries: 5 });
  }
});

test('the script exits 20 with state=limit once the wait limit has passed, and 2 with the usage on a bad argument', () => {
  const run = (args) => spawnSync(process.execPath, [script, ...args], { cwd: tmpdir(), encoding: 'utf8', timeout: 30_000 });
  const limit = run(['--until', BEFORE, `7@${SINCE}`, `o/r#8@${SINCE}`]);
  assert.equal(limit.status, 20, limit.stderr);
  assert.equal(limit.stdout, 'state=limit\npull=7\tnone\npull=o/r#8\tnone\n');
  const usage = run(['--until', BEFORE]);
  assert.deepEqual([usage.status, usage.stdout, usage.stderr], [2, '', `${USAGE}\n`]);
});

// The stand-in gh is a link to, or a copy of, this node; the module NODE_OPTIONS preloads answers each gh api call from
// answers.json beside it, and fails one it holds no answer for, only in a process with that name.
test('the script exits 0 with state=events when a read finds one, and 21 with state=failed when a read fails', () => {
  const bin = mkdtempSync(join(tmpdir(), 'watch-script-'));
  try {
    const gh = join(bin, process.platform === 'win32' ? 'gh.exe' : 'gh');
    try { linkSync(process.execPath, gh); } catch { copyFileSync(process.execPath, gh); }
    const preload = join(bin, 'answer.cjs');
    writeFileSync(preload, [
      "const { basename, join } = require('node:path');",
      "if (/^gh(\\.exe)?$/i.test(basename(process.execPath))) {",
      "  const answer = JSON.parse(require('node:fs').readFileSync(join(__dirname, 'answers.json'), 'utf8'))[`api ${process.argv.at(-1)}`];",
      "  if (answer === undefined) { process.stderr.write('HTTP 404: Not Found\\n'); process.exit(1); }",
      '  process.stdout.write(answer);',
      '  process.exit(0);',
      '}',
      ''].join('\n'));
    const pathKey = Object.keys(process.env).find((key) => key.toUpperCase() === 'PATH') ?? 'PATH';
    const env = { ...process.env, [pathKey]: `${bin}${delimiter}${process.env[pathKey] ?? ''}`,
      NODE_OPTIONS: `--require "${preload.replaceAll('\\', '/')}"` };
    const run = (given) => {
      writeFileSync(join(bin, 'answers.json'), JSON.stringify(given));
      const until = new Date(Math.ceil((Date.now() + 3000) / 1000) * 1000).toISOString().replace('.000Z', 'Z');
      return spawnSync(process.execPath, [script, '--until', until, `7@${SINCE}`], { cwd: bin, env, encoding: 'utf8', timeout: 30_000 });
    };
    const events = run(answers({ pull: { mergeable_state: 'dirty' } }));
    assert.deepEqual([events.status, events.stdout], [0, 'state=events\npull=7\tconflict\n'], events.stderr);
    const failed = run({});
    assert.deepEqual([failed.status, failed.stdout],
      [21, `state=failed\npull=7\tfailed\nerror=gh ${calls.pull}\tHTTP 404: Not Found\n`], failed.stderr);
  } finally {
    rmSync(bin, { recursive: true, force: true, maxRetries: 5 });
  }
});
