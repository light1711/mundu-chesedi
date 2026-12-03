#!/usr/bin/env bash
set -uo pipefail
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
: > candidates.txt; : > live_new.txt; : > tags.ndjson

for p in $(seq 0 6); do
  body=$(curl -sS --retry 3 --retry-delay 2 -m 30 -A "$UA" \
    -H 'Accept: text/html,application/xhtml+xml' \
    -w '\n__CODE__%{http_code}' \
    "https://leakix.net/search?scope=leak&q=%2Bplugin%3AOllamaPlugin&page=$p")
  code=${body##*__CODE__}
  echo "page $p -> HTTP $code, $(printf '%s' "$body" | wc -c) bytes"
  printf '%s' "$body" | grep -oE 'leakix\.net/domain/[a-zA-Z0-9._-]+' | sed 's#.*/domain/##' >> candidates.txt
  sleep 2
done

sort -u candidates.txt -o candidates.txt
echo "candidates: $(wc -l < candidates.txt)"
[ -s candidates.txt ] || { echo "FAIL: no candidates scraped"; exit 1; }

while read -r h; do
  for s in https http; do
    r=$(curl -sS -m 10 -A "$UA" -o tags.tmp -w '%{http_code} %{time_starttransfer}' "$s://$h/api/tags" 2>/dev/null)
    code=${r%% *}; ttfb=${r##* }
    if [ "$code" = 200 ] && jq -e '.models|length>0' tags.tmp >/dev/null 2>&1; then
      echo "$s://$h $ttfb" >> live_new.txt
      jq -c --arg h "$s://$h" '{host:$h, models:.models}' tags.tmp >> tags.ndjson
      break
    fi
  done
  sleep 0.4
done < candidates.txt

echo "live: $(wc -l < live_new.txt)"
[ -s live_new.txt ] || { echo "FAIL: no host answered"; exit 1; }
