// Tests template/.template/check-commit-message.mjs, which .githooks/commit-msg runs (ADR-0978).
// tests/Test-CommitMessage.ps1 runs it: node --test tests/node/check-commit-message.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkMessage, maxSubjectLength, subjectOf, types } from '../../template/.template/check-commit-message.mjs';

const script = fileURLToPath(new URL('../../template/.template/check-commit-message.mjs', import.meta.url));

// Runs the script on a message file holding text, or on the arguments as given when text is undefined.
function run(text, args) {
  const folder = mkdtempSync(join(tmpdir(), 'commit-message-'));
  try {
    const file = join(folder, 'COMMIT_EDITMSG');
    if (text !== undefined) writeFileSync(file, text);
    return spawnSync(process.execPath, [script, ...(args ?? [file])], { encoding: 'utf8' });
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}

test('accepts each type with and without a scope and a breaking marker', () => {
  for (const type of types) {
    for (const subject of [`${type}: add it`, `${type}(api): add it`, `${type}(a.b/c-d)!: add it`, `${type}!: add it`]) {
      assert.equal(checkMessage(subject).ok, true, subject);
    }
  }
});

test('refuses a first line that is not type(scope): description, and says which', () => {
  for (const subject of ['Add a thing', 'feature: add it', 'Fix: add it', 'fix:add it', 'fix:', 'fix: ', 'fix(): add it', 'fix(Api): add it', 'fix : add it', ' fix: add it', 'fix(api: add it']) {
    const result = checkMessage(subject);
    assert.equal(result.ok, false, subject);
    assert.match(result.reason, /doesn't start with type\(scope\): description/, subject);
  }
});

test('allows a first line of exactly the limit and refuses one longer', () => {
  const atLimit = 'fix: ' + 'a'.repeat(maxSubjectLength - 5);
  assert.equal(atLimit.length, maxSubjectLength);
  assert.equal(checkMessage(atLimit).ok, true);
  const result = checkMessage(atLimit + 'a');
  assert.equal(result.ok, false);
  assert.match(result.reason, /101 characters, over the limit of 100/);
});

test('passes the subjects Git writes', () => {
  for (const subject of ["Merge branch 'main' into topic", 'Merge pull request #7 from a/b', 'Revert "fix: add it"', 'fixup! fix: add it', 'squash! fix: add it', 'amend! fix: add it']) {
    assert.equal(checkMessage(subject).ok, true, subject);
  }
});

test('passes the subjects the workflow and scripts write, and refuses their near misses', () => {
  for (const subject of ['Plan: Adopt conventional commits', 'Plan step 3: Write the hook', 'Re-plan step 3', 'Re-plan step 12: Split it', 'Record decision: Record ADR-0978', 'Create project from project-template v0.1.0', 'Create project from project-template', 'Update from project-template v0.2.0', 'Adopt project-template v0.1.0', 'Reset template-owned files']) {
    assert.equal(checkMessage(subject).ok, true, subject);
  }
  for (const subject of ['Plan:', 'Plan step x: Write it', 'Plan step 3:', 'Re-plan step', 'Record decision:', 'Update from project-template', 'Adopt project-template', 'Reset template-owned files again']) {
    assert.equal(checkMessage(subject).ok, false, subject);
  }
});

test('reads the first line Git keeps, with CRLF endings, and ignores the body', () => {
  assert.equal(subjectOf('# Please enter a message\r\n\r\nfix: add it\r\n\r\nAny body: goes\r\n'), 'fix: add it');
  assert.equal(checkMessage('\n\nfix: add it\n\nAdd it.\nBREAKING CHANGE: anything\n').ok, true);
  assert.equal(checkMessage('# fix: add it\nAdd a thing\n').ok, false);
});

test('passes a message with no line, which Git itself refuses', () => {
  assert.equal(checkMessage('').ok, true);
  assert.equal(checkMessage('# only a comment\n\n').ok, true);
});

test('the script exits 0 on a conventional message in a file with CRLF endings', () => {
  const result = run('feat(hook): check it\r\n\r\nBody\r\n');
  assert.equal(result.status, 0);
  assert.equal(result.stderr, '');
});

test('the script exits 1 and explains the format for a message that is refused', () => {
  const result = run('Add a thing\n');
  assert.equal(result.status, 1);
  assert.match(result.stderr, /Commit message refused: "Add a thing" doesn't start with type\(scope\): description\./);
  assert.match(result.stderr, /build, chore, ci, docs, feat, fix, perf, refactor, revert, style, test/);
  assert.match(result.stderr, /ADR-0978/);
});

test('the script exits 2 for no argument, two arguments and a file it cannot read', () => {
  assert.equal(run(undefined, []).status, 2);
  assert.equal(run(undefined, ['a', 'b']).status, 2);
  const missing = run(undefined, [join(tmpdir(), 'commit-message-no-such-file')]);
  assert.equal(missing.status, 2);
  assert.match(missing.stderr, /Can't read /);
});
