# `tests/Test-EnsurePwsh.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-EnsurePwsh.ps1`: the SessionStart hook `template/.claude/hooks/ensure-pwsh.sh`, which makes `pwsh` available in a Claude Code cloud session, and this repository's own copy in `.claude/hooks/`
  - Both copies are identical, have LF line endings and parse as bash
  - With bash, the script exits 0 and prints nothing:
    - outside a cloud session, also with `CLAUDE_CODE_REMOTE=false`
    - in a cloud session that has `pwsh` on the `PATH`
  - On a system it has no pinned package for, it exits 0 with one explanatory line
  - The install itself downloads a package from Microsoft, so it isn't run
  - The bash checks are skipped, with a SKIP line, when bash isn't on the `PATH`
  - **For:** Claude Code, where `workflow_tools` names `claude`, and this repository
