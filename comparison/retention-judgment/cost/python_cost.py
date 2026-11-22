import gc
import json
import os
import subprocess
import sys
from pathlib import Path

from common import BASE_COUNT, CALLS, GROWTH, RUN_TIMEOUT, all_equal, member_name, report

PACKAGE = Path(__file__).resolve().parents[3] / "retention" / "python"
TOOL_ID = 3


def count_instructions(count):
    sys.path.insert(0, str(PACKAGE))
    from neco_quotient_retention import (
        Dematerialize,
        ErasureRequest,
        LiveMembership,
        Source,
        judge_erasure_by,
    )

    active_bases = {member_name("a", index) for index in range(count)}
    branch_roots = {member_name("r", index) for index in range(count)}
    future_uses = {member_name("f", index) for index in range(count)}
    outstanding_effects = {member_name("e", index) for index in range(count)}
    outstanding_signals = {member_name("s", index) for index in range(count)}
    membership = LiveMembership(
        active_basis=lambda basis: basis in active_bases,
        branch_root=lambda target: target in branch_roots,
        future_use=lambda target: target in future_uses,
        outstanding_effect=lambda target: target in outstanding_effects,
        outstanding_signal=lambda target: target in outstanding_signals,
    )
    requests = [
        ErasureRequest(f"t{step}", f"b{step}", [], []) for step in range(CALLS)
    ]
    recoverability = Source("source")
    monitoring = sys.monitoring
    counter = [0]

    def on_instruction(code, offset):
        counter[0] += 1

    monitoring.use_tool_id(TOOL_ID, "retention_judgment_cost")
    monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, on_instruction)
    dematerialized = 0
    gc.disable()
    try:
        monitoring.set_events(TOOL_ID, monitoring.events.INSTRUCTION)
        for request in requests:
            if isinstance(judge_erasure_by(request, membership, recoverability), Dematerialize):
                dematerialized += 1
        monitoring.set_events(TOOL_ID, 0)
    finally:
        monitoring.set_events(TOOL_ID, 0)
        monitoring.register_callback(TOOL_ID, monitoring.events.INSTRUCTION, None)
        monitoring.free_tool_id(TOOL_ID)
        gc.enable()
    if dematerialized != CALLS:
        raise SystemExit("judge_erasure_by did not dematerialize an absent target")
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
    small = [measure_in_process(BASE_COUNT) / CALLS for _ in range(repeat)]
    large = [measure_in_process(BASE_COUNT * GROWTH) / CALLS for _ in range(repeat)]
    if not all_equal(small) or not all_equal(large):
        print(f"instruction counts differ across runs: {small} {large}", file=sys.stderr)
        raise SystemExit(1)
    report("python", "bytecode instructions per judgment", small[0], large[0])


if __name__ == "__main__":
    main()
