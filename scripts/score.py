import json, os, time

POOL, UA = 'pool.json', 'Mozilla/5.0 (compatible; pool-harvester/1.0)'
pool = json.load(open(POOL)) if os.path.exists(POOL) else {}
now = time.time()

for line in open('live_new.txt'):
    host, ttfb = line.split(); ttfb = float(ttfb)
    e = pool.setdefault(host, {"first_seen": now, "streak": 0, "fails": 0})
    e.update(last_ok=now, fails=0, ttfb=ttfb, streak=e.get("streak", 0) + 1)

for host, e in list(pool.items()):
    if e.get("last_ok", 0) < now - 86400 and e.get("fails", 0) >= 2:
        del pool[host]; continue
    b = c = 0.0
    for m in e.get("models", []):
        n = m.get("name", "").lower(); gb = m.get("size", 0) / 1e9
        caps = m.get("capabilities") or []
        ctx = (m.get("details") or {}).get("context_length") or 0
        if gb >= 25: b += 45; c += 12
        elif gb >= 12: b += 30; c += 8
        elif gb >= 6: b += 15; c += 5
        elif gb >= 3: b += 6; c += 8
        else: b += 2; c += 6
        if "vision" in caps: b += 15; c += 10
        if "tools" in caps: b += 10; c += 6
        if ctx >= 100000: b += 10
        if any(k in n for k in ("abliterated", "uncensored", "heretic")): b += 8
        if "cloud" in n: b -= 5
        b += min(gb / 4, 8)
    st = min(e.get("streak", 0), 10)
    ttfb = e.get("ttfb", 3)
    e["score_batch"] = round(b + st * 3 - ttfb, 2)
    e["score_chat"] = round(c + st * 3 - ttfb * 8, 2)

json.dump(pool, open(POOL, 'w'), indent=1)
