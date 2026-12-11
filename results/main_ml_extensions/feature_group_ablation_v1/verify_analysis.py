"""QA các kết quả bổ sung và các byte đã freeze, sử dụng OOF đã lưu."""
from collections import Counter
import itertools
import json
import math
from pathlib import Path
import subprocess

from run_ablation import D030_ACCEPTANCE, D033_ACCEPTANCE, HERE, REPO, digest, json_file, load_inputs, rf, stats, scenario_rows

CI = REPO.parent / "context-aware-iac-security-gate-ci"
P8 = REPO / "results/prototype/phase8_extended_v1"
SENS = REPO / "results/prototype/context_sensitivity_v1"
TRUSTED_RUNTIME = "bfb442e830511c657520d1477931593564459e29"
ARCHIVE = "security_gate_payload/ci-gate-v1.tar"
ARCHIVE_SHA = "975ae49a69a61af6e06d64c081368d31ed0308856677f2e7a64fadb97d76d434"


def checksum(cwd, path):
    p = subprocess.run(["sha256sum","--check","--strict",str(path)], cwd=cwd,
                       check=True, text=True, capture_output=True)
    return sum(line.endswith(": OK") for line in p.stdout.splitlines())


def integrity():
    policy = json_file(REPO / "results/main_benchmark/phase8_prototype_policy_v1.json")
    d036 = json_file(REPO / "results/main_analysis/phase7_error_analysis_v1_acceptance.json")
    d038 = json_file(REPO / "results/prototype/model_v1/deployment_model_v1_acceptance.json")
    groups = {
        "D037D_policy_source_pins": policy["frozen_source_sha256"],
        "D030_result_pins": {x["path"]:x["sha256"] for x in json_file(D030_ACCEPTANCE)["result_artifacts"].values()},
        "D033_result_pins": json_file(D033_ACCEPTANCE)["result_artifact_sha256"],
        "D036_result_pins": d036["d035_result_artifact_sha256"],
        "D038_package_pins": d038["package_artifacts_sha256"],
    }
    for _, pins in groups.items():
        for path, expected in pins.items():
            assert digest(REPO/path) == expected, path
    manifest_paths = [
        "results/main_baselines/severity_baseline_v1.sha256",
        "results/main_baselines/contextual_baseline_v1.sha256",
        "results/main_ml_extensions/m5_xgboost_v1/final_package.sha256",
        "results/main_ml_extensions/m5_xgboost_v1_acceptance.json.sha256",
        "results/prototype/model_v1/deployment_model_v1_acceptance.sha256",
    ]
    m5 = json_file(REPO / "results/main_ml_extensions/m5_xgboost_v1_acceptance.json")["integrity_provenance"]
    original = m5["final_package_checksum"]
    assert digest(REPO / original["path"]) == original["sha256"]
    manifest_counts = {path:checksum(REPO, path) for path in manifest_paths}
    assert manifest_counts[original["path"]] == original["entries_verified"]
    p8_checks = {name:checksum(P8 / name, "SHA256SUMS") for name in
                 ("run_20261114_01","run_20261114_02","verified_20261114_v1")}
    runtime_blob = subprocess.check_output(["git","-C",str(CI),"rev-parse",f"{TRUSTED_RUNTIME}:{ARCHIVE}"]).strip()
    current_blob = subprocess.check_output(["git","-C",str(CI),"hash-object",ARCHIVE]).strip()
    assert digest(CI / ARCHIVE) == ARCHIVE_SHA and current_blob == runtime_blob
    return {"pin_counts":{k:len(v) for k,v in groups.items()}, "manifest_counts":manifest_counts,
            "p8_checksum_entries":p8_checks, "runtime_commit":TRUSTED_RUNTIME, "runtime_archive_sha256":ARCHIVE_SHA}


