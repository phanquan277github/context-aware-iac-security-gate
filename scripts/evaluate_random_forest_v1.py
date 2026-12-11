"""Frozen D-028 Random Forest protocol. Real execution requires --run-real.

Import and synthetic tests never load or fit on the frozen benchmark.
"""

import argparse
import csv
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import sys

import numpy as np
import pandas as pd
import sklearn
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestRegressor
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder

REPO = Path(__file__).resolve().parent.parent
if str(REPO) not in sys.path:
    sys.path.insert(0, str(REPO))

from scripts.evaluate_severity_baseline_v1 import (  # noqa: E402
    spearman_priority,
    tie_aware_ndcg_at_k,
)

PROTOCOL_PATH = Path("results/main_benchmark/random_forest_protocol_v1.json")
PROTOCOL_SHA_PATH = Path("results/main_benchmark/random_forest_protocol_v1.sha256")
BENCHMARK_PATH = Path("results/main_benchmark/benchmark_v1.csv")
FOLD_PATH = Path("results/main_benchmark/family_fold_manifest_v1.csv")
SEVERITY_PATH = Path("results/main_benchmark/severity_mapping_v1.csv")
OUT_DIR = Path("results/main_ml")
OUT_SCORES = OUT_DIR / "random_forest_v1_oof_scores.csv"
OUT_SCENARIOS = OUT_DIR / "random_forest_v1_scenario_metrics.csv"
OUT_SUMMARY = OUT_DIR / "random_forest_v1_summary.json"
OUT_SHA = OUT_DIR / "random_forest_v1.sha256"
OUTPUTS = (OUT_SCORES, OUT_SCENARIOS, OUT_SUMMARY, OUT_SHA)

FREEZE_ID = "phase4-random-forest-protocol-v1"
PREPROCESSING_VERSION = "rf-onehot-fixed-domain-v1"
PRIMARY_ID = "rf_severity_context_v1"
ABLATION_ID = "rf_context_only_v1"
CONTEXT_FIELDS = (
    "environment", "asset_criticality", "data_sensitivity",
    "internet_exposure", "reachability", "privilege_impact",
    "resource_role", "public_access", "wildcard_action",
    "wildcard_resource", "encryption_missing", "logging_missing",
)
PRIMARY_FIELDS = CONTEXT_FIELDS + ("severity_numeric",)
ABLATION_FIELDS = CONTEXT_FIELDS
CATEGORIES = {
    "environment": ["dev", "prod"],
    "asset_criticality": ["low", "high"],
    "data_sensitivity": ["low", "high"],
    "internet_exposure": ["yes", "no", "unknown", "not_applicable"],
    "reachability": ["internal", "internet", "unknown", "not_applicable"],
    "privilege_impact": ["0", "1", "2", "3", "unknown", "not_applicable"],
    "resource_role": [
        "identity", "primary_data", "logging", "network", "compute", "other"
    ],
    "public_access": ["yes", "no", "unknown", "not_applicable"],
    "wildcard_action": ["yes", "no", "unknown", "not_applicable"],
    "wildcard_resource": ["yes", "no", "unknown", "not_applicable"],
    "encryption_missing": ["yes", "no", "unknown", "not_applicable"],
    "logging_missing": ["yes", "no", "unknown", "not_applicable"],
}
SEVERITY_DOMAIN = {"1", "2", "3", "4"}
RF_PARAMS = {
    "n_estimators": 300,
    "criterion": "squared_error",
    "max_depth": 6,
    "min_samples_split": 10,
    "min_samples_leaf": 5,
    "max_features": 1.0,
    "bootstrap": True,
    "random_state": 20261006,
    "n_jobs": 1,
}


def file_sha256(path):
    return hashlib.sha256((REPO / path).read_bytes()).hexdigest()


def runtime_versions():
    return {
        "python": sys.version.split()[0],
        "numpy": np.__version__,
        "pandas": pd.__version__,
        "scikit_learn": sklearn.__version__,
    }


