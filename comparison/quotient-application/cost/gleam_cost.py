import json
import subprocess
import sys
from pathlib import Path

from common import BASE_COUNT, GROWTH, RUN_TIMEOUT, all_equal, report

HARNESS = Path(__file__).resolve().parent / "gleam_cost"


def build_harness():
    process = subprocess.run(["gleam", "build", "--warnings-as-errors"], cwd=HARNESS, capture_output=True, text=True)
    if process.returncode != 0:
        raise SystemExit(f"gleam build failed:\n{process.stdout[-2000:]}{process.stderr[-2000:]}")
    code_paths = sorted(str(path) for path in (HARNESS / "build" / "dev" / "erlang").glob("*/ebin") if path.is_dir())
    if not code_paths:
        raise SystemExit("Gleam Erlang build produced no ebin directories")
    return code_paths


def measure(code_paths, count):
    command = ["erl", "-noshell"]
    for path in code_paths:
        command.extend(["-pa", path])
    command.extend(["-eval", "gleam_cost:main(), halt().", "-extra", str(count)])
    process = subprocess.run(command, capture_output=True, text=True, timeout=RUN_TIMEOUT)
    if process.returncode != 0 or not process.stdout.strip():
        raise SystemExit(f"measure {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["reductions"]


def main():
    code_paths = build_harness()
    repeat = 3
    small = [measure(code_paths, BASE_COUNT) / BASE_COUNT for _ in range(repeat)]
    large = [measure(code_paths, BASE_COUNT * GROWTH) / (BASE_COUNT * GROWTH) for _ in range(repeat)]
    if not all_equal(small) or not all_equal(large):
        print(f"reduction counts differ across runs: {small} {large}", file=sys.stderr)
        raise SystemExit(1)
    report("gleam", "BEAM reductions per application", small[0], large[0])


if __name__ == "__main__":
    main()
