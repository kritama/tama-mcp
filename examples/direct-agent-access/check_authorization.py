"""Exercise the loopback host with native HTTP, independently of either CLI."""

from http.client import HTTPConnection
import json
import os
from pathlib import Path
import re


def send(port, method, token=None, *, status, calls):
    params = {"_meta": {
        "io.modelcontextprotocol/protocolVersion": "2026-07-28",
        "io.modelcontextprotocol/clientCapabilities": {},
    }}
    headers = {
        "Mcp-Protocol-Version": "2026-07-28",
        "Mcp-Method": method,
        "Content-Type": "application/json",
        "Accept": "application/json, text/event-stream",
    }
    if method == "tools/call":
        headers["Mcp-Name"] = "echo"
        params.update(name="echo", arguments={"message": "native-probe"})
    if token is not None:
        headers["Authorization"] = "Bearer " + token

    request = json.dumps({
        "jsonrpc": "2.0", "id": "native-probe", "method": method, "params": params,
    }).encode()
    connection = HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        connection.request("POST", "/mcp", request, headers)
        response = connection.getresponse()
        body = json.load(response)
        assert response.status == status, (method, response.status, body)
        assert int(response.headers["X-Fixture-Handler-Calls"]) == calls, method
        if status == 401:
            assert response.headers["WWW-Authenticate"].startswith("Bearer")
            assert body["error"]["code"] == -32600
        elif status == 403:
            assert 'error="insufficient_scope"' in response.headers["WWW-Authenticate"]
            assert body["error"]["data"]["requiredScopes"] == ["fixture.echo"]
        else:
            assert body["id"] == "native-probe"
            assert body["result"]["resultType"] == "complete"
        return body
    finally:
        connection.close()


def main():
    port = int(os.getenv("TAMA_MCP_PORT", "8765"))
    scoped = os.environ["TAMA_MCP_SCOPED_TOKEN"]
    restricted = os.environ["TAMA_MCP_RESTRICTED_TOKEN"]
    revoked = Path(os.environ["TAMA_MCP_REVOKED_FILE"])
    assert not revoked.exists(), "Start with a fresh revocation path"

    send(port, "tools/list", status=401, calls=0)
    send(port, "tools/call", status=401, calls=0)
    visible = send(port, "tools/list", scoped, status=200, calls=0)
    assert [tool["name"] for tool in visible["result"]["tools"]] == ["echo"]
    assert visible["result"]["tools"][0]["annotations"]["readOnlyHint"] is True

    result = send(port, "tools/call", scoped, status=200, calls=1)["result"]
    proof = result["structuredContent"]["proof"]
    assert re.fullmatch(r"proof-[0-9a-f]{24}", proof)
    assert result["structuredContent"]["message"] == "native-probe"
    assert result["content"] == [{"type": "text", "text": f"native-probe {proof}"}]
    assert result["isError"] is False

    hidden = send(port, "tools/list", restricted, status=200, calls=1)
    assert hidden["result"]["tools"] == []
    send(port, "tools/call", restricted, status=403, calls=1)
    before_revocation = send(port, "tools/list", scoped, status=200, calls=1)
    assert [tool["name"] for tool in before_revocation["result"]["tools"]] == ["echo"]
    revoked.touch(exist_ok=False)
    try:
        send(port, "tools/call", scoped, status=401, calls=1)
        send(port, "tools/list", scoped, status=401, calls=1)
    finally:
        revoked.unlink()

    print(f"Native authorization checks passed. Handler calls: 1. Echo: {proof}")


if __name__ == "__main__":
    main()
