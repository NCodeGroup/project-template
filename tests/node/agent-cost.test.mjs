// Tests tools/agent-cost.mjs: its reading of fixture session stores and transcripts, and its report, so no real record
// is read.
// tests/Test-Template.ps1 runs it: node --test tests/node/agent-cost.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import * as cost from '../../tools/agent-cost.mjs';

const NOW = Date.parse('2026-06-30T12:00:00.000Z');
const REPO = 'Fixture/sample';
// The text a fixture holds that no report may carry.
const SECRET = 'FIXTURE-SECRET-TEXT';

/** Runs `use` with a new folder, and deletes it after. */
function withFolder(use) {
  const folder = mkdtempSync(join(tmpdir(), 'agent-cost-'));
  try {
    return use(folder);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}

/** Writes a session store with these sessions, [id, repository, first message], and calls. */
function writeStore(path, sessions, calls) {
  mkdirSync(dirname(path), { recursive: true });
  const store = new DatabaseSync(path);
  store.exec(`CREATE TABLE sessions (id TEXT PRIMARY KEY, repository TEXT);
    CREATE TABLE turns (session_id TEXT, turn_index INTEGER, user_message TEXT);
    CREATE TABLE assistant_usage_events (id INTEGER PRIMARY KEY AUTOINCREMENT, session_id TEXT, agent_id TEXT, model TEXT,
      input_tokens INTEGER, output_tokens INTEGER, cache_read_tokens INTEGER, cache_write_tokens INTEGER,
      total_nano_aiu INTEGER, created_at TEXT);
    BEGIN;`);
  const session = store.prepare('INSERT INTO sessions VALUES (?, ?)');
  const turn = store.prepare('INSERT INTO turns VALUES (?, ?, ?)');
  for (const [id, repository, message] of sessions) {
    session.run(id, repository);
    turn.run(id, 0, message);
    turn.run(id, 1, `/other ${SECRET}`);
  }
  const event = store.prepare(`INSERT INTO assistant_usage_events (session_id, agent_id, model, input_tokens, output_tokens,
    cache_read_tokens, cache_write_tokens, total_nano_aiu, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`);
  for (const call of calls) {
    event.run(...call);
  }
  store.exec('COMMIT');
  store.close();
}

// Two sessions of the sample repository and one of another. The second call of s1 writes 600 of its 1,000 tokens again
// after 10 minutes; the subagent's first call writes all of its own, which isn't an expired cache.
const SESSIONS = [['s1', REPO, `/ship-plan #12 ${SECRET}`], ['s2', 'fixture/SAMPLE', `Fix ${SECRET}`], ['s3', 'Fixture/other', '/run-issues #40']];
const CALLS = [
  ['s1', null, 'big', 1000, 10, 0, 900, 2_000_000_000, '2026-06-30T10:00:00.000Z'],
  ['s1', null, 'big', 1000, 20, 400, 600, 3_000_000_000, '2026-06-30T10:10:00.000Z'],
  ['s1', 'agent-1', 'small', 500, 5, 0, 500, 1_000_000_000, '2026-06-30 10:11:00'],
  ['s2', null, 'small', 100, 1, 50, 50, null, '2026-06-30T11:00:00.000Z'],
  ['s3', null, 'big', 9000, 9, 0, 0, 9_000_000_000, '2026-06-30T11:00:00.000Z'],
  ['s2', null, 'big', 70, 7, 70, 0, 7_000_000_000, '2026-01-01T00:00:00.000Z'],
];

const jsonl = (entries, eol = '\n') => entries.map((entry) => `${typeof entry === 'string' ? entry : JSON.stringify(entry)}${eol}`).join('');
const typed = (content, extra = {}) => ({ type: 'user', message: { role: 'user', content }, ...extra });
const reply = (id, at, usage, extra = {}) => ({
  type: 'assistant', timestamp: at, cwd: '/home/fixture/sample/.claude/worktrees/one', ...extra,
  message: { id, model: extra.model ?? 'big', content: [], usage: { input_tokens: usage[0], cache_read_input_tokens: usage[1], cache_creation_input_tokens: usage[2], output_tokens: usage[3] } },
});

/** Writes a projects folder: a session with a subagent, and a second session in another repository. */
function writeProjects(folder, eol = '\n') {
  const project = join(folder, '-home-fixture-sample');
  mkdirSync(join(project, 'c1', 'subagents'), { recursive: true });
  writeFileSync(join(project, 'c1.jsonl'), jsonl([
    { type: 'summary', summary: SECRET },
    typed('<command-name>/model</command-name>\n<command-args></command-args>'),
    typed('<local-command-stdout>done</local-command-stdout>'),
    typed(`<command-name>/tools:run-issues</command-name>\n<command-args>#7 #8 ${SECRET}</command-args>`),
    reply('m1', '2026-06-30T09:00:00.000Z', [10, 0, 90, 1]),
    // The same message, a line later, with its final output.
    reply('m1', '2026-06-30T09:00:01.000Z', [10, 0, 90, 5]),
    '{"type":"assistant","mess',
    reply('m2', '2026-06-30T09:30:00.000Z', [20, 30, 150, 5]),
    reply('m0', '2026-06-30T09:31:00.000Z', [999, 0, 0, 0], { model: '<synthetic>' }),
  ], eol) + '{"type":"user","half');
  writeFileSync(join(project, 'c1', 'subagents', 'agent-a1.jsonl'), jsonl([
    typed('Do a part', { isSidechain: true }),
    reply('m3', '2026-06-30T09:05:00.000Z', [300, 0, 0, 10], { isSidechain: true, agentId: 'a1', model: 'small' }),
  ], eol));
  writeFileSync(join(project, 'c2.jsonl'), jsonl([typed('Hello'), reply('m4', '2026-06-30T09:00:00.000Z', [5000, 0, 0, 1], { cwd: '/home/fixture/other' })], eol));
}

/** Runs the tool and returns its exit code and output. */
function run(args, home) {
  const lines = [];
  const code = cost.main(args, { log: (line) => lines.push(line), home, now: NOW });
  return { code, out: lines.join('\n') };
}

test('a first message gives its command, and the plan only a landing command names', () => {
  assert.deepEqual(cost.readFirstMessage('/ship-plan #12 #13'), { command: 'ship-plan', plan: '#12' });
  assert.deepEqual(cost.readFirstMessage('/run-issues-all-in 868 12'), { command: 'run-issues-all-in', plan: '#868' });
  assert.deepEqual(cost.readFirstMessage('/plan-issue #12'), { command: 'plan-issue', plan: undefined });
  assert.deepEqual(cost.readFirstMessage('/ship-plan'), { command: 'ship-plan', plan: undefined });
  for (const text of ['Fix #12', '/home/fixture/file is wrong', '', undefined]) {
    assert.deepEqual(cost.readFirstMessage(text), { command: '(no command)', plan: undefined });
  }
});

test('the store reads the same in pages of every size, the last one full or not', () => {
  withFolder((folder) => {
    const path = join(folder, 'store.db');
    writeStore(path, SESSIONS, CALLS);
    const whole = cost.readCopilot(path);
    assert.equal(whole.length, CALLS.length);
    for (const pageSize of [1, 2, 3, 4, 6, 7]) {
      assert.deepEqual(cost.readCopilot(path, { pageSize }), whole);
    }
    assert.equal(cost.readCopilot(path, { repo: REPO }).length, 5);
  });
});

test('a call rewrites an expired cache when its writes pass half its input, never as the first of its thread', () => {
  const call = (thread, at, context, cacheWrite) => ({ thread, at, context, cacheWrite });
  const calls = [call('a', 0, 100, 100), call('a', 60_000, 100, 50), call('a', 180_000, 100, 51), call('b', 200_000, 100, 100)];
  assert.deepEqual([...cost.findRewrites(calls)], [[calls[2], 120_000]]);
});

test('on the fixtures, it prints the expected figures for one repository and no text of a message', () => {
  withFolder((home) => {
    writeStore(join(home, '.copilot', 'session-store.db'), SESSIONS, CALLS);
    writeProjects(join(home, '.claude', 'projects'));
    const { code, out } = run(['--days', '30', '--repo', REPO], home);
    assert.equal(code, 0);
    const [, copilot, claude] = out.split(/^## /m);
    for (const line of [
      '- Calls: 4 in 2 sessions, 6.00 credits',
      '- Calls whose record holds no cost, which the credits leave out: 1',
      '- Context of a call: 650 tokens on average, 1,000 at most',
      '- Expired cache written again: 1 call, 3.00 credits, 50.0% of the total, after an idle gap of 10.0 min at the median and 10.0 min at most',
      '| big | 1 | 2 | 5.00 | 83.3% | 2,000 | 400 | 1,500 | 30 |',
      '| small | 2 | 2 | 1.00 | 16.7% | 600 | 50 | 550 | 6 |',
      '| session | 2 | 3 | 5.00 | 83.3% | 2,100 | 450 | 1,550 | 31 |',
      '| subagent | 1 | 1 | 1.00 | 16.7% | 500 | 0 | 500 | 5 |',
      '| ship-plan | 1 | 3 | 6.00 | 100.0% | 2,500 | 400 | 2,000 | 35 |',
      '| #12 | 1 | 3 | 6.00 | 100.0% | 2,500 | 400 | 2,000 | 35 |',
    ]) {
      assert.ok(copilot.split('\n').includes(line), `${line}\n${copilot}`);
    }
    for (const line of [
      '- Calls: 3 in 1 session, 620 tokens',
      '- Expired cache written again: 1 call, 205 tokens, 33.1% of the total, after an idle gap of 30.0 min at the median and 30.0 min at most',
      '| big | 1 | 2 | 300 | 30 | 240 | 10 |',
      '| subagent | 1 | 1 | 300 | 0 | 0 | 10 |',
      '| run-issues | 1 | 3 | 600 | 30 | 240 | 20 |',
      '| #7 | 1 | 3 | 600 | 30 | 240 | 20 |',
      'Unread, so left out of the figures: 1 transcript line without a JSON entry.',
    ]) {
      assert.ok(claude.split('\n').includes(line), `${line}\n${claude}`);
    }
    assert.doesNotMatch(claude, /credits/);
    assert.doesNotMatch(out, new RegExp(SECRET));
  });
});

test('CRLF transcripts read as LF ones', () => {
  const read = (eol) => withFolder((folder) => {
    writeProjects(folder, eol);
    return cost.readClaude(folder);
  });
  assert.equal(read('\n').calls.length, 4);
  assert.deepEqual(read('\r\n'), read('\n'));
});

test('a window with no call says so, and takes a call on its first millisecond', () => {
  withFolder((home) => {
    writeStore(join(home, '.copilot', 'session-store.db'), SESSIONS, [['s1', null, 'big', 1, 1, 0, 0, 1, new Date(NOW - 3 * 86_400_000).toISOString()]]);
    writeProjects(join(home, '.claude', 'projects'));
    assert.match(run(['--days', '2'], home).out, /## Copilot\n\nNo call in this window\./);
    assert.match(run(['--days', '3'], home).out, /## Copilot\n\n- Calls: 1 in 1 session/);
  });
});

test('a store that is missing or no session store is unread, never zero, and the other tool is still reported', () => {
  withFolder((home) => {
    writeProjects(join(home, '.claude', 'projects'));
    const missing = run([], home);
    assert.equal(missing.code, 0);
    assert.match(missing.out, /## Copilot\n\nUnread, so not zero: ENOENT/);
    assert.match(missing.out, /## Claude Code\n\n- Calls: 4 /);
    const other = join(home, 'other.db');
    writeFileSync(other, 'not a database, and long enough to hold a header');
    const broken = run(['--copilot', other, '--claude', join(home, 'none')], home);
    assert.equal(broken.code, 1);
    assert.equal(broken.out.match(/Unread, so not zero: /g).length, 2);
    assert.doesNotMatch(broken.out, /Calls:|No call/);
  });
});

test('an error the report itself throws leaves with its stack, never as an unread store', () => {
  withFolder((home) => {
    writeStore(join(home, '.copilot', 'session-store.db'), SESSIONS, CALLS);
    const project = join(home, '.claude', 'projects', 'sample');
    mkdirSync(project, { recursive: true });
    // The transcript reads, and its output count is an object no sum can take, so the report's own sum throws.
    const output = { toString: null, valueOf: null };
    writeFileSync(join(project, 'c1.jsonl'), jsonl([reply('m1', '2026-06-30T09:00:00.000Z', [1, 0, 0, output])]));
    assert.equal(cost.readClaude(join(home, '.claude', 'projects')).calls.length, 1);
    const lines = [];
    assert.throws(
      () => cost.main([], { log: (line) => lines.push(line), home, now: NOW }),
      (error) => error instanceof TypeError && /\bat report \(/.test(error.stack),
    );
    assert.match(lines.join('\n'), /## Copilot\n\n- Calls: /);
    assert.doesNotMatch(lines.join('\n'), /Unread, so not zero/);
  });
});

test('a call whose time cannot be read is counted for each tool, and changes no other figure', () => {
  const output = (untimed) => withFolder((home) => {
    // Each call without a time stands between two calls of one session, so a gap measured from it would show.
    const strays = ['yesterday', null].map((at) => ['s1', null, 'big', 800, 8, 0, 800, 8_000_000_000, at]);
    writeStore(join(home, '.copilot', 'session-store.db'), SESSIONS, untimed ? CALLS.toSpliced(1, 0, ...strays) : CALLS);
    const replies = [reply('m1', '2026-06-30T09:00:00.000Z', [10, 0, 90, 5]), reply('m2', '2026-06-30T09:30:00.000Z', [20, 30, 150, 5])];
    const project = join(home, '.claude', 'projects', 'sample');
    mkdirSync(project, { recursive: true });
    writeFileSync(join(project, 'c1.jsonl'), jsonl(untimed ? replies.toSpliced(1, 0, reply('m3', 'yesterday', [0, 0, 800, 8])) : replies));
    return run([], home).out;
  });
  const [title, copilot, claude] = output(false).split(/\n\n(?=## )/);
  assert.match(copilot, /after an idle gap of 10\.0 min /);
  assert.match(claude, /after an idle gap of 30\.0 min /);
  assert.doesNotMatch(`${copilot}${claude}`, /Unread/);
  assert.equal(output(true), [
    title,
    `${copilot}\n\nUnread, so left out of the figures: 2 calls whose time can't be read.`,
    `${claude}\n\nUnread, so left out of the figures: 1 call whose time can't be read.`,
  ].join('\n\n'));
});

test('a window whose only call has no time that can be read says that it left one out', () => {
  withFolder((home) => {
    writeStore(join(home, '.copilot', 'session-store.db'), SESSIONS, [['s1', null, 'big', 1, 1, 0, 0, 1, 'yesterday']]);
    assert.match(run([], home).out, /## Copilot\n\nNo call in this window\.\n\nUnread, so left out of the figures: 1 call whose time can't be read\./);
  });
});

test('arguments it does not take exit 2 with the usage, and a window holds 1 to 3650 days', () => {
  withFolder((home) => {
    for (const args of [['--days', '0'], ['--days', '3651'], ['--days', '1.5'], ['--repo', 'sample'], ['--file']]) {
      const { code, out } = run(args, home);
      assert.equal(code, 2, args.join(' '));
      assert.match(out, /Usage: node tools\/agent-cost\.mjs/);
    }
    for (const days of ['1', '3650']) {
      assert.equal(run(['--days', days], home).code, 1);
    }
  });
});
