"""Frozen D-037B operational RF training contract; real fit requires --run-real.

This creates a deployment package, never scientific predictions or metrics.
"""

import argparse
import csv
from datetime import datetime, timezone
import hashlib
import json
import math
from pathlib import Path
import sys

import joblib
import numpy as np
import pandas as pd
import sklearn
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestRegressor
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder


REPO = Path(__file__).resolve().parent.parent
POLICY_PATH = Path("results/main_benchmark/phase8_prototype_policy_v1.json")
POLICY_SHA_PATH = Path("results/main_benchmark/phase8_prototype_policy_v1.sha256")
RF_PROTOCOL_PATH = Path("results/main_benchmark/random_forest_protocol_v1.json")
BENCHMARK_PATH = Path("results/main_benchmark/benchmark_v1.csv")
TARGET_PATH = Path("results/main_annotation/phase4_derived_targets_v1.csv")
SEVERITY_PATH = Path("results/main_benchmark/severity_mapping_v1.csv")
MODEL_PATH = Path("results/prototype/model_v1/deployment_model_v1.joblib")
METADATA_PATH = Path("results/prototype/model_v1/deployment_model_v1_metadata.json")
CHECKSUM_PATH = Path("results/prototype/model_v1/deployment_model_v1.sha256")
OUTPUTS = (MODEL_PATH, METADATA_PATH, CHECKSUM_PATH)

POLICY_ID = "phase8-prototype-policy-v1"
DEPLOYMENT_MODEL_ID = "rf_severity_context_deployment_v1"
SCIENTIFIC_MODEL_ID = "rf_severity_context_v1"
TARGET = "priority_target_norm"
TARGET_FREEZE_ID = "phase4-derived-targets-v1"
CONTEXT_FIELDS = (
    "environment", "asset_criticality", "data_sensitivity",
    "internet_exposure", "reachability", "privilege_impact",
    "resource_role", "public_access", "wildcard_action",
    "wildcard_resource", "encryption_missing", "logging_missing",
)
PREDICTORS = CONTEXT_FIELDS + ("severity_numeric",)
CATEGORIES = {
    "environment": ["dev", "prod"],
    "asset_criticality": ["low", "high"],
    "data_sensitivity": ["low", "high"],
    "internet_exposure": ["yes", "no", "unknown", "not_applicable"],
    "reachability": ["internal", "internet", "unknown", "not_applicable"],
    "privilege_impact": ["0", "1", "2", "3", "unknown", "not_applicable"],
    "resource_role": ["identity", "primary_data", "logging", "network", "compute", "other"],
    "public_access": ["yes", "no", "unknown", "not_applicable"],
    "wildcard_action": ["yes", "no", "unknown", "not_applicable"],
    "wildcard_resource": ["yes", "no", "unknown", "not_applicable"],
    "encryption_missing": ["yes", "no", "unknown", "not_applicable"],
    "logging_missing": ["yes", "no", "unknown", "not_applicable"],
}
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


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def require_hash(path, expected):
    actual = sha256(path)
    if actual != expected:
        raise ValueError(f"Frozen hash mismatch: {path}: {actual} != {expected}")


def reject_existing_outputs(paths=OUTPUTS):
    existing = [str(path) for path in paths if (REPO / path).exists()]
    if existing:
        raise FileExistsError("Deployment output already exists: " + ", ".join(existing))


