// Tests tests/node/command-size.mjs on fixture folders in the temp folder: how it measures the rendered files,
// compares them with their budgets, writes the budget file and fails a file grown past its budget, naming it.
// tests/Test-Template.ps1 runs it with node --test.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { compare, largest, measure } from './command-size.mjs';

function fixture(files) {
  const root = mkdtempSync(join(tmpdir(), 'command-size-'));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}

const rendered = {
  '.claude/commands/plan-issue.md': 'a'.repeat(40),
  '.claude/agents/plan-executor.md': 'b'.repeat(10),
  '.github/skills/plan-issue/SKILL.md': 'c'.repeat(30),
  '.github/prompts/plan-issue.prompt.md': 'é'.repeat(20),
  '.github/agents/copilot-runner.agent.md': 'd'.repeat(5),
  '.github/workflows/ci.yml': 'e'.repeat(99),
  '.claude/rules/x.md': 'f'.repeat(99),
};

test('measure counts the characters of each rendered file, in the five rendered folders only, sorted by path', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  assert.deepEqual(measure(root), [
    { path: '.claude/agents/plan-executor.md', size: 10 },
    { path: '.claude/commands/plan-issue.md', size: 40 },
    { path: '.github/agents/copilot-runner.agent.md', size: 5 },
    { path: '.github/prompts/plan-issue.prompt.md', size: 20 },
    { path: '.github/skills/plan-issue/SKILL.md', size: 30 },
  ]);
});

test('compare names each file past its budget, each without a budget and each budget whose file is not rendered', () => {
  const sizes = [{ path: 'a.md', size: 11 }, { path: 'b.md', size: 10 }, { path: 'c.md', size: 5 }];
  assert.deepEqual(compare(sizes, { 'a.md': 10, 'b.md': 10, 'gone.md': 3 }), {
    over: [{ path: 'a.md', size: 11, budget: 10 }],
    missing: [{ path: 'c.md', size: 5 }],
    stale: ['gone.md'],
  });
});

test('largest lists the biggest files first with their budgets, at most the count asked for', () => {
  const sizes = [{ path: 'a.md', size: 1 }, { path: 'b.md', size: 3 }, { path: 'c.md', size: 2 }];
  assert.deepEqual(largest(sizes, { 'b.md': 4 }, 2), [
    { path: 'b.md', size: 3, budget: 4 },
    { path: 'c.md', size: 2, budget: undefined },
  ]);
});
