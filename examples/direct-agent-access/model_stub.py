"""A loopback model stub that calls only the fixture tool advertised by each CLI."""

from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import os
import re


PROOF = re.compile(r"proof-[0-9a-f]{24}")
ARGUMENTS = json.dumps({"message": "coding-agent-probe"})
CALL_ID = "call_fixture_echo"


def final_text(outputs):
    if outputs:
        proof = PROOF.search(json.dumps(outputs))
        return proof[0] if proof else "FIXTURE_TOOL_RESULT_MISSING"
    return "FIXTURE_TOOL_HIDDEN"


def chat_events(request):
    outputs = [m["content"] for m in request["messages"] if m["role"] == "tool"]
    name = next((
        tool["function"]["name"] for tool in request.get("tools", [])
        if tool["type"] == "function" and tool["function"]["name"] == "fixture_echo"
    ), None)
    if name and not outputs:
        delta = {"tool_calls": [{
            "index": 0, "id": CALL_ID, "type": "function",
            "function": {"name": name, "arguments": ARGUMENTS},
        }]}
        finish = "tool_calls"
    else:
        delta = {"content": final_text(outputs)}
        finish = "stop"

    chunk = {"id": "chatcmpl-fixture", "object": "chat.completion.chunk", "created": 0,
             "model": request["model"]}
    yield {**chunk, "choices": [{"index": 0, "delta": {"role": "assistant", **delta},
                                "finish_reason": None}]}
    yield {**chunk, "choices": [{"index": 0, "delta": {}, "finish_reason": finish}]}
    yield "[DONE]"


def responses_tool(tools):
    for tool in tools:
        if tool["type"] == "namespace" and tool["name"] == "mcp__fixture":
            if any(child["name"] == "echo" for child in tool["tools"]):
                return {"namespace": "mcp__fixture", "name": "echo"}
        if tool["type"] == "function" and tool["name"] == "mcp__fixture__echo":
            return {"name": tool["name"]}
    return None


def responses_events(request):
    outputs = [item["output"] for item in request["input"]
               if item["type"] == "function_call_output" and item["call_id"] == CALL_ID]
    tool = responses_tool(request.get("tools", []))
    if tool and not outputs:
        item = {"type": "function_call", "call_id": CALL_ID, "arguments": ARGUMENTS, **tool}
    else:
        item = {"type": "message", "id": "msg_fixture", "role": "assistant",
                "content": [{"type": "output_text", "text": final_text(outputs)}]}

    response_id = "resp_fixture_2" if outputs else "resp_fixture_1"
    yield {"type": "response.created", "response": {"id": response_id}}
    yield {"type": "response.output_item.done", "item": item}
    yield {"type": "response.completed", "response": {"id": response_id, "usage": {
        "input_tokens": 0, "output_tokens": 0, "total_tokens": 0,
    }}}


class ModelStub(BaseHTTPRequestHandler):
    def log_message(self, _format, *_args):
        pass

    def do_POST(self):
        if self.path not in ("/v1/chat/completions", "/v1/responses"):
            self.send_error(404)
            return

        size = int(self.headers.get("Content-Length", "0"))
        if not 0 < size <= 1_048_576:
            self.send_error(400)
            return

        request = json.loads(self.rfile.read(size))
        if self.path.endswith("/responses"):
            events = [f"event: {event['type']}\ndata: {json.dumps(event)}\n\n"
                      for event in responses_events(request)]
        else:
            events = [f"data: {json.dumps(event) if isinstance(event, dict) else event}\n\n"
                      for event in chat_events(request)]

        body = "".join(events).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    port = int(os.getenv("TAMA_MCP_MODEL_PORT", "8766"))
    with HTTPServer(("127.0.0.1", port), ModelStub) as server:
        print(f"Model stub ready at http://127.0.0.1:{port}/v1", flush=True)
        server.serve_forever()
