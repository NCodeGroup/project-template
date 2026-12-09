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
