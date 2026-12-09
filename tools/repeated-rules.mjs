#!/usr/bin/env node
/**
 * Propose for the template the rules two or more repositories added locally (ADR-0902), so every project gets a rule
 * that several projects each found they needed.
 *
 *     node tools/repeated-rules.mjs --repo <owner/name> --repo <owner/name> ... [--feedback-repo <owner/name>] [--file]
 *
 * For each repository --repo names, it reads through gh api, on the person's own sign-in (ADR-0902 decision 9), the
 * lines added since the repository's last template update, the newest commit that changed .copier-answers.yml, to
 * AGENTS.md and to the files of .claude/rules/ and .github/instructions/ that the template doesn't render. It keeps
 * the lines that state a rule, leaves out each one that a line of the template's own instruction files already states,
 * and groups the lines whose words overlap enough. For each group found in two or more repositories, it names the
 * template file the rule belongs in and prints a feedback issue for it; with --file it files each one in
 * --feedback-repo, NCodeGroup/project-template by default, unless an issue there already proposes one of its lines. An
 * issue names and quotes only public repositories: a private one is counted, never named or quoted (ADR-0057).
 *
 * A read that fails stops it with exit code 1, naming the read, before it prints or files anything: a failed read is
 * never an empty file. It needs gh signed in to github.com and Node.js alone, the release .node-version names: no
 * packages.
 */
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

// The share of words two lines must have in common to state the same rule.
export const RULE_THRESHOLD = 0.4;
// The fewest words of two letters or more a line needs to state a rule.
export const MIN_WORDS = 5;
// Words that most rules hold, which say nothing about what a rule asks.
const STOP_WORDS = new Set([
  'about', 'after', 'all', 'also', 'and', 'any', 'are', 'before', 'but', 'can', 'does', 'each', 'every', 'for', 'from',
  'has', 'have', 'into', 'its', 'not', 'only', 'than', 'that', 'the', 'their', 'them', 'then', 'there', 'they', 'this',
  'was', 'what', 'when', 'where', 'which', 'while', 'with', 'you', 'your',
]);

/** A line's text as lines are compared across files: lowercased, its whitespace collapsed. */
export function normalize(line) {
  return String(line ?? '').toLowerCase().replace(/\s+/g, ' ').trim();
}

/**
 * The lines of a Markdown instruction file that state a rule, without their list or quote markers. Front matter,
 * fenced code, headings, HTML comments, table rows and lines of fewer than MIN_WORDS words are left out. A fence closes
 * only on a run of its own character at least as long as the one that opened it, with nothing but whitespace after
 * it, as CommonMark has it.
 */
