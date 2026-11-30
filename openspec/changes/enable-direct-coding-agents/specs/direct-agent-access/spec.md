# Direct agent access

## Purpose

Allow a coding agent to use a host's authenticated MCP tools directly over Streamable HTTP, including when the client starts a connection with `initialize`.

## ADDED Requirements

### Requirement: Host opts into direct agent compatibility

The server SHALL offer an opt-in mode that serves native MCP 2026-07-28 and the initialization-based 2025-11-25 tools protocol on the same URL. The default SHALL preserve the native wire contract.

#### Scenario: Existing deployment upgrades

- **WHEN** a host upgrades without changing its configuration
- **THEN** native discovery, tool, task and subscription requests retain their existing behavior and initialization-based requests are rejected as before

#### Scenario: Native request fails validation on a shared endpoint

- **WHEN** a request declares the native edition but omits a required native routing header
- **THEN** the server rejects the request under the native rules before any tool executes

### Requirement: Negotiate a stateless tools connection

The direct endpoint SHALL negotiate a supported initialization-based edition from the request body, advertise only implemented capabilities, and accept subsequent authenticated requests independently of connection affinity.

#### Scenario: Initialize and acknowledge

- **WHEN** an authenticated agent sends a valid `initialize` offering 2025-11-25 without native routing or version headers
- **THEN** the JSON-RPC result echoes its ID and includes protocolVersion 2025-11-25, serverInfo and the tools capability
- **AND** the endpoint accepts a valid subsequent `notifications/initialized` with HTTP 202 and an empty body, without issuing a session ID

#### Scenario: Version negotiation and unsupported requests

- **WHEN** a client offers an unsupported edition in an otherwise valid initialization
- **THEN** the server returns an initialization result offering a supported initialization-based edition
- **AND** a subsequent tool request carrying an unsupported version header receives HTTP 400 without dispatch

#### Scenario: Independent requests

- **WHEN** authenticated clients interleave initialized-edition tool calls and native requests across connections
- **THEN** each request uses its own credentials and edition, and a direct client can issue `ping` with its negotiated header and receive an empty JSON-RPC result object

### Requirement: Expose only eligible tools

The endpoint SHALL list and invoke registered tools for which the current caller has sufficient scopes and the server can honor the tool's schemas and transport requirements synchronously in the selected edition.

#### Scenario: Mixed tool catalog

- **WHEN** an agent lists tools in a catalog containing authorized synchronous, task-optional, task-required, and out-of-scope tools
- **THEN** the list includes the representable authorized synchronous and task-optional tools by their registered names with valid input schemas
- **AND** task-required, out-of-scope and unrepresentable tools are omitted and a direct call to any of them does not invoke its handler or create a task

#### Scenario: Successful tool call and tool-reported failure

- **WHEN** an eligible tool receives valid arguments and returns successfully
- **THEN** the response preserves the request ID and contains edition-valid content, including a text rendering of a structured result and schema-valid structuredContent when the tool declares a supported output schema
- **AND** a tool-reported execution failure uses a tool result marked isError, while an unknown method returns a JSON-RPC method-not-found error

### Requirement: Enforce host authorization on every request

The endpoint SHALL authenticate each request through the host adapter, enforce scopes at invocation, apply host origin policy and preserve request and response bounds for either protocol.

#### Scenario: Credentials change after discovery

- **WHEN** a caller lists a tool and subsequently calls it with revoked credentials or a credential lacking its scope
- **THEN** the call receives the applicable authentication or scope denial and the handler is never invoked

#### Scenario: Disallowed origin

- **WHEN** a client with valid credentials sends a direct request with an Origin rejected by the host policy
- **THEN** the endpoint returns HTTP 403 before dispatch

### Requirement: Demonstrate a direct connection from coding agents

Compatibility claims SHALL identify the tested client version and negotiated edition and cover discovery and a real synchronous invocation with Tama Link absent.

#### Scenario: OpenCode and Codex CLI acceptance

- **WHEN** each unmodified client is configured with the host's remote MCP URL and a scoped credential, with Tama Link absent
- **THEN** each lists the fixture tool, calls it with a run-specific value and receives the corresponding result
- **AND** acceptance evidence identifies the client version, offered and negotiated editions, and the tool call observed by the host
