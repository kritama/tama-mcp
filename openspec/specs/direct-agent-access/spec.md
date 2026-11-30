# Direct Agent Access Specification

## Purpose

Establish which coding-agent configurations can discover and use a host's authorized tools directly over TamaMCP's native Streamable HTTP endpoint.

## Requirements

### Requirement: Direct native tool access

A qualified coding agent SHALL use MCP `2026-07-28` to discover and synchronously call a host-registered tool via the existing endpoint with Tama Link absent.

#### Scenario: Authenticated discovery and invocation

- **WHEN** a pinned client connects using its documented native protocol setting, the host URL and a scoped credential
- **THEN** the host observes native `tools/list` and `tools/call` requests carrying the 2026-07-28 revision
- **AND** the client sees the registered read-only tool and receives the run-specific value returned by its handler

### Requirement: Per-request authorization

The host endpoint SHALL authenticate each direct request, filter listings by the caller's scopes and enforce the required scope again at invocation.

#### Scenario: Restricted discovery and direct invocation

- **WHEN** a caller with a valid credential lacking the fixture tool's scope lists tools and then calls the tool by its registered name
- **THEN** the listing omits the tool and the endpoint denies the call before the handler executes

#### Scenario: Credential revoked after discovery

- **WHEN** an authorized caller discovers the fixture tool and its credential is revoked before invocation
- **THEN** the endpoint rejects the subsequent request and the handler invocation count does not increase

### Requirement: Reproducible client qualification

Published compatibility claims SHALL identify the client and server versions, effective client protocol setting, revision observed by the host and outcome of an end-to-end tool call.

#### Scenario: Qualify OpenCode and Codex CLI independently

- **WHEN** OpenCode 2.4.3 and Codex CLI 0.172.0 are exercised against the fixture starting with TamaMCP 0.2.1
- **THEN** each client's record identifies its own configuration and outcome
- **AND** a client is recorded as supported only after it discovers the tool and receives the expected result over native HTTP
