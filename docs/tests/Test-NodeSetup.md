# `tests/Test-NodeSetup.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-NodeSetup.ps1`: the template's Node.js setup scripts `.template/Initialize-Nvs.ps1`, `Use-Node.ps1`, `use-node.sh` and `install-nvs.sh`, and this repository's `tests/Use-Node.ps1`, copied into fixture project folders
  - Every check passes `-HomeDirectory` and `-ProfilePath` or sets `NVS_HOME` itself, so nothing touches the real home folder or profile
  - `Initialize-Nvs.ps1`:
    - It writes the bash and PowerShell profile blocks once, not twice, and leaves a profile that already names `nvs.ps1` alone
    - It replaces an earlier PowerShell block that dot-sourced `nvs.ps1`, once, with LF or CRLF line endings
    - It leaves a current block with CRLF line endings and a profile with the first marker alone, byte for byte
    - It installs the `.node-version` release by running `nvs.ps1` as the nvs command with `add` and then `link`, never without arguments, which opens nvs's menu
    - When `nvs.ps1` is missing, it throws the pinned winget text on Windows and writes nothing
    - Elsewhere it installs nvs through `install-nvs.sh` (a stub here) and then writes the profile blocks, or throws and writes nothing when that fails
  - `Use-Node.ps1` and `use-node.sh`:
    - With a stub nvs that puts a stub `node` on the `PATH`, both put it there, `Use-Node.ps1` by running `nvs.ps1` once, with `use 26`
    - With a stub nvs that does nothing and no `node` on the `PATH`, both fail with a message naming `Initialize-Nvs.ps1`
    - Both accept a `node` on the `PATH` that is the release `.node-version` names without calling nvs, and select it through a stub nvs otherwise
    - Both apply the same rule: the major version, an exact version, 26.1 refusing 26.10.0, and a case-sensitive `v`
    - Both report an empty `.node-version`
    - `use-node.sh` finds its `.node-version` in a shell whose `cd` prints a line, as a hook on a change of folder can
    - `use-node.sh` reports a missing `.node-version`, also under `set -eo pipefail`
    - The bash checks run under `-eo pipefail`, as GitHub Actions does, so a refusal still prints its message
    - In zsh, which sets no `BASH_SOURCE`, `use-node.sh` still finds the `.node-version` beside its own folder from any current folder, selects its release and leaves no variable behind; without `zsh`, as on Windows, those checks are skipped
  - `install-nvs.sh`:
    - It parses as bash and does nothing when the nvs home has `nvs.sh`
    - It refuses an nvs home that exists without it, and leaves it alone
    - It, `Initialize-Nvs.ps1` and `USAGE.md` pin the same nvs release
  - This repository's own prelude, `tests/Use-Node.ps1`, dot-sourced with `$ErrorActionPreference` set to `Stop`:
    - It selects the `.node-version` node with `nvs use`, or with `nvs add` and `nvs use` again when that alone doesn't, and leaves a matching `node` on the `PATH` alone without calling nvs
    - Without nvs, for an empty `.node-version`, or for 26.1 and a `node` 26.10.0, it warns and leaves the `PATH` as it is, never throws, leaves `$LASTEXITCODE` at 0 and leaves no variable behind
  - The `Use-Node.ps1` and `use-node.sh` checks run with a `PATH` of the system folders alone, so an nvs or `node` the PC has can't stand in for the stubs
  - The `use-node.sh` and `install-nvs.sh` checks run only on Linux and macOS, as in CI
  - **For:** Node.js, when `uses_node`
