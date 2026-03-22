#!/usr/bin/env python3
"""Expand an experiment grid and invoke Verilog simulations."""

from __future__ import annotations

import argparse
import itertools
import json
import subprocess
import sys
from pathlib import Path

try:
    import yaml
except ImportError as exc:  # pragma: no cover
    raise SystemExit("PyYAML is required. Install it with `pip install pyyaml`.") from exc


SCHEME_PRESETS = [
    {"name": "classical_shared", "gen_mode": 0, "corr_mode_override": 0},
    {"name": "classical_indep", "gen_mode": 0, "corr_mode_override": 1},
    {"name": "qassist", "gen_mode": 1, "corr_mode_override": None},
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--config",
        default="configs/experiment_grid.example.yaml",
        help="Path to experiment grid YAML.",
    )
    parser.add_argument(
        "--results-dir",
        default="results/raw",
        help="Directory for raw simulator logs.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print commands without invoking the simulator.",
    )
    return parser.parse_args()


def load_config(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return yaml.safe_load(handle)


def expand_grid(grid: dict) -> list[dict]:
    keys = sorted(grid.keys())
    values = [grid[key] for key in keys]
    return [dict(zip(keys, combo)) for combo in itertools.product(*values)]


def make_case_name(case: dict, scheme: str) -> str:
    return (
        f"{scheme}_x{case['x_value']}_y{case['y_value']}"
        f"_n{case['stream_length']}_corr{case['corr_mode']}"
        f"_mb{case['measurement_budget']}_qp{case['q_refresh_period']}"
        f"_ds{case['decorrelation_strength']}"
    )


def compile_and_run(
    simulator: str,
    top: str,
    rtl_files: list[str],
    proxies: dict,
    case: dict,
    scheme: dict,
    results_dir: Path,
    dry_run: bool,
) -> None:
    case_name = make_case_name(case, scheme["name"])
    build_path = results_dir / f"{case_name}.out"
    log_path = results_dir / f"{case_name}.log"
    meta_path = results_dir / f"{case_name}.json"

    corr_mode = case["corr_mode"] if scheme["corr_mode_override"] is None else scheme["corr_mode_override"]
    defines = [
        ("STREAM_LENGTH", case["stream_length"]),
        ("X_VALUE", case["x_value"]),
        ("Y_VALUE", case["y_value"]),
        ("GEN_MODE", scheme["gen_mode"]),
        ("CORR_MODE", corr_mode),
        ("MEASUREMENT_BUDGET", case["measurement_budget"]),
        ("Q_REFRESH_PERIOD", case["q_refresh_period"]),
        ("DECORRELATION_STRENGTH", case["decorrelation_strength"]),
        ("CLASSICAL_AREA_PROXY", int(proxies["classical_area"])),
        ("QASSIST_AREA_PROXY", int(proxies["qassist_area"])),
        ("BASE_ENERGY_PER_CYCLE", int(proxies["base_energy_per_cycle"])),
        ("MEASUREMENT_ENERGY_PROXY", int(proxies["measurement_energy"])),
    ]

    compile_cmd = [
        simulator,
        "-g2012",
        "-s",
        top,
        "-o",
        str(build_path),
    ]
    for key, value in defines:
        compile_cmd.extend(["-P", f"{top}.{key}={value}"])
    compile_cmd.extend(rtl_files)

    run_cmd = ["vvp", str(build_path)]

    meta = {
        "scheme": scheme["name"],
        "compile_cmd": compile_cmd,
        "run_cmd": run_cmd,
        "case": case,
        "effective_corr_mode": corr_mode,
    }
    with meta_path.open("w", encoding="utf-8") as handle:
        json.dump(meta, handle, indent=2, sort_keys=True)

    if dry_run:
        print(" ".join(compile_cmd))
        print(" ".join(run_cmd))
        return

    subprocess.run(compile_cmd, check=True)
    with log_path.open("w", encoding="utf-8") as log_handle:
        subprocess.run(run_cmd, check=True, stdout=log_handle, stderr=subprocess.STDOUT)


def main() -> int:
    args = parse_args()
    config = load_config(Path(args.config))
    results_dir = Path(args.results_dir)
    results_dir.mkdir(parents=True, exist_ok=True)

    simulator = config["simulator"]
    top = config["top"]
    rtl_files = config["rtl_files"]
    proxies = config["proxies"]
    sweep_cases = expand_grid(config["sweep"])

    for case in sweep_cases:
        for scheme in SCHEME_PRESETS:
            compile_and_run(
                simulator=simulator,
                top=top,
                rtl_files=rtl_files,
                proxies=proxies,
                case=case,
                scheme=scheme,
                results_dir=results_dir,
                dry_run=args.dry_run,
            )

    return 0


if __name__ == "__main__":
    sys.exit(main())