def verify_oof():
    design, _, _ = load_inputs()
    scores = {"A1":{},"A2":{},"A3":{}}
    benchmark = rf.read_csv(REPO/rf.BENCHMARK_PATH)
    idx = {r["finding_id"]:r for r in benchmark}
    folds = rf.unique_mapping(rf.read_csv(REPO/rf.FOLD_PATH),"family_id","evaluation_fold")
    for row in rf.read_csv(HERE/"oof_scores.csv"):
        id, name = row["finding_id"], row["method"]
        assert id not in scores[name]
        expected = idx[id]
        assert row["scenario_id"] == expected["scenario_id"] and row["family_id"] == expected["family_id"]
        assert row["evaluation_fold"] == folds[row["family_id"]]
        score = float(row["priority_score"])
        assert math.isfinite(score) and 0 <= score <= 1
        scores[name][id] = score
    assert all(set(rows) == set(idx) and len(rows) == 300 for rows in scores.values())
    for name, column in (("M3","primary_score"),("M4","context_only_ablation_score")):
        scores[name] = {row["finding_id"]:float(row[column]) for row in rf.read_csv(REPO/rf.OUT_SCORES)}
    metrics, table = scenario_rows(benchmark,scores,folds)
    saved = {(r["method"],r["scenario_id"]):r for r in rf.read_csv(HERE/"scenario_metrics.csv")}
    assert len(saved)==len(table)==200
    for row in table:
        ref = saved[row["method"],row["scenario_id"]]
        assert all(str(v if v is not None else "") == ref[k] for k,v in row.items())
    cases = rf.read_csv(HERE/"paired_scenarios.csv")
    assert len(cases)==720
    summary = json_file(HERE/"summary.json")
    role_counts = Counter(row["analysis_role"] for row in summary["comparisons"])
    assert role_counts == {"primary":3,"secondary_exploratory":15}
    for comp in summary["comparisons"]:
        rows=[row for row in cases if row["comparison_id"] == comp["comparison_id"]]
        assert len(rows)==40
        sums = {}
        eligible = 0
        for row in rows:
            sid, key = row["scenario_id"], row["metric"]
            a,b=(metrics[row[f"method_{k}"]][sid][key] for k in ("a","b"))
            if a is None or b is None:
                assert row["paired_difference"] == "" and row["eligibility"] == "excluded"
                continue
            d = a - b
            assert row["eligibility"] == "eligible" and float(row["paired_difference"]) == d
            sums.setdefault(row["family_id"],[]).append(d)
            eligible += 1
        totals = [math.fsum(v) for v in sums.values()]
        obs=abs(math.fsum(totals)/eligible)
        extreme = sum(abs(math.fsum(v*s for v,s in zip(totals,signs))/eligible) >= obs-1e-12
                      for signs in itertools.product((-1,1),repeat=len(totals)))
        assert comp["eligible_scenarios"]==eligible and comp["represented_families"]==len(totals)
        assert comp["raw_two_sided_p"] == extreme/(2**len(totals))
    for role,count in role_counts.items():
        table = [row for row in summary["comparisons"] if row["analysis_role"]==role]
        holm = stats.holm_adjust({row["comparison_id"]:row["raw_two_sided_p"] for row in table})
        assert all(row["holm_adjusted_p"]==holm[row["comparison_id"]] and row["holm_family_size"]==count for row in table)
    per_scenario = {}
    for row in benchmark:
        per_scenario.setdefault(row["scenario_id"],[]).append(row["finding_id"])
    def order(left,right):
        return (left>right)-(left<right)
    ranks_match = all(order(scores["A2"][a],scores["A2"][b])==order(scores["A3"][a],scores["A3"][b])
                      for ids in per_scenario.values() for a,b in itertools.combinations(ids,2))
    assert ranks_match
    return {"oof_predictions_each":{k:len(v) for k,v in scores.items()}, "verified_scenario_metrics":200,
            "verified_paired_scenarios":720, "verified_statistical_tests":18,
            "A2_A3_scores_changed":sum(scores["A2"][id]!=scores["A3"][id] for id in idx),
            "A2_A3_scenario_pair_order_identical":ranks_match}


if __name__ == "__main__":
    print(json.dumps({"frozen_integrity":integrity(),"results":verify_oof()},indent=2))
