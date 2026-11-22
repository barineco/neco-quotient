import json
import subprocess
from pathlib import Path

from common import BASE_COUNT, CALLS, GROWTH, OPERATIONS, RUN_TIMEOUT, measure_all, report

GUEST = Path(__file__).resolve().parent / "rust_cost"
WASMTIME_VERSION = "wasmtime 50.0.1"
OPERATION_CODE = {name: code for code, name in enumerate(OPERATIONS)}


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
        if message.get("reason") == "compiler-artifact" and message.get("target", {}).get("name") == "canonical_encoding_cost":
            wasm = [name for name in message.get("filenames", []) if name.endswith(".wasm")]
            if wasm:
                return Path(wasm[-1])
    raise SystemExit("cargo build produced no canonical_encoding_cost.wasm")


def check_wasmtime():
    version = subprocess.run(["wasmtime", "--version"], capture_output=True, text=True, check=True).stdout
    if not version.startswith(WASMTIME_VERSION):
        raise SystemExit(f"expected {WASMTIME_VERSION}, found {version.strip()}")


def completes(wasm, fuel, operation, count, execute):
    process = subprocess.run(
        [
            "wasmtime", "run", "-W", f"fuel={fuel}", "--invoke", "run", str(wasm),
            str(OPERATION_CODE[operation]), str(count), str(CALLS), str(execute),
        ],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
    )
    if process.returncode == 0:
        if process.stdout.strip() != "0":
            raise SystemExit(f"{operation}({count}) reported failures: {process.stdout.strip()}")
        return True
    if "all fuel consumed" in process.stderr:
        return False
    raise SystemExit(f"{operation}({count}) failed:\n{process.stderr[-2000:]}")


def least_fuel(wasm, operation, count, execute):
    failing = 0
    passing = 1 << 20
    while not completes(wasm, passing, operation, count, execute):
        failing = passing
        passing *= 2
    while passing - failing > 1:
        middle = (failing + passing) // 2
        if completes(wasm, middle, operation, count, execute):
            passing = middle
        else:
            failing = middle
    return passing


def main():
    check_wasmtime()
    wasm = build_guest()

    def measure_one(operation, count):
        prepared = least_fuel(wasm, operation, count, 0)
        total = least_fuel(wasm, operation, count, 1)
        return total - prepared

    report("rust", "wasmtime fuel per operation", measure_all(measure_one, "rust"))


if __name__ == "__main__":
    main()
