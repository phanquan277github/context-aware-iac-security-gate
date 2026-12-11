"""Synthetic-only D-028 RF protocol tests. No real benchmark is loaded."""

import copy
import math
from pathlib import Path
import tempfile
import unittest

import numpy as np
import yaml

from scripts import evaluate_random_forest_v1 as rf


def toy_row(finding, family, scenario, rank, environment="dev"):
    values = {
        "environment": environment,
        "asset_criticality": "low",
        "data_sensitivity": "low",
        "internet_exposure": "unknown",
        "reachability": "not_applicable",
        "privilege_impact": "not_applicable",
        "resource_role": "network",
        "public_access": "not_applicable",
        "wildcard_action": "not_applicable",
        "wildcard_resource": "not_applicable",
        "encryption_missing": "not_applicable",
        "logging_missing": "yes",
        "finding_id": finding,
        "family_id": family,
        "scenario_id": scenario,
        "check_id": "R1",
        "priority_target_norm": str((4 - rank) / 3),
        "human_rank": str(rank),
        "relevance_grade": str(max(0, 4 - rank)),
    }
    return values


class FrozenProtocolTests(unittest.TestCase):
    def setUp(self):
        self.mapping = {"R1": "2"}
        self.rows = [
            toy_row(f"a{i}", "family_a", "scenario_a", i, "dev")
            for i in range(1, 5)
        ] + [
            toy_row(f"b{i}", "family_b", "scenario_b", i, "prod")
            for i in range(1, 5)
        ]

    def test_primary_and_ablation_ids_are_fixed(self):
        self.assertEqual(rf.PRIMARY_ID, "rf_severity_context_v1")
        self.assertEqual(rf.ABLATION_ID, "rf_context_only_v1")

    def test_primary_predictor_allowlist_exact(self):
        self.assertEqual(rf.PRIMARY_FIELDS, rf.CONTEXT_FIELDS + ("severity_numeric",))
        self.assertEqual(len(rf.PRIMARY_FIELDS), 13)

    def test_ablation_predictor_allowlist_exact(self):
        self.assertEqual(rf.ABLATION_FIELDS, rf.CONTEXT_FIELDS)
        self.assertEqual(len(rf.ABLATION_FIELDS), 12)

    def test_identifiers_and_labels_absent_from_model_matrix(self):
        for config in (rf.PRIMARY_ID, rf.ABLATION_ID):
            frame = rf.predictor_frame(self.rows, config, self.mapping)
            for forbidden in (
                "check_id", "finding_id", "scenario_id", "family_id",
                "human_rank", "relevance_grade", "priority_target_norm",
                "finding_display_order", "scanner_severity_raw",
            ):
                self.assertNotIn(forbidden, frame.columns)

    def test_resource_role_in_one_hot(self):
        pipe = rf.make_pipeline(rf.PRIMARY_ID)
        encoder = pipe.named_steps["preprocessing"].transformers[0][1]
        self.assertIn("resource_role", rf.CONTEXT_FIELDS)
        self.assertIn("network", rf.CATEGORIES["resource_role"])
        self.assertEqual(encoder.categories[rf.CONTEXT_FIELDS.index("resource_role")],
                         rf.CATEGORIES["resource_role"])

    def test_explicit_schema_categories(self):
        self.assertEqual(rf.CATEGORIES["environment"], ["dev", "prod"])
        self.assertEqual(rf.CATEGORIES["privilege_impact"],
                         ["0", "1", "2", "3", "unknown", "not_applicable"])
        self.assertEqual(rf.CATEGORIES["resource_role"],
                         ["identity", "primary_data", "logging",
                          "network", "compute", "other"])
        self.assertEqual(set(rf.CATEGORIES), set(rf.CONTEXT_FIELDS))

    def test_category_arrays_match_frozen_schema(self):
        schema_path = rf.REPO / "dataset/main/context/context_schema.yaml"
        schema = yaml.safe_load(schema_path.read_text(encoding="utf-8"))
        domains = {
            **schema["scenario_context"], **schema["finding_context"]
        }
        for field in rf.CONTEXT_FIELDS:
            self.assertEqual(rf.CATEGORIES[field], [str(x) for x in domains[field]["values"]])

    def test_encoder_options_and_remainder(self):
        transform = rf.make_pipeline(rf.ABLATION_ID).named_steps["preprocessing"]
        encoder = transform.transformers[0][1]
        self.assertEqual(encoder.handle_unknown, "error")
        self.assertIsNone(encoder.drop)
        self.assertFalse(encoder.sparse_output)
        self.assertEqual(transform.remainder, "drop")

    def test_unknown_not_applicable_and_no_distinct(self):
        rows = []
        for value in ("unknown", "not_applicable", "no"):
            row = copy.deepcopy(self.rows[0])
            row["internet_exposure"] = value
            rows.append(row)
        frame = rf.predictor_frame(rows, rf.ABLATION_ID)
        transform = rf.make_pipeline(rf.ABLATION_ID).named_steps["preprocessing"]
        encoded = transform.fit_transform(frame)
        self.assertFalse(np.array_equal(encoded[0], encoded[1]))
        self.assertFalse(np.array_equal(encoded[0], encoded[2]))
        self.assertFalse(np.array_equal(encoded[1], encoded[2]))

    def test_privilege_zero_distinct_from_unknown(self):
        a = copy.deepcopy(self.rows[0]); b = copy.deepcopy(a)
        a["privilege_impact"] = "0"; b["privilege_impact"] = "unknown"
        frame = rf.predictor_frame([a, b], rf.ABLATION_ID)
        encoder = rf.make_pipeline(rf.ABLATION_ID).named_steps["preprocessing"]
        array = encoder.fit_transform(frame)
        self.assertFalse(np.array_equal(array[0], array[1]))

    def test_invalid_literal_hard_fails(self):
        row = copy.deepcopy(self.rows[0]); row["internet_exposure"] = "maybe"
        with self.assertRaisesRegex(ValueError, "Invalid required predictor"):
            rf.predictor_frame([row], rf.ABLATION_ID)

    def test_missing_required_field_hard_fails(self):
        row = copy.deepcopy(self.rows[0]); del row["resource_role"]
        with self.assertRaisesRegex(ValueError, "Invalid required predictor"):
            rf.predictor_frame([row], rf.ABLATION_ID)

    def test_blank_required_field_hard_fails(self):
        row = copy.deepcopy(self.rows[0]); row["public_access"] = ""
        with self.assertRaises(ValueError):
            rf.predictor_frame([row], rf.ABLATION_ID)

    def test_severity_lookup_primary_only(self):
        primary = rf.predictor_frame(self.rows, rf.PRIMARY_ID, self.mapping)
        ablation = rf.predictor_frame(self.rows, rf.ABLATION_ID)
        self.assertTrue((primary["severity_numeric"] == 2).all())
        self.assertNotIn("severity_numeric", ablation)
        self.assertNotIn("check_id", primary)

    def test_ablation_never_requires_check_id(self):
        row = copy.deepcopy(self.rows[0])
        del row["check_id"]
        frame = rf.predictor_frame([row], rf.ABLATION_ID)
        self.assertEqual(list(frame.columns), list(rf.ABLATION_FIELDS))

    def test_unmapped_or_invalid_severity_hard_fails(self):
        with self.assertRaises(ValueError):
            rf.predictor_frame(self.rows, rf.PRIMARY_ID, {})
        with self.assertRaises(ValueError):
            rf.predictor_frame(self.rows, rf.PRIMARY_ID, {"R1": "5"})

    def test_fixed_hyperparameters_and_seed(self):
        expected = {
            "n_estimators": 300, "criterion": "squared_error",
            "max_depth": 6, "min_samples_split": 10, "min_samples_leaf": 5,
            "max_features": 1.0, "bootstrap": True,
            "random_state": 20261006, "n_jobs": 1,
        }
        self.assertEqual(rf.RF_PARAMS, expected)
        for config in (rf.PRIMARY_ID, rf.ABLATION_ID):
            model = rf.make_pipeline(config).named_steps["model"]
            for key, value in expected.items():
                self.assertEqual(model.get_params()[key], value)

    def test_pipeline_is_preprocessing_then_rf(self):
        for config in (rf.PRIMARY_ID, rf.ABLATION_ID):
            self.assertEqual(list(rf.make_pipeline(config).named_steps),
                             ["preprocessing", "model"])

    def test_family_overlap_rejected(self):
        with self.assertRaisesRegex(ValueError, "Family overlap"):
            rf.validate_family_partition(self.rows[:4], self.rows[:1])
        rf.validate_family_partition(self.rows[:4], self.rows[4:])

    def test_exactly_one_oof_prediction_per_finding(self):
        preds = [{"finding_id": "a1", "primary_score": 0.5,
                  "context_only_ablation_score": 0.5},
                 {"finding_id": "b1", "primary_score": 0.4,
                  "context_only_ablation_score": 0.4}]
        rf.validate_oof_population(preds, ["a1", "b1"],
                                   (rf.PRIMARY_ID, rf.ABLATION_ID))
        with self.assertRaises(ValueError):
            rf.validate_oof_population(preds + [preds[0]], ["a1", "b1"],
                                       (rf.PRIMARY_ID, rf.ABLATION_ID))
        with self.assertRaises(ValueError):
            rf.validate_oof_population(preds[:1], ["a1", "b1"],
                                       (rf.PRIMARY_ID, rf.ABLATION_ID))

    def test_nonfinite_oof_prediction_rejected(self):
        with self.assertRaises(ValueError):
            rf.validate_oof_population(
                [{"finding_id": "a1", "primary_score": math.nan,
                  "context_only_ablation_score": 0.1}],
                ["a1"], (rf.PRIMARY_ID, rf.ABLATION_ID))

    def test_missing_run_real_guard(self):
        with self.assertRaises(SystemExit) as caught:
            rf.main([])
        self.assertNotEqual(caught.exception.code, 0)

    def test_existing_output_guard(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "random_forest_v1_summary.json"
            path.write_text("existing", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "already exists"):
                rf.reject_existing_outputs((path,))

    def test_score_direction_and_equal_ties(self):
        result = rf.scenario_metrics([3, 2, 1], [1, 2, 3],
                                     [0.9, 0.4, 0.4])
        self.assertGreater(result["spearman_priority"], 0)
        self.assertTrue(result["has_score_ties"])
        self.assertEqual(result["score_unique_count"], 2)

    def test_raw_finite_scores_are_not_clipped(self):
        scores = [-0.1, 0.5, 1.1]
        result = rf.scenario_metrics([1, 2, 3], [3, 2, 1], scores)
        self.assertTrue(math.isfinite(result["ndcg_at_3"]))
        self.assertEqual(scores, [-0.1, 0.5, 1.1])

    def test_tie_aware_ndcg_and_cutoff(self):
        relevance = [3, 0, 2, 1]
        tied = rf.scenario_metrics(relevance, [1, 4, 2, 3],
                                   [0.8, 0.8, 0.8, 0.8])
        reversed_order = rf.scenario_metrics(
            list(reversed(relevance)), [3, 2, 4, 1],
            [0.8, 0.8, 0.8, 0.8])
        self.assertTrue(math.isfinite(tied["ndcg_at_3"]))
        self.assertAlmostEqual(tied["ndcg_at_3"], reversed_order["ndcg_at_3"])

    def test_nontied_metric_row_order_invariance(self):
        relevance = [3, 2, 1, 0]
        ranks = [1, 2, 3, 4]
        scores = [0.7, 0.9, 0.4, 0.1]
        a = rf.scenario_metrics(relevance, ranks, scores)
        b = rf.scenario_metrics(
            list(reversed(relevance)), list(reversed(ranks)), list(reversed(scores))
        )
        for key in ("ndcg_at_3", "spearman_priority"):
            self.assertTrue(math.isfinite(a[key]))
            self.assertAlmostEqual(a[key], b[key])

    def test_ndcg_eligibility(self):
        small = rf.scenario_metrics([3, 2], [1, 2], [0.8, 0.4])
        self.assertIsNone(small["ndcg_at_3"])
        self.assertIsNone(small["ndcg_at_5"])
        four = rf.scenario_metrics([3, 2, 1, 0], [1, 2, 3, 4],
                                   [0.8, 0.7, 0.6, 0.5])
        self.assertIsNotNone(four["ndcg_at_3"])
        self.assertIsNone(four["ndcg_at_5"])

    def test_spearman_direction_and_constant(self):
        good = rf.scenario_metrics([3, 2, 1], [1, 2, 3],
                                   [0.9, 0.5, 0.1])
        self.assertAlmostEqual(good["spearman_priority"], 1.0)
        constant = rf.scenario_metrics([3, 2, 1], [1, 2, 3],
                                       [0.4, 0.4, 0.4])
        self.assertIsNone(constant["spearman_priority"])

    def test_scenario_macro_not_fold_mean(self):
        rows = [
            {"evaluation_fold": 1, "ndcg_at_3": 0.0,
             "ndcg_at_5": None, "spearman_priority": None},
            {"evaluation_fold": 2, "ndcg_at_3": 1.0,
             "ndcg_at_5": 0.5, "spearman_priority": 0.4},
            {"evaluation_fold": 2, "ndcg_at_3": 1.0,
             "ndcg_at_5": 0.7, "spearman_priority": 0.6},
        ]
        summary = rf.summarize_scenarios(rows)
        self.assertAlmostEqual(summary["ndcg_at_3"]["macro_mean"], 2 / 3)
        self.assertNotAlmostEqual(summary["ndcg_at_3"]["macro_mean"], 0.5)
        self.assertEqual(summary["ndcg_at_5"]["eligible_scenarios"], 2)
        self.assertEqual(summary["spearman_priority"]["defined_scenarios"], 2)

    def test_synthetic_train_only_test_label_mutation_invariant(self):
        train = self.rows[:4]; test = self.rows[4:]
        original = rf.fit_predict_fold(train, test, self.mapping)
        changed = copy.deepcopy(test)
        for row in changed:
            row["priority_target_norm"] = "garbage-outer-test-label"
        again = rf.fit_predict_fold(train, changed, self.mapping)
        for config in (rf.PRIMARY_ID, rf.ABLATION_ID):
            self.assertTrue(np.array_equal(original[config], again[config]))
            self.assertTrue(np.all(np.isfinite(original[config])))

    def test_synthetic_seed_reproducibility(self):
        first = rf.fit_predict_fold(self.rows[:4], self.rows[4:], self.mapping)
        second = rf.fit_predict_fold(self.rows[:4], self.rows[4:], self.mapping)
        for config in (rf.PRIMARY_ID, rf.ABLATION_ID):
            self.assertTrue(np.array_equal(first[config], second[config]))

    def test_no_performance_model_selection_api(self):
        self.assertEqual(rf.PRIMARY_ID, "rf_severity_context_v1")
        self.assertEqual(rf.ABLATION_ID, "rf_context_only_v1")
        self.assertFalse(hasattr(rf, "choose_best_configuration"))

    def test_output_paths_are_reserved_and_absent_during_freeze(self):
        self.assertEqual(len(rf.OUTPUTS), 4)
        self.assertTrue(all(
            path.name.startswith("random_forest_v1") for path in rf.OUTPUTS
        ))
        self.assertTrue(all(not (rf.REPO / path).exists() for path in rf.OUTPUTS))


if __name__ == "__main__":
    unittest.main()
