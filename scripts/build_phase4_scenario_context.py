"""Build the D-015 controlled Phase-4 context assignment from D-014 scope."""

import argparse
from collections import defaultdict, deque
import csv
import hashlib
import io
from pathlib import Path

import yaml

from validate_phase4_tier3_scope import validate_manifest


ROOT = Path(__file__).resolve().parents[1]
SCOPE = ROOT / "dataset/main/manifests/phase4_tier3_scope_v1.csv"
SCHEMA = ROOT / "dataset/main/context/context_schema.yaml"
OUTPUT = ROOT / "dataset/main/context/phase4_scenario_context_v1.csv"
SCOPE_SHA256 = "76a1397a39a62edb3aa060674a4a81952e62da65372bc4afb34c06d7bed1bb5d"
FEATURES_SHA256 = "67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164"
ASSIGNMENT_VERSION = "d015-v1"
METHOD_VERSION = "phase4-context-allocation-v1"
SEED = "D015-PHASE4-CONTEXT-V1"
PROFILES = {
    "CTX01": ("dev", "low", "low"),
    "CTX02": ("dev", "low", "high"),
    "CTX03": ("dev", "high", "low"),
    "CTX04": ("dev", "high", "high"),
    "CTX05": ("prod", "low", "low"),
    "CTX06": ("prod", "low", "high"),
    "CTX07": ("prod", "high", "low"),
    "CTX08": ("prod", "high", "high"),
}
FIELDS = (
    "scenario_id", "source_id", "source_task_id", "family_id",
    "artifact_id", "candidate_id", "context_profile_id", "environment",
    "asset_criticality", "data_sensitivity", "context_assignment_version",
    "allocation_method_version", "allocation_seed", "scope_manifest_sha256",
    "feature_spec_version", "frozen_features_sha256", "artifact_finding_count",
    "artifact_finding_id_set_sha256",
)


def sha_order(kind, *parts):
    value = "\x1f".join((SEED, kind, *parts))
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def read_scope(path=SCOPE):
    data = Path(path).read_bytes()
    if hashlib.sha256(data).hexdigest() != SCOPE_SHA256:
        raise ValueError("D-014 scope manifest SHA-256 differs from accepted checkpoint")
    report = validate_manifest(manifest_path=path)
    if report.errors:
        raise ValueError("D-014 scope validation failed: " + "; ".join(report.errors))
    with io.StringIO(data.decode("utf-8-sig"), newline="") as stream:
        reader = csv.DictReader(stream)
        selected = [row for row in reader if row["selected"] == "True"]
    if len(selected) != 40 or sum(int(row["finding_count"]) for row in selected) != 300:
        raise ValueError("D-014 selected scope must contain 40 artifacts and 300 findings")
    if any(row["features_v1_sha256"] != FEATURES_SHA256 for row in selected):
        raise ValueError("D-014 frozen feature hash differs from accepted checkpoint")
    return selected


def check_schema(path=SCHEMA):
    context = yaml.safe_load(Path(path).read_text(encoding="utf-8"))["scenario_context"]
    expected = {
        "environment": ["dev", "prod"],
        "asset_criticality": ["low", "high"],
        "data_sensitivity": ["low", "high"],
    }
    for field, values in expected.items():
        if context[field]["values"] != values:
            raise ValueError(f"D-015 context domain differs from schema: {field}")


