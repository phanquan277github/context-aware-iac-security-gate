"""Frozen D-026 contextual-baseline evaluator.

Importing this module and running its synthetic tests never reads benchmark
rows or writes result artifacts. Real execution requires --run-real in D-027.
"""

import argparse
import csv
from collections import defaultdict
from fractions import Fraction
import hashlib
import json
import math
from pathlib import Path
import sys

REPO = Path(__file__).resolve().parent.parent
if str(REPO) not in sys.path:
    sys.path.insert(0, str(REPO))

from scripts.evaluate_severity_baseline_v1 import (  # noqa: E402
    spearman_priority,
    tie_aware_ndcg_at_k,
)


POLICY_PATH = Path("results/main_benchmark/contextual_baseline_policy_v1.json")
BENCHMARK = Path("results/main_benchmark/benchmark_v1.csv")
FOLDS = Path("results/main_benchmark/family_fold_manifest_v1.csv")
MAPPING = Path("results/main_benchmark/severity_mapping_v1.csv")
OUT_DIR = Path("results/main_baselines")
OUT_SCORES = OUT_DIR / "contextual_baseline_v1_scores.csv"
OUT_SCENARIOS = OUT_DIR / "contextual_baseline_v1_scenario_metrics.csv"
OUT_SUMMARY = OUT_DIR / "contextual_baseline_v1_summary.json"
OUT_SHA = OUT_DIR / "contextual_baseline_v1.sha256"

EXPECTED_HASHES = {
    "results/main_annotation/annotation_v1.csv":
        "ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d",
    "results/main_annotation/phase4_derived_targets_v1.csv":
        "74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde",
    str(BENCHMARK):
        "17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a",
    str(FOLDS):
        "b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a",
    str(MAPPING):
        "6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f",
    str(POLICY_PATH):
        "b604f4d7dd2293b99adf4a903aec0f21968b54ded8ac03f074eea8757d137091",
    "results/main_context_features/features_v1.csv":
        "67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164",
    "dataset/main/context/phase4_scenario_context_v1.csv":
        "e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a",
    "docs/phase4_contextual_baseline_v1.md":
        "b78bb2fc8e4f28a3ab51c398c5f2d4b165b41355880b73aa5ce3060c3a0ca050",
    "scripts/evaluate_severity_baseline_v1.py":
        "27577a413833c679f92c8592bc28b75c9debedd90d939150aac540d0822a5b9f",
    "docs/phase4_severity_evaluation_v1.md":
        "8c84e6cd0aab705deffb585221627e9a71623a8151f57486d063e73e40e6926a",
}

SCORING_DOMAINS = {
    "severity_numeric": {"1", "2", "3", "4"},
    "internet_exposure": {"yes", "no", "unknown", "not_applicable"},
    "public_access": {"yes", "no", "unknown", "not_applicable"},
    "reachability": {"internal", "internet", "unknown", "not_applicable"},
    "privilege_impact": {"0", "1", "2", "3", "unknown", "not_applicable"},
    "wildcard_action": {"yes", "no", "unknown", "not_applicable"},
    "wildcard_resource": {"yes", "no", "unknown", "not_applicable"},
    "encryption_missing": {"yes", "no", "unknown", "not_applicable"},
    "logging_missing": {"yes", "no", "unknown", "not_applicable"},
    "environment": {"dev", "prod"},
    "asset_criticality": {"low", "high"},
    "data_sensitivity": {"low", "high"},
}
VARIANTS = ("primary", "sensitivity_a", "sensitivity_b")
SCORE_COLUMNS = {
    "primary": "contextual_score_primary",
    "sensitivity_a": "contextual_score_sens_a",
    "sensitivity_b": "contextual_score_sens_b",
}


def sha256(path):
    h = hashlib.sha256()
    with (REPO / path).open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_frozen_sources():
    for path, expected in EXPECTED_HASHES.items():
        if not (REPO / path).is_file():
            raise ValueError(f"Missing frozen source: {path}")
        actual = sha256(path)
        if actual != expected:
            raise ValueError(
                f"Frozen source mismatch: {path}; expected={expected}; actual={actual}"
            )


