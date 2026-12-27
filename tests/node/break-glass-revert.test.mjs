// Tests tools/break-glass-revert.mjs on a small Git repository each case builds, whose commits it reverts, with a
// stand-in for gh that keeps the repository's rulesets and records each write.
// tests/Test-BreakGlassRevert.ps1 runs it: node --test tests/node/break-glass-revert.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { BYPASS, command, isAttended, run } from '../../tools/break-glass-revert.mjs';

const script = fileURLToPath(new URL('../../tools/break-glass-revert.mjs', import.meta.url));
const env = {
  ...process.env, GIT_CONFIG_NOSYSTEM: '1', GIT_CONFIG_GLOBAL: join(tmpdir(), 'break-glass-no-config'), GIT_EDITOR: 'true',
  GIT_AUTHOR_NAME: 'Test', GIT_AUTHOR_EMAIL: 'test@example.com', GIT_COMMITTER_NAME: 'Test', GIT_COMMITTER_EMAIL: 'test@example.com',
};
const ok = (value) => ({ code: 0, out: JSON.stringify(value), error: '' });
const fail = (error) => ({ code: 1, out: '', error });

// main holds a.txt, then a merge of a branch that adds b.txt, then a change to a.txt. The pull request's head is what
// change makes of a branch from main's tip.
async function scenario(change, more, check) {
  const dir = mkdtempSync(join(tmpdir(), 'break-glass-test-'));
  const repo = join(dir, 'repo');
  const git = (...args) => execFileSync('git', ['-c', 'core.autocrlf=false', '-c', 'commit.gpgsign=false', ...args], { cwd: repo, env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  const commit = (file, text, message) => {
    writeFileSync(join(repo, file), text);
    git('add', '.');
    git('commit', '-q', '-m', message);
    return git('rev-parse', 'HEAD');
  };
  try {
    execFileSync('git', ['init', '-q', '-b', 'main', repo], { env });
    commit('a.txt', 'one\n', 'Start');
    git('switch', '-q', '-c', 'feature');
    commit('b.txt', 'b\n', 'Add b');
    git('switch', '-q', 'main');
    git('merge', '-q', '--no-ff', '-m', 'Merge feature', 'feature');
    const merged = git('rev-parse', 'HEAD');
    const newest = commit('a.txt', 'two\n', 'Change a');
    git('switch', '-q', '-c', 'revert');
    change({ git, commit, merged, newest });
    const head = git('rev-parse', 'HEAD');
    git('update-ref', 'refs/pull/7/head', head);

    const state = {
      info: { default_branch: 'main', permissions: { admin: true }, allow_merge_commit: true, allow_rebase_merge: true },
      pull: { state: 'open', draft: false, title: 'Revert it', merged: false, mergeable: true, base: { ref: 'main' }, head: { sha: head, repo: { full_name: 'Acme/shop' } } },
      rules: [
        { type: 'pull_request', ruleset_id: 11, ruleset_source_type: 'Repository', parameters: { allowed_merge_methods: ['merge', 'rebase'] } },
        { type: 'required_status_checks', ruleset_id: 11, ruleset_source_type: 'Repository', parameters: { required_status_checks: [{ context: 'build', integration_id: 15368 }] } },
        { type: 'deletion', ruleset_id: 99, ruleset_source_type: 'Organization' },
      ],
      rulesets: { 11: { id: 11, name: 'Protect main', bypass_actors: [], rules: [{ type: 'deletion' }] } },
      runs: [{ id: 2, name: 'build', app: { id: 15368 }, status: 'completed', conclusion: 'success' }],
      statuses: [], answer: 'Acme/shop#7', attended: true, issues: [], calls: [], log: [], refusePut: () => false, mergeFails: false,
    };
    more?.(state);
    const gh = (args, input) => {
      state.calls.push(args.join(' '));
      if (args[0] === 'pr') {
        assert.deepEqual(state.rulesets[11].bypass_actors, [BYPASS], 'the bypass is on when the pull request merges');
        if (state.mergeFails) return fail('GraphQL: not mergeable');
        state.pull.merged = true;
        return ok({});
      }
      const method = args[1] === '-X' ? args[2] : 'GET';
      const path = (method === 'GET' ? args[1] : args[3]).replace(/[?&](per_page|page|filter)=[^&]*/g, '');
      if (state.unreadable?.(path)) return fail('HTTP 502');
      if (method === 'PUT') {
        const body = JSON.parse(input);
        if (state.refusePut(body, state)) return fail('HTTP 502');
        Object.assign(state.rulesets[path.split('/').pop()], body);
        return ok({});
      }
      if (method === 'POST') {
        const body = JSON.parse(input);
        if (state.refuseType && body.type) return fail('HTTP 422');
        state.issues.push(body);
        return ok({ html_url: 'https://github.com/Acme/shop/issues/8' });
      }
      if (path === 'repos/Acme/shop') return ok(state.info);
      if (path === 'user') return ok({ login: 'owner' });
      if (path === 'repos/Acme/shop/pulls/7') return ok(state.pull);
      if (path === 'repos/Acme/shop/rules/branches/main') return ok(state.rules);
      if (path.startsWith('repos/Acme/shop/rulesets/')) return ok(structuredClone(state.rulesets[path.split('/').pop()]));
      if (path.endsWith('/check-runs')) return ok({ check_runs: page(args[1], state.runs) });
      if (path.endsWith('/statuses')) return ok(page(args[1], state.statuses));
      return fail(`no stand-in for ${path}`);
    };
    const io = {
      gh, git: (args) => {
        const made = spawnSync('git', args, { env, encoding: 'utf8' });
        return { code: made.status, out: made.stdout, error: made.stderr.trim() };
      },
      ask: async () => state.answer, log: (line) => state.log.push(line), sleep: async () => {}, attended: state.attended, remote: () => repo,
    };
    await check({ state, io, head, merged, newest, go: (...args) => run(args.length ? args : ['--repo', 'Acme/shop', '--pull-request', '7', '--reason', 'Production is down.'], io) });
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
}
const page = (path, list) => {
  const number = Number(/[?&]page=(\d+)/.exec(path)[1]);
  return list.slice((number - 1) * 100, number * 100);
};
const writes = (state) => state.calls.filter((call) => call.startsWith('pr ') || call.startsWith('api -X'));
const revertMerge = ({ git, merged }) => git('revert', '--no-edit', '-m', '1', merged);
const revertNewest = ({ git, newest }) => git('revert', '--no-edit', newest);

test('the exact revert of a merge is merged past the gate, the bypass comes off, and an issue records why', async () => {
  await scenario(revertMerge, null, async ({ state, go, head, merged }) => {
    assert.equal(await go(), 0, state.log.join('\n'));
    assert.deepEqual(writes(state), [
      'api -X PUT repos/Acme/shop/rulesets/11 --input -',
      `pr merge 7 --repo Acme/shop --admin --merge --match-head-commit ${head}`,
      'api -X PUT repos/Acme/shop/rulesets/11 --input -',
      'api -X POST repos/Acme/shop/issues --input -',
    ]);
    assert.deepEqual(state.rulesets[11].bypass_actors, []);
    assert.equal(state.issues.length, 1);
    assert.equal(state.issues[0].title, 'Break-glass: #7 merged past the merge gate');
    assert.equal(state.issues[0].type, 'Task');
    for (const text of ['owner ran', 'Production is down.', merged, head, '`build`', 'It is off again']) assert.ok(state.issues[0].body.includes(text), text);
  });
});

test('a pull request of several exact reverts is taken, and one with another commit beside them is refused', async () => {
  await scenario((all) => { revertNewest(all); revertMerge(all); }, null, async ({ state, go }) => assert.equal(await go(), 0, state.log.join('\n')));
  await scenario((all) => { revertNewest(all); all.commit('c.txt', 'c\n', 'Add c'); }, null, async ({ state, go }) => {
    assert.equal(await go(), 1);
    assert.match(state.log.at(-1), /doesn't name one commit it reverts/);
    assert.deepEqual(writes(state), []);
  });
});

test('a revert that changes anything else, or names a commit main lacks, is refused and changes nothing', async () => {
  const cases = [
    [(all) => { revertNewest(all); writeFileSync(join(all.git('rev-parse', '--show-toplevel'), 'b.txt'), 'more\n'); all.git('commit', '-q', '-a', '--amend', '--no-edit'); }, /isn't the exact revert/],
    [(all) => { const own = all.commit('c.txt', 'c\n', 'Add c'); all.git('revert', '--no-edit', own); all.git('reset', '-q', '--soft', 'HEAD~2'); all.git('commit', '-q', '--allow-empty', '-m', `Revert\n\nThis reverts commit ${own}.`); }, /isn't on main/],
    [(all) => all.commit('a.txt', 'three\n', `Revert\n\nThis reverts commit ${all.newest}.`), /isn't the exact revert/],
    [(all) => { all.git('switch', '-q', '-c', 'side'); revertNewest(all); all.git('switch', '-q', 'revert'); all.git('merge', '-q', '--no-ff', '-m', 'Merge side', 'side'); }, /is a merge, not a revert/],
    [() => {}, /holds no commit/],
  ];
  for (const [change, message] of cases) {
    await scenario(change, null, async ({ state, go }) => {
      assert.equal(await go(), 1);
      assert.match(state.log.at(-1), message);
      assert.deepEqual(writes(state), []);
    });
  }
});

test('a pull request, a check or a gate that does not fit is refused before anything changes', async () => {
  const cases = [
    [(s) => { s.pull.state = 'closed'; }, /isn't open/],
    [(s) => { s.pull.draft = true; }, /is a draft/],
    [(s) => { s.pull.base.ref = 'other'; }, /goes into other/],
    [(s) => { s.pull.head.repo = { full_name: 'Else/shop' }; }, /another repository/],
    [(s) => { s.pull.head.repo = null; }, /another repository/],
    [(s) => { s.pull.mergeable = false; }, /conflicts/],
    [(s) => { s.pull.head.sha = '0'.repeat(40); s.runs[0].id = 3; }, /moved/],
    [(s) => { s.info.permissions.admin = false; }, /admin/],
    [(s) => { s.rules = s.rules.slice(2); }, /No ruleset/],
    [(s) => { s.rulesets[11].bypass_actors = [BYPASS]; }, /has a bypass already/],
    [(s) => { delete s.rulesets[11].bypass_actors; }, /bypass list/],
    [(s) => { s.info.allow_merge_commit = false; s.info.allow_rebase_merge = false; }, /no merge method/],
    [(s) => { s.rules = s.rules.filter((rule) => rule.type !== 'required_status_checks'); }, /requires no check/],
    [(s) => { s.runs[0].conclusion = 'failure'; }, /build \(failure\)/],
    [(s) => { s.runs[0].conclusion = null; s.runs[0].status = 'in_progress'; }, /build \(in_progress\)/],
    [(s) => { s.runs[0].app.id = 1; }, /build \(no run\)/],
    [(s) => { s.runs.push({ id: 9, name: 'build', app: { id: 15368 }, conclusion: 'cancelled' }); }, /build \(cancelled\)/],
    [(s) => { s.unreadable = (path) => path.endsWith('/check-runs'); }, /check-runs.* failed: HTTP 502/],
    [(s) => { s.unreadable = (path) => path === 'user'; }, /user failed: HTTP 502/],
    [(s) => { s.answer = '7'; }, /Not confirmed/],
    [(s) => { s.attended = false; }, /Only a person runs this/],
  ];
  for (const [more, message] of cases) {
    await scenario(revertMerge, more, async ({ state, go }) => {
      assert.equal(await go(), 1, String(message));
      assert.match(state.log.at(-1), message);
      assert.deepEqual(writes(state), [], String(message));
    });
  }
});

test('a check on the second page and a commit status count', async () => {
  await scenario(revertMerge, (s) => {
    const other = Array.from({ length: 100 }, (_, i) => ({ id: 100 + i, name: `other ${i}`, app: { id: 15368 }, conclusion: 'success' }));
    s.runs = [...other, ...s.runs];
    s.rules[1].parameters.required_status_checks.push({ context: 'deploy' });
    s.statuses = [{ id: 1, context: 'deploy', state: 'failure' }, { id: 2, context: 'deploy', state: 'success' }];
  }, async ({ state, go }) => assert.equal(await go(), 0, state.log.join('\n')));
});

test('--dry-run says what it would do and changes nothing', async () => {
  await scenario(revertMerge, null, async ({ state, go }) => {
    assert.equal(await go('--repo', 'Acme/shop', '--pull-request', '7', '--reason', 'x', '--dry-run'), 0);
    assert.match(state.log.at(-1), /adds a bypass for admins to 'Protect main'/);
    assert.deepEqual(writes(state), []);
  });
});

test('a failed merge or a bypass GitHub refuses still takes the bypass off and is recorded', async () => {
  for (const more of [(s) => { s.mergeFails = true; }, (s) => { s.refusePut = (body) => body.bypass_actors.length > 0; }]) {
    await scenario(revertMerge, more, async ({ state, go }) => {
      assert.equal(await go(), 1);
      assert.deepEqual(state.rulesets[11].bypass_actors, []);
      assert.equal(state.issues[0].title, 'Break-glass: #7 tried past the merge gate');
      assert.match(state.issues[0].body, /didn't see it merge/);
    });
  }
});

test('taking the bypass off is tried three times, and one still on, or a changed rule, exits 3 naming the way back', async () => {
  let refusals = 2;
  await scenario(revertMerge, (s) => { s.refusePut = (body) => !body.bypass_actors.length && refusals-- > 0; }, async ({ state, go }) => {
    assert.equal(await go(), 0, state.log.join('\n'));
    assert.deepEqual(state.rulesets[11].bypass_actors, []);
  });
  await scenario(revertMerge, (s) => { s.refusePut = (body) => !body.bypass_actors.length; }, async ({ state, go }) => {
    assert.equal(await go(), 3);
    assert.ok(state.log.some((line) => line.includes('its bypass is still on') && line.includes('--restore')));
    assert.match(state.issues[0].body, /It may still be on `Protect main`/);
  });
  await scenario(revertMerge, (s) => { s.refusePut = (body, now) => { if (!body.bypass_actors.length) now.rulesets[11].rules = []; return false; }; }, async ({ state, go }) => {
    assert.equal(await go(), 3);
    assert.ok(state.log.some((line) => line.includes('no longer those read before')));
  });
});

test('a write that throws while the bypass comes off skips neither the next ruleset nor the record', async () => {
  let writesOff = 0;
  await scenario(revertMerge, (s) => {
    s.rules.push({ type: 'deletion', ruleset_id: 12, ruleset_source_type: 'Repository' });
    s.rulesets[12] = { id: 12, name: 'Protect more', bypass_actors: [], rules: [{ type: 'deletion' }] };
    // The first three writes that take a bypass off are the three tries on the first ruleset.
    s.refusePut = (body) => {
      if (!body.bypass_actors.length && ++writesOff <= 3) throw new Error('gh broke');
      return false;
    };
  }, async ({ state, go }) => {
    assert.equal(await go(), 3);
    assert.deepEqual(state.rulesets[11].bypass_actors, [BYPASS]);
    assert.deepEqual(state.rulesets[12].bypass_actors, []);
    assert.ok(state.log.some((line) => line.includes("'Protect main': gh broke") && line.includes('--restore')), state.log.join('\n'));
    assert.match(state.issues[0].body, /It may still be on `Protect main`\.\*\*/);
  });
});

test('an issue GitHub made is counted as recorded, once, when its answer can\'t be read', async () => {
  for (const out of ['', '{}', 'null']) {
    await scenario(revertMerge, null, async ({ state, io, go }) => {
      const { gh } = io;
      io.gh = (args, input) => (args[2] === 'POST' ? { ...gh(args, input), out } : gh(args, input));
      assert.equal(await go(), 0, state.log.join('\n'));
      assert.equal(state.issues.length, 1);
      assert.match(state.log.at(-1), /Recorded in https:\/\/github\.com\/Acme\/shop\/issues, under the title 'Break-glass: #7 merged/);
    });
  }
});

test('a git read that fails is refused as a failed read, and only exit 1 of merge-base says a commit isn\'t on main', async () => {
  const cases = [
    ['cat-file', 128, /git cat-file failed: broken/],
    ['merge-base', 128, /git merge-base failed: broken/],
    ['merge-base', 1, /isn't on main/],
    ['--verify', 128, /git rev-parse failed: broken/],
    ['merge-tree', 128, /git merge-tree failed: broken/],
  ];
  for (const [word, code, message] of cases) {
    await scenario(revertMerge, null, async ({ state, io, go }) => {
      const { git } = io;
      io.git = (args) => (args.includes(word) ? { code, out: '', error: 'broken' } : git(args));
      assert.equal(await go(), 1);
      assert.match(state.log.at(-1), message);
      assert.deepEqual(writes(state), []);
    });
  }
});

test('a command that hangs, is not there or is killed is a failed answer, never git\'s exit 1', () => {
  const hung = command(process.execPath, ['-e', 'setTimeout(() => {}, 15000)'], undefined, 1000);
  assert.equal(hung.code, 128);
  assert.match(hung.error, /gave no answer in 1 seconds/);
  const absent = command('break-glass-no-such-command', []);
  assert.equal(absent.code, 128);
  assert.match(absent.error, /can't run/);
  // Windows gives a killed process an exit code of its own.
  if (process.platform !== 'win32') assert.equal(command(process.execPath, ['-e', 'process.kill(process.pid, "SIGKILL")']).code, 128);
  assert.deepEqual(command(process.execPath, ['-e', 'process.stdin.pipe(process.stdout)'], 'text'), { code: 0, out: 'text', error: '' });
});

test('--restore takes off only the bypass this script adds', async () => {
  const other = { actor_id: 1, actor_type: 'Team', bypass_mode: 'always' };
  await scenario(revertMerge, (s) => { s.rulesets[11].bypass_actors = [other, BYPASS]; }, async ({ state, go }) => {
    assert.equal(await go('--repo', 'Acme/shop', '--restore'), 0);
    assert.deepEqual(state.rulesets[11].bypass_actors, [other]);
    assert.equal(writes(state).length, 1);
    assert.equal(await go('--repo', 'Acme/shop', '--restore'), 0);
    assert.match(state.log.at(-1), /No ruleset holds the bypass/);
    assert.equal(writes(state).length, 1);
  });
});

test('an issue whose type is refused is filed without one, and one that can\'t be filed is printed', async () => {
  await scenario(revertMerge, (s) => { s.refuseType = true; }, async ({ state, go }) => {
    assert.equal(await go(), 0);
    assert.equal(state.issues[0].type, undefined);
  });
  await scenario(revertMerge, (s) => { s.unreadable = (path) => path.endsWith('/issues'); }, async ({ state, go }) => {
    assert.equal(await go(), 1);
    assert.match(state.log.at(-1), /File this issue by hand:[\s\S]*Production is down\./);
    assert.deepEqual(state.rulesets[11].bypass_actors, []);
  });
});

test('a wrong argument exits 2 and calls nothing', async () => {
  await scenario(revertMerge, null, async ({ state, go }) => {
    const cases = [
      [['--repo', 'shop'], /--repo takes <owner>\/<name>\./],
      [['--repo', 'Acme/shop', '--pull-request', '0', '--reason', 'x'], /--pull-request takes a number\./],
      [['--repo', 'Acme/shop', '--pull-request', '7'], /--reason says why/],
      [['--repo', 'Acme/shop', '--pull-request', '7', '--reason', ' '], /--reason says why/],
      [['--repo', 'Acme/shop', '--restore', '--reason', 'x'], /--restore takes --repo alone\./],
      [['--force'], /Unknown option '--force'/],
    ];
    for (const [args, message] of cases) {
      assert.equal(await go(...args), 2, args.join(' '));
      assert.match(state.log.at(-1), message);
    }
    assert.deepEqual(state.calls, []);
  });
});

test('a terminal an agent or a workflow runs is not a person\'s', () => {
  const terminal = { isTTY: true };
  assert.equal(isAttended({}, terminal, terminal), true);
  for (const name of ['CLAUDECODE', 'COPILOT_AGENT_SESSION_ID', 'COPILOT_AGENT', 'AI_AGENT', 'GITHUB_ACTIONS', 'CI']) {
    assert.equal(isAttended({ [name]: '1' }, terminal, terminal), false, name);
  }
  assert.equal(isAttended({}, {}, terminal), false);
  assert.equal(isAttended({}, terminal, {}), false);
});

test('the script itself refuses a session without a terminal', () => {
  const made = spawnSync(process.execPath, [script, '--repo', 'Acme/shop', '--pull-request', '7', '--reason', 'x'], { encoding: 'utf8', env: { ...env, PATH: '' } });
  assert.equal(made.status, 1, made.stderr);
  assert.match(made.stdout, /Only a person runs this/);
});
