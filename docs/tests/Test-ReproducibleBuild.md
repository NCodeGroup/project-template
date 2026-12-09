# `tests/Test-ReproducibleBuild.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-ReproducibleBuild.ps1`: `.template/Test-ReproducibleBuild.ps1`, on a generated class library fixture
  - It prints that two packs match entry by entry
  - It deletes the fixture project's `bin` and `obj` folders and leaves those under the fixture's own `.claude`, `artifacts` and `node_modules` folders in place
  - It exits 1 and names the difference when the build takes a value from the clock
  - It reports that a project with no package has none to compare
  - **For:** Always
