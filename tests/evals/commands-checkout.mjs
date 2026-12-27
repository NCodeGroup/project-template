#!/usr/bin/env node
/**
 * Check out the commit whose commands an eval run takes, for the Evals workflow's commands-ref input.
 *
 *     node tests/evals/commands-checkout.mjs --ref <commit> --into <folder> [--branch <ref>]
 *
 * The workflow's job can sign in to Claude, and the commands an eval runs are instructions to a session with its tools
 * allowed, so it takes them only from a commit the default branch holds: <commit> is 7 to 40 hexadecimal digits,
 * never a branch or a tag, and `git merge-base --is-ancestor` finds it in the history of <ref>, origin/main unless
 * --branch names another. It adds a detached worktree of that commit at <folder>, which tests/evals/Invoke-Evals.ps1
 * then takes as -TemplateRoot, prints the commit's full id, and adds a line that names it to the GitHub step summary
 * when there is one. It exits 1, saying why, and adds no worktree, when the commit isn't one or a git call fails, and 2
 * when an argument is wrong. It needs Node.js and Git alone: no packages.
 */
import { spawnSync } from 'node:child_process';
import { appendFileSync } from 'node:fs';
import process from 'node:process';
import { parseArgs } from 'node:util';

const COMMIT = /^[0-9a-f]{7,40}$/;

function stop(message, code = 1) {
  console.error(`commands-checkout: ${message}`);
  process.exit(code);
}

// Runs git and gives its exit code and its trimmed output; a call that can't start stops the script.
function git(...args) {
  const run = spawnSync('git', args, { encoding: 'utf8' });
  if (run.error) stop(`git can't run: ${run.error.message}`);
  return { code: run.status, out: run.stdout.trim(), error: run.stderr.trim() };
}

let options;
try {
  options = parseArgs({
    options: { ref: { type: 'string' }, into: { type: 'string' }, branch: { type: 'string', default: 'origin/main' } },
  }).values;
} catch (error) {
  stop(error.message, 2);
}
if (!options.ref || !options.into) stop('--ref and --into are both needed.', 2);
if (!COMMIT.test(options.ref)) stop(`'${options.ref}' is no commit id of 7 to 40 lowercase hexadecimal digits.`, 2);

const branch = git('rev-parse', '--verify', '--quiet', `${options.branch}^{commit}`);
if (branch.code !== 0) stop(`${options.branch} names no commit here.`);
const commit = git('rev-parse', '--verify', '--quiet', `${options.ref}^{commit}`);
if (commit.code !== 0) stop(`${options.ref} names no commit here, or more than one.`);
// A branch or a tag can have a name of hexadecimal digits, and git reads it before a commit id.
if (!commit.out.startsWith(options.ref)) stop(`${options.ref} is the name of a branch or a tag, not a commit id.`);
const held = git('merge-base', '--is-ancestor', commit.out, branch.out);
if (held.code === 1) stop(`${commit.out} isn't in the history of ${options.branch}, so its commands aren't reviewed.`);
if (held.code !== 0) stop(`git merge-base failed: ${held.error}`);
const added = git('worktree', 'add', '--quiet', '--detach', options.into, commit.out);
if (added.code !== 0) stop(`git worktree add failed: ${added.error}`);
console.log(commit.out);
if (process.env.GITHUB_STEP_SUMMARY) {
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, `The commands are those of commit \`${commit.out}\`.\n\n`);
}
