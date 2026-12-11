from pathlib import Path
import hashlib
import json
import math

import numpy as np
import pandas as pd


# ============================================================
# Severity Baseline Evaluator v1
#
# Frozen by D-023.
#
# IMPORTANT:
# - severity score = severity_numeric only
# - no contextual tie-breaking
# - no human-label tie-breaking
# - ties are evaluated directly by tie-aware expected DCG
# ============================================================


BENCHMARK = Path(
    "results/main_benchmark/benchmark_v1.csv"
)

FOLDS = Path(
    "results/main_benchmark/family_fold_manifest_v1.csv"
)

MAPPING = Path(
    "results/main_benchmark/severity_mapping_v1.csv"
)


OUT_DIR = Path(
    "results/main_baselines"
)

OUT_SCORES = OUT_DIR / (
    "severity_baseline_v1_scores.csv"
)

OUT_SCENARIOS = OUT_DIR / (
    "severity_baseline_v1_scenario_metrics.csv"
)

OUT_SUMMARY = OUT_DIR / (
    "severity_baseline_v1_summary.json"
)

OUT_SHA = OUT_DIR / (
    "severity_baseline_v1.sha256"
)


EXPECTED_HASHES = {
    str(BENCHMARK):
        "17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a",

    str(FOLDS):
        "b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a",

    str(MAPPING):
        "6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f",
}


def sha256(path):
    h = hashlib.sha256()

    with Path(path).open("rb") as f:
        for chunk in iter(
            lambda: f.read(1024 * 1024),
            b"",
        ):
            h.update(chunk)

    return h.hexdigest()


def verify_frozen_sources():
    for raw_path, expected in (
        EXPECTED_HASHES.items()
    ):
        path = Path(raw_path)

        if not path.exists():
            raise SystemExit(
                f"Missing frozen source: {path}"
            )

        actual = sha256(path)

        if actual != expected:
            raise SystemExit(
                "Frozen source hash mismatch:\n"
                f"{path}\n"
                f"expected={expected}\n"
                f"actual={actual}"
            )


def _gain(relevance):
    relevance = np.asarray(
        relevance,
        dtype=float,
    )

    return np.power(
        2.0,
        relevance,
    ) - 1.0


def _discount_for_positions(
    start_zero_based,
    end_zero_based_exclusive,
):
    # Rank positions are 1-based.
    positions = np.arange(
        start_zero_based + 1,
        end_zero_based_exclusive + 1,
        dtype=float,
    )

    return (
        1.0
        / np.log2(
            positions + 1.0
        )
    )


def dcg_at_k(
    relevance,
    k,
):
    relevance = np.asarray(
        relevance,
        dtype=float,
    )

    if k <= 0:
        raise ValueError(
            "k must be positive"
        )

    if relevance.size == 0:
        return 0.0

    rel = np.sort(
        relevance
    )[::-1]

    cutoff = min(
        int(k),
        int(rel.size),
    )

    gains = _gain(
        rel[:cutoff]
    )

    discounts = (
        _discount_for_positions(
            0,
            cutoff,
        )
    )

    return float(
        np.sum(
            gains * discounts
        )
    )


def tie_aware_predicted_dcg_at_k(
    relevance,
    scores,
    k,
):
    relevance = np.asarray(
        relevance,
        dtype=float,
    )

    scores = np.asarray(
        scores,
        dtype=float,
    )

    if relevance.size != scores.size:
        raise ValueError(
            "relevance and scores length mismatch"
        )

    if k <= 0:
        raise ValueError(
            "k must be positive"
        )

    n = int(
        relevance.size
    )

    if n == 0:
        return 0.0

    # Stable sort is used only to form equal-score
    # groups. Within-group input order has no effect
    # on the expected DCG calculation.
    order = np.argsort(
        -scores,
        kind="stable",
    )

    sorted_rel = relevance[
        order
    ]

    sorted_scores = scores[
        order
    ]

    cutoff = min(
        int(k),
        n,
    )

    dcg = 0.0
    start = 0

    while start < n and start < cutoff:

        end = start + 1

        while (
            end < n
            and
            sorted_scores[end]
            == sorted_scores[start]
        ):
            end += 1

        visible_end = min(
            end,
            cutoff,
        )

        # Under a genuine score tie, every item in
        # the tie group is equally likely to occupy
        # each position in that group.
        #
        # Expected gain at every tied position is
        # therefore the mean gain of the full group.
        group_mean_gain = float(
            np.mean(
                _gain(
                    sorted_rel[
                        start:end
                    ]
                )
            )
        )

        discounts = (
            _discount_for_positions(
                start,
                visible_end,
            )
        )

        dcg += (
            group_mean_gain
            * float(
                np.sum(
                    discounts
                )
            )
        )

        start = end

    return float(dcg)


