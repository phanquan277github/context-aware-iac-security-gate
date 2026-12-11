"""Frozen D-031 comparison protocol. Real analysis requires --run-real.

Importing this module and running its synthetic tests never reads real metrics.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import itertools
import json
import math
import statistics
import sys
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path

import numpy as np


REPO = Path(__file__).resolve().parents[1]
PROTOCOL_ID = "phase4-cross-method-comparison-v1"
PROTOCOL_PATH = Path("results/main_benchmark/cross_method_comparison_protocol_v1.json")
PROTOCOL_SHA_PATH = Path("results/main_benchmark/cross_method_comparison_protocol_v1.sha256")
OUT_DIR = Path("results/main_analysis")
OUT_PAIRED = OUT_DIR / "cross_method_comparison_v1_paired.csv"
OUT_FAMILY = OUT_DIR / "cross_method_comparison_v1_family.csv"
OUT_SUMMARY = OUT_DIR / "cross_method_comparison_v1_summary.json"
OUT_SHA = OUT_DIR / "cross_method_comparison_v1.sha256"
OUTPUTS = (OUT_PAIRED, OUT_FAMILY, OUT_SUMMARY, OUT_SHA)
METRICS = ("ndcg_at_3", "ndcg_at_5", "spearman_priority")
METHODS = ("severity_only", "contextual_rule", "rf_primary", "rf_context_only")
METHOD_IDENTITIES = {
    "severity_only": {"acceptance": "D-024", "selector": None},
    "contextual_rule": {"acceptance": "D-027", "selector": {"variant": "primary"}},
    "rf_primary": {"acceptance": "D-030", "selector": {
        "configuration_id": "rf_severity_context_v1"}},
    "rf_context_only": {"acceptance": "D-030",
                        "role": "secondary_controlled_ablation",
                        "selector": {"configuration_id": "rf_context_only_v1"}},
}
SOURCE_PATHS = {
    "severity_only": "results/main_baselines/severity_baseline_v1_scenario_metrics.csv",
    "contextual_rule": "results/main_baselines/contextual_baseline_v1_scenario_metrics.csv",
    "rf_primary": "results/main_ml/random_forest_v1_scenario_metrics.csv",
    "rf_context_only": "results/main_ml/random_forest_v1_scenario_metrics.csv",
}
BENCHMARK_PATH = "results/main_benchmark/benchmark_v1.csv"
FOLD_MANIFEST_PATH = "results/main_benchmark/family_fold_manifest_v1.csv"
SPECIFICATION_PATH = "docs/phase4_cross_method_comparison_v1.md"
SYNTHETIC_TEST_PATH = "scripts/test_compare_phase4_methods_v1.py"
ACCEPTANCE_PATHS = (
    "results/main_baselines/severity_baseline_v1_acceptance.json",
    "results/main_baselines/contextual_baseline_v1_acceptance.json",
    "results/main_ml/random_forest_v1_acceptance.json",
)
CORE = (
    ("CORE-01", "contextual_rule", "severity_only", "ndcg_at_3"),
    ("CORE-02", "rf_primary", "contextual_rule", "ndcg_at_3"),
    ("CORE-03", "rf_primary", "severity_only", "ndcg_at_3"),
)
SECONDARY = tuple(
    (core_id + "-" + metric, a, b, metric)
    for core_id, a, b, _ in CORE
    for metric in ("ndcg_at_5", "spearman_priority")
) + tuple(
    (ablation_id + "-" + metric, a, b, metric)
    for ablation_id, a, b in (
        ("ABLATION-01", "rf_context_only", "severity_only"),
        ("ABLATION-02", "rf_primary", "rf_context_only"),
    )
    for metric in METRICS
)
ALL_COMPARISONS = CORE + SECONDARY
WIN_TIE_LOSS_TOLERANCE = 1e-12
PERMUTATION_TOLERANCE = 1e-12
BOOTSTRAP_SEED = 20261007
BOOTSTRAP_REPLICATES = 10000
ALPHA = 0.05

PAIRED_COLUMNS = (
    "analysis_protocol_id", "comparison_id", "analysis_role", "method_a",
    "method_b", "metric", "scenario_id", "family_id", "evaluation_fold",
    "scenario_size", "value_a", "value_b", "paired_difference",
    "eligibility", "exclusion_reason", "win_tie_loss",
)
FAMILY_COLUMNS = (
    "analysis_protocol_id", "comparison_id", "analysis_role", "metric",
    "family_id", "eligible_scenario_count", "mean_paired_difference",
    "median_paired_difference", "wins", "ties", "losses",
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def reject_existing_outputs(paths=OUTPUTS) -> None:
    existing = [str(path) for path in paths if (REPO / path).exists()]
    if existing:
        raise FileExistsError("Existing D-031 output: " + ", ".join(existing))


def read_protocol() -> dict:
    record = (REPO / PROTOCOL_SHA_PATH).read_text(encoding="utf-8").strip().split()
    if len(record) != 2 or record[1] != str(PROTOCOL_PATH):
        raise ValueError("Invalid D-031 protocol checksum record")
    if sha256(REPO / PROTOCOL_PATH) != record[0]:
        raise ValueError("D-031 protocol checksum mismatch")
    protocol = json.loads((REPO / PROTOCOL_PATH).read_text(encoding="utf-8"))
    if protocol["protocol_id"] != PROTOCOL_ID:
        raise ValueError("Wrong D-031 protocol ID")
    if protocol["evaluator_sha256"] != sha256(Path(__file__)):
        raise ValueError("D-031 evaluator hash mismatch")
    if (protocol["specification_path"] != SPECIFICATION_PATH or
            protocol["specification_sha256"] != sha256(REPO / SPECIFICATION_PATH)):
        raise ValueError("D-031 specification hash mismatch")
    if (protocol["synthetic_test_path"] != SYNTHETIC_TEST_PATH or
            protocol["synthetic_test_sha256"] != sha256(REPO / SYNTHETIC_TEST_PATH)):
        raise ValueError("D-031 synthetic test hash mismatch")
    if (protocol["method_sources"] != SOURCE_PATHS or
            protocol["benchmark_path"] != BENCHMARK_PATH or
            protocol["family_fold_manifest_path"] != FOLD_MANIFEST_PATH or
            protocol["output_paths"] != [str(x) for x in OUTPUTS]):
        raise ValueError("D-031 source/output path contract mismatch")
    if protocol["method_identities"] != METHOD_IDENTITIES:
        raise ValueError("D-031 method identity contract mismatch")
    if protocol["core_comparisons"] != [list(c) for c in CORE]:
        raise ValueError("Core comparison contract mismatch")
    if protocol["secondary_comparisons"] != [list(c) for c in SECONDARY]:
        raise ValueError("Secondary comparison contract mismatch")
    if protocol["parameters"] != {
        "alpha": ALPHA, "win_tie_loss_tolerance": WIN_TIE_LOSS_TOLERANCE,
        "permutation_tolerance": PERMUTATION_TOLERANCE,
        "bootstrap_seed": BOOTSTRAP_SEED,
        "bootstrap_replicates": BOOTSTRAP_REPLICATES,
        "bootstrap_ci": "percentile_95_numpy_linear",
        "permutation": "complete_family_label_swap_two_sided",
    }:
        raise ValueError("D-031 parameter contract mismatch")
    source_paths = [item["path"] for item in protocol["frozen_sources"]]
    required_paths = set(SOURCE_PATHS.values()) | {
        BENCHMARK_PATH, FOLD_MANIFEST_PATH, *ACCEPTANCE_PATHS,
    }
    if len(source_paths) != len(set(source_paths)) or set(source_paths) != required_paths:
        raise ValueError("D-031 frozen source inventory mismatch")
    for item in protocol["frozen_sources"]:
        if sha256(REPO / item["path"]) != item["sha256"]:
            raise ValueError("Frozen source hash mismatch: " + item["path"])
    return protocol


def read_csv(path: Path) -> list[dict]:
    with (REPO / path).open(newline="", encoding="utf-8") as stream:
        return list(csv.DictReader(stream))


def select_method_rows(rows: list[dict], method: str) -> list[dict]:
    if method == "severity_only":
        if any("variant" in row or "configuration_id" in row for row in rows):
            raise ValueError("Unexpected severity method selector")
        return rows
    if method == "contextual_rule":
        if Counter(row.get("variant") for row in rows) != {
            "primary": 40, "sensitivity_a": 40, "sensitivity_b": 40,
        }:
            raise ValueError("Contextual variant population mismatch")
        return [row for row in rows if row["variant"] == "primary"]
    expected = {"rf_severity_context_v1": 40, "rf_context_only_v1": 40}
    if Counter(row.get("configuration_id") for row in rows) != expected:
        raise ValueError("RF configuration population mismatch")
    configuration = {
        "rf_primary": "rf_severity_context_v1",
        "rf_context_only": "rf_context_only_v1",
    }[method]
    return [row for row in rows if row["configuration_id"] == configuration]


def parse_metric(value: str, metric: str, scenario_size: int) -> float | None:
    if value == "":
        if metric != "ndcg_at_5" or scenario_size >= 5:
            if metric != "spearman_priority":
                raise ValueError("Unexpected undefined metric")
        return None
    try:
        number = float(value)
    except (TypeError, ValueError) as exc:
        raise ValueError("Invalid metric value") from exc
    if not math.isfinite(number):
        raise ValueError("Nonfinite defined metric")
    if metric.startswith("ndcg") and not 0 <= number <= 1 + 1e-12:
        raise ValueError("NDCG out of range")
    if metric == "spearman_priority" and not -1 - 1e-12 <= number <= 1 + 1e-12:
        raise ValueError("Spearman out of range")
    if metric == "ndcg_at_3" and scenario_size < 3:
        raise ValueError("NDCG@3 ineligible scenario")
    if metric == "ndcg_at_5" and scenario_size < 5:
        raise ValueError("NDCG@5 ineligible scenario")
    return number


def validate_method_alignment(method_rows: dict[str, list[dict]],
                              expected: dict[str, tuple[str, str, int]]) -> dict:
    if set(method_rows) != set(METHODS) or len(expected) != 40:
        raise ValueError("Method or scenario population mismatch")
    aligned = {}
    for method, rows in method_rows.items():
        if len(rows) != 40:
            raise ValueError("Method row count mismatch")
        index = {}
        for row in rows:
            sid = row["scenario_id"]
            if sid in index or sid not in expected:
                raise ValueError("Duplicate or unexpected scenario")
            family, fold, size = expected[sid]
            if (row["family_id"], row["evaluation_fold"], int(row["scenario_size"])) != (family, fold, size):
                raise ValueError("Scenario/family/fold/size mismatch")
            index[sid] = {**row, **{
                metric: parse_metric(row[metric], metric, size) for metric in METRICS
            }}
            if (index[sid]["ndcg_at_3"] is None or
                    (index[sid]["ndcg_at_5"] is None) != (size < 5)):
                raise ValueError("NDCG eligibility mismatch")
        if set(index) != set(expected):
            raise ValueError("Missing scenario")
        aligned[method] = index
    return aligned


def win_tie_loss(difference: float) -> str:
    if difference > WIN_TIE_LOSS_TOLERANCE:
        return "win"
    if difference < -WIN_TIE_LOSS_TOLERANCE:
        return "loss"
    return "tie"


def pair_rows(aligned: dict, comparison: tuple) -> list[dict]:
    comparison_id, method_a, method_b, metric = comparison
    role = "core" if comparison in CORE else "secondary_exploratory"
    result = []
    for sid in sorted(aligned[method_a]):
        a, b = aligned[method_a][sid], aligned[method_b][sid]
        for identity in ("family_id", "evaluation_fold", "scenario_size"):
            if a[identity] != b[identity]:
                raise ValueError("Paired identity mismatch")
        va, vb = a[metric], b[metric]
        eligible = va is not None and vb is not None
        diff = va - vb if eligible else None
        reason = "" if eligible else (
            "scenario_size_below_5" if metric == "ndcg_at_5" else "undefined_spearman"
        )
        result.append({
            "analysis_protocol_id": PROTOCOL_ID,
            "comparison_id": comparison_id, "analysis_role": role,
            "method_a": method_a, "method_b": method_b, "metric": metric,
            "scenario_id": sid, "family_id": a["family_id"],
            "evaluation_fold": a["evaluation_fold"],
            "scenario_size": a["scenario_size"],
            "value_a": va, "value_b": vb, "paired_difference": diff,
            "eligibility": "eligible" if eligible else "excluded",
            "exclusion_reason": reason,
            "win_tie_loss": win_tie_loss(diff) if eligible else "",
        })
    return result


def exact_family_permutation(rows: list[dict]) -> tuple[float, int]:
    eligible = [row for row in rows if row["eligibility"] == "eligible"]
    if not eligible:
        raise ValueError("No eligible scenarios")
    by_family = defaultdict(list)
    for row in eligible:
        d = row["paired_difference"]
        if not isinstance(d, (int, float)) or not math.isfinite(d):
            raise ValueError("Nonfinite paired difference")
        by_family[row["family_id"]].append(d)
    totals = [math.fsum(by_family[family]) for family in sorted(by_family)]
    n = len(eligible)
    observed = math.fsum(totals) / n
    extreme = 0
    assignments = 2 ** len(totals)
    for signs in itertools.product((-1, 1), repeat=len(totals)):
        statistic = math.fsum(sign * total for sign, total in zip(signs, totals)) / n
        extreme += abs(statistic) >= abs(observed) - PERMUTATION_TOLERANCE
    return extreme / assignments, assignments


def holm_adjust(raw_p_values: dict[str, float]) -> dict[str, float]:
    ordered = sorted(raw_p_values, key=lambda key: (raw_p_values[key], key))
    adjusted, running, m = {}, 0.0, len(ordered)
    for i, key in enumerate(ordered):
        p = raw_p_values[key]
        if not math.isfinite(p) or not 0 <= p <= 1:
            raise ValueError("Invalid raw p-value")
        running = max(running, min(1.0, (m - i) * p))
        adjusted[key] = running
    return adjusted


def cluster_bootstrap(rows: list[dict], *, seed: int = BOOTSTRAP_SEED,
                      replicates: int = BOOTSTRAP_REPLICATES) -> tuple[float, float]:
    by_family = defaultdict(list)
    for row in rows:
        if row["eligibility"] == "eligible":
            by_family[row["family_id"]].append(row["paired_difference"])
    families = sorted(by_family)
    if not families or replicates < 1:
        raise ValueError("Invalid cluster bootstrap population")
    totals = [math.fsum(by_family[f]) for f in families]
    counts = [len(by_family[f]) for f in families]
    rng = np.random.default_rng(seed)
    draws = []
    for _ in range(replicates):
        sample = rng.integers(0, len(families), size=len(families))
        draws.append(math.fsum(totals[i] for i in sample) / sum(counts[i] for i in sample))
    low, high = np.quantile(draws, [0.025, 0.975], method="linear")
    return float(low), float(high)


def summarize_pair(rows: list[dict]) -> tuple[dict, list[dict]]:
    eligible = [row for row in rows if row["eligibility"] == "eligible"]
    if not eligible:
        raise ValueError("No paired eligible scenarios")
    differences = [row["paired_difference"] for row in eligible]
    classes = Counter(row["win_tie_loss"] for row in eligible)
    grouped = defaultdict(list)
    for row in eligible:
        grouped[row["family_id"]].append(row["paired_difference"])
    sample = eligible[0]
    family_rows = []
    for family, ds in sorted(grouped.items()):
        c = Counter(map(win_tie_loss, ds))
        family_rows.append({
            "analysis_protocol_id": PROTOCOL_ID,
            "comparison_id": sample["comparison_id"],
            "analysis_role": sample["analysis_role"], "metric": sample["metric"],
            "family_id": family, "eligible_scenario_count": len(ds),
            "mean_paired_difference": math.fsum(ds) / len(ds),
            "median_paired_difference": statistics.median(ds),
            "wins": c["win"], "ties": c["tie"], "losses": c["loss"],
        })
    raw_p, assignments = exact_family_permutation(rows)
    ci_low, ci_high = cluster_bootstrap(rows)
    summary = {
        "comparison_id": sample["comparison_id"],
        "analysis_role": sample["analysis_role"],
        "method_a": sample["method_a"], "method_b": sample["method_b"],
        "metric": sample["metric"], "eligible_scenarios": len(eligible),
        "represented_families": len(grouped),
        "delta_macro": math.fsum(differences) / len(differences),
        "median_paired_difference": statistics.median(differences),
        "wins": classes["win"], "ties": classes["tie"], "losses": classes["loss"],
        "win_proportion_including_ties": classes["win"] / len(eligible),
        "win_proportion_excluding_ties": (
            classes["win"] / (classes["win"] + classes["loss"])
            if classes["win"] + classes["loss"] else None
        ),
        "exact_assignments": assignments, "raw_two_sided_p": raw_p,
        "bootstrap_percentile_95": [ci_low, ci_high],
    }
    return summary, family_rows


def validate_pair_coverage(comparison: tuple, rows: list[dict]) -> None:
    _, a, b, metric = comparison
    eligible = [row for row in rows if row["eligibility"] == "eligible"]
    families = {row["family_id"] for row in eligible}
    if metric == "ndcg_at_3":
        expected = (40, 10)
    elif metric == "ndcg_at_5":
        expected = (20, 7)
    elif "severity_only" in (a, b):
        expected = (24, 7)
    else:
        expected = (40, 10)
    if (len(eligible), len(families)) != expected:
        raise ValueError("Pairwise coverage mismatch: " + comparison[0])


def build_expected_scenarios(benchmark: list[dict], manifest: list[dict]) -> dict:
    scenarios = defaultdict(list)
    for row in benchmark:
        scenarios[row["scenario_id"]].append(row)
    if len(benchmark) != 300 or len(scenarios) != 40:
        raise ValueError("Frozen benchmark population mismatch")
    if len(manifest) != 10 or len({r["family_id"] for r in manifest}) != 10:
        raise ValueError("Frozen family manifest mismatch")
    expected = {}
    for item in manifest:
        for sid in item["scenario_ids"].split("|"):
            if sid in expected or sid not in scenarios:
                raise ValueError("Duplicate/unexpected manifest scenario")
            rows = scenarios[sid]
            if len(rows) < 3 or {r["family_id"] for r in rows} != {item["family_id"]}:
                raise ValueError("Benchmark/manifest family mismatch")
            expected[sid] = (item["family_id"], item["evaluation_fold"], len(rows))
    if set(expected) != set(scenarios):
        raise ValueError("Manifest does not cover benchmark")
    return expected


def run_real() -> None:
    reject_existing_outputs()
    protocol = read_protocol()
    paths = protocol["method_sources"]
    severity = read_csv(Path(paths["severity_only"]))
    contextual = read_csv(Path(paths["contextual_rule"]))
    rf = read_csv(Path(paths["rf_primary"]))
    method_rows = {
        "severity_only": select_method_rows(severity, "severity_only"),
        "contextual_rule": select_method_rows(contextual, "contextual_rule"),
        "rf_primary": select_method_rows(rf, "rf_primary"),
        "rf_context_only": select_method_rows(rf, "rf_context_only"),
    }
    expected = build_expected_scenarios(
        read_csv(Path(protocol["benchmark_path"])),
        read_csv(Path(protocol["family_fold_manifest_path"])),
    )
    aligned = validate_method_alignment(method_rows, expected)
    paired, family, summaries = [], [], []
    for comparison in ALL_COMPARISONS:
        rows = pair_rows(aligned, comparison)
        validate_pair_coverage(comparison, rows)
        summary, family_rows = summarize_pair(rows)
        paired.extend(rows)
        family.extend(family_rows)
        summaries.append(summary)
    core_p = holm_adjust({s["comparison_id"]: s["raw_two_sided_p"] for s in summaries if s["analysis_role"] == "core"})
    secondary_p = holm_adjust({s["comparison_id"]: s["raw_two_sided_p"] for s in summaries if s["analysis_role"] == "secondary_exploratory"})
    if len(core_p) != 3 or len(secondary_p) != 12:
        raise ValueError("Multiplicity family mismatch")
    for summary in summaries:
        summary["holm_adjusted_p"] = (core_p | secondary_p)[summary["comparison_id"]]
    result = {
        "analysis_protocol_id": PROTOCOL_ID,
        "created_at_utc": datetime.now(timezone.utc).isoformat(),
        "protocol_sha256": sha256(REPO / PROTOCOL_PATH),
        "frozen_sources": protocol["frozen_sources"],
        "method_identities": protocol["method_identities"],
        "core_hypothesis_family": [c[0] for c in CORE],
        "secondary_exploratory_family": [c[0] for c in SECONDARY],
        "alpha_reference": ALPHA,
        "permutation_method": "complete_two_sided_family_label_swap",
        "permutation_tolerance": PERMUTATION_TOLERANCE,
        "family_exchangeability_assumption": "conditional family-level label exchangeability/sign symmetry; not design-based randomization",
        "bootstrap": {"seed": BOOTSTRAP_SEED, "replicates": BOOTSTRAP_REPLICATES,
                      "rng": "numpy.random.default_rng", "ci": "95% percentile, numpy linear quantile",
                      "role": "descriptive uncertainty only"},
        "win_tie_loss_tolerance": WIN_TIE_LOSS_TOLERANCE,
        "statistical_plan_provenance": "pre-specified experimental components with post-result family-aware formal paired analysis",
        "interpretation_limitations": protocol["interpretation_limitations"],
        "runtime": {"python": sys.version.split()[0], "numpy": np.__version__},
        "comparisons": summaries,
    }
    (REPO / OUT_DIR).mkdir(parents=True, exist_ok=True)
    for path, columns, rows in ((OUT_PAIRED, PAIRED_COLUMNS, paired),
                                (OUT_FAMILY, FAMILY_COLUMNS, family)):
        with (REPO / path).open("x", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=columns, lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)
    with (REPO / OUT_SUMMARY).open("x", encoding="utf-8") as stream:
        json.dump(result, stream, indent=2, ensure_ascii=False)
        stream.write("\n")
    with (REPO / OUT_SHA).open("x", encoding="utf-8") as stream:
        for path in (OUT_PAIRED, OUT_FAMILY, OUT_SUMMARY):
            stream.write(f"{sha256(REPO / path)}  {path}\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-real", action="store_true")
    args = parser.parse_args()
    if not args.run_real:
        parser.error("D-031B is protocol freeze only; real analysis requires --run-real")
    run_real()


if __name__ == "__main__":
    main()
