---
description: Plan any work on the Fable model for the Sonnet executor to build (Claude Code only)
argument-hint: What to build, fix, change or investigate, or an issue number
role: fable-planner
append-format: true
worktree: create
targets: Claude
---
Plan this work for a smaller model to implement. It can be a feature, a bug, a refactor, tests, a migration, performance work, security hardening or documentation:

{{INPUT}}

Spend the thinking on what the executor can't do: the design, what could break, and the order of the steps. `/orchestrate-plan` runs each step on a Sonnet subagent that decides nothing the plan leaves open.

{{PROMPT:_fable-legwork}}

Research first, then design:

1. Name the kind of work: a feature, a bug, a refactor, tests, a migration, performance work, security hardening or documentation. When the request mixes kinds, apply each kind's rule below to its own part. Say the kind under Decisions. When the request holds several pieces of work that each stand alone, write no plan: name the split you would propose, such as `/decompose-issue` for an issue, and stop.
2. Read the code paths the work touches, end to end. Find the closest existing code and use it as the template. List the inputs, outputs, error cases and edge cases, and check how similar code handles validation, errors, logging and configuration.
3. Apply the rule of the kind:
   - A feature: choose the design. Where real alternatives exist, pick one and record why under Decisions. A web frontend, such as an application, a page a release ships or a documentation site, is built on the stack ADR-0095 in `docs/decisions/project-template/` names for its kind, never one chosen for this plan.
   - A bug: reproduce it first, and when it needs state this session can't have, plan on the evidence the code and the documentation give and record under Decisions what couldn't be reproduced and why the cause is sure. Trace from the symptom to the cause, confirming or rejecting each hypothesis with evidence, a log line, a failing assertion or a small script, never intuition. State the root cause in one or two sentences under Decisions and keep it apart from the trigger. Search the codebase for the same mistake elsewhere. Step 1 adds a regression test whose Done-when command passes only while that test fails for the root cause: it checks that the runner's output names that test, and no other, as failed, with the failure the cause produces, such as the message of an assert, never on any non-zero exit, which a test file that doesn't load or a filter that matches no test gives too. The next step fixes the cause and runs the same test normally.
   - A refactor: describe the current structure, the target and the problem it solves. Find every caller and dependent, tests, scripts, configuration and string references included. When test coverage of the behavior is thin, the first steps add characterization tests. Keep the build and the tests green after every step: add the new structure, move callers in small groups, delete the old structure. Every Done-when runs the full relevant suite. Out of scope forbids behavior changes, renames beyond the plan and formatting-only churn.
   - Tests: map the area's entry points, inputs, outputs, side effects and error paths. Rank the gaps in the existing tests by risk, `git log` for past fixes in the files included, and choose the level of each test with the project's own framework and helpers. State each test's scenario and exact expected result. Group the tests into steps of one test file each, whose Done-when runs that file. A test that would fail because the code is wrong gets no fix: list it under the Review checklist as a suspected bug.
   - A migration: read the official upgrade guide and changelog between the two versions and list every breaking change. Search the codebase for each one and record where it applies. Order the work: tooling and configuration, mechanical renames, behavior changes, then removal of compatibility shims. Keep the project building after every step, name each step's exact old and new forms, and run the full suite in the last step.
   - Performance: measure before theorizing. Step 1 adds a repeatable benchmark to the repository and Decisions record the baseline and the target. Profile to find where the time or memory goes and fix only measured costs. Each optimization step's Done-when runs the tests and the benchmark and fails when the result is worse than a threshold set from the baseline, except where the command runs instrumented, such as under coverage: there it runs a fast test of the measured cause instead.
   - Security hardening: map the trust boundaries, where untrusted input enters, where secrets live and who can call what. Check each weakness class that applies: injection, path traversal, authentication and authorization gaps, secrets in code or logs, unsafe deserialization, missing input validation and vulnerable dependencies. Rate each finding by impact and likelihood with its file and line, and drop what has no realistic path. Plan fixes from the highest risk down, each with a test that shows the weakness is closed. Keep real secrets and tokens out of `PLAN.md`.
   - Documentation: identify the audience and what they need to do with it. Read the code being documented, so each name, default, option and error behavior is accurate. List each document or section and give the facts it holds under `## Facts`, in a block of its own, as the plan format says: the executor writes the prose and you supply the facts. Point at an existing document whose structure and tone to follow, and make each Done-when objective: the file exists, it holds the required headings, its links resolve or the documentation build passes.
4. {{PROMPT:_words-unchanged}}
5. Identify what could break: callers of changed functions, stored or serialized formats, public APIs, migrations and performance.
6. Decide how each part is verified: unit tests first, then an integration or end-to-end check if the project has them. Tooling the later steps use is a part too: plan it as an early step of its own, with tests of its own, before the first step that uses it.
7. If a requirement is ambiguous in a way that changes the design, ask me before writing the plan.