def load_trusted_deployment_model(expected_model_sha256, expected_metadata_sha256):
    """Load the fixed package only with separately frozen D-038 hash anchors."""
    if not all(
        isinstance(value, str) and len(value) == 64
        and all(char in "0123456789abcdef" for char in value)
        for value in (expected_model_sha256, expected_metadata_sha256)
    ):
        raise ValueError("Trusted D-038 hash anchors are required")
    record = (REPO / CHECKSUM_PATH).read_text(encoding="utf-8")
    expected = (
        f"{expected_model_sha256}  {MODEL_PATH}\n"
        f"{expected_metadata_sha256}  {METADATA_PATH}\n"
    )
    if record != expected:
        raise ValueError("Deployment package checksum mismatch")
    require_hash(REPO / MODEL_PATH, expected_model_sha256)
    require_hash(REPO / METADATA_PATH, expected_metadata_sha256)
    metadata = json.loads((REPO / METADATA_PATH).read_text(encoding="utf-8"))
    if (
        metadata["deployment_model_id"] != DEPLOYMENT_MODEL_ID
        or metadata["scientific_model_identity"] != SCIENTIFIC_MODEL_ID
        or metadata["purpose"] != "operational_prototype"
        or metadata["scientific_evaluation_source"] != "D-030 OOF Random Forest result"
        or metadata["deployment_model_scientifically_evaluated"] is not False
        or metadata["training_population_rows"] != 300
        or metadata["predictors"] != list(PREDICTORS)
        or metadata["category_domains"] != CATEGORIES
        or metadata["random_forest_parameters"] != RF_PARAMS
        or metadata["model_path"] != str(MODEL_PATH)
        or metadata["model_sha256"] != sha256(REPO / MODEL_PATH)
        or metadata["runtime_versions"] != runtime_versions()
    ):
        raise ValueError("Deployment model metadata/version mismatch")
    policy = load_policy()
    if metadata["policy_id"] != POLICY_ID or metadata["policy_sha256"] != sha256(REPO / POLICY_PATH):
        raise ValueError("Deployment policy provenance mismatch")
    if metadata["training_benchmark_sha256"] != policy["frozen_source_sha256"][str(BENCHMARK_PATH)]:
        raise ValueError("Deployment training provenance mismatch")
    if metadata["target_artifact"] != {
        "path": str(TARGET_PATH),
        "sha256": policy["frozen_source_sha256"][str(TARGET_PATH)],
    }:
        raise ValueError("Deployment target provenance mismatch")
    if metadata["target"] != target_metadata(policy):
        raise ValueError("Deployment target contract mismatch")
    if metadata["preprocessing"] != preprocessing_metadata():
        raise ValueError("Deployment preprocessing contract mismatch")
    if metadata["policy"] != policy_metadata():
        raise ValueError("Deployment policy path/hash mismatch")
    if metadata["severity_mapping"] != {
        "path": str(SEVERITY_PATH),
        "sha256": policy["frozen_source_sha256"][str(SEVERITY_PATH)],
    } or metadata["feature_schema"] != policy["feature_schema"]:
        raise ValueError("Deployment feature/severity provenance mismatch")
    return joblib.load(REPO / MODEL_PATH), metadata


def runtime_versions():
    return {
        "python": sys.version.split()[0],
        "numpy": np.__version__,
        "pandas": pd.__version__,
        "scikit_learn": sklearn.__version__,
        "joblib": joblib.__version__,
    }


def target_metadata(policy):
    return {
        "name": TARGET,
        "role": "deployment_training_target",
        "source_path": str(TARGET_PATH),
        "source_sha256": policy["frozen_source_sha256"][str(TARGET_PATH)],
        "derivation_freeze_id": TARGET_FREEZE_ID,
    }


def preprocessing_metadata():
    return {
        "type": "ColumnTransformer",
        "categorical_encoder": {
            "type": "OneHotEncoder",
            "categories": CATEGORIES,
            "drop": None,
            "handle_unknown": "error",
            "sparse_output": False,
            "dtype": "float",
        },
        "categorical_predictors": list(CONTEXT_FIELDS),
        "numeric_predictors": ["severity_numeric"],
        "severity_handling": "passthrough",
        "remainder": "drop",
        "fit_scope": "full frozen 300-row deployment-training population",
    }


def policy_metadata():
    return {
        "policy_id": POLICY_ID,
        "path": str(POLICY_PATH),
        "sha256": sha256(REPO / POLICY_PATH),
    }


