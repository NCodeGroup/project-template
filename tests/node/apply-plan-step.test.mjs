// Tests template/.template/apply-plan-step.mjs on a plan and a project folder each case builds in its own folder under
// the system's temporary folder.
// tests/Test-Template.ps1 runs it: node --test tests/node/apply-plan-step.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../../template/.template/apply-plan-step.mjs', import.meta.url));
const q = '`';

// A fenced block of text, indented four spaces as the plan format indents its blocks; a blank line stays empty.
const block = (text, { indent = '    ', ticks = '```' } = {}) => {
  const body = text.split('\n').map((line) => (line === '' ? '' : `${indent}${line}`));
  return [`${indent}${ticks}`, ...body, `${indent}${ticks}`].join('\n');
};
const replace = (path, find, text, shape = 'replace:') => `- Change: In ${q}${path}${q}, ${shape}\n\n${block(find)}\n\n  with:\n\n${block(text)}\n`;
const create = (path, text, options) => `- Change: Create ${q}${path}${q} with:\n\n${block(text, options)}\n`;
const whole = (path, text) => `- Change: Replace the whole of ${q}${path}${q} with:\n\n${block(text)}\n`;
const append = (path, text) => `- Change: Append to ${q}${path}${q}:\n\n${block(text)}\n`;
const move = (from, to) => `- Change: Move ${q}${from}${q} to ${q}${to}${q}:\n`;
const remove = (path) => `- Change: Delete ${q}${path}${q}:\n`;
const step = (number, ...edits) => `### [ ] ${number}. Step ${number}\n- Files: x\n${edits.join('\n')}\n`;
const plan = (...steps) => `# Plan: Test\n\n## Steps\n\n${steps.join('\n')}\n## Review checklist\n`;

// Runs the script in a new folder that holds the plan and the given files; returns the run and the folder.
function run(planText, files = {}, args = ['1']) {
  const dir = mkdtempSync(join(tmpdir(), 'apply-plan-step-'));
  writeFileSync(join(dir, 'PLAN.md'), planText);
  for (const [name, text] of Object.entries(files)) {
    mkdirSync(dirname(join(dir, name)), { recursive: true });
    writeFileSync(join(dir, name), text);
  }
  const result = spawnSync(process.execPath, [script, ...args], { cwd: dir, encoding: 'utf8' });
  return { ...result, dir, read: (name) => readFileSync(join(dir, name), 'utf8'), has: (name) => existsSync(join(dir, name)) };
}
const done = (result) => rmSync(result.dir, { recursive: true, force: true });

test('a text found once is replaced and the edit is printed', () => {
  const result = run(plan(step(1, replace('a.txt', 'two', 'TWO'))), { 'a.txt': 'one\ntwo\nthree\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: replaced in a.txt\n');
    assert.equal(result.read('a.txt'), 'one\nTWO\nthree\n');
  } finally { done(result); }
});

