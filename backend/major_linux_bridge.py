#!/usr/bin/env python3
"""
MAJOR TERMINAL — Real Linux Bridge Server (Optional Companion Backend)
Run on any Linux VPS or container you own so the iOS app gets REAL:
  python3, node, npm, pip, apt, git, bash, compilers, and servers.
Usage:
  export MAJOR_TOKEN="change-me-to-a-strong-random-token"
  python3 major_linux_bridge.py
"""
import os, json, platform, subprocess
from http.server import BaseHTTPRequestHandler, HTTPServer

TOKEN = os.environ.get("MAJOR_TOKEN", "")
WORKDIR = os.environ.get("MAJOR_WORKDIR", os.path.expanduser("~/major_workspaces"))
os.makedirs(WORKDIR, exist_ok=True)

class Handler(BaseHTTPRequestHandler):
    def _auth_ok(self):
        if not TOKEN:
            return True
        return self.headers.get("Authorization", "") == f"Bearer {TOKEN}"

    def _send(self, code, obj):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self._auth_ok():
            return self._send(401, {"error": "Unauthorized"})
        if self.path == "/health":
            return self._send(200, {"ok": True, "os": f"{platform.system()} {platform.release()} ({platform.machine()})"})
        return self._send(404, {"error": "Not found"})

    def do_POST(self):
        if not self._auth_ok():
            return self._send(401, {"error": "Unauthorized"})
        if self.path != "/exec":
            return self._send(404, {"error": "Not found"})
        length = int(self.headers.get("Content-Length", "0"))
        data = json.loads(self.rfile.read(length).decode("utf-8"))
        cmd = str(data.get("command", "")).strip()
        proj = os.path.basename(str(data.get("project", "workspace"))) or "workspace"
        cwd = os.path.join(WORKDIR, proj)
        os.makedirs(cwd, exist_ok=True)
        try:
            proc = subprocess.run(cmd, shell=True, cwd=cwd, capture_output=True, text=True, timeout=40)
            return self._send(200, {
                "stdout": proc.stdout,
                "stderr": proc.stderr,
                "exit_code": proc.returncode
            })
        except subprocess.TimeoutExpired:
            return self._send(408, {"stdout": "", "stderr": "Command timed out (40s)", "exit_code": 124})

if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8787"))
    print(f"MAJOR Linux Bridge listening on 0.0.0.0:{port} (workdir={WORKDIR})")
    HTTPServer(("0.0.0.0", port), Handler).serve_forever()
