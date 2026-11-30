// Checks that the comment lines of a project's files stay within 120 columns, and wraps those that don't. A comment
// line is wide when it is longer than 120 characters and its text, after the comment marker, holds whitespace: one
// long URL or other unbreakable token isn't wide. The file's base name gives its comment syntax (PowerShell, hash,
// slash or XML); a file with none is skipped.
//   node tests/node/comment-width.mjs check <path>...
//   node tests/node/comment-width.mjs wrap <path>...
// A <path> is a file, or a folder walked recursively. check reports each wide line and exits 1 if any.
// tests/Test-Template.ps1 runs check on each render and runs tests/node/comment-width.test.mjs.
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const MAX = 120;
const HASH_NAMES = new Set([
  'Dockerfile',
  '.gitignore',
  '.gitattributes',
  '.editorconfig',
  '.csharpierignore',
  'pre-push',
  'pre-commit',
  'commit-msg',
]);
const EXTENSIONS = {
  powershell: ['.ps1', '.psm1', '.psd1'],
  hash: ['.yml', '.yaml', '.sh', '.toml'],
  slash: ['.mjs', '.cjs', '.js', '.ts', '.cs', '.jsonc'],
  xml: ['.props', '.targets', '.xml', '.csproj', '.slnx'],
};
const MARKERS = { powershell: '#', hash: '#', slash: '//', xml: null };
const BLOCKS = {
  powershell: { open: '<#', close: '#>' },
  slash: { open: '/*', close: '*/' },
  xml: { open: '<!--', close: '-->' },
};
const LEADING = ['<#', '#>', '#', '//', '/**', '/*', '*/', '*', '<!--', '-->'];

