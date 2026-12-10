// Tests tests/node/markdown.mjs: words, composeOld, headings, checkFiles, tableToList and the compare, check and list
// subcommands, with a stand-in git and temporary files.
// tests/Test-Markdown.ps1 runs it: node --test tests/node/markdown.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { checkFiles, composeOld, facts, headings, main, tableToList, words } from './markdown.mjs';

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

test('compare: main reports where one word list runs past the other', () => {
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
    writeFileSync(file, 'one two three four\n');
    assert.deepEqual(run(['compare', '--base', 'abc', '--old', 'a.md', '--new', file]), {
      code: 1,
      lines: ['words differ at word 4 of 3 (base) and 4 (now)', 'base: one two three', 'now:  one two three four'],
    });
    writeFileSync(file, 'one two\n');
    assert.deepEqual(run(['compare', '--base', 'abc', '--old', 'a.md', '--new', file]), {
      code: 1,
      lines: ['words differ at word 3 of 3 (base) and 2 (now)', 'base: one two three', 'now:  one two'],
    });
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

test('facts: code spans, fenced lines, links and resolved files, not README anchors', () => {
  const text = [
    '# Title',
    'Run `npm test` and ` ` and ``, see [site](https://example.com/x) and [guide](docs/guide.md#top).',
    '[self](#section) [home](README.md#usage) [dir](docs/) [odd](my%20file.md) `[skip](skipped.md)`',
    '```sh',
    '  echo hi  ',
    '',
    '[fenced](fenced.md)',
    '```',
    'After `last`.',
  ].join('\n');
  assert.deepEqual(
    [...facts(text, 'README.md')],
    [
      'code: npm test',
      'link: https://example.com/x',
      'file: docs/guide.md',
      'code: [skip](skipped.md)',
      'file: docs',
      'file: my file.md',
      'code: echo hi',
      'code: [fenced](fenced.md)',
      'code: last',
    ],
  );
});

test('facts: a link from docs/ and one from the root to the same file are the same fact', () => {
  assert.deepEqual([...facts('[a](../src/a.md) [b](a.md)', 'docs\\page.md')], ['file: src/a.md', 'file: docs/a.md']);
  assert.deepEqual([...facts('[a](src/a.md)', 'README.md')], ['file: src/a.md']);
  assert.deepEqual([...facts('[readme](../README.md)', 'docs/page.md')], []);
});

test('facts: main reports each missing fact and returns 1, or the count and 0', () => {
  inTempDir((dir) => {
    const file = join(dir, 'now.md');
    const git = (args) => {
      assert.deepEqual(args.slice(0, 1), ['show']);
      assert.equal(args[1], 'abc:a.md');
      return ['first', '`one` `two`', '[g](https://x.test/b)', 'tail `three`'].join('\n');
    };
    const run = (argv) => {
      const lines = [];
      const code = main(argv, { log: (line) => lines.push(line), git });
      return { code, lines };
    };
    writeFileSync(file, '`one`\n');
    assert.deepEqual(run(['facts', '--base', 'abc', '--old', 'a.md', '--new', file]), {
      code: 1,
      lines: ['missing: code: two', 'missing: link: https://x.test/b', 'missing: code: three', 'missing facts: 3 of 4'],
    });
    assert.deepEqual(run(['facts', '--base', 'abc', '--old', 'a.md:2-2', '--new', file]), {
      code: 1,
      lines: ['missing: code: two', 'missing facts: 1 of 2'],
    });
    writeFileSync(file, '`one` `two` `three` [g](https://x.test/b) `extra`\n');
    assert.deepEqual(run(['facts', '--base', 'abc', '--old', 'a.md', '--new', file]), {
      code: 0,
      lines: ['same facts: 4'],
    });
    const lines = [];
    assert.equal(main(['facts', '--base', 'abc'], { log: (line) => lines.push(line), git }), 2);
    assert.match(lines[0], /^usage: markdown\.mjs facts /);
  });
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

test('fences: headings skips a fence line inside a longer fence, a tilde fence and a fence line with text after it', () => {
  const text = [
    '# Top', '````', '```', '## Hidden one', '```', '````',
    '~~~', '```', '## Hidden two', '~~~',
    '```', '```text', '## Hidden three', '```',
    '## Shown',
  ].join('\n');
  assert.deepEqual(headings(text), [
    { line: 1, level: 1, text: 'Top', slug: 'top' },
    { line: 15, level: 2, text: 'Shown', slug: 'shown' },
  ]);
});

test('fences: an unclosed fence runs to the end of the text', () => {
  assert.deepEqual(headings(['# Top', '```', '## Hidden', '~~~', '## Also hidden'].join('\n')), [
    { line: 1, level: 1, text: 'Top', slug: 'top' },
  ]);
});

test('fences: checkFiles skips a link inside a longer fence that holds a shorter one', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, ['````', '```', '[y](missing.md)', '```', '````', '[z](gone.md)'].join('\n'));
    assert.deepEqual(checkFiles([file]), [`${file}:6: link to a missing file: gone.md`]);
  });
});

