// Keeps each rendered command, prompt, skill and agent within its size budget, as ADR-0902 decision 12 says. A file's
// size is its character count, as a JavaScript string's length counts it; its budget is kept in one file,
// tests/command-size-budgets.json, and check fails on a file past its budget, one with no budget, a budget for a file
// that isn't rendered, a root with no rendered file and a budget file whose comment isn't the one write writes, and
// reports the ten largest files. It also fails on a file of a split skill, a folder under .github/skills that holds a
// references folder, past the read limit of 16,000 bytes of UTF-8, as ADR-0907 says, except the SKILL.md of a skill
// on ENTRIES_NOT_SPLIT_YET, which keeps only its budget, as a skill not split yet does, and on a skill on that list
// whose split SKILL.md is within the limit.
//   node tests/node/command-size.mjs check [--root <folder>] [--budgets <file>]
//   node tests/node/command-size.mjs write [--root <folder>] [--budgets <file>]
// <folder> defaults to template/, the copies tools/Update-Template.ps1 renders, and <file> to the budget file. write
// adds a budget for each rendered file that has none, at its size, drops each budget whose file isn't rendered, and
// never changes an existing budget. tests/Test-Template.ps1 runs check and tests/node/command-size.test.mjs.
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const DEFAULT_BUDGETS = 'tests/command-size-budgets.json';
const USAGE = 'Usage: node tests/node/command-size.mjs check|write [--root <folder>] [--budgets <file>]';
const COMMENT =
  'The size budget, in characters, of each file tools/Update-Template.ps1 renders under template/ for a command, ' +
  'prompt, skill or agent (ADR-0902 decision 12). A change that grows one past its budget raises the budget here ' +
  "and says why under its plan's Decisions. tests/node/command-size.mjs checks it.";

export const RENDERED_FOLDERS = [
  '.claude/commands',
  '.claude/agents',
  '.github/agents',
  '.github/prompts',
  '.github/skills',
];

/** The most UTF-8 bytes each file of a split skill holds, its SKILL.md and each part (ADR-0907 decision 1). */
export const READ_LIMIT = 16000;

/**
 * The skills whose SKILL.md, the entry, no plan has split yet, though the text several commands share stands in
 * their parts: the check holds each one's entry to its budget alone, as ADR-0907 decision 3 does a skill not split
 * yet, and fails on one whose split entry is within the read limit, so the plan that splits it takes it off the list.
 */
export const ENTRIES_NOT_SPLIT_YET = new Set([
  'address-feedback',
  'continue-plan',
  'decompose-issue',
  'offer-issues',
  'orchestrate-plan',
  'plan-bugfix',
  'plan-issue',
  'plan-template-update',
  'replan-step',
  'review-plan-diff',
  'run-epic',
  'run-feedback',
  'run-issues',
  'run-issues-all-in',
  'ship-plan',
  'triage-issues',
]);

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

/**
 * Returns `{ path, bytes }` for each file of a split skill past the read limit in UTF-8 bytes, sorted by path, leaving
 * out the SKILL.md of each skill on `notSplitYet`.
 */
export function pastReadLimit(root, limit = READ_LIMIT, notSplitYet = ENTRIES_NOT_SPLIT_YET) {
  const skills = join(root, '.github/skills');
  if (!existsSync(skills)) return [];
  const past = [];
  for (const entry of readdirSync(skills, { withFileTypes: true })) {
    if (!entry.isDirectory() || !existsSync(join(skills, entry.name, 'references'))) continue;
    for (const file of walk(join(skills, entry.name))) {
      if (notSplitYet.has(entry.name) && file === join(skills, entry.name, 'SKILL.md')) continue;
      const bytes = readFileSync(file).length;
      if (bytes > limit) past.push({ path: relative(root, file).split(sep).join('/'), bytes });
    }
  }
  return past.sort(byPath);
}

