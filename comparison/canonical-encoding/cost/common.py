import sys

BASE_COUNT = 1000
GROWTH = 10
RUN_TIMEOUT = 900
CALLS = 2
SCATTER = 7919

OPERATIONS = [
    "canonical_bytes_array",
    "canonical_bytes_object",
    "decode_canonical_array",
    "decode_canonical_object",
    "normalize_residuals",
]

LINEAR = (8.0, 12.0)
SORTING = (8.0, 16.0)
LIMITS = {
    "canonical_bytes_array": LINEAR,
    "canonical_bytes_object": SORTING,
    "decode_canonical_array": LINEAR,
    "decode_canonical_object": SORTING,
    "normalize_residuals": SORTING,
}


def scattered(index, count):
    return (index * SCATTER) % count


def array_text(index):
    return f"v{index:06d}"


def key_text(index):
    return f"k{index:06d}"


def ratio_of(small, large):
    return large / small if small else (1.0 if large == 0 else float("inf"))


def report(language, quantity, results):
    print("language\tquantity\toperation\ts(n)\ts(10n)\tratio\tlower\tupper")
    failed = []
    for operation in OPERATIONS:
        small, large = results[operation]
        lower, upper = LIMITS[operation]
        ratio = ratio_of(small, large)
        print(
            f"{language}\t{quantity}\t{operation}\t{small:.3f}\t{large:.3f}\t{ratio:.3f}\t{lower:.1f}\t{upper:.1f}",
            flush=True,
        )
        if not lower <= ratio <= upper:
            failed.append((operation, ratio, lower, upper))
    for operation, ratio, lower, upper in failed:
        print(
            f"{language}: {operation}: s({BASE_COUNT * GROWTH}) / s({BASE_COUNT}) = {ratio:.3f} is outside [{lower}, {upper}]",
            file=sys.stderr,
        )
    if failed:
        raise SystemExit(1)
    print(f"{language}: every operation ratio is within its range")


def all_equal(samples):
    return all(sample == samples[0] for sample in samples)


def measure_all(measure_one, language):
    repeat = 2
    results = {}
    for operation in OPERATIONS:
        small = [measure_one(operation, BASE_COUNT) / CALLS for _ in range(repeat)]
        large = [measure_one(operation, BASE_COUNT * GROWTH) / CALLS for _ in range(repeat)]
        if not all_equal(small) or not all_equal(large):
            print(f"{language}: {operation}: counts differ across runs: {small} {large}", file=sys.stderr)
            raise SystemExit(1)
        results[operation] = (small[0], large[0])
    return results
