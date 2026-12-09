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
