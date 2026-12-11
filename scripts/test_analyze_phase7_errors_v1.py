"""Synthetic-only tests for the frozen D-034 Phase-7 protocol."""

import csv
import hashlib
import math
import tempfile
import unittest
from pathlib import Path

from scripts import analyze_phase7_errors_v1 as p


def vector(**overrides):
    row = {
        "severity_numeric": "2",
        "environment": "dev", "asset_criticality": "low",
        "data_sensitivity": "low", "internet_exposure": "no",
        "reachability": "internal", "privilege_impact": "0",
        "resource_role": "network", "public_access": "no",
        "wildcard_action": "no", "wildcard_resource": "no",
        "encryption_missing": "no", "logging_missing": "no",
    }
    row.update(overrides)
    return row


class Phase7SyntheticTests(unittest.TestCase):
    def assert_finite_close(self, actual, expected):
        self.assertTrue(math.isfinite(actual))
        self.assertAlmostEqual(actual, expected, places=12)

    def test_expected_rank_without_ties_and_displacement(self):
        ranks = p.rank_positions([3.0, 2.0, 1.0])
        self.assertEqual([x["expected_rank"] for x in ranks], [1, 2, 3])
        self.assertEqual(ranks[2]["expected_rank"] - 1, 2)  # under-prioritized
        self.assertEqual(ranks[0]["expected_rank"] - 3, -2)  # over-prioritized

    def test_expected_rank_with_tie_and_no_id_break(self):
        ranks = p.rank_positions([2.0, 1.0, 1.0, 0.0])
        self.assertEqual([x["expected_rank"] for x in ranks], [1, 2.5, 2.5, 4])
        self.assertEqual(p.rank_positions([1.0, 2.0, 1.0])[0]["expected_rank"], 2.5)

    def test_expected_topk_full_exclusion_and_crossing(self):
        positions = p.rank_positions([3.0, 2.0, 2.0, 2.0, 1.0])
        self.assertEqual(positions[0]["top1"], 1)
        self.assertEqual(positions[-1]["top1"], 0)
        self.assertEqual(positions[-1]["top3"], 0)
        self.assert_finite_close(positions[1]["top3"], 2 / 3)
        self.assertEqual(positions[0]["top3"], 1)
        self.assertEqual(p.rank_positions([1.0, 1.0])[0]["top1"], 0.5)

    def test_pairwise_three_states_and_sum(self):
        result = p.pairwise_stats([1, 2, 3], [3, 1, 1])
        self.assertEqual((result["concordant_pairs"], result["inversion_pairs"],
                          result["predicted_tie_pairs"]), (2, 0, 1))
        self.assertEqual(result["pair_count"], 3)
        result = p.pairwise_stats([1, 2, 3], [1, 3, 2])
        self.assertEqual((result["concordant_pairs"], result["inversion_pairs"],
                          result["predicted_tie_pairs"]), (1, 2, 0))
        self.assertEqual(sum(result[k] for k in
                             ("concordant_pairs", "inversion_pairs", "predicted_tie_pairs")),
                         result["pair_count"])

    def test_pairwise_row_order_invariance(self):
        ranks, scores = [1, 2, 3, 4], [2.0, 1.0, 2.0, 0.0]
        first = p.pairwise_stats(ranks, scores)
        perm = [2, 0, 3, 1]
        second = p.pairwise_stats([ranks[i] for i in perm], [scores[i] for i in perm])
        self.assertEqual(first, second)
        self.assertEqual(
            sorted(x["expected_rank"] for x in p.rank_positions(scores)),
            sorted(x["expected_rank"] for x in p.rank_positions([scores[i] for i in perm])),
        )

    def test_size_strata_and_sparse_thresholds(self):
        self.assertEqual([p.size_stratum(n) for n in (3, 4, 5, 9, 10)], 
                         ["small", "small", "medium", "medium", "large"])
        with self.assertRaises(ValueError):
            p.size_stratum(2)
        self.assertTrue(p.sparse_scenario(2, 2))
        self.assertTrue(p.sparse_scenario(3, 1))
        self.assertFalse(p.sparse_scenario(3, 2))
        self.assertTrue(p.sparse_finding(4, 3, 2))
        self.assertTrue(p.sparse_finding(5, 2, 2))
        self.assertTrue(p.sparse_finding(5, 3, 1))
        self.assertFalse(p.sparse_finding(5, 3, 2))

    def test_channel_reconstruction_exact_formula(self):
        x = p.reconstruct_d025(vector(
            environment="prod", asset_criticality="high",
            data_sensitivity="high", internet_exposure="yes",
        ))
        self.assertEqual((x["S"], x["T"], x["M"], x["direct_public"]), (0.5, 1, 1, 1))
        self.assert_finite_close(x["contextual_score"], 0.45 * 0.5 + 0.30 + 0.25)

    def test_unknown_and_not_applicable_are_distinct_states(self):
        a = vector(internet_exposure="unknown", privilege_impact="unknown")
        b = vector(internet_exposure="not_applicable", privilege_impact="not_applicable")
        self.assertNotEqual(a["internet_exposure"], b["internet_exposure"])
        self.assertEqual(p.reconstruct_d025(a)["T"], 0)
        self.assertEqual(p.reconstruct_d025(b)["T"], 0)
        with self.assertRaises(ValueError):
            p.reconstruct_d025(vector(privilege_impact="missing"))

    def test_public_overlap_and_reachability_suppression(self):
        x = p.reconstruct_d025(vector(internet_exposure="yes",
                                      public_access="yes", reachability="internet"))
        self.assertEqual(x["direct_public"], 1)
        self.assertEqual(x["internet_path"], 0)
        self.assertEqual(x["T"], 1)

    def test_iam_max_and_multiple_active_channels(self):
        x = p.reconstruct_d025(vector(privilege_impact="3", wildcard_action="yes",
                                      wildcard_resource="yes", encryption_missing="yes",
                                      environment="prod", asset_criticality="high",
                                      data_sensitivity="high"))
        self.assertEqual(x["iam_strength"], 1)
        self.assertEqual(x["T"], 1)
        self.assertEqual(x["M"], 1)
        self.assertIn("iam_strength", x["active_T_channels"])
        self.assertIn("encryption_gap", x["active_T_channels"])
        self.assertIn("privilege", x["active_M_channels"])
        self.assertIn("encryption", x["active_M_channels"])

    def test_d025_formula_score_and_hash_domain(self):
        x = p.reconstruct_d025(vector(
            severity_numeric="4", privilege_impact="2",
            environment="prod", asset_criticality="high",
        ))
        self.assert_finite_close(x["S"], 1)
        self.assert_finite_close(x["T"], 2 / 3)
        self.assert_finite_close(x["M"], 2 / 3)
        self.assert_finite_close(x["contextual_score"], 0.45 + 0.30 * 2 / 3 + 0.25 * 2 / 3)
        self.assertEqual(x, p.reconstruct_d025(dict(reversed(list(vector(
            severity_numeric="4", privilege_impact="2", environment="prod",
            asset_criticality="high").items())))))

    def test_contextual_order_four_classes(self):
        ranks = [1, 2, 3]
        self.assertEqual(p.compare_orders(ranks, [3, 2, 1], [30, 20, 10])["classification"],
                         "ORDER_IDENTICAL")
        self.assertEqual(p.compare_orders(ranks, [1, 2, 3], [3, 2, 1])["classification"],
                         "ORDER_CHANGED_HELPFUL")
        self.assertEqual(p.compare_orders(ranks, [3, 2, 1], [1, 2, 3])["classification"],
                         "ORDER_CHANGED_HARMFUL")
        self.assertEqual(p.compare_orders(ranks, [2, 3, 1], [3, 1, 2])["classification"],
                         "ORDER_CHANGED_MIXED_OR_EQUAL")

    def test_rf_ordering_identical_and_changed(self):
        same = p.compare_orders([1, 2, 3], [0.1, 0.2, 0.3], [1, 2, 3])
        self.assertTrue(same["ordering_identical"])
        self.assertTrue(same["scores_changed_order_identical"])
        changed = p.compare_orders([1, 2, 3], [1, 1, 0], [2, 1, 0])
        self.assertFalse(changed["ordering_identical"])
        self.assertEqual(changed["ties_removed"], 1)

    def test_taxonomy_multilabel_and_unclassified(self):
        x = p.reconstruct_d025(vector(
            internet_exposure="yes", wildcard_action="yes",
            encryption_missing="yes", environment="prod",
            data_sensitivity="high",
        ))
        labels = p.taxonomy(x, True, True, False)
        self.assertEqual(set(labels), {
            "exposure_reachability", "iam_privilege", "protection_control",
            "business_context_interaction", "tie_feature_resolution",
        })
        empty = p.reconstruct_d025(vector())
        self.assertEqual(p.taxonomy(empty, False, False, False), ("unclassified",))

    def test_cutoff_uses_only_predefined_nine_and_separate_main(self):
        ids = {f"S{i:02}" for i in range(40)}
        weak = {f"S{i:02}" for i in range(9)}
        sets = p.cutoff_sets(ids, weak)
        self.assertEqual((len(sets["main"]), len(sets["cutoff_sensitivity"])), (40, 31))
        self.assertEqual(sets["main"] - sets["cutoff_sensitivity"], weak)
        with self.assertRaises(ValueError):
            p.cutoff_sets(ids, {"S00"})

    def test_case_fifth_boundary_ties_all_three_and_overlap(self):
        ids = [f"S{i:02}" for i in range(40)]
        ndcg = {sid: float(i) for i, sid in enumerate(ids)}
        delta = {sid: float(i - 20) for i, sid in enumerate(ids)}
        ndcg[ids[5]] = ndcg[ids[4]]
        delta[ids[5]] = delta[ids[4]]
        delta[ids[34]] = delta[ids[35]]
        selected = p.select_cases(ndcg, delta)
        self.assertIn("CASE-A", selected[ids[5]])
        self.assertIn("CASE-B", selected[ids[5]])
        self.assertIn("CASE-C", selected[ids[34]])
        self.assertEqual(selected[ids[4]], ("CASE-A", "CASE-B"))
        self.assertEqual(len(selected), len(set(selected)))

    def test_case_selection_not_identity_driven(self):
        a = {f"X{i}": float(i) for i in range(40)}
        b = {f"X{i}": float(i - 20) for i in range(40)}
        first = p.select_cases(a, b)
        renamed = {f"NEW_{k}": v for k, v in a.items()}
        renamed_b = {f"NEW_{k}": v for k, v in b.items()}
        second = p.select_cases(renamed, renamed_b)
        self.assertEqual({k: v for k, v in first.items()},
                         {k.removeprefix("NEW_"): v for k, v in second.items()})

    def test_join_missing_duplicate_and_family_fold_mismatch(self):
        rows = [
            {"finding_id": "a", "scenario_id": "S1", "family_id": "F1",
             "human_rank": "1", "scenario_size": "2"},
            {"finding_id": "b", "scenario_id": "S1", "family_id": "F1",
             "human_rank": "2", "scenario_size": "2"},
        ]
        scores = [dict(x, evaluation_fold="1") for x in rows]
        self.assertEqual(len(p.validate_join_contract(rows, {"F1": "1"},
                         {"m": scores}, 2, 1, 1)), 1)
        with self.assertRaises(ValueError):
            p.validate_join_contract(rows, {"F1": "1"}, {"m": scores[:1]}, 2, 1, 1)
        with self.assertRaises(ValueError):
            p.validate_join_contract(rows + [rows[0]], {"F1": "1"},
                                     {"m": scores}, 3, 1, 1)
        wrong = [dict(scores[0], family_id="F2"), scores[1]]
        with self.assertRaises(ValueError):
            p.validate_join_contract(rows, {"F1": "1"}, {"m": wrong}, 2, 1, 1)
        wrong = [dict(scores[0], evaluation_fold="2"), scores[1]]
        with self.assertRaises(ValueError):
            p.validate_join_contract(rows, {"F1": "1"}, {"m": wrong}, 2, 1, 1)

    def test_score_nonfinite_rejected(self):
        for value in (float("nan"), float("inf"), -float("inf")):
            with self.assertRaises(ValueError):
                p.rank_positions([1, value])
            with self.assertRaises(ValueError):
                p.pairwise_stats([1, 2], [1, value])

    def test_real_guard_without_running(self):
        with self.assertRaises(SystemExit) as cm:
            p.main([])
        self.assertNotEqual(cm.exception.code, 0)

    def test_existing_output_guard_and_exclusive_creation(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = Path("output.csv")
            p._write_csv_exclusive(root, target, ("x",), [{"x": "a"}])
            with self.assertRaises(FileExistsError):
                p.reject_existing_outputs((target,), root)
            with self.assertRaises(FileExistsError):
                p._write_csv_exclusive(root, target, ("x",), [{"x": "b"}])

    def test_frozen_csv_headers_are_unique(self):
        for columns in (p.SCENARIO_COLUMNS, p.FAMILY_COLUMNS,
                        p.FINDING_COLUMNS, p.CASE_COLUMNS):
            self.assertEqual(len(columns), len(set(columns)))
        self.assertEqual(p.FINDING_COLUMNS.count("resource_role"), 1)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = Path("synthetic_finding.csv")
            p._write_csv_exclusive(root, path, p.FINDING_COLUMNS,
                                   [{"resource_role": "network"}])
            with (root / path).open(newline="", encoding="utf-8") as stream:
                header = next(csv.reader(stream))
            self.assertEqual(header, list(p.FINDING_COLUMNS))
            self.assertEqual(len(header), len(set(header)))
            self.assertEqual(header.count("resource_role"), 1)

    def test_hash_fail_closed(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "frozen.txt"
            path.write_text("old", encoding="utf-8")
            digest = hashlib.sha256(b"old").hexdigest()
            p.verify_hashes({"frozen.txt": digest}, root)
            path.write_text("changed", encoding="utf-8")
            with self.assertRaises(ValueError):
                p.verify_hashes({"frozen.txt": digest}, root)

    def test_no_inference_or_model_fit_api(self):
        source = Path(p.__file__).read_text(encoding="utf-8")
        for token in ("import sklearn", "RandomForestRegressor(", "GridSearchCV(",
                      "permutation_test(", "bootstrap(", "ttest_", "wilcoxon(",
                      "mannwhitneyu(", "multipletests(", ".fit("):
            self.assertNotIn(token, source)


if __name__ == "__main__":
    unittest.main()
