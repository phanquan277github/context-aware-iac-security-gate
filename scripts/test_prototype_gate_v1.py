"""Synthetic engineering checks only; never score with the accepted D-038 model."""

import json
import copy
import hashlib
import io
import os
import subprocess
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import Mock, patch

from scripts import run_prototype_gate_v1 as gate
from scripts.prototype_v1 import terraform_checkov as tools
from scripts.prototype_v1 import trust
from scripts.prototype_v1 import feature_adapter as adapter
from scripts.prototype_v1.feature_adapter import (
    FEATURES, FeatureExtractionError, SUPPORTED_RULES, _import_frozen_extractor,
    _root_inventory, extract_features_for_finding, load_applicability, load_severity,
)
from scripts.prototype_v1.normalization_identity import (
    CheckovParseError, ProvenanceError, artifact_id, assign_finding_ids,
    context_id, parse_failed_findings, relative_source_path, run_id,
)
from scripts.prototype_v1.ranking_gate_schema import rank_supported, validate_output
from scripts.prototype_v1.trust import ANCHORS, METADATA, MODEL, POLICY, REPO, ModelTrustError, _verify_bundle, load_accepted_model


CONTEXT = {"environment": "prod", "asset_criticality": "high", "data_sensitivity": "high"}
POLICY_DATA = json.loads((REPO / POLICY).read_text(encoding="utf-8"))
META = json.loads((REPO / METADATA).read_text(encoding="utf-8"))
TECHNICAL = {
    "internet_exposure": "yes", "reachability": "internet", "privilege_impact": "not_applicable",
    "resource_role": "network", "public_access": "yes", "wildcard_action": "not_applicable",
    "wildcard_resource": "not_applicable", "encryption_missing": "not_applicable",
    "logging_missing": "not_applicable",
}


def failed(check_id="CKV_AWS_260", resource="aws_security_group_rule.http", path="/main.tf"):
    return {"check_id": check_id, "check_name": "Synthetic rule", "resource": resource,
            "repo_file_path": path, "file_line_range": [1, 3],
            "check_result": {"result": "FAILED", "evaluated_keys": []}}


def scan_json(items):
    return json.dumps({"check_type": "terraform", "results": {
        "failed_checks": items, "passed_checks": [], "skipped_checks": [], "parsing_errors": []},
        "summary": {"passed": 0, "failed": len(items), "skipped": 0, "parsing_errors": 0,
                    "resource_count": len({x["resource"] for x in items}), "checkov_version": "3.3.17"}})


def scan_result(raw):
    return {"stdout": raw, "stderr": "", "returncode": 0, "command": ["checkov"]}


class MockModel:
    def __init__(self, values=(0.75,)):
        self.values = values
        self.seen = None

    def predict(self, frame):
        self.seen = frame.copy()
        return list(self.values)[:len(frame)]


class IdentityAndParserTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "main.tf").write_text('resource "aws_security_group_rule" "http" {\n type = "ingress"\n}\n')

    def test_artifact_context_run_ids_are_stable_across_relocation(self):
        a, files = artifact_id(self.root)
        other = self.root / "relocated"
        other.mkdir()
        shutil.copyfile(self.root / "main.tf", other / "main.tf")
        self.assertEqual((a, files), artifact_id(other))
        c = context_id(CONTEXT)
        self.assertEqual(c, context_id(dict(reversed(list(CONTEXT.items())))))
        self.assertEqual(run_id(a, c, "1", "3.3.17", "model", "hash", "policy"),
                         run_id(a, c, "1", "3.3.17", "model", "hash", "policy"))

    def test_multifile_manifest_and_symlink_traversal(self):
        sub = self.root / "module"
        sub.mkdir()
        (sub / "extra.tf").write_text("locals { x = 1 }\n")
        _, files = artifact_id(self.root)
        self.assertEqual(["main.tf", "module/extra.tf"], files)
        (sub / "outside.tf").symlink_to(self.root / "main.tf")
        with self.assertRaises(ProvenanceError):
            artifact_id(self.root)

    def test_object_list_and_row_order_invariance(self):
        items = [failed(), failed("CKV_OTHER", "aws_s3_bucket.logs")]
        a, version = parse_failed_findings(scan_json(items), self.root)
        b, _ = parse_failed_findings(json.dumps([json.loads(scan_json(list(reversed(items))))]), self.root)
        self.assertEqual("3.3.17", version)
        self.assertEqual({x["finding_id"] for x in a}, {x["finding_id"] for x in b})
        self.assertEqual(2, len(a))

    def test_duplicate_evidence_requires_provenance_error(self):
        with self.assertRaisesRegex(ProvenanceError, "Indistinguishable"):
            parse_failed_findings(scan_json([failed(), failed()]), self.root)

    def test_distinguishable_duplicate_occurrence_is_order_independent(self):
        a, b = failed(), failed()
        b["check_result"]["evaluated_keys"] = ["different"]
        one, _ = parse_failed_findings(scan_json([a, b]), self.root)
        two, _ = parse_failed_findings(scan_json([b, a]), self.root)
        self.assertEqual({x["finding_id"] for x in one}, {x["finding_id"] for x in two})
        self.assertEqual(2, len({x["finding_id"] for x in one}))

    def test_duplicate_occurrence_id_survives_root_relocation(self):
        items = [failed(), failed()]
        items[1]["check_result"]["evaluated_keys"] = ["different"]
        for item in items:
            item["file_abs_path"] = str(self.root / "main.tf")
        original, _ = parse_failed_findings(scan_json(items), self.root)
        with tempfile.TemporaryDirectory(prefix="d039-relocated-") as folder:
            relocated = Path(folder)
            shutil.copyfile(self.root / "main.tf", relocated / "main.tf")
            rewritten = json.loads(json.dumps(items))
            for item in rewritten:
                item["file_abs_path"] = str(relocated / "main.tf")
            moved, _ = parse_failed_findings(scan_json(rewritten), relocated)
        self.assertEqual({x["finding_id"] for x in original},
                         {x["finding_id"] for x in moved})

    def test_malformed_json_and_missing_critical_location(self):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings("{bad", self.root)
        item = failed()
        item.pop("file_line_range")
        with self.assertRaises(ProvenanceError):
            parse_failed_findings(scan_json([item]), self.root)
        doc = json.loads(scan_json([]))
        doc["results"]["parsing_errors"] = ["source failed"]
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(doc, self.root)

    def test_checkov_zero_resource_summary_only(self):
        summary = {"passed": 0, "failed": 0, "skipped": 0,
                   "parsing_errors": 0, "resource_count": 0,
                   "checkov_version": "3.3.17"}
        self.assertEqual(([], "3.3.17"), parse_failed_findings(summary, self.root))
        summary["failed"] = 1
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(summary, self.root)

    def test_path_mapping_and_escape(self):
        self.assertEqual("main.tf", relative_source_path("/main.tf", self.root))
        self.assertEqual("main.tf", relative_source_path(str(self.root / "main.tf"), self.root))
        with self.assertRaises(ProvenanceError):
            relative_source_path("../main.tf", self.root)
        with tempfile.TemporaryDirectory(prefix="d039-outside-") as outside:
            external = Path(outside) / "main.tf"
            external.write_text("locals { outside = true }\n")
            with self.assertRaises(ProvenanceError):
                relative_source_path(str(external), self.root)


class FeatureAndRankTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039-feature-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "main.tf").write_text('resource "aws_security_group_rule" "http" {\n type="ingress"\n}\n')

    def finding(self, check="CKV_AWS_260", resource="aws_security_group_rule.http"):
        return {"check_id": check, "resource": resource, "resource_type": resource.split(".")[0],
                "source_path": "main.tf", "line_start": 1, "line_end": 3,
                "evaluated_keys": []}

    def test_supported_scope_and_severity_lookup(self):
        severity, version = load_severity()
        self.assertEqual(SUPPORTED_RULES, set(severity))
        self.assertEqual(3, severity["CKV_AWS_260"])
        self.assertEqual("phase4-severity-mapping-v1", version)
        self.assertEqual(SUPPORTED_RULES, set(load_applicability()))

    def test_frozen_extractor_parity_and_domain_states(self):
        extractor, _ = _import_frozen_extractor()
        app = load_applicability()["CKV_AWS_260"]
        result, _ = extract_features_for_finding(self.finding(), self.root, app, META["category_domains"])
        direct, _ = extractor.extract_features(self.finding(), app, (self.root / "main.tf").read_text(), self.root / "main.tf")
        self.assertEqual(extractor.enforce_applicability(direct, app), result)
        self.assertEqual("yes", result["internet_exposure"])
        self.assertEqual("not_applicable", result["privilege_impact"])
        self.assertNotEqual("not_applicable", "unknown")
        self.assertNotEqual("unknown", "no")

    def test_root_inventory_includes_multiple_files(self):
        sub = self.root / "module"
        sub.mkdir()
        extra = sub / "second.tf"
        extra.write_text("locals { other = true }\n")
        root_names = {Path(x["path"]).relative_to(self.root).as_posix()
                      for x in _root_inventory(self.root, self.root / "main.tf")}
        nested_names = {Path(x["path"]).relative_to(self.root).as_posix()
                        for x in _root_inventory(self.root, extra)}
        self.assertEqual({"main.tf"}, root_names)
        self.assertEqual({"module/second.tf"}, nested_names)

    def test_iam_statement_selection_parity(self):
        source = ('resource "aws_iam_policy" "p" {\n policy = jsonencode({\n Statement = [\n'
                  ' { Effect = "Allow"\n Action = "s3:GetObject"\n Resource = "arn:aws:s3:::x"\n },\n'
                  ' { Effect = "Allow"\n Action = "iam:PassRole"\n Resource = "*"\n }\n ]\n })\n}\n')
        (self.root / "main.tf").write_text(source)
        f = self.finding("CKV_AWS_355", "aws_iam_policy.p")
        f["line_end"] = len(source.splitlines())
        f["evaluated_keys"] = ["policy/Statement/[1]/Action"]
        app = load_applicability()["CKV_AWS_355"]
        extractor, _ = _import_frozen_extractor()
        direct, _ = extractor.extract_features(f, app, source, self.root / "main.tf")
        direct = extractor.enforce_applicability(direct, app)
        actual, _ = extract_features_for_finding(f, self.root, app, META["category_domains"])
        self.assertEqual(direct, actual)
        self.assertEqual("yes", actual["wildcard_resource"])

    def test_ckv_130_route_step_parity(self):
        source = 'resource "aws_subnet" "public" {\n map_public_ip_on_launch = true\n}\n'
        (self.root / "main.tf").write_text(source)
        f = self.finding("CKV_AWS_130", "aws_subnet.public")
        app = load_applicability()["CKV_AWS_130"]
        extractor, _ = _import_frozen_extractor()
        direct, _ = extractor.extract_features(f, app, source, self.root / "main.tf")
        with patch.object(extractor, "subnet_internet_route", return_value=(True, {}, [])) as route:
            actual, _ = extract_features_for_finding(f, self.root, app, META["category_domains"])
        self.assertTrue(route.called)
        self.assertEqual("internet", actual["reachability"])
        self.assertEqual("unknown", direct["reachability"])

    def test_extraction_failure_is_not_unknown(self):
        f = self.finding()
        f["source_path"] = "missing.tf"
        with self.assertRaises(FeatureExtractionError):
            extract_features_for_finding(f, self.root, load_applicability()["CKV_AWS_260"], META["category_domains"])

    def test_exact_predictor_order_and_no_leakage(self):
        expected = list(CONTEXT) + list(FEATURES) + ["severity_numeric"]
        self.assertEqual(expected, META["predictors"])
        model = MockModel()
        entry = gate._supported({"finding_id": "f", "check_id": "CKV_AWS_260", "check_name": "x",
                                 "resource": "r", "resource_type": "aws_security_group_rule",
                                 "source_path": "main.tf", "line_start": 1, "line_end": 3},
                                {**CONTEXT, **TECHNICAL}, 3, "v1")
        gate._score(model, [entry], META["predictors"], META["category_domains"])
        self.assertEqual(expected, list(model.seen.columns))
        self.assertTrue({"check_id", "finding_id", "priority_target_norm", "human_rank"}.isdisjoint(model.seen.columns))

    def test_nonfinite_prediction_rejected(self):
        entry = gate._supported({"finding_id": "f", "check_id": "CKV_AWS_260", "check_name": "x",
                                 "resource": "r", "resource_type": "aws_security_group_rule",
                                 "source_path": "main.tf", "line_start": 1, "line_end": 3},
                                {**CONTEXT, **TECHNICAL}, 3, "v1")
        with self.assertRaisesRegex(ValueError, "Nonfinite"):
            gate._score(MockModel([float("nan")]), [entry], META["predictors"], META["category_domains"])

    def test_tie_aware_expected_rank(self):
        rows = [{"finding_id": str(i), "priority_score": s} for i, s in enumerate((0.9, 0.8, 0.8, 0.8, 0.4))]
        ranked = rank_supported(rows)
        self.assertEqual([1, 3, 3, 3, 5], [x["priority_rank_expected"] for x in ranked])
        self.assertEqual([1, 3, 3, 3, 1], [x["priority_tie_group_size"] for x in ranked])


class PipelineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039-pipeline-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "main.tf").write_text('resource "aws_security_group_rule" "http" {\n type="ingress"\n}\n')
        self.model = MockModel([0.8, 0.8])
        self.patchers = [
            patch.object(gate.tools, "terraform_version", return_value="1.16.2"),
            patch.object(gate.tools, "checkov_version", return_value="3.3.17"),
            patch.object(gate.tools, "isolated_copy", return_value=(Mock(cleanup=Mock()), self.root)),
            patch.object(gate.tools, "validate_terraform", return_value={"terraform_init": "success", "terraform_validate": "success"}),
            patch.object(gate, "load_accepted_model", return_value=(self.model, META, POLICY_DATA)),
            patch.object(gate, "extract_features_for_finding", return_value=(TECHNICAL, {})),
        ]
        for patcher in self.patchers:
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_pass_review_unsupported_and_unscorable(self):
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([]))):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(("PASS", 0), (doc["gate_status"], code))
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([failed("CKV_OTHER")]))):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(("REVIEW", 10), (doc["gate_status"], code))
        self.assertEqual("UNSUPPORTED_RULE", doc["unsupported_findings"][0]["unsupported_reason"])
        self.assertIsNone(doc["unsupported_findings"][0]["priority_score"])
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([failed()]))), \
             patch.object(gate, "extract_features_for_finding", side_effect=FeatureExtractionError("source absent")):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(("REVIEW", 10), (doc["gate_status"], code))
        self.assertEqual("UNSCORABLE_FEATURE_EXTRACTION", doc["unsupported_findings"][0]["unsupported_reason"])

    def test_supported_score_schema_and_no_research_labels(self):
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([failed()]))):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(10, code)
        self.assertEqual(1, doc["counts"]["supported_findings"])
        self.assertEqual(0.8, doc["ranked_supported_findings"][0]["priority_score"])
        self.assertEqual("CTX08", doc["business_context"]["context_profile_id"])
        self.assertEqual(13, len(self.model.seen.columns))
        validate_output(doc, POLICY_DATA)
        self.assertNotIn("priority_target_norm", json.dumps(doc))

    def test_scanner_and_json_failures_error(self):
        with patch.object(gate.tools, "scan_checkov", side_effect=tools.ToolError("CHECKOV_EXECUTION_ERROR", "scanner failed")):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(("ERROR", 20, "CHECKOV_EXECUTION_ERROR"),
                         (doc["gate_status"], code, doc["errors"][0]["code"]))
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result("{bad")):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual("CHECKOV_JSON_PARSE_ERROR", doc["errors"][0]["code"])

    def test_terraform_init_and_validate_errors(self):
        for code in ("TERRAFORM_INIT_ERROR", "TERRAFORM_VALIDATE_ERROR"):
            with self.subTest(code=code), patch.object(gate.tools, "validate_terraform", side_effect=tools.ToolError(code, "failed")):
                doc, exit_code = gate.run_pipeline(self.root, CONTEXT)
                self.assertEqual(("ERROR", 20, code), (doc["gate_status"], exit_code, doc["errors"][0]["code"]))

    def test_trust_failure_error(self):
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([]))), \
             patch.object(gate, "load_accepted_model", side_effect=ModelTrustError("bad hash")):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(("ERROR", 20, "MODEL_TRUST_ERROR"),
                         (doc["gate_status"], code, doc["errors"][0]["code"]))

    def test_no_overwrite_precedes_tools_and_race(self):
        output = self.root / "result.json"
        output.write_text("sentinel")
        with patch.object(gate, "run_pipeline") as run:
            self.assertEqual(20, gate.main(["--terraform", str(self.root), "--environment", "prod",
                                            "--asset-criticality", "high", "--data-sensitivity", "high",
                                            "--output", str(output)]))
            run.assert_not_called()
        with self.assertRaises(FileExistsError):
            gate.write_exclusive(output, {"gate_status": "PASS"})
        self.assertEqual("sentinel", output.read_text())
        redirected = self.root / "redirected"
        redirected.symlink_to(self.root, target_is_directory=True)
        with self.assertRaises(ValueError):
            gate._output_path(redirected / "new.json")

    def test_invalid_context_exit_20(self):
        output = self.root / "result.json"
        self.assertEqual(20, gate.main(["--terraform", str(self.root), "--environment", "unknown",
                                        "--asset-criticality", "high", "--data-sensitivity", "high",
                                        "--output", str(output)]))
        error = json.loads(output.read_text())
        self.assertEqual(("ERROR", "INVALID_CONTEXT"), (error["gate_status"], error["errors"][0]["code"]))
        self.assertIsNone(error["run_id"])

    def test_mocked_cli_end_to_end_writes_review_json(self):
        output = self.root / "result.json"
        with patch.object(gate.tools, "scan_checkov", return_value=scan_result(scan_json([failed()]))):
            exit_code = gate.main(["--terraform", str(self.root), "--environment", "prod",
                                   "--asset-criticality", "high", "--data-sensitivity", "high",
                                   "--output", str(output)])
        saved = json.loads(output.read_text(encoding="utf-8"))
        self.assertEqual((10, "REVIEW"), (exit_code, saved["gate_status"]))
        self.assertEqual(1, saved["counts"]["failed_findings_total"])
        self.assertEqual(1, saved["ranked_supported_findings"][0]["priority_tie_group_size"])
        validate_output(saved, POLICY_DATA)


class TrustAndBoundaryTests(unittest.TestCase):
    def test_trusted_loader_structural_load_without_prediction(self):
        from sklearn.ensemble import RandomForestRegressor
        with patch.object(RandomForestRegressor, "predict", side_effect=AssertionError("prediction forbidden")):
            pipeline, metadata, _ = load_accepted_model()
        self.assertEqual(13, len(pipeline.feature_names_in_))
        self.assertFalse(metadata["deployment_model_scientifically_evaluated"])

    def test_accepted_bundle_and_model_tamper_rejected(self):
        _verify_bundle(REPO, ANCHORS)
        with tempfile.TemporaryDirectory(prefix="d039-trust-") as folder:
            root = Path(folder)
            for rel in ANCHORS:
                target = root / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(REPO / rel, target)
            (root / MODEL).write_bytes((root / MODEL).read_bytes() + b"tamper")
            with patch("scripts.train_deployment_model_v1.joblib.load") as deserialize:
                with self.assertRaises(ModelTrustError):
                    _verify_bundle(root, ANCHORS)
                deserialize.assert_not_called()

    def test_metadata_policy_checksum_and_symlink_tamper(self):
        with tempfile.TemporaryDirectory(prefix="d039-trust-") as folder:
            root = Path(folder)
            for rel in ANCHORS:
                target = root / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(REPO / rel, target)
            for rel in (METADATA, POLICY, next(x for x in ANCHORS if x.name == "deployment_model_v1.sha256")):
                with self.subTest(rel=rel):
                    original = (root / rel).read_bytes()
                    (root / rel).write_bytes(original + b"x")
                    with self.assertRaises(ModelTrustError):
                        _verify_bundle(root, ANCHORS)
                    (root / rel).write_bytes(original)
            (root / MODEL).unlink()
            (root / MODEL).symlink_to(REPO / MODEL)
            with self.assertRaises(ModelTrustError):
                _verify_bundle(root, ANCHORS)

    def test_no_fit_or_scientific_evaluator_in_prototype_sources(self):
        paths = [REPO / "scripts/run_prototype_gate_v1.py", *(REPO / "scripts/prototype_v1").glob("*.py")]
        source = "\n".join(path.read_text() for path in paths)
        for forbidden in (".fit(", "fit_transform(", "RandomForestRegressor(",
                          "evaluate_random_forest_v1", "evaluate_severity_baseline_v1",
                          "compare_phase4_methods_v1", "permutation_test(", "ndcg_score("):
            self.assertNotIn(forbidden, source)


class DisposableToolIntegrationTests(unittest.TestCase):
    """Only disposable /tmp Terraform; no accepted model or demo is loaded."""

    @unittest.skipUnless(shutil.which("terraform") and (REPO / ".venv/bin/checkov").is_file(),
                         "Terraform and Checkov executables required")
    def test_providerless_terraform_and_zero_resource_checkov(self):
        with tempfile.TemporaryDirectory(prefix="d039-integration-") as folder:
            root = Path(folder) / "input"
            root.mkdir()
            (root / "main.tf").write_text('terraform {\n required_version = ">= 1.0"\n}\nlocals { x = true }\n')
            tmp, working = tools.isolated_copy(root)
            try:
                self.assertEqual("success", tools.validate_terraform(working)["terraform_validate"]["status"])
                findings, version = parse_failed_findings(tools.scan_checkov(working, REPO)["stdout"], working)
                self.assertEqual([], findings)
                self.assertEqual("3.3.17", version)
                self.assertFalse((root / ".terraform").exists())
            finally:
                tmp.cleanup()

    @unittest.skipUnless((REPO / ".venv/bin/checkov").is_file(), "Checkov executable required")
    def test_real_checkov_json_on_synthetic_s3_without_model(self):
        with tempfile.TemporaryDirectory(prefix="d039-integration-") as folder:
            root = Path(folder)
            (root / "main.tf").write_text('resource "aws_s3_bucket" "synthetic" {\n bucket = "d039-synthetic-example"\n}\n')
            findings, version = parse_failed_findings(tools.scan_checkov(root, REPO)["stdout"], root)
            self.assertEqual("3.3.17", version)
            self.assertGreater(len(findings), 1)
            self.assertEqual(len(findings), len({x["finding_id"] for x in findings}))
            self.assertTrue(all(x["source_path"] == "main.tf" for x in findings))
            supported = [x for x in findings if x["check_id"] in SUPPORTED_RULES]
            self.assertGreaterEqual(len(supported), 2)
            observed = {}
            for finding in supported:
                features, _ = extract_features_for_finding(
                    finding, root, load_applicability()[finding["check_id"]], META["category_domains"])
                self.assertEqual(set(FEATURES), set(features))
                observed[finding["check_id"]] = features
            self.assertEqual("unknown", observed["CKV2_AWS_6"]["public_access"])
            self.assertEqual("yes", observed["CKV_AWS_145"]["encryption_missing"])


    @unittest.skipUnless(shutil.which("terraform") and (REPO / ".venv/bin/checkov").is_file(), "Terraform and Checkov required")
    def test_actual_tools_complete_pass_json_pair_with_mock_model(self):
        with tempfile.TemporaryDirectory(prefix="d039b-complete-") as folder:
            base = Path(folder); root = base / "input"; root.mkdir()
            (root / "main.tf").write_text('terraform {\n required_version=">= 1.0"\n}\nlocals { x=true }\n')
            output = base / "result.json"; model = MockModel()
            with patch.object(gate, "load_accepted_model", return_value=(model, META, POLICY_DATA)):
                code = gate.main(["--terraform", str(root), "--environment", "prod", "--asset-criticality", "high", "--data-sensitivity", "high", "--output", str(output)])
            self.assertEqual(0, code); gate.verify_output_package(output)
            document = json.loads(output.read_text()); validate_output(document, POLICY_DATA)
            self.assertEqual("PASS", document["gate_status"]); self.assertIsNone(model.seen)
            self.assertFalse((root / ".terraform").exists())



