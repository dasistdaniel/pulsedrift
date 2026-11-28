#!/usr/bin/env python3
"""Sendet ein Python-Skript an das laufende Blender-MCP-Addon (Socket localhost:9876).

Nutzung: python3 tools/blender_bridge.py tools/blender_models.py
Das ist derselbe Kanal, den der `blender-mcp`-Server nutzt (Befehl `execute_code`).
"""
import json
import socket
import sys


def run(code: str, host="localhost", port=9876, timeout=120):
    s = socket.create_connection((host, port), timeout=timeout)
    s.sendall(json.dumps({"type": "execute_code", "params": {"code": code}}).encode())
    buf = b""
    while True:
        chunk = s.recv(65536)
        if not chunk:
            break
        buf += chunk
        try:
            return json.loads(buf)
        except json.JSONDecodeError:
            continue
    return json.loads(buf)


if __name__ == "__main__":
    path = sys.argv[1]
    with open(path, encoding="utf-8") as f:
        code = f.read()
    res = run(code)
    if res.get("status") != "success":
        print(json.dumps(res, indent=2))
        sys.exit(1)
    print(res["result"].get("result", res["result"]))
