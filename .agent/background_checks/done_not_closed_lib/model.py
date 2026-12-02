"""The model server client: one /api/chat request, with a hard time limit.

The model name and server URL come from the runner (BG_MODEL, BG_MODEL_URL),
never from constants. The request runs in a worker thread and is abandoned
(its connection closed) when it passes its limit, so a server that stalls,
or sends its answer a byte at a time, cannot hold the check past it.
"""

import http.client
import json
import threading
import urllib.parse

NUM_CTX = 32768
NUM_PREDICT = 3000
REQUEST_TIMEOUT = 120
MAX_RESPONSE = 8 * 1024 * 1024


class TransportError(Exception):
    """The request failed, timed out or did not return a JSON message."""


def chat(url, model, messages, tools=None, schema=None, timeout=REQUEST_TIMEOUT):
    """POST <url>/api/chat; returns the response object (with `message`)."""
    body = {
        "model": model,
        "messages": messages,
        "stream": False,
        "think": False,
        "keep_alive": "5m",
        "options": {"num_ctx": NUM_CTX, "temperature": 0, "num_predict": NUM_PREDICT},
    }
    if tools:
        body["tools"] = tools
    if schema is not None:
        body["format"] = schema
    data = json.dumps(body).encode()
    try:
        parsed = urllib.parse.urlsplit(url)
        port = parsed.port
    except ValueError as e:
        raise TransportError("not a usable URL: %s (%s)" % (url, e)) from e
    if parsed.scheme not in ("http", "https") or not parsed.hostname:
        raise TransportError("not an http URL: %s" % url)
    conn_cls = (
        http.client.HTTPSConnection if parsed.scheme == "https" else http.client.HTTPConnection
    )
    conn = conn_cls(parsed.hostname, port, timeout=timeout)
    path = (parsed.path.rstrip("/") or "") + "/api/chat"
    box = {}

    def work():
        try:
            conn.request("POST", path, data, {"Content-Type": "application/json"})
            resp = conn.getresponse()
            raw = resp.read(MAX_RESPONSE + 1)
            box["status"] = resp.status
            box["raw"] = raw
        except Exception as e:  # pylint: disable=broad-exception-caught
            box["error"] = e

    worker = threading.Thread(target=work, daemon=True)
    worker.start()
    worker.join(timeout)
    if worker.is_alive():
        try:
            conn.close()
        except Exception:  # pylint: disable=broad-exception-caught
            pass
        raise TransportError("no answer within %ds" % timeout)
    conn.close()
    if "error" in box:
        raise TransportError("%s: %s" % (type(box["error"]).__name__, box["error"]))
    if box["status"] != 200:
        raise TransportError(
            "HTTP %s: %s" % (box["status"], box["raw"][:200].decode("utf-8", "replace"))
        )
    if len(box["raw"]) > MAX_RESPONSE:
        raise TransportError("the answer is larger than %d bytes" % MAX_RESPONSE)
    try:
        out = json.loads(box["raw"])
    except ValueError as e:
        raise TransportError("the answer is not JSON: %s" % e) from e
    if not isinstance(out, dict) or not isinstance(out.get("message"), dict):
        raise TransportError("the answer has no message")
    return out
