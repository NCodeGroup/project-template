# `tests/Test-PublishChart.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-PublishChart.ps1`: the steps of `publish-chart.yml` and the gate of `helm-chart.yml`, run from their lines in a `pwsh` process of their own with stand-ins for `helm`, `kubectl`, `cosign` and `gh`
  - `publish-chart.yml`'s version, commit and release checks are `publish-image.yml`'s lines, equal
  - Its images step passes without calling `gh` where the project has no `publish-image.yml`, passes a release whose assets include `image.json`, and fails naming `has no image.json yet` for one without it and naming `gh api` for a failed call
  - Its charts step names each chart from its `Chart.yaml`, sorted by name in ordinal order, and writes the matrix with each chart's key, name, folder and reference under the lowercased owner, a quoted name with a comment being read; it refuses an empty entry, a folder without a `Chart.yaml`, a name an OCI repository doesn't take and a name twice, writing no matrix
  - Its package step, with a stand-in for `helm`, passes for the right `<name>-<version>.tgz`, fails naming what `helm` wrote for another file and fails naming `helm package` on a failed call
  - Its push step tries a failed `helm push` again, three tries in all, waiting 15 and then 30 seconds and a random part of under 5 and reading the registry before each later try, and stops at the digest of a version a failed push stored
  - Its push step, with stand-ins for the registry and `helm`, pushes once to `oci://ghcr.io/<owner>/charts` after a 404 and writes the digest it reads, pushes nothing for a version the registry holds and writes the held digest, and fails writing no digest on a 401 or a 500, a failed login, a failed push, a version missing from five reads after the push and a digest that isn't `sha256`
  - Its push step reads a version the registry doesn't list yet after the push again, five reads in all, waiting 5, 10, 15 and 20 seconds, pushing nothing more, and writes the digest of the read that finds it
  - Its record step, with a stand-in for `gh`, uploads one compact `chart.json` of every entry in the matrix's order with a summary line each, uploads nothing for a release holding the same record, fails without uploading on one holding another, fails before reading the release on a missing entry and fails naming `gh release upload` on a failed upload
  - Its `sign` job's anonymous step pulls the chart with `helm pull` and verifies its signature with `cosign verify`, both with no registry login, and fails naming `helm pull` or `cosign verify` when either fails, never verifying after a failed pull
  - `helm-chart.yml`'s `Helm chart` step passes only for a `Check` result of `success` and fails naming `failure`, `cancelled` and `skipped`
  - `helm-chart.yml`'s lint, CRD and dry-run steps lint and dry-run a chart with each of its `ci/*-values.yaml` files in name order, or once with its default values without one, fail naming the values file when `helm` fails, and apply its `ci/crds/` folder and wait for the CRDs before the dry run, applying nothing without the folder
  - **For:** Always
