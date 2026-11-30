// Tests tests/node/comment-width.mjs: syntaxOf, findWide and the check subcommand, with temporary files.
// tests/Test-Template.ps1 runs it: node --test tests/node/comment-width.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { findWide, main, syntaxOf } from './comment-width.mjs';

test('syntaxOf: the base name gives the syntax', () => {
  assert.equal(syntaxOf('a/b.ps1'), 'powershell');
  assert.equal(syntaxOf('ci.yml.jinja'), 'hash');
  assert.equal(syntaxOf('Dockerfile.jinja'), 'hash');
  assert.equal(syntaxOf('.githooks/pre-push'), 'hash');
  assert.equal(syntaxOf('check.mjs'), 'slash');
  assert.equal(syntaxOf('ProjectTemplate.props.jinja'), 'xml');
  assert.equal(syntaxOf('README.md'), null);
});

test('findWide: code lines and unbreakable tokens are not wide', () => {
  const text = ['c'.repeat(134), `# https://${'u'.repeat(130)}`, `# ${'w'.repeat(117)} a`].join('\n');
  assert.deepEqual(findWide(text, 'a.ps1'), [{ line: 3, columns: 121 }]);
});

test('findWide: block comments, XML comments and slash comments', () => {
  const block = `<#\n${'a'.repeat(63)} ${'b'.repeat(64)}\n#>`;
  assert.deepEqual(findWide(block, 'a.ps1'), [{ line: 2, columns: 128 }]);
  const xml = `<Project>\n  <!-- ${'x'.repeat(60)} ${'y'.repeat(59)} -->\n</Project>`;
  assert.deepEqual(findWide(xml, 'a.props'), [{ line: 2, columns: 131 }]);
  const slash = `// ${'y'.repeat(60)} ${'z'.repeat(57)}`;
  assert.deepEqual(findWide(slash, 'a.mjs'), [{ line: 1, columns: 121 }]);
  assert.deepEqual(findWide(`# ${'a'.repeat(59)} ${'b'.repeat(58)}`, 'a.yml'), []);
});

test('check: reports wide comment lines and skips other files', () => {
  const folder = mkdtempSync(join(tmpdir(), 'comment-width-'));
  try {
    const wide = `# ${'word '.repeat(30)}`;
    writeFileSync(join(folder, 'a.yml'), `${wide}\nkey: value\n`);
    writeFileSync(join(folder, 'README.md'), `${'word '.repeat(40)}\n`);
    const logged = [];
    assert.equal(main(['check', folder], { log: (line) => logged.push(line) }), 1);
    assert.deepEqual(logged, [`a.yml:1 (${wide.length} columns)`]);
    writeFileSync(join(folder, 'a.yml'), '# short\n');
    assert.equal(main(['check', folder], { log: () => {} }), 0);
    assert.equal(main(['check'], { log: () => {} }), 2);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});
