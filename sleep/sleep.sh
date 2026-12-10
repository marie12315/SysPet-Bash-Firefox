#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/common.sh"
sleep_once() {
  local cpu load now since=0 sleeping=false
  cpu="$(read_value "$DATA/current.env" cpu 100 | tr -d '%')"
  load="$(read_value "$DATA/current.env" load 99)"
  now="$(date +%s)"
  [[ -r "$DATA/quiet_since" ]] && read -r since < "$DATA/quiet_since" || true
  [[ "$since" =~ ^[0-9]+$ ]] || since=0
  if is_number "$cpu" && is_number "$load" && awk -v c="$cpu" -v l="$load" 'BEGIN{exit !(c<10 && l<0.5)}'; then
    (( since == 0 )) && since="$now"
  else since=0; fi
  if (( since > 0 && now-since >= 180 )); then sleeping=true; fi
  printf '%s\n' "$since" > "$DATA/quiet_since"
  {
    printf 'sleeping=%s\nquiet_seconds=%s\nupdated=%s\n' "$sleeping" "$((since==0?0:now-since))" "$(date '+%F %T')"
  } | write_atomic "$DATA/sleep.env"
}
if [[ "${1:-}" == --once ]]; then sleep_once; exit 0; fi
while true; do sleep_once || log_event ERROR "Sleep detector failed"; sleep 5; done
