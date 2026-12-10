#!/usr/bin/env node
/**
 * Run a command signed in to Claude through Anthropic's workload identity federation, as ADR-0905 says, so the Evals
 * workflow stores no API key.
 *
 *     node tests/evals/identity-token.mjs --dir <folder> -- <command> [<argument>...]
 *
 * It asks GitHub Actions for the job's OIDC token, for the audience https://api.anthropic.com, and writes it to
 * <folder>/identity-token, and a federation profile to <folder>/config. It runs the command with
 * ANTHROPIC_IDENTITY_TOKEN_FILE, ANTHROPIC_CONFIG_DIR and ANTHROPIC_PROFILE naming them, so the claude processes the
 * command starts one after another share one exchanged token. GitHub's token lasts about five minutes, as ADR-0905
 * records with its source, so it writes a new one every four minutes until the command exits, trying a request again
 * when GitHub gives no answer in time or answers HTTP 429 or a 5xx. The command's environment holds neither
 * ACTIONS_ID_TOKEN_REQUEST_URL nor ACTIONS_ID_TOKEN_REQUEST_TOKEN, though this process's and its parent's still do, as
 * ADR-0905 decision 3 says, nor ANTHROPIC_API_KEY or ANTHROPIC_AUTH_TOKEN, which would take precedence over
 * federation, nor an ANTHROPIC_ variable set to an empty value, which would take a credential's place.
 * It exits with the command's exit code and deletes the folder. It needs Node.js alone: no packages.
 */
