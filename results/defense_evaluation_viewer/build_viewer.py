"""Build the offline defense viewer using frozen research artifacts."""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
from itertools import groupby
import json
import math
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT))
from scripts import compare_phase4_methods_v1 as stats
from scripts import evaluate_random_forest_v1 as rf
from scripts import evaluate_severity_baseline_v1 as sev

BENCH = "results/main_benchmark/"
ANNOT = "results/main_annotation/"
BASE = "results/main_baselines/"
RF = "results/main_ml/"
STAT = "results/main_analysis/"
EXT = "results/main_ml_extensions/"
M5 = EXT + "m5_xgboost_v1/"
ABL = EXT + "feature_group_ablation_v1/"
CTX = "results/prototype/context_sensitivity_v1/"
POLICY = BENCH + "phase8_prototype_policy_v1.json"
ACCEPT_M5 = EXT + "m5_xgboost_v1_acceptance.json"
METRICS = stats.METRICS
TOL = stats.PERMUTATION_TOLERANCE

METHOD_NAMES = {
    "M1": "Severity-only",
    "M2": "Deterministic context",
    "M3": "Random Forest chính",
    "M4": "RF context-only",
    "M5": "XGBoost mở rộng",
    "A1": "RF severity + technical",
    "A2": "RF severity + business",
    "A3": "RF severity-only",
}
METHOD_ALIASES = {
    "severity_only": "M1", "contextual_rule": "M2",
    "rf_primary": "M3", "rf_context_only": "M4",
}


class Evidence:
    def __init__(self):
        self.sources = {}
        self.issues = []
        self.pins = {}

    def check(self, condition, message):
        if not condition:
            self.issues.append(message)

    def read(self, path):
        raw = (ROOT / path).read_bytes()
        self.sources[path] = hashlib.sha256(raw).hexdigest()
        return raw

    def json(self, path):
        return json.loads(self.read(path))

    def csv(self, path):
        return list(csv.DictReader(self.read(path).decode("utf-8-sig").splitlines(keepends=True)))

    def verify(self, path, expected, authority):
        entry = self.pins.setdefault(path, {"expected": expected, "actual": None, "authorities": []})
        if authority not in entry["authorities"]:
            entry["authorities"].append(authority)
        self.check(entry["expected"] == expected, f"Checksum {path}: các nguồn pin không thống nhất")
        if entry["actual"] is None:
            try:
                self.read(path)
            except OSError:
                self.check(False, f"Thiếu file frozen theo checksum: {path}")
                return
            entry["actual"] = self.sources[path]
        self.check(entry["actual"] == expected, f"SHA-256 không khớp: {path} ({authority})")

    def manifest(self, path, base=""):
        for line in self.read(path).decode("utf-8").splitlines():
            if line.strip():
                digest, relative = line.split(maxsplit=1)
                self.verify(base + relative.strip(), digest, path)


def indexed(rows, key, ev, label):
    mapping = {row[key]: row for row in rows}
    ev.check(len(mapping) == len(rows), f"Khóa trùng {key}: {label}")
    return mapping


def metric(value):
    return None if value in (None, "") else float(value)


def close(a, b):
    if a is None or b is None:
        return a is b
    return math.isclose(float(a), float(b), rel_tol=0, abs_tol=TOL)


def method_specs(ev):
    first = ev.json(ACCEPT_M5)
    ev.check(first["status"] == "accepted_frozen", "M5: acceptance status khác accepted_frozen")
    runs = [r["path"] + "/" for r in first["runs"].values() if r["role"] == "primary_reporting"]
    if len(runs) != 1:
        raise ValueError("M5 phải có đúng một primary_reporting run")
    m5 = runs[0]
    specs = {
        "M1": (BASE+"severity_baseline_v1_scores.csv", "baseline_score", BASE+"severity_baseline_v1_scenario_metrics.csv",
               None, BASE+"severity_baseline_v1_summary.json", ["metrics"]),
        "M2": (BASE+"contextual_baseline_v1_scores.csv", "contextual_score_primary", BASE+"contextual_baseline_v1_scenario_metrics.csv",
               ("variant","primary"), BASE+"contextual_baseline_v1_summary.json", ["variants","primary"]),
        "M5": (m5+"m5_oof_scores.csv", "m5_score", m5+"m5_scenario_metrics.csv",
               ("configuration_id",first["configuration"]["configuration_id"]), m5+"m5_summary.json", ["metrics"]),
    }
    for name, col, config in (("M3","primary_score",rf.PRIMARY_ID), ("M4","context_only_ablation_score",rf.ABLATION_ID)):
        specs[name] = (RF+"random_forest_v1_oof_scores.csv", col, RF+"random_forest_v1_scenario_metrics.csv",
                       ("configuration_id",config), RF+"random_forest_v1_summary.json", ["configurations",config])
    for name in ("A1","A2","A3"):
        specs[name] = (ABL+"oof_scores.csv", "priority_score", ABL+"scenario_metrics.csv",
                       ("method",name), ABL+"summary.json", ["method_macro",name])
    return specs, m5


