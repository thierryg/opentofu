#!/usr/bin/env python3
"""Mock hardware-in-the-loop (HIL) lab controller. Standard library only.

Reservations are asynchronous on purpose: they start as "pending" and become
"active" after HIL_DELAY seconds, so a provider has to poll.
"""
import json
import os
import secrets
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKEN = os.environ.get("HIL_TOKEN", "lab-only-token")
DELAY = float(os.environ.get("HIL_DELAY", "2"))
PORT = int(os.environ.get("HIL_PORT", "8088"))
MAX_BODY = 64 * 1024

BOARDS = {
    "imx8mp-01": {"arch": "arm64", "rack": "r1", "power_port": 1},
    "imx8mp-02": {"arch": "arm64", "rack": "r1", "power_port": 2},
    "visionfive2-01": {"arch": "riscv64", "rack": "r1", "power_port": 3},
}
LOCK = threading.Lock()
RESERVATIONS = {}


def view(item):
    out = {k: v for k, v in item.items() if k != "ready_at"}
    out["status"] = "active" if time.monotonic() >= item["ready_at"] else "pending"
    return out


class Handler(BaseHTTPRequestHandler):
    server_version = "hil-mock"

    def reply(self, code, body=None):
        data = b"" if body is None else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def body(self):
        size = int(self.headers.get("Content-Length", 0))
        if size > MAX_BODY:
            raise ValueError("body too large")
        value = json.loads(self.rfile.read(size) or b"{}")
        if not isinstance(value, dict):
            raise ValueError("body must be a JSON object")
        return value

    def route(self, method):
        parts = self.path.strip("/").split("/")
        if parts == ["healthz"]:
            return self.reply(200, {"ok": True})
        given = self.headers.get("Authorization", "")
        if not secrets.compare_digest(given.encode(), f"Bearer {TOKEN}".encode()):
            return self.reply(401, {"error": "invalid token"})
        if method == "GET" and parts == ["v1", "boards"]:
            return self.reply(200, [{"name": k, **v} for k, v in BOARDS.items()])
        if parts[:2] != ["v1", "reservations"] or len(parts) > 3:
            return self.reply(404, {"error": "no such route"})
        with LOCK:
            return self.reservations(method, parts[2] if len(parts) == 3 else None)

    def reservations(self, method, rid):
        if method == "GET" and rid is None:
            return self.reply(200, [view(r) for r in RESERVATIONS.values()])
        if method == "POST" and rid is None:
            data = self.body()
            board = data.get("board")
            if board not in BOARDS:
                return self.reply(422, {"error": f"unknown board {board!r}"})
            if any(r["board"] == board for r in RESERVATIONS.values()):
                return self.reply(409, {"error": f"board {board} is already reserved"})
            rid = "rsv-" + secrets.token_hex(4)
            RESERVATIONS[rid] = {
                "id": rid, "board": board, "owner": data.get("owner", ""),
                "purpose": data.get("purpose", ""),
                "console_url": f"tcp://hil.lab.internal:{4000 + BOARDS[board]['power_port']}",
                "ready_at": time.monotonic() + DELAY,
            }
            return self.reply(202, view(RESERVATIONS[rid]))
        if rid not in RESERVATIONS:
            return self.reply(404, {"error": "no such reservation"})
        if method == "GET":
            return self.reply(200, view(RESERVATIONS[rid]))
        if method == "PATCH":
            data = self.body()
            for key in ("owner", "purpose"):
                if key in data:
                    RESERVATIONS[rid][key] = data[key]
            return self.reply(200, view(RESERVATIONS[rid]))
        if method == "DELETE":
            del RESERVATIONS[rid]
            return self.reply(204)
        return self.reply(405, {"error": "method not allowed"})

    def handle_method(self):
        try:
            self.route(self.command)
        except ValueError as err:
            self.reply(400, {"error": str(err)})

    do_GET = do_POST = do_PATCH = do_DELETE = handle_method


if __name__ == "__main__":
    host = os.environ.get("HIL_BIND", "127.0.0.1")
    print(f"HIL mock on {host}:{PORT}, delay {DELAY}s", flush=True)
    ThreadingHTTPServer((host, PORT), Handler).serve_forever()
