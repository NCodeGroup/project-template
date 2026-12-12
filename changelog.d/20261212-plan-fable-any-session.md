### Fixed

- `/plan-fable` and `/replan-fable` work from a session on any model: a session whose system prompt names another model, such as a cloud session, gathers the facts with Sonnet subagents, hands the planning to one subagent on Fable through the Agent tool, relays its questions and does the dry run, the commits and the posts itself, instead of stopping and saying to run `/model fable`, and stops and says so where Fable isn't available ([ADR-0909](template/docs/decisions/project-template/0909-a-session-on-any-model-starts-plan-fable-which-hands-the-planning-to-a-subagent-on-fable.md))
