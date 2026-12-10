// Checks Markdown files for readability. The compare subcommand proves a rewrite kept every word: it compares the words
// of text composed from a base commit's files with the words of the working files, and exits 1 where they first differ.
// People run it while rewriting a Markdown file:
//   node tests/node/markdown.mjs compare --base <commit> --old <spec>... --new <path>... [--label <text>]...
// A <spec> is a base file's <path>, or <path>:<a>-<b> for its lines a to b (1-based, inclusive).
// The facts subcommand proves a rewrite kept every code span, fenced code line, link and linked file: it takes the
// arguments of compare, reports each fact of the base files that the working files lack, and exits 1 if any:
//   node tests/node/markdown.mjs facts --base <commit> --old <spec>... --new <path>...
// The check subcommand reports table rows that are too long, with --max-line <n> other lines over n characters, and
// relative links that point nowhere, and exits 1 if any:
//   node tests/node/markdown.mjs check [--max-row <n>] [--max-line <n>] <file>...
// The list subcommand rewrites the <index>-th table (1-based) under the heading <section> as a list, in place:
//   node tests/node/markdown.mjs list <file> <section> <index> [--inline]
// Each row becomes "- <first cell>" with a "  - **<header>:** <cell>" line for each other non-empty cell, or with
// --inline (two columns only) "- <first cell>: <second cell>".
// tests/Test-Markdown.ps1 runs tests/node/markdown.test.mjs, which covers all four subcommands, and runs check on
// README.md, USAGE.md, CONTRIBUTING.md and the docs pages; people run compare, facts and list by hand.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, posix, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HEADING = /^\s{0,3}(#{1,6})\s+(.*?)\s*#*\s*$/;
const QUOTE = /^\s*>/;
const DELIMITER = /^\s*\|[\s:|-]*-{3,}[\s:|-]*$/;
const RANGE = /^(.*):(\d+)-(\d+)$/;
// A fence opens and closes at any indentation, so a fenced block indented under a list item, as CommonMark reads one
// there, is skipped too.
const FENCE = /^\s*(`{3,}|~{3,})(.*)$/;
const INLINE_CODE = /`[^`]*`/g;
const MAX_ROW = 300;

const USAGE = 'usage: markdown.mjs compare --base <commit> --old <spec>... --new <path>... [--label <text>]...';
const FACTS_USAGE = 'usage: markdown.mjs facts --base <commit> --old <spec>... --new <path>...';
const CHECK_USAGE = 'usage: markdown.mjs check [--max-row <n>] [--max-line <n>] <file>...';
const LIST_USAGE = 'usage: markdown.mjs list <file> <section> <index> [--inline]';

/**
 * Returns the words of the Markdown text as lowercase strings. Outside fenced code blocks, headings, blockquotes and
 * table delimiter and header rows are framing, so they are left out, as are link targets, asterisks and each
 * "<label>:" in labels.
 */
export function words(text, labels = []) {
  const lines = text.split(/\r?\n/);
  const inFence = fenceTracker();
  const kept = lines.filter((line, index) => {
    if (inFence(line)) return true;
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

// Returns a function that takes a text's lines in order and returns true for each line that opens, is inside or closes
// a fenced code block. A block closes only on a bare run of its opening character at least as long, and an unclosed
// block runs to the end.
function fenceTracker() {
  let open = '';
  return (line) => {
    const match = FENCE.exec(line);
    if (open === '') {
      if (match) open = match[1];
      return match !== null;
    }
    if (match && match[1][0] === open[0] && match[1].length >= open.length && match[2].trim() === '') open = '';
    return true;
  };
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

/**
 * Returns the facts of the Markdown text of file as a Set of strings: "code: <text>" for each non-empty inline code
 * span and each non-empty line inside a fenced code block, "link: <target>" for each link with a scheme, and
 * "file: <path>" for each relative link, resolved against the folder of file, so a link to the same file gives the
 * same fact from any folder. Anchors and links to README.md give no fact.
 */
export function facts(text, file) {
  const result = new Set();
  const folder = posix.dirname(file.replaceAll('\\', '/'));
  const inFence = fenceTracker();
  for (const raw of text.split(/\r?\n/)) {
    if (inFence(raw)) {
      if (raw.trim() !== '' && !FENCE.test(raw)) result.add(`code: ${raw.trim()}`);
      continue;
    }
    for (const [span] of raw.matchAll(INLINE_CODE)) {
      const content = span.slice(1, -1).trim();
      if (content !== '') result.add(`code: ${content}`);
    }
    for (const [, target] of raw.replace(INLINE_CODE, '').matchAll(/\]\(([^)\s]+)\)/g)) {
      if (/^[a-z][a-z0-9+.-]*:/i.test(target)) {
        result.add(`link: ${target}`);
        continue;
      }
      const hash = target.indexOf('#');
      const path = hash < 0 ? target : target.slice(0, hash);
      if (path === '') continue;
      const resolved = posix.normalize(posix.join(folder, decodePath(path))).replace(/\/$/, '');
      if (resolved !== 'README.md') result.add(`file: ${resolved}`);
    }
  }
  return result;
}

function factsCommand(argv, { log, git }) {
  const options = parseCompare(argv);
  if (!options) {
    log(FACTS_USAGE);
    return 2;
  }
  const before = new Set();
  for (const spec of options.old) {
    const match = RANGE.exec(spec);
    const path = match ? match[1] : spec;
    let lines = git(['show', `${options.base}:${path}`]).split(/\r?\n/);
    if (match) lines = lines.slice(Number(match[2]) - 1, Number(match[3]));
    for (const fact of facts(lines.join('\n'), path)) before.add(fact);
  }
  const after = new Set();
  for (const path of options.new) for (const fact of facts(readFileSync(path, 'utf8'), path)) after.add(fact);
  const missing = [...before].filter((fact) => !after.has(fact));
  if (missing.length === 0) {
    log(`same facts: ${before.size}`);
    return 0;
  }
  for (const fact of missing) log(`missing: ${fact}`);
  log(`missing facts: ${missing.length} of ${before.size}`);
  return 1;
}

/**
 * Returns { line, level, text, slug } (line is 1-based) for each heading in the Markdown text, skipping fenced code
 * blocks. The slug is GitHub's anchor: links reduced to their text, lowercase, punctuation removed, whitespace as "-",
 * and a repeated slug gets "-1", "-2", ... appended.
 */
export function headings(text) {
  const result = [];
  const seen = new Map();
  const inFence = fenceTracker();
  text.split(/\r?\n/).forEach((line, index) => {
    if (inFence(line)) return;
    const match = HEADING.exec(line);
    if (!match) return;
    const title = match[2];
    const base = title
      .replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1')
      .toLowerCase()
      .replace(/[^\p{L}\p{N}\s_-]/gu, '')
      .replace(/\s/g, '-');
    const count = seen.get(base) ?? 0;
    seen.set(base, count + 1);
    result.push({ line: index + 1, level: match[1].length, text: title, slug: count === 0 ? base : `${base}-${count}` });
  });
  return result;
}

// Decodes a link path's percent escapes, or returns the path as written when an escape is malformed, such as "100%.md".
function decodePath(path) {
  try {
    return decodeURIComponent(path);
  } catch (error) {
    if (error instanceof URIError) return path;
    throw error;
  }
}

/**
 * Returns a problem string for each table row longer than maxRow characters (when maxRow > 0), each other line longer
 * than maxLine characters (when maxLine > 0) and each relative link in the files whose file or heading does not exist.
 * Fenced code blocks and inline code are skipped.
 */
export function checkFiles(files, { maxRow = MAX_ROW, maxLine = 0 } = {}) {
  const problems = [];
  const slugs = new Map();
  const slugsOf = (path) => {
    if (!slugs.has(path)) slugs.set(path, new Set(headings(readFileSync(path, 'utf8')).map((heading) => heading.slug)));
    return slugs.get(path);
  };
  for (const file of files) {
    const inFence = fenceTracker();
    readFileSync(file, 'utf8').split(/\r?\n/).forEach((raw, index) => {
      if (inFence(raw)) return;
      const where = `${file}:${index + 1}`;
      if (maxRow > 0 && raw.startsWith('|') && raw.length > maxRow) {
        problems.push(`${where}: table row is ${raw.length} characters, over ${maxRow}: rewrite the table as a list with node tests/node/markdown.mjs list`);
      }
      if (maxLine > 0 && !raw.startsWith('|') && raw.length > maxLine) {
        problems.push(`${where}: line is ${raw.length} characters, over ${maxLine}: split it into shorter sentences or list items`);
      }
      for (const [, target] of raw.replace(INLINE_CODE, '').matchAll(/\]\(([^)\s]+)\)/g)) {
        if (/^[a-z][a-z0-9+.-]*:/i.test(target)) continue;
        const hash = target.indexOf('#');
        const path = hash < 0 ? target : target.slice(0, hash);
        const anchor = hash < 0 ? '' : target.slice(hash + 1);
        const resolved = path === '' ? resolve(file) : resolve(dirname(file), decodePath(path));
        if (!existsSync(resolved)) problems.push(`${where}: link to a missing file: ${target}`);
        else if (anchor !== '' && resolved.endsWith('.md') && !slugsOf(resolved).has(anchor)) {
          problems.push(`${where}: link to a missing heading: ${target}`);
        }
      }
    });
  }
  return problems;
}

function check(argv, { log }) {
  let maxRow = MAX_ROW;
  let maxLine = 0;
  const files = [];
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--max-row' && /^\d+$/.test(argv[i + 1] ?? '')) maxRow = Number(argv[++i]);
    else if (argv[i] === '--max-line' && /^\d+$/.test(argv[i + 1] ?? '')) maxLine = Number(argv[++i]);
    else if (argv[i].startsWith('--')) files.push(undefined);
    else files.push(argv[i]);
  }
  if (files.length === 0 || files.includes(undefined)) {
    log(CHECK_USAGE);
    return 2;
  }
  const problems = checkFiles(files, { maxRow, maxLine });
  if (problems.length === 0) {
    log(`ok: ${files.length} files`);
    return 0;
  }
  for (const problem of problems) log(problem);
  return 1;
}

function splitRow(row) {
  return row
    .trim()
    .replace(/^\|/, '')
    .replace(/\|$/, '')
    .split(/(?<!\\)\|/)
    .map((cell) => cell.trim().replace(/\\\|/g, '|'));
}

/**
 * Returns the Markdown text with the index-th table (1-based) under the heading whose text is section replaced by a
 * list. The section runs to the next heading of any level, and fenced code blocks hold no headings or tables. Each row
 * becomes "- <first cell>" with a "  - **<header>:** <cell>" line for each other non-empty cell, or with inline
 * "- <first cell>: <second cell>", which needs a table of 2 columns. The line breaks of the text are kept.
 */
export function tableToList(text, section, index, { inline = false } = {}) {
  const eol = text.includes('\r\n') ? '\r\n' : '\n';
  const lines = text.split(/\r?\n/);
  const all = headings(text);
  const at = all.findIndex((heading) => heading.text === section);
  if (at < 0) throw new Error(`no heading "${section}"`);
  const start = all[at].line;
  const end = at + 1 < all.length ? all[at + 1].line - 1 : lines.length;
  let found = 0;
  const inFence = fenceTracker();
  for (let i = start; i < end; i++) {
    if (inFence(lines[i]) || !lines[i].startsWith('|') || i + 1 >= end || !DELIMITER.test(lines[i + 1])) continue;
    let last = i + 1;
    while (last + 1 < end && lines[last + 1].startsWith('|')) last++;
    if (++found !== index) {
      i = last;
      continue;
    }
    const header = splitRow(lines[i]);
    const rows = lines.slice(i + 2, last + 1).map(splitRow);
    if (inline && [header, ...rows].some((cells) => cells.length > 2)) throw new Error('--inline needs 2 columns');
    const list = rows.flatMap((cells) => {
      if (inline) return [`- ${cells[0]}: ${cells[1] ?? ''}`];
      const item = [`- ${cells[0]}`];
      for (let k = 1; k < cells.length; k++) if (cells[k] !== '') item.push(`  - **${header[k] ?? ''}:** ${cells[k]}`);
      return item;
    });
    lines.splice(i, last - i + 1, ...list);
    return lines.join(eol);
  }
  throw new Error(`no table ${index} under "${section}"`);
}

function list(argv, { log }) {
  const inline = argv.includes('--inline');
  const rest = argv.filter((arg) => arg !== '--inline');
  if (rest.length !== 3 || rest.some((arg) => arg.startsWith('--')) || !/^[1-9]\d*$/.test(rest[2])) {
    log(LIST_USAGE);
    return 2;
  }
  const [file, section, index] = rest;
  try {
    writeFileSync(file, tableToList(readFileSync(file, 'utf8'), section, Number(index), { inline }), 'utf8');
  } catch (error) {
    log(error.message);
    return 1;
  }
  return 0;
}

/** Runs the subcommand named by argv[0] and returns the exit code: 0 for success, 1 for a finding, 2 for bad arguments. */
export function main(argv, { log, git }) {
  if (argv[0] === 'compare') return compare(argv.slice(1), { log, git });
  if (argv[0] === 'facts') return factsCommand(argv.slice(1), { log, git });
  if (argv[0] === 'check') return check(argv.slice(1), { log });
  if (argv[0] === 'list') return list(argv.slice(1), { log });
  log(USAGE);
  log(FACTS_USAGE);
  log(CHECK_USAGE);
  log(LIST_USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), {
    log: (line) => console.log(line),
    git: (args) => execFileSync('git', args, { encoding: 'utf8', maxBuffer: 1 << 26 }),
  });
}
