// Tests template/.template/check-sign-off.mjs, which .github/workflows/sign-off.yml runs in an open repository, with a
// stand-in fetch that answers the pull request's commits from a list, so no network call is made.
// tests/Test-SignOff.ps1 runs it: node --test tests/node/check-sign-off.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { createServer } from 'node:net';
import { fileURLToPath } from 'node:url';
import { checkSignOff, readCommits, signOffEmails } from '../../template/.template/check-sign-off.mjs';

const script = fileURLToPath(new URL('../../template/.template/check-sign-off.mjs', import.meta.url));

function commit(sha, message, { email = 'ada@example.com', name = 'Ada', parents = 1 } = {}) {
  return { sha, commit: { message, author: { name, email } }, parents: Array.from({ length: parents }, (_, i) => ({ sha: `p${i}` })) };
}

// A stand-in fetch: answers each page of the commits list from commits, PAGE_SIZE at a time, and records each URL.
// status answers every call with that status; body answers it with that text.
// A read of the author's permission answers permission, 'read' unless given.
function stand(commits, { status = 200, body, permission = 'read' } = {}) {
  const urls = [];
  const fetchImpl = async (url, init) => {
    urls.push({ url, init });
    if (url.includes('/collaborators/')) return { ok: true, status: 200, json: async () => ({ permission }) };
    const page = Number(new URL(url).searchParams.get('page'));
    const items = commits.slice((page - 1) * 100, page * 100);
    return {
      ok: status >= 200 && status < 300,
      status,
      json: async () => (body === undefined ? items : JSON.parse(body)),
    };
  };
  return { fetchImpl, urls };
}

const base = { repository: 'NCodeGroup/demo', pullRequest: '7', association: 'CONTRIBUTOR', author: 'ada-l', authorType: 'User', base: 'main', token: 't' };

test('signOffEmails reads each Signed-off-by line, lower-cased, and nothing else', () => {
  const message = 'Fix it\n\nSigned-off-by: Ada Lovelace <Ada@Example.com>\nsigned-off-by:  Bob <bob@example.com>  \nCo-authored-by: Eve <eve@example.com>\nSigned-off-by: no address\n';
  assert.deepEqual(signOffEmails(message), ['ada@example.com', 'bob@example.com']);
  assert.deepEqual(signOffEmails('Signed-off-by: Ada <ada@example.com>\r\n'), ['ada@example.com']);
  assert.deepEqual(signOffEmails(undefined), []);
});

test('an outside contributor whose every commit names its author passes', async () => {
  const { fetchImpl, urls } = stand([commit('a1b2c3d4', 'One\n\nSigned-off-by: Ada <ADA@example.com>'), commit('b2c3d4e5', 'Two\n\nSigned-off-by: Ada <ada@example.com>')]);
  const result = await checkSignOff({ ...base, fetchImpl });
  assert.equal(result.ok, true);
  assert.match(result.lines.join('\n'), /Every commit \(2\)/);
  assert.equal(urls[0].url, 'https://api.github.com/repos/NCodeGroup/demo/collaborators/ada-l/permission');
  assert.equal(urls[1].url, 'https://api.github.com/repos/NCodeGroup/demo/pulls/7/commits?per_page=100&page=1');
  assert.equal(urls[0].init.headers.Authorization, 'Bearer t');
  assert.equal(urls[1].init.headers.Authorization, 'Bearer t');
});

test('a commit without a sign-off, or signed off by someone else, fails with the commit, the DCO and the rebase hint', async () => {
  const { fetchImpl } = stand([
    commit('1111111aaaa', 'Signed\n\nSigned-off-by: Ada <ada@example.com>'),
    commit('2222222bbbb', 'Unsigned'),
    commit('3333333cccc', 'Someone else\n\nSigned-off-by: Bob <bob@example.com>'),
  ]);
  const result = await checkSignOff({ ...base, fetchImpl });
  const text = result.lines.join('\n');
  assert.equal(result.ok, false);
  assert.match(text, /^2 of 3 commits carry no Signed-off-by: line naming their author:/);
  assert.match(text, /2222222 Unsigned \(author Ada <ada@example\.com>\)/);
  assert.match(text, /3333333 Someone else/);
  assert.doesNotMatch(text, /1111111/);
  assert.match(text, /Developer Certificate of Origin \(https:\/\/developercertificate\.org\)/);
  assert.match(text, /git rebase --signoff origin\/main, then push with --force-with-lease\./);
});

