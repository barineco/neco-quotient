import json
import subprocess
from pathlib import Path

from common import CALLS, RUN_TIMEOUT, measure_all, report

PACKAGE = Path(__file__).resolve().parents[3] / "encoding" / "typescript"
MEASURE = Path(__file__).resolve().parent / "ts_cost" / "measure.mjs"
NODE_FLAGS = ["--no-opt", "--no-sparkplug", "--no-maglev"]


def build_package():
    process = subprocess.run(["npm", "run", "build"], cwd=PACKAGE, capture_output=True, text=True)
    if process.returncode != 0:
        raise SystemExit(f"npm run build failed:\n{process.stdout[-2000:]}{process.stderr[-2000:]}")


def measure(operation, count):
    process = subprocess.run(
        ["node", *NODE_FLAGS, str(MEASURE), operation, str(count), str(CALLS)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
        cwd=str(PACKAGE),
    )
    if process.returncode != 0:
        raise SystemExit(f"measure {operation} {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["blocks"]


def main():
    build_package()
    report("typescript", "executed block counts per operation (V8 precise coverage)", measure_all(measure, "typescript"))


if __name__ == "__main__":
    main()
