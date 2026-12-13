// Copyright (c) 2026 Marcin Polewski
// SPDX-License-Identifier: MIT

// Answers a comment that only claims an issue, once, with the "Answering a Claim" reply in docs/replies.md, and assigns
// no one (the template's ADR-0052, decision 8). .github/workflows/claim-replies.yml runs it on each new issue comment,
// only where the contributions answer is open and the claim_replies answer turns it on.
//
// A claim is a comment from an author whose association with the repository is NONE, FIRST_TIMER or
// FIRST_TIME_CONTRIBUTOR, and who isn't a bot, of at most 200 characters, with no code block and no link, that matches
// one of CLAIM_PHRASES, such as "can I work on this", "assign me" or "I want to try". Anything else gets no answer.
// The comment is data: it is matched against the phrases and never run, and nothing from it reaches a command.
//
// Before it answers, it reads every comment on the issue: an answer it posted carries a hidden marker naming the
// author it answered, so one author gets one answer on one issue. A read that fails, or a reply it can't find, posts
// nothing and exits 1, so the run shows red instead of answering twice or with the wrong words.
// Node.js built-ins only: it runs on the runner's own Node.js, in any project's stack.

import { readFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

const OUTSIDERS = new Set(['NONE', 'FIRST_TIMER', 'FIRST_TIME_CONTRIBUTOR']);
const MAX_LENGTH = 200;
const PAGE_SIZE = 100;
// An issue with more comments than this is left unanswered rather than answered unread: a claim on such an issue is
// rare.
const MAX_PAGES = 30;
const REPLY_HEADING = '## Answering a Claim';
const ANSWERER = 'github-actions[bot]';

// The phrases that make a short comment a claim, matched on whole words, without regard to case, with any run of
// spaces read as one.
const CLAIM_PHRASES = [
  /\b(can|could|may) i (please )?(work on|take|pick up|try|do|handle|fix) (this|it)\b/,
  /\bi('d| would) (like|love) to (work on|take|pick up|try|do|handle|fix) (this|it)\b/,
  /\bi (want to|wanna) (work on|take|pick up|try|do|handle|fix)\b/,
  /\bi want to try\b/,
  /\bi('d| would) like to try\b/,
  /\blet me (work on|take|try|do|handle|fix) (this|it)\b/,
  /\bi('ll| will| can) (work on|take|pick up|handle|fix) (this|it)\b/,
  /\bi('m| am) (working on|taking|on) (this|it)\b/,
  /\bassign (this |it )?(issue )?to me\b/,
  /\bassign me\b/,
  /\bplease assign\b/,
  /\b(can|could|may) i (please )?(be|get) assigned\b/,
  /\b(can|could) you (please )?assign\b/,
  /\bi('d| would) like to be assigned\b/,
];

// Whether the author is outside the project: an association GitHub gives an account with no tie to the repository,
// and not a bot.
export function isOutsider(association, authorType) {
  return authorType !== 'Bot' && OUTSIDERS.has(String(association ?? '').toUpperCase());
}

// Whether a comment's text only claims the issue: short, with no code block and no link, matching a claim phrase.
export function isClaim(body) {
  const text = String(body ?? '').trim();
  if (!text || text.length > MAX_LENGTH) return false;
  if (/```|~~~/.test(text)) return false;
  if (/https?:\/\/|\bwww\.|\]\(|<a\s/i.test(text)) return false;
  const words = text.toLowerCase().replace(/[‘’]/g, "'").replace(/\s+/g, ' ');
  return CLAIM_PHRASES.some((phrase) => phrase.test(words));
}

// The text of the one fenced text block under docs/replies.md's "Answering a Claim" heading, or throws with what is
// wrong. Fences are tracked as Markdown has them, a run of three or more backticks or tildes that only a bare run of
// the same character, at least as long, closes, so a heading line inside a fenced sample neither starts nor ends a
// section.
export function readClaimReply(markdown) {
  const lines = String(markdown ?? '').split(/\r?\n/);
  const blocks = [];
  let inSection = false;
  let seen = false;
  let fence = null;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (fence) {
      const close = /^ {0,3}(`{3,}|~{3,})\s*$/.exec(line);
      if (close && close[1][0] === fence.char && close[1].length >= fence.length) {
        if (fence.text) blocks.push(lines.slice(fence.start + 1, i).join('\n').trim());
        fence = null;
      }
      continue;
    }
    const open = /^ {0,3}(`{3,}|~{3,})\s*([^\s`]*)/.exec(line);
    if (open) {
      fence = { char: open[1][0], length: open[1].length, start: i, text: inSection && open[2] === 'text' };
      continue;
    }
    if (/^## /.test(line)) {
      inSection = line.trim() === REPLY_HEADING;
      seen ||= inSection;
    }
  }
  if (!seen) throw new Error(`docs/replies.md has no "${REPLY_HEADING}" heading`);
  if (fence?.text) throw new Error(`docs/replies.md's "${REPLY_HEADING}" block is never closed`);
  if (blocks.length !== 1) throw new Error(`docs/replies.md's "${REPLY_HEADING}" section holds ${blocks.length} text blocks, not one`);
  if (!blocks[0]) throw new Error(`docs/replies.md's "${REPLY_HEADING}" block is empty`);
  return blocks[0];
}

// The hidden line an answer ends with, naming the author it answered, lower-cased as GitHub logins compare.
export function markerFor(login) {
  return `<!-- claim-reply: ${String(login).toLowerCase()} -->`;
}

function headers(token) {
  return { Accept: 'application/vnd.github+json', Authorization: `Bearer ${token}`, 'X-GitHub-Api-Version': '2022-11-28' };
}

// Reads every comment on the issue, or throws with the reason a page couldn't be read.
export async function readComments({ repository, issue, token, apiUrl = 'https://api.github.com', fetchImpl = fetch }) {
  const comments = [];
  // The page after the last one it takes is read too, so an issue with exactly MAX_PAGES full pages is read whole.
  for (let page = 1; page <= MAX_PAGES + 1; page++) {
    const url = `${apiUrl}/repos/${repository}/issues/${issue}/comments?per_page=${PAGE_SIZE}&page=${page}`;
    const response = await fetchImpl(url, { headers: headers(token) });
    if (!response.ok) throw new Error(`couldn't read the issue's comments: HTTP ${response.status}`);
    let items;
    try {
      items = await response.json();
    } catch {
      throw new Error("couldn't read the issue's comments: an answer that is not JSON");
    }
    if (!Array.isArray(items)) throw new Error("couldn't read the issue's comments: the answer is not a list");
    if (page > MAX_PAGES && items.length) break;
    comments.push(...items);
    if (items.length < PAGE_SIZE) return comments;
  }
  throw new Error(`the issue has more than ${MAX_PAGES * PAGE_SIZE} comments, more than it reads`);
}

// Judges the comment and answers it when it is an outsider's first claim on an issue, never a pull request. Returns
// { posted, lines }, or throws when a read or the post fails.
export async function answerClaim({ repository, issue, isPullRequest = false, author, association, authorType, body, reply, token, apiUrl = 'https://api.github.com', fetchImpl = fetch }) {
  if (isPullRequest) return { posted: false, lines: ['The comment is on a pull request: only a claim on an issue is answered.'] };
  if (!isOutsider(association, authorType)) {
    return { posted: false, lines: [`The author's association is ${association || 'unknown'}${authorType === 'Bot' ? ', a bot' : ''}: only an outsider's claim is answered.`] };
  }
  if (!isClaim(body)) return { posted: false, lines: ['The comment says more than a claim, or claims nothing: no answer.'] };
  const marker = markerFor(author);
  const comments = await readComments({ repository, issue, token, apiUrl, fetchImpl });
  if (comments.some((comment) => comment?.user?.login === ANSWERER && String(comment?.body ?? '').includes(marker))) {
    return { posted: false, lines: [`@${author} was already answered on this issue: no second answer.`] };
  }
  const url = `${apiUrl}/repos/${repository}/issues/${issue}/comments`;
  const response = await fetchImpl(url, {
    method: 'POST',
    headers: { ...headers(token), 'Content-Type': 'application/json' },
    body: JSON.stringify({ body: `${reply}\n\n${marker}` }),
  });
  if (!response.ok) throw new Error(`couldn't post the answer: HTTP ${response.status}`);
  return { posted: true, lines: [`Answered @${author}'s claim with the standard reply; no one is assigned.`] };
}

// Run by the workflow: reads its inputs from the environment and docs/replies.md from the checkout, and exits 1 when
// the reply can't be read, a read fails or the post fails.
async function main() {
  const env = process.env;
  try {
    // Anything but "false" is read as a pull request, so a missing or garbled flag answers nothing.
    const isPullRequest = env.IS_PULL_REQUEST !== 'false';
    const mayAnswer = !isPullRequest && isOutsider(env.AUTHOR_ASSOCIATION, env.AUTHOR_TYPE) && isClaim(env.COMMENT_BODY);
    // The reply is read only for a comment that may get it, so a comment from a collaborator never fails the run.
    const reply = mayAnswer ? readClaimReply(await readFile('docs/replies.md', 'utf8')) : '';
    const result = await answerClaim({
      repository: env.REPOSITORY,
      issue: env.ISSUE,
      isPullRequest,
      author: env.AUTHOR,
      association: env.AUTHOR_ASSOCIATION,
      authorType: env.AUTHOR_TYPE,
      body: env.COMMENT_BODY,
      reply,
      token: env.GITHUB_TOKEN,
      apiUrl: env.GITHUB_API_URL || undefined,
    });
    for (const line of result.lines) console.log(line);
  } catch (error) {
    console.log(`Claim reply failed, and nothing was posted: ${error.message}`);
    process.exitCode = 1;
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