test('a merge commit is checked like any other commit, and passes only with a sign-off naming its author', async () => {
  const unsigned = stand([commit('a', 'Work\n\nSigned-off-by: Ada <ada@example.com>'), commit('b2b2b2b2', 'Merge main', { parents: 2 })]);
  const failed = await checkSignOff({ ...base, fetchImpl: unsigned.fetchImpl });
  assert.equal(failed.ok, false);
  assert.match(failed.lines.join('\n'), /^1 of 2 commits carry no Signed-off-by: line/);
  assert.match(failed.lines.join('\n'), /b2b2b2b Merge main/);
  const signed = stand([commit('a', 'Work\n\nSigned-off-by: Ada <ada@example.com>'), commit('b', 'Merge main\n\nSigned-off-by: Ada <ada@example.com>', { parents: 2 })]);
  const passed = await checkSignOff({ ...base, fetchImpl: signed.fetchImpl });
  assert.equal(passed.ok, true);
  assert.match(passed.lines[0], /Every commit \(2\)/);
});

test('an owner, member or collaborator, and a bot, pass without a read', async () => {
  for (const association of ['OWNER', 'MEMBER', 'COLLABORATOR', 'collaborator']) {
    const { fetchImpl, urls } = stand([commit('a', 'Unsigned')]);
    const result = await checkSignOff({ ...base, association, fetchImpl });
    assert.equal(result.ok, true, association);
    assert.equal(urls.length, 0, association);
  }
  for (const association of ['CONTRIBUTOR', 'FIRST_TIME_CONTRIBUTOR', 'FIRST_TIMER', 'NONE', '']) {
    const { fetchImpl } = stand([commit('a', 'Unsigned')]);
    assert.equal((await checkSignOff({ ...base, association, fetchImpl })).ok, false, association);
  }
  const { fetchImpl, urls } = stand([commit('a', 'Unsigned')]);
  assert.equal((await checkSignOff({ ...base, authorType: 'Bot', fetchImpl })).ok, true);
  assert.equal(urls.length, 0);
});

test('every page is read, and a pull request of 250 commits or more is refused rather than passed unread', async () => {
  const many = Array.from({ length: 150 }, (_, i) => commit(`c${i}`, `C${i}\n\nSigned-off-by: Ada <ada@example.com>`));
  const { fetchImpl, urls } = stand(many);
  assert.equal((await readCommits({ ...base, fetchImpl })).length, 150);
  assert.equal(urls.length, 2);
  for (const count of [100, 249]) {
    const exact = Array.from({ length: count }, (_, i) => commit(`c${i}`, 'C'));
    const read = stand(exact);
    const kept = await readCommits({ ...base, fetchImpl: read.fetchImpl });
    assert.equal(kept.length, count, `${count} commits`);
    assert.deepEqual(kept.map((c) => c.sha), exact.map((c) => c.sha), `${count} commits`);
    assert.equal(read.urls.length, Math.floor(count / 100) + 1, `${count} commits: a short or empty page ends the read`);
  }
  const tooMany = Array.from({ length: 250 }, (_, i) => commit(`c${i}`, 'C'));
  await assert.rejects(readCommits({ ...base, fetchImpl: stand(tooMany).fetchImpl }), /250 commits or more/);
});

test('a read that fails, or answers something that is not a list, throws with the reason', async () => {
  await assert.rejects(readCommits({ ...base, fetchImpl: stand([], { status: 403 }).fetchImpl }), /HTTP 403/);
  await assert.rejects(readCommits({ ...base, fetchImpl: stand([], { body: '{"message":"x"}' }).fetchImpl }), /not a list/);
  const notJson = async () => ({ ok: true, status: 200, json: async () => { throw new SyntaxError('bad'); } });
  await assert.rejects(readCommits({ ...base, fetchImpl: notJson }), /not JSON/);
});

// A stand-in fetch that answers each call with the next entry of list, repeating the last: a number answers that
// HTTP status with an empty list, { status, retryAfter } adds a Retry-After header, 'error' throws as fetch does on a
// network error, and 'hang' answers only when the call's signal aborts.
function answers(list) {
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push({ url, init });
    const next = list[Math.min(calls.length - 1, list.length - 1)];
    if (next === 'error') throw new TypeError('fetch failed');
    if (next === 'hang') {
      return new Promise((resolve, reject) => init?.signal?.addEventListener('abort', () => reject(init.signal.reason)));
    }
    const { status, retryAfter } = typeof next === 'number' ? { status: next } : next;
    const headers = new Headers(retryAfter ? { 'retry-after': retryAfter } : {});
    return { ok: status >= 200 && status < 300, status, headers, json: async () => [] };
  };
  return { fetchImpl, calls };
}

