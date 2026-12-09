#!/usr/bin/env python3
"""
TennisBot Post-Run Flight Log & E5 Sun-Soak Analyzer.

Parses JSONL exported from:
  1. Auto HUD -> Copy JSONL log (`FlightRecorder` format):
     Reports duration, effective tick rate, p95/max tick gap, state breakdown,
     battery min/max, balls/min, and every fault or person-stop event.
  2. Manual / Bench -> Copy E5 Log (`sunSoakLog` format, pass `--sun-soak`):
     Reports thermal tier progression (0=nominal..3=critical), time to serious/critical,
     and projected phone battery drain per hour.
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from pathlib import Path

THERMAL_NAMES = {0: "nominal", 1: "fair", 2: "serious", 3: "critical"}


def load_jsonl(path: Path) -> list[dict]:
    rows: list[dict] = []
    for raw in path.read_text().splitlines():
        line = raw.strip()
        if not line:
            continue
        rows.append(json.loads(line))
    return rows


def summarize_flight_log(rows: list[dict]) -> dict:
    if not rows:
        return {"entries": 0}
    ts = [int(r["t"]) for r in rows]
    gaps = [ts[i] - ts[i - 1] for i in range(1, len(ts)) if ts[i] >= ts[i - 1]]
    gaps_sorted = sorted(gaps)
    duration_s = max(0.001, (ts[-1] - ts[0]) / 1000.0) if len(ts) > 1 else 0.0
    p95_gap_ms = gaps_sorted[int(0.95 * (len(gaps_sorted) - 1))] if gaps_sorted else 0
    max_gap_ms = gaps_sorted[-1] if gaps_sorted else 0

    states = Counter(r.get("s", "unknown") for r in rows)
    faults = Counter(r.get("f", "none") for r in rows if r.get("f", "none") != "none")
    vbats = [int(r["vb"]) for r in rows if "vb" in r and r["vb"] is not None]
    balls = [int(r["bc"]) for r in rows if "bc" in r and r["bc"] is not None]
    balls_gained = (max(balls) - min(balls)) if balls else 0

    return {
        "entries": len(rows),
        "duration_s": round(duration_s, 2),
        "avg_hz": round(len(rows) / duration_s, 1) if duration_s > 0 else 0.0,
        "p95_gap_ms": p95_gap_ms,
        "max_gap_ms": max_gap_ms,
        "states": dict(states),
        "faults": dict(faults),
        "vbat_min_mv": min(vbats) if vbats else None,
        "vbat_max_mv": max(vbats) if vbats else None,
        "balls_gained": balls_gained,
        "balls_per_min": round(balls_gained / (duration_s / 60.0), 1) if duration_s > 0 else 0.0,
    }


def summarize_sun_soak(rows: list[dict]) -> dict:
    if not rows:
        return {"samples": 0}
    ts = [int(r["t"]) for r in rows]
    duration_min = (ts[-1] - ts[0]) / 60000.0 if len(ts) > 1 else 0.0
    thermals = [int(r.get("thermal", 0)) for r in rows]
    batts = [int(r["batt"]) for r in rows if int(r.get("batt", -1)) >= 0]
    first_serious = next(((int(r["t"]) - ts[0]) / 60000.0 for r in rows if int(r.get("thermal", 0)) >= 2), None)
    first_critical = next(((int(r["t"]) - ts[0]) / 60000.0 for r in rows if int(r.get("thermal", 0)) >= 3), None)
    batt_drop = (batts[0] - batts[-1]) if len(batts) >= 2 else 0
    return {
        "samples": len(rows),
        "duration_min": round(duration_min, 1),
        "max_thermal": THERMAL_NAMES.get(max(thermals), str(max(thermals))),
        "first_serious_min": round(first_serious, 1) if first_serious is not None else None,
        "first_critical_min": round(first_critical, 1) if first_critical is not None else None,
        "battery_drop_pct": batt_drop,
        "pass_e5": (duration_min >= 45.0 and first_critical is None and batt_drop < 35),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Analyze TennisBot JSONL flight log or E5 sun-soak log.")
    ap.add_argument("log", type=Path, help="Path to JSONL file")
    ap.add_argument("--sun-soak", action="store_true", help="Parse as E5 thermal/battery sun-soak log")
    args = ap.parse_args()

    rows = load_jsonl(args.log)
    summary = summarize_sun_soak(rows) if args.sun_soak else summarize_flight_log(rows)
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
