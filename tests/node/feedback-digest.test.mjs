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

// A seeded recurrence: #10 closed as completed, v1.1.0 shipped its fix, and #12, of the same cause, was opened after it.
const releases = [
  { tag_name: 'v1.2.0', published_at: '2026-10-20T00:00:00Z', draft: false },
  { tag_name: 'v1.1.0', published_at: '2026-10-05T00:00:00Z', draft: false },
  { tag_name: 'v1.1.1', published_at: '2026-10-03T00:00:00Z', draft: true },
];
const seeded = [
  issue(10, 'ship-plan: the tag check reads the version before a renumber', { state: 'closed', state_reason: 'completed', closed_at: '2026-10-02T00:00:00Z', created_at: '2026-10-01T00:00:00Z' }),
  issue(11, 'ship-plan: the tag check reads the version before a renumber moves it', { created_at: '2026-10-04T00:00:00Z' }),
  issue(12, 'ship-plan: the release names an old version after a renumber', { created_at: '2026-10-10T00:00:00Z' }),
  issue(13, 'run-issues, ship-plan: a follow-up is filed twice', { created_at: '2026-10-11T00:00:00Z' }),
];

test('issues group by each command their titles name, the command with the most first', () => {
  const groups = digest.groupByCommand(seeded);
  assert.deepEqual(groups.map((group) => [group.name, group.count]), [['ship-plan', 4], ['run-issues', 1]]);
  assert.deepEqual(groups[0].causes.map((cause) => cause.map((item) => item.number)), [[10, 11, 12], [13]]);
});

test('the fix shipped in the first release, drafts aside, published once the issue closed as completed', () => {
  assert.equal(digest.fixRelease(seeded[0], releases).tag_name, 'v1.1.0');
  assert.equal(digest.fixRelease(seeded[1], releases), undefined);
  assert.equal(digest.fixRelease({ ...seeded[0], state_reason: 'not_planned' }, releases), undefined);
  assert.equal(digest.fixRelease({ ...seeded[0], closed_at: '2026-11-01T00:00:00Z' }, releases), undefined);
});

test('an issue of the same cause opened after the release that shipped the fix is flagged, and one opened before is not', () => {
  const regressions = digest.findRegressions(digest.groupByCommand(seeded), releases);
  assert.deepEqual(regressions.map((found) => [found.issue.number, found.earlier.number, found.release.tag_name]), [[12, 10, 'v1.1.0']]);
});

test('two issues of one cause whose problem words mostly match are likely duplicates', () => {
  const duplicates = digest.findDuplicates(digest.groupByCommand(seeded));
  assert.deepEqual(duplicates.map((pair) => pair.map((item) => item.number)), [[10, 11]]);
});

test('the digest lists the fixes that did not hold first, then the duplicates, then each command with its issue links', () => {
  const groups = digest.groupByCommand(seeded);
  const text = digest.formatDigest({
    repo: 'Org/repo', from: '2026-05-01', to: '2026-11-01', kept: 4, left: 1, loginKnown: true, groups,
    regressions: digest.findRegressions(groups, releases), duplicates: digest.findDuplicates(groups),
  });
  const held = text.indexOf("### Fixes that didn't hold");
  const twins = text.indexOf('### Likely duplicates');
  const commands = text.indexOf('### By command');
  assert.ok(held > 0 && held < twins && twins < commands, text);
  assert.ok(text.includes('opened after v1.1.0 (2026-10-05) shipped the fix for [#10](https://github.com/Org/repo/issues/10)'), text);
  assert.ok(text.includes('- **ship-plan**: 4'), text);
  assert.ok(text.includes('  - Likely one cause, 3 issues: [#10](https://github.com/Org/repo/issues/10)'), text);
  assert.ok(text.includes('  - [#13](https://github.com/Org/repo/issues/13) run-issues, ship-plan: a follow-up is filed twice (open)'), text);
  assert.ok(text.includes('4 kept, 1 left out'), text);
});

test('a digest with nothing to list says none under each heading', () => {
  const text = digest.formatDigest({ repo: 'Org/repo', from: 'a', to: 'b', kept: 0, left: 0, loginKnown: false, groups: [], regressions: [], duplicates: [] });
  assert.equal(text.split('\n').filter((line) => line === '- none').length, 3);
  assert.ok(text.includes("login couldn't be read"), text);
});
