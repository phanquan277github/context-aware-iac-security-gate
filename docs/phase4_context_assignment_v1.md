# Phase-4 Controlled Context Assignment v1

This document records the deterministic implementation of D-015. The
business-context values are controlled experimental deployment conditions;
they do not describe the actual deployment or business state of upstream
GenIaC artifacts.

- Assignment contract/version: `d015-v1`
- Allocation method/version: `phase4-context-allocation-v1`
- Literal ordering seed: `D015-PHASE4-CONTEXT-V1`
- Accepted D-014 scope SHA-256:
  `76a1397a39a62edb3aa060674a4a81952e62da65372bc4afb34c06d7bed1bb5d`
- Frozen Feature Spec v1.0 dataset SHA-256:
  `67295a1742a01a77dd35a3a817e591a6206356a963f5fe46edae6481b6ac9164`

## Input and allocation

The builder validates the accepted D-014 manifest against the frozen
Feature Spec v1.0 dataset, then reads only the 40 rows marked `selected=True`
for allocation. It does not inspect Terraform, finding content, Checkov
rules, resource types, contextual-feature values, generator/model metadata,
severity, annotation or experiment results to choose a profile. `artifact_id`
is used only as an opaque identity key. The accepted `family_id` is used only
to enforce within-family profile diversity.

The profiles are the eight D-015 combinations `CTX01` through `CTX08` in
`scripts/build_phase4_scenario_context.py`. Each has capacity five. Build a
flow network with a source-to-family edge of capacity equal to the number
of selected artifacts in that family, family-to-profile edges of capacity
one, and profile-to-sink edges of capacity five. Use deterministic
breadth-first augmenting paths until no path remains. A flow of 40 proves
that all artifacts can be assigned while each family uses a profile at most
once. A smaller flow is an explicit failure; no constraint is relaxed.

SHA-256 of UTF-8 text joined by the `U+001F` unit separator provides
stable ordering keys. Each key begins with the literal seed, followed by a
purpose string and its identity parts. The purpose strings are `family`,
`family-profile`, `profile`, `artifact`, `assigned-profile` and `scenario`.
Sorting uses `(digest, original opaque identity)` for deterministic collision
ties. Families and profile adjacency use these orders in the flow network.
Within each family, ordered artifacts are paired with its ordered matched
profiles. The 40 artifact IDs are then ordered by the `scenario` key and
assigned `P4V1-S001` through `P4V1-S040` in that order.

The output is UTF-8 CSV with fixed column order and LF line endings. The
builder refuses to overwrite an existing different assignment. Its read-only
validator reconstructs the assignment and requires byte-identical output.

## Provenance and scope

The official CSV preserves the scope manifest hash, frozen features hash,
Feature Spec version, per-artifact finding count and finding-ID-set SHA-256.
The 300 frozen findings are retained by identity through their 40 selected
artifacts; this artifact does not duplicate finding rows. It contains no
human ranks, relevance grades, annotation fields, baseline or ML results,
experimental split or fold.

D-016 annotation begins only after the separate blind annotation packet is
built and validated. The official assignment does not itself start human
annotation.
