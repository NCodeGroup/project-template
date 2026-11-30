// Tests tools/outside-contributions.mjs with a stand-in gh that answers each REST path from a table, so no network call
// is made. tests/Test-OutsideContributions.ps1 runs it: node --test tests/node/outside-contributions.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { answerPolicy, formatDuration, main, median, runGh } from '../../tools/outside-contributions.mjs';

const NOW = Date.parse('2026-11-28T12:00:00Z');
const HOUR = 3600000;
const DAY = 24 * HOUR;
const at = (ms) => new Date(NOW - ms).toISOString();
const base64 = (text) => Buffer.from(text, 'utf8').toString('base64');
const answers = (text) => ({ encoding: 'base64', content: base64(text) });

// A stand-in gh: records every call, answers auth from routes.auth, and each api --include call from routes, keyed by
// the path without per_page and page, with the status line and headers gh prints before the body, a failure's too. A
// list is served page by page; { status, stderr } fails as gh does; { raw } is the body; { noRequest } fails as gh does
// when it sends no request; a path routes doesn't name answers 404.
const response = (status, body) => `HTTP/2.0 ${status} ${status === 200 ? 'OK' : 'Error'}\r\nContent-Type: application/json\r\n\r\n${body}`;
function stand(routes = {}) {
  const calls = [];
  const lines = [];
  const gh = (args) => {
    calls.push(args);
    if (args[0] === 'auth') return routes.auth ?? { code: 0, stdout: '', stderr: '' };
    assert.equal(args[1], '--include');
    const [path, query = ''] = args[2].split('?');
    const params = query.split('&').filter(Boolean);
    const param = (name) => params.find((pair) => pair.startsWith(`${name}=`))?.slice(name.length + 1);
    const page = Number(param('page') ?? 1);
    const size = Number(param('per_page') ?? 30);
    const kept = params.filter((pair) => !/^(page|per_page)=/.test(pair));
    const key = decodeURIComponent(kept.length > 0 ? `${path}?${kept.join('&')}` : path);
    const answer = routes[key] ?? { status: 404, stderr: 'gh: Not Found (HTTP 404)' };
    if (answer.noRequest) return { code: 1, stdout: '', stderr: answer.stderr };
    if (answer.status) return { code: 1, stdout: response(answer.status, JSON.stringify({ message: 'Error', status: String(answer.status) })), stderr: answer.stderr ?? '' };
    if (answer.raw !== undefined) return { code: 0, stdout: response(200, answer.raw), stderr: '' };
    const body = Array.isArray(answer) ? answer.slice((page - 1) * size, page * size) : answer;
    return { code: 0, stdout: response(200, JSON.stringify(body)), stderr: '' };
  };
  return { gh, calls, lines, log: (line) => lines.push(line), now: () => NOW };
}

const apiPaths = (calls) => calls.filter((call) => call[0] === 'api').map((call) => call[2]);

test('--help returns 0, makes no call and logs the usage', async () => {
  const s = stand();
  assert.equal(await main(['--help'], s), 0);
  assert.equal(s.calls.length, 0);
  assert.ok(s.lines.some((line) => line.includes('--owner')));
});

test('neither or both of --owner and --repo, a bad --repo or --days out of range returns 1 with no call', async () => {
  for (const argv of [[], ['--owner', 'Org', '--repo', 'Org/a'], ['--repo', 'nameonly'], ['--owner', 'Org', '--days', '0'], ['--owner', 'Org', '--days', '366'], ['--owner', 'Org', '--days', 'x'], ['--repo', 'Org/.'], ['--repo', 'Org/..']]) {
    const s = stand();
    assert.equal(await main(argv, s), 1, argv.join(' '));
    assert.equal(s.calls.length, 0, argv.join(' '));
  }
});

test('--repo takes a repository whose name starts with a dot', async () => {
  const s = stand({ 'repos/Org/.github/contents/.copier-answers.yml': answers('contributions: curated\n') });
  assert.equal(await main(['--repo', 'Org/.github'], s), 0);
  assert.match(s.lines.join('\n'), /Org\/\.github: curated, from its \.copier-answers\.yml, not reported/);
});