def load_pins(ev):
    for path in (
        BENCH+"benchmark_v1.sha256", BENCH+"family_fold_manifest_v1.sha256", BENCH+"severity_mapping_v1.sha256",
        ANNOT+"phase4_annotation_freeze_v1.sha256", ANNOT+"phase4_derived_targets_v1.sha256",
        BASE+"severity_baseline_v1.sha256", BASE+"contextual_baseline_v1.sha256",
        RF+"random_forest_v1.sha256", RF+"random_forest_v1_acceptance.sha256",
        STAT+"cross_method_comparison_v1.sha256", STAT+"cross_method_comparison_v1_acceptance.sha256",
        STAT+"phase7_error_analysis_v1.sha256",
        M5+"final_package.sha256", ACCEPT_M5+".sha256",
        BENCH+"phase8_prototype_policy_v1.sha256",
        "results/prototype/model_v1/deployment_model_v1.sha256",
    ):
        ev.manifest(path)
    for base in (ABL, CTX):
        ev.manifest(base+"SHA256SUMS", base)
    for path, digest in ev.json(POLICY)["frozen_source_sha256"].items():
        ev.verify(path, digest, "Policy D-037D")
    d033 = STAT+"cross_method_comparison_v1_acceptance.json"
    for path, digest in ev.json(d033)["result_artifact_sha256"].items():
        ev.verify(path, digest, d033)
    acceptance = ev.json(ACCEPT_M5)["integrity_provenance"]["final_package_checksum"]
    ev.verify(acceptance["path"], acceptance["sha256"], ACCEPT_M5)


