# `tests/Test-LicenseWarning.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-LicenseWarning.ps1`: a project's own `.template\Update-Project.ps1`, and the adoption
  - For a project whose answers have no `license`, the update records a blank answer instead of the Apache-2.0 default, adds no license file and warns with the command that adds one, word for word as `Adopt-Project.ps1` warns
  - With `-Data @{ license = 'Apache-2.0' }` it adds `LICENSE.txt` and `COPYRIGHT.txt` and warns no more
  - A blank answer beside a `LICENSE` file of the repository's own gets no warning
  - Adopting a repository without a license answers blank and warns; one with its own `LICENSE` doesn't
  - An already up-to-date update still warns
  - An answer such as `GPL-3.0-only` without a license file gets the `No license file` warning instead
  - A project with the Apache-2.0 default keeps its answer and license files on update
  - The render passes `license=` only for answers without a `license` line
  - **For:** Always