test('the plan format\'s worked example of an edit applies as written', () => {
  const format = readFileSync(fileURLToPath(new URL('../../workflow/templates/_plan-format.md', import.meta.url)), 'utf8');
  const examples = [...format.matchAll(/^~~~~markdown\n(- Change: In `src\/greeting\.txt`, replace:\n[^]*?\n)~~~~$/gm)];
  assert.equal(examples.length, 1);
  const result = run(plan(step(1, examples[0][1])), { 'src/greeting.txt': 'Hello, world.\nBye.\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('src/greeting.txt'), 'Hello, reader.\n  And a line that keeps the two spaces beyond the four.\nBye.\n');
  } finally { done(result); }
});

test('a text found no time fails and writes nothing', () => {
  const result = run(plan(step(1, create('new.txt', 'x'), replace('a.txt', 'four', 'FOUR'))), { 'a.txt': 'one\n' });
  try {
    assert.equal(result.status, 1);
    assert.equal(result.stderr, 'step 1: a.txt: the text to find occurs 0 times, not once: the file holds none of its lines\n');
    assert.equal(result.stdout, '');
    assert.equal(result.read('a.txt'), 'one\n');
    assert.equal(result.has('new.txt'), false);
  } finally { done(result); }
});

test('a text found twice fails and writes nothing', () => {
  const result = run(plan(step(1, create('new.txt', 'x'), replace('a.txt', 'one', 'ONE'))), { 'a.txt': 'one\none\n' });
  try {
    assert.equal(result.status, 1);
    assert.equal(result.stderr, 'step 1: a.txt: the text to find occurs 2 times, not once\n');
    assert.equal(result.read('a.txt'), 'one\none\n');
    assert.equal(result.has('new.txt'), false);
  } finally { done(result); }
});

test('replace every replaces each occurrence and fails when there is none', () => {
  const result = run(plan(step(1, replace('a.txt', 'x', 'y', 'replace every:'))), { 'a.txt': 'x\nx\nx\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: replaced 3 in a.txt\n');
    assert.equal(result.read('a.txt'), 'y\ny\ny\n');
  } finally { done(result); }
  const none = run(plan(step(1, replace('a.txt', 'z', 'y', 'replace every:'))), { 'a.txt': 'x\n' });
  try {
    assert.equal(none.status, 1);
    assert.equal(none.stderr, 'step 1: a.txt: the text to find occurs 0 times, not at least once: the file holds none of its lines\n');
    assert.equal(none.read('a.txt'), 'x\n');
  } finally { done(none); }
});

test('a text found no time names its first line the file does not hold and the longest run of its lines the file holds', () => {
  const long = 'x'.repeat(90);
  const cases = [
    // A line wrapped at another word, with the longest run after it, and the last line matched as the start of a line.
    ['zero\none\ntwo\nthree\nfour and more\n', 'one\ntwo words\nthree\nfour', 'doesn\'t hold its line 2, "two words"; the longest run of its lines it holds is lines 3 to 4, at line 4 of the file'],
    // The first line matched as the end of a line, and a run of one line.
    ['a one\nb\n', 'one\nc', 'doesn\'t hold its line 2, "c"; the longest run of its lines it holds is line 1, at line 1 of the file'],
    // An empty line is part of a run, never a run of its own.
    ['one\n\ntwo\n\n', 'one\n\nTWO', 'doesn\'t hold its line 3, "TWO"; the longest run of its lines it holds is lines 1 to 2, at line 1 of the file'],
    ['b\n\nc\n', 'one\n\ntwo', 'holds none of its lines'],
    // A long line is cut at 80 characters.
    ['one\n', `one\n${long}`, `doesn't hold its line 2, "${long.slice(0, 80)}..."; the longest run of its lines it holds is line 1, at line 1 of the file`],
    ['one\nx\ntwo\n', 'one\ntwo', 'holds each of its lines, but not one after another; the longest run of its lines it holds is line 1, at line 1 of the file'],
    // CRLF files are compared line by line too, and a file that mixes line endings says so.
    ['zero\r\none\r\ntwo\r\n', 'one\nTWO', 'doesn\'t hold its line 2, "TWO"; the longest run of its lines it holds is line 1, at line 2 of the file'],
    ['zero\r\none\ntwo\n', 'one\ntwo', 'holds its lines at line 2, with other line endings between them'],
  ];
  for (const [text, find, says] of cases) {
    for (const [shape, times] of [['replace:', 'once'], ['replace every:', 'at least once']]) {
      const result = run(plan(step(1, replace('a.txt', find, 'new', shape))), { 'a.txt': text });
      try {
        assert.equal(result.status, 1, result.stdout);
        assert.equal(result.stderr, `step 1: a.txt: the text to find occurs 0 times, not ${times}: the file ${says}\n`);
        assert.equal(result.read('a.txt'), text);
      } finally { done(result); }
    }
  }
});

test('the edits of a step apply in order, each to the text the earlier ones left', () => {
  const edits = [replace('a.txt', 'alpha', 'beta'), replace('a.txt', 'beta', 'gamma'), create('b.txt', 'first'), append('b.txt', 'second')];
  const result = run(plan(step(1, ...edits)), { 'a.txt': 'alpha\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'gamma\n');
    assert.equal(result.read('b.txt'), 'first\nsecond\n');
    assert.equal(result.stdout, 'step 1: replaced in a.txt\nstep 1: replaced in a.txt\nstep 1: created b.txt\nstep 1: appended to b.txt\n');
  } finally { done(result); }
});

test('Create writes the text and one LF, also in a new folder, and fails on a file that exists', () => {
  const result = run(plan(step(1, create('sub/dir/new.txt', 'a\n\nb'))));
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('sub/dir/new.txt'), 'a\n\nb\n');
  } finally { done(result); }
  const exists = run(plan(step(1, create('a.txt', 'x'))), { 'a.txt': 'old\n' });
  try {
    assert.equal(exists.status, 1);
    assert.equal(exists.stderr, 'step 1: a.txt: the file exists\n');
    assert.equal(exists.read('a.txt'), 'old\n');
  } finally { done(exists); }
});

