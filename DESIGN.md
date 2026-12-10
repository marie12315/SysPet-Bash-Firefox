# SysPet Design — Firefox / Bash Edition

## Architecture
`run.sh` launches Collector, Brain, Sleep, Guard Dog, the Bash dashboard renderer loop, and BusyBox HTTP server. All monitoring and application logic is Bash. The Firefox page is static HTML/CSS generated from current state files by Bash and refreshed with an HTML meta refresh; no JavaScript is used.

## Module communication
Modules exchange state through plain-text files in `data/` and CSV/log files. `face/render_dashboard.sh` reads those files and writes `web/index.html` atomically.

## Mood priority and thresholds
1. Scared — Guard Dog warning
2. Feverish — readable system temperature >= 80°C
3. Hungry — disk free < 10%
4. Tired — CPU >= 70% or load >= 2
5. Worried — recent CPU average >= 65%, peak >= 90%, or upward trend >= 25 percentage points
6. Sleeping — CPU < 10% and load < 0.5 for 180 seconds
7. Happy — none of the above

## GPU
- NVIDIA: `nvidia-smi` query for name, utilization, temperature and VRAM.
- AMD: DRM vendor ID `0x1002`; read available GPU busy, VRAM counters and hwmon temperature.
- PCI fallback can identify a device but does not imply live telemetry.
- Missing metrics are displayed as `N/A` rather than invented.

## Browser delivery
BusyBox `httpd` serves the local `web/` folder on `127.0.0.1:8765`. Bash updates the HTML every two seconds; the browser reloads every three seconds. The local server is not bound to external network interfaces.

## Limitations
Temperature and GPU counters depend on hardware, kernel, drivers, permissions and VM passthrough. The dashboard is an academic/local monitoring display, not an endpoint security product.
