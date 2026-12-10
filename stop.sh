#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PIDS_FILE="$ROOT/data/syspet.pids"
if [[ ! -f "$PIDS_FILE" ]]; then
  echo 'No SysPet PID file found. If started in another terminal, press Ctrl+C there.'
  exit 0
fi
while read -r pid; do
  [[ "$pid" =~ ^[0-9]+$ ]] || continue
  kill "$pid" 2>/dev/null || true
done < "$PIDS_FILE"
rm -f "$PIDS_FILE"
echo 'Stop signal sent to SysPet services.'
