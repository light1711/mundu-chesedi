#!/usr/bin/env bash
set -uo pipefail
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
: > candidates.txt; : > live_new.txt; : > tags.ndjson

# 1. Include existing pool hosts and optional seeds.txt so their models/scores refresh
jq -r 'keys[]' pool.json 2>/dev/null >> candidates.txt || true
[ -f seeds.txt ] && grep -E '^[a-zA-Z0-9.:/-]+' seeds.txt >> candidates.txt || true

# 2. Query LeakIX JSON API if LEAKIX_KEY secret is configured
if [ -n "${LEAKIX_KEY:-}" ]; then
  for p in $(seq 0 6); do
    curl -sS --retry 2 -m 25 -A "$UA" \
      -H "api-key: $LEAKIX_KEY" \
      -H "Accept: application/json" \
      "https://leakix.net/search?scope=leak&q=%2Bplugin%3AOllamaPlugin&page=$p" \
      | jq -r '.[]? | if (.host != null and .host != "") then .host elif (.ip != null and .port != null) then "\(.ip):\(.port)" else empty end' >> candidates.txt || true
    sleep 1
  done
fi

# 3. Query Shodan API if SHODAN_KEY secret is configured
if [ -n "${SHODAN_KEY:-}" ]; then
  curl -sS --retry 2 -m 25 \
    "https://api.shodan.io/shodan/host/search?key=$SHODAN_KEY&query=Ollama" \
    | jq -r '.matches[]? | "\(.ip_str):\(.port)"' >> candidates.txt || true
fi

sort -u candidates.txt -o candidates.txt
echo "candidates: $(wc -l < candidates.txt)"
[ -s candidates.txt ] || { echo "FAIL: no candidates available"; exit 1; }

n=0
while read -r h; do
  [ -z "$h" ] && continue
  n=$((n+1)); [ "$n" -gt 400 ] && break
  if [[ "$h" == http://* || "$h" == https://* ]]; then
    targets="$h"
  else
    targets="https://$h http://$h"
  fi
  for url in $targets; do
    r=$(curl -sS -m 10 -A "$UA" -o tags.tmp -w '%{http_code} %{time_starttransfer}' "$url/api/tags" 2>/dev/null || true)
    code=${r%% *}; ttfb=${r##* }
    if [ "$code" = 200 ] && jq -e '.models|length>0' tags.tmp >/dev/null 2>&1; then
      echo "$url $ttfb" >> live_new.txt
      jq -c --arg h "$url" '{host:$h, models:.models}' tags.tmp >> tags.ndjson
      break
    fi
  done
  sleep 0.4
done < candidates.txt

echo "live: $(wc -l < live_new.txt)"
[ -s live_new.txt ] || { echo "FAIL: no host answered"; exit 1; }
