// Tests template/.template/check-default-branch.mjs with stand-ins for git and gh: each is a link to, or a copy of,
// this node, and the module NODE_OPTIONS preloads answers each call in a process named git or gh from a file of
// answers, logs it, and leaves node itself alone. tests/Test-DefaultBranchCheck.ps1 runs it:
// node --test tests/node/check-default-branch.test.mjs
import { after, test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, linkSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { call, CallError, CALL_TIMEOUT_MS, checkFilter, classifyRuns, compilePattern, decideState, field, filterIncludes, formatReport, judgePush, MAX_COMMITS, MAX_FILES, readPushTrigger, UnreadableError, WAIT_MS } from '../../template/.template/check-default-branch.mjs';

const script = fileURLToPath(new URL('../../template/.template/check-default-branch.mjs', import.meta.url));
const SHA = '0123456789abcdef0123456789abcdef01234567';
const OTHER = 'fedcba9876543210fedcba9876543210fedcba98';
const root = mkdtempSync(join(tmpdir(), 'check-default-branch-'));
after(() => rmSync(root, { recursive: true, force: true, maxRetries: 5 }));

// Node makes the first argument an absolute path before the preload runs, so the stand-in takes its base name back.
const preload = join(root, 'stand-in.cjs');
writeFileSync(preload, `const { basename } = require('node:path');
const tool = /^(git|gh)(\\.exe)?$/i.exec(basename(process.execPath));
if (tool) {
  const fs = require('node:fs');
  const args = process.argv.slice(1);
  if (args.length) args[0] = basename(args[0]);
  const key = [tool[1].toLowerCase(), ...args].join(' ');
  fs.appendFileSync(process.env.STAND_IN_LOG, key + '\\n');
  const answer = JSON.parse(fs.readFileSync(process.env.STAND_IN_ANSWERS, 'utf8'))[key]
    ?? { stderr: 'no answer for: ' + key + '\\n', status: 97 };
  if (answer.sleep) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, answer.sleep);
  const write = (fd, text) => {
    const buffer = Buffer.from(text ?? '');
    for (let at = 0; at < buffer.length;) {
      try { at += fs.writeSync(fd, buffer, at); } catch (error) { if (error.code !== 'EAGAIN') throw error; }
    }
  };
  write(1, answer.stdout);
  write(2, answer.stderr);
  process.exit(answer.status ?? 0);
}
`);
function standIns(name, tools) {
  const bin = join(root, name);
  mkdirSync(bin);
  for (const tool of tools) {
    const standIn = join(bin, process.platform === 'win32' ? `${tool}.exe` : tool);
    try { linkSync(process.execPath, standIn); } catch { copyFileSync(process.execPath, standIn); }
  }
  return bin;
}
const bothBin = standIns('both', ['git', 'gh']);
const gitOnlyBin = standIns('git-only', ['git']);
const pathKey = Object.keys(process.env).find((key) => key.toUpperCase() === 'PATH') ?? 'PATH';

let cases = 0;
// Runs the script with the stand-ins and the answers given; returns its exit code, output and the calls it made.
function check(answers, args = [], { bin = bothBin, path = `${bin}${delimiter}${process.env[pathKey] ?? ''}` } = {}) {
  cases += 1;
  const dir = join(root, `case-${cases}`);
  mkdirSync(dir);
  const log = join(dir, 'calls.log');
  writeFileSync(log, '');
  writeFileSync(join(dir, 'answers.json'), JSON.stringify(answers));
  const env = {
    ...process.env, [pathKey]: path, NODE_OPTIONS: `--require "${preload.replaceAll('\\', '/')}"`,
    STAND_IN_ANSWERS: join(dir, 'answers.json'), STAND_IN_LOG: log,
  };
  const run = spawnSync(process.execPath, [script, ...args], { cwd: dir, env, encoding: 'utf8' });
  return { status: run.status, stdout: run.stdout, stderr: run.stderr, calls: readFileSync(log, 'utf8').split('\n').filter(Boolean) };
}

const runsCall = (page, sha = SHA) => `gh api repos/{owner}/{repo}/actions/runs?head_sha=${sha}&per_page=100&page=${page}`;
const treeCall = (sha = SHA) => `git ls-tree -z --name-only ${sha} .github/workflows/`;
const minutesAgo = (minutes) => new Date(Date.now() - minutes * 60_000).toISOString().replace(/\.\d{3}Z$/, 'Z');
const url = (id) => `https://github.com/o/r/actions/runs/${id}`;
function run(id, path, { event = 'push', status = 'completed', conclusion = 'success', number = 1, attempt = 1 } = {}) {
  return { id, html_url: url(id), path, event, status, conclusion, run_number: number, run_attempt: attempt };
}
const passing = (count, first = 1000) => Array.from({ length: count }, (_, i) => run(first + i, `.github/workflows/w${i}.yml`));

// The answers for a check of SHA: the git calls, one answer per page of runs and no workflow file; over replaces any.
function answers({ pages = [[run(1, '.github/workflows/ci.yml')]], date = minutesAgo(180), sha = SHA, eol = '\n', over = {} } = {}) {
  const map = {
    'git fetch origin': { stdout: '' },
    'git symbolic-ref --short refs/remotes/origin/HEAD': { stdout: `origin/main${eol}` },
    'git rev-parse origin/main': { stdout: `${SHA}${eol}` },
    [`git log -1 --format=%cI ${sha}`]: { stdout: `${date}${eol}` },
    [treeCall(sha)]: { stdout: '' },
  };
  pages.forEach((page, i) => { map[runsCall(i + 1, sha)] = { stdout: JSON.stringify({ total_count: 0, workflow_runs: page }) }; });
  return { ...map, ...over };
}
const gitCalls = ['git fetch origin', 'git symbolic-ref --short refs/remotes/origin/HEAD', 'git rev-parse origin/main', `git log -1 --format=%cI ${SHA}`];

test('a commit whose runs all passed, with success, skipped or neutral, prints state=runs and its commit, and exits 0', () => {
  const pages = [[run(1, '.github/workflows/a.yml'), run(2, '.github/workflows/b.yml', { conclusion: 'skipped' }), run(3, '.github/workflows/c.yml', { conclusion: 'neutral' })]];
  const result = check(answers({ pages }));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\n`);
  assert.deepEqual(result.calls, [...gitCalls, runsCall(1), treeCall()]);
});

test('each failed conclusion stops the line with a failed= line of the url, path and attempt, and exits 21', () => {
  const pages = [['failure', 'timed_out', 'startup_failure', 'cancelled', 'action_required'].map((conclusion, i) => run(i + 1, `.github/workflows/${conclusion}.yml`, { conclusion, attempt: i + 1 }))];
  const result = check(answers({ pages, over: { [jobsCall(4)]: { stdout: JSON.stringify({ total_count: 1, jobs: [{ id: 1 }] }) } } }));
  assert.equal(result.status, 21, result.stderr);
  assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\n`
    + `failed=${url(1)}\t.github/workflows/failure.yml\t1\nfailed=${url(2)}\t.github/workflows/timed_out.yml\t2\n`
    + `failed=${url(3)}\t.github/workflows/startup_failure.yml\t3\nfailed=${url(4)}\t.github/workflows/cancelled.yml\t4\n`
    + `failed=${url(5)}\t.github/workflows/action_required.yml\t5\n`);
});

test('a Dependabot update job is left out of every list and only a failed one is named, on a dependabot= line', () => {
  const path = 'dynamic/dependabot/dependabot-updates';
  const pages = [[run(1, '.github/workflows/ci.yml'), run(2, path, { event: 'dynamic', conclusion: 'failure' }),
    run(3, path, { event: 'dynamic', number: 2 }), run(4, path, { event: 'dynamic', status: 'in_progress', conclusion: null, number: 3 })]];
  const result = check(answers({ pages }));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\ndependabot=${url(2)}\n`);
});

test('a run of each event Stop the Line leaves out gets no line and is no run that counts', () => {
  const events = ['issue_comment', 'issues', 'pull_request_target', 'pull_request_review', 'pull_request_review_comment', 'discussion', 'discussion_comment'];
  const pages = [[run(1, '.github/workflows/ci.yml'), ...events.map((event, i) => run(i + 2, `.github/workflows/${event}.yml`, { event, conclusion: 'failure' }))]];
  const result = check(answers({ pages }));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\n`);
  const only = check(answers({ pages: [pages[0].slice(1)], date: minutesAgo(30) }));
  assert.equal(only.status, 20, only.stderr);
  assert.equal(only.stdout, `state=waits\ncommit=${SHA}\n`, 'with only left-out runs, no run counts yet');
});