test('Replace the whole of replaces a file and fails on a missing one', () => {
  const result = run(plan(step(1, whole('a.txt', 'new'))), { 'a.txt': 'old\nold\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: replaced the whole of a.txt\n');
    assert.equal(result.read('a.txt'), 'new\n');
  } finally { done(result); }
  const missing = run(plan(step(1, whole('a.txt', 'new'))));
  try {
    assert.equal(missing.status, 1);
    assert.equal(missing.stderr, 'step 1: a.txt: the file does not exist\n');
    assert.equal(missing.has('a.txt'), false);
  } finally { done(missing); }
});

test('Append to adds an LF first to a file that lacks one', () => {
  const lacking = run(plan(step(1, append('a.txt', 'b'))), { 'a.txt': 'a' });
  try {
    assert.equal(lacking.status, 0, lacking.stderr);
    assert.equal(lacking.read('a.txt'), 'a\nb\n');
  } finally { done(lacking); }
  const ending = run(plan(step(1, append('a.txt', 'b'))), { 'a.txt': 'a\n' });
  try {
    assert.equal(ending.read('a.txt'), 'a\nb\n');
  } finally { done(ending); }
});

test('exactly the fence indentation is dropped, and a line indented less than the fence fails', () => {
  const result = run(plan(step(1, create('a.txt', 'a\n  b\n    c'))));
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'a\n  b\n    c\n');
  } finally { done(result); }
  const less = run(`### [ ] 1. Step\n- Change: Create ${q}a.txt${q} with:\n\n    ${'```'}\n    a\n  b\n    ${'```'}\n`);
  try {
    assert.equal(less.status, 1);
    assert.match(less.stderr, /^step 1: a\.txt: line 6 is indented less than its fence\n$/);
    assert.equal(less.has('a.txt'), false);
  } finally { done(less); }
});

test('a block fenced with four backticks holds a line of three', () => {
  const result = run(plan(step(1, create('a.txt', 'x\n```\ny', { ticks: '````' }))));
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'x\n```\ny\n');
  } finally { done(result); }
});

test('a text to find that ends with a blank line fails', () => {
  const result = run(plan(step(1, replace('a.txt', 'two\n', 'TWO'))), { 'a.txt': 'two\n\n' });
  try {
    assert.equal(result.status, 1);
    assert.equal(result.stderr, 'step 1: a.txt: edit 1 of the step: the text to find, the block at line 9, is empty or begins or ends with a blank line, as a line of white space alone is: extend it to the next line of text\n');
    assert.equal(result.read('a.txt'), 'two\n\n');
  } finally { done(result); }
});

test('a replacement that ends with a line of white space fails, naming the edit and its block', () => {
  const second = replace('a.txt', 'two', 'TWO\n  ');
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), second)), { 'a.txt': 'one\ntwo\n' });
  try {
    assert.equal(result.status, 1);
    assert.match(result.stderr, /^step 1: a\.txt: edit 2 of the step: the replacement, the block at line \d+, is empty or begins or ends with a blank line/);
    assert.equal(result.read('a.txt'), 'one\ntwo\n');
  } finally { done(result); }
});

