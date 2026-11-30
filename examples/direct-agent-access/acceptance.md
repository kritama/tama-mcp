# Direct coding-agent acceptance record

Run on December 1, 2026 (Asia/Bangkok) on macOS arm64 with Elixir 1.19.5,
OTP 27.3.4.16, the published Hex release of TamaMCP 0.2.1 and Bandit 1.15.0.
Each unmodified CLI used the [documented configuration](README.md), the
loopback host URL and a synthetic bearer credential. A local scripted model
triggered the tool invocation. The host generated each proof during that
invocation. Tama Link was absent. The results below come from a fresh run of
the documented setup.

| Client | Effective protocol setting | Observed scoped HTTP exchange | Decoded result |
| --- | --- | --- | --- |
| OpenCode 2.4.3 | `protocol = "2026-07-28"` on the remote server | `server/discover`, `tools/list`, `tools/call` each returned 200 with request revision `2026-07-28`. Handler count increased from 1 to 2. | Completed `fixture_echo` tool event contained `proof-fbf66299a84d84d22494151a`, matching the host. |
| Codex CLI 0.172.0 | `[features] mcp_2026_07_28 = true` | `server/discover`, `tools/list`, `tools/call` each returned 200 with request revision `2026-07-28`. Handler count increased from 2 to 3. | Completed `fixture`/`echo` MCP tool event exposed `proof-3e4bc8b4609970f23bbebb93` in `structured_content.proof`, matching the host. |

With the restricted credential, both clients sent native discovery and list
requests, surfaced `FIXTURE_TOOL_HIDDEN` and generated zero handler calls.
The independent HTTP probe also confirmed these authorization outcomes.

| Credential | `tools/list` | `tools/call` | Handler calls added |
| --- | --- | --- | --- |
| Missing | 401 | 401 | 0 |
| Scoped | 200, `echo` present | 200, `proof-94984dcbee02f2c367648dd8` in text and structured content | 1 |
| Restricted | 200, empty catalog | 403 with `insufficient_scope` when called by name | 0 |
| Revoked after scoped listing | 401 | 401 | 0 |

The exchanges matched the native `server/discover`, `tools/list`, synchronous
`tools/call` and scope denial cases in the
[pinned core fixtures](../../test/fixtures/protocol/2026-07-28/core.json).
Both pinned clients passed against the published baseline.
