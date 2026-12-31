---
description: C# conventions for DI registration, extension members, configuration and options, from the project template
applyTo: "**/Program.cs,**/*Extensions.cs,**/*Registration.cs,**/*Options.cs,**/*OptionsSetup.cs,**/*OptionsValidator.cs,**/*ValidateOptions.cs,**/*Settings.cs"
---

# C# Registration and Configuration Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## DI Registration and Extension Methods

- `Program.cs` is composition only: a flat list of `AddX(...)`, `UseX()` and `MapX()` calls. Once startup needs an `if`, a loop, a policy builder, a `new`, a constant or a configuration read, move that code into the owning project as an `Add*`, `Use*` or `Map*` extension and call it in one line. Only host-specific, unsafe-to-default inputs stay in the host: the database provider and connection string, production secrets, and Kestrel's HTTPS defaults. A library never calls `ConfigureHttpsDefaults`: it keeps only its last action, so it silently replaces, or is replaced by, the host's TLS settings.
- A project registers its own services from one registration class, using `TryAdd*` so a consumer can replace any default; a host replaces one by registering its own before the project's `Add*` call. Register a stateless capability as a singleton and a long-running loop as `AddHostedService<T>` over a `BackgroundService`. Registration stays out of the type that does the work.
- The project that owns a feature registers its framework dependencies (routing, `IHttpClientFactory`, a `TimeProvider`) with `TryAdd*`, so composing it is turnkey. Never rely on a host call that pulls in a dependency by accident.
- Choose the DI shape on purpose: a service (`TryAddSingleton<IFoo, DefaultFoo>()`) for a capability you call for an answer; a strategy collection (`TryAddEnumerable`) for many implementations the caller iterates or selects from; a mediator pipeline only where cross-cutting behaviors wrap every request. When one handler depends on another's effect, state the order explicitly, never through registration order.
- `TryAddEnumerable` keeps one registration per implementation type, an instance's type included, so each built-in strategy is its own class; a second instance of the same class is silently dropped.
- Use C# 14 `extension(Receiver receiver) { ... }` blocks for extension members, with one receiver type per static class (CA1708).
- When two receiver interfaces are unrelated but a concrete type implements both (`IDictionary<,>` and `IReadOnlyDictionary<,>`), write one member on their common base and fast-path the specific types inside. An overload per interface makes every call on the concrete type ambiguous (CS0121).
- Guard the receiver against `null`; extension members can be called on `null`. Pass `nameof(receiver)` when throwing about it; CA2208 doesn't treat an extension-block receiver as a parameter, so suppress it with a tight `#pragma warning disable/restore CA2208` and a reason, never by dropping the name.
- A singleton is stateless. Never cache per-request state on it (`_result ??= await ...`): the first request's answer leaks to every later one. Keep per-request state on the request or in a scoped service; making the service scoped doesn't help once a singleton captures it.

## Configuration and Options

- Configuration is a strongly typed options class, never `IConfiguration` read deep in the code. Inject `IOptions<T>` for values fixed at startup and `IOptionsMonitor<T>` for values that change at runtime. An options class is a data type: `sealed`, `init` or get-only members, correct by default.
- Bind strictly and validate when the host starts, so a misspelled key stops the host instead of passing for an absent one. Express rules the binder can't in an `IValidateOptions<T>`:

  ```csharp
  services
      .AddOptions<OrderOptions>()
      .Bind(configuration.GetSection(OrderOptions.SectionName), o => o.ErrorOnUnknownConfiguration = true)
      .ValidateOnStart();
  ```

- Bind a whole section, never single keys (`configuration["Orders:Limit"]`). Each section has one owner that declares its whole shape. Bind eagerly at registration only when the value decides what gets registered.
- A collection option starts empty: the binder appends configured values to whatever the initializer put there, so apply a default only when nothing is configured. A host's own identifiers (a client id, a callback URL) are never a library default.
- Validate a value the way it will be used. Lenient parsers turn typos into other values: `IPAddress.TryParse("10.0.0")` is `10.0.0.0`, `IPNetwork.TryParse` masks `10.0.0.4/8` to `10.0.0.0/8`, and `Uri.TryCreate(value, UriKind.Absolute, ...)` trims whitespace and accepts a file path. Reject a value that parses to something other than what was written. The binder reads an enum from a number too, so validate with `Enum.IsDefined`.
- Validate a period handed to a timer at startup: 1 ms to 4,294,967,294 ms, the range `PeriodicTimer` and `CancellationTokenSource` accept, with an error that names the option's configuration key.
- Validate only what is in force: each strategy registers its own `IValidateOptions<T>` beside it, which skips when another strategy is selected. A shared validator never branches on the strategy name.
- An options validator reads only dependency-free registrations (descriptors, constants), never the services that read the options it validates. Resolving a service with dependencies inside validation builds its graph inside `IOptions<T>.Value` and deadlocks when a constructor on that path reads the options.
- When configuration supplies a default for a value a write omits, resolve it at write time, validate it and store it like an explicit value. Never fill the gap at read time, or a later configuration change silently moves existing data.
- An unset target never means "everything": a seeder or job that writes credentials, accounts or grants requires the target it writes to, validated when the host starts.
- A development convenience (generated keys, seeded users, a permissive CORS policy) is an explicit, named opt-in, inert until its section is configured, and seeds through the production code path. A setting that selects a guardrail defaults to the safe value when it isn't declared.
- In Production, the host refuses to start on a setting meant only for development (an ephemeral key provider, a secret written inline in configuration, a wildcard `AllowedHosts`, a development seeder), and reports every such finding in one failure, not the first one.
