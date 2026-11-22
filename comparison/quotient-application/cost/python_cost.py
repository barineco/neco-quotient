import gc
import json
import os
import subprocess
import sys
from pathlib import Path

from common import BASE_COUNT, GROWTH, RUN_TIMEOUT, all_equal, key_name, report

PACKAGE = Path(__file__).resolve().parents[3] / "application" / "python"
TOOL_ID = 3


def count_instructions(count):
    sys.path.insert(0, str(PACKAGE))
    from neco_quotient_application import Value, apply, keyed_blocks_of

    keys = [key_name(index) for index in range(count)]
    built = keyed_blocks_of([(key, index) for index, key in enumerate(keys)])
    monitoring = sys.monitoring
    counter = [0]

    def on_instruction(code, offset):
        counter[0] += 1

    monitoring.use_tool_id(TOOL_ID, "quotient_application_cost")
    monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, on_instruction)
    found = 0
    gc.disable()
    try:
        monitoring.set_events(TOOL_ID, monitoring.events.INSTRUCTION)
        for step in range(count):
            if isinstance(apply(built, keys[step * 7919 % count]), Value):
                found += 1
        monitoring.set_events(TOOL_ID, 0)
    finally:
        monitoring.set_events(TOOL_ID, 0)
        monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, None)
        monitoring.free_tool_id(TOOL_ID)
        gc.enable()
    if found != count:
        raise SystemExit("apply did not return a value for a present key")
    return counter[0]


def measure_in_process(count):
    process = subprocess.run(
        [sys.executable, str(Path(__file__).resolve()), "--measure", str(count)],
        capture_output=True,
        text=True,
        timeout=RUN_TIMEOUT,
        env={**os.environ, "PYTHONHASHSEED": "0"},
    )
    if process.returncode != 0:
        raise SystemExit(f"measure {count} failed:\n{process.stderr[-2000:]}")
    return json.loads(process.stdout.strip().splitlines()[-1])["instructions"]


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--measure":
        count = int(sys.argv[2])
        print(json.dumps({"count": count, "instructions": count_instructions(count)}))
        return
    repeat = 2
    small = [measure_in_process(BASE_COUNT) / BASE_COUNT for _ in range(repeat)]
    large = [measure_in_process(BASE_COUNT * GROWTH) / (BASE_COUNT * GROWTH) for _ in range(repeat)]
    if not all_equal(small) or not all_equal(large):
        print(f"instruction counts differ across runs: {small} {large}", file=sys.stderr)
        raise SystemExit(1)
    report("python", "bytecode instructions per application", small[0], large[0])


if __name__ == "__main__":
    main()
