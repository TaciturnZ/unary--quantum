#!/usr/bin/env python3
"""Find crossover cases where qassist beats classical baselines."""

from __future__ import annotations

import argparse
import csv
import os
import tempfile
from collections import defaultdict
from pathlib import Path


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--input",
        default="results/raw/parsed_results.csv",
        help="Parsed CSV from parse_results.py.",
    )
    parser.add_argument(
        "--summary-output",
        default="results/raw/crossover_summary.csv",
        help="Summary CSV path.",
    )
    parser.add_argument(
        "--plot-output",
        default="results/plots/crossover_boundary.png",
        help="Plot output path.",
    )
    return parser.parse_args()


def read_rows(path: Path) -> list[dict]:
    with path.open("r", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        rows = []
        for row in reader:
            parsed = dict(row)
            for key in {
                "x_value",
                "y_value",
                "stream_length",
                "corr_mode",
                "measurement_budget",
                "measurement_count",
                "wins_against_classical",
            }:
                parsed[key] = int(parsed[key])
            for key in {
                "measurement_cost",
                "product_true",
                "product_est",
                "abs_error",
                "mse_term",
                "latency_cycles",
                "area_proxy",
                "energy_proxy",
                "total_cost",
            }:
                parsed[key] = float(parsed[key])
            rows.append(parsed)
        return rows


def summarize(rows: list[dict]) -> list[dict]:
    grouped = defaultdict(list)
    for row in rows:
        key = (row["x_value"], row["y_value"], row["stream_length"])
        grouped[key].append(row)

    summary_rows = []
    for key, candidates in sorted(grouped.items()):
        qassist_rows = [row for row in candidates if row["scheme"] == "qassist"]
        classical_rows = [row for row in candidates if row["scheme"] != "qassist"]
        if not qassist_rows or not classical_rows:
            continue

        best_qassist = min(qassist_rows, key=lambda row: row["total_cost"])
        best_classical = min(classical_rows, key=lambda row: row["total_cost"])
        summary_rows.append(
            {
                "x_value": key[0],
                "y_value": key[1],
                "stream_length": key[2],
                "best_qassist_cost": best_qassist["total_cost"],
                "best_qassist_error": best_qassist["abs_error"],
                "best_qassist_budget": best_qassist["measurement_budget"],
                "best_qassist_corr_mode": best_qassist["corr_mode"],
                "best_classical_scheme": best_classical["scheme"],
                "best_classical_cost": best_classical["total_cost"],
                "best_classical_error": best_classical["abs_error"],
                "cost_delta": best_qassist["total_cost"] - best_classical["total_cost"],
                "error_delta": best_qassist["abs_error"] - best_classical["abs_error"],
                "qassist_wins": int(best_qassist["total_cost"] < best_classical["total_cost"]),
            }
        )
    return summary_rows


def maybe_plot(summary_rows: list[dict], plot_output: Path) -> None:
    try:
        os.environ.setdefault("XDG_CACHE_HOME", tempfile.mkdtemp(prefix="xdg-cache-", dir="/tmp"))
        os.environ.setdefault("MPLCONFIGDIR", tempfile.mkdtemp(prefix="matplotlib-", dir="/tmp"))
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ImportError:
        return

    plot_output.parent.mkdir(parents=True, exist_ok=True)

    xs = [row["measurement_budget"] if "measurement_budget" in row else row["best_qassist_budget"] for row in summary_rows]
    ys = [row["cost_delta"] for row in summary_rows]
    colors = ["tab:green" if row["qassist_wins"] else "tab:red" for row in summary_rows]

    plt.figure(figsize=(8, 5))
    plt.scatter(xs, ys, c=colors)
    plt.axhline(0.0, color="black", linewidth=1.0, linestyle="--")
    plt.xlabel("Best qassist measurement budget")
    plt.ylabel("Cost delta (qassist - best classical)")
    plt.title("Unary multiplier crossover summary")
    plt.tight_layout()
    plt.savefig(plot_output, dpi=150)
    plt.close()


def main() -> int:
    args = parse_args()
    rows = read_rows(Path(args.input))
    summary_rows = summarize(rows)

    summary_path = Path(args.summary_output)
    summary_path.parent.mkdir(parents=True, exist_ok=True)

    fieldnames = [
        "x_value",
        "y_value",
        "stream_length",
        "best_qassist_cost",
        "best_qassist_error",
        "best_qassist_budget",
        "best_qassist_corr_mode",
        "best_classical_scheme",
        "best_classical_cost",
        "best_classical_error",
        "cost_delta",
        "error_delta",
        "qassist_wins",
    ]

    with summary_path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(summary_rows)

    maybe_plot(summary_rows, Path(args.plot_output))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
