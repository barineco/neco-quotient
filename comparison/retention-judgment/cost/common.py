import sys

BASE_COUNT = 1000
GROWTH = 10
RATIO_LIMIT = 2.0
RUN_TIMEOUT = 900
CALLS = 100


def member_name(prefix, index):
    return f"{prefix}{index}"


def report(language, quantity, small, large):
    ratio = large / small if small else (1.0 if large == 0 else float("inf"))
    print("language\tquantity\ts(n)\ts(10n)\tratio\tlimit")
    print(f"{language}\t{quantity}\t{small:.3f}\t{large:.3f}\t{ratio:.3f}\t{RATIO_LIMIT:.3f}", flush=True)
    if ratio > RATIO_LIMIT:
        print(
            f"{language}: s({BASE_COUNT * GROWTH}) / s({BASE_COUNT}) = {ratio:.3f} exceeds {RATIO_LIMIT}",
            file=sys.stderr,
        )
        raise SystemExit(1)
    print(f"{language}: s(10n) <= {RATIO_LIMIT} * s(n) holds ({ratio:.3f})")


def all_equal(samples):
    return all(sample == samples[0] for sample in samples)
