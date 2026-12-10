// Tests tests/evals/identity-token.mjs with a stand-in for GitHub's OIDC token endpoint on a local port, and node as
// the command it runs. tests/Test-Evals.ps1 runs it: node --test tests/node/identity-token.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import process from 'node:process';
import { AUDIENCE, fetchIdentityToken, run } from '../evals/identity-token.mjs';

const IDS = {
  ANTHROPIC_FEDERATION_RULE_ID: 'fdrl_test',
  ANTHROPIC_ORGANIZATION_ID: '00000000-0000-0000-0000-000000000000',
  ANTHROPIC_SERVICE_ACCOUNT_ID: 'svac_test',
};

// A stand-in token endpoint. The nth request gets the status answer(n), or answer itself when it is a number. A 200
// answers with body, when one is given, or else with the token token-<n>; any other status with an empty object. Each
// answer after the first waits delayMs, and with hang no request gets an answer. It records each request's URL and
// Authorization header, and in state.maxInFlight the most requests it held unanswered at once.
async function endpoint(answer = 200, { body, delayMs = 0, hang = false } = {}) {
  const requests = [];
  const state = { inFlight: 0, maxInFlight: 0 };
  const timers = new Set();
  const server = createServer((request, response) => {
    requests.push({ url: request.url, authorization: request.headers.authorization });
    const n = requests.length;
    state.inFlight += 1;
    state.maxInFlight = Math.max(state.maxInFlight, state.inFlight);
    if (hang) return;
    const status = typeof answer === 'function' ? answer(n) : answer;
    const timer = setTimeout(() => {
      timers.delete(timer);
      state.inFlight -= 1;
      response.writeHead(status, { 'content-type': 'application/json' });
      response.end(status === 200 ? (body ?? JSON.stringify({ value: `token-${n}` })) : '{}');
    }, n === 1 ? 0 : delayMs);
    timers.add(timer);
  });
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  const url = `http://127.0.0.1:${server.address().port}/token?api-version=2.0`;
  const close = () =>
    new Promise((done) => {
      for (const timer of timers) clearTimeout(timer);
      server.closeAllConnections();
      server.close(done);
    });
  return { requests, state, url, close };
}

// The command: node, which writes the token file's first and last text and inode, the profile and its environment to
// seen.json and exits 3. With wait, it first waits, up to five seconds, for the token file's text to change; with
// sleep, it first waits half a second.
const SCRIPT = `
const fs = require('node:fs');
const path = require('node:path');
const file = process.env.ANTHROPIC_IDENTITY_TOKEN_FILE;
const inode = () => fs.statSync(file, { bigint: true }).ino.toString();
const firstInode = inode();
const first = fs.readFileSync(file, 'utf8');
const started = Date.now();
const finish = () => {
  const config = JSON.parse(fs.readFileSync(path.join(process.env.ANTHROPIC_CONFIG_DIR, 'configs', 'default.json'), 'utf8'));
  const last = fs.readFileSync(file, 'utf8');
  fs.writeFileSync(process.argv[1], JSON.stringify({ first, last, firstInode, lastInode: inode(), config, env: process.env }));
  process.exit(3);
};
const poll = () => (fs.readFileSync(file, 'utf8') !== first || Date.now() - started > 5000 ? finish() : setTimeout(poll, 20));
if (process.argv[2] === 'wait') poll();
else if (process.argv[2] === 'sleep') setTimeout(finish, 500);
else finish();
`;

// A run in a scratch folder: the run's folder is <scratch>/anthropic, and the command writes <scratch>/seen.json. A
// request for the token that fails is tried again after a millisecond or two, not a second.
async function runIn(env, { wait = false, sleep = false, refreshMs, timeoutMs, retryMs = 1 } = {}) {
  const scratch = mkdtempSync(join(tmpdir(), 'identity-token-'));
  const dir = join(scratch, 'anthropic');
  const seenPath = join(scratch, 'seen.json');
  const lines = [];
  const argv = ['--dir', dir, '--', process.execPath, '-e', SCRIPT, seenPath, wait ? 'wait' : sleep ? 'sleep' : 'now'];
  const code = await run(argv, { env, refreshMs, timeoutMs, retryMs, log: (line) => lines.push(line) });
  const seen = existsSync(seenPath) ? JSON.parse(readFileSync(seenPath, 'utf8')) : null;
  const left = existsSync(dir);
  rmSync(scratch, { recursive: true, force: true });
  return { code, seen, left, lines };
}