def load_policy():
    policy = json.loads((REPO / POLICY_PATH).read_text(encoding="utf-8"))
    if policy["policy_version"] != "contextual-baseline-v1":
        raise ValueError("Unexpected D-025 policy version")
    if set(policy["allowed_scoring_inputs"]) != set(SCORING_DOMAINS):
        raise ValueError("D-025 scoring input set differs from frozen schema")
    if policy["scores"]["primary"]["role"] != "primary":
        raise ValueError("Primary policy identity changed")
    for name in VARIANTS[1:]:
        if policy["scores"][name]["role"] != "secondary_robustness_only":
            raise ValueError(f"Robustness policy identity changed: {name}")
    return policy


def _validated_vector(row):
    """Project only frozen scoring inputs; extra reporting fields are ignored."""
    vector = {}
    for field, domain in SCORING_DOMAINS.items():
        if field not in row:
            raise ValueError(f"Missing scoring input: {field}")
        raw = row[field]
        if isinstance(raw, bool):
            raise ValueError(f"Invalid scoring input: {field}={raw!r}")
        value = str(raw)
        if value not in domain:
            raise ValueError(f"Invalid scoring input: {field}={raw!r}")
        vector[field] = value
    return vector


def score_vector(row, policy):
    """D-025 only. Labels, identifiers, folds and result fields are never read."""
    x = _validated_vector(row)
    s = Fraction(int(x["severity_numeric"]), 4)
    direct_public = int(
        x["internet_exposure"] == "yes" or x["public_access"] == "yes"
    )
    internet_path = int(
        x["reachability"] == "internet" and direct_public == 0
    )
    privilege_level = (
        Fraction(int(x["privilege_impact"]), 3)
        if x["privilege_impact"] in {"0", "1", "2", "3"}
        else Fraction(0)
    )
    iam_strength = max(
        privilege_level,
        int(x["wildcard_action"] == "yes"),
        int(x["wildcard_resource"] == "yes"),
    )
    encryption_gap = int(x["encryption_missing"] == "yes")
    logging_gap = int(x["logging_missing"] == "yes")
    t = max(
        direct_public,
        Fraction(1, 2) * internet_path,
        iam_strength,
        encryption_gap,
        logging_gap,
    )
    e = int(x["environment"] == "prod")
    a = int(x["asset_criticality"] == "high")
    d = int(x["data_sensitivity"] == "high")
    m = max(
        direct_public * Fraction(e + a + d, 3),
        Fraction(1, 2) * internet_path * Fraction(e + a + d, 3),
        iam_strength * Fraction(e + a, 2),
        encryption_gap * d,
        logging_gap * Fraction(e + a, 2),
    )

    scores = {}
    for variant in VARIANTS:
        weights = policy["scores"][variant]
        score = (
            Fraction(str(weights["S"])) * s
            + Fraction(str(weights["T"])) * t
            + Fraction(str(weights["M"])) * m
        )
        value = float(score)
        if not math.isfinite(value) or not 0.0 <= value <= 1.0:
            raise ValueError(f"Non-finite or out-of-range {variant} score")
        scores[variant] = value
    return {
        "S": float(s),
        "T": float(t),
        "M": float(m),
        "direct_public": direct_public,
        "internet_path": internet_path,
        "iam_strength": float(iam_strength),
        "scores": scores,
    }


def scenario_metrics(relevance, human_rank, scores):
    """Mirror D-023 metrics; score and label arrays are joined only here."""
    n = len(scores)
    if len(relevance) != n or len(human_rank) != n or n == 0:
        raise ValueError("Scenario metric input length mismatch")
    if not all(
        isinstance(v, (int, float)) and not isinstance(v, bool)
        and math.isfinite(v) and v in (0, 1, 2, 3)
        for v in relevance
    ):
        raise ValueError("Invalid relevance grade")
    if sorted(human_rank) != list(range(1, n + 1)):
        raise ValueError("Invalid scenario human ranks")
    if not all(math.isfinite(v) and 0.0 <= v <= 1.0 for v in scores):
        raise ValueError("Invalid contextual scores")

    ndcg3 = tie_aware_ndcg_at_k(relevance, scores, 3) if n >= 3 else None
    ndcg5 = tie_aware_ndcg_at_k(relevance, scores, 5) if n >= 5 else None
    spearman = spearman_priority(human_rank, scores)
    if math.isnan(spearman):
        spearman = None
    for value in (ndcg3, ndcg5, spearman):
        if value is not None and not math.isfinite(value):
            raise ValueError("Non-finite defined scenario metric")
    return {
        "scenario_size": n,
        "ndcg_at_3": ndcg3,
        "ndcg_at_5": ndcg5,
        "spearman_priority": spearman,
        "score_unique_count": len(set(scores)),
        "has_score_ties": len(set(scores)) < n,
        "all_scores_tied": len(set(scores)) == 1,
    }


