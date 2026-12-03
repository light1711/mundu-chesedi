#!/usr/bin/env bash
set -uo pipefail
UA='Mozilla/5.0 (compatible; pool-harvester/1.0)'
: > candidates.txt; : > live_new.txt

for p in $(seq 0 15); do
  curl -sS -m 25 -A "$UA" \
    "https://leakix.net/search?scope=leak&q=%2Bplugin%3AOllamaPlugin&page=$p" \
    | grep -oE 'leakix\.net/domain/[a-zA-Z0-9._-]+' | sed 's#.*/domain/##'
  sleep 1
done | sort -u > candidates.txt

cut -d/ -f1 pool.json >/dev/null 2>&1 || true
n=0
while read -r h; do
  n=$((n+1)); [ "$n" -gt 400 ] && break
  for s in https http; do
    r=$(curl -sS -m 8 -A "$UA" -o tags.tmp -w '%{http_code} %{time_starttransfer}' "$s://$h/api/tags" 2>/dev/null)
    code=${r%% *}; ttfb=${r##* }
    if [ "$code" = 200 ] && jq -e '.models|length>0' tags.tmp >/dev/null 2>&1; then
      echo "$s://$h $ttfb" >> live_new.txt
      break
    fi
  done
  sleep 0.4
done < candidates.txt
wc -l live_new.txt