def build_metadata(policy, model_sha256, trained_at_utc):
    """Describe an already-written deployment model without fitting it."""
    return {
        "deployment_model_id": DEPLOYMENT_MODEL_ID,
        "purpose": "operational_prototype",
        "scientific_model_identity": SCIENTIFIC_MODEL_ID,
        "scientific_evaluation_source": "D-030 OOF Random Forest result",
        "deployment_model_scientifically_evaluated": False,
        "scientific_performance_authority": "Accepted D-030 OOF artifacts, not the full-data fit",
        "training_population_rows": 300,
        "training_benchmark_path": str(BENCHMARK_PATH),
        "training_benchmark_sha256": policy["frozen_source_sha256"][str(BENCHMARK_PATH)],
        "target_artifact": {
            "path": str(TARGET_PATH),
            "sha256": policy["frozen_source_sha256"][str(TARGET_PATH)],
        },
        "target": target_metadata(policy),
        "severity_mapping": {
            "path": str(SEVERITY_PATH),
            "sha256": policy["frozen_source_sha256"][str(SEVERITY_PATH)],
        },
        "feature_schema": policy["feature_schema"],
        "preprocessing": preprocessing_metadata(),
        "predictors": list(PREDICTORS),
        "category_domains": CATEGORIES,
        "random_forest_parameters": RF_PARAMS,
        "random_seed": RF_PARAMS["random_state"],
        "runtime_versions": runtime_versions(),
        "trained_at_utc": trained_at_utc,
        "model_path": str(MODEL_PATH),
        "model_sha256": model_sha256,
        "policy_id": POLICY_ID,
        "policy_sha256": sha256(REPO / POLICY_PATH),
        "policy": policy_metadata(),
    }


def load_policy():
    raw = (REPO / POLICY_PATH).read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    expected_record = f"{digest}  {POLICY_PATH}\n"
    if (REPO / POLICY_SHA_PATH).read_text(encoding="utf-8") != expected_record:
        raise ValueError("Deployment policy checksum mismatch")
    policy = json.loads(raw)
    if policy["policy_id"] != POLICY_ID or policy["status"] != "frozen":
        raise ValueError("Deployment policy identity/status mismatch")
    if policy["deployment_model"]["deployment_model_id"] != DEPLOYMENT_MODEL_ID:
        raise ValueError("Deployment model identity mismatch")
    if policy["deployment_model"]["scientific_model_identity"] != SCIENTIFIC_MODEL_ID:
        raise ValueError("Scientific primary identity mismatch")
    if policy["deployment_model"]["deployment_model_scientifically_evaluated"] is not False:
        raise ValueError("Deployment model evaluation status mismatch")
    training = policy["deployment_training"]
    if training["population_rows"] != 300 or training["target"] != TARGET:
        raise ValueError("Training population/target mismatch")
    if training["predictors"] != list(PREDICTORS) or training["category_domains"] != CATEGORIES:
        raise ValueError("Training schema mismatch")
    if training["random_forest_parameters"] != RF_PARAMS:
        raise ValueError("Training RF parameters mismatch")
    if policy["output_paths"] != [str(path) for path in OUTPUTS]:
        raise ValueError("Deployment output path mismatch")
    if policy["runtime_versions"] != runtime_versions():
        raise ValueError("Deployment runtime version mismatch")
    for entry in ("specification", "trainer", "synthetic_tests"):
        item = policy[entry]
        require_hash(REPO / item["path"], item["sha256"])
    for path, expected in policy["frozen_source_sha256"].items():
        require_hash(REPO / path, expected)
    rf = json.loads((REPO / RF_PROTOCOL_PATH).read_text(encoding="utf-8"))
    if rf["primary_configuration"]["predictors"] != list(PREDICTORS):
        raise ValueError("D-028 predictor order mismatch")
    if rf["category_domains"] != CATEGORIES or rf["random_forest_parameters"] != RF_PARAMS:
        raise ValueError("D-028 preprocessing or RF mismatch")
    if rf["target"]["training_label"] != TARGET:
        raise ValueError("D-028 target mismatch")
    return policy


