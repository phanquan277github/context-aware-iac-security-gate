# Phase-4 Target Derivation Specification v1

Status: Frozen

Decision: D-019

Source annotation freeze:

`phase4-annotation-freeze-v1`

Source annotation:

`results/main_annotation/annotation_v1.csv`

Source SHA-256:

`ef9fcd3de2d1c639bf3622f0f385887a86351e86680298672c27b30dc3f9fd4d`

## 1. Authoritative human label

The authoritative human-derived label remains:

`human_rank = 1..N`

within each scenario.

Neither `relevance_grade` nor `priority_target_norm` is independently
annotated ground truth.

Both are deterministic transformations of the frozen `human_rank`.

## 2. Evaluation relevance

The NDCG relevance mapping is:

- rank 1 -> 3
- rank 2 -> 2
- rank 3 -> 1
- rank 4+ -> 0

Formally:

`relevance_grade(r) = 4-r` for ranks 1..3, otherwise 0.

This derived value is used for ranking evaluation.

It is not the Random Forest regression target.

## 3. Continuous ML training target

For a scenario with `N` findings and a finding with human rank `r`:

`priority_target_norm = (N - r) / (N - 1)`

for `N > 1`.

Defensive edge case:

`N = 1 -> priority_target_norm = 1.0`

Properties:

- rank 1 maps to 1.0;
- rank N maps to 0.0 for N > 1;
- every unique intermediate human rank remains distinct;
- within-scenario ordering is preserved exactly;
- target values are bounded in [0,1].

## 4. Separation of roles

`human_rank`
= authoritative researcher-adjudicated ordering.

`relevance_grade`
= fixed top-weighted evaluation utility for NDCG.

`priority_target_norm`
= continuous deterministic regression target.

The NDCG relevance grade SHALL NOT be substituted for the regression
target because ranks 4 and below intentionally collapse to relevance 0.

## 5. Anti-leakage rule

The transformations use only:

- frozen human rank;
- number of findings in the same frozen scenario.

They do not use:

- scanner severity;
- severity baseline score;
- contextual baseline score;
- ML predictions;
- train/test fold assignment;
- evaluation metrics;
- final experimental results.

## 6. Reproducibility

Derived artifact:

`results/main_annotation/phase4_derived_targets_v1.csv`

Derived artifact SHA-256:

`74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde`

Any future change to either mapping requires an explicit new
methodological decision and a new derived-target version.