def macro_defined(scenario_rows, field):
    """Unweighted mean of defined scenario metrics, never fold means."""
    values = [row[field] for row in scenario_rows if row[field] is not None]
    if not values:
        return None
    if not all(math.isfinite(value) for value in values):
        raise ValueError(f"Non-finite defined value in {field}")
    return math.fsum(values) / len(values)


def summarize_variant(rows):
    """Overall and fold diagnostics from scenario-level rows."""
    folds = defaultdict(list)
    for row in rows:
        folds[row["evaluation_fold"]].append(row)
    fold_rows = []
    for fold in sorted(folds):
        part = folds[fold]
        fold_rows.append({
            "evaluation_fold": fold,
            "scenario_count": len(part),
            "ndcg_at_3_macro": macro_defined(part, "ndcg_at_3"),
            "ndcg_at_5_macro": macro_defined(part, "ndcg_at_5"),
            "ndcg_at_5_eligible": sum(
                row["ndcg_at_5"] is not None for row in part
            ),
            "spearman_macro_defined": macro_defined(part, "spearman_priority"),
            "spearman_defined": sum(
                row["spearman_priority"] is not None for row in part
            ),
        })
    return {
        "scenario_count": len(rows),
        "ndcg_at_3": {
            "eligible_scenarios": sum(row["ndcg_at_3"] is not None for row in rows),
            "macro_mean": macro_defined(rows, "ndcg_at_3"),
        },
        "ndcg_at_5": {
            "eligible_scenarios": sum(row["ndcg_at_5"] is not None for row in rows),
            "macro_mean": macro_defined(rows, "ndcg_at_5"),
        },
        "spearman_priority": {
            "defined_scenarios": sum(
                row["spearman_priority"] is not None for row in rows
            ),
            "undefined_scenarios": sum(
                row["spearman_priority"] is None for row in rows
            ),
            "macro_mean_defined_only": macro_defined(rows, "spearman_priority"),
        },
        "fold_diagnostics_only": fold_rows,
    }


def _read_csv(path):
    with (REPO / path).open(newline="", encoding="utf-8") as stream:
        reader = csv.DictReader(stream)
        return list(reader)


def _unique_mapping(rows, key, value):
    result = {}
    for row in rows:
        k = row[key]
        if not k or k in result:
            raise ValueError(f"Missing or duplicate {key}")
        result[k] = row[value]
    return result


