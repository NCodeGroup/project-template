// Tests tests/node/markdown.mjs: words, composeOld and the compare subcommand, with a stand-in git and temporary files.
// tests/Test-Markdown.ps1 runs it: node --test tests/node/markdown.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { composeOld, main, words } from './markdown.mjs';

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
