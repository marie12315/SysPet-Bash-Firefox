#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
source "$ROOT/lib/common.sh"
MODE=normal
case "${1:-}" in
  --once) MODE=once;;
  --no-browser) MODE=no-browser;;
  --help|-h)
    echo 'Usage: ./run.sh [--once|--no-browser]'
    echo 'Default: start all Bash modules, serve the Firefox dashboard, and open Firefox.'
    exit 0;;
  "") ;;
  *) echo 'Unknown option. Use ./run.sh --help'; exit 2;;
esac
[[ "$(uname -s)" == Linux ]] || { echo 'SysPet requires Ubuntu/Linux.'; exit 1; }
for cmd in awk sed grep ps df sha256sum find date sleep tail head wc sort diff ss busybox; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Missing command: $cmd. Run ./install.sh"; exit 1; }
done
busybox --list | grep -qx httpd || { echo 'This BusyBox build has no httpd applet. Run ./install.sh'; exit 1; }
[[ -r /proc/stat && -r /proc/meminfo ]] || { echo 'Linux /proc metrics are unavailable.'; exit 1; }
mkdir -p data logs web
[[ -s data/history.csv ]] || printf 'epoch,timestamp,cpu,ram,disk_free,load,processes,temperature,gpu_vendor,gpu_util\n' > data/history.csv
touch data/alerts.log

if [[ "$MODE" == once ]]; then
  bash collector/collector.sh --once
  bash brain/brain.sh --once
  bash sleep/sleep.sh --once
  bash guard/guard.sh --once
  bash face/render_dashboard.sh
  echo 'One sample generated. Dashboard file: web/index.html'
  exit 0
fi

if ss -ltn 2>/dev/null | grep -qE '127\.0\.0\.1:8765|0\.0\.0\.0:8765|\[::\]:8765'; then
  echo 'Port 8765 is already in use. Stop the other service or change the port in run.sh.'
  exit 1
fi

PIDS=()
cleanup() {
  trap - EXIT INT TERM
  printf '\nStopping SysPet services...\n'
  for pid in "${PIDS[@]:-}"; do kill "$pid" 2>/dev/null || true; done
  for pid in "${PIDS[@]:-}"; do wait "$pid" 2>/dev/null || true; done
  rm -f "$DATA/syspet.pids"
  echo 'SysPet stopped. History and alerts are preserved in data/.'
}
trap cleanup EXIT
trap 'exit 0' INT TERM

[[ -f data/prediction.env ]] || printf 'mood=happy\nreason=Waiting for samples.\nhorizon_minutes=30\n' > data/prediction.env
[[ -f data/sleep.env ]] || printf 'sleeping=false\nquiet_seconds=0\n' > data/sleep.env
[[ -f data/guard.env ]] || printf 'status=OK\nlast_check=starting\nmessage=Guard starting\n' > data/guard.env

bash collector/collector.sh & PIDS+=("$!")
bash brain/brain.sh & PIDS+=("$!")
bash sleep/sleep.sh & PIDS+=("$!")
bash guard/guard.sh & PIDS+=("$!")
bash face/dashboard_loop.sh & PIDS+=("$!")
busybox httpd -f -p 127.0.0.1:8765 -h "$ROOT/web" & PIDS+=("$!")
printf '%s\n' "$$" "${PIDS[@]}" > "$DATA/syspet.pids"

# Wait briefly for the local server, then open the user's Firefox session.
for _ in {1..20}; do
  if ss -ltn 2>/dev/null | grep -q '127.0.0.1:8765'; then break; fi
  sleep 0.25
done
if ! ss -ltn 2>/dev/null | grep -q '127.0.0.1:8765'; then
  echo 'Local dashboard server did not start. Check BusyBox httpd and logs.'
  exit 1
fi
URL='http://127.0.0.1:8765'
echo "SysPet is running: $URL"
if [[ "$MODE" == normal ]]; then
  if command -v firefox >/dev/null 2>&1; then
    (firefox --new-window "$URL" >/dev/null 2>&1 &) || true
  else
    echo 'Firefox command not found. Open this URL manually after installing Firefox:' "$URL"
  fi
else
  echo 'Open Firefox and visit:' "$URL"
fi
printf 'Press Ctrl+C here to stop all SysPet services.\n'
while true; do
  for pid in "${PIDS[@]}"; do
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "A SysPet service stopped unexpectedly (PID $pid). Check logs/syspet.log."
    fi
  done
  sleep 3
done
