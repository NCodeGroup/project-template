---
description: C# conventions for shared and distributed state and background work, from the project template
applyTo: "**/*Store.cs,**/*Repository.cs,**/*Cache.cs,**/*Outbox*.cs,**/*HostedService.cs,**/*BackgroundService.cs,**/*Worker.cs"
---

# C# Shared State and Background Work Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Concurrency and Shared State

- An "accept once" check (a replay guard, an idempotency key) is an atomic add-if-absent on a shared store, never a read followed by a write; two concurrent requests both pass a get-then-set, and `IDistributedCache` can't express it. A shared count is an atomic increment.
- Build a shared-store key from length-prefixed components, hashed to a fixed size when a part comes from the caller, so it is neither ambiguous nor unbounded, and scope it by purpose so partitions sharing a store never collide. A library never registers a host-wide cache or store; the host chooses it.
- Take a single-use record (a code, a one-time link, an invitation) with one atomic take, never a read followed by a remove. Take it after every check passes and before its effect, so a refused request leaves it usable.
- Update a shared record with a compare-and-swap on the version you read; on a conflict, reload instead of overwriting. Change a stored record through a read-modify-write that takes an update function, which the store applies to the record as stored and again after a lost race; never write a value computed from an earlier read. An operation whose outcome doesn't depend on what it read (a revocation, a delete) retries a lost race instead of answering `412`.
- When a request and a background pass can both act on one record, only the caller whose write claimed it runs the effect, on the record as claimed, never on an earlier read.
- A store reports a lost optimistic-concurrency race with its own exception type, never an ORM type, so callers don't depend on the ORM. Answer it in one place, not in every handler.
- A write a background loop retries is idempotent: give it an identity the store records in the same unit of work, and skip a write whose identity is already there. A save can commit and still fail at its caller.
- An effect that must follow a committed change runs with `CancellationToken.None`, bounded by its own timeout, so a client disconnect can't leave the change committed without its effect. Steps before the commit keep the request's token.
- An effect that must happen even if the process stops right after the commit (a message, a webhook, a notification) goes to an outbox: write it in the same transaction as the change, and let a background worker deliver it at least once, retrying with back-off. Its handler is idempotent on the effect's id.
- A receiver of deliveries the sender retries (a webhook, a queue message) records the delivery's dedupe key only after handling succeeds, and on failure answers so the sender retries; a failed attempt is never refused later as a replay.

## Distributed State and Background Work

- Correctness never depends on process-local state when more than one instance can run. State that outlives a request or must be seen by another instance goes to the database or a shared store. In-memory caches and static or singleton fields hold only data that can be rebuilt on a miss. Never write durable data to the local file system.
- A per-instance cache entry has an absolute lifetime, which bounds how stale it can be. After the commit, announce a change to the other instances as a best-effort hint that carries the id, never the data; a failed announcement is logged and never fails the write. An instance that may have missed messages, such as after a reconnect, drops what they could have invalidated.
- State derived from other state converges by reconciliation, never by replaying events or draining an in-memory job queue: an idempotent background pass reads the current input, compares it with what it last reconciled (stored durably), repairs what differs and is safe to rerun after a restart. One instance runs each pass, under an expiring lease.
- Work proportional to the size of the data (a pass over every customer or every record) never runs inside a request. Run it in the background.
- Work handed from a request to the background carries a snapshot (ids, the actor, the trace context), never `HttpContext` or a request-scoped service. Each item runs in its own `CreateAsyncScope()` under the application's stopping token, and a failure for one item is logged while the rest continue. Queue in-process work in a bounded `Channel<T>` drained by a fixed number of consumers.
- A hosted service whose `StopAsync` does work runs it once and never throws. A host can be stopped twice at once, and the stop that returns first lets its caller dispose the service provider under the other. Memoize the stop task under a `Lock`, serialize it with the service's periodic work, and log what it couldn't finish.
- A table that grows with use (tokens, sessions, audit records) has a configured retention. A periodic hosted service deletes the rows that ended before it in bounded batches, each its own unit of work, and repeats while a batch is full; a batch lost to another instance's prune counts as progress. Index the column it filters on.
