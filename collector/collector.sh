#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/common.sh"

cpu_sample() {
  local u n s i iw irq sirq st total idle old_total old_idle dt di pct=0
  read -r _ u n s i iw irq sirq st _ < /proc/stat
  total=$((u+n+s+i+iw+irq+sirq+st)); idle=$((i+iw))
  if [[ -r "$DATA/cpu.previous" ]]; then
    read -r old_total old_idle < "$DATA/cpu.previous" || true
    if [[ "${old_total:-}" =~ ^[0-9]+$ ]] && (( total > old_total )); then
      dt=$((total-old_total)); di=$((idle-old_idle))
      (( di < 0 )) && di=0
      pct=$((100*(dt-di)/dt))
    fi
  fi
  printf '%s %s\n' "$total" "$idle" > "$DATA/cpu.previous"
  printf '%s' "$pct"
}
gpu_sample() {
  local name="Not detected" vendor="Unknown" util="N/A" temp="N/A" used="N/A" total="N/A" power="N/A" source="none"
  local line v dev card busy raw hwmon_file label
# NVIDIA: use official driver utility when available
  # Read NVIDIA telemetry shared from Windows host.
  local bridge="/mnt/hgfs/ossssssss/gpu.csv"
  if [[ -r "$bridge" ]]; then
    IFS=',' read -r name util temp used total power < "$bridge"
    name="$(printf '%s' "$name" | trim)"
    util="$(printf '%s' "$util" | trim)"
    temp="$(printf '%s' "$temp" | trim)"
    used="$(printf '%s' "$used" | trim)"
    total="$(printf '%s' "$total" | trim)"
    power="$(printf '%s' "$power" | trim)"
    util="$(printf "%s" "$util" | tr -d " %")%"
    temp="${temp}°C"
    used="${used}"
    total="${total}"
    source="windows-nvidia-smi"
    printf 'gpu_name=%s\ngpu_vendor=NVIDIA\ngpu_util=%s\ngpu_temperature=%s\ngpu_memory_used=%s\ngpu_memory_total=%s\ngpu_power=%s\ngpu_source=%s\n' "$name" "$util" "$temp" "$used" "$total" "$power" "$source"
    return
  fi 
 # NVIDIA: use official driver utility when available.
  if command -v nvidia-smi >/dev/null 2>&1; then
    line="$(nvidia-smi --query-gpu=name,utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1 || true)"
    if [[ -n "$line" ]]; then
      IFS=',' read -r name util temp used total <<< "$line"
      name="$(printf '%s' "$name" | trim)"
      util="$(printf '%s' "$util" | trim)"; temp="$(printf '%s' "$temp" | trim)"
      used="$(printf '%s' "$used" | trim)"; total="$(printf '%s' "$total" | trim)"
      [[ "$util" =~ ^[0-9]+([.][0-9]+)?$ ]] && util="${util//[[:space:]%]/}%" || util="N/A"
      [[ "$temp" =~ ^[0-9]+([.][0-9]+)?$ ]] && temp="${temp}°C" || temp="N/A"
      [[ "$used" =~ ^[0-9]+([.][0-9]+)?$ ]] && used="${used} MiB" || used="N/A"
      [[ "$total" =~ ^[0-9]+([.][0-9]+)?$ ]] && total="${total} MiB" || total="N/A"
      printf 'gpu_name=%s\ngpu_vendor=NVIDIA\ngpu_util=%s\ngpu_temperature=%s\ngpu_memory_used=%s\ngpu_memory_total=%s\ngpu_source=nvidia-smi\n' "$name" "$util" "$temp" "$used" "$total"
      return
    fi
  fi

  # AMD / Intel DRM sysfs. Identify vendor by PCI vendor ID; only claim AMD telemetry for AMD.
  local wanted_vendor
  # Prefer AMD over an integrated Intel adapter on hybrid-graphics laptops.
  for wanted_vendor in 0x1002 0x8086; do
   for dev in /sys/class/drm/card[0-9]/device; do
    [[ -d "$dev" ]] || continue
    v="$(cat "$dev/vendor" 2>/dev/null || true)"
    [[ "$v" == "$wanted_vendor" ]] || continue
    case "$v" in
      0x1002) vendor="AMD";;
      0x8086) vendor="Intel";;
    esac
    name="$vendor GPU"
    if [[ -r "$dev/product_name" ]]; then name="$(cat "$dev/product_name" 2>/dev/null || echo "$name")"; fi
    if [[ -r "$dev/gpu_busy_percent" ]]; then
      busy="$(cat "$dev/gpu_busy_percent" 2>/dev/null || true)"
      [[ "$busy" =~ ^[0-9]+$ ]] && util="${busy}%"
    fi
    # AMD VRAM counters are exposed on many amdgpu kernels.
    if [[ "$vendor" == AMD ]]; then
      raw="$(read_first_number "$dev/mem_info_vram_used" 2>/dev/null || true)"
      [[ "$raw" =~ ^[0-9]+$ ]] && used="$(awk -v x="$raw" 'BEGIN{printf "%.0f MiB",x/1048576}')"
      raw="$(read_first_number "$dev/mem_info_vram_total" 2>/dev/null || true)"
      [[ "$raw" =~ ^[0-9]+$ ]] && total="$(awk -v x="$raw" 'BEGIN{printf "%.0f MiB",x/1048576}')"
    fi
    # Find hwmon associated with this DRM device, if exported.
    for hwmon_file in "$dev"/hwmon/hwmon*/temp*_input; do
      [[ -r "$hwmon_file" ]] || continue
      raw="$(cat "$hwmon_file" 2>/dev/null || true)"
      if [[ "$raw" =~ ^[0-9]+$ ]] && (( raw > 0 )); then
        temp="$(awk -v x="$raw" 'BEGIN{printf "%.1f°C",x/1000}')"; break
      fi
    done
    source="drm-sysfs"
    break 2
  done

  done

  # PCI identification fallback: detection only, not live telemetry.
  if [[ "$name" == "Not detected" ]] && command -v lspci >/dev/null 2>&1; then
    line="$(lspci -nn 2>/dev/null | grep -iE 'VGA compatible controller|3D controller|Display controller' | head -n1 || true)"
    if [[ -n "$line" ]]; then
      name="${line#*: }"; source="lspci-detection-only"
      case "$line" in *NVIDIA*) vendor="NVIDIA";; *AMD*|*ATI*) vendor="AMD";; *Intel*) vendor="Intel";; esac
    fi
  fi
  printf 'gpu_name=%s\ngpu_vendor=%s\ngpu_util=%s\ngpu_temperature=%s\ngpu_memory_used=%s\ngpu_memory_total=%s\ngpu_source=%s\n' "$name" "$vendor" "$util" "$temp" "$used" "$total" "$source"
}

