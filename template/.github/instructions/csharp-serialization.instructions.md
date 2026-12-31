---
description: C# conventions for serialized and stored data, from the project template
applyTo: "**/*Serializer.cs,**/*SerializerContext.cs,**/*JsonContext.cs,**/*JsonConverter.cs,**/*Dto.cs,**/*Envelope.cs,**/*Upcaster.cs"
---

# C# Serialization Conventions

These conventions come from the project template, and template updates replace this file. `.github/instructions/csharp.instructions.md` lists the changes that need them and holds the rules for every C# file, which apply too. Where the project's own instruction files differ, they win.

## Serialized and Stored Data

- Use `System.Text.Json`; Newtonsoft.Json is banned.
- A DTO that reads, changes and writes back JSON it doesn't own keeps unknown members with `[JsonExtensionData] public Dictionary<string, JsonElement>? ExtensionData { get; set; }`.
- A payload stored at rest goes through one serializer that writes it in a versioned envelope, `{ "$ver": N, "$payload": { ... } }`, and refuses a document that isn't one with a descriptive `JsonException`, unless the project adopted the envelope over documents it already stored (ADR-0108). Enums are written as strings. Once a stable release has shipped it, it evolves additively: a new member is optional (nullable or defaulted), never `required`, because `System.Text.Json` enforces `required` on read and every older row then fails; never rename, remove or retype a member in place: a non-additive change bumps the version and ships an upcaster from the previous one. In a pre-release project (ADR-0015), its shape changes in place at version 1, with no upcaster.
- Parse JSON into a `JsonElement` (`JsonElement.Parse`, or `JsonSerializer.Deserialize<JsonElement>` for a stream); `JsonDocument.Parse` is banned. Check `ValueKind == JsonValueKind.Object` before reading members of JSON from the wire; `TryGetProperty` throws on anything else.
- Format and parse values meant for machines with `CultureInfo.InvariantCulture` and an exact `NumberStyles` (`Integer`, `Float`), never `Any`. Parse a string as a date only where it is declared to be one; never sniff whether text looks like a date (`"1.2"` and `"10:30"` parse).
- Match an opaque, case-significant key (a Base64Url id, a hash, a token) ordinally and verbatim. Case-fold only a value meant to match case-insensitively, such as an email address.
- A structured record the project emits for others to consume (an audit record, a webhook or event payload) is a contract documented in `docs/` and changed in the same change as the code: it carries a schema version bumped on each addition (in a pre-release project, it changes in place at version 1), omits an absent member rather than writing `null`, and uses the same field names in logs, span tags and metric attributes.
- Time arithmetic never overflows: `DateTimeOffset.FromUnixTimeSeconds` throws on out-of-range input, so range-check first; saturate when adding a margin near `DateTimeOffset.MaxValue`, or compare elapsed time instead (`now - issuedAt > limit`).
