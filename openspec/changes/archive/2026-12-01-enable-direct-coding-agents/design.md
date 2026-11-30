# Design

## Context

The existing Plug authenticates each request, validates native headers and dispatches through the host's tool registry. The native revision carries protocol metadata on each request. A client can optionally issue `server/discover` before listing tools. The earlier HTTP 400 from OpenCode 2.1.3 only describes the configuration used in that run. [MCP versioning](https://modelcontextprotocol.io/specification/2026-07-28/basic/versioning)

## Goals / Non-Goals

Establish whether an unmodified agent can connect directly to a host using the released library, see the tools its credential permits and consume a real tool result. The scope is synchronous tools over native Streamable HTTP. Legacy initialization, session management and Tama Link's task orchestration are outside this qualification.

## Decisions

1. **Pin each client and select the native revision.** Configure OpenCode 2.4.3's remote MCP server with `"protocol": "2026-07-28"` to make an unintended fallback visible. Start Codex CLI 0.172.0 with `--enable mcp_2026_07_28`, or set `mcp_2026_07_28 = true` under `[features]`. Record the effective settings for each run. [OpenCode remote MCP settings](https://github.com/anomalyco/opencode/blob/v2.4.3/services/site/src/docs/content/mcp-servers.mdx#protocol-version) · [Codex feature definition](https://github.com/openai/codex/blob/rust-v0.172.0/codex-rs/features/src/lib.rs)
2. **Use the existing server interface.** Mount the Plug on a loopback HTTP listener with a host authorization adapter and a read-only echo tool requiring a scope. Give each client only the fixture URL and a synthetic scoped credential. Keep the client processes separate from the host so an in-process handler call cannot satisfy acceptance.
3. **Verify both ends of the exchange.** Record the protocol version and methods seen by the host. Require native `tools/list` and `tools/call` and a per-run value returned to the calling client. Repeat with insufficient scope to verify visibility and denied invocation. Retain sanitized evidence without credentials.
4. **Diagnose failures before changing the library.** Compare a failing exchange with the pinned native schema and fixtures. Correct a demonstrated server defect with a focused regression test. Document a client limitation against its exact version and settings. Record the actual server revision if qualification requires a fix beyond 0.2.1.

## Risks / Trade-offs

Client defaults can change between releases. Publish the tested version and configuration alongside each result. A successful connection indicator does not establish that the client can decode a tool response, so the fixture also checks the value received by the client.
