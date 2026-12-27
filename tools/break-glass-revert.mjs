#!/usr/bin/env node
/**
 * Merge one urgent revert past the merge gate, as ADR-0952 says. Only a person runs it, in a terminal of their own.
 *
 *     node tools/break-glass-revert.mjs --repo <owner>/<name> --pull-request <number> --reason "<why it can't wait>"
 *         [--dry-run]
 *     node tools/break-glass-revert.mjs --repo <owner>/<name> --restore
 *
 * The first form refuses the pull request unless it is open, ready for review, comes from a branch of the repository
 * itself and goes into its default branch, every commit in it is the exact revert of a commit on that branch, checked
 * by making each revert again with Git, and every required check passed on its head. It then shows what it does and
 * waits for the pull request's name to be typed. It adds a bypass for repository admins that works only through a pull
 * request to each of the repository's own rulesets on the default branch, merges the pull request, removes the bypass,
 * also when a step fails or Ctrl+C stops it, reads each ruleset back and files an issue that records why. --dry-run
 * stops before the question and changes nothing.
 *
 * --restore removes a bypass that an interrupted run left, and nothing else.
 *
 * It needs Node.js, Git 2.40 or later, and gh signed in as an admin of the repository. It exits 0 when it is done, 1
 * when it refuses or the merge fails, 2 for a wrong argument, and 3 when a bypass may still be on a ruleset, which it
 * then names with the command that removes it.
 */
