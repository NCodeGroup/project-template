// Tests tools/transcript-review.mjs: its reading and counting on seeded transcripts, and its main with a stand-in gh
// and seeded transcript files, so no network call is made and no real transcript is read.
// tests/Test-Template.ps1 runs it: node --test tests/node/transcript-review.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, utimesSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import * as review from '../../tools/transcript-review.mjs';

// The text a fixture transcript holds that no report or issue may carry.
const SECRET = 'FIXTURE-SECRET-TEXT';
const meta = { cwd: `/home/fixture/${SECRET}-repo`, gitBranch: `${SECRET}-branch`, sessionId: 'fixture-session' };
const user = (content, extra = {}) => ({ type: 'user', message: { role: 'user', content }, ...meta, ...extra });
const assistant = (content) => ({ type: 'assistant', message: { role: 'assistant', content }, ...meta });
const command = (name) => user(`<command-message>${name}</command-message>\n<command-name>/${name}</command-name>\n<command-args>#7</command-args>`);
const toolUse = (id, name) => assistant([{ type: 'tool_use', id, name, input: { command: `cat ${SECRET}` } }]);
const denied = (id) => user([{ type: 'tool_result', tool_use_id: id, is_error: true, content: `The user doesn't want to proceed with this tool use. To tell you how to proceed, the user said:\n${SECRET} no` }]);
const interrupted = () => user([{ type: 'text', text: '[Request interrupted by user]' }]);
// An interrupt during a tool call: its result and a text block both say so, and it counts once.
const interruptedTool = (id) => user([{ type: 'tool_result', tool_use_id: id, is_error: true, content: '[Request interrupted by user for tool use]' }, { type: 'text', text: '[Request interrupted by user for tool use]' }]);
// One seeded session: two runs of plan-issue and one of ship-plan, with a run of another command between them.
const seeded = [
  { type: 'summary', summary: SECRET },
  command('plan-issue'),
  user('<command-message>plan-issue</command-message> expanded body', { isMeta: true }),
  toolUse('t1', 'Bash'),
  denied('t1'),
  user(`That is wrong, ${SECRET} is not the file`),
  user('yes'),
  interrupted(),
  command('clear'),
  user(`stop ${SECRET} please`),
  command('plan-issue'),
  toolUse('t2', 'mcp__private__tool'),
  denied('t2'),
  toolUse('t3', 'Edit'),
  interruptedTool('t3'),
  user(`Never touch ${SECRET}`, { isSidechain: true }),
  user(`This session is being continued. ${SECRET}`, { isCompactSummary: true }),
  command('ship-plan'),
  user('<local-command-stdout>done</local-command-stdout>'),
  user(`Use ${SECRET} instead`),
];
const jsonl = (entries) => `${entries.map((entry) => JSON.stringify(entry)).join('\n')}\n`;
const COMMANDS = ['plan-issue', 'ship-plan', 'run-issues'];

test('a transcript reads as one entry per JSON line, a blank line and a half-written last line skipped', () => {
  const entries = review.readTranscript(`${jsonl(seeded.slice(0, 2))}\n{"type":"user","mess`, 'a.jsonl');
  assert.deepEqual(entries.map((item) => item.line), [1, 2]);
});

test('an entry the script cannot read stops it with the file and line, rather than a guess', () => {
  assert.throws(() => review.readTranscript('{"type":"user"}\n{}\n', 'b.jsonl'), /b\.jsonl:1: the user entry has no readable message/);
  assert.throws(() => review.readTranscript('{}\nnot json\n{}\n', 'c.jsonl'), /c\.jsonl:2: not a JSON entry/);
  assert.throws(() => review.readTranscript('[1]\n', 'd.jsonl'), review.TranscriptError);
});

test('a command entry names its command without the slash or a namespace', () => {
  assert.equal(review.commandOf('<command-name>/plan-issue</command-name>'), 'plan-issue');
  assert.equal(review.commandOf('<command-name>/project:ship-plan</command-name>'), 'ship-plan');
  assert.equal(review.commandOf('plan-issue'), undefined);
});

test('an approval is no correction, and a correction takes the first category its words match', () => {
  for (const text of ['yes', 'OK.', ' go ahead! ', 'yes, all', '']) assert.equal(review.classifyMessage(text), undefined, text);
  assert.equal(review.classifyMessage("Don't push yet"), 'not-wanted');
  assert.equal(review.classifyMessage('That result is wrong'), 'wrong');
  assert.equal(review.classifyMessage('Use the other file instead'), 'redirect');
  assert.equal(review.classifyMessage('The second issue first'), 'other');
});