export function ruleLines(text) {
  const lines = String(text ?? '').split(/\r?\n/);
  const rules = [];
  let index = 0;
  if (lines[0]?.trim() === '---') {
    const end = lines.findIndex((line, at) => at > 0 && line.trim() === '---');
    index = end === -1 ? lines.length : end + 1;
  }
  let fence;
  for (; index < lines.length; index += 1) {
    const line = lines[index];
    const run = /^\s*(`{3,}|~{3,})(.*)$/.exec(line);
    if (fence !== undefined) {
      if (run !== null && run[1][0] === fence[0] && run[1].length >= fence.length && run[2].trim() === '') fence = undefined;
      continue;
    }
    if (run !== null) {
      fence = run[1];
      continue;
    }
    if (/^\s*(#|<!--|\|)/.test(line)) continue;
    const rule = line.replace(/^\s*(?:>\s*)*(?:(?:[-*+]|\d+[.)])\s+)?/, '').trim();
    if ((rule.match(/[A-Za-z]{2,}/g) ?? []).length >= MIN_WORDS) rules.push(rule);
  }
  return rules;
}

/**
 * A word's stem: without an -ing, -ed or -s ending, then a final e, then a doubled final consonant, keeping 3
 * letters.
 */
export function stem(word) {
  let stemmed = word;
  const ending = ['ing', 'ed', 's'].find((suffix) => stemmed.endsWith(suffix) && stemmed.length - suffix.length >= 3);
  if (ending) stemmed = stemmed.slice(0, -ending.length);
  if (stemmed.length > 3 && stemmed.endsWith('e')) stemmed = stemmed.slice(0, -1);
  if (stemmed.length > 3 && /([b-df-hj-np-tv-z])\1$/.test(stemmed)) stemmed = stemmed.slice(0, -1);
  return stemmed;
}

/** The set of a line's words of three characters or more, lowercased, without the stop words, each word stemmed. */
export function ruleWords(line) {
  const words = String(line ?? '').toLowerCase().match(/[a-z0-9][a-z0-9_./-]*[a-z0-9]/g) ?? [];
  const kept = words.filter((word) => word.length >= 3 && /[a-z]/.test(word) && !STOP_WORDS.has(word));
  return new Set(kept.map((word) => (/^[a-z]+$/.test(word) ? stem(word) : word)));
}

/** The share of two word sets' words that both hold (Jaccard), 0 when both are empty. */
export function similarity(a, b) {
  let shared = 0;
  for (const word of a) if (b.has(word)) shared += 1;
  const all = a.size + b.size - shared;
  return all === 0 ? 0 : shared / all;
}

// The folders whose instruction files a repository adds rules to, beside AGENTS.md.
export const RULE_FOLDERS = ['.claude/rules', '.github/instructions'];
// The template file every project's general rules come from, which each template update replaces in every project.
export const GENERAL_RULES = '.github/instructions/project-template.instructions.md';
// The template's folder, beside this tool's.
const TEMPLATE_ROOT = fileURLToPath(new URL('../template/', import.meta.url));

/**
 * The template's own instruction files, AGENTS.md and each file of RULE_FOLDERS, as a Map from the path each renders
 * to, without its .jinja suffix, to { source, text }, where source is its path in this repository.
 */
export function templateFiles(root = TEMPLATE_ROOT) {
  const files = new Map();
  const add = (path) => files.set(path.replace(/\.jinja$/, ''), { source: `template/${path}`, text: readFileSync(join(root, path), 'utf8') });
  add('AGENTS.md.jinja');
  for (const folder of RULE_FOLDERS) {
    for (const entry of readdirSync(join(root, folder), { withFileTypes: true })) {
      if (entry.isFile()) add(`${folder}/${entry.name}`);
    }
  }
  return files;
}

/**
 * The template file, as the path it renders to, that a rule from a repository's file belongs in: a rule file's own
 * name under .github/instructions/, or GENERAL_RULES for AGENTS.md, since the template never updates a project's
 * AGENTS.md.
 */
export function targetOf(path) {
  const name = /^\.claude\/rules\/([^/]+)\.md$/.exec(path)?.[1] ?? /^\.github\/instructions\/([^/]+?)(?:\.instructions)?\.md$/.exec(path)?.[1];
  return name === undefined ? GENERAL_RULES : `.github/instructions/${name}.instructions.md`;
}

/** The word sets of every rule line of the template's own files, which inTemplate compares a line with. */
export function templateRules(files) {
  return [...files.values()].flatMap(({ text }) => ruleLines(text).map(ruleWords));
}

/** True when a line's words reach RULE_THRESHOLD with a rule line of the template's own files. */
export function inTemplate(words, rules) {
  return rules.some((rule) => similarity(words, rule) >= RULE_THRESHOLD);
}

/** The rule lines of after that before doesn't hold, compared normalized, each once, in order. */
export function addedLines(before, after) {
  const known = new Set(ruleLines(before).map(normalize));
  const added = [];
  for (const line of ruleLines(after)) {
    const key = normalize(line);
    if (known.has(key)) continue;
    known.add(key);
    added.push(line);
  }
  return added;
}

/**
 * The key an issue's marker gives a line: a hash of its repository, path and text, so the marker quotes none of
 * them.
 */
export function lineKey(repo, path, line) {
  return createHash('sha256').update(`${repo.toLowerCase()}\n${path}\n${normalize(line)}`).digest('hex').slice(0, 16);
}

/**
 * The rules found in two or more repositories. Lines whose words reach RULE_THRESHOLD join one group, and so does each
 * line linked to either through such pairs. Each group keeps its lines in the order given; the groups come with the
 * most repositories first, then in the order of their first line.
 */
export function groupRules(lines) {
  const words = lines.map((line) => ruleWords(line.text));
  const parent = lines.map((_, index) => index);
  const root = (index) => (parent[index] === index ? index : (parent[index] = root(parent[index])));
  for (let i = 0; i < lines.length; i += 1) {
    for (let j = i + 1; j < lines.length; j += 1) {
      if (similarity(words[i], words[j]) >= RULE_THRESHOLD) parent[root(j)] = root(i);
    }
  }
  const groups = new Map();
  lines.forEach((line, index) => {
    const key = root(index);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(line);
  });
  const repoCount = (group) => new Set(group.map((line) => line.repo.toLowerCase())).size;
  return [...groups.values()].filter((group) => repoCount(group) >= 2).sort((a, b) => repoCount(b) - repoCount(a));
}

/**
 * The feedback issue that proposes a group's rule, as { title, body, keys }. It names and quotes only the repositories
 * privateRepos, a Set of lowercased names, doesn't hold: it counts each private one, never naming or quoting it. Its
 * template file is the one most of the public repositories' lines' files point to, GENERAL_RULES on a tie or when
 * every repository is private, so a private repository's file name never reaches the issue.
 */
export function proposalOf(group, files, privateRepos) {
  const shown = group.filter((line) => !privateRepos.has(line.repo.toLowerCase()));
  const counts = new Map();
  for (const line of shown) counts.set(targetOf(line.path), (counts.get(targetOf(line.path)) ?? 0) + 1);
  const most = Math.max(0, ...counts.values());
  const tied = [...counts].filter(([, count]) => count === most).map(([target]) => target).sort();
  const target = tied.length === 0 || tied.includes(GENERAL_RULES) ? GENERAL_RULES : tied[0];
  const name = target.split('/').at(-1);
  const source = files.get(target)?.source;
  const repos = [...new Map(group.map((line) => [line.repo.toLowerCase(), line.repo])).values()];
  const open = repos.filter((repo) => !privateRepos.has(repo.toLowerCase()));
  const hidden = repos.length - open.length;
  const words = (shown[0]?.text.toLowerCase().match(/[a-z][a-z0-9_.-]*[a-z0-9]/g) ?? [])
    .filter((word) => word.length >= 4 && !STOP_WORDS.has(word)).slice(0, 6);
  const title = `${name}: propose a rule ${repos.length} repositories added locally${words.length > 0 ? ` (${words.join(', ')})` : ''}`;
  const file = source !== undefined
    ? `\`${source}\``
    : `\`template/${target}\`, a new file, with a \`template/.claude/rules/${name.replace(/\.instructions\.md$/, '.md')}\` that points to it, as \`csharp.md\` does`;
  const others = hidden === 0 ? '' : `${open.length > 0 ? ', and ' : ''}${hidden} private ${hidden === 1 ? 'repository' : 'repositories'}, not named here`;
  const body = [
    `${repos.length} repositories each added a rule to their own instruction files since their last template update, and their lines state the same rule, as \`tools/repeated-rules.mjs\` judged it from their words. A rule in the template reaches every project.`,
    '',
    `- **Template file:** ${file}`,
    `- **Repositories:** ${open.map((repo) => `\`${repo}\``).join(', ')}${others}`,
    '',
    '## What the public repositories added',
    '',
    ...(shown.length === 0
      ? ['Every repository that added it is private, so nothing is quoted here: read the rule in each one.']
      : shown.map((line) => `- \`${line.repo}\`, \`${line.path}\`: ${line.text}`)),
    '',
    '## What to do',
    '',
    "Write the rule into the template file in the template's own words, or close this issue as not planned when it is one project's choice. This issue quotes nothing from a private repository (ADR-0902, ADR-0057).",
    '',
    `<!-- repeated-rules: ${group.map((line) => line.key).join(' ')} -->`,
  ];
  return { title, body: `${body.join('\n')}\n`, keys: group.map((line) => line.key) };
}

