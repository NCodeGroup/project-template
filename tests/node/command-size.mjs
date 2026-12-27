// Keeps each rendered command, prompt, skill and agent within its size budget, as ADR-0902 decision 12 says. A file's
// size is its character count, as a JavaScript string's length counts it; its budget is kept in one file,
// tests/command-size-budgets.json, and check fails on a file past its budget, one with no budget, a budget for a file
// that isn't rendered, a root with no rendered file and a budget file whose comment isn't the one write writes, and
// reports the ten largest files. It also fails on any file in a skill's folder under .github/skills, its SKILL.md and
// each part, and on any Claude Code command under .claude/commands or part of one under .claude/command-parts, past the
// read limit of 16,000 bytes of UTF-8, with no exemption, as ADR-0907 decision 3 and ADR-0953 decision 5 say; every
// other rendered file keeps its budget alone.
//   node tests/node/command-size.mjs check [--root <folder>] [--budgets <file>]
//   node tests/node/command-size.mjs write [--root <folder>] [--budgets <file>]
//   node tests/node/command-size.mjs raise [--root <folder>] [--budgets <file>]
// <folder> defaults to template/, the copies tools/Update-Template.ps1 renders, and <file> to the budget file. write
// adds a budget for each rendered file that has none, at its size, drops each budget whose file isn't rendered, and
// never changes an existing budget. raise does what write does and also raises each budget a file has grown past to
// the file's size, for a step that grows a file and says why under its plan's Decisions. tests/Test-Template.ps1 runs
// check and tests/node/command-size.test.mjs.
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
const DEFAULT_BUDGETS = 'tests/command-size-budgets.json';
const USAGE = 'Usage: node tests/node/command-size.mjs check|write|raise [--root <folder>] [--budgets <file>]';
const COMMENT =
  'The size budget, in characters, of each file tools/Update-Template.ps1 renders under template/ for a command, ' +
  'prompt, skill or agent (ADR-0902 decision 12). A change that grows one past its budget raises the budget here ' +
  "and says why under its plan's Decisions. tests/node/command-size.mjs checks it.";

export const RENDERED_FOLDERS = [
  '.claude/commands',
  '.claude/command-parts',
  '.claude/agents',
  '.github/agents',
  '.github/prompts',
  '.github/skills',
];

/** The most UTF-8 bytes each file of a skill or a Claude Code command holds, its entry and each part (ADR-0907). */
export const READ_LIMIT = 16000;

/** The folders whose every file the read limit holds, but for a file beside the skills' own folders. */
const READ_LIMIT_FOLDERS = ['.claude/commands', '.claude/command-parts', '.github/skills'];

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

/** Returns `{ path, bytes }` for each file of a skill or a Claude Code command past the read limit in UTF-8 bytes. */
export function pastReadLimit(root, limit = READ_LIMIT) {
  const past = [];
  for (const { path } of measure(root)) {
    const folder = READ_LIMIT_FOLDERS.find((name) => path.startsWith(`${name}/`));
    if (!folder || (folder === '.github/skills' && path.split('/').length < 4)) continue;
    const bytes = readFileSync(join(root, path)).length;
    if (bytes > limit) past.push({ path, bytes });
  }
  return past;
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

/**
 * Writes the budget file: adds each file without a budget at its size, drops each stale budget, keeps the rest, and
 * with raise, raises each budget a file has grown past to the file's size.
 */
export function writeBudgets(file, sizes, budgets, { raise = false } = {}) {
  const { over, missing, stale } = compare(sizes, budgets);
  const kept = {};
  for (const [path, value] of Object.entries(budgets)) {
    if (!stale.includes(path)) kept[path] = value;
  }
  for (const { path, size } of missing) kept[path] = size;
  const raised = raise ? over : [];
  for (const { path, size } of raised) kept[path] = size;
  const sorted = {};
  for (const path of Object.keys(kept).sort()) sorted[path] = kept[path];
  writeFileSync(file, `${JSON.stringify({ comment: COMMENT, budgets: sorted }, null, 2)}\n`);
  return { added: missing, dropped: stale, raised };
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
  for (const { path, size, budget } of over) log(`FAIL ${path}: ${size} characters, past its budget of ${budget}`);
  for (const { path, size } of missing) log(`FAIL ${path}: ${size} characters, and no budget`);
  for (const path of stale) log(`FAIL ${path}: has a budget, but no such rendered file`);
  for (const { path, bytes } of past) {
    log(`FAIL ${path}: ${bytes} bytes, past the read limit of ${READ_LIMIT} bytes for a skill's or a command's files`);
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
      "Move more of each skill's sections into parts, or cut a part past the limit into numbered parts " +
        '(ADR-0906, ADR-0907).',
    );
  }
  const failed = budgetFailed || past.length > 0;
  if (!failed) log(`PASS ${sizes.length} rendered files within their budgets in ${shown}`);
  log('The ten largest rendered files (characters / budget):');
  for (const { path, size, budget } of largest(sizes, budgets)) log(`  ${size} / ${budget ?? 'none'}  ${path}`);
  return failed ? 1 : 0;
}

function write(root, file, shown, log, raise = false) {
  let budgets = {};
  if (existsSync(file)) {
    try {
      budgets = readBudgets(file);
    } catch (error) {
      log(`${shown}: can't read the budgets, so nothing was written: ${error.message}`);
      return 1;
    }
  }
  const { added, dropped, raised } = writeBudgets(file, measure(root), budgets, { raise });
  for (const { path, size } of added) log(`Added a budget for ${path}: ${size}`);
  for (const path of dropped) log(`Dropped the budget for ${path}`);
  for (const { path, size, budget } of raised) log(`Raised the budget of ${path} from ${budget} to ${size}`);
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
  if (argv[0] === 'raise') return write(root, file, shown, log, true);
  log(USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), { log: (line) => console.log(line) });
}
