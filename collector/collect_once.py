
#!/usr/bin/env python3

import psutil
import json
import time
import csv
import shutil
import subprocess
import platform

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
DATA.mkdir(exist_ok=True)

HISTORY = DATA / "history.csv"
CURRENT = DATA / "current.json"


def gpu_info():
    result = {
        "gpu_detected": False,
        "gpu_name": None,
        "gpu_vendor": None,
        "gpu_utilization": None,
        "gpu_memory_used_mb": None,
        "gpu_memory_total_mb": None,
        "gpu_temperature": None,
        "gpu_power_w": None,
        "gpu_source": "none",
        "gpu_note": "NVIDIA GPU not detected"
    }

    try:
        nvidia = shutil.which("nvidia-smi")

        if not nvidia:
            raise FileNotFoundError("nvidia-smi not found")

        out = subprocess.check_output(
            [
                nvidia,
                "--query-gpu=name,utilization.gpu,"
                "temperature.gpu,memory.used,memory.total,power.draw",
                "--format=csv,noheader,nounits"
            ],
            text=True,
            timeout=5,
            stderr=subprocess.DEVNULL
        )

        row = next(csv.reader(out.strip().splitlines()))

        def number(value):
            try:
                return float(value.strip())
            except (ValueError, AttributeError):
                return None

        result.update({
            "gpu_detected": True,
            "gpu_name": row[0].strip(),
            "gpu_vendor": "NVIDIA",
            "gpu_utilization": number(row[1]),
            "gpu_temperature": number(row[2]),
            "gpu_memory_used_mb": number(row[3]),
            "gpu_memory_total_mb": number(row[4]),
            "gpu_power_w": number(row[5]),
            "gpu_source": "nvidia-smi",
            "gpu_note": "Physical NVIDIA GPU detected"
        })

    except Exception as e:
        result["gpu_note"] = str(e)

    return result


def once():

    cpu = psutil.cpu_percent(interval=0.3)
    mem = psutil.virtual_memory()

    drive = Path.cwd().anchor or "/"
    disk = psutil.disk_usage(drive)

    # Measure network speed over a one-second interval
    net_before = psutil.net_io_counters()
    time.sleep(1)
    net_after = psutil.net_io_counters()

    network_rx_speed = (
        net_after.bytes_recv - net_before.bytes_recv
    ) / 1024**2

    network_tx_speed = (
        net_after.bytes_sent - net_before.bytes_sent
    ) / 1024**2

    try:
        load = psutil.getloadavg()[0]
    except (AttributeError, OSError):
        load = 0

    gpu = gpu_info()

    data = {
        "timestamp": time.time(),

        "cpu": round(cpu, 1),
        "cpu_percent": round(cpu, 1),

        "memory_used": round(mem.percent, 1),
        "memory_percent": round(mem.percent, 1),
        "memory_used_gb": round(mem.used / 1024**3, 2),
        "memory_total_gb": round(mem.total / 1024**3, 2),

        "disk_used": round(disk.percent, 1),
        "disk_percent": round(disk.percent, 1),
        "disk_used_gb": round(disk.used / 1024**3, 1),
        "disk_total_gb": round(disk.total / 1024**3, 1),
        "disk_free_percent": round(100 - disk.percent, 1),

        "temperature": None,
        "temperature_source": "unavailable",

        "load": round(load, 2),

        "network_rx": net_after.bytes_recv,
        "network_tx": net_after.bytes_sent,
        "network_rx_speed_mbps": round(network_rx_speed, 3),
        "network_tx_speed_mbps": round(network_tx_speed, 3),

        "process_count": len(psutil.pids()),

        "platform": platform.platform(),

        **gpu
    }

    CURRENT.write_text(
        json.dumps(data, indent=4),
        encoding="utf-8"
    )

    history = HISTORY

    if history.exists():
        with history.open("r", newline="", encoding="utf-8") as f:
            old_header = next(csv.reader(f), [])

        if old_header != list(data):
            history = DATA / "history_windows.csv"

    new = not history.exists()

    with history.open("a", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(data))

        if new:
            writer.writeheader()

        writer.writerow(data)

    print("Collector updated successfully!")
    print("GPU:", gpu["gpu_name"])
    print("Temperature:", gpu["gpu_temperature"])
    print("Usage:", gpu["gpu_utilization"], "%")
    print("Download speed:", data["network_rx_speed_mbps"], "MB/s")
    print("Upload speed:", data["network_tx_speed_mbps"], "MB/s")


if __name__ == "__main__":
    once()
