#!/usr/bin/env bash
set +e
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"
echo "=== SysPet GPU diagnostics ==="
echo "Kernel: $(uname -r)"
echo
echo "--- NVIDIA driver utility ---"
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi
  echo
  nvidia-smi --query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv
else echo "nvidia-smi not found; NVIDIA live telemetry is unavailable."; fi
echo
echo "--- DRM adapters and vendor IDs ---"
for d in /sys/class/drm/card[0-9]/device; do
  [[ -d "$d" ]] || continue
  printf '%s vendor=%s device=%s\n' "$d" "$(cat "$d/vendor" 2>/dev/null)" "$(cat "$d/device" 2>/dev/null)"
  for f in "$d"/gpu_busy_percent "$d"/mem_info_vram_used "$d"/mem_info_vram_total; do
    [[ -r "$f" ]] && printf '  %s=%s\n' "$(basename "$f")" "$(cat "$f" 2>/dev/null)"
  done
done
echo
echo "--- PCI display controllers ---"
if command -v lspci >/dev/null 2>&1; then lspci -nnk | grep -A3 -Ei 'VGA compatible|3D controller|Display controller'; else echo "lspci not installed (optional: sudo apt install pciutils)"; fi
echo
echo "--- Hardware temperature sensors ---"
found=0
for f in /sys/class/hwmon/hwmon*/temp*_input /sys/class/thermal/thermal_zone*/temp; do
  [[ -r "$f" ]] || continue
  found=1; awk -v f="$f" '{v=$1>1000?$1/1000:$1; printf "%s: %.1f C\n",f,v}' "$f"
done
(( found )) || echo "No readable temperature sensors exported by this system."
echo
echo "--- SysPet latest snapshot ---"
cat data/current.env 2>/dev/null || echo "No snapshot yet. Run ./run.sh first."
