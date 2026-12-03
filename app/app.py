"""TechStream demo web server with injectable fault modes.

Fault modes live in process memory, so restarting the service clears them.
"""

import hmac
import json
import logging
import multiprocessing
import os
import random
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

PORT = int(os.environ.get("PORT", "8080"))
CHAOS_TOKEN = os.environ.get("CHAOS_TOKEN", "")

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("app")

state = {"error_rate": 0.0, "cpu_workers": []}


def should_fail(error_rate, roll):
    return roll < error_rate


def burn_cpu(seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        pass


def start_cpu_burn(seconds):
    if any(w.is_alive() for w in state["cpu_workers"]):
        return
    workers = [
        multiprocessing.Process(target=burn_cpu, args=(seconds,), daemon=True)
        for _ in range(os.cpu_count() or 1)
    ]
    for w in workers:
        w.start()
    state["cpu_workers"] = workers


def reset_faults():
    state["error_rate"] = 0.0
    for w in state["cpu_workers"]:
        w.terminate()
    state["cpu_workers"] = []


class Handler(BaseHTTPRequestHandler):
    server_version = "TechStream/1.0"

    def _send(self, status, body):
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def _authorized(self):
        token = self.headers.get("X-Chaos-Token", "")
        return bool(CHAOS_TOKEN) and hmac.compare_digest(token, CHAOS_TOKEN)

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/health":
            return self._send(200, {"status": "ok"})
        if path == "/":
            if should_fail(state["error_rate"], random.random()):
                return self._send(500, {"error": "internal server error"})
            time.sleep(random.uniform(0.01, 0.05))
            return self._send(200, {"service": "techstream", "status": "ok"})
        return self._send(404, {"error": "not found"})

    def do_POST(self):
        url = urlparse(self.path)
        if not url.path.startswith("/chaos/"):
            return self._send(404, {"error": "not found"})
        if not self._authorized():
            return self._send(403, {"error": "forbidden"})

        params = parse_qs(url.query)
        try:
            if url.path == "/chaos/errors":
                rate = float(params.get("rate", ["0.5"])[0])
                if not 0.0 <= rate <= 1.0:
                    raise ValueError("rate must be between 0 and 1")
                state["error_rate"] = rate
            elif url.path == "/chaos/cpu":
                seconds = int(params.get("seconds", ["300"])[0])
                if not 1 <= seconds <= 1800:
                    raise ValueError("seconds must be between 1 and 1800")
                start_cpu_burn(seconds)
            elif url.path == "/chaos/reset":
                reset_faults()
            else:
                return self._send(404, {"error": "not found"})
        except ValueError as exc:
            return self._send(400, {"error": str(exc)})

        log.warning("fault mode changed: %s error_rate=%s", url.path, state["error_rate"])
        return self._send(200, {"error_rate": state["error_rate"], "cpu_burn": bool(state["cpu_workers"])})

    def log_message(self, fmt, *args):
        log.info("%s %s", self.address_string(), fmt % args)


def self_test():
    assert not should_fail(0.0, 0.0)
    assert should_fail(0.5, 0.49)
    assert not should_fail(0.5, 0.5)
    assert should_fail(1.0, 0.999)
    print("self-test ok")


if __name__ == "__main__":
    if "--self-test" in sys.argv:
        self_test()
    else:
        log.info("listening on :%d", PORT)
        ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