test('a failed run is superseded only by a run of the same path with a higher run_number that completed with success', () => {
  const pages = [[
    run(1, '.github/workflows/a.yml', { conclusion: 'failure', number: 5 }), run(2, '.github/workflows/a.yml', { number: 6 }),
    run(3, '.github/workflows/b.yml', { conclusion: 'failure', number: 7 }), run(4, '.github/workflows/b.yml', { number: 6 }),
    run(5, '.github/workflows/c.yml', { conclusion: 'failure', number: 3 }), run(6, '.github/workflows/c.yml', { conclusion: 'failure', number: 4, attempt: 2 }),
    run(7, '.github/workflows/d.yml', { conclusion: 'failure', number: 2 }), run(8, '.github/workflows/d.yml', { status: 'in_progress', conclusion: null, number: 3 }),
    run(9, '.github/workflows/e.yml', { conclusion: 'failure', number: 1 }), run(10, '.github/workflows/f.yml', { number: 2 }),
  ]];
  const result = check(answers({ pages }));
  assert.equal(result.status, 21, result.stderr);
  assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\n`
    + `failed=${url(3)}\t.github/workflows/b.yml\t1\nfailed=${url(5)}\t.github/workflows/c.yml\t1\n`
    + `failed=${url(6)}\t.github/workflows/c.yml\t2\nfailed=${url(7)}\t.github/workflows/d.yml\t1\n`
    + `failed=${url(9)}\t.github/workflows/e.yml\t1\nrunning=${url(8)}\t.github/workflows/d.yml\tin_progress\n`);
});

const jobsCall = (id) => `gh api repos/{owner}/{repo}/actions/runs/${id}/jobs?filter=all&per_page=1`;
const laterCall = `git rev-list --reverse --first-parent ${SHA}..origin/main`;
const release = '.github/workflows/release.yml';
const queued = run(5, release, { conclusion: 'cancelled', number: 5 });
// The answers for a check of SHA, whose ci.yml passed and whose release.yml run is `cancelled`, a run with no job, when
// the default branch then gained the commit OTHER, whose runs are `later`; over replaces any answer.
const replaced = ({ cancelled = queued, later = [run(9, release, { number: 6 })], over = {} } = {}) => answers({
  pages: [[run(1, '.github/workflows/ci.yml'), cancelled]],
  over: {
    [jobsCall(5)]: { stdout: JSON.stringify({ total_count: 0, jobs: [] }) },
    [laterCall]: { stdout: `${OTHER}\n` },
    [runsCall(1, OTHER)]: { stdout: JSON.stringify({ total_count: later.length, workflow_runs: later }) },
    ...over,
  },
});

test('a push run cancelled before any job started stops nothing once a run of its workflow is on a later commit', () => {
  const result = check(replaced(), [SHA]);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\nsuperseded=${url(5)}\t${release}\t${url(9)}\n`, 'the cancelled run is superseded');
  assert.equal(result.status, 0, result.stderr);
});

test('a cancelled run keeps its failed= line unless it is a push run with no job that a later run replaced', () => {
  const failed = `state=stopped\ncommit=${SHA}\nfailed=${url(5)}\t${release}\t1\n`;
  const cases = {
    'a run with a job': { over: { [jobsCall(5)]: { stdout: JSON.stringify({ total_count: 1, jobs: [{ id: 1 }] }) } } },
    'no later commit': { over: { [laterCall]: { stdout: '' } } },
    'a later commit with no run of its workflow': { later: [run(9, '.github/workflows/ci.yml', { number: 6 })] },
    'a later run with no higher number': { later: [run(9, release, { number: 5 })] },
    'a later run cancelled itself': { later: [run(9, release, { number: 6, conclusion: 'cancelled' })] },
    'a later run of an event Stop the Line leaves out': { later: [run(9, release, { number: 6, event: 'issue_comment' })] },
    'a run no push started': { cancelled: run(5, release, { conclusion: 'cancelled', number: 5, event: 'workflow_dispatch' }) },
  };
  for (const [name, given] of Object.entries(cases)) {
    const result = check(replaced(given), [SHA]);
    assert.equal(result.stdout, failed, name);
    assert.equal(result.status, 21, name);
  }
});

test('the run that replaced a cancelled one can be on any later commit, read from the oldest, and need not have completed', () => {
  const third = 'a'.repeat(40);
  const running = run(12, release, { number: 7, status: 'queued', conclusion: null });
  const result = check(replaced({
    later: [run(9, release, { number: 6, conclusion: 'cancelled' })],
    over: { [laterCall]: { stdout: `${OTHER}\r\n${third}\r\n` }, [runsCall(1, third)]: { stdout: JSON.stringify({ workflow_runs: [running] }) } },
  }), [SHA]);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\nsuperseded=${url(5)}\t${release}\t${url(12)}\n`);
});

test('a failed read of what replaced a cancelled run leaves it failed and names the call', () => {
  for (const [key, answer, message] of [
    [jobsCall(5), { stderr: 'HTTP 500\n', status: 1 }, 'HTTP 500'],
    [jobsCall(5), { stdout: '{}' }, 'unexpected answer: no jobs list'],
    [laterCall, { stderr: 'fatal: boom\n', status: 128 }, 'fatal: boom'],
    [laterCall, { stdout: 'nothing like a commit\n' }, 'unexpected output: not a list of commits'],
    [runsCall(1, OTHER), { stderr: 'HTTP 502\n', status: 1 }, 'HTTP 502'],
  ]) {
    const result = check(replaced({ over: { [key]: answer } }), [SHA]);
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nfailed=${url(5)}\t${release}\t1\nerror=${key}\t${message}\n`, `${key} ${message}`);
    assert.equal(result.status, 21, key);
  }
});

test('a run that has not completed holds the line: state=waits, a running= line with its status, and exit 20', () => {
  const pages = [[run(1, '.github/workflows/ci.yml'), run(3, '.github/workflows/b.yml', { status: 'queued', conclusion: null }),
    run(2, '.github/workflows/a.yml', { status: 'in_progress', conclusion: null })]];
  const result = check(answers({ pages }));
  assert.equal(result.status, 20, result.stderr);
  assert.equal(result.stdout, `state=waits\ncommit=${SHA}\nrunning=${url(2)}\t.github/workflows/a.yml\tin_progress\nrunning=${url(3)}\t.github/workflows/b.yml\tqueued\n`);
});

test('with no run that counts, the commit waits until two hours after its committer date, a minute either side', () => {
  const pages = [[run(1, 'dynamic/dependabot/dependabot-updates', { event: 'dynamic' })]];
  const inside = check(answers({ pages, date: minutesAgo(119) }));
  assert.equal(inside.status, 20, inside.stderr);
  assert.equal(inside.stdout, `state=waits\ncommit=${SHA}\n`);
  const outside = check(answers({ pages, date: minutesAgo(121) }));
  assert.equal(outside.status, 0, outside.stderr);
  assert.equal(outside.stdout, `state=runs\ncommit=${SHA}\n`);
  const none = check(answers({ pages: [[]], date: minutesAgo(121) }));
  assert.equal(none.stdout, `state=runs\ncommit=${SHA}\n`, 'a commit with no run at all, past the two hours');
});

test('it reads a second page when the first holds 100 runs, and no page after one that holds fewer', () => {
  const failedOnTwo = check(answers({ pages: [passing(100), [run(1, '.github/workflows/late.yml', { conclusion: 'failure' })]] }));
  assert.equal(failedOnTwo.status, 21, failedOnTwo.stderr);
  assert.equal(failedOnTwo.stdout, `state=stopped\ncommit=${SHA}\nfailed=${url(1)}\t.github/workflows/late.yml\t1\n`);
  assert.deepEqual(failedOnTwo.calls, [...gitCalls, runsCall(1), runsCall(2), treeCall()]);
  const emptyTwo = check(answers({ pages: [passing(100), []] }));
  assert.equal(emptyTwo.stdout, `state=runs\ncommit=${SHA}\n`);
  assert.deepEqual(emptyTwo.calls, [...gitCalls, runsCall(1), runsCall(2), treeCall()]);
  const ninetyNine = check(answers({ pages: [passing(99)] }));
  assert.equal(ninetyNine.stdout, `state=runs\ncommit=${SHA}\n`);
  assert.deepEqual(ninetyNine.calls, [...gitCalls, runsCall(1), treeCall()], 'a page of 99 runs is the last');
});

test('a failed Dependabot update job listed on two pages is named once', () => {
  const job = run(1, 'dynamic/dependabot/dependabot-updates', { event: 'dynamic', conclusion: 'failure' });
  const result = check(answers({ pages: [[...passing(99), job], [job]] }));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\ndependabot=${url(1)}\n`);
});

test('it reads the lines git prints with CRLF line endings', () => {
  const result = check(answers({ eol: '\r\n' }));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${SHA}\n`);
  assert.deepEqual(result.calls, [...gitCalls, runsCall(1), treeCall()]);
});

