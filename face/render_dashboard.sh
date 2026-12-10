#!/usr/bin/env bash
# Generate the Firefox dashboard as static HTML using Bash only (no browser scripting).
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/common.sh"

html_escape() {
  sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' -e "s/'/\&#39;/g"
}
getv() { read_value "$DATA/current.env" "$1" "${2:-N/A}"; }
hv() { getv "$1" "${2:-N/A}" | html_escape; }
bar_width() {
  local x="${1%%%}" n=0
  [[ "$x" =~ ^[0-9]+([.][0-9]+)?$ ]] && n="$(awk -v x="$x" 'BEGIN{if(x<0)x=0;if(x>100)x=100;printf "%d",x}')"
  printf '%s' "$n"
}

mood="$(getv mood starting)"
case "$mood" in
  happy) mood_class=happy; mood_label=HAPPY; mood_message="Everything looks good. Your system is feeling great!";;
  tired) mood_class=tired; mood_label=TIRED; mood_message="Your CPU or system load is high. Consider taking a break.";;
  hungry) mood_class=hungry; mood_label=HUNGRY; mood_message="Disk space is running low. Time to clean up storage.";;
  feverish) mood_class=feverish; mood_label=FEVERISH; mood_message="High system temperature detected. Check cooling and airflow.";;
  scared) mood_class=scared; mood_label=SCARED; mood_message="Guard Dog raised a security warning. Review recent alerts.";;
  worried) mood_class=worried; mood_label=WORRIED; mood_message="Brain detected a concerning CPU trend.";;
  sleeping) mood_class=sleeping; mood_label=SLEEPING; mood_message="Your system has been quiet for at least three minutes.";;
  *) mood_class=happy; mood_label=STARTING; mood_message="Collecting the first system samples...";;
esac

cpu="$(getv cpu 0%)"; ram="$(getv ram 0%)"; disk="$(getv disk_used 0%)"
cpu_n="$(bar_width "$cpu")"; ram_n="$(bar_width "$ram")"; disk_n="$(bar_width "$disk")"
gpu_util="$(getv gpu_util N/A)"; gpu_n="$(bar_width "$gpu_util")"
updated="$(getv timestamp "$(date '+%F %T')")"
alerts="$(tail -n 8 "$DATA/alerts.log" 2>/dev/null | html_escape || true)"
[[ -n "$alerts" ]] || alerts="No security alerts recorded."
brain_mood="$(read_value "$DATA/prediction.env" mood waiting | html_escape)"
brain_reason="$(read_value "$DATA/prediction.env" reason 'Waiting for sensor history.' | html_escape)"
brain_avg="$(read_value "$DATA/prediction.env" average_cpu N/A | html_escape)"
brain_max="$(read_value "$DATA/prediction.env" max_cpu N/A | html_escape)"
sleeping="$(read_value "$DATA/sleep.env" sleeping false | html_escape)"
quiet="$(read_value "$DATA/sleep.env" quiet_seconds 0 | html_escape)"
guard="$(read_value "$DATA/guard.env" status starting | html_escape)"
guard_message="$(read_value "$DATA/guard.env" message 'Starting security checks.' | html_escape)"

out="$ROOT/web/index.html"
tmp="$out.tmp.$$"
cat > "$tmp" <<HTML
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="3"><meta name="theme-color" content="#070d1a">
<title>SysPet — Your System Companion</title><link rel="stylesheet" href="/style.css">
</head>
<body class="mood-$mood_class">
<header class="topbar"><div class="brand"><span>✦</span> SysPet <span class="small">/ Your System Companion</span></div><div class="live">● LIVE · Bash-powered</div></header>
<main class="wrap">
<section class="hero">
  <article class="panel"><h2>🐾 Pet Status</h2><div class="row"><span>Current mood</span><b class="pill">$mood_label</b></div><p>$mood_message</p><div class="legend"><span><i class="dot" style="background:#45e58a"></i>Happy</span><span><i class="dot" style="background:#ffd447"></i>Tired</span><span><i class="dot" style="background:#ff9b35"></i>Hungry</span><span><i class="dot" style="background:#ff525b"></i>Feverish / Scared</span><span><i class="dot" style="background:#c17aff"></i>Worried</span><span><i class="dot" style="background:#62aaff"></i>Sleeping</span></div></article>
  <article class="panel pet-card $mood_class"><img class="pet-img" src="/assets/syspet-cat.png" alt="SysPet's realistic kitten companion"><div class="mood-name">$mood_label</div><p class="mood-message">$mood_message</p></article>
  <article class="panel"><h2>🖥 System Summary</h2><div class="row"><span>CPU Usage</span><b class="value">$(hv cpu)</b></div><div class="row"><span>Memory</span><b class="value">$(hv ram_used_gb) / $(hv ram_total_gb) GB · $(hv ram)</b></div><div class="row"><span>Disk free</span><b class="value">$(hv disk_free)</b></div><div class="row"><span>Load average</span><b class="value">$(hv load)</b></div><div class="row"><span>Processes</span><b class="value">$(hv processes)</b></div><div class="row"><span>CPU temperature</span><b class="value">$(hv temperature)°C</b></div></article>
