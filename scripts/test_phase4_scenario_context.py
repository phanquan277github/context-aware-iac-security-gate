"""Regression checks for the approved D-015 controlled allocation."""

from collections import Counter, defaultdict
import csv
import hashlib
import io
from pathlib import Path
import tempfile
import unittest

import build_phase4_scenario_context as builder
import validate_phase4_scenario_context as validator


class Phase4ScenarioContextTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "assignment.csv"
        self.selected = builder.read_scope()
        self.rows = builder.build_rows(self.selected)
        self.path.write_bytes(builder.csv_bytes(self.rows))

    def rewrite(self, rows=None, fields=builder.FIELDS):
        stream = io.StringIO(newline="")
        writer = csv.DictWriter(stream, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(self.rows if rows is None else rows)
        self.path.write_bytes(stream.getvalue().encode("utf-8"))

    def errors(self):
        return validator.validate(self.path)[0]

    def test_profile_mapping_exactly_matches_d015(self):
        self.assertEqual({
            "CTX01": ("dev", "low", "low"),
            "CTX02": ("dev", "low", "high"),
            "CTX03": ("dev", "high", "low"),
            "CTX04": ("dev", "high", "high"),
            "CTX05": ("prod", "low", "low"),
            "CTX06": ("prod", "low", "high"),
            "CTX07": ("prod", "high", "low"),
            "CTX08": ("prod", "high", "high"),
        }, builder.PROFILES)

    def test_valid_balance_selected_only_and_finding_retention(self):
        self.assertEqual([], self.errors())
        self.assertEqual({p: 5 for p in builder.PROFILES},
                         dict(Counter(r["context_profile_id"] for r in self.rows)))
        self.assertEqual({r["artifact_id"] for r in self.selected},
                         {r["artifact_id"] for r in self.rows})
        self.assertEqual(300, sum(int(r["artifact_finding_count"]) for r in self.rows))

    def test_family_profile_diversity(self):
        groups = defaultdict(list)
        for row in self.rows:
            groups[row["family_id"]].append(row["context_profile_id"])
        self.assertEqual(10, len(groups))
        self.assertTrue(all(len(values) == len(set(values)) for values in groups.values()))

    def test_family_duplicate_rejected_even_when_global_balance_is_preserved(self):
        family_sizes = Counter(r["family_id"] for r in self.rows)
        first = next(r for r in self.rows if family_sizes[r["family_id"]] >= 2)
        second = next(r for r in self.rows if r["family_id"] == first["family_id"]
                      and r["artifact_id"] != first["artifact_id"])
        other = next(r for r in self.rows if r["family_id"] != first["family_id"]
                     and r["context_profile_id"] == first["context_profile_id"])
        second["context_profile_id"], other["context_profile_id"] = (
            other["context_profile_id"], second["context_profile_id"])
        self.rewrite()
        self.assertEqual({p: 5 for p in builder.PROFILES},
                         dict(Counter(r["context_profile_id"] for r in self.rows)))
        self.assertTrue(any("repeated context profile within family" in e
                            for e in self.errors()))

    def test_determinism_independent_of_manifest_row_order(self):
        self.assertEqual(builder.csv_bytes(self.rows),
                         builder.csv_bytes(builder.build_rows(list(reversed(self.selected)))))

    def test_validator_is_read_only(self):
        before = (self.path.read_bytes(), self.path.stat().st_mtime_ns)
        self.assertEqual([], self.errors())
        self.assertEqual(before, (self.path.read_bytes(), self.path.stat().st_mtime_ns))

    def test_duplicate_artifact_rejected(self):
        self.rows[1]["artifact_id"] = self.rows[0]["artifact_id"]
        self.rewrite()
        self.assertTrue(any("Duplicate artifact" in e for e in self.errors()))

    def test_missing_artifact_rejected(self):
        self.rewrite(self.rows[:-1])
        self.assertTrue(any("Selected artifact mismatch" in e for e in self.errors()))

    def test_unselected_artifact_rejected(self):
        import validate_phase4_tier3_scope as scope_validator
        _, _, scope = scope_validator.read_csv(builder.SCOPE)
        excluded = next(r for r in scope if r["selected"] == "False")
        self.rows[0]["artifact_id"] = excluded["artifact_id"]
        self.rewrite()
        self.assertTrue(any("Selected artifact mismatch" in e for e in self.errors()))

    def test_wrong_family_and_source_task_rejected(self):
        self.rows[0]["family_id"] = "fabricated-family"
        self.rows[0]["source_task_id"] = "fabricated-task"
        self.rewrite()
        errors = self.errors()
        self.assertTrue(any("family_id" in e for e in errors))
        self.assertTrue(any("source_task_id" in e for e in errors))

    def test_wrong_context_value_rejected(self):
        self.rows[0]["environment"] = "staging"
        self.rewrite()
        self.assertTrue(any("values do not match" in e for e in self.errors()))

    def test_wrong_scenario_id_rejected(self):
        self.rows[0]["scenario_id"] = "aws-tf-001"
        self.rewrite()
        self.assertTrue(any("Scenario IDs" in e for e in self.errors()))

    def test_wrong_manifest_hash_rejected(self):
        self.rows[0]["scope_manifest_sha256"] = "0" * 64
        self.rewrite()
        self.assertTrue(any("scope_manifest_sha256" in e for e in self.errors()))

    def test_forbidden_annotation_and_ml_columns_rejected(self):
        for row in self.rows:
            row["human_rank"] = ""
            row["ml_score"] = ""
        self.rewrite(fields=(*builder.FIELDS, "human_rank", "ml_score"))
        self.assertTrue(any("Forbidden label/prediction columns" in e
                            for e in self.errors()))

    def test_context_assignment_mutation_rejected(self):
        self.rows[0]["context_profile_id"] = "CTX08" if self.rows[0]["context_profile_id"] != "CTX08" else "CTX01"
        self.rewrite()
        self.assertTrue(any("context_profile_id" in e for e in self.errors()))

    def test_provenance_mutation_rejected(self):
        self.rows[0]["artifact_finding_id_set_sha256"] = "0" * 64
        self.rows[0]["allocation_seed"] = "another-seed"
        self.rewrite()
        errors = self.errors()
        self.assertTrue(any("artifact_finding_id_set_sha256" in e for e in errors))
        self.assertTrue(any("allocation_seed" in e for e in errors))

    def test_frozen_scope_and_feature_sha256(self):
        self.assertEqual(builder.SCOPE_SHA256,
                         hashlib.sha256(builder.SCOPE.read_bytes()).hexdigest())
        self.assertEqual(builder.FEATURES_SHA256,
                         hashlib.sha256((builder.ROOT / "results/main_context_features/features_v1.csv").read_bytes()).hexdigest())


if __name__ == "__main__":
    unittest.main()
