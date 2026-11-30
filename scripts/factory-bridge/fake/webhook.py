#!/usr/bin/env python3
"""Fake notification webhook for scripts/factory-bridge/bridge_test.sh.

usage: webhook.py <root dir> <port file>
One server for a whole test run. A POST to /<name> is a message for the test whose state folder is
<root>/<name>:
  fail        if present, the answer is 500
  sent.jsonl  one JSON object per accepted message ({content, ctype}), only when the answer is 2xx
  calls.log   one line per request, accepted or not
"""
import http.server
import json
import os
import sys

root, port_file = sys.argv[1], sys.argv[2]


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        d = os.path.join(root, self.path.strip("/"))
        n = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(n)
        with open(os.path.join(d, "calls.log"), "a") as f:
            f.write("POST\n")
        if os.path.exists(os.path.join(d, "fail")):
            self.send_response(500)
            self.end_headers()
            return
        try:
            content = json.loads(raw.decode("utf-8"))["content"]
        except Exception:
            self.send_response(400)
            self.end_headers()
            return
        with open(os.path.join(d, "sent.jsonl"), "a") as f:
            f.write(json.dumps({"content": content, "ctype": self.headers.get("Content-Type", "")}, ensure_ascii=False) + "\n")
        self.send_response(204)
        self.end_headers()

    def log_message(self, *a):
        pass


s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
with open(port_file, "w") as f:
    f.write(str(s.server_address[1]))
s.serve_forever()