def load_dataset(ev):
    benchmark = ev.csv(BENCH+"benchmark_v1.csv")
    freeze = ev.json(BENCH+"benchmark_v1.json")["benchmark"]
    meta = {"findings":len(benchmark), "scenarios":len({row["scenario_id"] for row in benchmark}),
            "families":len({row["family_id"] for row in benchmark}), "rules":len({row["check_id"] for row in benchmark})}
    ev.check((meta["findings"],meta["scenarios"],meta["families"])==
             (freeze["rows"],freeze["scenarios"],freeze["families"]), "Benchmark population khác summary frozen")
    by_id = indexed(benchmark,"finding_id",ev,"benchmark")
    ann = indexed(ev.csv(ANNOT+"annotation_v1.csv"),"finding_id",ev,"annotation")
    targets = indexed(ev.csv(ANNOT+"phase4_derived_targets_v1.csv"),"finding_id",ev,"targets")
    severity = indexed(ev.csv(BENCH+"severity_mapping_v1.csv"),"check_id",ev,"D-022")
    families = indexed(ev.csv(BENCH+"family_fold_manifest_v1.csv"),"family_id",ev,"D-021")
    ev.check(set(by_id)==set(ann)==set(targets), "Benchmark, annotation và targets có finding population khác nhau")
    ev.check(len(by_id)==freeze["unique_findings"], "Finding count khác unique findings đã freeze")
    extras = ("context_profile_id","applicable_unknown_count","applicable_unknown_features","feature_extraction_status")
    scenarios = {}
    for row in benchmark:
        id, sid, family = (row[k] for k in ("finding_id","scenario_id","family_id"))
        label, target, mapped = ann[id], targets[id], severity[row["check_id"]]
        ev.check(all(row[k]==label[k] for k in ("scenario_id","human_rank","finding_display_order")) and
                 all(row[k]==target[k] for k in ("scenario_id","human_rank","relevance_grade","priority_target_norm","scenario_size")),
                 f"Join ground truth không nhất quán: {id}")
        context = {k:row[k] for k in rf.CONTEXT_FIELDS[:3]}
        data = scenarios.setdefault(sid, {"family":family,"fold":int(families[family]["evaluation_fold"]),
            "profile":row["context_profile_id"],"context":context,"findings":[],"evaluation":{}})
        ev.check(data["family"]==family and data["context"]==context and data["profile"]==row["context_profile_id"],
                 f"Scenario có family hoặc profile không nhất quán: {sid}")
        cols = ("finding_id","check_id","check_name","resource_type","resource","source_path","line_start","line_end","scanner_severity_raw")
        data["findings"].append({**{k:row[k] for k in cols+extras},
            "severity":{"number":int(mapped["severity_numeric"]),"class":mapped["severity_class"],
                        "version":mapped["mapping_version"],"basis":mapped["policy_basis"]},
            "features":{k:row[k] for k in rf.CONTEXT_FIELDS[3:]},
            "ground_truth":{"rank":int(label["human_rank"]),"relevance":int(target["relevance_grade"]),
                            "target":float(target["priority_target_norm"]),"rationale":label["rationale"],
                            "confidence":label["confidence"],"rubric":label["rubric_version"]}})
    counts = Counter(row["family_id"] for row in benchmark)
    memberships = {f: sorted(sid for sid,row in scenarios.items() if row["family"]==f) for f in families}
    for f, row in families.items():
        ev.check(sorted(row["scenario_ids"].split("|"))==memberships[f] and
                 (int(row["finding_count"]),int(row["scenario_count"]))==(counts[f],len(memberships[f])),
                 f"Manifest và benchmark khác nhau tại family {f}")
    folds = {}
    for n in sorted({s["fold"] for s in scenarios.values()}):
        test = sorted(f for f, row in families.items() if int(row["evaluation_fold"])==n)
        train = sorted(f for f in families if int(families[f]["evaluation_fold"])!=n)
        overlap = sorted(set(test)&set(train))
        ev.check(not overlap and bool(train) and bool(test), f"Train/test family overlap: fold {n}")
        folds[n] = {"train":train, "test":test, "overlap":overlap,
                    "train_findings":sum(counts[f] for f in train),"test_findings":sum(counts[f] for f in test),
                    "test_scenarios":sum(len(memberships[f]) for f in test)}
    ev.check(list(folds)==[1,2,3,4,5],"D-021 phải có năm fold")
    meta["folds"] = len(folds)
    return meta, dict(sorted(scenarios.items())), folds, by_id


def explain(findings, scores, cutoff, ev, label):
    # Use frozen gain, position discounts and DCG functions. The display
    # decomposes the already-defined contributions without changing ties.
    relevance = [f["ground_truth"]["relevance"] for f in findings]
    predicted = []
    for score, members in groupby(sorted(zip(scores,relevance), reverse=True), key=lambda x:x[0]):
        group = [r for _,r in members]
        start = sum(x["size"] for x in predicted)
        end = start + len(group)
        visible = max(0,min(end,cutoff)-start)
        if not visible:
            break
        gains = sev._gain(group)
        discounts = sev._discount_for_positions(start,start+visible)
        predicted.append({"score":score,"positions":list(range(start+1,start+visible+1)),
                          "full_end":end,"size":len(group),"mean_gain":float(gains.mean()),
                          "discounts":discounts.tolist(),"contribution":float(gains.mean()*discounts.sum())})
    ideal = []
    for i,r in enumerate(sorted(relevance,reverse=True)[:cutoff]):
        gain = float(sev._gain([r])[0])
        discount = float(sev._discount_for_positions(i,i+1)[0])
        ideal.append({"position":i+1,"relevance":r,"gain":gain,"discount":discount,"contribution":gain*discount})
    dcg = sev.tie_aware_predicted_dcg_at_k(relevance,scores,cutoff)
    idcg = sev.dcg_at_k(relevance,cutoff)
    ev.check(close(sum(x["contribution"] for x in predicted),dcg) and close(sum(x["contribution"] for x in ideal),idcg),
             f"Phân rã DCG/IDCG không khớp: {label} @{cutoff}")
    return {"dcg":dcg,"idcg":idcg,"predicted":predicted,"ideal":ideal}


