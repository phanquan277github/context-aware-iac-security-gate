"""D-016 recording validation; completed labels exist only in synthetic tests."""

import copy
import csv
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_phase4_annotation_template as builder
import validate_phase4_annotation as validator


class Phase4AnnotationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.identities = builder.packet_identities()
        cls.empty = builder.build_rows()
        # Fictional identities only: never assign test labels to real findings.
        cls.synthetic_ids = []
        cls.completed = []
        for scenario in range(40):
            size = 7 if scenario < 20 else 8
            for index in range(size):
                identity = {"scenario_id": f"TEST-S{scenario:03}",
                            "finding_id": f"TEST-F{scenario:03}-{index:02}",
                            "finding_display_order": str(index + 1)}
                cls.synthetic_ids.append(identity)
                cls.completed.append({**identity, "human_rank": str(size - index),
                                      "rationale": "Synthetic validator fixture, not research annotation.",
                                      "confidence": "medium", "annotator_id": "TEST-REVIEWER",
                                      "annotation_timestamp": "2026-10-05T12:30:00Z",
                                      "rubric_version": builder.RUBRIC_VERSION})

    def check(self, rows, state="empty", header=builder.FIELDS, identities=None):
        if identities is None:
            identities = self.identities if state == "empty" else self.synthetic_ids
        return validator.validate_rows(header, rows, identities, state)

    def completed_mutation(self, field, value, message):
        rows = copy.deepcopy(self.completed)
        rows[0][field] = value
        errors, _ = self.check(rows, "completed")
        self.assertTrue(any(message in error for error in errors), errors)

    def test_empty_population_and_exact_join(self):
        errors, summary = self.check(self.empty)
        self.assertEqual(errors, [])
        self.assertEqual((summary["rows"], summary["scenarios"], summary["unique_findings"]), (300, 40, 300))
        self.assertEqual(summary["populated_human_fields"], 0)
        self.assertEqual([{k: r[k] for k in builder.IDENTITY_FIELDS} for r in self.empty], self.identities)

    def test_duplicate_finding_rejected(self):
        rows = copy.deepcopy(self.empty)
        rows[1] = rows[0].copy()
        self.assertTrue(self.check(rows)[0])

    def test_missing_finding_rejected(self):
        self.assertTrue(self.check(self.empty[:-1])[0])

    def test_extra_finding_rejected(self):
        extra = {**self.empty[0], "finding_id": "TEST-EXTRA"}
        self.assertTrue(self.check(self.empty + [extra])[0])

    def test_scenario_mismatch_rejected(self):
        rows = copy.deepcopy(self.empty)
        rows[0]["scenario_id"] = "TEST-WRONG-SCENARIO"
        self.assertTrue(self.check(rows)[0])

    def test_display_order_mismatch_rejected(self):
        rows = copy.deepcopy(self.empty)
        rows[0]["finding_display_order"] = "999"
        self.assertTrue(self.check(rows)[0])

    def test_rubric_version_mismatch_rejected(self):
        rows = copy.deepcopy(self.empty)
        rows[0]["rubric_version"] = "unapproved-v2"
        self.assertTrue(self.check(rows)[0])

    def test_empty_state_rejects_all_populated_human_fields(self):
        for field in builder.HUMAN_FIELDS:
            with self.subTest(field=field):
                rows = [{**r, **{f: "" for f in builder.HUMAN_FIELDS}} for r in self.completed]
                rows[0][field] = " "
                errors, _ = self.check(rows, identities=self.synthetic_ids)
                self.assertTrue(any(f"{field} must be empty" in e for e in errors))

    def test_valid_completed_ranks_independent_of_display_order(self):
        errors, summary = self.check(self.completed, "completed")
        self.assertEqual(errors, [])
        self.assertEqual(summary["scenarios"], 40)
        self.assertEqual(summary["populated_human_fields"], 1500)

    def test_duplicate_rank_and_final_ties_rejected(self):
        self.completed_mutation("human_rank", self.completed[1]["human_rank"], "ties forbidden")

    def test_missing_rank_rejected(self):
        self.completed_mutation("human_rank", "", "human_rank must be an integer")

    def test_rank_zero_rejected(self):
        self.completed_mutation("human_rank", "0", "final ranks")

    def test_rank_above_scenario_size_rejected(self):
        self.completed_mutation("human_rank", "8", "final ranks")

    def test_non_integer_ranks_rejected(self):
        for value in ("1.0", "1.5", "1e0", "first", "-1"):
            with self.subTest(value=value):
                self.completed_mutation("human_rank", value, "human_rank must be an integer")

    def test_blank_rationale_rejected(self):
        self.completed_mutation("rationale", " \t", "rationale must be non-empty")

    def test_invalid_confidence_rejected(self):
        self.completed_mutation("confidence", "certain", "confidence must be")

    def test_all_approved_confidence_values(self):
        for value in ("high", "medium", "low"):
            rows = copy.deepcopy(self.completed)
            rows[0]["confidence"] = value
            self.assertEqual(self.check(rows, "completed")[0], [])

    def test_blank_annotator_rejected(self):
        self.completed_mutation("annotator_id", " ", "annotator_id must be non-empty")

    def test_blank_timestamp_rejected(self):
        self.completed_mutation("annotation_timestamp", "", "annotation_timestamp must be")

    def test_invalid_timestamp_rejected(self):
        for value in ("2026-02-30T12:00:00Z", "2026-10-05", "not-a-date", "2026-10-05T25:00:00Z"):
            with self.subTest(value=value):
                self.completed_mutation("annotation_timestamp", value, "annotation_timestamp must be")

    def test_iso_timestamp_encodings(self):
        for value in ("2026-10-05T12:00:00Z", "2026-10-05T12:00:00+07:00", "2026-10-05 12:00:00", "2026-10-05T12:00:00.123"):
            self.assertTrue(validator.valid_timestamp(value), value)

    def test_completed_requires_every_finding(self):
        rows = copy.deepcopy(self.completed)
        for field in builder.HUMAN_FIELDS:
            rows[0][field] = ""
        self.assertTrue(self.check(rows, "completed")[0])

    def test_relevance_injection_rejected(self):
        self.assert_schema_rejects(("relevance_grade", "training_target"))

    def test_severity_injection_rejected(self):
        self.assert_schema_rejects(("severity", "mapped_severity", "severity_numeric"))

    def test_feature_and_evidence_injection_rejected(self):
        self.assert_schema_rejects(("internet_exposure", "reachability", "privilege_impact", "resource_role", "public_access",
                                    "wildcard_action", "wildcard_resource", "encryption_missing", "logging_missing", "feature_evidence"))

    def test_baseline_injection_rejected(self):
        self.assert_schema_rejects(("baseline_score", "baseline_rank"))

    def test_ml_injection_rejected(self):
        self.assert_schema_rejects(("prediction", "ml_score", "ml_probability"))

    def test_split_fold_metrics_injection_rejected(self):
        self.assert_schema_rejects(("split", "fold", "NDCG", "Spearman"))

    def assert_schema_rejects(self, columns):
        for column in columns:
            with self.subTest(column=column):
                rows = [{**r, column: "injected"} for r in self.empty]
                errors, _ = self.check(rows, header=(*builder.FIELDS, column))
                self.assertTrue(any("allowlist" in error for error in errors))

    def test_determinism_and_rebuilt_file_bytes(self):
        with tempfile.TemporaryDirectory() as folder:
            a, b = Path(folder) / "a.csv", Path(folder) / "b.csv"
            builder.write_template(a)
            builder.write_template(b)
            self.assertEqual(a.read_bytes(), b.read_bytes())
            self.assertEqual(a.read_bytes(), builder.csv_bytes(builder.build_rows()))
            self.assertEqual(validator.validate(a, "empty")[0], [])

    def test_validator_does_not_modify_recording(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "annotation.csv"
            data = builder.csv_bytes(self.empty)
            path.write_bytes(data)
            self.assertEqual(validator.validate(path, "empty")[0], [])
            self.assertEqual(path.read_bytes(), data)

    def test_builder_refuses_overwriting_existing_content(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "existing.csv"
            path.write_bytes(b"existing human work must be preserved\n")
            before = path.read_bytes()
            with self.assertRaisesRegex(ValueError, "Refusing to overwrite"):
                builder.write_template(path)
            self.assertEqual(path.read_bytes(), before)

    def test_builder_rejects_duplicate_packet_finding(self):
        rows = copy.deepcopy(self.identities)
        rows[1] = rows[0].copy()
        with patch.object(builder, "read_csv", return_value=(builder.IDENTITY_FIELDS, rows)):
            with self.assertRaisesRegex(ValueError, "duplicate finding_id"):
                builder.packet_identities()

    def test_builder_rejects_wrong_packet_population(self):
        with patch.object(builder, "read_csv", return_value=(builder.IDENTITY_FIELDS, self.identities[:-1])):
            with self.assertRaisesRegex(ValueError, "300 findings and 40 scenarios"):
                builder.packet_identities()

    def test_builder_rejects_changed_packet_checksum(self):
        with patch.object(builder, "PACKET_SHA256", "0" * 64):
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                builder.build_rows()

    def test_malformed_csv_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "malformed.csv"
            for data in ("finding_id,finding_id\na,b\n", ",".join(builder.FIELDS) + "\nwrong,width\n"):
                path.write_text(data)
                self.assertTrue(validator.validate(path, "empty")[0])


if __name__ == "__main__":
    unittest.main()
