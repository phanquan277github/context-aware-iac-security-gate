"""Build the empty D-016 recording CSV; never populate human annotations."""

import argparse
from collections import defaultdict
import csv
import hashlib
import io
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKET = ROOT / "results/main_annotation/annotation_packet_v1.csv"
OUTPUT = ROOT / "results/main_annotation/annotation_v1.csv"
PACKET_SHA256 = "3894be3e5817cef31da5cb7034048f9070dd4cd7c093b4249c8afcf6359d77b8"
RUBRIC_VERSION = "annotation-v1.0"
IDENTITY_FIELDS = ("scenario_id", "finding_id", "finding_display_order")
HUMAN_FIELDS = ("human_rank", "rationale", "confidence", "annotator_id", "annotation_timestamp")
FIELDS = (*IDENTITY_FIELDS, *HUMAN_FIELDS, "rubric_version")


def read_csv(path):
    data = Path(path).read_bytes()
    reader = csv.reader(io.StringIO(data.decode("utf-8-sig"), newline=""), strict=True)
    header = next(reader, [])
    if not header or len(header) != len(set(header)):
        raise ValueError("CSV header is missing or contains duplicate columns")
    rows = []
    for number, cells in enumerate(reader, 2):
        if len(cells) != len(header):
            raise ValueError(f"CSV row {number}: wrong column count")
        rows.append(dict(zip(header, cells)))
    return header, rows


def packet_identities(path=PACKET):
    """Read only the three identity fields; do not inspect evidence/features."""
    header, rows = read_csv(path)
    if not set(IDENTITY_FIELDS).issubset(header):
        raise ValueError("Packet lacks required identity columns")
    identities = [{field: row[field] for field in IDENTITY_FIELDS} for row in rows]
    ids = [row["finding_id"] for row in identities]
    if any(not value for value in ids) or len(set(ids)) != len(ids):
        raise ValueError("Packet has missing or duplicate finding_id")
    grouped = defaultdict(list)
    for row in identities:
        if not row["scenario_id"]:
            raise ValueError("Packet has missing scenario_id")
        grouped[row["scenario_id"]].append(row["finding_display_order"])
    if len(identities) != 300 or len(grouped) != 40:
        raise ValueError("Packet must contain exactly 300 findings and 40 scenarios")
    for scenario, orders in grouped.items():
        if orders != [str(i) for i in range(1, len(orders) + 1)]:
            raise ValueError(f"{scenario}: packet display order is not exact 1..N")
    if hashlib.sha256(Path(path).read_bytes()).hexdigest() != PACKET_SHA256:
        raise ValueError("Official annotation packet SHA-256 mismatch")
    return identities


def build_rows():
    return [{**identity, **{field: "" for field in HUMAN_FIELDS}, "rubric_version": RUBRIC_VERSION}
            for identity in packet_identities()]


def csv_bytes(rows):
    stream = io.StringIO(newline="")
    writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n", extrasaction="raise")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue().encode("utf-8")


def write_template(output):
    output = Path(output)
    data = csv_bytes(build_rows())
    if output.exists():
        if output.read_bytes() != data:
            raise ValueError(f"Refusing to overwrite differing or annotated artifact: {output}")
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        # Exclusive creation also protects against a file appearing after the check.
        with output.open("xb") as stream:
            stream.write(data)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args()
    try:
        data = write_template(args.output)
    except (OSError, UnicodeError, csv.Error, ValueError, KeyError) as exc:
        parser.exit(1, f"ERROR: {exc}\n")
    print(f"output = {args.output}")
    print(f"sha256 = {hashlib.sha256(data).hexdigest()}")
    print("rows = 300; scenarios = 40; populated_human_fields = 0")


if __name__ == "__main__":
    main()
