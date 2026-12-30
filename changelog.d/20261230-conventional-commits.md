### Added

- `.githooks/commit-msg` and `.template/check-commit-message.mjs` refuse a commit whose first line isn't Conventional Commits, `type(scope): description`; Git's own subjects and the subjects the template's workflow and scripts write, such as `Plan step 3: <title>`, pass, and a commit goes through with a notice where Node.js is missing. A clone turns it on with `git config core.hooksPath .githooks`, as it does `pre-push` ([ADR-0976](template/docs/decisions/project-template/0976-commit-subjects-and-pull-request-titles-follow-conventional-commits.md))

### Changed

- A new project's `AGENTS.md` sets `pr-format: AGENTS.md#Pull requests` and has a `## Pull requests` section, so `/ship-plan` and `/run-issues` title a pull request as Conventional Commits; the project's instructions and `CONTRIBUTING.md` state the rule. A project made earlier adds the line and the section to its own `AGENTS.md` to follow it ([ADR-0976](template/docs/decisions/project-template/0976-commit-subjects-and-pull-request-titles-follow-conventional-commits.md))
