# 0162. A packed project keeps JetBrains.Annotations private

- **Status:** Accepted
- **Date:** 2026-12-31

## Context

This decision applies to projects published as NuGet packages.

`JetBrains.Annotations` holds attributes that only the IDE and the build's analyzers read. Each carries
`[Conditional("JETBRAINS_ANNOTATIONS")]`, so the compiler leaves them out of the assembly. A packable project that
references the package without `PrivateAssets="all"` still lists it as a dependency in its `.nuspec`, so every consumer
restores a package nothing uses.

## Decision

`build/ProjectTemplate.props` fails the build of a packable project, one whose `IsPackable` isn't `false`, with `PT0162`
when it references `JetBrains.Annotations` and the reference's `PrivateAssets` isn't `all`, in any letter case. The
message names the project and this record. A project that isn't published sets `IsPackable` to `false`.

## Options considered

- Fail the pack only, as [ADR-0205](0205-a-package-without-a-description-of-its-own-fails-its-pack.md) does. Rejected:
  the reference is a build setting, and the build that adds it can say so at once.
- Set `PrivateAssets` on the reference from `build/ProjectTemplate.props`. Rejected: that file is imported before a
  project's own references, so it can't change them, and a silent change hides what the project file says.
- Check every reference with no compiled use. Rejected: only a package whose attributes are conditional is known to be
  unused at run time without reading the code.
- Fail every .NET project. Rejected: an application packs nothing, though its `IsPackable` is `true` by default.

## Consequences

- A library that references the package without `PrivateAssets="all"` fails its build from the update that brings this
  check until it adds the attribute.

## References

- [NCodeGroup/project-template#887](https://github.com/NCodeGroup/project-template/issues/887)