import { spawnSync } from 'node:child_process';
import { mkdtempSync, realpathSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import process from 'node:process';
import { createInterface } from 'node:readline/promises';
import { fileURLToPath } from 'node:url';
import { isDeepStrictEqual, parseArgs } from 'node:util';

// GitHub's repository role 5 is admin.
export const BYPASS = { actor_id: 5, actor_type: 'RepositoryRole', bypass_mode: 'pull_request' };
const PASSED = new Set(['success', 'neutral', 'skipped']);
// Set in a session an agent or a workflow runs, where nobody is there to decide.
// VS Code's agent terminals set AI_AGENT and COPILOT_AGENT.
const AGENT_VARIABLES = ['CLAUDECODE', 'COPILOT_AGENT_SESSION_ID', 'COPILOT_AGENT', 'AI_AGENT', 'GITHUB_ACTIONS', 'CI'];

// How long a call may take, in milliseconds, before it is ended and counts as failed: a hang must not keep a bypass on.
const TIMEOUTS = { gh: 2 * 60 * 1000, git: 15 * 60 * 1000 };
// The exit code of a call that gave none: never 1, which git uses to say no.
const NO_ANSWER = 128;

export class Refusal extends Error {}
class UsageError extends Error {}

// A call that can't run, takes too long or is killed is a failed answer, never an error, so the cleanup goes on.
export function command(file, args, input, timeout = TIMEOUTS[file]) {
  const run = spawnSync(file, args, { encoding: 'utf8', input, maxBuffer: 256 * 1024 * 1024, timeout, killSignal: 'SIGKILL' });
  if (run.error) {
    const why = run.error.code === 'ETIMEDOUT' ? `gave no answer in ${timeout / 1000} seconds` : `can't run: ${run.error.message}`;
    return { code: NO_ANSWER, out: '', error: `${file} ${why}` };
  }
  return { code: run.status ?? NO_ANSWER, out: run.stdout, error: run.stderr.trim() };
}

async function askInTerminal(question) {
  const terminal = createInterface({ input: process.stdin, output: process.stdout });
  try {
    return await terminal.question(question);
  } finally {
    terminal.close();
  }
}

// A person is there only when both streams are a terminal and nothing says an agent or a workflow runs the session.
export function isAttended(env, input, output) {
  return input.isTTY === true && output.isTTY === true && !AGENT_VARIABLES.some((name) => env[name]);
}

export function systemIo() {
  return {
    gh: (args, input) => command('gh', args, input),
    git: (args) => command('git', args),
    ask: askInTerminal,
    log: (line) => console.log(line),
    sleep: (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
    attended: isAttended(process.env, process.stdin, process.stdout),
    remote: (repo) => `https://github.com/${repo}.git`,
  };
}

function readArguments(argv) {
  let values;
  try {
    ({ values } = parseArgs({
      args: argv,
      options: {
        repo: { type: 'string' }, 'pull-request': { type: 'string' }, reason: { type: 'string' },
        'dry-run': { type: 'boolean', default: false }, restore: { type: 'boolean', default: false },
      },
    }));
  } catch (error) {
    throw new UsageError(error.message);
  }
  if (!/^[A-Za-z0-9][A-Za-z0-9-]*\/[A-Za-z0-9._-]+$/.test(values.repo ?? '')) throw new UsageError('--repo takes <owner>/<name>.');
  if (values.restore) {
    if (values['pull-request'] || values.reason || values['dry-run']) throw new UsageError('--restore takes --repo alone.');
    return { repo: values.repo, restore: true };
  }
  if (!/^[1-9][0-9]*$/.test(values['pull-request'] ?? '')) throw new UsageError('--pull-request takes a number.');
  const reason = (values.reason ?? '').trim();
  if (!reason) throw new UsageError('--reason says why the revert can\'t wait for the gate.');
  return { repo: values.repo, number: Number(values['pull-request']), reason, dryRun: values['dry-run'] };
}

// A read that fails answers nothing, so it refuses, naming the call.
function read(io, path) {
  const answer = io.gh(['api', path]);
  if (answer.code !== 0) throw new Refusal(`gh api ${path} failed: ${answer.error}`);
  try {
    return JSON.parse(answer.out);
  } catch {
    throw new Refusal(`gh api ${path} answered no JSON.`);
  }
}

function readPages(io, path, items = (page) => page) {
  const all = [];
  for (let page = 1; ; page += 1) {
    const list = items(read(io, `${path}${path.includes('?') ? '&' : '?'}per_page=100&page=${page}`));
    if (!Array.isArray(list)) throw new Refusal(`gh api ${path} answered no list.`);
    all.push(...list);
    if (list.length < 100) return all;
  }
}

function write(io, method, path, body) {
  return io.gh(['api', '-X', method, path, '--input', '-'], JSON.stringify(body));
}

function readRepository(io, repo) {
  const info = read(io, `repos/${repo}`);
  if (info.permissions?.admin !== true) throw new Refusal(`gh isn't signed in as an admin of ${repo}, who alone can change its rulesets.`);
  return info;
}

// The repository's own active rulesets that hold a rule on the default branch, and the ids of the organization's.
function readRulesets(io, repo, rules) {
  const ids = new Set(rules.filter((rule) => rule.ruleset_source_type === 'Repository').map((rule) => rule.ruleset_id));
  return [...ids].map((id) => {
    const ruleset = read(io, `repos/${repo}/rulesets/${id}`);
    if (!Array.isArray(ruleset.bypass_actors)) throw new Refusal(`GitHub doesn't show the bypass list of '${ruleset.name}'.`);
    return ruleset;
  });
}

const isOurs = (actor) => actor.actor_id === BYPASS.actor_id && actor.actor_type === BYPASS.actor_type && actor.bypass_mode === BYPASS.bypass_mode;

// Every commit of the pull request must be the exact revert of a commit the default branch holds: its message names
// that commit, as git revert and GitHub's Revert button write it, and its tree is the one Git makes by taking that
// commit's change out of the revert's parent. The message is only the claim; the tree is the proof.
export function readReverts(io, repo, number, branch, head) {
  const folder = mkdtempSync(join(tmpdir(), 'break-glass-'));
  try {
    const clone = join(folder, 'repo.git');
    const credentials = ['-c', 'credential.helper=', '-c', 'credential.helper=!gh auth git-credential'];
    const git = (...args) => io.git(['--git-dir', clone, ...args]);
    const must = (what, answer) => {
      if (answer.code !== 0) throw new Refusal(`${what} failed: ${answer.error || answer.out.trim()}`);
      return answer.out.trim();
    };
    // Exit 1 is git's no. Any other failure is a failed read, which answers nothing.
    const says = (what, answer) => {
      if (answer.code !== 1) must(what, answer);
      return answer.code === 0;
    };
    must('git init', io.git(['init', '--quiet', '--bare', clone]));
    must('git fetch', io.git([...credentials, '--git-dir', clone, 'fetch', '--quiet', '--no-tags', io.remote(repo),
      `+refs/heads/${branch}:refs/heads/base`, `+refs/pull/${number}/head:refs/heads/head`]));
    if (must('git rev-parse', git('rev-parse', 'refs/heads/head')) !== head) throw new Refusal(`The head of #${number} moved while it was read: run this again.`);
    const commits = must('git rev-list', git('rev-list', '--reverse', 'refs/heads/base..refs/heads/head')).split('\n').filter(Boolean);
    if (!commits.length) throw new Refusal(`#${number} holds no commit that ${branch} lacks.`);
    return commits.map((commit) => {
      const short = commit.slice(0, 12);
      const parents = must('git rev-list', git('rev-list', '--parents', '-n', '1', commit)).split(' ').slice(1);
      if (parents.length !== 1) throw new Refusal(`${short} is a merge, not a revert.`);
      const named = [...must('git log', git('log', '-1', '--format=%B', commit)).matchAll(/This reverts commit ([0-9a-f]{40})\b/g)];
      if (named.length !== 1) throw new Refusal(`The message of ${short} doesn't name one commit it reverts, as 'This reverts commit <id>'.`);
      const reverted = named[0][1];
      const held = says('git cat-file', git('cat-file', '-e', reverted))
        && says('git merge-base', git('merge-base', '--is-ancestor', reverted, 'refs/heads/base'));
      if (!held) throw new Refusal(`${short} reverts ${reverted.slice(0, 12)}, which isn't on ${branch}.`);
      const before = git('rev-parse', '--verify', '--quiet', `${reverted}^1`);
      if (!says('git rev-parse', before)) throw new Refusal(`${reverted.slice(0, 12)} has no parent to go back to.`);
      const again = git('merge-tree', '--write-tree', `--merge-base=${reverted}`, parents[0], before.out.trim());
      const tree = must('git rev-parse', git('rev-parse', `${commit}^{tree}`));
      if (!says('git merge-tree', again) || again.out.trim() !== tree) throw new Refusal(`${short} isn't the exact revert of ${reverted.slice(0, 12)}: it changes something else, or leaves something out.`);
      return { commit, reverted };
    });
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
}

// Each required check must have passed on the head, its newest run counting: a revert the checks refuse isn't safe to
// merge past the gate, and a branch that requires none has nothing that shows it is.
export function readChecks(io, repo, rules, head) {
  const required = new Map();
  for (const rule of rules.filter((entry) => entry.type === 'required_status_checks')) {
    for (const check of rule.parameters?.required_status_checks ?? []) required.set(`${check.context}\n${check.integration_id ?? ''}`, check);
  }
  if (!required.size) throw new Refusal('The default branch requires no check, so nothing shows that the revert works.');
  const runs = readPages(io, `repos/${repo}/commits/${head}/check-runs?filter=latest`, (page) => page.check_runs);
  const statuses = readPages(io, `repos/${repo}/commits/${head}/statuses`);
  const failing = [];
  for (const { context, integration_id: app } of required.values()) {
    const run = runs.filter((entry) => entry.name === context && (!app || entry.app?.id === app)).sort((a, b) => b.id - a.id)[0];
    const status = app ? undefined : statuses.filter((entry) => entry.context === context).sort((a, b) => b.id - a.id)[0];
    const state = run ? run.conclusion ?? run.status : status?.state ?? 'no run';
    if (!PASSED.has(state)) failing.push(`${context} (${state})`);
  }
  if (failing.length) throw new Refusal(`Required checks that haven't passed on ${head.slice(0, 12)}: ${failing.join(', ')}.`);
  return [...required.values()].map((check) => check.context);
}

function readPullRequest(io, repo, number, branch) {
  const pull = read(io, `repos/${repo}/pulls/${number}`);
  if (pull.state !== 'open') throw new Refusal(`#${number} isn't open.`);
  if (pull.draft) throw new Refusal(`#${number} is a draft: mark it ready for review.`);
  if (pull.base?.ref !== branch) throw new Refusal(`#${number} goes into ${pull.base?.ref}, not into ${branch}.`);
  if (pull.head?.repo?.full_name?.toLowerCase() !== repo.toLowerCase()) throw new Refusal(`#${number} comes from another repository.`);
  if (pull.mergeable === false) throw new Refusal(`#${number} conflicts with ${branch}.`);
  return pull;
}

function chooseMethod(info, rules) {
  let methods = ['merge', 'squash', 'rebase'].filter((method) => info[{ merge: 'allow_merge_commit', squash: 'allow_squash_merge', rebase: 'allow_rebase_merge' }[method]] === true);
  for (const rule of rules.filter((entry) => entry.type === 'pull_request' && entry.parameters?.allowed_merge_methods)) {
    methods = methods.filter((method) => rule.parameters.allowed_merge_methods.includes(method));
  }
  if (!methods.length) throw new Refusal('The repository and its rulesets allow no merge method in common.');
  return methods[0];
}

// Takes the bypass off each ruleset, trying three times, and reads each one back: it counts as off only when that read
// shows no bypass, and as whole only when its rules are those read before.
async function removeBypass(io, repo, rulesets) {
  const left = [];
  for (const ruleset of rulesets) {
    const path = `repos/${repo}/rulesets/${ruleset.id}`;
    let problem = '';
    for (let attempt = 1; attempt <= 3; attempt += 1) {
      // The write stays in the try, so whatever it throws, the other rulesets and the record still get their turn.
      try {
        const answer = write(io, 'PUT', path, { bypass_actors: ruleset.bypass_actors });
        const now = read(io, path);
        if (isDeepStrictEqual(now.bypass_actors, ruleset.bypass_actors)) {
          problem = isDeepStrictEqual(now.rules, ruleset.rules) ? '' : 'its rules are no longer those read before';
          break;
        }
        problem = `its bypass is still on (${answer.error || 'GitHub kept it'})`;
      } catch (error) {
        problem = error.message;
      }
      if (attempt < 3) await io.sleep(2000 * attempt);
    }
    if (problem) left.push({ ruleset, problem });
    else io.log(`'${ruleset.name}': no bypass, read back.`);
  }
  for (const { ruleset, problem } of left) {
    io.log(`WARNING: '${ruleset.name}': ${problem}. Run: node tools/break-glass-revert.mjs --repo ${repo} --restore`);
    io.log(`  or take the bypass off at https://github.com/${repo}/settings/rules/${ruleset.id}`);
  }
  return left;
}

// Where the issue GitHub just made is. An answer without its address still means the issue is there.
function issueAddress(out, repo, title) {
  try {
    const url = JSON.parse(out).html_url;
    if (url) return url;
  } catch {
    // Said below.
  }
  return `https://github.com/${repo}/issues, under the title '${title}': GitHub's answer didn't give its address`;
}

function fileIssue(io, repo, title, body) {
  const path = `repos/${repo}/issues`;
  for (const extra of [{ type: 'Task' }, {}]) {
    const answer = write(io, 'POST', path, { title, body, ...extra });
    if (answer.code === 0) {
      io.log(`Recorded in ${issueAddress(answer.out, repo, title)}`);
      return true;
    }
    io.log(`gh api -X POST ${path} failed: ${answer.error}`);
  }
  io.log(`File this issue by hand:\n\n${title}\n\n${body}`);
  return false;
}

async function restore(io, repo) {
  const info = readRepository(io, repo);
  const rules = readPages(io, `repos/${repo}/rules/branches/${encodeURIComponent(info.default_branch)}`);
  const open = readRulesets(io, repo, rules).filter((ruleset) => ruleset.bypass_actors.some(isOurs));
  if (!open.length) {
    io.log('No ruleset holds the bypass this script adds.');
    return 0;
  }
  const clean = open.map((ruleset) => ({ ...ruleset, bypass_actors: ruleset.bypass_actors.filter((actor) => !isOurs(actor)) }));
  return (await removeBypass(io, repo, clean)).length ? 3 : 0;
}

async function merge(io, options) {
  const { repo, number, reason } = options;
  const info = readRepository(io, repo);
  const branch = info.default_branch;
  const login = read(io, 'user').login;
  const pull = readPullRequest(io, repo, number, branch);
  const head = pull.head.sha;
  const rules = readPages(io, `repos/${repo}/rules/branches/${encodeURIComponent(branch)}`);
  const rulesets = readRulesets(io, repo, rules);
  if (!rulesets.length) throw new Refusal(`No ruleset of ${repo} itself protects ${branch}, so there is no gate here to pass.`);
  const held = rulesets.filter((ruleset) => ruleset.bypass_actors.length);
  if (held.length) throw new Refusal(`'${held[0].name}' has a bypass already. When an interrupted run left it, run: node tools/break-glass-revert.mjs --repo ${repo} --restore`);
  const method = chooseMethod(info, rules);
  const checks = readChecks(io, repo, rules, head);
  const reverts = readReverts(io, repo, number, branch, head);

  const list = reverts.map(({ commit, reverted }) => `- \`${commit}\` reverts \`${reverted}\``).join('\n');
  io.log(`#${number} ${pull.title}\n${list}\nRequired checks passed on ${head}: ${checks.join(', ')}`);
  io.log(`This adds a bypass for admins to ${rulesets.map((ruleset) => `'${ruleset.name}'`).join(', ')}, merges #${number} (${method}), and takes the bypass off again.`);
  if (options.dryRun) return 0;
  const name = `${repo}#${number}`;
  if ((await io.ask(`Type ${name} to merge it past the gate: `)).trim() !== name) throw new Refusal('Not confirmed: nothing changed.');

  let merged = false;
  let left = [];
  let problem = '';
  const added = [];
  try {
    for (const ruleset of rulesets) {
      // Listed before the write, so a write whose answer was lost is undone too.
      added.push(ruleset);
      const answer = write(io, 'PUT', `repos/${repo}/rulesets/${ruleset.id}`, { bypass_actors: [BYPASS] });
      if (answer.code !== 0) throw new Refusal(`The bypass couldn't be added to '${ruleset.name}': ${answer.error}`);
    }
    const answer = io.gh(['pr', 'merge', String(number), '--repo', repo, '--admin', `--${method}`, '--match-head-commit', head]);
    // The pull request itself says whether it merged, whatever the command answered.
    for (let attempt = 1; attempt <= 5 && !merged; attempt += 1) {
      if (attempt > 1) await io.sleep(2000);
      merged = read(io, `repos/${repo}/pulls/${number}`).merged === true;
      if (!merged && answer.code !== 0) break;
    }
    if (!merged) problem = answer.error || 'GitHub accepted the merge and #' + number + ' still isn\'t merged';
  } catch (error) {
    problem = error.message;
  } finally {
    left = await removeBypass(io, repo, added);
  }
  io.log(merged ? `#${number} is merged.` : `#${number} isn't known to be merged: ${problem}`);
  const outcome = merged ? `merged it (${method})` : `didn't see it merge: ${problem}`;
  const bypass = left.length ? `**It may still be on ${left.map(({ ruleset }) => `\`${ruleset.name}\``).join(', ')}.** Take it off with \`node tools/break-glass-revert.mjs --repo ${repo} --restore\`.` : 'It is off again, as each ruleset read back shows.';
  const body = [
    `${login} ran the break-glass revert (ADR-0952) on #${number} and ${outcome}.`,
    `## Why\n\n${reason}`,
    `## What it reverts\n\n${list}`,
    `## Checks\n\nEach required check passed on the head \`${head}\`: ${checks.map((check) => `\`${check}\``).join(', ')}. The review's approval, the open conversations and the merge queue were passed over.`,
    `## The bypass\n\n${rulesets.map((ruleset) => `\`${ruleset.name}\``).join(', ')} let repository admins merge through a pull request while this ran. ${bypass}`,
    '## Left to do\n\n- Answer what the review said on the pull request.\n- File the gap that let the defect in, as ADR-0064 decision 5 says.\n- Close this issue once both are done.',
  ].join('\n\n') + '\n';
  const recorded = fileIssue(io, repo, `Break-glass: #${number} ${merged ? 'merged' : 'tried'} past the merge gate`, body);
  if (left.length) return 3;
  return merged && recorded ? 0 : 1;
}

export async function run(argv, io) {
  try {
    const options = readArguments(argv);
    if (!io.attended) throw new Refusal('Only a person runs this, in a terminal of their own: no agent, workflow or pipe.');
    return options.restore ? await restore(io, options.repo) : await merge(io, options);
  } catch (error) {
    if (error instanceof UsageError) {
      io.log(`break-glass-revert: ${error.message}`);
      return 2;
    }
    if (error instanceof Refusal) {
      io.log(`break-glass-revert: ${error.message}`);
      return 1;
    }
    throw error;
  }
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  // Ctrl+C reaches the command that runs, which fails; this process goes on, so it still takes the bypass off.
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(signal, () => {});
  process.exitCode = await run(process.argv.slice(2), systemIo());
}