def execute_real_benchmark():
    """D-027-only path. Never called by import or synthetic tests."""
    verify_frozen_sources()
    policy = load_policy()
    benchmark = _read_csv(BENCHMARK)
    mapping = _unique_mapping(_read_csv(MAPPING), "check_id", "severity_numeric")
    folds = _unique_mapping(_read_csv(FOLDS), "family_id", "evaluation_fold")
    if len(benchmark) != 300:
        raise ValueError(f"Expected 300 benchmark findings; got {len(benchmark)}")
    if len({r["finding_id"] for r in benchmark}) != 300:
        raise ValueError("Finding identity is not unique")
    if len({r["scenario_id"] for r in benchmark}) != 40:
        raise ValueError("Expected 40 scenarios")
    if len({r["family_id"] for r in benchmark}) != 10:
        raise ValueError("Expected 10 families")

    # Build every prediction without passing any label/target field to scorer.
    scored = []
    for row in benchmark:
        if row["check_id"] not in mapping or row["family_id"] not in folds:
            raise ValueError("Unmapped severity or family fold")
        inputs = {name: row[name] for name in SCORING_DOMAINS
                  if name != "severity_numeric"}
        inputs["severity_numeric"] = mapping[row["check_id"]]
        result = score_vector(inputs, policy)
        scored.append({
            "scenario_id": row["scenario_id"],
            "finding_id": row["finding_id"],
            "family_id": row["family_id"],
            "evaluation_fold": folds[row["family_id"]],
            "scores": result["scores"],
            "relevance_grade": int(row["relevance_grade"]),
            "human_rank": int(row["human_rank"]),
        })

    groups = defaultdict(list)
    for row in scored:
        groups[row["scenario_id"]].append(row)
    if len(groups) != 40:
        raise ValueError("Scenario grouping changed")
    scenario_rows = []
    for scenario_id in sorted(groups):
        part = groups[scenario_id]
        if len({r["family_id"] for r in part}) != 1:
            raise ValueError("Scenario spans multiple families")
        if len({r["evaluation_fold"] for r in part}) != 1:
            raise ValueError("Scenario spans multiple folds")
        for variant in VARIANTS:
            metric = scenario_metrics(
                [r["relevance_grade"] for r in part],
                [r["human_rank"] for r in part],
                [r["scores"][variant] for r in part],
            )
            scenario_rows.append({
                "variant": variant,
                "scenario_id": scenario_id,
                "family_id": part[0]["family_id"],
                "evaluation_fold": int(part[0]["evaluation_fold"]),
                **metric,
            })
    if len(scenario_rows) != 120:
        raise ValueError("Expected 40 scenarios for each of 3 variants")

    summaries = {
        variant: summarize_variant(
            [row for row in scenario_rows if row["variant"] == variant]
        )
        for variant in VARIANTS
    }
    for variant, summary in summaries.items():
        if summary["ndcg_at_3"]["eligible_scenarios"] != 40:
            raise ValueError(f"Unexpected NDCG@3 coverage for {variant}")
        if summary["ndcg_at_5"]["eligible_scenarios"] != 20:
            raise ValueError(f"Unexpected NDCG@5 coverage for {variant}")

    # Persist only after every source, score, metric and population check passes.
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    score_fields = [
        "scenario_id", "finding_id", "family_id", "evaluation_fold",
        "contextual_score_primary", "contextual_score_sens_a",
        "contextual_score_sens_b", "policy_version",
    ]
    with (REPO / OUT_SCORES).open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=score_fields, lineterminator="\n")
        writer.writeheader()
        for row in sorted(scored, key=lambda r: (r["scenario_id"], r["finding_id"])):
            writer.writerow({
                "scenario_id": row["scenario_id"],
                "finding_id": row["finding_id"],
                "family_id": row["family_id"],
                "evaluation_fold": row["evaluation_fold"],
                **{SCORE_COLUMNS[v]: row["scores"][v] for v in VARIANTS},
                "policy_version": policy["policy_version"],
            })
    scenario_fields = [
        "variant", "scenario_id", "family_id", "evaluation_fold",
        "scenario_size", "ndcg_at_3", "ndcg_at_5", "spearman_priority",
        "score_unique_count", "has_score_ties", "all_scores_tied",
    ]
    with (REPO / OUT_SCENARIOS).open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=scenario_fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(scenario_rows)

    summary = {
        "protocol_version": "contextual-evaluation-v1",
        "policy_version": policy["policy_version"],
        "baseline_name": policy["baseline_name"],
        "primary_variant": "primary",
        "secondary_robustness_variants": ["sensitivity_a", "sensitivity_b"],
        "primary_metric": "NDCG@3",
        "folds_diagnostic_only": True,
        "aggregation": "unweighted macro over eligible/defined scenarios",
        "tie_policy": "raw equal scores; expected DCG for full tie groups",
        "population": {"findings": 300, "scenarios": 40, "families": 10},
        "variants": summaries,
    }
    (REPO / OUT_SUMMARY).write_text(
        json.dumps(summary, indent=2, sort_keys=True, allow_nan=False) + "\n",
        encoding="utf-8",
    )
    (REPO / OUT_SHA).write_text(
        "".join(f"{sha256(path)}  {path}\n"
                for path in (OUT_SCORES, OUT_SCENARIOS, OUT_SUMMARY)),
        encoding="utf-8",
    )
    print("CONTEXTUAL BASELINE V1 REAL EVALUATION COMPLETE")
    print(f"findings=300 scenarios=40 families=10 variants={','.join(VARIANTS)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--run-real", action="store_true",
        help="Explicitly authorize D-027 real benchmark execution",
    )
    args = parser.parse_args()
    if not args.run_real:
        parser.error("D-026 is protocol freeze only; --run-real is reserved for D-027")
    execute_real_benchmark()


if __name__ == "__main__":
    main()