def reject_existing_outputs(paths=OUTPUTS):
    existing = [str(path) for path in paths if (REPO / path).exists()]
    if existing:
        raise ValueError("Real RF output already exists: " + ", ".join(existing))


def load_protocol():
    raw = (REPO / PROTOCOL_PATH).read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    expected_line = f"{digest}  {PROTOCOL_PATH}\n"
    if (REPO / PROTOCOL_SHA_PATH).read_text(encoding="utf-8") != expected_line:
        raise ValueError("RF protocol checksum record mismatch")
    protocol = json.loads(raw)
    if protocol["freeze_id"] != FREEZE_ID or protocol["status"] != "frozen":
        raise ValueError("Unexpected RF protocol identity/status")
    if protocol["primary_configuration"]["configuration_id"] != PRIMARY_ID:
        raise ValueError("Primary RF identity changed")
    if protocol["ablation_configuration"]["configuration_id"] != ABLATION_ID:
        raise ValueError("Ablation RF identity changed")
    if tuple(protocol["primary_configuration"]["predictors"]) != PRIMARY_FIELDS:
        raise ValueError("Primary predictor list changed")
    if tuple(protocol["ablation_configuration"]["predictors"]) != ABLATION_FIELDS:
        raise ValueError("Ablation predictor list changed")
    if protocol["category_domains"] != CATEGORIES:
        raise ValueError("One-hot category domains changed")
    if protocol["random_forest_parameters"] != RF_PARAMS:
        raise ValueError("RF parameters changed")
    if protocol["effective_random_forest_parameters"] != (
        RandomForestRegressor(**RF_PARAMS).get_params()
    ):
        raise ValueError("Effective RF defaults changed")
    if protocol["primary_configuration"]["role"] != "primary":
        raise ValueError("Primary RF role changed")
    if protocol["ablation_configuration"]["role"] != "secondary_controlled_ablation":
        raise ValueError("Ablation RF role changed")
    if protocol["preprocessing"]["version"] != PREPROCESSING_VERSION:
        raise ValueError("Preprocessing version changed")
    if protocol["target"]["training_label"] != "priority_target_norm":
        raise ValueError("RF training target changed")
    if protocol["runtime_versions"] != runtime_versions():
        raise ValueError("Frozen RF runtime version mismatch")
    if protocol["evaluator"]["sha256"] != file_sha256(
        Path("scripts/evaluate_random_forest_v1.py")
    ):
        raise ValueError("Frozen RF evaluator hash mismatch")
    for component in ("specification", "synthetic_tests"):
        if protocol[component]["sha256"] != file_sha256(
            Path(protocol[component]["path"])
        ):
            raise ValueError(f"Frozen RF {component} hash mismatch")
    for item in protocol["frozen_sources"].values():
        if file_sha256(Path(item["path"])) != item["sha256"]:
            raise ValueError(f"Frozen RF source hash mismatch: {item['path']}")
    return protocol


