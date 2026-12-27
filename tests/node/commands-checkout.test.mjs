// Tests tests/evals/commands-checkout.mjs on a small Git repository each case builds: main holds two commits and the
// branch side one of its own. tests/Test-Evals.ps1 runs it: node --test tests/node/commands-checkout.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../evals/commands-checkout.mjs', import.meta.url));
const env = {
  ...process.env, GIT_CONFIG_NOSYSTEM: '1', GIT_CONFIG_GLOBAL: join(tmpdir(), 'commands-checkout-no-config'),
  GIT_AUTHOR_NAME: 'Test', GIT_AUTHOR_EMAIL: 'test@example.com', GIT_COMMITTER_NAME: 'Test', GIT_COMMITTER_EMAIL: 'test@example.com',
};
delete env.GITHUB_STEP_SUMMARY;

function withRepository(run) {
  const dir = mkdtempSync(join(tmpdir(), 'commands-checkout-'));
  const repo = join(dir, 'repo');
  const git = (...args) => execFileSync('git', ['-c', 'core.autocrlf=false', ...args], { cwd: repo, env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  const commit = (text) => {
    writeFileSync(join(repo, 'command.md'), text);
    git('add', '.');
    git('commit', '-q', '-m', text.trim());
    return git('rev-parse', 'HEAD');
  };
  try {
    execFileSync('git', ['init', '-q', '-b', 'main', repo], { env });
    const old = commit('one\n');
    const newest = commit('two\n');
    git('update-ref', 'refs/remotes/origin/main', newest);
    git('switch', '-q', '-c', 'side');
    const side = commit('side\n');
    const into = join(dir, 'commands');
    const check = (args, more = {}) => spawnSync(process.execPath, [script, ...args], { cwd: repo, env: { ...env, ...more }, encoding: 'utf8' });
    run({ dir, git, old, newest, side, into, check });
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test('a commit main holds is checked out into the folder, and its full id is printed and added to the summary', () => {
  withRepository(({ dir, old, into, check }) => {
    const summary = join(dir, 'summary.md');
    const run = check(['--ref', old.slice(0, 12), '--into', into], { GITHUB_STEP_SUMMARY: summary });
    assert.equal(run.status, 0, run.stderr);
    assert.equal(run.stdout, `${old}\n`);
    assert.equal(readFileSync(join(into, 'command.md'), 'utf8'), 'one\n');
    assert.equal(readFileSync(summary, 'utf8'), `The commands are those of commit \`${old}\`.\n\n`);
  });
});

test('the newest commit of main is taken, by 7 digits and by 40', () => {
  withRepository(({ dir, newest, check }) => {
    for (const [name, ref] of [['short', newest.slice(0, 7)], ['full', newest]]) {
      const run = check(['--ref', ref, '--into', join(dir, name)]);
      assert.equal(run.status, 0, run.stderr);
      assert.equal(readFileSync(join(dir, name, 'command.md'), 'utf8'), 'two\n');
    }
  });
});

test('a commit only another branch holds is refused, and no worktree is added', () => {
  withRepository(({ side, into, check }) => {
    const run = check(['--ref', side, '--into', into]);
    assert.equal(run.status, 1);
    assert.match(run.stderr, /isn't in the history of origin\/main/);
    assert.equal(existsSync(into), false);
  });
});

test('a ref that is no commit id is refused before git reads it', () => {
  withRepository(({ newest, into, check }) => {
    for (const ref of ['main', 'v1.0.0', newest.slice(0, 6), `${newest}0`, newest.toUpperCase().replace(/^/, 'A').slice(0, 40), `${newest.slice(0, 7)}\n`, '--all']) {
      const run = check([`--ref=${ref}`, '--into', into]);
      assert.equal(run.status, 2, `${JSON.stringify(ref)}: ${run.stderr}`);
      assert.equal(existsSync(into), false);
    }
  });
});

test('a branch with a name of hexadecimal digits is refused', () => {
  withRepository(({ git, old, into, check }) => {
    git('branch', 'abcdef1', old);
    const run = check(['--ref', 'abcdef1', '--into', into]);
    assert.equal(run.status, 1);
    assert.match(run.stderr, /is the name of a branch or a tag/);
    assert.equal(existsSync(into), false);
  });
});

test('a commit or a branch that is not there, and a folder that is not empty, exit 1 saying so', () => {
  withRepository(({ dir, old, into, check }) => {
    const none = check(['--ref', '0123456789', '--into', into]);
    assert.equal(none.status, 1);
    assert.match(none.stderr, /names no commit here/);
    const branch = check(['--ref', old, '--into', into, '--branch', 'origin/none']);
    assert.equal(branch.status, 1);
    assert.match(branch.stderr, /origin\/none names no commit here/);
    const full = check(['--ref', old, '--into', join(dir, 'repo')]);
    assert.equal(full.status, 1);
    assert.match(full.stderr, /git worktree add failed/);
  });
});

test('a missing or unknown argument exits 2', () => {
  withRepository(({ old, into, check }) => {
    for (const args of [[], ['--ref', old], ['--into', into], ['--ref', old, '--into', into, '--force']]) {
      assert.equal(check(args).status, 2, args.join(' '));
    }
  });
});