test('a failed git fetch answers nothing: state=stopped, commit=-, its error= line, no other call, and exit 21', () => {
  const result = check(answers({ over: { 'git fetch origin': { stderr: 'fatal: unable to access origin\nsecond line\n', status: 128 } } }));
  assert.equal(result.status, 21, result.stderr);
  assert.equal(result.stdout, 'state=stopped\ncommit=-\nerror=git fetch origin\tfatal: unable to access origin\n');
  assert.deepEqual(result.calls, ['git fetch origin']);
});

test('a failed call that prints nothing on standard error, or only blank lines, names its exit code on its error= line', () => {
  for (const answer of [{ status: 1 }, { stderr: '\n  \n', status: 1 }]) {
    const result = check(answers({ over: { 'git fetch origin': answer } }));
    assert.equal(result.status, 21, result.stderr);
    assert.equal(result.stdout, 'state=stopped\ncommit=-\nerror=git fetch origin\texited 1\n', JSON.stringify(answer));
    assert.deepEqual(result.calls, ['git fetch origin']);
  }
});

test('a failed read of the runs answers nothing, on the first page or a later one', () => {
  const first = check(answers({ over: { [runsCall(1)]: { stderr: 'HTTP 502: Bad Gateway\n', status: 1 } } }));
  assert.equal(first.status, 21, first.stderr);
  assert.equal(first.stdout, `state=stopped\ncommit=${SHA}\nerror=${runsCall(1)}\tHTTP 502: Bad Gateway\n`);
  const pages = [[...passing(99), run(1, '.github/workflows/ci.yml', { conclusion: 'failure' })]];
  const second = check(answers({ pages, over: { [runsCall(2)]: { stderr: 'HTTP 500\n', status: 1 } } }));
  assert.equal(second.status, 21, second.stderr);
  assert.equal(second.stdout, `state=stopped\ncommit=${SHA}\nerror=${runsCall(2)}\tHTTP 500\n`, 'no failed= line from the first page');
});