/** The line keys that the repeated-rules markers of an issue's body name. */
export function markerKeys(body) {
  return [...String(body ?? '').matchAll(/<!-- repeated-rules: ([0-9a-f ]+) -->/g)].flatMap((match) => match[1].split(' ').filter(Boolean));
}

/** A read that failed, which stops the tool before it prints or files anything. */
export class ReadError extends Error {}

// Decodes a file's bytes as UTF-8 and throws on a byte that isn't, so a file that isn't UTF-8 text fails its read.
const UTF8 = new TextDecoder('utf-8', { fatal: true });

/**
 * A repository's rule lines added since its last template update, as { repo, private, base, lines }, each line
 * { repo, path, text, key }; base is undefined, and lines empty, when no commit changed .copier-answers.yml. get(path)
 * answers { body }, { missing: true } for HTTP 404, or { why }. A repository whose visibility isn't false is private.
 * A failed read throws a ReadError; a file or folder that is missing reads as empty.
 */
export function readRepository(repo, get, files) {
  const must = (path) => {
    const read = get(path);
    if (read.why !== undefined || read.missing) throw new ReadError(`Couldn't read ${path}: ${read.why ?? 'HTTP 404'}`);
    return read.body;
  };
  const info = must(`repos/${repo}`);
  if (typeof info?.default_branch !== 'string' || info.default_branch === '') throw new ReadError(`Couldn't read repos/${repo}: the answer has no default branch`);
  const branch = encodeURIComponent(info.default_branch);
  const isPrivate = info.private !== false;
  const commitsPath = `repos/${repo}/commits?path=.copier-answers.yml&sha=${branch}&per_page=1`;
  const commits = must(commitsPath);
  if (!Array.isArray(commits)) throw new ReadError(`Couldn't read ${commitsPath}: the answer is not a list`);
  const base = commits[0]?.sha;
  if (typeof base !== 'string') return { repo, private: isPrivate, base: undefined, lines: [] };
  const optional = (path) => {
    const read = get(path);
    if (read.missing) return undefined;
    if (read.why !== undefined) throw new ReadError(`Couldn't read ${path}: ${read.why}`);
    return read.body;
  };
  const text = (path, ref) => {
    const at = `repos/${repo}/contents/${path.split('/').map(encodeURIComponent).join('/')}?ref=${ref}`;
    const body = optional(at);
    if (body === undefined) return '';
    if (body?.encoding !== 'base64' || typeof body.content !== 'string') throw new ReadError(`Couldn't read ${at}: the contents API sent no base64 text`);
    try {
      return UTF8.decode(Buffer.from(body.content, 'base64'));
    } catch {
      throw new ReadError(`Couldn't read ${at}: the file is not UTF-8 text`);
    }
  };
  const paths = ['AGENTS.md'];
  for (const folder of RULE_FOLDERS) {
    const at = `repos/${repo}/contents/${folder}?ref=${branch}`;
    const entries = optional(at);
    if (entries === undefined) continue;
    if (!Array.isArray(entries)) throw new ReadError(`Couldn't read ${at}: the answer is not a list`);
    for (const entry of entries) {
      const path = `${folder}/${entry?.name}`;
      if (entry?.type === 'file' && /\.md$/.test(path) && !files.has(path)) paths.push(path);
    }
  }
  const seen = new Set();
  const lines = [];
  for (const path of paths) {
    for (const line of addedLines(text(path, base), text(path, branch))) {
      if (seen.has(normalize(line))) continue;
      seen.add(normalize(line));
      lines.push({ repo, path, text: line, key: lineKey(repo, path, line) });
    }
  }
  return { repo, private: isPrivate, base, lines };
}

