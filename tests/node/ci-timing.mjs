// Times a workflow run from its jobs: how long the run took from its first job's start to its last job's end, how many
// runner seconds its jobs added up to, how many of those went to setup and not to the job's own longest step, its
// longest job and the longest a job waited for a runner. Reads the answer of
//   gh api "repos/<owner>/<repo>/actions/runs/<run id>/jobs?per_page=100" > jobs.json
// and fails a run that is over a limit, so a change to the workflow can be held to a number:
//   node tests/node/ci-timing.mjs jobs.json [more.json ...] [--max-wall <seconds>] [--max-job <seconds>]
// tests/Test-InvokeAllTests.ps1 runs tests/node/ci-timing.test.mjs.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const seconds = (from, to) => (Date.parse(to) - Date.parse(from)) / 1000;

// Returns the timing of the jobs in one answer of the jobs route, in whole seconds. A job that never started or
// finished, or was skipped, counts for nothing. An answer that holds fewer jobs than its total_count is one page of
// several: it throws, since a number from some of the jobs would pass for the run's.
export function summarize(answer) {
  if (!Array.isArray(answer?.jobs) || typeof answer.total_count !== 'number') throw new Error('the answer is not the jobs of a run');
  if (answer.jobs.length !== answer.total_count) {
    throw new Error(`the answer holds ${answer.jobs.length} of ${answer.total_count} jobs: read the next page, with &page=2`);
  }
  const jobs = answer.jobs
    .filter((job) => job.started_at && job.completed_at && job.conclusion !== 'skipped')
    .map((job) => {
      const steps = (job.steps ?? []).filter((step) => step.started_at && step.completed_at).map((step) => seconds(step.started_at, step.completed_at));
      const duration = seconds(job.started_at, job.completed_at);
      return {
        name: job.name,
        duration,
        queue: job.created_at ? seconds(job.created_at, job.started_at) : 0,
        setup: Math.max(0, duration - Math.max(0, ...steps)),
      };
    });
  if (!jobs.length) throw new Error('the answer has no job that ran');
  const first = Math.min(...answer.jobs.filter((job) => job.started_at).map((job) => Date.parse(job.started_at)));
  const last = Math.max(...answer.jobs.filter((job) => job.completed_at).map((job) => Date.parse(job.completed_at)));
  const longest = [...jobs].sort((a, b) => b.duration - a.duration);
  return {
    jobs: jobs.length,
    wall: Math.round((last - first) / 1000),
    runner: Math.round(jobs.reduce((sum, job) => sum + job.duration, 0)),
    setup: Math.round(jobs.reduce((sum, job) => sum + job.setup, 0)),
    maxQueue: Math.round(Math.max(...jobs.map((job) => job.queue))),
    longest: longest.slice(0, 5).map((job) => ({ name: job.name, seconds: Math.round(job.duration) })),
  };
}

// Returns the lines that say which limits the summary is over, none when it is within them.
export function overLimits(summary, { maxWall, maxJob }) {
  const over = [];
  if (maxWall !== undefined && summary.wall > maxWall) over.push(`the run took ${summary.wall}s, over --max-wall ${maxWall}s`);
  if (maxJob !== undefined && summary.longest[0].seconds > maxJob) {
    over.push(`"${summary.longest[0].name}" took ${summary.longest[0].seconds}s, over --max-job ${maxJob}s`);
  }
  return over;
}

function main(argv) {
  const files = [];
  const limits = {};
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === '--max-wall' || argv[i] === '--max-job') {
      const value = Number(argv[++i]);
      if (!Number.isFinite(value) || value <= 0) {
        console.error(`${argv[i - 1]} takes a number of seconds above 0`);
        return 2;
      }
      limits[argv[i - 1] === '--max-wall' ? 'maxWall' : 'maxJob'] = value;
    } else files.push(argv[i]);
  }
  if (!files.length) {
    console.error('usage: node tests/node/ci-timing.mjs <jobs.json>... [--max-wall <seconds>] [--max-job <seconds>]');
    return 2;
  }
  let failed = 0;
  for (const file of files) {
    let summary;
    try {
      summary = summarize(JSON.parse(readFileSync(file, 'utf8')));
    } catch (error) {
      console.error(`${file}: ${error.message}`);
      return 2;
    }
    console.log(`${file}: ${summary.jobs} jobs, wall ${summary.wall}s, runner ${summary.runner}s (setup ${summary.setup}s), max queue ${summary.maxQueue}s`);
    for (const job of summary.longest) console.log(`  ${job.seconds}s  ${job.name}`);
    for (const line of overLimits(summary, limits)) {
      console.log(`FAIL  ${file}: ${line}`);
      failed++;
    }
  }
  return failed ? 1 : 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) process.exit(main(process.argv.slice(2)));
