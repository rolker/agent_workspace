"""A fake model server for the done-and-never-closed tests (issue #644).

Binds a free port on 127.0.0.1, answers GET /api/tags with one model name,
and answers each POST /api/chat with the next entry of a scripted list,
recording every request. No model, GPU or network is used.

A script entry is a JSON object:
  {"message": {...}, "prompt_eval_count": n}   answered as given
  {"sleep": s, ...}                            wait s seconds first
  {"status": 500}                              an HTTP error
When the script runs out, every further request gets HTTP 500.

In a test:   srv = FakeChatServer(script, "m1"); srv.start(); srv.url; srv.requests
From a shell: python3 fake_chat_server.py <script.json> <model> <portfile> <requests.jsonl>
(the port is written to <portfile> once the server listens; each request
body is appended to <requests.jsonl>).
"""

import http.server
import json
import os
import sys
import threading
import time


class FakeChatServer:  # pylint: disable=too-many-instance-attributes
    """A scripted /api/chat server on an ephemeral port."""

    def __init__(self, script, model="m1", log_path=None):
        self.script = list(script)
        self.model = model
        self.requests = []
        self.log_path = log_path
        self.lock = threading.Lock()
        self.httpd = http.server.ThreadingHTTPServer(("127.0.0.1", 0), self._handler())
        self.httpd.daemon_threads = True
        self.url = f"http://127.0.0.1:{self.httpd.server_address[1]}"
        self.thread = None

    def _next(self, body):
        with self.lock:
            self.requests.append(body)
            if self.log_path:
                with open(self.log_path, "a", encoding="utf-8") as f:
                    f.write(json.dumps(body) + "\n")
            return self.script.pop(0) if self.script else {"status": 500}

    def _handler(self):
        server = self

        class Handler(http.server.BaseHTTPRequestHandler):
            """Answers /api/tags and /api/chat."""

            def _send(self, status, obj):
                data = json.dumps(obj).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                try:
                    self.wfile.write(data)
                except OSError:
                    pass

            def do_GET(self):  # pylint: disable=invalid-name
                """The model list."""
                if self.path == "/api/tags":
                    self._send(200, {"models": [{"name": server.model, "model": server.model}]})
                else:
                    self._send(404, {"error": "not found"})

            def do_POST(self):  # pylint: disable=invalid-name
                """The next scripted answer."""
                n = int(self.headers.get("Content-Length") or 0)
                try:
                    body = json.loads(self.rfile.read(n) or b"{}")
                except ValueError:
                    body = {}
                if self.path != "/api/chat":
                    self._send(404, {"error": "not found"})
                    return
                entry = dict(server._next(body))  # pylint: disable=protected-access
                if entry.get("sleep"):
                    time.sleep(entry.pop("sleep"))
                status = entry.pop("status", 200)
                if status != 200:
                    self._send(status, {"error": "scripted failure"})
                    return
                entry.setdefault("model", server.model)
                entry.setdefault("done", True)
                entry.setdefault("prompt_eval_count", 100)
                self._send(200, entry)

            def log_message(self, *args):  # pylint: disable=arguments-differ
                """Quiet."""

        return Handler

    def start(self):
        """Serve in a background thread."""
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)
        self.thread.start()
        return self

    def stop(self):
        """Stop serving."""
        self.httpd.shutdown()
        self.httpd.server_close()


def main(argv):
    """Serve from a shell until killed."""
    script_path, model, portfile, log_path = argv[1:5]
    with open(script_path, encoding="utf-8") as f:
        script = json.load(f)
    srv = FakeChatServer(script, model, log_path)
    tmp = portfile + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(str(srv.httpd.server_address[1]))
    os.rename(tmp, portfile)
    srv.httpd.serve_forever()


if __name__ == "__main__":
    main(sys.argv)
