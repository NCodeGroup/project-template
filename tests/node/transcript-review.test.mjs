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
