import json
import os
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

import main


class ServiceTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), main.Handler)
        cls.base = f"http://127.0.0.1:{cls.server.server_address[1]}"
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def call(self, path, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        req = urllib.request.Request(self.base + path, data=data, method="POST" if data else "GET")
        try:
            with urllib.request.urlopen(req) as resp:
                return resp.status, json.loads(resp.read())
        except urllib.error.HTTPError as err:
            return err.code, json.loads(err.read())

    def test_health(self):
        self.assertEqual(self.call("/healthz"), (200, {"status": "ok"}))

    def test_ready_follows_api_key(self):
        os.environ.pop("API_KEY", None)
        self.assertEqual(self.call("/readyz")[0], 503)
        os.environ["API_KEY"] = "test"
        try:
            self.assertEqual(self.call("/readyz"), (200, {"ready": True}))
        finally:
            os.environ.pop("API_KEY")

    def test_generate(self):
        status, body = self.call("/v1/generate", {"prompt": "hello"})
        self.assertEqual(status, 200)
        self.assertEqual(body["output"], "echo: hello")

    def test_generate_rejects_bad_input(self):
        self.assertEqual(self.call("/v1/generate", {"text": "x"})[0], 400)
        self.assertEqual(self.call("/v1/generate", {"prompt": ""})[0], 400)
        self.assertEqual(self.call("/v1/generate", {"prompt": "x" * (main.MAX_PROMPT_CHARS + 1)})[0], 400)

    def test_unknown_path(self):
        self.assertEqual(self.call("/nope")[0], 404)


if __name__ == "__main__":
    unittest.main()
