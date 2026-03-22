#!/usr/bin/env python3
"""Parse RESULT lines from simulator logs into a CSV table."""

from __future__ import annotations

import argparse
import csv
import glob
from collections import defaultdict
from pathlib import Path


RESULT_PREFIX = "RESULT,"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--input-glob",
        default="results/raw/*.log",
        help="Glob for raw simulator logs.",
    )
    parser.add_argument(
        "--output",
        default="results/raw/parsed_results.csv",
        help="Output CSV path.",
    )
    parser.add_argument("--alpha", type=float, default=1.0)
    parser.add_argument("--beta", type=float, default=1.0)
    parser.add_argument("--gamma", type=float, default=0.25)
    parser.add_argument("--delta", type=float, default=2.0)
    return parser.parse_args()


def cast_value(key: str, value: str):
    if key == "scheme":
        return value.strip()
    if key in {"x", "y", "stream_length", "corr_mode", "measurement_budget", "measurement_count", "latency_cycles"}:
        return int(value)
    return float(value)


def parse_result_line(line: str) -> dict:
    payload = line.strip()[len(RESULT_PREFIX):]
    parts = [chunk for chunk in payload.split(",") if chunk]
    record = {}
    for part in parts:
        key, raw_value = part.split("=", 1)
        record[key] = cast_value(key, raw_value)
    return {
        "scheme": record["scheme"],
        "x_value": record["x"],
        "y_value": record["y"],
        "stream_length": record["stream_length"],
        "corr_mode": record["corr_mode"],
        "measurement_budget": record["measurement_budget"],
        "measurement_count": record["measurement_count"],
        "product_true": record["product_true"],
        "product_est": record["product_est"],
        "abs_error": record["abs_error"],
        "mse_term": record["mse_term"],
        "latency_cycles": record["latency_cycles"],
        "area_proxy": record["area_proxy"],
        "energy_proxy": record["energy_proxy"],
    }


def compute_total_cost(record: dict, alpha: float, beta: float, gamma: float, delta: float) -> float:
    measurement_cost = float(record["measurement_count"])
    return (
        alpha * float(record["area_proxy"]) +
        beta * float(record["energy_proxy"]) +
        gamma * float(record["latency_cycles"]) +
        delta * measurement_cost
    )


def add_baseline_flags(rows: list[dict]) -> None:
    grouped = defaultdict(list)
    for row in rows:
        key = (row["x_value"], row["y_value"], row["stream_length"])
        grouped[key].append(row)

    for candidates in grouped.values():
        classical_rows = [row for row in candidates if row["scheme"] != "qassist"]
        if not classical_rows:
            continue
        best_classical_cost = min(row["total_cost"] for row in classical_rows)
        for row in candidates:
            if row["scheme"] == "qassist":
                row["wins_against_classical"] = int(row["total_cost"] < best_classical_cost)
            else:
                row["wins_against_classical"] = 0


def main() -> int:
    args = parse_args()
    rows = []

    for path in sorted(glob.glob(args.input_glob)):
        with open(path, "r", encoding="utf-8") as handle:
            for line in handle:
                if not line.startswith(RESULT_PREFIX):
                    continue
                row = parse_result_line(line)
                row["measurement_cost"] = float(row["measurement_count"])
                row["total_cost"] = compute_total_cost(
                    row,
                    alpha=args.alpha,
                    beta=args.beta,
                    gamma=args.gamma,
                    delta=args.delta,
                )
                row["source_log"] = Path(path).name
                rows.append(row)

    add_baseline_flags(rows)

    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)

    fieldnames = [
        "scheme",
        "x_value",
        "y_value",
        "stream_length",
        "corr_mode",
        "measurement_budget",
        "measurement_count",
        "measurement_cost",
        "product_true",
        "product_est",
        "abs_error",
        "mse_term",
        "latency_cycles",
        "area_proxy",
        "energy_proxy",
        "total_cost",
        "wins_against_classical",
        "source_log",
    ]

    with output_path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
