import json
import subprocess
import sys
from pathlib import Path

from common import BASE_COUNT, CALLS, GROWTH, RUN_TIMEOUT, all_equal, report

PACKAGE = Path(__file__).resolve().parents[3] / "retention" / "typescript"
MEASURE = Path(__file__).resolve().parent / "ts_cost" / "measure.mjs"
NODE_FLAGS = ["--no-opt", "--no-sparkplug", "--no-maglev"]


def build_package():
    process = subprocess.run(["npm", "run", "build"], cwd=PACKAGE, capture_output=True, text=True)
    if process.returncode != 0:
        raise SystemExit(f"npm run build failed:\n{process.stdout[-2000:]}{process.stderr[-2000:]}")


def measure(count):
    process = subprocess.run(
        ["node", *NODE_FLAGS, str(MEASURE), str(count), str(CALLS)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
        cwd=str(PACKAGE),
    )
    if process.returncode != 0:
        raise SystemExit(f"measure {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["blocks"]


def main():
    build_package()
    repeat = 2
    small = [measure(BASE_COUNT) / CALLS for _ in range(repeat)]
    large = [measure(BASE_COUNT * GROWTH) / CALLS for _ in range(repeat)]
    if not all_equal(small) or not all_equal(large):
        print(f"block counts differ across runs: {small} {large}", file=sys.stderr)
        raise SystemExit(1)
    report("typescript", "executed block counts per judgment (V8 precise coverage)", small[0], large[0])


if __name__ == "__main__":
    main()