test('an answer that is not a list of runs with the fields the check reads is a failed read', () => {
  for (const stdout of ['not json', '{"workflow_runs":null}', JSON.stringify({ workflow_runs: [{ html_url: url(1), event: 'push' }] })]) {
    const result = check(answers({ over: { [runsCall(1)]: { stdout } } }));
    assert.equal(result.status, 21, result.stderr);
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nerror=${runsCall(1)}\tunexpected answer: no workflow_runs list of runs\n`, stdout);
  }
});

test('a gh that cannot start is a failed read', () => {
  const result = check(answers(), [], { bin: gitOnlyBin, path: gitOnlyBin });
  assert.equal(result.status, 21, result.stderr);
  assert.match(result.stdout, new RegExp(`^state=stopped\\ncommit=${SHA}\\nerror=gh api [^\\t]+\\t[^\\n]*ENOENT[^\\n]*\\n$`));
});

test('a call that runs past its timeout is stopped and fails with an error that names the call and says it timed out', () => {
  assert.equal(CALL_TIMEOUT_MS, 120_000);
  const dir = join(root, 'timeout');
  mkdirSync(dir);
  writeFileSync(join(dir, 'answers.json'), JSON.stringify({ 'git fetch origin': { sleep: 30_000 } }));
  // call() runs the stand-in with this process's environment, so the test sets it for the call and puts it back.
  const env = {
    [pathKey]: `${bothBin}${delimiter}${process.env[pathKey] ?? ''}`, NODE_OPTIONS: `--require "${preload.replaceAll('\\', '/')}"`,
    STAND_IN_ANSWERS: join(dir, 'answers.json'), STAND_IN_LOG: join(dir, 'calls.log'),
  };
  const saved = Object.fromEntries(Object.keys(env).map((key) => [key, process.env[key]]));
  Object.assign(process.env, env);
  const started = Date.now();
  try {
    assert.throws(() => call('git', ['fetch', 'origin'], dir, 1500),
      (error) => error instanceof CallError && error.call === 'git fetch origin' && error.message === 'timed out after 1.5 s');
  } finally {
    for (const [key, value] of Object.entries(saved)) { if (value === undefined) delete process.env[key]; else process.env[key] = value; }
  }
  assert.ok(Date.now() - started < 15_000, 'the call was stopped, not waited out');
});

// A clone without refs/remotes/origin/HEAD, as a cloud session's checkout can be, whose remote answers remote.
const noHead = (remote) => ({
  'git symbolic-ref --short refs/remotes/origin/HEAD': { stderr: 'fatal: ref refs/remotes/origin/HEAD is not a symbolic ref\n', status: 128 },
  'git ls-remote --symref origin HEAD': remote,
});

test('without origin/HEAD, it takes the default branch from what the remote names, for the newest commit and a given one', () => {
  for (const eol of ['\n', '\r\n']) {
    const over = noHead({ stdout: `ref: refs/heads/main\tHEAD${eol}${SHA}\tHEAD${eol}` });
    const newest = check(answers({ over }));
    assert.equal(newest.status, 0, newest.stderr);
    assert.equal(newest.stdout, `state=runs\ncommit=${SHA}\n`);
    assert.deepEqual(newest.calls, [...gitCalls.slice(0, 2), 'git ls-remote --symref origin HEAD', ...gitCalls.slice(2), runsCall(1), treeCall()]);
    const given = check(answers({ sha: OTHER, over }), [OTHER]);
    assert.equal(given.status, 0, given.stderr);
    assert.equal(given.stdout, `state=runs\ncommit=${OTHER}\n`);
  }
});

test('without origin/HEAD, a remote that names no default branch, or can\'t be read, answers nothing', () => {
  for (const stdout of ['', `${SHA}\tHEAD\n`, `ref: refs/heads/main\tOTHER\n`]) {
    const none = check(answers({ over: noHead({ stdout }) }));
    assert.equal(none.status, 21, none.stderr);
    assert.equal(none.stdout, `state=stopped\ncommit=-\nerror=git ls-remote --symref origin HEAD\tunexpected output: ${JSON.stringify(stdout.trim())}\n`);
  }
});

test('a failed or unexpected read of the default branch, its newest commit or the committer date answers nothing', () => {
  const head = check(answers({ over: noHead({ stderr: 'fatal: unable to access the remote\n', status: 128 }) }));
  assert.equal(head.status, 21, head.stderr);
  assert.equal(head.stdout, 'state=stopped\ncommit=-\nerror=git ls-remote --symref origin HEAD\tfatal: unable to access the remote\n');
  const newest = check(answers({ over: { 'git rev-parse origin/main': { stdout: 'not-a-commit\n' } } }));
  assert.equal(newest.stdout, 'state=stopped\ncommit=-\nerror=git rev-parse origin/main\tunexpected output: "not-a-commit"\n');
  const date = check(answers({ date: 'yesterday' }));
  assert.equal(date.stdout, `state=stopped\ncommit=${SHA}\nerror=git log -1 --format=%cI ${SHA}\tunexpected output: "yesterday"\n`);
  assert.deepEqual(date.calls, gitCalls);
});

test('a default branch name that is no origin/<name>, a failed read of the newest commit or the date, or an impossible date', () => {
  const name = check(answers({ over: { 'git symbolic-ref --short refs/remotes/origin/HEAD': { stdout: 'main\n' } } }));
  assert.equal(name.status, 21, name.stderr);
  assert.equal(name.stdout, 'state=stopped\ncommit=-\nerror=git symbolic-ref --short refs/remotes/origin/HEAD\tunexpected output: "main"\n');
  assert.deepEqual(name.calls, gitCalls.slice(0, 2));
  const newest = check(answers({ over: { 'git rev-parse origin/main': { stderr: 'fatal: bad revision\n', status: 128 } } }));
  assert.equal(newest.status, 21, newest.stderr);
  assert.equal(newest.stdout, 'state=stopped\ncommit=-\nerror=git rev-parse origin/main\tfatal: bad revision\n');
  assert.deepEqual(newest.calls, gitCalls.slice(0, 3));
  const log = check(answers({ over: { [`git log -1 --format=%cI ${SHA}`]: { stderr: 'fatal: bad object\n', status: 128 } } }));
  assert.equal(log.status, 21, log.stderr);
  assert.equal(log.stdout, `state=stopped\ncommit=${SHA}\nerror=git log -1 --format=%cI ${SHA}\tfatal: bad object\n`);
  assert.deepEqual(log.calls, gitCalls);
  const impossible = check(answers({ date: '2026-13-45T25:61:61Z' }));
  assert.equal(impossible.status, 21, impossible.stderr);
  assert.equal(impossible.stdout, `state=stopped\ncommit=${SHA}\nerror=git log -1 --format=%cI ${SHA}\tunexpected output: "2026-13-45T25:61:61Z"\n`);
  assert.deepEqual(impossible.calls, gitCalls);
});

test('given a commit of 40 hexadecimal digits, in either case, it checks that commit and reads no newest commit', () => {
  const result = check(answers({ sha: OTHER }), [OTHER.toUpperCase()]);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `state=runs\ncommit=${OTHER}\n`);
  assert.deepEqual(result.calls, ['git fetch origin', 'git symbolic-ref --short refs/remotes/origin/HEAD', `git log -1 --format=%cI ${OTHER}`, runsCall(1, OTHER), treeCall(OTHER)]);
});

test('any other argument is a usage error: exit 2, the usage on standard error, no state= line and no call', () => {
  for (const args of [[SHA.slice(1)], [`${SHA}0`], ['g'.repeat(40)], [SHA, OTHER], ['--help']]) {
    const result = check(answers(), args);
    assert.equal(result.status, 2, args.join(' '));
    assert.equal(result.stdout, '');
    assert.equal(result.stderr, 'Usage: node .template/check-default-branch.mjs [<commit>]\n');
    assert.deepEqual(result.calls, []);
  }
});

test('field writes a value that holds a tab, a carriage return or a line feed, or starts with a quote, as a JSON string', () => {
  assert.equal(field('.github/workflows/ci.yml'), '.github/workflows/ci.yml');
  assert.equal(field('a\tb'), '"a\\tb"');
  assert.equal(field('a\rb'), '"a\\rb"');
  assert.equal(field('a\nb'), '"a\\nb"');
  assert.equal(field('"quoted'), '"\\"quoted"');
  assert.equal(field('in"side'), 'in"side');
});

test('formatReport prints each key in order, its lines sorted by their first field, and commit=- without a commit', () => {
  const text = formatReport({ state: 'stopped', commit: null, error: [['z', 'm']], dependabot: [['d']], running: [['r2', 'p', 's'], ['r1', 'p', 's']], failed: [['f', 'a\tb', '1']] });
  assert.equal(text, 'state=stopped\ncommit=-\nfailed=f\t"a\\tb"\t1\nrunning=r1\tp\ts\nrunning=r2\tp\ts\ndependabot=d\nerror=z\tm\n');
});

test('classifyRuns and decideState give the state from the runs, at the edges of the two hours', () => {
  const committed = Date.parse('2026-01-01T00:00:00Z');
  const none = classifyRuns([]);
  assert.equal(decideState({ ...none, committed, now: committed + WAIT_MS - 1 }), 'waits');
  assert.equal(decideState({ ...none, committed, now: committed + WAIT_MS }), 'runs');
  assert.equal(decideState({ ...none, error: [['c', 'm']], committed, now: committed + WAIT_MS }), 'stopped');
});

test('classifyRuns lists once the path of each run that counts, whatever its event, and of no run it leaves out', () => {
  const runs = [run(1, '.github/workflows/b.yml', { event: 'workflow_dispatch' }), run(2, '.github/workflows/a.yml', { conclusion: 'failure' }),
    run(3, '.github/workflows/a.yml', { number: 2 }), run(4, '.github/workflows/c.yml', { event: 'issue_comment' }),
    run(5, 'dynamic/dependabot/dependabot-updates', { event: 'dynamic' })];
  assert.deepEqual(classifyRuns(runs).ran, ['.github/workflows/a.yml', '.github/workflows/b.yml']);
});

test('decideState: a missing workflow stops the line, a waiting one holds it, and an unreadable one holds it, then stops it', () => {
  const committed = Date.parse('2026-01-01T00:00:00Z');
  const passed = { ...classifyRuns([run(1, '.github/workflows/ci.yml')]), committed };
  const [within, late] = [committed + WAIT_MS - 1, committed + WAIT_MS];
  assert.equal(decideState({ ...passed, now: late }), 'runs');
  assert.equal(decideState({ ...passed, missing: [['m.yml']], now: late }), 'stopped');
  assert.equal(decideState({ ...passed, waiting: [['w.yml']], now: within }), 'waits');
  assert.equal(decideState({ ...passed, unreadable: [['u.yml', 'r']], now: within }), 'waits');
  assert.equal(decideState({ ...passed, unreadable: [['u.yml', 'r']], now: late }), 'stopped');
  assert.equal(decideState({ ...passed, waiting: [['w.yml']], failed: [['f', 'p', '1']], now: within }), 'stopped');
});

test('compilePattern reads *, **, **/, ?, +, [...], \\ and a leading ! as the cheat sheet does, a name just inside and just outside each', () => {
  const cases = [
    ['feature/*', ['feature/my-branch', 'feature/'], ['feature/a/b', 'feature']],
    ['feature/**', ['feature/a/b', 'feature/x'], ['feature', 'features/x']],
    ['*', ['main', 'releases'], ['releases/10']],
    ['**', ['all/the/branches', 'main'], []],
    ['*feature', ['mona-feature', 'feature'], ['a/feature', 'feature-x']],
    ['v2*', ['v2', 'v2.9'], ['v3', 'xv2']],
    ['v[12].[0-9]+.[0-9]+', ['v1.10.1', 'v2.0.0'], ['v3.0.0', 'v1..1', 'v1.a.1', 'v1x0.1']],
    ['*.jsx?', ['page.js', 'page.jsx'], ['page.jsxx', 'page.j', 'src/page.js']],
    ['**.js', ['index.js', 'src/js/app.js'], ['index.ts']],
    ['docs/**/*.md', ['docs/README.md', 'docs/a/markdown/file.md'], ['docs/a/file.txt', 'README.md']],
    ['**/docs/**', ['docs/hello.md', 'space/docs/plan/space.doc'], ['documents/x', 'docs']],
    ['**/README.md', ['README.md', 'js/README.md'], ['README.md.bak', 'xREADME.md']],
    ['**/*src/**', ['a/src/app.js', 'my-src/code/js/app.js'], ['src.js']],
    ['[CB]at', ['Cat', 'Bat'], ['cat', 'Rat', 'CBat']],
    ['[1-2]00', ['100', '200'], ['300', '000']],
    ['[0-9a-z]x', ['5x', 'qx'], ['Qx', 'x']],
    ['ab+', ['ab', 'abbb'], ['a', 'abc']],
    ['a\\*b', ['a*b'], ['axb', 'ab']],
    ['a\\?', ['a?'], ['a', 'a?b']],
    ['a!b', ['a!b'], ['ab']],
    ['Main', ['Main'], ['main']],
  ];
  for (const [pattern, inside, outside] of cases) {
    const { negated, regex } = compilePattern(pattern);
    assert.equal(negated, false, pattern);
    for (const name of inside) assert.ok(regex.test(name), `${pattern} takes ${name}`);
    for (const name of outside) assert.ok(!regex.test(name), `${pattern} leaves out ${name}`);
  }
  const negative = compilePattern('!releases/**-alpha');
  assert.equal(negative.negated, true);
  assert.ok(negative.regex.test('releases/beta/3-alpha'));
  assert.ok(!negative.regex.test('releases/10'));
});

test('compilePattern calls a pattern it cannot read unreadable, with the reason and the pattern', () => {
  const cases = [
    ['', 'an empty pattern: ""'],
    ['!', 'an empty pattern: "!"'],
    ['?a', 'a ? with no character or class right before it: "?a"'],
    ['+a', 'a + with no character or class right before it: "+a"'],
    ['a*?', 'a ? with no character or class right before it: "a*?"'],
    ['**+', 'a + with no character or class right before it: "**+"'],
    ['a??', 'a ? with no character or class right before it: "a??"'],
    ['a\\', 'a \\ at the end: "a\\\\"'],
  ];
  for (const [pattern, reason] of cases) {
    assert.throws(() => compilePattern(pattern), (error) => error instanceof UnreadableError && error.message === reason, pattern);
  }
  for (const pattern of ['a[', '[]', '[a-]', '[-a]', '[a-Z]', '[z-a]', '[!a]', '[^a]', '[a.b]', '[a\\b]']) {
    assert.throws(() => compilePattern(pattern), (error) => error instanceof UnreadableError
      && error.message === `a bracket that is not closed or lists a character other than a-z, A-Z and 0-9: ${JSON.stringify(pattern)}`, pattern);
  }
});

test('filterIncludes: the last pattern that matches decides, and a name no pattern matches is left out', () => {
  const releases = ['releases/**', '!releases/**-alpha'];
  assert.equal(filterIncludes(releases, 'releases/10'), true);
  assert.equal(filterIncludes(releases, 'releases/beta/3-alpha'), false);
  assert.equal(filterIncludes(releases, 'main'), false);
  const again = ['**', '!docs/**', 'docs/keep.md'];
  assert.equal(filterIncludes(again, 'docs/keep.md'), true);
  assert.equal(filterIncludes(again, 'docs/other.md'), false);
  assert.equal(filterIncludes(again, 'src/a.js'), true);
});

test('checkFilter: a ! pattern in an -ignore filter, only ! patterns in another, and a pattern it cannot read are unreadable', () => {
  const unreadable = (key, patterns, reason) => assert.throws(() => checkFilter(key, patterns),
    (error) => error instanceof UnreadableError && error.message === reason, `${key}: ${patterns.join(' ')}`);
  unreadable('branches-ignore', ['main', '!dev'], 'a ! pattern in branches-ignore');
  unreadable('paths-ignore', ['!docs/**'], 'a ! pattern in paths-ignore');
  unreadable('branches', ['!main'], 'only ! patterns in branches');
  unreadable('paths', ['!a', '!b'], 'only ! patterns in paths');
  unreadable('tags', ['v[1-'], 'a bracket that is not closed or lists a character other than a-z, A-Z and 0-9: "v[1-"');
  assert.doesNotThrow(() => checkFilter('branches', ['main', '!dev']));
  assert.doesNotThrow(() => checkFilter('paths-ignore', ['docs/**', 'a!b']));
  assert.doesNotThrow(() => checkFilter('tags-ignore', ['v*']));
});

const yaml = (...lines) => `${lines.join('\n')}\n`;

test('readPushTrigger reads push as a word, a flow list item, a block list item or a key, plain or quoted', () => {
  const pushes = [
    yaml('on: push'), yaml('on: "push"'), yaml("on: 'push' # a comment"), yaml('"on": push'), yaml("'on': push"),
    yaml('on: [pull_request, push]'), yaml("on: [ 'push' ]"), yaml('on:', '  - pull_request', '  - push'),
    yaml('on:', '- "push"'), yaml('on:', '  pull_request:', '  push:'), yaml('on:', '  "push":', '  workflow_dispatch:'),
    yaml('on:', '  push: {}'), yaml('on:', '  push: null # no filters'),
    yaml('on:', '  schedule:', "  - cron: '0 0 * * *'", '  push:', '  workflow_dispatch:'),
  ];
  for (const text of pushes) assert.deepEqual(readPushTrigger(text), {}, text);
  assert.deepEqual(readPushTrigger(yaml("'on':", "  'push':", '    branches: [main]')), { branches: ['main'] });
});

test('readPushTrigger reads each filter as a flow list on its line or a block list at its indentation or deeper', () => {
  const text = yaml(
    'name: ci',
    'on:',
    '  pull_request:',
    "    paths: ['**']",
    '  push:',
    "    branches: [ main, 'release/v[0-9]' ]",
    '    tags:',
    '    - v*',
    '    paths:',
    "      - 'src/**'",
    `      - "docs/it''s.md"`,
    "      - 'it''s.md'",
    '      - ab+c',
  );
  assert.deepEqual(readPushTrigger(text), {
    branches: ['main', 'release/v[0-9]'], tags: ['v*'], paths: ['src/**', "docs/it''s.md", "it's.md", 'ab+c'],
  });
  const ignores = yaml('on:', '  push:', "    branches-ignore: ['dependabot/**']", '    tags-ignore:', '      - "*"', '    paths-ignore: [docs/**]');
  assert.deepEqual(readPushTrigger(ignores), { 'branches-ignore': ['dependabot/**'], 'tags-ignore': ['*'], 'paths-ignore': ['docs/**'] });
});

test('readPushTrigger gives null for an on value with no push event, in each form, whatever another event holds', () => {
  const none = [
    yaml('on: pull_request'), yaml('on: [pull_request, workflow_dispatch]'), yaml('on:', '  - pull_request'),
    yaml('on: Push'), yaml('on:', '  schedule:', "    - cron: '0 0 * * *'", '  workflow_dispatch:'),
    yaml('on:', '  schedule:', "  - cron: '0 0 * * *'", "  - cron: '30 1 * * *'", '  workflow_dispatch:'),
    yaml('on:', '  workflow_call:', '    inputs:', '      push:', '        type: string', '  pull_request:', '    types: [opened]'),
    yaml('on:', '  pull_request: &anchor', '    branches: *alias', '    paths: |', '      push:', '  issues: [opened, `bad]'),
  ];
  for (const text of none) assert.equal(readPushTrigger(text), null, text);
});

