# kanban-board.mjs

> Part of the [Project Template README](../README.md).

A project, or the organization, can show its stories on a GitHub Project whose Status field has the Kanban columns of [ADR-0042](../template/docs/decisions/project-template/0042-work-is-planned-as-epics-stories-and-plan-steps-on-a-kanban-flow.md): Backlog, Ready, In progress, In review and Done. `tools/kanban-board.mjs` sets one up, on Node.js with no packages.

## Run It

Run the first command once, then the second.

```powershell
gh auth refresh -h github.com -s project
node tools/kanban-board.mjs --owner NCodeGroup --repo NCodeGroup/<name>
```

- Without the `project` scope, the script says so and changes nothing.

## What It Sets

The script sets up the project and its Status field.

- It adopts the project titled `Kanban`, the one `--project <number>` names or the one `--title <title>` names, or creates it.
- It links the project to the `--repo` repository.
- It sets the Status options in the order of the columns, keeping each item's status and any other option.
- It sets the board's description to the work-in-progress limit, two stories in progress and in review together, or `--wip-limit <n>`.

## What It Leaves to You

GitHub's API does not set a built-in workflow or create or change a view, so the script lists the steps for you.

- **Built-in workflows:** it lists each one the board needs and whether it is on.
  - "Item closed" and "Pull request merged" move an item to Done, and GitHub turns them on for a new project.
  - "Item added to project" is set to Backlog.
  - "Auto-add to project" is one you turn on in the project's workflow settings.
- **View:** it gives the steps that group the board by Parent issue.
  - Each epic becomes a swimlane of its stories.
  - The issues without a parent collect in the No Parent issue group at the bottom, which shows at a glance the work that stands alone.
- **Fields:** the steps also add the Type and Sub-issues progress fields, so each card shows its type and each epic how far along it is.
  - They also sort by Type, to keep each lane's types together.
- **Iteration:** the board has no iteration field, so a team that wants sprints adds one in the project's settings.

## After Setup

The script ends with the line for the project's `AGENTS.md` Landing section, such as `- board: NCodeGroup/7`. Then the planning skills move the work across the board.

- `/triage-issues` moves each ready story to Ready.
- A plan snapshot moves its issues to In progress.
- `/ship-plan` moves them to In review when it opens the pull request.
- A move that fails, as in a Claude Code cloud session whose network allows only repository paths, is reported and stops nothing.
- For the organization's private Project over every repository, with its Iteration, Release, Priority and Target date fields and its table and roadmap views, see [Set Up Private Planning](planning.md).
