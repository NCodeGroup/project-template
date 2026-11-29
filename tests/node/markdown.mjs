// Checks Markdown files for readability. The compare subcommand proves a rewrite kept every word: it compares the words
// of text composed from a base commit's files with the words of the working files, and exits 1 where they first differ.
// People run it while rewriting a Markdown file, and tests/Test-Markdown.ps1 runs the later check and list subcommands:
//   node tests/node/markdown.mjs compare --base <commit> --old <spec>... --new <path>... [--label <text>]...
// A <spec> is a base file's <path>, or <path>:<a>-<b> for its lines a to b (1-based, inclusive).
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HEADING = /^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$/;
const QUOTE = /^\s*>/;
const DELIMITER = /^\s*\|[\s:|-]*-{3,}[\s:|-]*$/;
const RANGE = /^(.*):(\d+)-(\d+)$/;

const USAGE = 'usage: markdown.mjs compare --base <commit> --old <spec>... --new <path>... [--label <text>]...';

/**
 * Returns the words of the Markdown text as lowercase strings. Headings, blockquotes and table delimiter and header
 * rows are framing, so they are left out, as are link targets, asterisks and each "<label>:" in labels.
 */
export function words(text, labels = []) {
  const lines = text.split(/\r?\n/);
  const kept = lines.filter((line, index) => {
    if (HEADING.test(line) || QUOTE.test(line) || DELIMITER.test(line)) return false;
    if (line.startsWith('|') && index + 1 < lines.length && DELIMITER.test(lines[index + 1])) return false;
    return true;
  });
  let result = kept.join('\n');
  result = result.replace(/!?\[([^\]]*)\]\([^)\s]*\)/g, '$1');
  result = result.split('*').join('');
  for (const label of labels) result = result.split(label + ':').join(' ');
  return result.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? [];
}

/**
 * Composes the base text from specs: "path:a-b" yields lines a to b of the base file, and "path" yields the file's
 * lines that no range spec for the same path takes. The pieces are joined in spec order with "\n". readBase(path)
 * returns the base file's lines.
 */
export function composeOld(specs, readBase) {
  const parsed = specs.map((spec) => {
    const match = RANGE.exec(spec);
    return match ? { path: match[1], first: Number(match[2]), last: Number(match[3]) } : { path: spec };
  });
  const pieces = parsed.map(({ path, first, last }) => {
    const lines = readBase(path);
    if (first !== undefined) return lines.slice(first - 1, last).join('\n');
    const taken = parsed.filter((other) => other.path === path && other.first !== undefined);
    const rest = lines.filter((_, index) => !taken.some(({ first: a, last: b }) => index + 1 >= a && index + 1 <= b));
    return rest.join('\n');
  });
  return pieces.join('\n');
}

// Collects the arguments after argv[index] up to the next "--" option.
function valuesAfter(argv, index) {
  const values = [];
  for (let i = index + 1; i < argv.length && !argv[i].startsWith('--'); i++) values.push(argv[i]);
  return values;
}

function parseCompare(argv) {
  const options = { base: undefined, old: [], new: [], labels: [] };
  for (let i = 0; i < argv.length; i++) {
    const values = valuesAfter(argv, i);
    if (argv[i] === '--base' && values.length === 1 && options.base === undefined) options.base = values[0];
    else if (argv[i] === '--old' && values.length > 0) options.old.push(...values);
    else if (argv[i] === '--new' && values.length > 0) options.new.push(...values);
    else if (argv[i] === '--label' && values.length === 1) options.labels.push(values[0]);
    else return undefined;
    i += values.length;
  }
  return options.base !== undefined && options.old.length > 0 && options.new.length > 0 ? options : undefined;
}

function compare(argv, { log, git }) {
  const options = parseCompare(argv);
  if (!options) {
    log(USAGE);
    return 2;
  }
  const readBase = (path) => git(['show', `${options.base}:${path}`]).split(/\r?\n/);
  const before = words(composeOld(options.old, readBase), options.labels);
  const after = words(options.new.map((path) => readFileSync(path, 'utf8')).join('\n'), options.labels);
  const limit = Math.min(before.length, after.length);
  let at = 0;
  while (at < limit && before[at] === after[at]) at++;
  if (at === limit && before.length === after.length) {
    log(`same words: ${before.length}`);
    return 0;
  }
  log(`words differ at word ${at + 1} of ${before.length} (base) and ${after.length} (now)`);
  log(`base: ${before.slice(Math.max(0, at - 10), at + 15).join(' ')}`);
  log(`now:  ${after.slice(Math.max(0, at - 10), at + 15).join(' ')}`);
  return 1;
}

/** Runs the subcommand named by argv[0] and returns the exit code: 0 for success, 1 for a finding, 2 for bad arguments. */
export function main(argv, { log, git }) {
  if (argv[0] === 'compare') return compare(argv.slice(1), { log, git });
  log(USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), {
    log: (line) => console.log(line),
    git: (args) => execFileSync('git', args, { encoding: 'utf8', maxBuffer: 1 << 26 }),
  });
}