test('readPushTrigger ignores comments, blank lines and a byte order mark, and reads CRLF lines as LF ones', () => {
  const lines = [
    '\uFEFF# A workflow', 'name: x # a comment', '', 'on: # the triggers', '  # push comes next', '  push: # on every push',
    '    branches: [main] # only main', '    paths:', '# a comment at the first column', '', "      - 'a #b' # a hash inside quotes",
    '      - c#d', '', 'jobs:', '  build:', '    runs-on: ubuntu-latest',
  ];
  const expected = { branches: ['main'], paths: ['a #b', 'c#d'] };
  assert.deepEqual(readPushTrigger(`${lines.join('\n')}\n`), expected);
  assert.deepEqual(readPushTrigger(`${lines.join('\r\n')}\r\n`), expected);
  assert.deepEqual(readPushTrigger(lines.join('\r\n')), expected, 'with no line break at the end');
  assert.deepEqual(readPushTrigger("on:\n  push:\n    branches: [main]\t\n    paths: ['a']\t# a comment after a tab\n"),
    { branches: ['main'], paths: ['a'] }, 'white space or a tab after a value');
});

test('readPushTrigger calls each form outside the subset unreadable, naming the line and the reason', () => {
  const cases = [
    [yaml('name: x'), 'no top-level on key'],
    [yaml('on: push', 'on: pull_request'), 'line 2: a second top-level on key'],
    [yaml('on:'), 'line 1: an on key with no value'],
    [yaml('on: []'), 'line 1: an on value with no event'],
    [yaml('on:', '  push:', '  push:'), 'line 3: a second push key'],
    [yaml('on: [push, pull_request, push]'), 'line 1: a second push event'],
    [yaml('on:', '  - push', '  - push'), 'line 3: a second push event'],
    [yaml('on:', '  push:', '    types: [created]'), 'line 3: a key push does not take: types'],
    [yaml('on:', '  push:', '    branches: [a]', '    branches: [b]'), 'line 4: a second branches key'],
    [yaml('on:', '  push:', '    branches: [a]', '    branches-ignore: [b]'), 'line 2: both branches and branches-ignore'],
    [yaml('on:', '  push:', '    tags: [a]', '    tags-ignore: [b]'), 'line 2: both tags and tags-ignore'],
    [yaml('on:', '  push:', '    paths: [a]', '    paths-ignore: [b]'), 'line 2: both paths and paths-ignore'],
    [yaml('on:', '  push:', '    branches: main'), 'line 3: a branches filter that is not a list'],
    [yaml('on:', '  push:', '    branches: []'), 'line 3: an empty branches filter'],
    [yaml('on:', '  push:', '    branches:', '    paths: [a]'), 'line 3: an empty branches filter'],
    [yaml('on: &triggers push'), 'line 1: an anchor'],
    [yaml('on:', '  push:', '    paths:', '      - **/README.md'), 'line 4: an alias'],
    [yaml('on:', '  push:', '    branches:', '      - !!str main'), 'line 4: a tag'],
    [yaml('on:', '  pull_request:', '  <<: *triggers'), 'line 3: a merge key'],
    [yaml('on: |', '  push'), 'line 1: a block scalar'],
    [yaml('on:', '  push: {branches: [main]}'), 'line 2: a flow map other than {}'],
    [yaml('on:', '  push: true'), 'line 2: a push value other than {}, null or a map of filters'],
    [yaml('on: {push: {}}'), 'line 1: a flow map'],
    [yaml('on:', '  push:', '    branches: [main,', '      dev]'), 'line 3: a flow list that spans lines'],
    [yaml('on:', '  push:', '    branches: [main, , dev]'), 'line 3: an empty item in a flow list'],
    [yaml('on:', '  push:', '    branches: [release/v[0-9]]'), 'line 3: a value the reader does not read: "release/v[0-9"'],
    [yaml('on:', '  push:', '    paths:', '      - "a\\\\b"'), 'line 4: a double-quoted scalar that holds a backslash'],
    [yaml('on:', '  push:', "    paths: ['a]"), 'line 3: a quoted scalar that spans lines'],
    [yaml('on:', '\tpush:'), 'line 2: a tab in the indentation'],
    [yaml('on: push\t# a comment after a tab'), 'line 1: a tab'],
    [yaml('on:', '  push:', '    branches:', '      - a: b'), 'line 4: a map where a scalar belongs'],
    [yaml('on:', '  push:', '    branches:', '      -'), 'line 4: an empty list item'],
    [yaml('on:', '  push:', '    branches:', '      - a', '        - b'), 'line 5: a line out of place in the branches filter'],
    [yaml('on:', '  push:', '    branches: [main]', '      paths: [a]'), 'line 4: a line out of place under push'],
    [yaml('on:', '  push:', '  - main'), 'line 3: a list under push at the indentation of the events'],
    [yaml('on:', '    push:', '  pull_request:'), 'line 3: a line indented less than the events above it'],
    [yaml('on:', '  - push', '  pull_request:'), 'line 3: a line out of place in the list of events'],
    [yaml('on:', '  push'), 'line 2: a line that is no key'],
    [yaml('on: push', '  branches: [main]'), "line 2: a line under an on value on the key's line"],
    [yaml('on:', '  push: {}', '    branches: [main]'), "line 3: a line under a push value on the key's line"],
    [yaml('on: [push, [pull_request]]'), 'line 1: a value the reader does not read: "[pull_request"'],
    [yaml("on: 'push' x"), 'line 1: text after a value: "x"'],
    [yaml('on:', '  push:', '    branches: [main, "!dev"]', '    paths-ignore: ["!docs/**"]'), 'line 4: a ! pattern in paths-ignore'],
    [yaml('on:', '  push:', "    branches: ['!main']"), 'line 3: only ! patterns in branches'],
    [yaml('on:', '  push:', "    tags: ['v[1-']"), 'line 3: a bracket that is not closed or lists a character other than a-z, A-Z and 0-9: "v[1-"'],
  ];
  for (const [text, reason] of cases) {
    assert.throws(() => readPushTrigger(text), (error) => error instanceof UnreadableError && error.message === reason, `${JSON.stringify(text)}: ${reason}`);
  }
});