// This process's environment without GitHub's token request or an Anthropic credential, plus the given variables.
function envWith(extra) {
  const env = { ...process.env };
  for (const name of ['ACTIONS_ID_TOKEN_REQUEST_URL', 'ACTIONS_ID_TOKEN_REQUEST_TOKEN', 'ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN']) delete env[name];
  return { ...env, ...extra };
}

test('runs the command with the federation profile and the job token, withholds the token request and API keys, and exits with its code', async () => {
  const server = await endpoint();
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token', ANTHROPIC_API_KEY: 'sk-ant-test', ANTHROPIC_AUTH_TOKEN: 'auth-test', ANTHROPIC_WORKSPACE_ID: '' });
    const { code, seen, left } = await runIn(env);
    assert.equal(code, 3);
    assert.equal(seen.first, 'token-1');
    assert.equal(server.requests[0].url, `/token?api-version=2.0&audience=${encodeURIComponent(AUDIENCE)}`);
    assert.equal(server.requests[0].authorization, 'Bearer request-token');
    assert.deepEqual(seen.config, { version: '1.0', authentication: { type: 'oidc_federation' } });
    assert.equal(seen.env.ANTHROPIC_PROFILE, 'default');
    assert.equal(seen.env.ANTHROPIC_FEDERATION_RULE_ID, 'fdrl_test');
    for (const name of ['ACTIONS_ID_TOKEN_REQUEST_URL', 'ACTIONS_ID_TOKEN_REQUEST_TOKEN', 'ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN', 'ANTHROPIC_WORKSPACE_ID']) {
      assert.equal(seen.env[name], undefined, name);
    }
    assert.equal(left, false);
  } finally {
    await server.close();
  }
});

test('writes a new job token to the file every refresh until the command exits', async () => {
  const server = await endpoint();
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen } = await runIn(env, { wait: true, refreshMs: 50 });
    assert.equal(code, 3);
    assert.equal(seen.first, 'token-1');
    assert.match(seen.last, /^token-([2-9]|\d{2,})$/);
  } finally {
    await server.close();
  }
});

test('starts a refresh only once the one before it has its answer', async () => {
  const server = await endpoint(200, { delayMs: 150 });
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen } = await runIn(env, { wait: true, refreshMs: 20 });
    assert.equal(code, 3);
    assert.match(seen.last, /^token-([2-9]|\d{2,})$/);
    assert.equal(server.state.maxInFlight, 1);
  } finally {
    await server.close();
  }
});

test('replaces the token file with a new one on each refresh, never rewriting it in place', async () => {
  const server = await endpoint();
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen } = await runIn(env, { wait: true, refreshMs: 50 });
    assert.equal(code, 3);
    assert.notEqual(seen.last, seen.first);
    assert.notEqual(seen.lastInode, seen.firstInode);
  } finally {
    await server.close();
  }
});

test('warns, and keeps running the command, when a refresh fails', async () => {
  const server = await endpoint((n) => (n === 1 ? 200 : 500));
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen, lines } = await runIn(env, { sleep: true, refreshMs: 50 });
    assert.equal(code, 3);
    assert.equal(seen.last, 'token-1');
    assert.ok(lines.includes('::warning::identity-token: GitHub Actions refused the OIDC token request: HTTP 500'), lines.join('\n'));
  } finally {
    await server.close();
  }
});

test('refuses a job without id-token: write, and runs nothing', async () => {
  const { code, seen, left, lines } = await runIn(envWith(IDS));
  assert.equal(code, 1);
  assert.equal(seen, null);
  assert.equal(left, false);
  assert.ok(lines.some((line) => line.includes('the job needs id-token: write')), lines.join('\n'));
});

test('fails, and runs nothing, when GitHub refuses the token request', async () => {
  const server = await endpoint(403);
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen, left, lines } = await runIn(env);
    assert.equal(code, 1);
    assert.equal(seen, null);
    assert.equal(left, false);
    assert.ok(lines.some((line) => line.includes('refused the OIDC token request: HTTP 403')), lines.join('\n'));
    assert.equal(server.requests.length, 1);
  } finally {
    await server.close();
  }
});

