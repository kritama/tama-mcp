# Changelog

All notable changes to this project will be documented in this file.

The project follows Semantic Versioning and uses Conventional Commits.

## [0.2.3] (2026-12-29)

### Fixed

- Tools whose schema uses `pattern` or `patternProperties` now work on
  Erlang/OTP 28. Tool modules embedded compiled validators, and since OTP 28 a
  compiled regex works only in the runtime that created it, so every call to
  such a tool failed with an internal error once the application ran in another
  runtime than the one that compiled it. Modules now embed the schema as plain
  data, and the validator is compiled when the cache does not hold it. An
  invalid schema still fails during compilation.
- A validator that a cache adapter made unusable on OTP 28, by serializing it or
  moving it to another node, is compiled again instead of failing the call.

### Changed

- CI also runs on Erlang/OTP 28. OTP 27 stays supported and the default for
  development.
- Validator cache keys have a new version and name the Erlang, Elixir and
  jsonschex versions that compiled the value. Entries that an earlier release
  stored are not read again, so after the upgrade each cached validator is
  compiled once more, on its first use.
- Updated the development lock to `mint` 1.12.2, `plug` 1.21.0 and `hpax` 1.1.1
  to clear published security advisories. Dependency requirements are unchanged,
  so applications pick up these versions through their own lock.

## [0.2.2] (2026-12-01)

### Added

- Added a reproducible acceptance fixture and setup guide for direct native MCP
  `2026-07-28` tool access. OpenCode 2.4.3 and Codex CLI 0.172.0 both discovered
  and called an authorized synchronous tool against published TamaMCP 0.2.1.
  The fixture also verifies scope filtering and credential revocation.

### Changed

- Publish from GitHub Actions using Hex Workload Identity. The workflow waits
  for any required Hex approval before creating the GitHub tag and release.
- Updated the development lock to Plug 1.20.4 to clear CVE-2026-120287.

## [0.2.1] (2026-11-17)

### Changed

- Upgraded `jsonschex` from `~> 0.10.0` to `~> 0.11.2` (`ex_json_pointer`
  `0.9`), so `tama_mcp` resolves alongside packages that require jsonschex
  0.11, such as `tama_dex`. jsonschex 0.10.0 is retired. Tool modules embed
  compiled validators, so applications recompile them when upgrading; Mix
  does this automatically.
- Updated the development lock to `jose` 1.11.13, `mint` 1.11.0 and
  `plug_crypto` 2.2.1 to clear published security advisories. Dependency
  requirements are unchanged, so applications pick up these versions through
  their own lock.

### Fixed

- Fixed validation error locations for nested array items. Indices are now
  rendered as decimal segments (`At /rows/300/tags/1: ...`). Previously an
  index of 128 to 255 put invalid UTF-8 into the `invalid_params` message
  and an index of 256 or more raised, so the client received an internal
  error instead of invalid parameters.
- Tool schemas with a malformed keyword value, such as a non-string `$ref` or
  array-form `items`, now fail with a `CompileError` that names the problem
  instead of an internal validator exception.

## [0.2.0] (2026-09-18)

### Added

- Added object and nullable field composition, nested object declarations, and
  bounded named output variants to the compile-time Tool schema DSL.
- Added `TamaMCP.Error.decode/1`, a strict, lossless decoding counterpart to
  `TamaMCP.Error.encode/2` for durable error persistence, and
  `TamaMCP.RequestID.encode/1` / `TamaMCP.RequestID.decode/1`, tagged
  persistence codecs that preserve JSON-RPC request-ID string versus integer
  identity. Both codecs operate only on JSON-safe values, fail closed on
  malformed or oversized input, and never create atoms from persisted data.
  `TamaMCP.Error.decode/1` accepts a JSON null for an absent error, while
  `TamaMCP.RequestID.decode/1` requires a tagged map because task payloads
  always carry a request ID. String request IDs are bounded by the shared
  `TamaMCP.RequestID.max_string_bytes/0` limit, which task validation enforces
  so every created task round-trips through the persistence codecs.
- Added `TamaMCP.Notification.Buffer`, a pure, revision-aware, bounded
  notification buffer. A newer pending revision replaces the queued snapshot
  without consuming capacity, equal or older revisions are ignored, capacity
  counts distinct pending task IDs, and crossing capacity is a single terminal
  overflow that drops retained content. `TamaMCP.Notification.Local` now keeps
  each subscription queue in this shared primitive, and the Notification
  contract documents the ownership split for clustered routing adapters.
- Added `TamaMCP.Task.InputResponses.plan/3`, a pure acceptance planner for
  `input_required` task input responses.
- Added `TamaMCP.Conformance.Store.check/2` and
  `TamaMCP.Conformance.Notification.check/2`, adapter conformance harnesses
  that exercise the `TamaMCP.Task.Store` and `TamaMCP.Notification` contracts
  through the public callbacks and report violations with
  `TamaMCP.Conformance.Failure`.
