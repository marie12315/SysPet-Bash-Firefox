#!/usr/bin/env python3

import psutil
import time
import hashlib
import json
import re

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
LOG = DATA / "alerts.log"
STATE = DATA / "guard_state.json"

DATA.mkdir(exist_ok=True)

now = time.time()
events = []

# Load previous state
old = {}

if STATE.exists():
    try:
        old = json.loads(STATE.read_text())
    except Exception:
        old = {}

# 1. Monitor overall CPU usage
cpu_usage = psutil.cpu_percent(interval=1)

if cpu_usage >= 80:
    events.append((
        "WARNING",
        f"High system CPU usage: {cpu_usage:.1f}%"
    ))

# 2. Monitor memory usage
memory_usage = psutil.virtual_memory().percent

if memory_usage >= 90:
    events.append((
        "WARNING",
        f"High memory usage: {memory_usage:.1f}%"
    ))

# 3. Detect new listening ports
try:
    ports = sorted({
        f"{c.laddr.ip}:{c.laddr.port}"
        for c in psutil.net_connections(kind="inet")
        if c.status == psutil.CONN_LISTEN and c.laddr
    })
except Exception:
    ports = []

if old.get("ports") is not None:
    added = sorted(set(ports) - set(old.get("ports", [])))

    if added:
        events.append((
            "WARNING",
            "New listening port(s): " + ", ".join(added)
        ))

# 4. Detect failed login attempts
for log_path in ["/var/log/auth.log", "/var/log/secure"]:

    path = Path(log_path)

    if path.is_file():

        try:
            lines = path.read_text(errors="ignore").splitlines()[-250:]

            failed = [
                line for line in lines
                if re.search(
                    r"failed password|authentication failure",
                    line,
                    re.I
                )
            ]

            if failed:
                events.append((
                    "WARNING",
                    f"Failed-login messages found: {len(failed)}"
                ))

            break

        except PermissionError:
            pass

# 5. Monitor important project files
watch = [
    ROOT / "README.md",
    ROOT / "DESIGN.md",
    ROOT / "collector" / "collector.sh",
    ROOT / "brain" / "brain.sh",
    ROOT / "guard" / "guard.sh",
    ROOT / "guard" / "guard_once.py",
    ROOT / "sleep" / "sleep.sh",
    ROOT / "web" / "app.js",
    ROOT / "evidence" / "decisions.md",
]

hashes = {}

for file in watch:

    if file.exists():

        hashes[str(file.relative_to(ROOT))] = hashlib.sha256(
            file.read_bytes()
        ).hexdigest()

if old.get("hashes") and old["hashes"] != hashes:

    events.append((
        "WARNING",
        "A monitored project file changed (SHA-256 integrity check)."
    ))

# 6. Avoid repeating the same alert every 30 seconds
last_alerts = old.get("last_alerts", {})
new_last_alerts = dict(last_alerts)

with LOG.open("a") as log_file:

    for level, message in events:

        previous = last_alerts.get(message, 0)

        if now - previous >= 300:

            timestamp = time.strftime("%Y-%m-%d %H:%M:%S")

            log_file.write(
                f"{timestamp} {level} {message}\n"
            )

            new_last_alerts[message] = now

# 7. Save current state
STATE.write_text(json.dumps({
    "ports": ports,
    "hashes": hashes,
    "timestamp": now,
    "last_alerts": new_last_alerts
}, indent=2))