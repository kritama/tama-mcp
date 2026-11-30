# Design

## Context

The Plug authenticates first, then validates native headers before reading the request body. Dispatch and Execute share a server registry. Result filters tool listings by granted scope. Execute checks scopes again, validates arguments, and selects synchronous or durable execution. Response.encode/1 always emits the native resultType discriminator. Each of these behaviors matters when the same URL serves two editions.

## Goals / Non-Goals

Support synchronous tools over a host-mounted Streamable HTTP URL. The host continues to supply its HTTP listener, origin checks and authorization adapter. A scoped bearer token configured in the client suffices for acceptance. OAuth onboarding, STDIO, dedicated SSE endpoints, durable tasks for direct clients and client-side code are outside this change.

## Decisions

1. **Explicit editions per endpoint.** Give the existing Plug an opt-in configuration such as `protocol_versions: ["2026-07-28", "2025-11-25"]`. Keep the existing native path for the default configuration. A second endpoint would require each host to expose and document two URLs.
2. **Select the request contract before edition-specific header validation.** Preserve shared authentication, media-type checks and bounded reads. On an enabled endpoint, a valid `initialize` negotiates from its body. For later POSTs the protocol header identifies the edition, including for shared method names. Validate redundant version signals for consistency, reject duplicate or conflicting routing information, and never retry failed native validation as a different edition. Follow the transport's missing-header rule for subsequent requests (assume 2025-03-26 when the edition cannot otherwise be identified, and return 400 if unsupported). A valid notification receives 202 with no body. Ordinary requests use JSON responses, and standalone GET streaming can return 405. [Lifecycle](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle) · [Streamable HTTP](https://modelcontextprotocol.io/specification/2025-11-25/basic/transports)
3. **Keep the server stateless.** A fresh connection or a different application replica can handle each request. The host authenticates the current credential even for initialization and notifications. Derive identity and scopes exclusively from its decision. Initialization-only client information is optional on later requests. Avoid process-local negotiated state and fabricated client capabilities.
4. **Project the existing catalog and execution outcome.** Share eligibility between listing and calls. Task-optional tools take the synchronous path. Exclude task-required tools, tools needing native mirrored parameter headers, and schemas that cannot be expressed faithfully in the selected edition. Reuse execution limits, context and validators. Encode TamaMCP.Response in an edition-specific encoder, retaining supported content blocks and adding a JSON text rendering for structured results when needed. Validate the final representation and encoded byte size. An unrepresentable runtime result produces a bounded error without rerunning the tool. Keep tool-reported failures distinct from protocol errors. [MCP tools](https://modelcontextprotocol.io/specification/2025-11-25/server/tools)
5. **Pin the wire contract separately from client support claims.** Use reviewed official 2025-11-25 schema fixtures alongside the native fixture set. Exercise both actual clients against a loopback listener, using their normal remote-server configuration and a read-only echo tool. Capture the offered and negotiated versions separately. A different offered version can still negotiate 2025-11-25. If a target rejects that reply, capture the mismatch and specify and fixture the additional edition before claiming support.

## Risks / Trade-offs

- A compatibility parser could accidentally admit malformed native requests. Cover rejected native headers and mixed-version requests with an executor spy.
- A client's initialize or list command may succeed even when result decoding fails. Verify the returned per-run value and one matching handler invocation.
- Credentials and client metadata may reach test output. Record the edition, client version, method, result and authorization outcome using synthetic test credentials and sanitized traces.

## Migration Plan

First reconcile the 2026-only scope statements in the repository instructions and WIP specification with the approved exception. Ship the option disabled by default, document how a host enables it, and publish only the combinations verified end to end. Removing the option restores native-only routing without a client session or data migration.
