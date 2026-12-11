"""Kiểm tra độc lập các so sánh và tổng hợp độ nhạy từng business factor."""
import argparse
from collections import Counter
import hashlib
from itertools import combinations
import json
import math
from pathlib import Path
from statistics import mean

from scipy.stats import kendalltau

ROOT = Path(__file__).resolve().parent
EXPECTED = "c6b962473037465228bfd019bbea94e15a4e6e7aa95bcb95c1360260d3bcb1a9"
FACTORS = ("environment", "asset_criticality", "data_sensitivity")


def sign(x, y):
    return (x > y) - (x < y)


def examine(dataset, profiles):
    cases = dataset["context_comparisons"]
    assert [(row["a"], row["b"]) for row in cases] == list(combinations(profiles, 2))
    ids = sorted(dataset["findings"])
    groups = {key: [] for key in FACTORS}
    for case in cases:
        a, b = case["a"], case["b"]
        scores = {
            ctx: [dataset["findings"][id]["profiles"][ctx]["priority_score"] for id in ids]
            for ctx in (a, b)
        }
        x, y = scores[a], scores[b]
        assert all(math.isfinite(v) for v in x + y)
        assert sorted(ids[i] for i in range(len(ids)) if x[i] != y[i]) == sorted(case["score_changed"])
        for ctx, vector in scores.items():
            for id, score in zip(ids, vector):
                stored = dataset["findings"][id]["profiles"][ctx]
                greater = sum(value > score for value in vector)
                tied = vector.count(score)
                assert stored["priority_rank_expected"] == 1 + greater + (tied - 1) / 2
                assert stored["priority_tie_group_size"] == tied
        assert {id for id in ids
                if dataset["findings"][id]["profiles"][a]["priority_rank_expected"]
                != dataset["findings"][id]["profiles"][b]["priority_rank_expected"]} == set(case["rank_changed"])
        for k in (1, 3):
            top = {ctx: sorted(id for id, score in zip(ids, vector) if sum(v > score for v in vector) < k)
                   for ctx, vector in scores.items()}
            assert all(dataset["top_membership"][str(k)][ctx] == top[ctx] for ctx in scores)
            assert case[f"top{k}_changed"] == (top[a] != top[b])
        strict, formed, broken, states = [], [], [], Counter()
        for i, j in combinations(range(len(ids)), 2):
            before, after = sign(x[i], x[j]), sign(y[i], y[j])
            states[before, after] += 1
            if before == -after and before:
                strict.append([ids[i], ids[j]])
            elif before and not after:
                formed.append([ids[i], ids[j]])
            elif after and not before:
                broken.append([ids[i], ids[j]])
        assert strict == case["reversed_pairs"] and formed == case["tie_formed"] and broken == case["tie_broken"]
        tau = float(kendalltau(x, y, variant="b").statistic)
        stable = sum(count for (p, q), count in states.items() if p == q)
        total = sum(states.values())
        factors = [k for k in FACTORS if profiles[a][k] != profiles[b][k]]
        if len(factors) == 1:
            deltas = [abs(v - w) for v, w in zip(x, y)]
            groups[factors[0]].append({
                "context_a": a, "context_b": b, "absolute_score_differences": deltas,
                "mean_absolute_score_difference": mean(deltas), "max_absolute_score_difference": max(deltas),
                "unchanged_pair_relations": stable, "finding_pairs": total, "tie_aware_stability": stable / total,
                "kendall_tau_b": tau if math.isfinite(tau) else None,
                "strict_reversals": len(strict), "ties_formed": len(formed), "ties_broken": len(broken),
                "expected_ranks_changed": len(case["rank_changed"]),
            })
    for key, saved in dataset["summary"].items():
        if key in ("score_changed", "rank_changed", "reversed_pairs", "tie_formed", "tie_broken", "top1_changed", "top3_changed"):
            assert saved == sum(bool(row[key]) for row in cases)
        elif key.startswith("findings_"):
            assert saved == len({id for row in cases for id in row[key.removeprefix("findings_")]})
        elif key.startswith("unique_"):
            assert saved == len({tuple(j) for row in cases for j in row[key.removeprefix("unique_")]})
        elif key.startswith("events_"):
            assert saved == sum(len(row[key.removeprefix("events_")]) for row in cases)
    assert all(len(group) == 4 for group in groups.values())
    return groups


