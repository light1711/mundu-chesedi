#!/bin/sh
# Usage: sh use.sh <chat|batch> <prompt>
python3 - "$1" "$2" << 'EOF'
import json, os, sys, urllib.request

mode = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else "chat"
prompt = sys.argv[2] if len(sys.argv) > 2 else ""
if not prompt:
    sys.exit("Usage: sh use.sh <chat|batch> <prompt>")

pool_url = os.environ.get(
    "POOL_URL",
    "https://raw.githubusercontent.com/light1711/mundu-chesedi/main/pool.json"
)
rank_key = "score_batch" if mode == "batch" else "score_chat"
embed_terms = ("embed", "bge-", "minilm", "e5-", "arctic-embed")
ua = {"User-Agent": "Mozilla/5.0"}

print("Fetching pool...", file=sys.stderr, flush=True)
pool_req = urllib.request.Request(pool_url, headers=ua)
pool = json.loads(urllib.request.urlopen(pool_req, timeout=15).read().decode())
top_hosts = [
    k for k, _ in sorted(pool.items(), key=lambda kv: kv[1].get(rank_key, 0), reverse=True)[:4]
]

for host in top_hosts:
    try:
        tags_req = urllib.request.Request(host + "/api/tags", headers=ua)
        tags = json.loads(urllib.request.urlopen(tags_req, timeout=8).read().decode())
        models = [
            m for m in tags.get("models", [])
            if not any(t in m.get("name", "").lower() for t in embed_terms)
            and m.get("size", 0) > 1_500_000_000
        ]
        if not models:
            continue
        models.sort(
            key=lambda m: (
                "vision" in (m.get("capabilities") or []),
                m.get("size", 0)
            ),
            reverse=True
        )
        chosen = models[0]["name"]
        print(f"Querying {host} ({chosen})...", file=sys.stderr, flush=True)
        body = {
            "model": chosen,
            "stream": False,
            "options": {"num_predict": 1500 if mode == "batch" else 600},
            "messages": [{"role": "user", "content": prompt}]
        }
        if mode == "chat":
            body["think"] = False
        req = urllib.request.Request(
            host + "/api/chat",
            data=json.dumps(body).encode(),
            headers={"Content-Type": "application/json", **ua}
        )
        res = json.loads(urllib.request.urlopen(req, timeout=120).read().decode())
        msg = res.get("message") or {}
        out = (msg.get("content") or msg.get("thinking") or "").strip()
        if out:
            print(out)
            sys.exit(0)
    except Exception as e:
        print(f"Skip {host}: {e}", file=sys.stderr, flush=True)
        continue

print("pool exhausted", file=sys.stderr)
sys.exit(1)
EOF