test('tries the token request again after HTTP 503, and runs the command with the token it then gets', async () => {
  const server = await endpoint((n) => (n === 1 ? 503 : 200));
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen } = await runIn(env);
    assert.equal(code, 3);
    assert.equal(seen.first, 'token-2');
    assert.equal(server.requests.length, 2);
  } finally {
    await server.close();
  }
});

test('gives up after four tries, and runs nothing, when GitHub never answers the token request in time', async () => {
  const server = await endpoint(200, { hang: true });
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen, left, lines } = await runIn(env, { timeoutMs: 200 });
    assert.equal(code, 1);
    assert.equal(seen, null);
    assert.equal(left, false);
    assert.equal(server.requests.length, 4);
    assert.ok(lines.some((line) => line.includes('The OIDC token request to GitHub Actions failed: no answer within 200 ms')), lines.join('\n'));
  } finally {
    await server.close();
  }
});

test('fails, and runs nothing, when GitHub answers the token request with no token', async () => {
  const server = await endpoint(200, { body: '{}' });
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen, left, lines } = await runIn(env);
    assert.equal(code, 1);
    assert.equal(seen, null);
    assert.equal(left, false);
    assert.ok(lines.some((line) => line.includes('answered the OIDC token request with no token')), lines.join('\n'));
  } finally {
    await server.close();
  }
});

test('stops waiting to try the token request again once its signal aborts', { timeout: 10000 }, async () => {
  const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: 'http://127.0.0.1:1/token?api-version=2.0', ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
  const stop = new AbortController();
  const started = Date.now();
  const result = fetchIdentityToken(env, async () => new Response('{}', { status: 503 }), { retryMs: 60000, signal: stop.signal });
  setTimeout(() => stop.abort(), 50);
  await assert.rejects(result, /HTTP 503/);
  assert.ok(Date.now() - started < 5000);
});

test("refuses a run without the federation rule's IDs, naming each one missing, and asks GitHub for no token", async () => {
  const server = await endpoint();
  try {
    const env = envWith({ ANTHROPIC_FEDERATION_RULE_ID: 'fdrl_test', ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const { code, seen, lines } = await runIn(env);
    assert.equal(code, 1);
    assert.equal(seen, null);
    assert.equal(server.requests.length, 0);
    assert.ok(lines.some((line) => line.includes('Set ANTHROPIC_ORGANIZATION_ID, ANTHROPIC_SERVICE_ACCOUNT_ID:')), lines.join('\n'));
  } finally {
    await server.close();
  }
});

// A run of the given command and its arguments in a scratch folder, with a stand-in endpoint that answers with a
// token: its exit code, its log lines and whether its folder is left.
async function runCommand(command) {
  const server = await endpoint();
  const scratch = mkdtempSync(join(tmpdir(), 'identity-token-'));
  const dir = join(scratch, 'anthropic');
  const lines = [];
  try {
    const env = envWith({ ...IDS, ACTIONS_ID_TOKEN_REQUEST_URL: server.url, ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'request-token' });
    const code = await run(['--dir', dir, '--', ...command], { env, log: (line) => lines.push(line) });
    return { code, lines, left: existsSync(dir) };
  } finally {
    rmSync(scratch, { recursive: true, force: true });
    await server.close();
  }
}

test('exits 1, naming the command, and deletes its folder when the command cannot be started', async () => {
  const { code, lines, left } = await runCommand(['identity-token-no-such-command']);
  assert.equal(code, 1);
  assert.equal(left, false);
  assert.ok(lines.some((line) => line.startsWith('identity-token: identity-token-no-such-command: ')), lines.join('\n'));
});

test('exits 1 when a signal ends the command', async () => {
  const { code, left } = await runCommand([process.execPath, '-e', "process.kill(process.pid, 'SIGKILL')"]);
  assert.equal(code, 1);
  assert.equal(left, false);
});

test('prints its usage and exits 2 without --dir and a command after --', async () => {
  const lines = [];
  assert.equal(await run(['--', 'node'], { env: envWith(IDS), log: (line) => lines.push(line) }), 2);
  assert.ok(lines[0].startsWith('Usage: node tests/evals/identity-token.mjs --dir <folder> --'));
});
