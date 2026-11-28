// Tests template/.template/answer-claim.mjs, which .github/workflows/claim-replies.yml runs in an open repository that
// turns it on, with a stand-in fetch that answers the issue's comments from a list and records each post, so no network
// call is made; the script-level cases run it as the workflow does, against a local HTTP stand-in.
// tests/Test-ClaimReplies.ps1 runs it: node --test tests/node/answer-claim.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { answerClaim, isClaim, isOutsider, markerFor, readClaimReply, readComments } from '../../template/.template/answer-claim.mjs';

const script = fileURLToPath(new URL('../../template/.template/answer-claim.mjs', import.meta.url));
const reply = "Thank you for your interest. We don't assign issues: when you're ready, open a pull request that names this issue. Comment again only if you have something to add.";
const replies = `# Standard Replies\n\n## Declining an Issue\n\n\`\`\`text\nDecline.\n\`\`\`\n\n## Answering a Claim\n\nPost it once.\n\n\`\`\`text\n${reply}\n\`\`\`\n`;

// A stand-in fetch: answers each page of the issue's comments from comments, 100 at a time, records each call, and
// answers a POST with postStatus. status and body answer every read with that status or text.
function stand(comments = [], { status = 200, body, postStatus = 201 } = {}) {
  const calls = [];
  const fetchImpl = async (url, init = {}) => {
    calls.push({ url, init });
    if (init.method === 'POST') return { ok: postStatus >= 200 && postStatus < 300, status: postStatus, json: async () => ({}) };
    const page = Number(new URL(url).searchParams.get('page'));
    const items = comments.slice((page - 1) * 100, page * 100);
    return { ok: status >= 200 && status < 300, status, json: async () => (body === undefined ? items : JSON.parse(body)) };
  };
  return { fetchImpl, calls, posts: () => calls.filter((call) => call.init.method === 'POST') };
}

const base = { repository: 'NCodeGroup/demo', issue: '42', author: 'Newcomer', association: 'NONE', authorType: 'User', body: 'Can I work on this?', reply, token: 't' };
const answered = (login) => ({ user: { login: 'github-actions[bot]' }, body: `${reply}\n\n${markerFor(login)}` });

test('isClaim takes a short claim in any case or spacing, and nothing longer, with a code block or a link, or that claims nothing', () => {
  for (const claim of ['Can I work on this?', 'assign me', 'I want to try!', 'Hi, could I please take this one?', "I’d like to work on this", 'Please assign this to me.', 'can  i   be assigned?', "I'm working on it", 'Let me fix it']) {
    assert.equal(isClaim(claim), true, claim);
  }
  assert.equal(isClaim(`Can I work on this? ${'x'.repeat(200)}`), false, 'over 200 characters');
  assert.equal(isClaim('a'.repeat(181) + ' can I work on this'), true, 'exactly 200 characters');
  assert.equal(isClaim('a'.repeat(182) + ' can I work on this'), false, '201 characters');
  assert.equal(isClaim('Can I work on this?\n```\nfix()\n```'), false, 'a code block');
  assert.equal(isClaim('Assign me, see https://example.com/fix'), false, 'a link');
  assert.equal(isClaim('Assign me, see [the fix](fix.md)'), false, 'a Markdown link');
  assert.equal(isClaim('This also fails on Windows.'), false, 'claims nothing');
  assert.equal(isClaim(''), false);
  assert.equal(isClaim(undefined), false);
});

test('isOutsider takes NONE, FIRST_TIMER and FIRST_TIME_CONTRIBUTOR, and no bot, member, owner, collaborator or contributor', () => {
  for (const association of ['NONE', 'FIRST_TIMER', 'FIRST_TIME_CONTRIBUTOR', 'none']) assert.equal(isOutsider(association, 'User'), true, association);
  for (const association of ['OWNER', 'MEMBER', 'COLLABORATOR', 'CONTRIBUTOR', '', undefined]) assert.equal(isOutsider(association, 'User'), false, String(association));
  assert.equal(isOutsider('NONE', 'Bot'), false);
});

