// Tests tests/node/comment-width.mjs: syntaxOf, findWide, wrap and the check and wrap subcommands, with temporary files.
// tests/Test-Template.ps1 runs it: node --test tests/node/comment-width.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { findWide, main, syntaxOf, wrap } from './comment-width.mjs';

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

const IGNORED = new Set(['#', '//', '*', '/*', '/**', '*/']);
const wordsOf = (text) => text.split(/\s+/).filter((word) => word && !IGNORED.has(word));

function assertWraps(path, input, expected) {
  const result = wrap(input, path);
  assert.equal(result, expected);
  assert.deepEqual(findWide(result, path), []);
  assert.deepEqual(wordsOf(result), wordsOf(input));
}

test('wrap: a hash comment paragraph is refilled and stops at a sentence end or a list item', () => {
  const x = 'x'.repeat(115);
  assertWraps(
    'a.yml',
    [`# ${x} end of`, '# the sentence.', '# - item', 'key: value'].join('\n'),
    [`# ${x}`, '# end of the sentence.', '# - item', 'key: value'].join('\n'),
  );
});

test('wrap: CRLF line endings and the final line ending stay', () => {
  const x = 'x'.repeat(115);
  assertWraps(
    'a.yml',
    [`# ${x} end of`, '# the sentence.', ''].join('\r\n'),
    [`# ${x}`, '# end of the sentence.', ''].join('\r\n'),
  );
});

test('wrap: an XML comment continues under its text and keeps its closer last', () => {
  const y = 'y'.repeat(110);
  assertWraps(
    'ProjectTemplate.props.jinja',
    ['<Project>', `  <!-- ${y} two words -->`, '</Project>'].join('\n'),
    ['<Project>', `  <!-- ${y}`, '       two words -->', '</Project>'].join('\n'),
  );
});

test('wrap: a one-line slash block comment becomes an opener, its text and a closer', () => {
  const z = 'z'.repeat(114);
  assertWraps(
    'check.mjs',
    [`/** ${z} tail words. */`, 'export function main() {}'].join('\n'),
    ['/**', ` * ${z}`, ' * tail words.', ' */', 'export function main() {}'].join('\n'),
  );
});

test('wrap: a PowerShell help line wraps with its indentation', () => {
  const h = 'h'.repeat(114);
  assertWraps(
    'Get-Thing.ps1',
    ['<#', '.DESCRIPTION', `    ${h} more text`, '#>', 'param()'].join('\n'),
    ['<#', '.DESCRIPTION', `    ${h}`, '    more text', '#>', 'param()'].join('\n'),
  );
});

test('wrap: a Jinja tag stays whole', () => {
  const j = 'j'.repeat(105);
  assertWraps(
    'ci.yml.jinja',
    `# ${j} {% if x %}kept{% endif %} after`,
    [`# ${j}`, '# {% if x %}kept{% endif %} after'].join('\n'),
  );
});

test('wrap: no line starts with a dot', () => {
  const a = 'a'.repeat(110);
  assertWraps(
    'Get-Thing.ps1',
    ['<#', `    ${a} b .devcontainer`, '#>'].join('\n'),
    ['<#', `    ${a}`, '    b .devcontainer', '#>'].join('\n'),
  );
});

test('wrap: a text with no wide comment line is unchanged, and the wrap subcommand rewrites wide files only', () => {
  const clean = '# short\nkey: value\n';
  assert.equal(wrap(clean, 'a.yml'), clean);
  const folder = mkdtempSync(join(tmpdir(), 'comment-width-'));
  try {
    const file = join(folder, 'a.yml');
    writeFileSync(file, `# ${'word '.repeat(30)}\nkey: value\n`);
    const logged = [];
    assert.equal(main(['wrap', file], { log: (line) => logged.push(line) }), 0);
    assert.deepEqual(logged, [file]);
    assert.deepEqual(findWide(readFileSync(file, 'utf8'), file), []);
    writeFileSync(file, clean);
    assert.equal(main(['wrap', file], { log: (line) => logged.push(line) }), 0);
    assert.equal(readFileSync(file, 'utf8'), clean);
    assert.equal(logged.length, 1);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});