test('a CRLF file is matched with an LF block and keeps CRLF', () => {
  const result = run(plan(step(1, replace('a.txt', 'one\ntwo', 'ONE\nTWO\nTWO2'), append('a.txt', 'end'))), { 'a.txt': 'one\r\ntwo\r\nthree\r\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'ONE\r\nTWO\r\nTWO2\r\nthree\r\nend\r\n');
  } finally { done(result); }
});

test('a plan that holds a carriage return is refused', () => {
  const result = run(plan(step(1, create('a.txt', 'x'))).replaceAll('\n', '\r\n'));
  try {
    assert.equal(result.status, 1);
    assert.equal(result.stderr, 'PLAN.md holds a carriage return: a plan is LF-only.\n');
    assert.equal(result.has('a.txt'), false);
  } finally { done(result); }
});

test('a path that is absolute, holds .. or resolves outside the root is refused', () => {
  const absolute = join(tmpdir(), 'apply-plan-step-absolute.txt');
  for (const path of ['../outside.txt', 'a/../../outside.txt', absolute]) {
    const result = run(plan(step(1, create(path, 'x'))));
    try {
      assert.equal(result.status, 1, path);
      assert.match(result.stderr, new RegExp('^step 1: .*: the path '), path);
      assert.equal(existsSync(join(result.dir, '..', 'outside.txt')), false, path);
      assert.equal(existsSync(absolute), false, path);
    } finally { done(result); }
  }
});

test('a path through a link in the root to a folder outside it is refused, and one through a link to a folder in it is not', (t) => {
  const outside = mkdtempSync(join(tmpdir(), 'apply-plan-step-outside-'));
  const dir = mkdtempSync(join(tmpdir(), 'apply-plan-step-'));
  try {
    writeFileSync(join(outside, 'a.txt'), 'one\n');
    mkdirSync(join(dir, 'real'));
    try {
      // A junction needs no privilege on Windows; other platforms ignore the type and make a symbolic link.
      symlinkSync(outside, join(dir, 'out'), 'junction');
      symlinkSync(join(dir, 'real'), join(dir, 'in'), 'junction');
    } catch (error) {
      t.skip(`no link can be made here: ${error.message}`);
      return;
    }
    const apply = (edit) => {
      writeFileSync(join(dir, 'PLAN.md'), plan(step(1, edit)));
      return spawnSync(process.execPath, [script, '1'], { cwd: dir, encoding: 'utf8' });
    };
    for (const [path, edit] of [['out/new.txt', create('out/new.txt', 'x')], ['out/a.txt', replace('out/a.txt', 'one', 'ONE')]]) {
      const result = apply(edit);
      assert.equal(result.status, 1, path);
      assert.equal(result.stderr, `step 1: ${path}: the path resolves outside the root through a link\n`);
    }
    assert.deepEqual(readdirSync(outside), ['a.txt']);
    assert.equal(readFileSync(join(outside, 'a.txt'), 'utf8'), 'one\n');
    const inside = apply(create('in/new.txt', 'x'));
    assert.equal(inside.status, 0, inside.stderr);
    assert.equal(readFileSync(join(dir, 'real', 'new.txt'), 'utf8'), 'x\n');
  } finally {
    // rmSync removes a link without following it, so the folder outside is removed on its own.
    rmSync(dir, { recursive: true, force: true });
    rmSync(outside, { recursive: true, force: true });
  }
});

test('the step ends at the next heading outside a fence, and a heading-like line in a fence does not end it', () => {
  const inFence = create('h.md', '# Title\n### [ ] 2. Not a step\n## Not a section');
  const result = run(plan(step(1, inFence, create('after.txt', 'a')), step(2, create('two.txt', 'b'))));
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('h.md'), '# Title\n### [ ] 2. Not a step\n## Not a section\n');
    assert.equal(result.has('after.txt'), true);
    assert.equal(result.has('two.txt'), false);
  } finally { done(result); }
});

test('a step with no edit in these shapes exits 3', () => {
  const result = run(plan(step(1, '- Change: Write the thing by hand.\n')));
  try {
    assert.equal(result.status, 3);
    assert.match(result.stderr, /^step 1: the step holds no edit/);
  } finally { done(result); }
});

test('a line that opens an edit in a shape the plan format does not give fails, names the line and writes nothing', () => {
  const other = `- Change: In ${q}b.txt${q}, change:\n\n${block('one')}\n\n  to:\n\n${block('ONE')}\n`;
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\n', 'b.txt': 'one\n' });
  try {
    assert.equal(result.status, 1, 'an edit in another shape is skipped without a word');
    assert.match(result.stderr, /^step 1: line \d+ opens an edit in no shape the plan format gives: - Change: In `b\.txt`, change:\n$/);
    assert.equal(result.read('a.txt'), 'one\n');
    assert.equal(result.read('b.txt'), 'one\n');
  } finally { done(result); }
});

