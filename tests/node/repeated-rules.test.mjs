// Tests tools/repeated-rules.mjs: its parts on sample texts, and its main with a stand-in gh, so no network call is
// made. tests/Test-Template.ps1 runs it: node --test tests/node/repeated-rules.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as rules from '../../tools/repeated-rules.mjs';

const { normalize, ruleLines, ruleWords, similarity, stem } = rules;

test('ruleLines keeps the lines that state a rule, without their markers', () => {
  const text = [
    '---',
    'applyTo: "**/*.ts" and more words here',
    '---',
    '# A heading with five words in it',
    '',
    '- Run the formatter before every commit, please.',
    '> 1. Name each test after the behaviour.',
    '| a table row | with many words in it |',
    '<!-- a comment with many words in it -->',
    '```',
    'npm run format and other words here',
    '```',
    'Too short a rule.',
  ].join('\r\n');
  assert.deepEqual(ruleLines(text), ['Run the formatter before every commit, please.', 'Name each test after the behaviour.']);
});

test('normalize lowercases and collapses whitespace', () => {
  assert.equal(normalize('  Run  the\tFormatter '), 'run the formatter');
});

test('stem drops an ending, then a final e, then a doubled consonant, keeping three letters', () => {
  assert.deepEqual(['committed', 'commits', 'changes', 'change', 'running', 'diffs', 'uses', 'fixes'].map(stem), ['commit', 'commit', 'chang', 'chang', 'run', 'dif', 'use', 'fix']);
});

test('ruleWords stems plain words, keeps file names whole and leaves out short and stop words', () => {
  assert.deepEqual([...ruleWords('Never commit PLAN.md to the repo, as it holds notes.')].sort(), ['commit', 'hold', 'never', 'not', 'plan.md', 'repo']);
});

test('similarity is the share of words both sets hold, and 0 for two empty sets', () => {
  assert.equal(similarity(new Set(['a1b2', 'c3d4']), new Set(['a1b2', 'e5f6'])), 1 / 3);
  assert.equal(similarity(new Set(), new Set()), 0);
});

// A stand-in for the template's own files, which main and readRepository take in place of templateFiles().
const files = new Map([
  ['AGENTS.md', { source: 'template/AGENTS.md.jinja', text: '# Agents\n\nRun the tests before you push a branch to the remote.\n' }],
  [rules.GENERAL_RULES, { source: 'template/.github/instructions/project-template.instructions.md.jinja', text: 'Plan each change before you write code, and verify every step.\n' }],
  ['.claude/rules/csharp.md', { source: 'template/.claude/rules/csharp.md', text: '# C#\n' }],
]);

test('templateFiles reads the template folder by the path each file renders to', () => {
  const real = rules.templateFiles();
  assert.equal(real.get('AGENTS.md').source, 'template/AGENTS.md.jinja');
  assert.equal(real.get(rules.GENERAL_RULES).source, 'template/.github/instructions/project-template.instructions.md.jinja');
  assert.equal(real.get('.claude/rules/csharp.md').source, 'template/.claude/rules/csharp.md');
  assert.ok(real.get('AGENTS.md').text.length > 0);
});

test('targetOf points a rule file at its instructions file, and AGENTS.md at the general rules', () => {
  assert.equal(rules.targetOf('AGENTS.md'), rules.GENERAL_RULES);
  assert.equal(rules.targetOf('.claude/rules/style.md'), '.github/instructions/style.instructions.md');
  assert.equal(rules.targetOf('.github/instructions/style.instructions.md'), '.github/instructions/style.instructions.md');
  assert.equal(rules.targetOf('.github/instructions/style.md'), '.github/instructions/style.instructions.md');
});

test('inTemplate is true for a line the template already states, in other words too', () => {
  const known = rules.templateRules(files);
  assert.equal(rules.inTemplate(ruleWords('Always run the tests before you push the branch.'), known), true);
  assert.equal(rules.inTemplate(ruleWords('Name each test after the behaviour it checks.'), known), false);
});

// The seeded rule: two repositories state it in different words.
const FORMAT_ALPHA = 'Run the formatter before every commit, so the diff holds no whitespace noise.';
const FORMAT_BETA = 'Before each commit, run the formatter so diffs carry no whitespace changes.';
const NAMING = 'Name each test after the behaviour it checks, never after the method it calls.';
const line = (repo, path, text) => ({ repo, path, text, key: rules.lineKey(repo, path, text) });

test('addedLines gives the rule lines the new text adds, each once', () => {
  const before = '# Agents\n\n- Keep each pull request to one issue and one plan.\n';
  const after = `${before}- ${FORMAT_ALPHA}\n- keep each  pull request to one issue and one plan.\n- ${FORMAT_ALPHA}\n`;
  assert.deepEqual(rules.addedLines(before, after), [FORMAT_ALPHA]);
  assert.deepEqual(rules.addedLines('', `${NAMING}\n`), [NAMING]);
});

