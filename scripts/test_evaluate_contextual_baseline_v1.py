"""Synthetic-only regression tests for D-026. No benchmark rows are loaded."""

import math
import unittest

from scripts.evaluate_contextual_baseline_v1 import (
    SCORE_COLUMNS,
    VARIANTS,
    _validated_vector,
    load_policy,
    macro_defined,
    scenario_metrics,
    score_vector,
    summarize_variant,
    tie_aware_ndcg_at_k,
    spearman_priority,
)


def vector(**changes):
    row = {
        "severity_numeric": "2",
        "internet_exposure": "not_applicable",
        "public_access": "not_applicable",
        "reachability": "not_applicable",
        "privilege_impact": "not_applicable",
        "wildcard_action": "not_applicable",
        "wildcard_resource": "not_applicable",
        "encryption_missing": "not_applicable",
        "logging_missing": "not_applicable",
        "environment": "dev",
        "asset_criticality": "low",
        "data_sensitivity": "low",
    }
    row.update(changes)
    return row


class FiniteAssertion(unittest.TestCase):
    def assertFiniteAlmostEqual(self, actual, expected, places=12):
        self.assertTrue(math.isfinite(actual), f"Expected finite; got {actual!r}")
        self.assertTrue(math.isfinite(expected), f"Expected finite; got {expected!r}")
        self.assertAlmostEqual(actual, expected, places=places)


