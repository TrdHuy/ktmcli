"""Check the signing client against a local stand-in for the service."""
from email import message_from_bytes
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import io
import tempfile
import threading
import unittest
from unittest.mock import patch
import zipfile

import signing


def package(text="game"):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w") as archive:
        # A fixed date: two calls must give the same bytes even when the clock ticks between them.
        archive.writestr(zipfile.ZipInfo("assets/main", (2026, 1, 1, 0, 0, 0)), text)
    return data.getvalue()


class SigningTests(unittest.TestCase):
    def setUp(self):
        self.replies, self.seen = [], []
        test = self

        class Service(BaseHTTPRequestHandler):
            def do_POST(self):
                body = self.rfile.read(int(self.headers["Content-Length"]))
                head = f"Content-Type: {self.headers['Content-Type']}\r\n\r\n".encode()
                parts = {part.get_param("name", header="content-disposition"): part.get_payload(decode=True)
                         for part in message_from_bytes(head + body).get_payload()}
                test.seen.append((self.path, self.headers["X-Synclab-Api-Key"], parts))
                status, reply = test.replies.pop(0)
                self.send_response(status)
                self.send_header("Location", "/elsewhere")
                self.send_header("Content-Length", str(len(reply)))
                self.end_headers()
                self.wfile.write(reply)

            def log_message(self, *args):
                pass

        server = HTTPServer(("127.0.0.1", 0), Service)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        # The client only accepts https. Send those requests to the plain local server.
        local = f"http://127.0.0.1:{server.server_port}"
        build = signing.urllib.request.Request
        patcher = patch.object(signing.urllib.request, "Request",
                               lambda url, *args: build(url.replace("https://sign.invalid", local), *args))
        patcher.start()
        self.addCleanup(patcher.stop)
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.source, self.target = Path(folder.name, "built.apk"), Path(folder.name, "signed.apk")
        self.source.write_bytes(package())

    def sign(self, url="https://sign.invalid"):
        signing.sign(self.source, self.target, url, "prod", {"version": "1.0"}, "the-key", wait=0)

    def test_sends_the_package_and_retries_outages(self):
        self.replies = [(503, b""), (200, package())]
        self.sign()
        path, key, parts = self.seen[1]
        self.assertEqual((path, key), ("/v1/sign/android/apk", "the-key"))
        self.assertEqual(parts, {"profile": b"prod", "metadata": b'{"version": "1.0"}', "apk": package()})
        self.assertEqual(self.target.read_bytes(), package())

    def test_sends_a_bundle_to_its_own_endpoint(self):
        self.source = self.source.with_suffix(".aab")
        self.source.write_bytes(package())
        self.replies = [(200, package())]
        self.sign()
        path, _, parts = self.seen[0]
        self.assertEqual((path, parts["aab"]), ("/v1/sign/android/aab", package()))

    def test_stops_on_refusal_redirect_or_endless_outage(self):
        for status, calls in ((401, 1), (307, 1), (500, signing.ATTEMPTS)):
            self.seen.clear()
            self.replies = [(status, b"")] * calls
            with self.assertRaisesRegex(ValueError, f"HTTP {status}"):
                self.sign()
            self.assertEqual(len(self.seen), calls)

    def test_rejects_another_package_and_plain_http(self):
        self.replies = [(200, package("other"))]
        with self.assertRaisesRegex(ValueError, "does not match"):
            self.sign()
        with self.assertRaisesRegex(ValueError, "https"):
            self.sign("http://sign.invalid")

    def test_missing_key(self):
        with patch.dict(signing.os.environ, {}, clear=True), self.assertRaisesRegex(ValueError, "missing"):
            signing.api_key("prod")


if __name__ == "__main__":
    unittest.main()
