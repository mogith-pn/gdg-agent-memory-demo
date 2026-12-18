"""Preload the demo memory bank with team knowledge (scenarios/preload/memories.jsonl).

Usage (with `make proxy` or `make local-up` running):
    python3 scenarios/preload/preload.py                 # BASE_URL=http://localhost:8080, BANK=gdg-demo
    BASE_URL=https://... TOKEN=$(gcloud auth print-identity-token) python3 scenarios/preload/preload.py
Undo: `make reset` (deletes the whole demo bank).
Stdlib only, so it runs anywhere.
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

BASE_URL = os.environ.get("BASE_URL", "http://localhost:8080").rstrip("/")
BANK = os.environ.get("BANK", "gdg-demo")
TOKEN = os.environ.get("TOKEN", "")
FILE = Path(__file__).with_name("memories.jsonl")


def post(path: str, body: dict, timeout: int = 300) -> dict:
    req = urllib.request.Request(
        f"{BASE_URL}{path}",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", **({"Authorization": f"Bearer {TOKEN}"} if TOKEN else {})},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read() or b"{}")
    except urllib.error.HTTPError as e:
        # Hindsight puts the real reason in the response body ({"detail": "..."}).
        body = e.read().decode(errors="replace")
        sys.exit(f"\nHTTP {e.code} from {path}\nServer said: {body[:2000]}\n"
                 "More detail: gcloud run services logs read hindsight --region <region> --limit 50")


def main() -> int:
    rows = [json.loads(line) for line in FILE.read_text().splitlines() if line.strip()]
    print(f"Preloading {len(rows)} memories into bank '{BANK}' at {BASE_URL}")
    for r in rows:
        item = {
            "content": r["content"],
            "context": r["context"],
            "timestamp": r["timestamp"],
            "document_id": r["id"],
            "tags": ["preload", f"kind:{r['kind']}", f"scenario:{r['scenario']}"],
        }
        t0 = time.time()
        post(f"/v1/default/banks/{BANK}/memories", {"items": [item]})
        print(f"  ok  {r['id']:<20} [{r['kind']}] {time.time() - t0:.1f}s")
    print("Done. Facts become searchable in ~20-45 s. Try: make recall Q=\"seat label conventions\"")
    return 0


if __name__ == "__main__":
    sys.exit(main())
