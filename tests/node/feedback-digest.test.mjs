// Tests tools/feedback-digest.mjs: its grouping on seeded issues, and its main with a stand-in gh, so no network call is
// made. tests/Test-Template.ps1 runs it: node --test tests/node/feedback-digest.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as digest from '../../tools/feedback-digest.mjs';

const { groupByCause, NO_COMMAND, problemWords, similarity, subjectsOf } = digest;
const issue = (number, title, extra = {}) => ({
  number,
  title,
  state: 'open',
  created_at: '2026-11-01T00:00:00Z',
  html_url: `https://github.com/Org/repo/issues/${number}`,
  author_association: 'MEMBER',
  user: { login: 'someone' },
  ...extra,
});

test('a title names each command before its first ": ", and the rest is its problem', () => {
  assert.deepEqual(subjectsOf('plan-issue: a step breaks'), { names: ['plan-issue'], problem: 'a step breaks' });
  assert.deepEqual(subjectsOf('run-issues, ship-plan: a push fails'), { names: ['run-issues', 'ship-plan'], problem: 'a push fails' });
  assert.deepEqual(subjectsOf('ADR-0003 gives orchestration to Opus'), { names: [NO_COMMAND], problem: 'ADR-0003 gives orchestration to Opus' });
});

test('problem words are lowercased, four characters or more, and leave out the stop words', () => {
  assert.deepEqual([...problemWords('Silent on a Worktree that holds node_modules.')].sort(), ['holds', 'modules', 'node', 'worktree']);
});

test('similarity is the share of words both sets hold, and 0 for two empty sets', () => {
  assert.equal(similarity(new Set(['a1b2', 'c3d4']), new Set(['a1b2', 'e5f6'])), 1 / 3);
  assert.equal(similarity(new Set(), new Set()), 0);
});

test('issues whose problem words overlap share a likely cause, the largest cause first', () => {
  const issues = [
    issue(3, 'finish-plan: a worktree left holding pnpm junctions stops the removal'),
    issue(1, 'finish-plan: the summary names the wrong branch'),
    issue(2, 'finish-plan: a worktree left holding node_modules stops the removal'),
  ];
  const causes = groupByCause(issues);
  assert.deepEqual(causes.map((cause) => cause.map((item) => item.number)), [[2, 3], [1]]);
});