test('each run of a shipped command counts its interrupts, denials and correcting messages, and nothing outside a run', () => {
  const runs = review.findRuns(review.readTranscript(jsonl(seeded), 'seeded.jsonl'), COMMANDS);
  assert.deepEqual(runs, [
    { command: 'plan-issue', keys: ['denied:Bash', 'correction:wrong', 'interrupt'] },
    { command: 'plan-issue', keys: ['denied:other', 'interrupt'] },
    { command: 'ship-plan', keys: ['correction:redirect'] },
  ]);
});

test('the tally counts each kind by command, with the runs it came back in', () => {
  const rows = review.tally(review.findRuns(review.readTranscript(jsonl(seeded), 'seeded.jsonl'), COMMANDS));
  assert.deepEqual(rows.map((row) => [row.command, row.runs, row.corrections]), [['plan-issue', 2, 5], ['ship-plan', 1, 1]]);
  assert.deepEqual(rows[0].kinds[0], { key: 'interrupt', count: 2, runsWith: 2 });
  assert.equal(review.summaryOf('denied:Bash'), 'people deny its Bash calls');
  assert.equal(review.summaryOf('denied:other'), 'people deny its calls to other tools');
  assert.equal(review.summaryOf('interrupt'), 'people interrupt its runs');
});

const NOW = Date.parse('2026-12-09T12:00:00Z');
// A home folder with the seeded session twice, a file older than the window and a file that isn't a transcript.
function seedHome(extra = []) {
  const home = mkdtempSync(join(tmpdir(), 'transcript-review-'));
  const project = join(home, '.claude', 'projects', `-home-fixture-${SECRET}`);
  mkdirSync(project, { recursive: true });
  writeFileSync(join(project, 'one.jsonl'), jsonl(seeded));
  writeFileSync(join(project, 'two.jsonl'), jsonl([...seeded, ...extra]));
  writeFileSync(join(project, 'old.jsonl'), jsonl(seeded));
  utimesSync(join(project, 'old.jsonl'), new Date(NOW - 40 * 86400000), new Date(NOW - 40 * 86400000));
  writeFileSync(join(project, 'notes.txt'), SECRET);
  for (const name of ['one.jsonl', 'two.jsonl']) utimesSync(join(project, name), new Date(NOW - 86400000), new Date(NOW - 86400000));
  return home;
}
// A stand-in gh: answers each call from the routes, records it, and fails a call no route answers.
function standIn(routes) {
  const calls = [];
  const gh = (args, input) => {
    calls.push({ args, input });
    const route = routes.find(([pattern]) => pattern.test(args.join(' ')));
    return route ? { code: 0, stdout: JSON.stringify(route[1]), stderr: '' } : { code: 1, stdout: '', stderr: 'no route' };
  };
  return { gh, calls };
}
const run = async (argv, { routes = [], answers = [], extra = [] } = {}) => {
  const home = seedHome(extra);
  const lines = [];
  const { gh, calls } = standIn(routes);
  const asked = [];
  const ask = async (question) => (asked.push(question), answers.shift() ?? false);
  try {
    const code = await review.main(argv, { gh, log: (line) => lines.push(line), ask, home, now: () => NOW, commands: () => COMMANDS });
    return { code, out: lines.join('\n'), calls, asked };
  } finally {
    rmSync(home, { recursive: true, force: true });
  }
};

test('the report counts each seeded correction under its command, from the transcripts in the window only', async () => {
  const { code, out, calls } = await run([]);
  assert.equal(code, 0);
  assert.match(out, /2 transcripts changed from 2026-11-09 to 2026-12-09, holding 6 runs of the shipped commands/);
  assert.match(out, /- \*\*plan-issue\*\*: 4 runs, 10 corrections\n {2}- People interrupt its runs: 4 times in 4 runs/);
  assert.match(out, /- \*\*ship-plan\*\*: 2 runs, 2 corrections\n {2}- People point its runs to another way: 2 times in 2 runs/);
  assert.ok(!out.includes(SECRET), out);
  assert.equal(calls.length, 0);
});

test('an entry it cannot read stops the review with its file and line, and prints no report', async () => {
  const { code, out } = await run([], { extra: [{ type: 'assistant', message: {} }, { type: 'user', message: { content: 'x' } }] });
  assert.equal(code, 1);
  assert.match(out, /two\.jsonl:21: the assistant entry has no readable message/);
  assert.doesNotMatch(out, /Corrections in your/);
});

