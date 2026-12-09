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

// The path main reads the feedback issues from, as the stand-in's routes key it.
const ISSUES = 'repos/Org/repo/issues?labels=feedback&state=all&sort=created&direction=desc';
// A stand-in gh: records every call and its input, answers auth from routes.auth, and each api call from routes, keyed
// by the path without per_page and page. A list is served page by page; { fail } fails as gh does; a path routes
// doesn't name fails with HTTP 404.
function stand(routes = {}) {
  const calls = [];
  const lines = [];
  const gh = (args, input) => {
    calls.push({ args, input });
    if (args[0] === 'auth') return routes.auth ?? { code: 0, stdout: '', stderr: '' };
    const [path, query = ''] = args[1].split('?');
    const params = query.split('&').filter(Boolean);
    const param = (name) => params.find((pair) => pair.startsWith(`${name}=`))?.slice(name.length + 1);
    const kept = params.filter((pair) => !/^(page|per_page)=/.test(pair));
    const answer = routes[kept.length > 0 ? `${path}?${kept.join('&')}` : path];
    if (answer === undefined) return { code: 1, stdout: '', stderr: 'gh: Not Found (HTTP 404)' };
    if (answer.fail) return { code: 1, stdout: '', stderr: answer.fail };
    const page = Number(param('page') ?? 1);
    const size = Number(param('per_page') ?? 30);
    const body = Array.isArray(answer) ? answer.slice((page - 1) * size, page * size) : answer;
    return { code: 0, stdout: JSON.stringify(body), stderr: '' };
  };
  return { gh, calls, lines, log: (line) => lines.push(line), now: () => Date.parse('2026-11-01T00:00:00Z') };
}
const routes = (extra = {}) => ({
  [ISSUES]: [
    ...seeded,
    issue(14, 'ship-plan: an outsider asks for a change', { author_association: 'NONE', user: { login: 'outsider' } }),
    issue(15, 'ship-plan: the run login filed this', { author_association: 'NONE', user: { login: 'runner' } }),
    issue(16, 'a pull request', { pull_request: {} }),
    issue(9, 'ship-plan: opened before the window', { created_at: '2025-01-01T00:00:00Z' }),
  ],
  'repos/Org/repo/releases': releases,
  user: { login: 'runner' },
  ...extra,
});

test('a bad argument returns 1 with no call, and --help returns 0', async () => {
  for (const argv of [[], ['--repo', 'nameonly'], ['--repo', 'Org/..'], ['--repo', 'Org/repo', '--days', '0'], ['--repo', 'Org/repo', '--comment', 'x'], ['--bogus']]) {
    const s = stand();
    assert.equal(await digest.main(argv, s), 1, argv.join(' '));
    assert.equal(s.calls.length, 0, argv.join(' '));
  }
  assert.equal(await digest.main(['--help'], stand()), 0);
});

test('it keeps the issues the own people or the run login wrote, in the window, pull requests aside', async () => {
  const s = stand(routes());
  assert.equal(await digest.main(['--repo', 'Org/repo'], s), 0);
  const text = s.lines.join('\n');
  assert.ok(text.includes('5 kept, 1 left out'), text);
  assert.ok(text.includes('[#15]') && !text.includes('[#14]') && !text.includes('[#16]') && !text.includes('[#9]'), text);
  assert.ok(text.includes('shipped the fix for [#10]'), text);
  assert.ok(!s.calls.some((call) => call.args.includes('--input')), 'no comment without --comment');
});

test('a failed read of the issues or the releases stops it with the reason and no digest', async () => {
  for (const [path, what] of [[ISSUES, 'feedback issues'], ['repos/Org/repo/releases', 'releases']]) {
    const s = stand(routes({ [path]: { fail: 'gh: Server Error (HTTP 502)' } }));
    assert.equal(await digest.main(['--repo', 'Org/repo'], s), 1, what);
    assert.ok(s.lines.some((line) => line === `Couldn't read Org/repo's ${what}: gh: Server Error (HTTP 502)`), s.lines.join('\n'));
    assert.ok(!s.lines.some((line) => line.includes('Feedback digest')), what);
  }
});

test('a failed read of the login keeps only the own people, and says so', async () => {
  const s = stand(routes({ user: { fail: 'gh: Forbidden (HTTP 403)' } }));
  assert.equal(await digest.main(['--repo', 'Org/repo'], s), 0);
  const text = s.lines.join('\n');
  assert.ok(text.includes('4 kept, 2 left out') && text.includes("login couldn't be read"), text);
});