test('each claim phrase takes a claim of its own, and a near miss of a phrase with optional words takes none', () => {
  const claims = [
    'May I please fix it?', // can, could or may I, with please
    'I would love to pick up this', // I'd or I would like or love to
    'I wanna fix', // I want to or wanna
    'I want to try', // I want to try
    "I'd like to try", // I'd or I would like to try
    'Let me handle it', // let me
    "I'll work on this", // I'll, will or can
    'I am taking it', // I'm or I am
    'Assign this issue to me', // assign (this or it) (issue) to me
    'assign me', // assign me
    'please assign', // please assign
    'May I get assigned?', // can, could or may I (please) be or get assigned
    'Can you please assign this one', // can or could you (please) assign
    'I would like to be assigned', // I'd or I would like to be assigned
  ];
  for (const claim of claims) assert.equal(isClaim(claim), true, claim);
  const nearMisses = [
    'Can I work on a different issue first?', // no "this" or "it" after the verb
    'I would like to know why', // like to, then no claim verb
    'Assign to them', // not "to me"
    'I get assigned too much', // no can, could or may before "I"
    'You can assign anyone', // not "can you"
    "I'm on vacation", // I'm on, then neither "this" nor "it"
    'I will review this', // a verb the phrase doesn't list
  ];
  for (const miss of nearMisses) assert.equal(isClaim(miss), false, miss);
});

test('readClaimReply tracks fences: a heading inside a fenced sample neither starts nor ends a section, and a longer fence or a tilde fence holds a shorter run', () => {
  const sampleHeading = `## Answering a Claim\n\nPost it once.\n\n\`\`\`markdown\n## Not a heading\n\`\`\`\n\n\`\`\`text\n${reply}\n\`\`\`\n`;
  assert.equal(readClaimReply(sampleHeading), reply);
  const headingBefore = `## Declining an Issue\n\n\`\`\`markdown\n## Answering a Claim\n\`\`\`\n\n\`\`\`text\nDecline.\n\`\`\`\n`;
  assert.throws(() => readClaimReply(headingBefore), /no "## Answering a Claim" heading/);
  assert.equal(readClaimReply(`## Answering a Claim\n\n\`\`\`\`text\n${reply}\n\`\`\`\nstill the reply\n\`\`\`\`\n`), `${reply}\n\`\`\`\nstill the reply`);
  assert.equal(readClaimReply(`## Answering a Claim\n\n~~~text\n${reply}\n\`\`\`\n~~~\n`), `${reply}\n\`\`\``);
  assert.throws(() => readClaimReply(`## Answering a Claim\n\n\`\`\`\`text\n${reply}\n\`\`\`\n`), /never closed/);
});

test('readClaimReply takes the one text block under Answering a Claim, and refuses a missing heading, two blocks, an open block or an empty one', () => {
  assert.equal(readClaimReply(replies), reply);
  assert.equal(readClaimReply(replies.replace(/\n/g, '\r\n')), reply);
  assert.throws(() => readClaimReply('# Standard Replies\n'), /no "## Answering a Claim" heading/);
  assert.throws(() => readClaimReply(`${replies}\n\`\`\`text\nMore.\n\`\`\`\n`), /holds 2 text blocks, not one/);
  assert.throws(() => readClaimReply('## Answering a Claim\n\nPost it.\n'), /holds 0 text blocks, not one/);
  assert.throws(() => readClaimReply('## Answering a Claim\n\n```text\nOpen.\n'), /never closed/);
  assert.throws(() => readClaimReply('## Answering a Claim\n\n```text\n\n```\n'), /is empty/);
});

test("an outsider's first claim gets one answer: the reply word for word, with the author's marker, and no assignment", async () => {
  const { fetchImpl, calls, posts } = stand([{ user: { login: 'someone' }, body: 'Same here on Linux.' }]);
  const result = await answerClaim({ ...base, fetchImpl });
  assert.equal(result.posted, true);
  assert.equal(calls[0].url, 'https://api.github.com/repos/NCodeGroup/demo/issues/42/comments?per_page=100&page=1');
  assert.equal(calls[0].init.headers.Authorization, 'Bearer t');
  assert.equal(posts().length, 1);
  assert.equal(posts()[0].url, 'https://api.github.com/repos/NCodeGroup/demo/issues/42/comments');
  assert.deepEqual(JSON.parse(posts()[0].init.body), { body: `${reply}\n\n<!-- claim-reply: newcomer -->` });
  assert.equal(calls.some((call) => /assignees/.test(call.url)), false);
});