def allocate_profiles(selected):
    """Maximum flow: family/profile edge capacity 1, profile capacity 5."""
    groups = defaultdict(list)
    for row in selected:
        groups[row["family_id"]].append(row["artifact_id"])
    if len(groups) != 10 or any(len(artifacts) > len(PROFILES) for artifacts in groups.values()):
        raise ValueError("D-015 family profile diversity is impossible for scope")
    source, sink = ("source", ""), ("sink", "")
    neighbours = defaultdict(list)
    residual = {}

    def edge(a, b, capacity):
        neighbours[a].append(b)
        neighbours[b].append(a)
        residual[a, b] = capacity
        residual[b, a] = 0

    families = sorted(groups, key=lambda name: (sha_order("family", name), name))
    for family in families:
        node = ("family", family)
        edge(source, node, len(groups[family]))
        for profile in sorted(PROFILES,
                              key=lambda p: (sha_order("family-profile", family, p), p)):
            edge(node, ("profile", profile), 1)
    for profile in sorted(PROFILES, key=lambda p: (sha_order("profile", p), p)):
        edge(("profile", profile), sink, 5)

    flow = 0
    while True:
        parent = {source: None}
        queue = deque([source])
        while queue and sink not in parent:
            node = queue.popleft()
            for following in neighbours[node]:
                if following not in parent and residual[node, following] > 0:
                    parent[following] = node
                    queue.append(following)
        if sink not in parent:
            break
        node = sink
        while node != source:
            previous = parent[node]
            residual[previous, node] -= 1
            residual[node, previous] += 1
            node = previous
        flow += 1
    if flow != len(selected):
        raise ValueError("No allocation satisfies five per profile and unique profile per family")

    assignment = {}
    for family in families:
        family_node = ("family", family)
        profiles = [p for p in PROFILES if residual[family_node, ("profile", p)] == 0]
        artifacts = sorted(groups[family], key=lambda a: (sha_order("artifact", a), a))
        profiles.sort(key=lambda p: (sha_order("assigned-profile", family, p), p))
        if len(profiles) != len(artifacts):
            raise ValueError(f"Incomplete family assignment: {family}")
        assignment.update(zip(artifacts, profiles))
    return assignment


def build_rows(selected, schema_path=SCHEMA):
    check_schema(schema_path)
    if len(selected) != 40 or len({row["artifact_id"] for row in selected}) != 40:
        raise ValueError("Scope must contain 40 distinct selected artifacts")
    assignment = allocate_profiles(selected)
    by_artifact = {row["artifact_id"]: row for row in selected}
    artifact_order = sorted(by_artifact,
                            key=lambda a: (sha_order("scenario", a), a))
    rows = []
    for number, artifact in enumerate(artifact_order, start=1):
        scope = by_artifact[artifact]
        profile = assignment[artifact]
        environment, criticality, sensitivity = PROFILES[profile]
        rows.append({
            "scenario_id": f"P4V1-S{number:03d}",
            "source_id": scope["source_id"],
            "source_task_id": scope["source_task_id"],
            "family_id": scope["family_id"],
            "artifact_id": artifact,
            "candidate_id": scope["candidate_id"],
            "context_profile_id": profile,
            "environment": environment,
            "asset_criticality": criticality,
            "data_sensitivity": sensitivity,
            "context_assignment_version": ASSIGNMENT_VERSION,
            "allocation_method_version": METHOD_VERSION,
            "allocation_seed": SEED,
            "scope_manifest_sha256": SCOPE_SHA256,
            "feature_spec_version": scope["feature_spec_version"],
            "frozen_features_sha256": scope["features_v1_sha256"],
            "artifact_finding_count": scope["finding_count"],
            "artifact_finding_id_set_sha256": scope["finding_ids_sha256"],
        })
    return rows


def csv_bytes(rows):
    stream = io.StringIO(newline="")
    writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue().encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    try:
        data = csv_bytes(build_rows(read_scope()))
        if args.output.exists() and args.output.read_bytes() != data:
            raise ValueError(f"Refusing to overwrite differing assignment: {args.output}")
        if not args.output.exists():
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_bytes(data)
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError, TypeError,
            yaml.YAMLError) as exc:
        parser.exit(1, f"ERROR: {exc}\n")
    print(f"assignment = {args.output}")
    print(f"sha256 = {hashlib.sha256(data).hexdigest()}")
    print("rows = 40; profiles = 8; artifacts_per_profile = 5; findings_retained = 300")


if __name__ == "__main__":
    main()
