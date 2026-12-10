import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { overLimits, summarize } from './ci-timing.mjs';

const script = fileURLToPath(new URL('./ci-timing.mjs', import.meta.url));
const at = (second) => new Date(Date.UTC(2026, 0, 1, 0, 0, second)).toISOString();

// A job created at `created`, started at `start` and ended at `end` seconds, whose longest step takes `work` seconds.
function job(name, created, start, end, work, extra = {}) {
  return {
    name,
    created_at: at(created),
    started_at: at(start),
    completed_at: at(end),
    conclusion: 'success',
    steps: [
      { name: 'Set up job', started_at: at(start), completed_at: at(start + 2) },
      { name: 'Run the suite', started_at: at(start + 2), completed_at: at(start + 2 + work) },
    ],
    ...extra,
  };
}

const answer = (jobs) => ({ total_count: jobs.length, jobs });
const run = answer([job('slow', 0, 10, 110, 90), job('quick', 0, 0, 30, 20), job('late', 0, 40, 80, 30)]);

test('summarize counts the wall time, runner seconds, setup, longest jobs and queue', () => {
  const summary = summarize(run);
  assert.equal(summary.jobs, 3);
  assert.equal(summary.wall, 110);
  assert.equal(summary.runner, 100 + 30 + 40);
  assert.equal(summary.setup, 10 + 10 + 10);
  assert.equal(summary.maxQueue, 40);
  assert.deepEqual(summary.longest, [{ name: 'slow', seconds: 100 }, { name: 'late', seconds: 40 }, { name: 'quick', seconds: 30 }]);
});

test('summarize leaves out a skipped job and one that never ran', () => {
  const skipped = job('skipped', 0, 0, 500, 1, { conclusion: 'skipped' });
  const waiting = job('waiting', 0, 0, 0, 1, { started_at: null, completed_at: null });
  const summary = summarize(answer([job('only', 0, 0, 20, 10), skipped, waiting]));
  assert.equal(summary.jobs, 1);
  assert.equal(summary.wall, 20);
});

test('summarize refuses an answer that is one page of several, and one that is no jobs answer', () => {
  assert.throws(() => summarize({ total_count: 150, jobs: run.jobs }), /holds 3 of 150 jobs/);
  assert.throws(() => summarize({ message: 'Not Found' }), /not the jobs of a run/);
  assert.throws(() => summarize(answer([])), /no job that ran/);
});

test('overLimits names each limit the run is over and none it is within', () => {
  const summary = summarize(run);
  assert.deepEqual(overLimits(summary, { maxWall: 110, maxJob: 100 }), []);
  assert.equal(overLimits(summary, { maxWall: 109 }).length, 1);
  assert.match(overLimits(summary, { maxJob: 99 })[0], /"slow" took 100s, over --max-job 99s/);
  assert.equal(overLimits(summary, { maxWall: 1, maxJob: 1 }).length, 2);
});

test('the command exits 0 within the limits, 1 over one and 2 for a file or option it cannot use', () => {
  const folder = mkdtempSync(join(tmpdir(), 'ci-timing-'));
  try {
    const file = join(folder, 'jobs.json');
    writeFileSync(file, JSON.stringify(run));
    const exec = (...args) => spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });
    const within = exec(file, '--max-wall', '110', '--max-job', '100');
    assert.equal(within.status, 0, within.stderr);
    assert.match(within.stdout, /3 jobs, wall 110s, runner 170s \(setup 30s\), max queue 40s/);
    const over = exec(file, '--max-wall', '60');
    assert.equal(over.status, 1);
    assert.match(over.stdout, /FAIL .*the run took 110s, over --max-wall 60s/);
    assert.equal(exec(join(folder, 'missing.json')).status, 2);
    assert.equal(exec(file, '--max-wall', 'soon').status, 2);
    assert.equal(exec().status, 2);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});