test('a second claim by the same author on the same issue gets no answer, in any case of the login', async () => {
  const { fetchImpl, posts } = stand([answered('newcomer')]);
  const result = await answerClaim({ ...base, author: 'NewComer', body: 'assign me please', fetchImpl });
  assert.equal(result.posted, false);
  assert.match(result.lines.join('\n'), /already answered/);
  assert.equal(posts().length, 0);
});

test("another author's answer, or a marker a person posted, doesn't stop an answer", async () => {
  const { fetchImpl, posts } = stand([answered('someone-else'), { user: { login: 'newcomer' }, body: markerFor('newcomer') }]);
  const result = await answerClaim({ ...base, fetchImpl });
  assert.equal(result.posted, true);
  assert.equal(posts().length, 1);
});

test('every page of comments is read: an answer on the second page stops a second one', async () => {
  const comments = Array.from({ length: 100 }, (_, i) => ({ user: { login: `u${i}` }, body: 'me too' }));
  const { fetchImpl, calls, posts } = stand([...comments, answered('newcomer')]);
  const result = await answerClaim({ ...base, fetchImpl });
  assert.equal(result.posted, false);
  assert.equal(calls.length, 2);
  assert.match(calls[1].url, /page=2$/);
  assert.equal(posts().length, 0);
});

test('a page of 99 comments is the last page, and one of exactly 100 asks for the next', async () => {
  const page = (n) => Array.from({ length: n }, (_, i) => ({ user: { login: `u${i}` }, body: 'me too' }));
  const short = stand(page(99));
  assert.equal((await readComments({ ...base, fetchImpl: short.fetchImpl })).length, 99);
  assert.equal(short.calls.length, 1);
  const full = stand(page(100));
  assert.equal((await readComments({ ...base, fetchImpl: full.fetchImpl })).length, 100);
  assert.equal(full.calls.length, 2);
});

test('an issue with more than 3000 comments is left unanswered, and one with exactly 3000 is read', async () => {
  const many = (n) => Array.from({ length: n }, (_, i) => ({ user: { login: `u${i}` }, body: 'me too' }));
  const over = stand(many(3001));
  await assert.rejects(answerClaim({ ...base, fetchImpl: over.fetchImpl }), /more than 3000 comments/);
  assert.equal(over.posts().length, 0);
  const exact = stand(many(3000));
  assert.equal((await readComments({ ...base, fetchImpl: exact.fetchImpl })).length, 3000);
});

test('a comment that says more than a claim gets no answer, and nothing is read', async () => {
  for (const body of [`Can I work on this? I traced it to the parser: ${'it drops the last token when the input ends without a newline, '.repeat(3)}`, 'Can I work on this?\n```\nparse("x")\n```', 'Assign me: https://example.com/patch', 'The build fails on Windows too.']) {
    const { fetchImpl, calls } = stand();
    const result = await answerClaim({ ...base, body, fetchImpl });
    assert.equal(result.posted, false, body);
    assert.equal(calls.length, 0, body);
  }
});

test("an outsider's claim on a pull request gets no answer, and nothing is read", async () => {
  const { fetchImpl, calls } = stand();
  const result = await answerClaim({ ...base, isPullRequest: true, fetchImpl });
  assert.equal(result.posted, false);
  assert.match(result.lines.join('\n'), /on a pull request/);
  assert.equal(calls.length, 0);
});