const judge = (text, branch = 'main', paths = ['README.md'], commits = 1) => judgePush(text, { branch, paths, commits });
const pushWith = (...filters) => yaml('on:', '  push:', ...filters.map((filter) => `    ${filter}`), '  pull_request:');

test('judgePush takes a push for a trigger with no filter, whatever changed, and skips a workflow with no push event', () => {
  assert.deepEqual(judge(yaml('on: push')), { answer: 'takes' });
  assert.deepEqual(judge(yaml('on: push'), 'main', []), { answer: 'takes' }, 'a push that changed no file');
  assert.deepEqual(judge(yaml('on: [pull_request]')), { answer: 'skips' });
  assert.deepEqual(judge(yaml('on:', '  push: {}', '  workflow_dispatch:'), 'any/branch'), { answer: 'takes' });
});

test('judgePush judges the branch filters with a branch just inside and just outside each', () => {
  const cases = [
    [["branches: [main]"], 'main', 'takes'], [["branches: [main]"], 'main2', 'skips'],
    [["branches: ['releases/*']"], 'releases/10', 'takes'], [["branches: ['releases/*']"], 'releases/10/a', 'skips'],
    [["branches: ['**', '!main']"], 'dev', 'takes'], [["branches: ['**', '!main']"], 'main', 'skips'],
    [["branches-ignore: [main]"], 'mainline', 'takes'], [["branches-ignore: [main]"], 'main', 'skips'],
  ];
  for (const [filters, branch, answer] of cases) assert.deepEqual(judge(pushWith(...filters), branch), { answer }, `${filters} ${branch}`);
});

test('judgePush skips a branch push for a trigger with only tags or tags-ignore, and judges the branches beside them', () => {
  assert.deepEqual(judge(pushWith("tags: ['v*']")), { answer: 'skips' });
  assert.deepEqual(judge(pushWith("tags-ignore: ['v*']")), { answer: 'skips' });
  assert.deepEqual(judge(pushWith("tags: ['v*']", "paths: ['**']")), { answer: 'skips' }, 'tags and paths, with no branch filter');
  assert.deepEqual(judge(pushWith("tags: ['v*']", 'branches: [main]')), { answer: 'takes' });
  assert.deepEqual(judge(pushWith("tags-ignore: ['v*']", 'branches-ignore: [dev]')), { answer: 'takes' });
});

test('judgePush judges the path filters over every path the push changed, a path just inside and just outside each', () => {
  const cases = [
    [["paths: ['src/**']"], ['src/a.js'], 'takes'], [["paths: ['src/**']"], ['srcs/a.js'], 'skips'],
    [["paths: ['src/**']"], ['README.md', 'src/a.js'], 'takes'], [["paths: ['src/**']"], [], 'skips'],
    [["paths: ['**', '!docs/**']"], ['docs/a.md'], 'skips'], [["paths: ['**', '!docs/**']"], ['docs/a.md', 'a.md'], 'takes'],
    [["paths-ignore: ['docs/**']"], ['docs/a.md'], 'skips'], [["paths-ignore: ['docs/**']"], ['docs/a.md', 'doc/a.md'], 'takes'],
    [["paths-ignore: ['docs/**']"], [], 'skips'],
  ];
  for (const [filters, paths, answer] of cases) assert.deepEqual(judge(pushWith(...filters), 'main', paths), { answer }, `${filters} ${paths}`);
});

test('judgePush takes a push only when both its branch and its path filters pass it', () => {
  const both = pushWith('branches: [main]', "paths: ['src/**']");
  assert.deepEqual(judge(both, 'main', ['src/a.js']), { answer: 'takes' });
  assert.deepEqual(judge(both, 'main', ['docs/a.md']), { answer: 'skips' });
  assert.deepEqual(judge(both, 'dev', ['src/a.js']), { answer: 'skips' });
});

test('judgePush: more than 1,000 commits pass every path filter, and more than 3,000 files make one unreadable', () => {
  assert.equal(MAX_COMMITS, 1000);
  assert.equal(MAX_FILES, 3000);
  const filtered = pushWith('branches: [main]', "paths: ['src/**']");
  const files = (count) => Array.from({ length: count }, (_, i) => `docs/${i}.md`);
  assert.deepEqual(judge(filtered, 'main', ['docs/a.md'], 1000), { answer: 'skips' });
  assert.deepEqual(judge(filtered, 'main', ['docs/a.md'], 1001), { answer: 'takes' });
  assert.deepEqual(judge(filtered, 'main', files(3000), 1), { answer: 'skips' });
  assert.deepEqual(judge(filtered, 'main', files(3001), 1),
    { answer: 'unreadable', reason: 'a path filter, and the push changed 3001 files, more than the 3000 GitHub reads' });
  assert.deepEqual(judge(filtered, 'main', files(3001), 1001), { answer: 'takes' });
  assert.deepEqual(judge(filtered, 'dev', files(3001), 1), { answer: 'skips' }, 'a branch filter that fails decides first');
  assert.deepEqual(judge(pushWith('branches: [main]'), 'main', files(3001), 1), { answer: 'takes' }, 'no path filter');
});

test('judgePush answers unreadable, with the reason, for a trigger it cannot read, and reads CRLF text as LF text', () => {
  assert.deepEqual(judge(yaml('on: &triggers push')), { answer: 'unreadable', reason: 'line 1: an anchor' });
  assert.deepEqual(judge('jobs: {}\n'), { answer: 'unreadable', reason: 'no top-level on key' });
  const text = pushWith('branches: [main]', 'paths:', "  - 'src/**'");
  assert.deepEqual(judge(text.replaceAll('\n', '\r\n'), 'main', ['src/a.js']), { answer: 'takes' });
  assert.deepEqual(judge(text.replaceAll('\n', '\r\n'), 'main', ['docs/a.md']), { answer: 'skips' });
});

test('judgePush throws a TypeError for an argument of the wrong shape', () => {
  const text = yaml('on: push');
  const bad = [
    [null, { branch: 'main', paths: [], commits: 1 }], [text, { branch: '', paths: [], commits: 1 }],
    [text, { branch: 5, paths: [], commits: 1 }], [text, { branch: 'main', paths: 'a', commits: 1 }],
    [text, { branch: 'main', paths: [''], commits: 1 }], [text, { branch: 'main', paths: [1], commits: 1 }],
    [text, { branch: 'main', paths: [], commits: -1 }], [text, { branch: 'main', paths: [], commits: 1.5 }],
    [text, { branch: 'main', paths: [], commits: '1' }], [text, { branch: 'main', paths: [] }], [text],
  ];
  for (const args of bad) assert.throws(() => judgePush(...args), TypeError, JSON.stringify(args));
  assert.deepEqual(judgePush(text, { branch: 'main', paths: [], commits: 0 }), { answer: 'takes' });
});

