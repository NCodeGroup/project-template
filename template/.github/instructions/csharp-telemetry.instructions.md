---
description: C# conventions for logging, metrics and traces, from the project template
applyTo: "**/Log.cs,**/EventIds.cs,**/Logging/**/*.cs,**/*Metrics.cs,**/*Telemetry.cs,**/*Diagnostics.cs,**/*Instrumentation.cs"
---

# C# Telemetry Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Logging

- A library never adds or removes logging providers; the host chooses them. A host logs to standard output.
- Log through source-generated `[LoggerMessage]` methods, never `ILogger.Log*` with an interpolated message. Group a project's methods in `Logging/Log.cs` as an `internal static partial class Log` of extension methods on `ILogger`.
- A message template is a constant with named placeholders (`"Order {OrderId} was rejected"`). Pass each value as its own type, not a pre-built `ToString()`.
- Event IDs are named constants in `Logging/EventIds.cs`, `Base + n`, named like their log methods, and append-only: never renumber or reuse a shipped value. `[LoggerMessage(EventId = EventIds.OrderRejected, ...)]` references the constant, never a literal. In a solution with several runtime projects, each claims a disjoint 1000-wide band, so an ID is unique across the solution.
- A logged request context carries the path, never the query string, which can carry codes or tokens.

## Metrics and Traces

- Measure a signal once, through its owner. Request count, latency and status belong to ASP.NET Core's `http.server.request.duration`, outbound calls to `System.Net.Http`. Add your own instrument only for a mechanism neither covers.
- Create meters through `IMeterFactory`, one meter per project named after the project as a public constant. Name instruments `{product}.{area}.{name}`, reuse OpenTelemetry semantic-convention names (`error.type`), and use UCUM units: durations as histograms in seconds.
- Metric attribute values come from a vocabulary the code controls; a request value that names no known member is recorded as `_OTHER`. Never a user id, customer id, address or any value echoed from the request; those belong in logs and traces.
- Trace only your own mechanisms, through one static `ActivitySource` per project named like its meter. A span never carries a token, cookie, key or personal data.
- Every instrument and span is listed in the project's metrics catalog (name, unit, attributes and their bounded values, owner), `docs/metrics.md` or the page the project's own instructions name in its place, such as one of its documentation site, updated in the same change that adds, renames or removes one.
- Test instruments with `MetricCollector<T>` and spans with an `ActivityListener`.