class StrictScannerRegressionTests(unittest.TestCase):
    setUp = IdentityAndParserTests.setUp

    def reject(self, raw):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(raw, self.root)

    def test_four_false_pass_reproductions(self):
        for key in ("passed", "skipped"):
            doc = {"passed": 0, "failed": 0, "skipped": 0, "parsing_errors": 0,
                   "resource_count": 0, "checkov_version": "3.3.17"}
            doc[key] = 5
            self.reject(doc)
        for key, value in (("failed", 1.0), ("parsing_errors", 1)):
            doc = json.loads(scan_json([]))
            doc["summary"][key] = value
            self.reject(doc)

    def test_strict_count_types_and_missing_fields(self):
        for field in ("passed", "failed", "skipped", "parsing_errors", "resource_count"):
            for value in (-1, True, False, "0", 0.0, None):
                with self.subTest(field=field, value=value):
                    doc = json.loads(scan_json([])); doc["summary"][field] = value
                    self.reject(doc)
            doc = json.loads(scan_json([])); del doc["summary"][field]
            self.reject(doc)

    def test_all_list_summary_mismatches(self):
        for key in ("passed", "failed", "skipped", "parsing_errors"):
            doc = json.loads(scan_json([])); doc["summary"][key] = 1
            self.reject(doc)
        doc = json.loads(scan_json([])); doc["results"]["parsing_errors"] = ["bad"]
        doc["summary"]["parsing_errors"] = 1
        self.reject(doc)

    def test_valid_failed_and_passed_scan_not_resource_equals_check_count(self):
        doc = json.loads(scan_json([failed(), failed("CKV_OTHER")]))
        doc["summary"]["resource_count"] = 1
        self.assertEqual(2, len(parse_failed_findings(doc, self.root)[0]))
        doc = json.loads(scan_json([]))
        # Use complete Checkov occurrence evidence rather than a status-only fixture.
        passed = failed(); passed["check_result"]["result"] = "PASSED"
        doc["results"]["passed_checks"] = [passed]
        doc["summary"].update(passed=1, resource_count=1)
        self.assertEqual([], parse_failed_findings(doc, self.root)[0])

    def test_summary_empty_scan_and_duplicate_json_keys(self):
        summary = json.loads(scan_json([]))["summary"]
        self.assertEqual([], parse_failed_findings(summary, self.root)[0])
        self.reject('{"passed":0,"passed":5}')
        self.reject('{"summary":NaN}')


class LoaderSnapshotRegressionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039b-trust-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        sources = {Path(k) for k in POLICY_DATA["frozen_source_sha256"]} | set(ANCHORS)
        for rel in sources:
            dst = self.root / rel; dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(REPO / rel, dst)

    def test_late_model_swap_uses_verified_bytes_not_path(self):
        import joblib
        from sklearn.ensemble import RandomForestRegressor
        original = joblib.load
        verified = trust._verified_snapshots
        def swapped(root, anchors):
            snapshots = verified(root, anchors)
            (root / MODEL).write_bytes(b"UNCHECKED MODEL BYTES")
            return snapshots
        observed = []
        def deserialize(stream):
            self.assertIsInstance(stream, io.BytesIO)
            observed.append(hashlib.sha256(stream.getvalue()).hexdigest())
            return original(stream)
        with patch.object(trust, "REPO", self.root), patch.object(trust, "_verified_snapshots", side_effect=swapped), \
             patch("joblib.load", side_effect=deserialize), \
             patch.object(RandomForestRegressor, "predict", side_effect=AssertionError("forbidden")), \
             patch.object(RandomForestRegressor, "fit", side_effect=AssertionError("forbidden")), \
             patch.object(RandomForestRegressor, "score", side_effect=AssertionError("forbidden")):
            pipeline, _, _ = trust.load_accepted_model()
        self.assertEqual([ANCHORS[MODEL]], observed)
        self.assertEqual(13, len(pipeline.feature_names_in_))

    def test_public_loader_rejects_every_anchor_before_deserialization(self):
        for rel in ANCHORS:
            with self.subTest(rel=rel):
                path = self.root / rel; original = path.read_bytes(); path.write_bytes(original + b"x")
                try:
                    with patch.object(trust, "REPO", self.root), patch("joblib.load") as deserialize:
                        with self.assertRaises(ModelTrustError): trust.load_accepted_model()
                        deserialize.assert_not_called()
                finally: path.write_bytes(original)

    def test_public_loader_symlink_and_parent_substitution(self):
        path = self.root / MODEL; path.unlink(); path.symlink_to(REPO / MODEL)
        with patch.object(trust, "REPO", self.root), patch("joblib.load") as deserialize:
            with self.assertRaises(ModelTrustError): trust.load_accepted_model()
            deserialize.assert_not_called()
        path.unlink(); shutil.copyfile(REPO / MODEL, path)
        directory = path.parent; directory.rename(directory.with_name("original"))
        directory.symlink_to(directory.with_name("original"), target_is_directory=True)
        with patch.object(trust, "REPO", self.root), patch("joblib.load") as deserialize:
            with self.assertRaises(ModelTrustError): trust.load_accepted_model()
            deserialize.assert_not_called()

    def test_upstream_tamper_rejected_before_deserialization(self):
        rel = next(iter(POLICY_DATA["frozen_source_sha256"]))
        (self.root / rel).write_bytes(b"tamper")
        with patch.object(trust, "REPO", self.root), patch("joblib.load") as deserialize:
            with self.assertRaises(ModelTrustError): trust.load_accepted_model()
            deserialize.assert_not_called()


