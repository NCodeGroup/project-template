### Added

- `.template/check-instructions.mjs`, which CI's `Markdown checks` job and `build/dod.ps1` run through `check-markdown.mjs`, fails when a project's instruction files fill an agent's context: one over 65,000 characters, or more than 160,000 that every session loads or that touching one file adds. A project over a limit when it takes this version splits the file by topic, or runs `node .template/check-instructions.mjs --write`, commits `.github/instructions/budgets.json` and files the split as an issue. It also fails on a file in `.github/instructions/` with no `applyTo`, on an `@` import Copilot CLI loads twice, and on a scoped file no `.claude/rules/` file names for the same paths ([ADR-0976](template/docs/decisions/project-template/0976-an-instruction-file-loads-with-the-files-its-rules-govern-within-a-size-limit.md))

### Changed

- The template rules say where a rule goes: in the instruction file whose scope it governs, with an index in the area's own file for the topics split from it ([ADR-0976](template/docs/decisions/project-template/0976-an-instruction-file-loads-with-the-files-its-rules-govern-within-a-size-limit.md))
