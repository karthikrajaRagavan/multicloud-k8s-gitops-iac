"""A stand-in AI service, so the pipeline builds and deploys a real image.

It has the shape a model-serving service needs on Kubernetes: a liveness endpoint, a readiness
endpoint that reports whether configuration is loaded, one JSON API, structured logs and a clean
shutdown on SIGTERM. It does not call a model; replace `generate` with your client code.

Standard library only, so the image stays small and has nothing to patch but Python itself.
"""

import json
import logging
import os
import signal
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8080"))
MODEL_NAME = os.environ.get("MODEL_NAME", "example-model")
MAX_PROMPT_CHARS = int(os.environ.get("MAX_PROMPT_CHARS", "4000"))
VERSION = os.environ.get("APP_VERSION", "dev")

logging.basicConfig(stream=sys.stdout, level=logging.INFO, format="%(message)s")
log = logging.getLogger("ai-service")


def log_event(event, **fields):
    log.info(json.dumps({"event": event, **fields}))


def is_ready():
    # The API key arrives as an environment variable from a Secret that External Secrets syncs.
    # Until it is present, the pod reports not ready and receives no traffic.
    return bool(os.environ.get("API_KEY"))


def generate(prompt):
    return {"model": MODEL_NAME, "output": f"echo: {prompt}"}


class Handler(BaseHTTPRequestHandler):
    server_version = "ai-service"

    def _send(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/healthz":
            self._send(200, {"status": "ok"})
        elif self.path == "/readyz":
            ready = is_ready()
            self._send(200 if ready else 503, {"ready": ready})
        elif self.path == "/version":
            self._send(200, {"version": VERSION, "model": MODEL_NAME})
        else:
            self._send(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/v1/generate":
            self._send(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length) or b"{}")
            prompt = body["prompt"]
        except (ValueError, KeyError, TypeError):
            self._send(400, {"error": "send JSON with a 'prompt' field"})
            return
        if not isinstance(prompt, str) or not prompt or len(prompt) > MAX_PROMPT_CHARS:
            self._send(400, {"error": f"prompt must be 1-{MAX_PROMPT_CHARS} characters"})
            return
        self._send(200, generate(prompt))
        log_event("generate", prompt_chars=len(prompt), model=MODEL_NAME)

    def log_message(self, fmt, *args):
        # Probe traffic would drown the logs; log only API calls (see do_POST).
        pass


def main():
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)

    def stop(signum, _frame):
        log_event("shutdown", signal=signum)
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    log_event("start", port=PORT, version=VERSION, model=MODEL_NAME)
    server.serve_forever()
    server.server_close()


if __name__ == "__main__":
    main()