test('every workflow the template ships and every workflow this repository runs reads as takes or skips', () => {
  // The template's .jinja workflows are read with each line that holds only a Jinja tag removed and the default branch
  // written as main, which is how a project made from the template renders them.
  const repo = fileURLToPath(new URL('../../', import.meta.url));
  const render = (text) => text.split('\n').filter((line) => !/^\s*\{%.*%\}\s*$/.test(line)).join('\n')
    .replaceAll("{{ default_branch | default('main') }}", 'main');
  const answers = {};
  for (const folder of ['template/.github/workflows', '.github/workflows']) {
    for (const name of readdirSync(join(repo, folder))) {
      const text = render(readFileSync(join(repo, folder, name), 'utf8'));
      answers[`${folder}/${name}`] = judge(text).answer;
      assert.notEqual(answers[`${folder}/${name}`], 'unreadable', `${folder}/${name}: ${JSON.stringify(judge(text))}`);
    }
  }
  const takes = Object.keys(answers).filter((path) => answers[path] === 'takes').sort();
  assert.deepEqual(takes, [
    '.github/workflows/test-template.yml', 'template/.github/workflows/ci.yml.jinja', 'template/.github/workflows/codeql.yml.jinja',
    'template/.github/workflows/container-image.yml.jinja', 'template/.github/workflows/helm-chart.yml.jinja',
    'template/.github/workflows/scorecard.yml.jinja', 'template/.github/workflows/tag-release.yml.jinja',
  ], 'the workflows that take a push to main of README.md');
  const read = (path) => render(readFileSync(join(repo, path), 'utf8'));
  assert.equal(judge(read('.github/workflows/release.yml'), 'main', ['changelog.d/a.md']).answer, 'takes');
  assert.equal(judge(read('template/.github/workflows/merge-gate.yml.jinja'), 'main', ['AGENTS.md']).answer, 'takes');
  assert.equal(judge(read('template/.github/workflows/copilot-setup-steps.yml.jinja'), 'main', ['.node-version']).answer, 'takes');
});

const workflowsCall = (page) => `gh api repos/{owner}/{repo}/actions/workflows?per_page=100&page=${page}`;
const diffCall = (base = `${SHA}^1`) => `git diff --no-renames --name-only -z ${base} ${SHA}`;
const countCall = (base = `${SHA}^1`) => `git rev-list --count ${base}..${SHA}`;
const showCall = (path) => `git show ${SHA}:${path}`;
const ci = (name) => `.github/workflows/${name}`;
const nul = (paths) => paths.map((path) => `${path}\0`).join('');
const listed = (...names) => names.map((name) => ({ path: ci(name), state: 'active' }));
const FIRST = 'abcdef0123456789abcdef0123456789abcdef01';
const parentsCall = `git rev-list --parents -n 1 ${SHA}`;
const pullsCall = (page, sha = SHA) => `gh api repos/{owner}/{repo}/commits/${sha}/pulls?per_page=100&page=${page}`;
const pullCall = (number) => `gh api repos/{owner}/{repo}/pulls/${number}`;
const skipCall = (skip) => `git rev-list --first-parent --skip=${skip} -n 1 ${SHA}`;
const pull = (number, sha = null) => ({ number, merge_commit_sha: sha });

// The answers for a check of SHA whose .github/workflows/ holds files, { <name>: <text> }, and a folder: GitHub lists
// each file as active, unless states gives its state, or lists pages; runs are the commit's runs, and the diff lists
// changed. over replaces any answer.
function watched({ files, states = {}, pages, runs = [], changed = ['src/a.js'], date = minutesAgo(30), over = {} }) {
  const names = Object.keys(files);
  const map = {
    [treeCall()]: { stdout: nul([...names.map(ci), ci('scripts')]) },
    [parentsCall]: { stdout: `${SHA} ${OTHER} ${FIRST}\n` }, // a merge commit, so the diff runs from SHA^1
    [diffCall()]: { stdout: nul(changed) },
    [countCall()]: { stdout: '2\n' },
  };
  const workflows = pages ?? [names.map((name) => ({ path: ci(name), state: states[name] ?? 'active' }))];
  workflows.forEach((page, i) => { map[workflowsCall(i + 1)] = { stdout: JSON.stringify({ total_count: 0, workflows: page }) }; });
  for (const name of names) map[showCall(ci(name))] = { stdout: files[name] };
  return answers({ pages: [runs], date, over: { ...map, ...over } });
}
// The calls that judge the workflows named, after the list of workflows.
const judgeCalls = (...names) => [parentsCall, diffCall(), countCall(), ...names.map((name) => showCall(ci(name)))];
const others = (count) => Array.from({ length: count }, (_, i) => ({ path: ci(`other-${i}.yml`), state: 'active' }));

test('a workflow that watches the commit and has no run is waiting for two hours after the committer date, then missing', () => {
  const files = { 'ci.yml': yaml('on: [push, pull_request]'), 'deploy.yaml': yaml('on:', '  push:', '    branches: [main]') };
  const inside = check(watched({ files, date: minutesAgo(119) }));
  assert.equal(inside.status, 20, inside.stderr);
  assert.equal(inside.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('ci.yml')}\nwaiting=${ci('deploy.yaml')}\n`);
  assert.deepEqual(inside.calls, [...gitCalls, runsCall(1), treeCall(), workflowsCall(1), ...judgeCalls('ci.yml', 'deploy.yaml')]);
  const outside = check(watched({ files, date: minutesAgo(121) }));
  assert.equal(outside.status, 21, outside.stderr);
  assert.equal(outside.stdout, `state=stopped\ncommit=${SHA}\nmissing=${ci('ci.yml')}\nmissing=${ci('deploy.yaml')}\n`);
});

test('a workflow with a run on the commit, whatever its event, is not read, and one whose only run is left out is', () => {
  const files = { 'ci.yml': yaml('on: push'), 'nightly.yml': yaml('on: push') };
  const runs = [run(1, ci('nightly.yml'), { event: 'workflow_dispatch' }), run(2, ci('ci.yml'), { event: 'issue_comment' })];
  const one = check(watched({ files, runs }));
  assert.equal(one.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('ci.yml')}\n`);
  assert.ok(!one.calls.includes(showCall(ci('nightly.yml'))), 'a workflow with a run is not read');
  const all = check(watched({ files, runs: [run(1, ci('ci.yml')), run(2, ci('nightly.yml'), { event: 'schedule' })] }));
  assert.equal(all.stdout, `state=runs\ncommit=${SHA}\n`);
  assert.deepEqual(all.calls, [...gitCalls, runsCall(1), treeCall()], 'no list of workflows when every file has a run');
});

