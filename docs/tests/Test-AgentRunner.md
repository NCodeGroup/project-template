# `tests/Test-AgentRunner.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-AgentRunner.ps1`: `tests/e2e/Agent.ps1`, against stand-ins for `claude` and `copilot`
  - It runs a prompt and resumes its session with each tool's flags:
    - Claude Code's `--permission-mode bypassPermissions` and `--strict-mcp-config`
    - Copilot's `--allow-all`, `--no-ask-user`, `--disable-builtin-mcps` and `--secret-env-vars=COPILOT_GITHUB_TOKEN` in a `COPILOT_HOME` of its own with `COPILOT_ALLOW_ALL=true` and the token it read before the run
  - It puts the environment back
  - It reads the session and adds up the cost, a Copilot session's from its AI credits
  - It prints the command that continues the session
  - It fails a run that returns no session, and a Copilot run that ran no skill for its slash command or loaded an MCP server
  - It fails a Claude Code run whose answer has `is_error: true`, naming its `result`, `api_error_status` and `terminal_reason`
  - It takes `GH_TOKEN` when `COPILOT_GITHUB_TOKEN` is unset, with a warning that a general token is in use
  - It caps a Copilot session at 30 AI credits at least and passes no cap for a budget of 0
  - It warns with the path of a usage file it can't read and prints the cost as unknown or as at least what it read
  - It stops a run past `-TimeoutMinutes` with its child processes and fails its session check
  - It names each tool's run checkout and installed command
  - **For:** Always
