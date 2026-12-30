### Fixed

- `.github/copilot/settings.json` sets `contextTier` to `long_context`: its `model` made Copilot CLI drop the `contextTier` of your user settings, so a session ran on the default context window and could stop with "Static system messages and tool definitions exceed the model's usable context budget" ([ADR-0972](template/docs/decisions/project-template/0972-a-repository-that-names-copilot-clis-model-names-its-context-tier-too.md))
