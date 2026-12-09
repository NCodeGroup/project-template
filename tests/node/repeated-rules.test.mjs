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