// Retry options that record each delay instead of waiting, with no jitter and a short timeout.
function recorder() {
  const delays = [];
  return { delays, retry: { sleep: async (ms) => { delays.push(ms); }, random: () => 0.5, timeoutMs: 20 } };
}

test('a commits read that meets a 502 or a network error is retried after a growing delay', async () => {
  const { fetchImpl, calls } = answers([502, 'error', 200]);
  const { delays, retry } = recorder();
  assert.deepEqual(await readCommits({ ...base, fetchImpl, retry }), []);
  assert.equal(calls.length, 3);
  assert.deepEqual(delays, [1000, 2000]);
});

test('a commits read throttled with 429 waits the Retry-After seconds before it retries', async () => {
  const { fetchImpl, calls } = answers([{ status: 429, retryAfter: '3' }, 200]);
  const { delays, retry } = recorder();
  assert.deepEqual(await readCommits({ ...base, fetchImpl, retry }), []);
  assert.equal(calls.length, 2);
  assert.deepEqual(delays, [3000]);
});

test('a commits read that gets no answer in time is aborted, retried and fails with the reason', { timeout: 5000 }, async () => {
  const { fetchImpl, calls } = answers(['hang']);
  const { delays, retry } = recorder();
  await assert.rejects(readCommits({ ...base, fetchImpl, retry }), /couldn't read the pull request's commits: no answer within/);
  assert.equal(calls.length, 4);
  assert.deepEqual(delays, [1000, 2000, 4000]);
  assert.ok(calls.every((call) => call.init.signal instanceof AbortSignal));
});

test('a commits read that fails every attempt throws with the last HTTP status', async () => {
  const failing = answers([503]);
  const { delays, retry } = recorder();
  await assert.rejects(readCommits({ ...base, fetchImpl: failing.fetchImpl, retry }), /HTTP 503/);
  assert.equal(failing.calls.length, 4);
  assert.deepEqual(delays, [1000, 2000, 4000]);
});

test('a commits read answered 403 is not retried', async () => {
  const refused = answers([403]);
  await assert.rejects(readCommits({ ...base, fetchImpl: refused.fetchImpl, retry: recorder().retry }), /HTTP 403/);
  assert.equal(refused.calls.length, 1);
});

test('a Retry-After HTTP date is waited out, a past date waits nothing, and a date or seconds value past 30 seconds is capped', async () => {
  const ahead = recorder();
  const soon = new Date(Date.now() + 7000).toUTCString();
  await readCommits({ ...base, fetchImpl: answers([{ status: 429, retryAfter: soon }, 200]).fetchImpl, retry: ahead.retry });
  assert.equal(ahead.delays.length, 1);
  assert.ok(ahead.delays[0] >= 5000 && ahead.delays[0] <= 7000, String(ahead.delays[0]));
  const past = recorder();
  const ago = new Date(Date.now() - 60000).toUTCString();
  await readCommits({ ...base, fetchImpl: answers([{ status: 429, retryAfter: ago }, 200]).fetchImpl, retry: past.retry });
  assert.deepEqual(past.delays, [0]);
  const far = recorder();
  const later = new Date(Date.now() + 600000).toUTCString();
  await readCommits({ ...base, fetchImpl: answers([{ status: 429, retryAfter: later }, 200]).fetchImpl, retry: far.retry });
  assert.deepEqual(far.delays, [30000]);
  const long = recorder();
  await readCommits({ ...base, fetchImpl: answers([{ status: 429, retryAfter: '120' }, 200]).fetchImpl, retry: long.retry });
  assert.deepEqual(long.delays, [30000]);
});

test("a Retry-After that is empty or isn't a time falls back to the growing delay", async () => {
  const { fetchImpl } = answers([{ status: 429, retryAfter: 'soon' }, { status: 429, retryAfter: '' }, 200]);
  const { delays, retry } = recorder();
  await readCommits({ ...base, fetchImpl, retry });
  assert.deepEqual(delays, [1000, 2000]);
});

test('a 408 is retried and a status outside 5xx is not', async () => {
  const timedOut = answers([408, 200]);
  await readCommits({ ...base, fetchImpl: timedOut.fetchImpl, retry: recorder().retry });
  assert.equal(timedOut.calls.length, 2);
  const odd = answers([600]);
  await assert.rejects(readCommits({ ...base, fetchImpl: odd.fetchImpl, retry: recorder().retry }), /HTTP 600/);
  assert.equal(odd.calls.length, 1);
});

