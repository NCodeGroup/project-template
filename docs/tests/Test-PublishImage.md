# `tests/Test-PublishImage.ps1`

> Part of [The Template's Tests](../tests.md).

- `tests/Test-PublishImage.ps1`: the steps of `container-image.yml` and `publish-image.yml`, run from their lines in a `pwsh` process of their own with stand-ins
  - `container-image.yml`'s `Container image` step, run from its lines, passes for a build result of `success` and fails naming the result for `failure`, `cancelled` and `skipped`
  - The images, record, visibility, digest and attestation steps of `publish-image.yml`, with a stand-in for `gh`:
    - Each Dockerfile is paired with its name, the repository's for one unnamed image or the `container_image` answer's after the owner, lowercased, and the images are sorted by name in ordinal order
    - It writes a build for each image and platform, in that order, with its native runner, `ubuntu-latest` for `linux/amd64` and `ubuntu-24.04-arm` for `linux/arm64`, and refuses a platform no runner hosts, one in another case, an empty one and one twice
    - It refuses two Dockerfiles without names, fewer names than Dockerfiles, an empty entry and a name twice
    - It refuses a name the registry doesn't take, such as a repository called `.github`, a name ending in a slash, one with `..` or one with other Unicode letters
    - A release without an `image.json` gets one upload of the exact compact list of every image's entry, in the matrix's order, with a summary line for each, and one image is recorded as a list of one
    - A release holding that record uploads nothing, exits 0 and says `nothing to record`
    - A release holding another record, with another digest, one image as a single object or the images in another order, fails, uploads nothing and says `never rewritten`
    - A missing entry, or one for another image or tag or without a `sha256` digest, fails naming the image and the entry's file before the release is read
    - A failed upload fails and says `gh release upload failed`
    - A failed release lookup or a failed read of the held `image.json` fails naming `gh api`, and uploads nothing
    - A public package gets no warning, notice or summary line; a private one gets a warning and a summary line naming its page, under `orgs/` for an organization and `users/` for a user, with a `/` in its name written `%2F`
    - A failed read, an answer without `visibility` and one that isn't JSON each get a notice naming the call, and the step exits 0
    - The record lists each image's index digest and each platform's digest, and the publish job's digest step hands both on, refusing an entry for another image or without a `sha256` digest
    - The attest job's digest step hands the index's digest on as `INDEX_DIGEST` and the platform's as `DIGEST`, and refuses an entry for another image, without an index digest or without the platform's `sha256` digest
    - The attest job's pre-check writes `attested=true` when `gh attestation verify` passes and `attested=false` when it fails, exiting 0 either way, and its verify step fails naming `gh attestation verify` when the attestation doesn't verify, and the `sign` job holds the same lines
    - The SBOM pre-check writes `sbom-attested=true` or `sbom-attested=false` the same way for the predicate type `https://spdx.dev/Document/v2.3`, and its verify step checks the platform's and the index's digest and fails naming `gh attestation verify --predicate-type`
    - The cosign sign step signs, with `--yes`, only the digests of the index and the platforms that don't verify yet, signs none when all verify, and fails naming `cosign sign`.
    - Its verify step passes when the index and every platform verify and fails naming `cosign verify` and the digest that doesn't; where `PUBLIC_PACKAGES` is `true`, an anonymous verify that fails fails the step, naming each digest and the answer
    - The image check step, run from the same lines in both workflows, passes when no `<Dockerfile>.test.ps1` exists, saying there is nothing to check, runs one that exits 0 with `-Image` and `-Platform`, and fails naming one that exits non-zero and its exit code
    - The release workflows check writes `workflows=[]` for a blank answer and the file names in the answer's order for workflows with a `workflow_dispatch` trigger and a `tag` input, and refuses, writing nothing, a missing file, no trigger, no `tag` input, `publish-image.yml`, a path outside `.github/workflows/` and a name twice
    - The dispatch step starts each workflow once on the tag with the tag as its `tag` input and names it in the summary; when one fails to start, the next still starts, and the step then fails naming the one that failed
  - The gates of `publish-image.yml` before and at the push, run from its lines:
    - Its version step passes a run on the tag and refuses one on a branch, saying to set Use workflow from to the tag
    - In a temporary repository, its commit check passes a tag on `main`, writing the commit it checked and saying `The tagged commit is on main.`, reads no rules for it, and names `git merge-base`'s exit code when git can't compare
    - With a stand-in for `gh` that serves each branch's rules, the same check passes a tag a protected release line holds, naming the line and reading `rules/branches/release%2Fv1.0`; a protected release line is a branch other than `main` whose rules include `pull_request`, `non_fast_forward` and `deletion`
    - It refuses a tag on a branch whose rules don't protect it, saying the commit isn't on `main` or on a protected release line, and refuses, naming the branch, when the rules can't be read
      - The same check, run from `publish.yml`'s lines, refuses a tag off `main` naming `main`, passes a tag a protected release line holds, naming the line, and refuses, naming the branch, when the rules can't be read
    - With a stand-in for `gh`, its release check passes a mutable release and refuses an immutable one, saying nothing is pushed, and a missing one
    - With stand-ins for the registry and `docker`, its push step pushes only after a 404 and then writes the digest it reads, and pushes nothing for a tag the registry holds, writing the digest it holds; it pushes each platform's image by digest with `crane` and then creates one index under the tag, and reads the index back
    - It fails and writes no digest on a 401 or a 500, pushing nothing, on a tag the registry doesn't list after the push, on a 200 whose digest is missing or isn't `sha256:` and 64 lowercase hex digits, pushing nothing over the tag, and on a failed `docker load`, `docker login`, `docker tag`, `crane push` or index creation, and on a platform digest that isn't `sha256`
    - Its push step reads every platform's digest first, then tries a failed `crane push` or index creation again, three tries in all, waiting 15 and then 30 seconds and a random part of under 5 and reading the registry before each later try, and stops at the digest of a tag a failed push stored
    - Its push step also fails, writing no platforms, on an index that misses a platform, has an extra image or is a plain manifest
  - **For:** Always
