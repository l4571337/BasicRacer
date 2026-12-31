#!/usr/bin/env python3
"""Compare summary records from two Basic Racer JSONL telemetry files."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any


DEFAULT_METRICS = (
    "final_speed",
    "max_horizontal_speed",
    "max_slip",
    "max_yaw",
    "lap_time",
    "max_distance",
)


def load_summaries(path: Path) -> dict[str, dict[str, Any]]:
    records: dict[str, dict[str, Any]] = {}
    for line_number, line in enumerate(path.read_text().splitlines(), 1):
        if not line.strip():
            continue
        try:
            row = json.loads(line)
        except json.JSONDecodeError as error:
            raise SystemExit(f"{path}:{line_number}: invalid JSON: {error}")
        if row.get("type") != "summary":
            continue
        if "label" in row:
            key = str(row["label"])
        else:
            key = f"{row.get('car', 'unknown')} / {row.get('scenario', 'unknown')}"
        records[key] = row
    return records


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--scenario", help="Only show keys containing this text")
    parser.add_argument(
        "--metric",
        action="append",
        dest="metrics",
        help="Metric to compare; repeat for multiple metrics (defaults to common driving metrics)",
    )
    args = parser.parse_args()
    metrics = args.metrics or list(DEFAULT_METRICS)
    baseline = load_summaries(args.baseline)
    candidate = load_summaries(args.candidate)

    for key in sorted(set(baseline) | set(candidate)):
        if args.scenario and args.scenario not in key:
            continue
        before = baseline.get(key, {})
        after = candidate.get(key, {})
        print(f"\n{key}")
        for metric in metrics:
            if metric not in before and metric not in after:
                continue
            old = before.get(metric)
            new = after.get(metric)
            if isinstance(old, (int, float)) and isinstance(new, (int, float)):
                print(f"  {metric:22} {old:12.4f} -> {new:12.4f}  delta {new - old:+12.4f}")
            else:
                print(f"  {metric:22} {old!s:>12} -> {new!s:<12}")
    return 0



if __name__ == "__main__":
    raise SystemExit(main())
