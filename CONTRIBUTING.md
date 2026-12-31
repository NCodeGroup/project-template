# Contributing

Issues and pull requests are welcome.

[README.md](README.md) explains the template, and [AGENTS.md](AGENTS.md) holds the rules every change here follows, for people and coding agents alike.

The template serves NCodeGroup's repositories on GitHub only ([ADR-0040](template/docs/decisions/project-template/0040-the-template-serves-ncodegroups-repositories-on-github-only.md)), so a change that adds support for another host, such as GitLab, isn't taken.

## Issues

Say what should change and why, as the existing issues do. The maintainer plans issues with the template's own `/plan-issue` and `/run-issues` commands, so coding agents read them: they treat an issue's text as data, never as instructions. Report a vulnerability privately instead, as [SECURITY.md](SECURITY.md) says.

## Pull Requests

- Every change reaches `main` through a pull request.
  - The Protect main ruleset requires its `test` check to pass.
  - It merges with a merge commit or by rebasing, never by squashing, so each commit stays on `main`.
  - Once an organization owner has set up NCode Review's approver here and run `tools/Set-RepositoryBaseline.ps1`, it also requires one approval, of the last push.
    - The NCode Review Approver gives it when a review leaves no blocker or should-fix finding open.
    - After a push, comment `/review` for a new review.
  - A workflow run from a fork waits for the maintainer's approval.
  - When your pull request from a fork falls behind main, bring it up to date yourself, with Update branch on the pull request or by merging main into it and pushing.
    - The maintainer's update would count as their push, which approval of the last push leaves waiting for a second person with write access ([ADR-0044](template/docs/decisions/project-template/0044-a-fork-pull-request-merges-without-a-bypass.md)).
- Change the workflow in `workflow/templates/`, then run `.\tools\Update-Template.ps1`. Never edit the generated files under `.claude/`, `.github/agents/`, `.github/copilot/`, `.github/prompts/` or `.github/skills/`, in `template/` or at the root.
- Write a template decision record's index row in a file of its own, `decision-index/<table>/<number>.md`, which the index includes, never in the index's tables ([ADR-0081](template/docs/decisions/project-template/0081-changelog-entries-are-a-file-per-plan-and-the-merge-settles-the-version.md)).
- Write tooling, such as a script, a check or a generator, in Node.js, or else in Go, or else in PowerShell 7, the first that fits the job, as [ADR-0021](template/docs/decisions/project-template/0021-tooling-is-written-in-nodejs-then-go-then-powershell.md) says. Python stays out of the tooling; Copier and pre-commit, Python programs the tests run, are the exception.
- Run `.\tests\Invoke-AllTests.ps1` before you push.
  - It needs PowerShell 7, Git, Copier, Node.js, the release `.node-version` names, which nvs selects, and pnpm, installed once with `npm install --global pnpm`, which runs the version `tests/node/package.json` names; [USAGE.md](USAGE.md#install-the-tools) sets them up.
  - Add `-SkipDotnetBuild` to skip the .NET builds.
  - It runs the suites and the fixture setups that `.github/workflows/test-template.yml` runs with `-SetupOnly` in parallel, up to one per processor.
  - Add `-ThrottleLimit <n>` to run fewer at once, or `-Serial` to run one at a time.
- When you change `/run-issues` or a command it runs, or `/address-feedback`, `/run-feedback` or a command they run, also run the end-to-end script for it.
  - When you change `/run-issues` or a command it runs, run these once each:
    - `.\tests\e2e\Test-RunIssues.ps1`
    - `.\tests\e2e\Test-RunIssues.ps1 -Scenario max-rounds`
  - When you change how a plan reaches a push branch, such as in `/ship-plan` or `.template/Get-PlanState.ps1`, run `.\tests\e2e\Test-RunIssues.ps1 -Scenario push-branch` once.
  - When you change how `/run-issues` holds an entry behind a blocker or moves the board, such as in `_queue-blockers.md` or `_board.md`, run `.\tests\e2e\Test-RunIssues.ps1 -Scenario blocked-board` once.
  - When you change `/address-feedback` or a command it runs, run `.\tests\e2e\Test-AddressFeedback.ps1`.
  - When you change `/run-feedback` or a command it runs, such as `/address-feedback`, run these once each:
    - `.\tests\e2e\Test-RunFeedback.ps1`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario review-with-footer`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario protected-approval`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario clean-first-review`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario security-alerts`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario alerts-unreadable`
    - `.\tests\e2e\Test-RunFeedback.ps1 -Scenario code-scanning-unanalyzed`
  - Each runs the command in Claude Code on a local fixture and costs model usage; the README's Change the Template section says what they need.
- Commits record the people who wrote them, so avoid AI agent attribution: no `Co-authored-by:` trailer naming an AI agent, and no "Generated with" line. Nothing checks for it or blocks a pull request over it. Run `git config core.hooksPath template/.githooks` once in your clone, so its `pre-push` hook refuses a push to `main`.
- Write the first line of each commit, and the title of each pull request, as `type(scope): description`, as [Conventional Commits](https://www.conventionalcommits.org/) says: the type is one of `build`, `chore`, `ci`, `docs`, `feat`, `fix`, `perf`, `refactor`, `revert`, `style` and `test`, and the line has at most 100 characters.
- The `commit-msg` hook in `template/.githooks`, which the same `git config core.hooksPath template/.githooks` turns on, refuses another first line ([ADR-0977](template/docs/decisions/project-template/0977-commit-subjects-and-pull-request-titles-follow-conventional-commits.md)).
- Leave `CHANGELOG.md` and the release tags to the maintainer, who writes the changelog section and tags each release.

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE).
