---
description: C# conventions for Entity Framework Core, from the project template
applyTo: "**/*DbContext.cs,**/Migrations/**/*.cs,**/*EntityConfiguration.cs,**/*EntityTypeConfiguration.cs,**/*SaveChangesInterceptor.cs"
---

# C# EF Core Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Entity Framework Core

These apply when the project uses EF Core.

- A change to an entity or its configuration ships with its migration. Run `dotnet ef migrations has-pending-model-changes` before committing a model change; it fails when the model differs from the last migration. A project with EF Core may add it to CI.
- A migration keeps the previous release working, since it serves during the migration and after a rollback: add tables, nullable or defaulted columns and indexes; never drop, rename or tighten what the previous release reads. Tightening ships in a later release than the expansion it follows.
- Besides a drop or a rename, these tighten a table: making a column required, even with a default (EF writes an explicit `NULL` for a column the previous release maps as nullable); narrowing a type or precision; adding a unique index, or a unique, primary-key, check or foreign-key constraint, to an existing table.
- In a pre-release project (ADR-0015), each context has one initial migration, named `InitialCreate` as in EF Core's documentation, in its own folder `Migrations/<Name>`, until the first stable release ships it. `<Name>` is the context's class name, `<Context>`, without its `DbContext` or `Context` suffix (`Migrations/OpenId` for `OpenIdDbContext`, `Migrations/Blogging` for `BloggingContext`), never `<Context>` itself: the scaffolder makes the folder a segment of the migration's namespace, which then hides the class, and the scaffolded `[DbContext(typeof(<Context>))]` fails with CS0118. A model change regenerates it (delete the context's folder, model snapshot included, and run `dotnet ef migrations add InitialCreate --context <Context> --output-dir Migrations/<Name>`, which works with one context or several) instead of adding a migration, and the expand-only rules above bind from that release.
- Outside Development, the host never applies migrations at startup. Apply them as a deliberate step (a migration bundle or an idempotent script the pipeline runs) before the new release rolls out. The host project owns the migrations, not a library.
- Raw SQL in the model (`HasFilter`, `HasDefaultValueSql`, `HasComputedColumnSql`) quotes identifiers when the provider folds unquoted names: PostgreSQL folds them to lower case, so the fragment passes on SQLite and fails in production.
- Deleting an aggregate root removes what it owns in the same unit of work, and answers `409` while the root still holds records that belong to another party; never leave orphans or surface a foreign-key violation as a `500`.
- A `SaveChangesInterceptor` overrides both `SavingChanges` and `SavingChangesAsync`; overriding only the synchronous one never runs on `SaveChangesAsync`.