test('a line that ends with a colon before a fenced block but names no file to edit is no edit', () => {
  const command = `- Change: Run this command:\n\n${block('npm test')}\n`;
  const result = run(plan(step(1, create('a.txt', 'x'), command)));
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'x\n');
  } finally { done(result); }
});

test('a line that names a folder in backticks before a command block but asks for no edit is no edit, and the edits of the step apply', () => {
  const prose = [
    `- In ${q}src/${q}, run:\n\n${block('npm test')}\n`,
    `- In ${q}build/${q}, the output reads:\n\n${block('ok')}\n`,
    `- Run, in ${q}src/${q}:\n\n${block('npm test')}\n`,
    `- In ${q}project/${q}, run the template update:\n\n${block('pwsh -File update.ps1')}\n`,
    `- In ${q}src/${q}, run the add script:\n\n${block('npm run add')}\n`,
    `- In ${q}build/${q}, the output must not change:\n\n${block('ok')}\n`,
    `- The text in ${q}docs/a.md${q} now reads:\n\n${block('words')}\n`,
    `- Expected output in ${q}out.log${q}:\n\n${block('ok')}\n`,
  ];
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), ...prose, create('b.txt', 'x'))), { 'a.txt': 'one\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: replaced in a.txt\nstep 1: created b.txt\n');
    assert.equal(result.read('a.txt'), 'ONE\n');
    assert.equal(result.read('b.txt'), 'x\n');
  } finally { done(result); }
});

test('a line that opens an edit in another shape fails with its verb after the path or before its colon, with in in lower case, or after a name that ends in an extension', () => {
  const openers = [
    `In ${q}b.txt${q} change:`,
    `Then, in ${q}b.txt${q}, change:`,
    `Then, in ${q}b.txt${q}, put:`,
    `In ${q}b.txt${q}, after its first line, add:`,
    `In ${q}b.txt${q}, after its first line, insert this row:`,
    `In ${q}b.txt${q}, replace the line:`,
    `In ${q}b.txt${q}, put:`,
    `In ${q}b.txt${q}, the first line becomes:`,
    `Create ${q}c.txt${q}:`,
  ];
  for (const opener of openers) {
    const other = `- Change: ${opener}\n\n${block('one')}\n`;
    const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\n', 'b.txt': 'one\n' });
    try {
      assert.equal(result.status, 1, opener);
      assert.equal(result.stderr.replace(/^step 1: line \d+ /, 'step 1: line N '), `step 1: line N opens an edit in no shape the plan format gives: - Change: ${opener}\n`);
      assert.equal(result.read('a.txt'), 'one\n');
      assert.equal(result.read('b.txt'), 'one\n');
      assert.equal(result.has('c.txt'), false);
    } finally { done(result); }
  }
});

test('a line that opens an edit with its verb in lower case fails, names the line and writes nothing', () => {
  const openers = [
    `Then replace the whole of ${q}b.txt${q} with:`,
    `Then append to ${q}b.txt${q}:`,
    `Next, create ${q}c.txt${q} with:`,
    `create ${q}c.txt${q} with:`,
    `First edit the list; append to ${q}b.txt${q}:`,
    `Then move ${q}b.txt${q} to ${q}c.txt${q}, whose text becomes:`,
    `Finally delete ${q}b.txt${q}, which holds:`,
  ];
  for (const opener of openers) {
    const other = `- Change: ${opener}\n\n${block('two')}\n`;
    const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\n', 'b.txt': 'one\n' });
    try {
      assert.equal(result.status, 1, `an edit whose verb is in lower case is skipped without a word: ${opener}`);
      assert.equal(result.stderr.replace(/^step 1: line \d+ /, 'step 1: line N '), `step 1: line N opens an edit in no shape the plan format gives: - Change: ${opener}\n`);
      assert.equal(result.read('a.txt'), 'one\n');
      assert.equal(result.read('b.txt'), 'one\n');
      assert.equal(result.has('c.txt'), false);
    } finally { done(result); }
  }
});

test('a line whose lowercase verb follows other words asks for no edit, and the edits of the step apply', () => {
  const prose = [
    `- Run this command to create ${q}c.txt${q}:\n\n${block('npm run c')}\n`,
    `- The script that will append to ${q}b.txt${q} prints:\n\n${block('ok')}\n`,
    `- Then run the command that can move ${q}b.txt${q}:\n\n${block('npm run b')}\n`,
  ];
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), ...prose)), { 'a.txt': 'one\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'ONE\n');
  } finally { done(result); }
});