def tie_aware_ndcg_at_k(
    relevance,
    scores,
    k,
):
    ideal = dcg_at_k(
        relevance,
        k,
    )

    if ideal == 0.0:
        return 0.0

    actual = (
        tie_aware_predicted_dcg_at_k(
            relevance,
            scores,
            k,
        )
    )

    value = float(
        actual / ideal
    )

    # Numerical safety.
    if value < -1e-12:
        raise ValueError(
            f"NDCG below zero: {value}"
        )

    if value > 1.0 + 1e-12:
        raise ValueError(
            f"NDCG above one: {value}"
        )

    return min(
        max(value, 0.0),
        1.0,
    )


def spearman_priority(
    human_rank,
    scores,
):
    human_rank = pd.Series(
        human_rank,
        dtype=float,
    )

    scores = pd.Series(
        scores,
        dtype=float,
    )

    if len(human_rank) < 2:
        return math.nan

    if scores.nunique() < 2:
        # Standard Spearman correlation is undefined
        # for a constant predictor.
        return math.nan

    if human_rank.nunique() < 2:
        return math.nan

    # Lower human_rank = greater priority.
    # Convert to a higher-is-better reference signal.
    human_priority = (
        -human_rank
    )

    x = human_priority.rank(
        method="average"
    )

    y = scores.rank(
        method="average"
    )

    value = x.corr(
        y,
        method="pearson",
    )

    if pd.isna(value):
        return math.nan

    return float(value)


def scenario_metrics(part):
    part = part.sort_values(
        "finding_display_order"
    ).copy()

    n = len(part)

    relevance = (
        part["relevance_grade"]
        .astype(float)
        .to_numpy()
    )

    scores = (
        part["severity_numeric"]
        .astype(float)
        .to_numpy()
    )

    human_rank = (
        part["human_rank"]
        .astype(float)
        .to_numpy()
    )

    ndcg3 = (
        tie_aware_ndcg_at_k(
            relevance,
            scores,
            3,
        )
        if n >= 3
        else math.nan
    )

    ndcg5 = (
        tie_aware_ndcg_at_k(
            relevance,
            scores,
            5,
        )
        if n >= 5
        else math.nan
    )

    spearman = (
        spearman_priority(
            human_rank,
            scores,
        )
    )

    return {
        "scenario_id":
            part["scenario_id"].iloc[0],

        "family_id":
            part["family_id"].iloc[0],

        "evaluation_fold":
            int(
                part[
                    "evaluation_fold"
                ].iloc[0]
            ),

        "scenario_size":
            int(n),

        "score_unique_count":
            int(
                pd.Series(
                    scores
                ).nunique()
            ),

        "has_score_ties":
            bool(
                pd.Series(
                    scores
                ).duplicated(
                    keep=False
                ).any()
            ),

        "all_scores_tied":
            bool(
                pd.Series(
                    scores
                ).nunique()
                == 1
            ),

        "ndcg_at_3":
            ndcg3,

        "ndcg_at_5":
            ndcg5,

        "spearman_priority":
            spearman,
    }


def finite_mean(series):
    values = pd.to_numeric(
        series,
        errors="coerce",
    )

    values = values[
        values.notna()
    ]

    if len(values) == 0:
        return None

    return float(
        values.mean()
    )


