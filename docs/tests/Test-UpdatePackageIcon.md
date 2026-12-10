# `tests/Test-UpdatePackageIcon.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-UpdatePackageIcon.ps1`: an update from a version whose `_skip_if_exists` lists `/NCodeGroup.png` to one where it is template-owned
  - It commits without a conflict
  - It leaves a library with the new version's icon byte for byte:
    - listing it as modified when the library kept the old version's icon
    - listing it as refreshed when it had one of its own
  - It keeps an icon `project_owned_files` names, listing it as neither
  - **For:** Always
