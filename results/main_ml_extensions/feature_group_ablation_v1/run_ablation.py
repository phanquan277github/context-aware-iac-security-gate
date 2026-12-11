"""OOF feature-group ablation trên dữ liệu đã freeze."""
import argparse
from collections import defaultdict
import csv
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(REPO))
from scripts import evaluate_random_forest_v1 as rf
from scripts import compare_phase4_methods_v1 as stats

PROTOCOL_SHA = "5f204fe1a930cb3c3e0e399d3647a21d38b490b408351ca32352bad18827425e"
D033_ACCEPTANCE = REPO / "results/main_analysis/cross_method_comparison_v1_acceptance.json"
D030_ACCEPTANCE = REPO / "results/main_ml/random_forest_v1_acceptance.json"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def json_file(path):
    return json.loads(path.read_bytes())


def load_inputs():
    path = HERE / "protocol.json"
    if (digest(path) != PROTOCOL_SHA or (HERE / "protocol.sha256").read_text() != f"{PROTOCOL_SHA}  protocol.json\n"):
        raise ValueError("Supplementary protocol checksum mismatch")
    experiment = json_file(path)
    rf_contract = rf.load_protocol()
    stats_contract = stats.read_protocol()
    official = json_file(D030_ACCEPTANCE)
    d033 = json_file(D033_ACCEPTANCE)
    for x in official["result_artifacts"].values():
        assert digest(REPO / x["path"]) == x["sha256"], x["path"]
    for p, value in d033["result_artifact_sha256"].items():
        assert digest(REPO / p) == value, p
    return experiment, rf_contract, stats_contract


def adapted_pipeline(fields):
    # Project the frozen primary pipeline onto the prespecified subset.
    pipe = rf.make_pipeline(rf.PRIMARY_ID)
    original = pipe.named_steps["preprocessing"].transformers
    transformers = []
    for name, transformer, columns in original:
        selected = [field for field in columns if field in fields]
        if not selected:
            continue
        if name == "categorical":
            transformer.set_params(categories=[rf.CATEGORIES[field] for field in selected])
        transformers.append((name, transformer, selected))
    pipe.set_params(preprocessing__transformers=transformers)
    assert pipe.named_steps["model"].get_params() == rf.RandomForestRegressor(**rf.RF_PARAMS).get_params()
    return pipe


