// Tests template/.template/check-instructions.mjs: its readers on plain values, and its command on small Git
// repositories each case builds, also through check-markdown.mjs, which runs it when it is given no file.
// tests/Test-Template.ps1 runs it: node --test tests/node/check-instructions.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  ALWAYS_LIMIT,
  FILE_LIMIT,
  SCOPED_LIMIT,
  globPattern,
  globsOf,
  heaviest,
  importsOf,
  scopeOf,
  survey,
} from '../../template/.template/check-instructions.mjs';

const script = (name) => fileURLToPath(new URL(`../../template/.template/${name}`, import.meta.url));
const shared = (applyTo, size = 0) => `---\napplyTo: "${applyTo}"\n---\n${'x'.repeat(size)}`;
const rule = (paths, name) => `---\npaths:\n${paths.map((p) => `  - "${p}"\n`).join('')}---\nRead \`.github/instructions/${name}.instructions.md\`.\n`;

function project(t, files, git = true) {
  const root = mkdtempSync(join(tmpdir(), 'check-instructions-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  if (git) execFileSync('git', ['-c', 'core.autocrlf=false', 'init', '-q'], { cwd: root });
  return root;
}

function run(root, name = 'check-instructions.mjs', ...args) {
  const env = { ...process.env, GIT_CEILING_DIRECTORIES: dirname(root) };
  const { status, stdout } = spawnSync(process.execPath, [script(name), ...args], { cwd: root, env, encoding: 'utf8' });
  return { status, out: stdout };
}

test('globsOf splits at commas outside braces and expands each brace', () => {
  assert.deepEqual(globsOf('src/**/*.{ts,tsx}, **/*.md'), ['src/**/*.ts', 'src/**/*.tsx', '**/*.md']);
});

test('globPattern keeps * and ? inside a folder and lets ** cross folders, none included', () => {
  const matches = (glob, path) => globPattern(glob).test(path);
  assert.ok(matches('src/**/*.cs', 'src/a.cs') && matches('src/**/*.cs', 'src/a/b/c.cs'));
  assert.ok(matches('src/*Store*/**', 'src/My.Store/a/b.cs') && matches('**/*.Tests/**/*.cs', 'tests/A.Tests/b.cs'));
  assert.ok(!matches('src/*.cs', 'src/a/b.cs') && !matches('a?.md', 'a/.md') && !matches('a.md', 'axmd'));
});

test('scopeOf reads a string, a list and a missing key', () => {
  assert.deepEqual(scopeOf(shared('a/**,b/*.{x,y}'), 'applyTo'), ['a/**', 'b/*.x', 'b/*.y']);
  assert.deepEqual(scopeOf(rule(['a/**', 'b.md'], 'n'), 'paths'), ['a/**', 'b.md']);
  assert.deepEqual(scopeOf('---\r\npaths: ["a", "b"]\r\n---\r\n', 'paths'), ['a', 'b']);
  assert.equal(scopeOf('---\ndescription: d\n---\n', 'applyTo'), null);
  assert.equal(scopeOf('---\napplyTo: ""\n---\n', 'applyTo'), null);
  assert.equal(scopeOf('---\npaths:\n---\n', 'paths'), null);
  assert.equal(scopeOf('# No front matter\n', 'applyTo'), null);
});

test('importsOf resolves each @ path from the file and skips code and an address', () => {
  const text = 'See @docs/a.md.\n- @./b.md — b\n`@c.md` and ``a `b` @d.md``\n```\n@e.md\n```\nme@example.com\n';
  assert.deepEqual(importsOf('.claude/rules/x.md', text), ['.claude/rules/docs/a.md', '.claude/rules/b.md']);
});

test('importsOf closes a fence only on a bare run as long as its opening, and an unclosed one runs to the end', () => {
  const closed = '````md\n```js\n@a.md\n```\n@b.md\n`````\n@c.md\n';
  assert.deepEqual(importsOf('AGENTS.md', closed), ['c.md']);
  assert.deepEqual(importsOf('AGENTS.md', '@a.md\n~~~\n~~~ js\n@b.md\n'), ['a.md']);
});

test('survey tells what every session loads from what a touched file adds', () => {
  const files = {
    'AGENTS.md': 'Read @docs/more.md.',
    'docs/more.md': 'more',
    'docs/other.md': 'other',
    '.github/instructions/all.instructions.md': shared('**'),
    '.github/instructions/cs.instructions.md': shared('**/*.cs'),
  };
  const { always, scoped, problems } = survey(Object.keys(files), (path) => files[path]);
  assert.deepEqual(always.map((file) => file.path), ['AGENTS.md', 'docs/more.md', '.github/instructions/all.instructions.md']);
  assert.deepEqual(scoped.map((file) => file.path), ['.github/instructions/cs.instructions.md']);
  assert.deepEqual(problems, []);
});

test('survey names a file without applyTo and an import Copilot CLI would load twice', () => {
  const files = {
    'CLAUDE.md': '@AGENTS.md\n@.github/instructions/a.instructions.md',
    'AGENTS.md': 'x',
    '.github/instructions/a.instructions.md': '# No scope\n',
  };
  const { problems } = survey(Object.keys(files), (path) => files[path]);
  assert.equal(problems.length, 3);
  assert.match(problems[0], /^CLAUDE\.md: imports AGENTS\.md, /);
  assert.match(problems[1], /^CLAUDE\.md: imports \.github\/instructions\/a\.instructions\.md, /);
  assert.match(problems[2], /^\.github\/instructions\/a\.instructions\.md: has no applyTo/);
});

test('survey names a scoped file no Claude Code rule names for each of its paths, and leaves out one that names only instruction files', () => {
  const files = {
    '.claude/rules/a.md': rule(['src/**'], 'a'),
    '.claude/rules/b.md': rule(['x/*.ts', 'x/*.tsx'], 'b'),
    '.github/instructions/a.instructions.md': shared('src/**,lib/**'),
    '.github/instructions/b.instructions.md': shared('x/*.{ts,tsx}'),
    '.github/instructions/c.instructions.md': shared('.github/instructions/c.instructions.md'),
  };
  const { problems } = survey(Object.keys(files), (path) => files[path]);
  assert.equal(problems.length, 1);
  assert.match(problems[0], /a\.instructions\.md: no \.claude\/rules\/ file names it for lib\/\*\*, /);
  const copilotOnly = Object.fromEntries(Object.entries(files).filter(([path]) => !path.startsWith('.claude/')));
  assert.deepEqual(survey(Object.keys(copilotOnly), (path) => copilotOnly[path]).problems, []);
});

test('heaviest finds the touched file that loads the most', () => {
  const scoped = [['src/**', 5], ['src/a/**', 7], ['docs/**', 9]].map(([glob, size]) => ({ path: glob, size, patterns: [globPattern(glob)] }));
  const worst = heaviest(['docs/x.md', 'src/b.cs', 'src/a/c.cs'], scoped);
  assert.deepEqual([worst.path, worst.size, worst.files.length], ['src/a/c.cs', 12, 2]);
});

test('the command passes a project within its limits and says nothing in one with no instruction file', (t) => {
  const good = run(project(t, { 'AGENTS.md': 'x', '.github/instructions/a.instructions.md': shared('**/*.cs'), 'a.cs': '' }));
  assert.equal(good.status, 0, good.out);
  assert.match(good.out, /every session loads 1 characters, and touching a file adds at most \d+ \(a\.cs\)/);
  assert.deepEqual(run(project(t, { 'README.md': 'x' })), { status: 0, out: '' });
});

test('the command fails on a file and on a touched file over their limits, and --write budgets both until they shrink', (t) => {
  const name = '.github/instructions/a.instructions.md';
  const budgets = '.github/instructions/budgets.json';
  const root = project(t, { [name]: shared('**/*.cs', SCOPED_LIMIT), 'a.cs': '' });
  const over = run(root);
  assert.equal(over.status, 1);
  assert.match(over.out, /a\.instructions\.md: 160,027 characters, over 65,000; split it/);
  assert.match(over.out, /Touching a\.cs loads 160,027 characters of scoped instructions, over 160,000/);
  assert.equal(run(root, 'check-instructions.mjs', '--write').status, 0);
  const size = SCOPED_LIMIT + shared('**/*.cs').length;
  assert.deepEqual(JSON.parse(readFileSync(join(root, budgets), 'utf8')), { scoped: size, files: { [name]: size } });
  assert.equal(run(root).status, 0);
  writeFileSync(join(root, name), shared('**/*.cs', SCOPED_LIMIT + 1));
  assert.equal(run(root).status, 1);
  writeFileSync(join(root, name), shared('**/*.cs'));
  assert.equal(run(root, 'check-instructions.mjs', '--write').status, 0);
  assert.ok(!existsSync(join(root, budgets)));
});

test('the command accepts each size at its limit and fails one character past it', (t) => {
  const name = (letter) => `.github/instructions/${letter}.instructions.md`;
  // Files of at most FILE_LIMIT characters with one scope and the given total size.
  const scoped = (applyTo, total) => {
    const files = {};
    for (let left = total, letter = 97; left > 0; letter += 1) {
      const size = Math.min(left, FILE_LIMIT);
      files[name(String.fromCharCode(letter))] = shared(applyTo, size - shared(applyTo).length);
      left -= size;
    }
    return { ...files, 'a.cs': '' };
  };
  assert.equal(run(project(t, { 'AGENTS.md': 'x'.repeat(FILE_LIMIT) })).status, 0);
  assert.equal(run(project(t, { 'AGENTS.md': 'x'.repeat(FILE_LIMIT + 1) })).status, 1);

  assert.equal(run(project(t, scoped('**/*.cs', SCOPED_LIMIT))).status, 0);
  const touched = run(project(t, scoped('**/*.cs', SCOPED_LIMIT + 1)));
  assert.equal(touched.status, 1);
  assert.match(touched.out, /^Touching a\.cs loads 160,001 characters of scoped instructions, over 160,000; /);

  assert.equal(run(project(t, scoped('**', ALWAYS_LIMIT))).status, 0);
  const root = project(t, scoped('**', ALWAYS_LIMIT + 1));
  const always = run(root);
  assert.equal(always.status, 1);
  assert.match(always.out, /^Every session loads 160,001 characters of instructions, over 160,000; /);
  assert.equal(run(root, 'check-instructions.mjs', '--write').status, 0);
  const budgets = JSON.parse(readFileSync(join(root, '.github/instructions/budgets.json'), 'utf8'));
  assert.deepEqual(budgets, { always: ALWAYS_LIMIT + 1 });
  assert.equal(run(root).status, 0);
});

test('the command names a budget nothing needs and exits 2 when a read fails', (t) => {
  const file = '.github/instructions/budgets.json';
  const root = project(t, { 'AGENTS.md': 'x', [file]: JSON.stringify({ files: { 'gone.md': FILE_LIMIT + 1, 'AGENTS.md': 5 } }) });
  const stale = run(root);
  assert.equal(stale.status, 1);
  assert.match(stale.out, /gone\.md is no instruction file/);
  assert.match(stale.out, /AGENTS\.md needs no budget of 5/);
  for (const invalid of ['{', '{"always":0}', '{"scoped":1.5}', '{"files":{"AGENTS.md":"70000"}}']) {
    writeFileSync(join(root, file), invalid);
    assert.equal(run(root).status, 2, invalid);
  }
  assert.equal(run(project(t, { 'AGENTS.md': 'x' }, false)).status, 2);
});

test('check-markdown.mjs runs the check when it is given no file, and only then', (t) => {
  const root = project(t, { 'AGENTS.md': 'x'.repeat(FILE_LIMIT + 1) });
  const all = run(root, 'check-markdown.mjs');
  assert.equal(all.status, 1);
  assert.match(all.out, /every relative link resolves\nAGENTS\.md: 65,001 characters, over 65,000/);
  assert.equal(run(root, 'check-markdown.mjs', 'AGENTS.md').status, 0);
  writeFileSync(join(root, 'AGENTS.md'), '[a](gone.md)');
  assert.match(run(root, 'check-markdown.mjs').out, /1 broken links in 1 files\nInstruction files: /);
});