test('a bad --days and a bad --repo stop with the usage', async () => {
  assert.equal((await run(['--days', '0'])).code, 1);
  assert.equal((await run(['--repo', '../x'])).code, 1);
});

const filing = [
  [/^auth status/, {}],
  [/^api user/, 'me'],
  [/issues\?labels=feedback&state=open/, [{ number: 5, title: 'plan-issue: people interrupt its runs', author_association: 'MEMBER' }]],
  [/^api repos\/Org\/repo\/issues(\/5\/comments)? --input -/, { html_url: 'https://github.com/Org/repo/issues/9' }],
];

test('--file offers each kind that came back, comments on an open issue of the same title, and files only what the person confirms', async () => {
  const { code, calls, asked } = await run(['--file', '--repo', 'Org/repo'], { routes: filing, answers: [true, true, false] });
  assert.equal(code, 0);
  assert.equal(asked.length, 5);
  assert.match(asked[0], /Comment on Org\/repo#5/);
  const posts = calls.filter((call) => call.input !== undefined);
  assert.deepEqual(posts.map((call) => call.args[1]), ['repos/Org/repo/issues/5/comments', 'repos/Org/repo/issues']);
  const filed = JSON.parse(posts[1].input);
  assert.deepEqual([filed.labels, filed.type], [['feedback'], 'Task']);
  for (const post of posts) assert.ok(!post.input.includes(SECRET) && !post.input.includes('/home/fixture'), post.input);
});

test('--file stops on a failed read of the open feedback issues and files nothing', async () => {
  const { code, out, calls } = await run(['--file', '--repo', 'Org/repo'], { routes: filing.filter(([pattern]) => !/labels/.test(pattern.source)), answers: [true] });
  assert.equal(code, 1);
  assert.match(out, /Couldn't read Org\/repo's open feedback issues: no route\. Nothing was filed\./);
  assert.equal(calls.filter((call) => call.input !== undefined).length, 0);
});

test('--file without a terminal to ask on stops before it reads anything', async () => {
  const lines = [];
  assert.equal(await review.main(['--file'], { gh: () => ({ code: 0 }), log: (line) => lines.push(line), commands: () => COMMANDS }), 1);
  assert.match(lines.join('\n'), /run it in a terminal/);
});

test('a transcript decodes as strict UTF-8: bytes that are not stop it at their line, unless they end a half-written last line', () => {
  const good = jsonl(seeded.slice(0, 2));
  assert.equal(review.decodeTranscript(Buffer.from(good), 'f.jsonl'), good);
  const bad = Buffer.concat([Buffer.from('{}\n'), Buffer.from([0x7b, 0xc3, 0x28, 0x7d, 0x0a]), Buffer.from('{}\n')]);
  assert.throws(() => review.decodeTranscript(bad, 'g.jsonl'), (error) => error instanceof review.TranscriptError && /g\.jsonl:2: not UTF-8 text/.test(error.message));
  assert.equal(review.decodeTranscript(Buffer.concat([Buffer.from(good), Buffer.from([0x7b, 0xe2, 0x82])]), 'h.jsonl'), good);
});

test('a transcript with bytes that are not UTF-8 stops the review with its file and line, and prints no report', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'transcript-review-bytes-'));
  try {
    mkdirSync(join(dir, 'project'));
    writeFileSync(join(dir, 'project', 'bad.jsonl'), Buffer.concat([Buffer.from(jsonl(seeded.slice(0, 2))), Buffer.from([0x7b, 0xff, 0x7d, 0x0a])]));
    const { code, out } = await run(['--dir', dir]);
    assert.equal(code, 1);
    assert.match(out, /bad\.jsonl:3: not UTF-8 text: Claude Code's transcript format is internal/);
    assert.doesNotMatch(out, /Corrections in your/);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('a transcript with CRLF line endings reads the same entries, line numbers and runs, and names a bad entry by its line', () => {
  const crlf = (text) => text.replaceAll('\n', '\r\n');
  assert.deepEqual(review.readTranscript(crlf(jsonl(seeded)), 'crlf.jsonl'), review.readTranscript(jsonl(seeded), 'crlf.jsonl'));
  assert.deepEqual(review.findRuns(review.readTranscript(crlf(jsonl(seeded)), 'crlf.jsonl'), COMMANDS), review.findRuns(review.readTranscript(jsonl(seeded), 'crlf.jsonl'), COMMANDS));
  assert.throws(() => review.readTranscript(crlf('{}\nnot json\n{}\n'), 'e.jsonl'), /e\.jsonl:2: not a JSON entry/);
});

test('a command list it cannot read stops the review with a message that names the commands folder, not the transcripts', async () => {
  const lines = [];
  const commands = () => {
    throw new Error('no such folder');
  };
  assert.equal(await review.main([], { gh: () => ({ code: 1 }), log: (line) => lines.push(line), home: tmpdir(), now: () => NOW, commands }), 1);
  assert.match(lines.join('\n'), /^Can't read the shipped commands in \.claude\/commands: no such folder$/);
});

test('--file stops on a failed read of the signed-in login and files nothing', async () => {
  const { code, out, calls } = await run(['--file', '--repo', 'Org/repo'], { routes: filing.filter(([pattern]) => !/user/.test(pattern.source)), answers: [true] });
  assert.equal(code, 1);
  assert.match(out, /Couldn't read the login gh is signed in with: no route\. Nothing was filed\./);
  assert.equal(calls.filter((call) => call.args.join(' ').includes('labels=feedback') || call.input !== undefined).length, 0);
});

test('--file stops when gh is not signed in, before it reads anything', async () => {
  const { code, out, calls } = await run(['--file', '--repo', 'Org/repo'], { routes: filing.filter(([pattern]) => !/auth/.test(pattern.source)), answers: [true] });
  assert.equal(code, 1);
  assert.match(out, /gh isn't signed in to github\.com: run gh auth login\./);
  assert.deepEqual(calls.map((call) => call.args.join(' ')), ['auth status --hostname github.com']);
});

test('--file stops on an answer of the open feedback issues that is not a list, and files nothing', async () => {
  const routes = [filing[0], filing[1], [/issues\?labels=feedback&state=open/, { message: 'not a list' }], filing[3]];
  const { code, out, calls } = await run(['--file', '--repo', 'Org/repo'], { routes, answers: [true] });
  assert.equal(code, 1);
  assert.match(out, /Couldn't read Org\/repo's open feedback issues: the answer is not a list\. Nothing was filed\./);
  assert.equal(calls.filter((call) => call.input !== undefined).length, 0);
});

test('--file reads the open feedback issues page by page until a page holds fewer than 100', async () => {
  const others = Array.from({ length: 100 }, (_, index) => ({ number: 100 + index, title: `other ${index}`, author_association: 'NONE' }));
  const routes = [filing[0], filing[1], [/&page=1$/, others], [/&page=2$/, [{ number: 5, title: 'plan-issue: people interrupt its runs', author_association: 'OWNER' }]], filing[3]];
  const { code, calls, asked } = await run(['--file', '--repo', 'Org/repo'], { routes, answers: [true] });
  assert.equal(code, 0);
  assert.deepEqual(calls.map((call) => call.args[1]).filter((path) => path.includes('labels=feedback')).map((path) => path.slice(-6)), ['page=1', 'page=2']);
  assert.match(asked[0], /Comment on Org\/repo#5/);
});

test('--file counts a failed comment and a failed issue, goes on to the next, and exits with 1', async () => {
  const { code, out, asked } = await run(['--file', '--repo', 'Org/repo'], { routes: filing.slice(0, 3), answers: [true, true] });
  assert.equal(code, 1);
  assert.equal(asked.length, 5);
  assert.match(out, /Couldn't comment "plan-issue: people interrupt its runs": no route/);
  assert.match(out, /Couldn't file "plan-issue: people tell its runs a result is wrong": no route/);
});

test('--file with no kind that came back says so and calls no gh', async () => {
  const lines = [];
  const calls = [];
  const rows = [{ command: 'plan-issue', runs: 1, corrections: 1, kinds: [{ key: 'interrupt', count: 1, runsWith: 1 }] }];
  const gh = (args) => (calls.push(args), { code: 0, stdout: '[]', stderr: '' });
  const code = await review.fileIssues(rows, { from: '2026-11-09', to: '2026-12-09' }, { gh, log: (line) => lines.push(line), ask: async () => true, repo: 'Org/repo' });
  assert.equal(code, 0);
  assert.match(lines.join('\n'), /No kind of correction came back in 2 runs or more: nothing to file\./);
  assert.equal(calls.length, 0);
});

test('a transcripts folder it cannot read stops the review and names the folder', async () => {
  const { code, out } = await run(['--dir', join(tmpdir(), 'transcript-review-no-such-folder')]);
  assert.equal(code, 1);
  assert.match(out, /Can't read the transcripts in .*transcript-review-no-such-folder: ENOENT/);
  assert.doesNotMatch(out, /Corrections in your/);
});