def read_methods(ev, scenarios, folds, by_id, specs):
    methods, trials = {}, {}
    for m in METHOD_NAMES:
        score_file, col, scenario_file, selector, summary_file, path = specs[m]
        scores = ev.csv(score_file)
        stored = ev.csv(scenario_file)
        if selector:
            key,value = selector
            stored = [row for row in stored if row[key]==value]
            if key=="method":
                scores = [row for row in scores if row[key]==value]
        index = indexed(scores,"finding_id",ev,m)
        stored = indexed(stored,"scenario_id",ev,m+" metrics")
        ev.check(set(index)==set(by_id), f"{m}: finding population khác benchmark")
        ev.check(set(stored)==set(scenarios), f"{m}: thiếu hoặc thừa scenario metrics")
        ev.check(all(r["family_id"]==by_id[i]["family_id"] and r["scenario_id"]==by_id[i]["scenario_id"] and
                     int(r["evaluation_fold"])==scenarios[r["scenario_id"]]["fold"] for i,r in index.items()),
                 f"{m}: sai fold, family hoặc scenario trong scores")
        summary = ev.json(summary_file)
        for k in path:
            summary = summary[k]
        views = {}
        for sid,s in scenarios.items():
            findings = s["findings"]
            values = [float(index[f["finding_id"]][col]) for f in findings]
            ev.check(all(math.isfinite(x) for x in values), f"{m}: prediction bất thường tại {sid}")
            if m=="M1":
                ev.check(all(v==f["severity"]["number"] for v,f in zip(values,findings)), f"M1: khác severity D-022 tại {sid}")
            if m in ("M3","M4","M5"):
                ev.check(all(int(index[f["finding_id"]]["human_rank"])==f["ground_truth"]["rank"] and
                             int(index[f["finding_id"]]["relevance_grade"])==f["ground_truth"]["relevance"] and
                             float(index[f["finding_id"]]["priority_target_norm"])==f["ground_truth"]["target"] for f in findings),
                         f"{m}: nhãn trong OOF không khớp tại {sid}")
            measured = rf.scenario_metrics([f["ground_truth"]["relevance"] for f in findings],
                                           [f["ground_truth"]["rank"] for f in findings],values)
            original = stored[sid]
            ev.check(original["family_id"]==s["family"] and int(original["evaluation_fold"])==s["fold"] and
                     int(original["scenario_size"])==len(findings), f"{m}: metadata scenario không khớp: {sid}")
            vals = {k:metric(original[k]) for k in METRICS}
            ev.check(all(close(vals[k],measured[k]) for k in METRICS),f"{m}: scenario metrics không khớp: {sid}")
            ranks = [1 + sum(x>v for x in values) + (values.count(v)-1)/2 for v in values]
            s["evaluation"][m] = {"scores":values,"ranks":ranks,"metrics":measured,"saved_metrics":vals,
                "decomposition":{str(k):explain(findings,values,k,ev,f"{m}/{sid}") for k in (3,5) if len(findings)>=k}}
            views[sid] = {**measured,"family":s["family"]}
            if measured["has_score_ties"] and len(findings)>=5 and "tie" not in trials:
                if any(group["full_end"]>3 for group in s["evaluation"][m]["decomposition"]["3"]["predicted"]):
                    trials["tie"] = {"scenario":sid,"method":m}
            if len(findings)<5 and "short" not in trials:
                trials["short"] = {"scenario":sid,"method":m}
        aggregation = {}
        for k in METRICS:
            valid = [row for row in views.values() if row[k] is not None]
            frozen = summary[k]
            direct = "mean" in frozen
            reference = frozen["mean" if direct else ("macro_mean_defined_only" if k=="spearman_priority" else "macro_mean")]
            count = frozen["defined" if direct else ("defined_scenarios" if k=="spearman_priority" else "eligible_scenarios")]
            csv_values = [float(r[k]) for r in stored.values() if r[k]!=""]
            csv_macro = math.fsum(csv_values)/len(csv_values)
            recalculated = rf.macro_defined(list(views.values()),k)
            match = len(csv_values)==len(valid)==count and close(csv_macro,reference) and close(recalculated,reference)
            ev.check(match, f"{m}: macro hoặc coverage khác summary: {k}")
            aggregation[k] = {"value":reference,"csv_macro":csv_macro,"recomputed":recalculated,
                "scenarios":count,"families":len({r["family"] for r in valid}),"match":match}
        oof = m not in ("M1","M2")
        methods[m] = {"name":METHOD_NAMES[m],"role":"OOF" if oof else "Baseline",
                      "population":{"rows":len(scores),"unique":len(index),"expected":len(by_id),
                                    "complete":len(scores)==len(index)==len(by_id) and set(index)==set(by_id)},
                      "fold_counts":dict(Counter(r["evaluation_fold"] for r in scores)),
                      "metrics":aggregation,"sources":[score_file,scenario_file,summary_file]}
        ev.check(not oof or all(methods[m]["fold_counts"].get(str(n))==d["test_findings"] for n,d in folds.items()),
                 f"{m}: OOF test finding counts không khớp")
    return methods, trials

