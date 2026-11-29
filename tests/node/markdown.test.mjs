// Tests tests/node/markdown.mjs: words, composeOld, headings, checkFiles and the compare and check subcommands, with a
// stand-in git and temporary files.
// tests/Test-Markdown.ps1 runs it: node --test tests/node/markdown.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkFiles, composeOld, headings, main, words } from './markdown.mjs';

const TABLE = ['| Name | Kind | Note |', '| --- | :---: | --- |', '| Alpha | big one | see it |'].join('\n');
const LIST = ['- Alpha', '  - **Kind:** big one', '  - **Note:** see it'].join('\n');

test('compare: a three-column table and its labeled list give equal words with the labels passed', () => {
  assert.deepEqual(words(TABLE), ['alpha', 'big', 'one', 'see', 'it']);
  assert.deepEqual(words(LIST, ['Kind', 'Note']), words(TABLE));
  assert.notDeepEqual(words(LIST), words(TABLE));
});

test('compare: a dropped word differs', () => {
  assert.notDeepEqual(words('one two three'), words('one three'));
});

test('compare: two swapped words differ', () => {
  assert.notDeepEqual(words('one two three'), words('one three two'));
});

test('compare: headings, blockquotes and link targets do not count', () => {
  const plain = 'See the guide for more.';
  const dressed = '# Title\n\n> Part of the README.\n\nSee the [guide](docs/guide.md) for *more*.\n';
  assert.deepEqual(words(dressed), words(plain));
  assert.deepEqual(words('![logo](a/b.png) text'), ['logo', 'text']);
});

test('compare: composeOld takes a range, and a bare path takes the lines no range takes', () => {
  const readBase = () => ['x', 'y', 'z', 'w'];
  assert.equal(composeOld(['a.md', 'a.md:2-3'], readBase), 'x\nw\ny\nz');
  assert.equal(composeOld(['a.md:3-4', 'a.md:1-1'], readBase), 'z\nw\nx');
});

test('compare: main compares the base files with the working files and returns the exit code', () => {
  const dir = mkdtempSync(join(tmpdir(), 'markdown-test-'));
  try {
    const file = join(dir, 'now.md');
    const git = (args) => {
      assert.deepEqual(args, ['show', 'abc:a.md']);
      return 'one two\r\nthree\r\n';
    };
    const run = (argv) => {
      const lines = [];
      const code = main(argv, { log: (line) => lines.push(line), git });
      return { code, lines };
    };
    writeFileSync(file, '# Heading\none\ntwo three\n');
    const same = run(['compare', '--base', 'abc', '--old', 'a.md', '--new', file]);
    assert.equal(same.code, 0);
    assert.deepEqual(same.lines, ['same words: 3']);
    writeFileSync(file, 'one three two\n');
    const differ = run(['compare', '--base', 'abc', '--old', 'a.md', '--new', file]);
    assert.equal(differ.code, 1);
    assert.deepEqual(differ.lines, [
      'words differ at word 2 of 3 (base) and 3 (now)',
      'base: one two three',
      'now:  one three two',
    ]);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('compare: bad arguments and a missing subcommand return 2 with the usage', () => {
  for (const argv of [[], ['other'], ['compare'], ['compare', '--base', 'abc', '--old', 'a.md'], ['compare', '--bogus']]) {
    const lines = [];
    assert.equal(main(argv, { log: (line) => lines.push(line), git: () => '' }), 2);
    assert.match(lines[0], /^usage: /);
  }
});

// Runs body(dir) in a temporary folder that is removed afterwards.
function inTempDir(body) {
  const dir = mkdtempSync(join(tmpdir(), 'markdown-'));
  try {
    body(dir);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}

test('check: headings gives slugs, skips fenced blocks and numbers repeats', () => {
  const text = ['# Title', '```', '## Hidden', '```', '## Same', '## Same', '### A [link](x.md) & b_c'].join('\n');
  assert.deepEqual(headings(text), [
    { line: 1, level: 1, text: 'Title', slug: 'title' },
    { line: 5, level: 2, text: 'Same', slug: 'same' },
    { line: 6, level: 2, text: 'Same', slug: 'same-1' },
    { line: 7, level: 3, text: 'A [link](x.md) & b_c', slug: 'a-link--b_c' },
  ]);
});

test('check: a 301-character row is reported and a 300-character one is not', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, `| ${'x'.repeat(296)} |\n| ${'x'.repeat(297)} |\n`);
    assert.deepEqual(checkFiles([file]), [
      `${file}:2: table row is 301 characters, over 300: rewrite the table as a list with node tests/node/markdown.mjs list`,
    ]);
  });
});

test('check: maxRow 0 turns the row check off', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, `| ${'x'.repeat(400)} |\n`);
    assert.equal(checkFiles([file]).length, 1);
    assert.deepEqual(checkFiles([file], { maxRow: 0 }), []);
  });
});

test('check: a missing file and a missing heading are reported', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, '# A\n\n[gone](missing.md) and [nope](#absent) and [other](b.md#nowhere)\n');
    writeFileSync(join(dir, 'b.md'), '# B\n');
    assert.deepEqual(checkFiles([file]), [
      `${file}:3: link to a missing file: missing.md`,
      `${file}:3: link to a missing heading: #absent`,
      `${file}:3: link to a missing heading: b.md#nowhere`,
    ]);
  });
});

test('check: a present heading and a repeated heading pass', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, '# A\n## Same\n## Same\n\n[a](#a) [one](#same) [two](#same-1) [b](b.md#bee) [c](c%20d.md)\n');
    writeFileSync(join(dir, 'b.md'), '# Bee\n');
    writeFileSync(join(dir, 'c d.md'), 'text\n');
    assert.deepEqual(checkFiles([file]), []);
  });
});

test('check: links in inline code, in a fenced block and with a scheme are skipped', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, ['`[x](missing.md)`', '```', '[y](missing.md)', '```', '[z](https://example.com/missing.md)', '[m](mailto:a@b.c)'].join('\n'));
    assert.deepEqual(checkFiles([file]), []);
  });
});

test('check: main logs each problem and returns 1, or logs the count and returns 0', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    const run = (argv) => {
      const lines = [];
      const code = main(argv, { log: (line) => lines.push(line), git: () => '' });
      return { code, lines };
    };
    writeFileSync(file, `# A\n| ${'x'.repeat(400)} |\n[gone](missing.md)\n`);
    const bad = run(['check', file]);
    assert.equal(bad.code, 1);
    assert.equal(bad.lines.length, 2);
    const relaxed = run(['check', '--max-row', '0', file]);
    assert.equal(relaxed.code, 1);
    assert.deepEqual(relaxed.lines, [`${file}:3: link to a missing file: missing.md`]);
    writeFileSync(file, '# A\n');
    assert.deepEqual(run(['check', file]), { code: 0, lines: ['ok: 1 files'] });
    assert.equal(run(['check']).code, 2);
    assert.equal(run(['check', '--max-row', 'x', file]).code, 2);
  });
});
