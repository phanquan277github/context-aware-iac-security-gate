import math
import numpy as np

from evaluate_severity_baseline_v1 import (
    tie_aware_ndcg_at_k,
    spearman_priority,
)


def assert_close(a, b, eps=1e-12):
    if abs(a - b) > eps:
        raise AssertionError(
            f"{a} != {b}"
        )


# Perfect ranking.
v = tie_aware_ndcg_at_k(
    [3, 2, 1, 0],
    [4, 3, 2, 1],
    3,
)

assert_close(v, 1.0)


# Completely reversed ranking must be worse than perfect.
rev = tie_aware_ndcg_at_k(
    [3, 2, 1, 0],
    [1, 2, 3, 4],
    3,
)

if not 0.0 <= rev < 1.0:
    raise AssertionError(
        f"Unexpected reversed NDCG: {rev}"
    )


# Full score tie must be invariant to row order.
a = tie_aware_ndcg_at_k(
    [3, 2, 1, 0],
    [2, 2, 2, 2],
    3,
)

b = tie_aware_ndcg_at_k(
    [0, 3, 1, 2],
    [2, 2, 2, 2],
    3,
)

assert_close(a, b)


# Partial tied top group must also be permutation-invariant.
a = tie_aware_ndcg_at_k(
    [3, 2, 1, 0],
    [3, 3, 2, 1],
    3,
)

b = tie_aware_ndcg_at_k(
    [2, 3, 1, 0],
    [3, 3, 2, 1],
    3,
)

assert_close(a, b)


# Perfect Spearman priority ordering.
s = spearman_priority(
    [1, 2, 3, 4],
    [4, 3, 2, 1],
)

assert_close(s, 1.0)


# Reversed priority ordering.
s = spearman_priority(
    [1, 2, 3, 4],
    [1, 2, 3, 4],
)

assert_close(s, -1.0)


# Constant predictor -> standard Spearman undefined.
s = spearman_priority(
    [1, 2, 3, 4],
    [2, 2, 2, 2],
)

if not math.isnan(s):
    raise AssertionError(
        "Constant predictor must yield NaN Spearman."
    )


print(
    "Synthetic tie-aware metric tests: PASS"
)

print(
    "No real benchmark evaluation executed."
)