</section>
<section class="metrics">
  <article class="panel metric"><div class="metric-head"><span>CPU</span><span>PROCESSOR</span></div><div class="metric-value">$(hv cpu)</div><div class="bar"><i style="--value:${cpu_n}%;"></i></div></article>
  <article class="panel metric"><div class="metric-head"><span>RAM</span><span>MEMORY</span></div><div class="metric-value">$(hv ram)</div><div class="bar"><i style="--value:${ram_n}%;"></i></div></article>
  <article class="panel metric"><div class="metric-head"><span>Disk used</span><span>STORAGE</span></div><div class="metric-value">$(hv disk_used)</div><div class="bar"><i style="--value:${disk_n}%;"></i></div></article>
  <article class="panel metric"><div class="metric-head"><span>GPU utilization</span><span>GRAPHICS</span></div><div class="metric-value">$(hv gpu_util)</div><div class="bar"><i style="--value:${gpu_n}%;"></i></div></article>
</section>
<section class="details">
  <article class="panel"><h2>🎮 GPU Information</h2><div class="row"><span>Vendor</span><b class="value">$(hv gpu_vendor)</b></div><div class="row"><span>Model</span><b class="value">$(hv gpu_name)</b></div><div class="row"><span>Utilization</span><b class="value">$(hv gpu_util)</b></div><div class="row"><span>Temperature</span><b class="value">$(hv gpu_temperature)</b></div><div class="row"><span>VRAM used / total</span><b class="value">$(hv gpu_memory_used) / $(hv gpu_memory_total)</b></div><div class="small">Source: $(hv gpu_source)</div></article>
  <article class="panel"><h2>🧠 Brain · 30-minute outlook</h2><div class="row"><span>Prediction</span><b class="pill">$brain_mood</b></div><div class="row"><span>Average CPU</span><b class="value">$brain_avg%</b></div><div class="row"><span>Peak CPU</span><b class="value">$brain_max%</b></div><p>$brain_reason</p></article>
  <article class="panel"><h2>🌙 Sleep Monitor</h2><div class="row"><span>Status</span><b class="pill">$([[ "$sleeping" == true ]] && printf 'Sleeping' || printf 'Awake')</b></div><div class="row"><span>Quiet time</span><b class="value">${quiet}s</b></div><div class="small">Sleep rule: CPU below 10% and load below 0.5 for 180 seconds.</div></article>
  <article class="panel"><h2>🛡 Guard Dog</h2><div class="row"><span>Status</span><b class="pill">$guard</b></div><div class="row"><span>Last check</span><b class="value">$(read_value "$DATA/guard.env" last_check starting | html_escape)</b></div><p>$guard_message</p></article>
  <article class="panel"><h2>🚨 Recent Security Alerts</h2><div class="alerts">$alerts</div></article>
  <article class="panel"><h2>📡 Network & System</h2><div class="row"><span>RX bytes</span><b class="value">$(hv network_rx_bytes)</b></div><div class="row"><span>TX bytes</span><b class="value">$(hv network_tx_bytes)</b></div><div class="row"><span>System load</span><b class="value">$(hv load)</b></div><div class="row"><span>Last update</span><b class="value">$(printf '%s' "$updated" | html_escape)</b></div></article>
</section>
<footer class="footer">SysPet Bash Edition · Dashboard HTML is generated by Bash · Auto-refresh every 3 seconds · Updated: $(date '+%F %T')</footer>
</main></body></html>
HTML
mv -f "$tmp" "$out"
