"""Read-only validation of the D-015 Phase-4 scenario-context assignment."""

import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
from pathlib import Path

import build_phase4_scenario_context as contract


FORBIDDEN_FRAGMENTS = (
    "rank", "relevance", "severity", "baseline", "prediction", "ml_score",
    "ml_target", "ndcg", "spearman", "annotation", "split", "fold",
)


def read_csv(path):
    data = Path(path).read_bytes()
    with io.StringIO(data.decode("utf-8-sig"), newline="") as stream:
        reader = csv.reader(stream, strict=True)
        header = next(reader, [])
        if not header or len(header) != len(set(header)):
            raise ValueError("Missing or duplicate assignment CSV header")
        rows = []
        for line, cells in enumerate(reader, start=2):
            if len(cells) != len(header):
                raise ValueError(f"Assignment line {line}: malformed column count")
            rows.append(dict(zip(header, cells)))
    return data, header, rows


def validate(path=contract.OUTPUT):
    errors = []
    counts = Counter()
    digest = ""
    try:
        selected = contract.read_scope()
        expected = contract.build_rows(selected)
        data, header, rows = read_csv(path)
        digest = hashlib.sha256(data).hexdigest()
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError, TypeError) as exc:
        return [str(exc)], counts, digest

    forbidden = [name for name in header if any(fragment in name.lower()
                                                    for fragment in FORBIDDEN_FRAGMENTS)
                 and name != "context_assignment_version"]
    if forbidden:
        errors.append(f"Forbidden label/prediction columns: {forbidden}")
    if header != list(contract.FIELDS):
        errors.append("Assignment columns/order differ from D-015 schema")
        return errors, counts, digest

    counts["rows"] = len(rows)
    counts["unique_artifacts"] = len({r["artifact_id"] for r in rows})
    counts["unique_scenarios"] = len({r["scenario_id"] for r in rows})
    selected_ids = {r["artifact_id"] for r in selected}
    actual_ids = {r["artifact_id"] for r in rows}
    if len(rows) != 40:
        errors.append(f"Expected 40 rows; found {len(rows)}")
    if actual_ids != selected_ids:
        errors.append(f"Selected artifact mismatch: missing={sorted(selected_ids - actual_ids)}, "
                      f"extra={sorted(actual_ids - selected_ids)}")
    if counts["unique_artifacts"] != len(rows):
        errors.append("Duplicate artifact assignment")
    scenario_ids = [r["scenario_id"] for r in rows]
    expected_scenarios = [f"P4V1-S{n:03d}" for n in range(1, 41)]
    if scenario_ids != expected_scenarios:
        errors.append("Scenario IDs must be ordered P4V1-S001..P4V1-S040")
    if counts["unique_scenarios"] != len(rows):
        errors.append("Duplicate scenario_id")

    profile_counts = Counter(r["context_profile_id"] for r in rows)
    for profile in contract.PROFILES:
        counts[f"profile_{profile}"] = profile_counts[profile]
        if profile_counts[profile] != 5:
            errors.append(f"{profile}: expected 5 artifacts, found {profile_counts[profile]}")
    if set(profile_counts) != set(contract.PROFILES):
        errors.append(f"Context profile domain mismatch: {sorted(profile_counts)}")

    families = defaultdict(list)
    for row in rows:
        profile = row["context_profile_id"]
        if profile in contract.PROFILES:
            values = tuple(row[field] for field in
                           ("environment", "asset_criticality", "data_sensitivity"))
            if values != contract.PROFILES[profile]:
                errors.append(f"{row['artifact_id']}: values do not match {profile}")
        families[row["family_id"]].append(profile)
    for family, profiles in sorted(families.items()):
        if len(profiles) != len(set(profiles)):
            errors.append(f"{family}: repeated context profile within family")
    counts["families"] = len(families)
    counts["frozen_findings_retained"] = sum(int(r["artifact_finding_count"])
                                              for r in rows if r["artifact_finding_count"].isdigit())
    if counts["families"] != 10 or counts["frozen_findings_retained"] != 300:
        errors.append("Expected 10 families and 300 retained frozen findings")

    expected_by_artifact = {r["artifact_id"]: r for r in expected}
    for row in rows:
        expected_row = expected_by_artifact.get(row["artifact_id"])
        if expected_row is None:
            continue
        for field in contract.FIELDS:
            if row[field] != expected_row[field]:
                errors.append(f"{row['artifact_id']}: {field}={row[field]!r}; "
                              f"expected {expected_row[field]!r}")
    if data != contract.csv_bytes(expected):
        errors.append("Assignment is not byte-identical to deterministic D-015 rebuild")
    return errors, counts, digest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=contract.OUTPUT)
    args = parser.parse_args()
    errors, counts, digest = validate(args.input)
    print("D-015 SCENARIO CONTEXT VALIDATION")
    print(f"sha256 = {digest}")
    for name, count in sorted(counts.items()):
        print(f"{name} = {count}")
    print(f"errors = {len(errors)}; warnings = 0")
    for error in errors:
        print(f"ERROR: {error}")
    print("STATUS = FAIL" if errors else "STATUS = PASS")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