def read_csv(path):
    with (REPO / path).open(newline="", encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def severity_lookup(rows):
    mapping = {}
    for row in rows:
        check_id, value = row["check_id"], row["severity_numeric"]
        if not check_id or check_id in mapping or value not in {"1", "2", "3", "4"}:
            raise ValueError("Invalid D-022 severity mapping")
        mapping[check_id] = int(value)
    if len(mapping) != 10:
        raise ValueError("Expected ten frozen D-022 rules")
    return mapping


def predictor_frame(rows, mapping):
    """Explicit allowlist; check_id is only a pre-input lookup key."""
    vectors = []
    for row in rows:
        vector = {}
        for field in CONTEXT_FIELDS:
            value = row.get(field)
            if value not in CATEGORIES[field]:
                raise ValueError(f"Invalid predictor {field}: {value!r}")
            vector[field] = value
        check_id = row.get("check_id")
        if check_id not in mapping:
            raise ValueError(f"Unmapped check_id: {check_id!r}")
        severity = mapping[check_id]
        if isinstance(severity, bool) or severity not in (1, 2, 3, 4):
            raise ValueError("Invalid severity_numeric")
        vector["severity_numeric"] = severity
        vectors.append(vector)
    return pd.DataFrame(vectors, columns=list(PREDICTORS))


def make_pipeline():
    preprocessor = ColumnTransformer(
        transformers=[
            ("categorical", OneHotEncoder(
                categories=[CATEGORIES[field] for field in CONTEXT_FIELDS],
                drop=None, handle_unknown="error", sparse_output=False, dtype=float,
            ), list(CONTEXT_FIELDS)),
            ("severity", "passthrough", ["severity_numeric"]),
        ],
        remainder="drop",
    )
    return Pipeline([
        ("preprocessing", preprocessor),
        ("model", RandomForestRegressor(**RF_PARAMS)),
    ])


def validate_population(benchmark, targets, mapping):
    if len(benchmark) != 300 or len(targets) != 300:
        raise ValueError("Expected exactly 300 frozen findings/targets")
    keys = [(row["scenario_id"], row["finding_id"]) for row in benchmark]
    if len(set(keys)) != 300 or len({row["finding_id"] for row in benchmark}) != 300:
        raise ValueError("Duplicate benchmark finding identity")
    if len({row["scenario_id"] for row in benchmark}) != 40:
        raise ValueError("Expected 40 frozen scenarios")
    if len({row["family_id"] for row in benchmark}) != 10:
        raise ValueError("Expected 10 frozen families")
    if {row["check_id"] for row in benchmark} != set(mapping):
        raise ValueError("D-022 coverage mismatch")
    target_map = {}
    for row in targets:
        key = (row["scenario_id"], row["finding_id"])
        if key in target_map:
            raise ValueError("Duplicate target identity")
        target_map[key] = row[TARGET]
    if set(keys) != set(target_map):
        raise ValueError("Frozen target population mismatch")
    values = []
    for row, key in zip(benchmark, keys):
        if row[TARGET] != target_map[key]:
            raise ValueError("Benchmark/target value mismatch")
        value = float(target_map[key])
        if not math.isfinite(value) or not 0 <= value <= 1:
            raise ValueError("Invalid training target")
        values.append(value)
    return predictor_frame(benchmark, mapping), np.asarray(values, dtype=float)


def execute_real():
    reject_existing_outputs()
    policy = load_policy()
    benchmark = read_csv(BENCHMARK_PATH)
    targets = read_csv(TARGET_PATH)
    mapping = severity_lookup(read_csv(SEVERITY_PATH))
    x_train, y_train = validate_population(benchmark, targets, mapping)
    pipeline = make_pipeline()
    pipeline.fit(x_train, y_train)  # One and only full-data deployment fit.
    reject_existing_outputs()
    (REPO / MODEL_PATH).parent.mkdir(parents=True, exist_ok=True)
    with (REPO / MODEL_PATH).open("xb") as stream:
        joblib.dump(pipeline, stream)
    metadata = build_metadata(
        policy, sha256(REPO / MODEL_PATH), datetime.now(timezone.utc).isoformat()
    )
    with (REPO / METADATA_PATH).open("x", encoding="utf-8") as stream:
        json.dump(metadata, stream, indent=2, sort_keys=True)
        stream.write("\n")
    with (REPO / CHECKSUM_PATH).open("x", encoding="utf-8") as stream:
        for path in (MODEL_PATH, METADATA_PATH):
            stream.write(f"{sha256(REPO / path)}  {path}\n")
    print("Deployment model package created; no scientific evaluation performed")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-real", action="store_true")
    args = parser.parse_args(argv)
    if not args.run_real:
        parser.error("Real deployment training requires explicit --run-real")
    execute_real()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
