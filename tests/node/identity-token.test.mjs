// Tests tests/evals/identity-token.mjs with a stand-in for GitHub's OIDC token endpoint on a local port, and node as
// the command it runs. tests/Test-Evals.ps1 runs it: node --test tests/node/identity-token.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import process from 'node:process';
import { AUDIENCE, run } from '../evals/identity-token.mjs';

const IDS = {
  ANTHROPIC_FEDERATION_RULE_ID: 'fdrl_test',
  ANTHROPIC_ORGANIZATION_ID: '00000000-0000-0000-0000-000000000000',
  ANTHROPIC_SERVICE_ACCOUNT_ID: 'svac_test',
};

// A stand-in token endpoint: answers each request with the next token, token-1, token-2 and so on, or with an empty
// body and the status it is given, and records each request's URL and Authorization header.
async function endpoint(status = 200) {
  const requests = [];
  const server = createServer((request, response) => {
    requests.push({ url: request.url, authorization: request.headers.authorization });
    response.writeHead(status, { 'content-type': 'application/json' });
    response.end(status === 200 ? JSON.stringify({ value: `token-${requests.length}` }) : '{}');
  });
  await new Promise((done) => server.listen(0, '127.0.0.1', done));
  const url = `http://127.0.0.1:${server.address().port}/token?api-version=2.0`;
  return { requests, url, close: () => new Promise((done) => server.close(done)) };
}

// The command: node, which writes the token file's first and last text, the profile and its environment to seen.json
// and exits 3. With wait, it first waits, up to five seconds, for the token file's text to change.
const SCRIPT = `
const fs = require('node:fs');
const path = require('node:path');
const file = process.env.ANTHROPIC_IDENTITY_TOKEN_FILE;
const first = fs.readFileSync(file, 'utf8');
const started = Date.now();
const finish = () => {
  const config = JSON.parse(fs.readFileSync(path.join(process.env.ANTHROPIC_CONFIG_DIR, 'configs', 'default.json'), 'utf8'));
  fs.writeFileSync(process.argv[1], JSON.stringify({ first, last: fs.readFileSync(file, 'utf8'), config, env: process.env }));
  process.exit(3);
};
const poll = () => (fs.readFileSync(file, 'utf8') !== first || Date.now() - started > 5000 ? finish() : setTimeout(poll, 20));
process.argv[2] === 'wait' ? poll() : finish();
`;

// A run in a scratch folder: the run's folder is <scratch>/anthropic, and the command writes <scratch>/seen.json.
async function runIn(env, { wait = false, refreshMs } = {}) {
  const scratch = mkdtempSync(join(tmpdir(), 'identity-token-'));
  const dir = join(scratch, 'anthropic');
  const seenPath = join(scratch, 'seen.json');
  const lines = [];
  const argv = ['--dir', dir, '--', process.execPath, '-e', SCRIPT, seenPath, wait ? 'wait' : 'now'];
  const code = await run(argv, { env, refreshMs, log: (line) => lines.push(line) });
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
  } finally {
    await server.close();
  }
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

test('prints its usage and exits 2 without --dir and a command after --', async () => {
  const lines = [];
  assert.equal(await run(['--', 'node'], { env: envWith(IDS), log: (line) => lines.push(line) }), 2);
  assert.ok(lines[0].startsWith('Usage: node tests/evals/identity-token.mjs --dir <folder> --'));
});
