#!/usr/bin/env bash
# Shared helpers. All application logic is Bash + standard Linux command-line tools.
set -o pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DATA="$ROOT/data"
LOGS="$ROOT/logs"
mkdir -p "$DATA" "$LOGS"

log_event() {
  printf '[%s] [%s] %s\n' "$(date '+%F %T')" "${1:-INFO}" "${2:-}" >> "$LOGS/syspet.log"
}
read_value() {
  local file="$1" key="$2" fallback="${3:-N/A}" value=""
  if [[ -r "$file" ]]; then
    value="$(awk -F= -v k="$key" '$1==k {sub(/^[^=]*=/, ""); print; exit}' "$file" 2>/dev/null)"
  fi
  printf '%s' "${value:-$fallback}"
}
write_atomic() {
  local target="$1" tmp="${1}.tmp.$$"
  cat > "$tmp"
  mv -f -- "$tmp" "$target"
}
is_number() { [[ "${1:-}" =~ ^[0-9]+([.][0-9]+)?$ ]]; }
trim() { sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }
append_alert() {
  local message="$1" key="$2" last_key=""
  [[ -f "$DATA/alerts.log" ]] && last_key="$(tail -n 1 "$DATA/alerts.log" | sed 's/^[^]]*] //')"
  if [[ "$last_key" != "$key" ]]; then
    printf '[%s] %s\n' "$(date '+%F %T')" "$message" >> "$DATA/alerts.log"
  fi
  # Keep recent alerts bounded.
  if [[ -f "$DATA/alerts.log" ]] && (( $(wc -l < "$DATA/alerts.log") > 500 )); then
    tail -n 500 "$DATA/alerts.log" > "$DATA/alerts.log.tmp" && mv "$DATA/alerts.log.tmp" "$DATA/alerts.log"
  fi
}
read_first_number() {
  local f
  for f in "$@"; do
    [[ -r "$f" ]] || continue
    local v
    v="$(cat "$f" 2>/dev/null || true)"
    if is_number "$v"; then printf '%s' "$v"; return 0; fi
  done
  return 1
}