test('--comment posts the digest on that issue and prints its URL, and a failed post returns 1', async () => {
  const s = stand(routes({ 'repos/Org/repo/issues/7/comments': { html_url: 'https://github.com/Org/repo/issues/7#issuecomment-1' } }));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], s), 0);
  const post = s.calls.find((call) => call.args[1] === 'repos/Org/repo/issues/7/comments');
  assert.deepEqual(post.args.slice(2), ['--input', '-']);
  assert.ok(JSON.parse(post.input).body.startsWith('## Feedback digest: Org/repo'));
  assert.ok(s.lines.includes('Posted the digest: https://github.com/Org/repo/issues/7#issuecomment-1'), s.lines.join('\n'));
  const failed = stand(routes());
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], failed), 1);
  assert.ok(failed.lines.some((line) => line.startsWith("Couldn't post the digest on Org/repo#7")), failed.lines.join('\n'));
});

test('runGh passes the input to gh and turns a timeout into a failure', () => {
  let seen;
  const ok = digest.runGh(['api', 'user'], 'in', (command, args, options) => {
    seen = { command, args, input: options.input };
    return { status: 0, stdout: '{}', stderr: '' };
  });
  assert.deepEqual(seen, { command: 'gh', args: ['api', 'user'], input: 'in' });
  assert.equal(ok.code, 0);
  assert.equal(digest.runGh(['api', 'user'], undefined, () => ({ error: { code: 'ETIMEDOUT' } })).code, 1);
});

// 250 feedback issues over three pages, newest first, one a day back from the stand-in's now: #2000 a day old, #1751
// 250 days old.
const DAY = 24 * 3600000;
const paged = Array.from({ length: 250 }, (_, i) => issue(2000 - i, `paging: item${2000 - i}`, { created_at: new Date(Date.parse('2026-11-01T00:00:00Z') - (i + 1) * DAY).toISOString() }));
const pagesOf = (s, path) => s.calls.filter((call) => call.args[0] === 'api' && call.args[1].startsWith(`${path}?`)).map((call) => /[?&]page=(\d+)/.exec(call.args[1])[1]);

test('it reads the issues page by page until a page ends past the window, and keeps only those in it', async () => {
  const s = stand(routes({ [ISSUES]: paged }));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--days', '220'], s), 0);
  const text = s.lines.join('\n');
  assert.ok(text.includes('220 kept, 0 left out'), text);
  assert.ok(text.includes('[#1850]') && text.includes('[#1781]') && !text.includes('[#1780]'), text);
  assert.deepEqual(pagesOf(s, 'repos/Org/repo/issues'), ['1', '2', '3']);
  const short = stand(routes({ [ISSUES]: paged }));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--days', '30'], short), 0);
  assert.ok(short.lines.join('\n').includes('30 kept, 0 left out'), short.lines.join('\n'));
  assert.deepEqual(pagesOf(short, 'repos/Org/repo/issues'), ['1']);
});

test('it reads the releases past the first page', async () => {
  const many = Array.from({ length: 149 }, (_, i) => ({ tag_name: `v0.${i}.0`, published_at: '2025-06-01T00:00:00Z', draft: false }));
  many.push({ tag_name: 'v9.9.9', published_at: '2026-10-05T00:00:00Z', draft: false });
  const s = stand(routes({ 'repos/Org/repo/releases': many }));
  assert.equal(await digest.main(['--repo', 'Org/repo'], s), 0);
  assert.ok(s.lines.join('\n').includes('opened after v9.9.9 (2026-10-05) shipped the fix for [#10]'), s.lines.join('\n'));
  assert.deepEqual(pagesOf(s, 'repos/Org/repo/releases'), ['1', '2']);
});

test('an issues answer that is not a list, or not JSON, stops it with the reason and no digest', async () => {
  const list = stand(routes({ [ISSUES]: { message: 'not a list' } }));
  assert.equal(await digest.main(['--repo', 'Org/repo'], list), 1);
  assert.ok(list.lines.includes("Couldn't read Org/repo's feedback issues: the answer is not a list"), list.lines.join('\n'));
  assert.ok(!list.lines.some((line) => line.includes('Feedback digest')), list.lines.join('\n'));
  const text = stand(routes());
  const gh = (args, input) => (args[0] === 'api' && args[1].startsWith(`${ISSUES}&`) ? { code: 0, stdout: '<html>', stderr: '' } : text.gh(args, input));
  assert.equal(await digest.main(['--repo', 'Org/repo'], { ...text, gh }), 1);
  assert.ok(text.lines.includes("Couldn't read Org/repo's feedback issues: an answer that is not JSON"), text.lines.join('\n'));
  assert.ok(!text.lines.some((line) => line.includes('Feedback digest')), text.lines.join('\n'));
});

test('--days takes 1 to 3650, and refuses 3651 with no call', async () => {
  for (const days of ['1', '3650']) assert.equal(await digest.main(['--repo', 'Org/repo', '--days', days], stand(routes())), 0, days);
  const s = stand(routes());
  assert.equal(await digest.main(['--repo', 'Org/repo', '--days', '3651'], s), 1);
  assert.equal(s.calls.length, 0);
});

