"""Frozen D-034 Phase-7 descriptive diagnostics. Real data requires --run-real."""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
import statistics
import sys
from collections import Counter, defaultdict
from fractions import Fraction
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
PROTOCOL_ID = "phase7-error-analysis-v1"
PROTOCOL_PATH = Path("results/main_benchmark/phase7_error_analysis_protocol_v1.json")
PROTOCOL_SHA = Path("results/main_benchmark/phase7_error_analysis_protocol_v1.sha256")
SPEC_PATH = Path("docs/phase7_error_analysis_v1.md")
TEST_PATH = Path("scripts/test_analyze_phase7_errors_v1.py")
OUT_DIR = Path("results/main_analysis")
OUTPUTS = tuple(OUT_DIR / name for name in (
    "phase7_scenario_diagnostics_v1.csv",
    "phase7_family_diagnostics_v1.csv",
    "phase7_finding_diagnostics_v1.csv",
    "phase7_case_review_v1.csv",
    "phase7_error_analysis_v1_summary.json",
    "phase7_error_analysis_v1.sha256",
))
METHODS = ("severity_only", "contextual_rule", "rf_primary", "rf_context_only")
TECHNICAL_FIELDS = (
    "internet_exposure", "reachability", "privilege_impact", "resource_role",
    "public_access", "wildcard_action", "wildcard_resource",
    "encryption_missing", "logging_missing",
)
BUSINESS_FIELDS = ("environment", "asset_criticality", "data_sensitivity")
PREDICTOR_SIGNATURE_FIELDS = BUSINESS_FIELDS + TECHNICAL_FIELDS + ("severity_numeric",)
TECHNICAL_DOMAINS = {
    "internet_exposure": {"yes", "no", "unknown", "not_applicable"},
    "reachability": {"internet", "internal", "unknown", "not_applicable"},
    "privilege_impact": {"0", "1", "2", "3", "unknown", "not_applicable"},
    "resource_role": {"network", "identity", "primary_data", "compute", "unknown", "not_applicable"},
    "public_access": {"yes", "no", "unknown", "not_applicable"},
    "wildcard_action": {"yes", "no", "unknown", "not_applicable"},
    "wildcard_resource": {"yes", "no", "unknown", "not_applicable"},
    "encryption_missing": {"yes", "no", "unknown", "not_applicable"},
    "logging_missing": {"yes", "no", "unknown", "not_applicable"},
}
BUSINESS_DOMAINS = {
    "environment": {"dev", "prod"},
    "asset_criticality": {"low", "high"},
    "data_sensitivity": {"low", "high"},
}
SOURCE_HASHES = {
    "results/main_annotation/annotation_v1.csv": "ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d",
    "results/main_annotation/annotation_packet_v1.csv": "3894be3e5817cef31da5cb7034048f9070dd4cd7c093b4249c8afcf6359d77b8",
    "results/main_annotation/phase4_annotation_freeze_v1.json": "a1dcb687ed42700051ef7c964b2fbae636513cf1aaba5cf1c03a03b7e0aa4f1f",
    "results/main_annotation/phase4_derived_targets_v1.csv": "74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde",
    "results/main_benchmark/benchmark_v1.csv": "17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a",
    "results/main_benchmark/family_fold_manifest_v1.csv": "b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a",
    "results/main_benchmark/severity_mapping_v1.csv": "6d765ab79b58c11ea1d65eef85f3429d74fef5f7a2ebcec3ff3fcaca160e4b9f",
    "results/main_context_features/features_v1.csv": "67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164",
    "dataset/main/context/phase4_scenario_context_v1.csv": "e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a",
    "results/main_analysis/cross_method_comparison_v1_paired.csv": "98dd0fb2d280e40349f3f7876f88fd26abb726ab1e39c99dbf3b147b490c54f8",
    "results/main_analysis/cross_method_comparison_v1_family.csv": "6e55e5c275a8cf14ec6290ef076e4a4c9e474a659af96afdf52465e95b12c9bd",
    "results/main_analysis/cross_method_comparison_v1_summary.json": "5f29744bb5cca6b9dc998650deb061ae5757affedb1d9bf2ec9177f10022178f",
    "results/main_analysis/cross_method_comparison_v1.sha256": "1823d7f8da56dab0601db8da9ef18699b65d37ae10375207f967a1aa7c1c332f",
    "results/main_analysis/cross_method_comparison_v1_acceptance.json": "c2a027b2a3332677a83278ba49d2e79503a0a36cf792ac24e0523705525ae9e3",
    "results/main_analysis/cross_method_comparison_v1_acceptance.sha256": "45962fc11053840da45f50f5a307c13d5629ccd6d3baee789f63582869365fed",
    "results/main_baselines/severity_baseline_v1_scores.csv": "46accf0cba87af9b352c00d03581ba38659ddb2c6b27128b18523e91432cb2f1",
    "results/main_baselines/severity_baseline_v1_scenario_metrics.csv": "939f9bf79741ea4b65ff954e2ea925c7ad2a76a62df52f84591c6208b33d5db7",
    "results/main_baselines/severity_baseline_v1_summary.json": "bfe825b903cb0531679f04735f3abd98a4fc548b865f508b52213f80d4139586",
    "results/main_baselines/severity_baseline_v1.sha256": "45e031adb8e707121b3a04ff4538c2a061bdea473ac6de3dd2805b632aadd955",
    "results/main_baselines/severity_baseline_v1_acceptance.json": "1c1571c4f107ed08f01b3417620c2b95f2235d56fedce14ef955fd8a7af0eb00",
    "results/main_baselines/contextual_baseline_v1_scores.csv": "e56bbee3d0c62a18948a515289f1b881f1e95d57731a3e916782f8f501dcd37d",
    "results/main_baselines/contextual_baseline_v1_scenario_metrics.csv": "9b36dee0b36173b85323a2088bc4ae7ec3d238351c5abc1e8629a84668006d5e",
    "results/main_baselines/contextual_baseline_v1_summary.json": "d2ea2f56179889959d19ad90b242c4013faa728664c4f3c6e2801982ceda98e0",
    "results/main_baselines/contextual_baseline_v1.sha256": "a4bc408843237e209a88608a8112d4e6e3502a2b3728f58df3ab343f01835992",
    "results/main_baselines/contextual_baseline_v1_acceptance.json": "c37c6ad6edec02ebaa6ef0d21cb608b119b4d56fdc288cdc05a1ea3a2817ab51",
    "results/main_ml/random_forest_v1_oof_scores.csv": "cf858d6c44a391805da7fbbd47f8ab1fb37c0d64daa9cf7c3bdf5608db69226c",
    "results/main_ml/random_forest_v1_scenario_metrics.csv": "38c1b9a6596c5f58cae7444356190a88f2a085a1d4fd0abc7b4be2f3d0b8ff24",
    "results/main_ml/random_forest_v1_summary.json": "622a6cc3ea025960a7edd70c6f236b43d21c3b43a0142b335fd9ae8414e44e6c",
    "results/main_ml/random_forest_v1.sha256": "463c06e55b6487e3eec949c90f3ca70d422c18a95714b7182f71c42bfdeb02dd",
    "results/main_ml/random_forest_v1_acceptance.json": "00b8fafba330d67105302fd6c19fe0585e980bd7a32289b6cb571d6dfa8b73da",
    "docs/phase4_contextual_baseline_v1.md": "b78bb2fc8e4f28a3ab51c398c5f2d4b165b41355880b73aa5ce3060c3a0ca050",
    "results/main_benchmark/contextual_baseline_policy_v1.json": "b604f4d7dd2293b99adf4a903aec0f21968b54ded8ac03f074eea8757d137091",
}
SOURCE_PATHS = {
    "benchmark": "results/main_benchmark/benchmark_v1.csv",
    "folds": "results/main_benchmark/family_fold_manifest_v1.csv",
    "mapping": "results/main_benchmark/severity_mapping_v1.csv",
    "features": "results/main_context_features/features_v1.csv",
    "context": "dataset/main/context/phase4_scenario_context_v1.csv",
    "annotation": "results/main_annotation/annotation_v1.csv",
    "targets": "results/main_annotation/phase4_derived_targets_v1.csv",
    "packet": "results/main_annotation/annotation_packet_v1.csv",
    "freeze": "results/main_annotation/phase4_annotation_freeze_v1.json",
    "severity_scores": "results/main_baselines/severity_baseline_v1_scores.csv",
    "severity_metrics": "results/main_baselines/severity_baseline_v1_scenario_metrics.csv",
    "contextual_scores": "results/main_baselines/contextual_baseline_v1_scores.csv",
    "contextual_metrics": "results/main_baselines/contextual_baseline_v1_scenario_metrics.csv",
    "rf_scores": "results/main_ml/random_forest_v1_oof_scores.csv",
    "rf_metrics": "results/main_ml/random_forest_v1_scenario_metrics.csv",
    "paired": "results/main_analysis/cross_method_comparison_v1_paired.csv",
    "family": "results/main_analysis/cross_method_comparison_v1_family.csv",
}
SCENARIO_BASE_COLUMNS = (
    "scenario_id", "family_id", "evaluation_fold", "scenario_size",
    "scenario_size_stratum", "context_profile_id", *BUSINESS_FIELDS,
)
METHOD_SCENARIO_FIELDS = (
    "ndcg_at_3", "ndcg_at_5", "spearman_priority", "pair_count",
    "concordant_pairs", "inversion_pairs", "predicted_tie_pairs",
    "concordance_rate", "inversion_rate", "predicted_tie_rate",
    "top1_expected_recovery", "top3_expected_coverage",
)
SCENARIO_COLUMNS = SCENARIO_BASE_COLUMNS + tuple(
    f"{method}_{field}" for method in METHODS for field in METHOD_SCENARIO_FIELDS
) + (
    "contextual_minus_severity", "rf_primary_minus_contextual",
    "rf_primary_minus_severity", "rf_context_only_minus_severity",
    "rf_primary_minus_context_only", "contextual_order_change_class",
    "contextual_inversions_added", "contextual_inversions_removed",
    "rf_ordering_identical", "rf_pair_relations_changed",
    "rf_ties_created", "rf_ties_removed", "rf_scores_changed_order_identical",
    "case_selection_membership", "weak_rank3_rank4_case",
)
FINDING_BASE_COLUMNS = (
    "scenario_id", "family_id", "evaluation_fold", "finding_id",
    "human_rank", "relevance_grade", "check_id", "check_name", "resource",
    "resource_type", "context_profile_id",
    *BUSINESS_FIELDS, *TECHNICAL_FIELDS,
)
METHOD_FINDING_FIELDS = (
    "score", "expected_predicted_rank", "rank_displacement",
    "expected_top1_inclusion", "expected_top3_inclusion",
)
FINDING_COLUMNS = FINDING_BASE_COLUMNS + tuple(
    f"{method}_{field}" for method in METHODS for field in METHOD_FINDING_FIELDS
) + (
    "rf_score_difference", "S", "T", "M", "direct_public", "internet_path",
    "iam_strength", "encryption_gap", "logging_gap", "active_T_channels",
    "active_M_channels", "automatic_failure_taxonomy",
)
FAMILY_COLUMNS = ("family_id", "evaluation_fold", "scenario_count", "finding_count") + tuple(
    f"{method}_{stat}_ndcg_at_3" for method in METHODS for stat in ("mean", "median")
) + tuple(
    f"{cid}_{field}" for cid in ("CORE-01", "CORE-02", "CORE-03", "ABLATION-01", "ABLATION-02")
    for field in ("mean_paired_difference", "median_paired_difference", "wins", "ties", "losses")
) + tuple(
    f"{method}_scenario_ndcg_at_3_{stat}" for method in METHODS for stat in ("min", "max")
)
CASE_COLUMNS = (
    "case_selection_membership", "scenario_id", "family_id", "evaluation_fold",
    "context_profile_id", *BUSINESS_FIELDS, "finding_id", "human_rank",
    "relevance_grade", "rationale", "check_id", "check_name", "resource",
    "resource_type", "source_ref", "line_start", "line_end",
    *TECHNICAL_FIELDS,
) + tuple(
    f"{method}_{field}" for method in METHODS for field in METHOD_FINDING_FIELDS
) + ("S", "T", "M", "active_T_channels", "active_M_channels", "automatic_failure_taxonomy")


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def reject_existing_outputs(paths=OUTPUTS, root=REPO) -> None:
    existing = [str(path) for path in paths if (root / path).exists()]
    if existing:
        raise FileExistsError("Existing Phase-7 output: " + ", ".join(existing))