def stat_row(entry, table_name, path, records, key, ev):
    if table_name == "M5":
        entry = {"comparison_id":"M5-M3-"+key, "analysis_role":entry["role"],
                 "method_a":"M5","method_b":"M3","metric":key,"eligible_scenarios":entry["scenarios"],
                 "represented_families":entry["families"],"delta_macro":entry["delta_macro"],
                 "bootstrap_percentile_95":entry["bootstrap_95_ci"],"raw_two_sided_p":entry["raw_p"],
                 "holm_adjusted_p":entry["holm_p"], **{k:entry[k] for k in ("wins","ties","losses")}}
    paired = []
    for row in records:
        a, b, delta = (metric(row[k]) for k in ("value_a","value_b","paired_difference"))
        eligible = row["eligibility"]=="eligible"
        ev.check(eligible==(a is not None and b is not None and delta is not None) and
                 (not eligible or close(a-b,delta)),
                 f"Paired difference không khớp: {entry['comparison_id']}/{row['scenario_id']}")
        paired.append({"scenario_id":row["scenario_id"],"family_id":row["family_id"],"a":a,"b":b,
            "delta":delta,"win_tie_loss":row["win_tie_loss"],"reason":row["exclusion_reason"]})
    valid = [r for r in paired if r["delta"] is not None]
    classification = Counter(stats.win_tie_loss(r["delta"]) for r in valid)
    permutation_rows = [{"family_id":r["family_id"],"eligibility":"eligible",
                         "paired_difference":r["delta"]} for r in valid]
    raw_p, _ = stats.exact_family_permutation(permutation_rows)
    interval = stats.cluster_bootstrap(permutation_rows)
    ev.check(len(valid)==entry["eligible_scenarios"] and len({r["family_id"] for r in valid})==entry["represented_families"]
             and close(math.fsum(r["delta"] for r in valid)/len(valid),entry["delta_macro"])
             and close(raw_p,entry["raw_two_sided_p"])
             and all(close(a,b) for a,b in zip(interval,entry["bootstrap_percentile_95"]))
             and all(classification[c]==entry[k] for c,k in (("win","wins"),("tie","ties"),("loss","losses"))),
             f"{entry['comparison_id']}: paired summary khác dữ liệu từng scenario")
    return {**entry,"analysis":table_name,"sources":path,"paired":paired}


def load_stats(ev, m5):
    tables = []
    paths = [
        ("D-033", STAT+"cross_method_comparison_v1_summary.json", STAT+"cross_method_comparison_v1_paired.csv"),
        ("Ablation",ABL+"summary.json",ABL+"paired_scenarios.csv"),
        ("M5",m5+"statistical_summary.json",m5+"m3_m5_paired_comparison.csv"),
    ]
    for name, summary, paired in paths:
        whole = ev.json(summary)
        rows = ev.csv(paired)
        entries = whole["analyses"].items() if name=="M5" else ((x["comparison_id"],x) for x in whole["comparisons"])
        members = [stat_row(e,name,[summary,paired],[r for r in rows if r["metric" if name=="M5" else "comparison_id"]==key],key,ev)
                   for key,e in entries]
        families = defaultdict(list)
        for row in members:
            group = "all" if name=="M5" else row["analysis_role"]
            families[group].append(row)
        for members_in_family in families.values():
            adjusted = stats.holm_adjust({r["comparison_id"]:r["raw_two_sided_p"] for r in members_in_family})
            for r in members_in_family:
                ev.check(close(r["holm_adjusted_p"],adjusted[r["comparison_id"]]),f"Holm p khác artifact: {r['comparison_id']}")
        tables.extend(members)
    return tables


