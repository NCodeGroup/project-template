---
description: C# conventions for ASP.NET Core and outbound calls, from the project template
applyTo: "**/Program.cs,**/*Controller.cs,**/*Endpoint.cs,**/*Endpoints.cs,**/*Middleware.cs,**/*HealthCheck.cs,**/*.cshtml.cs,**/*HttpClient.cs,**/*HttpMessageHandler.cs"
---

# C# HTTP Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Outbound Calls

- Every outbound call has its own timeout, retries are bounded and jittered (`Microsoft.Extensions.Http.Resilience`), and a response body is read under a size limit.
- Fetch a URL that a user supplies, or post to one a user registered (a webhook), only through one named `HttpClient` whose handler refuses loopback, private and link-local addresses in its `ConnectCallback` and connects to the address it vetted, so DNS rebinding can't swap it. It requires `https`, sets `AllowAutoRedirect = false`, and enforces its byte limit while streaming; `Content-Length` is only a hint. No setting turns the address check off.
- A remote resource that concurrent requests share (a metadata document, a key set) is fetched once: key the fetch in a `ConcurrentDictionary<TKey, Lazy<Task<T>>>` that it removes itself from, bound it by its own timeout rather than a caller's token (callers stop waiting with `WaitAsync`), and remember a failure for a configured time, so an unreachable source doesn't cost every request a timeout.

## ASP.NET Core

- A web app follows the ASP.NET Core decisions in `docs/decisions/project-template/`: a strict Content Security Policy on every HTML page, HSTS outside Development, opaque server-generated resource ids, keyset pagination and `412` for a write that loses a race.
- Build every absolute URL the app publishes (a link in an email, a redirect, a discovery document) from a configured, validated origin, never from the request's `Host` header. Outside Development, `AllowedHosts` lists the real host names, never `*`; a response that still varies by host sends `Cache-Control: no-store`.
- Persist the Data Protection key ring to a store every instance shares, and encrypt it at rest (`ProtectKeysWith*`). Outside Development, the host refuses to start without both, and stops when it can't decrypt a live key, rather than letting Data Protection create a new key that invalidates every cookie and antiforgery token.
- Follow a return URL only when it is local (`LocalRedirect`, `Url.IsLocalUrl`), so a sign-in round trip can't become an open redirect.
- A `GET` never changes state. A cookie-authenticated form post, logout included, validates an antiforgery token.
- Session and authentication cookies are host-only: the `__Host-` prefix, `Secure`, `Path=/` and no `Domain`, so a sibling subdomain can neither read nor overwrite them.
- Scope a read by the caller in the query, never by fetching and then hiding. Answer a resource the caller may not see with `404`, not `403`, so its existence can't be probed.
- Never bind a server-managed field (owner, tenant, role, status, id) from a request body. Derive it from the authenticated context, and re-read state the server showed the client instead of trusting a posted copy.
- Health checks split liveness from readiness. Liveness checks only the process, never an external dependency, so a lost database doesn't restart every instance; readiness includes every dependency a request needs.
