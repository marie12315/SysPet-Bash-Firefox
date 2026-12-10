#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/common.sh"
guard_once() {
  local warning="" status=OK file hash current="$DATA/integrity.current" baseline="$DATA/integrity.sha256"
  : > "$current"
  while IFS= read -r -d '' file; do
    hash="$(sha256sum "$file" 2>/dev/null | awk '{print $1}')"
    [[ -n "$hash" ]] && printf '%s  %s\n' "$hash" "${file#$ROOT/}" >> "$current"
  done < <(find "$ROOT" -type f -name '*.sh' -not -path '*/.git/*' -print0)
  if [[ ! -f "$baseline" ]]; then cp "$current" "$baseline"
  elif ! diff -q "$baseline" "$current" >/dev/null 2>&1; then
    warning="Project shell-script integrity changed since the baseline."
    cp "$current" "$baseline"
  fi

  local ports old_ports
  ports="$(ss -lntu 2>/dev/null | awk 'NR>1 && $5 !~ /:8765$/ {print $5}' | sort -u || true)"
  if [[ ! -f "$DATA/listening_ports.baseline" ]]; then
    printf '%s\n' "$ports" > "$DATA/listening_ports.baseline"
  else
    old_ports="$(cat "$DATA/listening_ports.baseline" 2>/dev/null || true)"
    if [[ "$ports" != "$old_ports" && -z "$warning" ]]; then
      warning="Listening network ports changed."
      printf '%s\n' "$ports" > "$DATA/listening_ports.baseline"
    fi
  fi

  local authlog=""
  for file in /var/log/auth.log /var/log/secure; do [[ -r "$file" ]] && { authlog="$file"; break; }; done
  if [[ -n "$authlog" ]] && tail -n 150 "$authlog" 2>/dev/null | grep -qiE 'failed password|authentication failure'; then
    [[ -n "$warning" ]] || warning="Failed login activity found in readable authentication log."
  fi
  local hot
  hot="$(ps -eo pcpu,comm --no-headers 2>/dev/null | awk '$1+0>=98{print $2 " (" $1 "%)"; exit}')"
  [[ -z "$hot" || -n "$warning" ]] || warning="A process is using at least 98% CPU: $hot"

  if [[ -n "$warning" ]]; then
    status=WARNING
    append_alert "WARNING: $warning" "$warning"
  fi
  {
    printf 'status=%s\nlast_check=%s\nmessage=%s\n' "$status" "$(date '+%F %T')" "${warning:-No new security warning.}"
  } | write_atomic "$DATA/guard.env"
}
if [[ "${1:-}" == --once ]]; then guard_once; exit 0; fi
while true; do guard_once || log_event ERROR "Guard Dog failed"; sleep 15; done
