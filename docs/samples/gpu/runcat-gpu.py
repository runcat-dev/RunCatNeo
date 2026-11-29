#!/usr/bin/env python3
"""
RunCat Neo - Apple Silicon GPU sample.

Reads GPU statistics from the IOKit registry (no sudo, no network) and writes
~/.runcat/gpu.json shaped like:

    {
      "title": "GPU",
      "symbol": "memorychip.fill",
      "metricsBarValue": "24%",
      "metrics": [
        {"title": "Utilization",      "formattedValue": "24%", "normalizedValues": [0.31, 0.18, 0.24]},
        {"title": "Memory in use",    "formattedValue": "0.46 GB"},
        {"title": "Memory allocated", "formattedValue": "2.25 GB"}
      ],
      "lastUpdatedDate": "2026-08-12T18:25:08Z"
    }

Usage:
    runcat-gpu.py             write one snapshot and exit
    runcat-gpu.py --watch 2   rewrite the snapshot every 2 seconds

normalizedValues holds up to 60 recent values, oldest first. Until there are
two values, the snapshot has a single normalizedValue instead.
"""

import argparse
import json
import os
import plistlib
import subprocess
import sys
import tempfile
import time
from collections import deque
from datetime import datetime, timezone
from pathlib import Path

OUT = Path(os.environ.get("RUNCAT_OUT_FILE", str(Path.home() / ".runcat" / "gpu.json")))
HISTORY_LIMIT = 60


def gpu_statistics():
    """Return PerformanceStatistics from the first AGXAccelerator node."""
    raw = subprocess.run(
        ["ioreg", "-r", "-d", "1", "-w", "0", "-c", "AGXAccelerator", "-a"],
        capture_output=True,
        check=True,
    ).stdout
    for node in plistlib.loads(raw) if raw else []:
        statistics = node.get("PerformanceStatistics")
        if statistics:
            return statistics
    raise RuntimeError("no AGXAccelerator PerformanceStatistics found")


def statistic(statistics, key):
    if key not in statistics:
        raise RuntimeError(f"PerformanceStatistics has no {key!r} entry")
    return int(statistics[key])


def percent_history(title, values):
    metric = {"title": title, "formattedValue": f"{values[-1]:g}%"}
    normalized_values = [round(value / 100, 4) for value in values]
    if len(normalized_values) < 2:
        metric["normalizedValue"] = normalized_values[-1]
    else:
        metric["normalizedValues"] = normalized_values
    return metric


def gigabytes(title, value):
    return {"title": title, "formattedValue": f"{value / (1024 ** 3):.2f} GB"}


def build_snapshot(utilization_history):
    statistics = gpu_statistics()
    utilization = statistic(statistics, "Device Utilization %")
    utilization_history.append(utilization)

    return {
        "title": "GPU",
        "symbol": "memorychip.fill",
        "metricsBarValue": f"{utilization:g}%",
        "metrics": [
            percent_history("Utilization", utilization_history),
            gigabytes("Memory in use", statistic(statistics, "In use system memory")),
            gigabytes("Memory allocated", statistic(statistics, "Alloc system memory")),
        ],
        "lastUpdatedDate": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }


def write(snapshot):
    """Write via a temporary file so RunCat Neo never reads a partial snapshot."""
    OUT.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".runcat-", dir=str(OUT.parent))
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(snapshot, f, ensure_ascii=False)
    os.replace(tmp, OUT)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--watch", type=float, metavar="SECONDS")
    arguments = parser.parse_args()
    utilization_history = deque(maxlen=HISTORY_LIMIT)

    while True:
        try:
            write(build_snapshot(utilization_history))
        except Exception as error:
            print(f"runcat-gpu: {error}", file=sys.stderr)
            if not arguments.watch:
                return 1
        if not arguments.watch:
            return 0
        time.sleep(arguments.watch)


if __name__ == "__main__":
    sys.exit(main())
