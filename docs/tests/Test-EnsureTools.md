# `tests/Test-EnsureTools.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-EnsureTools.ps1`: the SessionStart hooks that bootstrap a Claude Code cloud session's tools, `.claude/hooks/session-start.sh`, `template/.claude/hooks/ensure-nvs.sh` and `template/.claude/hooks/ensure-githooks.sh`
  - `session-start.sh`:
    - Both copies are identical, have LF line endings and parse as bash
    - The template's and this repository's `.claude/settings.json` each run it from `$CLAUDE_PROJECT_DIR` as the one SessionStart hook, with a timeout of at least 600 seconds
    - With bash, it does nothing outside a cloud session, and exits 0
    - In a cloud session it runs every `ensure-*.sh` beside it in name order, goes on past one that fails and names it, and skips other files
    - It stops one that runs past `ENSURE_SCRIPT_TIMEOUT` seconds, names it and runs the next
  - `ensure-nvs.sh`, with stub `nvs`, `install-nvs.sh` and `node` files:
    - It has LF line endings and parses as bash
    - It exits 0, prints nothing and installs nothing outside a cloud session or without a `.node-version`
    - It accepts the image's matching `node` without installing nvs, and appends the `node` folder to `CLAUDE_ENV_FILE`
    - It installs nvs and selects the `.node-version` Node.js through `use-node.sh` when the `node` on the `PATH` is another release
    - It uses an nvs already there without installing it
    - It exits 0 with one line when installing nvs or selecting Node.js fails
  - `ensure-githooks.sh`, in fixture clones with `.githooks/pre-push` and an `AGENTS.md` that says `protect: hook`, with no global or system Git config:
    - It has LF line endings and parses as bash
    - It exits 0, prints nothing and sets nothing outside a cloud session
    - Run by `session-start.sh` in a cloud session, it sets `core.hooksPath` to `.githooks` in a fresh clone and prints one line, and the state script then prints `protected: hook`; run again, it prints nothing
    - It leaves a clone that sets `core.hooksPath`, has a `.pre-commit-config.yaml`, has a hook of its own in `.git/hooks` or has no `.githooks/pre-push`
    - When Git can't write the config, such as while `.git/config.lock` exists, it prints one line and exits 0
  - Cloning nvs needs the network, so it isn't run
  - **For:** Claude Code, where `workflow_tools` names `claude` (`ensure-nvs.sh` also needs `uses_node`), and this repository
