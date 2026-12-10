#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/common.sh"
brain_once() {
  local stats avg max count trend first last mood=happy reason
  stats="$(awk -F, 'NR>1 && $3 ~ /^[0-9]+([.][0-9]+)?$/ {x=$3+0; sum+=x; if(n==0||x>max)max=x; if(n==0)first=x; last=x; n++} END{if(n)printf "%.1f %.1f %d %.1f %.1f %.1f",sum/n,max,n,last-first,first,last; else print "0 0 0 0 0 0"}' "$DATA/history.csv" 2>/dev/null || echo '0 0 0 0 0 0')"
  read -r avg max count trend first last <<< "$stats"
  reason="Recent CPU activity is stable."
  if (( count < 5 )); then reason="Waiting for at least five valid sensor samples."
  elif awk -v a="$avg" -v m="$max" -v t="$trend" 'BEGIN{exit !(a>=65 || m>=90 || t>=25)}'; then
    mood=worried; reason="Recent CPU average, peak, or upward trend indicates possible high load in the next 30 minutes."
  fi
  {
    printf 'mood=%s\nreason=%s\nhorizon_minutes=30\nsamples=%s\naverage_cpu=%s\nmax_cpu=%s\ntrend_cpu=%s\nupdated=%s\n' "$mood" "$reason" "$count" "$avg" "$max" "$trend" "$(date '+%F %T')"
  } | write_atomic "$DATA/prediction.env"
}
if [[ "${1:-}" == --once ]]; then brain_once; exit 0; fi
while true; do brain_once || log_event ERROR "Brain failed"; sleep 10; done
