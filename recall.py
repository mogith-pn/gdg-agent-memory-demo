"""Recall from the existing memory bank (via the proxy on localhost:8080)."""
import json
import sys
import urllib.request

BASE = "http://localhost:8080"
BANK = "gdg-demo"
query = " ".join(sys.argv[1:]) or "How should I convert times to IST?"

req = urllib.request.Request(
    f"{BASE}/v1/default/banks/{BANK}/memories/recall",
    data=json.dumps({"query": query}).encode(),
    method="POST",
    headers={"Content-Type": "application/json"},
)
with urllib.request.urlopen(req, timeout=60) as r:
    results = json.loads(r.read()).get("results", [])

print(f"Query: {query}\n{len(results)} memories:")
for m in results:
    s = m.get("scores") or {}
    print(f"- final={s.get('final')} semantic={s.get('semantic')} | {m['text'][:90]}")