def main():
    verify_frozen_sources()

    benchmark = pd.read_csv(
        BENCHMARK,
        dtype=str,
    ).fillna("")

    mapping = pd.read_csv(
        MAPPING,
        dtype=str,
    ).fillna("")

    folds = pd.read_csv(
        FOLDS,
        dtype=str,
    ).fillna("")

    required_benchmark = {
        "scenario_id",
        "finding_id",
        "finding_display_order",
        "family_id",
        "check_id",
        "human_rank",
        "relevance_grade",
    }

    missing = (
        required_benchmark
        - set(
            benchmark.columns
        )
    )

    if missing:
        raise SystemExit(
            "Benchmark missing columns: "
            + ", ".join(
                sorted(missing)
            )
        )

    required_mapping = {
        "check_id",
        "severity_class",
        "severity_numeric",
    }

    missing = (
        required_mapping
        - set(
            mapping.columns
        )
    )

    if missing:
        raise SystemExit(
            "Mapping missing columns: "
            + ", ".join(
                sorted(missing)
            )
        )

    if mapping["check_id"].duplicated().any():
        raise SystemExit(
            "Duplicate check_id in severity mapping."
        )

    if folds["family_id"].duplicated().any():
        raise SystemExit(
            "Duplicate family_id in fold manifest."
        )

    data = benchmark.merge(
        mapping[
            [
                "check_id",
                "severity_class",
                "severity_numeric",
            ]
        ],
        on="check_id",
        how="left",
        validate="many_to_one",
    )

    if (
        data["severity_numeric"]
        .astype(str)
        .str.strip()
        .eq("")
        .any()
    ):
        raise SystemExit(
            "Unmapped benchmark finding detected."
        )

    data = data.merge(
        folds[
            [
                "family_id",
                "evaluation_fold",
            ]
        ],
        on="family_id",
        how="left",
        validate="many_to_one",
    )

    if (
        data["evaluation_fold"]
        .astype(str)
        .str.strip()
        .eq("")
        .any()
    ):
        raise SystemExit(
            "Finding missing evaluation fold."
        )

    if len(data) != 300:
        raise SystemExit(
            f"Expected 300 findings, got {len(data)}"
        )

    if data["finding_id"].nunique() != 300:
        raise SystemExit(
            "finding_id uniqueness failure."
        )

    if data["scenario_id"].nunique() != 40:
        raise SystemExit(
            "Expected 40 scenarios."
        )

    # --------------------------------------------------------
    # Row-level baseline scores
    # --------------------------------------------------------

    score_output = data[
        [
            "scenario_id",
            "finding_id",
            "finding_display_order",
            "family_id",
            "evaluation_fold",
            "check_id",
            "severity_class",
            "severity_numeric",
        ]
    ].copy()

    score_output = score_output.rename(
        columns={
            "severity_numeric":
                "baseline_score"
        }
    )

    score_output["baseline_name"] = (
        "study-defined severity-only baseline"
    )

    score_output["mapping_version"] = (
        "phase4-severity-mapping-v1"
    )

    # --------------------------------------------------------
    # Scenario-level metrics
    # --------------------------------------------------------

    scenario_rows = []

    for _, part in data.groupby(
        "scenario_id",
        sort=True,
    ):
        scenario_rows.append(
            scenario_metrics(
                part
            )
        )

    scenario_df = pd.DataFrame(
        scenario_rows
    ).sort_values(
        "scenario_id"
    ).reset_index(
        drop=True
    )

    if len(scenario_df) != 40:
        raise SystemExit(
            "Expected exactly 40 scenario metrics."
        )

    ndcg3_eligible = int(
        scenario_df[
            "ndcg_at_3"
        ].notna().sum()
    )

    ndcg5_eligible = int(
        scenario_df[
            "ndcg_at_5"
        ].notna().sum()
    )

    spearman_defined = int(
        scenario_df[
            "spearman_priority"
        ].notna().sum()
    )

    # --------------------------------------------------------
    # Fold diagnostics
    #
    # Overall performance is NOT the unweighted mean of
    # fold means because fold scenario counts differ.
    # Overall macro metrics use all eligible scenarios
    # directly with one equal weight per scenario.
    # --------------------------------------------------------

    fold_rows = []

    for fold, part in (
        scenario_df.groupby(
            "evaluation_fold",
            sort=True,
        )
    ):
        fold_rows.append(
            {
                "evaluation_fold":
                    int(fold),

                "scenario_count":
                    int(len(part)),

                "ndcg_at_3_macro":
                    finite_mean(
                        part["ndcg_at_3"]
                    ),

                "ndcg_at_5_macro":
                    finite_mean(
                        part["ndcg_at_5"]
                    ),

                "ndcg_at_5_eligible":
                    int(
                        part[
                            "ndcg_at_5"
                        ].notna().sum()
                    ),

                "spearman_macro_defined":
                    finite_mean(
                        part[
                            "spearman_priority"
                        ]
                    ),

                "spearman_defined":
                    int(
                        part[
                            "spearman_priority"
                        ].notna().sum()
                    ),
            }
        )

    summary = {
        "baseline_id":
            "phase4-severity-baseline-v1",

        "evaluation_protocol":
            "phase4-severity-evaluation-v1",

        "baseline_score":
            "severity_numeric",

        "tie_policy": {
            "score_ties_preserved":
                True,

            "tie_breaker":
                None,

            "ndcg":
                "expected DCG across all permutations "
                "within equal-score groups",
        },

        "population": {
            "findings":
                int(len(data)),

            "scenarios":
                int(
                    data[
                        "scenario_id"
                    ].nunique()
                ),

            "families":
                int(
                    data[
                        "family_id"
                    ].nunique()
                ),
        },

        "metrics": {
            "primary":
                "NDCG@3",

            "secondary": [
                "NDCG@5",
                "Spearman priority correlation",
            ],

            "ndcg_at_3": {
                "eligible_scenarios":
                    ndcg3_eligible,

                "macro_mean":
                    finite_mean(
                        scenario_df[
                            "ndcg_at_3"
                        ]
                    ),
            },

            "ndcg_at_5": {
                "eligible_scenarios":
                    ndcg5_eligible,

                "macro_mean":
                    finite_mean(
                        scenario_df[
                            "ndcg_at_5"
                        ]
                    ),
            },

            "spearman_priority": {
                "defined_scenarios":
                    spearman_defined,

                "undefined_scenarios":
                    int(
                        len(scenario_df)
                        - spearman_defined
                    ),

                "macro_mean_defined_only":
                    finite_mean(
                        scenario_df[
                            "spearman_priority"
                        ]
                    ),

                "constant_prediction_policy":
                    "undefined/NA; never imputed to zero",
            },
        },

        "aggregation": {
            "primary_summary":
                "unweighted macro mean over eligible scenarios",

            "fold_means":
                "diagnostic only",

            "overall_is_not_mean_of_fold_means":
                True,
        },

        "fold_summary":
            fold_rows,

        "experiment_note":
            "Baseline requires no fitting. D-021 folds are "
            "used to preserve the same outer evaluation "
            "partitioning and reporting structure used by "
            "subsequent methods.",
    }

    OUT_DIR.mkdir(
        parents=True,
        exist_ok=True,
    )

    score_output.to_csv(
        OUT_SCORES,
        index=False,
        lineterminator="\n",
    )

    scenario_df.to_csv(
        OUT_SCENARIOS,
        index=False,
        lineterminator="\n",
    )

    OUT_SUMMARY.write_text(
        json.dumps(
            summary,
            indent=2,
            sort_keys=True,
        )
        + "\n",
        encoding="utf-8",
    )

    checksum_text = (
        f"{sha256(OUT_SCORES)}  {OUT_SCORES}\n"
        f"{sha256(OUT_SCENARIOS)}  {OUT_SCENARIOS}\n"
        f"{sha256(OUT_SUMMARY)}  {OUT_SUMMARY}\n"
    )

    OUT_SHA.write_text(
        checksum_text,
        encoding="utf-8",
    )

    print()
    print("=" * 80)
    print("SEVERITY BASELINE V1 EVALUATION COMPLETE")
    print("=" * 80)

    print(
        f"Findings: {len(data)}"
    )

    print(
        "Scenarios:",
        data["scenario_id"].nunique(),
    )

    print(
        "Families:",
        data["family_id"].nunique(),
    )

    print(
        "NDCG@3 eligible:",
        ndcg3_eligible,
    )

    print(
        "NDCG@5 eligible:",
        ndcg5_eligible,
    )

    print(
        "Spearman defined:",
        spearman_defined,
    )

    print(
        "NDCG@3 macro:",
        summary[
            "metrics"
        ][
            "ndcg_at_3"
        ][
            "macro_mean"
        ],
    )

    print(
        "NDCG@5 macro:",
        summary[
            "metrics"
        ][
            "ndcg_at_5"
        ][
            "macro_mean"
        ],
    )

    print(
        "Spearman macro "
        "(defined scenarios only):",
        summary[
            "metrics"
        ][
            "spearman_priority"
        ][
            "macro_mean_defined_only"
        ],
    )


if __name__ == "__main__":
    main()