test('a read stops retrying once the next wait would pass its deadline', async () => {
  const { fetchImpl, calls } = answers([502]);
  const { delays, retry } = recorder();
  await assert.rejects(readCommits({ ...base, fetchImpl, retry: { ...retry, deadline: Date.now() + 500 } }), /HTTP 502/);
  assert.equal(calls.length, 1);
  assert.deepEqual(delays, []);
});

test('a failed read keeps the underlying error as its cause', async () => {
  const cause = new TypeError('fetch failed', { cause: new Error('ECONNREFUSED') });
  const fetchImpl = async () => { throw cause; };
  await assert.rejects(readCommits({ ...base, fetchImpl, retry: recorder().retry }), (error) => error.cause === cause);
});

test('an author the pull request event calls CONTRIBUTOR passes when a read of their access finds write, maintain or admin', async () => {
  for (const permission of ['write', 'maintain', 'admin', 'WRITE']) {
    const { fetchImpl, urls } = stand([commit('a', 'Unsigned')], { permission });
    const result = await checkSignOff({ ...base, fetchImpl });
    assert.equal(result.ok, true, permission);
    assert.equal(urls.length, 1, permission);
    assert.equal(urls[0].url, 'https://api.github.com/repos/NCodeGroup/demo/collaborators/ada-l/permission', permission);
    assert.match(result.lines[0], /access: a collaborator signs off nothing/, permission);
  }
});

test('an author whose access read finds read, triage or none has each commit checked', async () => {
  for (const permission of ['read', 'triage', 'none']) {
    const { fetchImpl, urls } = stand([commit('a', 'Unsigned')], { permission });
    assert.equal((await checkSignOff({ ...base, fetchImpl })).ok, false, permission);
    assert.equal(urls[0].url, 'https://api.github.com/repos/NCodeGroup/demo/collaborators/ada-l/permission', permission);
    assert.equal(urls.length, 2, permission);
  }
});

test('a read of the author access that fails, or names no permission, throws with the reason', async () => {
  const failing = answers([500]);
  await assert.rejects(checkSignOff({ ...base, fetchImpl: failing.fetchImpl, retry: recorder().retry }), /couldn't read the author's access: HTTP 500/);
  assert.equal(failing.calls.length, 4);
  const empty = answers([200]);
  await assert.rejects(checkSignOff({ ...base, fetchImpl: empty.fetchImpl, retry: recorder().retry }), /names no permission/);
});

test('a read of the author access with no author throws with the reason', async () => {
  await assert.rejects(checkSignOff({ ...base, author: '', fetchImpl: stand([]).fetchImpl }), /names no author/);
});

test('a read of the author access that answers something that is not JSON throws with the reason', async () => {
  const notJson = async () => ({ ok: true, status: 200, json: async () => { throw new SyntaxError('bad'); } });
  await assert.rejects(checkSignOff({ ...base, fetchImpl: notJson }), /couldn't read the author's access: an answer that is not JSON/);
});

test('run as a script, an insider passes with exit 0 and no network call', () => {
  const env = { ...process.env, REPOSITORY: 'NCodeGroup/demo', PULL_REQUEST: '7', AUTHOR_ASSOCIATION: 'MEMBER', AUTHOR_TYPE: 'User', BASE_REF: 'main', GITHUB_TOKEN: 't' };
  const out = execFileSync(process.execPath, [script], { env, encoding: 'utf8' });
  assert.match(out, /a collaborator signs off nothing/);
});

test("run as a script, an outsider whose commits can't be read fails with exit 1 and says why", async () => {
  // A port that was free a moment ago and is closed now: the read is refused, so nothing passes unread.
  const server = createServer();
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  await new Promise((resolve) => server.close(resolve));
  const env = { ...process.env, REPOSITORY: 'NCodeGroup/demo', PULL_REQUEST: '7', AUTHOR_ASSOCIATION: 'FIRST_TIME_CONTRIBUTOR', AUTHOR_LOGIN: 'ada-l', AUTHOR_TYPE: 'User', BASE_REF: 'main', GITHUB_TOKEN: 't', GITHUB_API_URL: `http://127.0.0.1:${port}` };
  const run = spawnSync(process.execPath, [script], { env, encoding: 'utf8', timeout: 30000 });
  assert.equal(run.status, 1, run.stdout + run.stderr);
  assert.match(run.stdout, /^Sign-off check failed: /m);
});
