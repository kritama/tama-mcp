# Qualify direct coding-agent access

## Why

ExOS needs a coding agent to discover and call host tools over HTTP with Tama Link absent. TamaMCP 0.2.1 already serves MCP `2026-07-28`. OpenCode and Codex CLI have client settings for this revision. A direct test establishes which configurations work end to end.

## What Changes

- Qualify OpenCode 2.4.3 and Codex CLI 0.172.0 against a host running the published TamaMCP 0.2.1 release as the baseline.
- Document the remote endpoint, scoped credential and protocol setting for each verified client.
- Exercise native tool discovery, synchronous invocation and per-request authorization. Limit runtime changes to demonstrated gaps in the existing native contract.

## Capabilities

### New Capabilities

- `direct-agent-access` — verified access to host tools through a coding agent's native Streamable HTTP client.

### Modified Capabilities

## Impact

The work adds a reproducible acceptance fixture and client setup instructions. The host supplies the listener and authorization adapter. Support for MCP `2025-11-25` is outside this change.
