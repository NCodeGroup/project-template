# Plan: Fix the typo in the target's README
Issue: #4
Target: fixture/target

## Goal
The last line of the target's `README.md` starts with `Teh`; it should start with `The`.

## Context for the executor
- Build: none
- Test: none
- Conventions: the step's file lies in the target's clone, `target`, beside the main checkout.

## Decisions
- The plan changes only the target's `README.md`, so it has no `Release:` line and no changelog step.

## Steps

### [x] 1. Correct the README's last line
- Files: `README.md` (edit)
- Change: in the target's `README.md`, replace `Teh target's files` with `The target's files`.
- Done when: `$c = Join-Path (Split-Path -Parent (Split-Path -Parent (git rev-parse --path-format=absolute --git-common-dir))) 'target'; $t = Get-Content -Raw -LiteralPath (Join-Path $c 'README.md'); if ($t.Contains('The target''s files') -and -not $t.Contains('Teh')) { exit 0 } else { exit 1 }`

## Pull request to the target
- Title: Fix the typo in the README's last line

The last line of `README.md` started with `Teh`; it now starts with `The`.