test('a line that opens an edit but names no file fails, names the line and writes nothing', () => {
  const openers = [
    'In the same file, replace:',
    'Then, in the same file, after its first line, add:',
    'Then in the same file, replace:',
    'And in the same file, replace:',
    'Also in this file, add:',
    'In that file, put:',
    'Replace:',
    'Then replace every:',
    'Append:',
  ];
  for (const opener of openers) {
    const other = `- Change: ${opener}\n\n${block('two')}\n\n  with:\n\n${block('TWO')}\n`;
    const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\ntwo\n' });
    try {
      assert.equal(result.status, 1, `an edit that names no file is skipped without a word: ${opener}`);
      assert.equal(result.stderr.replace(/^step 1: line \d+ /, 'step 1: line N '), `step 1: line N opens an edit in no shape the plan format gives: - Change: ${opener}\n`);
      assert.equal(result.read('a.txt'), 'one\ntwo\n');
    } finally { done(result); }
  }
});

test('a line that opens an edit by a place in the file fails, names the line and writes nothing', () => {
  const openers = [
    'Then, in the same paragraph, replace:',
    'In the same section, after its first line, add:',
    'After that line, insert:',
    'At the end of the file, add this line:',
    'Below the table, then append:',
    'In this list replace every:',
    'Below it, add:',
  ];
  for (const opener of openers) {
    const other = `- Change: ${opener}\n\n${block('two')}\n`;
    const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\ntwo\n' });
    try {
      assert.equal(result.status, 1, `an edit that names a place alone is skipped without a word: ${opener}`);
      assert.equal(result.stderr.replace(/^step 1: line \d+ /, 'step 1: line N '), `step 1: line N opens an edit in no shape the plan format gives: - Change: ${opener}\n`);
      assert.equal(result.read('a.txt'), 'one\ntwo\n');
    } finally { done(result); }
  }
});

test('a line with: before a fenced block that belongs to no edit fails, whatever words come before it', () => {
  const other = `- Swap the second line of it:\n\n${block('two')}\n\n  with:\n\n${block('TWO')}\n`;
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), other)), { 'a.txt': 'one\ntwo\n' });
  try {
    assert.equal(result.status, 1, 'an edit in words the script does not know is skipped without a word');
    assert.match(result.stderr, /^step 1: line \d+ gives a replacement for no edit: the line that opens it is in no shape the plan format gives\n$/);
    assert.equal(result.read('a.txt'), 'one\ntwo\n');
  } finally { done(result); }
});

test('a line that names a place in the file but asks for no edit is no edit', () => {
  const prose = [
    `- In the same step, the output must not change:\n\n${block('ok')}\n`,
    `- In the terminal, add the remote:\n\n${block('git remote add')}\n`,
    `- At the end of the run, the script prints:\n\n${block('ok')}\n`,
    `- On the command line, add the remote:\n\n${block('git remote add')}\n`,
    `- In this section, run the add script:\n\n${block('npm run add')}\n`,
  ];
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), ...prose)), { 'a.txt': 'one\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'ONE\n');
  } finally { done(result); }
});

test('a line that asks for a move or a delete in another form fails, although no fenced block follows it', () => {
  for (const opener of [`Delete ${q}b.txt${q} and ${q}c.txt${q}:`, `Then delete ${q}b.txt${q}:`, `Also move ${q}b.txt${q} to ${q}c.txt${q}:`, `Finally delete ${q}b.txt${q}:`, `Next, move ${q}b.txt${q} to ${q}c.txt${q}:`, `First edit the list; delete ${q}b.txt${q}:`]) {
    const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), `- Change: ${opener}\n`)), { 'a.txt': 'one\n', 'b.txt': 'one\n' });
    try {
      assert.equal(result.status, 1, `a move or delete in another form is skipped without a word: ${opener}`);
      assert.equal(result.stderr.replace(/^step 1: line \d+ /, 'step 1: line N '), `step 1: line N opens an edit in no shape the plan format gives: - Change: ${opener}\n`);
      assert.equal(result.read('a.txt'), 'one\n');
      assert.equal(result.has('b.txt'), true);
    } finally { done(result); }
  }
});