sample_once() {
  local cpu mem_total mem_avail ram ram_used ram_total disk_free disk_used load processes rx tx temp="N/A"
  cpu="$(cpu_sample)"
  mem_total="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)"
  mem_avail="$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)"
  ram=0
  [[ "$mem_total" =~ ^[0-9]+$ && "$mem_avail" =~ ^[0-9]+$ && "$mem_total" -gt 0 ]] && ram=$((100*(mem_total-mem_avail)/mem_total))
  ram_used="$(awk -v t="${mem_total:-0}" -v a="${mem_avail:-0}" 'BEGIN{printf "%.2f",(t-a)/1048576}')"
  ram_total="$(awk -v t="${mem_total:-0}" 'BEGIN{printf "%.2f",t/1048576}')"
  disk_free="$(df -P "$ROOT" | awk 'NR==2 {gsub(/%/,"",$5); print 100-$5}')"
  [[ "$disk_free" =~ ^[0-9]+$ ]] || disk_free=0
  disk_used=$((100-disk_free))
  load="$(awk '{print $1}' /proc/loadavg)"
  processes="$(ps -e --no-headers 2>/dev/null | wc -l | tr -d ' ')"
  rx="$(awk -F: 'NR>2 {gsub(/ /,"",$1); if($1!="lo"){split($2,a); s+=a[1]}} END{printf "%.0f",s}' /proc/net/dev)"
  tx="$(awk -F: 'NR>2 {gsub(/ /,"",$1); if($1!="lo"){split($2,a); s+=a[9]}} END{printf "%.0f",s}' /proc/net/dev)"

  local f raw
  for f in /sys/class/hwmon/hwmon*/temp*_input /sys/class/thermal/thermal_zone*/temp; do
    [[ -r "$f" ]] || continue
    raw="$(cat "$f" 2>/dev/null || true)"
    if [[ "$raw" =~ ^[0-9]+$ ]] && (( raw > 0 )); then
      temp="$(awk -v x="$raw" 'BEGIN{printf "%.1f",x>1000?x/1000:x}')"; break
    fi
  done

  local gpu_info
  gpu_info="$(gpu_sample)"
  local guard brain sleeping mood
  guard="$(read_value "$DATA/guard.env" status OK)"
  brain="$(read_value "$DATA/prediction.env" mood happy)"
  sleeping="$(read_value "$DATA/sleep.env" sleeping false)"
  mood=happy
  if [[ "$guard" == WARNING ]]; then mood=scared
  elif [[ "$temp" != N/A ]] && awk -v t="$temp" 'BEGIN{exit !(t>=80)}'; then mood=feverish
  elif (( disk_free < 10 )); then mood=hungry
  elif (( cpu >= 70 )) || awk -v l="$load" 'BEGIN{exit !(l>=2)}'; then mood=tired
  elif [[ "$brain" == worried ]]; then mood=worried
  elif [[ "$sleeping" == true ]]; then mood=sleeping
  fi
  {
    printf 'timestamp=%s\ncpu=%s%%\nram=%s%%\nram_used_gb=%s\nram_total_gb=%s\n' "$(date '+%F %T')" "$cpu" "$ram" "$ram_used" "$ram_total"
    printf 'disk_free=%s%%\ndisk_used=%s%%\nload=%s\nprocesses=%s\n' "$disk_free" "$disk_used" "$load" "$processes"
    printf 'network_rx_bytes=%s\nnetwork_tx_bytes=%s\ntemperature=%s\nmood=%s\n' "$rx" "$tx" "$temp" "$mood"
    printf '%s\n' "$gpu_info"
  } | write_atomic "$DATA/current.env"

  [[ -s "$DATA/history.csv" ]] || printf 'epoch,timestamp,cpu,ram,disk_free,load,processes,temperature,gpu_vendor,gpu_util\n' > "$DATA/history.csv"
  printf '%s,"%s",%s,%s,%s,%s,%s,%s,%s,"%s"\n' "$(date +%s)" "$(date '+%F %T')" "$cpu" "$ram" "$disk_free" "$load" "$processes" "$temp" "$(read_value "$DATA/current.env" gpu_vendor Unknown)" "$(read_value "$DATA/current.env" gpu_util N/A)" >> "$DATA/history.csv"
  if (( $(wc -l < "$DATA/history.csv") > 8641 )); then
    { head -n1 "$DATA/history.csv"; tail -n 8640 "$DATA/history.csv"; } > "$DATA/history.csv.tmp" && mv "$DATA/history.csv.tmp" "$DATA/history.csv"
  fi
}
if [[ "${1:-}" == --once ]]; then sample_once; exit 0; fi
while true; do sample_once || log_event ERROR "Collector failed"; sleep "${SYSPET_SAMPLE_SECONDS:-5}"; done