test('fences: checkFiles skips a fenced block indented under a list item, at any depth, and names a link after it', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, [
      '# A', '- A step:',
      '    ```markdown', '    [indented](missing-indented.md)', '    ```',
      '  - Deeper:',
      '        ~~~', '        [deeper](missing-deeper.md)', '        ~~~',
      '[after](missing-after.md)',
    ].join('\n'));
    assert.deepEqual(checkFiles([file]), [`${file}:10: link to a missing file: missing-after.md`]);
  });
});

test('fences: a fence opens at any indentation, as under a list item, so checkFiles skips the links in a fence pair inside a top-level indented code block, and a lone fence line in one hides every link after it', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, [
      '# A', '',
      '    ```', '    [inside](missing-inside.md)', '    ```',
      '',
      '[after](missing-after.md)',
      '',
      '    ```', '    [lone](missing-lone.md)',
      '',
      '[hidden](missing-hidden.md)',
    ].join('\n'));
    assert.deepEqual(checkFiles([file]), [`${file}:7: link to a missing file: missing-after.md`]);
  });
});

test('fences: tableToList counts no table inside a longer fence', () => {
  const text = ['## T', '````', '```', TABLE, '```', '````', '', TABLE].join('\n');
  assert.equal(
    tableToList(text, 'T', 1),
    ['## T', '````', '```', TABLE, '```', '````', '', LIST].join('\n'),
  );
});

test('fences: words keeps a heading-like line inside a fenced block', () => {
  const text = ['```powershell', '# comment', '```', '# Title', 'text'].join('\n');
  assert.deepEqual(words(text), ['powershell', 'comment', 'text']);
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

test('check: max-line reports a 401-character line and not a 400-character one', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, `${'x'.repeat(400)}\n${'x'.repeat(401)}\n`);
    assert.deepEqual(checkFiles([file], { maxLine: 400 }), [
      `${file}:2: line is 401 characters, over 400: split it into shorter sentences or list items`,
    ]);
  });
});

test('check: max-line skips table rows and fenced lines, and is off by default', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(file, `| ${'x'.repeat(30)} |\n\`\`\`\n${'y'.repeat(50)}\n\`\`\`\n${'z'.repeat(50)}\n`);
    assert.deepEqual(checkFiles([file], { maxLine: 20 }), [
      `${file}:5: line is 50 characters, over 20: split it into shorter sentences or list items`,
    ]);
    assert.deepEqual(checkFiles([file]), []);
  });
});

