#!/usr/bin/env python3
# spec/ai/integration/mock_ollama.py
# Minimal HTTP server that mimics Ollama /api/chat.
# Reads canned response from MOCK_RESPONSE env var (JSON string).
# Usage: MOCK_RESPONSE='{"type":"answer","text":"hello"}' python3 mock_ollama.py [port]

import json
import os
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 11434
RESPONSE = os.environ.get("MOCK_RESPONSE", '{"type":"answer","text":"mock response"}')

class OllamaHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass  # silence access log

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        self.rfile.read(length)  # consume body
        body = json.dumps({
            "model": "mock",
            "message": {"role": "assistant", "content": RESPONSE},
            "done": True,
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

if __name__ == "__main__":
    server = HTTPServer(("127.0.0.1", PORT), OllamaHandler)
    print(f"Mock Ollama listening on 127.0.0.1:{PORT}", flush=True)
    server.serve_forever()
