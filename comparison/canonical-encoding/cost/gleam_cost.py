import json
import subprocess
from pathlib import Path

from common import CALLS, RUN_TIMEOUT, measure_all, report

HARNESS = Path(__file__).resolve().parent / "gleam_cost"
HEAP_WORDS = "100000000"


def build_harness():
    process = subprocess.run(["gleam", "build", "--warnings-as-errors"], cwd=HARNESS, capture_output=True, text=True)
    if process.returncode != 0:
        raise SystemExit(f"gleam build failed:\n{process.stdout[-2000:]}{process.stderr[-2000:]}")
    code_paths = sorted(str(path) for path in (HARNESS / "build" / "dev" / "erlang").glob("*/ebin") if path.is_dir())
    if not code_paths:
        raise SystemExit("Gleam Erlang build produced no ebin directories")
    return code_paths


def measure(code_paths, operation, count):
    command = ["erl", "-noshell", "+hms", HEAP_WORDS, "+hmbs", HEAP_WORDS]
    for path in code_paths:
        command.extend(["-pa", path])
    command.extend(["-eval", "gleam_cost:main(), halt().", "-extra", operation, str(count), str(CALLS)])
    process = subprocess.run(command, capture_output=True, text=True, timeout=RUN_TIMEOUT)
    if process.returncode != 0 or not process.stdout.strip():
        raise SystemExit(f"measure {operation} {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["reductions"]


def main():
    code_paths = build_harness()
    results = measure_all(lambda operation, count: measure(code_paths, operation, count), "gleam")
    report("gleam", "BEAM reductions per operation", results)


if __name__ == "__main__":
    main()