test("a member's, owner's, collaborator's, contributor's or bot's claim gets no answer, and nothing is read", async () => {
  for (const [association, authorType] of [['MEMBER', 'User'], ['OWNER', 'User'], ['COLLABORATOR', 'User'], ['CONTRIBUTOR', 'User'], ['NONE', 'Bot']]) {
    const { fetchImpl, calls } = stand();
    const result = await answerClaim({ ...base, association, authorType, fetchImpl });
    assert.equal(result.posted, false, association);
    assert.match(result.lines.join('\n'), /only an outsider's claim is answered/);
    assert.equal(calls.length, 0, association);
  }
});

test('a failed read, an answer that is not JSON or not a list, and a refused post each throw, and a failed read posts nothing', async () => {
  for (const [options, reason] of [[{ status: 500 }, /HTTP 500/], [{ status: 403 }, /HTTP 403/], [{ body: 'oops' }, /not JSON/], [{ body: '{"message":"x"}' }, /not a list/]]) {
    const { fetchImpl, posts } = stand([], options);
    await assert.rejects(answerClaim({ ...base, fetchImpl }), reason);
    assert.equal(posts().length, 0);
  }
  const { fetchImpl } = stand([], { postStatus: 403 });
  await assert.rejects(answerClaim({ ...base, fetchImpl }), /couldn't post the answer: HTTP 403/);
});

// Runs the script as the workflow does, in a folder holding docs/replies.md when replies is given, against a local
// stand-in for the API: it answers the comments list with commentsStatus and records each request.
async function runScript({ env, replies: text, commentsStatus = 200 }) {
  const requests = [];
  const server = createServer((request, response) => {
    let body = '';
    request.on('data', (chunk) => (body += chunk));
    request.on('end', () => {
      requests.push({ method: request.method, url: request.url, body });
      if (request.method === 'POST') return response.writeHead(201, { 'Content-Type': 'application/json' }).end('{}');
      response.writeHead(commentsStatus, { 'Content-Type': 'application/json' }).end(commentsStatus === 200 ? '[]' : '{"message":"boom"}');
    });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const folder = mkdtempSync(join(tmpdir(), 'answer-claim-'));
  if (text !== undefined) {
    mkdirSync(join(folder, 'docs'));
    writeFileSync(join(folder, 'docs', 'replies.md'), text);
  }
  try {
    const run = await new Promise((resolve) => {
      execFile(process.execPath, [script], {
        cwd: folder,
        env: { PATH: process.env.PATH, GITHUB_API_URL: `http://127.0.0.1:${server.address().port}`, GITHUB_TOKEN: 't', REPOSITORY: 'NCodeGroup/demo', ISSUE: '42', AUTHOR: 'newcomer', AUTHOR_TYPE: 'User', AUTHOR_ASSOCIATION: 'NONE', IS_PULL_REQUEST: 'false', COMMENT_BODY: 'Can I work on this?', ...env },
      }, (error, stdout) => resolve({ code: error ? error.code : 0, stdout }));
    });
    return { ...run, requests };
  } finally {
    server.close();
    rmSync(folder, { recursive: true, force: true });
  }
}

test('the script posts the reply from docs/replies.md and exits 0', async () => {
  const run = await runScript({ env: {}, replies });
  assert.equal(run.code, 0, run.stdout);
  assert.match(run.stdout, /Answered @newcomer's claim/);
  const post = run.requests.find((request) => request.method === 'POST');
  assert.equal(JSON.parse(post.body).body, `${reply}\n\n<!-- claim-reply: newcomer -->`);
});

test('the script exits 1 and posts nothing when the comments read fails', async () => {
  const run = await runScript({ env: {}, replies, commentsStatus: 502 });
  assert.equal(run.code, 1);
  assert.match(run.stdout, /Claim reply failed, and nothing was posted: couldn't read the issue's comments: HTTP 502/);
  assert.equal(run.requests.some((request) => request.method === 'POST'), false);
});

test('the script exits 1 and reads nothing when docs/replies.md is missing or has no claim reply', async () => {
  for (const text of [undefined, '# Standard Replies\n']) {
    const run = await runScript({ env: {}, replies: text });
    assert.equal(run.code, 1, String(text));
    assert.match(run.stdout, /Claim reply failed, and nothing was posted/);
    assert.equal(run.requests.length, 0);
  }
});

test('the script answers nothing, with no read, on a pull request or when IS_PULL_REQUEST is missing or garbled', async () => {
  for (const flag of ['true', '', 'yes']) {
    const run = await runScript({ env: { IS_PULL_REQUEST: flag }, replies });
    assert.equal(run.code, 0, `${flag}: ${run.stdout}`);
    assert.match(run.stdout, /on a pull request/, flag);
    assert.equal(run.requests.length, 0, flag);
  }
});

test("the script exits 0 with no read for a member's comment, even without docs/replies.md", async () => {
  const run = await runScript({ env: { AUTHOR_ASSOCIATION: 'MEMBER' } });
  assert.equal(run.code, 0, run.stdout);
  assert.match(run.stdout, /only an outsider's claim is answered/);
  assert.equal(run.requests.length, 0);
});
