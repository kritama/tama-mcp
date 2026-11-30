## Why

A coding agent configured with a remote MCP URL should be able to discover and call an application's tools directly. OpenCode 2.1.3 received HTTP 400 when connecting to TamaMCP 0.2.1 because the current Plug requires a protocol version header before it reads the initialization request.

## What Changes

- Add opt-in support on the same Streamable HTTP endpoint for clients using the MCP initialization handshake. Target the 2025-11-25 tools protocol first and keep native 2026-07-28 as the default.
- Let a direct client list authorized synchronous tools and call them through the application's existing registry, authorization adapter and executor.
- Qualify the direct connection with versioned OpenCode and Codex CLI clients against a real HTTP listener. Publish the tested versions, configuration and negotiated editions.
- Revise the project's existing architectural scope during implementation to cover this server-side compatibility option. Tama Link continues to own its client, task orchestration and progress features.

## Capabilities

### New Capabilities

- `direct-agent-access` — authenticated tool discovery and synchronous invocation by an unmodified remote MCP client.

### Modified Capabilities

## Impact

The change affects the Streamable HTTP Plug, request validation, tool projection, result encoding and protocol fixtures. The host supplies the listener, credentials, origin policy and tools. ExOS is one possible consumer. Neither its tools nor a Tama Link process are runtime dependencies. The implementation also needs to reconcile `AGENTS.md`, `CONTRIBUTING.md`, the README and the WIP specification with the opt-in behavior.