class OperationalStateRegressionTests(unittest.TestCase):
    setUp = PipelineTests.setUp

    def document(self, items=None):
        with patch.object(tools, "scan_checkov", return_value=scan_result(scan_json([] if items is None else items))):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertIn(code, (0, 10), doc)
        return doc

    def assert_bad(self, doc):
        with self.assertRaises((ValueError, KeyError, TypeError)):
            validate_output(doc, POLICY_DATA)

    def test_false_pass_scanner_inputs_map_to_error_20(self):
        cases = []
        for key, value in (("passed", 5), ("skipped", 5)):
            data = json.loads(scan_json([]))["summary"]; data[key] = value; cases.append(data)
        for key, value in (("failed", 1.0), ("parsing_errors", 1)):
            data = json.loads(scan_json([])); data["summary"][key] = value; cases.append(data)
        for data in cases:
            with patch.object(tools, "scan_checkov", return_value=scan_result(json.dumps(data))):
                doc, code = gate.run_pipeline(self.root, CONTEXT)
            self.assertEqual(("ERROR", 20, "CHECKOV_JSON_PARSE_ERROR"),
                             (doc["gate_status"], code, doc["errors"][0]["code"]))
            validate_output(doc, POLICY_DATA)

    def test_gate_exit_and_incomplete_stages_rejected(self):
        base = self.document()
        for code in (20, True, 0.0):
            doc = copy.deepcopy(base); doc["exit_code"] = code; self.assert_bad(doc)
        doc = copy.deepcopy(base); doc["execution_status"] = dict.fromkeys(doc["execution_status"], "not_run"); self.assert_bad(doc)
        doc = copy.deepcopy(base); doc["execution_status"]["terraform_init"] = "error"; self.assert_bad(doc)
        doc = copy.deepcopy(base); doc["errors"] = [{"code": "x"}]; self.assert_bad(doc)
        doc = copy.deepcopy(base); doc["model_provenance"]["trust_status"] = "not_verified"; self.assert_bad(doc)

    def test_counts_and_unsupported_reasons_rejected(self):
        base = self.document([failed("CKV_OTHER")])
        for change in ("reason", "zero", "negative", "boolean", "numeric_score"):
            doc = copy.deepcopy(base)
            if change == "reason": doc["unsupported_findings"][0]["unsupported_reason"] = "invented"
            elif change == "zero": doc["counts"] = dict.fromkeys(doc["counts"], 0)
            elif change == "negative": doc["counts"]["failed_findings_total"] = -1
            elif change == "boolean": doc["counts"]["unsupported_findings"] = True
            else: doc["unsupported_findings"][0]["priority_score"] = 0.5
            self.assert_bad(doc)

    def test_supported_score_domain_rank_and_provenance_rejected(self):
        base = self.document([failed()])
        for change in ("null", "nan", "domain", "rank", "tie", "provenance", "labels", "stage_exit"):
            doc = copy.deepcopy(base); row = doc["ranked_supported_findings"][0]
            if change == "null": row["priority_score"] = None
            elif change == "nan": row["priority_score"] = float("nan")
            elif change == "domain": row["context_features"]["public_access"] = "invented"
            elif change == "rank": row["priority_rank_expected"] = 9
            elif change == "tie": row["priority_tie_group_size"] = 2
            elif change == "provenance": doc["run_id"] = None
            elif change == "labels": row["human_rank"] = 1
            else: doc["execution_status"]["checkov_scan"]["returncode"] = 1
            self.assert_bad(doc)

    def test_error_needs_error_evidence_and_all_finding_categories_reconcile(self):
        doc = self.document(); doc["gate_status"] = "ERROR"; doc["exit_code"] = 20; self.assert_bad(doc)
        items = [failed(), failed("CKV_OTHER"), failed("CKV_AWS_382", "aws_security_group_rule.other")]
        def extract(finding, *args):
            if finding["check_id"] == "CKV_AWS_382": raise FeatureExtractionError("evidence absent")
            return TECHNICAL, {}
        with patch.object(tools, "scan_checkov", return_value=scan_result(scan_json(items))), \
             patch.object(gate, "extract_features_for_finding", side_effect=extract):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(10, code)
        self.assertEqual({"failed_findings_total": 3, "supported_findings": 1, "unsupported_findings": 1, "unscorable_findings": 1}, doc["counts"])
        validate_output(doc, POLICY_DATA)

    def test_checksum_exact_bytes_and_error_json(self):
        for name, document in (("review.json", self.document([failed()])), ("error.json", gate._base_document(self.root, {}))):
            if document["gate_status"] == "ERROR": document["errors"].append({"code": "INVALID_CONTEXT", "message": "bad"})
            path = self.root / name; gate.write_exclusive(path, document)
            gate.verify_output_package(path)
            record = gate.checksum_path(path).read_text()
            self.assertEqual(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {name}\n", record)
            result = subprocess.run(["sha256sum", "-c", gate.checksum_path(path).name], cwd=self.root, capture_output=True)
            self.assertEqual(0, result.returncode, result.stderr)
            path.write_bytes(path.read_bytes() + b" ")
            with self.assertRaises(ValueError): gate.verify_output_package(path)

    def test_existing_checksum_rejected_before_pipeline(self):
        path = self.root / "result.json"; gate.checksum_path(path).write_text("sentinel")
        with patch.object(gate, "run_pipeline") as pipeline:
            code = gate.main(["--terraform", str(self.root), "--environment", "prod", "--asset-criticality", "high", "--data-sensitivity", "high", "--output", str(path)])
            self.assertEqual(20, code); pipeline.assert_not_called()
        self.assertEqual("sentinel", gate.checksum_path(path).read_text()); self.assertFalse(path.exists())

    def test_checksum_race_and_partial_package(self):
        path = self.root / "partial.json"; writer = gate._write_bytes_at
        def racing(fd, name, content):
            if name.endswith(".sha256"):
                gate.checksum_path(path).write_text("concurrent sentinel")
            return writer(fd, name, content)
        with patch.object(gate, "_write_bytes_at", side_effect=racing):
            with self.assertRaises(gate.OutputPackageError): gate.write_exclusive(path, self.document())
        self.assertTrue(path.exists()); self.assertEqual("concurrent sentinel", gate.checksum_path(path).read_text())
        with self.assertRaises(ValueError): gate.verify_output_package(path)
        with self.assertRaises(FileExistsError): gate.write_exclusive(path, self.document())

    def test_checksum_write_failure_returns_20_without_cleanup_or_retry(self):
        path = self.root / "partial.json"; writer = gate._write_bytes_at
        def failure(fd, name, content):
            if name.endswith(".sha256"): raise PermissionError("synthetic disk failure")
            return writer(fd, name, content)
        with patch.object(gate, "run_pipeline", return_value=(self.document(), 0)), \
             patch.object(gate, "_write_bytes_at", side_effect=failure):
            code = gate.main(["--terraform", str(self.root), "--environment", "prod", "--asset-criticality", "high", "--data-sensitivity", "high", "--output", str(path)])
        self.assertEqual(20, code); self.assertTrue(path.exists()); self.assertFalse(gate.checksum_path(path).exists())
        with self.assertRaises(OSError): gate.verify_output_package(path)

    def test_mid_json_fsync_failure_reports_partial_and_preserves_file(self):
        path = self.root / "partial-first.json"; document = self.document()
        with patch.object(gate.os, "fsync", side_effect=OSError("synthetic fsync failure")):
            with self.assertRaisesRegex(gate.OutputPackageError, "Partial output file"):
                gate.write_exclusive(path, document)
        self.assertTrue(path.exists()); self.assertFalse(gate.checksum_path(path).exists())
        with self.assertRaises(OSError): gate.verify_output_package(path)
        with self.assertRaises(FileExistsError): gate.write_exclusive(path, document)


    def test_output_symlink_substitution_and_json_race(self):
        document = self.document()
        sentinel = self.root / "sentinel"; sentinel.write_text("original")
        for name in ("result.json", "other.json.sha256"):
            path = self.root / name; path.symlink_to(sentinel)
            requested = path if not name.endswith(".sha256") else self.root / "other.json"
            with self.assertRaises(FileExistsError): gate.write_exclusive(requested, document)
        self.assertEqual("original", sentinel.read_text())
        path = self.root / "race.json"; gate._output_path(path); path.write_text("racer")
        with self.assertRaises(FileExistsError): gate.write_exclusive(path, document)
        self.assertEqual("racer", path.read_text())

    def test_conservative_module_failure_kept_review_with_null_score(self):
        item = failed(resource="module.missing.aws_security_group_rule.http")
        with patch.object(tools, "scan_checkov", return_value=scan_result(scan_json([item]))), \
             patch.object(gate, "extract_features_for_finding", side_effect=adapter.extract_features_for_finding):
            doc, code = gate.run_pipeline(self.root, CONTEXT)
        self.assertEqual(10, code); self.assertEqual(1, doc["counts"]["unscorable_findings"])
        self.assertIsNone(doc["unsupported_findings"][0]["priority_score"])
        self.assertIn("module_scope_unresolved", doc["unsupported_findings"][0]["unsupported_detail"])
        self.assertEqual(item["resource"], doc["unsupported_findings"][0]["resource"])
        self.assertIsNone(self.model.seen)
        validate_output(doc, POLICY_DATA)

    def test_public_output_checksum_for_invalid_context(self):
        path = self.root / "invalid.json"
        self.assertEqual(20, gate.main(["--terraform", str(self.root), "--environment", "invalid", "--asset-criticality", "high", "--data-sensitivity", "high", "--output", str(path)]))
        gate.verify_output_package(path)
        document = json.loads(path.read_text()); validate_output(document, POLICY_DATA)
        self.assertIsNone(document["artifact_id"]); self.assertIsNone(document["run_id"])

    def test_real_equal_score_ranks_survive_presentation_order(self):
        doc = self.document([failed(), failed("CKV_AWS_382", "aws_security_group_rule.other")])
        rows = doc["ranked_supported_findings"]
        self.assertEqual([1.5, 1.5], [row["priority_rank_expected"] for row in rows])
        self.assertEqual([2, 2], [row["priority_tie_group_size"] for row in rows])
        self.assertEqual(sorted(row["finding_id"] for row in rows), [row["finding_id"] for row in rows])


    def test_prediction_type_and_all_context_domains(self):
        row = gate._supported({"finding_id": "f", "check_id": "CKV_AWS_260", "check_name": "x", "resource": "r", "resource_type": "aws_security_group_rule", "source_path": "main.tf", "line_start": 1, "line_end": 3}, {**CONTEXT, **TECHNICAL}, 3, "v1")
        for value in (True, "0.5", float("inf")):
            with self.assertRaises(ValueError): gate._score(MockModel([value]), [row], META["predictors"], META["category_domains"])
        row["context_features"]["environment"] = "invented"
        with self.assertRaises(ValueError): gate._score(self.model, [row], META["predictors"], META["category_domains"])


class SnapshotAndStageRegressionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039b-snapshot-"); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "input"; self.root.mkdir()
        self.original = ('resource "aws_iam_policy" "p" {\n policy = jsonencode({\n Statement = [\n {\n Effect = "Allow"\n Action = "iam:PassRole"\n Resource = "*"\n }\n ]\n })\n}\n')
        (self.root / "main.tf").write_text(self.original)

    def mocked_pipeline(self, scan, model, validate=None):
        patches = [patch.object(tools, "terraform_version", return_value="1.16.2"),
                   patch.object(tools, "checkov_version", return_value="3.3.17"),
                   patch.object(gate, "load_accepted_model", return_value=(model, META, POLICY_DATA)),
                   patch.object(tools, "scan_checkov", side_effect=scan),
                   patch.object(tools, "validate_terraform", side_effect=validate or (lambda root: {"terraform_init": "success", "terraform_validate": "success"}))]
        for item in patches: item.start(); self.addCleanup(item.stop)
        return gate.run_pipeline(self.root, CONTEXT)

    def test_iam_original_mutation_after_copy_uses_snapshot_privilege_3(self):
        captured = []; model = MockModel()
        def scan(snapshot, repo):
            self.assertIn("iam:PassRole", (snapshot / "main.tf").read_text())
            captured.append(snapshot)
            (self.root / "main.tf").write_text(self.original.replace("iam:PassRole", "s3:GetObject"))
            finding = failed("CKV_AWS_355", "aws_iam_policy.p")
            finding["file_line_range"] = [1, len(self.original.splitlines())]
            finding["check_result"]["evaluated_keys"] = ["policy/Statement/[0]/Action"]
            return scan_result(scan_json([finding]))
        original_artifact = artifact_id(self.root)
        doc, code = self.mocked_pipeline(scan, model)
        self.assertEqual((10, "REVIEW", []), (code, doc["gate_status"], doc["errors"]))
        self.assertEqual("3", model.seen.iloc[0]["privilege_impact"])
        self.assertEqual(original_artifact[0], doc["artifact_id"])
        self.assertNotEqual(artifact_id(self.root)[0], doc["artifact_id"])
        self.assertFalse(captured[0].exists())

    def test_snapshot_mutation_rejected_and_cleaned(self):
        captured = []
        def scan(snapshot, repo):
            captured.append(snapshot); (snapshot / "main.tf").write_text("locals { changed = true }\n")
            return scan_result(scan_json([]))
        model = MockModel(); doc, code = self.mocked_pipeline(scan, model)
        self.assertEqual(("ERROR", 20, "PROVENANCE_ERROR"), (doc["gate_status"], code, doc["errors"][0]["code"]))
        self.assertFalse(captured[0].exists()); self.assertIsNone(model.seen)

    def test_source_change_during_copy_rejected(self):
        original = tools._copy_directory
        def changing(fd, destination):
            original(fd, destination)
            (self.root / "main.tf").write_text("locals { changed = true }\n")
        with patch.object(tools, "_copy_directory", side_effect=changing):
            with self.assertRaises(ProvenanceError): tools.isolated_copy(self.root)

    def test_multifile_copy_manifest_lock_and_source_isolation(self):
        (self.root / "second.tf").write_text("locals { x = true }\n")
        (self.root / ".terraform.lock.hcl").write_text("# existing lock\n")
        temp, snapshot = tools.isolated_copy(self.root)
        try:
            self.assertEqual(artifact_id(self.root), artifact_id(snapshot))
            self.assertTrue((snapshot / ".terraform.lock.hcl").exists())
            (snapshot / ".terraform.lock.hcl").write_text("# changed copy\n")
            self.assertEqual("# existing lock\n", (self.root / ".terraform.lock.hcl").read_text())
        finally: temp.cleanup()
        self.assertFalse(snapshot.exists())

    def test_copy_rejects_symlink_and_incomplete_ignored_tf_population(self):
        (self.root / "linked.tf").symlink_to(self.root / "main.tf")
        with self.assertRaises(ProvenanceError): tools.isolated_copy(self.root)
        (self.root / "linked.tf").unlink()
        cached = self.root / ".terraform"; cached.mkdir(); (cached / "module.tf").write_text("locals { x=true }\n")
        with self.assertRaises(ProvenanceError): tools.isolated_copy(self.root)

    def test_snapshot_cleanup_after_init_error(self):
        captured = []
        def validate(root):
            captured.append(root); raise tools.ToolError("TERRAFORM_INIT_ERROR", "failed")
        doc, code = self.mocked_pipeline(lambda *args: self.fail("scanner must not run"), MockModel(), validate)
        self.assertEqual(20, code); self.assertFalse(captured[0].exists())
        self.assertEqual("not_run", doc["execution_status"]["terraform_validate"])


    def test_init_failure_skips_validate_and_preserves_stage(self):
        with patch.object(tools, "_run", return_value={"returncode": 1, "stdout": "", "stderr": "bad", "command": []}) as run:
            with self.assertRaises(tools.ToolError) as caught: tools.validate_terraform(self.root)
        self.assertEqual(1, run.call_count)
        self.assertEqual("error", caught.exception.stages["terraform_init"]["status"])
        self.assertEqual("not_run", caught.exception.stages["terraform_validate"])

    def test_validate_failure_preserves_init_success_and_tool_details(self):
        results = [{"returncode": 0, "stdout": "initialized", "stderr": "", "command": ["terraform", "init"]},
                   {"returncode": 1, "stdout": "", "stderr": "invalid", "command": ["terraform", "validate"]}]
        with patch.object(tools, "_run", side_effect=results):
            with self.assertRaises(tools.ToolError) as caught: tools.validate_terraform(self.root)
        exc = caught.exception
        doc, code = self.mocked_pipeline(lambda *args: self.fail("scanner must not run"), MockModel(), lambda root: (_ for _ in ()).throw(exc))
        self.assertEqual(20, code)
        self.assertEqual("success", doc["execution_status"]["terraform_init"]["status"])
        self.assertEqual("error", doc["execution_status"]["terraform_validate"]["status"])
        self.assertEqual("not_run", doc["execution_status"]["checkov_scan"])
        self.assertEqual("invalid", doc["errors"][0]["tool_result"]["stderr"])
        validate_output(doc, POLICY_DATA)

    def test_validate_timeout_preserves_completed_init(self):
        with patch.object(tools, "_run", side_effect=[{"returncode": 0, "stdout": "", "stderr": "", "command": []}, tools.ToolError("TERRAFORM_VALIDATE_ERROR", "timeout")]):
            with self.assertRaises(tools.ToolError) as caught: tools.validate_terraform(self.root)
        self.assertEqual("success", caught.exception.stages["terraform_init"]["status"])
        self.assertEqual("error", caught.exception.stages["terraform_validate"]["status"])


class LocalModuleRegressionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="d039b-module-"); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.app = load_applicability(); self.domains = META["category_domains"]

    def write(self, relative, text):
        path = self.root / relative; path.parent.mkdir(parents=True, exist_ok=True); path.write_text(text)
        return path

    def finding(self, path, resource, check="CKV2_AWS_6"):
        return {"check_id": check, "resource": resource, "resource_type": "aws_s3_bucket" if check.startswith("CKV2") else "aws_iam_policy",
                "source_path": path.relative_to(self.root).as_posix(), "line_start": 1, "line_end": 3, "evaluated_keys": []}

    def extract(self, finding):
        return extract_features_for_finding(finding, self.root, self.app[finding["check_id"]], self.domains)[0]

    def bucket(self, folder, protected=False):
        path = self.write(f"{folder + '/' if folder else ''}bucket.tf", 'resource "aws_s3_bucket" "shared" {\n bucket="synthetic"\n}\n')
        if protected:
            self.write(f"{folder + '/' if folder else ''}control.tf", 'resource "aws_s3_bucket_public_access_block" "p" {\n bucket=aws_s3_bucket.shared.id\n block_public_acls=true\n block_public_policy=true\n ignore_public_acls=true\n restrict_public_buckets=true\n}\n')
        return path

    def test_root_child_same_name_cross_file_evidence_isolated(self):
        self.write("main.tf", 'module "child" {\n source="./child"\n}\n')
        root_bucket = self.bucket("", True); child_bucket = self.bucket("child")
        self.assertEqual("no", self.extract(self.finding(root_bucket, "aws_s3_bucket.shared"))["public_access"])
        self.assertEqual("unknown", self.extract(self.finding(child_bucket, "module.child.aws_s3_bucket.shared"))["public_access"])

    def test_sibling_modules_same_name_do_not_mix_controls(self):
        self.write("main.tf", 'module "a" { source="./a" }\nmodule "b" { source="./b" }\n')
        a, b = self.bucket("a", True), self.bucket("b")
        self.assertEqual("no", self.extract(self.finding(a, "module.a.aws_s3_bucket.shared"))["public_access"])
        self.assertEqual("unknown", self.extract(self.finding(b, "module.b.aws_s3_bucket.shared"))["public_access"])

    def test_nested_module_address_verified(self):
        self.write("main.tf", 'module "a" { source="./a" }\n')
        self.write("a/main.tf", 'module "nested" { source="./nested" }\n')
        bucket = self.bucket("a/nested", True)
        self.assertEqual("no", self.extract(self.finding(bucket, "module.a.module.nested.aws_s3_bucket.shared"))["public_access"])

    def test_ambiguous_external_and_wrong_scope_conservatively_unscorable(self):
        self.write("main.tf", 'module "child" { source="remote/module/aws" }\n')
        bucket = self.bucket("child")
        for address in ("module.child.aws_s3_bucket.shared", 'module.child[0].aws_s3_bucket.shared', "aws_s3_bucket.shared"):
            with self.assertRaisesRegex(FeatureExtractionError, "module_scope_unresolved"):
                self.extract(self.finding(bucket, address))

    def test_same_file_s3_control_parity(self):
        path = self.bucket("", True)
        text = path.read_text() + (self.root / "control.tf").read_text()
        path.write_text(text); (self.root / "control.tf").unlink()
        finding = self.finding(path, "aws_s3_bucket.shared")
        actual = self.extract(finding)
        extractor, _ = _import_frozen_extractor()
        direct, _ = extractor.extract_features(finding, self.app[finding["check_id"]], extractor.source_region(text, 1, 3), path)
        self.assertEqual(extractor.enforce_applicability(direct, self.app[finding["check_id"]]), actual)
        self.assertEqual("no", actual["public_access"])

    def test_child_route_cross_file_frozen_parity_and_root_isolation(self):
        self.write("main.tf", 'module "child" { source="./child" }\n')
        path = self.write("child/subnet.tf", 'resource "aws_subnet" "public" {\n vpc_id=aws_vpc.main.id\n map_public_ip_on_launch=true\n}\n')
        routes = ('resource "aws_route_table_association" "public" {\n subnet_id=aws_subnet.public.id\n route_table_id=aws_route_table.public.id\n}\n'
                  'resource "aws_route_table" "public" {\n vpc_id=aws_vpc.main.id\n route {\n cidr_block="0.0.0.0/0"\n gateway_id=aws_internet_gateway.main.id\n }\n}\n'
                  'resource "aws_internet_gateway" "main" {\n vpc_id=aws_vpc.main.id\n}\n')
        self.write("child/routes.tf", routes)
        finding = {"check_id": "CKV_AWS_130", "resource": "module.child.aws_subnet.public", "resource_type": "aws_subnet", "source_path": "child/subnet.tf", "line_start": 1, "line_end": 4, "evaluated_keys": []}
        actual = self.extract(finding)
        self.assertEqual("internet", actual["reachability"])
        extractor, evidence = _import_frozen_extractor()
        local = {**finding, "resource": "aws_subnet.public"}
        self.assertTrue(evidence.subnet_internet_route(local, _root_inventory(self.root, path))[0])
        (self.root / "child/routes.tf").unlink(); self.write("routes.tf", routes)
        actual = self.extract(finding)
        self.assertEqual("unknown", actual["reachability"])

    def test_outside_root_and_dynamic_local_modules_unscorable(self):
        bucket = self.bucket("child")
        for text in ('module "child" { source="../outside" }\n', 'module "child" {\n source="./child"\n count=2\n}\n'):
            self.write("main.tf", text)
            with self.assertRaises(FeatureExtractionError):
                self.extract(self.finding(bucket, "module.child.aws_s3_bucket.shared"))

    def test_missing_source_and_wrong_line_provenance_unscorable(self):
        path = self.bucket("")
        finding = self.finding(path, "aws_s3_bucket.shared"); finding["line_end"] = 9
        with self.assertRaises(FeatureExtractionError): self.extract(finding)
        path.unlink()
        with self.assertRaises(FeatureExtractionError): self.extract(finding)


    def test_child_iam_selected_statement_parity(self):
        self.write("main.tf", 'module "child" { source="./child" }\n')
        text = ('resource "aws_iam_policy" "p" {\n policy=jsonencode({\n Statement=[{\n Effect="Allow"\n Action="iam:PassRole"\n Resource="*"\n }]\n })\n}\n')
        path = self.write("child/policy.tf", text)
        finding = self.finding(path, "module.child.aws_iam_policy.p", "CKV_AWS_355")
        finding.update(line_end=len(text.splitlines()), evaluated_keys=["policy/Statement/[0]/Action"])
        actual = self.extract(finding)
        self.assertEqual(("3", "not_applicable", "yes"), (actual["privilege_impact"], actual["wildcard_action"], actual["wildcard_resource"]))
        local = {**finding, "resource": "aws_iam_policy.p"}
        extractor, _ = _import_frozen_extractor()
        direct, _ = extractor.extract_features(local, self.app["CKV_AWS_355"], text, path)
        self.assertEqual(extractor.enforce_applicability(direct, self.app["CKV_AWS_355"]), actual)

    def test_unresolved_iam_reference_preserves_frozen_unknown(self):
        self.write("main.tf", 'module "child" { source="./child" }\n')
        path = self.write("child/policy.tf", 'resource "aws_iam_policy" "p" {\n policy = data.aws_iam_policy_document.unresolved.json\n}\n')
        actual = self.extract(self.finding(path, "module.child.aws_iam_policy.p", "CKV_AWS_355"))
        self.assertEqual("unknown", actual["privilege_impact"])
        self.assertEqual("not_applicable", actual["wildcard_action"])

    def test_real_checkov_local_module_addresses_without_model(self):
        self.write("main.tf", 'module "child" { source="./child" }\n')
        self.bucket("", True); self.bucket("child")
        findings, _ = parse_failed_findings(tools.scan_checkov(self.root, REPO)["stdout"], self.root)
        cases = [finding for finding in findings if finding["check_id"] == "CKV2_AWS_6"]
        self.assertTrue(any(finding["resource"].startswith("module.child.") for finding in cases))
        for finding in cases:
            actual = self.extract(finding)
            self.assertEqual("unknown" if finding["resource"].startswith("module.") else "no", actual["public_access"])


