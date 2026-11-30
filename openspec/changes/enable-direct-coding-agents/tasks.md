# Tasks

## 1. Establish the supported contract

- [ ] 1.1 Reconcile the native-only statements in AGENTS.md, CONTRIBUTING.md, README.md and wip/tama-mcp-specification.md. Verify each distinguishes the native default from the opt-in server behavior.
- [ ] 1.2 Pin the official 2025-11-25 schemas and representative initialization, list, call and error fixtures with source revision and checksums. Validate them independently of the existing native fixtures.
- [ ] 1.3 Capture sanitized initialize requests from pinned OpenCode and Codex CLI releases on a loopback listener. Record the offered editions and verify both clients accept the proposed edition or update the edition plan and fixtures for any mismatch.

## 2. Negotiate and route requests

- [ ] 2.1 Add and document the Plug option and reject unsupported configuration at startup. Verify existing options still select native behavior and run the native transport suite.
- [ ] 2.2 Implement bounded routing, initialize, notification acknowledgement and ping. Test missing, unsupported, duplicated and conflicting version signals, preserved request IDs, HTTP 202, GET 405 and independent interleaved clients.
- [ ] 2.3 Exercise per-request authentication and host origin enforcement on the shared URL. Test missing and revoked credentials, denied origins, oversized bodies and malformed native headers with zero handler invocations.

## 3. Share tool listing and execution

- [ ] 3.1 Implement one eligibility rule for list and call, and document it for tool authors. Test scopes, task policies, mirrored headers and schemas in a mixed catalog, including calls by guessed tool name.
- [ ] 3.2 Reuse the existing synchronous invocation and validation path. Verify authenticated principal propagation, invalid arguments, scope changes since listing, timeout behavior and zero durable task creations.
- [ ] 3.3 Encode and validate edition-specific results and errors. Test text and structured results, tool-reported failures, unknown methods, oversized responses and incompatible output. Verify a response-encoding failure never invokes the handler twice.

## 4. Qualify the clients end to end

- [ ] 4.1 Provide a reproducible host fixture with a scoped credential and a read-only echo tool. Document working remote MCP configuration for both clients with placeholders for secrets and verify it on a fresh client configuration.
- [ ] 4.2 Run each pinned client against the fixture with Tama Link absent. Record the negotiated edition, successful discovery, and matching run-specific argument and response from one observed tool call per client. Publish the supported combinations with sanitized evidence.
- [ ] 4.3 Run the native conformance and new compatibility fixtures in CI. Verify the default endpoint's native tools, tasks and subscriptions, then run the repository's precommit, public documentation and package checks.
