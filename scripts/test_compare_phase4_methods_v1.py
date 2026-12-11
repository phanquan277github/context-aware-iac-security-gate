"""Synthetic-only D-031B protocol tests; never read accepted metric values."""

import csv
import hashlib
import json
import math
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np

from scripts import compare_phase4_methods_v1 as c


def synthetic_methods():
    expected, methods = {}, {method: [] for method in c.METHODS}
    for index in range(40):
        sid = f"S{index:03d}"
        family = f"F{index // 4}"
        fold = str(index // 8 + 1)
        size = 5 if index % 2 == 0 else 3
        expected[sid] = (family, fold, size)
        for method in c.METHODS:
            methods[method].append({
                "scenario_id": sid, "family_id": family,
                "evaluation_fold": fold, "scenario_size": str(size),
                "ndcg_at_3": "0.5", "ndcg_at_5": "0.6" if size == 5 else "",
                "spearman_priority": "" if method == "severity_only" and index % 4 == 0 else "0.1",
            })
    return expected, methods


def synthetic_pair(family_differences):
    rows = []
    for family, differences in family_differences.items():
        for i, difference in enumerate(differences):
            rows.append({
                "analysis_protocol_id": c.PROTOCOL_ID,
                "comparison_id": "SYNTH", "analysis_role": "core",
                "method_a": "A", "method_b": "B", "metric": "ndcg_at_3",
                "scenario_id": f"{family}-{i}", "family_id": family,
                "evaluation_fold": "1", "scenario_size": "3",
                "value_a": 0.5 + difference, "value_b": 0.5,
                "paired_difference": difference, "eligibility": "eligible",
                "exclusion_reason": "", "win_tie_loss": c.win_tie_loss(difference),
            })
    return rows


class ComparisonProtocolTests(unittest.TestCase):
    def test_fixed_membership_and_method_identity(self):
        self.assertEqual(len(c.CORE), 3)
        self.assertEqual(len(c.SECONDARY), 12)
        self.assertEqual(c.CORE[1][1:3], ("rf_primary", "contextual_rule"))
        self.assertEqual(c.CORE[2][1:3], ("rf_primary", "severity_only"))
        self.assertNotIn("rf_context_only", {x for item in c.CORE for x in item})
        self.assertNotIn("sensitivity_a", str(c.ALL_COMPARISONS))
        self.assertNotIn("sensitivity_b", str(c.ALL_COMPARISONS))

    def test_method_variant_selection(self):
        context = [{"variant": v} for v in ("primary", "sensitivity_a", "sensitivity_b") for _ in range(40)]
        self.assertEqual(len(c.select_method_rows(context, "contextual_rule")), 40)
        with self.assertRaises(ValueError):
            c.select_method_rows(context[:-1], "contextual_rule")
        rf = [{"configuration_id": v} for v in ("rf_severity_context_v1", "rf_context_only_v1") for _ in range(40)]
        self.assertEqual(len(c.select_method_rows(rf, "rf_primary")), 40)
        self.assertEqual(len(c.select_method_rows(rf, "rf_context_only")), 40)

    def test_alignment_and_rejections(self):
        expected, methods = synthetic_methods()
        aligned = c.validate_method_alignment(methods, expected)
        self.assertEqual(len(aligned["rf_primary"]), 40)
        methods["severity_only"][0]["family_id"] = "WRONG"
        with self.assertRaises(ValueError):
            c.validate_method_alignment(methods, expected)
        methods["severity_only"][0]["family_id"] = "F0"
        methods["severity_only"][0]["scenario_id"] = "S001"
        with self.assertRaises(ValueError):
            c.validate_method_alignment(methods, expected)

    def test_missing_extra_and_finite_metrics(self):
        expected, methods = synthetic_methods()
        methods["rf_primary"].pop()
        with self.assertRaises(ValueError):
            c.validate_method_alignment(methods, expected)
        expected, methods = synthetic_methods()
        methods["rf_primary"][0]["ndcg_at_3"] = "nan"
        with self.assertRaises(ValueError):
            c.validate_method_alignment(methods, expected)
        with self.assertRaises(ValueError):
            c.parse_metric("inf", "spearman_priority", 3)

    def test_pairwise_eligibility_and_na_preservation(self):
        expected, methods = synthetic_methods()
        aligned = c.validate_method_alignment(methods, expected)
        rows = c.pair_rows(aligned, ("SYNTH", "rf_primary", "severity_only", "spearman_priority"))
        self.assertEqual(sum(r["eligibility"] == "eligible" for r in rows), 30)
        self.assertEqual(sum(r["paired_difference"] is None for r in rows), 10)
        rows5 = c.pair_rows(aligned, ("SYNTH", "rf_primary", "severity_only", "ndcg_at_5"))
        self.assertEqual(sum(r["eligibility"] == "eligible" for r in rows5), 20)
        self.assertTrue(all(r["exclusion_reason"] == "scenario_size_below_5" for r in rows5 if r["eligibility"] == "excluded"))
        rows3 = c.pair_rows(aligned, ("SYNTH", "rf_primary", "severity_only", "ndcg_at_3"))
        self.assertEqual(sum(r["eligibility"] == "eligible" for r in rows3), 40)

    def test_paired_family_mismatch_rejected(self):
        expected, methods = synthetic_methods()
        aligned = c.validate_method_alignment(methods, expected)
        aligned["rf_primary"]["S000"]["family_id"] = "WRONG"
        with self.assertRaises(ValueError):
            c.pair_rows(aligned, ("SYNTH", "rf_primary", "severity_only", "ndcg_at_3"))

    def test_sign_and_wtl_boundaries(self):
        self.assertEqual(c.win_tie_loss(1.0001e-12), "win")
        self.assertEqual(c.win_tie_loss(-1.0001e-12), "loss")
        self.assertEqual(c.win_tie_loss(1e-12), "tie")
        self.assertEqual(c.win_tie_loss(-1e-12), "tie")
        expected, methods = synthetic_methods()
        methods["rf_primary"][0]["ndcg_at_3"] = "0.7"
        row = c.pair_rows(c.validate_method_alignment(methods, expected),
                          ("SYNTH", "rf_primary", "severity_only", "ndcg_at_3"))[0]
        self.assertAlmostEqual(row["paired_difference"], 0.2)

    def test_exact_family_swap_and_two_sided_rule(self):
        rows = synthetic_pair({"F1": [0.2, 0.2], "F2": [-0.1]})
        p, assignments = c.exact_family_permutation(rows)
        self.assertEqual(assignments, 4)
        self.assertTrue(math.isfinite(p))
        self.assertEqual(p, 1.0)
        # Family F1 must flip both scenario differences together.
        self.assertNotEqual(assignments, 2 ** len(rows))
        positive = synthetic_pair({"F1": [0.3], "F2": [0.2]})
        self.assertEqual(c.exact_family_permutation(positive), (0.5, 4))
        self.assertEqual(c.exact_family_permutation(list(reversed(positive))), (0.5, 4))

    def test_zero_differences_and_resolution(self):
        self.assertEqual(c.exact_family_permutation(synthetic_pair({"F1": [0], "F2": [0]})), (1.0, 4))
        rows = synthetic_pair({f"F{i}": [0.1] for i in range(3)})
        p, assignments = c.exact_family_permutation(rows)
        self.assertEqual(assignments, 8)
        self.assertEqual(p * assignments, int(p * assignments))

    def test_permutation_tolerance_is_separate_from_wtl(self):
        self.assertEqual(c.PERMUTATION_TOLERANCE, 1e-12)
        self.assertEqual(c.WIN_TIE_LOSS_TOLERANCE, 1e-12)
        self.assertEqual(c.win_tie_loss(1e-12), "tie")
        rows = synthetic_pair({"F1": [1e-13]})
        self.assertEqual(c.exact_family_permutation(rows), (1.0, 2))

    def test_scenario_macro_not_family_equal_weight(self):
        rows = synthetic_pair({"F1": [0.5, 0.5, 0.5], "F2": [-0.5]})
        summary, families = c.summarize_pair(rows)
        self.assertEqual(summary["delta_macro"], 0.25)
        self.assertNotEqual(summary["delta_macro"], sum(f["mean_paired_difference"] for f in families) / 2)
        self.assertEqual((summary["wins"], summary["ties"], summary["losses"]), (3, 0, 1))
        self.assertEqual(summary["win_proportion_including_ties"], 0.75)

    def test_family_order_and_row_order_invariance(self):
        a = synthetic_pair({"F1": [0.3, -0.1], "F2": [0.2], "F3": [0.4]})
        b = list(reversed(a))
        self.assertEqual(c.exact_family_permutation(a), c.exact_family_permutation(b))
        self.assertEqual(c.cluster_bootstrap(a, replicates=100), c.cluster_bootstrap(b, replicates=100))
        self.assertEqual(c.summarize_pair(a)[0]["delta_macro"], c.summarize_pair(b)[0]["delta_macro"])

    def test_cluster_bootstrap_and_seed(self):
        rows = synthetic_pair({"F1": [0.1, 0.3], "F2": [0.5]})
        self.assertEqual(c.cluster_bootstrap(rows, replicates=200), c.cluster_bootstrap(rows, replicates=200))
        lo, hi = c.cluster_bootstrap(rows, replicates=200)
        self.assertTrue(math.isfinite(lo) and math.isfinite(hi))
        self.assertLessEqual(lo, hi)
        self.assertEqual(c.BOOTSTRAP_REPLICATES, 10000)
        self.assertEqual(c.BOOTSTRAP_SEED, 20261007)
        # Complete clusters yield only 0.2, 0.3, or 0.5; no within-family resampling.
        self.assertGreaterEqual(lo, 0.2 - 1e-12)
        self.assertLessEqual(hi, 0.5 + 1e-12)

    def test_bootstrap_empirical_linear_percentile(self):
        rows = synthetic_pair({"F1": [0.0, 0.2], "F2": [0.8]})
        class Draws:
            def __init__(self): self.draws = iter(([0, 0], [0, 1], [1, 1], [1, 0]))
            def integers(self, *args, **kwargs): return next(self.draws)
        with patch.object(c.np.random, "default_rng", return_value=Draws()):
            actual = c.cluster_bootstrap(rows, replicates=4)
        vals = [0.1, 1.0 / 3, 0.8, 1.0 / 3]
        expected = tuple(map(float, np.quantile(vals, [0.025, 0.975], method="linear")))
        self.assertEqual(actual, expected)

    def test_holm_core_and_secondary(self):
        core = c.holm_adjust({"A": 0.01, "B": 0.02, "C": 0.04})
        self.assertEqual(core, {"A": 0.03, "B": 0.04, "C": 0.04})
        secondary = c.holm_adjust({f"S{i}": (i + 1) / 100 for i in range(12)})
        self.assertEqual(len(secondary), 12)
        adjusted = [secondary[f"S{i}"] for i in range(12)]
        self.assertEqual(adjusted, sorted(adjusted))
        with self.assertRaises(ValueError):
            c.holm_adjust({"A": math.nan})

    def test_pair_coverage_contract(self):
        rows = synthetic_pair({f"F{i}": [0.1] * 4 for i in range(10)})
        c.validate_pair_coverage(c.CORE[0], rows)
        with self.assertRaises(ValueError):
            c.validate_pair_coverage(c.CORE[0], rows[:-1])

    def test_no_overwrite_guard(self):
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory) / "exists"
            p.write_text("immutable", encoding="utf-8")
            with patch.object(c, "REPO", Path(directory)):
                with self.assertRaises(FileExistsError):
                    c.reject_existing_outputs((Path("exists"),))
            self.assertEqual(p.read_text(encoding="utf-8"), "immutable")

    def test_main_guard_before_data_access(self):
        with patch("sys.argv", ["compare_phase4_methods_v1.py"]):
            with patch.object(c, "run_real") as run_real:
                with self.assertRaises(SystemExit) as caught:
                    c.main()
                self.assertNotEqual(caught.exception.code, 0)
                run_real.assert_not_called()

    def test_machine_readable_source_function(self):
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory) / "synthetic.csv"
            with p.open("w", newline="", encoding="utf-8") as stream:
                writer = csv.DictWriter(stream, fieldnames=["scenario_id"])
                writer.writeheader()
                writer.writerow({"scenario_id": "S1"})
            with patch.object(c, "REPO", Path(directory)):
                self.assertEqual(c.read_csv(Path("synthetic.csv")), [{"scenario_id": "S1"}])

    def test_manifest_identity_and_complete_scenario_join(self):
        benchmark = []
        manifest = []
        for i in range(10):
            sids = [f"S{i}-{j}" for j in range(4)]
            manifest.append({"family_id": f"F{i}", "evaluation_fold": str(i % 5 + 1),
                             "scenario_ids": "|".join(sids)})
            for sid in sids:
                benchmark.extend({"scenario_id": sid, "family_id": f"F{i}"} for _ in range(8 if i < 5 else 7))
        self.assertEqual(len(benchmark), 300)
        self.assertEqual(len(c.build_expected_scenarios(benchmark, manifest)), 40)
        # The production join must fail closed on missing findings.
        with self.assertRaises(ValueError):
            c.build_expected_scenarios(benchmark[:-1], manifest)

    def test_protocol_checksum_and_source_hash_fail_closed_synthetically(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            required = set(c.SOURCE_PATHS.values()) | {c.BENCHMARK_PATH, c.FOLD_MANIFEST_PATH, *c.ACCEPTANCE_PATHS}
            sources = []
            for relative in sorted(required):
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("synthetic only\n", encoding="utf-8")
                sources.append({"path": relative, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
            spec = root / c.SPECIFICATION_PATH
            spec.parent.mkdir(parents=True, exist_ok=True)
            spec.write_text("synthetic specification\n", encoding="utf-8")
            synthetic_test = root / c.SYNTHETIC_TEST_PATH
            synthetic_test.parent.mkdir(parents=True, exist_ok=True)
            synthetic_test.write_text("synthetic test placeholder\n", encoding="utf-8")
            protocol = {
                "protocol_id": c.PROTOCOL_ID,
                "evaluator_sha256": c.sha256(Path(c.__file__)),
                "specification_path": c.SPECIFICATION_PATH,
                "specification_sha256": hashlib.sha256(spec.read_bytes()).hexdigest(),
                "synthetic_test_path": c.SYNTHETIC_TEST_PATH,
                "synthetic_test_sha256": hashlib.sha256(synthetic_test.read_bytes()).hexdigest(),
                "method_sources": c.SOURCE_PATHS,
                "method_identities": c.METHOD_IDENTITIES,
                "benchmark_path": c.BENCHMARK_PATH,
                "family_fold_manifest_path": c.FOLD_MANIFEST_PATH,
                "output_paths": [str(x) for x in c.OUTPUTS],
                "core_comparisons": [list(x) for x in c.CORE],
                "secondary_comparisons": [list(x) for x in c.SECONDARY],
                "parameters": {
                    "alpha": c.ALPHA, "win_tie_loss_tolerance": c.WIN_TIE_LOSS_TOLERANCE,
                    "permutation_tolerance": c.PERMUTATION_TOLERANCE,
                    "bootstrap_seed": c.BOOTSTRAP_SEED,
                    "bootstrap_replicates": c.BOOTSTRAP_REPLICATES,
                    "bootstrap_ci": "percentile_95_numpy_linear",
                    "permutation": "complete_family_label_swap_two_sided",
                },
                "frozen_sources": sources,
            }
            p = root / c.PROTOCOL_PATH
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(json.dumps(protocol) + "\n", encoding="utf-8")
            checksum = root / c.PROTOCOL_SHA_PATH
            checksum.write_text(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {c.PROTOCOL_PATH}\n")
            with patch.object(c, "REPO", root):
                self.assertEqual(c.read_protocol()["protocol_id"], c.PROTOCOL_ID)
                (root / sources[0]["path"]).write_text("mutation\n")
                with self.assertRaises(ValueError):
                    c.read_protocol()

    def test_no_result_driven_selector(self):
        self.assertFalse(hasattr(c, "select_best_method"))
        self.assertEqual(len(c.ALL_COMPARISONS), 15)
        self.assertEqual({x[0] for x in c.CORE} & {x[0] for x in c.SECONDARY}, set())


if __name__ == "__main__":
    unittest.main()