def summarize(rows):
    changes = [d for row in rows for d in row["absolute_score_differences"]]
    taus = [row["kendall_tau_b"] for row in rows if row["kendall_tau_b"] is not None]
    return {"context_pairs": len(rows), "finding_score_deltas": len(changes),
            "mean_abs_delta": mean(changes), "max_abs_delta": max(changes),
            "stable_pair_relationships": sum(x["unchanged_pair_relations"] for x in rows),
            "finding_pair_comparisons": sum(x["finding_pairs"] for x in rows),
            "tie_aware_stability": sum(x["unchanged_pair_relations"] for x in rows) / sum(x["finding_pairs"] for x in rows),
            "tau_b_mean": mean(taus) if taus else None, "tau_b_min": min(taus) if taus else None,
            "tau_b_defined": len(taus), "strict_reversal_occurrences": sum(x["strict_reversals"] for x in rows),
            "ties_formed": sum(x["ties_formed"] for x in rows), "ties_broken": sum(x["ties_broken"] for x in rows)}


def plot(summary, output):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    plt.rcParams["font.family"] = "DejaVu Sans"
    fig, axes = plt.subplots(1, 2, figsize=(12, 4.6), layout="constrained")
    colors = ["#194f72", "#218574", "#866820", "#a5424b"]
    for offset, ((name, values), color) in enumerate(zip(summary.items(), colors)):
        x = [i + (offset - 1.5) * .18 for i in range(3)]
        axes[0].bar(x, [values[k]["mean_abs_delta"] for k in FACTORS], width=.17, label=name, color=color)
        axes[1].bar(x, [values[k]["tau_b_mean"] for k in FACTORS], width=.17, color=color)
    axes[0].set(title="Thay đổi điểm tuyệt đối trung bình", ylabel="|Δ priority score|")
    axes[1].set(title="Độ ổn định thứ tự trung bình", ylabel="Kendall τ-b", ylim=(0, 1.05))
    for axis in axes:
        axis.set_xticks(range(3), ["Môi trường", "Mức trọng yếu", "Độ nhạy dữ liệu"])
        axis.grid(axis="y", alpha=.2)
        axis.set_axisbelow(True)
    axes[0].legend(frameon=False, ncols=2)
    fig.savefig(output, dpi=170)
    plt.close(fig)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-dir", required=True, type=Path)
    args = parser.parse_args()
    data = (ROOT / "d038-context-sensitivity.json").read_bytes()
    assert hashlib.sha256(data).hexdigest() == EXPECTED
    source = json.loads(data)
    workloads = dict(source["workloads"], **{"P8 Mixed": source["p8_reattested"]})
    profiles = source["profiles"]
    assert len(profiles) == 8 and len(workloads) == 4
    assert sum(len(w["context_comparisons"]) for w in workloads.values()) == 112
    assert sum(w["summary"]["findings_score_changed"] for w in workloads.values()) == sum(len(w["findings"]) for w in workloads.values()) == 25
    p8 = workloads["P8 Mixed"]["summary"]
    assert tuple(p8[key] for key in ("findings_rank_changed","reversed_pairs","unique_reversed_pairs","events_reversed_pairs")) == (6, 22, 4, 46)
    pairs = {name: examine(dataset, profiles) for name, dataset in workloads.items()}
    stats = {name: {factor: summarize(rows) for factor, rows in groups.items()} for name, groups in pairs.items()}
    pooled = {factor: summarize([p for groups in pairs.values() for p in groups[factor]]) for factor in FACTORS}
    args.output_dir.mkdir(parents=True, exist_ok=True)
    output = args.output_dir / "business_factor_analysis.json"
    image = args.output_dir / "business_factor_sensitivity.png"
    if output.exists() or image.exists():
        raise FileExistsError("Output inventory already exists")
    with output.open("x", encoding="utf-8") as f:
        json.dump({"input_sha256": EXPECTED, "factor_contrasts": pairs, "by_workload": stats,
                   "pooled_over_workload_finding_pairs": pooled}, f, indent=2, allow_nan=False)
        f.write("\n")
    plot(stats, image)
    print(json.dumps({"by_workload": stats, "pooled": pooled}, indent=2))


if __name__ == "__main__":
    main()
