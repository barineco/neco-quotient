import json
import subprocess
import sys
from pathlib import Path

from common import BASE_COUNT, GROWTH, RATIO_LIMIT, RUN_TIMEOUT, report

GUEST = Path(__file__).resolve().parent / "rust_cost"
WASMTIME_VERSION = "wasmtime 50.0.1"


def build_guest():
    process = subprocess.run(
        ["cargo", "build", "--locked", "--release", "--target", "wasm32-unknown-unknown", "--message-format=json"],
        cwd=GUEST,
        capture_output=True,
        text=True,
    )
    if process.returncode != 0:
        raise SystemExit(f"cargo build failed:\n{process.stderr[-2000:]}")
    for message in map(json.loads, process.stdout.splitlines()):
        if message.get("reason") == "compiler-artifact" and message.get("target", {}).get("name") == "quotient_application_cost":
            wasm = [name for name in message.get("filenames", []) if name.endswith(".wasm")]
            if wasm:
                return Path(wasm[-1])
    raise SystemExit("cargo build produced no quotient_application_cost.wasm")


def check_wasmtime():
    version = subprocess.run(["wasmtime", "--version"], capture_output=True, text=True, check=True).stdout
    if not version.startswith(WASMTIME_VERSION):
        raise SystemExit(f"expected {WASMTIME_VERSION}, found {version.strip()}")


def completes(wasm, fuel, count, steps):
    process = subprocess.run(
        ["wasmtime", "run", "-W", f"fuel={fuel}", "--invoke", "run", str(wasm), str(count), str(steps)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
    )
    if process.returncode == 0:
        return True
    if "all fuel consumed" in process.stderr:
        return False
    raise SystemExit(f"run({count}, {steps}) failed:\n{process.stderr[-2000:]}")


def least_fuel(wasm, count, steps):
    failing = 0
    passing = 1 << 20
    while not completes(wasm, passing, count, steps):
        failing = passing
        passing *= 2
    while passing - failing > 1:
        middle = (failing + passing) // 2
        if completes(wasm, middle, count, steps):
            passing = middle
        else:
            failing = middle
    return passing


def per_application(wasm, count):
    prepared = least_fuel(wasm, count, 0)
    total = least_fuel(wasm, count, count)
    return (total - prepared) / count


def main():
    check_wasmtime()
    wasm = build_guest()
    repeat = 2
    small = [per_application(wasm, BASE_COUNT) for _ in range(repeat)]
    large = [per_application(wasm, BASE_COUNT * GROWTH) for _ in range(repeat)]
    if any(sample != small[0] for sample in small) or any(sample != large[0] for sample in large):
        print(f"fuel differs across runs: {small} {large}", file=sys.stderr)
        raise SystemExit(1)
    report("rust", "wasmtime fuel per application", small[0], large[0])


if __name__ == "__main__":
    main()