/** Returns the skills on `notSplitYet` that are split and whose SKILL.md is within the read limit, sorted. */
export function splitEntriesListed(root, limit = READ_LIMIT, notSplitYet = ENTRIES_NOT_SPLIT_YET) {
  const skills = join(root, '.github/skills');
  return [...notSplitYet]
    .filter((name) => {
      const entry = join(skills, name, 'SKILL.md');
      return existsSync(join(skills, name, 'references')) && existsSync(entry) && readFileSync(entry).length <= limit;
    })
    .sort();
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

/** Reads the budget file's comment and budgets; throws when it can't be read or holds no valid "budgets" object. */
export function readBudgetFile(file) {
  const { comment, budgets } = JSON.parse(readFileSync(file, 'utf8'));
  if (budgets === null || typeof budgets !== 'object' || Array.isArray(budgets)) {
    throw new Error('it has no "budgets" object');
  }
  for (const [path, value] of Object.entries(budgets)) {
    if (!(Number.isInteger(value) && value >= 0)) throw new Error(`the budget of ${path} isn't a whole number`);
  }
  return { comment, budgets };
}

/** Reads the budgets of the budget file; throws as readBudgetFile does. */
export function readBudgets(file) {
  return readBudgetFile(file).budgets;
}

/** Writes the budget file: adds each file without a budget at its size, drops each stale budget, keeps the rest. */
export function writeBudgets(file, sizes, budgets) {
  const { missing, stale } = compare(sizes, budgets);
  const kept = {};
  for (const [path, value] of Object.entries(budgets)) {
    if (!stale.includes(path)) kept[path] = value;
  }
  for (const { path, size } of missing) kept[path] = size;
  const sorted = {};
  for (const path of Object.keys(kept).sort()) sorted[path] = kept[path];
  writeFileSync(file, `${JSON.stringify({ comment: COMMENT, budgets: sorted }, null, 2)}\n`);
  return { added: missing, dropped: stale };
}

function check(root, file, shown, log) {
  let comment;
  let budgets;
  try {
    ({ comment, budgets } = readBudgetFile(file));
  } catch (error) {
    log(`FAIL ${shown}: can't read the budgets: ${error.message}`);
    return 1;
  }
  const sizes = measure(root);
  const { over, missing, stale } = compare(sizes, budgets);
  const past = pastReadLimit(root);
  const listed = splitEntriesListed(root);
  for (const { path, size, budget } of over) log(`FAIL ${path}: ${size} characters, past its budget of ${budget}`);
  for (const { path, size } of missing) log(`FAIL ${path}: ${size} characters, and no budget`);
  for (const path of stale) log(`FAIL ${path}: has a budget, but no such rendered file`);
  for (const { path, bytes } of past) {
    log(`FAIL ${path}: ${bytes} bytes, past the read limit of ${READ_LIMIT} bytes for a split skill's files`);
  }
  for (const name of listed) {
    log(`FAIL .github/skills/${name}/SKILL.md: within the read limit, yet ${name} is on ENTRIES_NOT_SPLIT_YET`);
  }
  const commentOk = comment === COMMENT;
  if (!commentOk) {
    log(`FAIL ${shown}: its comment isn't the one node tests/node/command-size.mjs write writes, which restores it`);
  }
  if (sizes.length === 0) log(`FAIL ${root}: no rendered command, prompt, skill or agent under it`);
  const budgetFailed = !commentOk || sizes.length === 0 || over.length + missing.length + stale.length > 0;
  if (budgetFailed) {
    log(
      `Shorten each file past its budget, or raise its budget in ${shown} and say why under the plan's Decisions ` +
        '(ADR-0902 decision 12); node tests/node/command-size.mjs write adds a budget for each new file and drops ' +
        'each stale one.',
    );
  }
  if (past.length > 0) {
    log(
      "Move more of each split skill's sections into parts, or cut a part past the limit into numbered parts " +
        '(ADR-0906, ADR-0907).',
    );
  }
  if (listed.length > 0) {
    log(
      'Take each skill whose entry is within the read limit off ENTRIES_NOT_SPLIT_YET in ' +
        'tests/node/command-size.mjs.',
    );
  }
  const failed = budgetFailed || past.length > 0 || listed.length > 0;
  if (!failed) log(`PASS ${sizes.length} rendered files within their budgets in ${shown}`);
  log('The ten largest rendered files (characters / budget):');
  for (const { path, size, budget } of largest(sizes, budgets)) log(`  ${size} / ${budget ?? 'none'}  ${path}`);
  return failed ? 1 : 0;
}

function write(root, file, shown, log) {
  let budgets = {};
  if (existsSync(file)) {
    try {
      budgets = readBudgets(file);
    } catch (error) {
      log(`${shown}: can't read the budgets, so nothing was written: ${error.message}`);
      return 1;
    }
  }
  const { added, dropped } = writeBudgets(file, measure(root), budgets);
  for (const { path, size } of added) log(`Added a budget for ${path}: ${size}`);
  for (const path of dropped) log(`Dropped the budget for ${path}`);
  return 0;
}

export function main(argv, { log }) {
  const options = {};
  const rest = argv.slice(1);
  for (let i = 0; i < rest.length; i += 2) {
    if ((rest[i] !== '--root' && rest[i] !== '--budgets') || i + 1 >= rest.length) {
      log(USAGE);
      return 2;
    }
    options[rest[i]] = rest[i + 1];
  }
  const root = resolve(options['--root'] ?? join(REPO, 'template'));
  const file = resolve(options['--budgets'] ?? join(REPO, DEFAULT_BUDGETS));
  const shown = options['--budgets'] ?? DEFAULT_BUDGETS;
  if (argv[0] === 'check') return check(root, file, shown, log);
  if (argv[0] === 'write') return write(root, file, shown, log);
  log(USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), { log: (line) => console.log(line) });
}
