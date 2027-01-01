#!/usr/bin/env python3
"""Run deterministic Basic Racer driving tests sequentially with isolated saves."""

from __future__ import annotations

import argparse
import os
from dataclasses import dataclass, field
from pathlib import Path
import subprocess
import sys


@dataclass(frozen=True)
class TestCase:
    name: str
    script: str
    full_only: bool = False
    env: dict[str, str] = field(default_factory=dict)
    telemetry: bool = False


TESTS = [
    TestCase("controls", "control_bindings_verify.gd"),
    TestCase("story", "mode_story_verify.gd"),
    TestCase("alternative-story", "alternative_story_verify.gd"),
    TestCase("top-speed", "top_speed_verify.gd"),
    TestCase("braking", "driving_braking.gd"),
    TestCase("flat", "driving_flat_telemetry.gd", env={"SWEEPS": "1"}, telemetry=True),
    TestCase("handling", "handling_lab_verify.gd"),
    TestCase("handling-steering", "handling_steering_verify.gd"),
    TestCase("handling-cars", "handling_lab_cars.gd"),
    TestCase("handling-walls", "handling_lab_walls.gd"),
    TestCase("handling-dynamics", "handling_lab_dynamics.gd"),
    TestCase("ramps", "driving_ramps.gd", full_only=True, env={"APPROACH_DISTANCE": "18"}),
    TestCase("containment", "race_containment_verify.gd", full_only=True),
    TestCase("reset", "reset_switch_verify.gd", full_only=True),
    TestCase(
        "laps",
        "driving_track_telemetry.gd",
        full_only=True,
        env={"LAP_SET": "full"},
        telemetry=True,
    ),
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=("quick", "full"), default="quick")
    parser.add_argument("--only", help="Comma-separated test names; runs them regardless of mode")
    parser.add_argument("--list", action="store_true", help="List test names and exit")
    parser.add_argument("--telemetry", action="store_true", help="Keep per-frame JSONL instead of summaries only")
    parser.add_argument("--output", type=Path, default=Path("/tmp/basic-racer-driving-tests"))
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--timeout", type=int, default=300, help="Per-test timeout in seconds")
    return parser.parse_args()


def selected_tests(args: argparse.Namespace) -> list[TestCase]:
    if args.only:
        requested = {name.strip() for name in args.only.split(",") if name.strip()}
        known = {test.name for test in TESTS}
        unknown = sorted(requested - known)
        if unknown:
            raise SystemExit("Unknown test(s): " + ", ".join(unknown))
        return [test for test in TESTS if test.name in requested]
    return [test for test in TESTS if args.mode == "full" or not test.full_only]


def summary_lines(log: str, limit: int = 6) -> list[str]:
    lines = [line for line in log.splitlines() if line.strip()]
    return lines[-limit:]


def run_test(test: TestCase, args: argparse.Namespace, repo: Path) -> bool:
    test_dir = args.output / "xdg" / test.name
    config_home = test_dir / "config"
    data_home = test_dir / "data"
    config_home.mkdir(parents=True, exist_ok=True)
    data_home.mkdir(parents=True, exist_ok=True)
    logs_dir = args.output / "logs"
    logs_dir.mkdir(parents=True, exist_ok=True)
    log_path = logs_dir / f"{test.name}.log"

    env = os.environ.copy()
    env.update(test.env)
    env["XDG_CONFIG_HOME"] = str(config_home)
    env["XDG_DATA_HOME"] = str(data_home)
    if test.telemetry:
        env["SAMPLES"] = "1" if args.telemetry else "0"
        env["TELEMETRY_OUT"] = str(args.output / f"{test.name}.jsonl")

    command = [
        args.godot,
        "--headless",
        "--fixed-fps",
        "60",
        "--path",
        str(repo),
        "--script",
        f"res://tests/{test.script}",
    ]
    print(f"\n=== {test.name} ===", flush=True)
    try:
        result = subprocess.run(
            command,
            cwd=repo,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=args.timeout,
            check=False,
        )
        log = result.stdout
        status = result.returncode
    except subprocess.TimeoutExpired as error:
        log = (error.stdout or "") + f"\nTIMEOUT after {args.timeout} seconds\n"
        status = 124
    log_path.write_text(log)

    if status == 0:
        for line in summary_lines(log):
            print(line)
        print(f"PASS {test.name} (log: {log_path})")
        return True

    print(f"FAIL {test.name} with exit code {status}; last log lines:")
    for line in summary_lines(log, 80):
        print(line)
    print(f"Full log: {log_path}")
    return False


def main() -> int:
    args = parse_args()
    if args.list:
        for test in TESTS:
            print(f"{test.name:20} {'full' if test.full_only else 'quick+full'}")
        return 0
    tests = selected_tests(args)
    if not tests:
        print("No tests selected", file=sys.stderr)
        return 2
    repo = Path(__file__).resolve().parents[1]
    args.output.mkdir(parents=True, exist_ok=True)
    print(f"Project: {repo}")
    print(f"Output:  {args.output}")
    print("Tests run sequentially with isolated XDG config/data directories.")

    failures = 0
    for test in tests:
        if not run_test(test, args, repo):
            failures += 1
    print(f"\n{len(tests) - failures}/{len(tests)} test groups passed")
    return 1 if failures else 0



if __name__ == "__main__":
    raise SystemExit(main())
