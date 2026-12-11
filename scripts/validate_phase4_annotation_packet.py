"""Read-only validation of the D-016 blind annotation packet."""

import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import io
import json
from pathlib import Path

import build_phase4_annotation_packet as packet


# Shared serialization schema; conclusions below are rebuilt from official inputs
# and source text, without invoking the packet builder.
FIELDS = packet.FIELDS
CONTEXT_FIELDS = ("context_profile_id", "environment", "asset_criticality", "data_sensitivity")
FINDING_FIELDS = ("check_id", "check_name", "resource_type", "resource", "line_start", "line_end")


def validate(path=packet.OUTPUT):
    errors = []
    try:
        header, rows = packet.read_csv(path)
        if tuple(header) != FIELDS:
            return ["schema: packet columns/order must equal the D-016 allowlist; "
                    f"unexpected={sorted(set(header) - set(FIELDS))}; "
                    f"missing={sorted(set(FIELDS) - set(header))}"], {}
        selected, contexts, frozen_rows, raw = packet.load_inputs()
        contexts_by_scenario = {r["scenario_id"]: r for r in contexts.values()}
        frozen = {r["finding_id"]: r for r in frozen_rows}
        counts = Counter(r["finding_id"] for r in rows)
        grouped = defaultdict(list)
        expected_groups = defaultdict(set)
        for feature in frozen_rows:
            expected_groups[contexts[feature["candidate_id"]]["scenario_id"]].add(feature["finding_id"])
        if len(rows) != 300 or len(counts) != 300 or any(n != 1 for n in counts.values()):
            errors.append("population: expected exactly 300 rows and 300 unique finding IDs")
        if set(counts) != set(frozen):
            errors.append("population: finding set differs from selected frozen population")
        expected_rows = {}
        for row in rows:
            fid, sid = row["finding_id"], row["scenario_id"]
            grouped[sid].append(row)
            prefix = f"{sid}/{fid}"
            if fid not in frozen or sid not in contexts_by_scenario:
                errors.append(f"{prefix}: unknown finding or scenario")
                continue
            feature, context = frozen[fid], contexts_by_scenario[sid]
            if feature["candidate_id"] != context["artifact_id"]:
                errors.append(f"{prefix}: finding belongs to a different artifact/scenario")
                continue
            for name in CONTEXT_FIELDS:
                if not row[name] or row[name] != context[name]:
                    errors.append(f"{prefix}: context {name} mismatch")
            authoritative = raw.get(fid)
            if authoritative is None:
                errors.append(f"{prefix}: raw finding missing")
                continue
            for name in packet.IDENTITY_FIELDS:
                if feature[name] != authoritative[name]:
                    errors.append(f"{prefix}: frozen/raw {name} mismatch")
            for name in FINDING_FIELDS:
                if row[name] != authoritative[name]:
                    errors.append(f"{prefix}: finding {name} mismatch")
            source = (packet.ROOT / feature["source_path"]).resolve()
            expected_source = (packet.ROOT / "dataset/main/corpus/geniac_tier_a" /
                               context["artifact_id"] / "main.tf").resolve()
            if source != expected_source or not source.is_file():
                errors.append(f"{prefix}: source missing or outside affected artifact")
                continue
            lines = source.read_text(encoding="utf-8").splitlines(keepends=True)
            first, last = int(authoritative["line_start"]), int(authoritative["line_end"])
            if first < 1 or last < first or last > len(lines):
                errors.append(f"{prefix}: authoritative source line range invalid")
                continue
            excerpt = "".join(lines[first - 1:last])
            if row["terraform_excerpt"] != excerpt or not excerpt.strip():
                errors.append(f"{prefix}: Terraform excerpt does not match source")
            if row["source_ref"] != "main.tf":
                errors.append(f"{prefix}: source_ref must be scenario-local main.tf")
            evidence = json.loads(feature["feature_evidence"])
            spans = set()
            for cell in evidence["features"].values():
                for ref in cell.get("source_refs", []):
                    if "line_start" not in ref and "line_end" not in ref:
                        continue
                    start, end = ref["line_start"], ref["line_end"]
                    if (packet.ROOT / ref["path"]).resolve() != source or not (1 <= start <= end <= len(lines)):
                        raise ValueError(f"{prefix}: invalid frozen evidence source reference")
                    if not (first <= start and end <= last):
                        spans.add((start, end))
            refs = "|".join(f"main.tf:L{start}-L{end}" for start, end in sorted(spans))
            if row["additional_source_refs"] != refs:
                errors.append(f"{prefix}: additional source references mismatch")
            if row["packet_version"] != packet.PACKET_VERSION or row["presentation_order_version"] != packet.ORDER_VERSION:
                errors.append(f"{prefix}: packet/order version mismatch")
            # All visible text is reconstructed from allowlisted authorities. No
            # arbitrary source columns or ready-made feature conclusions survive.
            expected_rows[fid] = {
                "scenario_id": sid,
                **{name: context[name] for name in CONTEXT_FIELDS},
                "finding_display_order": "", "finding_id": fid,
                **{name: authoritative[name] for name in FINDING_FIELDS},
                "source_ref": "main.tf", "terraform_excerpt": excerpt,
                "additional_source_refs": refs, "packet_version": packet.PACKET_VERSION,
                "presentation_order_version": packet.ORDER_VERSION,
            }
        if set(grouped) != set(expected_groups) or len(grouped) != 40:
            errors.append("population: expected exactly the 40 official scenarios")
        canonical = []
        for sid in sorted(expected_groups):
            actual = grouped.get(sid, [])
            if {r["finding_id"] for r in actual} != expected_groups[sid]:
                errors.append(f"{sid}: scenario finding-set mismatch")
            # Independent hash calculation, never severity/features/rank.
            ordered = sorted(expected_groups[sid], key=lambda fid: (
                hashlib.sha256((packet.ORDER_SEED + "\x1f" + sid + "\x1f" + fid).encode("utf-8")).hexdigest(), fid))
            if [r["finding_id"] for r in actual] != ordered:
                errors.append(f"{sid}: priority-independent presentation order mismatch")
            if [r["finding_display_order"] for r in actual] != [str(i) for i in range(1, len(ordered) + 1)]:
                errors.append(f"{sid}: finding_display_order must be exact 1..N")
            for index, fid in enumerate(ordered, 1):
                if fid in expected_rows:
                    expected_rows[fid]["finding_display_order"] = str(index)
                    canonical.append(expected_rows[fid])
        stream = io.StringIO(newline="")
        writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(canonical)
        if Path(path).read_bytes() != stream.getvalue().encode("utf-8"):
            errors.append("reconstruction: packet bytes differ from independently reconstructed canonical CSV")
        summary = {"rows": len(rows), "scenarios": len(grouped), "unique_findings": len(counts),
                   "selected_artifacts": len(selected), "errors": len(errors)}
        return errors, summary
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError, TypeError) as exc:
        return errors + [f"input/source: {exc}"], {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=packet.OUTPUT)
    args = parser.parse_args()
    errors, summary = validate(args.input)
    for error in errors:
        print(f"ERROR: {error}")
    print(json.dumps(summary, sort_keys=True))
    print("FAIL" if errors else "PASS")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