def write_csv(path, rows):
    with path.open("x", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def scenario_rows(benchmark, scores, folds):
    by_scenario = defaultdict(list)
    for row in benchmark:
        by_scenario[row["scenario_id"]].append(row)
    metrics = {}
    combined = []
    for name, values in scores.items():
        metrics[name] = {}
        for sid, rows in sorted(by_scenario.items()):
            family, = {r["family_id"] for r in rows}
            row = {"method": name, "scenario_id": sid, "family_id": family, "evaluation_fold": str(folds[family]),
                   **rf.scenario_metrics([int(r["relevance_grade"]) for r in rows],
                                        [int(r["human_rank"]) for r in rows],
                                        [values[r["finding_id"]] for r in rows])}
            metrics[name][sid] = row
            combined.append(row)
    return metrics, combined


def paired_results(metrics, design):
    contrasts = design["statistics"]["holm_families"]
    primary = [(a,b,"ndcg_at_3") for a,b in contrasts["primary"]]
    secondary = [(a,b,m) for a,b in contrasts["primary"] for m in stats.METRICS[1:]]
    secondary += [(a,b,m) for a,b in contrasts["secondary_named"] for m in stats.METRICS]
    assert (len(primary), len(secondary)) == (3, 15)
    summaries, scenario_pairs, family_pairs = [], [], []
    for role, comparisons in [("primary", primary), ("secondary_exploratory", secondary)]:
        current = []
        for a, b, metric in comparisons:
            comparison = f"{a}-{b}-{metric}"
            rows = stats.pair_rows(metrics, (comparison, a, b, metric))
            for row in rows:
                row.update(analysis_protocol_id=design["id"], analysis_role=role)
            summary, families = stats.summarize_pair(rows)
            if metric == "ndcg_at_3":
                assert (summary["eligible_scenarios"], summary["represented_families"]) == (40, 10)
            elif metric == "ndcg_at_5":
                assert (summary["eligible_scenarios"], summary["represented_families"]) == (20, 7)
            current.append(summary)
            scenario_pairs.extend(rows)
            family_pairs.extend(families)
        adjusted = stats.holm_adjust({x["comparison_id"]: x["raw_two_sided_p"] for x in current})
        for x in current:
            x["holm_adjusted_p"] = adjusted[x["comparison_id"]]
            x["holm_family_size"] = len(current)
        summaries.extend(current)
    return summaries, scenario_pairs, family_pairs


def run(output):
    experiment, rf_contract, compare_contract = load_inputs()
    names = ["oof_scores.csv", "scenario_metrics.csv", "paired_scenarios.csv", "paired_families.csv", "summary.json"]
    if any((output / p).exists() for p in names):
        raise FileExistsError("Ablation output already exists")
    benchmark = rf.read_csv(REPO / rf.BENCHMARK_PATH)
    ids = [row["finding_id"] for row in benchmark]
    folds = rf.unique_mapping(rf.read_csv(REPO / rf.FOLD_PATH), "family_id", "evaluation_fold")
    severity = rf.unique_mapping(rf.read_csv(REPO / rf.SEVERITY_PATH), "check_id", "severity_numeric")
    assert len(ids) == len(set(ids)) == 300 and len({r["scenario_id"] for r in benchmark}) == 40
    assert len(folds) == 10 and set(folds.values()) == {str(i) for i in range(1, 6)}
    assert set(folds) == {r["family_id"] for r in benchmark} and set(severity) == {r["check_id"] for r in benchmark}
    raw_refs = rf.read_csv(REPO / rf.OUT_SCORES)
    refs = {r["finding_id"]: r for r in raw_refs}
    assert len(raw_refs) == len(refs) == 300 and set(refs) == set(ids)
    for row in benchmark:
        reference = refs[row["finding_id"]]
        for key in ("scenario_id", "family_id", "human_rank", "relevance_grade", "priority_target_norm"):
            assert reference[key] == row[key], (row["finding_id"], key)
        assert reference["evaluation_fold"] == folds[row["family_id"]]
        assert reference["primary_configuration_id"] == rf.PRIMARY_ID
        assert reference["ablation_configuration_id"] == rf.ABLATION_ID
    groups = experiment["predictor_groups"]
    configured = experiment["models"]
    variants = {name: [k for k in rf.PRIMARY_FIELDS if any(k in groups[group] for group in configured[name]["groups"])]
                for name in configured}
    assert variants["M3"] == list(rf.PRIMARY_FIELDS) and variants["M4"] == list(rf.ABLATION_FIELDS)
    scores = {name: {} for name in configured}
    for name, key in [("M3","primary_score"), ("M4","context_only_ablation_score")]:
        scores[name] = {i: float(x[key]) for i,x in refs.items()}
        assert all(np.isfinite(x) for x in scores[name].values())
    fold_audit = []
    for fold in range(1, 6):
        train = [r for r in benchmark if folds[r["family_id"]] != str(fold)]
        test = [r for r in benchmark if folds[r["family_id"]] == str(fold)]
        rf.validate_family_partition(train,test)
        assert not {x["scenario_id"] for x in train} & {x["scenario_id"] for x in test}
        x_train = rf.predictor_frame(train, rf.PRIMARY_ID, severity)
        x_test = rf.predictor_frame(test, rf.PRIMARY_ID, severity)
        y = np.array([float(row["priority_target_norm"]) for row in train])
        assert np.all(np.isfinite(y) & (y >= 0) & (y <= 1))
        for name in ("A1","A2","A3"):
            fields = variants[name]
            pipe = adapted_pipeline(fields)
            pipe.fit(x_train[fields], y)
            pred = pipe.predict(x_test[fields])
            assert list(pipe.feature_names_in_) == fields and len(pred) == len(test)
            assert np.all(np.isfinite(pred))
            for row, value in zip(test, pred):
                id = row["finding_id"]
                assert id not in scores[name]
                scores[name][id] = float(value)
        fold_audit.append({"fold": fold, "train_findings": len(train), "test_findings": len(test),
                           "test_families": sorted({r["family_id"] for r in test})})
    assert all(len(mapping)==300 and set(mapping)==set(ids) for mapping in scores.values())
    metrics, all_metrics = scenario_rows(benchmark, scores, folds)
    for row in rf.read_csv(REPO / rf.OUT_SCENARIOS):
        method = {rf.PRIMARY_ID: "M3",rf.ABLATION_ID: "M4"}[row["configuration_id"]]
        for k in stats.METRICS:
            expected = float(row[k]) if row[k] != "" else None
            assert metrics[method][row["scenario_id"]][k] == expected, (method,row["scenario_id"],k)
    comparisons, paired, by_family = paired_results(metrics, experiment)
    long = [{"method": name, "finding_id": row["finding_id"], "scenario_id": row["scenario_id"],
             "family_id": row["family_id"], "evaluation_fold": folds[row["family_id"]],
             "priority_score": scores[name][row["finding_id"]]}
            for name in ("A1","A2","A3") for row in sorted(benchmark, key=lambda r:r["finding_id"])]
    assert len(long)==900 and len(all_metrics)==200 and len(paired)==18*40
    overall = {name:{k: {"mean": rf.macro_defined(list(index.values()), k),
                          "defined": sum(row[k] is not None for row in index.values())} for k in stats.METRICS}
               for name,index in metrics.items()}
    summary={"protocol_sha256": PROTOCOL_SHA, "runtime": rf.runtime_versions(), "preprocessing_version": rf.PREPROCESSING_VERSION,
             "rf_parameters": rf.RF_PARAMS, "variants": variants, "folds": fold_audit, "method_macro": overall,
             "comparisons": comparisons, "frozen_rf_sources": rf_contract["frozen_sources"],
             "frozen_statistics_parameters": compare_contract["parameters"], "new_prediction_counts": {"A1":300,"A2":300,"A3":300},
             "benchmark": experiment["frozen_population"], "reused_D030_result_parity": "exact"}
    output.mkdir(parents=True, exist_ok=True)
    for filename, rows in zip(names, (long, all_metrics, paired, by_family)):
        write_csv(output/filename, rows)
    with (output/"summary.json").open("x", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=2, allow_nan=False)
        f.write("\n")
    print(json.dumps({"method_macro": overall, "comparisons": comparisons}, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-dir", type=Path, required=True)
    run(parser.parse_args().output_dir)
