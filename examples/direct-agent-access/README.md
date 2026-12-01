# Direct coding-agent access

OpenCode 2.4.3 and Codex CLI 0.172.0 both discovered and called a synchronous
tool directly over native MCP `2026-07-28` with TamaMCP 0.2.1 and Tama Link
absent. The [acceptance record](acceptance.md) contains the observed exchanges.

## Start the host

Run from the repository root with the pinned BEAM toolchain, Python 3, `jq`,
and the client binaries from the pinned releases. The host is a standalone Mix
project with its own lockfile. It mounts the published TamaMCP Plug on Bandit
and binds to `127.0.0.1`. [OpenCode 2.4.3](https://github.com/anomalyco/opencode/releases/tag/v2.4.3) · [Codex CLI 0.172.0](https://github.com/openai/codex/releases/tag/rust-v0.172.0)

```sh
fixture_run=$(mktemp -d)
mkdir -p "$fixture_run/opencode" "$fixture_run/codex" "$fixture_run/codex-work"
export TAMA_MCP_SCOPED_TOKEN=fixture-scoped
export TAMA_MCP_RESTRICTED_TOKEN=fixture-restricted
export TAMA_MCP_REVOKED_FILE="$fixture_run/revoked"
export TAMA_MCP_MODEL_KEY=fixture-model
export TAMA_MCP_PORT=8765 TAMA_MCP_MODEL_PORT=8766

mise exec -- sh -c 'cd examples/direct-agent-access && mix deps.get'
mise exec -- sh -c 'cd examples/direct-agent-access && exec mix run host.exs' \
  > "$fixture_run/host.log" 2>&1 &
fixture_host_pid=$!
python3 examples/direct-agent-access/model_stub.py > "$fixture_run/model.log" 2>&1 &
fixture_model_pid=$!
```

After `host.log` reports `ready` at `http://127.0.0.1:8765/mcp` and `model.log`
reports readiness on port `8766`, run the independent HTTP authorization check
once against the fresh host.

```sh
python3 examples/direct-agent-access/check_authorization.py
```

It checks the native protocol envelope, echo proof, handler count and
per-request authorization. The scoped token grants `fixture.echo`. The
restricted token authenticates without that scope. The probe revokes the scoped
token between discovery and invocation using the fixture's revocation file.
The model stub drives the two real CLIs locally and needs only the synthetic
model key shown above. The stub requests `echo` only when the CLI advertises
it and reads the proof from the tool result the CLI returns.

## OpenCode 2.4.3

Save as `$fixture_run/opencode/opencode.json`. The MCP server explicitly
requires revision `2026-07-28` and uses the synthetic bearer header. The
`codemode` setting exposes `echo` as a direct tool. [Pinned OpenCode MCP configuration](https://github.com/anomalyco/opencode/blob/v2.4.3/services/site/src/docs/content/mcp-servers.mdx#protocol-version)

```json
{
  "mcp": {
    "servers": {
      "fixture": {
        "type": "remote",
        "url": "http://127.0.0.1:8765/mcp",
        "protocol": "2026-07-28",
        "oauth": false,
        "codemode": false,
        "headers": {"Authorization": "Bearer {env:TAMA_MCP_TOKEN}"}
      }
    }
  },
  "providers": {
    "fixture-model": {
      "name": "Fixture model",
      "env": ["TAMA_MCP_MODEL_KEY"],
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": {"baseURL": "http://127.0.0.1:8766/v1"},
      "models": {"scripted": {"name": "Scripted fixture", "tool_call": true}}
    }
  }
}
```

Set `fixture_opencode` to the absolute path of the OpenCode 2.4.3 executable.
Run each credential in its own CLI invocation.

```sh
(
  cd "$fixture_run/opencode" || exit 1
  export XDG_CONFIG_HOME="$fixture_run/xdg-config" XDG_DATA_HOME="$fixture_run/xdg-data"
  export XDG_CACHE_HOME="$fixture_run/xdg-cache" XDG_STATE_HOME="$fixture_run/xdg-state"
  export OPENCODE_DISABLE_MODELS_FETCH=true
  "$fixture_opencode" --version >&2 || exit 1
  for token in "$TAMA_MCP_SCOPED_TOKEN" "$TAMA_MCP_RESTRICTED_TOKEN"; do
    TAMA_MCP_TOKEN="$token" "$fixture_opencode" run --model fixture-model/scripted \
      --format json 'Use the fixture echo tool once and report the proof.' || exit 1
  done
) > "$fixture_run/opencode.jsonl"

jq -c 'select(.type == "tool_use" or .type == "text") |
  {tool: .part.tool, result: .part.state.output, text: .part.text}' "$fixture_run/opencode.jsonl"
```

The scoped run emits a completed `fixture_echo` event with the proof in its
decoded output. The restricted run emits `FIXTURE_TOOL_HIDDEN` without a tool
event.

## Codex CLI 0.172.0

Save as `$fixture_run/codex/config.toml`. The general MCP feature flag enables
the native revision. `bearer_token_env_var` supplies the synthetic header.
The model identifier selects Codex's fallback model metadata for the local
Responses stub. Codex may emit the feature and model metadata warnings in its
JSON stream. [Pinned Codex feature definition](https://github.com/openai/codex/blob/rust-v0.172.0/codex-rs/features/src/lib.rs)

```toml
model = "gpt-4.1"
model_provider = "fixture"
check_for_update_on_startup = false

[features]
mcp_2026_07_28 = true

[mcp_servers.fixture]
url = "http://127.0.0.1:8765/mcp"
bearer_token_env_var = "TAMA_MCP_TOKEN"
required = true

[model_providers.fixture]
name = "Fixture model"
base_url = "http://127.0.0.1:8766/v1"
wire_api = "responses"
```

Set `fixture_codex` to the absolute path of the Codex CLI 0.172.0 executable.
Use a fresh Codex configuration directory for each credential.

```sh
mkdir -p "$fixture_run/codex-restricted"
cp "$fixture_run/codex/config.toml" "$fixture_run/codex-restricted/config.toml"
CODEX_HOME="$fixture_run/codex" "$fixture_codex" --version
(
  cd "$fixture_run/codex-work" || exit 1
  CODEX_HOME="$fixture_run/codex" TAMA_MCP_TOKEN="$TAMA_MCP_SCOPED_TOKEN" \
    "$fixture_codex" exec --skip-git-repo-check --sandbox read-only --json \
    'Use the fixture echo tool once and report the proof.' </dev/null || exit 1
  CODEX_HOME="$fixture_run/codex-restricted" TAMA_MCP_TOKEN="$TAMA_MCP_RESTRICTED_TOKEN" \
    "$fixture_codex" exec --skip-git-repo-check --sandbox read-only --json \
    'Use the fixture echo tool once and report the proof.' </dev/null
) > "$fixture_run/codex.jsonl"

jq -c 'select(.type == "item.completed") | .item |
  select(.type == "mcp_tool_call" or .type == "agent_message") |
  {server, tool, result: .result.structured_content, text}' "$fixture_run/codex.jsonl"
```

The scoped run emits a completed `fixture`/`echo` MCP tool event with the
proof in its decoded structured result. The restricted run emits
`FIXTURE_TOOL_HIDDEN` without an MCP tool event.

## Check the host observations

```sh
jq -Rc 'fromjson? | select(.event == "request" or .event == "echo")' "$fixture_run/host.log"
```

For each scoped client, expect `server/discover`, `tools/list` and `tools/call`
with HTTP 200 and `protocol` equal to `2026-07-28`. Match each decoded client
proof to its host `echo` event. Both restricted clients should send discovery
and list requests while leaving the handler count unchanged. The final count
is three after the independent authorization probe and one call from each CLI.
Stop the local processes with `kill "$fixture_host_pid" "$fixture_model_pid"`.
