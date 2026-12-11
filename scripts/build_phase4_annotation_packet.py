"""Build the D-016 blind annotation input packet from frozen Phase-4 inputs."""

import argparse
from collections import defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path

from validate_phase4_tier3_scope import validate_manifest
from validate_phase4_scenario_context import validate as validate_context


ROOT = Path(__file__).resolve().parents[1]
SCOPE = ROOT / "dataset/main/manifests/phase4_tier3_scope_v1.csv"
CONTEXT = ROOT / "dataset/main/context/phase4_scenario_context_v1.csv"
FEATURES = ROOT / "results/main_context_features/features_v1.csv"
RAW_FINDINGS = ROOT / "dataset/main/findings/geniac_tier_a_checkov.csv"
OUTPUT = ROOT / "results/main_annotation/annotation_packet_v1.csv"
SCOPE_SHA256 = "76a1397a39a62edb3aa060674a4a81952e62da65372bc4afb34c06d7bed1bb5d"
CONTEXT_SHA256 = "e6cbc4b847b82a6eba09b06deab7375bb8a63ae215029c8354465fdadb7ce95a"
FEATURES_SHA256 = "67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164"
PACKET_VERSION = "annotation-packet-v1"
ORDER_VERSION = "annotation-order-v1"
ORDER_SEED = "D016-ANNOTATION-ORDER-V1"
FIELDS = (
    "scenario_id", "context_profile_id", "environment", "asset_criticality",
    "data_sensitivity", "finding_display_order", "finding_id", "check_id",
    "check_name", "resource_type", "resource", "source_ref", "line_start",
    "line_end", "terraform_excerpt", "additional_source_refs", "packet_version",
    "presentation_order_version",
)
IDENTITY_FIELDS = (
    "finding_id", "candidate_id", "check_id", "check_name", "resource",
    "resource_type", "line_start", "line_end",
)


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read_csv(path):
    data = Path(path).read_bytes()
    with io.StringIO(data.decode("utf-8-sig"), newline="") as stream:
        reader = csv.reader(stream, strict=True)
        header = next(reader, [])
        if not header or len(header) != len(set(header)):
            raise ValueError(f"{path}: missing or duplicate CSV header")
        rows = []
        for line, cells in enumerate(reader, start=2):
            if len(cells) != len(header):
                raise ValueError(f"{path}: row {line} has malformed column count")
            rows.append(dict(zip(header, cells)))
    return header, rows


def unique_index(rows, key, label):
    indexed = {}
    for row in rows:
        value = row[key]
        if not value or value in indexed:
            raise ValueError(f"{label}: missing or duplicate {key}: {value!r}")
        indexed[value] = row
    return indexed


def load_inputs():
    if sha256(SCOPE) != SCOPE_SHA256 or sha256(CONTEXT) != CONTEXT_SHA256 or sha256(FEATURES) != FEATURES_SHA256:
        raise ValueError("Official D-014/D-015/Feature Spec input SHA-256 mismatch")
    scope_report = validate_manifest()
    context_errors, _, _ = validate_context()
    if scope_report.errors or context_errors:
        raise ValueError("Official scope/context validation failed: " +
                         "; ".join(scope_report.errors + context_errors))
    _, scope_rows = read_csv(SCOPE)
    _, context_rows = read_csv(CONTEXT)
    _, feature_rows = read_csv(FEATURES)
    _, raw_rows = read_csv(RAW_FINDINGS)
    selected = unique_index([r for r in scope_rows if r["selected"] == "True"],
                            "artifact_id", "D-014 selected scope")
    context = unique_index(context_rows, "artifact_id", "D-015 context")
    frozen = unique_index(feature_rows, "finding_id", "frozen features")
    raw = unique_index(raw_rows, "finding_id", "raw normalized findings")
    if set(selected) != set(context) or len(selected) != 40:
        raise ValueError("D-014/D-015 selected artifact identities differ")
    selected_rows = [r for r in frozen.values() if r["candidate_id"] in selected]
    if len(selected_rows) != 300:
        raise ValueError(f"Expected 300 selected frozen findings; found {len(selected_rows)}")
    return selected, context, selected_rows, raw


def source_for_finding(feature, artifact):
    candidate_root = (ROOT / "dataset/main/corpus/geniac_tier_a" / artifact).resolve()
    source = (ROOT / feature["source_path"]).resolve()
    if source.parent != candidate_root or source.name != "main.tf" or not source.is_file():
        raise ValueError(f"{feature['finding_id']}: source does not resolve to candidate main.tf")
    lines = source.read_text(encoding="utf-8").splitlines(keepends=True)
    try:
        start, end = int(feature["line_start"]), int(feature["line_end"])
    except ValueError as exc:
        raise ValueError(f"{feature['finding_id']}: invalid source line range") from exc
    if start < 1 or end < start or end > len(lines):
        raise ValueError(f"{feature['finding_id']}: source line range outside file")
    excerpt = "".join(lines[start - 1:end])
    if not excerpt.strip():
        raise ValueError(f"{feature['finding_id']}: empty Terraform excerpt")
    return source, lines, start, end, excerpt