test('a digest of exactly 65000 characters is posted, and one a character longer is not', async () => {
  const sized = (length) => routes({ [ISSUES]: [issue(20, `pad: ${'x'.repeat(length)}`)], 'repos/Org/repo/issues/7/comments': { html_url: 'u' } });
  const probe = stand(sized(1000));
  assert.equal(await digest.main(['--repo', 'Org/repo'], probe), 0);
  const length = 1000 + 65000 - (probe.lines[0].length + 1);
  const fits = stand(sized(length));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], fits), 0);
  assert.equal(JSON.parse(fits.calls.find((call) => call.args.includes('--input')).input).body.length, 65000);
  const over = stand(sized(length + 1));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], over), 1);
  assert.ok(over.lines.includes('The digest is 65001 characters, over the 65000 a comment holds: run it with a smaller --days.'), over.lines.at(-1));
  assert.ok(!over.calls.some((call) => call.args.includes('--input')), 'no post');
});

test('gh not signed in returns 1 with the sign-in message and no api call', async () => {
  const s = stand(routes({ auth: { code: 1, stdout: '', stderr: 'not logged in' } }));
  assert.equal(await digest.main(['--repo', 'Org/repo'], s), 1);
  assert.deepEqual(s.lines, ["gh isn't signed in to github.com: run gh auth login."]);
  assert.ok(!s.calls.some((call) => call.args[0] === 'api'), 'no api call');
});

test('of two fixes of one cause, a later issue names the release that shipped last', () => {
  const issues = [
    issue(30, 'ship-plan: the tag check reads the stale version again', { state: 'closed', state_reason: 'completed', closed_at: '2026-10-12T00:00:00Z', created_at: '2026-10-06T00:00:00Z' }),
    issue(31, 'ship-plan: the tag check reads the stale version', { state: 'closed', state_reason: 'completed', closed_at: '2026-10-02T00:00:00Z', created_at: '2026-10-01T00:00:00Z' }),
    issue(32, 'ship-plan: the tag check reads the stale version once more', { created_at: '2026-10-25T00:00:00Z' }),
  ];
  const regressions = digest.findRegressions(digest.groupByCommand(issues), releases);
  assert.deepEqual(regressions.map((found) => [found.issue.number, found.earlier.number, found.release.tag_name]), [[32, 30, 'v1.2.0'], [30, 31, 'v1.1.0']]);
});

test('runGh turns a gh that cannot start, or one a signal stops, into a failure', () => {
  const missing = digest.runGh(['api', 'user'], undefined, () => ({ error: Object.assign(new Error('spawn gh ENOENT'), { code: 'ENOENT' }) }));
  assert.deepEqual(missing, { code: 1, stdout: '', stderr: 'spawn gh ENOENT' });
  const stopped = digest.runGh(['api', 'user'], undefined, () => ({ status: null, signal: 'SIGTERM', stdout: 'part', stderr: '' }));
  assert.deepEqual(stopped, { code: 1, stdout: 'part', stderr: 'gh was stopped by SIGTERM' });
});

test('a post whose answer is not JSON still returns 0 and names the issue', async () => {
  const s = stand(routes());
  const gh = (args, input) => (args.includes('--input') ? { code: 0, stdout: 'not json', stderr: '' } : s.gh(args, input));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], { ...s, gh }), 0);
  assert.ok(s.lines.includes('Posted the digest: on Org/repo#7'), s.lines.join('\n'));
});

test('word sets exactly at CAUSE_THRESHOLD share a cause, and exactly at DUPLICATE_THRESHOLD are duplicates', () => {
  const causes = (a, b) => digest.groupByCause([issue(1, `x: ${a}`), issue(2, `x: ${b}`)]).length;
  assert.equal(causes('alpha bravo charlie delta echo foxtrot golf', 'alpha bravo charlie hotel india juliet'), 1);
  assert.equal(causes('alpha bravo charlie delta echo foxtrot golf', 'alpha bravo charlie hotel india juliet kilo'), 2);
  const pairs = (a, b) => digest.findDuplicates(digest.groupByCommand([issue(1, `x: ${a}`), issue(2, `x: ${b}`)])).length;
  assert.equal(pairs('alpha bravo charlie', 'alpha bravo delta'), 1);
  assert.equal(pairs('alpha bravo charlie', 'alpha bravo delta echo'), 0);
});

test('a failed gh call that prints no error names its exit code, for a read and for the post', async () => {
  const read = stand(routes({ 'repos/Org/repo/releases': { fail: ' \n' } }));
  assert.equal(await digest.main(['--repo', 'Org/repo'], read), 1);
  assert.ok(read.lines.includes("Couldn't read Org/repo's releases: gh exited with code 1"), read.lines.join('\n'));
  const s = stand(routes());
  const gh = (args, input) => (args.includes('--input') ? { code: 4, stdout: '' } : s.gh(args, input));
  assert.equal(await digest.main(['--repo', 'Org/repo', '--comment', '7'], { ...s, gh }), 1);
  assert.ok(s.lines.includes("Couldn't post the digest on Org/repo#7: gh exited with code 4"), s.lines.join('\n'));
});
