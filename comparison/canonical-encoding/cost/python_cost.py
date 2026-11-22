import gc
import json
import os
import subprocess
import sys
from pathlib import Path

from common import (
    CALLS,
    RUN_TIMEOUT,
    array_text,
    key_text,
    measure_all,
    report,
    scattered,
)

PACKAGE = Path(__file__).resolve().parents[3] / "encoding" / "python"
TOOL_ID = 3


def count_instructions(operation, count):
    sys.path.insert(0, str(PACKAGE))
    from neco_quotient_encoding import (
        Err,
        JsonArray,
        JsonNull,
        JsonObject,
        JsonString,
        canonical_bytes,
        decode_canonical,
        normalize_residuals,
    )

    array = JsonArray(tuple(JsonString(array_text(index)) for index in range(count)))
    obj = JsonObject(tuple((key_text(scattered(index, count)), JsonNull()) for index in range(count)))
    residuals = [JsonString(array_text(scattered(index, count))) for index in range(count)]
    array_bytes = canonical_bytes(array).value
    object_bytes = canonical_bytes(obj).value
    calls = {
        "canonical_bytes_array": lambda: canonical_bytes(array),
        "canonical_bytes_object": lambda: canonical_bytes(obj),
        "decode_canonical_array": lambda: decode_canonical(array_bytes),
        "decode_canonical_object": lambda: decode_canonical(object_bytes),
        "normalize_residuals": lambda: normalize_residuals(residuals),
    }
    call = calls[operation]
    monitoring = sys.monitoring
    counter = [0]

    def on_instruction(code, offset):
        counter[0] += 1

    results = []
    monitoring.use_tool_id(TOOL_ID, "canonical_encoding_cost")
    monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, on_instruction)
    gc.disable()
    try:
        monitoring.set_events(TOOL_ID, monitoring.events.INSTRUCTION)
        for _ in range(CALLS):
            results.append(call())
        monitoring.set_events(TOOL_ID, 0)
    finally:
        monitoring.set_events(TOOL_ID, 0)
        monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, None)
        monitoring.free_tool_id(TOOL_ID)
        gc.enable()
    if any(isinstance(result, Err) for result in results):
        raise SystemExit(f"{operation} returned a failure")
    if operation == "normalize_residuals" and len(results[0].value) != count:
        raise SystemExit("normalize_residuals lost an element")
    return counter[0]


def measure_in_process(operation, count):
    process = subprocess.run(
        [sys.executable, str(Path(__file__).resolve()), "--measure", operation, str(count)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
        env={**os.environ, "PYTHONHASHSEED": "0"},
    )
    if process.returncode != 0:
        raise SystemExit(f"measure {operation} {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["instructions"]


def main():
    if len(sys.argv) == 4 and sys.argv[1] == "--measure":
        operation, count = sys.argv[2], int(sys.argv[3])
        print(json.dumps({"operation": operation, "count": count, "instructions": count_instructions(operation, count)}))
        return
    report("python", "bytecode instructions per operation", measure_all(measure_in_process, "python"))


if __name__ == "__main__":
    main()
