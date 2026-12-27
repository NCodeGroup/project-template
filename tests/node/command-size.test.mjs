// Tests tests/node/command-size.mjs on fixture folders in the temp folder: how it measures the rendered files,
// compares them with their budgets, writes the budget file and fails a file grown past its budget, naming it.
// tests/Test-Template.ps1 runs it with node --test.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import {
  compare,
  largest,
  main,
  measure,
  pastReadLimit,
  readBudgets,
} from './command-size.mjs';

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

function run(argv) {
  const lines = [];
  const code = main(argv, { log: (line) => lines.push(line) });
  return { code, out: lines.join('\n') };
}

test('write adds a budget at each new file\'s size, drops a stale one and keeps an existing budget', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  writeFileSync(budgets, JSON.stringify({ budgets: { '.claude/commands/plan-issue.md': 45, 'gone.md': 1 } }));
  const { code, out } = run(['write', '--root', root, '--budgets', budgets]);
  assert.equal(code, 0, out);
  assert.match(out, /Dropped the budget for gone\.md/);
  assert.deepEqual(readBudgets(budgets), {
    '.claude/agents/plan-executor.md': 10,
    '.claude/commands/plan-issue.md': 45,
    '.github/agents/copilot-runner.agent.md': 5,
    '.github/prompts/plan-issue.prompt.md': 20,
    '.github/skills/plan-issue/SKILL.md': 30,
  });
  assert.ok(readFileSync(budgets, 'utf8').endsWith('}\n'));
});

test('raise raises each budget a file has grown past to its size, keeps a larger budget, adds new files and drops stale ones', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  const kept = { '.claude/commands/plan-issue.md': 35, '.github/skills/plan-issue/SKILL.md': 50, 'gone.md': 1 };
  writeFileSync(budgets, JSON.stringify({ budgets: kept }));
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  assert.equal(readBudgets(budgets)['.claude/commands/plan-issue.md'], 35);
  const { code, out } = run(['raise', '--root', root, '--budgets', budgets]);
  assert.equal(code, 0, out);
  assert.match(out, /Raised the budget of \.claude\/commands\/plan-issue\.md from 35 to 40/);
  assert.deepEqual(readBudgets(budgets), {
    '.claude/agents/plan-executor.md': 10,
    '.claude/commands/plan-issue.md': 40,
    '.github/agents/copilot-runner.agent.md': 5,
    '.github/prompts/plan-issue.prompt.md': 20,
    '.github/skills/plan-issue/SKILL.md': 50,
  });
  assert.equal(run(['check', '--root', root, '--budgets', budgets]).code, 0);
});

test('check passes within every budget and reports the largest files', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 0, out);
  assert.match(out, /PASS 5 rendered files within their budgets/);
  assert.match(out, /The ten largest rendered files \(characters \/ budget\):\n {2}40 \/ 40 {2}\.claude\/commands\/plan-issue\.md/);
});

test('check fails on a command grown one character past its budget, naming the file, its size and its budget', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  writeFileSync(join(root, '.claude/commands/plan-issue.md'), 'a'.repeat(41));
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL \.claude\/commands\/plan-issue\.md: 41 characters, past its budget of 40/);
  assert.match(out, /raise its budget in .+ and say why under the plan's Decisions/);
});

test('check fails on a new file without a budget, a stale budget and a budget file it cannot read', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  writeFileSync(budgets, JSON.stringify({ budgets: { '.claude/commands/plan-issue.md': 40, 'gone.md': 1 } }));
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL \.claude\/agents\/plan-executor\.md: 10 characters, and no budget/);
  assert.match(out, /FAIL gone\.md: has a budget, but no such rendered file/);
  const missing = run(['check', '--root', root, '--budgets', join(root, 'none.json')]);
  assert.equal(missing.code, 1, missing.out);
  assert.match(missing.out, /none\.json: can't read the budgets/);
  writeFileSync(budgets, JSON.stringify({ budgets: { '.claude/commands/plan-issue.md': '40' } }));
  assert.match(run(['check', '--root', root, '--budgets', budgets]).out, /isn't a whole number/);
});

test('main prints its usage and exits 2 without a command, with an unknown one or with an unknown option', () => {
  assert.equal(run([]).code, 2);
  const unknown = run(['frob']);
  assert.equal(unknown.code, 2);
  assert.match(unknown.out, /^Usage: node tests\/node\/command-size\.mjs check\|write/);
  assert.equal(run(['check', '--nope', 'x']).code, 2);
  assert.equal(run(['check', '--root']).code, 2);
});

test('write leaves a budget file it cannot read unchanged and says nothing was written', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  for (const text of ['{ not json', JSON.stringify({ budgets: { '.claude/commands/plan-issue.md': 1.5 } })]) {
    writeFileSync(budgets, text);
    const { code, out } = run(['write', '--root', root, '--budgets', budgets]);
    assert.equal(code, 1, out);
    assert.match(out, /can't read the budgets, so nothing was written/);
    assert.equal(readFileSync(budgets, 'utf8'), text);
  }
});

