"""Read-only population and empty/completed validation for D-016 recordings."""

import argparse
from collections import Counter, defaultdict
import csv
from datetime import datetime
import json
from pathlib import Path
import re

import build_phase4_annotation_template as template


def valid_timestamp(value):
    """ISO-8601 calendar date plus time; timezone is accepted, not required."""
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})?", value):
        return False
    try:
        datetime.fromisoformat(value.replace("Z", "+00:00"))
        return True
    except ValueError:
        return False


def validate_rows(header, rows, identities, state):
    errors = []
    if state not in {"empty", "completed"}:
        return ["state: expected empty or completed"], {}
    if tuple(header) != template.FIELDS:
        return ["schema: columns/order must equal the annotation recording allowlist; "
                f"unexpected={sorted(set(header) - set(template.FIELDS))}; "
                f"missing={sorted(set(template.FIELDS) - set(header))}"], {}
    expected = {r["finding_id"]: r for r in identities}
    expected_scenarios = defaultdict(set)
    for row in identities:
        expected_scenarios[row["scenario_id"]].add(row["finding_id"])
    if len(expected) != 300 or len(identities) != 300 or len(expected_scenarios) != 40:
        return ["packet: invalid reference population"], {}
    counts = Counter(r["finding_id"] for r in rows)
    grouped = defaultdict(list)
    if len(rows) != 300 or len(counts) != 300 or any(n != 1 for n in counts.values()):
        errors.append("population: expected 300 rows with unique finding_id")
    if set(counts) != set(expected):
        errors.append("population: finding set differs from official packet")
    populated = 0
    for row in rows:
        fid, sid = row["finding_id"], row["scenario_id"]
        prefix = f"{sid}/{fid}"
        grouped[sid].append(row)
        if fid in expected:
            for field in template.IDENTITY_FIELDS:
                if row[field] != expected[fid][field]:
                    errors.append(f"{prefix}: {field} does not match packet")
        if row["rubric_version"] != template.RUBRIC_VERSION:
            errors.append(f"{prefix}: rubric_version must be annotation-v1.0")
        populated += sum(row[field] != "" for field in template.HUMAN_FIELDS)
        if state == "empty":
            for field in template.HUMAN_FIELDS:
                if row[field] != "":
                    errors.append(f"{prefix}: {field} must be empty before annotation")
            continue
        if not re.fullmatch(r"[0-9]+", row["human_rank"].strip()):
            errors.append(f"{prefix}: human_rank must be an integer")
        if not row["rationale"].strip():
            errors.append(f"{prefix}: rationale must be non-empty")
        if row["confidence"] not in {"high", "medium", "low"}:
            errors.append(f"{prefix}: confidence must be high, medium or low")
        if not row["annotator_id"].strip():
            errors.append(f"{prefix}: annotator_id must be non-empty")
        if not valid_timestamp(row["annotation_timestamp"]):
            errors.append(f"{prefix}: annotation_timestamp must be a valid ISO-8601 date and time")
    if set(grouped) != set(expected_scenarios) or len(grouped) != 40:
        errors.append("population: expected the exact 40 official scenarios")
    for sid, expected_ids in expected_scenarios.items():
        actual = grouped.get(sid, [])
        if {r["finding_id"] for r in actual} != expected_ids or len(actual) != len(expected_ids):
            errors.append(f"{sid}: scenario finding set differs from packet")
        if state == "completed":
            ranks = [int(row["human_rank"].strip()) for row in actual
                     if re.fullmatch(r"[0-9]+", row["human_rank"].strip())]
            # Per-scenario only. No cross-scenario interpretation or relevance.
            if sorted(ranks) != list(range(1, len(expected_ids) + 1)):
                errors.append(f"{sid}: final ranks must use every integer 1..{len(expected_ids)} exactly once; ties forbidden")
    return errors, {"state": state, "rows": len(rows), "scenarios": len(grouped),
                    "unique_findings": len(counts), "populated_human_fields": populated,
                    "errors": len(errors)}


def validate(path=template.OUTPUT, state="empty"):
    try:
        header, rows = template.read_csv(path)
        return validate_rows(header, rows, template.packet_identities(), state)
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError, TypeError) as exc:
        return [f"input: {exc}"], {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=template.OUTPUT)
    parser.add_argument("--state", required=True, choices=("empty", "completed"))
    args = parser.parse_args()
    errors, summary = validate(args.input, args.state)
    for error in errors:
        print(f"ERROR: {error}")
    print(json.dumps(summary, sort_keys=True))
    print("FAIL" if errors else "PASS")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
