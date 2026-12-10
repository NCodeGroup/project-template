# `tests/Test-Evals.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-Evals.ps1`: the evals in `tests/evals/`, with a stand-in for `claude` and no model
  - Each grader passes a run that meets it and fails one that doesn't:
    - `plan-parses`: `Get-PlanState.ps1` reads the plan's title and steps, and each step has a `- Files:` line and a `- Done when:` command
    - `step-files`: each step names one to three files that the fixture has or that the step creates, or `none`
    - `comment`: an issue comment starts with the fixture's text, such as `Plan snapshot.`
    - `done-when`: the step is marked `[x]` and its Done-when command exits 0
    - `diff-within-files`: the run changed only the files the step's `- Files:` line lists, or files in a folder it names, such as `src/`
  - A plan's steps are read outside its fenced code blocks: a `# comment` in a fence doesn't end a step, and a step heading quoted in one is no step, and a plan with CRLF line endings reads as one with LF
  - `/plan-issue` runs on Opus and `/execute-step` on Sonnet, as their front matter gives their stages
  - A fixture is read from `tests/evals/<command>/<case>/eval.json`, and an unknown fixture or grader is refused, as is an `eval.json` that isn't JSON, names another command or a path that doesn't exist, has no graders, has the `comment` grader with no text, or has a rubric entry without its `id` or `criterion`, each with a message that says which
  - `-SetupOnly` builds every fixture `Get-EvalFixture` finds under `tests/evals/`, serves its issue through the `gh` stand-in and checks that its known plan's Done-when command fails before a run
  - `-SetupOnly` fails a project that lacks its command's files or the `template-feedback: none` line, an issue the `gh` stand-in serves no title for, giving what `gh` printed on stderr, and a known plan whose Done-when command already exits 0
  - With a stand-in for `claude`, the harness:
    - passes the command, its stage's model and the budget left, in the fixture's project
    - passes a good plan and fails a plan with no Done-when line, without calling the judge
    - skips the fixtures left once the run's budget is spent
    - passes an `/execute-step` run that makes the step's change and fails one that also changes a file the step doesn't list
    - has an Opus judge score the rubric through `--json-schema` once every grader passes, and reports its scores and cost
    - fails a fixture whose `claude` session fails, without calling the judge
    - fails a run that finds no `eval.json`, rather than passing it
    - counts a judge whose cost it can't read as spending the budget left, so the fixtures after it are skipped
    - keeps a file of the caller's in `-Work`, and replaces only each fixture's folder and the reports
  - The judge scores nothing and says why when its CLI isn't found or it prints no JSON, and says how many criteria it scored when it scores fewer than the rubric holds
  - A judge whose output has no `total_cost_usd` has an unknown cost, with a warning that names its `judge.json`
  - No judge runs when `git add --intent-to-add` or `git diff` fails, and its note gives the command and git's error; a judge that stops with an error once its CLI is found has an unknown cost, with a warning
  - A Copilot run's cost is its AI credits in US dollars
  - `.github/workflows/evals.yml` runs only on `workflow_dispatch`, in the `evals` environment, with `id-token: write` on its job, reads no secret, and runs the harness through `tests/evals/identity-token.mjs` with the federation rule's four `vars.` variables
  - `tests/evals/identity-token.mjs`, through `node --test tests/node/identity-token.test.mjs` and a stand-in for GitHub's token endpoint:
    - runs the command with the job's token in the file `ANTHROPIC_IDENTITY_TOKEN_FILE` names, asked for with the audience `https://api.anthropic.com`, and an `oidc_federation` profile, and exits with the command's exit code
    - keeps `ACTIONS_ID_TOKEN_REQUEST_URL`, `ACTIONS_ID_TOKEN_REQUEST_TOKEN`, `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` and an empty `ANTHROPIC_` variable from the command, and deletes its folder after
    - writes a new token to the file every refresh until the command exits
    - runs nothing and exits 1 when the job lacks `id-token: write`, GitHub refuses the token or a federation variable is missing, naming each one missing
  - `.github/workflows/evals.yml` installs Claude Code with `pnpm install --frozen-lockfile` from `tests/claude-code`, never with `npm install --global`: its `package.json` pins Claude Code exactly, its `pnpm-lock.yaml` locks that pin, its `pnpm-workspace.yaml` allows only Claude Code's build script, and Dependabot's `npm` entry for `/tests/claude-code` keeps the pin current
  - **For:** Always
