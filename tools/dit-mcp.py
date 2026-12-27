#!/usr/bin/env python3
"""dit-mcp.py — Minimal zero-dependency stdio JSON-RPC 2.0 MCP server for Dit.

Exposes Dit's AI-agent-first tooling as native MCP tools:
  - dit_check_fix: static type/effect/move check with suggested_fix hints
  - dit_context:   token-budgeted context pack for a .dt file
  - dit_sandbox:   capability sandbox check (--allow / --deny)
  - dit_tokens:    token & byte cost estimate
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIT_CLI = os.path.join(ROOT, "dit")

TOOLS = [
    {
        "name": "dit_check_fix",
        "description": "Run static check on a .dt file and return JSON error + suggested_fix hint.",
        "inputSchema": {
            "type": "object",
            "properties": {"file": {"type": "string"}},
            "required": ["file"],
        },
    },
    {
        "name": "dit_context",
        "description": "Pack a .dt file and dependency signatures within an approximate token budget.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "file": {"type": "string"},
                "budget": {"type": "integer", "default": 500},
            },
            "required": ["file"],
        },
    },
    {
        "name": "dit_sandbox",
        "description": "Verify declared effects (@i/@f/@t/@n/@m) against --allow / --deny policy.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "file": {"type": "string"},
                "allow": {"type": "string"},
                "deny": {"type": "string"},
            },
            "required": ["file"],
        },
    },
    {
        "name": "dit_tokens",
        "description": "Measure source bytes, function count, effects, and estimated token cost.",
        "inputSchema": {
            "type": "object",
            "properties": {"file": {"type": "string"}},
            "required": ["file"],
        },
    },
]


def call_tool(name: str, args: dict) -> dict:
    fpath = args.get("file", "")
    if name == "dit_check_fix":
        cmd = [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-fixhint.py"), fpath]
    elif name == "dit_context":
        cmd = [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-context.py"), fpath, "--budget", str(int(args.get("budget", 500)))]
    elif name == "dit_sandbox":
        cmd = [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-sandbox.py"), fpath, "--json"]
        if args.get("allow") is not None:
            cmd += ["--allow", str(args["allow"])]
        if args.get("deny") is not None:
            cmd += ["--deny", str(args["deny"])]
    elif name == "dit_tokens":
        cmd = [sys.executable, "-B", os.path.join(ROOT, "tools", "dit-tokens.py"), fpath, "--json"]
    else:
        return {"isError": True, "content": [{"type": "text", "text": f"unknown tool: {name}"}]}

    proc = subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT)
    text = (proc.stdout or proc.stderr).strip()
    return {"isError": proc.returncode not in (0, 1, 3), "content": [{"type": "text", "text": text}]}


def handle_message(msg: dict) -> dict | None:
    mid = msg.get("id")
    method = msg.get("method", "")
    params = msg.get("params") or {}
    if method == "initialize":
        return {
            "jsonrpc": "2.0",
            "id": mid,
            "result": {
                "protocolVersion": "2024-11-05",
                "capabilities": {"tools": {}},
                "serverInfo": {"name": "dit-mcp", "version": "0.13.0-alpha"},
            },
        }
    if method == "notifications/initialized":
        return None
    if method == "tools/list":
        return {"jsonrpc": "2.0", "id": mid, "result": {"tools": TOOLS}}
    if method == "tools/call":
        res = call_tool(params.get("name", ""), params.get("arguments") or {})
        return {"jsonrpc": "2.0", "id": mid, "result": res}
    if mid is None:
        return None
    return {"jsonrpc": "2.0", "id": mid, "error": {"code": -32601, "message": f"Method not found: {method}"}}


def main() -> int:
    for line in sys.stdin:
        raw = line.strip()
        if not raw:
            continue
        try:
            msg = json.loads(raw)
        except json.JSONDecodeError:
            continue
        resp = handle_message(msg)
        if resp is not None:
            sys.stdout.write(json.dumps(resp) + "\n")
            sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
