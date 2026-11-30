# Tasks

## 1. Prepare a reproducible host

- [x] 1.1 Start a loopback fixture using the published TamaMCP 0.2.1 Plug, a scoped read-only echo tool and a host authorization adapter. Verify a native request returns a per-run value and increments the handler count once.
- [x] 1.2 Exercise missing, insufficient and revoked credentials. Verify restricted listings omit the tool and rejected calls leave the handler count unchanged.

## 2. Exercise each coding agent directly

- [x] 2.1 Configure OpenCode 2.4.3 with the remote fixture URL, synthetic credential and explicit 2026-07-28 protocol. With Tama Link absent, verify the native list and call on the host and the echoed value in the client.
- [x] 2.2 Repeat in a fresh Codex CLI 0.172.0 configuration with the general MCP 2026-07-28 feature enabled. Verify native list and call requests and the value decoded by Codex.
- [x] 2.3 For any failure, capture a sanitized request and response and compare them with the repository's pinned native fixtures. Add a focused test for a confirmed server defect and repeat the affected client run against the fix. Record a client-side limitation or a passing baseline when applicable.

## 3. Publish verified configurations

- [x] 3.1 Document the tested client and server versions, exact settings, credential placeholders, observed protocol revision and per-client outcome. Verify that each supported configuration can be reproduced from those instructions.
- [x] 3.2 Run the existing native conformance suite and repository checks for the resulting changes. Retain the client acceptance evidence separately from the library unit-test results.
