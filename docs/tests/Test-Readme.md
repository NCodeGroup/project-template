# `tests/Test-Readme.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-Readme.ps1`: libraries Copier renders with different answers pass `.template/Test-Readme.ps1`, so the Jinja and the script render the same header and `## Project` block
  - Each gap is named with exit code 1 and a last line that names the fix
  - `-WarnOnly` exits 0
  - `-Fix` renders an edited block again and adds a missing one, keeping CRLF endings and a library's own badges below the header
  - A package readme's and the `## Project` block's gaps also exit 1
  - A project file under `artifacts/` or a folder Git ignores is no package
  - A project whose `IsPackable` MSBuild reads as false, such as one a `Directory.Build.props` turns off, is no package
  - A project file MSBuild can't load fails the check with exit code 1, naming the project and MSBuild's error
  - `-Render` adds no block
  - The `## Project` block links `CHANGELOG.md` once it exists, and speaks of what the product does until its first stable release only while `AGENTS.md` says `pre-release: untracked`, before and after the first stable version is tagged; a library rendered with `pre_release` tracked gets the same line from the Jinja
  - A library's CI checks the layout only through `build/dod.ps1`, with no step of its own, and a Python project gets neither the check nor the script
  - A library's criteria map checks its documentation site's headers only where `docs_url` names a site, and every map says to unshallow a clone before the credentials scan
  - **For:** Always
