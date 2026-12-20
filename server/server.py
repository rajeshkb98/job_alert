"""Serves your Job Fetcher's jobs.json to the phone app.
Usage:  python server.py "C:\path\to\jobs.json"
Then in the app Settings enter:  http://<PC-IP>:8000/jobs
(Find PC-IP with `ipconfig`; phone and PC must be on the same Wi-Fi.)"""
import sys, json
from http.server import BaseHTTPRequestHandler, HTTPServer

PATH = sys.argv[1] if len(sys.argv) > 1 else "jobs.json"

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?")[0] != "/jobs":
            self.send_response(404); self.end_headers(); return
        try:
            with open(PATH, "rb") as f:
                body = f.read()
            json.loads(body)
            self.send_response(200)
        except Exception as e:
            body = json.dumps({"error": str(e)}).encode()
            self.send_response(500)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

print(f"Serving {PATH} on http://0.0.0.0:8000/jobs")
HTTPServer(("0.0.0.0", 8000), H).serve_forever()
