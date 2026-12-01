# 0071. A release publishes its container image to the GitHub container registry

- **Status:** Accepted
- **Date:** 2026-12-01
- **Amends:** 0016, 0028

## Context

`container-image.yml` builds and scans the image of a project whose `container_dockerfile` answer names a Dockerfile on
every pull request and pushes nothing: its check is the merge gate of
[ADR-0064](0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md). A release
([ADR-0016](0016-releases-are-tagged-and-published-when-their-pull-request-merges.md)) ships no image, so nothing, such
as `/run-epic` ([ADR-0070](0070-a-story-blocked-by-a-release-starts-once-the-release-is-published.md)), knows when a
version of the image can be pulled. The merge is the decision to release
([ADR-0063](0063-the-default-branch-is-always-deployable-and-the-merge-gate-is-the-only-gate.md)), so the image needs no
second approval after it.

## Decision

Once `tag-release.yml` publishes a release, a project that builds a container image starts a template-owned workflow,
`.github/workflows/publish-image.yml`, that builds the tagged commit's image, pushes it to the GitHub container registry
and records it on the release.

1. Trigger: `Publish-Release.ps1` starts `publish-image.yml` through `workflow_dispatch` on the tag, with the tag as
   input, only when it published the release, beside the package publishers, and fails naming the trigger when the
   workflow has none. The workflow also runs on `release: published` and by hand. Before it builds, it refuses a tag
   that is not a version, a commit that is not on the default branch, a missing GitHub release and an immutable one.
2. Name: `ghcr.io/<owner>/<repository>`, lowercased. The `container_image` answer replaces the part after the owner,
   such as `api` or `platform/api`, and never the owner, since `GITHUB_TOKEN` pushes only under it. Copier and the
   workflow both check the registry's name grammar.
3. Tags: the version without `v` is the only tag, such as `1.2.3` or `1.2.3-rc.1`. There is no `latest`: a moving tag
   says nothing about what runs, and moving it is a second write that can fail apart from the push.
4. Immutability: the push job reads the tag through the registry API first, and only a 404 means the tag is absent. A
   tag the registry holds is never pushed again: a rerun takes its digest, attests it only when no attestation verifies
   and records it only when the release has no record. A different existing record fails the run and is never
   rewritten.
5. Jobs, each with the fewest permissions: `build` holds `contents: read`, checks, builds, labels the image with its
   source, version and revision, scans it with the scan action, Grype version and thresholds of `container-image.yml`
   and uploads the saved image; `publish` holds only `packages: write`; `attest` holds `attestations`, `id-token` and
   `packages` write and `contents: read`; `record` holds only `contents: write`. They are jobs of one workflow, not
   reusable workflows: no `workflow_run` is involved, and a rerun on the tag is the backfill, since the registry keeps
   the image. No job runs in a protected environment. The jobs hold no secret beyond the run's own `GITHUB_TOKEN`,
   which a workflow on any branch can be given `packages: write` for, so an environment's branch and tag rule would
   guard nothing; the merge is the decision to release (ADR-0063); and `build` already refuses a tag that is not a
   version or not on the default branch. A .NET library's `publish.yml` runs in its `nuget` environment for another
   reason: only a run on a release tag may exchange its OIDC token for a nuget.org key through trusted publishing.
6. Provenance: `actions/attest-build-provenance` attests the image and pushes the attestation to the registry, then
   `gh attestation verify` checks it, only in a public repository. Sigstore's public log would publish a private
   repository's name, which is why [ADR-0028](0028-github-releases-are-immutable-and-their-tags-signed.md) keeps private
   tags unsigned, and attestations in a private repository need GitHub Enterprise Cloud, which NCodeGroup doesn't have
   ([ADR-0056](0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md)). `record` runs
   when `attest` succeeded or was skipped.
7. Record: the release's asset `image.json` holds exactly
   `{"image":"ghcr.io/<owner>/<name>","tag":"<version>","digest":"sha256:<64 hex digits>"}`, compact, with no byte order
   mark and no final newline, and is written last, so a release that has it has an image that is pushed and, in a public
   repository, attested.
8. Mutable releases and `SECURITY.md`: the release takes `image.json` after it is published, so the repository keeps
   its releases mutable where `publish-image.yml` exists, as it does for a project that attaches other assets. Its
   `SECURITY.md` drops "Releases are immutable" and gains "Verify an Image".
9. `release_policy` defaults to `tag+release` for a project with a `container_dockerfile` answer too, since the image
   is published from that release.
10. Private repositories: the package stays private, linked to the repository by the `org.opencontainers.image.source`
    label. A person pulls after logging in with `gh auth token | docker login ghcr.io --username <login>
    --password-stdin` with the `read:packages` scope, and another repository's workflow pulls once the package grants
    it access. A public repository's first image is private until its owner changes the package's visibility once.
    Until then, each publication's `publish` job reads the package's visibility through GitHub's packages API and warns
    in the run and its summary that anonymous pulls fail; a read the API refuses is only a notice, and neither fails
    the run.
11. Stop the Line: the publication's run has the tagged commit, the newest merge commit, as its `head_sha`, so a failure
    stops the line ([ADR-0067](0067-a-failed-run-on-a-merge-commit-stops-the-line.md)) and holds the stories that
    depend on the release. One re-run finishes it, else the next version fixes it. The scan the release repeats adds no
    approval after the merge (ADR-0063): it repeats the gate's `Container image` scan and catches only a fix published
    between the merge and the release.

This record doesn't amend ADR-0064: its merge gate is unchanged, and the release only repeats the gate's
`Container image` scan. Nor does it amend a .NET library's record of publishing its packages from a release through
trusted publishing, which governs NuGet packages only; this workflow follows its pattern, a build job that holds no
credential that writes and a published release as the trigger, without changing it.

## Options considered

- Push from `container-image.yml` on each push to the default branch (rejected): the push has no version and makes an
  image per merge.
- One job that builds and pushes (rejected): it puts the build's code beside the registry credential.
- Move a `latest` tag (rejected): see decision 3.
- Overwrite a tag on a rerun (rejected): a version that names two images names none.
- Put the record in the release's notes (rejected): they are the changelog section.
- Keep the release a draft until the image is recorded (rejected, for the reasons ADR-0028 gives against draft
  releases).
- Follow-up workflows that are reusable workflows (rejected): no `workflow_run` is involved, and a rerun is the
  backfill.
- Jobs of one workflow (chosen).

## Consequences

- The repository keeps mutable releases, so the tag's signature and the record are the evidence, not the release's
  immutability.
- A public repository's package is made public once by its owner.
- A private repository's image gets no attestation.
- A failed publication stops the line until a rerun or the next version.

## References

- [ADR-0016](0016-releases-are-tagged-and-published-when-their-pull-request-merges.md),
  [ADR-0028](0028-github-releases-are-immutable-and-their-tags-signed.md),
  [ADR-0056](0056-ncodegroup-is-on-github-free-and-a-private-repository-is-protected-by-the-hook.md),
  [ADR-0063](0063-the-default-branch-is-always-deployable-and-the-merge-gate-is-the-only-gate.md),
  [ADR-0064](0064-the-merge-gate-keeps-defects-off-the-default-branch-and-is-held-to-that-all-the-time.md),
  [ADR-0067](0067-a-failed-run-on-a-merge-commit-stops-the-line.md) and
  [ADR-0070](0070-a-story-blocked-by-a-release-starts-once-the-release-is-published.md)
- `.github/workflows/publish-image.yml`, `.github/workflows/container-image.yml` and `.template/Publish-Release.ps1`
- [#706](https://github.com/NCodeGroup/project-template/issues/706)