def read_csv(path):
    with (REPO / path).open(newline="", encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def unique_mapping(rows, key, value):
    result = {}
    for row in rows:
        name = row.get(key)
        if not name or name in result:
            raise ValueError(f"Missing or duplicate {key}: {name!r}")
        result[name] = row[value]
    return result


def predictor_frame(rows, configuration_id, severity_mapping=None):
    """Project an explicit allowlist; labels/identifiers never enter X."""
    if configuration_id not in (PRIMARY_ID, ABLATION_ID):
        raise ValueError("Unapproved RF configuration")
    if not rows:
        raise ValueError("Empty predictor rows")
    projected = []
    for row in rows:
        vector = {}
        for field in CONTEXT_FIELDS:
            value = row.get(field)
            if value is None or value == "" or str(value) not in CATEGORIES[field]:
                raise ValueError(f"Invalid required predictor: {field}={value!r}")
            vector[field] = str(value)
        if configuration_id == PRIMARY_ID:
            if severity_mapping is None:
                raise ValueError("Frozen D-022 severity lookup required")
            check_id = row.get("check_id")
            if not check_id or check_id not in severity_mapping:
                raise ValueError(f"Unmapped check_id for severity lookup: {check_id!r}")
            severity = str(severity_mapping[check_id])
            if severity not in SEVERITY_DOMAIN:
                raise ValueError(f"Invalid frozen severity_numeric: {severity!r}")
            vector["severity_numeric"] = int(severity)
        projected.append(vector)
    columns = PRIMARY_FIELDS if configuration_id == PRIMARY_ID else ABLATION_FIELDS
    return pd.DataFrame(projected, columns=list(columns))


def make_pipeline(configuration_id):
    if configuration_id not in (PRIMARY_ID, ABLATION_ID):
        raise ValueError("Unapproved RF configuration")
    transformers = [(
        "categorical",
        OneHotEncoder(
            categories=[CATEGORIES[name] for name in CONTEXT_FIELDS],
            drop=None,
            handle_unknown="error",
            sparse_output=False,
            dtype=float,
        ),
        list(CONTEXT_FIELDS),
    )]
    if configuration_id == PRIMARY_ID:
        transformers.append(("severity", "passthrough", ["severity_numeric"]))
    return Pipeline([
        ("preprocessing", ColumnTransformer(
            transformers=transformers, remainder="drop"
        )),
        ("model", RandomForestRegressor(**RF_PARAMS)),
    ])


def validate_family_partition(train_rows, test_rows):
    train_families = {row["family_id"] for row in train_rows}
    test_families = {row["family_id"] for row in test_rows}
    if not train_families or not test_families or train_families & test_families:
        raise ValueError("Family overlap or empty outer train/test partition")
    if {row["finding_id"] for row in train_rows} & {
        row["finding_id"] for row in test_rows
    }:
        raise ValueError("Finding appears in outer train and test")


def validate_oof_population(predictions, expected_ids, configurations):
    if set(configurations) != {PRIMARY_ID, ABLATION_ID}:
        raise ValueError("Both frozen RF configurations are required")
    if len(expected_ids) != len(set(expected_ids)):
        raise ValueError("Expected finding IDs are not unique")
    if len(predictions) != len(expected_ids):
        raise ValueError("OOF row count mismatch")
    ids = [row["finding_id"] for row in predictions]
    if len(ids) != len(set(ids)) or set(ids) != set(expected_ids):
        raise ValueError("OOF finding set/uniqueness mismatch")
    for row in predictions:
        for field in ("primary_score", "context_only_ablation_score"):
            if not isinstance(row[field], (float, int)) or not math.isfinite(row[field]):
                raise ValueError(f"Non-finite RF prediction: {field}")


def fit_predict_fold(train_rows, test_rows, severity_mapping):
    """Fit two independent pipelines using only outer-train labels."""
    validate_family_partition(train_rows, test_rows)
    y_train = np.asarray(
        [float(row["priority_target_norm"]) for row in train_rows]
    )
    if not np.all(np.isfinite(y_train)) or np.any((y_train < 0) | (y_train > 1)):
        raise ValueError("Invalid outer-train target")
    scores = {}
    for config in (PRIMARY_ID, ABLATION_ID):
        x_train = predictor_frame(train_rows, config, severity_mapping)
        x_test = predictor_frame(test_rows, config, severity_mapping)
        pipeline = make_pipeline(config)
        pipeline.fit(x_train, y_train)
        values = pipeline.predict(x_test)
        if not np.all(np.isfinite(values)):
            raise ValueError("Non-finite RF prediction")
        scores[config] = values
    return scores


def scenario_metrics(relevance, human_rank, scores):
    n = len(scores)
    if n == 0 or len(relevance) != n or len(human_rank) != n:
        raise ValueError("Scenario metric input length mismatch")
    if sorted(human_rank) != list(range(1, n + 1)):
        raise ValueError("Invalid scenario rank permutation")
    if any(not math.isfinite(float(score)) for score in scores):
        raise ValueError("Non-finite prediction")
    ndcg3 = tie_aware_ndcg_at_k(relevance, scores, 3) if n >= 3 else None
    ndcg5 = tie_aware_ndcg_at_k(relevance, scores, 5) if n >= 5 else None
    rho = spearman_priority(human_rank, scores)
    if math.isnan(rho):
        rho = None
    for value in (ndcg3, ndcg5, rho):
        if value is not None and not math.isfinite(value):
            raise ValueError("Non-finite defined metric")
    return {
        "scenario_size": n,
        "ndcg_at_3": ndcg3,
        "ndcg_at_5": ndcg5,
        "spearman_priority": rho,
        "score_unique_count": len(set(scores)),
        "has_score_ties": len(set(scores)) < n,
        "all_scores_tied": len(set(scores)) == 1,
    }


def macro_defined(rows, field):
    values = [row[field] for row in rows if row[field] is not None]
    return math.fsum(values) / len(values) if values else None


def summarize_scenarios(rows):
    folds = defaultdict(list)
    for row in rows:
        folds[row["evaluation_fold"]].append(row)
    diagnostics = []
    for fold in sorted(folds):
        part = folds[fold]
        diagnostics.append({
            "evaluation_fold": fold,
            "scenario_count": len(part),
            "ndcg_at_3_macro": macro_defined(part, "ndcg_at_3"),
            "ndcg_at_5_macro": macro_defined(part, "ndcg_at_5"),
            "spearman_macro_defined": macro_defined(part, "spearman_priority"),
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
        "fold_diagnostics_only": diagnostics,
    }


def execute_real():
    reject_existing_outputs()
    protocol = load_protocol()
    benchmark = read_csv(BENCHMARK_PATH)
    folds = unique_mapping(read_csv(FOLD_PATH), "family_id", "evaluation_fold")
    severity = unique_mapping(read_csv(SEVERITY_PATH), "check_id", "severity_numeric")
    if len(benchmark) != 300 or len({r["finding_id"] for r in benchmark}) != 300:
        raise ValueError("Expected 300 unique benchmark findings")
    if len({r["scenario_id"] for r in benchmark}) != 40:
        raise ValueError("Expected 40 scenarios")
    if len(folds) != 10 or {r["family_id"] for r in benchmark} != set(folds):
        raise ValueError("Expected exact ten-family fold assignment")
    if set(r["check_id"] for r in benchmark) != set(severity):
        raise ValueError("Frozen severity mapping/benchmark rule coverage mismatch")
    if sorted(set(int(v) for v in folds.values())) != [1, 2, 3, 4, 5]:
        raise ValueError("Expected frozen five-fold assignments")

    scored = []
    for fold in range(1, 6):
        train = [r for r in benchmark if int(folds[r["family_id"]]) != fold]
        test = [r for r in benchmark if int(folds[r["family_id"]]) == fold]
        fold_scores = fit_predict_fold(train, test, severity)
        for i, row in enumerate(test):
            scored.append({
                "scenario_id": row["scenario_id"],
                "finding_id": row["finding_id"],
                "family_id": row["family_id"],
                "evaluation_fold": fold,
                "human_rank": int(row["human_rank"]),
                "relevance_grade": int(row["relevance_grade"]),
                "priority_target_norm": row["priority_target_norm"],
                "primary_score": float(fold_scores[PRIMARY_ID][i]),
                "context_only_ablation_score": float(fold_scores[ABLATION_ID][i]),
                "primary_configuration_id": PRIMARY_ID,
                "ablation_configuration_id": ABLATION_ID,
                "fold_manifest_sha256": protocol["frozen_sources"]["family_fold_manifest"]["sha256"],
                "benchmark_sha256": protocol["frozen_sources"]["benchmark"]["sha256"],
                "feature_source_sha256": protocol["frozen_sources"]["features"]["sha256"],
                "target_source_sha256": protocol["frozen_sources"]["derived_targets"]["sha256"],
                "severity_mapping_sha256": protocol["frozen_sources"]["severity_mapping"]["sha256"],
                "evaluator_sha256": protocol["evaluator"]["sha256"],
                "protocol_sha256": file_sha256(PROTOCOL_PATH),
                "protocol_freeze_id": FREEZE_ID,
                "preprocessing_version": PREPROCESSING_VERSION,
                "random_state": RF_PARAMS["random_state"],
            })
    validate_oof_population(
        scored, [r["finding_id"] for r in benchmark], (PRIMARY_ID, ABLATION_ID)
    )
    groups = defaultdict(list)
    for row in scored:
        groups[row["scenario_id"]].append(row)
    scenario_rows = []
    for scenario in sorted(groups):
        part = groups[scenario]
        if len({r["family_id"] for r in part}) != 1:
            raise ValueError("Scenario spans multiple families")
        if len({r["evaluation_fold"] for r in part}) != 1:
            raise ValueError("Scenario spans multiple folds")
        for configuration_id, score_field in (
            (PRIMARY_ID, "primary_score"),
            (ABLATION_ID, "context_only_ablation_score"),
        ):
            scenario_rows.append({
                "configuration_id": configuration_id,
                "scenario_id": scenario,
                "family_id": part[0]["family_id"],
                "evaluation_fold": part[0]["evaluation_fold"],
                **scenario_metrics(
                    [r["relevance_grade"] for r in part],
                    [r["human_rank"] for r in part],
                    [r[score_field] for r in part],
                ),
            })
    if len(scenario_rows) != 80:
        raise ValueError("Expected 40 scenarios for each RF configuration")
    summary = {
        "protocol_freeze_id": FREEZE_ID,
        "primary_configuration_id": PRIMARY_ID,
        "ablation_configuration_id": ABLATION_ID,
        "ablation_role": "secondary controlled ablation only",
        "population": {"findings": 300, "scenarios": 40, "families": 10, "folds": 5},
        "runtime_versions": runtime_versions(),
        "random_forest_parameters": RF_PARAMS,
        "preprocessing_version": PREPROCESSING_VERSION,
        "frozen_sources": protocol["frozen_sources"],
        "evaluator_sha256": protocol["evaluator"]["sha256"],
        "protocol_sha256": file_sha256(PROTOCOL_PATH),
        "aggregation": "unweighted scenario macro over eligible/defined scenarios",
        "folds_diagnostic_only": True,
        "configurations": {
            config: summarize_scenarios([
                row for row in scenario_rows if row["configuration_id"] == config
            ])
            for config in (PRIMARY_ID, ABLATION_ID)
        },
    }
    for result in summary["configurations"].values():
        if result["ndcg_at_3"]["eligible_scenarios"] != 40:
            raise ValueError("Unexpected NDCG@3 coverage")
        if result["ndcg_at_5"]["eligible_scenarios"] != 20:
            raise ValueError("Unexpected NDCG@5 coverage")

    # Repeat the no-overwrite gate immediately before the first write.
    reject_existing_outputs()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    score_fields = list(scored[0])
    with (REPO / OUT_SCORES).open("x", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=score_fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(sorted(scored, key=lambda r: (r["scenario_id"], r["finding_id"])))
    metric_fields = list(scenario_rows[0])
    with (REPO / OUT_SCENARIOS).open("x", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=metric_fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(scenario_rows)
    with (REPO / OUT_SUMMARY).open("x", encoding="utf-8") as stream:
        stream.write(json.dumps(summary, indent=2, sort_keys=True, allow_nan=False) + "\n")
    with (REPO / OUT_SHA).open("x", encoding="utf-8") as stream:
        stream.write("".join(
            f"{file_sha256(path)}  {path}\n"
            for path in (OUT_SCORES, OUT_SCENARIOS, OUT_SUMMARY)
        ))
    print("RANDOM FOREST V1 REAL OOF EVALUATION COMPLETE")
    print("findings=300 scenarios=40 families=10 configurations=primary,ablation")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-real", action="store_true")
    args = parser.parse_args(argv)
    if not args.run_real:
        parser.error("D-028B is protocol freeze only; real RF requires --run-real")
    execute_real()


if __name__ == "__main__":
    main()
