"""Population, blindness, source integrity and determinism regressions for D-016."""

import copy
import csv
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_phase4_annotation_packet as builder
import validate_phase4_annotation_packet as validator


class Phase4AnnotationPacketTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.inputs = builder.load_inputs()
        cls.rows = builder.build_rows()
        cls.data = builder.csv_bytes(cls.rows)

    def check(self, rows, fields=builder.FIELDS):
        stream = io.StringIO(newline="")
        writer = csv.DictWriter(stream, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "packet.csv"
            before = stream.getvalue().encode("utf-8")
            path.write_bytes(before)
            with patch.object(builder, "load_inputs", return_value=self.inputs):
                errors, summary = validator.validate(path)
            self.assertEqual(path.read_bytes(), before, "validator must remain read-only")
        return errors, summary

    def mutation(self, field, value):
        rows = copy.deepcopy(self.rows)
        rows[0][field] = value
        errors, _ = self.check(rows)
        self.assertTrue(errors, f"mutation was accepted: {field}")
        return errors

    def injection(self, fields):
        for field in fields:
            with self.subTest(field=field):
                rows = copy.deepcopy(self.rows)
                for row in rows:
                    row[field] = "injected"
                errors, _ = self.check(rows, (*builder.FIELDS, field))
                self.assertTrue(any("allowlist" in error for error in errors))

    def test_expected_population_and_read_only_validator(self):
        errors, summary = self.check(self.rows)
        self.assertEqual(errors, [])
        self.assertEqual(summary["rows"], 300)
        self.assertEqual(summary["unique_findings"], 300)
        self.assertEqual(summary["scenarios"], 40)
        self.assertEqual(summary["selected_artifacts"], 40)

    def test_exact_finding_set_per_scenario(self):
        _, contexts, frozen, _ = self.inputs
        for artifact, context in contexts.items():
            expected = {r["finding_id"] for r in frozen if r["candidate_id"] == artifact}
            actual = {r["finding_id"] for r in self.rows if r["scenario_id"] == context["scenario_id"]}
            self.assertEqual(actual, expected)

    def test_context_mismatch_rejected(self):
        self.mutation("environment", "staging")

    def test_cross_scenario_finding_rejected(self):
        other = next(r for r in self.rows if r["scenario_id"] != self.rows[0]["scenario_id"])
        self.mutation("scenario_id", other["scenario_id"])

    def test_duplicate_finding_rejected(self):
        rows = copy.deepcopy(self.rows)
        rows[1] = rows[0].copy()
        self.assertTrue(self.check(rows)[0])

    def test_missing_finding_rejected(self):
        self.assertTrue(self.check(self.rows[:-1])[0])

    def test_extra_finding_rejected(self):
        extra = self.rows[0].copy()
        extra["finding_id"] = "unselected-finding"
        self.assertTrue(self.check(self.rows + [extra])[0])

    def test_severity_and_alias_injection_rejected(self):
        self.injection(("severity", "mapped_severity", "severity_numeric", "risk_level", "scanner_priority"))

    def test_feature_vector_injection_rejected(self):
        self.injection(("internet_exposure", "reachability", "privilege_impact", "resource_role", "public_access",
                        "wildcard_action", "wildcard_resource", "encryption_missing", "logging_missing",
                        "feature_evidence", "applicable_unknown_count"))

    def test_baseline_injection_rejected(self):
        self.injection(("baseline_score", "severity_baseline_rank", "contextual_baseline_score"))

    def test_ml_prediction_injection_rejected(self):
        self.injection(("prediction", "ml_probability", "ml_score", "feature_importance"))

    def test_relevance_and_rank_injection_rejected(self):
        self.injection(("relevance_grade", "human_rank", "training_target", "previous_rank", "confidence", "rationale"))

    def test_split_and_evaluation_injection_rejected(self):
        self.injection(("split", "fold", "NDCG", "spearman"))

    def test_generator_and_internal_identity_injection_rejected(self):
        self.injection(("generation_model", "model_mode", "artifact_id", "candidate_id", "source_task_id", "family_id"))

    def test_source_excerpt_mutation_rejected(self):
        self.mutation("terraform_excerpt", "fabricated Terraform")

    def test_source_line_mutation_rejected(self):
        self.mutation("line_start", "1")
        self.mutation("line_end", "999999")

    def test_source_ref_mutation_rejected(self):
        self.mutation("source_ref", "../candidate/main.tf")

    def test_additional_evidence_ref_mutation_rejected(self):
        self.mutation("additional_source_refs", "main.tf:L1-L999999")

    def test_check_id_and_resource_mutation_rejected(self):
        self.mutation("check_id", "CKV_FAKE_1")
        self.mutation("resource", "aws_vpc.other")

    def test_allowed_description_cannot_hide_priority_hint(self):
        self.mutation("check_name", self.rows[0]["check_name"] + "; severity=critical")

    def test_display_order_mutation_rejected(self):
        self.mutation("finding_display_order", "999")

    def test_physical_row_order_mutation_rejected(self):
        rows = self.rows.copy()
        rows[0], rows[1] = rows[1], rows[0]
        self.assertTrue(self.check(rows)[0])

    def test_packet_version_mutation_rejected(self):
        self.mutation("presentation_order_version", "severity-order-v1")
        self.mutation("packet_version", "unapproved-v2")

    def test_rebuild_byte_identity_and_priority_independence(self):
        self.assertEqual(self.data, builder.csv_bytes(builder.build_rows()))
        # Shuffle source rows and perturb forbidden inputs. Neither membership nor
        # presentation is allowed to depend on these values.
        inputs = copy.deepcopy(self.inputs)
        inputs[2].reverse()
        for row in inputs[2]:
            for field in ("severity", "reachability", "privilege_impact", "applicable_unknown_count"):
                row[field] = "changed-priority-input"
        for row in inputs[3].values():
            row["severity"] = "changed-priority-input"
        with patch.object(builder, "load_inputs", return_value=inputs):
            self.assertEqual(self.data, builder.csv_bytes(builder.build_rows()))

    def test_no_annotation_values_or_identity_generated(self):
        allowed = set(builder.FIELDS)
        for row in self.rows:
            self.assertEqual(set(row), allowed)
        self.assertFalse(allowed & {"human_rank", "relevance_grade", "rationale", "confidence", "candidate_id", "artifact_id"})
        for context in self.inputs[1].values():
            self.assertNotIn(context["artifact_id"].encode(), self.data)

    def test_builder_missing_raw_join_fails(self):
        inputs = copy.deepcopy(self.inputs)
        del inputs[3][inputs[2][0]["finding_id"]]
        with patch.object(builder, "load_inputs", return_value=inputs):
            with self.assertRaisesRegex(ValueError, "raw normalized finding missing"):
                builder.build_rows()

    def test_builder_duplicate_identity_fails(self):
        with self.assertRaisesRegex(ValueError, "duplicate"):
            builder.unique_index([{"finding_id": "same"}, {"finding_id": "same"}], "finding_id", "fixture")

    def test_builder_source_missing_fails(self):
        feature = self.inputs[2][0].copy()
        feature["source_path"] = "/tmp/nonexistent-d016-source.tf"
        with self.assertRaisesRegex(ValueError, "source does not resolve"):
            builder.source_for_finding(feature, feature["candidate_id"])


if __name__ == "__main__":
    unittest.main()