const USAGE = 'usage: comment-width.mjs check|wrap <path>...';
const WORD = /(?:\{\{.*?\}\}|\{%.*?%\}|\{#.*?#\}|\S)+/g;
const LIST_MARKER = /^([-*+]|\d+[.)])\s+/;
const SENTENCE_END = /[.:;!?]['"`)\]]*$/;

/** Returns `powershell`, `hash`, `slash`, `xml` or null for the file at the path, by its base name. */
export function syntaxOf(path) {
  const name = basename(path).replace(/\.jinja$/, '');
  if (HASH_NAMES.has(name)) return 'hash';
  const dot = name.lastIndexOf('.');
  const extension = dot > 0 ? name.slice(dot) : '';
  for (const [syntax, list] of Object.entries(EXTENSIONS)) if (list.includes(extension)) return syntax;
  return null;
}

/** Returns each line's kind: `code`, `line`, `open` or `block`. */
export function classify(lines, syntax) {
  const marker = MARKERS[syntax];
  const block = BLOCKS[syntax];
  const kinds = [];
  let inside = false;
  for (const raw of lines) {
    const line = raw.replace(/\r$/, '');
    const trimmed = line.trim();
    if (inside) {
      kinds.push('block');
      if (line.includes(block.close)) inside = false;
    } else if (block && trimmed.startsWith(block.open)) {
      kinds.push('open');
      inside = !trimmed.slice(block.open.length).includes(block.close);
    } else if (marker && trimmed.startsWith(marker) && !trimmed.startsWith('#!')) {
      kinds.push('line');
    } else {
      kinds.push('code');
    }
  }
  return kinds;
}

/** Returns `{ line, columns }` (1-based line) for each wide comment line of the text. */
export function findWide(text, path, max = MAX) {
  const syntax = syntaxOf(path);
  if (!syntax) return [];
  const lines = text.split('\n').map((line) => line.replace(/\r$/, ''));
  const kinds = classify(lines, syntax);
  const found = [];
  lines.forEach((line, index) => {
    if (kinds[index] === 'code' || line.length <= max) return;
    const trimmed = line.trim();
    const lead = LEADING.find((marker) => trimmed.startsWith(marker));
    const rest = (lead ? trimmed.slice(lead.length) : trimmed).trim();
    if (/\s/.test(rest)) found.push({ line: index + 1, columns: line.length });
  });
  return found;
}

function walk(folder) {
  const files = [];
  for (const entry of readdirSync(folder, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))) {
    if (entry.name === '.git' || entry.name === 'node_modules') continue;
    const full = join(folder, entry.name);
    if (entry.isDirectory()) files.push(...walk(full));
    else if (entry.isFile()) files.push(full);
  }
  return files;
}

/** Returns `{ file, shown }` for each file with a comment syntax under the paths (a file, or a folder walked). */
function collect(paths) {
  const found = [];
  for (const path of paths) {
    const isFolder = statSync(path).isDirectory();
    for (const file of isFolder ? walk(path) : [path]) {
      if (!syntaxOf(file)) continue;
      found.push({ file, shown: isFolder ? file.slice(path.length).replace(/^[\\/]+/, '').replaceAll('\\', '/') : file });
    }
  }
  return found;
}

function check(paths, { log }) {
  let failed = false;
  for (const { file, shown } of collect(paths)) {
    for (const { line, columns } of findWide(readFileSync(file, 'utf8'), file)) {
      log(`${shown}:${line} (${columns} columns)`);
      failed = true;
    }
  }
  return failed ? 1 : 0;
}

function escapeRegExp(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/** Returns the lines that wrapping the wide comment line at the index gives, and how many lines it took. */
function wrapParagraph(lines, kinds, index, syntax, max) {
  const kind = kinds[index];
  const close = BLOCKS[syntax]?.close;
  const first = lines[index];
  let match;
  if (kind === 'line') match = /^(\s*(?:#|\/\/)\s*)(.*)$/.exec(first);
  else if (kind === 'open') match = new RegExp(`^(\\s*${escapeRegExp(BLOCKS[syntax].open)}\\**\\s*)(.*)$`).exec(first);
  else match = /^(\s*(?:\*\s+)?)(.*)$/.exec(first);
  let firstPrefix = match[1];
  let text = match[2].trimEnd();
  const indent = /^\s*/.exec(first)[0];
  let contPrefix = firstPrefix;
  const out = [];
  let ownCloser = false;
  if (kind === 'open') {
    if (syntax === 'slash') {
      out.push(indent + /^\s*(\/\*\**)/.exec(first)[1]);
      firstPrefix = `${indent} * `;
      ownCloser = true;
    }
    contPrefix = syntax === 'slash' ? firstPrefix : indent + ' '.repeat(firstPrefix.length - indent.length);
  }
  const words = [];
  let closed = false;
  const take = (value) => {
    let rest = value;
    if (close && rest.endsWith(close)) {
      rest = rest.slice(0, -close.length).trimEnd();
      closed = true;
    }
    words.push(...(rest.match(WORD) ?? []));
    if (closed && !ownCloser && words.at(-1) !== close) words.push(close);
  };
  const listMarker = LIST_MARKER.exec(text);
  if (listMarker) contPrefix += ' '.repeat(listMarker[0].length);
  take(text);
  let taken = 1;
  while (!closed && !SENTENCE_END.test(text.trim())) {
    const next = index + taken;
    if (next >= lines.length) break;
    const sameKind = kind === 'line' ? kinds[next] === 'line' : kinds[next] === 'block';
    const line = lines[next];
    if (!sameKind || !line.startsWith(contPrefix)) break;
    const rest = line.slice(contPrefix.length);
    if (rest === '' || /^\s/.test(rest) || LIST_MARKER.test(rest) || /^\.[A-Z]/.test(rest)) break;
    if (rest.startsWith('SPDX-') || rest.startsWith('Copyright ')) break;
    if (close) {
      const at = rest.indexOf(close);
      if ((at !== -1 && at !== rest.length - close.length) || rest === close) break;
    }
    text = rest.trimEnd();
    take(text);
    taken++;
  }
  const rows = [{ prefix: firstPrefix, words: [] }];
  for (const word of words) {
    let current = rows[rows.length - 1];
    if (current.words.length > 0 && (current.prefix + current.words.join(' ') + ' ' + word).length > max) {
      // A line never starts with a word that starts with a dot, which PowerShell would read as a help keyword.
      const moved = word.startsWith('.') && current.words.length > 1 ? [current.words.pop()] : [];
      current = { prefix: contPrefix, words: moved };
      rows.push(current);
    }
    current.words.push(word);
  }
  out.push(...rows.map((row) => row.prefix + row.words.join(' ')));
  if (ownCloser && closed) out.push(`${indent} */`);
  return { out, taken };
}

/** Returns the text with each wide comment line, and the lines that continue its paragraph, wrapped to the width. */
export function wrap(text, path, max = MAX) {
  const syntax = syntaxOf(path);
  if (!syntax || findWide(text, path, max).length === 0) return text;
  const eol = text.includes('\r\n') ? '\r\n' : '\n';
  const lines = text.split('\n').map((line) => line.replace(/\r$/, ''));
  const kinds = classify(lines, syntax);
  const wide = new Set(findWide(text, path, max).map(({ line }) => line - 1));
  const result = [];
  for (let index = 0; index < lines.length; ) {
    if (!wide.has(index)) {
      result.push(lines[index]);
      index++;
      continue;
    }
    const { out, taken } = wrapParagraph(lines, kinds, index, syntax, max);
    result.push(...out);
    index += taken;
  }
  return result.join(eol);
}

function wrapFiles(paths, { log }) {
  for (const { file, shown } of collect(paths)) {
    const text = readFileSync(file, 'utf8');
    const wrapped = wrap(text, file);
    if (wrapped === text) continue;
    writeFileSync(file, wrapped);
    log(shown);
  }
  return 0;
}

export function main(argv, { log }) {
  if (argv[0] === 'check' && argv.length > 1) return check(argv.slice(1), { log });
  if (argv[0] === 'wrap' && argv.length > 1) return wrapFiles(argv.slice(1), { log });
  log(USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), { log: (line) => console.log(line) });
}
