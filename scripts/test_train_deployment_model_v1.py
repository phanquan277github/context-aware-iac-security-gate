"""D-037B synthetic-only tests. Never fit the frozen 300-row benchmark."""

import inspect
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from scripts import train_deployment_model_v1 as trainer


def fake_row(**changes):
    row = {field: trainer.CATEGORIES[field][0] for field in trainer.CONTEXT_FIELDS}
    row.update({"check_id": "CKV_SYNTHETIC", "finding_id": "F1", "scenario_id": "S1", "family_id": "K1"})
    row.update(changes)
    return row


def fake_policy():
    return {
        "frozen_source_sha256": {
            str(trainer.BENCHMARK_PATH): "b" * 64,
            str(trainer.TARGET_PATH): "t" * 64,
            str(trainer.SEVERITY_PATH): "s" * 64,
        },
        "feature_schema": {"path": "synthetic-context-schema.yaml", "sha256": "f" * 64},
    }


class DeploymentPolicyTests(unittest.TestCase):
    def test_01_exact_identity(self):
        self.assertEqual(trainer.DEPLOYMENT_MODEL_ID, "rf_severity_context_deployment_v1")
        self.assertEqual(trainer.SCIENTIFIC_MODEL_ID, "rf_severity_context_v1")

    def test_02_predictor_order(self):
        self.assertEqual(trainer.PREDICTORS, (
            "environment", "asset_criticality", "data_sensitivity", "internet_exposure",
            "reachability", "privilege_impact", "resource_role", "public_access",
            "wildcard_action", "wildcard_resource", "encryption_missing",
            "logging_missing", "severity_numeric",
        ))

    def test_03_check_id_only_lookup_not_x(self):
        x = trainer.predictor_frame([fake_row()], {"CKV_SYNTHETIC": 2})
        self.assertEqual(list(x.columns), list(trainer.PREDICTORS))
        self.assertNotIn("check_id", x.columns)
        self.assertNotIn("finding_id", x.columns)
        self.assertEqual(x["severity_numeric"].tolist(), [2])

    def test_04_severity_lookup_no_fallback(self):
        with self.assertRaisesRegex(ValueError, "Unmapped"):
            trainer.predictor_frame([fake_row()], {})
        with self.assertRaisesRegex(ValueError, "Invalid severity"):
            trainer.predictor_frame([fake_row()], {"CKV_SYNTHETIC": 0})

    def test_05_fixed_categories(self):
        encoder = trainer.make_pipeline()["preprocessing"].transformers[0][1]
        self.assertEqual(encoder.categories, [trainer.CATEGORIES[f] for f in trainer.CONTEXT_FIELDS])
        self.assertIsNone(encoder.drop)
        self.assertEqual(encoder.handle_unknown, "error")
        self.assertFalse(encoder.sparse_output)
        self.assertEqual(trainer.make_pipeline()["preprocessing"].remainder, "drop")

    def test_06_unknown_not_applicable_no_distinct(self):
        rows = [fake_row(internet_exposure=v) for v in ("unknown", "not_applicable", "no")]
        x = trainer.predictor_frame(rows, {"CKV_SYNTHETIC": 2})
        p = trainer.make_pipeline()["preprocessing"]
        values = p.fit_transform(x)  # Tiny synthetic feature rows only.
        self.assertEqual(len({tuple(row) for row in values}), 3)

    def test_07_privilege_states_distinct(self):
        rows = [fake_row(privilege_impact=v) for v in ("0", "1", "2", "3", "unknown", "not_applicable")]
        x = trainer.predictor_frame(rows, {"CKV_SYNTHETIC": 2})
        values = trainer.make_pipeline()["preprocessing"].fit_transform(x)
        self.assertEqual(len({tuple(row) for row in values}), 6)

    def test_08_exact_rf_params(self):
        self.assertEqual(trainer.RF_PARAMS, {
            "n_estimators": 300, "criterion": "squared_error", "max_depth": 6,
            "min_samples_split": 10, "min_samples_leaf": 5, "max_features": 1.0,
            "bootstrap": True, "random_state": 20261006, "n_jobs": 1,
        })
        model = trainer.make_pipeline()["model"]
        for key, value in trainer.RF_PARAMS.items():
            self.assertEqual(model.get_params()[key], value)

    def test_09_exact_seed(self):
        self.assertEqual(trainer.RF_PARAMS["random_state"], 20261006)

    def test_10_exact_target(self):
        self.assertEqual(trainer.TARGET, "priority_target_norm")
        with self.assertRaisesRegex(ValueError, "exactly 300"):
            trainer.validate_population([fake_row()], [], {"CKV_SYNTHETIC": 2})

    def test_11_output_existence_guard(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "existing.joblib"
            path.write_bytes(b"unchanged")
            with self.assertRaises(FileExistsError):
                trainer.reject_existing_outputs((path,))
            self.assertEqual(path.read_bytes(), b"unchanged")

    def test_12_run_real_guard(self):
        with self.assertRaises(SystemExit) as caught:
            trainer.main([])
        self.assertEqual(caught.exception.code, 2)

    def test_13_no_scientific_metric_api(self):
        for name in ("scenario_metrics", "tie_aware_ndcg_at_k", "spearman_priority", "cross_val_predict"):
            self.assertFalse(hasattr(trainer, name))

    def test_14_no_baseline_evaluator_call(self):
        text = inspect.getsource(trainer)
        self.assertNotIn("evaluate_severity_baseline_v1", text)
        self.assertNotIn("evaluate_contextual_baseline_v1", text)

    def test_15_no_scientific_rf_evaluator_call(self):
        self.assertNotIn("evaluate_random_forest_v1", inspect.getsource(trainer))

    def test_16_metadata_scientific_authority(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        self.assertEqual(metadata["scientific_evaluation_source"], "D-030 OOF Random Forest result")
        self.assertIn("Accepted D-030 OOF artifacts", metadata["scientific_performance_authority"])

    def test_17_metadata_not_evaluated(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        self.assertIs(metadata["deployment_model_scientifically_evaluated"], False)

    def test_18_trusted_model_paths_fixed(self):
        self.assertEqual(str(trainer.MODEL_PATH), "results/prototype/model_v1/deployment_model_v1.joblib")
        self.assertEqual(str(trainer.METADATA_PATH), "results/prototype/model_v1/deployment_model_v1_metadata.json")
        self.assertEqual(str(trainer.CHECKSUM_PATH), "results/prototype/model_v1/deployment_model_v1.sha256")
        self.assertEqual(
            list(inspect.signature(trainer.load_trusted_deployment_model).parameters),
            ["expected_model_sha256", "expected_metadata_sha256"],
        )

    def test_19_hash_failure_before_unpickle(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            for name in trainer.OUTPUTS:
                path = base / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("corrupt", encoding="utf-8")
            with patch.object(trainer, "REPO", base), patch.object(trainer.joblib, "load") as load:
                with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                    trainer.load_trusted_deployment_model("0" * 64, "1" * 64)
                load.assert_not_called()

    def test_19b_self_consistent_tamper_rejected_without_trust_anchor(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            for name in trainer.OUTPUTS:
                path = base / name
                path.parent.mkdir(parents=True, exist_ok=True)
            (base / trainer.MODEL_PATH).write_bytes(b"synthetic altered model")
            (base / trainer.METADATA_PATH).write_text("{}", encoding="utf-8")
            record = "".join(
                f"{trainer.sha256(base / path)}  {path}\n"
                for path in (trainer.MODEL_PATH, trainer.METADATA_PATH)
            )
            (base / trainer.CHECKSUM_PATH).write_text(record, encoding="utf-8")
            with patch.object(trainer, "REPO", base), patch.object(trainer.joblib, "load") as load:
                with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                    trainer.load_trusted_deployment_model("0" * 64, "1" * 64)
                load.assert_not_called()

    def test_20_no_overwrite_real_guard_precedes_fit(self):
        with patch.object(trainer, "reject_existing_outputs", side_effect=FileExistsError("exists")) as guard:
            with patch.object(trainer, "make_pipeline") as pipeline:
                with self.assertRaises(FileExistsError):
                    trainer.execute_real()
                pipeline.assert_not_called()
            guard.assert_called_once()

    def test_21_tiny_synthetic_pipeline_fit(self):
        rows = [fake_row(environment="dev"), fake_row(environment="prod"), fake_row(asset_criticality="high")]
        x = trainer.predictor_frame(rows, {"CKV_SYNTHETIC": 2})
        pipeline = trainer.make_pipeline()
        pipeline.fit(x, [0.0, 0.5, 1.0])
        self.assertEqual(len(pipeline.predict(x)), 3)

    def test_22_policy_contract_when_present(self):
        path = trainer.REPO / trainer.POLICY_PATH
        if not path.exists():
            self.skipTest("Policy JSON not yet generated")
        policy = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(policy["deployment_training"]["predictors"], list(trainer.PREDICTORS))
        self.assertEqual(policy["deployment_training"]["category_domains"], trainer.CATEGORIES)
        self.assertFalse(policy["deployment_model"]["deployment_model_scientifically_evaluated"])

    def test_23_target_metadata_is_explicit_and_frozen(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        self.assertEqual(metadata["target"], {
            "name": "priority_target_norm",
            "role": "deployment_training_target",
            "source_path": "results/main_annotation/phase4_derived_targets_v1.csv",
            "source_sha256": "t" * 64,
            "derivation_freeze_id": "phase4-derived-targets-v1",
        })

    def test_24_preprocessing_metadata_matches_pipeline(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        spec = metadata["preprocessing"]
        pipeline = trainer.make_pipeline()
        transformer = pipeline["preprocessing"]
        encoder = transformer.transformers[0][1]
        self.assertEqual(spec["type"], type(transformer).__name__)
        self.assertEqual(spec["categorical_encoder"]["type"], type(encoder).__name__)
        self.assertEqual(spec["categorical_encoder"]["categories"], trainer.CATEGORIES)
        self.assertEqual(encoder.categories, [spec["categorical_encoder"]["categories"][field]
                                              for field in spec["categorical_predictors"]])
        self.assertIsNone(spec["categorical_encoder"]["drop"])
        self.assertEqual(spec["categorical_encoder"]["handle_unknown"], "error")
        self.assertIs(spec["categorical_encoder"]["sparse_output"], False)
        self.assertEqual(spec["remainder"], "drop")
        self.assertEqual(spec["numeric_predictors"], ["severity_numeric"])
        self.assertEqual(spec["severity_handling"], "passthrough")
        self.assertEqual(spec["categorical_predictors"], list(trainer.CONTEXT_FIELDS))
        self.assertEqual(spec["categorical_encoder"]["categories"]["privilege_impact"],
                         ["0", "1", "2", "3", "unknown", "not_applicable"])

    def test_25_policy_block_uses_active_path_and_hash(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        self.assertEqual(metadata["policy"], {
            "policy_id": trainer.POLICY_ID,
            "path": "results/main_benchmark/phase8_prototype_policy_v1.json",
            "sha256": trainer.sha256(trainer.REPO / trainer.POLICY_PATH),
        })
        self.assertEqual(metadata["policy"]["sha256"], metadata["policy_sha256"])

    def test_26_metadata_serializable_and_no_self_checksum(self):
        metadata = trainer.build_metadata(fake_policy(), "a" * 64, "2026-10-07T00:00:00+00:00")
        self.assertEqual(json.loads(json.dumps(metadata))["model_sha256"], "a" * 64)
        self.assertNotIn("metadata_sha256", metadata)
        self.assertNotIn("checksum_sha256", metadata)
        self.assertNotIn("checksum_path", metadata)
        self.assertIs(metadata["deployment_model_scientifically_evaluated"], False)


if __name__ == "__main__":
    unittest.main()