test('an inactive or unlisted workflow, a tags-only one, one with no push and one whose path filter skips do not watch', () => {
  const files = {
    'off.yml': yaml('on: push'), 'tags.yml': yaml('on:', '  push:', "    tags: ['v*']"), 'pr.yml': yaml('on: pull_request'),
    'docs.yml': yaml('on:', '  push:', "    paths: ['docs/**']"), 'src.yml': yaml('on:', '  push:', "    paths-ignore: ['docs/**']"),
  };
  const states = { 'off.yml': 'disabled_manually' };
  const src = check(watched({ files, states }));
  assert.equal(src.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('src.yml')}\n`);
  assert.ok(!src.calls.includes(showCall(ci('off.yml'))), 'an inactive workflow is not read');
  const docs = check(watched({ files, states, changed: ['docs/a.md'], date: minutesAgo(121) }));
  assert.equal(docs.status, 21, docs.stderr);
  assert.equal(docs.stdout, `state=stopped\ncommit=${SHA}\nmissing=${ci('docs.yml')}\n`);
  const unlisted = check(watched({ files: { 'new.yml': yaml('on: push') }, pages: [[]], date: minutesAgo(121) }));
  assert.equal(unlisted.stdout, `state=runs\ncommit=${SHA}\n`, 'a file GitHub does not list');
});

test('an unreadable workflow with no run is listed with its reason, holds the line for two hours, then stops it', () => {
  const files = { 'odd.yml': yaml('on: &triggers push') };
  const runs = [run(1, ci('other.yml'))];
  const inside = check(watched({ files, runs, date: minutesAgo(119) }));
  assert.equal(inside.status, 20, inside.stderr);
  assert.equal(inside.stdout, `state=waits\ncommit=${SHA}\nunreadable=${ci('odd.yml')}\tline 1: an anchor\n`);
  const outside = check(watched({ files, runs, date: minutesAgo(121) }));
  assert.equal(outside.status, 21, outside.stderr);
  assert.equal(outside.stdout, `state=stopped\ncommit=${SHA}\nunreadable=${ci('odd.yml')}\tline 1: an anchor\n`);
  const ran = check(watched({ files, runs: [run(1, ci('odd.yml'))], date: minutesAgo(121) }));
  assert.equal(ran.stdout, `state=runs\ncommit=${SHA}\n`, 'an unreadable workflow with a run is not read');
});

test('it reads a second page of workflows when the first holds 100, and no page after one that holds fewer', () => {
  const files = { 'ci.yml': yaml('on: push') };
  const two = check(watched({ files, pages: [others(100), listed('ci.yml')] }));
  assert.equal(two.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('ci.yml')}\n`);
  assert.ok(two.calls.includes(workflowsCall(2)));
  const one = check(watched({ files, pages: [[...others(98), ...listed('ci.yml')]] }));
  assert.equal(one.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('ci.yml')}\n`);
  assert.ok(!one.calls.includes(workflowsCall(2)), 'a page of 99 workflows is the last');
  const failed = check(watched({ files, pages: [others(100)], over: { [workflowsCall(2)]: { stderr: 'HTTP 500\n', status: 1 } } }));
  assert.equal(failed.stdout, `state=stopped\ncommit=${SHA}\nerror=${workflowsCall(2)}\tHTTP 500\n`);
});

test('it reads a workflow file and a count that end their lines in CRLF', () => {
  const files = { 'ci.yml': yaml('on:', '  push:', '    branches: [main]', "    paths: ['src/**']").replaceAll('\n', '\r\n') };
  const result = check(watched({ files, over: { [countCall()]: { stdout: '2\r\n' } } }));
  assert.equal(result.status, 20, result.stderr);
  assert.equal(result.stdout, `state=waits\ncommit=${SHA}\nwaiting=${ci('ci.yml')}\n`);
});

test('a failed or unexpected read of the workflow files, the workflows, the diff, the count or a file answers nothing', () => {
  const files = { 'ci.yml': yaml('on: push') };
  const runs = [run(1, ci('old.yml'), { conclusion: 'failure' })];
  for (const key of [treeCall(), workflowsCall(1), diffCall(), countCall(), showCall(ci('ci.yml'))]) {
    const result = check(watched({ files, runs, over: { [key]: { stderr: 'fatal: boom\n', status: 128 } } }));
    assert.equal(result.status, 21, result.stderr);
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nfailed=${url(1)}\t${ci('old.yml')}\t1\nerror=${key}\tfatal: boom\n`, key);
  }
  for (const stdout of ['not json', '{"workflows":null}', JSON.stringify({ workflows: [{ path: ci('ci.yml') }] })]) {
    const result = check(watched({ files, over: { [workflowsCall(1)]: { stdout } } }));
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nerror=${workflowsCall(1)}\tunexpected answer: no workflows list of workflows\n`, stdout);
  }
  const count = check(watched({ files, over: { [countCall()]: { stdout: 'many\n' } } }));
  assert.equal(count.stdout, `state=stopped\ncommit=${SHA}\nerror=${countCall()}\tunexpected output: "many"\n`);
});

// The answers for a check of SHA, a commit with one parent that pull request 7, of k commits, added: the commit k - 1
// first parents back is FIRST, whose pull requests are firstPulls, and only a diff from base lists src/a.js.
function rebased({ k = 3, firstPulls = [pull(7)], base = `${SHA}~3`, over = {} } = {}) {
  return watched({ files: { 'src.yml': yaml('on:', '  push:', "    paths: ['src/**']") }, changed: [], over: {
    [parentsCall]: { stdout: `${SHA} ${OTHER}\n` },
    [pullsCall(1)]: { stdout: JSON.stringify([pull(6, OTHER), pull(7, SHA)]) },
    [pullCall(7)]: { stdout: JSON.stringify({ number: 7, commits: k }) },
    [skipCall(k - 1)]: { stdout: `${FIRST}\n` },
    [pullsCall(1, FIRST)]: { stdout: JSON.stringify(firstPulls) },
    [diffCall(base)]: { stdout: nul(['src/a.js']) },
    [countCall(base)]: { stdout: `${k}\n` },
    ...over,
  } });
}
const waitingSrc = `state=waits\ncommit=${SHA}\nwaiting=${ci('src.yml')}\n`;
const noLine = `state=waits\ncommit=${SHA}\n`;

test('after a rebase merge of k commits, k more than 1, the diff and the count run from <commit>~<k>', () => {
  const three = check(rebased());
  assert.equal(three.stdout, waitingSrc, three.stderr);
  assert.deepEqual(three.calls.slice(-8), [parentsCall, pullsCall(1), pullCall(7), skipCall(2), pullsCall(1, FIRST),
    diffCall(`${SHA}~3`), countCall(`${SHA}~3`), showCall(ci('src.yml'))]);
  const two = check(rebased({ k: 2, base: `${SHA}~2` }));
  assert.equal(two.stdout, waitingSrc, 'a pull request of 2 commits');
  const crlf = check(rebased({ over: { [parentsCall]: { stdout: `${SHA} ${OTHER}\r\n` }, [skipCall(2)]: { stdout: `${FIRST}\r\n` } } }));
  assert.equal(crlf.stdout, waitingSrc, 'lines that end in CRLF');
});

test('a merge commit, a squash merge, a pull request of one commit and a history too short keep <commit>^1', () => {
  const merge = check(rebased({ over: { [parentsCall]: { stdout: `${SHA} ${OTHER} ${FIRST}\n` } } }));
  assert.equal(merge.stdout, noLine);
  assert.ok(!merge.calls.includes(pullsCall(1)), 'a merge commit reads no pull request');
  const squash = check(rebased({ firstPulls: [pull(5)] }));
  assert.equal(squash.stdout, noLine, 'the first commit belongs to another pull request');
  assert.ok(squash.calls.includes(diffCall()));
  const one = check(rebased({ k: 1 }));
  assert.equal(one.stdout, noLine);
  assert.ok(!one.calls.some((key) => key.startsWith('git rev-list --first-parent')), 'a pull request of one commit');
  const short = check(rebased({ over: { [skipCall(2)]: { stdout: '' } } }));
  assert.equal(short.stdout, noLine);
  assert.ok(!short.calls.includes(pullsCall(1, FIRST)), 'a history too short');
  const unmerged = check(rebased({ over: { [pullsCall(1)]: { stdout: JSON.stringify([pull(7, OTHER)]) } } }));
  assert.equal(unmerged.stdout, noLine, 'no pull request merged as the commit');
});

test('a root commit is judged over every file in it, as one commit', () => {
  const tree = `git ls-tree -r -z --name-only ${SHA}`;
  const root = check(rebased({ over: { [parentsCall]: { stdout: `${SHA}\n` }, [tree]: { stdout: nul(['README.md', 'src/a.js']) } } }));
  assert.equal(root.stdout, waitingSrc);
  assert.deepEqual(root.calls.slice(-3), [parentsCall, tree, showCall(ci('src.yml'))]);
});

test('it reads a second page of the pull requests of the commit and of its first commit when the first page holds 100', () => {
  const many = Array.from({ length: 100 }, (_, i) => pull(100 + i, OTHER));
  const page2 = { [pullsCall(1)]: { stdout: JSON.stringify(many) }, [pullsCall(2)]: { stdout: JSON.stringify([pull(7, SHA)]) } };
  assert.equal(check(rebased({ over: page2 })).stdout, waitingSrc);
  const first = check(rebased({ firstPulls: many, over: { [pullsCall(2, FIRST)]: { stdout: JSON.stringify([pull(7)]) } } }));
  assert.equal(first.stdout, waitingSrc);
  const ninetyNine = check(rebased({ firstPulls: many.slice(1) }));
  assert.equal(ninetyNine.stdout, noLine);
  assert.ok(!ninetyNine.calls.includes(pullsCall(2, FIRST)), 'a page of 99 pull requests is the last');
});

test('a failed or unexpected read of the parents, the pull requests, a pull request or the first commit answers nothing', () => {
  for (const key of [parentsCall, pullsCall(1), pullCall(7), skipCall(2), pullsCall(1, FIRST), diffCall(`${SHA}~3`), countCall(`${SHA}~3`)]) {
    const result = check(rebased({ over: { [key]: { stderr: 'fatal: boom\n', status: 128 } } }));
    assert.equal(result.status, 21, result.stderr);
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nerror=${key}\tfatal: boom\n`, key);
  }
  const unexpected = [
    [parentsCall, 'not-a-commit\n', 'unexpected output: "not-a-commit"'], [skipCall(2), 'xyz\n', 'unexpected output: "xyz"'],
    [pullsCall(1), '{"pulls":[]}', 'unexpected answer: no list of pull requests'],
    [pullsCall(1, FIRST), JSON.stringify([{ number: '7' }]), 'unexpected answer: no list of pull requests'],
    [pullCall(7), JSON.stringify({ commits: 0 }), 'unexpected answer: no commits count'], [pullCall(7), 'null', 'unexpected answer: no commits count'],
  ];
  for (const [key, stdout, message] of unexpected) {
    const result = check(rebased({ over: { [key]: { stdout } } }));
    assert.equal(result.stdout, `state=stopped\ncommit=${SHA}\nerror=${key}\t${message}\n`, `${key}: ${stdout}`);
  }
});
