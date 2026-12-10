#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
while true; do
  bash "$ROOT/face/render_dashboard.sh" || printf '[%s] dashboard render failed\n' "$(date '+%F %T')" >> "$ROOT/logs/syspet.log"
  sleep "${SYSPET_DASHBOARD_SECONDS:-2}"
done
