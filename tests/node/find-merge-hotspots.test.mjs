// Tests template/.template/find-merge-hotspots.mjs on a small Git repository each case builds: two branches add a line at
// the end of list.md, the second takes main in with a conflict in it, and a third takes main in with none.
// tests/Test-MergeHotspots.ps1 runs it: node --test tests/node/find-merge-hotspots.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { appendFileSync, copyFileSync, linkSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { conflictedFiles, findHotspots, rankHotspots } from '../../template/.template/find-merge-hotspots.mjs';

const script = fileURLToPath(new URL('../../template/.template/find-merge-hotspots.mjs', import.meta.url));
const env = {
  ...process.env, GIT_CONFIG_NOSYSTEM: '1', GIT_CONFIG_GLOBAL: join(tmpdir(), 'find-merge-hotspots-no-config'),
  GIT_AUTHOR_NAME: 'Test', GIT_AUTHOR_EMAIL: 'test@example.com', GIT_COMMITTER_NAME: 'Test', GIT_COMMITTER_EMAIL: 'test@example.com',
};

function repository() {
  const dir = mkdtempSync(join(tmpdir(), 'merge-hotspots-'));
  const git = (...args) => execFileSync('git', args, { cwd: dir, env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  const add = (file, text) => appendFileSync(join(dir, file), text);
  git('init', '-q', '-b', 'main');
  add('list.md', '- one\n');
  add('other.md', 'a\n');
  git('add', '.');
  git('commit', '-q', '-m', 'Start');
  git('switch', '-q', '-c', 'first');
  add('list.md', '- two\n');
  git('commit', '-q', '-am', 'Two');
  git('switch', '-q', '-c', 'second', 'main');
  add('list.md', '- three\n');
  git('commit', '-q', '-am', 'Three');
  git('switch', '-q', 'main');
  git('merge', '-q', '--no-ff', '-m', 'Merge first', 'first');
  git('switch', '-q', 'second');
  assert.notEqual(spawnSync('git', ['merge', '-q', 'main'], { cwd: dir, env }).status, 0, 'the merge of main into second conflicts');
  writeFileSync(join(dir, 'list.md'), '- one\n- two\n- three\n');
  git('commit', '-q', '-am', 'Take main in');
  git('switch', '-q', 'main');
  git('merge', '-q', '--no-ff', '-m', 'Merge second', 'second');
  git('switch', '-q', '-c', 'third', 'main~1');
  add('other.md', 'b\n');
  git('commit', '-q', '-am', 'Other');
  git('merge', '-q', '--no-edit', 'main');
  git('switch', '-q', 'main');
  git('merge', '-q', '--no-ff', '-m', 'Merge third', 'third');
  return dir;
}

test('conflictedFiles names each file whose remerge diff removes a conflict marker, once', () => {
  const diff = 'diff --git a/a.md b/a.md\n-<<<<<<< ours\n--- x\n-<<<<<<< again\ndiff --git a/b.md b/b.md\n+<<<<<<< added\n-line\n';
  assert.deepEqual(conflictedFiles(diff), ['a.md']);
});

test('rankHotspots puts the files with conflicts first, then by changes, then by path', () => {
  const rows = rankHotspots(new Map([['b.md', 5], ['a.md', 5], ['c.md', 1]]), new Map([['c.md', 1]]));
  assert.deepEqual(rows.map((row) => `${row.file}:${row.changed}:${row.conflicted}`), ['c.md:1:1', 'a.md:5:0', 'b.md:5:0']);
});

test('findHotspots counts the merges that changed each file and the merges of the default branch that conflicted in it', () => {
  const dir = repository();
  try {
    const result = findHotspots({ cwd: dir, branch: 'main' });
    assert.deepEqual([result.merges, result.syncs, result.withConflicts], [3, 2, 1]);
    assert.deepEqual(result.rows, [{ file: 'list.md', changed: 2, conflicted: 1 }, { file: 'other.md', changed: 1, conflicted: 0 }]);
  } finally { rmSync(dir, { recursive: true, force: true }); }
});

test('the script prints the table for the last --merges merges and exits 0', () => {
  const dir = repository();
  try {
    const run = spawnSync(process.execPath, [script, '--merges', '2'], { cwd: dir, env, encoding: 'utf8' });
    assert.equal(run.status, 0, run.stderr);
    assert.ok(run.stdout.startsWith('2 merges into HEAD read; 2 merges of it into a branch, 1 with conflicts.\n'), run.stdout);
    assert.ok(run.stdout.includes('\n| `list.md` | 1 | 1 |\n| `other.md` | 1 | 0 |\n'), run.stdout);
  } finally { rmSync(dir, { recursive: true, force: true }); }
});

test('the script reads the branch --branch names, not the one checked out, and exits 2 for --branch without a value', () => {
  const dir = repository();
  try {
    execFileSync('git', ['switch', '-q', 'first'], { cwd: dir, env, stdio: 'ignore' });
    const run = spawnSync(process.execPath, [script, '--branch', 'main'], { cwd: dir, env, encoding: 'utf8' });
    assert.equal(run.status, 0, run.stderr);
    assert.ok(run.stdout.startsWith('3 merges into main read; 2 merges of it into a branch, 1 with conflicts.\n'), run.stdout);
    assert.ok(run.stdout.includes('\n| `list.md` | 2 | 1 |\n| `other.md` | 1 | 0 |\n'), run.stdout);
    const bare = spawnSync(process.execPath, [script, '--branch'], { cwd: dir, env, encoding: 'utf8' });
    assert.equal(bare.status, 2);
    assert.match(bare.stderr, /^Usage: /);
  } finally { rmSync(dir, { recursive: true, force: true }); }
});

test('the script exits 1 naming Git 2.36, with no table, where git is older', () => {
  const bin = mkdtempSync(join(tmpdir(), 'merge-hotspots-git-'));
  try {
    // The stand-in git is a link to, or a copy of, this node; the module NODE_OPTIONS preloads answers git version as
    // Git 2.35 does in a process named git, and leaves node itself alone.
    const standIn = join(bin, process.platform === 'win32' ? 'git.exe' : 'git');
    try { linkSync(process.execPath, standIn); } catch { copyFileSync(process.execPath, standIn); }
    const old = join(bin, 'old-git.cjs');
    writeFileSync(old, "if (/^git(\\.exe)?$/i.test(require('node:path').basename(process.execPath))) { process.stdout.write('git version 2.35.0\\n'); process.exit(0); }\n");
    const pathKey = Object.keys(env).find((key) => key.toUpperCase() === 'PATH') ?? 'PATH';
    const options = { ...env, [pathKey]: `${bin}${delimiter}${env[pathKey] ?? ''}`, NODE_OPTIONS: `--require "${old.replaceAll('\\', '/')}"` };
    const run = spawnSync(process.execPath, [script], { cwd: bin, env: options, encoding: 'utf8' });
    assert.equal(run.status, 1, run.stderr);
    assert.equal(run.stderr, 'find-merge-hotspots: git 2.36 or later is needed, for --remerge-diff\n');
    assert.equal(run.stdout, '');
  } finally { rmSync(bin, { recursive: true, force: true, maxRetries: 5 }); }
});

test('the script exits 2 for an argument it does not take', () => {
  const bad = spawnSync(process.execPath, [script, '--merges', '0'], { env, encoding: 'utf8' });
  assert.equal(bad.status, 2);
  assert.match(bad.stderr, /^Usage: /);
});

test('the script exits 1 with the error and no table where git fails to read origin/HEAD for another reason than its absence', () => {
  const dir = mkdtempSync(join(tmpdir(), 'merge-hotspots-none-'));
  try {
    const run = spawnSync(process.execPath, [script], { cwd: dir, env: { ...env, GIT_CEILING_DIRECTORIES: dirname(dir) }, encoding: 'utf8' });
    assert.equal(run.status, 1, run.stderr);
    assert.match(run.stderr, /^find-merge-hotspots: git rev-parse [^\n]*origin\/HEAD failed: ./, 'only a missing origin/HEAD falls back to HEAD');
    assert.equal(run.stdout, '');
  } finally { rmSync(dir, { recursive: true, force: true }); }
});