class ScorerTests(FiniteAssertion):
    @classmethod
    def setUpClass(cls):
        cls.policy = load_policy()

    def score(self, **changes):
        return score_vector(vector(**changes), self.policy)

    def test_01_exact_primary_formula(self):
        x = self.score(severity_numeric="3", reachability="internet",
                       environment="prod", asset_criticality="high",
                       data_sensitivity="high")
        self.assertFiniteAlmostEqual(x["S"], 0.75)
        self.assertFiniteAlmostEqual(x["T"], 0.5)
        self.assertFiniteAlmostEqual(x["M"], 0.5)
        self.assertFiniteAlmostEqual(x["scores"]["primary"], 0.6125)

    def test_02_exact_sensitivity_a(self):
        x = self.score(severity_numeric="3", reachability="internet",
                       environment="prod", asset_criticality="high",
                       data_sensitivity="high")
        self.assertFiniteAlmostEqual(x["scores"]["sensitivity_a"], 0.625)

    def test_03_exact_sensitivity_b(self):
        x = self.score(severity_numeric="3", reachability="internet",
                       environment="prod", asset_criticality="high",
                       data_sensitivity="high")
        self.assertFiniteAlmostEqual(x["scores"]["sensitivity_b"], 0.6)

    def test_04_minimum_maximum_bounds(self):
        low = self.score(severity_numeric="1")
        high = self.score(severity_numeric="4", internet_exposure="yes",
                          environment="prod", asset_criticality="high",
                          data_sensitivity="high")
        for name in VARIANTS:
            self.assertTrue(math.isfinite(low["scores"][name]))
            self.assertTrue(math.isfinite(high["scores"][name]))
            self.assertGreaterEqual(low["scores"][name], 0)
            self.assertLessEqual(high["scores"][name], 1)
        self.assertFiniteAlmostEqual(low["scores"]["primary"], 0.1125)
        self.assertFiniteAlmostEqual(high["scores"]["primary"], 1.0)

    def test_05_same_vector_same_scores(self):
        a = self.score(privilege_impact="2", environment="prod")
        b = self.score(privilege_impact="2", environment="prod")
        self.assertEqual(a, b)

    def test_06_row_order_invariance(self):
        rows = [vector(reachability="internet"),
                vector(privilege_impact="3"),
                vector(encryption_missing="yes")]
        forward = [score_vector(row, self.policy)["scores"] for row in rows]
        backward = [score_vector(row, self.policy)["scores"]
                    for row in reversed(rows)]
        self.assertEqual(forward, list(reversed(backward)))

    def test_07_public_overlap_not_summed(self):
        one = self.score(internet_exposure="yes", environment="prod")
        both = self.score(internet_exposure="yes", public_access="yes",
                          environment="prod")
        self.assertEqual(one["scores"], both["scores"])
        self.assertEqual(both["direct_public"], 1)
        self.assertFiniteAlmostEqual(both["T"], 1)

    def test_08_reachability_suppressed_by_public(self):
        both = self.score(public_access="yes", reachability="internet")
        self.assertEqual(both["internet_path"], 0)
        self.assertFiniteAlmostEqual(both["T"], 1)
        self.assertEqual(
            both["scores"],
            self.score(public_access="yes")["scores"],
        )

    def test_09_iam_uses_max_not_sum(self):
        one = self.score(privilege_impact="3", environment="prod")
        all_signals = self.score(privilege_impact="3", wildcard_action="yes",
                                 wildcard_resource="yes", environment="prod")
        self.assertEqual(one["scores"], all_signals["scores"])
        self.assertFiniteAlmostEqual(all_signals["iam_strength"], 1)

    def test_10_unknown_no_positive_evidence(self):
        x = self.score(internet_exposure="unknown",
                       wildcard_action="unknown", privilege_impact="unknown")
        self.assertFiniteAlmostEqual(x["T"], 0)
        self.assertFiniteAlmostEqual(x["M"], 0)

    def test_11_not_applicable_no_positive_evidence(self):
        x = self.score()
        self.assertFiniteAlmostEqual(x["T"], 0)
        self.assertFiniteAlmostEqual(x["M"], 0)

    def test_12_unknown_and_not_applicable_remain_distinct(self):
        unknown = _validated_vector(vector(public_access="unknown"))
        na = _validated_vector(vector(public_access="not_applicable"))
        self.assertNotEqual(unknown["public_access"], na["public_access"])
        self.assertEqual(
            score_vector(unknown, self.policy)["scores"],
            score_vector(na, self.policy)["scores"],
        )
        semantics = self.policy["unknown_not_applicable_policy"]
        self.assertTrue(semantics["semantic_distinction_preserved"])
        self.assertFalse(semantics["unknown_equals_no"])
        self.assertFalse(semantics["not_applicable_equals_no"])

    def test_13_business_alone_no_technical_score(self):
        low = self.score()
        high = self.score(environment="prod", asset_criticality="high",
                          data_sensitivity="high")
        self.assertFiniteAlmostEqual(low["T"], 0)
        self.assertFiniteAlmostEqual(high["T"], 0)
        self.assertFiniteAlmostEqual(high["M"], 0)
        self.assertEqual(low["scores"], high["scores"])

    def test_14_context_interaction_requires_pathway(self):
        low = self.score(encryption_missing="yes", data_sensitivity="low")
        high = self.score(encryption_missing="yes", data_sensitivity="high")
        self.assertFiniteAlmostEqual(high["M"] - low["M"], 1)
        self.assertFiniteAlmostEqual(
            high["scores"]["primary"] - low["scores"]["primary"], 0.25
        )

    def test_25_primary_identity_cannot_switch(self):
        self.assertEqual(VARIANTS[0], "primary")
        self.assertEqual(SCORE_COLUMNS["primary"], "contextual_score_primary")
        self.assertEqual(self.policy["scores"]["primary"]["role"], "primary")
        self.assertEqual(
            self.policy["scores"]["sensitivity_a"]["role"],
            "secondary_robustness_only",
        )
        self.assertEqual(
            self.policy["scores"]["sensitivity_b"]["role"],
            "secondary_robustness_only",
        )

    def test_26_identifier_cannot_break_score_tie(self):
        a = vector(finding_id="one", check_id="rule-a", scenario_id="one",
                   family_id="family-a", finding_display_order="1", fold="1")
        b = vector(finding_id="two", check_id="rule-b", scenario_id="two",
                   family_id="family-b", finding_display_order="9", fold="5")
        self.assertEqual(score_vector(a, self.policy)["scores"],
                         score_vector(b, self.policy)["scores"])

    def test_invalid_domain_is_hard_error(self):
        for mutation in ({"severity_numeric": "0"},
                         {"environment": "staging"},
                         {"reachability": "public"},
                         {"privilege_impact": "4"}):
            with self.subTest(mutation=mutation):
                with self.assertRaises(ValueError):
                    score_vector(vector(**mutation), self.policy)
        missing = vector()
        del missing["public_access"]
        with self.assertRaises(ValueError):
            score_vector(missing, self.policy)


