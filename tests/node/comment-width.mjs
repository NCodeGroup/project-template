// Checks that the comment lines of a project's files stay within 120 columns, and wraps those that don't. A comment
// line is wide when it is longer than 120 characters and its text, after the comment marker, holds whitespace: one
// long URL or other unbreakable token isn't wide. The file's base name gives its comment syntax (PowerShell, hash,
// slash or XML); a file with none is skipped.
//   node tests/node/comment-width.mjs check <path>...
//   node tests/node/comment-width.mjs wrap <path>...
// A <path> is a file, or a folder walked recursively. check reports each wide line and exits 1 if any.
// tests/Test-Template.ps1 runs check on each render and runs tests/node/comment-width.test.mjs.
import { readdirSync, readFileSync, statSync } from 'node:fs';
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

const CHECK_USAGE = 'usage: comment-width.mjs check <path>...';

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

function check(paths, { log }) {
  let failed = false;
  for (const path of paths) {
    const isFolder = statSync(path).isDirectory();
    const files = isFolder ? walk(path) : [path];
    for (const file of files) {
      if (!syntaxOf(file)) continue;
      const shown = isFolder ? file.slice(path.length).replace(/^[\\/]+/, '').replaceAll('\\', '/') : file;
      for (const { line, columns } of findWide(readFileSync(file, 'utf8'), file)) {
        log(`${shown}:${line} (${columns} columns)`);
        failed = true;
      }
    }
  }
  return failed ? 1 : 0;
}

export function main(argv, { log }) {
  if (argv[0] === 'check' && argv.length > 1) return check(argv.slice(1), { log });
  log(CHECK_USAGE);
  return 2;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2), { log: (line) => console.log(line) });
}
