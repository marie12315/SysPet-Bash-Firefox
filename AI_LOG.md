# AI Use Log

Record actual AI assistance honestly before submission.

| Date | Task / prompt | What was kept | What was changed | How it was tested |
|---|---|---|---|---|
| 2026-12-09 | Integrate the SysPet monitoring modules and create a Firefox dashboard while keeping application logic Bash-only | Bash Sensors, Brain, Sleep and Guard Dog modules; Bash-generated HTML dashboard; CSS-only presentation; local BusyBox HTTP server | Added a generated kitten asset, mood-dependent styling, Firefox auto-refresh, Ubuntu installer, stop helper and dashboard smoke tests | Bash syntax and module smoke tests passed; local HTTP page and PNG asset returned HTTP 200; stop helper shut down the local services. NVIDIA/AMD telemetry still requires validation on the target hardware. |
