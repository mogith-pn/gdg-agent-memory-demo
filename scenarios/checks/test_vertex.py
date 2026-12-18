
"""Check Vertex AI access: Gemini LLM + embedding model.
Usage: python check_vertex.py <project-id> [--model gemini-3.8-flash] [--location global]
"""
import argparse, json, shutil, subprocess, sys, urllib.error, urllib.request

import os

def token():
    gcloud = (
        shutil.which("gcloud")
        or shutil.which("gcloud.cmd")
        or r"C:\Users\mogit\AppData\Local\Google\Cloud SDK\google-cloud-sdk\bin\gcloud.cmd"
    )
    if not gcloud or not os.path.exists(gcloud):
        sys.exit("gcloud not found on PATH")
    out = subprocess.run([gcloud, "auth", "print-access-token"], capture_output=True, text=True, check=True)
    return out.stdout.strip()

def call(url, body, tok):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST",
                                 headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")[:800]


def host(loc):
    return "aiplatform.googleapis.com" if loc == "global" else f"{loc}-aiplatform.googleapis.com"


p = argparse.ArgumentParser()
p.add_argument("project")
p.add_argument("--model", default="gemini-3.8-flash")
p.add_argument("--location", default="global")
p.add_argument("--embed-location", default="us-central1")
a = p.parse_args()
tok = token()

# 1. LLM
code, resp = call(f"https://{host(a.location)}/v1/projects/{a.project}/locations/{a.location}"
                  f"/publishers/google/models/{a.model}:generateContent",
                  {"contents": [{"role": "user", "parts": [{"text": "Reply with exactly: hello GDG"}]}]}, tok)
if code == 200:
    print(f"LLM   OK   {a.model} @ {a.location}: {resp['candidates'][0]['content']['parts'][0]['text'].strip()}")
else:
    print(f"LLM   FAIL {a.model} @ {a.location}: HTTP {code}\n      {resp}")

# 2. Embeddings
code, resp = call(f"https://{host(a.embed_location)}/v1/projects/{a.project}/locations/{a.embed_location}"
                  "/publishers/google/models/gemini-embedding-001:predict",
                  {"instances": [{"content": "IST is UTC+5:30"}], "parameters": {"outputDimensionality": 768}}, tok)
if code == 200:
    print(f"EMBED OK   gemini-embedding-001 @ {a.embed_location}: "
          f"{len(resp['predictions'][0]['embeddings']['values'])} dims")
else:
    print(f"EMBED FAIL gemini-embedding-001 @ {a.embed_location}: HTTP {code}\n      {resp}")
