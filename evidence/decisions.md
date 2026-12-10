# Design Decisions

- The user requirement is Bash-only, so the pet is a terminal UI using ANSI colors.
- Modules exchange state through plain-text files in `data/`.
- NVIDIA live metrics use `nvidia-smi`; AMD metrics use kernel DRM sysfs counters when exposed.
- Missing hardware telemetry is shown as `N/A`, never fabricated.
