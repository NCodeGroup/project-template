// Keeps each rendered command, prompt, skill and agent within its size budget, as ADR-0902 decision 12 says. A file's
// size is its character count, as a JavaScript string's length counts it; its budget is kept in one file,
// tests/command-size-budgets.json, and check fails on a file past its budget, one with no budget, and a budget for a
// file that isn't rendered, and reports the ten largest files.
//   node tests/node/command-size.mjs check [--root <folder>] [--budgets <file>]
//   node tests/node/command-size.mjs write [--root <folder>] [--budgets <file>]
// <folder> defaults to template/, the copies tools/Update-Template.ps1 renders, and <file> to the budget file. write
// adds a budget for each rendered file that has none, at its size, drops each budget whose file isn't rendered, and
// never changes an existing budget. tests/Test-Template.ps1 runs check and tests/node/command-size.test.mjs.
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

export const RENDERED_FOLDERS = [
  '.claude/commands',
  '.claude/agents',
  '.github/agents',
  '.github/prompts',
  '.github/skills',
];

const byPath = (a, b) => (a.path < b.path ? -1 : a.path > b.path ? 1 : 0);

function walk(folder) {
  const files = [];
  for (const entry of readdirSync(folder, { withFileTypes: true })) {
    const full = join(folder, entry.name);
    if (entry.isDirectory()) files.push(...walk(full));
    else if (entry.isFile()) files.push(full);
  }
  return files;
}

/** Returns `{ path, size }` for each rendered file under the root, sorted by path. */
export function measure(root) {
  const sizes = [];
  for (const folder of RENDERED_FOLDERS) {
    const start = join(root, folder);
    if (!existsSync(start)) continue;
    for (const file of walk(start)) {
      sizes.push({ path: relative(root, file).split(sep).join('/'), size: readFileSync(file, 'utf8').length });
    }
  }
  return sizes.sort(byPath);
}

/** Returns the files past their budget, the files with none and the budgets whose file isn't rendered. */
export function compare(sizes, budgets) {
  const over = [];
  const missing = [];
  for (const { path, size } of sizes) {
    if (!Object.hasOwn(budgets, path)) missing.push({ path, size });
    else if (size > budgets[path]) over.push({ path, size, budget: budgets[path] });
  }
  const paths = new Set(sizes.map((entry) => entry.path));
  const stale = Object.keys(budgets)
    .filter((path) => !paths.has(path))
    .sort();
  return { over, missing, stale };
}

/** Returns the largest files, biggest first, with their budgets. */
export function largest(sizes, budgets, count = 10) {
  return [...sizes]
    .sort((a, b) => b.size - a.size || byPath(a, b))
    .slice(0, count)
    .map(({ path, size }) => ({ path, size, budget: budgets[path] }));
}