- Added `TamaMCP.Task.Validation.Profile`, a versioned, persistable snapshot of
  the package-owned task-validation limits. Hosts can build a profile from the
  effective runtime task-validation options, persist the encoded versioned
  map, and reconstruct package validation options on another node with their
  own cache and allowlisted tool. The Streamable HTTP transport now derives
  its task-validation defaults from `Validation.Profile.defaults/0` so profile
  construction cannot drift from the package defaults. Decoding is strict:
  unknown versions, missing or extra fields, invalid bounds, and unsafe result
  metadata fail closed without creating atoms.

## [0.1.2] (2026-09-17)

### Added

- Added object and nullable field composition, nested object declarations, and
  bounded named output variants to the compile-time Tool schema DSL.

### Fixed

- Fixed a compile failure in tools that declare `annotations:`; the generated
  annotation map is now escaped before injection into the module.
- Documented the `TamaMCP.Task.Runner` contract that `start/4` must return the
  initial `working` snapshot, not a later committed snapshot, and pinned the
  rejected shape with a transport regression test.
- Updated the README installation section for the published Hex package and
  corrected the `TamaMCP.Conformance` moduledoc's `run/3` reference.

## [0.1.1] (2026-09-17)

### Changed

- Upgraded `jsonschex` from `0.3.0` to `0.10.0`.

## [0.1.0] (2026-09-17)

### Added

- Initial Elixir library foundation.
- MCP `2026-07-28` and Tasks extension identifiers.
- Architecture and implementation specification.
- Compile-time server and synchronous tool DSLs with Draft 2020-12 schemas.
- Stateless Streamable HTTP support for `server/discover`, `tools/list`, and
  `tools/call`.
- Per-request authorization, scope-aware tool visibility, normalized request
  contexts, bounded errors, and telemetry.
- Vendored core wire fixtures and reusable `TamaMCP.Conformance` validators.
- Explicit JSON `null` support for structured tool results.
- An application-owned validator cache behaviour with versioned TamaMCP cache
  keys and compile-time serialized tool and protocol validator artifacts.
- TamaMCP-owned durable task values, validated state transitions, replaceable
  clocks and opaque identifier generators, and owner-bound task store and
  atomic task runner behaviours.
- Server-directed task execution plus `tasks/get`, `tasks/update`, and
  `tasks/cancel`, gated by the per-request Tasks capability and complete runtime
  adapter configuration.
- Complete deterministic Phase 2 conformance data with 23 Tasks HTTP fixtures,
  11 task-state profile fixtures, independent JSON-RPC envelope and nested
  result validation, and reusable static-fixture validation.
- Reference task-store coverage for atomic one-time input responses, durable
  idempotent cancellation intent, recovery through a fresh runtime, and
  concurrent mutation races.
- Adapter-neutral task notification behaviour and a bounded process-local
  reference adapter.
- Long-lived `subscriptions/listen` SSE responses with acknowledgement-first
  ordering, owner-authorized task subsets, complete `notifications/tasks`
  snapshots, keepalives, graceful closure, and subscription ID correlation.
- Stream reauthorization at delivery and idle boundaries, credential-expiry
  closure, immediate policy-invalidation hooks, and bounded overflow cleanup.
- Seven deterministic subscription conformance fixtures with ordered SSE event
  and pinned core/Tasks schema validation.

### Security

- Explicitly reject `Mcp-Session-Id` and legacy initialization methods.
- Validate successful responses against the pinned MCP schema and prevent
  adapter data from entering unbounded transport errors or telemetry.
- Validate complete method-specific requests and schema-declared
  `Mcp-Param-*` header agreement before tool execution, including exact numeric
  comparison of equivalent integer representations in headers and JSON bodies.
- Bound every encoded successful result and reject adapter-specific structs
  from public response and error data.
- Accept empty raw output schemas while rejecting explicitly declared JSON
  Schema dialects other than Draft 2020-12 and non-JSON schema terms at any
  nesting depth.
- Normalize authorization exits and throws without exposing adapter failure
  details.
- Tie synchronous tool workers to their request lifetime and execution deadline.
- Combine repeated list-valued `Accept` fields while retaining strict handling
  for single-valued transport headers.
- Keep task existence indistinguishable across missing and unauthorized owners,
  validate durable tasks again before exposing handles or polling results, and
  contain invalid or raising task adapters behind bounded internal errors.
- Reject unsafe `MCP-Protocol-Version` and `Mcp-Method` header characters before
  version negotiation or header/body comparison.
- Validate OAuth scope-token syntax and reject oversized insufficient-scope
  challenges during transport initialization.
- Re-fetch every notification hint through the owner-bound durable store before
  delivery, close the entire stream on stale authorization, and keep slow
  subscribers from creating unbounded adapter state or process mailboxes.
