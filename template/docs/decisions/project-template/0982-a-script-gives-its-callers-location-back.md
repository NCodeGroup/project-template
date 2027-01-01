# 0982. A script gives its caller's location back

- **Status:** Accepted
- **Date:** 2027-01-01

## Context

A PowerShell script that runs in a session shares that session's location with whoever called it. A script that runs a
bare `Set-Location` leaves its caller in another folder, so the next command of a chain such as
`./build/install.ps1 && ./build/reset.ps1` fails with a message that names the command, not the script that moved the
caller. Run with `pwsh -File`, as CI runs it, the same script is a child process and moves no one, so the fault shows
only at a person's prompt or in an agent's session.

A Node.js, Python or Bash script runs in a process of its own and can't move its caller. A shell script that is sourced
can.

## Decision

1. **The rule.** A script, in any language, ends with its caller in the directory the caller started in, on success and
   on failure. It prefers not to change directory at all. A PowerShell script that has to uses `Push-Location`, then
   `try` and a `finally` block with `Pop-Location`; a Bash script uses a subshell.
2. **The exemption.** A script whose purpose is to move its caller says so in a comment directly above the command,
   `# Moves the caller: <why>`. A comment without a reason exempts nothing. A command that runs in a session of its own,
   such as a job's script block, takes the same comment.
3. **The check.** `.template/Test-ScriptLocation.ps1` fails on each location command in a `.ps1` or `.psm1` file that no
   `finally` block undoes and no comment exempts. CI runs it in every project, in the job that builds and tests, and
   `build/dod.ps1` runs it in a .NET project, so it is found before a push too.
4. **What it leaves out.** It skips the files `.template/template-owned.txt` lists, which a project can't change and the
   template's own tests check, and `node_modules/` and `vendor/` folders, which hold other authors' code.
5. **Its language.** It is written in PowerShell, the third language of ADR-0021, which has tooling written in Node.js
   first, because it reads the syntax tree PowerShell's own parser gives, and Node.js has no such parser.

## Options considered

- The rule without a check. Rejected: a bare `Set-Location` does no harm where CI runs it, so no test fails for it and a
  review has to spot it.
- A search for the text `Set-Location`. Rejected: it finds comments and strings, misses `cd`, and can't tell whether a
  `finally` block belongs to the command.
- A rule for PSScriptAnalyzer. Rejected: the check would need that module installed in every project's CI, and most
  projects don't run it.
- A check that reads the script's syntax tree, with an exemption that states its reason (chosen).
- The same for other languages. Rejected: only a sourced shell script can move its caller, and a review covers that.

## Consequences

- A project that takes this version with a script that moves its caller fails CI until that script is fixed or says why
  it moves the caller. The check names the file, the line and both ways out.
- The check reads syntax, so it doesn't see a location changed through `Invoke-Expression`, through a command named in a
  variable or in a script another one dot-sources.
- A Pester file that pushes in `BeforeAll` and pops in `AfterAll` restores the location without a `finally` block, so
  it carries the exemption's comment.

## References

- `.template/Test-ScriptLocation.ps1`, `.github/workflows/ci.yml`, `build/dod.ps1`
- [#2113](https://github.com/NCodeGroup/project-template/issues/2113)