test('lineKey is 16 hex digits that differ by repository and path, and not by case or spacing', () => {
  const key = rules.lineKey('Org/alpha', 'AGENTS.md', FORMAT_ALPHA);
  assert.match(key, /^[0-9a-f]{16}$/);
  assert.equal(rules.lineKey('org/ALPHA', 'AGENTS.md', ` ${FORMAT_ALPHA.toUpperCase()} `), key);
  assert.notEqual(rules.lineKey('Org/beta', 'AGENTS.md', FORMAT_ALPHA), key);
  assert.notEqual(rules.lineKey('Org/alpha', '.claude/rules/a.md', FORMAT_ALPHA), key);
});

test('groupRules joins one rule in different words across two repositories, and drops a rule of one repository', () => {
  const groups = rules.groupRules([
    line('Org/alpha', 'AGENTS.md', FORMAT_ALPHA),
    line('Org/alpha', 'AGENTS.md', NAMING),
    line('Org/beta', '.claude/rules/style.md', FORMAT_BETA),
  ]);
  assert.deepEqual(groups.map((group) => group.map((item) => item.text)), [[FORMAT_ALPHA, FORMAT_BETA]]);
  assert.deepEqual(rules.groupRules([line('Org/alpha', 'AGENTS.md', FORMAT_ALPHA), line('Org/alpha', '.claude/rules/a.md', FORMAT_BETA)]), []);
});

test('lines exactly at RULE_THRESHOLD state one rule, and lines just under it do not', () => {
  const joined = (a, b) => rules.groupRules([line('Org/alpha', 'AGENTS.md', a), line('Org/beta', 'AGENTS.md', b)]).length;
  assert.equal(joined('alpha bravo charlie delta echo foxtrot golf', 'alpha bravo charlie delta hotel india juliet'), 1);
  assert.equal(joined('alpha bravo charlie delta echo foxtrot golf', 'alpha bravo charlie hotel india juliet kilo'), 0);
});

test('proposalOf names both public repositories, the template file and each line, with a marker of their keys', () => {
  const group = [line('Org/alpha', 'AGENTS.md', FORMAT_ALPHA), line('Org/beta', '.claude/rules/style.md', FORMAT_BETA)];
  const proposal = rules.proposalOf(group, files, new Set());
  assert.equal(proposal.title, 'project-template.instructions.md: propose a rule 2 repositories added locally (formatter, commit, diff, holds, whitespace, noise)');
  assert.ok(proposal.body.includes('- **Template file:** `template/.github/instructions/project-template.instructions.md.jinja`'), proposal.body);
  assert.ok(proposal.body.includes('- **Repositories:** `Org/alpha`, `Org/beta`\n'), proposal.body);
  assert.ok(proposal.body.includes(`- \`Org/beta\`, \`.claude/rules/style.md\`: ${FORMAT_BETA}`), proposal.body);
  assert.deepEqual(rules.markerKeys(proposal.body), proposal.keys);
  assert.deepEqual(proposal.keys, group.map((item) => item.key));
});

test('proposalOf counts a private repository without naming or quoting it', () => {
  const group = [line('Org/alpha', 'AGENTS.md', FORMAT_ALPHA), line('Org/beta', '.claude/rules/style.md', FORMAT_BETA)];
  const proposal = rules.proposalOf(group, files, new Set(['org/beta']));
  const text = `${proposal.title}\n${proposal.body}`;
  assert.ok(proposal.body.includes('- **Repositories:** `Org/alpha`, and 1 private repository, not named here'), proposal.body);
  assert.ok(!/beta|carry|style\.md/i.test(text), text);
  const hidden = rules.proposalOf(group, files, new Set(['org/alpha', 'org/beta']));
  assert.equal(hidden.title, 'project-template.instructions.md: propose a rule 2 repositories added locally');
  assert.ok(hidden.body.includes('- **Repositories:** 2 private repositories, not named here'), hidden.body);
  assert.ok(!/alpha|beta|formatter/i.test(`${hidden.title}\n${hidden.body}`), hidden.body);
});

test('proposalOf names a new template file when the rule files that state it point to one the template lacks', () => {
  const group = [line('Org/alpha', '.claude/rules/style.md', FORMAT_ALPHA), line('Org/beta', '.github/instructions/style.instructions.md', FORMAT_BETA)];
  const proposal = rules.proposalOf(group, files, new Set());
  assert.ok(proposal.title.startsWith('style.instructions.md: '), proposal.title);
  assert.ok(proposal.body.includes('`template/.github/instructions/style.instructions.md`, a new file, with a `template/.claude/rules/style.md` that points to it'), proposal.body);
});