def verify_hashes(expected: dict[str, str], root=REPO) -> None:
    for name, digest in expected.items():
        path = root / name
        if not path.is_file() or sha256(path) != digest:
            raise ValueError(f"Frozen source hash mismatch: {name}")


def load_protocol(root=REPO) -> dict:
    record = (root / PROTOCOL_SHA).read_text(encoding="utf-8").strip().split()
    if len(record) != 2 or record[1] != str(PROTOCOL_PATH):
        raise ValueError("Invalid Phase-7 protocol checksum record")
    if sha256(root / PROTOCOL_PATH) != record[0]:
        raise ValueError("Phase-7 protocol checksum mismatch")
    protocol = json.loads((root / PROTOCOL_PATH).read_text(encoding="utf-8"))
    if protocol["protocol_id"] != PROTOCOL_ID or protocol["status"] != "accepted/frozen":
        raise ValueError("Wrong Phase-7 protocol identity")
    if protocol["frozen_source_sha256"] != SOURCE_HASHES:
        raise ValueError("Phase-7 source inventory mismatch")
    if protocol["evaluator_sha256"] != sha256(Path(__file__)):
        raise ValueError("Phase-7 evaluator hash mismatch")
    if protocol["test_sha256"] != sha256(root / TEST_PATH):
        raise ValueError("Phase-7 test hash mismatch")
    if protocol["specification_sha256"] != sha256(root / SPEC_PATH):
        raise ValueError("Phase-7 specification hash mismatch")
    if protocol["output_paths"] != [str(x) for x in OUTPUTS]:
        raise ValueError("Phase-7 output path mismatch")
    verify_hashes(SOURCE_HASHES, root)
    return protocol


