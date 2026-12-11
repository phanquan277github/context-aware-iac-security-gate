"""Synthetic-only checks for the frozen D-025B policy.

This module never opens benchmark rows, annotations, targets, or results.
"""

import hashlib
import json
import unittest
from pathlib import Path


POLICY_PATH = (
    Path(__file__).resolve().parent.parent
    / "results/main_benchmark/contextual_baseline_policy_v1.json"
)


def synthetic_vector(**changes):
    vector = {
        "severity_numeric": 2,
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
    vector.update(changes)
    return vector


def score_synthetic(vector, policy, variant="primary"):
    """Evaluate synthetic vectors only, following the frozen formula."""
    domains = {
        "severity_numeric": {1, 2, 3, 4},
        "internet_exposure": {"yes", "no", "unknown", "not_applicable"},
        "public_access": {"yes", "no", "unknown", "not_applicable"},
        "reachability": {"internal", "internet", "unknown", "not_applicable"},
        "privilege_impact": {"0", "1", "2", "3", "unknown", "not_applicable"},
        "wildcard_action": {"yes", "no", "unknown", "not_applicable"},
        "wildcard_resource": {"yes", "no", "unknown", "not_applicable"},
        "encryption_missing": {"yes", "no", "unknown", "not_applicable"},
        "logging_missing": {"yes", "no", "unknown", "not_applicable"},
        "environment": {"dev", "prod"},
        "asset_criticality": {"low", "high"},
        "data_sensitivity": {"low", "high"},
    }
    if set(vector) != set(domains) or any(
        vector[key] not in domain for key, domain in domains.items()
    ):
        raise ValueError("Missing or out-of-domain scoring input")

    s = vector["severity_numeric"] / 4
    direct_public = int(
        vector["internet_exposure"] == "yes" or vector["public_access"] == "yes"
    )
    internet_path = int(
        vector["reachability"] == "internet" and direct_public == 0
    )
    privilege = vector["privilege_impact"]
    privilege_level = int(privilege) / 3 if privilege in {"0", "1", "2", "3"} else 0
    iam_strength = max(
        privilege_level,
        int(vector["wildcard_action"] == "yes"),
        int(vector["wildcard_resource"] == "yes"),
    )
    encryption_gap = int(vector["encryption_missing"] == "yes")
    logging_gap = int(vector["logging_missing"] == "yes")
    t = max(direct_public, 0.5 * internet_path, iam_strength,
            encryption_gap, logging_gap)

    e = int(vector["environment"] == "prod")
    a = int(vector["asset_criticality"] == "high")
    d = int(vector["data_sensitivity"] == "high")
    m = max(
        direct_public * ((e + a + d) / 3),
        0.5 * internet_path * ((e + a + d) / 3),
        iam_strength * ((e + a) / 2),
        encryption_gap * d,
        logging_gap * ((e + a) / 2),
    )
    weights = policy["scores"][variant]
    return weights["S"] * s + weights["T"] * t + weights["M"] * m


class ContextualBaselinePolicySyntheticTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))

    def score(self, **changes):
        return score_synthetic(synthetic_vector(**changes), self.policy)

    def test_frozen_inputs_and_weights(self):
        policy = self.policy
        self.assertEqual(policy["status"], "frozen")
        self.assertEqual(policy["severity_terminology"], "study-defined severity")
        self.assertEqual(policy["severity"]["scale"],
                         {"LOW": 1, "MEDIUM": 2, "HIGH": 3, "CRITICAL": 4})
        self.assertEqual(policy["excluded_core_feature"]["field"], "resource_role")
        self.assertEqual(
            {key: {k: value[k] for k in ("S", "T", "M")}
             for key, value in policy["scores"].items()},
            {
                "primary": {"S": 0.45, "T": 0.30, "M": 0.25},
                "sensitivity_a": {"S": 0.50, "T": 0.25, "M": 0.25},
                "sensitivity_b": {"S": 0.40, "T": 0.30, "M": 0.30},
            },
        )
        self.assertTrue(all(
            abs(sum(value[k] for k in ("S", "T", "M")) - 1) < 1e-12
            for value in policy["scores"].values()
        ))
        self.assertFalse(policy["real_contextual_evaluation_run"])
        self.assertFalse(policy["ml_training_or_evaluation_run"])

    def test_frozen_source_hashes(self):
        repo = Path(__file__).resolve().parent.parent
        for source in self.policy["authoritative_inputs"].values():
            if not isinstance(source, dict):
                continue
            actual = hashlib.sha256((repo / source["path"]).read_bytes()).hexdigest()
            self.assertEqual(actual, source["sha256"])

    def test_formula_expressions_frozen(self):
        self.assertEqual(
            self.policy["technical_channels"]["internet_path"],
            "1 if reachability == 'internet' and direct_public == 0 else 0",
        )
        self.assertEqual(
            self.policy["technical_channels"]["iam_strength"],
            "max(privilege_level, wildcard_action_flag, wildcard_resource_flag)",
        )
        self.assertEqual(
            self.policy["technical_channels"]["T"],
            "max(direct_public, 0.5 * internet_path, iam_strength, encryption_gap, logging_gap)",
        )
        self.assertEqual(
            self.policy["interactions"]["M"],
            "max(M_exposure, M_reachability, M_privilege, M_encryption, M_logging)",
        )
        self.assertFalse(self.policy["business_context"]["independent_additive_term"])
        self.assertEqual(self.policy["technical_channels"], {
            "direct_public": "1 if internet_exposure == 'yes' or public_access == 'yes' else 0",
            "internet_path": "1 if reachability == 'internet' and direct_public == 0 else 0",
            "privilege_level": "int(privilege_impact) / 3 if privilege_impact in {'0','1','2','3'} else 0",
            "wildcard_action_flag": "1 if wildcard_action == 'yes' else 0",
            "wildcard_resource_flag": "1 if wildcard_resource == 'yes' else 0",
            "iam_strength": "max(privilege_level, wildcard_action_flag, wildcard_resource_flag)",
            "encryption_gap": "1 if encryption_missing == 'yes' else 0",
            "logging_gap": "1 if logging_missing == 'yes' else 0",
            "T": "max(direct_public, 0.5 * internet_path, iam_strength, encryption_gap, logging_gap)",
        })
        self.assertEqual(self.policy["interactions"], {
            "M_exposure": "direct_public * ((E + A + D) / 3)",
            "M_reachability": "0.5 * internet_path * ((E + A + D) / 3)",
            "M_privilege": "iam_strength * ((E + A) / 2)",
            "M_encryption": "encryption_gap * D",
            "M_logging": "logging_gap * ((E + A) / 2)",
            "M": "max(M_exposure, M_reachability, M_privilege, M_encryption, M_logging)",
        })
        self.assertEqual(self.policy["business_context"]["E"], "1 if environment == 'prod' else 0")
        self.assertEqual(self.policy["business_context"]["A"], "1 if asset_criticality == 'high' else 0")
        self.assertEqual(self.policy["business_context"]["D"], "1 if data_sensitivity == 'high' else 0")

    def test_score_range(self):
        cases = [
            synthetic_vector(severity_numeric=1),
            synthetic_vector(severity_numeric=4, internet_exposure="yes",
                             environment="prod", asset_criticality="high",
                             data_sensitivity="high"),
            synthetic_vector(reachability="internet", data_sensitivity="high"),
            synthetic_vector(privilege_impact="2", wildcard_resource="yes"),
        ]
        scores = [score_synthetic(row, self.policy) for row in cases]
        self.assertTrue(all(0.1125 <= score <= 1.0 for score in scores))
        self.assertAlmostEqual(scores[0], 0.1125)
        self.assertAlmostEqual(scores[1], 1.0)

    def test_same_vector_same_score_and_row_order(self):
        rows = [
            synthetic_vector(reachability="internet"),
            synthetic_vector(privilege_impact="3", environment="prod"),
            synthetic_vector(encryption_missing="yes", data_sensitivity="high"),
        ]
        first = [score_synthetic(row, self.policy) for row in rows]
        second = [score_synthetic(row, self.policy) for row in reversed(rows)]
        self.assertEqual(first, list(reversed(second)))
        self.assertEqual(first[0], score_synthetic(dict(rows[0]), self.policy))

    def test_unknown_and_not_applicable_are_distinct_states(self):
        for state in ("unknown", "not_applicable"):
            self.assertAlmostEqual(self.score(internet_exposure=state), 0.225)
        rule = self.policy["unknown_not_applicable_policy"]
        self.assertFalse(rule["unknown_equals_no"])
        self.assertFalse(rule["not_applicable_equals_no"])
        self.assertFalse(rule["unknown_equals_safe"])
        self.assertFalse(rule["not_applicable_equals_safe"])
        self.assertNotEqual(rule["unknown"], rule["not_applicable"])

    def test_public_overlap_uses_one_channel(self):
        one = self.score(internet_exposure="yes", reachability="internet",
                         environment="prod", asset_criticality="high",
                         data_sensitivity="high")
        both = self.score(internet_exposure="yes", public_access="yes",
                          reachability="internet", environment="prod",
                          asset_criticality="high", data_sensitivity="high")
        self.assertEqual(one, both)
        self.assertAlmostEqual(one, 0.225 + 0.30 + 0.25)

    def test_iam_overlap_uses_max(self):
        one = self.score(privilege_impact="3", environment="prod",
                         asset_criticality="high")
        all_three = self.score(privilege_impact="3", wildcard_action="yes",
                               wildcard_resource="yes", environment="prod",
                               asset_criticality="high")
        self.assertEqual(one, all_three)

    def test_business_context_alone_no_effect(self):
        base = self.score()
        high = self.score(environment="prod", asset_criticality="high",
                          data_sensitivity="high")
        self.assertEqual(base, high)
        self.assertEqual(base, self.score(severity_numeric=2))

    def test_relevant_interaction_changes_score(self):
        dev = self.score(encryption_missing="yes", data_sensitivity="low")
        sensitive = self.score(encryption_missing="yes", data_sensitivity="high")
        self.assertAlmostEqual(sensitive - dev, 0.25)
        self.assertGreater(
            self.score(logging_missing="yes", environment="prod"),
            self.score(logging_missing="yes", environment="dev"),
        )

    def test_reachability_without_public_is_half_channel(self):
        self.assertAlmostEqual(
            self.score(reachability="internet") - self.score(), 0.15
        )
        self.assertGreater(
            self.score(reachability="internet", environment="prod"),
            self.score(reachability="internet", environment="dev"),
        )

    def test_primary_and_sensitivity_scores(self):
        vector = synthetic_vector(severity_numeric=3, reachability="internet",
                                  environment="prod", asset_criticality="high",
                                  data_sensitivity="high")
        self.assertAlmostEqual(score_synthetic(vector, self.policy), 0.6125)
        self.assertAlmostEqual(
            score_synthetic(vector, self.policy, "sensitivity_a"), 0.625
        )
        self.assertAlmostEqual(
            score_synthetic(vector, self.policy, "sensitivity_b"), 0.6
        )
        self.assertEqual(self.policy["scores"]["primary"]["role"], "primary")
        self.assertTrue(all(
            self.policy["scores"][v]["role"] == "secondary_robustness_only"
            for v in ("sensitivity_a", "sensitivity_b")
        ))

    def test_missing_and_out_of_domain_inputs_fail(self):
        with self.assertRaises(ValueError):
            score_synthetic({"severity_numeric": 2}, self.policy)
        with self.assertRaises(ValueError):
            score_synthetic(synthetic_vector(environment="staging"), self.policy)
        with self.assertRaises(ValueError):
            score_synthetic(synthetic_vector(severity_numeric=0), self.policy)

    def test_no_forbidden_scoring_inputs(self):
        allowed = set(self.policy["allowed_scoring_inputs"])
        self.assertEqual(allowed, set(synthetic_vector()))
        self.assertTrue(allowed.isdisjoint({
            "finding_id", "check_id", "scenario_id", "family_id",
            "finding_display_order", "human_rank", "rationale", "confidence",
            "relevance_grade", "priority_target_norm", "severity_baseline_score",
            "ml_prediction", "fold",
        }))


if __name__ == "__main__":
    unittest.main()
