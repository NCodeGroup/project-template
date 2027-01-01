# 0163. A lost race is tested on a relational store

- **Status:** Accepted
- **Date:** 2027-01-01
- **Amends:** 0109

## Context

[ADR-0109](0109-a-lost-concurrency-race-is-a-store-neutral-exception.md) has a lost
optimistic-concurrency race surface as one exception, and its Consequences ask for a test against a provider that
enforces concurrency tokens. They say that EF Core's InMemory provider enforces none, which isn't so
([NCodeGroup/project-template#2094](https://github.com/NCodeGroup/project-template/issues/2094)). Each provider
treats a save as follows (one model, checked on both providers on 2027-01-01):

| A save that | InMemory | SQLite in-memory |
| --- | --- | --- |
| Updates or deletes a stale row whose token the code sets | `DbUpdateConcurrencyException` | `DbUpdateConcurrencyException` |
| Updates a stale row whose token is a `rowversion` | Passes: the token stays `null` | Passes: the token stays `null` |
| Breaks a unique index, filtered or not | Passes | Fails |
| Names a parent row that doesn't exist | Passes | Fails |

So a concurrency test on InMemory can pass or fail for reasons the production database doesn't share, and a test that
passes there proves nothing about it.

## Decision

1. Behavior that rests on a concurrency token, a unique index or a foreign key is tested on a relational store, SQLite
   in-memory or the production database, never on EF Core's InMemory provider alone.
2. A race on a token the database generates, such as SQL Server's `rowversion`, is tested on the production database,
   since SQLite generates none.

This replaces the last item of ADR-0109's Consequences. Its decision stands.

## Options considered

- Allow InMemory for a token the code sets, since it checks that one. Rejected: the same test class also meets unique
  indexes and foreign keys, which it doesn't enforce, and transactions, which it doesn't support
  ([Testing without your production database system](https://learn.microsoft.com/ef/core/testing/testing-without-the-database)),
  and a token that moves to the database later would leave a test that passes whatever the code does.
- Ask for the production database in every such test. Rejected: SQLite in-memory needs no server and enforces all but
  the generated token.
- SQLite by default, the production database for a generated token (chosen).

## Consequences

- A store with a `rowversion` needs at least one test that reaches the production database's engine, such as in a
  container.
- A test on InMemory that expects `DbUpdateConcurrencyException` isn't wrong, only weak: it moves to SQLite when it is
  next changed.

## References

- [ADR-0109](0109-a-lost-concurrency-race-is-a-store-neutral-exception.md): a lost concurrency race
  surfaces as a store-neutral exception.
- `.github/instructions/csharp-tests.instructions.md`
- [Testing without your production database system](https://learn.microsoft.com/ef/core/testing/testing-without-the-database),
  which discourages the in-memory provider for testing (read 2027-01-01)
