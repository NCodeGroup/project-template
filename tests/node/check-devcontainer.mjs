// Checks that a rendered project's dev container runs the steps its Copilot setup runs (the template's ADR-0062):
// node check-devcontainer.mjs <project folder>. For each step of the copilot-setup-steps job in
// .github/workflows/copilot-setup-steps.yml:
// - an action, its uses: before the @, needs the stand-in MIRRORS names: a line of .template/Initialize-DevContainer.ps1
//   or .devcontainer/Dockerfile that starts with the given text, with the step's with: inputs the stand-in assumes, or
//   nothing for an action the container doesn't need; any other action is a problem;
// - each line of a run: script, apart from blank lines and comments, needs a line of the script that is the same once
//   trimmed;
// - a step whose if: is hashFiles(<patterns>) != '' needs the line "if (Test-HashFiles <patterns>) {" in the script, and
//   any other if: is a problem.
// Prints one line per problem, naming the step, and exits 1; exits 0 when there is none. tests/Test-Template.ps1 runs it
// on every render that has the Copilot setup, and on fixtures first.
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import YAML from 'yaml';

const MIRRORS = {
  // The container opens the repository itself.
  'actions/checkout': null,
  // A cache of the packages the script restores anyway.
  'actions/cache': null,
  './.github/actions/install-dotnet': { file: 'script', line: './build/Install-Dotnet.ps1 ' },
  'actions/setup-node': { file: 'script', line: './.template/Initialize-Nvs.ps1', with: { 'node-version-file': '.node-version' } },
  'oven-sh/setup-bun': { file: 'script', line: 'npm install --global $bun' },
  'pnpm/action-setup': { file: 'script', line: 'npm install --global $pnpm' },
  'actions/setup-python': { file: 'dockerfile', line: 'FROM mcr.microsoft.com/devcontainers/python:3@', with: { 'python-version': '3.x' } },
};
const FILES = { script: '.template/Initialize-DevContainer.ps1', dockerfile: '.devcontainer/Dockerfile' };

const project = process.argv[2];
if (!project) {
  console.error('Usage: node check-devcontainer.mjs <project folder>');
  process.exit(2);
}
const problems = [];
const read = (path) => {
  const full = join(project, path);
  if (existsSync(full)) return readFileSync(full, 'utf8');
  problems.push(`${path} is missing`);
  return '';
};
const workflow = YAML.parse(read('.github/workflows/copilot-setup-steps.yml') || '{}', { logLevel: 'error' }) ?? {};
const lines = {};
for (const [key, path] of Object.entries(FILES)) lines[key] = read(path).split(/\r?\n/).map((line) => line.trim());
const steps = workflow.jobs?.['copilot-setup-steps']?.steps;
if (!Array.isArray(steps) || steps.length === 0) problems.push('copilot-setup-steps.yml has no copilot-setup-steps job with steps');

for (const [index, step] of (Array.isArray(steps) ? steps : []).entries()) {
  const name = `step ${index + 1} (${step?.name || step?.uses || step?.id || 'unnamed'})`;
  if (typeof step?.uses === 'string') {
    const action = step.uses.split('@')[0];
    if (!(action in MIRRORS)) {
      problems.push(`${name}: the dev container has no stand-in for ${action}; add one to ${FILES.script} or ${FILES.dockerfile} and to MIRRORS in tests/node/check-devcontainer.mjs`);
    } else if (MIRRORS[action]) {
      const mirror = MIRRORS[action];
      if (!lines[mirror.file].some((line) => line.startsWith(mirror.line))) problems.push(`${name}: ${FILES[mirror.file]} has no line that starts with ${mirror.line.trim()}`);
      for (const [input, value] of Object.entries(mirror.with ?? {})) {
        if (String(step.with?.[input]) !== value) problems.push(`${name}: its ${input} is ${step.with?.[input]}, and the dev container's stand-in assumes ${value}`);
      }
    }
  }
  if (typeof step?.run === 'string') {
    for (const runLine of step.run.split(/\r?\n/).map((line) => line.trim())) {
      if (runLine && !runLine.startsWith('#') && !lines.script.includes(runLine)) problems.push(`${name}: ${FILES.script} doesn't run ${runLine}`);
    }
  }
  if (step?.if !== undefined) {
    const condition = /^hashFiles\((.+)\)\s*!=\s*''$/.exec(String(step.if).trim());
    if (!condition) problems.push(`${name}: its if: ${step.if} has no stand-in; ${FILES.script} mirrors only hashFiles(...) != ''`);
    else if (!lines.script.includes(`if (Test-HashFiles ${condition[1].trim()}) {`)) problems.push(`${name}: ${FILES.script} doesn't test Test-HashFiles ${condition[1].trim()} before the step's commands`);
  }
}

for (const problem of problems) console.log(problem);
process.exit(problems.length ? 1 : 0);
