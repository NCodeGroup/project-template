# `tests/Test-UpdateTemplateAddress.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdateTemplateAddress.ps1`: a project's own `.template\Update-Project.ps1`, for a project whose `_src_path` names a folder that doesn't exist
  - It moves `_src_path`:
    - to `https://github.com/NCodeGroup/project-template.git`
    - or with `-TemplateClone` to that clone's `origin` remote, without the user name and token of an https origin and with a GitHub SSH origin as its `https://` address
  - It says so, and when the project is already current commits only that line and, when it changes, the list `.template/template-owned.txt` that every update writes
  - When a later version's script differs, the update hands over to it and that script makes the move in the update's commit, as it does for a project on the old `polewskm/project-template` address
  - A `-TemplateClone` whose origin is a GitHub `ssh://` address moves it to that address's `https://` form, and one with a local path as its origin or none to `https://github.com/NCodeGroup/project-template.git`
  - **For:** Always
