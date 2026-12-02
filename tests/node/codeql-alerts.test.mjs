// Tests tests/node/codeql-alerts.mjs, which .github/workflows/test-template.yml's `workflows` job runs on the SARIF file
// CodeQL writes for a rendered project: a result passes only when a row of ADR-0077's table accepts its rule and file.
// tests/Test-CodeQLAlerts.ps1 runs it: node --test tests/node/codeql-alerts.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { findUnaccepted, main } from './codeql-alerts.mjs';

const script = fileURLToPath(new URL('./codeql-alerts.mjs', import.meta.url));
const header = '| Rule | Workflow | Reason |\n| --- | --- | --- |\n| — | — | None accepted. |\n';

const result = (ruleId = 'actions/untrusted-checkout/high', uri = '.github/workflows/publish-image.yml') => ({
  ruleId,
  message: { text: 'Checkout of untrusted code.' },
  locations: [{ physicalLocation: { artifactLocation: { uri }, region: { startLine: 12 } } }],
});
const sarif = (...results) => ({ runs: [{ results }] });

function fixture(files) {
  const dir = mkdtempSync(join(tmpdir(), 'codeql-alerts-'));
  const paths = {};
  for (const [name, content] of Object.entries(files)) {
    paths[name] = join(dir, name);
    writeFileSync(paths[name], content);
  }
  return { dir, paths };
}

test('a SARIF with no results has nothing unaccepted', () => {
  assert.deepEqual(findUnaccepted(sarif(), header), []);
  assert.deepEqual(findUnaccepted({ runs: [{}] }, header), []);
});

test('a result no row accepts is listed with its rule, file, line and message', () => {
  assert.deepEqual(findUnaccepted(sarif(result()), header), [
    { rule: 'actions/untrusted-checkout/high', file: '.github/workflows/publish-image.yml', line: 12, message: 'Checkout of untrusted code.' },
  ]);
});

test('a row for the rule and the file accepts the result', () => {
  const adr = `${header}| \`actions/untrusted-checkout/high\` | \`.github/workflows/publish-image.yml\` | The checkout is the tagged commit. |\n`;
  assert.deepEqual(findUnaccepted(sarif(result()), adr), []);
});

test('a row for the same rule on another file does not accept the result', () => {
  const adr = `${header}| \`actions/untrusted-checkout/high\` | \`.github/workflows/other.yml\` | Reason. |\n`;
  assert.equal(findUnaccepted(sarif(result()), adr).length, 1);
});

test('a row without a reason does not accept the result', () => {
  const adr = `${header}| \`actions/untrusted-checkout/high\` | \`.github/workflows/publish-image.yml\` |  |\n`;
  assert.equal(findUnaccepted(sarif(result()), adr).length, 1);
});

test('main returns 0 for accepted results and 1 for an unaccepted one', () => {
  const adr = `${header}| \`actions/untrusted-checkout/high\` | \`.github/workflows/publish-image.yml\` | Reason. |\n`;
  const { dir, paths } = fixture({ 'ok.sarif': JSON.stringify(sarif(result())), 'bad.sarif': JSON.stringify(sarif(result('actions/other/high'))), 'adr.md': adr });
  try {
    assert.equal(main([paths['ok.sarif'], paths['adr.md']]), 0);
    assert.equal(main([paths['bad.sarif'], paths['adr.md']]), 1);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('main exits 2 for a SARIF with an empty runs array', () => {
  const { dir, paths } = fixture({ 'none.sarif': JSON.stringify({ runs: [] }), 'adr.md': header });
  try {
    assert.equal(main([paths['none.sarif'], paths['adr.md']]), 2);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('main exits 2 for a SARIF without runs', () => {
  const { dir, paths } = fixture({ 'empty.sarif': '{}', 'adr.md': header });
  try {
    assert.equal(main([paths['empty.sarif'], paths['adr.md']]), 2);
    assert.throws(() => execFileSync(process.execPath, [script, paths['empty.sarif'], paths['adr.md']], { stdio: 'pipe' }), (error) => error.status === 2);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