test('readBudgets throws on a budget file without a "budgets" object', (t) => {
  const root = mkdtempSync(join(tmpdir(), 'command-size-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  for (const text of ['{}', '{ "budgets": null }', '{ "budgets": [] }']) {
    writeFileSync(budgets, text);
    assert.throws(() => readBudgets(budgets), /it has no "budgets" object/);
  }
});

test('check fails when its root holds no rendered file, rather than passing with nothing measured', (t) => {
  const root = fixture({ 'README.md': 'x' });
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL .+: no rendered command, prompt, skill or agent under it/);
  assert.doesNotMatch(out, /PASS/);
});

test('check fails when the budget file\'s comment is not the one write writes, and write restores it', (t) => {
  const root = fixture(rendered);
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  const kept = JSON.parse(readFileSync(budgets, 'utf8'));
  writeFileSync(budgets, JSON.stringify({ ...kept, comment: 'Edited by hand.' }));
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL .+budgets\.json: its comment isn't the one node tests\/node\/command-size\.mjs write writes/);
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  assert.equal(run(['check', '--root', root, '--budgets', budgets]).code, 0);
});

test('pastReadLimit counts the UTF-8 bytes of each file in a skill\'s folder, its SKILL.md and its parts, with or without a references folder', (t) => {
  const root = fixture({
    '.github/skills/split/SKILL.md': 'a'.repeat(16000),
    '.github/skills/split/references/part.md': 'é'.repeat(8001),
    '.github/skills/whole/SKILL.md': 'b'.repeat(20000),
  });
  t.after(() => rmSync(root, { recursive: true, force: true }));
  assert.deepEqual(pastReadLimit(root), [
    { path: '.github/skills/split/references/part.md', bytes: 16002 },
    { path: '.github/skills/whole/SKILL.md', bytes: 20000 },
  ]);
  assert.deepEqual(
    measure(root).filter(({ path }) => path.includes('/split/')),
    [
      { path: '.github/skills/split/SKILL.md', size: 16000 },
      { path: '.github/skills/split/references/part.md', size: 8001 },
    ],
  );
});

test('check fails on a skill\'s file past the read limit within its budget, naming it, whether or not the skill is split', (t) => {
  const root = fixture({
    '.github/skills/split/SKILL.md': 'a'.repeat(100),
    '.github/skills/split/references/part.md': 'é'.repeat(8001),
    '.github/skills/whole/SKILL.md': 'b'.repeat(20000),
  });
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL \.github\/skills\/split\/references\/part\.md: 16002 bytes, past the read limit of 16000 bytes/);
  assert.match(out, /FAIL \.github\/skills\/whole\/SKILL\.md: 20000 bytes, past the read limit of 16000 bytes/);
  assert.match(out, /cut a part past the limit into numbered parts/);
  writeFileSync(join(root, '.github/skills/split/references/part.md'), 'é'.repeat(8000));
  writeFileSync(join(root, '.github/skills/whole/SKILL.md'), 'b'.repeat(16000));
  assert.equal(run(['check', '--root', root, '--budgets', budgets]).code, 0);
});

test('check fails on a skill, a Claude Code command or a part of one a byte past the read limit, with no exemption, and holds every other rendered file to its budget alone', (t) => {
  const root = fixture({
    '.github/skills/whole/SKILL.md': 'a'.repeat(16001),
    '.claude/commands/whole.md': 'a'.repeat(16001),
    '.claude/command-parts/whole/part.md': 'a'.repeat(16001),
    '.claude/agents/whole.md': 'a'.repeat(20000),
    '.github/prompts/whole.prompt.md': 'a'.repeat(20000),
    '.github/agents/whole.agent.md': 'a'.repeat(20000),
  });
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const budgets = join(root, 'budgets.json');
  assert.equal(run(['write', '--root', root, '--budgets', budgets]).code, 0);
  const { code, out } = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(code, 1, out);
  assert.match(out, /FAIL \.github\/skills\/whole\/SKILL\.md: 16001 bytes, past the read limit of 16000 bytes for a skill's or a command's files/);
  assert.match(out, /FAIL \.claude\/commands\/whole\.md: 16001 bytes, past the read limit/);
  assert.match(out, /FAIL \.claude\/command-parts\/whole\/part\.md: 16001 bytes, past the read limit/);
  assert.doesNotMatch(out, /FAIL \.(claude\/agents|github\/prompts|github\/agents)\//);
  for (const file of ['.github/skills/whole/SKILL.md', '.claude/commands/whole.md', '.claude/command-parts/whole/part.md']) {
    writeFileSync(join(root, file), 'a'.repeat(16000));
  }
  const within = run(['check', '--root', root, '--budgets', budgets]);
  assert.equal(within.code, 0, within.out);
});
