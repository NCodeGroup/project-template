// Tests template/.githooks/commit-msg, which runs template/.template/check-commit-message.mjs (ADR-0978), in new Git
// repositories laid out as a project and as this repository are.
// tests/Test-CommitMessage.ps1 runs it: node --test tests/node/commit-msg-hook.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { chmodSync, copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../../', import.meta.url));
const hook = join(root, 'template/.githooks/commit-msg').replaceAll('\\', '/');
const checker = join(root, 'template/.template/check-commit-message.mjs');

// Git for Windows has its sh beside git, not always on PATH.
function findSh() {
  const gitExec = execFileSync('git', ['--exec-path'], { encoding: 'utf8' }).trim();
  for (const candidate of ['sh', resolve(gitExec, '../../../usr/bin/sh.exe'), resolve(gitExec, '../../../bin/sh.exe')]) {
    if (spawnSync(candidate, ['-c', 'exit 0']).status === 0) return candidate;
  }
  throw new Error('No sh found: the commit-msg hook needs one');
}
const sh = findSh();
// The hook runs with a PATH of its own in one test, which a bare `sh` wouldn't resolve against.
const shPath = sh === 'sh' ? execFileSync('sh', ['-c', 'command -v sh'], { encoding: 'utf8' }).trim() : sh;

// A new repository with the checker at checkerFolder, or none when it is null; runs the hook on message.
function runHook(message, checkerFolder, { withoutNode = false, checkerSource = checker } = {}) {
  const folder = mkdtempSync(join(tmpdir(), 'commit-msg-'));
  try {
    execFileSync('git', ['-c', 'core.autocrlf=false', 'init', '-q', folder]);
    if (checkerFolder) {
      mkdirSync(join(folder, checkerFolder), { recursive: true });
      copyFileSync(checkerSource, join(folder, checkerFolder, 'check-commit-message.mjs'));
    }
    const file = join(folder, '.git', 'COMMIT_EDITMSG');
    writeFileSync(file, message);
    let env = process.env;
    if (withoutNode) {
      // A PATH holding only a stand-in for git, which the hook asks for the repository's root, has no node on it.
      const bin = join(folder, 'bin');
      mkdirSync(bin);
      writeFileSync(join(bin, 'git'), `#!/bin/sh\necho '${folder.replaceAll('\\', '/')}'\n`);
      chmodSync(join(bin, 'git'), 0o755);
      env = { ...process.env, PATH: bin };
    }
    return spawnSync(shPath, [hook, file.replaceAll('\\', '/')], { cwd: folder, encoding: 'utf8', env });
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}

test('the hook lets a conventional message through', () => {
  const result = runHook('feat(hook): check it\n', '.template');
  assert.equal(result.status, 0);
  assert.equal(result.stderr, '');
});

test('the hook refuses another message with the reason and the format', () => {
  const result = runHook('Add a thing\n', '.template');
  assert.equal(result.status, 1);
  assert.match(result.stderr, /Commit message refused: "Add a thing"/);
});

test('the hook finds the checker under template/.template, where this repository keeps it', () => {
  assert.equal(runHook('fix: add it\n', 'template/.template').status, 0);
  assert.equal(runHook('Add a thing\n', 'template/.template').status, 1);
});

test('the hook lets a message through, with a notice, when the checker is missing', () => {
  const result = runHook('Add a thing\n', null);
  assert.equal(result.status, 0);
  assert.match(result.stderr, /so the message isn't checked/);
});

test('the hook lets a message through, with a notice, when Node.js is missing', () => {
  const result = runHook('Add a thing\n', '.template', { withoutNode: true });
  assert.equal(result.status, 0);
  assert.match(result.stderr, /Node\.js isn't on PATH/);
});

test('the hook lets a message through, with a notice, when the checker itself fails', () => {
  const broken = join(mkdtempSync(join(tmpdir(), 'commit-msg-broken-')), 'check-commit-message.mjs');
  writeFileSync(broken, 'process.exit(2);\n');
  try {
    const result = runHook('Add a thing\n', '.template', { checkerSource: broken });
    assert.equal(result.status, 0);
    assert.match(result.stderr, /exit code 2/);
  } finally {
    rmSync(resolve(broken, '..'), { recursive: true, force: true });
  }
});
