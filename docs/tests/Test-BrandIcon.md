# `tests/Test-BrandIcon.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-BrandIcon.ps1`: `node vendor-brand.mjs --check` passes, so `template/NCodeGroup.png` and `vendor-brand.mjs` hold the SHA-256 `brand.lock.json` pins for the NCodeGroup/brand release it names, and the check fails, naming the icon, once a copy of it is removed or holds something else
  - **For:** Always