const USAGE = 'Usage: node tools/repeated-rules.mjs --repo <owner/name> --repo <owner/name> ... [--feedback-repo <owner/name>] [--file]';
// REPO is copied from tools/command-scorecard.mjs, whyFailed from tools/feedback-digest.mjs, and GH_TIMEOUT_MS and
// runGh from feedback-digest.mjs, command-scorecard.mjs, outside-contributions.mjs and kanban-board.mjs: a fix to one
// belongs in its twins.
const REPO = /^[A-Za-z0-9][A-Za-z0-9-]*\/(?!\.\.?$)[A-Za-z0-9._][A-Za-z0-9._-]*$/;
const OWN_PEOPLE = ['OWNER', 'MEMBER', 'COLLABORATOR'];
const PAGE_SIZE = 100;
// Why a gh call failed: its error output, or its exit code when it printed none.
const whyFailed = (result) => (result.stderr ?? '').trim() || `gh exited with code ${result.code}`;

export async function main(argv, { gh, log, files }) {
  let values;
  try {
    ({ values } = parseArgs({ args: argv, options: { repo: { type: 'string', multiple: true, default: [] }, 'feedback-repo': { type: 'string', default: 'NCodeGroup/project-template' }, file: { type: 'boolean', default: false }, help: { type: 'boolean', default: false } } }));
  } catch (error) {
    log(error.message);
    log(USAGE);
    return 1;
  }
  if (values.help) {
    log(USAGE);
    return 0;
  }
  const repos = values.repo;
  const feedbackRepo = values['feedback-repo'];
  const distinct = new Set(repos.map((repo) => repo.toLowerCase())).size === repos.length;
  if (repos.length < 2 || !distinct || !repos.every((repo) => REPO.test(repo)) || !REPO.test(feedbackRepo)) {
    log(USAGE);
    return 1;
  }
  if (gh(['auth', 'status', '--hostname', 'github.com']).code !== 0) {
    log("gh isn't signed in to github.com: run gh auth login.");
    return 1;
  }
  // One GET through gh api: { body } with the parsed JSON, { missing: true } for HTTP 404, or { why }.
  const get = (path) => {
    const result = gh(['api', path]);
    if (result.code !== 0) return /\(HTTP 404\)/.test(result.stderr ?? '') ? { missing: true } : { why: whyFailed(result) };
    try {
      return { body: JSON.parse(result.stdout) };
    } catch {
      return { why: 'an answer that is not JSON' };
    }
  };
  const template = files ?? templateFiles();
  const known = templateRules(template);
  let read;
  let groups;
  const proposed = new Map();
  try {
    read = repos.map((repo) => readRepository(repo, get, template));
    groups = groupRules(read.flatMap((state) => state.lines).filter((line) => !inTemplate(ruleWords(line.text), known)));
    let login;
    if (groups.length > 0) {
      const user = get('user');
      if (user.why !== undefined || user.missing) throw new ReadError(`Couldn't read user: ${user.why ?? 'HTTP 404'}`);
      if (typeof user.body?.login !== 'string' || user.body.login === '') throw new ReadError("Couldn't read user: the answer has no login");
      login = user.body.login;
    }
    for (let page = 1; groups.length > 0; page += 1) {
      const at = `repos/${feedbackRepo}/issues?labels=feedback&state=all&per_page=${PAGE_SIZE}&page=${page}`;
      const answer = get(at);
      if (answer.why !== undefined || answer.missing) throw new ReadError(`Couldn't read ${at}: ${answer.why ?? 'HTTP 404'}`);
      if (!Array.isArray(answer.body)) throw new ReadError(`Couldn't read ${at}: the answer is not a list`);
      for (const issue of answer.body) {
        const own = OWN_PEOPLE.includes(issue?.author_association) || (login !== undefined && issue?.user?.login === login);
        if (!own || issue?.pull_request) continue;
        for (const key of markerKeys(issue.body)) if (!proposed.has(key)) proposed.set(key, issue.html_url);
      }
      if (answer.body.length < PAGE_SIZE) break;
    }
  } catch (error) {
    if (!(error instanceof ReadError)) throw error;
    log(error.message);
    log('Stopped: a read failed, so nothing is printed or filed.');
    return 1;
  }
  const privateRepos = new Set(read.filter((state) => state.private).map((state) => state.repo.toLowerCase()));
  log('# Repeated rules');
  log('');
  for (const state of read) {
    log(state.base === undefined
      ? `- ${state.repo}: no commit changed .copier-answers.yml, so there is no template update to read from`
      : `- ${state.repo}: ${state.lines.length} rule lines added since ${state.base.slice(0, 7)}, its last template update`);
  }
  if (groups.length === 0) {
    log('');
    log('No rule was added in two or more repositories.');
  }
  const fresh = [];
  for (const group of groups) {
    const proposal = proposalOf(group, template, privateRepos);
    const earlier = proposal.keys.map((key) => proposed.get(key)).find((url) => url !== undefined);
    log('');
    if (earlier !== undefined) {
      log(`Already proposed in ${earlier}: ${proposal.title}`);
      continue;
    }
    log(`## ${proposal.title}`);
    log('');
    log(proposal.body.trimEnd());
    fresh.push(proposal);
  }
  if (!values.file) return 0;
  for (const proposal of fresh) {
    const issue = { title: proposal.title, body: proposal.body, labels: ['feedback'] };
    const path = `repos/${feedbackRepo}/issues`;
    let filed = gh(['api', path, '--input', '-'], JSON.stringify({ ...issue, type: 'Task' }));
    if (filed.code !== 0 && /\btype\b/i.test(filed.stderr ?? '')) filed = gh(['api', path, '--input', '-'], JSON.stringify(issue));
    if (filed.code !== 0) {
      log(`Couldn't file "${proposal.title}" in ${feedbackRepo}: ${whyFailed(filed)}`);
      return 1;
    }
    let url;
    try {
      url = JSON.parse(filed.stdout)?.html_url;
    } catch {
      url = undefined;
    }
    log(`Filed: ${url ?? `${proposal.title} in ${feedbackRepo}`}`);
  }
  return 0;
}

// How long one gh call may take before it is stopped and fails.
const GH_TIMEOUT_MS = 120000;

/**
 * Runs gh with the argument array through spawn (spawnSync, or a stand-in in the tests), with input on its standard
 * input, and returns { code, stdout, stderr }. A call that can't start, times out or is stopped by a signal fails.
 */
export function runGh(args, input, spawn = spawnSync) {
  const result = spawn('gh', args, { encoding: 'utf8', input, timeout: GH_TIMEOUT_MS, maxBuffer: 64 * 1024 * 1024 });
  const stdout = result.stdout ?? '';
  if (result.error?.code === 'ETIMEDOUT') return { code: 1, stdout, stderr: `gh timed out after ${GH_TIMEOUT_MS / 1000} s` };
  if (result.error) return { code: 1, stdout, stderr: result.error.message };
  if (result.signal) return { code: 1, stdout, stderr: `gh was stopped by ${result.signal}` };
  return { code: result.status ?? 1, stdout, stderr: result.stderr ?? '' };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = await main(process.argv.slice(2), { gh: (args, input) => runGh(args, input), log: (line) => console.log(line) });
}