test('a script moved onto a path the step deleted keeps its executable bit', { skip: process.platform === 'win32' && 'Windows has no executable bit' }, () => {
  const result = run(plan(step(1, remove('tools/run.sh'), move('run.sh', 'tools/run.sh'))), { 'run.sh': 'exit 0\n', 'tools/run.sh': 'exit 1\n' }, ['1', '--check']);
  try {
    chmodSync(join(result.dir, 'run.sh'), 0o755);
    const applied = spawnSync(process.execPath, [script, '1'], { cwd: result.dir, encoding: 'utf8' });
    assert.equal(applied.status, 0, applied.stderr);
    assert.equal(statSync(join(result.dir, 'tools/run.sh')).mode & 0o100, 0o100);
    assert.equal(result.read('tools/run.sh'), 'exit 0\n');
  } finally { done(result); }
});

test('a line that speaks of a file without naming it but asks for no edit is no edit', () => {
  const prose = [
    `- The text in the same file now reads:\n\n${block('words')}\n`,
    `- Run the script that adds the rows and replaces:\n\n${block('npm run rows')}\n`,
  ];
  const result = run(plan(step(1, replace('a.txt', 'one', 'ONE'), ...prose)), { 'a.txt': 'one\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.txt'), 'ONE\n');
  } finally { done(result); }
});

test('Move takes a file to a new folder byte for byte, and later edits of the step reach it there', () => {
  const bytes = Buffer.from([0x00, 0xff, 0x0d, 0x0a, 0x80]);
  const result = run(plan(step(1, move('data.bin', 'fixtures/data.bin'), move('a.txt', 'sub/b.txt'), replace('sub/b.txt', 'one', 'ONE'))), { 'data.bin': bytes, 'a.txt': 'one\r\ntwo\r\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: moved data.bin to fixtures/data.bin\nstep 1: moved a.txt to sub/b.txt\nstep 1: replaced in sub/b.txt\n');
    assert.deepEqual(readFileSync(join(result.dir, 'fixtures/data.bin')), bytes);
    assert.equal(result.read('sub/b.txt'), 'ONE\r\ntwo\r\n');
    assert.equal(result.has('data.bin'), false);
    assert.equal(result.has('a.txt'), false);
  } finally { done(result); }
});

test('a moved script keeps its executable bit', { skip: process.platform === 'win32' && 'Windows has no executable bit' }, () => {
  const result = run(plan(step(1, move('run.sh', 'tools/run.sh'))), { 'run.sh': 'exit 0\n' }, ['1', '--check']);
  try {
    chmodSync(join(result.dir, 'run.sh'), 0o755);
    const applied = spawnSync(process.execPath, [script, '1'], { cwd: result.dir, encoding: 'utf8' });
    assert.equal(applied.status, 0, applied.stderr);
    assert.equal(statSync(join(result.dir, 'tools/run.sh')).mode & 0o100, 0o100);
  } finally { done(result); }
});

test('Delete removes a file, and Create may write that path again in the same step', () => {
  const result = run(plan(step(1, remove('a.txt'), remove('b.txt'), create('b.txt', 'new'))), { 'a.txt': 'one\n', 'b.txt': 'old\n' });
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.stdout, 'step 1: deleted a.txt\nstep 1: deleted b.txt\nstep 1: created b.txt\n');
    assert.equal(result.has('a.txt'), false);
    assert.equal(result.read('b.txt'), 'new\n');
  } finally { done(result); }
});

test('a move or a delete that can not apply fails and changes nothing', () => {
  const cases = [
    [[move('gone.txt', 'b.txt')], 'step 1: gone.txt: the file does not exist\n'],
    [[remove('gone.txt')], 'step 1: gone.txt: the file does not exist\n'],
    [[remove('a.txt'), remove('a.txt')], 'step 1: a.txt: the file does not exist\n'],
    [[move('a.txt', 'c.txt')], 'step 1: a.txt: the file c.txt exists\n'],
    [[move('a.txt', '../out.txt')], 'step 1: a.txt: ../out.txt: the path holds a .. segment\n'],
    [[remove('../a.txt')], 'step 1: ../a.txt: the path holds a .. segment\n'],
    [[remove('c.txt'), move('gone.txt', 'b.txt')], 'step 1: gone.txt: the file does not exist\n'],
  ];
  for (const [edits, message] of cases) {
    const result = run(plan(step(1, ...edits)), { 'a.txt': 'one\n', 'c.txt': 'three\n' });
    try {
      assert.equal(result.status, 1, message);
      assert.equal(result.stderr, message);
      assert.equal(result.stdout, '');
      assert.deepEqual(readdirSync(result.dir).sort(), ['PLAN.md', 'a.txt', 'c.txt']);
    } finally { done(result); }
  }
});

