# Phase-4 Human Annotation Protocol v1

Protocol version: `annotation-v1.0`

Status: FROZEN PROTOCOL — ANNOTATION NOT YET STARTED

## Purpose

This protocol defines how human remediation-priority ground truth
is created for the main Phase-4 Tier-3 benchmark.

The protocol implements D-013, D-014, D-015 and D-016.

The benchmark uses:

- 40 selected technical artifacts;
- one controlled business-context assignment per artifact;
- all in-scope frozen findings of each selected artifact;
- 300 frozen findings in total.

Context assignment is experimental scenario metadata and is not a
claim about the actual deployed business state of an upstream
GenIaC artifact.

## Annotation unit

One annotation unit is one final contextual scenario:

technical artifact
+
approved context assignment
+
all frozen in-scope findings for that artifact.

The annotator ranks findings relative to other findings in the same
scenario.

Cross-scenario absolute rank values are not interpreted as directly
comparable ordinal positions.

## Required scenario context

The packet shows:

- scenario_id
- context_profile_id
- environment
- asset_criticality
- data_sensitivity

## Finding evidence available to annotator

For each finding, the packet may show:

- finding_id
- Checkov rule/check identifier
- rule/check description
- affected resource
- resource type
- relevant Terraform excerpt
- source line references
- objective evidence/source facts

The annotator may inspect additional Terraform from the same
scenario when necessary.

## Information hidden from annotator

The packet must hide:

- raw scanner severity
- mapped severity
- severity baseline score/rank
- deterministic contextual baseline score/rank
- baseline formula output
- ML features as a ready-made scoring vector
- ML predictions/scores/ranks
- relevance_grade
- ML training target
- NDCG/Spearman/final metrics
- split/fold assignment
- generation model identity/mode
- previous human ranks

## Ranking procedure

For a scenario containing N findings:

1. Read the business context.
2. Review all N findings before final ranking.
3. Inspect evidence/Terraform as needed.
4. Compare relative remediation urgency.
5. Assign each finding one unique rank from 1 through N.
6. Rank 1 means highest remediation priority.
7. Record rationale and confidence.
8. Submit only when every integer rank 1..N is used exactly once.

Final ties are not allowed.

## Ground-truth record

Required fields:

- scenario_id
- finding_id
- human_rank
- rationale
- confidence
- annotator_id
- annotation_timestamp
- rubric_version

Optional QA fields:

- primary_driver
- secondary_driver
- evidence_refs
- tie_group

`tie_group` may be used temporarily during review but must not
replace the final unique rank.

## Confidence domain

Allowed values:

- high
- medium
- low

Confidence is annotation metadata only.

It does not change the rank automatically.

## Rationale

Every finding must have a non-empty rationale.

The rationale should explain the relative priority using security
evidence and the explicit scenario context.

Rationale is retained for QA/audit and is not automatically
converted into the model target.

## Derived relevance

After annotation is frozen, software derives:

- rank 1 -> relevance 3
- rank 2 -> relevance 2
- rank 3 -> relevance 1
- rank 4+ -> relevance 0

Annotators never enter `relevance_grade`.

## Blindness / anti-leakage

Annotation must be completed before baseline and ML evaluation.

The annotator must not see model predictions, baseline rankings or
final evaluation metrics.

Scanner severity is also hidden from the main annotation packet to
reduce anchoring toward the severity-only comparison baseline.

## Presentation order

Finding presentation order must not be based on severity, baseline
scores, model scores or previous human rank.

The packet builder must use a deterministic priority-independent
ordering and record its version.

## Completion criteria per scenario

A scenario is complete only when:

- all frozen in-scope findings are present;
- every finding has exactly one human rank;
- ranks form the exact set 1..N;
- every finding has rationale;
- every finding has valid confidence;
- scenario context is complete;
- no prohibited prediction/baseline fields are present.

## Freeze rule

After main annotation has been frozen, ranks must not be modified
in response to baseline or ML results.

Corrections require explicit QA provenance and a versioned
annotation revision before experiment results are used.


---

## Post-Annotation Provenance Addendum — D-017

This section records annotation provenance after execution of the
frozen `annotation-v1.0` protocol.

It does not retroactively change the original packet visibility
rules or ranking schema.

### AI assistance

The Phase-4 ranking process used AI assistance for security
reasoning.

During the initial ranking stage, AI assistance was based on the
approved blind annotation packet defined by D-016.

The researcher retained final responsibility for accepting and
recording each scenario ranking.

### Post-annotation adjudication

After the complete initial annotation pass, six difficult scenarios
underwent additional cross-review:

- P4V1-S002
- P4V1-S009
- P4V1-S014
- P4V1-S019
- P4V1-S032
- P4V1-S038

Existing rank and rationale values were visible during this review
because those values were being audited.

Accordingly, this review is classified as post-annotation
adjudication and not as a second blind annotation pass.

No severity baseline, contextual baseline, ML prediction, derived
relevance, data split or final evaluation metric may be used as an
adjudication signal.

### Ground-truth authority

AI recommendations are advisory.

The researcher-approved `human_rank` stored in the authoritative
annotation artifact is the final ground-truth source.

The final dataset should therefore be described as
AI-assisted, researcher-adjudicated ground truth.

### Protocol integrity

The original `annotation-v1.0` protocol remains frozen.

D-017 records actual execution provenance and the post-annotation
QA process without changing:

- annotation population;
- rank domain;
- rank uniqueness requirements;
- confidence domain;
- relevance derivation rule;
- D-016 blind-packet schema;
- baseline/ML anti-leakage boundary.

## Final Annotation Freeze Addendum — D-018

The completed `annotation-v1.0` execution has passed final global QA.

The researcher-approved `human_rank` is frozen before generation of
derived relevance or ML targets.

The QA process included explicit review of cases at the rank-3/rank-4
boundary because the predefined NDCG relevance mapping changes from
1 to 0 at that point.

Substantively similar findings may still receive adjacent unique ranks
because the protocol requires a complete ordering `1..N`.

Such required tie-breaks do not imply that the underlying security
risks have precisely measured unequal real-world severity.

They represent ordering decisions under the study-defined annotation
construct.

The predefined relevance mapping SHALL NOT be changed post hoc to
remove these cases.

After freeze:

- `human_rank` is immutable within annotation v1;
- relevance may be derived deterministically;
- deterministic ML target transformation must be frozen before model
  training;
- future label corrections require a new annotation version;
- downstream artifacts must record the annotation freeze identifier
  and checksum used to generate them.

## Derived-Target Addendum — D-019

Post-freeze target generation SHALL follow the deterministic mappings
defined in `docs/phase4_target_derivation_v1.md`.

Authoritative annotation:

`human_rank`

Evaluation relevance:

`1 -> 3, 2 -> 2, 3 -> 1, 4+ -> 0`

Regression target:

`(N - human_rank) / (N - 1)` for `N > 1`.

The evaluation relevance and regression target serve different roles
and MUST NOT be conflated.

Target derivation may occur only after the human annotation is frozen.

Derived targets MUST retain the source annotation freeze identifier
and checksum so that downstream experiments remain traceable to the
exact ground-truth version.