test('check: main passes --max-line and returns 2 for a bad value', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    const run = (argv) => {
      const lines = [];
      const code = main(argv, { log: (line) => lines.push(line), git: () => '' });
      return { code, lines };
    };
    writeFileSync(file, `${'x'.repeat(50)}\n`);
    assert.deepEqual(run(['check', file]), { code: 0, lines: ['ok: 1 files'] });
    assert.deepEqual(run(['check', '--max-line', '20', file]), {
      code: 1,
      lines: [`${file}:1: line is 50 characters, over 20: split it into shorter sentences or list items`],
    });
    assert.equal(run(['check', '--max-line', 'x', file]).code, 2);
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

test('check: a link with a malformed percent escape is checked as written', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    writeFileSync(join(dir, '50%.md'), 'text\n');
    writeFileSync(file, '[x](100%.md) [y](50%.md)\n');
    assert.deepEqual(checkFiles([file]), [`${file}:1: link to a missing file: 100%.md`]);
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

const DOC = ['# Doc', '', '## Things', '', TABLE, '', 'After.', '', '| A | B |', '| - | --- |', '| one | two |', '', '## Next', ''].join('\n');

test('list: a three-column table becomes a labeled list', () => {
  const text = ['# Doc', '', '## Things', '', TABLE, '', 'After.', ''].join('\n');
  assert.equal(tableToList(text, 'Things', 1), ['# Doc', '', '## Things', '', LIST, '', 'After.', ''].join('\n'));
});

test('list: inline turns a two-column table into "- first: second" lines', () => {
  const text = '## Params\n| Name | Meaning |\n| --- | --- |\n| `-A` | the a \\| b |\n| `-B` | the b |\n';
  assert.equal(tableToList(text, 'Params', 1, { inline: true }), '## Params\n- `-A`: the a | b\n- `-B`: the b\n');
});

test('list: index 2 picks the second table, and keeps CRLF line breaks', () => {
  const text = DOC.replace(/\n/g, '\r\n');
  const result = tableToList(text, 'Things', 2);
  assert.equal(result, DOC.replace('| A | B |\n| - | --- |\n| one | two |', '- one\n  - **B:** two').replace(/\n/g, '\r\n'));
  assert.ok(result.includes(TABLE.replace(/\n/g, '\r\n')));
  assert.throws(() => tableToList(DOC, 'Things', 3), { message: 'no table 3 under "Things"' });
  assert.throws(() => tableToList(DOC, 'Next', 1), { message: 'no table 1 under "Next"' });
});

test('list: a heading inside a fence is no section, and a table after the next heading is not in the section', () => {
  const text = ['# Doc', '```', '## X', TABLE, '```', '## Y', '', TABLE].join('\n');
  assert.throws(() => tableToList(text, 'X', 1), { message: 'no heading "X"' });
  assert.throws(() => tableToList(text, 'Doc', 1), { message: 'no table 1 under "Doc"' });
  assert.equal(tableToList(text, 'Y', 1), ['# Doc', '```', '## X', TABLE, '```', '## Y', '', LIST].join('\n'));
});

test('list: inline on a three-column table throws', () => {
  assert.throws(() => tableToList(`## T\n${TABLE}\n`, 'T', 1, { inline: true }), { message: '--inline needs 2 columns' });
});

test('list: an empty cell is left out', () => {
  const text = '## T\n| Name | Kind | Note |\n| --- | --- | --- |\n| Alpha |  | see it |\n';
  assert.equal(tableToList(text, 'T', 1), '## T\n- Alpha\n  - **Note:** see it\n');
});

test('list: the words of the table and of its list are equal with the labels passed', () => {
  const text = `## T\n${TABLE}\n| Beta | | more |\n`;
  const result = tableToList(text, 'T', 1);
  assert.notEqual(result, text);
  assert.deepEqual(words(result, ['Kind', 'Note']), words(text));
});

test('list: main rewrites the file in place and returns 0, 1 for an error and 2 for bad arguments', () => {
  inTempDir((dir) => {
    const file = join(dir, 'a.md');
    const run = (argv) => {
      const lines = [];
      const code = main(argv, { log: (line) => lines.push(line), git: () => '' });
      return { code, lines };
    };
    writeFileSync(file, `## T\n${TABLE}\n`);
    assert.deepEqual(run(['list', file, 'T', '1']), { code: 0, lines: [] });
    assert.equal(readFileSync(file, 'utf8'), `## T\n${LIST}\n`);
    assert.deepEqual(run(['list', file, 'T', '1']), { code: 1, lines: ['no table 1 under "T"'] });
    assert.deepEqual(run(['list', file, 'U', '1']), { code: 1, lines: ['no heading "U"'] });
    assert.equal(run(['list', file, 'T']).code, 2);
    assert.equal(run(['list', file, 'T', 'x']).code, 2);
  });
});