def load_context(ev):
    paths = [CTX+n for n in ("d038-context-sensitivity.json","business_factor_analysis.json","hosted_p8_mixed.json")]
    source, factors, hosted = [ev.json(p) for p in paths]
    fixture = source["p8_reattested"]
    pair = next(x for x in fixture["context_comparisons"] if (x["a"],x["b"])==("CTX01","CTX03"))
    ev.check(len(pair["score_changed"])==hosted["scores_changed"] and len(pair["rank_changed"])==hosted["expected_ranks_changed"]
             and len(pair["reversed_pairs"])==hosted["strict_rank_reversal_count"]
             and not hosted["local_hosted_mismatches"] and hosted["hosted_acceptance"]=="PASS",
             "Bằng chứng hosted P8 khác phân tích CTX01/CTX03")
    items = []
    for id,row in fixture["findings"].items():
        items.append({"id":id,"check_id":row["check_id"],"resource":row["location"].get("resource"),
                      "scores":{k:row["profiles"][k] for k in ("CTX01","CTX03")},
                      "rank_changed":id in pair["rank_changed"]})
    return {"sensitivity":{name:{"counts":x["counts"],"summary":x["summary"],"pairs":len(x["context_comparisons"])}
                              for name,x in {**source["workloads"],"P8 Mixed":fixture}.items()},
            "factors":factors["pooled_over_workload_finding_pairs"],"p8":hosted,
            "table":items,"profiles":{k:source["profiles"][k] for k in ("CTX01","CTX03")},"sources":paths}


def collect():
    ev = Evidence()
    load_pins(ev)
    specs, m5 = method_specs(ev)
    meta, scenarios, folds, by_id = load_dataset(ev)
    methods,trials = read_methods(ev,scenarios,folds,by_id,specs)
    statistics = load_stats(ev,m5)
    context = load_context(ev)
    return {"meta":meta,"scenarios":scenarios,"folds":folds,"methods":methods,"stats":statistics,
            "context":context,"trials":trials, "issues":ev.issues,"sources":ev.sources,
            "pins":ev.pins,"assumptions":{"tolerance":TOL,"alpha":stats.ALPHA},
            "aliases":METHOD_ALIASES,"dataset_sources":[BENCH+"benchmark_v1.csv",ANNOT+"annotation_v1.csv",
                ANNOT+"phase4_derived_targets_v1.csv",BENCH+"severity_mapping_v1.csv",BENCH+"family_fold_manifest_v1.csv"]}


def render(data):
    template = (HERE/"template.html").read_text(encoding="utf-8")
    payload = json.dumps(data,ensure_ascii=False,allow_nan=False,separators=(",",":"))
    return template.replace("__VIEWER_DATA__",payload.replace("<","\\u003c")).replace(
        "__VIEWER_SCRIPT__",(HERE/"viewer.js").read_text(encoding="utf-8"))


def main():
    p=argparse.ArgumentParser(description="Tạo HTML offline. Chỉ đọc các artifact nghiên cứu.")
    p.add_argument("--output",type=Path,default=HERE/"index.html")
    p.add_argument("--check-only",action="store_true")
    args=p.parse_args()
    data=collect()
    if not args.check_only:
        # The generated snapshot may be rebuilt. Every frozen input is confined to the read path.
        output=args.output.resolve()
        if (output.is_relative_to(ROOT) and output!=HERE/"index.html") or output.suffix!=".html":
            raise ValueError("Chỉ ghi index.html trong viewer hoặc HTML ngoài repository")
        output.write_text(render(data),encoding="utf-8")
    print(json.dumps({"scenarios":len(data["scenarios"]),"methods":len(data["methods"]),
                      "checksums":len(data["pins"]),"statistical_comparisons":len(data["stats"]),
                      "demo_scenarios":data["trials"],"issues":data["issues"]},ensure_ascii=False,indent=2))
    return bool(data["issues"])


if __name__=="__main__":
    raise SystemExit(main())
