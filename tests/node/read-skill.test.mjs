// Tests template/.template/read-skill.mjs on a small skill folder each case builds under the temporary folder: a skill
// with two parts, and the faults a split skill can have; and on a Claude Code command's file and its folder of parts.
// tests/Test-Template.ps1 runs it: node --test tests/node/read-skill.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../../template/.template/read-skill.mjs', import.meta.url));
const note = 'This command is in parts. Read this file whole first, then each part the list below names, whole, from the `references/` folder beside this file, when its case applies and before you act on that case:';
const pointer = (name, partCase) => `The text of this section is in \`references/${name}.md\`: read that part ${partCase}.`;

// A skill folder: the entry, and each part as a file in references, written as given. Returns the folder.
function skill(entry, parts) {
  const dir = mkdtempSync(join(tmpdir(), 'read-skill-'));
  writeFileSync(join(dir, 'SKILL.md'), entry);
  if (parts) {
    mkdirSync(join(dir, 'references'));
    for (const [name, text] of Object.entries(parts)) writeFileSync(join(dir, 'references', `${name}.md`), text);
  }
  return dir;
}

const head = '---\nname: fixture\n---\n';
const list = '- `references/first.md`: when it is first\n- `references/second-part.md`: when it is second\n';
const body = `Before.\n\n${pointer('first', 'when it is first')}\n\nBetween.\n\n${pointer('second-part', 'when it is second')}\n\nAfter.\n`;
const split = `${head}${note}\n\n${list}\n${body}`;
const parts = { first: 'First text.\n\nMore of it.\n\n', 'second-part': 'Second text.\n' };

const run = (...args) => spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });

// Runs the script on the folder the entry and parts make, and removes the folder.
function readSplit(entry, files) {
  const dir = skill(entry, files);
  try { return run(dir); } finally { rmSync(dir, { recursive: true, force: true }); }
}

test('a folder with no references gives SKILL.md unchanged', () => {
  const entry = `${head}Body.\n`;
  const result = readSplit(entry);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, entry);
});

test('a split skill gives each part text in place of its pointer line, its trailing line feeds removed', () => {
  const result = readSplit(split, parts);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, `${head}Before.\n\nFirst text.\n\nMore of it.\n\nBetween.\n\nSecond text.\n\nAfter.\n`);
});

test('a SKILL.md without the note fails', () => {
  const result = readSplit(`${head}${list}\n${body}`, parts);
  assert.equal(result.status, 1);
  assert.match(result.stderr, /SKILL\.md doesn't open with the note on its parts\.$/m);
  assert.equal(result.stdout, '');
});

test('a list with no empty line after it fails', () => {
  const result = readSplit(`${head}${note}\n\n- \`references/first.md\`: when it is first`, { first: 'First text.\n' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /SKILL\.md lists no part, or no blank line follows its list\.$/m);
});

test('a file in references the list does not name fails', () => {
  const result = readSplit(split, { ...parts, extra: 'Extra.\n' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /holds extra\.md, which the list of parts doesn't name\.$/m);
});

test('a pointer line that occurs twice fails', () => {
  const twice = `${split}\n${pointer('first', 'when it is first')}\n`;
  const result = readSplit(twice, parts);
  assert.equal(result.status, 1);
  assert.match(result.stderr, /doesn't name each of these parts exactly once where its text stood: first\.$/m);
});

test('a listed part with no file fails', () => {
  const result = readSplit(split, { first: parts.first });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /lists second-part, which has no file in references\.$/m);
});

test('--output writes the text to the file, without a byte order mark, and nothing to standard output', () => {
  const dir = skill(split, parts);
  const out = join(dir, 'whole.txt');
  try {
    const result = run(dir, '--output', out);
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, '');
    const bytes = readFileSync(out);
    assert.notDeepEqual([...bytes.subarray(0, 3)], [0xEF, 0xBB, 0xBF]);
    assert.equal(bytes.toString('utf8'), `${head}Before.\n\nFirst text.\n\nMore of it.\n\nBetween.\n\nSecond text.\n\nAfter.\n`);
  } finally { rmSync(dir, { recursive: true, force: true }); }
});

// A split command at each scope: commands/fixture.md, and its parts in command-parts/fixture beside the folder.
for (const [scope, folder, where] of [
  ['repository', '.claude/command-parts/fixture/', ' of the checkout this file came from'],
  ['user', '~/.claude/command-parts/fixture/', ''],
]) {
  test(`a split command at ${scope} scope gives each part text in place of its pointer line`, () => {
    const dir = mkdtempSync(join(tmpdir(), 'read-command-'));
    const entry = split.replaceAll('references/', folder).replace(`\`${folder}\` folder beside this file`, `\`${folder}\` folder${where}`);
    const file = join(dir, 'commands', 'fixture.md');
    const partsFolder = join(dir, 'command-parts', 'fixture');
    try {
      mkdirSync(dirname(file));
      mkdirSync(partsFolder, { recursive: true });
      writeFileSync(file, entry);
      for (const [name, text] of Object.entries(parts)) writeFileSync(join(partsFolder, `${name}.md`), text);
      const result = run(file);
      assert.equal(result.status, 0, result.stderr);
      assert.equal(result.stdout, `${head}Before.\n\nFirst text.\n\nMore of it.\n\nBetween.\n\nSecond text.\n\nAfter.\n`);
      writeFileSync(file, `${head}${body}`);
      const unnoted = run(file);
      assert.equal(unnoted.status, 1);
      assert.match(unnoted.stderr, /fixture\.md doesn't open with the note on its parts\.$/m);
      rmSync(partsFolder, { recursive: true });
      assert.equal(run(file).stdout, `${head}${body}`);
    } finally { rmSync(dir, { recursive: true, force: true }); }
  });
}

test('no argument exits 2 with the usage', () => {
  const result = run();
  assert.equal(result.status, 2);
  assert.match(result.stderr, /^Usage: /);
});
