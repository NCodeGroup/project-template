# `tests/Test-TemplateUpdate.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-TemplateUpdate.ps1`: `.template/Get-TemplateUpdate.ps1`, on a fixture template repository whose tags carry a fixture changelog and a stand-in for `gh`
  - It says nothing and opens nothing when the project is current, also on a version between tags
  - One version behind, it:
    - creates the missing label
    - opens one issue titled with the newest version, labeled `template-update`, with that version's section and nothing from `[Unreleased]`, the project's own version or the link definitions
    - gives it the type Task
    - when GitHub refuses the type, still opens it, warns and exits 0
  - It changes nothing on a second run
  - Three versions behind, it edits and retitles that same issue, with the three sections newest first
  - For versions whose changes are still in entry files, it lists each version's entry files under that version, newest first, leaves out the files the project's version has, and warns when it can't fetch the project's tag for a reason other than its absence
  - It closes it with a comment once the project is current
  - It ignores tags that aren't versions
  - It keeps a section that, with its two closing line breaks, brings the body to exactly 60,000 characters, and leaves out one a character longer
  - It closes the notice for a project ahead of the newest tag
  - It fails on a template it can't read, or when a `gh` call fails, without reporting a change
  - **For:** Always