class MetricTests(FiniteAssertion):
    def test_15_tie_aware_ndcg_exact(self):
        gains_mean = (7 + 3) / 2
        predicted = gains_mean * (1 + 1 / math.log2(3))
        ideal = 7 + 3 / math.log2(3)
        observed = tie_aware_ndcg_at_k([3, 2, 0], [1, 1, 0], 3)
        self.assertFiniteAlmostEqual(observed, predicted / ideal)

    def test_16_tie_group_crosses_cutoff(self):
        predicted = ((7 + 0 + 3) / 3) * (1 + 1 / math.log2(3))
        ideal = 7 + 3 / math.log2(3)
        observed = tie_aware_ndcg_at_k(
            [3, 0, 2, 1], [1, 1, 1, 0], 2
        )
        self.assertFiniteAlmostEqual(observed, predicted / ideal)

    def test_17_tied_ndcg_row_order_invariance(self):
        relevance = [3, 0, 2, 1, 0]
        scores = [1, 1, 1, 0.5, 0.5]
        first = tie_aware_ndcg_at_k(relevance, scores, 3)
        second = tie_aware_ndcg_at_k(
            list(reversed(relevance)), list(reversed(scores)), 3
        )
        self.assertFiniteAlmostEqual(first, second)

    def test_18_ndcg3_eligibility(self):
        short = scenario_metrics([3, 2], [1, 2], [0.8, 0.2])
        eligible = scenario_metrics([3, 2, 1], [1, 2, 3], [0.8, 0.5, 0.2])
        self.assertIsNone(short["ndcg_at_3"])
        self.assertTrue(math.isfinite(eligible["ndcg_at_3"]))

    def test_19_ndcg5_eligibility(self):
        four = scenario_metrics([3, 2, 1, 0], [1, 2, 3, 4],
                                [0.8, 0.7, 0.6, 0.5])
        five = scenario_metrics([3, 2, 1, 0, 0], [1, 2, 3, 4, 5],
                                [0.8, 0.7, 0.6, 0.5, 0.4])
        self.assertIsNone(four["ndcg_at_5"])
        self.assertTrue(math.isfinite(five["ndcg_at_5"]))

    def test_20_spearman_priority_direction(self):
        observed = spearman_priority([1, 2, 3], [0.9, 0.6, 0.3])
        self.assertFiniteAlmostEqual(observed, 1)

    def test_21_spearman_average_tie_ranks(self):
        observed = spearman_priority([1, 2, 3, 4], [1, 1, 0, 0])
        self.assertFiniteAlmostEqual(observed, math.sqrt(0.8))

    def test_22_constant_score_spearman_is_na(self):
        metrics = scenario_metrics([3, 2, 1], [1, 2, 3],
                                   [0.5, 0.5, 0.5])
        self.assertIsNone(metrics["spearman_priority"])
        self.assertTrue(metrics["all_scores_tied"])

    def test_23_scenario_macro_aggregation(self):
        rows = [
            {"evaluation_fold": 1, "ndcg_at_3": 1.0, "ndcg_at_5": None,
             "spearman_priority": 0.5},
            {"evaluation_fold": 2, "ndcg_at_3": 0.0, "ndcg_at_5": 0.2,
             "spearman_priority": None},
            {"evaluation_fold": 2, "ndcg_at_3": 0.0, "ndcg_at_5": 0.8,
             "spearman_priority": 1.0},
        ]
        summary = summarize_variant(rows)
        self.assertFiniteAlmostEqual(
            summary["ndcg_at_3"]["macro_mean"], 1 / 3
        )
        self.assertFiniteAlmostEqual(
            summary["ndcg_at_5"]["macro_mean"], 0.5
        )
        self.assertEqual(summary["ndcg_at_5"]["eligible_scenarios"], 2)
        self.assertEqual(summary["spearman_priority"]["defined_scenarios"], 2)
        self.assertFiniteAlmostEqual(
            summary["spearman_priority"]["macro_mean_defined_only"], 0.75
        )

    def test_24_fold_means_not_overall(self):
        rows = [
            {"evaluation_fold": 1, "ndcg_at_3": 1.0, "ndcg_at_5": None,
             "spearman_priority": None},
            {"evaluation_fold": 2, "ndcg_at_3": 0.0, "ndcg_at_5": None,
             "spearman_priority": None},
            {"evaluation_fold": 2, "ndcg_at_3": 0.0, "ndcg_at_5": None,
             "spearman_priority": None},
        ]
        summary = summarize_variant(rows)
        fold_means = [f["ndcg_at_3_macro"]
                      for f in summary["fold_diagnostics_only"]]
        self.assertFiniteAlmostEqual(
            summary["ndcg_at_3"]["macro_mean"], 1 / 3
        )
        self.assertFiniteAlmostEqual(sum(fold_means) / 2, 0.5)
        self.assertNotEqual(summary["ndcg_at_3"]["macro_mean"],
                            sum(fold_means) / 2)

    def test_finite_assertion_rejects_nan_and_inf(self):
        for value in (math.nan, math.inf, -math.inf):
            with self.subTest(value=value), self.assertRaises(AssertionError):
                self.assertFiniteAlmostEqual(value, 0.5)


if __name__ == "__main__":
    unittest.main()
