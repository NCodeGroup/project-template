# `tests/Test-KanbanBoard.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-KanbanBoard.ps1`: `node --test tests/node/kanban-board.test.mjs` passes, whose cases drive `tools/kanban-board.mjs` with a stand-in `gh`:
  - It adopts the project `--project` or `--title` names, or creates one
  - It sets the Status columns Backlog, Ready, In progress, In review and Done in order, keeping every other option
  - It puts the work-in-progress limit in the description and reports each built-in workflow
  - It returns 1 with no later change on a bad argument, a failed call, an answer without data or a `gh` call that times out
  - **For:** Always