class DispositionRegressionTests(unittest.TestCase):
    setUp = IdentityAndParserTests.setUp

    def document(self, collections):
        doc = json.loads(scan_json([]))
        for field, records in collections.items():
            doc['results'][field] = records
            doc['summary'][field.replace('_checks', '')] = len(records)
        doc['summary']['resource_count'] = 1
        return doc

    def reject(self, field, record):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(self.document({field: [record]}), self.root)

    def record(self, status, resource='aws_security_group_rule.http'):
        item = failed(resource=resource)
        item['check_result']['result'] = status
        return item

    def test_failed_in_passed(self):
        self.reject('passed_checks', failed())

    def test_failed_in_skipped(self):
        self.reject('skipped_checks', failed())

    def test_passed_in_failed(self):
        self.reject('failed_checks', self.record('PASSED'))

    def test_skipped_in_passed(self):
        self.reject('passed_checks', self.record('SKIPPED'))

    def test_passed_in_skipped(self):
        self.reject('skipped_checks', self.record('PASSED'))

    def test_null_passed_record(self):
        self.reject('passed_checks', None)

    def test_null_skipped_record(self):
        self.reject('skipped_checks', None)

    def test_nonobject_records_in_all_collections(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            for value in (True, 1, 'FAILED', []):
                with self.subTest(field=field, value=value): self.reject(field, value)

    def test_missing_check_result(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            item = failed(); item.pop('check_result')
            with self.subTest(field=field): self.reject(field, item)

    def test_null_check_result(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            item = failed(); item['check_result'] = None
            with self.subTest(field=field): self.reject(field, item)

    def test_wrong_check_result_types(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            for value in (True, 1, 'FAILED', []):
                item = failed(); item['check_result'] = value
                with self.subTest(field=field, value=value): self.reject(field, item)

    def test_missing_result(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            item = failed(); item['check_result'].pop('result')
            with self.subTest(field=field): self.reject(field, item)

    def test_wrong_result_types(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            for value in (None, True, 1, [], {}):
                with self.subTest(field=field, value=value): self.reject(field, self.record(value))

    def test_unknown_result_literals(self):
        for field in ('passed_checks', 'skipped_checks', 'failed_checks'):
            for value in ('', 'failed', 'UNKNOWN', 'PASSED '):
                with self.subTest(field=field, value=value): self.reject(field, self.record(value))

    def test_valid_all_three_categories_object_and_list(self):
        doc = self.document({'passed_checks': [self.record('PASSED', 'aws_security_group_rule.passed')],
                             'skipped_checks': [self.record('SKIPPED', 'aws_security_group_rule.skipped')],
                             'failed_checks': [failed()]})
        one, version = parse_failed_findings(doc, self.root)
        two, _ = parse_failed_findings(json.dumps([doc]), self.root)
        self.assertEqual('3.3.17', version)
        self.assertEqual([x['finding_id'] for x in one], [x['finding_id'] for x in two])
        self.assertEqual(1, len(one))

    def test_valid_passed_only_and_skipped_only(self):
        for field, status in (('passed_checks', 'PASSED'), ('skipped_checks', 'SKIPPED')):
            with self.subTest(field=field):
                self.assertEqual(([], '3.3.17'), parse_failed_findings(self.document({field: [self.record(status)]}), self.root))

    def test_valid_zero_resource_summary(self):
        summary = json.loads(scan_json([]))['summary']
        self.assertEqual(([], '3.3.17'), parse_failed_findings(summary, self.root))

    def test_incompatible_same_occurrence_across_collections(self):
        for left, a, right, b in (('passed_checks', 'PASSED', 'failed_checks', 'FAILED'),
                                  ('passed_checks', 'PASSED', 'skipped_checks', 'SKIPPED'),
                                  ('skipped_checks', 'SKIPPED', 'failed_checks', 'FAILED')):
            with self.subTest(left=left, right=right), self.assertRaisesRegex(CheckovParseError, 'incompatible'):
                parse_failed_findings(self.document({left: [self.record(a)], right: [self.record(b)]}), self.root)

    def test_occurrence_contradiction_across_documents_and_path_spellings(self):
        passed = self.record('PASSED'); passed['repo_file_path'] = str(self.root / 'main.tf')
        with self.assertRaisesRegex(CheckovParseError, 'incompatible'):
            parse_failed_findings([self.document({'passed_checks': [passed]}), self.document({'failed_checks': [failed()]})], self.root)

    def test_different_resources_same_rule_are_legitimate(self):
        doc = self.document({'passed_checks': [self.record('PASSED', 'aws_security_group_rule.other')], 'failed_checks': [failed()]})
        self.assertEqual(1, len(parse_failed_findings(doc, self.root)[0]))

    def test_distinct_statement_evidence_not_conflated(self):
        passed = self.record('PASSED'); passed['check_result']['evaluated_keys'] = ['policy/Statement/[0]']
        bad = failed(); bad['check_result']['evaluated_keys'] = ['policy/Statement/[1]']
        self.assertEqual(1, len(parse_failed_findings(self.document({'passed_checks': [passed], 'failed_checks': [bad]}), self.root)[0]))

    def test_occurrence_row_order_invariance(self):
        good = self.record('PASSED', 'aws_security_group_rule.other')
        doc = self.document({'passed_checks': [good], 'failed_checks': [failed()]})
        reversed_doc = dict(reversed(list(doc.items())))
        reversed_doc['results'] = dict(reversed(list(doc['results'].items())))
        self.assertEqual(parse_failed_findings(doc, self.root), parse_failed_findings(reversed_doc, self.root))


class DispositionCLIRegressionTests(unittest.TestCase):
    setUp = PipelineTests.setUp

    def test_full_cli_false_pass_becomes_error_with_checksum(self):
        for field, record in (('passed_checks', failed()), ('skipped_checks', failed()),
                              ('passed_checks', None), ('skipped_checks', None)):
            with self.subTest(field=field, record=record), tempfile.TemporaryDirectory(prefix='d039d-cli-') as temp:
                output = Path(temp) / 'error.json'
                doc = json.loads(scan_json([])); doc['results'][field] = [record]
                doc['summary'].update({field.replace('_checks', ''): 1, 'resource_count': 1})
                with patch.object(tools, 'scan_checkov', return_value=scan_result(json.dumps(doc))), \
                     patch.object(gate, 'load_accepted_model') as loader, \
                     patch.object(self.model, 'predict') as predict, patch('sys.stdout', new_callable=io.StringIO) as stdout:
                    code = gate.main(['--terraform', str(self.root), '--environment', 'prod', '--asset-criticality',
                                      'high', '--data-sensitivity', 'high', '--output', str(output)])
                result = json.loads(output.read_text())
                self.assertEqual((20, 'ERROR', 20, 'CHECKOV_JSON_PARSE_ERROR'),
                                 (code, result['gate_status'], result['exit_code'], result['errors'][0]['code']))
                self.assertNotIn('PASS:', stdout.getvalue())
                self.assertIsNone(result['run_id'])
                self.assertEqual([], result['ranked_supported_findings'])
                loader.assert_not_called(); predict.assert_not_called()
                validate_output(result, POLICY_DATA)
                gate.verify_output_package(output)
                self.assertIn(hashlib.sha256(output.read_bytes()).hexdigest(), Path(str(output) + '.sha256').read_text())


class SeverityProvenanceRegressionTests(unittest.TestCase):
    setUp = PipelineTests.setUp
    document = OperationalStateRegressionTests.document

    def assert_rejected(self, field, value, remove=False):
        doc = self.document([failed()])
        if remove: doc['ranked_supported_findings'][0].pop(field)
        else: doc['ranked_supported_findings'][0][field] = value
        with self.assertRaises(ValueError): validate_output(doc, POLICY_DATA)

    def test_correct_d022_value_and_version(self):
        doc = self.document([failed()]); row = doc['ranked_supported_findings'][0]
        self.assertEqual(3, row['severity_numeric'])
        self.assertEqual('phase4-severity-mapping-v1', row['severity_mapping_version'])
        validate_output(doc, POLICY_DATA)

    def test_wrong_in_domain_severity(self):
        for value in (1, 2, 4):
            with self.subTest(value=value): self.assert_rejected('severity_numeric', value)

    def test_ckv_aws_260_severity_one_rejected(self):
        self.assert_rejected('severity_numeric', 1)

    def test_invented_mapping_version(self):
        self.assert_rejected('severity_mapping_version', 'invented-v999')

    def test_empty_mapping_version(self):
        self.assert_rejected('severity_mapping_version', '')

    def test_missing_mapping_version(self):
        self.assert_rejected('severity_mapping_version', None, remove=True)

    def test_nonstring_mapping_version(self):
        for value in (None, True, 1, [], {}):
            with self.subTest(value=value): self.assert_rejected('severity_mapping_version', value)

    def test_boolean_severity(self):
        self.assert_rejected('severity_numeric', True)

    def test_float_severity(self):
        self.assert_rejected('severity_numeric', 3.0)

    def test_missing_severity(self):
        self.assert_rejected('severity_numeric', None, remove=True)

    def test_unsupported_id_cannot_be_scored(self):
        self.assert_rejected('check_id', 'CKV_UNSUPPORTED')

    def test_other_supported_id_must_match_its_mapping(self):
        severity, _ = load_severity()
        other = next(key for key, value in severity.items() if value != 3)
        self.assert_rejected('check_id', other)

    def test_tampered_mapping_bytes_fail_closed(self):
        from scripts.prototype_v1 import ranking_gate_schema as schema
        doc = self.document([failed()])
        with tempfile.TemporaryDirectory(prefix='d039d-severity-') as temp:
            root = Path(temp); path = root / schema.SEVERITY_PATH; path.parent.mkdir(parents=True)
            path.write_bytes((REPO / schema.SEVERITY_PATH).read_bytes() + b'\n')
            with patch.object(schema, 'REPO', root), self.assertRaisesRegex(ValueError, 'SHA-256'):
                validate_output(doc, POLICY_DATA)

    def test_unverified_policy_mapping_hash_rejected(self):
        from scripts.prototype_v1 import ranking_gate_schema as schema
        doc = self.document([failed()])
        for replacement in ('0' * 64, None):
            policy = copy.deepcopy(POLICY_DATA)
            policy['frozen_source_sha256'][str(schema.SEVERITY_PATH)] = replacement
            with self.subTest(replacement=replacement), self.assertRaisesRegex(ValueError, 'Unverified'):
                validate_output(doc, policy)

    def test_missing_or_symlink_mapping_rejected(self):
        from scripts.prototype_v1 import ranking_gate_schema as schema
        doc = self.document([failed()])
        with tempfile.TemporaryDirectory(prefix='d039d-severity-') as temp:
            root = Path(temp); path = root / schema.SEVERITY_PATH; path.parent.mkdir(parents=True)
            with patch.object(schema, 'REPO', root), self.assertRaises(ValueError): validate_output(doc, POLICY_DATA)
            path.symlink_to(REPO / schema.SEVERITY_PATH)
            with patch.object(schema, 'REPO', root), self.assertRaises(ValueError): validate_output(doc, POLICY_DATA)

    def test_supported_scope_cannot_be_expanded_by_unverified_policy(self):
        doc = self.document([failed()]); policy = copy.deepcopy(POLICY_DATA)
        policy['supported_rules'].append('CKV_UNSUPPORTED')
        with self.assertRaisesRegex(ValueError, 'Unverified'): validate_output(doc, policy)

    def test_verified_csv_snapshot_not_reopened(self):
        from scripts.prototype_v1 import ranking_gate_schema as schema
        doc = self.document([failed()]); raw = (REPO / schema.SEVERITY_PATH).read_bytes()
        with tempfile.TemporaryDirectory(prefix='d039d-severity-') as temp:
            root = Path(temp); path = root / schema.SEVERITY_PATH; path.parent.mkdir(parents=True); path.write_bytes(raw)
            original = schema._read_snapshot
            def snapshot_then_swap(base, rel):
                captured = original(base, rel); path.write_bytes(b'UNVERIFIED'); return captured
            with patch.object(schema, 'REPO', root), patch.object(schema, '_read_snapshot', side_effect=snapshot_then_swap) as read:
                validate_output(doc, POLICY_DATA)
                self.assertEqual(1, read.call_count)

    def test_unsupported_preserved_without_severity(self):
        doc = self.document([failed('CKV_UNSUPPORTED')]); row = doc['unsupported_findings'][0]
        self.assertEqual('UNSUPPORTED_RULE', row['unsupported_reason']); self.assertIsNone(row['priority_score'])
        self.assertNotIn('severity_numeric', row); self.assertNotIn('severity_mapping_version', row)
        validate_output(doc, POLICY_DATA)

    def test_unscorable_preserved_without_features_or_severity(self):
        with patch.object(gate, 'extract_features_for_finding', side_effect=FeatureExtractionError('evidence unavailable')):
            doc = self.document([failed()])
        row = doc['unsupported_findings'][0]
        self.assertEqual('UNSCORABLE_FEATURE_EXTRACTION', row['unsupported_reason']); self.assertIsNone(row['priority_score'])
        self.assertNotIn('context_features', row); self.assertNotIn('severity_numeric', row)
        validate_output(doc, POLICY_DATA)


class DispositionActualCheckovRegressionTests(unittest.TestCase):
    def test_real_checkov_3317_passed_skipped_failed_categories(self):
        with tempfile.TemporaryDirectory(prefix='d039d-checkov-') as temp:
            root = Path(temp)
            (root / 'main.tf').write_text('resource "aws_s3_bucket" "fixture" {\n'
                                         ' #checkov:skip=CKV_AWS_145:synthetic disposition compatibility\n'
                                         ' bucket="d039d-disposition-fixture"\n}\n')
            raw = tools.scan_checkov(root, REPO)['stdout']; documents = json.loads(raw)
            documents = documents if isinstance(documents, list) else [documents]
            totals = {field: 0 for field in ('passed_checks', 'failed_checks', 'skipped_checks')}
            for doc in documents:
                for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')):
                    records = doc['results'][field]; totals[field] += len(records)
                    self.assertTrue(all(isinstance(x, dict) and x['check_result']['result'] == status for x in records))
            self.assertTrue(all(count > 0 for count in totals.values()), totals)
            findings, version = parse_failed_findings(raw, root)
            self.assertEqual('3.3.17', version); self.assertEqual(totals['failed_checks'], len(findings))



OCCURRENCE_SOURCE = ('resource "aws_security_group_rule" "http" {\n'
                     ' type="ingress"\n from_port=80\n to_port=80\n protocol="tcp"\n'
                     ' cidr_blocks=["0.0.0.0/0"]\n security_group_id="sg-12345678"\n}\n')


class EvaluatedKeysOccurrenceRegressionTests(unittest.TestCase):
    def setUp(self):
        IdentityAndParserTests.setUp(self)
        (self.root / 'main.tf').write_text(OCCURRENCE_SOURCE)

    def record(self, status='FAILED', keys=(), **changes):
        row = failed(); row.pop('repo_file_path'); row['file_path'] = '/main.tf'
        row['file_line_range'] = [1, 8]
        row['check_result'] = {'result': status, 'evaluated_keys': list(keys) if isinstance(keys, tuple) else keys}
        row.update(changes)
        return row

    def document(self, **collections):
        doc = json.loads(scan_json([]))
        for field, records in collections.items():
            doc['results'][field] = records
            doc['summary'][field.replace('_checks', '')] = len(records)
        doc['summary']['resource_count'] = 1 if any(collections.values()) else 0
        return doc

    def reject_keys(self, value):
        for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')):
            with self.subTest(field=field, value=value), self.assertRaisesRegex(CheckovParseError, 'evaluated_keys'):
                parse_failed_findings(self.document(**{field: [self.record(status, value)]}), self.root)

    def r1(self, passed_keys, skipped_keys):
        return self.document(passed_checks=[self.record('PASSED', passed_keys)],
                             skipped_checks=[self.record('SKIPPED', skipped_keys)])

    def test_r1_a_null_null(self):
        with self.assertRaises(CheckovParseError): parse_failed_findings(self.r1(None, None), self.root)

    def test_r1_b_null_empty(self):
        with self.assertRaises(CheckovParseError): parse_failed_findings(self.r1(None, []), self.root)

    def test_r1_c_dict_empty(self):
        with self.assertRaises(CheckovParseError): parse_failed_findings(self.r1({}, []), self.root)

    def test_null_keys_all_collections(self):
        self.reject_keys(None)

    def test_dictionary_keys_all_collections(self):
        for value in ({}, {'policy': 'Statement'}): self.reject_keys(value)

    def test_string_keys_all_collections(self):
        self.reject_keys('policy/Statement/[0]/Action')

    def test_integer_keys_all_collections(self):
        self.reject_keys(1)

    def test_boolean_keys_all_collections(self):
        self.reject_keys(True)

    def test_float_keys_all_collections(self):
        self.reject_keys(1.0)

    def test_invalid_list_element_types_all_collections(self):
        for value in ([None], [1], [True], [1.0], [{}], ['valid', {}]): self.reject_keys(value)

    def test_nested_list_keys_all_collections(self):
        for value in ([[]], [['policy']], [{'nested': ['policy']}], ['policy', [['nested']]]): self.reject_keys(value)

    def test_empty_and_nonempty_string_lists_valid_all_collections(self):
        for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')):
            for keys in ([], ['policy/Statement/[0]/Action']):
                with self.subTest(field=field, keys=keys):
                    findings, version = parse_failed_findings(self.document(**{field: [self.record(status, keys)]}), self.root)
                    self.assertEqual('3.3.17', version)
                    self.assertEqual(1 if status == 'FAILED' else 0, len(findings))

    def omitted(self):
        row = self.record('SKIPPED'); row['check_result'].pop('evaluated_keys')
        row['check_result']['suppress_comment'] = 'native skip fixture'
        return row

    def test_observed_native_skip_omission_retained_without_default(self):
        from scripts.prototype_v1.normalization_identity import _check_occurrence
        row = self.omitted(); key = _check_occurrence(row, self.root)
        self.assertIsNotNone(key); self.assertIsNone(key[-1])
        self.assertNotIn('evaluated_keys', row['check_result'])
        self.assertEqual(([], '3.3.17'), parse_failed_findings(self.document(skipped_checks=[row]), self.root))
        self.assertNotIn('evaluated_keys', row['check_result'])

    def test_unobserved_non_skip_omission_rejected(self):
        for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED')):
            row = self.record(status); row['check_result'].pop('evaluated_keys')
            with self.subTest(field=field), self.assertRaisesRegex(CheckovParseError, 'Missing evaluated_keys'):
                parse_failed_findings(self.document(**{field: [row]}), self.root)

    def test_omitted_skip_conflicts_with_empty_scope(self):
        with self.assertRaisesRegex(CheckovParseError, 'incompatible'):
            parse_failed_findings(self.document(passed_checks=[self.record('PASSED')], skipped_checks=[self.omitted()]), self.root)

    def test_omitted_skip_conflicts_with_explicit_statement_scope(self):
        with self.assertRaisesRegex(CheckovParseError, 'incompatible'):
            parse_failed_findings(self.document(failed_checks=[self.record(keys=['policy/Statement/[0]/Action'])],
                                                skipped_checks=[self.omitted()]), self.root)

    def test_omitted_skip_conflict_across_documents_and_document_order(self):
        a = self.document(skipped_checks=[self.omitted()]); b = self.document(passed_checks=[self.record('PASSED')])
        for docs in ([a, b], [b, a]):
            with self.subTest(order=docs), self.assertRaises(CheckovParseError): parse_failed_findings(docs, self.root)

    def test_missing_skip_evidence_distinct_resources_are_valid(self):
        passed = self.record('PASSED', resource='aws_security_group_rule.other')
        self.assertEqual([], parse_failed_findings(self.document(passed_checks=[passed], skipped_checks=[self.omitted()]), self.root)[0])

    def distinct(self, first, second):
        one, _ = parse_failed_findings(self.document(failed_checks=[first, second]), self.root)
        two, _ = parse_failed_findings(self.document(failed_checks=[second, first]), self.root)
        self.assertEqual(2, len(one)); self.assertEqual(2, len({row['finding_id'] for row in one}))
        self.assertEqual({row['finding_id'] for row in one}, {row['finding_id'] for row in two})

    def test_same_check_different_resources(self):
        self.distinct(self.record(), self.record(resource='aws_security_group_rule.other'))

    def test_same_resource_different_checks(self):
        self.distinct(self.record(), self.record(check_id='CKV_AWS_382'))

    def test_same_check_resource_different_source_paths(self):
        (self.root / 'other.tf').write_text(OCCURRENCE_SOURCE)
        self.distinct(self.record(), self.record(file_path='/other.tf'))

    def test_same_check_resource_source_different_line_ranges(self):
        self.distinct(self.record(), self.record(file_line_range=[2, 8]))

    def test_distinct_explicit_evaluated_scopes_across_collections(self):
        doc = self.document(passed_checks=[self.record('PASSED', ['policy/Statement/[0]/Action'])],
                            failed_checks=[self.record('FAILED', ['policy/Statement/[1]/Action'])])
        self.assertEqual(1, len(parse_failed_findings(doc, self.root)[0]))

    def test_distinct_iam_statements_retain_ids_and_keys(self):
        first = self.record(keys=['policy/Statement/[0]/Action'], check_id='CKV_AWS_355', resource='aws_iam_policy.p')
        second = self.record(keys=['policy/Statement/[1]/Action'], check_id='CKV_AWS_355', resource='aws_iam_policy.p')
        self.distinct(first, second)
        findings, _ = parse_failed_findings(self.document(failed_checks=[first, second]), self.root)
        self.assertEqual({('policy/Statement/[0]/Action',), ('policy/Statement/[1]/Action',)},
                         {tuple(row['evaluated_keys']) for row in findings})

    def test_same_complete_occurrence_passed_skipped(self):
        with self.assertRaises(CheckovParseError): parse_failed_findings(self.r1([], []), self.root)

    def test_same_complete_occurrence_passed_failed(self):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(self.document(passed_checks=[self.record('PASSED')], failed_checks=[self.record()]), self.root)

    def test_same_complete_occurrence_skipped_failed(self):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(self.document(skipped_checks=[self.record('SKIPPED')], failed_checks=[self.record()]), self.root)

    def test_same_occurrence_across_documents(self):
        docs = [self.document(passed_checks=[self.record('PASSED')]), self.document(failed_checks=[self.record()])]
        with self.assertRaises(CheckovParseError): parse_failed_findings(docs, self.root)

    def test_evaluated_key_order_does_not_hide_conflict(self):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(self.r1(['from_port', 'to_port'], ['to_port', 'from_port']), self.root)

    def test_missing_identity_cannot_skip_occurrence_guard(self):
        for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')):
            for missing in ('check_id', 'resource', 'file_path', 'file_line_range'):
                row = self.record(status); row.pop(missing)
                with self.subTest(field=field, missing=missing), self.assertRaises(ProvenanceError):
                    parse_failed_findings(self.document(**{field: [row]}), self.root)

    def test_invalid_source_location_cannot_skip_occurrence_guard(self):
        for field, status in (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')):
            for lines in ([True, 8], [1, 9], [0, 8], [8, 1], None):
                with self.subTest(field=field, lines=lines), self.assertRaises(ProvenanceError):
                    parse_failed_findings(self.document(**{field: [self.record(status, file_line_range=lines)]}), self.root)


class OccurrenceFullCLIRegressionTests(unittest.TestCase):
    def setUp(self):
        PipelineTests.setUp(self)
        (self.root / 'main.tf').write_text(OCCURRENCE_SOURCE)

    def run_r1(self, passed_keys, skipped_keys):
        passed, skipped = failed(), failed()
        for row, status, keys in ((passed, 'PASSED', passed_keys), (skipped, 'SKIPPED', skipped_keys)):
            row.pop('repo_file_path'); row['file_path'] = '/main.tf'; row['file_line_range'] = [1, 8]
            row['check_result'] = {'result': status, 'evaluated_keys': keys}
        doc = json.loads(scan_json([])); doc['results'].update(passed_checks=[passed], skipped_checks=[skipped])
        doc['summary'].update(passed=1, skipped=1, resource_count=1)
        output = self.root / 'error.json'
        with patch.object(tools, 'scan_checkov', return_value=scan_result(json.dumps(doc))), \
             patch.object(gate, 'load_accepted_model') as loader, patch.object(self.model, 'predict') as predict, \
             patch('sys.stdout', new_callable=io.StringIO) as stdout:
            code = gate.main(['--terraform', str(self.root), '--environment', 'prod', '--asset-criticality',
                              'high', '--data-sensitivity', 'high', '--output', str(output)])
        result = json.loads(output.read_bytes())
        self.assertEqual((20, 'ERROR', 20, 'CHECKOV_JSON_PARSE_ERROR'),
                         (code, result['gate_status'], result['exit_code'], result['errors'][0]['code']))
        self.assertIsNone(result['run_id']); self.assertEqual([], result['ranked_supported_findings'])
        self.assertNotIn('PASS:', stdout.getvalue()); loader.assert_not_called(); predict.assert_not_called()
        validate_output(result, POLICY_DATA); gate.verify_output_package(output)
        checked = subprocess.run(['sha256sum', '-c', str(output) + '.sha256'], cwd=output.parent,
                                 capture_output=True, text=True)
        self.assertEqual(0, checked.returncode, checked.stderr)

    def test_r1_a_full_cli_null_null(self):
        self.run_r1(None, None)

    def test_r1_b_full_cli_null_empty(self):
        self.run_r1(None, [])

    def test_r1_c_full_cli_dict_empty(self):
        self.run_r1({}, [])


class EvaluatedKeysActualCheckovRegressionTests(unittest.TestCase):
    def test_actual_native_skips_omit_evaluated_keys_and_remain_valid(self):
        with tempfile.TemporaryDirectory(prefix='d039e-native-skip-') as temp:
            root = Path(temp)
            source = OCCURRENCE_SOURCE.replace(' type="ingress"',
                       ' #checkov:skip=CKV_AWS_260:synthetic native skip validation\n type="ingress"')
            source += ('resource "aws_iam_policy" "p" {\n'
                       ' #checkov:skip=CKV_AWS_355:synthetic native skip validation\n'
                       ' policy=jsonencode({\n Statement=[{\n Effect="Allow"\n'
                       ' Action="iam:PassRole"\n Resource="*"\n }]\n })\n}\n')
            (root / 'main.tf').write_text(source)
            raw = tools.scan_checkov(root, REPO)['stdout']; docs = json.loads(raw)
            docs = docs if isinstance(docs, list) else [docs]
            omitted = {row['check_id'] for doc in docs for row in doc['results']['skipped_checks']
                       if 'evaluated_keys' not in row['check_result']}
            self.assertTrue({'CKV_AWS_260', 'CKV_AWS_355'}.issubset(omitted), omitted)
            findings, version = parse_failed_findings(raw, root)
            self.assertEqual('3.3.17', version)
            self.assertEqual(sum(doc['summary']['failed'] for doc in docs), len(findings))

    def test_actual_empty_nonempty_and_skipped_graph_keys_are_valid(self):
        with tempfile.TemporaryDirectory(prefix='d039e-key-types-') as temp:
            root = Path(temp)
            (root / 'main.tf').write_text('resource "aws_s3_bucket" "fixture" {\n'
                     ' #checkov:skip=CKV_AWS_145:synthetic graph skip validation\n bucket="d039e-types"\n}\n'
                     'resource "aws_iam_policy" "p" {\n policy=jsonencode({\n Statement=[{\n'
                     ' Effect="Allow"\n Action="iam:PassRole"\n Resource="*"\n }]\n })\n}\n')
            raw = tools.scan_checkov(root, REPO)['stdout']; docs = json.loads(raw)
            docs = docs if isinstance(docs, list) else [docs]
            arrays = [row['check_result']['evaluated_keys'] for doc in docs
                      for field in ('passed_checks', 'failed_checks', 'skipped_checks')
                      for row in doc['results'][field] if 'evaluated_keys' in row['check_result']]
            self.assertTrue(any(keys == [] for keys in arrays)); self.assertTrue(any(keys for keys in arrays))
            self.assertTrue(all(isinstance(keys, list) and all(isinstance(key, str) for key in keys) for keys in arrays))
            self.assertEqual(sum(doc['summary']['failed'] for doc in docs), len(parse_failed_findings(raw, root)[0]))



class ScopeEquivalenceRegressionTests(unittest.TestCase):
    setUp = EvaluatedKeysOccurrenceRegressionTests.setUp
    record = EvaluatedKeysOccurrenceRegressionTests.record
    document = EvaluatedKeysOccurrenceRegressionTests.document

    def reject_pair(self, passed, skipped):
        with self.assertRaises(CheckovParseError):
            parse_failed_findings(self.document(passed_checks=[self.record('PASSED', passed)],
                                                skipped_checks=[self.record('SKIPPED', skipped)]), self.root)

    def test_r2_a_duplicate_skipped_key(self):
        self.reject_pair(['from_port'], ['from_port', 'from_port'])

    def test_r2_b_duplicate_passed_key(self):
        self.reject_pair(['from_port', 'from_port'], ['from_port'])

    def test_r2_c_duplicate_and_reordered_keys(self):
        self.reject_pair(['from_port', 'to_port'], ['to_port', 'from_port', 'from_port'])

    def test_r2_d_duplicate_other_key(self):
        self.reject_pair(['from_port', 'to_port'], ['from_port', 'to_port', 'to_port'])

    def test_logical_scope_does_not_mutate_raw_evidence(self):
        keys = ['to_port', 'from_port', 'from_port']; row = self.record(keys=keys)
        before = copy.deepcopy(row)
        from scripts.prototype_v1.normalization_identity import _check_occurrence
        self.assertEqual(('from_port', 'to_port'), _check_occurrence(row, self.root)[-1])
        findings, _ = parse_failed_findings(self.document(failed_checks=[row]), self.root)
        self.assertEqual(before, row)
        self.assertEqual(keys, findings[0]['evaluated_keys'])
        self.assertEqual(keys, findings[0]['scanner_evidence']['check_result']['evaluated_keys'])

    def test_other_raw_arrays_are_not_canonicalized(self):
        row = self.record(keys=['from_port', 'from_port']); row['code_block'] = [[2, 'line'], [2, 'line']]
        before = copy.deepcopy(row)
        findings, _ = parse_failed_findings(self.document(failed_checks=[row]), self.root)
        self.assertEqual(before, row); self.assertEqual(row['code_block'], findings[0]['scanner_evidence']['code_block'])

    def test_raw_statement_selection_evidence_is_retained(self):
        keys = ['policy/Statement/[1]/Action', 'policy/Statement/[1]/Action']
        row = self.record(keys=keys, check_id='CKV_AWS_355', resource='aws_iam_policy.p')
        findings, _ = parse_failed_findings(self.document(failed_checks=[row]), self.root)
        self.assertEqual(keys, findings[0]['evaluated_keys'])
        self.assertEqual(keys, findings[0]['scanner_evidence']['check_result']['evaluated_keys'])

    def test_frozen_single_and_duplicate_occurrence_ids_use_raw_evidence(self):
        from scripts.prototype_v1.normalization_identity import digest
        first = self.record(keys=['from_port', 'from_port'])
        second = self.record(keys=['to_port', 'to_port'])
        key = {'check_id': first['check_id'], 'resource_identity': first['resource'],
               'relative_source_path': 'main.tf', 'line_start': 1, 'line_end': 8}
        single, _ = parse_failed_findings(self.document(failed_checks=[first]), self.root)
        self.assertEqual(digest(key), single[0]['finding_id'])
        paired, _ = parse_failed_findings(self.document(failed_checks=[first, second]), self.root)
        for finding in paired:
            expected = digest({**key, 'canonical_evidence_occurrence': digest(finding['scanner_evidence'])})
            self.assertEqual(expected, finding['finding_id'])


class ScopeEquivalenceCLIRegressionTests(unittest.TestCase):
    setUp = OccurrenceFullCLIRegressionTests.setUp
    run_r1 = OccurrenceFullCLIRegressionTests.run_r1

    def test_r2_a_full_cli_duplicate_skipped_key(self):
        self.run_r1(['from_port'], ['from_port', 'from_port'])

    def test_r2_b_full_cli_duplicate_passed_key(self):
        self.run_r1(['from_port', 'from_port'], ['from_port'])

    def test_r2_c_full_cli_duplicate_reordered_keys(self):
        self.run_r1(['from_port', 'to_port'], ['to_port', 'from_port', 'from_port'])

    def test_r2_d_full_cli_duplicate_other_key(self):
        self.run_r1(['from_port', 'to_port'], ['from_port', 'to_port', 'to_port'])


class ScopeEquivalenceMetamorphicTests(unittest.TestCase):
    setUp = EvaluatedKeysOccurrenceRegressionTests.setUp
    record = EvaluatedKeysOccurrenceRegressionTests.record
    document = EvaluatedKeysOccurrenceRegressionTests.document
    omitted = EvaluatedKeysOccurrenceRegressionTests.omitted

    @staticmethod
    def variants():
        # 32 deterministic lists: both paths occur 1..4 times, in either order.
        return [list(keys) for a in range(1, 5) for b in range(1, 5)
                for keys in (['A'] * a + ['B'] * b, ['B'] * b + ['A'] * a)]

    def test_p1_duplicate_invariance(self):
        from scripts.prototype_v1.normalization_identity import _check_occurrence
        for keys in self.variants():
            with self.subTest(keys=keys):
                row = self.record(keys=keys); before = copy.deepcopy(row)
                self.assertEqual(('A', 'B'), _check_occurrence(row, self.root)[-1])
                self.assertEqual(before, row)
        self.assertEqual(32, len(self.variants()))

    def test_p2_order_invariance(self):
        from itertools import permutations
        from scripts.prototype_v1.normalization_identity import _check_occurrence
        words = sorted(set(permutations(['A', 'A', 'B', 'B'])))
        self.assertEqual(6, len(words))
        for keys in words:
            with self.subTest(keys=keys):
                self.assertEqual(('A', 'B'), _check_occurrence(self.record(keys=list(keys)), self.root)[-1])

    def test_p3_contradiction_preservation(self):
        cases = 0
        for first, second in (('PASSED', 'SKIPPED'), ('PASSED', 'FAILED'), ('SKIPPED', 'FAILED')):
            fields = {'PASSED': 'passed_checks', 'FAILED': 'failed_checks', 'SKIPPED': 'skipped_checks'}
            for a in self.variants():
                for b in self.variants():
                    with self.subTest(statuses=(first, second), a=a, b=b), self.assertRaises(CheckovParseError):
                        parse_failed_findings(self.document(**{fields[first]: [self.record(first, a)],
                                                               fields[second]: [self.record(second, b)]}), self.root)
                    cases += 1
        self.assertEqual(3072, cases)

    def test_p4_distinct_scope_preservation(self):
        from itertools import permutations, product
        cases = 0
        for a, b in permutations((['A'], ['B'], ['A', 'B']), 2):
            for copies_a, copies_b in product((1, 2), repeat=2):
                with self.subTest(a=a, b=b, copies=(copies_a, copies_b)):
                    doc = self.document(passed_checks=[self.record('PASSED', a * copies_a)],
                                        failed_checks=[self.record('FAILED', b * copies_b)])
                    findings, _ = parse_failed_findings(doc, self.root)
                    self.assertEqual(1, len(findings)); self.assertEqual(b * copies_b, findings[0]['evaluated_keys'])
                cases += 1
        self.assertEqual(24, cases)

    def test_p5_cross_document_invariance(self):
        cases = 0; fields = {'PASSED': 'passed_checks', 'FAILED': 'failed_checks', 'SKIPPED': 'skipped_checks'}
        for first, second in (('PASSED', 'SKIPPED'), ('PASSED', 'FAILED'), ('SKIPPED', 'FAILED')):
            for keys in self.variants():
                a = self.document(**{fields[first]: [self.record(first, ['A', 'B'])]})
                b = self.document(**{fields[second]: [self.record(second, keys)]})
                for docs in ([a, b], [b, a]):
                    with self.subTest(statuses=(first, second), keys=keys, first_document=docs[0]), self.assertRaises(CheckovParseError):
                        parse_failed_findings(docs, self.root)
                    cases += 1
        self.assertEqual(192, cases)

    def test_p6_scanner_row_order_invariance(self):
        from itertools import permutations
        records = [self.record(keys=['A', 'A']), self.record(keys=['B', 'B']),
                   self.record(keys=['A'], resource='aws_security_group_rule.other')]
        baseline = parse_failed_findings(self.document(failed_checks=records), self.root)[0]
        expected = {row['finding_id'] for row in baseline}; cases = 0
        for ordering in permutations(records):
            with self.subTest(ordering=ordering):
                findings, _ = parse_failed_findings(self.document(failed_checks=list(ordering)), self.root)
                self.assertEqual(3, len(findings)); self.assertEqual(expected, {row['finding_id'] for row in findings})
            cases += 1
        self.assertEqual(6, cases)

    def test_p7_malformed_evidence_rejection(self):
        bad = [None, {}, {'nested': []}, 'A', 1, False, 1.0, [None], [1], [True], [1.0], [{}], [[]], [['A']], ['A', {}]]
        fields = (('passed_checks', 'PASSED'), ('failed_checks', 'FAILED'), ('skipped_checks', 'SKIPPED')); cases = 0
        for field, status in fields:
            for keys in bad:
                with self.subTest(field=field, keys=keys), self.assertRaises(CheckovParseError):
                    parse_failed_findings(self.document(**{field: [self.record(status, keys)]}), self.root)
                cases += 1
            for missing in ('check_id', 'resource', 'file_path', 'file_line_range'):
                row = self.record(status); row.pop(missing)
                with self.subTest(field=field, missing=missing), self.assertRaises(ProvenanceError):
                    parse_failed_findings(self.document(**{field: [row]}), self.root)
                cases += 1
            with self.subTest(field=field), self.assertRaises(CheckovParseError):
                parse_failed_findings(self.document(**{field: [None]}), self.root)
            cases += 1
        for field, status in fields[:2]:
            row = self.record(status); row['check_result'].pop('evaluated_keys')
            with self.subTest(missing_scope=status), self.assertRaises(CheckovParseError):
                parse_failed_findings(self.document(**{field: [row]}), self.root)
            cases += 1
        self.assertEqual(62, cases)

    def test_p8_missing_scope_ambiguity(self):
        cases = 0
        self.assertEqual([], parse_failed_findings(self.document(skipped_checks=[self.omitted()]), self.root)[0])
        for status, field in (('PASSED', 'passed_checks'), ('FAILED', 'failed_checks')):
            for keys in self.variants():
                with self.subTest(status=status, keys=keys), self.assertRaises(CheckovParseError):
                    parse_failed_findings(self.document(**{field: [self.record(status, keys)],
                                                           'skipped_checks': [self.omitted()]}), self.root)
                cases += 1
        self.assertEqual(64, cases)


if __name__ == "__main__":
    unittest.main()