import { spawn } from 'node:child_process';
import { mkdirSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

export const AUDIENCE = 'https://api.anthropic.com';
export const REFRESH_MS = 4 * 60 * 1000;
// How long one request for GitHub's token may wait for its answer, how many tries a token gets, and the first wait
// between two tries, which doubles after each one.
export const TIMEOUT_MS = 30 * 1000;
export const ATTEMPTS = 4;
export const RETRY_MS = 1000;
const USAGE = 'Usage: node tests/evals/identity-token.mjs --dir <folder> -- <command> [<argument>...]';
// The evals environment's variables that name the federation rule Claude Code exchanges the token through.
// ANTHROPIC_WORKSPACE_ID is not one of them: a rule bound to one workspace, as ADR-0905's is, needs no workspace ID,
// and an empty one is left out with any other empty ANTHROPIC_ variable.
const REQUIRED = ['ANTHROPIC_FEDERATION_RULE_ID', 'ANTHROPIC_ORGANIZATION_ID', 'ANTHROPIC_SERVICE_ACCOUNT_ID'];
// Never passed to the command: GitHub's token request, and the credentials that take precedence over federation.
const WITHHELD = ['ACTIONS_ID_TOKEN_REQUEST_URL', 'ACTIONS_ID_TOKEN_REQUEST_TOKEN', 'ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN'];

// One request for the token. An error it throws has retry set when another try may succeed: the request got no answer
// within timeoutMs or failed to connect, or GitHub answered HTTP 429 or a 5xx.
async function requestIdentityToken(url, token, fetchImpl, timeoutMs, signal) {
  const timeout = AbortSignal.timeout(timeoutMs);
  let response;
  let body;
  try {
    response = await fetchImpl(url, {
      headers: { Authorization: `Bearer ${token}` },
      signal: signal ? AbortSignal.any([signal, timeout]) : timeout,
    });
    body = response.ok ? await response.json() : null;
  } catch (error) {
    const reason = timeout.aborted ? `no answer within ${timeoutMs} ms` : error.message;
    throw Object.assign(new Error(`The OIDC token request to GitHub Actions failed: ${reason}`), { retry: true });
  }
  if (!response.ok) {
    const retry = response.status === 429 || response.status >= 500;
    throw Object.assign(new Error(`GitHub Actions refused the OIDC token request: HTTP ${response.status}`), { retry });
  }
  if (typeof body?.value !== 'string' || !body.value) throw new Error('GitHub Actions answered the OIDC token request with no token');
  return body.value;
}

// The job's OIDC token for AUDIENCE, from the endpoint GitHub Actions gives a job with id-token: write. A try that may
// succeed later is repeated, up to attempts tries, after a wait of retryMs, doubled after each try, plus up to retryMs
// more at random. Aborting signal ends the tries.
export async function fetchIdentityToken(env, fetchImpl = fetch, { timeoutMs = TIMEOUT_MS, attempts = ATTEMPTS, retryMs = RETRY_MS, signal } = {}) {
  const url = env.ACTIONS_ID_TOKEN_REQUEST_URL;
  const token = env.ACTIONS_ID_TOKEN_REQUEST_TOKEN;
  if (!url || !token) throw new Error('GitHub Actions gave the job no OIDC token request: the job needs id-token: write');
  for (let attempt = 1; ; attempt += 1) {
    try {
      return await requestIdentityToken(`${url}&audience=${encodeURIComponent(AUDIENCE)}`, token, fetchImpl, timeoutMs, signal);
    } catch (error) {
      if (!error.retry || attempt >= attempts || signal?.aborted) throw error;
      const wait = retryMs * 2 ** (attempt - 1) + Math.random() * retryMs;
      await new Promise((done) => {
        const timer = setTimeout(done, wait);
        signal?.addEventListener('abort', () => {
          clearTimeout(timer);
          done();
        }, { once: true });
      });
    }
  }
}

// The command's environment: this one without WITHHELD or an empty ANTHROPIC_ variable, with the federation's files.
export function commandEnv(env, dir) {
  const missing = REQUIRED.filter((name) => !env[name]);
  if (missing.length) throw new Error(`Set ${missing.join(', ')}: the evals environment's variables name the federation rule`);
  const result = { ...env };
  for (const name of WITHHELD) delete result[name];
  for (const name of Object.keys(result)) if (name.startsWith('ANTHROPIC_') && result[name] === '') delete result[name];
  result.ANTHROPIC_IDENTITY_TOKEN_FILE = join(dir, 'identity-token');
  result.ANTHROPIC_CONFIG_DIR = join(dir, 'config');
  result.ANTHROPIC_PROFILE = 'default';
  return result;
}

export async function run(argv, { env = process.env, fetchImpl = fetch, refreshMs = REFRESH_MS, timeoutMs = TIMEOUT_MS, retryMs = RETRY_MS, log = console.error } = {}) {
  if (argv[0] !== '--dir' || !argv[1] || argv[2] !== '--' || argv.length < 4) {
    log(USAGE);
    return 2;
  }
  const dir = resolve(argv[1]);
  const [command, ...args] = argv.slice(3);
  let childEnv;
  // Aborted once the command exits: a refresh still waiting on GitHub then stops, and its failure goes unreported.
  const stop = new AbortController();
  // Writes the token beside the token file and renames it over that file, so a reader never sees a part-written one.
  const write = async () => {
    const token = await fetchIdentityToken(env, fetchImpl, { timeoutMs, retryMs, signal: stop.signal });
    const file = childEnv.ANTHROPIC_IDENTITY_TOKEN_FILE;
    writeFileSync(`${file}.next`, token, { mode: 0o600 });
    renameSync(`${file}.next`, file);
  };
  try {
    childEnv = commandEnv(env, dir);
    const configs = join(childEnv.ANTHROPIC_CONFIG_DIR, 'configs');
    mkdirSync(configs, { recursive: true, mode: 0o700 });
    const profile = { version: '1.0', authentication: { type: 'oidc_federation' } };
    writeFileSync(join(configs, 'default.json'), `${JSON.stringify(profile, null, 2)}\n`, { mode: 0o600 });
    await write();
  } catch (error) {
    log(`identity-token: ${error.message}`);
    rmSync(dir, { recursive: true, force: true });
    return 1;
  }
  // A refresh starts only once the one before it has ended, so a slow answer never piles up requests.
  let refreshing = null;
  const timer = setInterval(() => {
    if (refreshing) return;
    refreshing = write()
      .catch((error) => {
        if (!stop.signal.aborted) log(`::warning::identity-token: ${error.message}`);
      })
      .finally(() => {
        refreshing = null;
      });
  }, refreshMs);
  try {
    return await new Promise((done) => {
      const child = spawn(command, args, { env: childEnv, stdio: 'inherit' });
      child.on('error', (error) => {
        log(`identity-token: ${command}: ${error.message}`);
        done(1);
      });
      child.on('close', (code) => done(code ?? 1));
    });
  } finally {
    stop.abort();
    clearInterval(timer);
    rmSync(dir, { recursive: true, force: true });
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await run(process.argv.slice(2));
}