def additional_refs(feature, source, line_count, start, end):
    """Expose source spans only, never Evidence v1 values or conclusions."""
    try:
        evidence = json.loads(feature["feature_evidence"])
    except json.JSONDecodeError as exc:
        raise ValueError(f"{feature['finding_id']}: invalid Evidence v1 JSON") from exc
    if evidence.get("contract_version") != "d009-v1" or not isinstance(evidence.get("features"), dict):
        raise ValueError(f"{feature['finding_id']}: invalid Evidence v1 structure")
    spans = set()
    for item in evidence["features"].values():
        if not isinstance(item, dict):
            raise ValueError(f"{feature['finding_id']}: malformed evidence feature")
        for ref in item.get("source_refs", []):
            if not isinstance(ref, dict):
                raise ValueError(f"{feature['finding_id']}: malformed source reference")
            path = ref.get("path")
            if path and (ROOT / path).resolve() != source:
                raise ValueError(f"{feature['finding_id']}: evidence reference outside candidate source")
            if "line_start" not in ref and "line_end" not in ref:
                continue
            first, last = ref.get("line_start"), ref.get("line_end")
            if (not isinstance(first, int) or isinstance(first, bool) or
                    not isinstance(last, int) or isinstance(last, bool) or
                    first < 1 or last < first or last > line_count or not path):
                raise ValueError(f"{feature['finding_id']}: invalid evidence source span")
            if not (start <= first and last <= end):
                spans.add((first, last))
    return "|".join(f"main.tf:L{first}-L{last}" for first, last in sorted(spans))


def order_key(scenario_id, finding_id):
    value = "\x1f".join((ORDER_SEED, scenario_id, finding_id))
    return hashlib.sha256(value.encode("utf-8")).hexdigest(), finding_id


def build_rows():
    selected, context, features, raw = load_inputs()
    grouped = defaultdict(list)
    for feature in features:
        finding_id = feature["finding_id"]
        artifact = feature["candidate_id"]
        source_finding = raw.get(finding_id)
        if source_finding is None:
            raise ValueError(f"{finding_id}: raw normalized finding missing")
        for field in IDENTITY_FIELDS:
            if feature[field] != source_finding[field]:
                raise ValueError(f"{finding_id}: frozen/raw {field} mismatch")
        source, lines, start, end, excerpt = source_for_finding(feature, artifact)
        ctx = context[artifact]
        grouped[ctx["scenario_id"]].append({
            "scenario_id": ctx["scenario_id"],
            "context_profile_id": ctx["context_profile_id"],
            "environment": ctx["environment"],
            "asset_criticality": ctx["asset_criticality"],
            "data_sensitivity": ctx["data_sensitivity"],
            "finding_display_order": "",  # Filled after opaque deterministic ordering.
            "finding_id": finding_id,
            "check_id": source_finding["check_id"],
            "check_name": source_finding["check_name"],
            "resource_type": source_finding["resource_type"],
            "resource": source_finding["resource"],
            "source_ref": "main.tf",  # Scenario-local; real path reveals generator identity.
            "line_start": str(start),
            "line_end": str(end),
            "terraform_excerpt": excerpt,
            "additional_source_refs": additional_refs(feature, source, len(lines), start, end),
            "packet_version": PACKET_VERSION,
            "presentation_order_version": ORDER_VERSION,
        })
    if len(grouped) != 40:
        raise ValueError(f"Expected 40 scenarios; found {len(grouped)}")
    output = []
    for ctx in sorted(context.values(), key=lambda row: row["scenario_id"]):
        scenario_id = ctx["scenario_id"]
        artifact = ctx["artifact_id"]
        findings = grouped[scenario_id]
        if len(findings) != int(selected[artifact]["finding_count"]):
            raise ValueError(f"{scenario_id}: selected artifact finding count mismatch")
        findings.sort(key=lambda row: order_key(scenario_id, row["finding_id"]))
        for number, row in enumerate(findings, start=1):
            row["finding_display_order"] = str(number)
            output.append(row)
    if len(output) != 300 or len({r["finding_id"] for r in output}) != 300:
        raise ValueError("Packet must contain exactly 300 unique frozen findings")
    return output


def csv_bytes(rows):
    stream = io.StringIO(newline="")
    writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n", extrasaction="raise")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue().encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    try:
        data = csv_bytes(build_rows())
        if args.output.exists() and args.output.read_bytes() != data:
            raise ValueError(f"Refusing to overwrite differing packet: {args.output}")
        if not args.output.exists():
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_bytes(data)
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError, TypeError) as exc:
        parser.exit(1, f"ERROR: {exc}\n")
    print(f"packet = {args.output}")
    print(f"sha256 = {hashlib.sha256(data).hexdigest()}")
    print("rows = 300; scenarios = 40; unique_findings = 300")


if __name__ == "__main__":
    main()
