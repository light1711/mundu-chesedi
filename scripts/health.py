import json, subprocess, time
pool = json.load(open('pool.json'))
for host, e in pool.items():
    try:
        r = subprocess.run(['curl','-sS','-m','8','-o','/dev/null','-w','%{http_code}',
                            host + '/api/tags'], capture_output=True, text=True, timeout=12)
        ok = r.stdout.strip() == '200'
    except Exception:
        ok = False
    if ok: e['last_ok'] = time.time(); e['fails'] = 0; e['streak'] = e.get('streak',0)+1
    else:  e['fails'] = e.get('fails',0) + 1
    time.sleep(0.3)
json.dump(pool, open('pool.json','w'), indent=1)