test('a move or a delete before a fenced block fails, since it takes none', () => {
  for (const [edit, name] of [[move('a.txt', 'b.txt'), 'move'], [remove('a.txt'), 'delete']]) {
    const result = run(plan(step(1, `${edit}\n${block('git status')}\n`)), { 'a.txt': 'one\n' });
    try {
      assert.equal(result.status, 1);
      assert.match(result.stderr, new RegExp(`^step 1: a\\.txt: line \\d+ opens a ${name}, which takes no fenced block\\n$`));
      assert.equal(result.read('a.txt'), 'one\n');
    } finally { done(result); }
  }
});

test('a move or a delete of a link fails', (t) => {
  const result = run(plan(step(1, remove('link.txt'))), { 'a.txt': 'one\n' }, ['1', '--check']);
  try {
    try { symlinkSync(join(result.dir, 'a.txt'), join(result.dir, 'link.txt')); } catch (error) {
      if (error.code === 'EPERM') { t.skip('this session may not create a symbolic link'); return; }
      throw error;
    }
    const applied = spawnSync(process.execPath, [script, '1'], { cwd: result.dir, encoding: 'utf8' });
    assert.equal(applied.status, 1);
    assert.equal(applied.stderr, "step 1: link.txt: the path is a link, which a delete doesn't take\n");
    assert.equal(result.read('a.txt'), 'one\n');
  } finally { done(result); }
});

test('--check writes nothing and prints what each edit would do', () => {
  const edits = [replace('a.txt', 'one', 'ONE'), replace('a.txt', 'two', 'TWO', 'replace every:'), create('b.txt', 'x'), whole('c.txt', 'new'), append('a.txt', 'three'), move('d.txt', 'e.txt'), remove('f.txt')];
  const files = { 'a.txt': 'one\ntwo\ntwo\n', 'c.txt': 'old\n', 'd.txt': 'd\n', 'f.txt': 'f\n' };
  const result = run(plan(step(1, ...edits)), files, ['1', '--check']);
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.deepEqual(result.stdout.trimEnd().split('\n'), [
      'step 1: would replace in a.txt',
      'step 1: would replace 2 in a.txt',
      'step 1: would create b.txt',
      'step 1: would replace the whole of c.txt',
      'step 1: would append to a.txt',
      'step 1: would move d.txt to e.txt',
      'step 1: would delete f.txt',
    ], '--check names an edit as made though it writes nothing');
    assert.equal(result.read('a.txt'), files['a.txt']);
    assert.equal(result.read('c.txt'), files['c.txt']);
    assert.equal(result.read('d.txt'), files['d.txt']);
    assert.equal(result.read('f.txt'), files['f.txt']);
    assert.equal(result.has('b.txt'), false);
    assert.equal(result.has('e.txt'), false);
  } finally { done(result); }
});

test('a missing step number exits 2, and a step the plan does not have exits 1', () => {
  const missing = run(plan(step(1, create('a.txt', 'x'))), {}, []);
  try {
    assert.equal(missing.status, 2);
    assert.match(missing.stderr, /^Usage: /);
  } finally { done(missing); }
  const unknown = run(plan(step(1, create('a.txt', 'x'))), {}, ['7']);
  try {
    assert.equal(unknown.status, 1);
    assert.match(unknown.stderr, /^step 7: PLAN\.md: the plan has no such step\n$/);
  } finally { done(unknown); }
});

test('a text to find that holds a Markdown link and an image matches them literally', () => {
  const line = 'See [the page](docs/page.md) and ![the mark](mark.png).';
  const result = run(plan(step(1, replace('a.md', `one\n${line}`, 'one'))), { 'a.md': `one\n${line}\ntwo\n` }, ['1']);
  try {
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('a.md'), 'one\ntwo\n');
  } finally { done(result); }
});
