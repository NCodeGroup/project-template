# Plan: Say how the shop's functions are split
Issue: #2

## Goal
`README.md` says that `src/` holds one file for each kind of work, so a reader knows where a new function goes.

## Context for the executor
- Test: `pwsh -NoProfile -File tests/Test-Shop.ps1`
- Conventions: `README.md` wraps its paragraphs at 120 columns.

## Decisions
- The sentence goes in the paragraph that names `src/`, the one place that describes the layout.

## Steps

### [x] 1. Say how src is split
- Files: `README.md` (edit)
- Change: the paragraph that names `src/` gains the words `one file for each kind of work`, and is wrapped again at 120 columns.
- Done when: `if (((Get-Content -Raw -LiteralPath README.md) -replace '\s+', ' ').Contains('one file for each kind of work')) { exit 0 } else { exit 1 }`

## Review checklist
- `pwsh -NoProfile -File tests/Test-Shop.ps1` passes.