def read_csv(name: str, root=REPO) -> list[dict[str, str]]:
    with (root / name).open(newline="", encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def unique_index(rows: list[dict], key: str, expected_count: int | None = None) -> dict:
    result = {}
    for row in rows:
        value = row.get(key)
        if not value or value in result:
            raise ValueError(f"Missing/duplicate {key}: {value}")
        result[value] = row
    if expected_count is not None and len(result) != expected_count:
        raise ValueError(f"Unexpected {key} population")
    return result


def finite_score(value) -> float:
    number = float(value)
    if not math.isfinite(number):
        raise ValueError("Nonfinite score")
    return number


def rank_positions(scores: list[float], ks=(1, 3)) -> list[dict]:
    values = [finite_score(v) for v in scores]
    counts = Counter(values)
    result = []
    for value in values:
        greater = sum(size for score, size in counts.items() if score > value)
        tied = counts[value]
        row = {"expected_rank": 1 + greater + (tied - 1) / 2}
        for k in ks:
            inclusion = 0.0 if greater >= k else (1.0 if greater + tied <= k else (k - greater) / tied)
            row[f"top{k}"] = inclusion
        result.append(row)
    return result


def pairwise_stats(human_ranks: list[int], scores: list[float]) -> dict:
    n = len(scores)
    if sorted(human_ranks) != list(range(1, n + 1)):
        raise ValueError("Invalid human rank population")
    values = [finite_score(v) for v in scores]
    concordant = inversions = ties = 0
    for i in range(n):
        for j in range(i + 1, n):
            a, b = (i, j) if human_ranks[i] < human_ranks[j] else (j, i)
            if values[a] > values[b]:
                concordant += 1
            elif values[a] < values[b]:
                inversions += 1
            else:
                ties += 1
    total = n * (n - 1) // 2
    return {
        "pair_count": total, "concordant_pairs": concordant,
        "inversion_pairs": inversions, "predicted_tie_pairs": ties,
        "concordance_rate": concordant / total if total else None,
        "inversion_rate": inversions / total if total else None,
        "predicted_tie_rate": ties / total if total else None,
    }


def order_relations(scores: list[float]) -> dict[tuple[int, int], int]:
    values = [finite_score(v) for v in scores]
    return {(i, j): (values[i] > values[j]) - (values[i] < values[j])
            for i in range(len(values)) for j in range(i + 1, len(values))}


def compare_orders(human_ranks: list[int], before: list[float], after: list[float]) -> dict:
    old, new = order_relations(before), order_relations(after)
    if old.keys() != new.keys():
        raise ValueError("Order lengths differ")
    added = removed = ties_created = ties_removed = changed = 0
    for (i, j), old_relation in old.items():
        new_relation = new[i, j]
        human_relation = (human_ranks[j] > human_ranks[i]) - (human_ranks[j] < human_ranks[i])
        old_inv = old_relation == -human_relation
        new_inv = new_relation == -human_relation
        added += int(not old_inv and new_inv)
        removed += int(old_inv and not new_inv)
        ties_created += int(old_relation != 0 and new_relation == 0)
        ties_removed += int(old_relation == 0 and new_relation != 0)
        changed += int(old_relation != new_relation)
    if changed == 0:
        category = "ORDER_IDENTICAL"
    elif added < removed:
        category = "ORDER_CHANGED_HELPFUL"
    elif added > removed:
        category = "ORDER_CHANGED_HARMFUL"
    else:
        category = "ORDER_CHANGED_MIXED_OR_EQUAL"
    return {
        "classification": category, "ordering_identical": changed == 0,
        "pair_relations_changed": changed, "inversions_added": added,
        "inversions_removed": removed, "ties_created": ties_created,
        "ties_removed": ties_removed,
        "scores_changed_order_identical": changed == 0 and before != after,
    }


def size_stratum(n: int) -> str:
    if n in (3, 4):
        return "small"
    if 5 <= n <= 9:
        return "medium"
    if n >= 10:
        return "large"
    raise ValueError("Scenario size outside Phase-7 population")


def sparse_scenario(scenarios: int, families: int) -> bool:
    return scenarios < 3 or families < 2


def sparse_finding(findings: int, scenarios: int, families: int) -> bool:
    return findings < 5 or scenarios < 3 or families < 2


def reconstruct_d025(row: dict[str, str]) -> dict:
    for field, domain in {**TECHNICAL_DOMAINS, **BUSINESS_DOMAINS,
                          "severity_numeric": {"1", "2", "3", "4"}}.items():
        if row.get(field) not in domain:
            raise ValueError(f"Invalid D-025 input {field}={row.get(field)!r}")
    q = lambda value: Fraction(value)
    s = q(int(row["severity_numeric"])) / 4
    direct = int(row["internet_exposure"] == "yes" or row["public_access"] == "yes")
    internet = int(row["reachability"] == "internet" and direct == 0)
    privilege = q(int(row["privilege_impact"])) / 3 if row["privilege_impact"] in {"0", "1", "2", "3"} else q(0)
    iam = max(privilege, int(row["wildcard_action"] == "yes"), int(row["wildcard_resource"] == "yes"))
    encryption = int(row["encryption_missing"] == "yes")
    logging = int(row["logging_missing"] == "yes")
    tech = {
        "direct_public": q(direct), "internet_path": q(internet) / 2,
        "iam_strength": q(iam), "encryption_gap": q(encryption),
        "logging_gap": q(logging),
    }
    t = max(tech.values())
    e = int(row["environment"] == "prod")
    a = int(row["asset_criticality"] == "high")
    d = int(row["data_sensitivity"] == "high")
    interactions = {
        "exposure": q(direct * (e + a + d)) / 3,
        "reachability": q(internet * (e + a + d)) / 6,
        "privilege": q(iam * (e + a)) / 2,
        "encryption": q(encryption * d),
        "logging": q(logging * (e + a)) / 2,
    }
    m = max(interactions.values())
    score = q("0.45") * s + q("0.30") * t + q("0.25") * m
    return {
        "S": float(s), "T": float(t), "M": float(m),
        "direct_public": direct, "internet_path": internet,
        "iam_strength": float(iam), "encryption_gap": encryption,
        "logging_gap": logging,
        "active_T_channels": tuple(k for k, v in tech.items() if v == t and v > 0),
        "active_M_channels": tuple(k for k, v in interactions.items() if v == m and v > 0),
        "contextual_score": float(score),
    }


def taxonomy(channels: dict, business_order_changed: bool,
             has_score_tie: bool, duplicate_signature: bool) -> tuple[str, ...]:
    labels = []
    if channels["direct_public"] or channels["internet_path"]:
        labels.append("exposure_reachability")
    if channels["iam_strength"] > 0:
        labels.append("iam_privilege")
    if channels["encryption_gap"] or channels["logging_gap"]:
        labels.append("protection_control")
    if channels["M"] > 0 and business_order_changed:
        labels.append("business_context_interaction")
    if has_score_tie or duplicate_signature:
        labels.append("tie_feature_resolution")
    return tuple(labels) if labels else ("unclassified",)


def cutoff_sets(scenario_ids: set[str], weak_ids: set[str]) -> dict[str, set[str]]:
    if len(scenario_ids) != 40 or len(weak_ids) != 9 or not weak_ids <= scenario_ids:
        raise ValueError("Invalid D-018 cutoff set")
    return {"main": set(scenario_ids), "cutoff_sensitivity": scenario_ids - weak_ids}


def select_cases(ndcg_by_scenario: dict[str, float],
                 rf_minus_severity: dict[str, float]) -> dict[str, tuple[str, ...]]:
    if set(ndcg_by_scenario) != set(rf_minus_severity) or len(ndcg_by_scenario) < 5:
        raise ValueError("Case-selection scenario mismatch")
    for value in (*ndcg_by_scenario.values(), *rf_minus_severity.values()):
        finite_score(value)
    low_boundary = sorted(ndcg_by_scenario.values())[4]
    degradation_boundary = sorted(rf_minus_severity.values())[4]
    improvement_boundary = sorted(rf_minus_severity.values(), reverse=True)[4]
    result = {}
    for scenario_id in ndcg_by_scenario:
        tags = []
        if ndcg_by_scenario[scenario_id] <= low_boundary:
            tags.append("CASE-A")
        if rf_minus_severity[scenario_id] <= degradation_boundary:
            tags.append("CASE-B")
        if rf_minus_severity[scenario_id] >= improvement_boundary:
            tags.append("CASE-C")
        if tags:
            result[scenario_id] = tuple(tags)
    return dict(sorted(result.items()))


def _numeric(value):
    if value in ("", None, "NA"):
        return None
    return finite_score(value)


def _describe(values: list[float]) -> dict:
    if not values:
        raise ValueError("Cannot summarize empty values")
    return {"mean": statistics.fmean(values), "median": statistics.median(values)}


def validate_join_contract(benchmark: list[dict], fold_by_family: dict,
                           score_tables: dict[str, list[dict]],
                           expected_findings=300, expected_scenarios=40,
                           expected_families=10) -> dict[str, dict]:
    by_finding = unique_index(benchmark, "finding_id", expected_findings)
    by_scenario = defaultdict(list)
    for row in benchmark:
        if not row.get("scenario_id") or not row.get("family_id"):
            raise ValueError("Missing scenario/family identity")
        if row["family_id"] not in fold_by_family:
            raise ValueError("Missing family fold")
        by_scenario[row["scenario_id"]].append(row)
    if len(by_scenario) != expected_scenarios or len(fold_by_family) != expected_families:
        raise ValueError("Unexpected scenario/family population")
    for scenario_id, rows in by_scenario.items():
        if len({r["family_id"] for r in rows}) != 1:
            raise ValueError(f"Scenario has multiple families: {scenario_id}")
        if sorted(int(r["human_rank"]) for r in rows) != list(range(1, len(rows) + 1)):
            raise ValueError(f"Invalid human ranking: {scenario_id}")
        if any(int(r["scenario_size"]) != len(rows) for r in rows):
            raise ValueError(f"Scenario size mismatch: {scenario_id}")
    for name, table in score_tables.items():
        index = unique_index(table, "finding_id", expected_findings)
        if set(index) != set(by_finding):
            raise ValueError(f"Missing/extra score finding: {name}")
        for fid, row in index.items():
            source = by_finding[fid]
            for field in ("scenario_id", "family_id"):
                if row.get(field) != source[field]:
                    raise ValueError(f"{name} {field} mismatch: {fid}")
            if row.get("evaluation_fold") != fold_by_family[source["family_id"]]:
                raise ValueError(f"{name} fold mismatch: {fid}")
    return dict(by_scenario)


def _metric_index(rows, selector=None):
    filtered = [r for r in rows if selector is None or selector(r)]
    keyset = set()
    result = {}
    for row in filtered:
        sid = row["scenario_id"]
        if sid in keyset:
            raise ValueError(f"Duplicate scenario metric: {sid}")
        keyset.add(sid)
        result[sid] = row
    if len(result) != 40:
        raise ValueError("Scenario metric population is not 40")
    return result


def _grouped_scenario_summary(rows: list[dict]) -> dict:
    families = {r["family_id"] for r in rows}
    count = len(rows)
    sparse = sparse_scenario(count, len(families))
    out = {
        "scenario_count": count, "family_count": len(families),
        "finding_count": sum(int(r["scenario_size"]) for r in rows),
        "sparse_group": sparse,
    }
    if not sparse:
        out["ndcg_at_3"] = {
            method: _describe([float(r[f"{method}_ndcg_at_3"]) for r in rows])
            for method in METHODS
        }
        out["core_paired_difference_means"] = {
            field: statistics.fmean(float(r[field]) for r in rows)
            for field in ("contextual_minus_severity", "rf_primary_minus_contextual",
                          "rf_primary_minus_severity")
        }
    return out


def _grouped_finding_summary(rows: list[dict]) -> dict:
    scenarios = {r["scenario_id"] for r in rows}
    families = {r["family_id"] for r in rows}
    sparse = sparse_finding(len(rows), len(scenarios), len(families))
    out = {
        "finding_count": len(rows), "scenario_count": len(scenarios),
        "family_count": len(families), "sparse_group": sparse,
    }
    if not sparse:
        out["mean_rank_displacement"] = {
            method: statistics.fmean(float(r[f"{method}_rank_displacement"]) for r in rows)
            for method in METHODS
        }
    return out


def _write_csv_exclusive(root: Path, path: Path, columns: tuple[str, ...],
                         rows: list[dict]) -> None:
    with (root / path).open("x", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, extrasaction="raise",
                                lineterminator="\n")
        writer.writeheader()
        for row in rows:
            writer.writerow({field: row.get(field, "") for field in columns})


def _load_real(root=REPO) -> dict:
    data = {key: read_csv(path, root) for key, path in SOURCE_PATHS.items()
            if key != "freeze"}
    data["freeze"] = json.loads((root / SOURCE_PATHS["freeze"]).read_text(encoding="utf-8"))
    return data


def build_real_diagnostics(data: dict, protocol: dict) -> tuple[list, list, list, list, dict]:
    """Use only frozen rows. This function is called only behind --run-real."""
    b = data["benchmark"]
    folds = unique_index(data["folds"], "family_id", 10)
    fold_by_family = {f: r["evaluation_fold"] for f, r in folds.items()}
    if set(fold_by_family.values()) != {"1", "2", "3", "4", "5"}:
        raise ValueError("Frozen fold population mismatch")
    if any(set(r["scenario_ids"].split("|")) !=
           {x["scenario_id"] for x in b if x["family_id"] == family}
           for family, r in folds.items()):
        raise ValueError("Fold scenario membership mismatch")
    scenarios = validate_join_contract(
        b, fold_by_family,
        {m: data[k] for m, k in (
            ("severity_only", "severity_scores"),
            ("contextual_rule", "contextual_scores"),
            ("rf_primary", "rf_scores"),
        )},
    )
    benchmark = unique_index(b, "finding_id", 300)
    annotation = unique_index(data["annotation"], "finding_id", 300)
    targets = unique_index(data["targets"], "finding_id", 300)
    packet = unique_index(data["packet"], "finding_id", 300)
    features = unique_index(data["features"], "finding_id")
    context = unique_index(data["context"], "scenario_id", 40)
    mapping = unique_index(data["mapping"], "check_id", 10)
    if set(annotation) != set(benchmark) or set(targets) != set(benchmark) or not set(benchmark) <= set(features):
        raise ValueError("Annotation/target/feature finding population mismatch")
    if set(context) != set(scenarios):
        raise ValueError("Context scenario population mismatch")
    if set(mapping) != {r["check_id"] for r in b}:
        raise ValueError("Severity mapping rule coverage mismatch")
    for fid, row in benchmark.items():
        if any(annotation[fid][k] != row[k] for k in ("scenario_id", "human_rank")):
            raise ValueError(f"Annotation join mismatch: {fid}")
        if any(targets[fid][k] != row[k] for k in ("scenario_id", "human_rank", "relevance_grade")):
            raise ValueError(f"Target join mismatch: {fid}")
        if packet[fid]["scenario_id"] != row["scenario_id"] or packet[fid]["check_id"] != row["check_id"]:
            raise ValueError(f"Packet identity mismatch: {fid}")
        if any(features[fid][k] != row[k] for k in TECHNICAL_FIELDS):
            raise ValueError(f"Frozen feature mismatch: {fid}")
        ctx = context[row["scenario_id"]]
        if any(row[k] != ctx[k] for k in (*BUSINESS_FIELDS, "family_id", "context_profile_id")):
            raise ValueError(f"Scenario context mismatch: {fid}")
    scores = {
        "severity_only": unique_index(data["severity_scores"], "finding_id", 300),
        "contextual_rule": unique_index(data["contextual_scores"], "finding_id", 300),
        "rf_primary": unique_index(data["rf_scores"], "finding_id", 300),
    }
    metric_rows = {
        "severity_only": _metric_index(data["severity_metrics"]),
        "contextual_rule": _metric_index(data["contextual_metrics"], lambda r: r["variant"] == "primary"),
        "rf_primary": _metric_index(data["rf_metrics"], lambda r: r["configuration_id"] == "rf_severity_context_v1"),
        "rf_context_only": _metric_index(data["rf_metrics"], lambda r: r["configuration_id"] == "rf_context_only_v1"),
    }
    if Counter(r["variant"] for r in data["contextual_metrics"]) != {
        "primary": 40, "sensitivity_a": 40, "sensitivity_b": 40,
    }:
        raise ValueError("Contextual variant identity mismatch")
    if Counter(r["configuration_id"] for r in data["rf_metrics"]) != {
        "rf_severity_context_v1": 40, "rf_context_only_v1": 40,
    }:
        raise ValueError("RF configuration identity mismatch")
    paired = {}
    for r in data["paired"]:
        key = (r["comparison_id"], r["metric"], r["scenario_id"])
        if key in paired:
            raise ValueError("Duplicate accepted paired row")
        paired[key] = r
    if len(paired) != 600:
        raise ValueError("Accepted paired population mismatch")
    accepted_family = {}
    for r in data["family"]:
        key = (r["comparison_id"], r["metric"], r["family_id"])
        if key in accepted_family:
            raise ValueError("Duplicate accepted family row")
        accepted_family[key] = r
    if len(accepted_family) != 126:
        raise ValueError("Accepted family population mismatch")
    weak = set(data["freeze"]["final_global_qa"]["forced_or_weak_tiebreak_scenarios"])
    cutoff = cutoff_sets(set(scenarios), weak)
    s_rows, f_rows = [], []
    reconstructed_mismatch = 0
    for sid in sorted(scenarios):
        items = sorted(scenarios[sid], key=lambda r: int(r["human_rank"]))
        family = items[0]["family_id"]
        fold = fold_by_family[family]
        ctx = context[sid]
        n = len(items)
        row = {
            "scenario_id": sid, "family_id": family, "evaluation_fold": fold,
            "scenario_size": n, "scenario_size_stratum": size_stratum(n),
            "context_profile_id": ctx["context_profile_id"],
            **{k: ctx[k] for k in BUSINESS_FIELDS},
        }
        ranks = [int(x["human_rank"]) for x in items]
        score_vectors = {
            "severity_only": [finite_score(scores["severity_only"][x["finding_id"]]["baseline_score"]) for x in items],
            "contextual_rule": [finite_score(scores["contextual_rule"][x["finding_id"]]["contextual_score_primary"]) for x in items],
            "rf_primary": [finite_score(scores["rf_primary"][x["finding_id"]]["primary_score"]) for x in items],
            "rf_context_only": [finite_score(scores["rf_primary"][x["finding_id"]]["context_only_ablation_score"]) for x in items],
        }
        positions = {}
        for method in METHODS:
            mr = metric_rows[method].get(sid)
            if mr is None or mr["family_id"] != family or mr["evaluation_fold"] != fold or int(mr["scenario_size"]) != n:
                raise ValueError(f"Metric identity mismatch: {method}/{sid}")
            for metric in ("ndcg_at_3", "ndcg_at_5", "spearman_priority"):
                value = _numeric(mr[metric])
                if metric == "ndcg_at_3" and value is None:
                    raise ValueError("Missing defined NDCG@3")
                row[f"{method}_{metric}"] = mr[metric] if value is not None else ""
            stats = pairwise_stats(ranks, score_vectors[method])
            row.update({f"{method}_{k}": v for k, v in stats.items()})
            positions[method] = rank_positions(score_vectors[method])
            top1_index = ranks.index(1)
            row[f"{method}_top1_expected_recovery"] = positions[method][top1_index]["top1"]
            row[f"{method}_top3_expected_coverage"] = statistics.fmean(
                positions[method][i]["top3"] for i, rank in enumerate(ranks) if rank <= 3
            )
        comparison_fields = {
            "contextual_minus_severity": "CORE-01",
            "rf_primary_minus_contextual": "CORE-02",
            "rf_primary_minus_severity": "CORE-03",
            "rf_context_only_minus_severity": "ABLATION-01",
            "rf_primary_minus_context_only": "ABLATION-02",
        }
        comparison_methods = {
            "CORE-01": ("contextual_rule", "severity_only"),
            "CORE-02": ("rf_primary", "contextual_rule"),
            "CORE-03": ("rf_primary", "severity_only"),
            "ABLATION-01": ("rf_context_only", "severity_only"),
            "ABLATION-02": ("rf_primary", "rf_context_only"),
        }
        for field, cid in comparison_fields.items():
            key = (cid if cid.startswith("CORE") else cid + "-ndcg_at_3", "ndcg_at_3", sid)
            accepted = paired.get(key)
            method_a, method_b = comparison_methods[cid]
            if (accepted is None or accepted["eligibility"] != "eligible"
                    or accepted["family_id"] != family or accepted["evaluation_fold"] != fold
                    or accepted["method_a"] != method_a or accepted["method_b"] != method_b
                    or int(accepted["scenario_size"]) != n
                    or abs(finite_score(accepted["value_a"]) - float(row[f"{method_a}_ndcg_at_3"])) > 1e-12
                    or abs(finite_score(accepted["value_b"]) - float(row[f"{method_b}_ndcg_at_3"])) > 1e-12):
                raise ValueError(f"Accepted pair identity mismatch: {cid}/{sid}")
            row[field] = finite_score(accepted["paired_difference"])
        ctx_order = compare_orders(ranks, score_vectors["severity_only"], score_vectors["contextual_rule"])
        rf_order = compare_orders(ranks, score_vectors["rf_context_only"], score_vectors["rf_primary"])
        row.update({
            "contextual_order_change_class": ctx_order["classification"],
            "contextual_inversions_added": ctx_order["inversions_added"],
            "contextual_inversions_removed": ctx_order["inversions_removed"],
            "rf_ordering_identical": rf_order["ordering_identical"],
            "rf_pair_relations_changed": rf_order["pair_relations_changed"],
            "rf_ties_created": rf_order["ties_created"],
            "rf_ties_removed": rf_order["ties_removed"],
            "rf_scores_changed_order_identical": rf_order["scores_changed_order_identical"],
            "weak_rank3_rank4_case": sid in weak,
        })
        row["case_selection_membership"] = ""
        s_rows.append(row)
        signatures = Counter(tuple(
            str(mapping[x["check_id"]]["severity_numeric"]) if k == "severity_numeric" else x[k]
            for k in PREDICTOR_SIGNATURE_FIELDS
        ) for x in items)
        old_rel = order_relations(score_vectors["severity_only"])
        new_rel = order_relations(score_vectors["contextual_rule"])
        changed_finding_indexes = {
            index for pair in old_rel if old_rel[pair] != new_rel[pair] for index in pair
        }
        for i, x in enumerate(items):
            fid = x["finding_id"]
            severity_numeric = mapping[x["check_id"]]["severity_numeric"]
            if scores["severity_only"][fid]["check_id"] != x["check_id"] or int(severity_numeric) != int(float(scores["severity_only"][fid]["baseline_score"])):
                raise ValueError(f"D-022 severity lookup mismatch: {fid}")
            vector = {k: x[k] for k in (*TECHNICAL_FIELDS, *BUSINESS_FIELDS)}
            vector["severity_numeric"] = severity_numeric
            channels = reconstruct_d025(vector)
            if abs(channels["contextual_score"] - score_vectors["contextual_rule"][i]) > 1e-12:
                reconstructed_mismatch += 1
            if scores["rf_primary"][fid]["primary_configuration_id"] != "rf_severity_context_v1" or scores["rf_primary"][fid]["ablation_configuration_id"] != "rf_context_only_v1":
                raise ValueError(f"RF score configuration mismatch: {fid}")
            if scores["rf_primary"][fid]["human_rank"] != x["human_rank"] or scores["rf_primary"][fid]["relevance_grade"] != x["relevance_grade"]:
                raise ValueError(f"RF label provenance mismatch: {fid}")
            signature = tuple(vector[k] for k in PREDICTOR_SIGNATURE_FIELDS)
            tied = any(score_vectors[method].count(score_vectors[method][i]) > 1 for method in METHODS)
            labels = taxonomy(channels, i in changed_finding_indexes, tied, signatures[signature] > 1)
            finding = {
                "scenario_id": sid, "family_id": family, "evaluation_fold": fold,
                "finding_id": fid, "human_rank": x["human_rank"],
                "relevance_grade": x["relevance_grade"],
                "check_id": x["check_id"], "check_name": x["check_name"],
                "resource": x["resource"], "resource_type": x["resource_type"],
                "resource_role": x["resource_role"],
                "context_profile_id": ctx["context_profile_id"],
                **{k: x[k] for k in (*BUSINESS_FIELDS, *TECHNICAL_FIELDS)},
                "S": channels["S"], "T": channels["T"], "M": channels["M"],
                "direct_public": channels["direct_public"],
                "internet_path": channels["internet_path"],
                "iam_strength": channels["iam_strength"],
                "encryption_gap": channels["encryption_gap"],
                "logging_gap": channels["logging_gap"],
                "active_T_channels": "|".join(channels["active_T_channels"]),
                "active_M_channels": "|".join(channels["active_M_channels"]),
                "automatic_failure_taxonomy": "|".join(labels),
                "rf_score_difference": score_vectors["rf_primary"][i] - score_vectors["rf_context_only"][i],
            }
            for method in METHODS:
                finding[f"{method}_score"] = score_vectors[method][i]
                finding[f"{method}_expected_predicted_rank"] = positions[method][i]["expected_rank"]
                finding[f"{method}_rank_displacement"] = positions[method][i]["expected_rank"] - ranks[i]
                finding[f"{method}_expected_top1_inclusion"] = positions[method][i]["top1"]
                finding[f"{method}_expected_top3_inclusion"] = positions[method][i]["top3"]
            f_rows.append(finding)
    if reconstructed_mismatch:
        raise ValueError(f"D-025 reconstruction mismatches: {reconstructed_mismatch}")
    if len(s_rows) != 40 or len(f_rows) != 300:
        raise ValueError("Phase-7 output population mismatch")
    case_membership = select_cases(
        {r["scenario_id"]: float(r["rf_primary_ndcg_at_3"]) for r in s_rows},
        {r["scenario_id"]: float(r["rf_primary_minus_severity"]) for r in s_rows},
    )
    for row in s_rows:
        row["case_selection_membership"] = "|".join(case_membership.get(row["scenario_id"], ()))
    family_rows = []
    for family in sorted(folds):
        selected = [r for r in s_rows if r["family_id"] == family]
        findings = [r for r in f_rows if r["family_id"] == family]
        fr = {
            "family_id": family, "evaluation_fold": fold_by_family[family],
            "scenario_count": len(selected), "finding_count": len(findings),
        }
        for method in METHODS:
            values = [float(r[f"{method}_ndcg_at_3"]) for r in selected]
            stats = _describe(values)
            for stat, val in stats.items():
                fr[f"{method}_{stat}_ndcg_at_3"] = val
            fr[f"{method}_scenario_ndcg_at_3_min"] = min(values)
            fr[f"{method}_scenario_ndcg_at_3_max"] = max(values)
        for cid in ("CORE-01", "CORE-02", "CORE-03", "ABLATION-01", "ABLATION-02"):
            key = (cid if cid.startswith("CORE") else cid + "-ndcg_at_3", "ndcg_at_3", family)
            accepted = accepted_family.get(key)
            if accepted is None or int(accepted["eligible_scenario_count"]) != len(selected):
                raise ValueError(f"Accepted family diagnostic mismatch: {cid}/{family}")
            for field in ("mean_paired_difference", "median_paired_difference", "wins", "ties", "losses"):
                fr[f"{cid}_{field}"] = accepted[field]
        family_rows.append(fr)
    case_rows = []
    for finding in f_rows:
        sid = finding["scenario_id"]
        if sid not in case_membership:
            continue
        fid = finding["finding_id"]
        row = {k: finding.get(k, "") for k in CASE_COLUMNS}
        row.update({
            "case_selection_membership": "|".join(case_membership[sid]),
            "context_profile_id": context[sid]["context_profile_id"],
            "rationale": annotation[fid]["rationale"],
            "source_ref": packet[fid]["source_ref"],
            "line_start": packet[fid]["line_start"],
            "line_end": packet[fid]["line_end"],
        })
        case_rows.append(row)
    summary = {
        "protocol_id": PROTOCOL_ID,
        "frozen_source_sha256": SOURCE_HASHES,
        "method_identities": protocol["method_identities"],
        "analysis_role": "descriptive_diagnostic_robustness_only",
        "population": {"findings": 300, "scenarios": 40, "families": 10},
        "tie_policy": protocol["tie_policy"],
        "sparse_thresholds": protocol["sparse_thresholds"],
        "scenario_size_strata": protocol["scenario_size_strata"],
        "case_selection": {
            "rules": protocol["case_selection_policy"],
            "memberships": {sid: list(tags) for sid, tags in case_membership.items()},
            "group_counts": {tag: sum(tag in tags for tags in case_membership.values()) for tag in ("CASE-A", "CASE-B", "CASE-C")},
            "union_count": len(case_membership),
        },
        "context_slices": {},
        "scenario_size_strata_summaries": {},
        "finding_groups": {},
        "family_heterogeneity": family_rows,
        "primary_vs_ablation": {
            "ordering_identical_scenarios": sum(r["rf_ordering_identical"] for r in s_rows),
            "ordering_changed_scenarios": sum(not r["rf_ordering_identical"] for r in s_rows),
            "score_changed_order_identical_scenarios": sum(r["rf_scores_changed_order_identical"] for r in s_rows),
        },
        "d025_reconstruction": {"checked_findings": 300, "absolute_tolerance": 1e-12, "mismatch_count": 0},
        "cutoff_sensitivity": {},
        "contextual_sensitivity": {},
        "limitations": protocol["limitations"],
        "new_confirmatory_tests_run": False, "models_refit": False,
        "baselines_rerun": False, "rf_rerun": False, "labels_modified": False,
    }
    for field in (*BUSINESS_FIELDS, "context_profile_id"):
        summary["context_slices"][field] = {
            value: _grouped_scenario_summary([r for r in s_rows if r[field] == value])
            for value in sorted({r[field] for r in s_rows})
        }
    for stratum in ("small", "medium", "large"):
        summary["scenario_size_strata_summaries"][stratum] = _grouped_scenario_summary(
            [r for r in s_rows if r["scenario_size_stratum"] == stratum]
        )
    technical_groups = {
        field: [r for r in f_rows if (float(r[field]) > 0 if field == "iam_strength" else int(r[field]) == 1)]
        for field in ("direct_public", "internet_path", "iam_strength", "encryption_gap", "logging_gap")
    }
    summary["finding_groups"]["technical_channels"] = {
        field: _grouped_finding_summary(rows) for field, rows in technical_groups.items()
    }
    for field in ("check_id", "resource_role"):
        summary["finding_groups"][field] = {
            value: _grouped_finding_summary([r for r in f_rows if r[field] == value])
            for value in sorted({r[field] for r in f_rows})
        }
    summary["finding_groups"]["check_id_interpretation"] = "POST-HOC RULE DIAGNOSTIC; NOT UNSEEN-RULE GENERALIZATION"
    for name, ids in cutoff.items():
        selected = [r for r in s_rows if r["scenario_id"] in ids]
        summary["cutoff_sensitivity"][name] = {
            "scenario_count": len(selected),
            "ndcg_at_3_scenario_macro": {
                method: statistics.fmean(float(r[f"{method}_ndcg_at_3"]) for r in selected)
                for method in METHODS
            },
            "paired_difference_scenario_macro": {
                field: statistics.fmean(float(r[field]) for r in selected)
                for field in ("contextual_minus_severity", "rf_primary_minus_contextual",
                              "rf_primary_minus_severity", "rf_context_only_minus_severity",
                              "rf_primary_minus_context_only")
            },
        }
    for variant in ("sensitivity_a", "sensitivity_b"):
        index = _metric_index(data["contextual_metrics"], lambda r, v=variant: r["variant"] == v)
        changed = ties = 0
        for sid, items in scenarios.items():
            primary = [finite_score(scores["contextual_rule"][x["finding_id"]]["contextual_score_primary"]) for x in items]
            variant_scores = [finite_score(scores["contextual_rule"][x["finding_id"]][
                "contextual_score_sens_a" if variant == "sensitivity_a" else "contextual_score_sens_b"]) for x in items]
            changed += int(order_relations(primary) != order_relations(variant_scores))
            ties += int(index[sid]["has_score_ties"] == "True")
        summary["contextual_sensitivity"][variant] = {
            "scenario_ndcg_at_3_difference_from_primary": {
                sid: float(index[sid]["ndcg_at_3"]) - float(metric_rows["contextual_rule"][sid]["ndcg_at_3"])
                for sid in sorted(scenarios)
            },
            "ordering_changed_scenarios": changed,
            "ordering_unchanged_scenarios": 40 - changed,
            "scenarios_with_score_ties": ties,
            "role": "secondary_robustness_only",
        }
    return s_rows, family_rows, f_rows, case_rows, summary


def run_real() -> None:
    reject_existing_outputs()
    protocol = load_protocol()
    data = _load_real()
    scenario, family, finding, cases, summary = build_real_diagnostics(data, protocol)
    reject_existing_outputs()
    verify_hashes(SOURCE_HASHES)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for path, columns, rows in (
        (OUTPUTS[0], SCENARIO_COLUMNS, scenario),
        (OUTPUTS[1], FAMILY_COLUMNS, family),
        (OUTPUTS[2], FINDING_COLUMNS, finding),
        (OUTPUTS[3], CASE_COLUMNS, cases),
    ):
        _write_csv_exclusive(REPO, path, columns, rows)
    with (REPO / OUTPUTS[4]).open("x", encoding="utf-8") as stream:
        json.dump(summary, stream, indent=2, sort_keys=True)
        stream.write("\n")
    with (REPO / OUTPUTS[5]).open("x", encoding="utf-8") as stream:
        for path in OUTPUTS[:5]:
            stream.write(f"{sha256(REPO / path)}  {path}\n")
    print(json.dumps({"status": "PASS", "scenario_rows": len(scenario),
                      "family_rows": len(family), "finding_rows": len(finding),
                      "case_rows": len(cases), "d025_mismatches": 0}))


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-real", action="store_true",
                        help="Explicitly authorize the frozen real Phase-7 analysis.")
    args = parser.parse_args(argv)
    if not args.run_real:
        parser.error("Real Phase-7 analysis requires --run-real")
    run_real()
    return 0


if __name__ == "__main__":
    sys.exit(main())