test('gh not signed in returns 1 and says to sign in', async () => {
  const s = stand({ auth: { code: 1, stdout: '', stderr: 'not logged in' } });
  assert.equal(await main(['--owner', 'Org'], s), 1);
  assert.ok(s.lines.some((line) => line.includes('gh auth login')));
});

test("an organization whose repositories can't be listed returns 1 with the reason", async () => {
  const s = stand({ 'orgs/Org/repos?type=public': { status: 403, stderr: 'gh: Forbidden (HTTP 403)' } });
  assert.equal(await main(['--owner', 'Org'], s), 1);
  assert.ok(s.lines.some((line) => line.includes("Couldn't list Org's repositories: gh: Forbidden (HTTP 403)")));
});

test('each repository gets its policy from the answers file, or the property without one, and only open is reported', async () => {
  const s = stand({
    'orgs/Org/repos?type=public': [
      { full_name: 'Org/fromanswer' },
      { full_name: 'Org/fromproperty' },
      { full_name: 'Org/curated' },
      { full_name: 'Org/noanswer' },
      { full_name: 'Org/unknown' },
      { full_name: 'Org/broken' },
      { full_name: 'Org/bare' },
      { full_name: 'Org/old', archived: true },
      { full_name: 'Org/copy', fork: true },
    ],
    'repos/Org/fromanswer/contents/.copier-answers.yml': answers('project_name: a\r\ncontributions: open\r\n'),
    'repos/Org/fromanswer/pulls?state=all&sort=created&direction=desc': [],
    'repos/Org/fromanswer/issues?state=open&labels=good first issue': [],
    'repos/Org/fromproperty/properties/values': [{ property_name: 'contribution-policy', value: 'maintainers' }],
    'repos/Org/curated/contents/.copier-answers.yml': answers('contributions: "curated" # the default\n'),
    'repos/Org/noanswer/contents/.copier-answers.yml': answers('project_name: a\n'),
    'repos/Org/unknown/contents/.copier-answers.yml': answers('contributions: Open\n'),
    'repos/Org/broken/contents/.copier-answers.yml': { status: 500, stderr: 'gh: Server Error (HTTP 500)' },
    'repos/Org/bare/properties/values': [],
  });
  assert.equal(await main(['--owner', 'Org'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /Org\/fromanswer: open, from its \.copier-answers\.yml/);
  assert.match(text, /Org\/fromproperty: maintainers, from its contribution-policy property, not reported/);
  assert.match(text, /Org\/curated: curated, from its \.copier-answers\.yml, not reported/);
  assert.match(text, /Org\/noanswer: no policy \(its \.copier-answers\.yml has no contributions answer\), not reported/);
  assert.match(text, /Org\/unknown: no policy \(its \.copier-answers\.yml answers contributions with 'Open', which this tool doesn't know\)/);
  assert.match(text, /Org\/broken: no policy \(couldn't read \.copier-answers\.yml: gh: Server Error \(HTTP 500\)\)/);
  assert.match(text, /Org\/bare: no policy \(it has no \.copier-answers\.yml and no contribution-policy property\)/);
  assert.doesNotMatch(text, /Org\/old|Org\/copy/);
  // Only the open repository's lists are read.
  assert.ok(apiPaths(s.calls).every((path) => !path.includes('/pulls') || path.startsWith('repos/Org/fromanswer/')));
});

test('an open repository reports its outside pull requests, the first maintainer response, returning authors and good first issues', async () => {
  const pull = (number, user, association, created, extra = {}) => ({
    number, user: { login: user, type: user.endsWith('[bot]') ? 'Bot' : 'User' }, author_association: association, created_at: at(created), state: 'open', merged_at: null, ...extra,
  });
  const merged = { state: 'closed', merged_at: at(DAY) };
  const s = stand({
    'repos/Org/lib/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/lib/pulls?state=all&sort=created&direction=desc': [
      pull(6, 'alice', 'CONTRIBUTOR', 2 * DAY, merged),
      pull(5, 'dependabot[bot]', 'NONE', 3 * DAY),
      pull(4, 'owner', 'OWNER', 4 * DAY, merged),
      pull(3, 'alice', 'FIRST_TIME_CONTRIBUTOR', 10 * DAY, merged),
      pull(2, 'bob', 'NONE', 20 * DAY, { state: 'closed', merged_at: null }),
      pull(1, 'carol', 'FIRST_TIMER', 95 * DAY, merged),
    ],
    // #6: a bot and the author answer first; the maintainer's comment comes 2 h in.
    'repos/Org/lib/issues/6/comments': [
      { created_at: at(2 * DAY - HOUR), author_association: 'MEMBER', user: { login: 'review[bot]', type: 'Bot' } },
      { created_at: at(2 * DAY - HOUR), author_association: 'CONTRIBUTOR', user: { login: 'alice' } },
      { created_at: at(2 * DAY - 2 * HOUR), author_association: 'MEMBER', user: { login: 'owner' } },
    ],
    'repos/Org/lib/pulls/6/reviews': [],
    'repos/Org/lib/pulls/6/comments': [],
    // #3: the review, 30 h in, comes before the review comment.
    'repos/Org/lib/issues/3/comments': [],
    'repos/Org/lib/pulls/3/reviews': [{ submitted_at: at(10 * DAY - 30 * HOUR), author_association: 'OWNER', user: { login: 'owner' } }],
    'repos/Org/lib/pulls/3/comments': [{ created_at: at(10 * DAY - 40 * HOUR), author_association: 'OWNER', user: { login: 'owner' } }],
    // #2: no maintainer answered.
    'repos/Org/lib/issues/2/comments': [],
    'repos/Org/lib/pulls/2/reviews': [],
    'repos/Org/lib/pulls/2/comments': [],
    'repos/Org/lib/issues?state=open&labels=good first issue': [
      { number: 9, created_at: at(45 * DAY) },
      { number: 8, created_at: at(5 * DAY) },
      { number: 7, created_at: at(400 * DAY), pull_request: {} },
    ],
  });
  assert.equal(await main(['--repo', 'Org/lib'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /Pull requests from outside contributors: 3 opened; 2 merged, 1 closed without merging, 0 open/);
  assert.match(text, /Time to a maintainer's first comment or review: median 16 h over 2 answered; 1 with none yet/);
  assert.match(text, /Authors with two or more merged: 1, alice/);
  assert.match(text, /Open good first issues: 2, the oldest 45 days old, the median 25 days/);
  // The maintainer's and the bot's pull requests, and the one before the period, get no response read.
  assert.ok(!apiPaths(s.calls).some((path) => /\/(4|5|1)\/(comments|reviews)/.test(path)));
});

test('a list longer than one page is read to its end, and the pull requests stop at the first page past the period', async () => {
  const many = Array.from({ length: 150 }, (_, index) => ({ number: 1000 - index, user: { login: `u${index}` }, author_association: 'NONE', created_at: at(index * HOUR), state: 'open', merged_at: null }));
  const old = Array.from({ length: 150 }, (_, index) => ({ number: 500 - index, user: { login: 'late' }, author_association: 'NONE', created_at: at(200 * DAY + index * HOUR), state: 'open', merged_at: null }));
  const routes = {
    'repos/Org/big/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/big/pulls?state=all&sort=created&direction=desc': [...many, ...old],
    'repos/Org/big/issues?state=open&labels=good first issue': Array.from({ length: 101 }, (_, index) => ({ number: index, created_at: at(DAY) })),
  };
  for (const item of many) {
    routes[`repos/Org/big/issues/${item.number}/comments`] = [];
    routes[`repos/Org/big/pulls/${item.number}/reviews`] = [];
    routes[`repos/Org/big/pulls/${item.number}/comments`] = [];
  }
  const s = stand(routes);
  assert.equal(await main(['--repo', 'Org/big'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /150 opened; 0 merged, 0 closed without merging, 150 open/);
  assert.match(text, /Open good first issues: 101,/);
  const pulls = apiPaths(s.calls).filter((path) => path.startsWith('repos/Org/big/pulls?'));
  // Page 2 ends with a pull request before the period, so page 3 is never asked for.
  assert.deepEqual(pulls.map((path) => new URL(path, 'https://x/').searchParams.get('page')), ['1', '2']);
});

test("what can't be read is reported as not readable with the reason", async () => {
  const s = stand({
    'repos/Org/a/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/a/pulls?state=all&sort=created&direction=desc': { raw: 'not json' },
    'repos/Org/a/issues?state=open&labels=good first issue': { number: 1 },
    'repos/Org/b/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/b/pulls?state=all&sort=created&direction=desc': [{ number: 1, user: { login: 'x' }, author_association: 'NONE', created_at: at(DAY), state: 'open', merged_at: null }],
    'repos/Org/b/issues/1/comments': { status: 403, stderr: 'gh: Forbidden (HTTP 403)' },
    'repos/Org/b/issues?state=open&labels=good first issue': [],
    'repos/Org/c/properties/values': { status: 404, stderr: 'gh: Not Found (HTTP 404)' },
    'repos/Org/d/contents/.copier-answers.yml': { name: '.copier-answers.yml' },
  });
  assert.equal(await main(['--repo', 'Org/a', '--repo', 'Org/b', '--repo', 'Org/c', '--repo', 'Org/d'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /Org\/a: open[\s\S]*- Pull requests: not readable \(an answer that is not JSON\)/);
  assert.match(text, /- Open good first issues: not readable \(the answer is not a list\)/);
  assert.match(text, /Time to a maintainer's first comment or review: not readable for #1: gh: Forbidden \(HTTP 403\)/);
  assert.match(text, /Org\/c: no policy \(it has no \.copier-answers\.yml, and its contribution-policy property couldn't be read: gh: Not Found \(HTTP 404\)\)/);
  assert.match(text, /Org\/d: no policy \(couldn't read \.copier-answers\.yml: the contents API sent no base64 text\)/);
});

test('--days sets the period', async () => {
  const s = stand({
    'repos/Org/a/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/a/pulls?state=all&sort=created&direction=desc': [{ number: 1, user: { login: 'x' }, author_association: 'NONE', created_at: at(20 * DAY), state: 'open', merged_at: null }],
    'repos/Org/a/issues?state=open&labels=good first issue': [],
  });
  assert.equal(await main(['--repo', 'Org/a', '--days', '7'], s), 0);
  assert.match(s.lines[0], /in the last 7 days, since 2026-11-21/);
  assert.ok(s.lines.some((line) => line.includes('0 opened; 0 merged, 0 closed without merging, 0 open')));
});

test('--days 1 and --days 365 are accepted, and a pull request opened exactly at the cutoff counts', async () => {
  for (const days of ['1', '365']) {
    const s = stand({
      'repos/Org/a/contents/.copier-answers.yml': answers('contributions: open\n'),
      'repos/Org/a/pulls?state=all&sort=created&direction=desc': [],
      'repos/Org/a/issues?state=open&labels=good first issue': [],
    });
    assert.equal(await main(['--repo', 'Org/a', '--days', days], s), 0, days);
    assert.match(s.lines[0], new RegExp(`in the last ${days} days`));
  }
  const s = stand({
    'repos/Org/a/contents/.copier-answers.yml': answers('contributions: open\n'),
    'repos/Org/a/pulls?state=all&sort=created&direction=desc': [{ number: 1, user: { login: 'x' }, author_association: 'NONE', created_at: at(7 * DAY), state: 'open', merged_at: null }],
    'repos/Org/a/issues/1/comments': [],
    'repos/Org/a/pulls/1/reviews': [],
    'repos/Org/a/pulls/1/comments': [],
    'repos/Org/a/issues?state=open&labels=good first issue': [],
  });
  assert.equal(await main(['--repo', 'Org/a', '--days', '7'], s), 0);
  assert.ok(s.lines.some((line) => line.includes('1 opened; 0 merged, 0 closed without merging, 1 open')));
});

test("the status comes from the response's status line: a 404 gh words otherwise still falls back to the property, and a failure with no request doesn't", async () => {
  const s = stand({
    'repos/Org/a/contents/.copier-answers.yml': { status: 404, stderr: 'gh: something else' },
    'repos/Org/a/properties/values': [{ property_name: 'contribution-policy', value: 'curated' }],
    'repos/Org/b/contents/.copier-answers.yml': { noRequest: true, stderr: 'error connecting to api.github.com' },
  });
  assert.equal(await main(['--repo', 'Org/a', '--repo', 'Org/b'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /Org\/a: curated, from its contribution-policy property, not reported/);
  assert.match(text, /Org\/b: no policy \(couldn't read \.copier-answers\.yml: error connecting to api\.github\.com\)/);
  assert.ok(!apiPaths(s.calls).includes('repos/Org/b/properties/values'));
});

test("a property value the tool doesn't know, or a property answer that isn't a list, gives no policy", async () => {
  const s = stand({
    'repos/Org/a/properties/values': [{ property_name: 'contribution-policy', value: 'Open' }],
    'repos/Org/b/properties/values': { names: [] },
  });
  assert.equal(await main(['--repo', 'Org/a', '--repo', 'Org/b'], s), 0);
  const text = s.lines.join('\n');
  assert.match(text, /Org\/a: no policy \(it has no \.copier-answers\.yml, and its contribution-policy property is 'Open', which this tool doesn't know\), not reported/);
  assert.match(text, /Org\/b: no policy \(it has no \.copier-answers\.yml, and its contribution-policy property couldn't be read: the answer is not a list\), not reported/);
});

test("an answers file that isn't valid UTF-8 can't be read", async () => {
  const s = stand({
    'repos/Org/a/contents/.copier-answers.yml': { encoding: 'base64', content: Buffer.from([0x63, 0x3a, 0xff, 0xfe]).toString('base64') },
  });
  assert.equal(await main(['--repo', 'Org/a'], s), 0);
  assert.ok(s.lines.some((line) => line.includes("Org/a: no policy (couldn't read .copier-answers.yml: its text isn't valid UTF-8), not reported")));
});

test('answerPolicy takes only the exact values, from LF or CRLF text, without quotes or a trailing comment', () => {
  assert.deepEqual(answerPolicy('a: 1\ncontributions: maintainers\n'), { policy: 'maintainers' });
  assert.deepEqual(answerPolicy('contributions: curated\r\nb: 2\r\n'), { policy: 'curated' });
  assert.deepEqual(answerPolicy("contributions: 'open'  # chosen\n"), { policy: 'open' });
  assert.match(answerPolicy('contributions: Maintainers\n').why, /'Maintainers', which this tool doesn't know/);
  assert.match(answerPolicy('b: 2\n').why, /no contributions answer/);
});

test('formatDuration gives hours below two days and days above; median takes the middle', () => {
  assert.equal(formatDuration(5 * HOUR), '5 h');
  assert.equal(formatDuration(47.5 * HOUR), '47.5 h');
  assert.equal(formatDuration(3 * DAY + 6 * HOUR), '3.3 d');
  assert.equal(median([3, 1, 2]), 2);
  assert.equal(median([4, 1, 3, 2]), 2.5);
});

test('runGh turns a timeout, a start failure and a signal into code 1', () => {
  assert.equal(runGh(['x'], () => ({ error: { code: 'ETIMEDOUT' } })).code, 1);
  assert.match(runGh(['x'], () => ({ error: { message: 'spawn gh ENOENT' } })).stderr, /ENOENT/);
  assert.match(runGh(['x'], () => ({ signal: 'SIGTERM' })).stderr, /SIGTERM/);
  assert.deepEqual(runGh(['x'], () => ({ status: 0, stdout: 'ok', stderr: '' })), { code: 0, stdout: 'ok', stderr: '' });
});
